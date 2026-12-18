--!nonstrict
-- Ada 1 köy meydanı süsleri: pusula yıldızlı taş zemin, çeşme (Meshy şablonu), çiçeklikler,
-- banklar, ışık zincirleri, fıçı/sandık. Structures.Plaza çağırır (zemin boyama + yollar orada).
local ServerStorage = game:GetService("ServerStorage")
local Util = require(script.Parent.Util)
local Decor = require(script.Parent.Decor)
local Props = require(script.Parent.Props)

local Square = {}

local v3 = Vector3.new
local STONE_D = Color3.fromRGB(118, 98, 82) -- koyu taş (yıldız gölge yarısı, halkalar)
local STONE_L = Color3.fromRGB(184, 160, 128) -- açık taş (yıldız ışık yarısı)
local WALL = Color3.fromRGB(150, 146, 138)
local CAP = Color3.fromRGB(176, 170, 160)
local SOIL = Color3.fromRGB(84, 60, 40)
local WOOD = Color3.fromRGB(122, 84, 52)
local DARKW = Color3.fromRGB(86, 58, 38)
local IRON = Color3.fromRGB(52, 52, 56)
local CLAY = Color3.fromRGB(176, 96, 62)
local BULB = Color3.fromRGB(255, 214, 140)
local WARM = Color3.fromRGB(255, 196, 120)
local BOARD_ANGLES = { 225, 45 } -- Top Fishers (LeaderboardService) ve haber panosu (Config/News.Angle), derece
local FOUNTAIN_D = 30 -- çeşme çapı (stud)

-- yolların çıkış açıları (derece; 0 = +X/doğu, 90 = +Z/güney). Yataklar bunların arasında.
local BEDS = { { 11, 79 }, { 101, 123 }, { 146, 169 }, { 219, 259 }, { 281, 349 } } -- 135° = Rod shop yolu
-- ışık zinciri direkleri (yatak uçları + batıdaki yollar arası)
local POSTS = { 13, 77, 103, 121, 148, 167, 194, 257, 283, 315, 347 }

local function polar(c, deg, r, y)
	local a = math.rad(deg)
	return v3(c.X + math.cos(a) * r, y or c.Y, c.Z + math.sin(a) * r)
end

local function deco(p)
	p.CanCollide = false
	p.CastShadow = false
	return p
end

-- Düz yatan dik üçgen (WedgePart): köşe B, bir kenar u yönünde L, diğer kenar p yönünde w
local function flatTri(parent, B, u, p, L, w, y, color)
	local X = v3(0, 1, 0)
	local Y = p
	local Z = X:Cross(Y)
	if Z:Dot(u) > 0 then
		X = -X
		Z = X:Cross(Y)
	end
	local pos = B + p * (w / 2) + u * (L / 2)
	local cf = CFrame.fromMatrix(v3(pos.X, y, pos.Z), X, Y, Z)
	return deco(Util.wedge(parent, "StarTri", v3(0.12, w, L), cf, color, Enum.Material.Slate))
end

-- 8 köşeli pusula yıldızı: ana yönler uzun, çaprazlar kısa; her kol iki renkli (kabartma etkisi)
local function compass(f, c, y)
	for i = 0, 7 do
		local a = math.rad(i * 45 - 90) -- 0. kol kuzey (-Z)
		local u = v3(math.cos(a), 0, math.sin(a))
		local p = v3(u.Z, 0, -u.X)
		local main = i % 2 == 0
		local r0 = FOUNTAIN_D / 2 + 0.5
		local len = main and 30 or 22
		local w = main and 4.6 or 3.2
		local B = v3(c.X, 0, c.Z) + u * r0
		flatTri(f, B, u, p, len - r0, w, y, STONE_L)
		flatTri(f, B, u, -p, len - r0, w, y + 0.005, STONE_D)
	end
end

local function ringBand(f, c, r, width, y, color, segs)
	segs = segs or 56
	for i = 0, segs - 1 do
		local p0 = polar(c, i / segs * 360, r, y)
		local p1 = polar(c, (i + 1) / segs * 360, r, y)
		deco(Util.beam(f, "Ring", p0, p1, width, 0.12, color, Enum.Material.Slate))
	end
end

-- Alçak taş duvarlı, topraklı yükseltilmiş çiçeklik (yay şeklinde)
local function bed(f, c, a0, a1, r0, r1, rng)
	local m = Instance.new("Model")
	m.Name = "FlowerBed"
	local H = 1.8
	local step = 4
	local n = math.max(2, math.ceil((a1 - a0) / step))
	local da = (a1 - a0) / n
	for i = 0, n - 1 do
		local aa, ab = a0 + i * da, a0 + (i + 1) * da
		for _, r in { r0, r1 } do
			local pa, pb = polar(c, aa, r, c.Y), polar(c, ab, r, c.Y)
			local mid = (pa + pb) / 2
			local len = (pb - pa).Magnitude + 0.6
			local cf = CFrame.lookAt(mid, mid + (pb - pa))
			Util.part(m, "Wall", v3(1, H, len), cf * CFrame.new(0, H / 2, 0), WALL, Enum.Material.Cobblestone)
			deco(Util.part(m, "Cap", v3(1.3, 0.3, len), cf * CFrame.new(0, H + 0.15, 0), CAP, Enum.Material.Slate))
		end
		-- toprak (iki duvar arası)
		local pm0, pm1 = polar(c, aa, (r0 + r1) / 2, c.Y), polar(c, ab, (r0 + r1) / 2, c.Y)
		local mid = (pm0 + pm1) / 2
		local cf = CFrame.lookAt(mid, mid + (pm1 - pm0))
		deco(Util.part(m, "Soil", v3(r1 - r0, 0.4, (pm1 - pm0).Magnitude + 0.6), cf * CFrame.new(0, H - 0.25, 0), SOIL, Enum.Material.Ground))
	end
	for _, aa in { a0, a1 } do
		local pa, pb = polar(c, aa, r0, c.Y), polar(c, aa, r1, c.Y)
		local mid = (pa + pb) / 2
		local cf = CFrame.lookAt(mid, mid + (pb - pa))
		Util.part(m, "WallEnd", v3(1, H, (pb - pa).Magnitude + 1), cf * CFrame.new(0, H / 2, 0), WALL, Enum.Material.Cobblestone)
		deco(Util.part(m, "Cap", v3(1.3, 0.3, (pb - pa).Magnitude + 1.3), cf * CFrame.new(0, H + 0.15, 0), CAP, Enum.Material.Slate))
	end
	-- bitkiler: ortada palmiye, aralarda eğrelti/çalı/çiçek
	local rm = (r0 + r1) / 2
	local top = c.Y + H - 0.05
	local span = a1 - a0
	local mid = (a0 + a1) / 2
	local nearBoard = false
	for _, b in BOARD_ANGLES do
		if math.abs(mid - b) < 15 then
			nearBoard = true -- panonun arkasına palmiye koyma (yaprakları panodan geçiyor)
		end
	end
	if span > 50 and not nearBoard then
		Decor.palm(m, polar(c, mid, rm + 0.8, top), rng)
	end
	local k = 0
	for a = a0 + 4, a1 - 4, 5 do
		k += 1
		local pos = polar(c, a + rng:NextNumber(-1, 1), rm + rng:NextNumber(-0.8, 0.8), top)
		if k % 3 == 0 then
			Decor.bush(m, pos, rng)
		elseif k % 3 == 1 then
			Decor.fern(m, pos, rng)
		end
		Decor.flowers(m, pos, rng)
	end
	m.Parent = f
	return m
end

-- Ahşap bank (cf: oturan kişinin baktığı yön = -Z)
local function bench(f, cf)
	local m = Instance.new("Model")
	m.Name = "Bench"
	for i = 0, 2 do
		Util.part(m, "Seat", v3(6, 0.25, 0.55), cf * CFrame.new(0, 1.7, -0.7 + i * 0.62), WOOD, Enum.Material.Wood)
	end
	for i = 0, 1 do
		deco(Util.part(m, "Back", v3(6, 0.5, 0.2), cf * CFrame.new(0, 2.6 + i * 0.75, 0.95) * CFrame.Angles(math.rad(-12), 0, 0), WOOD, Enum.Material.Wood))
	end
	for _, sx in { -2.6, 2.6 } do
		deco(Util.part(m, "Leg", v3(0.25, 1.6, 1.6), cf * CFrame.new(sx, 0.8, 0), IRON, Enum.Material.Metal))
		deco(Util.part(m, "BackLeg", v3(0.25, 2.2, 0.25), cf * CFrame.new(sx, 2.6, 1.05) * CFrame.Angles(math.rad(-12), 0, 0), IRON, Enum.Material.Metal))
		deco(Util.part(m, "Arm", v3(0.3, 0.2, 1.7), cf * CFrame.new(sx, 2.35, 0.05), DARKW, Enum.Material.Wood))
	end
	m.Parent = f
	return m
end

-- Kil saksı + bitki
local function pot(f, pos, rng)
	local m = Instance.new("Model")
	m.Name = "Pot"
	Util.cyl(m, "Pot", 1.6, 2, CFrame.new(pos + v3(0, 0.8, 0)) * CFrame.Angles(0, 0, math.pi / 2), CLAY, Enum.Material.Plastic)
	deco(Util.cyl(m, "Rim", 0.3, 2.3, CFrame.new(pos + v3(0, 1.6, 0)) * CFrame.Angles(0, 0, math.pi / 2), CLAY, Enum.Material.Plastic))
	deco(Util.cyl(m, "Soil", 0.1, 1.8, CFrame.new(pos + v3(0, 1.62, 0)) * CFrame.Angles(0, 0, math.pi / 2), SOIL, Enum.Material.Ground))
	if rng:NextNumber() < 0.5 then
		Decor.fern(m, pos + v3(0, 1.6, 0), rng)
	else
		Decor.bush(m, pos + v3(0, 1.4, 0), rng)
	end
	Decor.flowers(m, pos + v3(0, 1.65, 0), rng)
	m.Parent = f
	return m
end

-- Ahşap direk + üstte loş fener
local function post(f, pos, H)
	local m = Instance.new("Model")
	m.Name = "LightPost"
	Util.part(m, "Post", v3(0.8, H, 0.8), CFrame.new(pos + v3(0, H / 2, 0)), DARKW, Enum.Material.Wood)
	deco(Util.part(m, "Top", v3(1.1, 0.4, 1.1), CFrame.new(pos + v3(0, H + 0.2, 0)), DARKW, Enum.Material.Wood))
	local glow = deco(Util.ball(m, "Glow", v3(0.8, 0.8, 0.8), CFrame.new(pos + v3(0, H + 0.7, 0)), BULB, Enum.Material.Neon))
	Util.light(glow, 0.7, 16, WARM)
	m.Parent = f
	return pos + v3(0, H + 0.1, 0)
end

-- Sarkan ampul zinciri (iki direk arası, parabolik sarkma)
local function chain(f, a, b, sag)
	local m = Instance.new("Model")
	m.Name = "StringLights"
	local len = (b - a).Magnitude
	local segs = math.max(4, math.floor(len / 2.4))
	local function at(t)
		return a:Lerp(b, t) - v3(0, sag * 4 * t * (1 - t), 0)
	end
	local prev = a
	for i = 1, segs do
		local t = i / segs
		local p = at(t)
		deco(Util.rod(m, "Wire", prev, p, 0.08, Color3.fromRGB(40, 36, 32), Enum.Material.SmoothPlastic))
		if i < segs then
			deco(Util.ball(m, "Bulb", v3(0.45, 0.6, 0.45), CFrame.new(p - v3(0, 0.35, 0)), BULB, Enum.Material.Neon))
		end
		prev = p
	end
	m.Parent = f
end

-- Çeşme: ServerStorage.PlazaFountain (Meshy "Mariner's Tribute", tek MeshPart) varsa onu yerleştir.
-- Ölçüler modelin orijinal 100 stud genişliğine göre ölçüldü (k = yeni genişlik / 100).
local function meshFountain(f, c)
	local tpl = ServerStorage:FindFirstChild("PlazaFountain")
	if not tpl then
		return false
	end
	local m = tpl:Clone()
	m.Name = "Fountain"
	local size = m:GetExtentsSize()
	local s = FOUNTAIN_D / math.max(size.X, size.Z)
	if math.abs(s - 1) > 0.01 then
		m:ScaleTo(m:GetScale() * s)
	end
	local cf, ext = m:GetBoundingBox()
	local bottom = cf.Position.Y - ext.Y / 2
	m:PivotTo(m:GetPivot() + (v3(c.X, c.Y - 0.1, c.Z) - v3(cf.Position.X, bottom, cf.Position.Z)))
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
		end
	end
	m.Parent = f
	local k = ext.X / 100
	local base = c.Y - 0.1
	local up = CFrame.Angles(0, 0, math.pi / 2)
	-- su: alt havuz, orta kat, üst kase
	for _, w in { { 6, 88 }, { 16.3, 44 }, { 27.6, 28 } } do
		local p = Util.cyl(m, "Water", 0.25, w[2] * k, CFrame.new(c.X, base + w[1] * k, c.Z) * up, Color3.fromRGB(86, 170, 190), Enum.Material.Glass)
		p.Transparency = 0.45
		deco(p)
	end
	-- kenardaki 8 fenerin içi boş: loş, sıcak ışık
	for i = 0, 7 do
		local a = math.rad(i * 45)
		local pos = v3(c.X + math.cos(a) * 48 * k, base + 12.3 * k, c.Z + math.sin(a) * 48 * k)
		local glow = deco(Util.part(m, "LanternGlow", v3(2, 2.6, 2) * k, CFrame.new(pos), BULB, Enum.Material.Neon))
		glow.Transparency = 0.2
		Util.light(glow, 0.6, 10, WARM)
	end
	return m
end

-- Eski parça çeşme (Meshy modeli gelene kadar)
local function partFountain(f, c)
	local STONE2 = Color3.fromRGB(196, 190, 178)
	local fc = CFrame.new(c)
	local up = CFrame.Angles(0, 0, math.pi / 2)
	Util.cyl(f, "Basin", 2.2, 18, fc * CFrame.new(0, 1.1, 0) * up, Color3.fromRGB(150, 146, 140), Enum.Material.Cobblestone)
	Util.cyl(f, "BasinRim", 0.5, 18.6, fc * CFrame.new(0, 2.3, 0) * up, STONE2, Enum.Material.Marble)
	local water = Util.cyl(f, "Water", 0.4, 15.4, fc * CFrame.new(0, 2.15, 0) * up, Color3.fromRGB(60, 150, 200), Enum.Material.Glass)
	water.Transparency = 0.25
	water.CanCollide = false
	Util.cyl(f, "Column", 5, 2.4, fc * CFrame.new(0, 4.6, 0) * up, STONE2, Enum.Material.Marble)
	Util.cyl(f, "Bowl", 0.8, 7, fc * CFrame.new(0, 7.3, 0) * up, Color3.fromRGB(150, 146, 140), Enum.Material.Cobblestone)
	local top = Util.cyl(f, "BowlWater", 0.3, 6, fc * CFrame.new(0, 7.75, 0) * up, Color3.fromRGB(60, 150, 200), Enum.Material.Glass)
	top.Transparency = 0.25
	Util.light(top, 0.5, 18, Color3.fromRGB(200, 230, 255))
end

function Square.Decorate(f, cfg)
	local P = cfg.Plaza
	local g = Util.groundY(P.x, P.z) or cfg.GrassY
	local c = v3(P.x, g, P.z)
	local rng = Random.new(cfg.Seed + 401)

	-- sıcak renkli arnavut kaldırımı zemin (arazi Slate'i soğuk/gri görünüyor)
	local floor = Util.cyl(f, "Floor", 0.8, P.radius * 2, CFrame.new(c.X, g - 0.32, c.Z) * CFrame.Angles(0, 0, math.pi / 2), Color3.fromRGB(170, 158, 140), Enum.Material.Cobblestone)
	floor.CastShadow = false
	-- zemin işlemesi
	compass(f, c, g + 0.16)
	ringBand(f, c, 31.2, 1.4, g + 0.14, STONE_D)
	ringBand(f, c, FOUNTAIN_D / 2 + 0.8, 1.2, g + 0.14, STONE_D, 40)

	-- çeşme
	if not meshFountain(f, c) then
		partFountain(f, c)
	end

	-- çiçeklikler
	for _, b in BEDS do
		bed(f, c, b[1], b[2], 33, 39, rng)
	end

	-- ışık zinciri direkleri + zincirler
	local tops = {}
	for i, a in POSTS do
		local inBed = false
		for _, b in BEDS do
			if a >= b[1] and a <= b[2] then
				inBed = true
			end
		end
		local base = polar(c, a, inBed and 36 or 36.5, inBed and g + 1.75 or g)
		tops[i] = post(f, base, inBed and 8.5 or 10.2)
	end
	for i = 1, #tops do
		local j = i % #tops + 1
		-- panoların önünden ampul geçmesin
		local a0, a1 = POSTS[i], POSTS[j]
		local blocked = false
		for _, b in BOARD_ANGLES do
			if a0 < b and a1 > b then
				blocked = true
			end
		end
		if not blocked then
			chain(f, tops[i], tops[j], 1.6)
		end
	end

	-- banklar: yatakların önünde, çeşmeye bakar
	for _, b in BEDS do
		local mid = (b[1] + b[2]) / 2
		local span = b[2] - b[1]
		local list = span > 50 and { mid - 14, mid + 14 } or { mid }
		for _, a in list do
			local p = polar(c, a, 30.2, g)
			bench(f, CFrame.lookAt(p, v3(c.X, g, c.Z)))
			-- bankın yanında saksı
			pot(f, polar(c, a + 7.5, 30.8, g), rng)
		end
	end

	-- yatak uçlarında fıçı, halat, sandık (yolu kapatmadan)
	for i, b in BEDS do
		local p1 = polar(c, b[1] + 3.5, 30.6, g)
		local p2 = polar(c, b[2] - 3.5, 30.6, g)
		Props.barrel(f, CFrame.lookAt(p1, c), rng)
		Props.coil(f, CFrame.new(polar(c, b[1] + 7, 31.4, g)))
		if i % 2 == 1 then
			Props.crateStack(f, CFrame.lookAt(p2, c), rng, 2)
		else
			Props.barrel(f, CFrame.lookAt(p2, c), rng)
			pot(f, polar(c, b[2] - 7, 31, g), rng)
		end
	end
	return c
end

-- Old Finn'i (yeni model) meydanın içine, spawn'a bakacak şekilde taşı
function Square.PlaceFinn(cfg)
	local m = workspace:FindFirstChild("OldFisherman")
	if not m then
		return
	end
	local P = cfg.Plaza
	local g = Util.groundY(P.x, P.z) or cfg.GrassY
	local target = polar(v3(P.x, g, P.z), 58, 23, g)
	local spawnPos = v3(P.x, g, P.z + 20)
	local cf, ext = m:GetBoundingBox()
	local footY = cf.Position.Y - ext.Y / 2
	local pivot = m:GetPivot()
	local dy = pivot.Position.Y - footY -- pivot ile ayak arası
	local at = v3(target.X, g + dy, target.Z)
	m:PivotTo(CFrame.lookAt(at, v3(spawnPos.X, at.Y, spawnPos.Z)))
end

return Square
