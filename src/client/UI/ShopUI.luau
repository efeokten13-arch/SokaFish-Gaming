--!nonstrict
-- Mağaza arayüzü (olta dükkânı + tekne dükkânı), koyu okyanus / obsidyen tema: sol liste, ortada dönen 3D model,
-- sağda istatistik çubukları (şu anki eşyanla kıyas) ve büyük satın al / kuşan / yelken butonu.
-- Ölçek: her şey DESIGN boyutunda (px) çizilir, panel ekrana göre TEK UIScale ile büyür/küçülür (taşma olmaz).
-- Açılış: ProximityPrompt adı "ShopPrompt" (Attribute Kind = "Rods" | "Boats", Id = seçili eşya).
-- Alım server'da: Remotes "ShopAction". Satın alınca para sesi çalar (Config/Audio.Purchase).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local ProximityPromptService = game:GetService("ProximityPromptService")
local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = Shared:WaitForChild("Config")
local Economy = require(Config:WaitForChild("Economy"))
local Boats = require(Config:WaitForChild("Boats"))
local Shop = require(Config:WaitForChild("Shop"))
local Swamp = require(Config:WaitForChild("Swamp"))
local Audio = require(Config:WaitForChild("Audio"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local RodModelBuilder = require(Shared:WaitForChild("RodModelBuilder"))
local SoundController = require(script.Parent.Parent:WaitForChild("Effects"):WaitForChild("SoundController"))

local ShopUI = {}

local player = Players.LocalPlayer

-- renkler
local hex = Color3.fromHex
local WHITE = Color3.new(1, 1, 1)
local DIM = Color3.fromRGB(6, 12, 22)
local PANEL_TOP, PANEL_BOTTOM = hex("0B1220"), hex("121E33")
local PANEL_LINE = hex("2E4763")
local CARD = hex("131E30")
local CARD_LINE = hex("263B54")
local GLASS = hex("111C2E")
local BOX = hex("0A121F")
local ICON_BG = hex("0B1320")
local PILL = hex("162336")
local BAR_BG = hex("1E2D42")
local TEXT_SUB = hex("8EA3B8")
local TEXT_DIM = hex("94A8BE")
local GOLD = hex("F5C542")
local PEARL = hex("D7AAFF")
local MINT = hex("3CE8B5")
local CYAN = hex("34E5C5")
local GREEN = hex("3CE88E")
local BLUE = hex("5FB0FF")
local RED = hex("FF5A5F")

-- nadirlik renkleri (bu arayüz için); yoksa Economy.RarityColors
local RARITY_COLOR = { Legendary = hex("F5B942"), Mythic = hex("9B59FF") }
-- kendi rengiyle parlayan olta / gemiler
local ACCENT = { GhostFlameRod = MINT, HayaletGemi = MINT }

-- buton renkleri: { üst, alt, çerçeve }
local BTN = {
	green = { hex("34D37C"), hex("1A8B4E"), hex("6FF0A8") },
	blue = { hex("4C9BFF"), hex("2460B8"), hex("8CC0FF") },
	orange = { hex("FFB04A"), hex("C9701B"), hex("FFD28F") },
	purple = { hex("A66BFF"), hex("6433B8"), hex("CFA8FF") },
	grey = { hex("42536A"), hex("2A384B"), hex("5A6E88") },
}
local STAT_COLOR = {
	{ hex("2FA35A"), hex("5FE07A") },
	{ hex("2A93A8"), hex("3EDCD3") },
	{ hex("7048D0"), hex("B070FF") },
}
local STAT_ICON = { Luck = "🍀", Length = "📏", Rarity = "💎", Speed = "💨", Storage = "📦", Oceans = "🌊" }

local DESIGN = Vector2.new(1200, 672)

local RARITY_TIER = { Common = 1, Uncommon = 2, Rare = 3, Epic = 4, Legendary = 5, Mythic = 6 }

-- oyuncu verisi
local data = { level = 1, money = 0, pearls = 0, ownedRods = { Economy.StarterRod }, ownedBoats = {}, rod = Economy.StarterRod, boat = Boats.Starter }

-- arayüz durumu
local gui, panel, scale, backdrop, sizer, blur
local pop = Instance.new("NumberValue") -- açılış büyümesi (1 = normal)
pop.Value = 1
local listFrame, listHead, viewHead, titleLabel, subLabel, moneyLabel, bigView, bigCam, nameLabel, tagLabel, descLabel
local badgeLabel, badgeStroke, tierLabel, statsFrame, vsLabel, priceLabel, priceCoin, hintLabel
local actionBtn, actionText, actionGrad, actionStroke, actionScale
local priceRow, pearlBtn, pearlText, pearlGrad, pearlStroke, pearlPurse, pearlLabel
local boxStroke, corners, glow = nil, {}, {}
local kind = "Rods"
local selected = nil
local cards = {}
local current = nil -- büyük görünümdeki model bilgisi { model, off, dist, kind, cam }
local yaw, spin, dragging, lastX, zoom = 0, 0, false, 0, 1
local lastDrag = 0
local statsKey = nil -- istatistik satırları sadece bu değişince yeniden çizilir
local busy = false
local open = false

local ACTION_POS = UDim2.new(0.5, 0, 1, -56)

local function money(n)
	local s = tostring(math.floor(n))
	while true do
		local r, k = s:gsub("^(-?%d+)(%d%d%d)", "%1,%2")
		s = r
		if k == 0 then
			break
		end
	end
	return "$" .. s
end

local function round(obj, r)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r)
	c.Parent = obj
	return c
end

local function stroke(obj, color, thick, mode)
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thick
	s.ApplyStrokeMode = mode or Enum.ApplyStrokeMode.Border
	s.Parent = obj
	return s
end

-- UITextSizeConstraint UIScale'den etkilenmez: sınırları panel ölçeğiyle elle büyütüp küçültürüz (telefonda en az 14)
local textScale = 1
local textLimits = setmetatable({}, { __mode = "k" }) -- [constraint] = tasarım boyu
local function limitText(c, size)
	textLimits[c] = size
	c.MaxTextSize = math.max(math.floor(size * textScale + 0.5), math.min(size, 14))
end

-- yazı: kutuya sığacak kadar küçülür (TextScaled), en fazla `size` olur (UITextSizeConstraint)
local function label(parent, text, size, color, font, pos, sz, align)
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Text = text
	t.TextColor3 = color
	t.Font = font or Enum.Font.GothamBold
	t.Position = pos or UDim2.new()
	t.Size = sz or UDim2.fromScale(1, 1)
	t.TextXAlignment = align or Enum.TextXAlignment.Left
	t.TextScaled = true
	local c = Instance.new("UITextSizeConstraint")
	limitText(c, size)
	c.Parent = t
	t.Parent = parent
	return t
end

-- genişliği yazıya göre uzayan yazı (yatay listelerde)
local function autoLabel(parent, text, size, color, font, order)
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Text = text
	t.TextSize = size
	t.TextColor3 = color
	t.Font = font
	t.AutomaticSize = Enum.AutomaticSize.X
	t.Size = UDim2.fromScale(0, 1)
	t.LayoutOrder = order or 0
	t.Parent = parent
	return t
end

local function frame(parent, color, pos, sz, radius)
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	f.BackgroundColor3 = color
	f.Position = pos or UDim2.new()
	f.Size = sz or UDim2.fromScale(1, 1)
	f.Parent = parent
	if radius then
		round(f, radius)
	end
	return f
end

local function gradient(parent, a, b, rotation)
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new(a, b)
	g.Rotation = rotation or 90
	g.Parent = parent
	return g
end

-- iki ucu (ya da verilen ucu) saydamlaşan ince çizgi
local function fadeLine(parent, color, pos, sz, seq)
	local f = frame(parent, color, pos, sz)
	local g = Instance.new("UIGradient")
	g.Transparency = seq or NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(1, 1) })
	g.Parent = f
	return f
end

-- altın para ikonu
local function coinIcon(parent, px, pos)
	local c = frame(parent, WHITE, pos, UDim2.fromOffset(px, px), 99)
	gradient(c, hex("FFE08A"), hex("E5A020"))
	stroke(c, hex("B9790F"), 2)
	label(c, "$", px, hex("8F5A08"), Enum.Font.GothamBlack, UDim2.fromScale(0.15, 0.15), UDim2.fromScale(0.7, 0.7), Enum.TextXAlignment.Center)
	return c
end

-- ince çerçeveli küçük kapsül rozet
local function pill(parent, text, color, pos, sz, anchor)
	local f = frame(parent, color:Lerp(BOX, 0.78), pos, sz, 99)
	f.AnchorPoint = anchor or Vector2.zero
	local st = stroke(f, color, 1.5)
	local t = label(f, text, 13, color, Enum.Font.GothamBold, UDim2.fromScale(0.08, 0.14), UDim2.fromScale(0.84, 0.72), Enum.TextXAlignment.Center)
	return f, t, st
end

-- sütun başlığı:  ———◆ BAŞLIK ◆———
local function columnHead(parent, text, x, w)
	local f = frame(parent, WHITE, UDim2.fromOffset(x, 114), UDim2.fromOffset(w, 26))
	f.BackgroundTransparency = 1
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Horizontal
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.VerticalAlignment = Enum.VerticalAlignment.Center
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0, 9)
	list.Parent = f
	local function side(order, flip)
		local wrap = frame(f, WHITE, nil, UDim2.fromOffset(70, 10))
		wrap.BackgroundTransparency = 1
		wrap.LayoutOrder = order
		local seq = if flip then NumberSequence.new(0.2, 1) else NumberSequence.new(1, 0.2)
		fadeLine(wrap, TEXT_SUB, UDim2.fromOffset(if flip then 8 else 0, 5), UDim2.fromOffset(62, 1), seq)
		local d = frame(wrap, TEXT_SUB, UDim2.fromOffset(if flip then 4 else 66, 5), UDim2.fromOffset(6, 6))
		d.AnchorPoint = Vector2.new(0.5, 0.5)
		d.Rotation = 45
	end
	side(1, false)
	local t = autoLabel(f, text, 18, TEXT_SUB, Enum.Font.GothamMedium, 2)
	side(3, true)
	return t
end

-- fareyle üstüne gelince: %2 büyüme + hafif parlama + kısa ses
local function hoverable(btn, uiScale, shine)
	local ti = TweenInfo.new(0.12, Enum.EasingStyle.Quad)
	btn.MouseEnter:Connect(function()
		TweenService:Create(uiScale, ti, { Scale = 1.02 }):Play()
		TweenService:Create(shine, ti, { BackgroundTransparency = 0.93 }):Play()
		SoundController.Play(Audio.Click, 0.07, 1.8)
	end)
	btn.MouseLeave:Connect(function()
		TweenService:Create(uiScale, ti, { Scale = 1 }):Play()
		TweenService:Create(shine, ti, { BackgroundTransparency = 1 }):Play()
	end)
end

-- eşya bilgileri ------------------------------------------------------------------------------

local function items()
	if kind == "Rods" then
		return Economy.RodOrder
	end
	return Boats.ShopOrder
end

local function info(id)
	if kind == "Rods" then
		local d = Economy.Rods[id]
		return {
			name = d.displayName,
			price = d.price,
			level = d.level or 1,
			tier = RARITY_TIER[d.rarity] or 1,
			rarity = d.rarity,
			color = ACCENT[id] or RARITY_COLOR[d.rarity] or Economy.RarityColors[d.rarity] or WHITE,
			desc = Shop.RodDesc[id],
		}
	end
	local b = Boats[id]
	local tiers = { "Common", "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic" }
	local rar = tiers[b.order] or "Common"
	return {
		name = b.displayName,
		price = b.price,
		pearls = if b.price <= 0 then b.pearls else nil, -- sadece inci ile alınır
		altPearls = if b.price > 0 then b.pearls else nil, -- para ya da inci
		market = b.market,
		level = b.level or 1,
		tier = b.order,
		rarity = rar,
		color = ACCENT[id] or RARITY_COLOR[rar] or Economy.RarityColors[rar] or WHITE,
		desc = Shop.BoatDesc[id],
	}
end

local function affordable(inf)
	if inf.pearls then
		return data.pearls >= inf.pearls
	end
	return data.money >= inf.price
end

local function priceText(inf)
	if inf.pearls then
		return "🦪 " .. string.sub(money(inf.pearls), 2)
	end
	return if inf.price > 0 then money(inf.price) else "FREE"
end

-- "NEED ... MORE"
local function missingText(inf)
	if inf.pearls then
		return "NEED " .. string.sub(money(inf.pearls - data.pearls), 2) .. " MORE PEARLS"
	end
	return "NEED " .. money(inf.price - data.money) .. " MORE"
end

local function owned(id)
	return table.find(kind == "Rods" and data.ownedRods or data.ownedBoats, id) ~= nil
end

local function currentId()
	return if kind == "Rods" then data.rod else data.boat
end

-- istatistikler: { etiket, değer, en yüksek, format }
local function stats(id)
	if kind == "Rods" then
		local d = Economy.Rods[id]
		return {
			{ "Luck", d.luck, Shop.RodMax.luck, function(v) return string.format("x%.2f", v) end },
			{ "Length", d.length, Shop.RodMax.length, function(v) return string.format("%.1f", v) end },
			{ "Rarity", RARITY_TIER[d.rarity] or 1, 6, function(v) return tostring(v) end },
		}
	end
	local b = Boats[id]
	return {
		{ "Speed", b.speed, Shop.BoatMax.speed, function(v) return tostring(math.floor(v)) end },
		{ "Storage", b.slots, Shop.BoatMax.slots, function(v) return tostring(v) end },
		{ "Oceans", #b.oceans, Shop.BoatMax.oceans, function(v) return tostring(v) end },
	}
end

-- 3D önizleme ----------------------------------------------------------------------------------

local function makeModel(id)
	local m
	if kind == "Rods" then
		m = RodModelBuilder.Build(id)
	else
		local folder = ReplicatedStorage:FindFirstChild("BoatPreviews")
		local src = folder and folder:FindFirstChild(id)
		m = src and src:Clone()
	end
	if not m then
		return nil
	end
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
		elseif d:IsA("Beam") or d:IsA("Attachment") or d:IsA("Script") or d:IsA("Sound") or d:IsA("ProximityPrompt") then
			d:Destroy()
		end
	end
	local bbcf, size = m:GetBoundingBox()
	return { model = m, off = m:GetPivot():ToObjectSpace(bbcf), size = size, kind = kind }
end

-- Olta: ekranda hep 45 derece çapraz (ucu sağ üstte). roll = kendi ekseninde dönüş, y = sürükleyince yana dönüş.
-- Tekne: dik durur, y ekseninde döner.
local function pose(p, y, roll)
	local rot = CFrame.Angles(0, y, 0)
	if p.kind == "Rods" then
		rot = rot * CFrame.Angles(0, 0, math.rad(-45)) * CFrame.Angles(0, roll, 0) * CFrame.Angles(math.rad(90), 0, 0)
	end
	p.model:PivotTo(rot * p.off:Inverse())
end

local FOV = 38

-- Modelin boyutuna göre kamera uzaklığı: model (her dönüşte) kutuya tam sığar
local function fitDistance(p, margin)
	if p.kind == "Rods" then
		local half = p.size.Z / 2 * math.sqrt(0.5) -- 45 derece çapraz oltanın yarı yüksekliği
		return half * margin / math.tan(math.rad(FOV / 2)) + half * 0.35
	end
	return math.max(p.size.Magnitude / 2, 1) * 2.35 * margin
end

local function aim(cam, p, k)
	local d = p.dist * k
	cam.CFrame = CFrame.lookAt(Vector3.new(0, if p.kind == "Rods" then 0 else d * 0.28, d), Vector3.zero)
end

local function fillViewport(vp, id, y, margin)
	for _, c in vp:GetChildren() do
		if c:IsA("Model") or c:IsA("Camera") then
			c:Destroy()
		end
	end
	local p = makeModel(id)
	if not p then
		return nil
	end
	pose(p, y, 0.6)
	p.model.Parent = vp
	local cam = Instance.new("Camera")
	cam.FieldOfView = FOV
	cam.Parent = vp
	vp.CurrentCamera = cam
	p.dist = fitDistance(p, margin)
	p.cam = cam
	aim(cam, p, 1)
	return p
end

local function styleViewport(vp)
	vp.Ambient = Color3.fromRGB(150, 150, 160)
	vp.LightColor = Color3.fromRGB(255, 244, 224)
	vp.LightDirection = Vector3.new(-0.5, -1, -0.6)
	vp.BackgroundTransparency = 1
end

-- sağ panel ------------------------------------------------------------------------------------

local function setAction(text, style)
	actionText.Text = text
	actionGrad.Color = ColorSequence.new(style[1], style[2])
	actionStroke.Color = style[3]
end

local function refreshRight()
	local id = selected
	if not id then
		return
	end
	local inf = info(id)
	nameLabel.Text = string.upper(inf.name)
	tagLabel.Text = inf.desc and inf.desc.tag or ""
	descLabel.Text = inf.desc and inf.desc.text or ""
	tagLabel.TextColor3 = inf.color:Lerp(WHITE, 0.15)
	badgeLabel.Text = string.upper(inf.rarity)
	badgeLabel.TextColor3 = inf.color
	badgeStroke.Color = inf.color
	badgeLabel.Parent.BackgroundColor3 = inf.color:Lerp(BOX, 0.78)
	tierLabel.Text = "TIER " .. inf.tier
	boxStroke.Color = inf.color:Lerp(BOX, 0.55)
	for _, c in corners do
		c.Color = inf.color
	end
	for _, g in glow do
		g.BackgroundColor3 = inf.color
	end

	local cur = currentId()
	local isCur = cur == id
	vsLabel.Text = if isCur then "YOUR CURRENT " .. (kind == "Rods" and "ROD" or "BOAT") else "VS " .. string.upper(info(cur).name)
	local key = kind .. id .. tostring(cur)
	if key ~= statsKey then
		statsKey = key
		for _, c in statsFrame:GetChildren() do
			if c:IsA("Frame") then
				c:Destroy()
			end
		end
		local mine, base = stats(id), stats(cur)
		for i, s in mine do
			local row = frame(statsFrame, WHITE, nil, UDim2.new(1, 0, 0, 46))
			row.BackgroundTransparency = 1
			row.LayoutOrder = i
			label(row, STAT_ICON[s[1]] or "", 20, WHITE, Enum.Font.GothamBold, UDim2.fromOffset(0, 2), UDim2.fromOffset(24, 24), Enum.TextXAlignment.Center)
			label(row, s[1], 19, WHITE, Enum.Font.GothamBold, UDim2.fromOffset(32, 0), UDim2.fromOffset(110, 28))
			-- sağ: ana değer + (fark), yan yana
			local vals = frame(row, WHITE, UDim2.new(1, -150, 0, 0), UDim2.fromOffset(150, 28))
			vals.BackgroundTransparency = 1
			local vl = Instance.new("UIListLayout")
			vl.FillDirection = Enum.FillDirection.Horizontal
			vl.HorizontalAlignment = Enum.HorizontalAlignment.Right
			vl.VerticalAlignment = Enum.VerticalAlignment.Center
			vl.SortOrder = Enum.SortOrder.LayoutOrder
			vl.Padding = UDim.new(0, 6)
			vl.Parent = vals
			autoLabel(vals, s[4](s[2]), 22, WHITE, Enum.Font.GothamBold, 1)
			local delta = s[2] - base[i][2]
			local changed = not isCur and math.abs(delta) > 0.001
			if changed then
				local num = string.gsub(s[4](math.abs(delta)), "^x", "")
				autoLabel(vals, "(" .. (if delta > 0 then "+" else "-") .. num .. ")", 18, if delta > 0 then GREEN else RED, Enum.Font.GothamBold, 2)
			end
			-- çubuk
			local bar = frame(row, BAR_BG, UDim2.fromOffset(0, 34), UDim2.new(1, 0, 0, 8), 99)
			local grow = TweenInfo.new(0.35, Enum.EasingStyle.Quad)
			local ratio = math.clamp(s[2] / s[3], 0.04, 1)
			if changed and delta < 0 then -- kaybedilen kısım: dolu çubuğun sağında kırmızı
				local lost = frame(bar, RED, nil, UDim2.fromScale(0, 1), 99)
				TweenService:Create(lost, grow, { Size = UDim2.fromScale(math.clamp(base[i][2] / s[3], 0.04, 1), 1) }):Play()
			end
			local fill = frame(bar, WHITE, nil, UDim2.fromScale(0, 1), 99)
			gradient(fill, STAT_COLOR[i][1], STAT_COLOR[i][2], 0)
			TweenService:Create(fill, grow, { Size = UDim2.fromScale(ratio, 1) }):Play()
		end
	end
	if kind == "Boats" then
		hintLabel.Text = "Oceans: " .. table.concat(Boats[id].oceans, ", ")
	else
		hintLabel.Text = "Higher luck = better chance"
	end

	-- alt: fiyat + buton
	local have = owned(id)
	priceCoin.Visible = not have and inf.price > 0
	local dual = not have and inf.altPearls ~= nil and data.level >= inf.level
	pearlBtn.Visible = dual
	priceRow.Position = UDim2.fromOffset(22, if dual then 298 else 318)
	if dual then
		local enough = data.pearls >= inf.altPearls
		pearlText.Text = if enough then "BUY WITH 🦪 " .. inf.altPearls else "🦪 " .. inf.altPearls .. " (NEED " .. (inf.altPearls - data.pearls) .. " MORE)"
		local style = if enough then BTN.purple else BTN.grey
		pearlGrad.Color = ColorSequence.new(style[1], style[2])
		pearlStroke.Color = style[3]
	end
	if have then
		priceLabel.Text = if kind == "Rods" and cur == id then "EQUIPPED" else "OWNED"
		priceLabel.TextColor3 = GREEN
	else
		priceLabel.Text = priceText(inf)
		priceLabel.TextColor3 = if not affordable(inf) then RED elseif inf.pearls then PEARL else GOLD
	end
	if kind == "Rods" then
		if have and cur == id then
			setAction("EQUIPPED ✓", BTN.grey)
		elseif have then
			setAction("EQUIP", BTN.blue)
		elseif data.level < inf.level then
			setAction("REACH LEVEL " .. inf.level, BTN.grey)
		elseif affordable(inf) then
			setAction(if inf.price > 0 then "BUY ROD" else "TAKE FREE", BTN.green)
		else
			setAction(missingText(inf), BTN.grey)
		end
	else
		if have then
			setAction("SAIL", BTN.orange)
		elseif data.level < inf.level then
			setAction("REACH LEVEL " .. inf.level, BTN.grey)
		elseif affordable(inf) then
			setAction("BUY SHIP", BTN.green)
		else
			setAction(missingText(inf), BTN.grey)
		end
	end
	moneyLabel.Text = money(data.money)
	pearlPurse.Visible = kind == "Boats"
	pearlLabel.Text = string.sub(money(data.pearls), 2)
end

local function refreshCards()
	for id, c in cards do
		local inf = info(id)
		local have = owned(id)
		local sel = id == selected
		c.stroke.Color = if sel then MINT else CARD_LINE
		c.stroke.Thickness = if sel then 2 else 1
		c.tint.BackgroundTransparency = if sel then 0.9 else 1
		c.selBadge.Visible = sel
		local equipped = kind == "Rods" and data.rod == id
		c.eqBadge.Visible = equipped
		c.status.Visible = not equipped
		if have then
			c.status.Text, c.status.TextColor3 = "OWNED", BLUE
		elseif data.level < inf.level then
			c.status.Text, c.status.TextColor3 = "LEVEL " .. inf.level, TEXT_SUB
		else
			c.status.Text = priceText(inf)
			c.status.TextColor3 = if not affordable(inf) then RED elseif inf.pearls then PEARL else GOLD
		end
	end
end

local function select(id)
	selected = id
	yaw, spin, zoom = if kind == "Rods" then 0 else 0.6, 0.6, 1
	if current then
		current.model:Destroy()
	end
	current = fillViewport(bigView, id, yaw, if kind == "Rods" then 1.42 else 1.1)
	bigCam = current and current.cam
	refreshCards()
	refreshRight()
end

local CARD_H, CARD_GAP = 108, 10

local function buildList()
	for _, c in listFrame:GetChildren() do
		if c:IsA("Frame") then
			c:Destroy()
		end
	end
	cards = {}
	local list = items()
	listFrame.CanvasSize = UDim2.fromOffset(0, #list * (CARD_H + CARD_GAP) + 6)
	listFrame.CanvasPosition = Vector2.zero
	for i, id in list do
		local inf = info(id)
		-- yuva: kart üstüne gelince büyür, liste kıpırdamaz
		local slot = frame(listFrame, WHITE, nil, UDim2.new(1, -14, 0, CARD_H))
		slot.BackgroundTransparency = 1
		slot.LayoutOrder = i
		local f = frame(slot, CARD, UDim2.fromScale(0.5, 0.5), UDim2.new(1, -8, 1, -2), 10)
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		local fs = Instance.new("UIScale")
		fs.Parent = f
		local st = stroke(f, CARD_LINE, 1)
		local tint = frame(f, MINT, nil, nil, 10)
		frame(f, inf.color, UDim2.fromOffset(0, 9), UDim2.new(0, 4, 1, -18), 2)

		local iconBg = frame(f, ICON_BG, UDim2.fromOffset(14, 11), UDim2.fromOffset(84, 84), 8)
		stroke(iconBg, inf.color:Lerp(ICON_BG, 0.45), 1.5)
		local halo = frame(iconBg, inf.color, nil, nil, 8)
		halo.BackgroundTransparency = 0.88
		local vp = Instance.new("ViewportFrame")
		vp.Size = UDim2.fromScale(1, 1)
		styleViewport(vp)
		vp.Parent = iconBg
		fillViewport(vp, id, if kind == "Rods" then 0 else 0.7, if kind == "Rods" then 1.15 else 1.05)

		label(f, inf.name, 19, WHITE, Enum.Font.GothamBold, UDim2.fromOffset(110, 12), UDim2.new(1, -120, 0, 24))
		local subText = "Tier " .. inf.tier .. " • " .. inf.rarity
		if inf.altPearls then
			subText ..= " • or 🦪 " .. inf.altPearls
		elseif inf.market then
			subText ..= " • Market"
		end
		label(f, subText, 14, TEXT_DIM, Enum.Font.GothamMedium, UDim2.fromOffset(110, 39), UDim2.new(1, -120, 0, 18))
		local status = label(f, "", 19, GOLD, Enum.Font.GothamBold, UDim2.fromOffset(110, 67), UDim2.fromOffset(102, 26))
		local selBadge = pill(f, "SELECTED", MINT, UDim2.new(1, -10, 1, -12), UDim2.fromOffset(82, 22), Vector2.new(1, 1))
		local eqBadge = pill(f, "EQUIPPED", GREEN, UDim2.fromOffset(110, 72), UDim2.fromOffset(86, 22))
		local shine = frame(f, WHITE, nil, nil, 10)
		shine.BackgroundTransparency = 1

		local btn = Instance.new("TextButton")
		btn.BackgroundTransparency = 1
		btn.Text = ""
		btn.Size = UDim2.fromScale(1, 1)
		btn.ZIndex = 5
		btn.Parent = f
		hoverable(btn, fs, shine)
		btn.Activated:Connect(function()
			SoundController.Play(Audio.Click, 0.25, 1.4)
			select(id)
		end)
		cards[id] = { frame = f, stroke = st, status = status, tint = tint, selBadge = selBadge, eqBadge = eqBadge }
	end
end

-- satın alma -----------------------------------------------------------------------------------

local function shake()
	task.spawn(function()
		for _, dx in { 8, -8, 5, -5, 0 } do
			actionBtn.Position = ACTION_POS + UDim2.fromOffset(dx, 0)
			task.wait(0.03)
		end
	end)
end

local function close()
	if not open then
		return
	end
	open = false
	dragging = false
	TweenService:Create(backdrop, TweenInfo.new(0.2), { BackgroundTransparency = 1 }):Play()
	TweenService:Create(blur, TweenInfo.new(0.25), { Size = 0 }):Play()
	local t = TweenService:Create(pop, TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Value = 0.93 })
	t:Play()
	t.Completed:Once(function()
		if not open then
			gui.Enabled = false
		end
	end)
	task.delay(0.3, function()
		if not open then
			blur.Enabled = false
		end
	end)
end

-- payPearls: para yerine inci ile al (mor buton)
local function doAction(payPearls)
	if busy or not selected then
		return
	end
	local id = selected
	local inf = info(id)
	local have = owned(id)
	local action
	if kind == "Rods" then
		if have and data.rod == id then
			return
		end
		action = if have then "equip" else "buy"
	else
		action = if have then "sail" elseif payPearls or inf.pearls then "buyPearls" else "buy"
	end
	local buying = action == "buy" or action == "buyPearls"
	local canPay = if payPearls then data.pearls >= (inf.altPearls or math.huge) else affordable(inf)
	if buying and (not canPay or data.level < inf.level) then
		shake()
		return
	end
	busy = true
	local ok, msg, newMoney = pcall(function()
		return Remotes.Function("ShopAction"):InvokeServer(kind, id, action)
	end)
	-- pcall (ok, (başarılı, mesaj, bakiye)) -> açılım
	local success, message, balance
	if ok then
		success, message, balance = msg, newMoney, nil
	end
	busy = false
	if not ok then
		shake()
		return
	end
	if success then
		if buying then
			SoundController.Play(Audio.Purchase, 0.9)
			if inf.price > 0 then
				SoundController.Play(Audio.Click, 0.4, 0.8)
			end
		else
			SoundController.Play(Audio.Click, 0.5, 1.2)
		end
		local bump = TweenService:Create(actionScale, TweenInfo.new(0.08), { Scale = 1.06 })
		bump:Play()
		bump.Completed:Wait()
		TweenService:Create(actionScale, TweenInfo.new(0.12, Enum.EasingStyle.Back), { Scale = 1 }):Play()
		if action == "sail" then
			close()
		end
	else
		shake()
	end
end

-- arayüzü kur ----------------------------------------------------------------------------------

local function build()
	gui = Instance.new("ScreenGui")
	gui.Name = "ShopGui"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 30
	gui.Enabled = false
	gui.Parent = player:WaitForChild("PlayerGui")

	backdrop = Instance.new("TextButton")
	backdrop.Text = ""
	backdrop.AutoButtonColor = false
	backdrop.Size = UDim2.fromScale(1, 1)
	backdrop.BackgroundColor3 = DIM
	backdrop.BackgroundTransparency = 0.45
	backdrop.Parent = gui

	blur = Instance.new("BlurEffect")
	blur.Name = "ShopBlur"
	blur.Size = 0
	blur.Enabled = false
	blur.Parent = Lighting

	-- ekrandaki hedef boy (ekranın %78 x %80'i, oranı sabit); panel buna göre ölçeklenir
	sizer = frame(backdrop, WHITE, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.78, 0.8))
	sizer.AnchorPoint = Vector2.new(0.5, 0.5)
	sizer.BackgroundTransparency = 1
	local ar = Instance.new("UIAspectRatioConstraint")
	ar.AspectRatio = DESIGN.X / DESIGN.Y
	ar.Parent = sizer

	panel = frame(backdrop, WHITE, UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(DESIGN.X, DESIGN.Y), 16)
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	gradient(panel, PANEL_TOP, PANEL_BOTTOM)
	stroke(panel, PANEL_LINE, 1.5)
	scale = Instance.new("UIScale")
	scale.Parent = panel
	local function rescale()
		if sizer.AbsoluteSize.X > 0 then
			local fit = sizer.AbsoluteSize.X / DESIGN.X
			scale.Scale = fit * pop.Value
			if fit ~= textScale then
				textScale = fit
				for c, size in textLimits do
					limitText(c, size)
				end
			end
		end
	end
	local function fitScreen()
		local cam = Workspace.CurrentCamera
		local small = cam and cam.ViewportSize.Y < 520 -- telefon: yazılar okunsun diye panel daha büyük
		sizer.Size = if small then UDim2.fromScale(0.94, 0.94) else UDim2.fromScale(0.78, 0.8)
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitScreen)
	sizer:GetPropertyChangedSignal("AbsoluteSize"):Connect(rescale)
	pop.Changed:Connect(rescale)
	fitScreen()
	rescale()

	-- üst bar ---------------------------------------------------------------
	local purse = frame(panel, PILL, UDim2.fromOffset(24, 26), UDim2.fromOffset(212, 50), 10)
	stroke(purse, PANEL_LINE, 1.5)
	coinIcon(purse, 30, UDim2.fromOffset(13, 10))
	moneyLabel = label(purse, "$0", 25, GOLD, Enum.Font.GothamBlack, UDim2.fromOffset(54, 8), UDim2.fromOffset(148, 34))

	pearlPurse = frame(panel, PILL, UDim2.fromOffset(246, 26), UDim2.fromOffset(122, 50), 10)
	stroke(pearlPurse, PANEL_LINE, 1.5)
	label(pearlPurse, "🦪", 24, WHITE, Enum.Font.GothamBold, UDim2.fromOffset(10, 10), UDim2.fromOffset(30, 30), Enum.TextXAlignment.Center)
	pearlLabel = label(pearlPurse, "0", 22, PEARL, Enum.Font.GothamBlack, UDim2.fromOffset(46, 9), UDim2.fromOffset(68, 32))

	titleLabel = label(panel, "ROD SHOP", 42, WHITE, Enum.Font.GothamBlack, UDim2.fromOffset(300, 18), UDim2.fromOffset(600, 46), Enum.TextXAlignment.Center)
	gradient(titleLabel, hex("FFFDF2"), hex("F5C542"))
	subLabel = label(panel, "", 17, TEXT_SUB, Enum.Font.GothamMedium, UDim2.fromOffset(300, 66), UDim2.fromOffset(600, 20), Enum.TextXAlignment.Center)

	local closeBtn = Instance.new("TextButton")
	closeBtn.Text = "X"
	closeBtn.Font = Enum.Font.GothamBold
	closeBtn.TextSize = 25
	closeBtn.TextColor3 = hex("FFD5DA")
	closeBtn.BackgroundColor3 = hex("5E2028")
	closeBtn.AnchorPoint = Vector2.new(0.5, 0.5)
	closeBtn.Position = UDim2.fromOffset(DESIGN.X - 49, 51)
	closeBtn.Size = UDim2.fromOffset(50, 50)
	closeBtn.Parent = panel
	round(closeBtn, 10)
	stroke(closeBtn, hex("E55365"), 2)
	local closeScale = Instance.new("UIScale")
	closeScale.Parent = closeBtn
	local closeShine = frame(closeBtn, WHITE, nil, nil, 10)
	closeShine.BackgroundTransparency = 1
	hoverable(closeBtn, closeScale, closeShine)
	closeBtn.Activated:Connect(close)

	fadeLine(panel, CYAN, UDim2.fromOffset(0, 100), UDim2.new(1, 0, 0, 2))

	-- sol: liste ------------------------------------------------------------
	listHead = columnHead(panel, "AVAILABLE RODS", 24, 340)
	listFrame = Instance.new("ScrollingFrame")
	listFrame.BackgroundTransparency = 1
	listFrame.BorderSizePixel = 0
	listFrame.Position = UDim2.fromOffset(20, 152)
	listFrame.Size = UDim2.fromOffset(346, 496)
	listFrame.ScrollBarThickness = 5
	listFrame.ScrollBarImageColor3 = hex("4A617D")
	listFrame.ScrollingDirection = Enum.ScrollingDirection.Y
	listFrame.Parent = panel
	local ll = Instance.new("UIListLayout")
	ll.Padding = UDim.new(0, CARD_GAP)
	ll.SortOrder = Enum.SortOrder.LayoutOrder
	ll.Parent = listFrame
	local lp = Instance.new("UIPadding") -- kart çerçevesi üstten kesilmesin
	lp.PaddingTop = UDim.new(0, 3)
	lp.Parent = listFrame

	-- orta: 3D görünüm + yazılar ---------------------------------------------
	viewHead = columnHead(panel, "ROD PREVIEW", 384, 436)
	local centerBox = frame(panel, BOX, UDim2.fromOffset(384, 152), UDim2.fromOffset(436, 340), 14)
	centerBox.Active = true
	boxStroke = stroke(centerBox, PANEL_LINE, 1.5)
	-- yumuşak radyal parlama: iç içe, çok saydam daireler
	for i = 1, 16 do
		local d = i * 20
		local g = frame(centerBox, MINT, UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(d, d), 999)
		g.AnchorPoint = Vector2.new(0.5, 0.5)
		g.BackgroundTransparency = 0.977
		table.insert(glow, g)
	end
	for _, d in { 190, 290 } do -- pusula halkaları
		local ring = frame(centerBox, WHITE, UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(d, d), 999)
		ring.AnchorPoint = Vector2.new(0.5, 0.5)
		ring.BackgroundTransparency = 1
		stroke(ring, TEXT_SUB, 1.5).Transparency = 0.82
	end
	bigView = Instance.new("ViewportFrame")
	bigView.Size = UDim2.fromScale(1, 1)
	styleViewport(bigView)
	bigView.Parent = centerBox
	-- köşe vurguları: her köşede, yuvarlak çerçevenin sadece köşesini gösteren kırpma kutusu
	for _, k in { Vector2.new(0, 0), Vector2.new(1, 0), Vector2.new(0, 1), Vector2.new(1, 1) } do
		local clip = frame(centerBox, WHITE, UDim2.new(k.X, (k.X * 2 - 1) * 3, k.Y, (k.Y * 2 - 1) * 3), UDim2.fromOffset(40, 40))
		clip.AnchorPoint = k
		clip.BackgroundTransparency = 1
		clip.ClipsDescendants = true
		local arc = frame(clip, WHITE, UDim2.new(k.X, (1 - k.X * 2) * 3, k.Y, (1 - k.Y * 2) * 3), UDim2.fromOffset(90, 90), 14)
		arc.AnchorPoint = k
		arc.BackgroundTransparency = 1
		table.insert(corners, stroke(arc, MINT, 2.5))
	end
	local _, bl, bs = pill(centerBox, "COMMON", MINT, UDim2.fromOffset(16, 16), UDim2.fromOffset(112, 30))
	badgeLabel, badgeStroke = bl, bs
	limitText(badgeLabel:FindFirstChildOfClass("UITextSizeConstraint"), 16)
	local _, tl = pill(centerBox, "TIER 1", CYAN, UDim2.new(1, -16, 0, 16), UDim2.fromOffset(84, 30), Vector2.new(1, 0))
	tierLabel = tl
	limitText(tierLabel:FindFirstChildOfClass("UITextSizeConstraint"), 16)
	label(centerBox, "Drag to rotate • Scroll to zoom", 15, TEXT_SUB, Enum.Font.GothamMedium, UDim2.new(0, 0, 1, -32), UDim2.new(1, 0, 0, 20), Enum.TextXAlignment.Center)

	centerBox.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			lastX = input.Position.X
		end
	end)
	centerBox.InputChanged:Connect(function(input)
		if open and input.UserInputType == Enum.UserInputType.MouseWheel then
			zoom = math.clamp(zoom - input.Position.Z * 0.1, 0.55, 1.6)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = false
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if open and dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			yaw += (input.Position.X - lastX) * 0.012
			lastX = input.Position.X
			lastDrag = os.clock()
		end
	end)

	nameLabel = label(panel, "", 36, WHITE, Enum.Font.GothamBlack, UDim2.fromOffset(384, 502), UDim2.fromOffset(436, 42), Enum.TextXAlignment.Center)
	tagLabel = label(panel, "", 21, MINT, Enum.Font.GothamBold, UDim2.fromOffset(384, 548), UDim2.fromOffset(436, 25), Enum.TextXAlignment.Center)
	descLabel = label(panel, "", 18, hex("B4C1D0"), Enum.Font.GothamMedium, UDim2.fromOffset(414, 580), UDim2.fromOffset(376, 60), Enum.TextXAlignment.Center)
	descLabel.TextWrapped = true
	descLabel.TextYAlignment = Enum.TextYAlignment.Top

	-- sağ: istatistikler + satın al --------------------------------------------
	columnHead(panel, "STATS & COMPARE", 844, 332)
	local side = frame(panel, GLASS, UDim2.fromOffset(844, 152), UDim2.fromOffset(332, 496), 14)
	stroke(side, CARD_LINE, 1.5)
	local vs = frame(side, PILL, UDim2.fromOffset(22, 18), UDim2.fromOffset(288, 30), 8)
	stroke(vs, PANEL_LINE, 1.5)
	vsLabel = label(vs, "", 15, hex("B4C1D0"), Enum.Font.GothamMedium, UDim2.fromScale(0.04, 0.15), UDim2.fromScale(0.92, 0.7), Enum.TextXAlignment.Center)
	statsFrame = frame(side, WHITE, UDim2.fromOffset(22, 66), UDim2.fromOffset(288, 180))
	statsFrame.BackgroundTransparency = 1
	local sl = Instance.new("UIListLayout")
	sl.Padding = UDim.new(0, 18)
	sl.SortOrder = Enum.SortOrder.LayoutOrder
	sl.Parent = statsFrame
	hintLabel = label(side, "", 15, TEXT_SUB, Enum.Font.GothamMedium, UDim2.fromOffset(22, 258), UDim2.fromOffset(288, 22), Enum.TextXAlignment.Center)
	frame(side, CARD_LINE, UDim2.fromOffset(22, 296), UDim2.fromOffset(288, 1))

	priceRow = frame(side, WHITE, UDim2.fromOffset(22, 318), UDim2.fromOffset(288, 56))
	priceRow.BackgroundTransparency = 1
	local pl = Instance.new("UIListLayout")
	pl.FillDirection = Enum.FillDirection.Horizontal
	pl.HorizontalAlignment = Enum.HorizontalAlignment.Center
	pl.VerticalAlignment = Enum.VerticalAlignment.Center
	pl.SortOrder = Enum.SortOrder.LayoutOrder
	pl.Padding = UDim.new(0, 12)
	pl.Parent = priceRow
	priceCoin = coinIcon(priceRow, 40)
	priceLabel = autoLabel(priceRow, "$0", 38, GOLD, Enum.Font.GothamBlack, 1)

	actionBtn = Instance.new("TextButton")
	actionBtn.Text = ""
	actionBtn.AutoButtonColor = false
	actionBtn.BackgroundColor3 = WHITE
	actionBtn.AnchorPoint = Vector2.new(0.5, 0.5)
	actionBtn.Position = ACTION_POS
	actionBtn.Size = UDim2.fromOffset(288, 68)
	actionBtn.Parent = side
	round(actionBtn, 10)
	actionGrad = gradient(actionBtn, BTN.green[1], BTN.green[2])
	actionStroke = stroke(actionBtn, BTN.green[3], 1.5)
	actionScale = Instance.new("UIScale")
	actionScale.Parent = actionBtn
	actionText = label(actionBtn, "BUY", 27, WHITE, Enum.Font.GothamBlack, UDim2.fromScale(0.06, 0.2), UDim2.fromScale(0.88, 0.6), Enum.TextXAlignment.Center)
	local shine = frame(actionBtn, WHITE, nil, nil, 10)
	shine.BackgroundTransparency = 1
	hoverable(actionBtn, actionScale, shine)
	actionBtn.Activated:Connect(function()
		doAction(false)
	end)

	-- inci ile al (sadece hem para hem inciyle satılan gemilerde görünür)
	pearlBtn = Instance.new("TextButton")
	pearlBtn.Text = ""
	pearlBtn.AutoButtonColor = false
	pearlBtn.BackgroundColor3 = WHITE
	pearlBtn.AnchorPoint = Vector2.new(0.5, 0.5)
	pearlBtn.Position = UDim2.new(0.5, 0, 1, -122)
	pearlBtn.Size = UDim2.fromOffset(288, 40)
	pearlBtn.Visible = false
	pearlBtn.Parent = side
	round(pearlBtn, 10)
	pearlGrad = gradient(pearlBtn, BTN.purple[1], BTN.purple[2])
	pearlStroke = stroke(pearlBtn, BTN.purple[3], 1.5)
	local pearlScale = Instance.new("UIScale")
	pearlScale.Parent = pearlBtn
	pearlText = label(pearlBtn, "", 18, WHITE, Enum.Font.GothamBold, UDim2.fromScale(0.04, 0.18), UDim2.fromScale(0.92, 0.64), Enum.TextXAlignment.Center)
	local pearlShine = frame(pearlBtn, WHITE, nil, nil, 10)
	pearlShine.BackgroundTransparency = 1
	hoverable(pearlBtn, pearlScale, pearlShine)
	pearlBtn.Activated:Connect(function()
		doAction(true)
	end)
end

-- aç / kapat -----------------------------------------------------------------------------------

function ShopUI.Open(shopKind, selectId)
	if not gui then
		return
	end
	kind = shopKind
	local m = Shop.Merchants[kind]
	local word = if kind == "Rods" then "ROD" else "BOAT"
	titleLabel.Text = word .. " SHOP"
	-- "Rod Shop · Main Island" -> sadece yer adı
	local place = string.match(m.subtitle, "·%s*(.+)$") or m.subtitle
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if root and Swamp.Contains(root.Position) then
		place = "Shrouded Swamp"
	end
	subLabel.Text = string.upper(m.name .. " • " .. place)
	listHead.Text = "AVAILABLE " .. word .. "S"
	viewHead.Text = word .. " PREVIEW"
	statsKey = nil
	vsLabel.Text = ""
	buildList()
	gui.Enabled = true
	open = true
	pop.Value = 0.93
	backdrop.BackgroundTransparency = 1
	blur.Enabled = true
	TweenService:Create(blur, TweenInfo.new(0.25), { Size = 14 }):Play()
	TweenService:Create(backdrop, TweenInfo.new(0.25), { BackgroundTransparency = 0.45 }):Play()
	TweenService:Create(pop, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Value = 1 }):Play()
	local start = selectId
	if not start or not (kind == "Rods" and Economy.Rods[start] or kind == "Boats" and Boats[start]) then
		start = currentId()
	end
	select(start)
	-- seçili kart listede görünsün (bir üstteki kart da görünecek şekilde)
	local index = table.find(items(), start) or 1
	local function reveal()
		listFrame.CanvasPosition = Vector2.new(0, math.max(index - 2, 0) * (CARD_H + CARD_GAP) * textScale)
	end
	reveal()
	task.delay(0.3, function() -- açılış büyümesi bitince (liste o an tam boyda)
		if open and selected == start then
			reveal()
		end
	end)
end

function ShopUI.Init()
	build()
	local function apply(d)
		if type(d) ~= "table" then
			return
		end
		data.money = d.money or data.money
		data.pearls = d.pearls or data.pearls
		data.level = d.level or data.level
		data.ownedRods = d.ownedRods or data.ownedRods
		data.ownedBoats = d.ownedBoats or data.ownedBoats
		data.rod = d.rod or data.rod
		data.boat = d.boat or data.boat
		if open then
			refreshCards()
			refreshRight()
		end
	end
	Remotes.Event("DataUpdated").OnClientEvent:Connect(apply)
	task.spawn(function()
		local ok, d = pcall(function()
			return Remotes.Function("GetPlayerData"):InvokeServer()
		end)
		if ok then
			apply(d)
		end
	end)
	RunService.RenderStepped:Connect(function(dt)
		if not open or not current then
			return
		end
		if current.kind == "Rods" then
			spin += dt * 0.7
			if not dragging and os.clock() - lastDrag > 1.2 then
				-- sürükleme bitince 45 derece çapraz duruşa yumuşakça dön
				local rest = math.round(yaw / (2 * math.pi)) * 2 * math.pi
				yaw += (rest - yaw) * math.min(dt * 4, 1)
			end
		elseif not dragging then
			yaw += dt * 0.7
		end
		pose(current, yaw, spin)
		if bigCam then
			aim(bigCam, current, zoom)
		end
	end)
	UserInputService.InputBegan:Connect(function(input, processed)
		if open and (input.KeyCode == Enum.KeyCode.Escape or input.KeyCode == Enum.KeyCode.ButtonB) then
			close()
		end
	end)
	ProximityPromptService.PromptTriggered:Connect(function(prompt, who)
		if who ~= player or prompt.Name ~= "ShopPrompt" then
			return
		end
		ShopUI.Open(prompt:GetAttribute("Kind") or "Rods", prompt:GetAttribute("Id"))
	end)
end

return ShopUI
