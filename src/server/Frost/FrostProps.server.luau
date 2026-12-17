--!nonstrict
-- FrostProps: Meshy'de yapılan 3D modelleri buzul adasına yerleştirir.
--
-- Haritaya DOKUNMAZ. Oyun başlayınca (sadece Play / canlı oyunda) Part'lardan yapılmış
-- eski süslerin görünümünü gizler ve yerine ServerStorage.FrostAssets içindeki modelleri koyar.
-- Eski parçaların çarpışmaları, ışıkları ve efektleri olduğu gibi kalır.
--
--   ServerStorage.FrostAssets
--     FairyModel     -> mağaradaki Büyük Peri (GreatFairy)
--     FireJar        -> limandaki tezgâhın kavanozları
--     WhaleSkeleton  -> balina mezarlığındaki iskeletler
--     BoneTotem      -> mezarlıktaki kemik totemler
--     IceCrystal     -> mağaradaki yerden çıkan kristal kümeleri
--
-- Bir model eksikse o süs eskisi gibi kalır. Kapatmak için modeli klasörden çıkarman yeter.
-- Ayar (kod yazmadan): FrostAssets içindeki modele Attribute ekle
--   Rotation (Vector3, derece) -> model ters/yan duruyorsa, ör. 0,180,0
--   Height   (number, stud)    -> boyunu değiştir

local CollectionService = game:GetService("CollectionService")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local folder = ServerStorage:FindFirstChild("FrostAssets")

local function asset(name: string): Instance?
	return (folder and folder:FindFirstChild(name)) or ServerStorage:FindFirstChild(name)
end

-- şablonu kopyala, her zaman Model olarak döndür; tüm parçalar sabit ve çarpışmasız
local function prep(template: Instance): Model
	local c = template:Clone()
	local m: Model
	if c:IsA("Model") then
		m = c
	else
		m = Instance.new("Model")
		m.Name = template.Name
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

-- dünya eksenlerinde kutu (döndürülmüş modelde de doğru boy)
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

-- modeli cf yönünde koy, boyunu height yap, alt ortasını (bottom) ya da merkezini target'a getir
local function fit(template: Instance, m: Model, cf: CFrame, height: number, target: Vector3, anchor: string)
	height = (template:GetAttribute("Height") :: number?) or height
	local rot = cf.Rotation * userRot(template)
	m:PivotTo(rot)
	local lo, hi = aabb(m)
	local h = hi.Y - lo.Y
	if h > 0.01 then
		m:ScaleTo(m:GetScale() * height / h)
	end
	m:PivotTo(rot)
	lo, hi = aabb(m)
	local cur = (lo + hi) / 2
	if anchor == "bottom" then
		cur = Vector3.new(cur.X, lo.Y, cur.Z)
	end
	m:PivotTo(m:GetPivot() + (target - cur))
end

local function hide(p: Instance)
	if p:IsA("BasePart") then
		p.Transparency = 1
	end
	for _, d in p:GetChildren() do
		if d:IsA("Decal") or d:IsA("Texture") or d:IsA("SurfaceGui") then
			d:Destroy()
		end
	end
end

local function done(x: Instance): boolean
	if x:GetAttribute("MeshSwapped") then
		return true
	end
	x:SetAttribute("MeshSwapped", true)
	return false
end

---------------------------------------------------------------------------------------------
-- Büyük Peri: modeli GreatFairy'nin içine koyuyoruz; FairyClient bütün modeli süzdürdüğü için
-- yeni model de onunla birlikte süzülür. Işık ve parıltılar gövdede kalır.
local function swapFairy(body: Instance)
	local template = asset("FairyModel")
	local fairy = body.Parent
	if not template or not body:IsA("BasePart") or not fairy or done(fairy) then
		return
	end
	for _, d in fairy:GetChildren() do
		if d:IsA("BasePart") and (d == body or d.Name == "Halo" or d.Name == "Wing") then
			hide(d)
		end
	end
	-- oyunculara (çeşmenin girişine) baksın
	local look = body.Position + Vector3.new(0, 0, 1)
	local cave = Workspace:FindFirstChild("FrostCave")
	local spawn = cave and cave:FindFirstChild("FountainSpawn", true)
	if spawn and spawn:IsA("BasePart") then
		look = Vector3.new(spawn.Position.X, body.Position.Y, spawn.Position.Z)
	end
	local m = prep(template)
	m.Name = "FairyMesh"
	fit(template, m, CFrame.lookAt(body.Position, look), 16, body.Position, "center")
	m.Parent = fairy
end

-- Ateşli kavanoz: cam ve mantar gizlenir, ateş efekti ve ışık turuncuya döner (model de turuncu)
local FIRE_A = Color3.fromRGB(255, 150, 60)
local FIRE_B = Color3.fromRGB(255, 220, 120)
local function swapJar(jar: Instance)
	local template = asset("FireJar")
	local glass = jar:FindFirstChild("Glass")
	if not template or not glass or not glass:IsA("BasePart") or done(jar) then
		return
	end
	local len = glass.Size.X -- silindir dik çevrilmiş: X = boy
	local bottom = glass.Position - Vector3.new(0, len / 2, 0)
	for _, n in { "Glass", "Cork", "Flame" } do
		local p = jar:FindFirstChild(n)
		if p then
			hide(p)
		end
	end
	local flame = jar:FindFirstChild("Flame")
	if flame then
		for _, d in flame:GetChildren() do
			if d:IsA("Fire") then
				d.Color = FIRE_A
				d.SecondaryColor = FIRE_B
				d.Size = math.max(1, d.Size * 0.7)
			elseif d:IsA("PointLight") then
				d.Color = FIRE_A
			end
		end
	end
	local m = prep(template)
	m.Name = "JarMesh"
	fit(template, m, glass.CFrame.Rotation * CFrame.Angles(0, 0, -math.pi / 2), len * 1.45, bottom, "bottom")
	m.Parent = jar
end

-- Balina iskeleti: eski omurganın iki ucundan yön ve boy bulunur; büyük omur = kafa tarafı
local function swapWhale(old: Instance)
	local template = asset("WhaleSkeleton")
	if not template or not old:IsA("Model") or done(old) then
		return
	end
	local verts = {}
	for _, d in old:GetChildren() do
		if d:IsA("BasePart") and d.Name == "Vertebra" then
			table.insert(verts, d)
		end
	end
	if #verts < 2 then
		return
	end
	local a, b, best = verts[1], verts[2], -1
	for i = 1, #verts do
		for j = i + 1, #verts do
			local dd = (verts[i].Position - verts[j].Position).Magnitude
			if dd > best then
				a, b, best = verts[i], verts[j], dd
			end
		end
	end
	if a.Size.X < b.Size.X then
		a, b = b, a -- a = kafa
	end
	local lo, hi = aabb(old)
	local dir = Vector3.new(a.Position.X - b.Position.X, 0, a.Position.Z - b.Position.Z)
	if dir.Magnitude < 1 then
		return
	end
	local center = Vector3.new((a.Position.X + b.Position.X) / 2, lo.Y - 0.6, (a.Position.Z + b.Position.Z) / 2)
	local length = best + 10
	for _, d in old:GetDescendants() do
		if d:IsA("BasePart") then
			hide(d) -- çarpışma kalır: oyuncular kaburgaların içinden geçmez
		end
	end
	local m = prep(template)
	m.Name = "WhaleMesh"
	-- modelin uzun ekseni (X ya da Z) iskeletin yönüne gelsin; boy, uzunluğa göre ayarlanır
	m:PivotTo(userRot(template))
	local mlo, mhi = aabb(m)
	local s = mhi - mlo
	local base = CFrame.lookAt(center, center + dir)
	if s.X > s.Z then
		base *= CFrame.Angles(0, math.pi / 2, 0)
	end
	local horiz = math.max(s.X, s.Z)
	local height = if horiz > 0.01 then s.Y * length / horiz else length * 0.3
	fit(template, m, base, height, center, "bottom")
	m.Parent = old
end

-- Kemik totemi: TotemSkull + altındaki TotemBone'lar bir totem; alev yeni tepeye taşınır
local function swapTotems(grave: Instance)
	local template = asset("BoneTotem")
	if not template or done(grave) then
		return
	end
	local bones = {}
	for _, d in grave:GetChildren() do
		if d:IsA("BasePart") and d.Name == "TotemBone" then
			table.insert(bones, d)
		end
	end
	local rng = Random.new(4411)
	for _, skull in grave:GetChildren() do
		if not (skull:IsA("BasePart") and skull.Name == "TotemSkull") then
			continue
		end
		local function near(p: BasePart): boolean
			local o = p.Position - skull.Position
			return Vector3.new(o.X, 0, o.Z).Magnitude < 1.5
		end
		local ground = skull.Position.Y
		for _, b in bones do
			if near(b) then
				ground = math.min(ground, b.Position.Y - b.Size.Y / 2)
				hide(b)
			end
		end
		hide(skull)
		local m = prep(template)
		m.Name = "TotemMesh"
		local spot = Vector3.new(skull.Position.X, ground - 0.3, skull.Position.Z)
		fit(template, m, CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0), 11, spot, "bottom")
		m.Parent = grave
		local _, hi = aabb(m)
		for _, f in grave:GetChildren() do
			if f:IsA("BasePart") and f.Name == "TotemFlame" and near(f) then
				f.Position = Vector3.new(skull.Position.X, hi.Y + 0.8, skull.Position.Z)
			end
		end
	end
end

-- Buz kristalleri: sadece yerden çıkan, ortasında ışık (CrystalGlow) olan kümeler.
-- Tavandan sarkanlar şimdilik Part olarak kalır.
local function swapCrystals(root: Instance)
	local template = asset("IceCrystal")
	if not template or done(root) then
		return
	end
	local rng = Random.new(7302)
	for _, core in root:GetDescendants() do
		if not (core:IsA("BasePart") and core.Name == "CrystalGlow") then
			continue
		end
		local parent = core.Parent
		if not parent then
			continue
		end
		local group = {}
		local minBottom, maxTop, tallest = math.huge, -math.huge, 0
		for _, c in parent:GetChildren() do
			if c:IsA("BasePart") and c.Name == "Crystal" and not c:GetAttribute("MeshSwapped") then
				local o = c.Position - core.Position
				if Vector3.new(o.X, 0, o.Z).Magnitude < 4.5 and math.abs(o.Y) < 10 then
					table.insert(group, c)
					minBottom = math.min(minBottom, c.Position.Y - c.Size.Y / 2)
					maxTop = math.max(maxTop, c.Position.Y + c.Size.Y / 2)
					tallest = math.max(tallest, c.Size.Y)
				end
			end
		end
		if #group == 0 then
			continue
		end
		-- yerden mi (taban = ışık - 2) tavandan mı (taban = ışık + 2)?
		local floor = math.abs(minBottom - (core.Position.Y - 2)) < math.abs(maxTop - (core.Position.Y + 2))
		if not floor then
			continue
		end
		for _, c in group do
			c:SetAttribute("MeshSwapped", true)
			hide(c)
		end
		local m = prep(template)
		m.Name = "CrystalMesh"
		local spot = Vector3.new(core.Position.X, core.Position.Y - 2.4, core.Position.Z)
		fit(template, m, CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0), tallest * 1.15, spot, "bottom")
		m.Parent = parent
	end
end

---------------------------------------------------------------------------------------------
local function run()
	if not folder and not asset("FairyModel") then
		return
	end
	local ok, err = pcall(function()
		for _, b in CollectionService:GetTagged("GreatFairy") do
			swapFairy(b)
		end
		CollectionService:GetInstanceAddedSignal("GreatFairy"):Connect(swapFairy)

		for _, d in Workspace:GetDescendants() do
			if d:IsA("Model") then
				if d.Name == "FireJar" then
					swapJar(d)
				elseif d.Name == "WhaleSkeleton" then
					swapWhale(d)
				elseif d.Name == "WhaleGraveyard" then
					swapTotems(d)
				end
			end
		end
		local cave = Workspace:FindFirstChild("FrostCave")
		if cave then
			swapCrystals(cave)
		end
	end)
	if not ok then
		warn("[FrostProps] " .. tostring(err))
	end
end

task.defer(run)
