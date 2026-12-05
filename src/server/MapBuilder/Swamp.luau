--!nonstrict
-- 3. ada: Shrouded Swamp (Bataklık & Savaş Takımadası). Ayarlar: Config/Swamp.luau
-- Kurulanlar: arazi (deniz, adalar, Lanetli Koy kayalıkları, orman sınırı), Workspace.Swamp (yapılar, ağaçlar, efektler,
-- işaretler), Workspace.SeaMapDestinations.Swamp / Swamp_Boat.
-- Studio command bar:  require(game.ServerScriptService.Server.MapBuilder).Swamp(stage)
--   stage = nil (hepsi) | "terrain" | "props" | "harbor" | "cove" | "jade" | "ruin" | "outer" | "forest" | "markers"
-- Sandıklar HENÜZ konmadı: yerleri Workspace.Swamp.Markers içinde ChestSpot parçaları (görünmez).
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local Terrain = Workspace.Terrain
local Util = require(script.Parent.Util)

local Swamp = {}

local SAND, MUD, GROUND, LEAFY, GRASS, ROCK, SLATE, BASALT =
	Enum.Material.Sand, Enum.Material.Mud, Enum.Material.Ground, Enum.Material.LeafyGrass, Enum.Material.Grass,
	Enum.Material.Rock, Enum.Material.Slate, Enum.Material.Basalt
local WATER, AIR = Enum.Material.Water, Enum.Material.Air
local BOTTOM = -44

-- Renkler
local BARK = Color3.fromRGB(74, 60, 46)
local BARK2 = Color3.fromRGB(92, 76, 58)
local DEADWOOD = Color3.fromRGB(110, 106, 96)
local LEAVES = { Color3.fromRGB(52, 92, 48), Color3.fromRGB(64, 104, 52), Color3.fromRGB(44, 80, 46), Color3.fromRGB(72, 110, 58) }
local VINE = Color3.fromRGB(58, 96, 50)
local MOSS = Color3.fromRGB(86, 120, 62)
local GLOW = { Color3.fromRGB(120, 255, 110), Color3.fromRGB(80, 255, 200), Color3.fromRGB(170, 255, 90) }
local PLANK = Color3.fromRGB(118, 84, 56)
local PLANK_OLD = Color3.fromRGB(84, 72, 58)
local DARK = Color3.fromRGB(58, 42, 30)
local IRON = Color3.fromRGB(56, 54, 52)
local FIRE = Color3.fromRGB(255, 150, 60)
local FIRELIGHT = Color3.fromRGB(255, 135, 50) -- sıcak turuncu fener ışığı
local JADE = Color3.fromRGB(82, 132, 108)
local JADE_DARK = Color3.fromRGB(58, 100, 82)
local RUIN = Color3.fromRGB(76, 76, 82)
local RUIN_DARK = Color3.fromRGB(54, 54, 60)
local SPECTRAL = Color3.fromRGB(70, 240, 210)

local O, C

local function cfg()
	return require(ReplicatedStorage.Shared.Config.Swamp:Clone())
end

local function W(x, y, z)
	return Vector3.new(O.X + x, y, O.Z + z)
end

-- arazi yüksekliği (su yok sayılır). fromY: ışının başladığı yükseklik
local function gy(x, z, fromY)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { Terrain }
	params.IgnoreWater = true
	local top = fromY or 260
	local r = Workspace:Raycast(Vector3.new(O.X + x, top, O.Z + z), Vector3.new(0, -(top + 60), 0), params)
	return r and r.Position.Y or BOTTOM
end

local function gp(x, z, dy)
	return W(x, gy(x, z) + (dy or 0), z)
end

local function noCollide(m)
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") then
			p.CanCollide = false
		end
	end
end

local function shadowless(p)
	p.CastShadow = false
	return p
end

-- =====================================================================================
-- ARAZİ
-- =====================================================================================

local function column(x, z, radius, top, mat)
	Terrain:FillCylinder(CFrame.new(O.X + x, (top + BOTTOM) / 2, O.Z + z), top - BOTTOM, radius, mat)
end
local function ball(x, y, z, r, mat)
	Terrain:FillBall(Vector3.new(O.X + x, y, O.Z + z), r, mat)
end

-- Ada: daireler {x, z, r}; kıyıdan deniz dibine yumuşak yamaç (Atoll.land ile aynı mantık)
local LR = Random.new(303)
local function land(discs, topMat, o)
	o = o or {}
	local H = o.height or 5
	local slope = o.slope or 1.5
	local mid = o.mid or GROUND
	local f = {}
	for i = 1, #discs do
		f[i] = 1 + LR:NextNumber(-0.14, 0.14)
	end
	local n = 0
	local y = -40
	while y < H - 0.5 do
		local mat = y < 1.5 and (o.shore or MUD) or mid
		for i, d in discs do
			column(d[1], d[2], d[3] + (H - y) * slope * f[i], y, mat)
			n += 1
			if n % 100 == 0 then
				task.wait()
			end
		end
		y += 2.5
	end
	for _, d in discs do
		column(d[1], d[2], d[3], H, topMat)
	end
end

-- yüzeyde farklı zemin lekeleri (çamur, yaprak, kaya)
local function patches(cx, cz, r, mats, count, H, rng, rmin, rmax)
	for _ = 1, count do
		local a = rng:NextNumber(0, math.pi * 2)
		local d = math.sqrt(rng:NextNumber()) * r * 0.85
		Terrain:FillCylinder(CFrame.new(O.X + cx + math.cos(a) * d, H - 1.2, O.Z + cz + math.sin(a) * d), 2.6, rng:NextNumber(rmin, rmax), mats[rng:NextInteger(1, #mats)])
	end
end

-- yumuşak tümsek (küresel kalıp)
local function mound(x, z, h, R, mat, base)
	local rho = (R * R + h * h) / (2 * h)
	ball(x, (base or 5) + h - rho, z, rho, mat)
end

-- açıya bağlı, kesintisiz (0 = 2π) gürültü
local function angNoise(a, freq, seed)
	return math.noise(math.cos(a) * freq + 11.3, math.sin(a) * freq + 7.7, seed)
end
local function angDiff(a, b)
	return math.abs(((a - b + math.pi) % (2 * math.pi)) - math.pi)
end

-- Deniz kayası kulesi (sea stack): eğik, katmanlı, sivri tepeli; tabandan yukarı üst üste bloklar
local function seaStack(x, z, h, w, rng)
	local mats = { ROCK, SLATE, BASALT, ROCK, SLATE }
	local tiers = rng:NextInteger(3, 5)
	local base = CFrame.new(O.X + x, BOTTOM, O.Z + z)
		* CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0)
		* CFrame.Angles(rng:NextNumber(-0.22, 0.22), 0, rng:NextNumber(-0.22, 0.22))
	local total = h - BOTTOM
	local used = 0
	local ww, dd = w, w * rng:NextNumber(0.55, 0.85)
	for k = 1, tiers do
		local th
		if k == tiers then
			th = total - used
		else
			th = (total - used) / (tiers - k + 1) * rng:NextNumber(0.75, 1.2)
		end
		local cf = base * CFrame.new(0, th / 2, 0)
		Terrain:FillBlock(cf, Vector3.new(ww, th + 3, dd), mats[rng:NextInteger(1, #mats)])
		-- katman sırtı: biraz taşan ince sert tabaka
		if k < tiers and rng:NextNumber() < 0.75 then
			Terrain:FillBlock(base * CFrame.new(rng:NextNumber(-1.5, 1.5), th, rng:NextNumber(-1.5, 1.5)), Vector3.new(ww * 1.14, 3, dd * 1.14), BASALT)
		end
		used += th
		base = base
			* CFrame.new(rng:NextNumber(-ww * 0.12, ww * 0.12), th, rng:NextNumber(-dd * 0.12, dd * 0.12))
			* CFrame.Angles(rng:NextNumber(-0.08, 0.08), rng:NextNumber(-0.5, 0.5), rng:NextNumber(-0.08, 0.08))
		ww *= rng:NextNumber(0.66, 0.84)
		dd *= rng:NextNumber(0.66, 0.84)
	end
	-- sivri tepe
	local spike = rng:NextNumber(6, 14) + ww * 0.6
	Terrain:FillWedge(base * CFrame.new(0, spike / 2 - 1, 0), Vector3.new(ww * 0.8, spike, dd), mats[rng:NextInteger(1, #mats)])
end

-- kaya kulesi grubu: bir uzun kule + çevresinde daha kısa, eğik kayalar + su yüzeyini kıran ufak taşlar
local function seaCluster(x, z, r, rng)
	local n = rng:NextInteger(3, 6)
	for k = 1, n do
		local a = rng:NextNumber(0, math.pi * 2)
		local d = k == 1 and rng:NextNumber(0, r * 0.15) or rng:NextNumber(r * 0.25, r * 0.8)
		local h = k == 1 and (r * rng:NextNumber(0.45, 0.7) + 18) or rng:NextNumber(6, r * 0.42 + 8)
		local w = k == 1 and rng:NextNumber(22, 34) or rng:NextNumber(10, 22)
		seaStack(x + math.cos(a) * d, z + math.sin(a) * d, h, w, rng)
	end
	for _ = 1, n + 2 do
		local a = rng:NextNumber(0, math.pi * 2)
		local d = rng:NextNumber(r * 0.3, r * 1.1)
		local s = rng:NextNumber(6, 13)
		Terrain:FillBlock(
			CFrame.new(O.X + x + math.cos(a) * d, rng:NextNumber(-3, 1.5), O.Z + z + math.sin(a) * d) * CFrame.Angles(rng:NextNumber(-0.6, 0.6), rng:NextNumber(0, 6.28), rng:NextNumber(-0.6, 0.6)),
			Vector3.new(s, s * rng:NextNumber(0.6, 1.2), s * rng:NextNumber(0.6, 1)),
			rng:NextNumber() < 0.5 and SLATE or ROCK
		)
	end
	-- su altındaki dağınık taban
	for _ = 1, 3 do
		ball(x + rng:NextNumber(-r * 0.4, r * 0.4), -32, z + rng:NextNumber(-r * 0.4, r * 0.4), r * rng:NextNumber(0.3, 0.5), ROCK)
	end
end

function Swamp.Sea()
	-- bütün alan temizlenir, sonra tamamı su + çamur taban (kıyıyı Border çizer)
	local R = C.Clear
	local tile = 200
	-- kenarın 160 stud dışını da boşalt (eski kurulumlardan taşan arazi parçaları kalmasın)
	local M = 160
	local cxm, czm = O.X + (R.x0 + R.x1) / 2, O.Z + (R.z0 + R.z1) / 2
	local wx, wz = R.x1 - R.x0, R.z1 - R.z0
	for _, s in { { 0, -(wz + M) / 2, wx + 2 * M, M }, { 0, (wz + M) / 2, wx + 2 * M, M }, { -(wx + M) / 2, 0, M, wz }, { (wx + M) / 2, 0, M, wz } } do
		Terrain:FillBlock(CFrame.new(cxm + s[1], 300, czm + s[2]), Vector3.new(s[3], 720, s[4]), AIR)
		task.wait()
	end
	for x = R.x0, R.x1 - 1, tile do
		for z = R.z0, R.z1 - 1, tile do
			local w, d = math.min(tile, R.x1 - x), math.min(tile, R.z1 - z)
			local cx, cz = O.X + x + w / 2, O.Z + z + d / 2
			Terrain:FillBlock(CFrame.new(cx, 300, cz), Vector3.new(w, 720, d), AIR)
			Terrain:FillBlock(CFrame.new(cx, C.SeabedY - 4, cz), Vector3.new(w, 8, d), MUD)
			Terrain:FillBlock(CFrame.new(cx, C.SeabedY / 2, cz), Vector3.new(w, -C.SeabedY, d), WATER)
		end
		task.wait()
	end
end

-- KIYI ŞEKLİ: elips + açıya bağlı gürültü + koylar (fiyortlar) ve burunlar. Liman tarafı sakin.
local function coastR(a)
	local K = C.Coast
	local ca, sa = math.cos(a), math.sin(a)
	local base = (K.a * K.b) / math.sqrt((K.b * ca) ^ 2 + (K.a * sa) ^ 2)
	local damp = 1
	for _, c in K.calm do
		damp = math.min(damp, math.clamp(angDiff(a, math.rad(c[1])) / math.rad(c[2]), 0.25, 1))
	end
	local r = base * (1 + damp * (0.48 * angNoise(a, 1.4, 0.37) + 0.14 * angNoise(a, 4.2, 1.91)))
	for _, b in K.bays do -- {derece, genişlik (derece), derinlik: + koy (su karaya girer), - burun}
		r += b[3] * math.exp(-(angDiff(a, math.rad(b[1])) / math.rad(b[2])) ^ 2)
	end
	return r
end
Swamp.CoastR = coastR

-- kıyıya işaretli uzaklık: + kara, - deniz
local function shoreDist(x, z)
	local K = C.Coast
	local dx, dz = x - K.cx, z - K.cz
	local d = math.sqrt(dx * dx + dz * dz) - coastR(math.atan2(dz, dx))
	return d + math.noise(x / 140, z / 140, 3.3) * 50 + math.noise(x / 45, z / 45, 7.1) * 16
end
Swamp.ShoreDist = shoreDist

-- kıyı dışındaki arazinin yüksekliği (formül; ışın atmadan)
local function borderTop(px, pz, d)
	d = d or shoreDist(px, pz)
	if d < 0 then
		return math.max(d * 0.55, -38), 0, 0
	end
	local hills = math.max(0, math.noise(px / 260, pz / 260, 1.7)) * 34 * math.clamp(d / 220, 0, 1)
	-- dış kenara doğru yükselen ormanlı tepeler (haritanın sonu görünmesin)
	local rise = math.min(math.max(0, d - 260) * 0.38, 95)
	return math.min(1.5 + d * 0.06, 9) + hills + rise + math.noise(px / 60, pz / 60, 4.4) * 2.5, hills, rise
end

function Swamp.Border()
	local R = C.Clear
	local cell = 16
	local n = 0
	for x = R.x0, R.x1 - cell, cell do
		for z = R.z0, R.z1 - cell, cell do
			local px, pz = x + cell / 2, z + cell / 2
			local d = shoreDist(px, pz)
			if d > -70 then
				local top, hills, rise = borderTop(px, pz, d)
				local mat
				if d < 0 then
					mat = MUD
				else
					local q = math.noise(px / 70, pz / 70, 9.9)
					if top < 3 then
						mat = MUD
					elseif hills + rise > 14 then
						mat = q > 0.15 and ROCK or LEAFY
					else
						mat = q > 0.25 and MUD or (q > -0.2 and LEAFY or GRASS)
					end
				end
				Terrain:FillBlock(CFrame.new(O.X + px, (BOTTOM + top) / 2, O.Z + pz), Vector3.new(cell, top - BOTTOM, cell), mat)
				n += 1
				if n % 500 == 0 then
					task.wait()
				end
			end
		end
	end
	-- sık orman tacı: kıyının gerisinde iç içe geçmiş yeşil tümsekler (uzaktan yoğun mangrov ormanı gibi görünür)
	local rng = Random.new(707)
	local H, K = C.Harbor, C.Cove
	local step = 44
	for x = R.x0 + 40, R.x1 - 40, step do
		for z = R.z0 + 40, R.z1 - 40, step do
			local px, pz = x + rng:NextNumber(-16, 16), z + rng:NextNumber(-16, 16)
			local d = shoreDist(px, pz)
			local nearHarbor = math.abs(px - H.x) < 330 and pz > H.z - 300
			local nearCove = (px - K.x) ^ 2 + (pz - K.z) ^ 2 < (K.innerR * 1.3 + K.wallR) ^ 2
			if d > 70 and not nearHarbor and not nearCove then
				local g = borderTop(px, pz, d) -- ışın değil formül: tümsekler üst üste binip kule olmasın
				local r = rng:NextNumber(20, 36)
				local mat = rng:NextNumber() < 0.8 and LEAFY or GRASS
				ball(px, g + r * rng:NextNumber(0.35, 0.7), pz, r, mat)
				n += 1
				if n % 300 == 0 then
					task.wait()
				end
			end
		end
	end
end

-- Lanetli Koy: düzensiz kenarlı, yüksekliği inip çıkan kayalık; girişi güneyde, iki yanı farklı
local function coveR(a)
	local K = C.Cove
	return K.innerR * (1 + 0.26 * angNoise(a, 1.6, 5.5) + 0.09 * angNoise(a, 5, 6.6))
end
Swamp.CoveR = coveR

local function coveAngles()
	local K = C.Cove
	local south = math.pi / 2 -- +Z yönü
	local list = {}
	local step = math.rad(3.5)
	local a = south + math.rad(K.mouthL)
	local stop = south + math.pi * 2 - math.rad(K.mouthR)
	while a <= stop + 1e-6 do
		table.insert(list, a)
		a += step
	end
	return list
end

function Swamp.CoveTerrain()
	local K = C.Cove
	local rng = Random.new(404)
	local angles = coveAngles()
	local n = 0
	local function heightAt(i, a)
		local edge = math.min(i - 1, #angles - i)
		local endTaper = math.clamp(edge / 7, 0.4, 1)
		local north = math.max(0, -math.sin(a))
		local hf = math.clamp(0.8 + 1.1 * angNoise(a, 2.2, 8.8), 0.42, 1.2)
		if angNoise(a, 7, 9.9) > 0.22 then
			hf *= 0.6 -- yer yer çökmüş, alçak kayalık
		end
		return K.height * (0.7 + 0.35 * north) * endTaper * hf
	end
	-- 1) kaya duvarları
	for i, a in angles do
		local H = heightAt(i, a)
		local ri = coveR(a)
		for k, frac in { 0.06, 0.28, 0.52, 0.8 } do
			local r = ri + K.wallR * frac + rng:NextNumber(-22, 22)
			local x, z = K.x + math.cos(a) * r, K.z + math.sin(a) * r
			local h = H * (k == 1 and rng:NextNumber(0.5, 0.85) or rng:NextNumber(0.8, 1.12))
			local q = rng:NextNumber()
			local mat = q < 0.5 and ROCK or (q < 0.8 and SLATE or BASALT)
			column(x, z, rng:NextNumber(26, 44), h, mat)
			if k > 1 and rng:NextNumber() < 0.7 then
				ball(x, h - 4, z, rng:NextNumber(16, 26), LEAFY)
			end
			n += 1
		end
		if n % 40 == 0 then
			task.wait()
		end
	end
	-- girişin iki yanı farklı: batı tarafı uzun alçak bir kaya dili, doğu tarafı yüksek bir kaya başı
	do
		local a1, a2 = angles[1], angles[#angles]
		for k = 0, 4 do
			local aa = a1 - math.rad(4) * k
			local r = coveR(aa) + K.wallR * (0.25 - k * 0.03)
			column(K.x + math.cos(aa) * r, K.z + math.sin(aa) * r, 36 - k * 4, K.height * (0.38 - k * 0.06), k % 2 == 0 and ROCK or SLATE)
		end
		local r = coveR(a2) + K.wallR * 0.3
		local x, z = K.x + math.cos(a2) * r, K.z + math.sin(a2) * r
		column(x, z, 48, K.height * 0.85, ROCK)
		column(x + 26, z - 14, 30, K.height * 0.62, SLATE)
		ball(x, K.height * 0.85 - 6, z, 30, LEAFY)
	end
	task.wait()
	-- 2) koyun içini oy: kenar açıyla değişir (kusursuz daire değil)
	local minR = math.huge
	for d = 0, 359, 5 do
		minR = math.min(minR, coveR(math.rad(d)))
	end
	local inner = minR - 40
	Terrain:FillCylinder(CFrame.new(O.X + K.x, 100, O.Z + K.z), 200, inner, AIR)
	Terrain:FillCylinder(CFrame.new(O.X + K.x, C.SeabedY / 2, O.Z + K.z), -C.SeabedY, inner, WATER)
	Terrain:FillCylinder(CFrame.new(O.X + K.x, C.SeabedY - 4, O.Z + K.z), 8, inner, MUD)
	for d = 0, 359, 4 do
		local a = math.rad(d)
		local rr = 62
		local r = coveR(a) - 10 - rr
		local cx, cz = O.X + K.x + math.cos(a) * r, O.Z + K.z + math.sin(a) * r
		Terrain:FillCylinder(CFrame.new(cx, 110, cz), 220, rr, AIR)
		Terrain:FillCylinder(CFrame.new(cx, C.SeabedY / 2, cz), -C.SeabedY, rr, WATER)
		Terrain:FillCylinder(CFrame.new(cx, C.SeabedY - 4, cz), 8, rr, MUD)
		if d % 40 == 0 then
			task.wait()
		end
	end
	-- 3) duvar dibinde düzensiz kaya eteği + iç duvarda yosun lekeleri
	for i, a in angles do
		local H = heightAt(i, a)
		local ri = coveR(a)
		ball(K.x + math.cos(a) * (ri - 4), rng:NextNumber(-10, -3), K.z + math.sin(a) * (ri - 4), rng:NextNumber(14, 26), rng:NextNumber() < 0.6 and ROCK or SLATE)
		for _ = 1, 3 do
			local rr = ri + rng:NextNumber(4, 26)
			ball(K.x + math.cos(a) * rr, rng:NextNumber(20, math.max(24, H * 0.9)), K.z + math.sin(a) * rr, rng:NextNumber(9, 17), LEAFY)
		end
		if i % 20 == 0 then
			task.wait()
		end
	end
	-- 4) giriş ve koy içinde birkaç kaya kulesi (giriş girintili dursun)
	local mouthRng = Random.new(414)
	for _, s in K.stacks do
		local aa = math.rad(s[1])
		local r = coveR(aa) * s[2]
		seaCluster(K.x + math.cos(aa) * r, K.z + math.sin(aa) * r, s[3], mouthRng)
	end
end

-- ADALAR: farklı büyüklük ve yükseklikte, kenarları gürültülü arazi parçalarının birleşimi
-- blob = { x, z, r, h, mat, flat = düz tepe oranı, beach = true (kumsal) }
local function blobH(b, x, z)
	local dx, dz = x - b[1], z - b[2]
	local a = math.atan2(dz, dx)
	local seed = (b[1] * 0.0131 + b[2] * 0.0071) % 50
	local rr = b[3] * (1 + 0.3 * angNoise(a, 1.8, seed) + 0.12 * math.noise(x / 37, z / 37, seed + 2.2))
	local t = math.sqrt(dx * dx + dz * dz) / math.max(rr, 1)
	local flat = b.flat or 0.42
	local h = b[4]
	if b[5] == ROCK or b[5] == SLATE then
		h += math.noise(x / 18, z / 18, seed) * b[4] * 0.35 -- kayalık: pürüzlü tepe
	end
	if t <= flat then
		return h
	end
	local s = math.clamp((t - flat) / (1.45 - flat), 0, 1)
	s = s * s * (3 - 2 * s)
	return h - (h + 42) * s
end

local function blobLand(blobs, opts)
	opts = opts or {}
	local cell = opts.cell or 8
	local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge
	for _, b in blobs do
		x0, x1 = math.min(x0, b[1] - b[3] * 2.2), math.max(x1, b[1] + b[3] * 2.2)
		z0, z1 = math.min(z0, b[2] - b[3] * 2.2), math.max(z1, b[2] + b[3] * 2.2)
	end
	local n = 0
	for x = x0, x1, cell do
		for z = z0, z1, cell do
			local best, bb = -math.huge, nil
			for _, b in blobs do
				local h = blobH(b, x, z)
				if h > best then
					best, bb = h, b
				end
			end
			local y = best + math.noise(x / 25, z / 25, 12.1) * 0.8
			if y > C.SeabedY + 1 then
				local mat
				if y < -2 then
					mat = MUD
				elseif y < 2.2 then
					mat = bb.beach and SAND or (opts.shore or MUD)
				else
					mat = bb[5]
					local q = math.noise(x / 46, z / 46, 13.7)
					if mat == LEAFY or mat == GRASS then
						mat = q > 0.32 and GROUND or (q < -0.36 and MUD or mat)
					elseif mat == ROCK or mat == SLATE then
						if y < bb[4] * 0.35 then
							mat = q > 0 and GROUND or LEAFY
						elseif q > 0.25 then
							mat = SLATE
						end
					end
				end
				local cx, cz = O.X + x, O.Z + z
				Terrain:FillBlock(CFrame.new(cx, (BOTTOM + y - 3) / 2, cz), Vector3.new(cell, y - 3 - BOTTOM, cell), MUD)
				Terrain:FillBlock(CFrame.new(cx, y - 1.5, cz), Vector3.new(cell, 3, cell), mat)
				n += 1
				if n % 400 == 0 then
					task.wait()
				end
			end
		end
	end
end
Swamp.BlobH = blobH

-- kıyıya yakın dağınık bataklık adacıkları (her seferinde aynı yerler: sabit tohum)
local function isletList()
	if Swamp._islets then
		return Swamp._islets
	end
	local rng = Random.new(818)
	local H, K, J, R, L = C.Harbor, C.Cove, C.Jade, C.Ruin, C.LeftIslet
	local list = {}
	local tries = 0
	while #list < C.Islets and tries < 400 do
		tries += 1
		local a = rng:NextNumber(0, math.pi * 2)
		local r = coastR(a) * rng:NextNumber(0.78, 0.93)
		local x, z = C.Coast.cx + math.cos(a) * r, C.Coast.cz + math.sin(a) * r
		local ok = not (math.abs(x - H.x) < 420 and z > H.z - 450)
			and (x - K.x) ^ 2 + (z - K.z) ^ 2 > (K.innerR * 1.3 + K.wallR + 60) ^ 2
			and (x - J.x) ^ 2 + (z - J.z) ^ 2 > (J.r + 230) ^ 2
			and (x - R.x) ^ 2 + (z - R.z) ^ 2 > (R.r + 230) ^ 2
			and (x - L.x) ^ 2 + (z - L.z) ^ 2 > (L.r + 160) ^ 2
			and shoreDist(x, z) < -90
		for _, o in C.Outcrops do
			if (x - o[1]) ^ 2 + (z - o[2]) ^ 2 < (o[3] + 120) ^ 2 then
				ok = false
			end
		end
		for _, p in list do
			if (x - p.x) ^ 2 + (z - p.z) ^ 2 < 260 ^ 2 then
				ok = false
			end
		end
		if ok then
			table.insert(list, { x = x, z = z, r = rng:NextNumber(35, 75), seed = rng:NextInteger(1, 1e6) })
		end
	end
	Swamp._islets = list
	return list
end

function Swamp.Land()
	Swamp._islets = nil
	local rng = Random.new(505)
	-- 1) Liman: güney kıyısına bağlı yarım ay
	local H = C.Harbor
	land({ { H.x, H.z, H.r }, { H.x - 110, H.z + 120, 130 }, { H.x + 110, H.z + 120, 130 }, { H.x, H.z + 200, 190 } }, LEAFY, { height = 5, slope = 1.2 })
	patches(H.x, H.z, H.r, { MUD, GROUND, MUD, GRASS }, 50, 5, rng, 6, 16)
	-- meydandan iskeleye toprak yol
	Terrain:FillBlock(CFrame.new(O.X + H.x, 3.8, O.Z + H.z - H.r * 0.55), Vector3.new(14, 2.6, H.r * 0.9), MUD)
	task.wait()

	-- 2) Yeşim Tapınağı adası (kuzeybatıda, uzun ve yeşil): ortada düz tapınak düzlüğü, batıda kaya sırtı,
	--    kuzeybatıda yüksek tepe, güneyde alçak bataklık dili, doğu-kuzeydoğuda kumsal
	local J = C.Jade
	blobLand({
		{ J.x, J.z, J.r, 6, LEAFY, flat = 0.62 },
		{ J.x - 150, J.z - 120, J.r * 0.62, 15, LEAFY },
		{ J.x - 225, J.z + 30, J.r * 0.46, 30, ROCK },
		{ J.x + 70, J.z + 185, J.r * 0.55, 3.5, MUD },
		{ J.x - 30, J.z + 120, J.r * 0.4, 9, GROUND },
		{ J.x + 60, J.z - 200, J.r * 0.36, 8, LEAFY },
		{ J.x + J.cove[1], J.z + J.cove[2], 95, 1.6, SAND, flat = 0.55, beach = true },
	}, { shore = MUD })
	task.wait()

	-- 3) Karanlık Harabe adası (güneydoğuda, daha küçük ve sarp): kuzeydoğuda yüksek kayalık, güneyde çamur,
	--    batı-güneybatıda kumsal + iskele
	local R = C.Ruin
	blobLand({
		{ R.x, R.z, R.r, 6, GROUND, flat = 0.62 },
		{ R.x + 155, R.z - 95, R.r * 0.6, 38, ROCK },
		{ R.x + 120, R.z + 115, R.r * 0.5, 20, SLATE },
		{ R.x - 40, R.z + 165, R.r * 0.42, 4, MUD },
		{ R.x + 20, R.z - 175, R.r * 0.34, 11, LEAFY },
		{ R.x + R.cove[1], R.z + R.cove[2], 85, 1.6, SAND, flat = 0.55, beach = true },
	}, { shore = MUD })
	task.wait()

	-- 4) en soldaki küçük ada (iki parça, biri kayalık)
	local L = C.LeftIslet
	blobLand({
		{ L.x, L.z, L.r, 4, LEAFY, flat = 0.5 },
		{ L.x - 45, L.z + 55, L.r * 0.6, 14, ROCK },
		{ L.x + 60, L.z - 30, L.r * 0.45, 2.5, MUD },
	})

	-- 5) kıyıya yakın dağınık bataklık adacıkları
	for _, p in isletList() do
		local r2 = Random.new(p.seed)
		local blobs = { { p.x, p.z, p.r, r2:NextNumber(2.5, 5), r2:NextNumber() < 0.7 and LEAFY or MUD } }
		for _ = 1, r2:NextInteger(1, 3) do
			local a = r2:NextNumber(0, 6.28)
			local d = p.r * r2:NextNumber(0.6, 1.2)
			local rock = r2:NextNumber() < 0.3
			table.insert(blobs, { p.x + math.cos(a) * d, p.z + math.sin(a) * d, p.r * r2:NextNumber(0.4, 0.75), rock and r2:NextNumber(10, 22) or r2:NextNumber(2, 4.5), rock and ROCK or LEAFY })
		end
		blobLand(blobs, { cell = 8 })
		task.wait()
	end

	-- 6) deniz kayası kuleleri (eski yuvarlak kayalar yerine)
	for i, o in C.Outcrops do
		seaCluster(o[1], o[2], o[3], Random.new(600 + i))
		task.wait()
	end
end
Swamp.IsletList = isletList

-- =====================================================================================
-- BİTKİLER
-- =====================================================================================

-- Mangrov: köklerin üstünde yükselen gövde, örümcek gibi yayılan kavisli kökler, geniş yaprak tacı
local function mangrove(parent, base, s, rng)
	local m = Instance.new("Model")
	m.Name = "Mangrove"
	local lift = 5 * s
	local h = rng:NextNumber(17, 25) * s
	local lean = Vector3.new(rng:NextNumber(-1, 1), 0, rng:NextNumber(-1, 1)) * 3 * s
	local root = base + Vector3.new(0, lift, 0)
	local top = root + Vector3.new(lean.X, h, lean.Z)
	local prev = root
	for k = 1, 3 do
		local t = k / 3
		local nxt = root + Vector3.new(lean.X * t * t + rng:NextNumber(-0.6, 0.6) * s, h * t, lean.Z * t * t + rng:NextNumber(-0.6, 0.6) * s)
		Util.rod(m, "Trunk", prev, nxt, (2.8 - 1.0 * t) * s, BARK, Enum.Material.Wood)
		prev = nxt
	end
	-- kökler
	local roots = rng:NextInteger(7, 10)
	for k = 1, roots do
		local a = k / roots * math.pi * 2 + rng:NextNumber(-0.25, 0.25)
		local dir = Vector3.new(math.cos(a), 0, math.sin(a))
		local start = root + Vector3.new(0, rng:NextNumber(1, 5) * s, 0) + dir * 0.8 * s
		local reach = rng:NextNumber(7, 12) * s
		local endXZ = base + dir * reach
		local endY = math.max(gy(endXZ.X - O.X, endXZ.Z - O.Z, base.Y + 20), base.Y - 6) - 0.5
		local fin = Vector3.new(endXZ.X, endY, endXZ.Z)
		local mid = start + dir * reach * 0.5 + Vector3.new(0, 2.2 * s, 0)
		shadowless(Util.rod(m, "Root", start, mid, 0.95 * s, BARK2, Enum.Material.Wood))
		shadowless(Util.rod(m, "Root", mid, fin, 0.75 * s, BARK2, Enum.Material.Wood))
	end
	-- dallar + taç
	local blobs = rng:NextInteger(5, 7)
	for k = 1, blobs do
		local a = k / blobs * math.pi * 2 + rng:NextNumber(-0.3, 0.3)
		local d = rng:NextNumber(4, 8) * s
		local c = top + Vector3.new(math.cos(a) * d, rng:NextNumber(-1.5, 2.5) * s, math.sin(a) * d)
		if k <= 3 then
			Util.rod(m, "Branch", top - Vector3.new(0, 3 * s, 0), c, 0.9 * s, BARK, Enum.Material.Wood)
		end
		local leaf = Util.ball(m, "Canopy", Vector3.new(rng:NextNumber(11, 16), rng:NextNumber(6, 8.5), rng:NextNumber(11, 16)) * s,
			CFrame.new(c) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), LEAVES[rng:NextInteger(1, #LEAVES)], Enum.Material.Grass)
		leaf.CanCollide = false
	end
	Util.ball(m, "Canopy", Vector3.new(14, 8, 14) * s, CFrame.new(top + Vector3.new(0, 3 * s, 0)), LEAVES[rng:NextInteger(1, #LEAVES)], Enum.Material.Grass).CanCollide = false
	-- sarkan hava kökleri
	for _ = 1, 3 do
		local a = rng:NextNumber(0, 6.28)
		local p0 = top + Vector3.new(math.cos(a) * 6 * s, -1 * s, math.sin(a) * 6 * s)
		shadowless(Util.rod(m, "AirRoot", p0, p0 - Vector3.new(0, rng:NextNumber(6, 12) * s, 0), 0.3 * s, BARK2, Enum.Material.Wood)).CanCollide = false
	end
	m.Parent = parent
	return m
end

-- Ağlayan söğüt: kısa gövde, yuvarlak taç, sarkan uzun yaprak şeritleri
local function willow(parent, base, s, rng)
	local m = Instance.new("Model")
	m.Name = "Willow"
	local h = rng:NextNumber(14, 20) * s
	local top = base + Vector3.new(rng:NextNumber(-2, 2) * s, h, rng:NextNumber(-2, 2) * s)
	Util.rod(m, "Trunk", base - Vector3.new(0, 1, 0), base + (top - base) * 0.55, 2.6 * s, BARK, Enum.Material.Wood)
	Util.rod(m, "Trunk", base + (top - base) * 0.55, top, 1.8 * s, BARK, Enum.Material.Wood)
	local col = Color3.fromRGB(70, 104, 62)
	for k = 1, 5 do
		local a = k / 5 * 6.28
		Util.ball(m, "Canopy", Vector3.new(12, 7, 12) * s, CFrame.new(top + Vector3.new(math.cos(a) * 5 * s, rng:NextNumber(-1, 1.5) * s, math.sin(a) * 5 * s)), col, Enum.Material.Grass).CanCollide = false
	end
	for k = 1, 14 do
		local a = k / 14 * 6.28 + rng:NextNumber(-0.2, 0.2)
		local r = rng:NextNumber(8, 11) * s
		local len = rng:NextNumber(8, 14) * s
		local p = top + Vector3.new(math.cos(a) * r, -len / 2 - 1 * s, math.sin(a) * r)
		local strip = Util.part(m, "Strand", Vector3.new(1.6 * s, len, 0.3), CFrame.new(p) * CFrame.Angles(0, -a + math.pi / 2, 0), VINE:Lerp(col, rng:NextNumber()), Enum.Material.Grass)
		strip.CanCollide = false
		strip.CastShadow = false
	end
	m.Parent = parent
	return m
end

-- Ölü ağaç: gri kıvrık gövde, çıplak dallar, parlayan yosun
local function deadTree(parent, base, s, rng)
	local m = Instance.new("Model")
	m.Name = "DeadTree"
	local h = rng:NextNumber(14, 24) * s
	local prev = base - Vector3.new(0, 1, 0)
	local pts = {}
	for k = 1, 4 do
		local t = k / 4
		local nxt = base + Vector3.new(rng:NextNumber(-2.5, 2.5) * s, h * t, rng:NextNumber(-2.5, 2.5) * s)
		Util.rod(m, "Trunk", prev, nxt, (2.2 - 1.3 * t) * s, DEADWOOD, Enum.Material.Wood)
		table.insert(pts, nxt)
		prev = nxt
	end
	for k = 2, 4 do
		local p0 = pts[k]
		for _ = 1, 2 do
			local a = rng:NextNumber(0, 6.28)
			local p1 = p0 + Vector3.new(math.cos(a) * 6 * s, rng:NextNumber(2, 6) * s, math.sin(a) * 6 * s)
			Util.rod(m, "Branch", p0, p1, 0.6 * s, DEADWOOD, Enum.Material.Wood).CanCollide = false
		end
	end
	for _ = 1, 4 do
		local p = pts[rng:NextInteger(1, 3)] + Vector3.new(rng:NextNumber(-1, 1) * s, rng:NextNumber(-3, 1) * s, rng:NextNumber(-1, 1) * s)
		local g = Util.ball(m, "GlowMoss", Vector3.new(2.6, 1.4, 2.6) * s, CFrame.new(p), GLOW[rng:NextInteger(1, #GLOW)], Enum.Material.Neon)
		g.CanCollide = false
		g.Transparency = 0.15
		g.CastShadow = false
	end
	m.Parent = parent
	return m
end

-- Eğik bataklık palmiyesi
local function swampPalm(parent, base, rng)
	local m = Instance.new("Model")
	m.Name = "SwampPalm"
	local dir = Vector3.new(rng:NextNumber(-1, 1), 0, rng:NextNumber(-1, 1)).Unit
	local h = rng:NextNumber(14, 22)
	local lean = dir * h * rng:NextNumber(0.35, 0.6)
	local prev = base - Vector3.new(0, 1, 0)
	local top
	for k = 1, 4 do
		local t = k / 4
		local nxt = base + Vector3.new(lean.X * t * t, h * t, lean.Z * t * t)
		Util.rod(m, "Trunk", prev, nxt, 1.5 - 0.35 * t, Color3.fromRGB(104, 86, 62), Enum.Material.Wood)
		prev = nxt
		top = nxt
	end
	local col = Color3.fromRGB(62, 104, 54)
	for k = 1, 8 do
		local a = k / 8 * 6.28 + rng:NextNumber(-0.2, 0.2)
		local d = Vector3.new(math.cos(a), 0, math.sin(a))
		local tip = top + d * 9 + Vector3.new(0, -4.5, 0)
		local mid = (top + tip) / 2 + Vector3.new(0, 1.4, 0)
		Util.part(m, "Leaf", Vector3.new(2.6, 0.25, (tip - top).Magnitude + 1), CFrame.lookAt(mid, tip), col:Lerp(LEAVES[3], rng:NextNumber()), Enum.Material.Grass).CanCollide = false
	end
	m.Parent = parent
	return m
end

local function bush(parent, base, s, rng)
	local m = Instance.new("Model")
	m.Name = "SwampBush"
	for _ = 1, rng:NextInteger(3, 5) do
		local p = base + Vector3.new(rng:NextNumber(-3, 3) * s, rng:NextNumber(0.5, 2) * s, rng:NextNumber(-3, 3) * s)
		Util.ball(m, "Leaves", Vector3.new(rng:NextNumber(4, 7), rng:NextNumber(3, 5), rng:NextNumber(4, 7)) * s, CFrame.new(p), LEAVES[rng:NextInteger(1, #LEAVES)], Enum.Material.Grass)
	end
	noCollide(m)
	m.Parent = parent
	return m
end

-- Parlayan bataklık bitkisi kümesi (biyolüminesan); light = true ise ışık da verir
local function glowPlant(parent, base, rng, light)
	local m = Instance.new("Model")
	m.Name = "GlowPlant"
	local col = GLOW[rng:NextInteger(1, #GLOW)]
	local first
	for k = 1, rng:NextInteger(4, 7) do
		local a = k * 1.3 + rng:NextNumber(-0.4, 0.4)
		local len = rng:NextNumber(2.5, 5.5)
		local tilt = rng:NextNumber(0.15, 0.55)
		local cf = CFrame.new(base) * CFrame.Angles(0, a, 0) * CFrame.Angles(tilt, 0, 0) * CFrame.new(0, len / 2, 0)
		local p = Util.ball(m, "Stalk", Vector3.new(0.7, len, 0.7), cf, col, Enum.Material.Neon)
		p.CastShadow = false
		Util.ball(m, "Bulb", Vector3.new(1.3, 1.3, 1.3), cf * CFrame.new(0, len / 2, 0), col:Lerp(Color3.new(1, 1, 1), 0.3), Enum.Material.Neon).CastShadow = false
		first = first or p
	end
	Util.ball(m, "Pad", Vector3.new(5, 0.8, 5), CFrame.new(base), Color3.fromRGB(40, 80, 50), Enum.Material.Grass)
	if light and first then
		Util.light(first, 1.4, 16, col)
	end
	noCollide(m)
	m.Parent = parent
	return m
end

-- ateş böcekleri: kutu içinde süzülen minik ışıklar
local function fireflies(parent, pos, size, rate)
	local p = Util.zone(parent, "Fireflies", size, CFrame.new(pos))
	local e = Instance.new("ParticleEmitter")
	e.Shape = Enum.ParticleEmitterShape.Box
	e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	e.Rate = rate or 5
	e.Lifetime = NumberRange.new(3, 6)
	e.Speed = NumberRange.new(0.3, 1.2)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.2, 0.35), NumberSequenceKeypoint.new(0.8, 0.35), NumberSequenceKeypoint.new(1, 0) })
	e.Color = ColorSequence.new(Color3.fromRGB(210, 255, 120))
	e.LightEmission = 1
	e.LightInfluence = 0
	e.Brightness = 3
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	e.Parent = p
	return p
end

-- =====================================================================================
-- YAPI PARÇALARI
-- =====================================================================================

-- Fener direği: ahşap direk + kol + asılı fener (turuncu ışık)
local function lanternPost(parent, base, yaw, h)
	h = h or 9
	local m = Instance.new("Model")
	m.Name = "LanternPost"
	Util.pole(m, "Post", base.X, base.Z, base.Y - 1, base.Y + h, 0.8, DARK, Enum.Material.Wood)
	local cf = CFrame.new(base) * CFrame.Angles(0, yaw or 0, 0)
	local armEnd = (cf * CFrame.new(0, h - 0.6, -2.4)).Position
	Util.beam(m, "Arm", base + Vector3.new(0, h - 0.6, 0), armEnd, 0.5, 0.5, DARK, Enum.Material.Wood)
	local lp = armEnd - Vector3.new(0, 1.6, 0)
	Util.part(m, "Cap", Vector3.new(1.4, 0.3, 1.4), CFrame.new(lp + Vector3.new(0, 0.95, 0)), IRON, Enum.Material.Metal)
	local core = Util.part(m, "Glow", Vector3.new(1, 1.5, 1), CFrame.new(lp), FIRE, Enum.Material.Neon)
	Util.part(m, "Base", Vector3.new(1.4, 0.3, 1.4), CFrame.new(lp - Vector3.new(0, 0.9, 0)), IRON, Enum.Material.Metal)
	Util.light(core, 2.4, 30, FIRELIGHT)
	noCollide(m)
	m.Parent = parent
	return m
end

-- Meşale (yerde)
local function torch(parent, pos, color)
	local m = Instance.new("Model")
	m.Name = "Torch"
	Util.pole(m, "Pole", pos.X, pos.Z, pos.Y - 0.5, pos.Y + 7, 0.6, DARK, Enum.Material.Wood)
	Util.cyl(m, "Cup", 1.2, 2, CFrame.new(pos.X, pos.Y + 7.3, pos.Z) * CFrame.Angles(0, 0, math.pi / 2), IRON, Enum.Material.Metal)
	local flame = Util.ball(m, "Flame", Vector3.new(1.5, 2.3, 1.5), CFrame.new(pos.X, pos.Y + 8.5, pos.Z), color or FIRE, Enum.Material.Neon)
	Util.light(flame, 1.5, 24, color or FIRELIGHT)
	local fire = Instance.new("Fire")
	fire.Size = 3
	fire.Heat = 2
	if color then
		fire.Color = color
		fire.SecondaryColor = color:Lerp(Color3.new(1, 1, 1), 0.4)
	end
	fire.Parent = flame
	noCollide(m)
	m.Parent = parent
	return m
end

-- iki nokta arası ip + üstünde minik ampuller
local function stringLights(parent, a, b, n)
	local sag = Vector3.new(0, -1.6, 0)
	local mid = (a + b) / 2 + sag
	Util.rod(parent, "Rope", a, mid, 0.15, DARK, Enum.Material.Fabric).CanCollide = false
	Util.rod(parent, "Rope", mid, b, 0.15, DARK, Enum.Material.Fabric).CanCollide = false
	for k = 1, n do
		local t = k / (n + 1)
		local p = a:Lerp(b, t) + sag * (1 - (2 * t - 1) ^ 2)
		local bulb = Util.ball(parent, "Bulb", Vector3.new(0.6, 0.8, 0.6), CFrame.new(p - Vector3.new(0, 0.4, 0)), FIRE, Enum.Material.Neon)
		bulb.CanCollide = false
		bulb.CastShadow = false
	end
end

-- İskele: a -> b, ahşap kalaslar + kazıklar. rotten = eksik / eğik kalaslar
local function dock(parent, a, b, width, deckY, rotten, rng)
	local m = Instance.new("Model")
	m.Name = rotten and "RottenDock" or "Dock"
	local dir = (b - a)
	dir = Vector3.new(dir.X, 0, dir.Z)
	local len = dir.Magnitude
	local f = dir.Unit
	local right = Vector3.new(-f.Z, 0, f.X)
	local step = 1.6
	local k = 0
	local d = 0
	while d < len do
		k += 1
		local c = Vector3.new(a.X, deckY, a.Z) + f * (d + step / 2)
		local skip = rotten and rng:NextNumber() < 0.18
		if not skip then
			local col = (rotten and PLANK_OLD or PLANK):Lerp(DARK, (k % 3) * 0.08)
			local cf = CFrame.lookAt(c, c + f)
			if rotten and rng:NextNumber() < 0.2 then
				cf *= CFrame.Angles(rng:NextNumber(-0.12, 0.12), 0, rng:NextNumber(-0.15, 0.15))
			end
			Util.part(m, "Plank", Vector3.new(width - (k % 2) * 0.4, 0.5, step - 0.15), cf, col, Enum.Material.WoodPlanks)
		end
		d += step
	end
	-- kazıklar + kenar kirişleri
	local pst = 0
	while pst <= len do
		for _, sgn in { -1, 1 } do
			local p = Vector3.new(a.X, 0, a.Z) + f * pst + right * sgn * (width / 2 - 0.4)
			Util.pole(m, "Piling", p.X, p.Z, -12, deckY + 0.9, 1.1, DARK, Enum.Material.Wood)
		end
		pst += 12
	end
	for _, sgn in { -1, 1 } do
		local p0 = Vector3.new(a.X, deckY - 0.6, a.Z) + right * sgn * (width / 2 - 0.4)
		Util.beam(m, "Stringer", p0, p0 + f * len, 0.6, 0.8, DARK, Enum.Material.Wood)
	end
	m.Parent = parent
	return m, f, right
end

-- Gemi gövdesi (parçalardan). cf: su hattı merkezi, burun -Z yönünde.
-- o = { L, W, H, mast, sail, broken, tilt = CFrame, wood }
local function hull(parent, cf, o)
	local m = Instance.new("Model")
	m.Name = o.name or "Hull"
	local L, Wd, H = o.L or 40, o.W or 12, o.H or 7
	local wood = o.wood or Color3.fromRGB(86, 62, 42)
	local trim = o.trim or Color3.fromRGB(52, 40, 30)
	local base = cf * (o.tilt or CFrame.new())
	local rng = Random.new(o.seed or 1)
	local function P(name, size, lcf, col, mat)
		return Util.part(m, name, size, base * lcf, col or wood, mat or Enum.Material.WoodPlanks)
	end
	-- alt (omurga) ve yanlar
	P("Bottom", Vector3.new(Wd * 0.55, 1.4, L * 0.72), CFrame.new(0, -H * 0.55, 0.02 * L), trim)
	for _, sx in { -1, 1 } do
		local segs = 5
		for s = 1, segs do
			if not (o.broken and sx == 1 and (s == 2 or s == 4)) then
				local zc = (s - 0.5) / segs * L * 0.82 - L * 0.41 + L * 0.04
				P("Side", Vector3.new(1, H, L * 0.82 / segs + 0.1), CFrame.new(sx * Wd * 0.45, -H * 0.05, zc) * CFrame.Angles(0, 0, sx * math.rad(-10)))
			end
		end
		-- su hattı kuşağı
		P("Wale", Vector3.new(1.3, 0.8, L * 0.82), CFrame.new(sx * Wd * 0.48, H * 0.32, 0.04 * L), trim)
	end
	-- burun (elmas biçimli blok) ve kıç aynası
	P("Bow", Vector3.new(Wd * 0.66, H, Wd * 0.66), CFrame.new(0, -H * 0.05, -L * 0.37) * CFrame.Angles(0, math.rad(45), 0))
	P("BowTip", Vector3.new(1.2, 1.2, L * 0.16), CFrame.new(0, H * 0.45, -L * 0.5) * CFrame.Angles(math.rad(-18), 0, 0), trim)
	P("Transom", Vector3.new(Wd * 0.92, H * 1.3, 1.2), CFrame.new(0, H * 0.12, L * 0.45))
	P("Poop", Vector3.new(Wd * 0.9, H * 0.55, L * 0.2), CFrame.new(0, H * 0.6, L * 0.35), wood:Lerp(trim, 0.3))
	-- güverte
	if o.broken then
		P("Deck", Vector3.new(Wd * 0.85, 0.5, L * 0.3), CFrame.new(0, H * 0.3, -L * 0.18) * CFrame.Angles(0, 0, math.rad(6)), wood:Lerp(trim, 0.2))
		P("Deck", Vector3.new(Wd * 0.6, 0.5, L * 0.18), CFrame.new(-Wd * 0.12, H * 0.3, L * 0.16), wood:Lerp(trim, 0.2))
		P("Hole", Vector3.new(0.4, H * 0.6, L * 0.14), CFrame.new(Wd * 0.47, -H * 0.1, -L * 0.1), Color3.fromRGB(20, 16, 14), Enum.Material.SmoothPlastic)
	else
		P("Deck", Vector3.new(Wd * 0.85, 0.5, L * 0.8), CFrame.new(0, H * 0.3, 0.02 * L), wood:Lerp(trim, 0.2))
		for _, sx in { -1, 1 } do
			P("Rail", Vector3.new(0.5, 1.2, L * 0.7), CFrame.new(sx * Wd * 0.46, H * 0.92, -0.02 * L), trim)
		end
	end
	-- direk ve yelken
	if o.mast then
		local mh = o.mast
		local mastTop = base * CFrame.new(0, H * 0.3 + mh, -L * 0.05)
		local mastBase = base * CFrame.new(0, H * 0.3, -L * 0.05)
		if o.broken then
			-- kırık direk: yarıdan kopmuş, üst parçası yana yatmış
			local half = base * CFrame.new(0, H * 0.3 + mh * 0.45, -L * 0.05)
			Util.rod(m, "Mast", mastBase.Position, half.Position, 1.4, trim, Enum.Material.Wood)
			local fallen = half * CFrame.Angles(0, 0, math.rad(rng:NextNumber(60, 75))) * CFrame.new(0, mh * 0.25, 0)
			Util.part(m, "MastBroken", Vector3.new(1.2, mh * 0.5, 1.2), fallen, trim, Enum.Material.Wood)
			if o.sail then
				for k = 1, 3 do
					local s = Util.part(m, "SailRag", Vector3.new(Wd * rng:NextNumber(0.3, 0.6), mh * rng:NextNumber(0.12, 0.22), 0.2), half * CFrame.new(rng:NextNumber(-2, 2), -k * 2.4, 0.8) * CFrame.Angles(0, 0, rng:NextNumber(-0.3, 0.3)), o.sail, Enum.Material.Fabric)
					s.CanCollide = false
					s.Transparency = 0.1
				end
			end
		else
			Util.rod(m, "Mast", mastBase.Position, mastTop.Position, 1.4, trim, Enum.Material.Wood)
			local yard = mastTop * CFrame.new(0, -mh * 0.12, 0)
			Util.cyl(m, "Yard", Wd * 1.2, 0.7, yard, trim, Enum.Material.Wood)
			if o.sail then
				local s = Util.part(m, "Sail", Vector3.new(Wd * 1.05, mh * 0.55, 0.25), yard * CFrame.new(0, -mh * 0.29, 0.4), o.sail, Enum.Material.Fabric)
				s.CanCollide = false
			end
			if o.flag then
				local fl = Util.part(m, "Flag", Vector3.new(0.15, 2.2, 3.6), mastTop * CFrame.new(0, 0.6, 1.8), o.flag, Enum.Material.Fabric)
				fl.CanCollide = false
			end
		end
	end
	if o.lantern then
		local lp = base * CFrame.new(0, H * 1.3, L * 0.46)
		local g = Util.part(m, "SternLantern", Vector3.new(1.2, 1.6, 1.2), lp, FIRE, Enum.Material.Neon)
		Util.light(g, 1.4, 20, FIRELIGHT)
	end
	m.Parent = parent
	return m
end

-- Kayık (iskeleye bağlı)
local function rowboat(parent, pos, yaw, rng)
	local m = hull(parent, CFrame.new(pos) * CFrame.Angles(0, yaw, 0), { name = "Rowboat", L = 14, W = 5.5, H = 2.4, wood = PLANK:Lerp(DARK, rng:NextNumber(0, 0.4)), trim = DARK })
	-- kürekler
	for _, sx in { -1, 1 } do
		local p = (CFrame.new(pos) * CFrame.Angles(0, yaw, 0) * CFrame.new(sx * 3.4, 0.8, 0)).Position
		Util.part(m, "Oar", Vector3.new(0.35, 0.35, 8), CFrame.new(p) * CFrame.Angles(0, yaw + sx * 0.35, 0.2 * sx), PLANK, Enum.Material.Wood).CanCollide = false
	end
	return m
end

local function sign(parent, pos, yaw, text, w)
	local m = Instance.new("Model")
	m.Name = "Sign"
	local cf = CFrame.new(pos) * CFrame.Angles(0, yaw, 0)
	local board = Util.part(m, "Board", Vector3.new(w or 12, 3, 0.5), cf, Color3.fromRGB(96, 66, 42), Enum.Material.WoodPlanks)
	Util.sign(board, Enum.NormalId.Front, text, Color3.fromRGB(255, 220, 150))
	Util.sign(board, Enum.NormalId.Back, text, Color3.fromRGB(255, 220, 150))
	m.Parent = parent
	return m
end

-- Basit kulübe: taş/ahşap duvarlar, beşik çatı, kapı ve fener. cf: zemin merkezi, ön yüz -Z
local function shack(parent, cf, w, d, h, o)
	o = o or {}
	local m = Instance.new("Model")
	m.Name = o.name or "Shack"
	local wall = o.wall or Color3.fromRGB(110, 82, 56)
	local roof = o.roof or Color3.fromRGB(70, 58, 50)
	if o.stilts then
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				local p = (cf * CFrame.new(sx * (w / 2 - 1), 0, sz * (d / 2 - 1))).Position
				Util.pole(m, "Stilt", p.X, p.Z, p.Y - 8, p.Y + 0.5, 1.2, DARK, Enum.Material.Wood)
			end
		end
	end
	Util.part(m, "Floor", Vector3.new(w + 1, 0.8, d + 1), cf * CFrame.new(0, 0.4, 0), PLANK, Enum.Material.WoodPlanks)
	-- duvarlar (ön duvarda kapı boşluğu)
	Util.part(m, "WallBack", Vector3.new(w, h, 0.8), cf * CFrame.new(0, h / 2 + 0.8, d / 2), wall, Enum.Material.WoodPlanks)
	Util.part(m, "WallL", Vector3.new(0.8, h, d), cf * CFrame.new(-w / 2, h / 2 + 0.8, 0), wall, Enum.Material.WoodPlanks)
	Util.part(m, "WallR", Vector3.new(0.8, h, d), cf * CFrame.new(w / 2, h / 2 + 0.8, 0), wall, Enum.Material.WoodPlanks)
	local door = o.open and w * 0.6 or 4.5
	local side = (w - door) / 2
	Util.part(m, "WallF", Vector3.new(side, h, 0.8), cf * CFrame.new(-(door / 2 + side / 2), h / 2 + 0.8, -d / 2), wall, Enum.Material.WoodPlanks)
	Util.part(m, "WallF", Vector3.new(side, h, 0.8), cf * CFrame.new(door / 2 + side / 2, h / 2 + 0.8, -d / 2), wall, Enum.Material.WoodPlanks)
	Util.part(m, "Lintel", Vector3.new(door, h * 0.3, 0.8), cf * CFrame.new(0, h * 0.85 + 0.8, -d / 2), wall, Enum.Material.WoodPlanks)
	-- köşe dikmeleri
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			Util.part(m, "Beam", Vector3.new(1.1, h + 0.4, 1.1), cf * CFrame.new(sx * w / 2, h / 2 + 0.8, sz * d / 2), DARK, Enum.Material.Wood)
		end
	end
	-- beşik çatı (iki eğik plaka) + mahya
	local rise = o.rise or h * 0.55
	local half = w / 2 + 1.4
	local slopeLen = math.sqrt(half * half + rise * rise)
	local ang = math.atan2(rise, half)
	for _, sx in { -1, 1 } do
		Util.part(m, "Roof", Vector3.new(slopeLen, 0.8, d + 2.6), cf * CFrame.new(sx * half / 2, h + 0.8 + rise / 2, 0) * CFrame.Angles(0, 0, -sx * ang), roof, o.roofMat or Enum.Material.Slate)
	end
	Util.part(m, "Ridge", Vector3.new(1, 1, d + 3), cf * CFrame.new(0, h + 0.8 + rise + 0.2, 0), DARK, Enum.Material.Wood)
	-- üçgen alınlıklar
	for _, sz in { -1, 1 } do
		for _, sx in { -1, 1 } do
			Util.wedge(m, "Gable", Vector3.new(0.6, rise, w / 2), cf * CFrame.new(sx * w / 4, h + 0.8 + rise / 2, sz * d / 2) * CFrame.Angles(0, -sx * math.pi / 2, 0), wall:Lerp(DARK, 0.15), Enum.Material.WoodPlanks)
		end
	end
	-- pencere ışığı
	local win = Util.part(m, "Window", Vector3.new(2.4, 2, 0.3), cf * CFrame.new(w / 4 + 0.5, h * 0.55 + 0.8, -d / 2 - 0.4), Color3.fromRGB(255, 190, 100), Enum.Material.Neon)
	win.CanCollide = false
	m.Parent = parent
	return m
end

local function chimneySmoke(part, rate, color)
	local e = Instance.new("ParticleEmitter")
	e.Rate = rate or 4
	e.Lifetime = NumberRange.new(5, 8)
	e.Speed = NumberRange.new(4, 7)
	e.SpreadAngle = Vector2.new(12, 12)
	e.Acceleration = Vector3.new(1.5, 1, 0)
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2), NumberSequenceKeypoint.new(1, 9) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1) })
	e.Color = ColorSequence.new(color or Color3.fromRGB(90, 90, 88))
	e.RotSpeed = NumberRange.new(-20, 20)
	e.Rotation = NumberRange.new(0, 360)
	e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	e.Parent = part
	return e
end

-- işaret parçası (görünmez): sandık / iskelet / salvage / NPC gemi yolu
local function marker(folder, name, pos, attrs)
	local p = Util.zone(folder, name, Vector3.new(4, 4, 4), CFrame.new(pos + Vector3.new(0, 2, 0)))
	for k, v in attrs or {} do
		p:SetAttribute(k, v)
	end
	return p
end

-- =====================================================================================
-- 1) LİMAN
-- =====================================================================================
function Swamp.Harbor(root)
	local f = Util.fresh("Model", "Harbor", root)
	local rng = Random.new(1001)
	local H = C.Harbor
	local deckY = 7.5 -- iskele üstü (kara ~8-10 yüksekliğinde)
	local shoreZ = H.z - H.r + 6 -- iskelelerin karaya bağlandığı çizgi (su hattı)

	-- kıyı boyunca uzun iskele (U şeklinin tabanı)
	dock(f, W(-150, 0, shoreZ), W(150, 0, shoreZ), 14, deckY, false, rng)
	-- orta iskele + T başı
	dock(f, W(0, 0, shoreZ - 7), W(0, 0, H.pierTip), 12, deckY, false, rng)
	dock(f, W(-34, 0, H.pierTip + 6), W(34, 0, H.pierTip + 6), 12, deckY, false, rng)
	-- yan iskeleler (dışa doğru açılı)
	local leftEnd, rightEnd = W(-185, 0, shoreZ - 110), W(185, 0, shoreZ - 110)
	dock(f, W(-140, 0, shoreZ - 6), leftEnd, 11, deckY, false, rng)
	dock(f, W(140, 0, shoreZ - 6), rightEnd, 11, deckY, false, rng)
	task.wait()

	-- fenerler: iskeleler boyunca
	local posts = {}
	for x = -140, 140, 35 do
		table.insert(posts, lanternPost(f, W(x, deckY, shoreZ - 6.4), math.pi, 9))
	end
	for z = shoreZ - 30, H.pierTip + 10, -30 do
		lanternPost(f, W(-5.6, deckY, z), -math.pi / 2, 8)
		lanternPost(f, W(5.6, deckY, z - 15), math.pi / 2, 8)
	end
	for _, sx in { -1, 1 } do
		lanternPost(f, W(sx * 34, deckY, H.pierTip + 1), 0, 9)
		local tip = sx < 0 and leftEnd or rightEnd
		lanternPost(f, Vector3.new(tip.X, deckY, tip.Z), 0, 9)
	end
	-- iskele fenerleri arasında ip ampuller
	for i = 1, #posts - 1 do
		local a = posts[i]:FindFirstChild("Post")
		local b = posts[i + 1]:FindFirstChild("Post")
		if a and b then
			stringLights(f, a.Position + Vector3.new(0, a.Size.X / 2 - 0.5, 0), b.Position + Vector3.new(0, b.Size.X / 2 - 0.5, 0), 6)
		end
	end
	task.wait()

	-- bağlı kayıklar ve bir küçük gemi
	rowboat(f, W(-14, 0.6, shoreZ - 50), 0, rng)
	rowboat(f, W(14, 0.6, shoreZ - 82), 0.05, rng)
	rowboat(f, W(-110, 0.6, shoreZ - 40), 0.5, rng)
	rowboat(f, W(108, 0.6, shoreZ - 46), -0.5, rng)
	hull(f, CFrame.new(W(222, 1.2, shoreZ - 90)) * CFrame.Angles(0, math.rad(-35), 0), {
		name = "MooredSloop", L = 46, W = 13, H = 7, mast = 30, sail = Color3.fromRGB(196, 184, 156), flag = Color3.fromRGB(30, 28, 30), lantern = true, seed = 4,
	})
	-- yük: fıçılar, sandıklar, halat
	for k = 1, 10 do
		local x = rng:NextNumber(-140, 140)
		local p = W(x, deckY + 0.25, shoreZ + rng:NextNumber(-4, 3))
		if rng:NextNumber() < 0.5 then
			Util.cyl(f, "Barrel", 3.2, 2.6, CFrame.new(p + Vector3.new(0, 1.6, 0)) * CFrame.Angles(0, 0, math.pi / 2), DARK, Enum.Material.Wood)
		else
			Util.part(f, "Crate", Vector3.new(3, 3, 3), CFrame.new(p + Vector3.new(0, 1.5, 0)) * CFrame.Angles(0, rng:NextNumber(0, 1), 0), PLANK, Enum.Material.WoodPlanks)
		end
	end

	-- meydan: ahşap zemin + kamp ateşi
	local plazaC = Vector3.new(O.X + H.spawn[1], gy(H.spawn[1], H.spawn[2]) + 0.1, O.Z + H.spawn[2])
	Util.part(f, "Plaza", Vector3.new(64, 1, 54), CFrame.new(plazaC), PLANK, Enum.Material.WoodPlanks)
	local fireP = plazaC + Vector3.new(0, 0.6, 12)
	for k = 1, 8 do
		local a = k / 8 * 6.28
		Util.ball(f, "FireStone", Vector3.new(2.2, 1.4, 2.2), CFrame.new(fireP + Vector3.new(math.cos(a) * 3.2, 0.3, math.sin(a) * 3.2)), Color3.fromRGB(90, 88, 84), Enum.Material.Slate)
	end
	local coals = Util.part(f, "Campfire", Vector3.new(3, 1, 3), CFrame.new(fireP + Vector3.new(0, 0.4, 0)), FIRE, Enum.Material.Neon)
	local fire = Instance.new("Fire")
	fire.Size = 7
	fire.Heat = 9
	fire.Parent = coals
	Util.light(coals, 2.2, 36, FIRELIGHT)
	chimneySmoke(coals, 3, Color3.fromRGB(70, 70, 70))
	for _, a in { 0.4, 2.2, 4.2 } do
		Util.cyl(f, "LogSeat", 7, 1.8, CFrame.new(fireP + Vector3.new(math.cos(a) * 8, 0.6, math.sin(a) * 8)) * CFrame.Angles(0, -a + math.pi / 2, 0), BARK2, Enum.Material.Wood)
	end
	for _, c in { { -30, -24 }, { 30, -24 }, { -30, 24 }, { 30, 24 } } do
		torch(f, plazaC + Vector3.new(c[1], 0.5, c[2]))
	end

	-- 3 dükkân (şimdilik sadece görüntü; işlevleri 2. aşamada)
	-- Demirci (sol)
	local forgeCF = CFrame.new(W(-88, gy(-88, shoreZ + 58) - 0.3, shoreZ + 58)) * CFrame.Angles(0, math.rad(25), 0)
	local forge = shack(f, forgeCF, 26, 18, 10, { name = "Forge", wall = Color3.fromRGB(96, 92, 88), roof = Color3.fromRGB(60, 56, 54), open = true })
	local chimney = Util.part(forge, "Chimney", Vector3.new(5, 26, 5), forgeCF * CFrame.new(-8, 13, 5), Color3.fromRGB(100, 96, 92), Enum.Material.Cobblestone)
	chimneySmoke(Util.zone(forge, "SmokeTop", Vector3.new(3, 1, 3), forgeCF * CFrame.new(-8, 26.5, 5)), 6, Color3.fromRGB(60, 58, 56))
	local hearth = Util.part(forge, "Hearth", Vector3.new(7, 3, 5), forgeCF * CFrame.new(-6, 2.3, 4), Color3.fromRGB(80, 76, 72), Enum.Material.Cobblestone)
	local coal = Util.part(forge, "Coals", Vector3.new(5, 0.6, 3.4), forgeCF * CFrame.new(-6, 3.9, 4), Color3.fromRGB(255, 110, 40), Enum.Material.Neon)
	Util.light(coal, 2.5, 26, Color3.fromRGB(255, 120, 50))
	local _ = hearth
	-- örs (dışarıda, kütük üstünde)
	local anvilP = (forgeCF * CFrame.new(4, 0, -14)).Position
	Util.cyl(forge, "Stump", 3, 3.4, CFrame.new(anvilP + Vector3.new(0, 1.5, 0)) * CFrame.Angles(0, 0, math.pi / 2), BARK2, Enum.Material.Wood)
	Util.part(forge, "Anvil", Vector3.new(4.2, 1.6, 1.8), CFrame.new(anvilP + Vector3.new(0, 3.8, 0)), IRON, Enum.Material.Metal)
	Util.part(forge, "AnvilFoot", Vector3.new(2, 1.2, 1.4), CFrame.new(anvilP + Vector3.new(0, 2.6, 0)), IRON, Enum.Material.Metal)
	Util.wedge(forge, "AnvilHorn", Vector3.new(1.2, 1.2, 2), CFrame.new(anvilP + Vector3.new(3.1, 4.1, 0)) * CFrame.Angles(0, -math.pi / 2, 0), IRON, Enum.Material.Metal)
	Util.cyl(forge, "QuenchBarrel", 3, 3, CFrame.new(anvilP + Vector3.new(-5, 1.5, 1)) * CFrame.Angles(0, 0, math.pi / 2), DARK, Enum.Material.Wood)
	sign(forge, (forgeCF * CFrame.new(0, 13.2, -9.6)).Position, math.rad(25) + math.pi, "FORGE", 11)
	torch(f, (forgeCF * CFrame.new(-14, 0, -12)).Position)

	-- Gemi Ustası (sağ): büyük açık atölye + vinç
	local swCF = CFrame.new(W(92, gy(92, shoreZ + 56) - 0.3, shoreZ + 56)) * CFrame.Angles(0, math.rad(-22), 0)
	local sw = shack(f, swCF, 34, 24, 12, { name = "Shipwright", wall = Color3.fromRGB(122, 88, 58), roof = Color3.fromRGB(78, 60, 46), open = true })
	for k = 1, 4 do
		Util.part(sw, "Lumber", Vector3.new(1.4, 1, 16), swCF * CFrame.new(20, 0.9 + k * 1.05, -4 + (k % 2) * 0.4), PLANK:Lerp(BARK2, k * 0.1), Enum.Material.Wood)
	end
	-- yapım aşamasında bir gövde iskeleti
	for k = -2, 2 do
		Util.part(sw, "Rib", Vector3.new(9, 0.8, 0.8), swCF * CFrame.new(0, 4, k * 3) * CFrame.Angles(0, 0, 0), BARK2, Enum.Material.Wood)
	end
	Util.part(sw, "Keel", Vector3.new(1, 1, 16), swCF * CFrame.new(0, 1.6, 0), BARK2, Enum.Material.Wood)
	sign(sw, (swCF * CFrame.new(0, 15.4, -12.6)).Position, math.rad(-22) + math.pi, "SHIPWRIGHT", 15)
	-- vinç (sağ iskelenin başında)
	local craneBase = W(158, deckY, shoreZ - 30)
	Util.pole(sw, "CraneMast", craneBase.X, craneBase.Z, deckY, deckY + 28, 1.6, DARK, Enum.Material.Wood)
	local boomEnd = craneBase + Vector3.new(-14, 30, -10)
	Util.rod(sw, "CraneBoom", craneBase + Vector3.new(0, 14, 0), boomEnd, 1.1, DARK, Enum.Material.Wood)
	Util.rod(sw, "CraneStay", craneBase + Vector3.new(0, 28, 0), boomEnd, 0.3, Color3.fromRGB(160, 140, 100), Enum.Material.Fabric)
	local hang = boomEnd - Vector3.new(0, 14, 0)
	Util.rod(sw, "CraneRope", boomEnd, hang, 0.25, Color3.fromRGB(160, 140, 100), Enum.Material.Fabric)
	Util.part(sw, "CraneCrate", Vector3.new(4, 3.4, 4), CFrame.new(hang - Vector3.new(0, 1.7, 0)), PLANK, Enum.Material.WoodPlanks)
	torch(f, (swCF * CFrame.new(18, 0, -14)).Position)

	-- Olta Dükkânı (renkli): meydanın batısında
	local rsCF = CFrame.new(W(-58, gy(-58, shoreZ + 112) - 0.3, shoreZ + 112)) * CFrame.Angles(0, math.rad(40), 0)
	local rs = shack(f, rsCF, 16, 12, 9, { name = "RodShop", wall = Color3.fromRGB(70, 128, 132), roof = Color3.fromRGB(170, 60, 48), roofMat = Enum.Material.WoodPlanks })
	-- çizgili tente
	local cols = { Color3.fromRGB(230, 70, 60), Color3.fromRGB(250, 210, 80), Color3.fromRGB(60, 170, 170) }
	for k = 0, 5 do
		Util.part(rs, "Awning", Vector3.new(16 / 6, 0.3, 6), rsCF * CFrame.new(-8 + 16 / 12 + k * 16 / 6, 8.4, -8.4) * CFrame.Angles(math.rad(-22), 0, 0), cols[k % 3 + 1], Enum.Material.Fabric)
	end
	-- olta rafı
	local rodCols = { Color3.fromRGB(230, 80, 70), Color3.fromRGB(80, 170, 240), Color3.fromRGB(250, 200, 70), Color3.fromRGB(120, 220, 110), Color3.fromRGB(200, 120, 240) }
	Util.part(rs, "RackBar", Vector3.new(12, 0.5, 0.5), rsCF * CFrame.new(0, 6.5, -7.4), DARK, Enum.Material.Wood)
	for k, col in rodCols do
		Util.part(rs, "Rod", Vector3.new(0.35, 9, 0.35), rsCF * CFrame.new(-5 + (k - 1) * 2.5, 4.4, -7.8) * CFrame.Angles(0, 0, math.rad(6)), col, Enum.Material.SmoothPlastic)
	end
	-- ağ
	local net = Util.part(rs, "Net", Vector3.new(0.2, 6, 8), rsCF * CFrame.new(8.6, 5, 0), Color3.fromRGB(200, 190, 160), Enum.Material.Fabric)
	net.Transparency = 0.35
	sign(rs, (rsCF * CFrame.new(0, 11.8, -6.8)).Position, math.rad(40) + math.pi, "ROD SHOP", 12)
	lanternPost(f, (rsCF * CFrame.new(-10, 0, -10)).Position, 0, 9)

	-- kazıklı kulübeler
	shack(f, CFrame.new(W(52, gy(52, shoreZ + 118) - 0.3, shoreZ + 118)) * CFrame.Angles(0, math.rad(-150), 0), 14, 12, 8, { name = "Hut", stilts = true })
	shack(f, CFrame.new(W(-112, gy(-112, shoreZ + 100) - 0.3, shoreZ + 100)) * CFrame.Angles(0, math.rad(150), 0), 14, 12, 8, { name = "Hut", stilts = true })
	shack(f, CFrame.new(W(118, gy(118, shoreZ + 108) - 0.3, shoreZ + 108)) * CFrame.Angles(0, math.rad(-120), 0), 12, 10, 7, { name = "Hut", stilts = true })
	task.wait()

	-- kalabalık: ek kulübeler, gözcü kulesi, çitler, yük yığınları, fenerler
	shack(f, CFrame.new(W(-22, gy(-22, shoreZ + 162) - 0.3, shoreZ + 162)) * CFrame.Angles(0, math.rad(175), 0), 20, 14, 9, { name = "Tavern", wall = Color3.fromRGB(104, 74, 50), roof = Color3.fromRGB(96, 52, 40), roofMat = Enum.Material.WoodPlanks })
	shack(f, CFrame.new(W(-80, gy(-80, shoreZ + 150) - 0.3, shoreZ + 150)) * CFrame.Angles(0, math.rad(160), 0), 12, 10, 7, { name = "Hut" })
	shack(f, CFrame.new(W(88, gy(88, shoreZ + 160) - 0.3, shoreZ + 160)) * CFrame.Angles(0, math.rad(-165), 0), 12, 10, 7, { name = "Hut" })
	-- gözcü kulesi (meydanın solunda, iskeleye bakar)
	local tw = Instance.new("Model")
	tw.Name = "Watchtower"
	local tb = W(-48, gy(-48, shoreZ + 28) - 0.3, shoreZ + 28)
	for _, c in { { -4, -4 }, { 4, -4 }, { -4, 4 }, { 4, 4 } } do
		Util.pole(tw, "Leg", tb.X + c[1], tb.Z + c[2], tb.Y, tb.Y + 26, 1.2, DARK, Enum.Material.Wood)
	end
	Util.part(tw, "Platform", Vector3.new(11, 0.8, 11), CFrame.new(tb + Vector3.new(0, 26, 0)), PLANK, Enum.Material.WoodPlanks)
	for _, c in { { 0, -5.2, 11, 0.5 }, { 0, 5.2, 11, 0.5 }, { -5.2, 0, 0.5, 11 }, { 5.2, 0, 0.5, 11 } } do
		Util.part(tw, "Rail", Vector3.new(c[3], 2.4, c[4]), CFrame.new(tb + Vector3.new(c[1], 27.6, c[2])), DARK, Enum.Material.Wood)
	end
	Util.part(tw, "Roof", Vector3.new(13, 0.8, 13), CFrame.new(tb + Vector3.new(0, 33, 0)) * CFrame.Angles(0, math.rad(45), 0), Color3.fromRGB(78, 60, 46), Enum.Material.WoodPlanks)
	for _, c in { { -4, -4 }, { 4, 4 } } do
		Util.pole(tw, "RoofPost", tb.X + c[1], tb.Z + c[2], tb.Y + 26, tb.Y + 33, 0.6, DARK, Enum.Material.Wood)
	end
	local tl = Util.part(tw, "Lantern", Vector3.new(1.4, 1.8, 1.4), CFrame.new(tb + Vector3.new(0, 31, 0)), FIRE, Enum.Material.Neon)
	Util.light(tl, 2, 40, FIRELIGHT)
	local flag = Util.part(tw, "Flag", Vector3.new(0.2, 3, 5), CFrame.new(tb + Vector3.new(0, 37, 2.5)), Color3.fromRGB(30, 28, 30), Enum.Material.Fabric)
	flag.CanCollide = false
	Util.pole(tw, "FlagPole", tb.X, tb.Z, tb.Y + 33, tb.Y + 39, 0.3, DARK, Enum.Material.Wood)
	tw.Parent = f
	-- çitler (yolun iki yanı)
	for _, sx in { -1, 1 } do
		for k = 0, 4 do
			local z0 = shoreZ + 12 + k * 9
			local p0 = W(sx * 9, gy(sx * 9, z0) , z0)
			Util.pole(f, "FencePost", p0.X, p0.Z, p0.Y - 0.5, p0.Y + 3, 0.5, DARK, Enum.Material.Wood)
			if k < 4 then
				local p1 = W(sx * 9, p0.Y, z0 + 9)
				Util.beam(f, "FenceRail", p0 + Vector3.new(0, 2.2, 0), p1 + Vector3.new(0, 2.2, 0), 0.3, 0.4, PLANK_OLD, Enum.Material.Wood)
			end
		end
	end
	-- yük yığınları dükkânların yanında
	for _, c in { { -60, 40 }, { 60, 36 }, { 30, 70 }, { -30, 100 }, { 120, 70 }, { -118, 60 } } do
		local base = gp(c[1], shoreZ + c[2])
		for k = 1, rng:NextInteger(3, 6) do
			local o = Vector3.new(rng:NextNumber(-4, 4), 0, rng:NextNumber(-4, 4))
			if rng:NextNumber() < 0.5 then
				Util.cyl(f, "Barrel", 3.2, 2.6, CFrame.new(base + o + Vector3.new(0, 1.6, 0)) * CFrame.Angles(0, 0, math.pi / 2), DARK, Enum.Material.Wood)
			else
				Util.part(f, "Crate", Vector3.new(3, 3, 3), CFrame.new(base + o + Vector3.new(0, 1.5 + (k > 3 and 3 or 0), 0)) * CFrame.Angles(0, rng:NextNumber(0, 1), 0), PLANK, Enum.Material.WoodPlanks)
			end
		end
	end
	-- meydan çevresine ve patikaya fenerler
	for _, c in { { -40, 20 }, { 40, 20 }, { -40, 110 }, { 40, 110 }, { 0, 135 }, { -95, 120 }, { 100, 125 } } do
		lanternPost(f, gp(c[1], shoreZ + c[2]), rng:NextNumber(0, 6.28), 9)
	end

	-- liman çevresine mangrov ve palmiye (arka ve yanlar)
	local plants = Instance.new("Folder")
	plants.Name = "Plants"
	plants.Parent = f
	for k = 1, 80 do
		local a = rng:NextNumber(math.rad(-15), math.rad(195))
		local r = rng:NextNumber(H.r * 0.72, H.r * 1.25)
		local x, z = H.x + math.cos(a) * r, H.z + 60 + math.sin(a) * r * 0.9
		if math.abs(x) > 130 or z > shoreZ + 150 then
			local g = gy(x, z)
			if g > -4 then
				if rng:NextNumber() < 0.65 then
					mangrove(plants, W(x, math.max(g, -1), z), rng:NextNumber(0.9, 1.35), rng)
				else
					swampPalm(plants, W(x, g, z), rng)
				end
			end
		end
		if k % 8 == 0 then
			task.wait()
		end
	end
	-- iki yandaki palmiyeler (görseldeki gibi limanı çerçeveler)
	for _, c in { { -140, 985 }, { -158, 1030 }, { 142, 985 }, { 160, 1035 }, { -132, 1075 }, { 136, 1080 } } do
		local g = gy(c[1], c[2])
		if g > -4 then
			mangrove(plants, W(c[1], math.max(g, -1), c[2]), 1.4, rng)
		end
	end
	for k = 1, 30 do
		local x, z = rng:NextNumber(-130, 130), rng:NextNumber(shoreZ + 30, shoreZ + 150)
		local g = gy(x, z)
		if g > 3 and math.abs(x) > 50 then
			bush(plants, W(x, g, z), 1, rng)
		end
		if k % 4 == 0 then
			glowPlant(plants, W(x, g, z), rng, false)
		end
	end
	fireflies(f, W(0, 14, shoreZ + 80), Vector3.new(300, 18, 160), 10)
	return f
end

-- =====================================================================================
-- 2) LANETLİ KOY
-- =====================================================================================
function Swamp.Cove(root)
	local f = Util.fresh("Model", "CursedCove", root)
	local K = C.Cove
	local rng = Random.new(2002)
	local center = W(K.x, 0, K.z)
	local function ringPos(a, r)
		return K.x + math.cos(a) * r, K.z + math.sin(a) * r
	end

	-- girdap: iç içe dönen halkalar (client SwampAtmosphere döndürür: tag "SwampSpin", attribute SpinSpeed)
	local vortex = Instance.new("Model")
	vortex.Name = "Vortex"
	local disc = Util.cyl(vortex, "Pool", 0.4, 90, CFrame.new(center + Vector3.new(0, 0.25, 0)) * CFrame.Angles(0, 0, math.pi / 2), Color3.fromRGB(20, 120, 120), Enum.Material.Neon)
	disc.Transparency = 0.55
	disc.CanCollide = false
	for ring = 1, 4 do
		local rm = Instance.new("Model")
		rm.Name = "Ring" .. ring
		local r = 8 + ring * 9
		local segs = 8 + ring * 3
		for s = 1, segs do
			local a = s / segs * math.pi * 2
			local p = center + Vector3.new(math.cos(a) * r, 0.5 + ring * 0.05, math.sin(a) * r)
			local seg = Util.part(rm, "Arc", Vector3.new(1.6, 0.3, r * 2 * math.pi / segs * 0.55), CFrame.lookAt(p, p + Vector3.new(-math.sin(a), 0, math.cos(a))) * CFrame.Angles(0, math.rad(-18), 0), SPECTRAL:Lerp(Color3.new(1, 1, 1), ring == 1 and 0.4 or 0), Enum.Material.Neon)
			seg.CanCollide = false
			seg.CastShadow = false
			seg.Transparency = 0.1 + ring * 0.12
		end
		rm.Parent = vortex
		rm.WorldPivot = CFrame.new(center)
		CollectionService:AddTag(rm, "SwampSpin")
		rm:SetAttribute("SpinSpeed", (ring % 2 == 0 and -1 or 1) * (60 - ring * 9))
	end
	local core = Util.ball(vortex, "Core", Vector3.new(10, 2, 10), CFrame.new(center + Vector3.new(0, 0.6, 0)), Color3.fromRGB(190, 255, 245), Enum.Material.Neon)
	core.CanCollide = false
	Util.light(core, 4, 70, SPECTRAL)
	local col = Util.cyl(vortex, "Column", 46, 26, CFrame.new(center + Vector3.new(0, 23, 0)) * CFrame.Angles(0, 0, math.pi / 2), SPECTRAL, Enum.Material.ForceField)
	col.Transparency = 0.5
	col.CanCollide = false
	local swirl = Instance.new("ParticleEmitter")
	swirl.Rate = 26
	swirl.Lifetime = NumberRange.new(2.5, 4)
	swirl.Speed = NumberRange.new(3, 7)
	swirl.SpreadAngle = Vector2.new(60, 60)
	swirl.Acceleration = Vector3.new(0, 6, 0)
	swirl.RotSpeed = NumberRange.new(-120, 120)
	swirl.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.5), NumberSequenceKeypoint.new(1, 0) })
	swirl.Color = ColorSequence.new(SPECTRAL, Color3.fromRGB(200, 255, 250))
	swirl.LightEmission = 1
	swirl.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	swirl.Parent = core
	vortex.Parent = f

	-- tayfsal sis ve yeşil közler (koyun üstünde)
	for k = 1, 5 do
		local a = k / 5 * math.pi * 2
		local p = center + Vector3.new(math.cos(a) * 160, 12, math.sin(a) * 160)
		local z = Util.zone(f, "SpectralMist", Vector3.new(220, 6, 220), CFrame.new(p))
		local e = Instance.new("ParticleEmitter")
		e.Shape = Enum.ParticleEmitterShape.Box
		e.Rate = 2.5
		e.Lifetime = NumberRange.new(12, 18)
		e.Speed = NumberRange.new(0.5, 2)
		e.SpreadAngle = Vector2.new(180, 10)
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 40), NumberSequenceKeypoint.new(1, 80) })
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.82), NumberSequenceKeypoint.new(0.7, 0.85), NumberSequenceKeypoint.new(1, 1) })
		e.Color = ColorSequence.new(Color3.fromRGB(110, 220, 190))
		e.LightEmission = 0.35
		e.RotSpeed = NumberRange.new(-6, 6)
		e.Rotation = NumberRange.new(0, 360)
		e.Texture = "rbxasset://textures/particles/smoke_main.dds"
		e.Parent = z
		local em = Instance.new("ParticleEmitter")
		em.Shape = Enum.ParticleEmitterShape.Box
		em.Rate = 6
		em.Lifetime = NumberRange.new(4, 7)
		em.Speed = NumberRange.new(1, 3)
		em.Acceleration = Vector3.new(0, 2, 0)
		em.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 0) })
		em.Color = ColorSequence.new(Color3.fromRGB(140, 255, 120))
		em.LightEmission = 1
		em.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		em.Parent = z
	end

	-- batık gemiler: kayalıklara saplanmış, köklerle sarılmış
	local wrecks = {
		{ a = math.rad(232), r = coveR(math.rad(232)) - 130, yaw = 30, roll = 18, pitch = -10, sink = -5, L = 120, Wd = 30, H = 18, mast = 70 },
		{ a = math.rad(305), r = coveR(math.rad(305)) - 125, yaw = -40, roll = -22, pitch = 12, sink = -6, L = 110, Wd = 28, H = 17, mast = 64 },
		{ a = math.rad(165), r = coveR(math.rad(165)) - 100, yaw = 75, roll = 25, pitch = 6, sink = -4, L = 76, Wd = 20, H = 12, mast = 44 },
		{ a = math.rad(15), r = coveR(math.rad(15)) - 95, yaw = -70, roll = -15, pitch = -14, sink = -4, L = 84, Wd = 22, H = 13, mast = 48 },
	}
	for i, w in wrecks do
		local x, z = ringPos(w.a, w.r)
		local cf = CFrame.new(W(x, w.sink, z)) * CFrame.Angles(0, math.rad(w.yaw), 0)
		local m = hull(f, cf, {
			name = "CursedWreck", L = w.L, W = w.Wd, H = w.H, mast = w.mast, broken = true, seed = 20 + i,
			sail = Color3.fromRGB(60, 70, 64), wood = Color3.fromRGB(64, 56, 46), trim = Color3.fromRGB(40, 36, 30),
			tilt = CFrame.Angles(math.rad(w.pitch), 0, math.rad(w.roll)),
		})
		-- gövdeyi saran kökler
		for _ = 1, 6 do
			local p0 = (cf * CFrame.new(rng:NextNumber(-w.Wd, w.Wd), w.H * 0.8, rng:NextNumber(-w.L * 0.35, w.L * 0.35))).Position
			local dirOut = (Vector3.new(p0.X, 0, p0.Z) - Vector3.new(center.X, 0, center.Z)).Unit
			local p1 = p0 + dirOut * rng:NextNumber(14, 26) + Vector3.new(0, rng:NextNumber(6, 20), 0)
			shadowless(Util.rod(m, "Root", p0 - Vector3.new(0, w.H, 0), p0, 1.1, BARK2, Enum.Material.Wood))
			shadowless(Util.rod(m, "Root", p0, p1, 1.3, BARK, Enum.Material.Wood))
		end
		for _ = 1, 3 do
			glowPlant(m, (cf * CFrame.new(rng:NextNumber(-w.Wd * 0.4, w.Wd * 0.4), w.H * 0.4, rng:NextNumber(-w.L * 0.3, w.L * 0.3))).Position, rng, false)
		end
		task.wait()
	end

	-- kayalıklardan sarkan dev mangrov kökleri ve sarmaşıklar
	local angles = coveAngles()
	for i = 1, #angles, 2 do
		local a = angles[i] + rng:NextNumber(-0.03, 0.03)
		local tx, tz = ringPos(a, coveR(a) + 40)
		local topY = gy(tx, tz)
		if topY > 30 then
			local start = W(tx, topY - 2, tz)
			local wx, wz = ringPos(a, coveR(a) - 14)
			local bottom = W(wx, rng:NextNumber(-4, 2), wz)
			local mid = start:Lerp(bottom, 0.5) + Vector3.new(0, rng:NextNumber(-6, 6), 0) - (Vector3.new(math.cos(a), 0, math.sin(a)) * 6)
			local m = Instance.new("Model")
			m.Name = "CliffRoots"
			shadowless(Util.rod(m, "Root", start, mid, rng:NextNumber(3.5, 5.5), BARK, Enum.Material.Wood))
			shadowless(Util.rod(m, "Root", mid, bottom, rng:NextNumber(2.5, 4), BARK2, Enum.Material.Wood))
			-- sarkan sarmaşıklar
			for _ = 1, 2 do
				local vx, vz = ringPos(a + rng:NextNumber(-0.05, 0.05), coveR(a) + 18)
				local vy = gy(vx, vz)
				if vy > 20 then
					local len = rng:NextNumber(20, 55)
					local v = Util.part(m, "Vine", Vector3.new(rng:NextNumber(4, 8), len, 0.4), CFrame.new(W(vx, vy - len / 2, vz)) * CFrame.Angles(0, -a + math.pi / 2, 0), VINE:Lerp(MOSS, rng:NextNumber()), Enum.Material.Grass)
					v.CanCollide = false
					v.CastShadow = false
				end
			end
			if rng:NextNumber() < 0.45 then
				local gx, gz = ringPos(a, coveR(a) - 2)
				glowPlant(m, W(gx, math.max(gy(gx, gz, 30), 0.5), gz), rng, i % 6 == 1)
			end
			noCollide(m)
			m.Parent = f
		end
		if i % 10 == 0 then
			task.wait()
		end
	end

	-- kayalığın tepesine mangrov ve ölü ağaçlar
	for _ = 1, 40 do
		local a = angles[rng:NextInteger(1, #angles)]
		local x, z = ringPos(a, coveR(a) + rng:NextNumber(60, K.wallR))
		local g = gy(x, z)
		if g > 40 then
			if rng:NextNumber() < 0.6 then
				mangrove(f, W(x, g - 1, z), rng:NextNumber(1.2, 1.8), rng)
			else
				deadTree(f, W(x, g - 1, z), rng:NextNumber(1.2, 1.6), rng)
			end
		end
	end
	task.wait()

	-- şelaleler: kayalık tepesinden koya dökülür
	for _, deg in { 228, 270, 318 } do
		local a = math.rad(deg)
		local tx, tz = ringPos(a, coveR(a) + 26)
		local topY = gy(tx, tz)
		if topY > 30 then
			-- duvarın koya en çok çıkıntı yaptığı noktayı bul, şelaleyi onun önüne koy
			local rp = RaycastParams.new()
			rp.FilterType = Enum.RaycastFilterType.Include
			rp.FilterDescendantsInstances = { workspace.Terrain }
			rp.IgnoreWater = true
			local minR = coveR(a) + 20
			for _, side in { -12, 0, 12 } do
				local sa = a + side / K.innerR
				for yy = 4, topY - 6, 8 do
					local o = Vector3.new(center.X, yy, center.Z)
					local dir = Vector3.new(math.cos(sa), 0, math.sin(sa)) * (coveR(a) + 120)
					local hit = workspace:Raycast(o, dir, rp)
					if hit then
						local d = (Vector3.new(hit.Position.X, 0, hit.Position.Z) - Vector3.new(center.X, 0, center.Z)).Magnitude
						minR = math.min(minR, d)
					end
				end
			end
			local fx, fz = ringPos(a, minR - 3)
			local h = topY
			local p = W(fx, h / 2, fz)
			local face = CFrame.lookAt(p, Vector3.new(center.X, p.Y, center.Z))
			local sheet = Util.part(f, "Waterfall", Vector3.new(30, h, 1.5), face, Color3.fromRGB(170, 230, 225), Enum.Material.Glass)
			sheet.Transparency = 0.15
			sheet.CanCollide = false
			sheet.CastShadow = false
			-- tepeden düşen su damlaları
			local top = Util.zone(f, "FallTop", Vector3.new(20, 1, 2), face * CFrame.new(0, h / 2, -1))
			local e = Instance.new("ParticleEmitter")
			e.Shape = Enum.ParticleEmitterShape.Box
			e.EmissionDirection = Enum.NormalId.Bottom
			e.Rate = 70
			e.Lifetime = NumberRange.new(h / 45, h / 38)
			e.Speed = NumberRange.new(8, 12)
			e.Acceleration = Vector3.new(0, -60, 0)
			e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 3), NumberSequenceKeypoint.new(1, 6) })
			e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 0.7) })
			e.Color = ColorSequence.new(Color3.fromRGB(210, 245, 240))
			e.LightEmission = 0.25
			e.Texture = "rbxasset://textures/particles/smoke_main.dds"
			e.Parent = top
			-- dipteki köpük ve buhar
			local foam = Util.cyl(f, "Foam", 0.4, 34, CFrame.new(W(fx, 0.3, fz) + face.LookVector * 8) * CFrame.Angles(0, 0, math.pi / 2), Color3.fromRGB(230, 250, 245), Enum.Material.SmoothPlastic)
			foam.Transparency = 0.35
			foam.CanCollide = false
			chimneySmoke(foam, 8, Color3.fromRGB(220, 240, 235))
		end
	end
	return f
end

-- =====================================================================================
-- 3) YEŞİM TAPINAĞI
-- =====================================================================================
local function stoneBlock(parent, name, size, cf, col, mossy, rng)
	local p = Util.part(parent, name, size, cf, col, Enum.Material.Cobblestone)
	if mossy and size.Y > 3 then
		local top = Util.part(parent, "Moss", Vector3.new(size.X + 0.3, 0.5, size.Z + 0.3), cf * CFrame.new(0, size.Y / 2, 0), MOSS, Enum.Material.Grass)
		top.CanCollide = false
		-- sarkan sarmaşık
		if rng and rng:NextNumber() < 0.6 then
			local len = size.Y * rng:NextNumber(0.4, 0.9)
			local v = Util.part(parent, "Vine", Vector3.new(math.min(size.X, 3), len, 0.25), cf * CFrame.new(rng:NextNumber(-size.X / 3, size.X / 3), size.Y / 2 - len / 2, -size.Z / 2 - 0.2), VINE, Enum.Material.Grass)
			v.CanCollide = false
			v.CastShadow = false
		end
	end
	return p
end

local function pillar(parent, base, h, d, col, rng, broken)
	local m = Instance.new("Model")
	m.Name = broken and "BrokenPillar" or "Pillar"
	Util.part(m, "Plinth", Vector3.new(d + 1.6, 1.4, d + 1.6), CFrame.new(base + Vector3.new(0, 0.7, 0)), col:Lerp(Color3.new(0, 0, 0), 0.15), Enum.Material.Cobblestone)
	local hh = broken and h * rng:NextNumber(0.3, 0.6) or h
	local shaft = Util.cyl(m, "Shaft", hh, d, CFrame.new(base + Vector3.new(0, 1.4 + hh / 2, 0)) * CFrame.Angles(0, 0, math.pi / 2), col, Enum.Material.Cobblestone)
	if not broken then
		Util.part(m, "Capital", Vector3.new(d + 1.4, 1.2, d + 1.4), CFrame.new(base + Vector3.new(0, 2 + hh, 0)), col:Lerp(Color3.new(0, 0, 0), 0.1), Enum.Material.Cobblestone)
	end
	-- sarmaşık sarması
	local v = Util.part(m, "Vine", Vector3.new(d * 0.5, hh * 0.8, d + 0.3), shaft.CFrame * CFrame.Angles(0, 0, -math.pi / 2) * CFrame.new(d * 0.3, -hh * 0.05, 0), VINE, Enum.Material.Grass)
	v.CanCollide = false
	v.CastShadow = false
	m.Parent = parent
	return m
end

local function archway(parent, cf, w, h, col, rng)
	local m = Instance.new("Model")
	m.Name = "Arch"
	for _, sx in { -1, 1 } do
		stoneBlock(m, "Jamb", Vector3.new(3, h, 3), cf * CFrame.new(sx * (w / 2 + 1.5), h / 2, 0), col, true, rng)
	end
	stoneBlock(m, "Lintel", Vector3.new(w + 6, 3, 3.4), cf * CFrame.new(0, h + 1.5, 0), col:Lerp(Color3.new(0, 0, 0), 0.1), true, rng)
	m.Parent = parent
	return m
end

local function brokenWall(parent, cf, len, h, col, rng)
	-- kırık üst kenarlı duvar: yan yana farklı yükseklikte bloklar
	local m = Instance.new("Model")
	m.Name = "RuinWall"
	local seg = 4
	local n = math.max(1, math.floor(len / seg))
	for k = 0, n - 1 do
		local hh = h * rng:NextNumber(0.35, 1)
		if rng:NextNumber() > 0.1 then
			stoneBlock(m, "Block", Vector3.new(seg, hh, 2.6), cf * CFrame.new(-len / 2 + seg * (k + 0.5), hh / 2, 0), col:Lerp(Color3.new(0, 0, 0), rng:NextNumber(0, 0.15)), true, rng)
		end
	end
	m.Parent = parent
	return m
end

local function rubble(parent, pos, col, rng, n)
	for _ = 1, n or 5 do
		local s = rng:NextNumber(1.2, 3.2)
		Util.part(parent, "Rubble", Vector3.new(s, s * 0.7, s * rng:NextNumber(0.8, 1.4)), CFrame.new(pos + Vector3.new(rng:NextNumber(-5, 5), s * 0.3, rng:NextNumber(-5, 5))) * CFrame.Angles(rng:NextNumber(-0.4, 0.4), rng:NextNumber(0, 6), rng:NextNumber(-0.4, 0.4)), col, Enum.Material.Cobblestone)
	end
end

local function brazier(parent, pos, color)
	local m = Instance.new("Model")
	m.Name = "Brazier"
	Util.part(m, "Stand", Vector3.new(2, 4, 2), CFrame.new(pos + Vector3.new(0, 2, 0)), Color3.fromRGB(60, 60, 60), Enum.Material.Slate)
	Util.cyl(m, "Bowl", 1.4, 4, CFrame.new(pos + Vector3.new(0, 4.6, 0)) * CFrame.Angles(0, 0, math.pi / 2), IRON, Enum.Material.Metal)
	local fl = Util.ball(m, "Flame", Vector3.new(2.6, 3, 2.6), CFrame.new(pos + Vector3.new(0, 6.2, 0)), color, Enum.Material.Neon)
	fl.CanCollide = false
	local fire = Instance.new("Fire")
	fire.Color = color
	fire.SecondaryColor = color:Lerp(Color3.new(1, 1, 1), 0.5)
	fire.Size = 4
	fire.Heat = 4
	fire.Parent = fl
	Util.light(fl, 2, 28, color)
	m.Parent = parent
	return m
end

-- ada çevresine bitki (kumsal koy açısını boş bırakır)
local function islandPlants(parent, isl, rng, coveAng, opts)
	opts = opts or {}
	local n = 0
	for _ = 1, opts.count or 40 do
		local a = rng:NextNumber(0, math.pi * 2)
		local diff = math.abs(((a - coveAng + math.pi) % (2 * math.pi)) - math.pi)
		if diff > math.rad(38) then
			local r = rng:NextNumber(isl.r * 0.55, isl.r * 1.12)
			local x, z = isl.x + math.cos(a) * r, isl.z + math.sin(a) * r
			local g = gy(x, z)
			if g > -5 then
				local q = rng:NextNumber()
				if r > isl.r * 0.85 or q < 0.5 then
					mangrove(parent, W(x, math.max(g, -1), z), rng:NextNumber(0.9, 1.3), rng)
				elseif q < 0.75 then
					swampPalm(parent, W(x, g, z), rng)
				elseif q < 0.88 then
					willow(parent, W(x, g, z), rng:NextNumber(0.9, 1.2), rng)
				else
					deadTree(parent, W(x, g, z), 1, rng)
				end
				n += 1
				if n % 8 == 0 then
					task.wait()
				end
			end
		end
	end
	for _ = 1, opts.bushes or 18 do
		local a = rng:NextNumber(0, math.pi * 2)
		local r = rng:NextNumber(isl.r * 0.3, isl.r * 0.9)
		local x, z = isl.x + math.cos(a) * r, isl.z + math.sin(a) * r
		local g = gy(x, z)
		if g > 3 then
			bush(parent, W(x, g, z), rng:NextNumber(0.8, 1.4), rng)
		end
	end
	for k = 1, opts.glow or 8 do
		local a = rng:NextNumber(0, math.pi * 2)
		local r = rng:NextNumber(isl.r * 0.7, isl.r * 1.0)
		local x, z = isl.x + math.cos(a) * r, isl.z + math.sin(a) * r
		local g = gy(x, z)
		if g > -1 then
			glowPlant(parent, W(x, math.max(g, 0.4), z), rng, k % 3 == 0)
		end
	end
end

function Swamp.Jade(root, markers)
	if markers then -- tek aşama yeniden kurulunca eski işaretler çoğalmasın
		for _, m in markers:GetChildren() do
			if m:GetAttribute("Island") == "Jade" then
				m:Destroy()
			end
		end
	end
	local f = Util.fresh("Model", "JadeTemple", root)
	local rng = Random.new(3003)
	local J = C.Jade
	local tx, tz = J.x - 10, J.z - 10
	local g = gy(tx, tz)
	local base = CFrame.new(W(tx, g - 0.6, tz)) * CFrame.Angles(0, math.rad(90), 0) -- giriş doğuya (koya) bakar (-Z yerel = doğu)
	-- tapınak ayrı modelde kurulur, sonra adaya göre büyütülür
	local templeModel = Instance.new("Model")
	templeModel.Name = "Temple"
	local f0 = f
	f = templeModel
	-- basamaklı platform
	for k = 0, 2 do
		stoneBlock(f, "Step", Vector3.new(64 - k * 8, 2.4, 54 - k * 8), base * CFrame.new(0, 1.2 + k * 2.4, 0), JADE:Lerp(JADE_DARK, k * 0.25), k == 0, rng)
	end
	local top = base * CFrame.new(0, 7.2, 0)
	-- iç oda (cella): kırık duvarlar
	brokenWall(f, top * CFrame.new(0, 0, 14), 30, 16, JADE, rng)
	brokenWall(f, top * CFrame.new(-15, 0, 2) * CFrame.Angles(0, math.pi / 2, 0), 24, 14, JADE, rng)
	brokenWall(f, top * CFrame.new(15, 0, 2) * CFrame.Angles(0, math.pi / 2, 0), 24, 10, JADE, rng)
	brokenWall(f, top * CFrame.new(-10, 0, -10), 10, 12, JADE, rng)
	brokenWall(f, top * CFrame.new(11, 0, -10), 8, 7, JADE, rng)
	archway(f, top * CFrame.new(0, 0, -11), 9, 12, JADE, rng)
	-- yan kemerler
	archway(f, top * CFrame.new(-22, 0, -6) * CFrame.Angles(0, math.pi / 2, 0), 7, 10, JADE_DARK, rng)
	archway(f, top * CFrame.new(22, 0, 8) * CFrame.Angles(0, math.pi / 2, 0), 7, 9, JADE_DARK, rng)
	-- sütun sırası (önde)
	for k, x in { -24, -12, 12, 24 } do
		pillar(f, (top * CFrame.new(x, 0, -21)).Position, 16, 3, JADE, rng, k == 2 or k == 4)
	end
	for k, z in { -8, 6, 18 } do
		pillar(f, (top * CFrame.new(-28, 0, z)).Position, 15, 2.8, JADE, rng, k == 2)
		pillar(f, (top * CFrame.new(28, 0, z)).Position, 15, 2.8, JADE, rng, k ~= 2)
	end
	-- devrilmiş sütun
	Util.cyl(f, "FallenColumn", 14, 3, top * CFrame.new(18, 1.6, -28) * CFrame.Angles(0, math.rad(30), 0), JADE, Enum.Material.Cobblestone)
	-- kırık idol: parlayan gözlü yeşim baş
	local head = stoneBlock(f, "IdolHead", Vector3.new(8, 9, 7), top * CFrame.new(0, 4.5, 9), JADE_DARK, true, rng)
	for _, sx in { -1, 1 } do
		local eye = Util.part(f, "IdolEye", Vector3.new(1.6, 1, 0.4), head.CFrame * CFrame.new(sx * 1.8, 1.2, -3.55), Color3.fromRGB(140, 255, 160), Enum.Material.Neon)
		eye.CanCollide = false
	end
	Util.light(head, 1.4, 18, Color3.fromRGB(120, 255, 150))
	-- yeşil ateşli mangallar
	brazier(f, (top * CFrame.new(-7, 0, -16)).Position, Color3.fromRGB(110, 255, 140))
	brazier(f, (top * CFrame.new(7, 0, -16)).Position, Color3.fromRGB(110, 255, 140))
	rubble(f, (top * CFrame.new(-16, 0, -16)).Position, JADE, rng, 6)
	rubble(f, (top * CFrame.new(18, 0, 18)).Position, JADE_DARK, rng, 7)
	rubble(f, (base * CFrame.new(30, 0, -30)).Position, JADE, rng, 5)
	f = f0
	local TS = J.templeScale or 2
	templeModel.WorldPivot = base
	templeModel.Parent = f
	templeModel:ScaleTo(TS)
	-- büyütülmüş tapınakta bir noktanın dünya konumu
	local function tp(x, y, z)
		return (base * CFrame.new(x * TS, (7.2 + y) * TS, z * TS)).Position
	end
	-- kapıdan koya giden yeşim taş yolu
	do
		local from = tp(0, 0, -34)
		local cx0, cz0 = J.x + J.cove[1], J.z + J.cove[2]
		local to = W(cx0 - 10, 0, cz0)
		local steps = math.floor((Vector3.new(to.X, 0, to.Z) - Vector3.new(from.X, 0, from.Z)).Magnitude / 9)
		for k = 0, steps do
			local q = from:Lerp(to, k / math.max(steps, 1))
			local qx, qz = q.X - O.X + rng:NextNumber(-1.5, 1.5), q.Z - O.Z + rng:NextNumber(-1.5, 1.5)
			local gg = gy(qx, qz)
			if gg > 1 then
				local st = Util.part(f, "PathStone", Vector3.new(rng:NextNumber(6, 8), 1, rng:NextNumber(5, 7)), CFrame.new(W(qx, gg + 0.1, qz)) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), JADE:Lerp(JADE_DARK, rng:NextNumber(0.2, 0.7)), Enum.Material.Cobblestone)
				st.CanCollide = false
			end
		end
		-- yolun iki yanında yıkık dikili taşlar
		for k = 1, 6 do
			local q = from:Lerp(to, k / 7)
			for _, side in { -1, 1 } do
				local qx, qz = q.X - O.X + side * 9, q.Z - O.Z + side * 3
				local gg = gy(qx, qz)
				if gg > 1 and rng:NextNumber() < 0.7 then
					pillar(f, W(qx, gg - 0.4, qz), rng:NextNumber(7, 13), 2.4, JADE_DARK, rng, rng:NextNumber() < 0.5)
				end
			end
		end
	end
	-- dağınık taş kalıntıları ada üstünde
	for _ = 1, 14 do
		local a = rng:NextNumber(0, 6.28)
		local r = rng:NextNumber(85, 190)
		local x, z = tx + math.cos(a) * r, tz + math.sin(a) * r
		local gg = gy(x, z)
		if gg > 3 then
			brokenWall(f, CFrame.new(W(x, gg - 0.5, z)) * CFrame.Angles(0, rng:NextNumber(0, 6), 0), rng:NextNumber(8, 16), rng:NextNumber(5, 9), JADE:Lerp(JADE_DARK, 0.5), rng)
		end
	end
	task.wait()

	-- doğudaki kumsal koy: bağlama direkleri + meşaleler
	local cx, cz = J.x + J.cove[1], J.z + J.cove[2]
	local jl = math.sqrt(J.cove[1] ^ 2 + J.cove[2] ^ 2)
	local jdx, jdz = J.cove[1] / jl, J.cove[2] / jl
	for _, side in { -1, 1 } do
		local px, pz = cx + jdx * 34 - jdz * 22 * side, cz + jdz * 34 + jdx * 22 * side
		local p = gp(px, pz)
		Util.pole(f, "MooringPost", p.X, p.Z, math.min(p.Y, 0) - 2, math.max(p.Y, 0) + 4, 1.4, DARK, Enum.Material.Wood)
		torch(f, gp(cx - jdx * 8 - jdz * 15 * side, cz - jdz * 8 + jdx * 15 * side))
	end

	-- bitkiler (koy tarafı açık)
	local plants = Instance.new("Folder")
	plants.Name = "Plants"
	plants.Parent = f
	islandPlants(plants, J, rng, 0, { count = 95, bushes = 45, glow = 14 })
	fireflies(f, W(J.x, 12, J.z), Vector3.new(J.r * 1.6, 14, J.r * 1.6), 6)

	-- en soldaki küçük ada: sık çalılık + birkaç palmiye + kaya
	local L = C.LeftIslet
	local lf = Util.fresh("Model", "LeftIslet", root)
	for _ = 1, 12 do
		local a = rng:NextNumber(0, 6.28)
		local r = rng:NextNumber(0, L.r * 0.8)
		local x, z = L.x + math.cos(a) * r, L.z + math.sin(a) * r
		local gg = gy(x, z)
		if gg > -3 then
			if rng:NextNumber() < 0.4 then
				swampPalm(lf, W(x, gg, z), rng)
			elseif rng:NextNumber() < 0.5 then
				mangrove(lf, W(x, math.max(gg, -1), z), rng:NextNumber(0.8, 1.1), rng)
			else
				bush(lf, W(x, math.max(gg, 0), z), 1.3, rng)
			end
		end
	end
	for _ = 1, 10 do
		local a = rng:NextNumber(0, 6.28)
		local r = rng:NextNumber(L.r * 0.2, L.r * 0.7)
		local x, z = L.x + math.cos(a) * r, L.z + math.sin(a) * r
		local gg = gy(x, z)
		if gg > 1 then
			bush(lf, W(x, gg, z), 1.1, rng)
		end
	end
	glowPlant(lf, gp(L.x + 30, L.z - 40), rng, true)

	-- işaretler: 3 sandık + iskelet devriye noktaları + demirleme
	if markers then
		marker(markers, "ChestSpot", tp(0, 0, 3), { Island = "Jade", Index = 1, Note = "İç odada, idolün önünde" })
		marker(markers, "ChestSpot", tp(-23, 0, -3), { Island = "Jade", Index = 2, Note = "Batı kemerinin arkasında" })
		marker(markers, "ChestSpot", tp(19, 0, 20), { Island = "Jade", Index = 3, Note = "Yıkık duvarın altında (kuzeydoğu)" })
		for k, off in { { 0, -30 }, { -30, 0 }, { 0, 26 }, { 30, 0 } } do
			marker(markers, "SkeletonSpot", tp(off[1], 0, off[2]), { Island = "Jade", Index = k })
		end
		marker(markers, "AnchorSpot", W(cx + jdx * 120, 0, cz + jdz * 120), { Island = "Jade" })
	end
	return f
end

-- =====================================================================================
-- 4) KARANLIK HARABE
-- =====================================================================================
local function skullPike(parent, pos)
	local m = Instance.new("Model")
	m.Name = "SkullPike"
	Util.pole(m, "Pike", pos.X, pos.Z, pos.Y - 1, pos.Y + 7, 0.4, DARK, Enum.Material.Wood)
	local sk = Util.ball(m, "Skull", Vector3.new(2, 2.2, 2.3), CFrame.new(pos + Vector3.new(0, 8, 0)), Color3.fromRGB(226, 218, 196), Enum.Material.SmoothPlastic)
	for _, sx in { -1, 1 } do
		local e = Util.ball(m, "Eye", Vector3.new(0.5, 0.5, 0.3), sk.CFrame * CFrame.new(sx * 0.45, 0.2, -1.05), Color3.fromRGB(255, 40, 30), Enum.Material.Neon)
		e.CanCollide = false
	end
	Util.light(sk, 0.8, 8, Color3.fromRGB(255, 60, 40))
	m.Parent = parent
	return m
end

function Swamp.Ruin(root, markers)
	if markers then -- tek aşama yeniden kurulunca eski işaretler çoğalmasın
		for _, m in markers:GetChildren() do
			if m:GetAttribute("Island") == "Ruin" then
				m:Destroy()
			end
		end
	end
	local f = Util.fresh("Model", "DreadedRuin", root)
	local rng = Random.new(4004)
	local R = C.Ruin
	local tx, tz = R.x + 15, R.z - 10
	local g = gy(tx, tz)
	local base = CFrame.new(W(tx, g - 0.6, tz)) * CFrame.Angles(0, math.rad(-90), 0) -- kapı batıya (koya) bakar
	-- kale ayrı modelde kurulur, sonra adaya göre büyütülür
	local fortModel = Instance.new("Model")
	fortModel.Name = "Fortress"
	local f0 = f
	f = fortModel
	Util.part(f, "Courtyard", Vector3.new(70, 1.2, 70), base * CFrame.new(0, 0.6, 0), RUIN_DARK, Enum.Material.Slate)
	local top = base * CFrame.new(0, 1.2, 0)
	-- surlar (kırık), kapı önde (-Z)
	brokenWall(f, top * CFrame.new(0, 0, 32), 60, 20, RUIN, rng)
	brokenWall(f, top * CFrame.new(-32, 0, 0) * CFrame.Angles(0, math.pi / 2, 0), 56, 18, RUIN, rng)
	brokenWall(f, top * CFrame.new(32, 0, 4) * CFrame.Angles(0, math.pi / 2, 0), 48, 14, RUIN, rng)
	brokenWall(f, top * CFrame.new(-20, 0, -32), 20, 18, RUIN, rng)
	brokenWall(f, top * CFrame.new(20, 0, -32), 20, 12, RUIN, rng)
	archway(f, top * CFrame.new(0, 0, -32), 12, 16, RUIN_DARK, rng)
	-- köşe kuleleri (biri yıkık)
	for k, c in { { -32, 32, 30 }, { 32, 32, 12 }, { -32, -32, 24 }, { 32, -32, 9 } } do
		local p = top * CFrame.new(c[1], c[3] / 2, c[2])
		Util.cyl(f, "Tower", c[3], 13, p * CFrame.Angles(0, 0, math.pi / 2), RUIN:Lerp(RUIN_DARK, k * 0.15), Enum.Material.Cobblestone)
		if c[3] > 20 then
			for s = 1, 6 do
				local a = s / 6 * 6.28
				Util.part(f, "Merlon", Vector3.new(2.4, 3, 2.4), top * CFrame.new(c[1] + math.cos(a) * 5.6, c[3] + 1.5, c[2] + math.sin(a) * 5.6), RUIN, Enum.Material.Cobblestone)
			end
		else
			rubble(f, (top * CFrame.new(c[1] + 6, 0, c[2] - 6)).Position, RUIN_DARK, rng, 8)
		end
		local moss = Util.part(f, "Moss", Vector3.new(13.4, 0.6, 13.4), top * CFrame.new(c[1], c[3], c[2]), MOSS, Enum.Material.Grass)
		moss.CanCollide = false
	end
	-- iç kale (kırık tepeli)
	brokenWall(f, top * CFrame.new(0, 0, 16), 22, 22, RUIN_DARK, rng)
	brokenWall(f, top * CFrame.new(-11, 0, 6) * CFrame.Angles(0, math.pi / 2, 0), 20, 18, RUIN_DARK, rng)
	brokenWall(f, top * CFrame.new(11, 0, 6) * CFrame.Angles(0, math.pi / 2, 0), 20, 14, RUIN_DARK, rng)
	brokenWall(f, top * CFrame.new(-6, 0, -4), 10, 10, RUIN_DARK, rng)
	-- yırtık bayrak
	Util.pole(f, "BannerPole", (top * CFrame.new(-32, 0, 32)).Position.X, (top * CFrame.new(-32, 0, 32)).Position.Z, g + 30, g + 44, 0.5, DARK, Enum.Material.Wood)
	local flagP = (top * CFrame.new(-32, 38, 32)).Position + Vector3.new(0, g - g, 0)
	local fl = Util.part(f, "Banner", Vector3.new(0.2, 6, 9), CFrame.new(flagP + Vector3.new(0, 2.6, 4.5)), Color3.fromRGB(60, 18, 20), Enum.Material.Fabric)
	fl.CanCollide = false
	-- kapı önünde kafatası direkleri ve meşaleler
	for _, x in { -12, 12 } do
		skullPike(f, (top * CFrame.new(x, 0, -40)).Position)
		torch(f, (top * CFrame.new(x * 0.7, 0, -36)).Position)
	end
	rubble(f, (top * CFrame.new(14, 0, -18)).Position, RUIN, rng, 6)
	rubble(f, (top * CFrame.new(-18, 0, 18)).Position, RUIN, rng, 6)
	f = f0
	local TS = R.fortScale or 1.8
	fortModel.WorldPivot = base
	fortModel.Parent = f
	fortModel:ScaleTo(TS)
	local function tp(x, y, z)
		return (base * CFrame.new(x * TS, (1.2 + y) * TS, z * TS)).Position
	end
	-- kapıdan iskeleye giden kırık taş yol, yanında kafatası direkleri
	do
		local from = tp(0, 0, -46)
		local to = W(R.x + R.cove[1] * 1.15, 0, R.z + R.cove[2] * 1.15)
		local steps = math.floor((Vector3.new(to.X, 0, to.Z) - Vector3.new(from.X, 0, from.Z)).Magnitude / 9)
		for k = 0, steps do
			local q = from:Lerp(to, k / math.max(steps, 1))
			local qx, qz = q.X - O.X + rng:NextNumber(-1.5, 1.5), q.Z - O.Z + rng:NextNumber(-1.5, 1.5)
			local gg = gy(qx, qz)
			if gg > 1 and rng:NextNumber() < 0.85 then
				local st = Util.part(f, "PathStone", Vector3.new(rng:NextNumber(6, 8), 1, rng:NextNumber(5, 7)), CFrame.new(W(qx, gg + 0.1, qz)) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), RUIN_DARK:Lerp(RUIN, rng:NextNumber(0, 0.5)), Enum.Material.Slate)
				st.CanCollide = false
			end
		end
		for k = 1, 4 do
			local q = from:Lerp(to, k / 5)
			for _, side in { -1, 1 } do
				local qx, qz = q.X - O.X + side * 3, q.Z - O.Z + side * 10
				local gg = gy(qx, qz)
				if gg > 1 then
					skullPike(f, W(qx, gg, qz))
				end
			end
		end
	end
	-- adaya dağılmış yıkık duvarlar, mezar taşları ve ölü ağaçlar
	for _ = 1, 12 do
		local a = rng:NextNumber(0, 6.28)
		local r = rng:NextNumber(85, 190)
		local x, z = tx + math.cos(a) * r, tz + math.sin(a) * r
		local gg = gy(x, z)
		if gg > 3 then
			brokenWall(f, CFrame.new(W(x, gg - 0.5, z)) * CFrame.Angles(0, rng:NextNumber(0, 6), 0), rng:NextNumber(8, 18), rng:NextNumber(5, 11), RUIN:Lerp(RUIN_DARK, 0.5), rng)
		end
	end
	for _ = 1, 18 do
		local a = rng:NextNumber(0, 6.28)
		local r = rng:NextNumber(80, 140)
		local x, z = tx + math.cos(a) * r, tz + math.sin(a) * r
		local gg = gy(x, z)
		if gg > 3 then
			local gs = Util.part(f, "Gravestone", Vector3.new(3, rng:NextNumber(3.5, 5), 0.8), CFrame.new(W(x, gg + 1.6, z)) * CFrame.Angles(rng:NextNumber(-0.25, 0.25), rng:NextNumber(0, 6.28), rng:NextNumber(-0.2, 0.2)), RUIN:Lerp(RUIN_DARK, rng:NextNumber(0, 1)), Enum.Material.Slate)
			gs.CanCollide = false
		end
	end
	for _ = 1, 16 do
		local a = rng:NextNumber(0, 6.28)
		local r = rng:NextNumber(70, 200)
		local x, z = tx + math.cos(a) * r, tz + math.sin(a) * r
		local gg = gy(x, z)
		if gg > 2 then
			deadTree(f, W(x, gg, z), rng:NextNumber(1, 1.6), rng)
		end
	end
	task.wait()

	-- batıdaki kumsal + çürük iskele
	local cx, cz = R.x + R.cove[1], R.z + R.cove[2]
	local dg = 4.2
	-- iskele: kumsaldan dışarı (adanın merkezinden kumsala doğru), suya ulaşana kadar
	local ddx, ddz = R.cove[1], R.cove[2]
	local dl = math.sqrt(ddx * ddx + ddz * ddz)
	ddx, ddz = ddx / dl, ddz / dl
	local sx, sz = cx, cz
	for _ = 1, 40 do
		if gy(sx, sz) < 0.5 then
			break
		end
		sx += ddx * 5
		sz += ddz * 5
	end
	sx -= ddx * 8
	sz -= ddz * 8
	dock(f, W(sx, 0, sz), W(sx + ddx * 78, 0, sz + ddz * 78), 9, dg, true, rng)
	for _, side in { -1, 1 } do
		torch(f, gp(sx - ddx * 10 - ddz * 8 * side, sz - ddz * 10 + ddx * 8 * side))
	end

	local plants = Instance.new("Folder")
	plants.Name = "Plants"
	plants.Parent = f
	islandPlants(plants, R, rng, math.pi, { count = 85, bushes = 40, glow = 12 })
	fireflies(f, W(R.x, 12, R.z), Vector3.new(R.r * 1.6, 14, R.r * 1.6), 4)

	if markers then
		marker(markers, "ChestSpot", tp(0, 0, 8), { Island = "Ruin", Index = 1, Note = "İç kalenin içinde" })
		marker(markers, "ChestSpot", tp(24, 0, 26), { Island = "Ruin", Index = 2, Note = "Yıkık surun altında (köşe)" })
		marker(markers, "ChestSpot", tp(-26, 0, -26), { Island = "Ruin", Index = 3, Note = "Kule dibinde" })
		for k, off in { { 0, -44 }, { -40, 0 }, { 0, 40 }, { 40, 0 } } do
			marker(markers, "SkeletonSpot", tp(off[1], 0, off[2]), { Island = "Ruin", Index = k })
		end
		marker(markers, "AnchorSpot", W(sx + ddx * 110, 0, sz + ddz * 110), { Island = "Ruin" })
	end
	return f
end

-- =====================================================================================
-- 5) KENARLAR: kayalıklar, yarı batık gemiler, orman
-- =====================================================================================
function Swamp.Outer(root, markers)
	local f = Util.fresh("Model", "OuterSea", root)
	local rng = Random.new(5005)
	for i, o in C.Outcrops do
		for k = 1, math.max(2, math.floor(o[3] / 30)) do
			local a = rng:NextNumber(0, 6.28)
			local r = rng:NextNumber(0, o[3] * 0.6)
			local x, z = o[1] + math.cos(a) * r, o[2] + math.sin(a) * r
			local g = gy(x, z)
			if g > 0 then
				glowPlant(f, W(x, g, z), rng, k == 1)
			end
		end
		if i % 2 == 1 then
			local g = gy(o[1], o[2])
			if g > 4 and g < 26 then
				deadTree(f, W(o[1], g - 1, o[2]), 1.1, rng)
			end
		end
	end
	for i, w in C.Wrecks do
		local cf = CFrame.new(W(w.x, -3.5, w.z)) * CFrame.Angles(0, math.rad(w.yaw), 0)
		hull(f, cf, {
			name = "SunkenWreck", L = 48, W = 13, H = 8, mast = 28, broken = true, seed = 50 + i, sail = Color3.fromRGB(80, 80, 72),
			wood = Color3.fromRGB(70, 60, 48), trim = Color3.fromRGB(44, 38, 32), tilt = CFrame.Angles(math.rad(rng:NextNumber(-12, 12)), 0, math.rad(rng:NextNumber(18, 30) * (i % 2 == 0 and 1 or -1))),
		})
		-- altın + turkuaz pırıltı (salvage noktası)
		local glint = Util.zone(f, "SalvageGlint", Vector3.new(16, 2, 16), cf * CFrame.new(0, 2, 0))
		for _, col in { Color3.fromRGB(255, 210, 90), SPECTRAL } do
			local e = Instance.new("ParticleEmitter")
			e.Shape = Enum.ParticleEmitterShape.Box
			e.Rate = 5
			e.Lifetime = NumberRange.new(1, 2)
			e.Speed = NumberRange.new(0.5, 2)
			e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.3, 1), NumberSequenceKeypoint.new(1, 0) })
			e.Color = ColorSequence.new(col)
			e.LightEmission = 1
			e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
			e.Parent = glint
		end
		if markers then
			marker(markers, "SalvageSpot", W(w.x, 0, w.z), { Index = i })
		end
		task.wait()
	end
	return f
end

-- Kenar ormanı: kıyıda mangrovlar, içeride söğüt / ölü ağaç; liman ve koy hariç
function Swamp.Forest(root)
	local f = Util.fresh("Folder", "Forest", root)
	local rng = Random.new(6006)
	local H = C.Harbor
	local K = C.Cove
	local function skip(x, z)
		if math.abs(x - H.x) < 340 and z > H.z - 340 then
			return true
		end
		if (x - K.x) ^ 2 + (z - K.z) ^ 2 < (K.innerR * 1.3 + K.wallR + 40) ^ 2 then
			return true
		end
		return false
	end
	local n = 0
	local chunk = Instance.new("Folder")
	chunk.Name = "Chunk"
	chunk.Parent = f
	local function plantAt(x, z, kind)
		if skip(x, z) then
			return
		end
		local g = gy(x, z)
		if g < -5 then
			return
		end
		if kind == "shore" then
			if g < 2 then
				mangrove(chunk, W(x, math.max(g, -1), z), rng:NextNumber(1.1, 1.7), rng)
			elseif rng:NextNumber() < 0.75 then
				mangrove(chunk, W(x, g, z), rng:NextNumber(1.2, 1.8), rng)
			else
				willow(chunk, W(x, g, z), rng:NextNumber(1.1, 1.5), rng)
			end
		else
			local q = rng:NextNumber()
			if q < 0.45 then
				mangrove(chunk, W(x, g, z), rng:NextNumber(1.4, 2.1), rng)
			elseif q < 0.75 then
				willow(chunk, W(x, g, z), rng:NextNumber(1.3, 1.8), rng)
			else
				deadTree(chunk, W(x, g, z), rng:NextNumber(1.2, 1.7), rng)
			end
			if rng:NextNumber() < 0.12 then
				glowPlant(chunk, W(x + rng:NextNumber(-8, 8), g, z + rng:NextNumber(-8, 8)), rng, rng:NextNumber() < 0.3)
			end
		end
		n += 1
		if n % 12 == 0 then
			task.wait()
			chunk = Instance.new("Folder")
			chunk.Name = "Chunk"
			chunk.Parent = f
		end
	end
	-- kıyı çizgisini dolaş (açıya göre), kıyıdan dışarı doğru 3 sıra
	local CO = C.Coast
	for _, row in { { off = 30, step = 46, kind = "shore" }, { off = 120, step = 60, kind = "deep" }, { off = 230, step = 75, kind = "deep" } } do
		local a = rng:NextNumber(0, 0.05)
		while a < math.pi * 2 do
			local R = coastR(a)
			local dx, dz = math.cos(a), math.sin(a)
			local x, z = CO.cx + dx * (R + row.off), CO.cz + dz * (R + row.off)
			local tries = 0
			while shoreDist(x, z) < row.off * 0.5 and tries < 14 do
				x += dx * 20
				z += dz * 20
				tries += 1
			end
			while shoreDist(x, z) > row.off * 1.8 + 30 and tries < 30 do
				x -= dx * 15
				z -= dz * 15
				tries += 1
			end
			plantAt(x + rng:NextNumber(-12, 12), z + rng:NextNumber(-12, 12), row.kind)
			a += row.step / (R + row.off) * rng:NextNumber(0.8, 1.2)
		end
	end
	-- dağınık adacıklarda mangrov ve çalılar
	for _, p in isletList() do
		for _ = 1, math.floor(p.r / 12) do
			local aa = rng:NextNumber(0, 6.28)
			local d = rng:NextNumber(0, p.r * 0.9)
			plantAt(p.x + math.cos(aa) * d, p.z + math.sin(aa) * d, "shore")
		end
		local g = gy(p.x, p.z)
		if g > 0 then
			glowPlant(f, W(p.x, g, p.z), rng, true)
		end
	end
	-- kıyı boyunca ateş böcekleri
	for k = 1, 10 do
		local a = k / 10 * math.pi * 2
		local R = coastR(a) + 40
		fireflies(f, W(CO.cx + math.cos(a) * R, 10, CO.cz + math.sin(a) * R), Vector3.new(300, 16, 300), 4)
	end
	return f
end

-- =====================================================================================
-- Varış noktaları + NPC gemi rotası (2. aşama için)
-- =====================================================================================
function Swamp.Destinations()
	local folder = Workspace:FindFirstChild("SeaMapDestinations") or Instance.new("Folder")
	folder.Name = "SeaMapDestinations"
	folder.Parent = Workspace
	local H = C.Harbor
	for _, name in { "Swamp", "Swamp_Boat" } do
		local old = folder:FindFirstChild(name)
		if old then
			old:Destroy()
		end
	end
	local sp = Util.zone(folder, "Swamp", Vector3.new(6, 1, 6), CFrame.new(W(H.spawn[1], gy(H.spawn[1], H.spawn[2]) + 1, H.spawn[2])) * CFrame.Angles(0, math.pi, 0))
	local _ = sp
	Util.zone(folder, "Swamp_Boat", Vector3.new(6, 1, 6), CFrame.new(W(H.boat[1], 1, H.boat[2])) * CFrame.Angles(0, 0, 0))
end

function Swamp.Markers(markers)
	-- NPC korsan gemisi rotası: koyların ve adaların arasından dolaşan halka (2. aşamada gemiler bunu izler)
	local route = { { 0, 400 }, { -700, 450 }, { -1250, 200 }, { -1560, -330 }, { -900, -820 }, { 0, -330 }, { 800, -480 }, { 1450, -380 }, { 1450, 300 }, { 650, 480 } }
	for i, p in route do
		marker(markers, "ShipRoute", W(p[1], 0, p[2]), { Index = i })
	end
	-- güvenli bölge (liman) sınırı
	local H = C.Harbor
	local z = Util.zone(markers, "SafeZone", Vector3.new(H.r * 2 + 160, 80, H.r * 2), CFrame.new(W(H.x, 30, H.z - 20)))
	z:SetAttribute("Radius", H.r + 120)
end

-- =====================================================================================
function Swamp.Build(stage)
	C = cfg()
	O = C.Origin
	local all = stage == nil
	if all or stage == "terrain" then
		Swamp.Sea()
		Swamp.Border()
		Swamp.Land()
		Swamp.CoveTerrain()
	end
	local root = Workspace:FindFirstChild("Swamp")
	if not root then
		root = Instance.new("Model")
		root.Name = "Swamp"
		root.Parent = Workspace
	end
	local markers = root:FindFirstChild("Markers")
	if all or stage == "props" or stage == "markers" then
		if markers then
			markers:Destroy()
		end
		markers = Instance.new("Folder")
		markers.Name = "Markers"
		markers.Parent = root
	end
	if all or stage == "props" or stage == "harbor" then
		Swamp.Harbor(root)
		Swamp.Destinations()
	end
	if all or stage == "props" or stage == "cove" then
		Swamp.Cove(root)
	end
	if all or stage == "props" or stage == "jade" or stage == "markers" then
		Swamp.Jade(root, markers)
	end
	if all or stage == "props" or stage == "ruin" or stage == "markers" then
		Swamp.Ruin(root, markers)
	end
	if all or stage == "props" or stage == "outer" or stage == "markers" then
		Swamp.Outer(root, markers)
	end
	if all or stage == "props" or stage == "markers" then
		Swamp.Markers(markers)
	end
	if all or stage == "props" or stage == "forest" then
		Swamp.Forest(root)
	end
end

return Swamp
