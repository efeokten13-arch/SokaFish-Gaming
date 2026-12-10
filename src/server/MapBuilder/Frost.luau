--!nonstrict
-- 4. ada: Frostbite Fjord (Buzul Fiyordu). Ayarlar: Config/Frost.luau
-- Kurulanlar: arazi (deniz, fiyort kayalıkları, liman düzlüğü, buzul adacıkları, buzdağları),
-- Workspace.Frost (liman yapıları, buz deliklerinin görünüşü), Workspace.FishingSpots.Frost (buz delikleri = balık noktaları),
-- Workspace.SeaMapDestinations.Frost / Frost_Boat.
-- Studio command bar:  require(game.ServerScriptService.Server.MapBuilder).Frost(stage)
--   stage = nil (hepsi) | "terrain" | "props" | "harbor" | "holes" | "markers"
-- Buz deliklerinin eritilmesi ve Fire in a Jar satışı: server/Frost/FrostService.luau
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local Terrain = Workspace.Terrain
local Util = require(script.Parent.Util)

local Frost = {}

local SNOW, GLACIER, ICE, ROCK, SLATE, BASALT, GROUND =
	Enum.Material.Snow, Enum.Material.Glacier, Enum.Material.Ice, Enum.Material.Rock, Enum.Material.Slate,
	Enum.Material.Basalt, Enum.Material.Ground
local WATER, AIR = Enum.Material.Water, Enum.Material.Air
local BOTTOM = -44

-- Renkler
local PLANK = Color3.fromRGB(122, 92, 66)
local DARK = Color3.fromRGB(62, 46, 34)
local WALL = Color3.fromRGB(128, 70, 52) -- kırmızımsı İskandinav kulübesi
local SNOWCOL = Color3.fromRGB(240, 246, 252)
local ICECOL = Color3.fromRGB(176, 220, 245)
local PINE = Color3.fromRGB(38, 74, 58)
local FIRE = Color3.fromRGB(255, 150, 60)
local IRON = Color3.fromRGB(56, 54, 52)
local HOLEWATER = Color3.fromRGB(24, 78, 110)

local O, C

local function cfg()
	return require(ReplicatedStorage.Shared.Config.Frost:Clone())
end

local function W(x, y, z)
	return Vector3.new(O.X + x, y, O.Z + z)
end

-- arazi yüksekliği (su yok sayılır)
local function gy(x, z, fromY)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { Terrain }
	params.IgnoreWater = true
	local top = fromY or 260
	local r = Workspace:Raycast(Vector3.new(O.X + x, top, O.Z + z), Vector3.new(0, -(top + 60), 0), params)
	return r and r.Position.Y or BOTTOM
end

local function column(x, z, radius, top, mat)
	Terrain:FillCylinder(CFrame.new(O.X + x, (top + BOTTOM) / 2, O.Z + z), top - BOTTOM, radius, mat)
end
local function ball(x, y, z, r, mat)
	Terrain:FillBall(Vector3.new(O.X + x, y, O.Z + z), r, mat)
end

local function angNoise(a, freq, seed)
	return math.noise(math.cos(a) * freq + 11.3, math.sin(a) * freq + 7.7, seed)
end
local function angDiff(a, b)
	return math.abs(((a - b + math.pi) % (2 * math.pi)) - math.pi)
end

-- =====================================================================================
-- ARAZİ
-- =====================================================================================

function Frost.Sea()
	local R = C.Clear
	local tile = 200
	local M = 160
	local cxm, czm = O.X + (R.x0 + R.x1) / 2, O.Z + (R.z0 + R.z1) / 2
	local wx, wz = R.x1 - R.x0, R.z1 - R.z0
	-- kenarın dışını da boşalt (eski kurulumlardan kalan parçalar)
	for _, s in { { 0, -(wz + M) / 2, wx + 2 * M, M }, { 0, (wz + M) / 2, wx + 2 * M, M }, { -(wx + M) / 2, 0, M, wz }, { (wx + M) / 2, 0, M, wz } } do
		Terrain:FillBlock(CFrame.new(cxm + s[1], 300, czm + s[2]), Vector3.new(s[3], 720, s[4]), AIR)
		task.wait()
	end
	for x = R.x0, R.x1 - 1, tile do
		for z = R.z0, R.z1 - 1, tile do
			local w, d = math.min(tile, R.x1 - x), math.min(tile, R.z1 - z)
			local cx, cz = O.X + x + w / 2, O.Z + z + d / 2
			Terrain:FillBlock(CFrame.new(cx, 300, cz), Vector3.new(w, 720, d), AIR)
			Terrain:FillBlock(CFrame.new(cx, C.SeabedY - 4, cz), Vector3.new(w, 8, d), SLATE)
			Terrain:FillBlock(CFrame.new(cx, C.SeabedY / 2, cz), Vector3.new(w, -C.SeabedY, d), WATER)
		end
		task.wait()
	end
end

-- KIYI: elips + hafif gürültü + fiyortlar. Temizlenen alanın kenarına 260 stud'dan fazla yaklaşmaz
local function coastR(a)
	local K = C.Coast
	local ca, sa = math.cos(a), math.sin(a)
	local base = (K.a * K.b) / math.sqrt((K.b * ca) ^ 2 + (K.a * sa) ^ 2)
	local damp = 1
	for _, c in K.calm do
		damp = math.min(damp, math.clamp(angDiff(a, math.rad(c[1])) / math.rad(c[2]), 0.25, 1))
	end
	local r = base * (1 + damp * (0.2 * angNoise(a, 1.4, 4.21) + 0.07 * angNoise(a, 4.6, 2.73)))
	for _, b in K.bays do
		r += b[3] * math.exp(-(angDiff(a, math.rad(b[1])) / math.rad(b[2])) ^ 2)
	end
	-- dikdörtgen sınır: o yönde kenara olan uzaklık
	local R = C.Clear
	local ex = if ca > 0 then (R.x1 - K.cx) / ca elseif ca < 0 then (R.x0 - K.cx) / ca else math.huge
	local ez = if sa > 0 then (R.z1 - K.cz) / sa elseif sa < 0 then (R.z0 - K.cz) / sa else math.huge
	return math.min(r, math.min(ex, ez) - 260)
end
Frost.CoastR = coastR

-- kıyıya işaretli uzaklık: + kara, - deniz
local function shoreDist(x, z)
	local K = C.Coast
	local dx, dz = x - K.cx, z - K.cz
	local d = math.sqrt(dx * dx + dz * dz) - coastR(math.atan2(dz, dx))
	return d + math.noise(x / 150, z / 150, 5.5) * 40 + math.noise(x / 50, z / 50, 8.2) * 12
end
Frost.ShoreDist = shoreDist

-- kayalık yüksekliği: kıyıdan hemen dik yükselir (fiyort duvarı), geride karlı dağlar
local function cliffTop(px, pz, d)
	if d < 0 then
		return math.max(d * 0.55, -38)
	end
	local wall = math.min(2 + d * 0.9, 46)
	local rise = math.min(math.max(0, d - 70) * 0.42, C.CliffHeight - 46)
	local ridge = math.max(0, math.noise(px / 230, pz / 230, 2.6)) * 46 * math.clamp(d / 260, 0, 1)
	return wall + rise + ridge + math.noise(px / 55, pz / 55, 6.1) * 3
end

function Frost.Border()
	local R = C.Clear
	local cell = 16
	local n = 0
	for x = R.x0, R.x1 - cell, cell do
		for z = R.z0, R.z1 - cell, cell do
			local px, pz = x + cell / 2, z + cell / 2
			local d = shoreDist(px, pz)
			if d > -70 then
				local top = cliffTop(px, pz, d)
				local cx, cz = O.X + px, O.Z + pz
				if d < 0 then
					Terrain:FillBlock(CFrame.new(cx, (BOTTOM + top) / 2, cz), Vector3.new(cell, top - BOTTOM, cell), SLATE)
				else
					-- gövde kaya, üstte ince bir kabuk: yüksekte kar, ortada kar/kaya karışık, kıyıda çıplak kaya
					local q = math.noise(px / 70, pz / 70, 9.4)
					local cap
					if top > 34 then
						cap = q > -0.35 and SNOW or GLACIER
					elseif top > 14 then
						cap = q > 0.1 and SNOW or (q > -0.25 and SLATE or ROCK)
					else
						cap = q > 0.2 and SLATE or ROCK
					end
					local body = q > 0 and ROCK or SLATE
					Terrain:FillBlock(CFrame.new(cx, (BOTTOM + top - 4) / 2, cz), Vector3.new(cell, top - 4 - BOTTOM, cell), body)
					Terrain:FillBlock(CFrame.new(cx, top - 2, cz), Vector3.new(cell, 4, cell), cap)
				end
				n += 1
				if n % 500 == 0 then
					task.wait()
				end
			end
		end
	end
end

-- yumuşak yamaçlı ada (kıyıdan deniz dibine)
local function land(x, z, r, H, topMat, midMat, shoreMat, slope)
	slope = slope or 1.3
	local y = -40
	local n = 0
	while y < H - 0.5 do
		local mat = y < 1 and shoreMat or midMat
		column(x, z, r + (H - y) * slope, y, mat)
		n += 1
		if n % 20 == 0 then
			task.wait()
		end
		y += 2.5
	end
	column(x, z, r, H, topMat)
end

-- Liman düzlüğü: arkadaki kayalığı oyar, karlı düz bir zemin + denize inen kaya yamaç
function Frost.HarborTerrain()
	local H = C.Harbor
	-- kayalığın içine yuvarlak bir koy aç (düzlüğün üstü boş kalsın)
	Terrain:FillCylinder(CFrame.new(O.X + H.x, H.groundY + 150, O.Z + H.z), 300, H.r + 10, AIR)
	task.wait()
	land(H.x, H.z, H.r, H.groundY, SNOW, SLATE, ROCK, 1.1)
	-- düzlükte toprak/çakıl lekeleri (patika hissi): iskeleye giden yol
	local P = H.pier
	for z = P.z0 + 4, H.spawn[2], 12 do
		Terrain:FillCylinder(CFrame.new(O.X + P.x, H.groundY - 1, O.Z + z), 2.4, 7, GROUND)
	end
	-- düzlüğün kenarında koyu kaya kümeleri (arka kayalığa geçiş)
	local rng = Random.new(4401)
	for _ = 1, 14 do
		local a = rng:NextNumber(math.rad(200), math.rad(340)) -- kuzeyde (iskele tarafında) kaya yok
		a = a + math.pi -- güney yarı: arkadaki kayalık tarafı
		local d = H.r * rng:NextNumber(0.85, 1.05)
		ball(H.x + math.cos(a) * d, H.groundY + rng:NextNumber(2, 8), H.z + math.sin(a) * d, rng:NextNumber(8, 16), rng:NextNumber() < 0.5 and ROCK or SLATE)
	end
end

-- delik yerleri (her seferinde aynı: sabit tohum). Adacık başına { x, z } listesi
local function holeList()
	if Frost._holes then
		return Frost._holes
	end
	local list = {}
	for i, isl in C.Islets do
		local rng = Random.new(7000 + i)
		local r = isl[3]
		local pts = {}
		local tries = 0
		while #pts < isl[4] and tries < 60 do
			tries += 1
			local a = rng:NextNumber(0, math.pi * 2)
			local d = if isl[4] == 1 then rng:NextNumber(0, r * 0.2) else rng:NextNumber(r * 0.18, r * 0.5)
			local x, z = isl[1] + math.cos(a) * d, isl[2] + math.sin(a) * d
			local ok = true
			for _, p in pts do
				if (p.x - x) ^ 2 + (p.z - z) ^ 2 < 26 ^ 2 then
					ok = false
				end
			end
			if ok then
				table.insert(pts, { x = x, z = z, islet = i, index = #pts + 1 })
			end
		end
		list[i] = pts
	end
	Frost._holes = list
	return list
end

-- Buzul adacıkları: karlı düz tepe, buzul yamaçlar, çevresinde ince buz levhaları
function Frost.Islets()
	Frost._holes = nil
	local holes = holeList()
	for i, isl in C.Islets do
		local x, z, r = isl[1], isl[2], isl[3]
		local rng = Random.new(5100 + i)
		land(x, z, r, C.IsletHeight, SNOW, GLACIER, ICE, 1.25)
		-- kenarlarda buzul sırtları (deliklerin üstüne gelmesin)
		for _ = 1, rng:NextInteger(2, 4) do
			local a = rng:NextNumber(0, math.pi * 2)
			local px, pz = x + math.cos(a) * r * 0.85, z + math.sin(a) * r * 0.85
			local free = true
			for _, h in holes[i] do
				if (h.x - px) ^ 2 + (h.z - pz) ^ 2 < 30 ^ 2 then
					free = false
				end
			end
			if free then
				local s = rng:NextNumber(12, 22)
				ball(px, C.IsletHeight + s * 0.3, pz, s, GLACIER)
				ball(px, C.IsletHeight + s * 0.65, pz, s * 0.6, SNOW)
			end
		end
		-- çevredeki yüzen buz levhaları (üstünde yürünebilir)
		for _ = 1, rng:NextInteger(3, 6) do
			local a = rng:NextNumber(0, math.pi * 2)
			local d = r + rng:NextNumber(30, 70)
			local s = rng:NextNumber(10, 22)
			Terrain:FillBlock(
				CFrame.new(O.X + x + math.cos(a) * d, 0.4, O.Z + z + math.sin(a) * d) * CFrame.Angles(0, rng:NextNumber(0, math.pi), 0),
				Vector3.new(s, 1.6, s * rng:NextNumber(0.5, 0.9)),
				ICE
			)
		end
		task.wait()
	end
end

-- Buzdağı: su altında geniş gövde, üstte sivri buz kütleleri ve kar örtüsü
local function iceberg(x, z, s, rng)
	ball(x, -s * 0.35, z, s, GLACIER)
	for k = 1, rng:NextInteger(2, 4) do
		local a = rng:NextNumber(0, math.pi * 2)
		local d = s * rng:NextNumber(0, 0.45)
		local h = s * rng:NextNumber(0.5, 1.1) * (k == 1 and 1.3 or 1)
		local w = s * rng:NextNumber(0.45, 0.75)
		Terrain:FillBlock(
			CFrame.new(O.X + x + math.cos(a) * d, h / 2, O.Z + z + math.sin(a) * d)
				* CFrame.Angles(rng:NextNumber(-0.25, 0.25), rng:NextNumber(0, math.pi), rng:NextNumber(-0.25, 0.25)),
			Vector3.new(w, h, w * rng:NextNumber(0.6, 1)),
			GLACIER
		)
	end
	ball(x, s * 0.45, z, s * 0.42, SNOW)
end

-- kaya kulesi grubu (kar başlıklı)
local function outcrop(x, z, r, rng)
	for k = 1, rng:NextInteger(3, 5) do
		local a = rng:NextNumber(0, math.pi * 2)
		local d = k == 1 and 0 or rng:NextNumber(r * 0.3, r * 0.8)
		local h = k == 1 and r * rng:NextNumber(0.6, 0.9) + 16 or rng:NextNumber(8, r * 0.45 + 8)
		local w = k == 1 and rng:NextNumber(24, 34) or rng:NextNumber(10, 20)
		local px, pz = x + math.cos(a) * d, z + math.sin(a) * d
		Terrain:FillBlock(
			CFrame.new(O.X + px, (BOTTOM + h) / 2, O.Z + pz) * CFrame.Angles(rng:NextNumber(-0.12, 0.12), rng:NextNumber(0, math.pi), rng:NextNumber(-0.12, 0.12)),
			Vector3.new(w, h - BOTTOM, w * rng:NextNumber(0.6, 0.9)),
			rng:NextNumber() < 0.5 and ROCK or BASALT
		)
		ball(px, h - 1, pz, w * 0.42, SNOW)
	end
end

function Frost.Scatter()
	for i, b in C.Icebergs do
		iceberg(b[1], b[2], b[3], Random.new(8100 + i))
		task.wait()
	end
	for i, o in C.Outcrops do
		outcrop(o[1], o[2], o[3], Random.new(8300 + i))
		task.wait()
	end
end

-- =====================================================================================
-- YAPILAR
-- =====================================================================================

-- karlı çam: katman katman daralan, 45° dönük bloklar + kar kapakları
local function pine(parent, base, s, rng)
	local m = Instance.new("Model")
	m.Name = "Pine"
	Util.pole(m, "Trunk", base.X, base.Z, base.Y - 1, base.Y + 4 * s, 1.4 * s, DARK, Enum.Material.Wood)
	local tiers = 4
	local y = base.Y + 3 * s
	local w = 11 * s
	local yaw = rng:NextNumber(0, math.pi)
	for k = 1, tiers do
		local h = 4.2 * s
		local cf = CFrame.new(base.X, y + h / 2, base.Z) * CFrame.Angles(0, yaw + k * 0.4, 0)
		Util.part(m, "Leaves", Vector3.new(w, h, w), cf, PINE:Lerp(Color3.fromRGB(28, 60, 46), rng:NextNumber(0, 0.6)), Enum.Material.Grass)
		Util.part(m, "SnowCap", Vector3.new(w * 0.82, 0.8, w * 0.82), cf * CFrame.new(0, h / 2 + 0.2, 0), SNOWCOL, Enum.Material.Snow)
		y += h * 0.82
		w *= 0.7
	end
	Util.part(m, "Top", Vector3.new(1.6 * s, 3 * s, 1.6 * s), CFrame.new(base.X, y + 1.2 * s, base.Z) * CFrame.Angles(0, yaw, 0), PINE, Enum.Material.Grass)
	m.Parent = parent
	return m
end

local function smoke(part, rate)
	local p = Instance.new("ParticleEmitter")
	p.Texture = "rbxasset://textures/particles/smoke_main.dds"
	p.Rate = rate or 3
	p.Lifetime = NumberRange.new(4, 6)
	p.Speed = NumberRange.new(3, 5)
	p.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2), NumberSequenceKeypoint.new(1, 7) })
	p.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 1) })
	p.Color = ColorSequence.new(Color3.fromRGB(210, 214, 220))
	p.Acceleration = Vector3.new(1.5, 1, 0)
	p.Parent = part
	return p
end

-- kulübe: kırmızımsı ahşap duvar, karlı beşik çatı, yanan pencere, baca dumanı
local function cabin(parent, cf, w, d, h)
	local m = Instance.new("Model")
	m.Name = "Cabin"
	Util.part(m, "Floor", Vector3.new(w + 1, 1, d + 1), cf * CFrame.new(0, 0.5, 0), PLANK, Enum.Material.WoodPlanks)
	Util.part(m, "WallBack", Vector3.new(w, h, 0.8), cf * CFrame.new(0, h / 2 + 1, d / 2), WALL, Enum.Material.WoodPlanks)
	Util.part(m, "WallL", Vector3.new(0.8, h, d), cf * CFrame.new(-w / 2, h / 2 + 1, 0), WALL, Enum.Material.WoodPlanks)
	Util.part(m, "WallR", Vector3.new(0.8, h, d), cf * CFrame.new(w / 2, h / 2 + 1, 0), WALL, Enum.Material.WoodPlanks)
	local door = 4.5
	local side = (w - door) / 2
	Util.part(m, "WallF", Vector3.new(side, h, 0.8), cf * CFrame.new(-(door / 2 + side / 2), h / 2 + 1, -d / 2), WALL, Enum.Material.WoodPlanks)
	Util.part(m, "WallF", Vector3.new(side, h, 0.8), cf * CFrame.new(door / 2 + side / 2, h / 2 + 1, -d / 2), WALL, Enum.Material.WoodPlanks)
	Util.part(m, "Lintel", Vector3.new(door, h * 0.3, 0.8), cf * CFrame.new(0, h * 0.85 + 1, -d / 2), WALL, Enum.Material.WoodPlanks)
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			Util.part(m, "Beam", Vector3.new(1.1, h + 0.4, 1.1), cf * CFrame.new(sx * w / 2, h / 2 + 1, sz * d / 2), Color3.fromRGB(235, 232, 225), Enum.Material.Wood)
		end
	end
	-- karlı çatı
	local rise = h * 0.6
	local half = w / 2 + 1.6
	local slopeLen = math.sqrt(half * half + rise * rise)
	local ang = math.atan2(rise, half)
	for _, sx in { -1, 1 } do
		local roof = Util.part(m, "Roof", Vector3.new(slopeLen, 0.8, d + 3), cf * CFrame.new(sx * half / 2, h + 1 + rise / 2, 0) * CFrame.Angles(0, 0, -sx * ang), DARK, Enum.Material.WoodPlanks)
		Util.part(m, "RoofSnow", Vector3.new(slopeLen, 0.7, d + 3.2), roof.CFrame * CFrame.new(0, 0.7, 0), SNOWCOL, Enum.Material.Snow)
	end
	for _, sz in { -1, 1 } do
		for _, sx in { -1, 1 } do
			Util.wedge(m, "Gable", Vector3.new(0.6, rise, w / 2), cf * CFrame.new(sx * w / 4, h + 1 + rise / 2, sz * d / 2) * CFrame.Angles(0, -sx * math.pi / 2, 0), WALL, Enum.Material.WoodPlanks)
		end
	end
	local win = Util.part(m, "Window", Vector3.new(2.6, 2.2, 0.3), cf * CFrame.new(w / 4 + 0.6, h * 0.55 + 1, -d / 2 - 0.4), Color3.fromRGB(255, 196, 110), Enum.Material.Neon)
	win.CanCollide = false
	Util.light(win, 1.2, 16, Color3.fromRGB(255, 180, 100))
	local chimney = Util.part(m, "Chimney", Vector3.new(2.2, rise + 3, 2.2), cf * CFrame.new(-w / 4, h + 1 + rise * 0.6, d / 4), Color3.fromRGB(90, 88, 92), Enum.Material.Cobblestone)
	smoke(chimney, 2)
	m.Parent = parent
	return m
end

local function lantern(parent, pos)
	local m = Instance.new("Model")
	m.Name = "Lantern"
	Util.pole(m, "Post", pos.X, pos.Z, pos.Y, pos.Y + 7, 0.6, DARK, Enum.Material.Wood)
	local glass = Util.part(m, "Glass", Vector3.new(1.4, 1.8, 1.4), CFrame.new(pos + Vector3.new(0, 7.9, 0)), Color3.fromRGB(255, 200, 120), Enum.Material.Neon)
	glass.CanCollide = false
	Util.part(m, "Cap", Vector3.new(1.9, 0.4, 1.9), CFrame.new(pos + Vector3.new(0, 9, 0)), IRON, Enum.Material.Metal)
	Util.light(glass, 1.6, 22, Color3.fromRGB(255, 176, 96))
	m.Parent = parent
	return m
end

local function campfire(parent, pos)
	local m = Instance.new("Model")
	m.Name = "Campfire"
	for k = 0, 7 do
		local a = k / 8 * math.pi * 2
		Util.part(m, "Stone", Vector3.new(1.6, 1, 1.4), CFrame.new(pos + Vector3.new(math.cos(a) * 3, 0.4, math.sin(a) * 3)) * CFrame.Angles(0, -a, 0), Color3.fromRGB(96, 96, 100), Enum.Material.Slate)
	end
	for k = 0, 2 do
		Util.cyl(m, "Log", 4.4, 0.8, CFrame.new(pos + Vector3.new(0, 0.6, 0)) * CFrame.Angles(0, k * math.pi / 3, 0.25), DARK, Enum.Material.Wood)
	end
	local core = Util.part(m, "Core", Vector3.new(1, 1, 1), CFrame.new(pos + Vector3.new(0, 1, 0)), FIRE, Enum.Material.Neon)
	core.Transparency = 1
	core.CanCollide = false
	local fire = Instance.new("Fire")
	fire.Size = 6
	fire.Heat = 9
	fire.Parent = core
	Util.light(core, 2.4, 30, Color3.fromRGB(255, 150, 70))
	-- oturma kütükleri
	for _, a in { 0.3, 2.4, 4.3 } do
		Util.cyl(m, "Seat", 6, 1.8, CFrame.new(pos + Vector3.new(math.cos(a) * 8, 0.9, math.sin(a) * 8)) * CFrame.Angles(0, -a + math.pi / 2, 0), PLANK, Enum.Material.Wood)
	end
	m.Parent = parent
	return m
end

-- ateşli kavanoz (tezgâhtaki vitrin ve ileride el modeli için)
local function fireJar(parent, cf, size)
	size = size or 1
	local m = Instance.new("Model")
	m.Name = "FireJar"
	local glass = Util.cyl(m, "Glass", 2.2 * size, 1.6 * size, cf * CFrame.Angles(0, 0, math.pi / 2), Color3.fromRGB(200, 225, 235), Enum.Material.Glass)
	glass.Transparency = 0.45
	glass.CanCollide = false
	Util.cyl(m, "Cork", 0.5 * size, 1.1 * size, cf * CFrame.new(0, 1.3 * size, 0) * CFrame.Angles(0, 0, math.pi / 2), Color3.fromRGB(196, 150, 96), Enum.Material.Wood)
	local flame = Util.part(m, "Flame", Vector3.new(0.6, 0.9, 0.6) * size, cf * CFrame.new(0, -0.1 * size, 0), Color3.fromRGB(190, 120, 255), Enum.Material.Neon)
	flame.CanCollide = false
	local f = Instance.new("Fire")
	f.Size = 2 * size
	f.Heat = 2
	f.Color = Color3.fromRGB(170, 110, 255)
	f.SecondaryColor = Color3.fromRGB(255, 150, 80)
	f.Parent = flame
	Util.light(flame, 1, 8 * size, Color3.fromRGB(200, 140, 255))
	m.Parent = parent
	return m
end
Frost.FireJarModel = fireJar

function Frost.Harbor(root)
	local H = C.Harbor
	local old = root:FindFirstChild("Harbor")
	if old then
		old:Destroy()
	end
	local h = Instance.new("Model")
	h.Name = "Harbor"
	h.Parent = root
	local rng = Random.new(9001)
	local gyH = H.groundY

	-- iskele: karadan denize uzanan güverte, kazıklar, fenerler
	local P = H.pier
	local len = P.z0 - P.z1
	local midZ = (P.z0 + P.z1) / 2
	Util.part(h, "PierDeck", Vector3.new(P.w, 1, len), CFrame.new(W(P.x, H.deckY, midZ)), PLANK, Enum.Material.WoodPlanks)
	Util.part(h, "PierSnow", Vector3.new(P.w - 2, 0.3, len - 6), CFrame.new(W(P.x, H.deckY + 0.6, midZ + 2)), SNOWCOL, Enum.Material.Snow).CanCollide = false
	for z = P.z1 + 2, P.z0 - 2, 14 do
		for _, sx in { -1, 1 } do
			local px = P.x + sx * (P.w / 2 - 0.4)
			Util.pole(h, "Pile", O.X + px, O.Z + z, -10, H.deckY + 1.6, 1.3, DARK, Enum.Material.Wood)
		end
	end
	for _, z in { P.z1 + 6, midZ, P.z0 - 8 } do
		lantern(h, W(P.x + P.w / 2 - 1, H.deckY + 0.5, z))
	end
	-- iskelenin ucunda bağlama babası
	for _, sx in { -1, 1 } do
		Util.cyl(h, "Bollard", 1.6, 1.6, CFrame.new(W(P.x + sx * 3, H.deckY + 1.3, P.z1 + 2)) * CFrame.Angles(0, 0, math.pi / 2), IRON, Enum.Material.Metal)
	end

	-- kulübeler
	for _, c in H.cabins do
		local y = gy(c[1], c[2])
		local cf = CFrame.new(W(c[1], y, c[2])) * CFrame.Angles(0, math.rad(c[3]), 0)
		cabin(h, cf, rng:NextNumber(14, 18), rng:NextNumber(12, 15), rng:NextNumber(8, 10))
	end

	-- kamp ateşi
	campfire(h, W(H.fire[1], gy(H.fire[1], H.fire[2]), H.fire[2]))

	-- Fire in a Jar tezgâhı (BuyPoint parçasına FrostService satın alma butonu ekler)
	local J = H.jarStall
	local sy = gy(J[1], J[2])
	local scf = CFrame.new(W(J[1], sy, J[2])) * CFrame.Angles(0, math.rad(J[3]), 0)
	local stall = Instance.new("Model")
	stall.Name = "FireJarStall"
	stall.Parent = h
	local counter = Util.part(stall, "Counter", Vector3.new(12, 3.6, 3.2), scf * CFrame.new(0, 1.8, 0), PLANK, Enum.Material.WoodPlanks)
	Util.part(stall, "CounterTop", Vector3.new(12.6, 0.4, 3.8), scf * CFrame.new(0, 3.8, 0), DARK, Enum.Material.Wood)
	for _, sx in { -1, 1 } do
		Util.part(stall, "Post", Vector3.new(0.8, 10, 0.8), scf * CFrame.new(sx * 5.8, 5, 2), DARK, Enum.Material.Wood)
	end
	local awning = Util.part(stall, "Awning", Vector3.new(13.5, 0.5, 6), scf * CFrame.new(0, 10.2, 0.6) * CFrame.Angles(math.rad(-12), 0, 0), Color3.fromRGB(150, 60, 200), Enum.Material.Fabric)
	Util.part(stall, "AwningSnow", Vector3.new(13.5, 0.4, 6), awning.CFrame * CFrame.new(0, 0.45, 0), SNOWCOL, Enum.Material.Snow)
	local board = Util.part(stall, "Sign", Vector3.new(11, 2.6, 0.4), scf * CFrame.new(0, 8.4, 2.1), DARK, Enum.Material.Wood)
	Util.sign(board, Enum.NormalId.Front, "🔥 FIRE IN A JAR", Color3.fromRGB(255, 200, 120))
	Util.sign(board, Enum.NormalId.Back, "🔥 FIRE IN A JAR", Color3.fromRGB(255, 200, 120))
	for k = -2, 2 do
		fireJar(stall, scf * CFrame.new(k * 2.2, 5.2, 0.2), 0.9)
	end
	-- satın alma noktası (tezgâhın önü)
	local buy = Util.zone(stall, "BuyPoint", Vector3.new(4, 4, 4), scf * CFrame.new(0, 3, -3))
	buy:SetAttribute("Price", C.FireJar.price)
	CollectionService:AddTag(buy, "FrostJarShop")
	counter:SetAttribute("Info", "Fire in a Jar")

	-- düzlükte çamlar (iskele yolunun dışında) ve kayalığın eteğinde daha fazlası
	for _ = 1, 22 do
		local a = rng:NextNumber(0, math.pi * 2)
		local d = H.r * rng:NextNumber(0.55, 1.35)
		local x, z = H.x + math.cos(a) * d, H.z + math.sin(a) * d
		local nearPier = math.abs(x - P.x) < 26 and z < H.spawn[2] + 20
		local nearStuff = (x - J[1]) ^ 2 + (z - J[2]) ^ 2 < 24 ^ 2 or (x - H.fire[1]) ^ 2 + (z - H.fire[2]) ^ 2 < 20 ^ 2
		for _, c in H.cabins do
			if (x - c[1]) ^ 2 + (z - c[2]) ^ 2 < 22 ^ 2 then
				nearStuff = true
			end
		end
		if not nearPier and not nearStuff then
			local y = gy(x, z)
			if y > 2 then
				pine(h, W(x, y, z), rng:NextNumber(0.8, 1.4), rng)
			end
		end
	end

	-- karşılama tabelası
	local sp = H.spawn
	local signY = gy(sp[1] + 14, sp[2] - 10)
	Util.pole(h, "SignPost", O.X + sp[1] + 14, O.Z + sp[2] - 10, signY, signY + 7, 0.7, DARK, Enum.Material.Wood)
	local welcome = Util.part(h, "WelcomeSign", Vector3.new(9, 2.4, 0.4), CFrame.new(W(sp[1] + 14, signY + 6.4, sp[2] - 10)), PLANK, Enum.Material.WoodPlanks)
	Util.sign(welcome, Enum.NormalId.Front, "FROSTBITE FJORD", Color3.fromRGB(220, 240, 255))
	Util.sign(welcome, Enum.NormalId.Back, "FROSTBITE FJORD", Color3.fromRGB(220, 240, 255))
	-- tabela: buz delikleri nasıl kullanılır
	local tip = Util.part(h, "HoleTipSign", Vector3.new(10, 3.4, 0.4), CFrame.new(W(P.x - 9, H.deckY + 3, P.z0 - 4)) * CFrame.Angles(0, math.rad(25), 0), PLANK, Enum.Material.WoodPlanks)
	Util.sign(tip, Enum.NormalId.Front, "Melt the frozen ice holes on the glacier islets with a Fire in a Jar. Rare fish live below!", Color3.fromRGB(255, 244, 214))
	Util.pole(h, "TipPost", O.X + P.x - 9, O.Z + P.z0 - 4, gyH - 1, H.deckY + 1.4, 0.6, DARK, Enum.Material.Wood)
end

-- Buz delikleri: FishingSpots.Frost içinde balık noktası (su diski), Workspace.Frost.IceHoles içinde görünüş (buz kapağı + kenar)
function Frost.Holes(root)
	local spots = Workspace:FindFirstChild("FishingSpots")
	if not spots then
		spots = Instance.new("Folder")
		spots.Name = "FishingSpots"
		spots.Parent = Workspace
	end
	local spotFolder = Util.fresh("Folder", "Frost", spots)
	local visFolder = Util.fresh("Folder", "IceHoles", root)
	local D = C.Hole.diameter
	for i, pts in holeList() do
		for _, p in pts do
			local name = string.format("IceHole_%d_%d", i, p.index)
			local y = gy(p.x, p.z)
			local rng = Random.new(9500 + i * 10 + p.index)
			-- balık noktası: koyu su diski (balık tutulan yer)
			local water = Util.cyl(spotFolder, name, 0.3, D, CFrame.new(W(p.x, y + 0.05, p.z)) * CFrame.Angles(0, 0, math.pi / 2), HOLEWATER, Enum.Material.Glass)
			water.Transparency = 0.15
			water.Reflectance = 0.2
			water.CanCollide = false
			water:SetAttribute("Ocean", "Frost")
			water:SetAttribute("SpotType", "Hole")
			water:SetAttribute("LuckMult", C.Hole.Luck)
			water:SetAttribute("Frozen", true)
			CollectionService:AddTag(water, "FrostIceHole")
			-- görünüş
			local m = Instance.new("Model")
			m.Name = name
			-- kenardaki buz parçaları
			for k = 0, 9 do
				local a = k / 10 * math.pi * 2 + rng:NextNumber(-0.1, 0.1)
				local rr = D / 2 + 0.6
				local s = rng:NextNumber(1.4, 2.4)
				local chunk = Util.part(m, "Rim", Vector3.new(s, s * 0.6, s * 0.9), CFrame.new(W(p.x + math.cos(a) * rr, y + 0.2, p.z + math.sin(a) * rr)) * CFrame.Angles(rng:NextNumber(-0.3, 0.3), -a, rng:NextNumber(-0.3, 0.3)), ICECOL, Enum.Material.Ice)
				chunk.CanCollide = false
				chunk.CanQuery = false -- şamandıra ışını buza çarpmasın
			end
			-- donmuş buz kapağı (FrostService eritince saydamlaşır)
			local lid = Util.cyl(m, "Lid", 0.7, D + 0.4, CFrame.new(W(p.x, y + 0.35, p.z)) * CFrame.Angles(0, 0, math.pi / 2), Color3.fromRGB(196, 232, 250), Enum.Material.Ice)
			lid.Transparency = 0.08
			lid.Reflectance = 0.1
			lid.CanQuery = false
			-- buzun içindeki çatlak / donmuş balık gölgesi
			local shadow = Util.part(m, "FrozenShadow", Vector3.new(D * 0.35, 0.1, D * 0.12), CFrame.new(W(p.x + 0.6, y + 0.12, p.z - 0.4)) * CFrame.Angles(0, rng:NextNumber(0, math.pi), 0), Color3.fromRGB(40, 70, 90), Enum.Material.SmoothPlastic)
			shadow.Transparency = 0.5
			shadow.CanCollide = false
			shadow.CanQuery = false
			-- melt anında FrostService'in kullandığı efekt noktası
			local fx = Util.zone(m, "FxPoint", Vector3.new(1, 1, 1), CFrame.new(W(p.x, y + 1, p.z)))
			fx.Name = "FxPoint"
			m.PrimaryPart = lid
			m.Parent = visFolder
		end
	end
end

-- Varış noktaları (harita yolculuğu): oyuncu limanda, teknesi iskelenin yanında
function Frost.Destinations()
	local folder = Workspace:FindFirstChild("SeaMapDestinations") or Instance.new("Folder")
	folder.Name = "SeaMapDestinations"
	folder.Parent = Workspace
	for _, name in { "Frost", "Frost_Boat" } do
		local old = folder:FindFirstChild(name)
		if old then
			old:Destroy()
		end
	end
	local H = C.Harbor
	-- yön: -Z (kuzey) = iskele ve açık deniz
	Util.zone(folder, "Frost", Vector3.new(6, 1, 6), CFrame.new(W(H.spawn[1], gy(H.spawn[1], H.spawn[2]) + 1, H.spawn[2])) * CFrame.Angles(0, 0, 0))
	Util.zone(folder, "Frost_Boat", Vector3.new(6, 1, 6), CFrame.new(W(H.boat[1], 1, H.boat[2])))
end

-- =====================================================================================
function Frost.Build(stage)
	C = cfg()
	O = C.Origin
	Frost._holes = nil
	local all = stage == nil
	if all or stage == "terrain" then
		Frost.Sea()
		Frost.Border()
		Frost.HarborTerrain()
		Frost.Islets()
		Frost.Scatter()
	end
	local root = Workspace:FindFirstChild("Frost")
	if not root then
		root = Instance.new("Model")
		root.Name = "Frost"
		root.Parent = Workspace
	end
	if all or stage == "props" or stage == "harbor" then
		Frost.Harbor(root)
	end
	if all or stage == "props" or stage == "holes" then
		Frost.Holes(root)
	end
	if all or stage == "props" or stage == "markers" then
		Frost.Destinations()
	end
	-- Buz Mağarası (giriş adacığı + zindan): arazi baştan kurulunca o da yeniden kurulmalı
	if all or stage == "cave" then
		require(script.Parent.FrostCave).Build()
	end
	print("[MapBuilder] Frostbite Fjord kuruldu:", stage or "hepsi")
end

return Frost
