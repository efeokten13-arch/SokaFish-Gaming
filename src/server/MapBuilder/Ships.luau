--!nonstrict
-- Parçalardan kavisli gemi üretir (satılık gemiler: Deniz Kurdu, Kara Kalyon, Hayalet Gemi).
-- Ships.Build(parent, cf, id): cf = su hattında geminin ortası, burun -Z yönünde. Hepsi sabit (Anchored) vitrin modeli.
local Util = require(script.Parent.Util)
local Props = require(script.Parent.Props)

local Ships = {}

local WOODP, WOOD, FABRIC, METAL, NEON = Enum.Material.WoodPlanks, Enum.Material.Wood, Enum.Material.Fabric, Enum.Material.Metal, Enum.Material.Neon
local ROPE = Color3.fromRGB(176, 152, 108)
local IRON = Color3.fromRGB(48, 48, 52)
local V = Vector3.new

local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end
local function smooth(x)
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

-- L boy, W en, free su üstü borda, draft su altı, castle kıç kasarası yüksekliği, castleT kasaranın boydaki payı
Ships.Specs = {
	DenizKurdu = {
		L = 30, W = 10, free = 4.6, draft = 2.6, castle = 0, N = 9, M = 5,
		wood = rgb(150, 100, 60), dark = rgb(92, 60, 38), paint = rgb(52, 92, 120), trim = rgb(226, 206, 160), deck = rgb(176, 130, 84),
		sail = rgb(236, 224, 196), glow = rgb(255, 200, 120),
	},
	KaraKalyon = {
		L = 58, W = 17, free = 7.5, draft = 4.5, castle = 6, castleT = 0.27, N = 13, M = 7, ports = 4,
		wood = rgb(56, 46, 42), dark = rgb(34, 29, 28), paint = rgb(28, 24, 26), trim = rgb(176, 128, 52), deck = rgb(118, 88, 60),
		sail = rgb(58, 52, 56), glow = rgb(255, 176, 90),
	},
	HayaletGemi = {
		L = 84, W = 23, free = 10, draft = 6, castle = 9, castleT = 0.27, N = 16, M = 8, ports = 6,
		wood = rgb(92, 112, 108), dark = rgb(48, 64, 64), paint = rgb(36, 54, 56), trim = rgb(150, 190, 176), deck = rgb(108, 122, 112),
		sail = rgb(150, 232, 214), glow = rgb(90, 255, 220), ghost = true,
	},
}

local function hullFuncs(o)
	local L, W = o.L, o.W
	local F = {}
	function F.half(t)
		if t < 0.5 then
			return W / 2 * (0.72 + 0.28 * math.sin(t / 0.5 * math.pi / 2))
		end
		local u = (t - 0.5) / 0.5
		return W / 2 * math.max(0, 1 - u ^ 2.4) ^ 0.8
	end
	function F.top(t)
		local y = o.free * (1 + 0.32 * ((t - 0.45) / 0.55) ^ 2)
		if o.castle > 0 then
			y += o.castle * smooth((o.castleT + 0.02 - t) / 0.05)
		end
		return y
	end
	function F.bot(t)
		return t > 0.72 and -o.draft * (1 - ((t - 0.72) / 0.28) ^ 2) or -o.draft
	end
	function F.x(t, v)
		local e = 0.38 + 0.5 * math.max(0, (t - 0.5) / 0.5)
		return F.half(t) * math.max(v, 0) ^ e * (1 - 0.1 * smooth((v - 0.65) / 0.35))
	end
	function F.z(t, v)
		return L / 2 - t * L * 0.92 - v * L * 0.08 * smooth((t - 0.6) / 0.4)
	end
	function F.point(t, v, s)
		return V(s * F.x(t, v), F.bot(t) + (F.top(t) - F.bot(t)) * v, F.z(t, v))
	end
	-- y yüksekliğindeki yarı genişlik
	function F.xAt(t, y)
		return F.x(t, math.clamp((y - F.bot(t)) / (F.top(t) - F.bot(t)), 0, 1))
	end
	return F
end

function Ships.Build(parent, cf, id)
	local o = Ships.Specs[id]
	local F = hullFuncs(o)
	local L, W = o.L, o.W
	local m = Instance.new("Model")
	m.Name = id
	local rng = Random.new(#id * 77)
	local function at(p)
		return cf:PointToWorldSpace(p)
	end
	local function P(name, size, lcf, col, mat)
		return Util.part(m, name, size, cf * lcf, col, mat or WOODP)
	end
	local function rod(name, a, b, d, col, mat)
		return Props.deco(Util.rod(m, name, at(a), at(b), d, col, mat or WOOD), d > 0.3)
	end
	local function beam(name, a, b, w, h, col, mat)
		return Util.beam(m, name, at(a), at(b), w, h, col, mat or WOOD)
	end
	local thick = 0.35 + L * 0.004

	-- 1) borda kaplaması: boy boyunca N, yükseklikte M sıra kalas
	for i = 1, o.N do
		local t0, t1 = (i - 1) / o.N, i / o.N
		for j = 1, o.M do
			local v0, v1 = (j - 1) / o.M, j / o.M
			for _, s in { -1, 1 } do
				local a, b, c, d = F.point(t0, v0, s), F.point(t1, v0, s), F.point(t0, v1, s), F.point(t1, v1, s)
				local along = (b + d - a - c) / 2 -- buruna doğru
				local up = (c + d - a - b) / 2
				local n = along:Cross(up)
				if n.Magnitude > 1e-3 then
					n = n.Unit
					local back = -along.Unit
					local u = back:Cross(n).Unit
					local mid = (a + b + c + d) / 4
					local col
					if mid.Y < 0.6 then
						col = o.paint
					elseif j == o.M - 1 then
						col = o.trim:Lerp(o.wood, o.ghost and 0.5 or 0.25)
					else
						col = o.wood:Lerp(o.dark, ((i * 3 + j * 5) % 4) * 0.12)
					end
					P("Strake", V(thick, math.max((c - a).Magnitude, (d - b).Magnitude) + 0.12, along.Magnitude + 0.2), CFrame.fromMatrix(mid, n, u, back), col)
				end
			end
		end
		-- küpeşte (üst kenar)
		for _, s in { -1, 1 } do
			beam("Gunwale", F.point(t0, 1, s), F.point(t1, 1, s), thick * 2.2, 0.5, o.dark)
		end
	end
	-- burun bodoslaması ve omurga
	for k = 1, 5 do
		beam("Stem", F.point(1, (k - 1) / 5, 1), F.point(1, k / 5, 1) + V(0, 0.25, 0), thick * 2.4, thick * 2.8, o.dark)
	end
	beam("Keel", V(0, -o.draft, L / 2), V(0, -o.draft, F.z(0.72, 0)), thick * 2, thick * 2, o.dark)
	-- kıç aynası
	local rows = o.M * 2
	for j = 1, rows do
		local v = (j - 0.5) / rows
		local p = F.point(0, v, 1)
		local h = (F.top(0) - F.bot(0)) / rows
		P("Transom", V(math.max(p.X * 2, 0.6), h + 0.05, thick * 1.6), CFrame.new(0, p.Y, L / 2 - thick * 0.4), p.Y < 0.6 and o.paint or o.wood:Lerp(o.dark, (j % 3) * 0.15))
	end

	-- 2) güverte
	local deckY = o.free * 0.62
	local function deckRun(tA, tB, y)
		local n = math.max(2, math.ceil((tB - tA) * o.N))
		for i = 1, n do
			local t0, t1 = tA + (tB - tA) * (i - 1) / n, tA + (tB - tA) * i / n
			local w = math.max(F.xAt(t0, y), F.xAt(t1, y)) + math.min(F.xAt(t0, y), F.xAt(t1, y))
			local z0, z1 = F.z(t0, 0.8), F.z(t1, 0.8)
			if w > 0.8 then
				P("Deck", V(w - thick * 0.6, 0.5, math.abs(z1 - z0) + 0.04), CFrame.new(0, y - 0.25, (z0 + z1) / 2), o.deck:Lerp(o.dark, (i % 2) * 0.1))
			end
		end
	end
	deckRun(0.01, 0.95, deckY)
	local castleY = deckY + o.castle
	if o.castle > 0 then
		-- kıç kasarası: üst güverte, ön perde (kapı + pencereler), merdiven
		deckRun(0.01, o.castleT, castleY)
		local zb = F.z(o.castleT, 0.8)
		local w = F.xAt(o.castleT, castleY) * 2
		P("Bulkhead", V(w - 0.4, o.castle, 0.6), CFrame.new(0, deckY + o.castle / 2, zb), o.wood)
		P("Door", V(3.2, math.min(o.castle - 1, 6), 0.3), CFrame.new(0, deckY + math.min(o.castle - 1, 6) / 2, zb - 0.4), o.dark)
		for _, s in { -1, 1 } do
			local win = Props.deco(P("Window", V(1.6, 1.8, 0.25), CFrame.new(s * w * 0.17 + s * 1.4, deckY + o.castle * 0.6, zb - 0.4), o.glow, NEON), false)
			win.Transparency = 0.1
		end
		local steps = math.ceil(o.castle / 0.9)
		for k = 1, steps do
			local y = deckY + k * o.castle / steps
			P("Step", V(w * 0.17, 0.4, 1.3), CFrame.new(w * 0.37, y - 0.2, zb - 0.4 - (steps - k + 0.5) * 1.05), o.deck)
		end
		for x = -0.46, 0.2, 0.11 do
			Props.deco(P("Baluster", V(0.3, 2.2, 0.3), CFrame.new(x * w, castleY + 1.1, zb), o.trim, WOOD), false)
		end
		beam("CastleRail", V(-0.48 * w, castleY + 2.3, zb), V(0.23 * w, castleY + 2.3, zb), 0.5, 0.4, o.dark)
		-- kıç pencereleri (sıcak / hayalet ışığı) ve yaldızlı çerçeve
		local tw = F.xAt(0, deckY + o.castle * 0.5)
		local cnt = o.ghost and 5 or 4
		for k = 1, cnt do
			local x = (k - (cnt + 1) / 2) * (tw * 1.6 / cnt)
			P("SternFrame", V(tw * 1.25 / cnt, o.castle * 0.5, 0.4), CFrame.new(x, deckY + o.castle * 0.5, L / 2 + 0.35), o.trim, WOOD)
			Props.deco(P("SternWindow", V(tw * 0.95 / cnt, o.castle * 0.38, 0.3), CFrame.new(x, deckY + o.castle * 0.5, L / 2 + 0.5), o.glow, NEON), false)
		end
		P("SternTrim", V(tw * 2, 0.6, 0.8), CFrame.new(0, deckY + o.castle * 0.16, L / 2 + 0.4), o.trim, WOOD)
		P("SternTrim", V(tw * 2, 0.6, 0.8), CFrame.new(0, deckY + o.castle * 0.86, L / 2 + 0.4), o.trim, WOOD)
		Props.shipWheel(m, cf * CFrame.new(0, castleY + 2.4, F.z(o.castleT * 0.62, 0.8)), 1.5)
		P("WheelPost", V(0.6, 2.4, 0.6), CFrame.new(0, castleY + 1.2, F.z(o.castleT * 0.62, 0.8) + 0.5), o.dark, WOOD)
	else
		-- küçük tekne: küçük kamara, oturak, dümen yekesi
		P("Cabin", V(W * 0.5, 2.8, L * 0.2), CFrame.new(0, deckY + 1.4, L * 0.13), o.paint:Lerp(Color3.new(1, 1, 1), 0.12))
		P("CabinRoof", V(W * 0.6, 0.45, L * 0.24), CFrame.new(0, deckY + 3, L * 0.13), o.trim)
		for _, s in { -1, 1 } do
			Props.deco(P("Window", V(0.2, 1, 2.2), CFrame.new(s * (W * 0.25 + 0.08), deckY + 1.7, L * 0.13), o.glow, NEON), false)
		end
		P("Bench", V(W * 0.6, 0.4, 1.6), CFrame.new(0, deckY + 1.2, L * 0.34), o.deck)
		beam("Tiller", V(0, deckY + 2, L * 0.36), V(0, o.free + 0.6, L / 2 + 0.4), 0.35, 0.35, o.dark)
		Props.coil(m, cf * CFrame.new(1.2, deckY, -L * 0.26), 0.9)
		Props.net(m, cf * CFrame.new(-W * 0.2, deckY + 0.9, -L * 0.06) * CFrame.Angles(math.rad(72), 0, 0), 2.4, 4)
	end
	P("Rudder", V(0.6, o.draft + 1.8, L * 0.035), CFrame.new(0, -o.draft / 2 + 0.6, L / 2 + L * 0.017), o.dark, WOOD)

	-- 3) top lumbarları
	for k = 1, o.ports or 0 do
		local t = 0.31 + (k - 1) * 0.4 / math.max(1, o.ports - 1)
		local y = o.free * 0.36
		for _, s in { -1, 1 } do
			local x = F.xAt(t, y)
			local z = F.z(t, 0.5)
			Props.deco(P("GunPort", V(0.3, 1.5, 1.7), CFrame.new(s * (x + thick * 0.5), y, z), o.ghost and o.glow or rgb(150, 40, 34), o.ghost and NEON or WOOD), false)
			Props.deco(Util.cyl(m, "Cannon", 2.4, 0.9, cf * CFrame.new(s * (x + 0.8), y, z), IRON, METAL))
		end
	end

	-- 4) direkler, serenler, yelkenler, armalar
	local function strip(name, w, a, b, col, tr)
		local p = Props.deco(Util.part(m, name, V(w, (b - a).Magnitude + 0.06, 0.16), cf * CFrame.fromMatrix((a + b) / 2, Vector3.xAxis, (b - a).Unit), col, FABRIC))
		p.Transparency = tr or 0
		return p
	end
	-- kare yelken: yukarıdan aşağı rüzgârla öne şişen şeritler
	local function squareSail(yTop, h, wTop, wBot, z)
		local n = 6
		local cols = o.ghost and 5 or 1
		for k = 1, n do
			local s0, s1 = (k - 1) / n, k / n
			local b = h * 0.2
			local p0 = V(0, yTop - h * s0, z - b * math.sin(math.pi * s0 * 0.86))
			local p1 = V(0, yTop - h * s1, z - b * math.sin(math.pi * s1 * 0.86))
			local w = wTop + (wBot - wTop) * (s0 + s1) / 2
			for c = 1, cols do
				-- hayalet gemi: alt kenarlar yırtık
				local torn = o.ghost and k >= 4 and rng:NextNumber() < (k - 3) * 0.17
				if not torn then
					local dx = V((c - (cols + 1) / 2) * w / cols, 0, 0)
					strip("Sail", w / cols + (cols > 1 and 0.02 or 0), p1 + dx, p0 + dx, o.sail:Lerp(Color3.new(0, 0, 0), (k % 2) * 0.05), o.ghost and 0.28 or 0)
				end
			end
		end
		local yd = wTop * 1.12
		rod("Yard", V(-yd / 2, yTop + 0.2, z + 0.1), V(yd / 2, yTop + 0.2, z + 0.1), 0.35 + L * 0.004, o.dark)
	end
	local function mast(t, h, yards)
		local z = F.z(t, 0.8)
		local base = (o.castle > 0 and t < o.castleT) and castleY or deckY
		local d = 0.5 + L * 0.011
		Util.rod(m, "Mast", at(V(0, base - 0.3, z)), at(V(0, base + h * 0.6, z)), d, o.dark, WOOD)
		rod("TopMast", V(0, base + h * 0.55, z), V(0, base + h, z), d * 0.65, o.dark)
		for _, y in yards do
			squareSail(base + h * y[1], h * y[2], W * y[3], W * y[4], z - d * 0.6)
		end
		-- çarmıklar (yan halatlar) + ip basamaklar
		for _, s in { -1, 1 } do
			local top = V(0, base + h * 0.62, z)
			local feet = {}
			for k = -1, 1 do
				local tt = math.clamp(t - 0.02 + k * 0.035, 0.02, 0.95)
				local foot = F.point(tt, 1, s)
				feet[k] = foot
				rod("Shroud", foot, top, 0.14, ROPE, FABRIC)
			end
			if o.castle > 0 then
				for r = 1, 6 do
					rod("Ratline", feet[-1]:Lerp(top, r * 0.12), feet[1]:Lerp(top, r * 0.12), 0.1, ROPE, FABRIC)
				end
			end
		end
		return V(0, base + h, z), base
	end
	local bowTop = F.point(1, 1, 1)
	local spritEnd = bowTop + V(0, L * 0.07, -L * 0.17)
	Util.rod(m, "Bowsprit", at(bowTop + V(0, -0.4, L * 0.07)), at(spritEnd), 0.4 + L * 0.007, o.dark, WOOD)
	local function jib(a, h, len, back)
		local p = Props.deco(Util.wedge(m, "Jib", V(0.14, h, len), cf * CFrame.new(a) * CFrame.Angles(0, back and math.pi or 0, 0), o.sail, FABRIC))
		p.Transparency = o.ghost and 0.3 or 0
	end
	local function flag(top, w, col)
		for k = 0, 3 do
			Props.deco(Util.part(m, "Flag", V(0.12, w * 0.6, w / 4 + 0.05), cf * CFrame.new(top + V(math.sin(k * 1.5) * 0.25, -w * 0.3, w / 8 + k * w / 4)) * CFrame.Angles(0, math.cos(k * 1.5) * 0.3, 0), col, FABRIC))
		end
	end
	if id == "DenizKurdu" then
		local top = mast(0.56, 25, {})
		local z = top.Z
		rod("Boom", V(0, deckY + 4.6, z), V(0, deckY + 4.9, z + 12), 0.4, o.dark)
		jib(V(0, deckY + 14, z + 6.3), 18, 11.6, true)
		jib(V(0, deckY + 11, z - 5.2), 14, 9.2, false)
		-- ana yelkende lacivert şerit
		Props.deco(Util.part(m, "SailBand", V(0.2, 1.1, 8.6), cf * CFrame.new(0, deckY + 8, z + 4.7), o.paint, FABRIC))
		rod("Forestay", top - V(0, 2, 0), spritEnd, 0.12, ROPE, FABRIC)
		flag(top, 3, rgb(200, 60, 48))
	elseif id == "KaraKalyon" then
		local a = mast(0.74, 34, { { 0.6, 0.4, 1.05, 1.2 }, { 0.92, 0.27, 0.75, 0.95 } })
		local b = mast(0.46, 41, { { 0.58, 0.4, 1.25, 1.4 }, { 0.92, 0.29, 0.85, 1.1 } })
		local c = mast(0.15, 24, { { 0.9, 0.5, 0.7, 0.9 } })
		jib(V(0, a.Y * 0.5, a.Z - 8.5), 14, 9, false)
		rod("Stay", a, spritEnd, 0.14, ROPE, FABRIC)
		rod("Stay", b, a - V(0, 8, 0), 0.14, ROPE, FABRIC)
		rod("Stay", c, b - V(0, 14, 0), 0.14, ROPE, FABRIC)
		flag(a, 4, rgb(150, 30, 30))
		flag(b, 6, rgb(22, 20, 22))
		-- gözcü sepeti
		Util.cyl(m, "CrowsNest", 2, 4, cf * CFrame.new(0, deckY + 41 * 0.62, b.Z) * CFrame.Angles(0, 0, math.pi / 2), o.wood, WOODP)
	else
		local a = mast(0.76, 48, { { 0.52, 0.34, 1.05, 1.2 }, { 0.78, 0.23, 0.85, 1 }, { 0.96, 0.15, 0.55, 0.75 } })
		local b = mast(0.5, 58, { { 0.5, 0.34, 1.2, 1.35 }, { 0.77, 0.24, 0.95, 1.12 }, { 0.96, 0.16, 0.6, 0.85 } })
		local c = mast(0.2, 37, { { 0.6, 0.36, 0.85, 1 }, { 0.93, 0.28, 0.6, 0.8 } })
		jib(V(0, a.Y * 0.48, a.Z - 11), 20, 12, false)
		rod("Stay", a, spritEnd, 0.16, ROPE, FABRIC)
		rod("Stay", b, a - V(0, 10, 0), 0.16, ROPE, FABRIC)
		rod("Stay", c, b - V(0, 20, 0), 0.16, ROPE, FABRIC)
		for _, p in { a, b, c } do
			flag(p, 6, o.glow:Lerp(rgb(20, 60, 60), 0.35))
		end
		Util.cyl(m, "CrowsNest", 2.4, 5, cf * CFrame.new(0, deckY + 58 * 0.62, b.Z) * CFrame.Angles(0, 0, math.pi / 2), o.wood, WOODP)
	end

	-- 5) fenerler
	local function lantern(p, scale, range)
		local l = Props.lantern(m, cf * CFrame.new(p), scale)
		local g = l:FindFirstChild("Glass")
		g.Color = o.glow
		local pl = g:FindFirstChildOfClass("PointLight")
		pl.Color = o.glow
		pl.Range = range
		pl.Brightness = o.ghost and 2.2 or 1.5
		return l
	end
	local sternTop = F.top(0)
	if o.castle > 0 then
		local xs = o.ghost and { -0.32, 0, 0.32 } or { -0.28, 0.28 }
		for _, x in xs do
			rod("LanternPost", V(x * W, sternTop - 0.5, L / 2), V(x * W, sternTop + 2, L / 2 + 0.6), 0.35, o.dark)
			lantern(V(x * W, sternTop + 3.2, L / 2 + 0.6), o.ghost and 2 or 1.5, 30)
		end
		lantern(spritEnd - V(0, 1.8, 0), 1.3, 22)
	else
		rod("LanternPost", V(0, o.free, L / 2 - 0.4), V(0, o.free + 4, L / 2 - 0.4), 0.3, o.dark)
		lantern(V(0, o.free + 4.9, L / 2 - 0.4), 1.1, 20)
	end

	-- 6) burun figürü
	local fp = cf * CFrame.new(bowTop + V(0, -o.free * 0.25, -0.8))
	if id == "DenizKurdu" then
		local g = rgb(120, 126, 136)
		Util.part(m, "WolfHead", V(1.5, 1.5, 1.7), fp, g, WOOD)
		Util.part(m, "WolfSnout", V(0.8, 0.7, 1.2), fp * CFrame.new(0, -0.25, -1.3), g:Lerp(Color3.new(1, 1, 1), 0.2), WOOD)
		for _, s in { -1, 1 } do
			Util.wedge(m, "WolfEar", V(0.4, 0.9, 0.6), fp * CFrame.new(s * 0.5, 1.1, 0.3), g, WOOD)
			Props.deco(Util.part(m, "WolfEye", V(0.25, 0.25, 0.1), fp * CFrame.new(s * 0.42, 0.2, -0.88), rgb(255, 210, 90), NEON), false)
		end
	elseif id == "KaraKalyon" then
		Util.ball(m, "Figurehead", V(2, 2.4, 2.4), fp, o.trim, METAL)
		Util.wedge(m, "FigureHorn", V(0.8, 1.2, 3), fp * CFrame.new(0, 0.4, -2), o.trim, METAL)
	else
		local bone = rgb(206, 224, 208)
		Util.ball(m, "Skull", V(3.6, 3.6, 4), fp, bone)
		Util.part(m, "Jaw", V(2.2, 1.2, 2), fp * CFrame.new(0, -1.8, -0.9), bone)
		for _, s in { -1, 1 } do
			Props.deco(Util.ball(m, "SkullEye", V(1, 1.1, 0.7), fp * CFrame.new(s * 0.8, 0.2, -1.75), o.glow, NEON), false)
		end
		-- su hattında parlayan çizgi ve gövdeyi saran hafif hayalet sisi
		for i = 1, o.N - 1 do
			for _, s in { -1, 1 } do
				local t0, t1 = (i - 1) / o.N, i / o.N
				local a = V(s * (F.xAt(t0, 1.2) + 0.45), 1.2, F.z(t0, 0.4))
				local b = V(s * (F.xAt(t1, 1.2) + 0.45), 1.2, F.z(t1, 0.4))
				Props.deco(Util.beam(m, "SpectralLine", at(a), at(b), 0.15, 0.3, o.glow, NEON), false)
			end
		end
		local mist = Util.zone(m, "SpectralMist", V(W + 10, 3, L), cf * CFrame.new(0, 2, 0))
		local e = Instance.new("ParticleEmitter")
		e.Shape = Enum.ParticleEmitterShape.Box
		e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
		e.Texture = "rbxasset://textures/particles/smoke_main.dds"
		e.Rate = 9
		e.Lifetime = NumberRange.new(4, 7)
		e.Speed = NumberRange.new(0.4, 1.4)
		e.SpreadAngle = Vector2.new(180, 180)
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 4), NumberSequenceKeypoint.new(1, 11) })
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.8), NumberSequenceKeypoint.new(1, 1) })
		e.Color = ColorSequence.new(o.glow)
		e.LightEmission = 0.6
		e.RotSpeed = NumberRange.new(-12, 12)
		e.Rotation = NumberRange.new(0, 360)
		e.Parent = mist
	end
	m.WorldPivot = cf
	m.Parent = parent
	return m, { deckY = deckY, half = F.xAt(0.5, deckY), topAt = F.top, zAt = F.z, xAt = F.xAt }
end

return Ships
