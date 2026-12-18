--!nonstrict
-- Adadaki havuz TV'si (sadece ada sahibi görür ve kullanır):
--   havuzdaki her balığın 3D resmi, adı, nadirliği ve dakikalık kazancı + "Take" (tekneye al) butonu,
--   altta "Teleport to Fish Market" butonu. TV modeli: MapBuilder/Islands (PoolTV.Screen).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = Shared:WaitForChild("Config")
local Fish = require(Config:WaitForChild("Fish"))
local Rarities = require(Config:WaitForChild("Rarities"))
local Economy = require(Config:WaitForChild("Economy"))
local FishModelBuilder = require(Shared:WaitForChild("FishModelBuilder"))
local Remotes = require(Shared:WaitForChild("Remotes"))

local PoolScreen = {}

local player = Players.LocalPlayer
local gui, header, income, grid, emptyLabel
local pool = {}
local poolCap, poolLevel, myMoney = Economy.PoolCapacity, 0, 0
local upBtn, layout
local screenPart = nil
local spinning = {} -- { viewport camera, model, angle }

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
end

local function myScreen()
	local folder = Workspace:FindFirstChild("PrivateIslands")
	for _, isl in folder and folder:GetChildren() or {} do
		if isl:GetAttribute("OwnerUserId") == player.UserId then
			local tv = isl:FindFirstChild("PoolTV")
			return tv and tv:FindFirstChild("Screen")
		end
	end
	return nil
end

local function bigButton(parent, text, color)
	local b = Instance.new("TextButton")
	b.Size = UDim2.fromOffset(300, 54)
	b.BackgroundColor3 = color
	b.Font = Enum.Font.FredokaOne
	b.TextSize = 26
	b.TextColor3 = Color3.new(1, 1, 1)
	b.Text = text
	b.AutoButtonColor = true
	round(b, 14)
	local st = Instance.new("UIStroke")
	st.Color = Color3.new(1, 1, 1)
	st.Thickness = 2
	st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	st.Parent = b
	b.Parent = parent
	return b
end

local function build()
	gui = Instance.new("SurfaceGui")
	gui.Name = "PoolScreenGui"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 50 -- 16x11 stud -> 800x550
	gui.LightInfluence = 0
	gui.MaxDistance = 120
	gui.ZOffset = 2
	gui.ResetOnSpawn = false
	gui.Enabled = false
	gui.Parent = player:WaitForChild("PlayerGui")

	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.fromRGB(10, 14, 24)
	bg.Parent = gui
	local grad = Instance.new("UIGradient")
	grad.Color = ColorSequence.new(Color3.fromRGB(26, 46, 80), Color3.fromRGB(8, 12, 22))
	grad.Rotation = 90
	grad.Parent = bg

	header = Instance.new("TextLabel")
	header.Position = UDim2.fromOffset(24, 14)
	header.Size = UDim2.new(1, -48, 0, 50)
	header.BackgroundTransparency = 1
	header.Font = Enum.Font.FredokaOne
	header.TextSize = 40
	header.TextXAlignment = Enum.TextXAlignment.Left
	header.TextColor3 = Color3.new(1, 1, 1)
	header.Text = "🐟 MY FISH POOL"
	header.Parent = bg

	income = Instance.new("TextLabel")
	income.AnchorPoint = Vector2.new(1, 0)
	income.Position = UDim2.new(1, -24, 0, 18)
	income.Size = UDim2.fromOffset(330, 44)
	income.BackgroundColor3 = Color3.fromRGB(255, 196, 64)
	income.Font = Enum.Font.FredokaOne
	income.TextSize = 28
	income.TextColor3 = Color3.fromRGB(60, 40, 10)
	income.Parent = bg
	round(income, 12)

	grid = Instance.new("Frame")
	grid.Position = UDim2.fromOffset(20, 78)
	grid.Size = UDim2.new(1, -40, 0, 380)
	grid.BackgroundTransparency = 1
	grid.Parent = bg
	layout = Instance.new("UIGridLayout")
	layout.CellSize = UDim2.fromOffset(140, 370) -- 5 balık tek satıra sığar
	layout.CellPadding = UDim2.fromOffset(10, 10)
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = grid

	emptyLabel = Instance.new("TextLabel")
	emptyLabel.Size = UDim2.fromScale(1, 1)
	emptyLabel.BackgroundTransparency = 1
	emptyLabel.Font = Enum.Font.FredokaOne
	emptyLabel.TextSize = 34
	emptyLabel.TextWrapped = true
	emptyLabel.TextColor3 = Color3.fromRGB(170, 200, 230)
	emptyLabel.Text = "Your pool is empty!\nCatch fish and put them in the pool on your dock.\nEach fish earns coins every minute 💰"
	emptyLabel.Parent = grid

	local footer = Instance.new("Frame")
	footer.AnchorPoint = Vector2.new(0.5, 1)
	footer.Position = UDim2.new(0.5, 0, 1, -12)
	footer.Size = UDim2.new(1, -40, 0, 58)
	footer.BackgroundTransparency = 1
	footer.Parent = bg
	local fl = Instance.new("UIListLayout")
	fl.FillDirection = Enum.FillDirection.Horizontal
	fl.HorizontalAlignment = Enum.HorizontalAlignment.Center
	fl.Padding = UDim.new(0, 20)
	fl.Parent = footer
	local tp = bigButton(footer, "🏪 Fish Market", Color3.fromRGB(46, 110, 170))
	tp.Size = UDim2.fromOffset(300, 54)
	-- havuz kapasitesi yükseltme (parayla, Economy.PoolUpgradeCosts)
	upBtn = bigButton(footer, "⬆ Upgrade Pool", Color3.fromRGB(60, 160, 80))
	upBtn.Size = UDim2.fromOffset(400, 54)
	upBtn.Activated:Connect(function()
		if Economy.PoolUpgradeCosts[poolLevel + 1] then
			Remotes.Event("PoolUpgrade"):FireServer()
		end
	end)
	tp.Activated:Connect(function()
		Remotes.Event("TeleportRequest"):FireServer("Market")
	end)
end

local function card(i, fishId)
	local def = Fish[fishId]
	if not def then
		return
	end
	local rar = Rarities[def.rarity]
	local col = rar and rar.color or Color3.new(1, 1, 1)
	local c = Instance.new("Frame")
	c.Name = "Fish" .. i
	c.LayoutOrder = i
	c.BackgroundColor3 = Color3.fromRGB(24, 34, 56)
	round(c, 14)
	local st = Instance.new("UIStroke")
	st.Color = col
	st.Thickness = 3
	st.Parent = c

	-- 3D fotoğraf
	local vp = Instance.new("ViewportFrame")
	vp.Position = UDim2.new(0, 6, 0.016, 0)
	vp.Size = UDim2.new(1, -12, 0.38, 0)
	vp.BackgroundColor3 = Color3.fromRGB(40, 90, 130)
	vp.Ambient = Color3.fromRGB(200, 200, 200)
	vp.LightColor = Color3.new(1, 1, 1)
	vp.Parent = c
	round(vp, 10)
	local model = FishModelBuilder.Build(fishId)
	if model then
		model.Parent = vp
		local cf, size = model:GetBoundingBox()
		model:TranslateBy(-cf.Position) -- merkez = (0,0,0)
		local cam = Instance.new("Camera")
		local dist = math.max(size.X, size.Y, size.Z) * 0.85
		cam.CFrame = CFrame.lookAt(Vector3.new(0, dist * 0.2, dist), Vector3.zero)
		cam.Parent = vp
		vp.CurrentCamera = cam
		table.insert(spinning, { model = model, a = i, base = model:GetPivot() })
	end

	local name = Instance.new("TextLabel")
	name.Position = UDim2.new(0, 6, 0.41, 0)
	name.Size = UDim2.new(1, -12, 0.15, 0)
	name.BackgroundTransparency = 1
	name.Font = Enum.Font.FredokaOne
	name.TextScaled = true
	name.TextWrapped = true
	name.TextColor3 = Color3.new(1, 1, 1)
	name.Text = def.displayName
	name.Parent = c

	local r = Instance.new("TextLabel")
	r.Position = UDim2.new(0, 6, 0.56, 0)
	r.Size = UDim2.new(1, -12, 0.07, 0)
	r.BackgroundTransparency = 1
	r.Font = Enum.Font.FredokaOne
	r.TextScaled = true
	r.TextColor3 = col
	r.Text = def.rarity
	r.Parent = c

	local earn = Instance.new("TextLabel")
	earn.Position = UDim2.new(0, 8, 0.645, 0)
	earn.Size = UDim2.new(1, -16, 0.11, 0)
	earn.BackgroundColor3 = Color3.fromRGB(255, 196, 64)
	earn.Font = Enum.Font.FredokaOne
	earn.TextScaled = true
	earn.TextColor3 = Color3.fromRGB(60, 40, 10)
	earn.Text = money(def.perMinute) .. "/min"
	earn.Parent = c
	round(earn, 10)

	-- Sat (eskiden "Take"): ilk dokunuş "Sure?" sorar, 2.5 sn içinde ikinci dokunuş satar
	local sellBtn = Instance.new("TextButton")
	sellBtn.AnchorPoint = Vector2.new(0.5, 1)
	sellBtn.Position = UDim2.new(0.5, 0, 0.975, 0)
	sellBtn.Size = UDim2.new(1, -16, 0.15, 0)
	sellBtn.BackgroundColor3 = Color3.fromRGB(225, 150, 40)
	sellBtn.Font = Enum.Font.FredokaOne
	sellBtn.TextScaled = true
	sellBtn.TextColor3 = Color3.new(1, 1, 1)
	local normalText = "💰 Sell " .. money(def.sell)
	sellBtn.Text = normalText
	sellBtn.Parent = c
	round(sellBtn, 10)
	local armed = 0
	sellBtn.Activated:Connect(function()
		if os.clock() - armed < 2.5 then
			armed = 0
			sellBtn.Text = "Selling..."
			Remotes.Event("PoolSell"):FireServer(i)
			return
		end
		armed = os.clock()
		sellBtn.Text = "Sure? Tap again"
		sellBtn.BackgroundColor3 = Color3.fromRGB(220, 80, 60)
		task.delay(2.5, function()
			if sellBtn.Parent and os.clock() - armed >= 2.4 then
				sellBtn.Text = normalText
				sellBtn.BackgroundColor3 = Color3.fromRGB(225, 150, 40)
			end
		end)
	end)
	-- yazılar kart boyuna göre ölçeklenir ama büyük kartta eski boyunu geçmez
	for _, t in { name, r, earn, sellBtn } do
		local k = Instance.new("UITextSizeConstraint")
		k.MaxTextSize = if t == earn then 26 elseif t == r then 22 else 24
		k.MinTextSize = 8
		k.Parent = t
	end
	c.Parent = grid
end

local function render()
	for _, ch in grid:GetChildren() do
		if ch:IsA("Frame") then
			ch:Destroy()
		end
	end
	spinning = {}
	local total = 0
	for i, id in pool do
		card(i, id)
		total += Fish[id] and Fish[id].perMinute or 0
	end
	emptyLabel.Visible = #pool == 0
	header.Text = "🐟 MY FISH POOL  " .. #pool .. "/" .. poolCap
	-- 6 ve üstü balıkta iki satır, kartlar küçülür (grid 760x380)
	local n = #pool
	if n <= 5 then
		layout.CellSize = UDim2.fromOffset(140, 370)
	else
		local perRow = math.ceil(n / 2)
		local w = math.min(140, math.floor((760 - 10 * (perRow - 1)) / perRow))
		layout.CellSize = UDim2.fromOffset(w, 185)
	end
	local cost = Economy.PoolUpgradeCosts[poolLevel + 1]
	if cost then
		upBtn.Text = "⬆ Pool +1 slot  " .. money(cost)
		upBtn.BackgroundColor3 = myMoney >= cost and Color3.fromRGB(60, 160, 80) or Color3.fromRGB(90, 100, 110)
		upBtn.AutoButtonColor = true
	else
		upBtn.Text = "⭐ Pool MAX (" .. poolCap .. ")"
		upBtn.BackgroundColor3 = Color3.fromRGB(150, 120, 40)
		upBtn.AutoButtonColor = false
	end
	income.Text = "💰 " .. money(total) .. " / minute"
end

function PoolScreen.Init()
	build()
	render()
	Remotes.Event("DataUpdated").OnClientEvent:Connect(function(data)
		if type(data) == "table" and type(data.pool) == "table" then
			pool = data.pool
			poolCap = data.poolCapacity or poolCap
			poolLevel = data.poolLevel or 0
			myMoney = data.money or myMoney
			render()
		end
	end)
	-- ada sahipliği / streaming: ekranı bul ve bağla
	task.spawn(function()
		while true do
			local s = myScreen()
			if s ~= screenPart then
				screenPart = s
				gui.Adornee = s
				gui.Enabled = s ~= nil
				local idle = s and s:FindFirstChild("Idle")
				if idle then
					idle.Enabled = false
				end
			end
			task.wait(2)
		end
	end)
	-- balık fotoğrafları yavaşça dönsün
	RunService.RenderStepped:Connect(function(dt)
		if not gui.Enabled then
			return
		end
		for _, sp in spinning do
			sp.a += dt * 0.8
			if sp.model.Parent then
				sp.model:PivotTo(CFrame.Angles(0, sp.a, 0) * sp.base)
			end
		end
	end)
end

return PoolScreen
