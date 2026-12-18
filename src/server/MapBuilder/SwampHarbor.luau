--!nonstrict
-- 3. adanın başlangıç koyu: hilal kayalık, sıcak kamp alanı, boş enchant alanı, deniz feneri burnu, asma köprü,
-- tarak şeklinde ana iskele ve 3 satılık gemi. Ölçüler: Config/Swamp.Harbor. Gemiler: Ships.luau
-- Swamp.luau çağırır:  MapBuilder.Swamp("harborterrain")  -- arazi      MapBuilder.Swamp("harbor")  -- yapılar
-- Arazi yeniden kurulunca yapıları da yeniden kur (yükseklikler ışınla bulunuyor).
local Workspace = game:GetService("Workspace")
local CollectionService = game:GetService("CollectionService")
local AssetService = game:GetService("AssetService")
local Terrain = Workspace.Terrain
local Util = require(script.Parent.Util)
local Decor = require(script.Parent.Decor)
local Props = require(script.Parent.Props)
local Ships = require(script.Parent.Ships)
local BoatModels = require(script.Parent.Parent.Boat.BoatModels)

local Harbor = {}

local M = Enum.Material
local V = Vector3.new
local rgb = Color3.fromRGB
local PLANKS = { rgb(142, 100, 66), rgb(128, 89, 58), rgb(154, 110, 72), rgb(118, 82, 54) }
local DARK = rgb(74, 52, 36)
local STONES = { rgb(134, 130, 122), rgb(118, 115, 110), rgb(148, 142, 130), rgb(106, 104, 102) }
local ROPE = rgb(190, 164, 114)
local WARM = rgb(255, 196, 112)
local PINE = { rgb(46, 92, 54), rgb(54, 104, 58), rgb(40, 80, 50), rgb(62, 112, 60) }

-- arazinin yeniden yazıldığı alan (Origin'e göre, 4'ün katları)
local AREA = { x0 = -292, x1 = 292, z0 = 700, z1 = 1548, y0 = -48, y1 = 88 }

local function smooth(x)
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end
local function lerp(a, b, t)
	return a + (b - a) * t
end
local function segDist(px, pz, a, b)
	local dx, dz = b[1] - a[1], b[2] - a[2]
	local t = math.clamp(((px - a[1]) * dx + (pz - a[2]) * dz) / (dx * dx + dz * dz), 0, 1)
	local ex, ez = px - a[1] - dx * t, pz - a[2] - dz * t
	return math.sqrt(ex * ex + ez * ez), t
end
-- patikaya uzaklık ve patikanın o noktadaki yüksekliği
local function pathDist(path, x, z)
	local best, h = math.huge, 0
	for i = 1, #path.pts - 1 do
		local a, b = path.pts[i], path.pts[i + 1]
		local d, t = segDist(x, z, a, b)
		if d < best then
			best, h = d, lerp(a[3], b[3], t)
		end
	end
	return best, h
end
local function nearPath(H, x, z, gap)
	for _, p in H.paths do
		if pathDist(p, x, z) < p.w + gap then
			return true
		end
	end
	return false
end
-- hilalin içinde mi (sırt çizgisi + ağzı kapatan düz çizgi)
local function inside(H, x, z)
	local r = H.ridge
	local res = false
	local j = #r
	for i = 1, #r do
		local xi, zi, xj, zj = r[i][1], r[i][2], r[j][1], r[j][2]
		if (zi > z) ~= (zj > z) and x < (xj - xi) * (z - zi) / (zj - zi) + xi then
			res = not res
		end
		j = i
	end
	return res
end
-- koyun içindeki kumsal çizgisi: ortada içeri giren yay
local function shoreZ(x)
	return 985 - 48 * (x / 140) ^ 2 + math.noise(x / 30, 3.7) * 7
end

-- =====================================================================================
-- ARAZİ
-- =====================================================================================
local function column(ctx, x, z)
	local H = ctx.C.Harbor
	local q = math.noise(x / 38, z / 38, 5.1)
	local h = ctx.borderTop(x, z)
	local mat = h < 2 and M.Mud or M.LeafyGrass
	-- arkadaki ormanlık kara (kıtaya bağlar)
	local e = math.sqrt((x / 250) ^ 2 + ((z - 1300) / 190) ^ 2) + q * 0.08
	local out = lerp(9, -42, smooth((e - 0.82) / 0.32)) + q * 3
	if out > h then
		h, mat = out, out < 2 and M.Mud or (q > 0.3 and M.Ground or M.LeafyGrass)
	end
	-- koyun içi: deniz dibi -> kumsal -> kamp düzlüğü
	if inside(H, x, z) then
		local t = z - shoreZ(x)
		if t < 0 then
			h, mat = math.max(-40, t * 0.36), t > -50 and M.Sand or M.Mud
		else
			h = lerp(0, H.groundY, smooth(t / 30) * 0.6 + math.min(t / 30, 1) * 0.4)
			mat = t + q * 10 < 22 and M.Sand or (q > 0.34 and M.Ground or M.LeafyGrass)
		end
		local f = math.sqrt((x - H.fire[1]) ^ 2 + (z - H.fire[2]) ^ 2)
		if f + q * 8 < 19 then
			mat = M.Ground
		end
	end
	-- hilal kayalık
	for i = 1, #H.ridge - 1 do
		local a, b = H.ridge[i], H.ridge[i + 1]
		local d, t = segDist(x, z, a, b)
		local top, w = lerp(a[3], b[3], t), lerp(a[4], b[4], t)
		if d < w * 3 then
			d += math.noise(x / 19, z / 19, 2.3) * 8
			local k = d / w
			local y
			if k < 0.4 then
				y = top + math.noise(x / 13, z / 13, 8.8) * top * 0.3
			elseif k < 1 then
				y = lerp(top, 3, smooth((k - 0.4) / 0.6)) + math.noise(x / 11, z / 11, 6.1) * 5 * (1 - k)
			else
				y = 3 - (k - 1) * w * 1.1
			end
			if y > h then
				h = y
				if y < 1 then
					mat = M.Slate
				elseif k < 0.36 and q > -0.1 then
					mat = M.LeafyGrass
				else
					mat = math.noise(x / 16, z / 16, 4.2) > 0.12 and M.Slate or M.Rock
				end
			end
		end
	end
	-- deniz feneri düzlüğü
	local L = H.headland
	local ld = math.sqrt((x - L[1]) ^ 2 + (z - L[2]) ^ 2)
	if ld < L[3] + 8 then
		h = lerp(L[4], h, smooth((ld - L[3]) / 8))
		if ld < L[3] then
			mat = M.LeafyGrass
		end
	end
	-- taş patikalar: zemini düzeltir, kayalığın içinden geçit açar
	for _, p in H.paths do
		local d, ph = pathDist(p, x, z)
		if d < p.w + 12 then
			h = lerp(ph, h, smooth((d - p.w) / 12))
			if d < p.w - 0.5 then
				mat = M.Cobblestone
			elseif d < p.w + 3 and mat ~= M.Sand then
				mat = M.Ground
			end
		end
	end
	return h, mat
end

function Harbor.Terrain(ctx)
	local O, H = ctx.O, ctx.C.Harbor
	local A = AREA
	local ny = (A.y1 - A.y0) / 4
	local step = 64
	for x0 = A.x0, A.x1 - 1, step do
		for z0 = A.z0, A.z1 - 1, step do
			local nx, nz = (math.min(step, A.x1 - x0)) / 4, (math.min(step, A.z1 - z0)) / 4
			local mats, occs = table.create(nx), table.create(nx)
			for i = 1, nx do
				mats[i], occs[i] = table.create(ny), table.create(ny)
				for y = 1, ny do
					mats[i][y], occs[i][y] = table.create(nz), table.create(nz)
				end
			end
			for i = 1, nx do
				for k = 1, nz do
					local h, mat = column(ctx, x0 + i * 4 - 2, z0 + k * 4 - 2)
					h = math.max(h, -40)
					for y = 1, ny do
						local yb = A.y0 + (y - 1) * 4
						local o = math.clamp((h - yb) / 4, 0, 1)
						if o > 0.02 then
							mats[i][y][k], occs[i][y][k] = mat, o
						elseif yb < 0 then
							mats[i][y][k], occs[i][y][k] = M.Water, 1
						else
							mats[i][y][k], occs[i][y][k] = M.Air, 0
						end
					end
				end
			end
			local region = Region3.new(V(O.X + x0, A.y0, O.Z + z0), V(O.X + x0 + nx * 4, A.y1, O.Z + z0 + nz * 4))
			Terrain:WriteVoxels(region, 4, mats, occs)
			task.wait()
		end
	end
	-- köşeli iri kayalar: sırtın iç ve dış yamaçlarında
	local rng = Random.new(2112)
	for i = 1, #H.ridge - 1 do
		local a, b = H.ridge[i], H.ridge[i + 1]
		local len = math.sqrt((a[1] - b[1]) ^ 2 + (a[2] - b[2]) ^ 2)
		local nxv, nzv = -(b[2] - a[2]) / len, (b[1] - a[1]) / len
		for _ = 1, 9 do
			local t = rng:NextNumber()
			local s = (rng:NextNumber() < 0.5 and -1 or 1) * rng:NextNumber(0.4, 0.95) * lerp(a[4], b[4], t)
			local x, z = lerp(a[1], b[1], t) + nxv * s, lerp(a[2], b[2], t) + nzv * s
			local L = H.headland
			if not nearPath(H, x, z, 15) and (x - L[1]) ^ 2 + (z - L[2]) ^ 2 > (L[3] + 8) ^ 2 then
				local size = rng:NextNumber(9, 18)
				local y = column(ctx, x, z)
				Terrain:FillBlock(
					CFrame.new(O.X + x, y + size * 0.1, O.Z + z) * CFrame.Angles(rng:NextNumber(-0.4, 0.4), rng:NextNumber(0, 6.28), rng:NextNumber(-0.4, 0.4)),
					V(size, size * rng:NextNumber(0.8, 1.3), size * rng:NextNumber(0.6, 1)),
					rng:NextNumber() < 0.5 and M.Slate or M.Rock
				)
			end
		end
	end
	-- koyun ağzını çerçeveleyen deniz kayaları
	for _, s in { { 214, 840, 16, 18 }, { 196, 826, 7, 12 }, { -246, 842, 14, 16 }, { -226, 826, 5, 11 } } do
		ctx.seaStack(s[1], s[2], s[3], s[4], rng)
	end
end

-- =====================================================================================
-- YAPI YARDIMCILARI
-- =====================================================================================
local function model(parent, name)
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	return m
end
local function pick(rng, t)
	return t[rng:NextInteger(1, #t)]
end

-- dikdörtgen ahşap platform: kalaslar Z boyunca (alongX = X boyunca), kazıklar, kenar kirişleri
local function platform(ctx, parent, name, x0, x1, z0, z1, y, alongX, rng)
	local m = model(parent, name)
	local W = ctx.W
	local span, len = alongX and (z1 - z0) or (x1 - x0), alongX and (x1 - x0) or (z1 - z0)
	local n = math.floor(span / 2.4 + 0.5)
	local pw = span / n
	local pieces = math.max(1, math.floor(len / 24 + 0.5))
	for i = 1, n do
		local c = (i - 0.5) * pw
		local cut = 0
		for p = 1, pieces do
			local to = p == pieces and len or len * p / pieces + rng:NextNumber(-4, 4)
			local mid, l = (cut + to) / 2, to - cut
			local pos = alongX and W(x0 + mid, y - 0.4, z0 + c) or W(x0 + c, y - 0.4, z0 + mid)
			Util.part(m, "Plank", alongX and V(l - 0.1, 0.8, pw - 0.12) or V(pw - 0.12, 0.8, l - 0.1), CFrame.new(pos), pick(rng, PLANKS), M.WoodPlanks)
			cut = to
		end
	end
	for _, e in { { x0, z0, x1, z0 }, { x0, z1, x1, z1 }, { x0, z0, x0, z1 }, { x1, z0, x1, z1 } } do
		Util.beam(m, "Edge", W(e[1], y - 1.2, e[2]), W(e[3], y - 1.2, e[4]), 0.9, 1, DARK, M.Wood)
	end
	local cx, cz = math.max(1, math.floor((x1 - x0) / 14)), math.max(1, math.floor((z1 - z0) / 14))
	for i = 0, cx do
		for k = 0, cz do
			local p = W(lerp(x0, x1, i / cx), 0, lerp(z0, z1, k / cz))
			local g = math.max(ctx.gy(p.X - ctx.O.X, p.Z - ctx.O.Z), -40)
			if g < y - 1.5 then
				Util.pole(m, "Piling", p.X, p.Z, g - 2, y - 0.8, 1.5, DARK, M.Wood)
			end
		end
	end
	return m
end

-- iskele kenarındaki kalın baba direği
local function edgePost(ctx, parent, x, z, y)
	local p = ctx.W(x, 0, z)
	Util.pole(parent, "EdgePost", p.X, p.Z, y - 3, y + 2.4, 1.5, DARK, M.Wood)
	Props.deco(Util.cyl(parent, "PostRope", 0.6, 1.75, CFrame.new(p.X, y + 1.5, p.Z) * CFrame.Angles(0, 0, math.pi / 2), ROPE, M.Fabric))
end

local function lamp(parent, pos, yaw, h)
	local m = Props.lanternPost(parent, CFrame.new(pos) * CFrame.Angles(0, yaw, 0), h or 9.5)
	local l = m:FindFirstChildWhichIsA("PointLight", true)
	l.Color, l.Brightness, l.Range = WARM, 1.9, 30
	return m
end

local function stairs(parent, from, to, width, n)
	for k = 1, n do
		local p = from:Lerp(to, (k - 0.5) / n)
		local flat = V(to.X - from.X, 0, to.Z - from.Z)
		local y = lerp(from.Y, to.Y, k / n)
		Util.part(parent, "Step", V(width, 0.6, flat.Magnitude / n + 0.5), CFrame.lookAt(V(p.X, y - 0.3, p.Z), V(p.X, y - 0.3, p.Z) + flat), PLANKS[k % 4 + 1], M.WoodPlanks)
	end
end

local coneTemplate
local function cone(parent, size, cf, color)
	if coneTemplate == nil then
		local ok, r = pcall(function()
			return AssetService:CreateMeshPartAsync(Content.fromUri("rbxassetid://1033714"), { CollisionFidelity = Enum.CollisionFidelity.Box })
		end)
		coneTemplate = ok and r or false
	end
	local p
	if coneTemplate then
		p = coneTemplate:Clone()
	else
		p = Instance.new("Part") -- mesh yüklenemezse küre
		Instance.new("SpecialMesh", p).MeshType = Enum.MeshType.Sphere
	end
	p.Name = "Cone"
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = M.Grass
	Props.deco(p)
	p.Parent = parent
	return p
end

local function pine(parent, base, s, rng)
	local m = Instance.new("Model")
	m.Name = "Pine"
	local h = rng:NextNumber(24, 34) * s
	Util.pole(m, "Trunk", base.X, base.Z, base.Y - 2, base.Y + h * 0.5, 1.7 * s, rgb(92, 68, 48), M.Wood)
	local col = pick(rng, PINE)
	for k = 0, 3 do
		local w = (15 - k * 3) * s
		cone(m, V(w, h * 0.36, w), CFrame.new(base + V(0, h * (0.3 + k * 0.19), 0)) * CFrame.Angles(rng:NextNumber(-0.05, 0.05), rng:NextNumber(0, 6), rng:NextNumber(-0.05, 0.05)), col:Lerp(rgb(110, 150, 80), k * 0.07))
	end
	m.Parent = parent
end

-- =====================================================================================
-- BÖLÜMLER
-- =====================================================================================

-- patika taşları, eğimde basamaklar, yol kenarı fenerleri
local function paths(ctx, f, rng)
	local m = model(f, "StonePaths")
	local H = ctx.C.Harbor
	for name, p in H.paths do
		for i = 1, #p.pts - 1 do
			local a, b = p.pts[i], p.pts[i + 1]
			local len = math.sqrt((a[1] - b[1]) ^ 2 + (a[2] - b[2]) ^ 2)
			local dir = V(b[1] - a[1], 0, b[2] - a[2]).Unit
			local right = V(-dir.Z, 0, dir.X)
			local steep = math.abs(a[3] - b[3]) > 2
			local n = math.floor(len / (steep and 3.4 or 4))
			for k = 1, n do
				local t = (k - 0.5) / n
				local x, z = lerp(a[1], b[1], t), lerp(a[2], b[2], t)
				if steep then
					local pos = ctx.W(x, ctx.gy(x, z), z)
					Util.part(m, "StoneStep", V(p.w * 2 + rng:NextNumber(-0.8, 0.8), 1.4, 3.1), CFrame.lookAt(pos - V(0, 0.35, 0), pos - V(0, 0.35, 0) + dir) * CFrame.Angles(0, rng:NextNumber(-0.05, 0.05), 0), pick(rng, STONES), M.Cobblestone)
				else
					for s = -1, 1 do
						local o = right * (s * p.w * 0.6 + rng:NextNumber(-0.5, 0.5)) + dir * rng:NextNumber(-0.7, 0.7)
						local px, pz = x + o.X, z + o.Z
						local pos = ctx.W(px, ctx.gy(px, pz), pz)
						Util.part(m, "Paver", V(rng:NextNumber(2.4, 3.6), 0.7, rng:NextNumber(2.2, 3.4)), CFrame.new(pos - V(0, 0.15, 0)) * CFrame.Angles(0, rng:NextNumber(0, 3), 0), pick(rng, STONES), M.Slate)
					end
				end
			end
			for d = 8, len - 4, 24 do
				local side = (math.floor(d / 24) + i) % 2 == 0 and 1 or -1
				local t = d / len
				local x = lerp(a[1], b[1], t) + right.X * side * (p.w + 2)
				local z = lerp(a[2], b[2], t) + right.Z * side * (p.w + 2)
				-- doğuş noktasının yanında direk yok: varış kamerasını kapatmasın
				local nearSpawn = (x - H.spawn[1]) ^ 2 + (z - H.spawn[2]) ^ 2 < 24 ^ 2
				if name ~= "enchant" and not nearSpawn then
					local yaw = math.atan2(side * right.X, side * right.Z) -- kol yola doğru
					lamp(m, ctx.W(x, ctx.gy(x, z) - 0.2, z), yaw, 9)
				end
			end
		end
		task.wait()
	end
end

local function camp(ctx, f, rng)
	local m = model(f, "Camp")
	local H, W, gy = ctx.C.Harbor, ctx.W, ctx.gy
	local function ground(x, z, dy)
		return W(x, gy(x, z) + (dy or 0), z)
	end
	-- kamp ateşi
	local fp = ground(H.fire[1], H.fire[2])
	for k = 1, 10 do
		local a = k / 10 * 6.28
		Util.part(m, "FireStone", V(2, 1.5, 1.6), CFrame.new(fp + V(math.cos(a) * 3.4, 0.4, math.sin(a) * 3.4)) * CFrame.Angles(rng:NextNumber(-0.2, 0.2), -a, 0), pick(rng, STONES), M.Slate)
	end
	for k = 1, 4 do
		Props.deco(Util.cyl(m, "FireLog", 4, 0.8, CFrame.new(fp + V(0, 1, 0)) * CFrame.Angles(0, k * 0.8, 0) * CFrame.Angles(0, 0, 0.45), rgb(70, 46, 32), M.Wood))
	end
	local coals = Props.deco(Util.ball(m, "Campfire", V(3, 1.2, 3), CFrame.new(fp + V(0, 0.6, 0)), rgb(255, 130, 46), M.Neon), false)
	local fire = Instance.new("Fire")
	fire.Size, fire.Heat = 8, 10
	fire.Parent = coals
	Util.light(coals, 2.6, 46, rgb(255, 160, 80))
	ctx.chimneySmoke(coals, 4, rgb(150, 144, 138))
	for _, a in { 0.5, 1.9, 3.5, 4.9 } do
		Props.logSeat(m, CFrame.new(ground(H.fire[1] + math.cos(a) * 9, H.fire[2] + math.sin(a) * 9)) * CFrame.Angles(0, -a + math.pi / 2, 0), 6)
	end
	-- balıkçı kulübesi (ateşe bakar) ve iki küçük kulübe
	local function hut(x, z, lookX, lookZ, w, d, h, o)
		local p = ground(x, z, -0.2)
		local cf = CFrame.lookAt(p, V(ctx.O.X + lookX, p.Y, ctx.O.Z + lookZ))
		local s = ctx.shack(m, cf, w, d, h, o)
		-- taş temel: eğimde altı boş kalmasın
		Util.part(s, "Foundation", V(w + 1.6, 3, d + 1.6), cf * CFrame.new(0, -1.3, 0), STONES[2], M.Cobblestone)
		Util.part(s, "DoorStep", V(6, 0.6, 2.4), cf * CFrame.new(0, 0.1, -d / 2 - 1.6), STONES[1], M.Slate)
		local l = Props.lantern(s, cf * CFrame.new(-w / 4 - 0.6, h * 0.8, -d / 2 - 1.2), 1.2)
		local pl = l:FindFirstChildWhichIsA("PointLight", true)
		pl.Color, pl.Range, pl.Brightness = WARM, 24, 1.6
		return cf, s
	end
	local roof = M.WoodPlanks
	local cf, fisher = hut(-82, 1052, H.fire[1], H.fire[2], 22, 16, 10, { name = "FishermanHut", wall = rgb(136, 98, 64), roof = rgb(112, 68, 48), roofMat = roof })
	Util.part(fisher, "Chimney", V(3.4, 20, 3.4), cf * CFrame.new(7, 10, 5), STONES[2], M.Cobblestone)
	ctx.chimneySmoke(Util.zone(fisher, "SmokeTop", V(2, 1, 2), cf * CFrame.new(7, 20.5, 5)), 3, rgb(160, 156, 150))
	Props.rodStand(fisher, cf * CFrame.new(7.5, 0.4, -10), rng)
	Props.net(fisher, cf * CFrame.new(-11.8, 5.5, 0) * CFrame.Angles(0, math.pi / 2, 0), 10, 5)
	Props.lifeRing(fisher, cf * CFrame.new(-8.4, 6.4, -8.7), 1.2)
	hut(-56, 1094, -20, 1050, 14, 12, 8, { name = "Hut", wall = rgb(124, 92, 62), roof = rgb(88, 70, 54), roofMat = roof })
	-- (62, 1098) kulübesi kaldırıldı: yerinde Workspace.Swamp.EnchantScene var
	-- fıçılar, sandıklar, halatlar
	local function at(x, z, yaw)
		return CFrame.new(ground(x, z, -0.1)) * CFrame.Angles(0, yaw or rng:NextNumber(0, 6), 0)
	end
	for _, c in { { -66, 1068 }, { -70, 1070.5 }, { -66.5, 1071.5 }, { -40, 1086 }, { 76, 1088 }, { 79, 1085 }, { 30, 1014 }, { 33.5, 1015 }, { 31.5, 1011.5 }, { -92, 1032 } } do
		Props.barrel(m, at(c[1], c[2]), rng)
	end
	for _, c in { { 38, 1010 }, { 42, 1012 }, { -96, 1028 }, { 46, 1092 }, { -42, 1082 } } do
		local s = rng:NextNumber(2.6, 3.4)
		Util.part(m, "Crate", V(s, s, s), at(c[1], c[2]) * CFrame.new(0, s / 2, 0), pick(rng, PLANKS), M.WoodPlanks)
	end
	for _, c in { { 35, 1007 }, { -62, 1064 }, { -24, 1006 }, { 20, 1004 } } do
		Props.coil(m, at(c[1], c[2]), 1.5)
	end
	Props.crateStack(m, at(-24, 1012, 0.4), rng, 3)
	ctx.rowboat(m, ground(-62, 990, 1.2), 0.7, rng)
	-- ateşin çevresinde direkler arası asılı ampuller
	local posts = {}
	for k, c in { { -60, 1030 }, { -54, 1066 }, { -14, 1072 }, { 18, 1066 }, { 22, 1024 } } do
		local b = ground(c[1], c[2])
		Util.pole(m, "LightPole", b.X, b.Z, b.Y - 1, b.Y + 13, 0.7, DARK, M.Wood)
		posts[k] = b + V(0, 12.6, 0)
	end
	for k = 1, #posts - 1 do
		if k ~= 3 then -- 3-4 arası patikanın üstü: denize bakış açık kalsın
			ctx.stringLights(m, posts[k], posts[k + 1], 8)
		end
	end
end

-- Enchant alanı: düz taş zemin + üstü açık sundurma. İçi BOŞ: örs, ocak ve NPC'yi Ege modelleyecek.
local function enchantArea(ctx, f, rng)
	local m = model(f, "EnchantArea")
	local E = ctx.C.Harbor.enchant
	local y = ctx.gy(E[1], E[2])
	local cf = CFrame.new(ctx.W(E[1], y, E[2])) * CFrame.Angles(0, math.rad(90), 0) -- önü (-Z) batıya, ateşe bakar
	local w, d = 26, 22
	Util.part(m, "Base", V(w + 2, 3, d + 2), cf * CFrame.new(0, -1.2, 0), STONES[2], M.Cobblestone)
	for i = 0, 4 do
		for k = 0, 3 do
			Util.part(m, "FloorSlab", V(w / 5 - 0.15, 0.6, d / 4 - 0.15), cf * CFrame.new(-w / 2 + (i + 0.5) * w / 5, 0.35, -d / 2 + (k + 0.5) * d / 4), pick(rng, STONES), M.Slate)
		end
	end
	-- Sundurma kaldırıldı: zeminin üstünde Ege'nin enchant evi duruyor (Workspace.Swamp.EnchantScene)
	local spot = Util.zone(m, "EnchantSpot", V(4, 1, 4), cf * CFrame.new(0, 1.2, 2))
	spot:SetAttribute("Note", "Enchant NPC + ors buraya")
end

-- Deniz feneri + burundan ana iskeleye inen asma köprü
local function headland(ctx, f, rng)
	local H, W, gy = ctx.C.Harbor, ctx.W, ctx.gy
	local L = H.headland
	local m = model(f, "Lighthouse")
	local bx, bz = L[1] - 8, L[2] - 6
	local b = W(bx, gy(bx, bz), bz)
	local up = CFrame.Angles(0, 0, math.pi / 2)
	Util.cyl(m, "Foot", 4, 17, CFrame.new(b + V(0, 0.4, 0)) * up, STONES[2], M.Cobblestone)
	for k = 0, 6 do
		Util.cyl(m, "Tower", 6.1, 13 - k * 0.75, CFrame.new(b + V(0, 5 + k * 6, 0)) * up, k % 2 == 0 and rgb(222, 210, 188) or rgb(170, 82, 62), M.Plaster)
	end
	for k = 0, 2 do
		Props.deco(Util.part(m, "Window", V(1.8, 2.6, 0.5), CFrame.new(b + V(0, 11 + k * 11, 6.2 - k * 0.7)), WARM, M.Neon), false)
	end
	Util.part(m, "Door", V(3.4, 6, 0.6), CFrame.new(b + V(0, 5, 6.5)), DARK, M.WoodPlanks)
	Util.cyl(m, "Gallery", 1, 14, CFrame.new(b + V(0, 44.5, 0)) * up, DARK, M.Wood)
	for k = 1, 12 do
		local a = k / 12 * 6.28
		Props.deco(Util.part(m, "GalleryPost", V(0.3, 2.6, 0.3), CFrame.new(b + V(math.cos(a) * 6.5, 46.2, math.sin(a) * 6.5)), DARK, M.Wood), false)
		local a2 = (k + 1) / 12 * 6.28
		Props.deco(Util.rod(m, "GalleryRail", b + V(math.cos(a) * 6.5, 47.4, math.sin(a) * 6.5), b + V(math.cos(a2) * 6.5, 47.4, math.sin(a2) * 6.5), 0.3, DARK, M.Wood), false)
	end
	local glass = Util.cyl(m, "Lamp", 6, 6, CFrame.new(b + V(0, 48, 0)) * up, rgb(255, 222, 150), M.Neon)
	Util.light(glass, 4, 60, WARM)
	for k = 1, 6 do
		local a = k / 6 * 6.28
		Util.part(m, "LampBar", V(0.4, 6.2, 0.4), CFrame.new(b + V(math.cos(a) * 3.3, 48, math.sin(a) * 3.3)), DARK, M.Metal)
	end
	local top = cone(m, V(10, 6, 10), CFrame.new(b + V(0, 54, 0)), rgb(150, 66, 48))
	top.Material = M.WoodPlanks
	-- dönen ışık huzmesi (client: SwampAtmosphere, tag SwampSpin)
	local spin = Instance.new("Model")
	spin.Name = "LightBeam"
	for _, s in { -1, 1 } do
		local ray = Props.deco(Util.part(spin, "Ray", V(2.2, 2.2, 70), CFrame.new(b + V(0, 48, s * 37)), rgb(255, 226, 160), M.Neon), false)
		ray.Transparency = 0.93
	end
	spin.WorldPivot = CFrame.new(b + V(0, 48, 0))
	spin:SetAttribute("SpinSpeed", 14)
	CollectionService:AddTag(spin, "SwampSpin")
	spin.Parent = m

	-- ASMA KÖPRÜ
	local br = model(f, "RopeBridge")
	local P = H.plaza
	local ax, az = L[1] + L[3] - 2, L[2] + 8
	local A = W(ax, gy(ax, az) + 0.3, az)
	local B = W(P.x0, H.deckY, P.z0 + 12)
	local flat = V(B.X - A.X, 0, B.Z - A.Z)
	local side = V(-flat.Z, 0, flat.X).Unit
	local function at(t)
		return A:Lerp(B, t) - V(0, 4 * 4 * t * (1 - t), 0)
	end
	local n = math.floor((B - A).Magnitude / 1.9)
	for k = 1, n do
		local p0, p1 = at((k - 1) / n), at(k / n)
		Util.part(br, "BridgePlank", V(7 + rng:NextNumber(-0.4, 0.4), 0.5, (p1 - p0).Magnitude - 0.15), CFrame.lookAt((p0 + p1) / 2 - V(0, 0.25, 0), p1 - V(0, 0.25, 0)) * CFrame.Angles(0, rng:NextNumber(-0.03, 0.03), 0), pick(rng, PLANKS), M.WoodPlanks)
	end
	for _, s in { -1, 1 } do
		local off = side * s * 3.7
		for k = 1, 12 do
			local p0, p1 = at((k - 1) / 12) + off, at(k / 12) + off
			Util.rod(br, "HandRope", p0 + V(0, 3.6, 0), p1 + V(0, 3.6, 0), 0.35, ROPE, M.Fabric)
			Props.deco(Util.rod(br, "FootRope", p0, p1, 0.35, ROPE, M.Fabric))
			Props.deco(Util.rod(br, "Hanger", p1, p1 + V(0, 3.6, 0), 0.18, ROPE, M.Fabric), false)
			if k % 4 == 2 then
				local l = Props.lantern(br, CFrame.new(p1 + side * s * 0.6 + V(0, 2.2, 0)), 0.9)
				l:FindFirstChildWhichIsA("PointLight", true).Color = WARM
			end
		end
		for _, e in { A, B } do
			local p = e + off
			Util.pole(br, "BridgePost", p.X, p.Z, p.Y - 5, p.Y + 8, 1.5, DARK, M.Wood)
			Props.deco(Util.cyl(br, "PostRope", 1.4, 1.8, CFrame.new(p + V(0, 3.6, 0)) * up, ROPE, M.Fabric))
		end
	end
	for _, e in { A, B } do
		Util.beam(br, "GateBeam", e - side * 5 + V(0, 7.6, 0), e + side * 5 + V(0, 7.6, 0), 0.9, 0.9, DARK, M.Wood)
		local l = Props.lantern(br, CFrame.new(e + V(0, 5.8, 0)), 1.2)
		l:FindFirstChildWhichIsA("PointLight", true).Color = WARM
	end
end

local function priceSign(parent, cf, b)
	local m = model(parent, "PriceSign")
	m:SetAttribute("BoatId", b.id)
	for _, s in { -1, 1 } do
		Util.part(m, "Post", V(0.7, 8, 0.7), cf * CFrame.new(s * 5.5, 4, 0), DARK, M.Wood)
	end
	local board = Util.part(m, "Board", V(10.4, 5, 0.6), cf * CFrame.new(0, 5.4, 0), rgb(108, 74, 46), M.WoodPlanks)
	Util.part(m, "Roof", V(12.8, 0.4, 2), cf * CFrame.new(0, 8.3, 0), DARK, M.WoodPlanks)
	local coins = tostring(b.price):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")
	local price = if b.price > 0 then "$" .. coins else ""
	if b.pearls then
		price ..= (if price ~= "" then " / " else "") .. b.pearls .. " PEARLS"
	end
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local g = Instance.new("SurfaceGui")
		g.Face = face
		g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		g.PixelsPerStud = 40
		g.LightInfluence = 0.3
		g.Parent = board
		for _, r in { { b.name, 0.06, 0.38, rgb(255, 232, 180) }, { b.info, 0.45, 0.2, rgb(226, 208, 176) }, { price, 0.66, 0.3, rgb(255, 206, 84) } } do
			local t = Instance.new("TextLabel")
			t.BackgroundTransparency = 1
			t.Position, t.Size = UDim2.fromScale(0.05, r[2]), UDim2.fromScale(0.9, r[3])
			t.Text, t.TextColor3, t.TextScaled, t.Font = r[1], r[4], true, Enum.Font.FredokaOne
			t.Parent = g
		end
	end
	return m
end

local function pier(ctx, f, rng)
	local H, W = ctx.C.Harbor, ctx.W
	local P, y = H.plaza, H.deckY
	local m = model(f, "Pier")
	-- kıyıdan meydana geniş giriş + kapı
	platform(ctx, m, "Causeway", -13, 13, P.z1, 992, y, true, rng)
	for _, s in { -1, 1 } do
		local p = W(s * 11.5, y, 986)
		Util.part(m, "GateBase", V(3.4, 4, 3.4), CFrame.new(p + V(0, 1.6, 0)), STONES[1], M.Cobblestone)
		Util.pole(m, "GatePost", p.X, p.Z, y, y + 17, 1.6, DARK, M.Wood)
		-- üst kiriş yok: patikadan gemilere ve denize bakış kapanmasın
		Util.beam(m, "GateArm", W(s * 11.5, y + 16, 986), W(s * 8, y + 16, 986), 0.8, 0.8, DARK, M.Wood)
		Props.lantern(m, CFrame.new(W(s * 8.4, y + 13.6, 986)), 1.6)
		for z = 968, P.z1 + 12, -22 do
			lamp(m, W(s * 12, y, z), s * math.pi / 2, 9.5)
		end
		for z = 957, P.z1 + 8, -22 do
			edgePost(ctx, m, s * 12.6, z, y)
		end
	end
	task.wait()

	-- ana meydan
	platform(ctx, m, "Plaza", P.x0, P.x1, P.z0, P.z1, y, false, rng)
	task.wait()
	-- üst kat: Shipwright alanı (NPC yok)
	local uy = y + 2.4
	platform(ctx, m, "ShipwrightDeck", 64, 122, P.z1, P.z1 + 32, uy, true, rng)
	stairs(m, W(93, y, P.z1 - 3.4), W(93, uy, P.z1), 16, 4)
	local sw = model(m, "ShipwrightArea")
	local sc = CFrame.new(W(93, uy, P.z1 + 22))
	for _, sx in { -1, 1 } do
		for _, z in { -7, 7 } do
			Util.part(sw, "Post", V(1, z < 0 and 11 or 13.4, 1), sc * CFrame.new(sx * 13, (z < 0 and 11 or 13.4) / 2, z), DARK, M.Wood)
		end
	end
	for k = 0, 6 do
		Util.part(sw, "Awning", V(28 / 7, 0.3, 17), sc * CFrame.new(-14 + (k + 0.5) * 4, 12.4, -0.4) * CFrame.Angles(math.rad(-9.5), 0, 0), k % 2 == 0 and rgb(214, 186, 136) or rgb(170, 70, 52), M.Fabric)
	end
	Util.part(sw, "Counter", V(14, 3.4, 2.4), sc * CFrame.new(0, 1.7, -3), PLANKS[1], M.WoodPlanks)
	Util.part(sw, "CounterTop", V(15, 0.4, 3.2), sc * CFrame.new(0, 3.6, -3), DARK, M.Wood)
	Props.shipWheel(sw, sc * CFrame.new(0, 7.4, 7), 1.8)
	for _, sx in { -1, 1 } do
		Props.lantern(sw, sc * CFrame.new(sx * 8, 9.6, -6.6), 1.2)
	end
	local ss = Util.part(sw, "Sign", V(13, 2.4, 0.5), sc * CFrame.new(0, 12.6, -9.2), rgb(108, 74, 46), M.WoodPlanks)
	Util.sign(ss, Enum.NormalId.Front, "SHIPWRIGHT", rgb(255, 226, 160))
	Util.zone(sw, "ShipwrightSpot", V(4, 1, 4), sc * CFrame.new(0, 0.5, 1))
	for k = 1, 5 do
		Util.part(sw, "Lumber", V(1.4, 1, 14), sc * CFrame.new(19 + (k - 1) % 3 * 1.5, 0.5 + math.floor((k - 1) / 3) * 1.02, 0), pick(rng, PLANKS), M.Wood)
	end
	-- vinç
	local cb = W(70, uy, P.z1 + 6)
	Util.pole(sw, "CraneMast", cb.X, cb.Z, uy, uy + 22, 1.6, DARK, M.Wood)
	local tip = cb + V(-14, 23, -2)
	Util.rod(sw, "CraneBoom", cb + V(0, 9, 0), tip, 1.1, DARK, M.Wood)
	Props.deco(Util.rod(sw, "CraneStay", cb + V(0, 22, 0), tip, 0.3, ROPE, M.Fabric))
	Props.deco(Util.rod(sw, "CraneRope", tip, tip - V(0, 11, 0), 0.25, ROPE, M.Fabric))
	Util.part(sw, "CraneCrate", V(4, 3.4, 4), CFrame.new(tip - V(0, 12.7, 0)), PLANKS[2], M.WoodPlanks)

	-- alt kat: balıkçı platformu
	local ly = y - 4
	platform(ctx, m, "FishingDeck", -84, -34, P.z1, P.z1 + 24, ly, true, rng)
	-- meydandan aşağı inen merdiven
	stairs(m, W(-40, ly, P.z1 + 9), W(-40, y, P.z1 + 0.5), 9, 6)
	for k = 0, 1 do
		Util.pole(m, "NetPole", W(-80 + k * 14, 0, 0).X, W(0, 0, P.z1 + 21).Z, ly, ly + 8, 0.6, DARK, M.Wood)
	end
	Props.net(m, CFrame.new(W(-73, ly + 5, P.z1 + 21)), 13, 5.5)
	Props.crateStack(m, CFrame.new(W(-58, ly, P.z1 + 18)), rng, 4)
	Props.rodStand(m, CFrame.new(W(-66, ly, P.z1 + 4)), rng)
	Props.bucket(m, CFrame.new(W(-62, ly, P.z1 + 5)), true)
	lamp(m, W(-82, ly, P.z1 + 22), math.rad(-135), 9)
	task.wait()

	-- meydandaki yükler, ağlar, fenerler
	for _, c in { { -100, 896 }, { -96.5, 897 }, { -98, 893.5 }, { 34, 897 }, { 37, 898 }, { 126, 896 }, { 123, 898 }, { 50, 868 } } do
		Props.barrel(m, CFrame.new(W(c[1], y, c[2])), rng)
	end
	for _, c in { { -106, 896, 4 }, { -106.5, 891, 3.2 }, { 42, 896, 4 }, { 46.5, 897, 3.2 }, { -26, 897, 3.6 }, { 127, 890, 3.6 } } do
		Util.part(m, "Crate", V(c[3], c[3], c[3]), CFrame.new(W(c[1], y + c[3] / 2, c[2])) * CFrame.Angles(0, rng:NextNumber(-0.3, 0.3), 0), pick(rng, PLANKS), M.WoodPlanks)
	end
	Util.part(m, "Crate", V(3, 3, 3), CFrame.new(W(-106, y + 5.5, 896)) * CFrame.Angles(0, 0.5, 0), PLANKS[3], M.WoodPlanks)
	Props.net(m, CFrame.new(W(-27, y + 0.3, 892)) * CFrame.Angles(math.rad(86), 0, 0), 8, 5)
	for _, x in { -30, 30, 56, -92 } do
		Props.coil(m, CFrame.new(W(x, y, 870)), 1.5)
	end
	for _, x in { -112, -62, -24, 28, 62 } do
		lamp(m, W(x, y, P.z1 - 1.4), 0, 10)
	end
	lamp(m, W(130, y, P.z1 - 1.4), math.pi / 4, 10)
	for x = P.x0 + 6, P.x1 - 2, 17 do
		local clear = true
		for _, b in H.berths do
			if math.abs(x - b.x) < b.w / 2 + 2 then
				clear = false
			end
		end
		if clear then
			edgePost(ctx, m, x, P.z0 + 0.6, y)
		end
	end
	task.wait()

	-- 3 RIHTIM: parmak iskele, sağ yanında gemi, başında fiyat tabelası
	local bf = model(f, "Berths")
	-- görünmez güverte parçaları: DockService bunlara merdiven ve "Board boat" noktası koyar
	local jetties = Instance.new("Folder")
	jetties.Name = "Jetties"
	jetties.Parent = f
	for i, b in H.berths do
		local bm = model(bf, "Berth" .. i)
		bm:SetAttribute("BoatId", b.id)
		bm:SetAttribute("Price", b.price)
		local zt = P.z0 - b.len
		platform(ctx, bm, "Finger", b.x - b.w / 2, b.x + b.w / 2, zt, P.z0, y, true, rng)
		local jetty = Util.zone(jetties, "Jetty" .. i, V(b.w, 0.8, b.len), CFrame.new(W(b.x, y - 0.4, zt + b.len / 2)))
		jetty.Material = M.WoodPlanks
		for z = P.z0 - 12, zt + 1, -16 do
			edgePost(ctx, bm, b.x - b.w / 2 + 0.6, z, y)
			edgePost(ctx, bm, b.x + b.w / 2 - 0.6, z - 4, y)
		end
		for z = P.z0 - 22, zt + 4, -30 do
			lamp(bm, W(b.x - b.w / 2 + 1, y, z), -math.pi / 2, 9.5)
		end
		lamp(bm, W(b.x, y, zt + 1.4), 0, 10.5)
		Props.coil(bm, CFrame.new(W(b.x - b.w / 4, y, zt + 7)), 1.4)

		local s = Ships.Specs[b.id]
		local sx = b.x + b.w / 2 + 2 + s.W / 2
		local sz = P.z0 - 7 - s.L / 2
		local ship, info = Ships.Build(bm, CFrame.new(W(sx, 0, sz)), b.id)
		ship:SetAttribute("BoatId", b.id)
		-- ServerStorage.ShipTemplates.<id> varsa (model kütüphanesinden / Meshy'den) kod gemisinin yerine o konur:
		-- boyu kod gemisinin boyuna ölçeklenir, iskele tarafındaki kenarı aynı hizaya getirilir. Ölçüler (info) kod gemisinden kalır.
		local tpl = game:GetService("ServerStorage"):FindFirstChild("ShipTemplates")
		tpl = tpl and tpl:FindFirstChild(b.id)
		if tpl then
			local function lowMinX(m)
				local mn = math.huge
				for _, d in m:GetDescendants() do
					if d:IsA("BasePart") and d.Position.Y < 8 then
						mn = math.min(mn, d.Position.X - d.Size.X / 2)
					end
				end
				return mn
			end
			-- Ege (13 Ara): vitrinde satın alınan geminin aynısı durur
			local n = BoatModels.Build(b.id, ship:GetPivot(), true)
			n:PivotTo(n:GetPivot() + V(lowMinX(ship) - lowMinX(n) + 0.5, 0, 0))
			-- kıç/baş ucu rıhtımdan 7 stud içeride
			local ncf, nsz = n:GetBoundingBox()
			n:PivotTo(n:GetPivot() + V(0, 0, (W(0, 0, P.z0 - 7).Z) - (ncf.Position.Z + nsz.Z / 2)))
			n:SetAttribute("BoatId", b.id)
			n.Parent = bm
			ship:Destroy()
			ship = n
		end
		-- halatlar: iskele babası -> küpeşte
		for _, t in { 0.12, 0.72 } do
			local z = sz + info.zAt(t, 1)
			Props.bollard(bm, CFrame.new(W(b.x + b.w / 2 - 1.6, y, z)))
			Props.deco(Util.rod(bm, "MooringRope", W(b.x + b.w / 2 - 1.6, y + 1.2, z), W(sx - info.xAt(t, info.topAt(t)), info.topAt(t), z), 0.3, ROPE, M.Fabric))
		end
		-- borda iskelesi: parmak iskeleden küpeştenin üstüne, oradan güverteye
		local gt = 0.5
		local gz = sz + info.zAt(gt, 1)
		local rail = info.topAt(gt) + 0.4
		local railX = sx - info.xAt(gt, info.topAt(gt))
		local from, over = W(b.x + b.w / 2 - 4, y, gz), W(railX + 0.8, rail, gz)
		Util.beam(bm, "Gangplank", from, over, 4, 0.4, PLANKS[3], M.WoodPlanks)
		Util.beam(bm, "Gangplank", over, W(railX + 5, info.deckY + 0.1, gz), 4, 0.4, PLANKS[1], M.WoodPlanks)
		-- küçük teknenin tabelası yana kayar, yoksa tekneyi kapatır
		priceSign(bm, CFrame.new(W(sx + (s.W < 12 and 12 or 0), y, P.z0 + 2.4)), b)
		task.wait()
	end
	-- oyuncunun kendi teknesi için yer tabelası
	local vs = Util.part(m, "VisitorSign", V(7, 2, 0.5), CFrame.new(W(-98, y + 5, P.z0 + 1.6)), rgb(108, 74, 46), M.WoodPlanks)
	Util.part(m, "VisitorPost", V(0.6, 6, 0.6), CFrame.new(W(-98, y + 3, P.z0 + 2)), DARK, M.Wood)
	Util.sign(vs, Enum.NormalId.Back, "YOUR BOAT", rgb(255, 226, 160))
	Util.sign(vs, Enum.NormalId.Front, "YOUR BOAT", rgb(255, 226, 160))
end

local function plants(ctx, f, rng)
	local m = Instance.new("Folder")
	m.Name = "Plants"
	m.Parent = f
	local H, W, gy = ctx.C.Harbor, ctx.W, ctx.gy
	local placed = {}
	local function free(x, z, gap)
		for _, p in placed do
			if (p[1] - x) ^ 2 + (p[2] - z) ^ 2 < gap * gap then
				return false
			end
		end
		return true
	end
	-- çamlar: sırtın üstü ve arkası
	local count, tries = 0, 0
	while count < 95 and tries < 900 do
		tries += 1
		local i = rng:NextInteger(2, #H.ridge - 2)
		local a, b = H.ridge[i], H.ridge[i + 1]
		local t = rng:NextNumber()
		local len = math.sqrt((a[1] - b[1]) ^ 2 + (a[2] - b[2]) ^ 2)
		-- sırt çizgisi batıdan güneye, doğuya döner: (dz, -dx) koyun içi; s < 0 dışarı
		local s = rng:NextNumber(-70, 10)
		local x = lerp(a[1], b[1], t) + (b[2] - a[2]) / len * s
		local z = lerp(a[2], b[2], t) - (b[1] - a[1]) / len * s
		local g = gy(x, z)
		if g > 4 and not nearPath(H, x, z, 8) and free(x, z, 9) then
			table.insert(placed, { x, z })
			pine(m, W(x, g, z), rng:NextNumber(0.8, 1.25), rng)
			count += 1
			if count % 12 == 0 then
				task.wait()
			end
		end
	end
	-- palmiyeler: kumsal kenarı ve kampın çevresi
	for _, c in { { -100, 985 }, { -84, 1000 }, { -118, 1030 }, { -104, 1078 }, { -22, 1112 }, { 24, 1118 }, { 92, 1070 }, { 104, 1034 }, { 98, 1000 }, { 118, 985 }, { 78, 998 }, { 130, 968 }, { -196, 850 } } do
		if not nearPath(H, c[1], c[2], 2) then
			Decor.palm(m, W(c[1], gy(c[1], c[2]), c[2]), rng)
		end
	end
	for _ = 1, 46 do
		local x, z = rng:NextNumber(-125, 125), rng:NextNumber(1000, 1130)
		local g = gy(x, z)
		local d = math.sqrt(x * x + (z - 1050) ^ 2)
		if d > 78 and g > 5 and g < 20 and not nearPath(H, x, z, 5) then
			if rng:NextNumber() < 0.6 then
				Decor.bush(m, W(x, g, z), rng)
			else
				Decor.fern(m, W(x, g, z), rng)
			end
		end
	end
	ctx.fireflies(m, W(0, 14, 1070), V(200, 14, 110), 8)
	-- sis perdesi: koyun dışında, ağzının önünde
	for k = -2, 2 do
		local z = Util.zone(m, "SeaMist", V(150, 4, 60), CFrame.new(W(k * 150, 5, 610)))
		local e = Instance.new("ParticleEmitter")
		e.Shape = Enum.ParticleEmitterShape.Box
		e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
		e.Texture = "rbxasset://textures/particles/smoke_main.dds"
		e.Rate = 1.2
		e.Lifetime = NumberRange.new(12, 18)
		e.Speed = NumberRange.new(0.5, 2)
		e.SpreadAngle = Vector2.new(180, 20)
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 24), NumberSequenceKeypoint.new(1, 48) })
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.82), NumberSequenceKeypoint.new(0.7, 0.82), NumberSequenceKeypoint.new(1, 1) })
		e.Color = ColorSequence.new(rgb(168, 188, 176))
		e.RotSpeed = NumberRange.new(-4, 4)
		e.Rotation = NumberRange.new(0, 360)
		e.Parent = z
	end
end

function Harbor.Props(ctx, root)
	local f = Util.fresh("Model", "Harbor", root)
	local rng = Random.new(1001)
	paths(ctx, f, rng)
	camp(ctx, f, rng)
	enchantArea(ctx, f, rng)
	headland(ctx, f, rng)
	pier(ctx, f, rng)
	plants(ctx, f, rng)
	return f
end

return Harbor
