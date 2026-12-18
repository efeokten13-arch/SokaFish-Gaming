--!nonstrict
-- 2. ve 3. tekne tasarımları (Ege, Ara 2026): kalas kalas kurulmuş ahşap gövde.
--   Skiff  (id "Kayak") : küçük ahşap balıkçı teknesi, kıçta dümen kutusu
--   Sloop  (id "Sloop") : mavi gövdeli, tek direkli yelkenli
-- Fizik BoatModels'teki gibi: görünmez "Hull" (yüzdürme/çarpışma) + üstünde görünür parçalar.
-- Her builder (m, seat) alır, (hull, { {part, yerelCFrame}, ... }) döndürür. Tekne -Z'ye bakar.

local Designs = {}

local DARK = Color3.fromRGB(78, 52, 34)
local IRON = Color3.fromRGB(56, 56, 60)
local ROPE = Color3.fromRGB(196, 172, 122)
local LAMP = Color3.fromRGB(255, 210, 130)

local function part(m, name, size, color, mat, shape)
	local p = Instance.new(shape == "wedge" and "WedgePart" or "Part")
	p.Name = name
	if shape == "cyl" then
		p.Shape = Enum.PartType.Cylinder
	elseif shape == "ball" then
		p.Shape = Enum.PartType.Ball
	end
	p.Size = size
	p.Color = color
	p.Material = mat or Enum.Material.Wood
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CanCollide = false
	p.CanTouch = false
	p.Parent = m
	return p
end

-- iki nokta arasında kalas (yerel uzayda): uzunluk boyunca Z
local function between(a: Vector3, b: Vector3)
	local mid = (a + b) / 2
	return CFrame.lookAt(mid, b), (b - a).Magnitude
end

-- Kalaslı gövde. o = { len, width, rows, rowH, y0, flare, colors, stripeRow, stripeColor, bowLift }
-- hw(t): t=0 pruva (-Z), t=1 kıç (+Z)
local function plankHull(m, list, o)
	local L, W = o.len, o.width
	local function hw(t)
		local front = math.sin(math.min(1, t / 0.42) * math.pi / 2) -- sivri pruva
		local back = if t > 0.86 then 1 - (t - 0.86) * 1.3 else 1 -- kıçta hafif daralma
		return W / 2 * front * back
	end
	local N = o.segments or 14
	for r = 0, o.rows - 1 do
		local y = o.y0 + r * o.rowH
		local flare = 0.8 + (o.flare or 0.1) * r
		local col = o.colors[(r % #o.colors) + 1]
		if o.stripeRow == r then
			col = o.stripeColor
		end
		for side = -1, 1, 2 do
			for i = 0, N - 1 do
				local t0, t1 = i / N, (i + 1) / N
				local lift0 = (o.bowLift or 0) * (1 - math.min(1, t0 / 0.3)) ^ 2
				local lift1 = (o.bowLift or 0) * (1 - math.min(1, t1 / 0.3)) ^ 2
				local a = Vector3.new(side * math.max(0.05, hw(t0) * flare), y + lift0 * (r + 1) / o.rows, -L / 2 + t0 * L)
				local b = Vector3.new(side * math.max(0.05, hw(t1) * flare), y + lift1 * (r + 1) / o.rows, -L / 2 + t1 * L)
				local cf, len = between(a, b)
				local p = part(m, "Plank", Vector3.new(0.3, o.rowH + 0.08, len + 0.15), col, Enum.Material.WoodPlanks)
				table.insert(list, { p, cf })
			end
		end
	end
	-- kıç aynası (transom)
	local topY = o.y0 + (o.rows - 0.5) * o.rowH
	local tw = hw(1) * (0.8 + (o.flare or 0.1) * (o.rows - 1)) * 2
	table.insert(list, { part(m, "Transom", Vector3.new(tw, o.rows * o.rowH, 0.35), o.colors[1], Enum.Material.WoodPlanks), CFrame.new(0, (o.y0 + topY) / 2, L / 2 + 0.05) })
	-- küpeşte (koyu kenar kalası)
	local capY = o.y0 + o.rows * o.rowH - o.rowH / 2 + 0.12
	for side = -1, 1, 2 do
		for i = 0, N - 1 do
			local t0, t1 = i / N, (i + 1) / N
			local f = 0.8 + (o.flare or 0.1) * (o.rows - 1)
			local lift0 = (o.bowLift or 0) * (1 - math.min(1, t0 / 0.3)) ^ 2
			local lift1 = (o.bowLift or 0) * (1 - math.min(1, t1 / 0.3)) ^ 2
			local a = Vector3.new(side * hw(t0) * f, capY + lift0, -L / 2 + t0 * L)
			local b = Vector3.new(side * hw(t1) * f, capY + lift1, -L / 2 + t1 * L)
			local cf, len = between(a, b)
			table.insert(list, { part(m, "Gunwale", Vector3.new(0.5, 0.25, len + 0.15), o.capColor or DARK, Enum.Material.Wood), cf })
		end
	end
	-- omurga + pruva direği
	table.insert(list, { part(m, "Keel", Vector3.new(0.45, 0.45, L * 0.92), DARK), CFrame.new(0, o.y0 - o.rowH / 2, 0.2) })
	local stemTop = Vector3.new(0, capY + (o.bowLift or 0) + 0.5, -L / 2 - 0.25)
	local stemBot = Vector3.new(0, o.y0 - o.rowH / 2, -L / 2 + 0.6)
	local cf, len = between(stemBot, stemTop)
	table.insert(list, { part(m, "Stem", Vector3.new(0.45, 0.45, len), DARK), cf })
	return hw, capY
end

-- Görünür döşeme: gövdenin daralmasını takip eden kalaslar (çarpışma ayrı, görünmez parçada)
local function slatFloor(m, list, hw, L, y, z0, z1, f, color)
	local step = 1
	local z = z0
	while z < z1 - 0.01 do
		local zc = z + step / 2
		local w = hw((zc + L / 2) / L) * f * 2 - 0.35
		if w > 0.4 then
			table.insert(list, { part(m, "FloorSlat", Vector3.new(w, 0.3, step + 0.02), color, Enum.Material.WoodPlanks), CFrame.new(0, y, zc) })
		end
		z += step
	end
end

local function lantern(m, list, pos)
	local cap = part(m, "LanternCap", Vector3.new(0.6, 0.15, 0.6), IRON, Enum.Material.Metal)
	table.insert(list, { cap, CFrame.new(pos + Vector3.new(0, 0.45, 0)) })
	local glass = part(m, "LanternGlass", Vector3.new(0.45, 0.65, 0.45), LAMP, Enum.Material.Neon)
	glass.Transparency = 0.15
	local l = Instance.new("PointLight")
	l.Brightness = 0.8
	l.Range = 14
	l.Color = Color3.fromRGB(255, 196, 120)
	l.Parent = glass
	table.insert(list, { glass, CFrame.new(pos) })
	table.insert(list, { part(m, "LanternBase", Vector3.new(0.6, 0.12, 0.6), IRON, Enum.Material.Metal), CFrame.new(pos - Vector3.new(0, 0.38, 0)) })
end

local function crate(m, list, cf, s)
	s = s or 1.4
	table.insert(list, { part(m, "Crate", Vector3.new(s, s * 0.75, s), Color3.fromRGB(160, 112, 66), Enum.Material.WoodPlanks), cf })
	for _, x in { -1, 1 } do
		table.insert(list, { part(m, "CrateSlat", Vector3.new(0.12, s * 0.78, s * 1.02), DARK), cf * CFrame.new(x * s / 2, 0, 0) })
	end
end

local function barrel(m, list, cf)
	table.insert(list, { part(m, "Barrel", Vector3.new(1.8, 1.4, 1.4), Color3.fromRGB(140, 92, 54), Enum.Material.Wood, "cyl"), cf * CFrame.Angles(0, 0, math.pi / 2) })
	for _, y in { -0.6, 0.6 } do
		table.insert(list, { part(m, "Hoop", Vector3.new(0.12, 1.5, 1.5), IRON, Enum.Material.Metal, "cyl"), cf * CFrame.new(0, y, 0) * CFrame.Angles(0, 0, math.pi / 2) })
	end
end

local function coil(m, list, cf)
	for k = 0, 2 do
		table.insert(list, { part(m, "Rope", Vector3.new(0.22, 1.5 - k * 0.3, 1.5 - k * 0.3), ROPE, Enum.Material.Fabric, "cyl"), cf * CFrame.new(0, 0.12 + k * 0.2, 0) * CFrame.Angles(0, 0, math.pi / 2) })
	end
end

local function rod(m, list, base: Vector3, tip: Vector3)
	local cf, len = between(base, tip)
	table.insert(list, { part(m, "Rod", Vector3.new(0.14, 0.14, len), Color3.fromRGB(60, 40, 28)), cf })
	table.insert(list, { part(m, "Reel", Vector3.new(0.2, 0.45, 0.45), IRON, Enum.Material.Metal, "cyl"), cf * CFrame.new(0, -0.15, len / 2 - 0.9) })
end

------------------------------------------------------------------------------------------
-- 2. tekne: Fishing Skiff
------------------------------------------------------------------------------------------
function Designs.Skiff(m, seat)
	local hull = part(m, "Hull", Vector3.new(7, 1.6, 18), Color3.fromRGB(150, 102, 62), Enum.Material.WoodPlanks)
	hull.Transparency = 1
	hull.CanCollide = true
	local list = {}
	local OAK = { Color3.fromRGB(176, 124, 74), Color3.fromRGB(160, 110, 64), Color3.fromRGB(184, 132, 80) }
	local L = 18
	local hw, capY = plankHull(m, list, {
		len = L, width = 6.8, rows = 3, rowH = 0.8, y0 = -0.7, flare = 0.1,
		colors = OAK, stripeRow = 2, stripeColor = Color3.fromRGB(150, 46, 40), bowLift = 0.9,
	})
	-- güverte: üstünde yürünen yüzey görünmez gövdenin üstü (y 0.8); görünür kalaslar onun hizasında
	slatFloor(m, list, hw, L, 0.66, -7, 8.6, 0.95, Color3.fromRGB(196, 150, 100))
	-- sıralar
	for _, z in { -3.2, 1.6 } do
		local t = (z + L / 2) / L
		table.insert(list, { part(m, "Bench", Vector3.new(hw(t) * 2 * 0.96, 0.3, 1.1), DARK), CFrame.new(0, 1.2, z) })
	end
	-- kıçta dümen kutusu + küçük dümen
	table.insert(list, { part(m, "HelmBox", Vector3.new(1.6, 0.9, 1.1), Color3.fromRGB(140, 96, 58), Enum.Material.WoodPlanks), CFrame.new(0, 1.25, 5.4) })
	table.insert(list, { part(m, "HelmTop", Vector3.new(1.8, 0.15, 1.3), DARK), CFrame.new(0, 1.75, 5.4) })
	table.insert(list, { part(m, "Wheel", Vector3.new(0.18, 1.3, 1.3), DARK, Enum.Material.Wood, "cyl"), CFrame.new(0, 2.1, 5.95) * CFrame.Angles(0, math.pi / 2, 0) })
	table.insert(list, { part(m, "WheelHub", Vector3.new(0.3, 0.3, 0.3), IRON, Enum.Material.Metal, "cyl"), CFrame.new(0, 2.1, 6.05) * CFrame.Angles(0, math.pi / 2, 0) })
	local st = seat(m, Vector3.new(2, 0.4, 1.6), DARK)
	table.insert(list, { st, CFrame.new(0, 1.0, 7.2) })
	-- yan olta tutucuları
	for _, sx in { -1, 1 } do
		local t = (6.5 + L / 2) / L
		local base = Vector3.new(sx * hw(t) * 0.95, capY, 6.5)
		rod(m, list, base, base + Vector3.new(sx * 1.2, 4.2, 2.6))
	end
	-- pruvada balık kasası, ortada halat, pruva direğinde fener
	crate(m, list, CFrame.new(0.6, 1.36, -5.4) * CFrame.Angles(0, 0.2, 0), 1.5)
	coil(m, list, CFrame.new(-1.6, 0.8, -0.6))
	local poleBase = Vector3.new(0, capY, -L / 2 + 1.8)
	table.insert(list, { part(m, "LampPole", Vector3.new(0.22, 2.4, 0.22), DARK), CFrame.new(poleBase + Vector3.new(0, 1.2, 0)) })
	table.insert(list, { part(m, "LampArm", Vector3.new(0.18, 0.18, 0.9), DARK), CFrame.new(poleBase + Vector3.new(0, 2.35, -0.35)) })
	lantern(m, list, poleBase + Vector3.new(0, 1.75, -0.75))
	return hull, list
end

------------------------------------------------------------------------------------------
-- 3. tekne: Sloop (tek direkli yelkenli)
------------------------------------------------------------------------------------------
function Designs.Sloop(m, seat)
	local hull = part(m, "Hull", Vector3.new(9.5, 1.4, 27), Color3.fromRGB(40, 70, 130), Enum.Material.WoodPlanks)
	hull.Transparency = 1
	hull.CanCollide = true
	local list = {}
	local BLUE = { Color3.fromRGB(36, 70, 132), Color3.fromRGB(32, 62, 120) }
	local L = 27
	local hw, capY = plankHull(m, list, {
		len = L, width = 9.4, rows = 4, rowH = 0.85, y0 = -1.1, flare = 0.08,
		colors = BLUE, stripeRow = 2, stripeColor = Color3.fromRGB(236, 232, 220), bowLift = 1.3,
		capColor = Color3.fromRGB(120, 82, 50), segments = 16,
	})
	-- ana güverte
	local deck = part(m, "Deck", Vector3.new(7.4, 0.35, 20), Color3.fromRGB(196, 150, 100), Enum.Material.WoodPlanks)
	deck.CanCollide = true
	deck.Transparency = 1
	table.insert(list, { deck, CFrame.new(0, 0.55, -0.5) })
	slatFloor(m, list, hw, L, 0.55, -11, 9.5, 0.96, Color3.fromRGB(196, 150, 100))
	-- yandaki altın balık amblemi
	for _, sx in { -1, 1 } do
		local t = (-4 + L / 2) / L
		local x = sx * (hw(t) * (0.8 + 0.08 * 2) + 0.2)
		table.insert(list, { part(m, "Emblem", Vector3.new(0.15, 0.8, 2), Color3.fromRGB(230, 180, 60), Enum.Material.Metal, "ball"), CFrame.new(x, 0.95, -4) })
		table.insert(list, { part(m, "EmblemTail", Vector3.new(0.15, 0.9, 0.9), Color3.fromRGB(230, 180, 60), Enum.Material.Metal, "wedge"), CFrame.new(x, 0.95, -2.7) * CFrame.Angles(0, math.pi, 0) })
	end
	-- kıçta yükseltilmiş güverte + kamara kapısı
	local qd = part(m, "QuarterDeck", Vector3.new(7.6, 0.4, 6), Color3.fromRGB(186, 140, 92), Enum.Material.WoodPlanks)
	qd.CanCollide = true
	table.insert(list, { qd, CFrame.new(0, 2.15, 10.2) })
	table.insert(list, { part(m, "QDWall", Vector3.new(7.4, 1.6, 0.35), Color3.fromRGB(120, 82, 50), Enum.Material.WoodPlanks), CFrame.new(0, 1.35, 7.25) })
	table.insert(list, { part(m, "CabinDoor", Vector3.new(1.4, 1.35, 0.12), DARK, Enum.Material.Wood), CFrame.new(0, 1.3, 7.04) })
	table.insert(list, { part(m, "DoorKnob", Vector3.new(0.15, 0.15, 0.15), Color3.fromRGB(230, 180, 60), Enum.Material.Metal, "ball"), CFrame.new(0.45, 1.3, 6.96) })
	for _, sx in { -1, 1 } do
		table.insert(list, { part(m, "QDRail", Vector3.new(0.25, 0.9, 6), Color3.fromRGB(120, 82, 50)), CFrame.new(sx * 3.55, 2.8, 10.2) })
	end
	-- dümen
	table.insert(list, { part(m, "WheelPost", Vector3.new(0.4, 1.6, 0.4), DARK), CFrame.new(0, 3.1, 9.6) })
	table.insert(list, { part(m, "Wheel", Vector3.new(0.2, 2.2, 2.2), DARK, Enum.Material.Wood, "cyl"), CFrame.new(0, 3.9, 9.85) * CFrame.Angles(0, math.pi / 2, 0) })
	for k = 0, 3 do
		table.insert(list, { part(m, "Spoke", Vector3.new(0.12, 2.8, 0.12), DARK), CFrame.new(0, 3.9, 9.85) * CFrame.Angles(0, 0, k * math.pi / 4) })
	end
	local st = seat(m, Vector3.new(2.2, 0.4, 1.8), DARK)
	table.insert(list, { st, CFrame.new(0, 2.5, 11.4) })
	-- direk, bumba, yelkenler
	local mastZ = -3
	local mastH = 20
	table.insert(list, { part(m, "Mast", Vector3.new(mastH, 0.7, 0.7), DARK, Enum.Material.Wood, "cyl"), CFrame.new(0, 0.7 + mastH / 2, mastZ) * CFrame.Angles(0, 0, math.pi / 2) })
	table.insert(list, { part(m, "Boom", Vector3.new(0.45, 0.45, 9.5), DARK), CFrame.new(0, 3.6, mastZ + 4.8) })
	local SAIL = Color3.fromRGB(242, 234, 212)
	-- ana yelken: direk boyunca dik kenar, bumba boyunca alt kenar (dik üçgen)
	local sail = part(m, "Sail", Vector3.new(0.15, mastH - 4, 9), SAIL, Enum.Material.Fabric, "wedge")
	table.insert(list, { sail, CFrame.new(0, 3.8 + (mastH - 4) / 2, mastZ + 4.6) * CFrame.Angles(0, math.pi, 0) })
	-- flok: direk tepesinden pruvaya
	local jib = part(m, "Jib", Vector3.new(0.15, mastH - 6, 8), SAIL, Enum.Material.Fabric, "wedge")
	table.insert(list, { jib, CFrame.new(0, 2.6 + (mastH - 6) / 2, mastZ - 4.3) })
	-- halatlar: direk tepesi -> pruva ve kıç köşeleri
	local top = Vector3.new(0, 0.7 + mastH - 0.3, mastZ)
	for _, to in { Vector3.new(0, capY + 1.3, -L / 2), Vector3.new(3.4, capY, 6.5), Vector3.new(-3.4, capY, 6.5) } do
		local cf, len = between(top, to)
		table.insert(list, { part(m, "Stay", Vector3.new(0.08, 0.08, len), Color3.fromRGB(70, 60, 50), Enum.Material.Fabric), cf })
	end
	-- direk tepesinde küçük bayrak, direkte fener
	table.insert(list, { part(m, "Flag", Vector3.new(0.08, 1, 1.8), Color3.fromRGB(200, 50, 50), Enum.Material.Fabric), CFrame.new(0, top.Y + 0.6, mastZ + 0.95) })
	table.insert(list, { part(m, "FlagEmblem", Vector3.new(0.1, 0.45, 0.45), Color3.fromRGB(230, 180, 60), Enum.Material.Fabric, "ball"), CFrame.new(0, top.Y + 0.6, mastZ + 0.95) })
	lantern(m, list, Vector3.new(0, 6, mastZ - 0.6))
	-- ön güverte yükü: fıçılar, sandıklar, ağ, olta rafı
	barrel(m, list, CFrame.new(-2.2, 1.5, -6.5))
	barrel(m, list, CFrame.new(-2.1, 1.5, -8.2))
	crate(m, list, CFrame.new(2.1, 1.3, -6.8) * CFrame.Angles(0, 0.15, 0), 1.6)
	crate(m, list, CFrame.new(2.2, 2.5, -6.8) * CFrame.Angles(0, -0.2, 0), 1.2)
	table.insert(list, { part(m, "Net", Vector3.new(2.6, 0.35, 2.2), Color3.fromRGB(110, 120, 100), Enum.Material.Fabric), CFrame.new(1.4, 0.9, 1.8) * CFrame.Angles(0, 0.4, 0.05) })
	for i = 0, 2 do
		table.insert(list, { part(m, "Float", Vector3.new(0.35, 0.35, 0.35), Color3.fromRGB(230, 120, 50), Enum.Material.Plastic, "ball"), CFrame.new(0.5 + i * 0.8, 1.15, 1.2 + i * 0.5) })
	end
	coil(m, list, CFrame.new(-2.4, 0.75, 2.6))
	-- olta rafı (sol küpeşte, kamara önü)
	table.insert(list, { part(m, "RodRack", Vector3.new(0.3, 0.3, 3), DARK), CFrame.new(-3.2, 1.9, 4.5) })
	for i = 0, 2 do
		local b = Vector3.new(-3.2, 0.8, 3.4 + i * 1)
		rod(m, list, b, b + Vector3.new(-0.6, 5, 0.4))
	end
	return hull, list
end

return Designs
