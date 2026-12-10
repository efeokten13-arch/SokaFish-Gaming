--!nonstrict
-- Buz Mağarası (4. ada, Frostbite Fjord): dışarıdaki giriş adacığı + havadaki zindan odaları. Ayarlar: Config/Dungeon.luau
-- Kurulanlar:
--   * arazi: fiyordun ortasında kayalık mağara adacığı (Config/Dungeon.CaveIsland)
--   * Workspace.FrostCave.Entrance: kemerli mağara ağzı, meşaleler, tabela
--   * Workspace.FrostCave.Dungeon: giriş salonu, sandık odası, kilitli buz kapı, boss arenası, peri çeşmesi
--   * Workspace.FrostCave.Markers: ışınlanma noktaları (HallSpawn, ArenaSpawn, FountainSpawn, OutsideSpawn)
-- Kapılar / sandık / peri: CollectionService tag'leri, butonları server/Frost/DungeonService ekler.
-- Studio command bar:  require(game.ServerScriptService.Server.MapBuilder).FrostCave(stage)
--   stage = nil (hepsi) | "terrain" (sadece giriş adacığının arazisi) | "props" (yapılar, odalar)
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local Terrain = Workspace.Terrain
local Util = require(script.Parent.Util)

local FrostCave = {}

local SNOW, GLACIER, ICE, ROCK, SLATE = Enum.Material.Snow, Enum.Material.Glacier, Enum.Material.Ice, Enum.Material.Rock, Enum.Material.Slate
local BOTTOM = -44

local WALL = Color3.fromRGB(92, 110, 132)
local WALL_DARK = Color3.fromRGB(62, 76, 96)
local FLOOR = Color3.fromRGB(150, 178, 200)
local ICECOL = Color3.fromRGB(170, 222, 250)
local CRYSTAL = Color3.fromRGB(120, 210, 255)
local SNOWCOL = Color3.fromRGB(238, 245, 252)
local WOOD = Color3.fromRGB(96, 68, 44)
local GOLD = Color3.fromRGB(230, 180, 60)
local FAIRY = Color3.fromRGB(255, 170, 230)
local BLUEFIRE = Color3.fromRGB(110, 190, 255)

local D, F -- Config/Dungeon, Config/Frost

local function cfg(name)
	return require(ReplicatedStorage.Shared.Config[name]:Clone())
end

-- zindan içi nokta (Dungeon.Base'e göre)
local function L(x, y, z)
	return D.Base + Vector3.new(x, y, z)
end

-- dışarıdaki nokta (Frost.Origin'e göre)
local function OUT(x, y, z)
	return Vector3.new(F.Origin.X + x, y, F.Origin.Z + z)
end

local function outGy(x, z)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { Terrain }
	params.IgnoreWater = true
	local r = Workspace:Raycast(OUT(x, 260, z), Vector3.new(0, -320, 0), params)
	return r and r.Position.Y or 0
end

local function tag(inst, name, attrs)
	CollectionService:AddTag(inst, name)
	for k, v in attrs or {} do
		inst:SetAttribute(k, v)
	end
	return inst
end

local function marker(parent, name, pos, yaw)
	local p = Util.zone(parent, name, Vector3.new(4, 1, 4), CFrame.new(pos) * CFrame.Angles(0, math.rad(yaw or 0), 0))
	return p
end

-- =====================================================================================
-- Ortak süsler
-- =====================================================================================

-- buz kristali kümesi (yerden ya da tavandan)
local function crystals(parent, base, rng, n, down, glow)
	for k = 1, n do
		local h = rng:NextNumber(3, 9) * (k == 1 and 1.4 or 1)
		local w = rng:NextNumber(0.9, 1.8)
		local off = Vector3.new(rng:NextNumber(-2.5, 2.5), 0, rng:NextNumber(-2.5, 2.5))
		local dir = if down then -1 else 1
		local cf = CFrame.new(base + off + Vector3.new(0, dir * h / 2, 0))
			* CFrame.Angles(rng:NextNumber(-0.35, 0.35), rng:NextNumber(0, math.pi), rng:NextNumber(-0.35, 0.35))
			* CFrame.Angles(0, math.rad(45), 0)
		local c = Util.part(parent, "Crystal", Vector3.new(w, h, w), cf, CRYSTAL:Lerp(Color3.new(1, 1, 1), rng:NextNumber(0, 0.4)), Enum.Material.Glass)
		c.Transparency = 0.25
		c.CanCollide = false
		c.CastShadow = false
	end
	if glow then
		local core = Util.part(parent, "CrystalGlow", Vector3.new(0.6, 0.6, 0.6), CFrame.new(base + Vector3.new(0, if down then -2 else 2, 0)), CRYSTAL, Enum.Material.Neon)
		core.Transparency = 1
		core.CanCollide = false
		Util.light(core, 1.2, 18, CRYSTAL)
	end
end

-- mavi alevli mangal
local function brazier(parent, pos)
	local m = Instance.new("Model")
	m.Name = "Brazier"
	Util.cyl(m, "Stand", 4, 1.2, CFrame.new(pos + Vector3.new(0, 2, 0)) * CFrame.Angles(0, 0, math.pi / 2), WALL_DARK, Enum.Material.Slate)
	Util.cyl(m, "Bowl", 1.2, 3.4, CFrame.new(pos + Vector3.new(0, 4.4, 0)) * CFrame.Angles(0, 0, math.pi / 2), Color3.fromRGB(70, 74, 84), Enum.Material.Metal)
	local core = Util.part(m, "Flame", Vector3.new(1, 1, 1), CFrame.new(pos + Vector3.new(0, 5.4, 0)), BLUEFIRE, Enum.Material.Neon)
	core.Transparency = 1
	core.CanCollide = false
	local f = Instance.new("Fire")
	f.Size = 4
	f.Heat = 6
	f.Color = BLUEFIRE
	f.SecondaryColor = Color3.fromRGB(220, 245, 255)
	f.Parent = core
	Util.light(core, 2, 26, BLUEFIRE)
	m.Parent = parent
	return m
end

local function snowPile(parent, pos, s, rng)
	local p = Util.ball(parent, "SnowPile", Vector3.new(s * 2, s * 0.7, s * 1.6), CFrame.new(pos) * CFrame.Angles(0, rng:NextNumber(0, math.pi), 0), SNOWCOL, Enum.Material.Snow)
	p.CanCollide = false
	return p
end

-- ışınlanma kapısı (portal): kemer + parlayan yüzey; DungeonService "DungeonPortal" tag'ine buton ekler
local function portal(parent, cf, w, h, target, label, color)
	local m = Instance.new("Model")
	m.Name = "Portal_" .. target
	for _, sx in { -1, 1 } do
		Util.part(m, "Pillar", Vector3.new(2.4, h + 1, 2.4), cf * CFrame.new(sx * (w / 2 + 1.2), (h + 1) / 2, 0), WALL_DARK, Enum.Material.Slate)
	end
	Util.part(m, "Lintel", Vector3.new(w + 5, 2.2, 2.6), cf * CFrame.new(0, h + 1.6, 0), WALL_DARK, Enum.Material.Slate)
	local face = Util.part(m, "Face", Vector3.new(w, h, 0.4), cf * CFrame.new(0, h / 2, 0), color or Color3.fromRGB(150, 220, 255), Enum.Material.Neon)
	face.Transparency = 0.45
	face.CanCollide = false
	Util.light(face, 1.4, 16, color or Color3.fromRGB(150, 220, 255))
	local sign = Util.part(m, "Label", Vector3.new(w + 3, 1.6, 0.3), cf * CFrame.new(0, h + 3.4, -0.4), WOOD, Enum.Material.Wood)
	Util.sign(sign, Enum.NormalId.Front, label, Color3.fromRGB(220, 240, 255))
	Util.sign(sign, Enum.NormalId.Back, label, Color3.fromRGB(220, 240, 255))
	tag(face, "DungeonPortal", { Target = target, Label = label })
	m.Parent = parent
	return m, face
end

-- =====================================================================================
-- Duvarlar ve odalar (zindan, parçalardan)
-- =====================================================================================
local T = 4 -- duvar kalınlığı

-- x boyunca duvar (z sabit). gaps: { {x0, x1, h} } kapı boşlukları (h = boşluğun yüksekliği)
local function wallX(parent, z, x0, x1, h, gaps)
	gaps = gaps or {}
	table.sort(gaps, function(a, b)
		return a[1] < b[1]
	end)
	local x = x0
	for _, g in gaps do
		if g[1] > x then
			Util.part(parent, "Wall", Vector3.new(g[1] - x, h, T), CFrame.new(L((x + g[1]) / 2, h / 2, z)), WALL, Enum.Material.Slate)
		end
		-- kapı üstü (lento)
		Util.part(parent, "Wall", Vector3.new(g[2] - g[1], h - g[3], T), CFrame.new(L((g[1] + g[2]) / 2, g[3] + (h - g[3]) / 2, z)), WALL, Enum.Material.Slate)
		x = g[2]
	end
	if x1 > x then
		Util.part(parent, "Wall", Vector3.new(x1 - x, h, T), CFrame.new(L((x + x1) / 2, h / 2, z)), WALL, Enum.Material.Slate)
	end
end

local function wallZ(parent, x, z0, z1, h)
	Util.part(parent, "Wall", Vector3.new(T, h, z1 - z0), CFrame.new(L(x, h / 2, (z0 + z1) / 2)), WALL, Enum.Material.Slate)
end

-- zemin + tavan + duvar dibi süsleri (duvarları çağıran yapar)
local function shell(parent, R, floorColor, rng)
	local w, d = R.x1 - R.x0, R.z1 - R.z0
	local cx, cz = (R.x0 + R.x1) / 2, (R.z0 + R.z1) / 2
	Util.part(parent, "Floor", Vector3.new(w + T, 2, d + T), CFrame.new(L(cx, -1, cz)), floorColor or FLOOR, Enum.Material.Slate)
	-- zeminde buz plakaları (kaygan görünüm)
	for _ = 1, math.floor(w * d / 500) do
		local s = rng:NextNumber(5, 10)
		local p = Util.part(parent, "IcePatch", Vector3.new(s, 0.2, s * rng:NextNumber(0.6, 1)), CFrame.new(L(rng:NextNumber(R.x0 + 4, R.x1 - 4), 0.05, rng:NextNumber(R.z0 + 4, R.z1 - 4))) * CFrame.Angles(0, rng:NextNumber(0, math.pi), 0), ICECOL, Enum.Material.Ice)
		p.CanCollide = false
		p.Transparency = 0.3
	end
	local ceil = Util.part(parent, "Ceiling", Vector3.new(w + T, 3, d + T), CFrame.new(L(cx, R.height + 1.5, cz)), WALL_DARK, Enum.Material.Rock)
	ceil.CastShadow = false
	-- tavandan sarkan buz sarkıtları
	for _ = 1, math.floor(w * d / 260) do
		crystals(parent, L(rng:NextNumber(R.x0 + 3, R.x1 - 3), R.height, rng:NextNumber(R.z0 + 3, R.z1 - 3)), rng, rng:NextInteger(1, 3), true, rng:NextNumber() < 0.2)
	end
	-- köşelerde kar yığınları
	for _, c in { { R.x0 + 3, R.z0 + 3 }, { R.x1 - 3, R.z0 + 3 }, { R.x0 + 3, R.z1 - 3 }, { R.x1 - 3, R.z1 - 3 } } do
		snowPile(parent, L(c[1], 0.4, c[2]), rng:NextNumber(3, 5), rng)
	end
end

function FrostCave.Dungeon(root)
	local old = root:FindFirstChild("Dungeon")
	if old then
		old:Destroy()
	end
	local dz = Instance.new("Model")
	dz.Name = "Dungeon"
	dz.Parent = root
	local markers = root:FindFirstChild("Markers")
	local rng = Random.new(2402)
	local R = D.Rooms
	local DOORH = 14

	-------------------------------------------------------------------------------
	-- 1) GİRİŞ SALONU
	local hall = Instance.new("Model")
	hall.Name = "Hall"
	hall.Parent = dz
	local H = R.Hall
	shell(hall, H, nil, rng)
	wallX(hall, H.z0, H.x0 - T / 2, H.x1 + T / 2, H.height, {
		{ D.OpenDoor.x0, D.OpenDoor.x1, DOORH },
		{ D.LockedDoor.x0, D.LockedDoor.x1, DOORH },
	})
	wallX(hall, H.z1, H.x0 - T / 2, H.x1 + T / 2, H.height)
	wallZ(hall, H.x0, H.z0, H.z1, H.height)
	wallZ(hall, H.x1, H.z0, H.z1, H.height)
	-- çıkış (güney duvarı)
	portal(hall, CFrame.new(L(0, 0, H.z1 - 2.6)) * CFrame.Angles(0, math.pi, 0), 9, 12, "Outside", "EXIT")
	marker(markers, "HallSpawn", L(0, 1, H.z1 - 15), 0)
	-- kapı çerçeveleri + kilitli buz kapı
	for _, door in { D.OpenDoor, D.LockedDoor } do
		local cx = (door.x0 + door.x1) / 2
		for _, sx in { door.x0 - 0.8, door.x1 + 0.8 } do
			Util.part(hall, "DoorFrame", Vector3.new(1.6, DOORH + 1, 5), CFrame.new(L(sx, (DOORH + 1) / 2, H.z0)), WALL_DARK, Enum.Material.Slate)
		end
		Util.part(hall, "DoorTop", Vector3.new(door.x1 - door.x0 + 3.2, 1.6, 5), CFrame.new(L(cx, DOORH + 0.8, H.z0)), WALL_DARK, Enum.Material.Slate)
	end
	local LD = D.LockedDoor
	local ice = Util.part(hall, "LockedIceDoor", Vector3.new(LD.x1 - LD.x0, DOORH, 2.4), CFrame.new(L((LD.x0 + LD.x1) / 2, DOORH / 2, H.z0)), ICECOL, Enum.Material.Ice)
	ice.Transparency = 0.15
	ice.Reflectance = 0.15
	local lock = Util.part(hall, "Padlock", Vector3.new(2.4, 2.8, 0.8), CFrame.new(L((LD.x0 + LD.x1) / 2, DOORH * 0.5, H.z0 + 1.6)), GOLD, Enum.Material.Metal)
	lock.CanCollide = false
	Util.part(hall, "Keyhole", Vector3.new(0.5, 1, 0.2), lock.CFrame * CFrame.new(0, -0.3, 0.45), Color3.fromRGB(30, 30, 40), Enum.Material.SmoothPlastic).CanCollide = false
	tag(ice, "DungeonLockedDoor")
	-- buz kapının önüne zincirler
	for _, a in { 0.5, -0.5 } do
		local ch = Util.part(hall, "Chain", Vector3.new(LD.x1 - LD.x0 + 1, 0.5, 0.5), CFrame.new(L((LD.x0 + LD.x1) / 2, DOORH * 0.5, H.z0 + 1.4)) * CFrame.Angles(0, 0, a), Color3.fromRGB(80, 84, 92), Enum.Material.Metal)
		ch.CanCollide = false
	end
	-- iki kapının üstünde ipucu tabelaları
	local s1 = Util.part(hall, "HintOpen", Vector3.new(9, 1.8, 0.3), CFrame.new(L((D.OpenDoor.x0 + D.OpenDoor.x1) / 2, DOORH + 3, H.z0 + 2.3)) * CFrame.Angles(0, math.pi, 0), WOOD, Enum.Material.Wood)
	Util.sign(s1, Enum.NormalId.Front, "TREASURE", Color3.fromRGB(255, 230, 160))
	local s2 = Util.part(hall, "HintLocked", Vector3.new(9, 1.8, 0.3), CFrame.new(L((LD.x0 + LD.x1) / 2, DOORH + 3, H.z0 + 2.3)) * CFrame.Angles(0, math.pi, 0), WOOD, Enum.Material.Wood)
	Util.sign(s2, Enum.NormalId.Front, "⚠ GUARDIAN", Color3.fromRGB(255, 160, 150))
	for _, x in { -24, 24 } do
		brazier(hall, L(x, 0, H.z0 + 8))
		brazier(hall, L(x, 0, H.z1 - 10))
	end
	for _ = 1, 6 do
		crystals(hall, L(rng:NextNumber(H.x0 + 4, H.x1 - 4), 0, rng:NextNumber(-6, 10)), rng, rng:NextInteger(2, 4), false, true)
	end

	-------------------------------------------------------------------------------
	-- 2) SANDIK ODASI (sol kapının arkası)
	local cr = Instance.new("Model")
	cr.Name = "ChestRoom"
	cr.Parent = dz
	local C = R.ChestRoom
	shell(cr, C, nil, rng)
	wallX(cr, C.z0, C.x0 - T / 2, C.x1 + T / 2, C.height)
	wallZ(cr, C.x0, C.z0, C.z1, C.height)
	wallZ(cr, C.x1, C.z0, C.z1, C.height)
	-- salonun duvarının dışında kalan güney parçası
	if C.x0 < H.x0 then
		wallX(cr, C.z1, C.x0 - T / 2, H.x0 - T / 2, C.height)
	end
	-- sandık (kaide + kapak). Kapak "Lid", buton kaidede
	local cx, cz = D.Chest[1], D.Chest[2]
	Util.part(cr, "Dais", Vector3.new(12, 1.2, 10), CFrame.new(L(cx, 0.6, cz)), WALL_DARK, Enum.Material.Slate)
	local chest = Instance.new("Model")
	chest.Name = "KeyChest"
	local base = Util.part(chest, "Base", Vector3.new(5, 3, 3.4), CFrame.new(L(cx, 2.7, cz)), Color3.fromRGB(70, 110, 160), Enum.Material.Wood)
	for _, sx in { -1, 1 } do
		Util.part(chest, "Trim", Vector3.new(0.4, 3.1, 3.5), CFrame.new(L(cx + sx * 2.1, 2.7, cz)), GOLD, Enum.Material.Metal)
	end
	local lid = Util.part(chest, "Lid", Vector3.new(5.1, 1.2, 3.5), CFrame.new(L(cx, 4.8, cz)), Color3.fromRGB(80, 125, 180), Enum.Material.Wood)
	Util.part(chest, "LidTrim", Vector3.new(5.2, 0.4, 3.6), CFrame.new(L(cx, 5.5, cz)), GOLD, Enum.Material.Metal)
	Util.part(chest, "Clasp", Vector3.new(0.8, 1, 0.3), CFrame.new(L(cx, 4.2, cz + 1.8)), GOLD, Enum.Material.Metal)
	chest.PrimaryPart = base
	chest.Parent = cr
	lid:SetAttribute("ClosedCF", lid.CFrame)
	tag(base, "DungeonKeyChest")
	brazier(cr, L(C.x0 + 6, 0, C.z0 + 6))
	brazier(cr, L(C.x1 - 6, 0, C.z0 + 6))
	for _ = 1, 4 do
		crystals(cr, L(rng:NextNumber(C.x0 + 4, C.x1 - 4), 0, rng:NextNumber(C.z0 + 4, C.z0 + 14)), rng, rng:NextInteger(2, 4), false, true)
	end

	-------------------------------------------------------------------------------
	-- 3) BOSS ARENASI
	local ar = Instance.new("Model")
	ar.Name = "Arena"
	ar.Parent = dz
	local A = R.Arena
	shell(ar, A, Color3.fromRGB(120, 150, 175), rng)
	local GATEW, GATEH = 16, 18
	wallX(ar, A.z0, A.x0 - T / 2, A.x1 + T / 2, A.height, { { -GATEW / 2, GATEW / 2, GATEH } })
	wallX(ar, A.z1, A.x0 - T / 2, A.x1 + T / 2, A.height)
	wallZ(ar, A.x0, A.z0, A.z1, A.height)
	wallZ(ar, A.x1, A.z0, A.z1, A.height)
	-- peri kapısı (kuzey): buz duvar; boss'u yenen oyuncu geçebilir
	local gate = Util.part(ar, "FairyGate", Vector3.new(GATEW, GATEH, 3), CFrame.new(L(0, GATEH / 2, A.z0)), ICECOL, Enum.Material.Ice)
	gate.Transparency = 0.1
	gate.Reflectance = 0.2
	tag(gate, "DungeonFairyGate")
	-- kapının üstünde buza hapsolmuş peri (süs)
	local prison = Util.part(ar, "FairyPrison", Vector3.new(5, 7, 5), CFrame.new(L(0, GATEH + 6, A.z0 + 3)) * CFrame.Angles(0, math.rad(45), 0), ICECOL, Enum.Material.Glass)
	prison.Transparency = 0.35
	prison.CanCollide = false
	local trapped = Util.ball(ar, "TrappedFairy", Vector3.new(1.6, 1.6, 1.6), CFrame.new(L(0, GATEH + 6, A.z0 + 3)), FAIRY, Enum.Material.Neon)
	trapped.CanCollide = false
	Util.light(trapped, 1.5, 20, FAIRY)
	-- sütunlar
	for _, p in { { -30, -285 }, { 30, -285 }, { -30, -335 }, { 30, -335 } } do
		Util.part(ar, "Column", Vector3.new(6, A.height, 6), CFrame.new(L(p[1], A.height / 2, p[2])) * CFrame.Angles(0, math.rad(45), 0), WALL_DARK, Enum.Material.Slate)
		crystals(ar, L(p[1], 0, p[2]), rng, 4, false, true)
	end
	brazier(ar, L(-12, 0, A.z0 + 6))
	brazier(ar, L(12, 0, A.z0 + 6))
	brazier(ar, L(-44, 0, A.z1 - 8))
	brazier(ar, L(44, 0, A.z1 - 8))
	-- çıkış (güney duvarının solunda)
	portal(ar, CFrame.new(L(-36, 0, A.z1 - 2.6)) * CFrame.Angles(0, math.pi, 0), 8, 11, "Hall", "LEAVE")
	marker(markers, "ArenaSpawn", L(0, 1, A.z1 - 10), 0)
	marker(markers, "BossHome", L(D.BossHome[1], 1, D.BossHome[2]), 0)

	-------------------------------------------------------------------------------
	-- 4) PERİ ÇEŞMESİ (Zelda'daki Great Fairy Fountain gibi: basamaklı havuz, ışık sütunları, pembe parıltı)
	local fo = Instance.new("Model")
	fo.Name = "Fountain"
	fo.Parent = dz
	local FR = R.Fountain
	shell(fo, FR, Color3.fromRGB(176, 160, 196), rng)
	wallX(fo, FR.z0, FR.x0 - T / 2, FR.x1 + T / 2, FR.height)
	wallX(fo, FR.z1, FR.x0 - T / 2, FR.x1 + T / 2, FR.height)
	wallZ(fo, FR.x0, FR.z0, FR.z1, FR.height)
	wallZ(fo, FR.x1, FR.z0, FR.z1, FR.height)
	local pc = L(0, 0, (FR.z0 + FR.z1) / 2 - 6)
	-- basamaklar (dışta geniş, içte dar halkalar)
	for i, r in { 30, 25, 20 } do
		Util.cyl(fo, "Step", 1 * i, r * 2, CFrame.new(pc + Vector3.new(0, i * 0.5, 0)) * CFrame.Angles(0, 0, math.pi / 2), Color3.fromRGB(210, 200, 225):Lerp(Color3.new(1, 1, 1), i * 0.08), Enum.Material.Marble)
	end
	-- havuz
	Util.cyl(fo, "PoolRim", 3.6, 30, CFrame.new(pc + Vector3.new(0, 2.2, 0)) * CFrame.Angles(0, 0, math.pi / 2), Color3.fromRGB(235, 228, 245), Enum.Material.Marble)
	local water = Util.cyl(fo, "PoolWater", 0.4, 27, CFrame.new(pc + Vector3.new(0, 3.95, 0)) * CFrame.Angles(0, 0, math.pi / 2), Color3.fromRGB(120, 220, 230), Enum.Material.Glass)
	water.Transparency = 0.2
	water.Reflectance = 0.3
	local glowDisk = Util.cyl(fo, "PoolGlow", 0.2, 22, CFrame.new(pc + Vector3.new(0, 3.75, 0)) * CFrame.Angles(0, 0, math.pi / 2), FAIRY, Enum.Material.Neon)
	glowDisk.Transparency = 0.5
	glowDisk.CanCollide = false
	-- çevredeki sütunlar ve ışık hüzmeleri
	for k = 0, 5 do
		local a = k / 6 * math.pi * 2
		local p = pc + Vector3.new(math.cos(a) * 27, 0, math.sin(a) * 27)
		Util.cyl(fo, "Column", FR.height, 3.4, CFrame.new(p + Vector3.new(0, FR.height / 2, 0)) * CFrame.Angles(0, 0, math.pi / 2), Color3.fromRGB(236, 230, 246), Enum.Material.Marble)
		local shaft = Util.part(fo, "LightShaft", Vector3.new(5, FR.height, 5), CFrame.new(pc + Vector3.new(math.cos(a) * 12, FR.height / 2, math.sin(a) * 12)) * CFrame.Angles(0.12 * math.cos(a), 0, 0.12 * math.sin(a)), Color3.fromRGB(255, 235, 250), Enum.Material.Neon)
		shaft.Transparency = 0.88
		shaft.CanCollide = false
		shaft.CastShadow = false
	end
	-- Büyük Peri: parlayan gövde, kanatlar, ışık ve parıltılar (DungeonService yavaşça süzdürür)
	local fairy = Instance.new("Model")
	fairy.Name = "GreatFairy"
	local fpos = pc + Vector3.new(0, 11, 0)
	local body = Util.ball(fairy, "Body", Vector3.new(2.6, 3.4, 2.6), CFrame.new(fpos), Color3.fromRGB(255, 220, 245), Enum.Material.Neon)
	body.CanCollide = false
	local halo = Util.ball(fairy, "Halo", Vector3.new(5, 5, 5), CFrame.new(fpos), FAIRY, Enum.Material.Neon)
	halo.Transparency = 0.8
	halo.CanCollide = false
	for _, sx in { -1, 1 } do
		for k, sz in { { 4.6, 3.2, 0.35 }, { 3.4, 2.2, -0.45 } } do
			local wing = Util.ball(fairy, "Wing", Vector3.new(sz[1], sz[2], 0.15), CFrame.new(fpos + Vector3.new(sx * (1.6 + sz[1] / 2.4), sz[3] * 3, 0.6)) * CFrame.Angles(0, 0, sx * (0.4 + k * 0.25)), Color3.fromRGB(200, 240, 255), Enum.Material.Neon)
			wing.Transparency = 0.45
			wing.CanCollide = false
		end
	end
	local sparkle = Instance.new("ParticleEmitter")
	sparkle.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	sparkle.Color = ColorSequence.new(FAIRY, Color3.fromRGB(200, 240, 255))
	sparkle.LightEmission = 1
	sparkle.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 0) })
	sparkle.Lifetime = NumberRange.new(1.5, 2.5)
	sparkle.Speed = NumberRange.new(1, 3)
	sparkle.SpreadAngle = Vector2.new(180, 180)
	sparkle.Rate = 24
	sparkle.Parent = body
	Util.light(body, 3, 40, FAIRY)
	fairy.PrimaryPart = body
	fairy.Parent = fo
	tag(body, "GreatFairy")
	-- çıkış (güney duvarı): doğrudan dışarı, mağara girişine
	portal(fo, CFrame.new(L(0, 0, FR.z1 - 2.6)) * CFrame.Angles(0, math.pi, 0), 9, 12, "Outside", "EXIT")
	marker(markers, "FountainSpawn", L(0, 4, FR.z1 - 15), 0)
end

-- =====================================================================================
-- Dışarıdaki giriş: kayalık adacık + mağara ağzı
-- =====================================================================================
local function column(x, z, radius, top, mat)
	Terrain:FillCylinder(CFrame.new(F.Origin.X + x, (top + BOTTOM) / 2, F.Origin.Z + z), top - BOTTOM, radius, mat)
end

function FrostCave.Terrain()
	local I = D.CaveIsland
	local H = I.height
	local y = -40
	while y < H - 0.5 do
		column(I.x, I.z, I.r + (H - y) * 1.2, y, if y < 1 then ICE else GLACIER)
		y += 2.5
		task.wait()
	end
	column(I.x, I.z, I.r, H, SNOW)
	-- kuzey yarısında kayalık tepe (mağaranın içi gibi görünür), ağız güneye bakar
	local rng = Random.new(3303)
	local hx, hz = I.x, I.z - 52
	Terrain:FillBall(Vector3.new(F.Origin.X + hx, H + 6, F.Origin.Z + hz), 52, ROCK)
	Terrain:FillBall(Vector3.new(F.Origin.X + hx - 30, H + 2, F.Origin.Z + hz + 6), 34, SLATE)
	Terrain:FillBall(Vector3.new(F.Origin.X + hx + 32, H + 2, F.Origin.Z + hz + 4), 32, SLATE)
	Terrain:FillBall(Vector3.new(F.Origin.X + hx, H + 34, F.Origin.Z + hz - 6), 34, SNOW)
	for _ = 1, 8 do
		local a = rng:NextNumber(0, math.pi * 2)
		Terrain:FillBall(Vector3.new(F.Origin.X + hx + math.cos(a) * 44, H + rng:NextNumber(10, 30), F.Origin.Z + hz + math.sin(a) * 38), rng:NextNumber(12, 20), if rng:NextNumber() < 0.5 then SNOW else GLACIER)
	end
	-- ağzın önü düz kalsın (tepeden taşan kayayı kes)
	Terrain:FillBlock(CFrame.new(F.Origin.X + I.x, H + 20, F.Origin.Z + I.z + 30), Vector3.new(60, 40, 50), Enum.Material.Air)
	column(I.x, I.z + 30, 26, H, SNOW)
end

function FrostCave.Entrance(root)
	local old = root:FindFirstChild("Entrance")
	if old then
		old:Destroy()
	end
	local m = Instance.new("Model")
	m.Name = "Entrance"
	m.Parent = root
	local markers = root:FindFirstChild("Markers")
	local I = D.CaveIsland
	local mz = I.z + 6 -- ağzın yeri (kayalığın güney yüzü)
	local gy = outGy(I.x, mz + 12)
	local cf = CFrame.new(OUT(I.x, gy, mz)) -- kemer güneye bakar
	-- büyük taş kemer
	for _, sx in { -1, 1 } do
		Util.part(m, "ArchPillar", Vector3.new(5, 20, 6), cf * CFrame.new(sx * 9, 9, 0) * CFrame.Angles(0, 0, sx * 0.08), WALL_DARK, Enum.Material.Slate)
	end
	Util.part(m, "ArchTop", Vector3.new(24, 5, 7), cf * CFrame.new(0, 20, 0), WALL_DARK, Enum.Material.Slate)
	Util.part(m, "ArchSnow", Vector3.new(24.5, 1.2, 7.5), cf * CFrame.new(0, 23, 0), SNOWCOL, Enum.Material.Snow)
	local mouth = Util.part(m, "CaveMouth", Vector3.new(13, 17, 1), cf * CFrame.new(0, 8.5, -1.5), Color3.fromRGB(14, 20, 34), Enum.Material.SmoothPlastic)
	mouth.CanCollide = true
	local glow = Util.part(m, "CaveGlow", Vector3.new(12, 16, 0.3), cf * CFrame.new(0, 8.5, -0.8), Color3.fromRGB(110, 190, 255), Enum.Material.Neon)
	glow.Transparency = 0.82
	glow.CanCollide = false
	Util.light(glow, 1.5, 24, Color3.fromRGB(120, 200, 255))
	tag(glow, "DungeonPortal", { Target = "Hall", Label = "ICE CAVE" })
	-- kemerin altından sarkan buz sarkıtları
	local rng = Random.new(4404)
	for k = -4, 4 do
		local h = rng:NextNumber(2, 5)
		local c = Util.part(m, "Icicle", Vector3.new(0.8, h, 0.8), cf * CFrame.new(k * 2.2, 17.5 - h / 2, 1.5) * CFrame.Angles(0, math.rad(45), 0), ICECOL, Enum.Material.Glass)
		c.Transparency = 0.25
		c.CanCollide = false
	end
	brazier(m, (cf * CFrame.new(-13, 0, 4)).Position)
	brazier(m, (cf * CFrame.new(13, 0, 4)).Position)
	-- tabela
	local post = (cf * CFrame.new(16, 0, 14)).Position
	Util.pole(m, "SignPost", post.X, post.Z, gy - 1, gy + 7, 0.7, WOOD, Enum.Material.Wood)
	local sign = Util.part(m, "Sign", Vector3.new(9, 2.6, 0.4), CFrame.new(post + Vector3.new(0, 6.6, 0)), WOOD, Enum.Material.WoodPlanks)
	Util.sign(sign, Enum.NormalId.Front, "❄ ICE CAVE ❄", Color3.fromRGB(200, 235, 255))
	Util.sign(sign, Enum.NormalId.Back, "A fairy is trapped inside...", Color3.fromRGB(255, 210, 240))
	-- dışarı çıkınca doğulan yer
	marker(markers, "OutsideSpawn", OUT(I.x, gy + 1, mz + 14), 180)
end

function FrostCave.Build(stage)
	D = cfg("Dungeon")
	F = cfg("Frost")
	local all = stage == nil
	if all or stage == "terrain" then
		FrostCave.Terrain()
	end
	local root = Workspace:FindFirstChild("FrostCave")
	if not root then
		root = Instance.new("Model")
		root.Name = "FrostCave"
		root.Parent = Workspace
	end
	if all or stage == "props" then
		local mk = root:FindFirstChild("Markers")
		if mk then
			mk:Destroy()
		end
		mk = Instance.new("Folder")
		mk.Name = "Markers"
		mk.Parent = root
		FrostCave.Entrance(root)
		FrostCave.Dungeon(root)
	end
	print("[MapBuilder] Buz Mağarası kuruldu:", stage or "hepsi")
end

return FrostCave
