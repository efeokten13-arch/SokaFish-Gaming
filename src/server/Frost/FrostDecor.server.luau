--!nonstrict
-- FrostDecor: buzul adasının limanına (spawn düzlüğüne) ekstra kulübe ve çam ekler, daha canlı görünsün.
--
-- Haritaya DOKUNMAZ: oyun başlayınca (Play / canlı oyun) ServerStorage.FrostAssets içindeki
-- FrostCabin ve SnowPine modelleriyle kurulur. Model yoksa o kısım atlanır.
-- Her kulübenin ve çamın görünmez bir çarpışma kutusu var (içinden geçilmez).
-- Yerleri: aşağıdaki EXTRA_CABINS listesi (Config/Frost koordinatları) ve PINE_COUNT.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local C = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Frost"))

-- { x, z } liman düzlüğünde; kapıları spawn'a bakar. Eğimli/denize düşen yerler kendiliğinden atlanır.
local EXTRA_CABINS = {
	{ 45, 1275 },
	{ -175, 1195 },
	{ 175, 1215 },
	{ 110, 1295 },
	{ -115, 1300 },
	{ -205, 1260 },
	{ 200, 1290 },
}
local PINE_COUNT = 60 -- denenecek çam sayısı (uygun olmayan yerler atlanır)
local CABIN_HEIGHT = 16

local O = C.Origin
local H = C.Harbor
local folder = ServerStorage:FindFirstChild("FrostAssets")

local function W(x, y, z)
	return Vector3.new(O.X + x, y, O.Z + z)
end

local terrainParams = RaycastParams.new()
terrainParams.FilterType = Enum.RaycastFilterType.Include
terrainParams.FilterDescendantsInstances = { Workspace.Terrain }
terrainParams.IgnoreWater = true

local function gy(x, z): number?
	local r = Workspace:Raycast(Vector3.new(O.X + x, 260, O.Z + z), Vector3.new(0, -330, 0), terrainParams)
	return r and r.Position.Y
end

-- yer düz mü ve deniz üstünde mi? (köşeler arasındaki fark en çok maxDiff)
local function flatGround(x, z, half, maxDiff): number?
	local y0 = gy(x, z)
	if not y0 or y0 < 2 then
		return nil
	end
	local lo, hi = y0, y0
	for _, o in { { half, 0 }, { -half, 0 }, { 0, half }, { 0, -half } } do
		local y = gy(x + o[1], z + o[2])
		if not y then
			return nil
		end
		lo = math.min(lo, y)
		hi = math.max(hi, y)
	end
	if hi - lo > maxDiff then
		return nil
	end
	return lo
end

---------------------------------------------------------------------------------------------
-- model yardımcıları (FrostProps ile aynı mantık)
local function prep(template: Instance): Model
	local c = template:Clone()
	local m
	if c:IsA("Model") then
		m = c
	else
		m = Instance.new("Model")
		c.Parent = m
	end
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanTouch = false
			d.CanQuery = false
		elseif d:IsA("Script") or d:IsA("LocalScript") then
			d:Destroy()
		end
	end
	return m
end

local function aabb(m: Model): (Vector3, Vector3)
	local cf, size = m:GetBoundingBox()
	local h = size / 2
	local lo = Vector3.new(math.huge, math.huge, math.huge)
	local hi = -lo
	for _, sx in { -1, 1 } do
		for _, sy in { -1, 1 } do
			for _, sz in { -1, 1 } do
				local p = cf:PointToWorldSpace(Vector3.new(h.X * sx, h.Y * sy, h.Z * sz))
				lo = lo:Min(p)
				hi = hi:Max(p)
			end
		end
	end
	return lo, hi
end

local function userRot(template: Instance): CFrame
	local r = template:GetAttribute("Rotation")
	if typeof(r) == "Vector3" then
		return CFrame.Angles(math.rad(r.X), math.rad(r.Y), math.rad(r.Z))
	end
	return CFrame.identity
end

local function place(template: Instance, rot: CFrame, height: number, bottom: Vector3): Model
	local m = prep(template)
	local r = rot * userRot(template)
	m:PivotTo(r)
	local lo, hi = aabb(m)
	if hi.Y - lo.Y > 0.01 then
		m:ScaleTo(m:GetScale() * height / (hi.Y - lo.Y))
	end
	m:PivotTo(r)
	lo, hi = aabb(m)
	local cur = Vector3.new((lo.X + hi.X) / 2, lo.Y, (lo.Z + hi.Z) / 2)
	m:PivotTo(m:GetPivot() + (bottom - cur))
	return m
end

local function box(parent, name, size, cf)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Anchored = true
	p.CanCollide = true
	p.CanTouch = false
	p.Transparency = 1
	p.CastShadow = false
	p.Parent = parent
	return p
end

---------------------------------------------------------------------------------------------
-- yasak bölgeler: iskele yolu, tezgâhlar, ateş, pazar, fener, şelale, spawn, kulübeler
local taken = {}
local function addTaken(x, z, r)
	table.insert(taken, { x, z, r })
end
local function free(x, z, r): boolean
	local P = H.pier
	if math.abs(x - P.x) < 26 and z < H.spawn[2] + 25 then
		return false
	end
	for _, t in taken do
		if (x - t[1]) ^ 2 + (z - t[2]) ^ 2 < (r + t[3]) ^ 2 then
			return false
		end
	end
	return true
end
addTaken(H.spawn[1], H.spawn[2], 26)
addTaken(H.fire[1], H.fire[2], 18)
addTaken(H.market[1], H.market[2], 24)
addTaken(H.jarStall[1], H.jarStall[2], 20)
addTaken(H.lighthouse[1], H.lighthouse[2], 16)
addTaken(H.waterfall[1], H.waterfall[2], 26)
for _, c in H.cabins do
	addTaken(c[1], c[2], 16)
end

---------------------------------------------------------------------------------------------
local function cabins(root: Instance)
	local template = folder and folder:FindFirstChild("FrostCabin")
	if not template then
		return
	end
	local spawnPos = W(H.spawn[1], 0, H.spawn[2])
	for _, c in EXTRA_CABINS do
		local x, z = c[1], c[2]
		if not free(x, z, 14) then
			continue
		end
		local y = flatGround(x, z, 8, 3)
		if not y then
			continue
		end
		local pos = W(x, y, z)
		local look = Vector3.new(spawnPos.X, pos.Y, spawnPos.Z)
		local rot = CFrame.lookAt(pos, look).Rotation
		local m = place(template, rot, CABIN_HEIGHT, pos - Vector3.new(0, 0.4, 0))
		m.Name = "ExtraCabin"
		local lo, hi = aabb(m)
		-- çarpışma: gövdeyi kaplayan kutu (çatının altına kadar)
		local foot = (hi - lo) * Vector3.new(0.8, 0, 0.8)
		box(m, "Collider", Vector3.new(math.min(foot.X, foot.Z), (hi.Y - lo.Y) * 0.55, math.min(foot.X, foot.Z)), CFrame.new(pos + Vector3.new(0, (hi.Y - lo.Y) * 0.275, 0)) * rot)
		-- sıcak pencere ışığı ve baca dumanı: kulübe dolu görünsün
		local core = box(m, "Warmth", Vector3.new(1, 1, 1), CFrame.new(pos + Vector3.new(0, 4, 0)))
		core.CanCollide = false
		local light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(255, 180, 100)
		light.Brightness = 1.4
		light.Range = 18
		light.Parent = core
		local top = box(m, "Smoke", Vector3.new(1, 1, 1), CFrame.new(Vector3.new((lo.X + hi.X) / 2, hi.Y, (lo.Z + hi.Z) / 2)))
		top.CanCollide = false
		local smoke = Instance.new("ParticleEmitter")
		smoke.Texture = "rbxasset://textures/particles/smoke_main.dds"
		smoke.Rate = 2
		smoke.Lifetime = NumberRange.new(4, 6)
		smoke.Speed = NumberRange.new(3, 5)
		smoke.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2), NumberSequenceKeypoint.new(1, 7) })
		smoke.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 1) })
		smoke.Color = ColorSequence.new(Color3.fromRGB(210, 214, 220))
		smoke.Acceleration = Vector3.new(1.5, 1, 0)
		smoke.Parent = top
		m.Parent = root
		addTaken(x, z, 16)
	end
end

local function pines(root: Instance)
	local template = folder and folder:FindFirstChild("SnowPine")
	if not template then
		return
	end
	local rng = Random.new(5150)
	for _ = 1, PINE_COUNT do
		local a = rng:NextNumber(0, math.pi * 2)
		local d = H.r * rng:NextNumber(0.4, 1.4)
		local x, z = H.x + math.cos(a) * d, H.z + math.sin(a) * d
		if not free(x, z, 5) then
			continue
		end
		local y = flatGround(x, z, 3, 4)
		if not y then
			continue
		end
		local h = rng:NextNumber(14, 26)
		local pos = W(x, y, z)
		local m = place(template, CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0), h, pos - Vector3.new(0, 0.6, 0))
		m.Name = "ExtraPine"
		box(m, "Trunk", Vector3.new(1.8, 7, 1.8), CFrame.new(pos + Vector3.new(0, 3.5, 0)))
		m.Parent = root
		addTaken(x, z, 7)
	end
end

local frost = Workspace:WaitForChild("Frost", 30)
if not frost or not folder then
	return
end
-- haritadaki mevcut çamların yeri de dolu sayılsın
local harbor = frost:FindFirstChild("Harbor")
if harbor then
	for _, d in harbor:GetDescendants() do
		if d:IsA("Model") and d.Name == "Pine" then
			local p = d:GetPivot().Position
			addTaken(p.X - O.X, p.Z - O.Z, 6)
		end
	end
end
local ok, err = pcall(function()
	local root = Instance.new("Model")
	root.Name = "HarborDecor"
	root.Parent = frost
	cabins(root) -- önce kulübeler, çamlar etraflarına yerleşsin
	pines(root)
end)
if not ok then
	warn("[FrostDecor] " .. tostring(err))
end
