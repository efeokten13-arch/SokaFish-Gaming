--!nonstrict
-- Enchant arayüzü (Ada 3, örsün yanında E). Koddan kurulur.
--   Sol: Kılıç / Olta sekmesi, eşya seçimi (önizleme + mevcut enchant)
--   Sağ: 3 masa kademesi (inci fiyatı, şans) + seçili kademenin "1 in X" olasılıkları
--   Enchant -> server (EnchantService) -> örs sahnesi (Effects/EnchantScene): 3 vuruş, sonuç.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = Shared:WaitForChild("Config")
local Remotes = require(Shared:WaitForChild("Remotes"))
local Enchants = require(Config:WaitForChild("Enchants"))
local Swords = require(Config:WaitForChild("Swords"))
local Economy = require(Config:WaitForChild("Economy"))
local SwordModelBuilder = require(Shared:WaitForChild("SwordModelBuilder"))
local RodModelBuilder = require(Shared:WaitForChild("RodModelBuilder"))
local EnchantScene = require(script.Parent.Parent.Effects.EnchantScene)
local SoundController = require(script.Parent.Parent.Effects.SoundController)
local Audio = require(Config:WaitForChild("Audio"))
local EnchantVisual = require(script.Parent:WaitForChild("EnchantVisual"))

local player = Players.LocalPlayer

local EnchantUI = {}

-- renkler
local BG = Color3.fromRGB(30, 38, 48)
local CARD = Color3.fromRGB(40, 50, 62)
local WOOD = Color3.fromRGB(128, 88, 52)
local GOLD = Color3.fromRGB(240, 200, 120)
local PURPLE = Color3.fromRGB(122, 64, 190)
local PURPLE_HI = Color3.fromRGB(170, 100, 255)
local TEXT = Color3.fromRGB(235, 232, 225)
local MUTED = Color3.fromRGB(160, 165, 175)
local PEARL = Color3.fromRGB(215, 200, 255)

local REVEAL_SOUND = "rbxassetid://9125602386"

local data = nil
local gui, main, confirmFrame
local state = { kind = "Sword", index = 1, tier = 1 }
local refs = {}
local busy = false

-- ---------- yardımcılar ----------
local function new(class, props, parent)
	local o = Instance.new(class)
	for k, v in props do
		o[k] = v
	end
	o.Parent = parent
	return o
end

local function corner(p, r)
	new("UICorner", { CornerRadius = UDim.new(0, r or 10) }, p)
end

local function stroke(p, color, th, tr)
	return new("UIStroke", { Color = color, Thickness = th or 2, Transparency = tr or 0, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, p)
end

local function label(parent, text, size, color, font, props)
	local l = new("TextLabel", {
		BackgroundTransparency = 1,
		Text = text,
		TextSize = size,
		TextColor3 = color or TEXT,
		Font = font or Enum.Font.GothamBold,
		TextWrapped = true,
	}, parent)
	if props then
		for k, v in props do
			l[k] = v
		end
	end
	return l
end

local function fmt(n: number): string
	n = math.floor(n + 0.5)
	local s = tostring(n)
	while true do
		local k
		s, k = s:gsub("^(-?%d+)(%d%d%d)", "%1,%2")
		if k == 0 then
			break
		end
	end
	return s
end

local function oneIn(p: number): string
	if p <= 0 then
		return "-"
	end
	return "1 in " .. fmt(math.max(1, 1 / p))
end

-- 0.0016 -> "0.16%", 0.78 -> "78%": küçük olasılıklarda daha çok basamak
local function pct(p: number): string
	if p <= 0 then
		return "0%"
	end
	local v = p * 100
	if v >= 10 then
		return string.format("%.0f%%", v)
	elseif v >= 1 then
		return string.format("%.1f%%", v)
	elseif v >= 0.01 then
		return string.format("%.2f%%", v)
	end
	return string.format("%.4f%%", v)
end

-- ---------- eşya listesi ----------
local function items(kind: string): { string }
	local list = {}
	if kind == "Sword" then
		if Swords.GiveAllForTesting then
			for _, id in Swords.Order do
				table.insert(list, id)
			end
		end
	else
		local owned = data and data.ownedRods or {}
		for _, id in owned do
			table.insert(list, id)
		end
		if data and data.rod and not table.find(list, data.rod) then
			table.insert(list, 1, data.rod)
		end
		table.sort(list, function(a, b)
			local da, db = (Economy.Rods :: any)[a], (Economy.Rods :: any)[b]
			return (da and da.order or 0) < (db and db.order or 0)
		end)
	end
	return list
end

local function itemName(kind: string, id: string): string
	if kind == "Sword" then
		local d = Swords.Defs[id]
		return d and d.displayName or id
	end
	local d = (Economy.Rods :: any)[id]
	return d and d.displayName or id
end

local function currentItem(): string?
	local list = items(state.kind)
	if #list == 0 then
		return nil
	end
	state.index = math.clamp(state.index, 1, #list)
	return list[state.index]
end

local function enchantOf(kind: string, id: string)
	return data and data.enchants and data.enchants[kind .. ":" .. id]
end

local function enchantName(kind: string, id: string, e): string
	local pool = Enchants.PoolForItem(kind, id, Swords)
	local def = pool and pool[e.level]
	return def and def.displayName or e.id
end

-- ---------- önizleme ----------
local previewModel = nil
local function setPreview(kind: string, id: string?)
	local vp = refs.viewport
	if previewModel then
		previewModel:Destroy()
		previewModel = nil
	end
	if not id then
		return
	end
	local ok, m = pcall(function()
		return if kind == "Sword" then SwordModelBuilder.Build(id) else RodModelBuilder.Build(id)
	end)
	if not ok or not m then
		return
	end
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
		end
	end
	local base = if kind == "Sword" then CFrame.Angles(0, 0, math.rad(-45)) else CFrame.Angles(0, math.rad(90), 0) * CFrame.Angles(0, 0, math.rad(35))
	m:PivotTo(base)
	local cf, size = m:GetBoundingBox()
	m:PivotTo(m:GetPivot() - cf.Position)
	m.Parent = vp
	previewModel = m
	local dist = size.Magnitude * 0.95
	refs.vpCam.CFrame = CFrame.lookAt(Vector3.new(0, 0, dist), Vector3.zero)
	local e = enchantOf(kind, id)
	local tier = e and Enchants.Tiers[e.level]
	refs.itemGlow.ImageColor3 = tier and tier.color or Color3.fromRGB(120, 140, 170)
	refs.itemGlow.ImageTransparency = tier and 0.6 or 0.8
	-- enchant'lı eşyanın arkasında nadirlik renginde parıltı + köşede enchant ikonu
	if refs.emblem then
		refs.emblem:Destroy()
		refs.emblem = nil
	end
	if refs.badge then
		refs.badge:Destroy()
		refs.badge = nil
	end
	vp.ZIndex = 2
	if e then
		refs.emblem = EnchantVisual.Emblem(vp.Parent, "Steel", tier.color, e.level, 1)
		refs.badge = EnchantVisual.Badge(vp.Parent, e.id, tier.color, 46, 3)
	end
end

-- ---------- yenile ----------
local function refresh()
	if not main then
		return
	end
	local kind = state.kind
	refs.tabSword.BackgroundColor3 = if kind == "Sword" then WOOD else CARD
	refs.tabRod.BackgroundColor3 = if kind == "Rod" then WOOD else CARD
	refs.tabSword.TextColor3 = if kind == "Sword" then GOLD else MUTED
	refs.tabRod.TextColor3 = if kind == "Rod" then GOLD else MUTED

	local id = currentItem()
	refs.itemName.Text = id and itemName(kind, id) or (if kind == "Sword" then "No swords" else "No rods")
	local e = id and enchantOf(kind, id)
	if e then
		local t = Enchants.Tiers[e.level]
		refs.current.Text = enchantName(kind, id, e) .. "  ·  " .. t.name
		refs.current.TextColor3 = t.color
	else
		refs.current.Text = "No enchant yet"
		refs.current.TextColor3 = MUTED
	end
	setPreview(kind, id)

	local pearls = data and data.pearls or 0
	refs.pearls.Text = "Pearls: " .. fmt(pearls)

	for i, card in refs.cards do
		local st = Enchants.Stations[i]
		local sel = i == state.tier
		card.frame.BackgroundColor3 = if sel then PURPLE else CARD
		card.stroke.Color = if sel then PURPLE_HI else WOOD
		card.stroke.Thickness = if sel then 3 else 2
		card.cost.TextColor3 = if pearls >= st.cost then PEARL else Color3.fromRGB(255, 120, 120)
	end

	-- seçili kademenin GERÇEK olasılıkları (çekiç bonusu dahil, server'ın çekilişiyle aynı hesap)
	local st = Enchants.Stations[state.tier]
	local odds = Enchants.EffectiveOdds(st.luck)
	local pool = id and Enchants.PoolForItem(kind, id, Swords)
	for i, row in refs.odds do
		local t = Enchants.Tiers[i]
		local def = pool and pool[i]
		row.name.Text = def and def.displayName or t.name
		row.name.TextColor3 = t.color
		row.chance.Text = pct(odds[i])
		row.chance.TextColor3 = t.color
		row.oneIn.Text = oneIn(odds[i])
	end
	local can = id ~= nil and pearls >= st.cost and not busy
	refs.enchant.AutoButtonColor = can
	refs.enchant.BackgroundColor3 = if can then PURPLE else Color3.fromRGB(70, 66, 80)
	refs.enchantText.TextColor3 = if can then GOLD else MUTED
end

-- ---------- sahne ----------
local function popText(text: string, color: Color3, big: boolean)
	local l = label(gui, text, big and 64 or 44, color, Enum.Font.FredokaOne, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.26),
		Size = UDim2.fromOffset(900, 90),
		TextStrokeTransparency = 0.2,
		TextStrokeColor3 = Color3.fromRGB(20, 10, 30),
		TextScaled = false,
		ZIndex = 50,
	})
	local sc = new("UIScale", { Scale = 0.3 }, l)
	TweenService:Create(sc, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	task.delay(1.0, function()
		TweenService:Create(l, TweenInfo.new(0.35), { TextTransparency = 1, TextStrokeTransparency = 1, Position = UDim2.fromScale(0.5, 0.2) }):Play()
		task.delay(0.4, function()
			l:Destroy()
		end)
	end)
end

local function shakeCamera(cam: Camera, base: CFrame, strength: number)
	task.spawn(function()
		for i = 1, 8 do
			local s = strength * (1 - i / 8)
			cam.CFrame = base * CFrame.new(math.random(-10, 10) / 10 * s, math.random(-10, 10) / 10 * s, 0)
			task.wait(0.03)
		end
		cam.CFrame = base
	end)
end

-- ---------- sinematik: şeritler, çekiç göstergesi, makara, parlama ----------
local cine = nil -- aktif sahnenin arayüz parçaları
local seqCam, seqCF = nil, nil

local function sfx(id: string?, volume: number, pitch: number)
	if id then
		pcall(SoundController.Play, id, volume, pitch)
	end
end

-- Tüm ekranı kısa süre renkle parlat
local function screenFlash(color: Color3, alpha: number, time: number)
	local f = new("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = color,
		BackgroundTransparency = 1 - alpha,
		BorderSizePixel = 0,
		ZIndex = 40,
	}, gui)
	TweenService:Create(f, TweenInfo.new(time), { BackgroundTransparency = 1 }):Play()
	task.delay(time + 0.05, function()
		f:Destroy()
	end)
end

-- Sinema şeritleri + altta 3 çekiç göstergesi ve anlık şans
local function cineStart(stationLuck: number)
	local bars = {}
	for _, bottom in { false, true } do
		local b = new("Frame", {
			BackgroundColor3 = Color3.new(0, 0, 0),
			BorderSizePixel = 0,
			AnchorPoint = Vector2.new(0, if bottom then 1 else 0),
			Position = UDim2.fromScale(0, if bottom then 1 else 0),
			Size = UDim2.new(1, 0, 0, 0),
			ZIndex = 30,
		}, gui)
		TweenService:Create(b, TweenInfo.new(0.5, Enum.EasingStyle.Quad), { Size = UDim2.new(1, 0, 0.09, 0) }):Play()
		table.insert(bars, b)
	end
	local hud = new("Frame", {
		-- alttaki dümen çubuğunun (Hotbar) üstünde kalsın
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 0.79, 0),
		Size = UDim2.fromOffset(330, 104),
		BackgroundTransparency = 1,
		ZIndex = 31,
	}, gui)
	local slots = {}
	for i = 1, #Enchants.Hammer.chances do
		local s = new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, (i - 2) * 96, 0, 0),
			Size = UDim2.fromOffset(78, 62),
			BackgroundColor3 = CARD,
			BackgroundTransparency = 0.15,
			ZIndex = 31,
		}, hud)
		corner(s, 12)
		local st = stroke(s, WOOD, 2)
		local t = label(s, "🔨", 28, TEXT, Enum.Font.FredokaOne, { Size = UDim2.fromScale(1, 1), ZIndex = 32 })
		slots[i] = { frame = s, stroke = st, text = t }
	end
	local luck = label(hud, "Luck x" .. fmt(stationLuck), 20, GOLD, Enum.Font.FredokaOne, {
		Size = UDim2.new(1, 0, 0, 30),
		Position = UDim2.fromOffset(0, 70),
		ZIndex = 31,
		TextStrokeTransparency = 0.4,
	})
	cine = { bars = bars, hud = hud, slots = slots, luck = luck, stationLuck = stationLuck }
	sfx(Audio.Whoosh, 0.5, 1)
end

-- Bir çekiç vuruşu: şanslıysa kutu pembe "x5 / x10 / x50", ıskaysa gri ✖ (kalan kutular söner)
local function cineHit(i: number, lucky: boolean)
	local s = cine and cine.slots[i]
	if not s then
		return
	end
	local sc = new("UIScale", { Scale = 1.5 }, s.frame)
	TweenService:Create(sc, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	if lucky then
		local m = Enchants.Hammer.mult[i] -- zincir ilk ıskada bittiği için i. şanslı vuruş = i şanslı vuruş
		s.frame.BackgroundColor3 = Color3.fromRGB(200, 70, 170)
		s.stroke.Color = Color3.fromRGB(255, 170, 230)
		s.stroke.Thickness = 3
		s.text.Text = "x" .. m
		s.text.TextColor3 = Color3.new(1, 1, 1)
		cine.luck.Text = "Luck x" .. fmt(cine.stationLuck * m)
	else
		s.frame.BackgroundColor3 = Color3.fromRGB(60, 60, 66)
		s.text.Text = "✖"
		s.text.TextColor3 = MUTED
		for j = i + 1, #cine.slots do
			local o = cine.slots[j]
			o.frame.BackgroundTransparency = 0.65
			o.text.TextTransparency = 0.65
		end
	end
end

local function cineEnd()
	local c = cine
	cine = nil
	if not c then
		return
	end
	for _, b in c.bars do
		TweenService:Create(b, TweenInfo.new(0.4), { Size = UDim2.new(1, 0, 0, 0) }):Play()
	end
	c.hud:Destroy()
	task.delay(0.45, function()
		for _, b in c.bars do
			b:Destroy()
		end
	end)
end

-- Nadirlik makarası: her kutuda eşyanın 3D resmi + enchant ikonu (rozet) + adı + nadirliği.
-- ViewportFrame ilk çizimde gecikiyor; bu yüzden 32 kutu kaydırmak yerine ekrana sığan ~8 kutu döndürülür:
-- kutu soldan çıkınca sağa geçer, sadece yazısı / rengi / ikonu değişir. Eşya resmi hep aynı, bir kez çizilir.
-- Hızlı başlar, yavaşlar, sonuçta durur; hep bir üst seviyenin hemen önünde ("az kalsın").
local TILE_W, TILE_H = 128, 156
local BOX_W, BOX_H = 700, 176
local function roller(result, odds: { number }, done: () -> ())
	local level = result.level
	local rng = Random.new()
	local pool = Enchants.PoolForItem(result.kind, result.itemId, Swords) or {}
	local box = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.42),
		Size = UDim2.fromOffset(BOX_W, BOX_H),
		BackgroundColor3 = Color3.fromRGB(16, 20, 28),
		BackgroundTransparency = 0.05,
		ClipsDescendants = true,
		ZIndex = 35,
	}, gui)
	corner(box, 16)
	local boxStroke = stroke(box, GOLD, 3)

	-- görsel çeşitlilik: olasılıklar karekökle yumuşatılır (nadirler makarada biraz daha sık görünür)
	local w, sum = {}, 0
	for i, p in odds do
		w[i] = math.sqrt(p)
		sum += w[i]
	end
	local function randomTier(): number
		local r = rng:NextNumber() * sum
		for i, v in w do
			r -= v
			if r <= 0 then
				return i
			end
		end
		return 1
	end
	local N = 28 -- sonuç kutusu
	local seq = {}
	for k = 1, N + 8 do
		seq[k] = if k == N then level elseif k == N + 1 and level < #Enchants.Tiers then level + 1 else randomTier()
	end

	-- fiziksel kutular (ekrana sığan kadar + 2 yedek)
	local template = EnchantVisual.BuildItem(result.kind, result.itemId)
	local slots = {}
	for i = 1, math.ceil(BOX_W / TILE_W) + 2 do
		local tile = new("Frame", { Size = UDim2.fromOffset(TILE_W - 10, TILE_H), BackgroundColor3 = CARD, ZIndex = 36 }, box)
		corner(tile, 12)
		local st = stroke(tile, GOLD, 2)
		local grad = new("UIGradient", { Rotation = 90 }, tile)
		local stage = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(4, 4), Size = UDim2.new(1, -8, 0, 100), ZIndex = 37 }, tile)
		EnchantVisual.ItemViewport(stage, template and template:Clone(), 38)
		local badge, badgeText = EnchantVisual.Badge(stage, nil, GOLD, 34, 39)
		local name = label(tile, "", 15, TEXT, Enum.Font.FredokaOne, {
			Size = UDim2.new(1, -8, 0, 22),
			Position = UDim2.fromOffset(4, 106),
			ZIndex = 39,
			TextScaled = true,
			TextStrokeTransparency = 0.5,
		})
		local tierLabel = label(tile, "", 12, MUTED, Enum.Font.GothamBold, { Size = UDim2.new(1, 0, 0, 18), Position = UDim2.fromOffset(0, 130), ZIndex = 39 })
		slots[i] = { tile = tile, stroke = st, grad = grad, stage = stage, badge = badge, badgeText = badgeText, name = name, tier = tierLabel, k = nil, halo = nil }
	end
	if template then
		template:Destroy()
	end

	-- kutuya k. sanal kutunun içeriğini yaz (sadece değişince)
	local function fill(slot, k: number)
		if slot.k == k then
			return
		end
		slot.k = k
		local lv = seq[k] or 1
		local t = Enchants.Tiers[lv]
		local def = pool[lv]
		slot.stroke.Color = t.color
		slot.stroke.Thickness = if lv >= 3 then 3 else 2
		slot.grad.Color = ColorSequence.new(t.color:Lerp(CARD, 0.55), CARD)
		slot.name.Text = def and def.displayName or t.name
		slot.tier.Text = t.name
		slot.tier.TextColor3 = t.color
		slot.badgeText.Text = EnchantVisual.Icon(def and def.id)
		slot.badge.BackgroundColor3 = t.color:Lerp(Color3.new(0, 0, 0), 0.45)
		;(slot.badge:FindFirstChild("Ring") :: UIStroke).Color = t.color
		-- eşyanın arkasında nadirlik renginde parıltı
		if slot.halo then
			slot.halo:Destroy()
		end
		slot.halo = EnchantVisual.Emblem(slot.stage, "Steel", t.color, lv, 37)
	end
	-- x = sanal şeridin kayması; k. kutu ekranda x + (k - 1) * TILE_W'de
	local function layout(x: number)
		local first = math.floor(-x / TILE_W) + 1
		for i, slot in slots do
			local k = first + i - 1
			fill(slot, k)
			slot.tile.Position = UDim2.fromOffset(x + (k - 1) * TILE_W, 10)
		end
	end

	-- ortadaki işaret: ince çizgi + üst ve alt ok
	new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0),
		Size = UDim2.new(0, 3, 1, 0),
		BackgroundColor3 = GOLD,
		BackgroundTransparency = 0.2,
		BorderSizePixel = 0,
		ZIndex = 40,
	}, box)
	for _, bottom in { false, true } do
		label(box, if bottom then "▲" else "▼", 22, GOLD, Enum.Font.GothamBold, {
			AnchorPoint = Vector2.new(0.5, if bottom then 1 else 0),
			Position = UDim2.fromScale(0.5, if bottom then 1 else 0),
			Size = UDim2.fromOffset(30, 22),
			ZIndex = 41,
		})
	end

	-- k. kutunun ortası makaranın ortasına gelsin
	local function xFor(k: number): number
		return BOX_W / 2 - ((k - 1) * TILE_W + (TILE_W - 10) / 2)
	end
	local startX = xFor(3)
	local endX = xFor(N) + rng:NextNumber(-30, 30)
	local dur = Enchants.RollerTime(level)
	layout(startX)
	local t0 = os.clock()
	local lastTile = 0
	local conn
	conn = RunService.RenderStepped:Connect(function()
		local a = math.clamp((os.clock() - t0) / dur, 0, 1)
		local x = startX + (endX - startX) * (1 - (1 - a) ^ 4) -- hızlı başla, yavaşça dur
		layout(x)
		local center = math.floor((BOX_W / 2 - x) / TILE_W) + 1
		if center ~= lastTile then
			lastTile = center
			sfx(Audio.UIClick, 0.25, 0.9 + 0.4 * a)
		end
		if a >= 1 then
			conn:Disconnect()
			local t = Enchants.Tiers[level]
			sfx(Audio.RewardPop, 0.7, 1)
			boxStroke.Color = t.color
			for _, slot in slots do
				if slot.k == N then
					local sc = new("UIScale", { Scale = 1 }, slot.tile)
					TweenService:Create(sc, TweenInfo.new(0.3, Enum.EasingStyle.Back), { Scale = 1.1 }):Play()
				end
			end
			screenFlash(t.color, 0.12 + 0.25 * (level / #Enchants.Tiers), 0.5)
			task.delay(Enchants.Timing.landPause, function()
				box:Destroy()
				done()
			end)
		end
	end)
end

-- Sonuç gösterisi, üç kademe (süreler Config/Enchants.Timing.reveal):
--   Common / Uncommon : kısa kart
--   Rare / Epic       : renkli patlama, dünyada ışık sütunu, eşya kartta döner
--   Legendary +       : ekran kararır, dönen ışık hüzmeleri, kart küçükten patlayarak büyür, kamera sarsılır
local function reveal(result, done)
	local level = result.level
	local tier = Enchants.Tiers[level]
	local strength = level / #Enchants.Tiers
	local grade = if level <= 2 then 1 elseif level <= 4 then 2 else 3
	local dur = Enchants.RevealTime(level)
	local top = EnchantScene.AnvilTop()
	local trash = {}

	screenFlash(tier.color, ({ 0.15, 0.35, 0.7 })[grade], ({ 0.4, 0.6, 1.0 })[grade])
	if grade == 3 and seqCam and seqCF then
		shakeCamera(seqCam, seqCF, 0.4 + 0.4 * strength)
	end

	-- dünyada: ışık sütunu + parıltı patlaması (Rare ve üstü)
	local beam
	if grade >= 2 then
		local h = 14 + 20 * strength
		beam = new("Part", {
			Name = "EnchantColumn",
			Anchored = true,
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
			Material = Enum.Material.Neon,
			Color = tier.color,
			Transparency = 0.35,
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(h, 0.2, 0.2),
			CFrame = CFrame.new(top + Vector3.new(0, h / 2, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		}, Workspace)
		TweenService:Create(beam, TweenInfo.new(0.5, Enum.EasingStyle.Quad), { Size = Vector3.new(h, 1.6 + 2.5 * strength, 1.6 + 2.5 * strength) }):Play()
		new("PointLight", { Color = tier.color, Range = 20 + 20 * strength, Brightness = 4 + 4 * strength }, beam)
		local att = new("Attachment", { WorldPosition = top + Vector3.new(0, 1.2, 0) }, Workspace.Terrain)
		local burst = new("ParticleEmitter", {
			Texture = "rbxasset://textures/particles/sparkles_main.dds",
			Color = ColorSequence.new(tier.color, Color3.new(1, 1, 1)),
			LightEmission = 1,
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 0) }),
			Lifetime = NumberRange.new(0.8, 1.6),
			Speed = NumberRange.new(8, 18 + 10 * strength),
			SpreadAngle = Vector2.new(180, 180),
			Drag = 2,
			Rate = 0,
		}, att)
		burst:Emit(math.floor(60 + 200 * strength))
		table.insert(trash, att)
	end

	-- Legendary +: ekran kararır, arkada dönen ışık hüzmeleri
	local dark, rays
	if grade == 3 then
		dark = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 41 }, gui)
		TweenService:Create(dark, TweenInfo.new(0.3), { BackgroundTransparency = 0.35 }):Play()
		rays = new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.45),
			Size = UDim2.fromOffset(1000, 1000),
			BackgroundTransparency = 1,
			ZIndex = 42,
		}, gui)
		for i = 1, 12 do
			local r = new("Frame", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.new(0, 30, 1, 0),
				Rotation = i * 15,
				BackgroundColor3 = tier.color,
				BackgroundTransparency = 0.45,
				BorderSizePixel = 0,
				ZIndex = 42,
			}, rays)
			new("UIGradient", {
				Rotation = 90,
				Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 1),
					NumberSequenceKeypoint.new(0.5, 0.1),
					NumberSequenceKeypoint.new(1, 1),
				}),
			}, r)
		end
		table.insert(trash, dark)
		table.insert(trash, rays)
	end

	-- kart: amblem + dönen 3D eşya + isim
	local W = ({ 300, 360, 420 })[grade]
	local card = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.47),
		Size = UDim2.fromOffset(W, W + 70),
		BackgroundColor3 = BG,
		BackgroundTransparency = 0.08,
		ZIndex = 43,
	}, gui)
	corner(card, 18)
	stroke(card, tier.color, if grade == 3 then 5 else 3)
	new("UIGradient", { Color = ColorSequence.new(tier.color:Lerp(BG, 0.55), BG), Rotation = 90 }, card)
	table.insert(trash, card)
	local stage = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(10, 10), Size = UDim2.new(1, -20, 0, W - 40), ZIndex = 44 }, card)
	-- arkada nadirlik renginde parıltı, ortada dönen 3D eşya, köşede büyük enchant ikonu
	EnchantVisual.Emblem(stage, "Steel", tier.color, level, 44)
	local model = EnchantVisual.BuildItem(result.kind, result.itemId)
	EnchantVisual.ItemViewport(stage, model, 45)
	local badge = EnchantVisual.Badge(stage, result.enchantId, tier.color, if grade == 3 then 84 else 66, 46)
	local bsc = new("UIScale", { Scale = 0 }, badge)
	TweenService:Create(bsc, TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	label(card, string.upper(tier.name), 22, tier.color, Enum.Font.FredokaOne, { Size = UDim2.new(1, 0, 0, 26), Position = UDim2.new(0, 0, 1, -100), ZIndex = 46, TextStrokeTransparency = 0.5 })
	label(card, result.displayName, 32, TEXT, Enum.Font.FredokaOne, {
		Size = UDim2.new(1, -24, 0, 36),
		Position = UDim2.new(0, 12, 1, -74),
		ZIndex = 46,
		TextScaled = true,
		TextStrokeTransparency = 0.4,
	})
	local sub = "1 in " .. fmt(tier.oneIn) .. "  ·  " .. itemName(result.kind, result.itemId)
	if (result.mult or 1) > 1 then
		sub ..= "  ·  Hammer x" .. result.mult
	end
	label(card, sub, 14, GOLD, Enum.Font.GothamBold, { Size = UDim2.new(1, 0, 0, 20), Position = UDim2.new(0, 0, 1, -32), ZIndex = 46 })

	local sc = new("UIScale", { Scale = if grade == 3 then 0.15 else 0.5 }, card)
	TweenService:Create(sc, TweenInfo.new(if grade == 3 then 0.6 else 0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	sfx(REVEAL_SOUND, 0.3 + 0.2 * grade, 1)

	-- eşya döner (Legendary + daha hızlı), hüzmeler döner
	local conn = RunService.RenderStepped:Connect(function(dt)
		if model and model.Parent then
			model:PivotTo(CFrame.Angles(0, dt * (if grade == 3 then 2.2 else 1.2), 0) * model:GetPivot())
		end
		if rays then
			rays.Rotation += dt * 20
		end
	end)

	task.delay(dur, function()
		conn:Disconnect()
		local fade = Enchants.Timing.fadeOut
		TweenService:Create(sc, TweenInfo.new(fade), { Scale = 0 }):Play()
		if dark then
			TweenService:Create(dark, TweenInfo.new(fade), { BackgroundTransparency = 1 }):Play()
		end
		if beam then
			TweenService:Create(beam, TweenInfo.new(fade), { Transparency = 1 }):Play()
			table.insert(trash, beam)
		end
		task.delay(fade, function()
			for _, x in trash do
				x:Destroy()
			end
			done()
		end)
	end)
end

local function playSequence(result)
	busy = true
	if main then
		main.Visible = false
	end
	local cam = Workspace.CurrentCamera
	local top = EnchantScene.AnvilTop()
	local f, r = EnchantScene.SmithForward()
	-- kamera: demircinin karşısından, hafif yandan örse bakar
	local camPos = top + f * 9 + r * 4 + Vector3.new(0, 4.5, 0)
	local camCF = CFrame.lookAt(camPos, top + Vector3.new(0, 1.2, 0))
	local oldType = cam.CameraType
	cam.CameraType = Enum.CameraType.Scriptable
	TweenService:Create(cam, TweenInfo.new(0.8, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), { CFrame = camCF }):Play()

	seqCam, seqCF = cam, camCF
	-- masanın şansı (çekiç bonusu olmadan): server luck = masa şansı × çekiç çarpanı gönderir
	local stationLuck = (result.luck or 1) / math.max(result.mult or 1, 1)
	cineStart(stationLuck)
	EnchantScene.PlaySequence(result, function(i, lucky)
		cineHit(i, lucky)
		if lucky then
			local all = #Enchants.Hammer.chances
			popText(if i == all then "TRIPLE LUCKY!" else "LUCKY HIT!", Color3.fromRGB(255, 120, 210), i == all)
			shakeCamera(cam, camCF, 0.15 + 0.1 * i)
			screenFlash(Color3.fromRGB(255, 140, 220), 0.1 + 0.08 * i, 0.4)
		else
			popText("Missed...", Color3.fromRGB(190, 190, 190), false)
			shakeCamera(cam, camCF, 0.08)
		end
	end, function()
		task.wait(Enchants.Timing.pause)
		roller(result, Enchants.EffectiveOdds(stationLuck), function()
			reveal(result, function()
				cineEnd()
				EnchantScene.EndSequence()
				cam.CameraType = oldType == Enum.CameraType.Scriptable and Enum.CameraType.Custom or oldType
				busy = false
				if main then
					main.Visible = true
					refresh()
				end
			end)
		end)
	end)
end

-- ---------- onay penceresi ----------
local function askConfirm(text: string, onYes)
	if confirmFrame then
		confirmFrame:Destroy()
	end
	confirmFrame = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(420, 170),
		BackgroundColor3 = BG,
		ZIndex = 20,
	}, gui)
	corner(confirmFrame, 12)
	stroke(confirmFrame, GOLD, 2)
	label(confirmFrame, text, 20, TEXT, Enum.Font.GothamBold, { Size = UDim2.new(1, -30, 0, 80), Position = UDim2.fromOffset(15, 12), ZIndex = 21 })
	local function btn(txt, x, color, cb)
		local b = new("TextButton", {
			Text = txt,
			Font = Enum.Font.FredokaOne,
			TextSize = 22,
			TextColor3 = TEXT,
			BackgroundColor3 = color,
			Size = UDim2.fromOffset(150, 44),
			Position = UDim2.new(0.5, x, 1, -60),
			ZIndex = 21,
		}, confirmFrame)
		corner(b, 10)
		b.MouseButton1Click:Connect(function()
			confirmFrame:Destroy()
			confirmFrame = nil
			cb()
		end)
	end
	btn("Replace", -160, PURPLE, onYes)
	btn("Cancel", 10, CARD, function() end)
end

local function doEnchant(confirm: boolean?)
	if busy then
		return
	end
	local id = currentItem()
	if not id then
		return
	end
	local ok, msg = Remotes.Function("EnchantRequest"):InvokeServer(state.kind, id, state.tier, confirm == true)
	if ok then
		return -- sahne EnchantSequence ile gelir
	end
	if msg == "confirm" then
		local e = enchantOf(state.kind, id)
		local t = e and Enchants.Tiers[e.level]
		askConfirm(("Replace %s (%s)?\nThe new enchant can be worse."):format(e and enchantName(state.kind, id, e) or "enchant", t and t.name or ""), function()
			doEnchant(true)
		end)
	else
		popText(msg or "Can't enchant", Color3.fromRGB(255, 130, 130), false)
	end
end

-- ---------- kurulum ----------
local function build()
	gui = new("ScreenGui", { Name = "EnchantUI", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 20 }, player:WaitForChild("PlayerGui"))
	main = new("Frame", {
		Name = "Main",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.52),
		Size = UDim2.fromOffset(820, 470),
		BackgroundColor3 = BG,
		Visible = false,
	}, gui)
	corner(main, 16)
	stroke(main, WOOD, 5)
	new("UISizeConstraint", { MaxSize = Vector2.new(820, 470) }, main)
	new("UIAspectRatioConstraint", { AspectRatio = 820 / 470 }, main)
	local scale = new("UIScale", {}, main)
	local function fit()
		local vp = Workspace.CurrentCamera.ViewportSize
		scale.Scale = math.min(1, (vp.X - 40) / 820, (vp.Y - 60) / 500)
	end
	fit()
	Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)

	-- başlık
	local banner = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0),
		Size = UDim2.fromOffset(380, 58),
		BackgroundColor3 = Color3.fromRGB(70, 40, 110),
	}, main)
	corner(banner, 12)
	stroke(banner, GOLD, 3)
	label(banner, "ENCHANTING TABLE", 30, GOLD, Enum.Font.FredokaOne, { Size = UDim2.fromScale(1, 1), TextStrokeTransparency = 0.5 })

	local close = new("TextButton", {
		Text = "X",
		Font = Enum.Font.FredokaOne,
		TextSize = 24,
		TextColor3 = TEXT,
		BackgroundColor3 = Color3.fromRGB(150, 60, 60),
		Size = UDim2.fromOffset(40, 40),
		Position = UDim2.new(1, -52, 0, 12),
	}, main)
	corner(close, 10)
	close.MouseButton1Click:Connect(function()
		main.Visible = false
	end)

	-- SOL: sekmeler + eşya
	local left = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(24, 50), Size = UDim2.fromOffset(300, 330) }, main)
	local function tab(text, x, kind)
		local b = new("TextButton", {
			Text = text,
			Font = Enum.Font.FredokaOne,
			TextSize = 20,
			Size = UDim2.fromOffset(146, 40),
			Position = UDim2.fromOffset(x, 0),
			BackgroundColor3 = CARD,
			AutoButtonColor = true,
		}, left)
		corner(b, 8)
		stroke(b, WOOD, 2)
		b.MouseButton1Click:Connect(function()
			state.kind = kind
			state.index = 1
			refresh()
		end)
		return b
	end
	refs.tabSword = tab("SWORD", 0, "Sword")
	refs.tabRod = tab("FISHING ROD", 154, "Rod")

	local function arrow(text, x, dir)
		local b = new("TextButton", {
			Text = text,
			Font = Enum.Font.FredokaOne,
			TextSize = 26,
			TextColor3 = GOLD,
			BackgroundColor3 = WOOD,
			Size = UDim2.fromOffset(40, 40),
			Position = UDim2.fromOffset(x, 54),
		}, left)
		corner(b, 8)
		b.MouseButton1Click:Connect(function()
			local n = #items(state.kind)
			if n > 0 then
				state.index = (state.index - 1 + dir) % n + 1
				refresh()
			end
		end)
	end
	arrow("<", 0, -1)
	arrow(">", 260, 1)
	refs.itemName = label(left, "", 20, GOLD, Enum.Font.FredokaOne, { Size = UDim2.fromOffset(210, 40), Position = UDim2.fromOffset(45, 54), TextScaled = true })

	local slot = new("Frame", { BackgroundColor3 = Color3.fromRGB(22, 28, 36), Size = UDim2.fromOffset(200, 180), Position = UDim2.fromOffset(50, 104) }, left)
	corner(slot, 12)
	stroke(slot, WOOD, 4)
	refs.itemGlow = new("ImageLabel", {
		BackgroundTransparency = 1,
		Image = "rbxasset://textures/particles/sparkles_main.dds",
		Size = UDim2.fromScale(1, 1),
		ImageTransparency = 0.8,
	}, slot)
	local vp = new("ViewportFrame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Ambient = Color3.fromRGB(200, 200, 210), LightColor = Color3.new(1, 1, 1) }, slot)
	local vpCam = new("Camera", { FieldOfView = 40 }, vp)
	vp.CurrentCamera = vpCam
	refs.viewport, refs.vpCam = vp, vpCam
	refs.current = label(left, "", 17, MUTED, Enum.Font.GothamBold, { Size = UDim2.fromOffset(300, 40), Position = UDim2.fromOffset(0, 290) })

	-- SAĞ: kademe kartları
	local right = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(350, 50), Size = UDim2.fromOffset(446, 330) }, main)
	refs.cards = {}
	for i, st in Enchants.Stations do
		local b = new("TextButton", {
			Text = "",
			AutoButtonColor = true,
			BackgroundColor3 = CARD,
			Size = UDim2.fromOffset(446, 58),
			Position = UDim2.fromOffset(0, (i - 1) * 66),
		}, right)
		corner(b, 10)
		local s = stroke(b, WOOD, 2)
		label(b, string.upper(st.name), 20, GOLD, Enum.Font.FredokaOne, { TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.fromOffset(280, 30), Position = UDim2.fromOffset(14, 4) })
		label(b, "Luck x" .. st.luck, 15, TEXT, Enum.Font.GothamBold, { TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.fromOffset(200, 20), Position = UDim2.fromOffset(14, 32) })
		local cost = label(b, st.cost .. (st.cost == 1 and " Pearl" or " Pearls"), 18, PEARL, Enum.Font.FredokaOne, {
			TextXAlignment = Enum.TextXAlignment.Right,
			Size = UDim2.fromOffset(140, 58),
			Position = UDim2.new(1, -154, 0, 0),
		})
		b.MouseButton1Click:Connect(function()
			state.tier = i
			refresh()
		end)
		refs.cards[i] = { frame = b, stroke = s, cost = cost }
	end

	-- olasılık listesi
	local oddsBox = new("Frame", { BackgroundColor3 = Color3.fromRGB(24, 30, 40), Size = UDim2.fromOffset(446, 124), Position = UDim2.fromOffset(0, 202) }, right)
	corner(oddsBox, 10)
	label(oddsBox, "YOUR CHANCES  (hammer luck included)", 13, MUTED, Enum.Font.GothamBold, { Size = UDim2.new(1, 0, 0, 20), Position = UDim2.fromOffset(0, 4) })
	refs.odds = {}
	for i = 1, #Enchants.Tiers do
		local col = (i - 1) % 2
		local row = math.floor((i - 1) / 2)
		local x = 12 + col * 218
		local y = 26 + row * 24
		-- isim | yüzde (renkli) | 1 in X (küçük, gri)
		local name = label(oddsBox, "", 14, TEXT, Enum.Font.GothamBold, { TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.fromOffset(98, 22), Position = UDim2.fromOffset(x, y), TextTruncate = Enum.TextTruncate.AtEnd })
		local chance = label(oddsBox, "", 15, TEXT, Enum.Font.FredokaOne, { TextXAlignment = Enum.TextXAlignment.Right, Size = UDim2.fromOffset(58, 22), Position = UDim2.fromOffset(x + 98, y) })
		local one = label(oddsBox, "", 12, MUTED, Enum.Font.GothamMedium, { TextXAlignment = Enum.TextXAlignment.Right, TextWrapped = false, TextScaled = true, Size = UDim2.fromOffset(56, 18), Position = UDim2.fromOffset(x + 154, y + 2) })
		new("UITextSizeConstraint", { MaxTextSize = 12 }, one)
		refs.odds[i] = { name = name, chance = chance, oneIn = one }
	end

	-- ALT: inci + ipucu + Enchant
	local pill = new("Frame", { BackgroundColor3 = Color3.fromRGB(24, 30, 40), Size = UDim2.fromOffset(300, 64), Position = UDim2.fromOffset(24, 392) }, main)
	corner(pill, 10)
	stroke(pill, WOOD, 2)
	refs.pearls = label(pill, "", 20, PEARL, Enum.Font.FredokaOne, { Size = UDim2.new(1, 0, 0, 30), Position = UDim2.fromOffset(0, 4) })
	label(pill, "3 lucky hammer hits = 50x luck!", 14, Color3.fromRGB(255, 150, 215), Enum.Font.GothamBold, { Size = UDim2.new(1, 0, 0, 24), Position = UDim2.fromOffset(0, 34) })

	local en = new("TextButton", {
		Text = "",
		BackgroundColor3 = PURPLE,
		Size = UDim2.fromOffset(300, 64),
		Position = UDim2.fromOffset(423, 392),
	}, main)
	corner(en, 14)
	stroke(en, GOLD, 3)
	refs.enchant = en
	refs.enchantText = label(en, "ENCHANT", 32, GOLD, Enum.Font.FredokaOne, { Size = UDim2.fromScale(1, 1), TextStrokeTransparency = 0.5 })
	en.MouseButton1Click:Connect(function()
		doEnchant(false)
	end)
end

function EnchantUI.Open()
	if busy then
		return
	end
	if not main then
		build()
	end
	main.Visible = true
	refresh()
end

function EnchantUI.Init()
	Remotes.Event("DataUpdated").OnClientEvent:Connect(function(payload)
		data = payload
		if main and main.Visible then
			refresh()
		end
	end)
	task.spawn(function()
		local ok, payload = pcall(function()
			return Remotes.Function("GetPlayerData"):InvokeServer()
		end)
		if ok and payload then
			data = payload
		end
	end)
	Remotes.Event("OpenEnchant").OnClientEvent:Connect(EnchantUI.Open)
	Remotes.Event("EnchantSequence").OnClientEvent:Connect(function(result)
		if not gui then
			build()
		end
		playSequence(result)
	end)
	-- uzaklaşınca kapan
	RunService.Heartbeat:Connect(function()
		if main and main.Visible and not busy then
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			if root and (root.Position - EnchantScene.AnvilTop()).Magnitude > 25 then
				main.Visible = false
			end
		end
	end)
	-- önizlemedeki eşya yavaşça dönsün
	RunService.RenderStepped:Connect(function(dt)
		if previewModel and main and main.Visible then
			previewModel:PivotTo(CFrame.Angles(0, dt * 0.8, 0) * previewModel:GetPivot())
		end
	end)
end

return EnchantUI
