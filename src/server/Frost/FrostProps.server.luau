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
--     SnowPine, FrostCabin, FrostLighthouse, FrostMarketStall, FrostBarrel, IceHoleRim (liman / ada)
--     FireJarStall (kavanoz tezgâhı), WhalerTent (balinacı kampı), BlueBrazier, CaveEntrance (mağara)
--
-- Bir model eksikse o süs eskisi gibi kalır. Kapatmak için modeli klasörden çıkarman yeter.
-- Ayar (kod yazmadan): FrostAssets içindeki modele Attribute ekle
--   Rotation (Vector3, derece) -> model ters/yan duruyorsa, ör. 0,180,0
--   Height   (number, stud)    -> boyunu değiştir
--   Width    (number, stud)    -> IceHoleRim, FrostMarketStall, FireJarStall genişliği (bunlar enine göre ölçeklenir)
--   Turn     (number, derece)  -> sadece FireJarStall: bütün tezgâhı (satın alma noktasıyla) çevirir, varsayılan 180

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
-- byWidth = true ise height yerine en geniş yatay ölçü kullanılır (Attribute: Width)
local function fit(template: Instance, m: Model, cf: CFrame, height: number, target: Vector3, anchor: string, byWidth: boolean?)
	if byWidth then
		height = (template:GetAttribute("Width") :: number?) or height
	else
		height = (template:GetAttribute("Height") :: number?) or height
	end
	local rot = cf.Rotation * userRot(template)
	m:PivotTo(rot)
	local lo, hi = aabb(m)
	local h = if byWidth then math.max(hi.X - lo.X, hi.Z - lo.Z) else hi.Y - lo.Y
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
-- Ortak: bir modelin (ya da parça listesinin) görünümünü gizle; keep(p) true dönenler kalır
local function hideAll(parts: { Instance }, keep: ((Instance) -> boolean)?)
	for _, d in parts do
		if d:IsA("BasePart") and not (keep and keep(d)) then
			hide(d)
		end
	end
end

-- dünya kutusunun alt orta noktası
local function bottomOf(m: Instance)
	if m:IsA("Model") then
		local lo, hi = aabb(m)
		return Vector3.new((lo.X + hi.X) / 2, lo.Y, (lo.Z + hi.Z) / 2), hi.Y - lo.Y
	end
	return nil
end

-- Çam: eski ağacın boyunda, aynı yerde
local function swapPine(old: Model, rng: Random)
	local template = asset("SnowPine")
	if not template or done(old) then
		return
	end
	local trunk = old:FindFirstChild("Trunk")
	local bottom, h = bottomOf(old)
	if not bottom then
		return
	end
	if trunk and trunk:IsA("BasePart") then
		bottom = Vector3.new(trunk.Position.X, bottom.Y + 0.8, trunk.Position.Z) -- gövdenin 1 stud'ı toprağa gömülü
	end
	hideAll(old:GetDescendants())
	local m = prep(template)
	m.Name = "PineMesh"
	fit(template, m, CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0), h * 1.05, bottom - Vector3.new(0, 0.6, 0), "bottom")
	m.Parent = old
end

-- Kulübe: yönü zeminden alınır (kapı = önü), penceredeki ışık ve baca dumanı kalır
local function swapCabin(old: Model)
	local template = asset("FrostCabin")
	local floor = old:FindFirstChild("Floor")
	if not template or not floor or not floor:IsA("BasePart") or done(old) then
		return
	end
	local bottom, h = bottomOf(old)
	if not bottom then
		return
	end
	hideAll(old:GetDescendants())
	local m = prep(template)
	m.Name = "CabinMesh"
	local base = Vector3.new(floor.Position.X, floor.Position.Y - floor.Size.Y / 2, floor.Position.Z)
	fit(template, m, floor.CFrame.Rotation, h * 0.95, base, "bottom")
	m.Parent = old
end

-- Deniz feneri: dönen ışık (Beacon) aynen kalır; yeni kule onun etrafına oturur
local function swapLighthouse(old: Model)
	local template = asset("FrostLighthouse")
	if not template or done(old) then
		return
	end
	local beacon = old:FindFirstChild("Beacon")
	local bottom, h = bottomOf(old)
	if not bottom then
		return
	end
	hideAll(old:GetDescendants(), function(p)
		return beacon ~= nil and p:IsDescendantOf(beacon)
	end)
	local m = prep(template)
	m.Name = "LighthouseMesh"
	fit(template, m, CFrame.identity, h, bottom, "bottom")
	m.Parent = old
end

-- Balık pazarı: satış tezgâhı ve plaka çalışmaya devam eder; tabela ve fenerler kalır
local MARKET_KEEP = { Sign = true, SellPad = true, SellPadRim = true }
local function swapMarket(old: Model)
	local template = asset("FrostMarketStall")
	local platform = old:FindFirstChild("Platform")
	if not template or not platform or not platform:IsA("BasePart") or done(old) then
		return
	end
	hideAll(old:GetChildren(), function(p)
		return MARKET_KEEP[p.Name] == true
	end)
	local m = prep(template)
	m.Name = "MarketMesh"
	local base = Vector3.new(platform.Position.X, platform.Position.Y - platform.Size.Y / 2, platform.Position.Z)
	fit(template, m, CFrame.identity, platform.Size.X, base, "bottom", true)
	m.Parent = old
end

-- Fıçı: her silindir parçası bir fıçı
local function swapBarrels(root: Instance)
	local template = asset("FrostBarrel")
	if not template then
		return
	end
	local rng = Random.new(3307)
	for _, b in root:GetDescendants() do
		if b:IsA("BasePart") and (b.Name == "Barrel" or b.Name == "BarrelSnow") and not b:GetAttribute("MeshSwapped") then
			b:SetAttribute("MeshSwapped", true)
			hide(b)
			if b.Name == "Barrel" then
				local len = b.Size.X -- silindir dik çevrilmiş: X = boy
				local m = prep(template)
				m.Name = "BarrelMesh"
				fit(template, m, CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0), len, b.Position - Vector3.new(0, len / 2, 0), "bottom")
				m.Parent = b.Parent
			end
		end
	end
end

-- Buz deliği kenarı: kenardaki buz parçaları gizlenir, kapak (Lid) ve eritme efekti olduğu gibi kalır.
-- Halkanın ortası deliği kapatmasın diye halka deliğin ~2.4 katı genişliğinde.
local function swapHoleRims(root: Instance)
	local template = asset("IceHoleRim")
	local holes = root:FindFirstChild("IceHoles")
	if not template or not holes then
		return
	end
	local rng = Random.new(5512)
	for _, hm in holes:GetChildren() do
		local lid = hm:FindFirstChild("Lid")
		if not lid or not lid:IsA("BasePart") or done(hm) then
			continue
		end
		for _, r in hm:GetChildren() do
			if r:IsA("BasePart") and r.Name == "Rim" then
				hide(r)
			end
		end
		local d = lid.Size.Y -- silindir: Y/Z = çap
		local m = prep(template)
		m.Name = "RimMesh"
		fit(template, m, CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0), d * 2.4, lid.Position - Vector3.new(0, 0.9, 0), "bottom", true)
		m.Parent = hm
	end
end

-- Balinacı çadırı: iki eğik bez yerine tek çadır; sırt yönü korunur
local function swapTent(camp: Instance)
	local template = asset("WhalerTent")
	if not template or done(camp) then
		return
	end
	local tents = {}
	for _, p in camp:GetChildren() do
		if p:IsA("BasePart") and (p.Name == "Tent" or p.Name == "TentSnow") then
			if p.Name == "Tent" then
				table.insert(tents, p)
			end
			hide(p)
		end
	end
	if #tents == 0 then
		return
	end
	local c = Vector3.zero
	local ground = math.huge
	for _, t in tents do
		c += t.Position
		ground = math.min(ground, t.Position.Y - 3.4)
	end
	c /= #tents
	local ridge = tents[1].CFrame.LookVector
	ridge = Vector3.new(ridge.X, 0, ridge.Z)
	if ridge.Magnitude < 0.01 then
		ridge = Vector3.new(0, 0, 1)
	end
	local base = Vector3.new(c.X, ground, c.Z)
	local m = prep(template)
	m.Name = "TentMesh"
	fit(template, m, CFrame.lookAt(base, base + ridge), 8.5, base - Vector3.new(0, 0.3, 0), "bottom")
	m.Parent = camp
end

-- Mangal: ayak ve kâse gizlenir, mavi alev (Flame) aynı yerde yanmaya devam eder
local function swapBraziers(root: Instance)
	local template = asset("BlueBrazier")
	if not template then
		return
	end
	local rng = Random.new(8120)
	for _, b in root:GetDescendants() do
		if b:IsA("Model") and b.Name == "Brazier" and not b:GetAttribute("MeshSwapped") then
			local stand = b:FindFirstChild("Stand")
			local flame = b:FindFirstChild("Flame")
			if not stand or not stand:IsA("BasePart") or not flame or not flame:IsA("BasePart") then
				continue
			end
			done(b)
			local ground = stand.Position.Y - stand.Size.X / 2
			hideAll({ stand, b:FindFirstChild("Bowl") :: any })
			local m = prep(template)
			m.Name = "BrazierMesh"
			local h = (flame.Position.Y - ground) - 0.4
			fit(template, m, CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0), h, Vector3.new(stand.Position.X, ground, stand.Position.Z), "bottom")
			m.Parent = b
		end
	end
end

-- Mağara girişi: taş kemer gizlenir; karanlık ağız, mavi ışık ve kapı (DungeonPortal) aynen kalır
local ENTRANCE_HIDE = { ArchPillar = true, ArchTop = true, ArchSnow = true, Icicle = true }
local function swapEntrance(cave: Instance)
	local template = asset("CaveEntrance")
	local ent = cave:FindFirstChild("Entrance")
	local top = ent and ent:FindFirstChild("ArchTop")
	if not template or not ent or not top or not top:IsA("BasePart") or done(ent) then
		return
	end
	local ground = math.huge
	for _, p in ent:GetChildren() do
		if p:IsA("BasePart") and p.Name == "ArchPillar" then
			ground = math.min(ground, p.Position.Y - p.Size.Y / 2 + 1)
		end
	end
	if ground == math.huge then
		return
	end
	for _, p in ent:GetChildren() do
		if p:IsA("BasePart") and ENTRANCE_HIDE[p.Name] then
			hide(p) -- çarpışma kalır: kemerin içinden geçilmez, ağızdan girilir
		end
	end
	local m = prep(template)
	m.Name = "EntranceMesh"
	local base = Vector3.new(top.Position.X, ground - 0.5, top.Position.Z)
	fit(template, m, top.CFrame.Rotation, 26, base, "bottom")
	m.Parent = ent
end

-- modelin, verilen CFrame'in yerel eksenlerindeki kapladığı alan (min, max)
local function localExtent(m: Model, cf: CFrame): (Vector3, Vector3)
	local lo = Vector3.new(math.huge, math.huge, math.huge)
	local hi = -lo
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") then
			local h = p.Size / 2
			for _, sx in { -1, 1 } do
				for _, sy in { -1, 1 } do
					for _, sz in { -1, 1 } do
						local w = p.CFrame:PointToWorldSpace(Vector3.new(h.X * sx, h.Y * sy, h.Z * sz))
						local l = cf:PointToObjectSpace(w)
						lo = lo:Min(l)
						hi = hi:Max(l)
					end
				end
			end
		end
	end
	return lo, hi
end

-- Fire in a Jar tezgâhı: tahta tezgâh, direkler ve tente gizlenir; tabela, satın alma noktası ve
-- kavanozlar kalır. Yeni tezgâhın önü eski tezgâhın önüne hizalanır, kavanozlar yeni tezgâhın üstüne oturur.
local STALL_HIDE = { Counter = true, CounterTop = true, Post = true, Awning = true, AwningSnow = true }
local function swapJarStall(stall: Model)
	local template = asset("FireJarStall")
	local counter = stall:FindFirstChild("Counter")
	if not template or not counter or not counter:IsA("BasePart") or done(stall) then
		return
	end
	-- tezgâhı (satın alma noktası, tabela ve kavanozlarla birlikte) kendi ekseninde çevir:
	-- eski tezgâh limana/spawn'a sırtını dönüyordu. Attribute "Turn" (derece) ile değiştirilebilir.
	local turn = (template:GetAttribute("Turn") :: number?) or 180
	if turn ~= 0 then
		local c = CFrame.new(counter.Position)
		stall:PivotTo(c * CFrame.Angles(0, math.rad(turn), 0) * c:Inverse() * stall:GetPivot())
	end
	local scf = counter.CFrame * CFrame.new(0, -counter.Size.Y / 2, 0) -- tezgâhın tabanı, önü = -Z
	for _, p in stall:GetChildren() do
		if p:IsA("BasePart") and STALL_HIDE[p.Name] then
			hide(p)
		end
	end
	local m = prep(template)
	m.Name = "StallMesh"
	fit(template, m, scf.Rotation, counter.Size.X + 2, scf.Position, "bottom", true)
	-- önünü eski tezgâhın önüne getir (alıcılar -Z tarafında duruyor)
	local lo = localExtent(m, scf)
	local front = -counter.Size.Z / 2 - 0.4
	m:PivotTo(m:GetPivot() + scf:VectorToWorldSpace(Vector3.new(0, 0, front - lo.Z)))
	m.Parent = stall
	-- tabela: tahtası görünmez olur, yazısı tentenin önünde, üstünde süzülür
	local sign = stall:FindFirstChild("Sign")
	if sign and sign:IsA("BasePart") then
		local slo, shi = localExtent(m, scf)
		sign.Transparency = 1
		sign.CanCollide = false
		sign.CFrame = scf * CFrame.new(0, shi.Y + sign.Size.Y / 2 + 0.6, slo.Z + 1.5)
	end
	-- kavanozları yeni tezgâhın üstüne indir/kaldır
	local parts = {}
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.CanQuery = true
			table.insert(parts, d)
		end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = parts
	local mlo, mhi = aabb(m)
	local mid = mlo.Y + (mhi.Y - mlo.Y) * 0.6 -- tentenin altından başla
	for _, jar in stall:GetChildren() do
		if jar:IsA("Model") and jar.Name == "FireJar" then
			local jp = jar:GetPivot().Position
			local hit = Workspace:Raycast(Vector3.new(jp.X, mid, jp.Z), Vector3.new(0, -(mid - mlo.Y), 0), params)
			if hit and hit.Position.Y > mlo.Y + 1 then
				local jlo = aabb(jar)
				jar:PivotTo(jar:GetPivot() + Vector3.new(0, hit.Position.Y - jlo.Y + 0.05, 0))
			end
		end
	end
	for _, d in parts do
		d.CanQuery = false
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
			swapBraziers(cave)
			swapEntrance(cave)
		end

		-- buzul adası (başka adalardaki aynı isimli modellere dokunmamak için sadece Workspace.Frost)
		local frost = Workspace:FindFirstChild("Frost")
		if frost then
			local rng = Random.new(2207)
			for _, d in frost:GetDescendants() do
				if d:IsA("Model") then
					if d.Name == "Pine" then
						swapPine(d, rng)
					elseif d.Name == "Cabin" then
						swapCabin(d)
					elseif d.Name == "Lighthouse" then
						swapLighthouse(d)
					elseif d.Name == "FrostFishMarket" then
						swapMarket(d)
					elseif d.Name == "WhalerCamp" then
						swapTent(d)
					elseif d.Name == "FireJarStall" then
						swapJarStall(d)
					end
				end
			end
			swapBarrels(frost)
			swapHoleRims(frost)
		end
	end)
	if not ok then
		warn("[FrostProps] " .. tostring(err))
	end
end

task.defer(run)
