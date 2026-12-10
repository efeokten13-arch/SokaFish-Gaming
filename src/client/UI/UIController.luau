-- HUD: en üst ortada ahşap tabelada altın ve inci (2. para birimi). Balık sayısı dümen çarkındaki 🎒 rozetinde (UI/Hotbar), altında kısa bildirimler.
-- UI tamamen koddan kurulur. Envanter (ayrı script) aynı DataUpdated verisini kullanır.
--
-- Başka client scriptleri bildirim göstermek için:
--   local UIController = require(script.Parent.UI.UIController)   -- yolu kendi yerinize göre
--   UIController.Notify("Mesaj", Color3.fromRGB(255, 200, 60))
-- Server'dan: DataService.Notify(player, "Mesaj", renk)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))

local UIController = {}

local COLOR_PANEL = Color3.fromRGB(20, 30, 45)
local COLOR_GOLD = Color3.fromRGB(255, 200, 60)
local COLOR_OK = Color3.fromRGB(110, 210, 120)
local COLOR_FULL = Color3.fromRGB(235, 85, 70)
local COLOR_PEARL = Color3.fromRGB(215, 170, 255)

local gui, moneyLabel, toastHolder, pearlLabel, pearlPill
local lastPearls: number? = nil
local pearlValue = Instance.new("NumberValue")
local shownMoney = 0
local lastMoney: number? = nil
local lastFull = false
local moneyValue = Instance.new("NumberValue")

-- 1250 -> "1,250"
local function formatNumber(n: number): string
	local s = tostring(math.floor(n + 0.5))
	local formatted = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	if formatted:sub(1, 1) == "," then
		formatted = formatted:sub(2)
	end
	return formatted
end

local function corner(parent: Instance, radius: UDim)
	local c = Instance.new("UICorner")
	c.CornerRadius = radius
	c.Parent = parent
end

local function stroke(parent: Instance, color: Color3, thickness: number)
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
end

-- Ahşap tabela stili (Ege'nin referansı, Aralık 2026): koyu ahşap çerçeve, ince altın çizgi, içinde gömme bölmeler
local WOOD_DARK = Color3.fromRGB(52, 30, 14)
local WOOD_A = Color3.fromRGB(150, 98, 52)
local WOOD_B = Color3.fromRGB(96, 60, 30)
local GOLD_LINE = Color3.fromRGB(214, 164, 78)

local function gradient(parent: Instance, a: Color3, b: Color3, rot: number)
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new(a, b)
	g.Rotation = rot
	g.Parent = parent
	return g
end

local function textStroke(lbl: TextLabel, color: Color3, t: number)
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = t
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	s.Parent = lbl
end

-- Bölme: ikon + değer. inset = bölmenin iç rengi (iki ton)
local function makePill(name: string, width: number, insetA: Color3?, insetB: Color3?): (Frame, TextLabel)
	local pill = Instance.new("Frame")
	pill.Name = name
	pill.Size = UDim2.fromOffset(width, 32)
	pill.BackgroundColor3 = Color3.new(1, 1, 1)
	corner(pill, UDim.new(0, 7))
	gradient(pill, insetA or Color3.fromRGB(70, 42, 20), insetB or Color3.fromRGB(46, 26, 12), 90)
	local st = Instance.new("UIStroke")
	st.Color = Color3.fromRGB(30, 16, 6)
	st.Thickness = 2
	st.Transparency = 0.2
	st.Parent = pill

	local label = Instance.new("TextLabel")
	label.Name = "Value"
	label.Size = UDim2.new(1, -46, 1, -6)
	label.Position = UDim2.fromOffset(40, 3)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = Color3.fromRGB(255, 236, 190)
	label.TextXAlignment = Enum.TextXAlignment.Left
	textStroke(label, Color3.fromRGB(40, 20, 6), 2)
	label.Parent = pill
	return pill, label
end

local function buildUI()
	gui = Instance.new("ScreenGui")
	gui.Name = "HUD"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 5
	gui.IgnoreGuiInset = true -- en üst satır (Roblox menü düğmeleriyle aynı hizada)
	gui.Parent = player:WaitForChild("PlayerGui")

	-- ahşap tabela
	local bar = Instance.new("Frame")
	bar.Name = "TopBar"
	bar.AnchorPoint = Vector2.new(0.5, 0)
	bar.Position = UDim2.new(0.5, 0, 0, 10)
	bar.Size = UDim2.fromOffset(326, 44)
	bar.BackgroundColor3 = Color3.new(1, 1, 1)
	corner(bar, UDim.new(0, 10))
	gradient(bar, WOOD_A, WOOD_B, 90)
	stroke(bar, WOOD_DARK, 3)
	bar.Parent = gui
	-- içteki ince altın çizgi
	local trim = Instance.new("Frame")
	trim.Name = "Trim"
	trim.Size = UDim2.new(1, -6, 1, -6)
	trim.Position = UDim2.fromOffset(3, 3)
	trim.BackgroundTransparency = 1
	corner(trim, UDim.new(0, 8))
	local ts = Instance.new("UIStroke")
	ts.Color = GOLD_LINE
	ts.Thickness = 1.5
	ts.Transparency = 0.25
	ts.Parent = trim
	trim.Parent = bar

	local row = Instance.new("Frame")
	row.Name = "Row"
	row.Size = UDim2.new(1, -12, 1, -12)
	row.Position = UDim2.fromOffset(6, 6)
	row.BackgroundTransparency = 1
	row.Parent = bar
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.Padding = UDim.new(0, 12)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = row

	-- Para: altın sikke
	local moneyPill
	moneyPill, moneyLabel = makePill("Money", 186)
	moneyPill.LayoutOrder = 1
	local coin = Instance.new("Frame")
	coin.Size = UDim2.fromOffset(26, 26)
	coin.Position = UDim2.fromOffset(5, 3)
	coin.BackgroundColor3 = Color3.new(1, 1, 1)
	corner(coin, UDim.new(0.5, 0))
	gradient(coin, Color3.fromRGB(255, 226, 120), Color3.fromRGB(214, 140, 24), 45)
	stroke(coin, Color3.fromRGB(150, 92, 10), 2)
	local inner = Instance.new("Frame")
	inner.AnchorPoint = Vector2.new(0.5, 0.5)
	inner.Position = UDim2.fromScale(0.5, 0.5)
	inner.Size = UDim2.fromScale(0.62, 0.62)
	inner.BackgroundTransparency = 1
	corner(inner, UDim.new(0.5, 0))
	local is = Instance.new("UIStroke")
	is.Color = Color3.fromRGB(176, 110, 14)
	is.Thickness = 1.5
	is.Transparency = 0.3
	is.Parent = inner
	inner.Parent = coin
	coin.Parent = moneyPill
	moneyLabel.Text = "0"
	moneyPill.Parent = row

	-- iki bölme arasındaki halat düğümü
	local knot = Instance.new("Frame")
	knot.Name = "Rope"
	knot.LayoutOrder = 2
	knot.Size = UDim2.fromOffset(6, 38)
	knot.BackgroundColor3 = Color3.new(1, 1, 1)
	corner(knot, UDim.new(0.5, 0))
	gradient(knot, Color3.fromRGB(222, 186, 126), Color3.fromRGB(150, 110, 62), 0)
	stroke(knot, Color3.fromRGB(90, 62, 30), 1)
	knot.Parent = row

	-- İnci: gece mavisi bölme + sedef inci
	pearlPill, pearlLabel = makePill("Pearls", 92, Color3.fromRGB(46, 50, 104), Color3.fromRGB(24, 26, 60))
	pearlPill.LayoutOrder = 3
	local pearl = Instance.new("Frame")
	pearl.Size = UDim2.fromOffset(24, 24)
	pearl.Position = UDim2.fromOffset(7, 4)
	pearl.BackgroundColor3 = Color3.new(1, 1, 1)
	corner(pearl, UDim.new(0.5, 0))
	stroke(pearl, Color3.fromRGB(190, 150, 235), 1.5)
	local pg = Instance.new("UIGradient")
	pg.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(235, 215, 255)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(170, 200, 240)),
	})
	pg.Rotation = 45
	pg.Parent = pearl
	local shine = Instance.new("Frame")
	shine.Size = UDim2.fromOffset(6, 6)
	shine.Position = UDim2.fromOffset(5, 4)
	shine.BackgroundColor3 = Color3.new(1, 1, 1)
	shine.BorderSizePixel = 0
	corner(shine, UDim.new(0.5, 0))
	shine.Parent = pearl
	pearl.Parent = pearlPill
	pearlLabel.Text = "0"
	pearlLabel.TextColor3 = COLOR_PEARL
	pearlPill.Parent = row



	-- Bildirimler (HUD'un altında, alt alta)
	toastHolder = Instance.new("Frame")
	toastHolder.Name = "Toasts"
	toastHolder.AnchorPoint = Vector2.new(0.5, 0)
	toastHolder.Position = UDim2.new(0.5, 0, 0, 64) -- ahşap tabelanın altı
	toastHolder.Size = UDim2.fromOffset(360, 140)
	toastHolder.BackgroundTransparency = 1
	toastHolder.Parent = gui

	local tl = Instance.new("UIListLayout")
	tl.HorizontalAlignment = Enum.HorizontalAlignment.Center
	tl.Padding = UDim.new(0, 6)
	tl.SortOrder = Enum.SortOrder.LayoutOrder
	tl.Parent = toastHolder
end

-- Para sayacı yukarı/aşağı akarak değişir
moneyValue.Changed:Connect(function(v)
	shownMoney = v
	if moneyLabel then
		moneyLabel.Text = formatNumber(v)
	end
end)

pearlValue.Changed:Connect(function(v)
	if pearlLabel then
		pearlLabel.Text = formatNumber(v)
	end
end)

local function floatDelta(delta: number, pill: Frame?, upColor: Color3?)
	local moneyPill = pill or (moneyLabel.Parent :: Frame)
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromOffset(120, 26)
	label.AnchorPoint = Vector2.new(0.5, 0)
	label.Position = UDim2.new(0.5, 0, 1, 2)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	label.TextStrokeTransparency = 0.3
	label.Text = (if delta > 0 then "+" else "-") .. formatNumber(math.abs(delta))
	label.TextColor3 = if delta > 0 then (upColor or COLOR_OK) else COLOR_FULL
	label.Parent = moneyPill
	local tween = TweenService:Create(label, TweenInfo.new(1.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Position = UDim2.new(0.5, 0, 1, 30),
		TextTransparency = 1,
		TextStrokeTransparency = 1,
	})
	tween.Completed:Connect(function()
		label:Destroy()
	end)
	tween:Play()
end

local function pulse(frame: Frame)
	local s = frame:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
	s.Parent = frame
	s.Scale = 1.15
	TweenService:Create(s, TweenInfo.new(0.3, Enum.EasingStyle.Back), { Scale = 1 }):Play()
end

function UIController.Notify(text: string, color: Color3?)
	if not toastHolder then
		return
	end
	-- En fazla 3 bildirim
	local toasts = {}
	for _, c in toastHolder:GetChildren() do
		if c:IsA("Frame") then
			table.insert(toasts, c)
		end
	end
	if #toasts >= 3 then
		table.sort(toasts, function(a, b)
			return a.LayoutOrder < b.LayoutOrder
		end)
		toasts[1]:Destroy()
	end

	local toast = Instance.new("Frame")
	toast.Size = UDim2.fromOffset(340, 34)
	toast.BackgroundColor3 = COLOR_PANEL
	toast.BackgroundTransparency = 0.15
	toast.LayoutOrder = math.floor(os.clock() * 1000)
	corner(toast, UDim.new(0, 8))

	local label = Instance.new("TextLabel")
	label.Size = UDim2.new(1, -16, 1, -8)
	label.Position = UDim2.fromOffset(8, 4)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	label.TextColor3 = color or Color3.new(1, 1, 1)
	label.Text = text
	label.Parent = toast
	toast.Parent = toastHolder

	task.delay(2.5, function()
		if not toast.Parent then
			return
		end
		local fade = TweenInfo.new(0.4)
		TweenService:Create(toast, fade, { BackgroundTransparency = 1 }):Play()
		local t = TweenService:Create(label, fade, { TextTransparency = 1 })
		t.Completed:Connect(function()
			toast:Destroy()
		end)
		t:Play()
	end)
end

local function applyData(data: any)
	if type(data) ~= "table" then
		return
	end

	-- Para
	local money = data.money or 0
	if lastMoney ~= nil and money ~= lastMoney then
		floatDelta(money - lastMoney)
		pulse(moneyLabel.Parent :: Frame)
	end
	lastMoney = money
	TweenService:Create(moneyValue, TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Value = money,
	}):Play()

	-- İnci
	local pearls = data.pearls or 0
	if lastPearls ~= nil and pearls ~= lastPearls then
		floatDelta(pearls - lastPearls, pearlPill, COLOR_PEARL)
		pulse(pearlPill)
	end
	lastPearls = pearls
	TweenService:Create(pearlValue, TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Value = pearls,
	}):Play()

	-- Depo
	local count = #(data.storage or {})
	local slots = data.slots or 3
	local full = count >= slots
	if full and not lastFull then
		UIController.Notify("Depo doldu! Satmak için limana dön", COLOR_FULL)
	end
	lastFull = full
end

function UIController.Init()
	buildUI()
	require(script.Parent:WaitForChild("Inventory")).Init()

	Remotes.Event("DataUpdated").OnClientEvent:Connect(applyData)
	Remotes.Event("Notify").OnClientEvent:Connect(function(text, color)
		UIController.Notify(text, color)
	end)

	-- İlk veriyi iste (server yüklenmeden önce girdiysek DataUpdated kaçmış olabilir)
	task.spawn(function()
		local ok, data = pcall(function()
			return Remotes.Function("GetPlayerData"):InvokeServer()
		end)
		if ok and data and lastMoney == nil then
			applyData(data)
		end
	end)
end

return UIController
