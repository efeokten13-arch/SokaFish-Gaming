--!nonstrict
-- Gemi savaşı (client). Server: server/Combat/BattleService · Ayarlar: Config/ShipBattle
--   * Pirate Waters sınırında kırmızı-beyaz şamandıralar (sadece bu oyuncuda çizilir)
--   * Teknen bölgedeyken üstte "⚔ PIRATE WATERS" uyarısı + teknenin can barı
--   * İsabet ettirince "HIT! -25", vurulunca ekran sarsılır ve kenarlar kızarır, batınca / batırınca büyük yazı
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Cfg = require(Shared:WaitForChild("Config"):WaitForChild("ShipBattle"))
local FishingWater = require(Shared:WaitForChild("FishingWater"))

local BattleClient = {}

local player = Players.LocalPlayer
local RED = Color3.fromRGB(235, 70, 60)
local GOLD = Color3.fromRGB(255, 205, 80)

local gui, banner, barFill, barText, vignette, bigText, accLabel
local shake = 0

local function corner(p, r)
	local c = Instance.new("UICorner")
	c.CornerRadius = r or UDim.new(0, 10)
	c.Parent = p
end

-- Sınır şamandıraları: bölge çemberi boyunca, sadece suyun olduğu yerlere
local function buildBuoys()
	local folder = Instance.new("Folder")
	folder.Name = "PirateWatersBuoys"
	local R = Cfg.Zone.MinRadius
	local c = Cfg.Zone.Center
	local n = math.floor(2 * math.pi * R / Cfg.BuoySpacing)
	for i = 0, n - 1 do
		local a = i / n * math.pi * 2
		local p = c + Vector3.new(math.cos(a) * R, 0, math.sin(a) * R)
		if FishingWater.IsWater(p) then
			local m = Instance.new("Model")
			m.Name = "Buoy"
			for k, col in { RED, Color3.new(1, 1, 1), RED } do
				local s = Instance.new("Part")
				s.Shape = Enum.PartType.Cylinder
				s.Size = Vector3.new(1.2, 2.2, 2.2)
				s.CFrame = CFrame.new(p.X, -0.2 + k * 1.2, p.Z) * CFrame.Angles(0, 0, math.pi / 2)
				s.Color = col
				s.Material = Enum.Material.SmoothPlastic
				s.Anchored = true
				s.CanCollide = false
				s.CanQuery = false
				s.CanTouch = false
				s.Parent = m
			end
			local top = Instance.new("Part")
			top.Shape = Enum.PartType.Ball
			top.Size = Vector3.new(0.9, 0.9, 0.9)
			top.Position = Vector3.new(p.X, 4.3, p.Z)
			top.Color = RED
			top.Material = Enum.Material.Neon
			top.Anchored = true
			top.CanCollide = false
			top.CanQuery = false
			top.CanTouch = false
			top.Parent = m
			m.Parent = folder
		end
		if i % 20 == 0 then
			task.wait()
		end
	end
	folder.Parent = Workspace
end

local function buildUI()
	gui = Instance.new("ScreenGui")
	gui.Name = "BattleGui"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 6
	gui.IgnoreGuiInset = true
	gui.Parent = player:WaitForChild("PlayerGui")

	-- kırmızı kenar (vurulunca)
	-- kenar çizgisi çerçevenin DIŞINA çizilir: çerçeve ekrandan 40 px küçük, çizgi kenarları kaplar
	vignette = Instance.new("Frame")
	vignette.AnchorPoint = Vector2.new(0.5, 0.5)
	vignette.Position = UDim2.fromScale(0.5, 0.5)
	vignette.Size = UDim2.new(1, -80, 1, -80)
	vignette.BackgroundTransparency = 1
	vignette.Parent = gui
	local edge = Instance.new("UIStroke")
	edge.Name = "Edge"
	edge.Color = RED
	edge.Thickness = 40
	edge.Transparency = 1
	edge.Parent = vignette

	-- bölge uyarısı + can barı (üst orta, HUD'un altında)
	banner = Instance.new("Frame")
	banner.AnchorPoint = Vector2.new(0.5, 0)
	banner.Position = UDim2.new(0.5, 0, 0, 176)
	banner.Size = UDim2.fromOffset(320, 80)
	banner.BackgroundColor3 = Color3.fromRGB(40, 16, 16)
	banner.BackgroundTransparency = 0.2
	banner.Visible = false
	banner.Parent = gui
	corner(banner)
	local st = Instance.new("UIStroke")
	st.Color = RED
	st.Thickness = 2
	st.Parent = banner
	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, -16, 0, 24)
	title.Position = UDim2.fromOffset(8, 4)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.FredokaOne
	title.TextScaled = true
	title.TextColor3 = Color3.fromRGB(255, 150, 140)
	title.Text = "⚔ PIRATE WATERS · ships can attack!"
	title.Parent = banner
	local bar = Instance.new("Frame")
	bar.Position = UDim2.fromOffset(10, 32)
	bar.Size = UDim2.new(1, -20, 0, 18)
	bar.BackgroundColor3 = Color3.fromRGB(20, 10, 10)
	bar.Parent = banner
	corner(bar, UDim.new(0.5, 0))
	barFill = Instance.new("Frame")
	barFill.Size = UDim2.fromScale(1, 1)
	barFill.BackgroundColor3 = Color3.fromRGB(90, 210, 90)
	barFill.Parent = bar
	corner(barFill, UDim.new(0.5, 0))
	barText = Instance.new("TextLabel")
	barText.Size = UDim2.fromScale(1, 1)
	barText.BackgroundTransparency = 1
	barText.Font = Enum.Font.GothamBold
	barText.TextScaled = true
	barText.TextColor3 = Color3.new(1, 1, 1)
	barText.TextStrokeTransparency = 0.4
	barText.Parent = bar

	-- isabet oranı (Pirate Waters'taki atışlar)
	accLabel = Instance.new("TextLabel")
	accLabel.Position = UDim2.fromOffset(10, 54)
	accLabel.Size = UDim2.new(1, -20, 0, 20)
	accLabel.BackgroundTransparency = 1
	accLabel.Font = Enum.Font.GothamBold
	accLabel.TextScaled = true
	accLabel.TextColor3 = GOLD
	accLabel.Text = "🎯 Accuracy: no shots yet"
	accLabel.Parent = banner

	-- büyük ortadaki yazı (HIT!, SUNK!)
	bigText = Instance.new("TextLabel")
	bigText.AnchorPoint = Vector2.new(0.5, 0.5)
	bigText.Position = UDim2.fromScale(0.5, 0.38)
	bigText.Size = UDim2.fromOffset(520, 70)
	bigText.BackgroundTransparency = 1
	bigText.Font = Enum.Font.FredokaOne
	bigText.TextScaled = true
	bigText.TextStrokeTransparency = 0
	bigText.TextTransparency = 1
	bigText.TextStrokeColor3 = Color3.new(0, 0, 0)
	bigText.Parent = gui
end

local function popText(text: string, color: Color3, hold: number?)
	bigText.Text = text
	bigText.TextColor3 = color
	bigText.TextTransparency = 0
	bigText.TextStrokeTransparency = 0
	local s = bigText:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
	s.Parent = bigText
	s.Scale = 1.4
	TweenService:Create(s, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	task.delay(hold or 0.7, function()
		if bigText.Text == text then
			TweenService:Create(bigText, TweenInfo.new(0.4), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		end
	end)
end

local function flashRed(strength: number)
	local edge = vignette:FindFirstChild("Edge")
	edge.Transparency = 1 - strength
	TweenService:Create(edge, TweenInfo.new(0.6), { Transparency = 1 }):Play()
end

local function myBoat()
	local boats = Workspace:FindFirstChild("Boats")
	for _, b in boats and boats:GetChildren() or {} do
		if b:GetAttribute("OwnerUserId") == player.UserId then
			return b
		end
	end
	return nil
end

local function onEvent(kind: string, data)
	data = data or {}
	if kind == "hit" then
		-- düşmanın kalan canı yüzde olarak
		local left = if data.max and data.max > 0 then math.floor((data.hp or 0) / data.max * 100 + 0.5) else nil
		popText(if left then string.format("HIT!  -%d  ·  enemy %d%%", data.dmg or 0, left) else string.format("HIT!  -%d", data.dmg or 0), GOLD, 0.6)
	elseif kind == "stats" then
		local shots, hits = data.shots or 0, data.hits or 0
		if shots > 0 then
			local pct = math.min(100, math.floor(hits / shots * 100 + 0.5))
			accLabel.Text = string.format("🎯 Accuracy %d%%  (%d / %d)", pct, hits, shots)
		end
	elseif kind == "hurt" then
		shake = 0.35
		flashRed(0.7)
	elseif kind == "kill" then
		popText("🏴‍☠️ SHIP SUNK!", GOLD, 1.6)
	elseif kind == "sunk" then
		shake = 0.8
		flashRed(1)
		popText("💥 YOUR SHIP SANK", RED, 2)
	elseif kind == "safe" then
		popText("Safe waters: no damage", Color3.fromRGB(150, 230, 255), 0.8)
	elseif kind == "shield" then
		popText("🛡 " .. tostring(data.name or "Target") .. " is protected", Color3.fromRGB(150, 230, 255), 0.8)
	end
end

local function update(dt: number)
	local boat = myBoat()
	local inZone = boat and boat:GetAttribute("InZone") == true and not boat:GetAttribute("Sinking")
	banner.Visible = inZone == true
	if inZone then
		local hp = boat:GetAttribute("HP") or 1
		local max = boat:GetAttribute("MaxHP") or 1
		local k = math.clamp(hp / max, 0, 1)
		barFill.Size = UDim2.fromScale(k, 1)
		barFill.BackgroundColor3 = if k > 0.6 then Color3.fromRGB(90, 210, 90) elseif k > 0.3 then Color3.fromRGB(240, 200, 60) else RED
		barText.Text = string.format("Ship %d / %d", hp, max)
	end
	-- kamera sarsıntısı
	if shake > 0 then
		shake = math.max(0, shake - dt)
		local cam = Workspace.CurrentCamera
		if cam then
			local a = shake * 0.6
			cam.CFrame = cam.CFrame * CFrame.Angles(math.rad((math.random() - 0.5) * a * 4), math.rad((math.random() - 0.5) * a * 4), 0)
		end
	end
end

function BattleClient.Init()
	buildUI()
	task.spawn(buildBuoys)
	task.spawn(function()
		local folder = ReplicatedStorage:WaitForChild("CombatRemotes", 60)
		local ev = folder and folder:WaitForChild("Battle", 60)
		if ev then
			ev.OnClientEvent:Connect(onEvent)
		end
	end)
	RunService:BindToRenderStep("BattleClient", Enum.RenderPriority.Camera.Value + 1, update)
end

return BattleClient
