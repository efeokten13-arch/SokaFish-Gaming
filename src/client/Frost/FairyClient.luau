--!nonstrict
-- 4. ada: Büyük Peri (client). Ayarlar: Config/Dungeon.luau · Server: server/Frost/DungeonService.luau
--   * Peri çeşmesindeki perinin süzülmesi (sadece görüntü)
--   * Yükseltme menüsü (server "FairyOpen" gönderince açılır; satın alma "FairyUpgrade")
--   * Dönen kılıç saldırısı: SpinLevel > 0 ve kılıç eldeyken saldırı tuşunu (sol tık / F / R2 / ekrandaki Attack)
--     basılı tut -> kılıç parlar (dolu) -> bırak -> karakter döner, server etraftakilere hasar verir
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Dungeon = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Dungeon"))
local Audio = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Audio"))
local SoundController = require(script.Parent.Parent.Effects.SoundController)

local FairyClient = {}

local player = Players.LocalPlayer
local remotes

local PINK = Color3.fromRGB(255, 170, 230)
local CREAM = Color3.fromRGB(255, 246, 252)
local INK = Color3.fromRGB(86, 40, 90)
local SPINCOL = Color3.fromRGB(170, 230, 255)

---------------------------------------------------------------------------------------------
-- Perinin süzülmesi
local fairies = {} -- [model] = taban CFrame
local function trackFairy(body)
	local m = body.Parent
	if m and m:IsA("Model") then
		fairies[m] = m:GetPivot()
	end
end

---------------------------------------------------------------------------------------------
-- Yükseltme menüsü
local gui, panel, list, pearlsLbl

local function corner(p, r)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r or 12)
	c.Parent = p
	return c
end

local function text(parent, t, size, color, font, xa)
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Text = t
	l.TextSize = size
	l.TextColor3 = color or INK
	l.Font = font or Enum.Font.GothamBold
	l.TextXAlignment = xa or Enum.TextXAlignment.Left
	l.TextWrapped = true
	l.Parent = parent
	return l
end

local function close()
	if gui then
		gui.Enabled = false
	end
end

local function build()
	gui = Instance.new("ScreenGui")
	gui.Name = "FairyGui"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 20
	gui.Enabled = false
	gui.Parent = player:WaitForChild("PlayerGui")

	panel = Instance.new("Frame")
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromOffset(440, 380)
	panel.BackgroundColor3 = CREAM
	panel.Parent = gui
	corner(panel, 18)
	local st = Instance.new("UIStroke")
	st.Color = PINK
	st.Thickness = 3
	st.Parent = panel
	local sizeLimit = Instance.new("UISizeConstraint")
	sizeLimit.MaxSize = Vector2.new(440, 380)
	sizeLimit.Parent = panel
	local scale = Instance.new("UIScale")
	scale.Parent = panel
	-- küçük ekranlarda sığsın
	local function fit()
		local cam = Workspace.CurrentCamera
		local v = cam and cam.ViewportSize or Vector2.new(1000, 700)
		scale.Scale = math.min(1, (v.Y - 40) / 380, (v.X - 20) / 440)
	end
	fit()
	if Workspace.CurrentCamera then
		Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)
	end

	local title = text(panel, "✨ Great Fairy", 26, INK, Enum.Font.FredokaOne, Enum.TextXAlignment.Center)
	title.Size = UDim2.new(1, 0, 0, 34)
	title.Position = UDim2.fromOffset(0, 12)
	local sub = text(panel, "Thank you for freeing me! Let me lend you my power...", 14, Color3.fromRGB(150, 90, 150), Enum.Font.GothamMedium, Enum.TextXAlignment.Center)
	sub.Size = UDim2.new(1, -40, 0, 20)
	sub.Position = UDim2.fromOffset(20, 46)
	pearlsLbl = text(panel, "🦪 0", 16, INK, Enum.Font.GothamBlack, Enum.TextXAlignment.Right)
	pearlsLbl.Size = UDim2.fromOffset(120, 22)
	pearlsLbl.Position = UDim2.new(1, -136, 0, 16)

	local x = Instance.new("TextButton")
	x.AnchorPoint = Vector2.new(0.5, 0.5)
	x.Position = UDim2.new(1, -4, 0, 4)
	x.Size = UDim2.fromOffset(34, 34)
	x.BackgroundColor3 = Color3.fromRGB(220, 90, 120)
	x.Text = "X"
	x.TextColor3 = Color3.new(1, 1, 1)
	x.Font = Enum.Font.GothamBlack
	x.TextSize = 18
	x.Parent = panel
	corner(x, 17)
	x.Activated:Connect(close)

	list = Instance.new("Frame")
	list.BackgroundTransparency = 1
	list.Position = UDim2.fromOffset(16, 78)
	list.Size = UDim2.new(1, -32, 1, -92)
	list.Parent = panel
	local lay = Instance.new("UIListLayout")
	lay.Padding = UDim.new(0, 10)
	lay.SortOrder = Enum.SortOrder.LayoutOrder
	lay.Parent = list
end

local function show(payload)
	if type(payload) ~= "table" then
		return
	end
	if not gui then
		build()
	end
	pearlsLbl.Text = "🦪 " .. tostring(payload.pearls or 0)
	for _, c in list:GetChildren() do
		if c:IsA("Frame") then
			c:Destroy()
		end
	end
	for i, u in payload.upgrades or {} do
		local row = Instance.new("Frame")
		row.LayoutOrder = i
		row.Size = UDim2.new(1, 0, 0, 84)
		row.BackgroundColor3 = Color3.fromRGB(255, 232, 246)
		row.Parent = list
		corner(row, 12)
		local icon = text(row, u.icon, 30, INK, Enum.Font.GothamBold, Enum.TextXAlignment.Center)
		icon.Size = UDim2.fromOffset(50, 50)
		icon.Position = UDim2.fromOffset(6, 17)
		local name = text(row, u.name, 18, INK, Enum.Font.FredokaOne)
		name.Size = UDim2.new(1, -190, 0, 22)
		name.Position = UDim2.fromOffset(60, 8)
		local info = text(row, u.info, 12, Color3.fromRGB(140, 90, 140), Enum.Font.GothamMedium)
		info.Size = UDim2.new(1, -190, 0, 30)
		info.Position = UDim2.fromOffset(60, 30)
		-- seviye noktaları
		local pips = Instance.new("Frame")
		pips.BackgroundTransparency = 1
		pips.Position = UDim2.fromOffset(60, 62)
		pips.Size = UDim2.fromOffset(160, 12)
		pips.Parent = row
		for k = 1, u.max do
			local d = Instance.new("Frame")
			d.Size = UDim2.fromOffset(22, 10)
			d.Position = UDim2.fromOffset((k - 1) * 26, 0)
			d.BackgroundColor3 = if k <= u.level then PINK else Color3.fromRGB(225, 205, 225)
			d.Parent = pips
			corner(d, 5)
		end
		local b = Instance.new("TextButton")
		b.AnchorPoint = Vector2.new(1, 0.5)
		b.Position = UDim2.new(1, -10, 0.5, 0)
		b.Size = UDim2.fromOffset(110, 44)
		b.Font = Enum.Font.GothamBlack
		b.TextSize = 16
		b.TextColor3 = Color3.new(1, 1, 1)
		b.Parent = row
		corner(b, 10)
		if u.cost then
			local afford = (payload.pearls or 0) >= u.cost
			b.Text = (if u.level == 0 and u.id == "Spin" then "LEARN " else "") .. "🦪 " .. u.cost
			b.BackgroundColor3 = if afford then Color3.fromRGB(200, 90, 190) else Color3.fromRGB(170, 150, 170)
			b.Activated:Connect(function()
				remotes.FairyUpgrade:FireServer(u.id)
			end)
		else
			b.Text = "MAX"
			b.BackgroundColor3 = Color3.fromRGB(230, 180, 60)
			b.AutoButtonColor = false
		end
	end
	if not gui.Enabled then
		gui.Enabled = true
		panel.Size = UDim2.fromOffset(400, 340)
		TweenService:Create(panel, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Size = UDim2.fromOffset(440, 380) }):Play()
	end
end

---------------------------------------------------------------------------------------------
-- Dönen kılıç saldırısı
local S = Dungeon.Spin
local chargeStart = nil
local charged = false
local spinning = false
local lastSpin = -math.huge
local chargeFx

local function canCharge(): boolean
	if (player:GetAttribute("SpinLevel") or 0) <= 0 then
		return false
	end
	if player:GetAttribute("Equipped") ~= "Sword" or player:GetAttribute("InCutscene") or player:GetAttribute("CannonAiming") then
		return false
	end
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	return hum ~= nil and hum.Health > 0 and not hum.Sit and char:FindFirstChild("Sword") ~= nil
end

local function clearChargeFx()
	if chargeFx then
		chargeFx:Destroy()
		chargeFx = nil
	end
end

local function showCharged()
	clearChargeFx()
	local sword = player.Character and player.Character:FindFirstChild("Sword")
	local handle = sword and (sword.PrimaryPart or sword:FindFirstChildWhichIsA("BasePart"))
	if not handle then
		return
	end
	local fx = Instance.new("Folder")
	fx.Name = "SpinCharge"
	local sp = Instance.new("ParticleEmitter")
	sp.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	sp.Color = ColorSequence.new(SPINCOL)
	sp.LightEmission = 1
	sp.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 0) })
	sp.Lifetime = NumberRange.new(0.3, 0.6)
	sp.Speed = NumberRange.new(1, 3)
	sp.SpreadAngle = Vector2.new(180, 180)
	sp.Rate = 40
	sp.Parent = handle
	local light = Instance.new("PointLight")
	light.Color = SPINCOL
	light.Brightness = 2
	light.Range = 10
	light.Parent = handle
	-- ikisi de klasörle birlikte silinsin diye referans
	local ov = Instance.new("ObjectValue")
	ov.Name = "Emitter"
	ov.Value = sp
	ov.Parent = fx
	local ol = Instance.new("ObjectValue")
	ol.Name = "Light"
	ol.Value = light
	ol.Parent = fx
	fx.Destroying:Connect(function()
		sp:Destroy()
		light:Destroy()
	end)
	fx.Parent = player
	chargeFx = fx
	SoundController.Sfx("SpinCharge", 0.3)
end

-- ayağın dibinde genişleyen halka (herkesin ekranında)
local function ring(pos: Vector3)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Shape = Enum.PartType.Cylinder
	p.Material = Enum.Material.Neon
	p.Color = SPINCOL
	p.Transparency = 0.3
	p.Size = Vector3.new(0.3, 3, 3)
	p.CFrame = CFrame.new(pos) * CFrame.Angles(0, 0, math.pi / 2)
	p.Parent = Workspace
	local d = S.radius * 2
	TweenService:Create(p, TweenInfo.new(S.spinTime + 0.1, Enum.EasingStyle.Quad), { Size = Vector3.new(0.3, d, d), Transparency = 1 }):Play()
	task.delay(S.spinTime + 0.2, function()
		p:Destroy()
	end)
end

local function setTrail(char, on)
	local sword = char and char:FindFirstChild("Sword")
	if sword then
		for _, t in sword:GetDescendants() do
			if t:IsA("Trail") then
				t.Enabled = on
			end
		end
	end
end

local function doSpin()
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not hum or not root or spinning or os.clock() - lastSpin < S.cooldown then
		return
	end
	lastSpin = os.clock()
	spinning = true
	remotes.Spin:FireServer()
	SoundController.Sfx("SpinRelease", 0.2)
	ring(root.Position - Vector3.new(0, 2.6, 0))
	setTrail(char, true)
	local auto = hum.AutoRotate
	hum.AutoRotate = false
	local startYaw = select(2, root.CFrame:ToEulerAnglesYXZ())
	local t0 = os.clock()
	local conn
	conn = RunService.RenderStepped:Connect(function()
		local f = math.clamp((os.clock() - t0) / S.spinTime, 0, 1)
		if root.Parent then
			local yaw = startYaw - f * math.pi * 2
			root.CFrame = CFrame.new(root.Position) * CFrame.Angles(0, yaw, 0)
		end
		if f >= 1 then
			conn:Disconnect()
			hum.AutoRotate = auto
			setTrail(char, false)
			spinning = false
		end
	end)
end

local function beginCharge()
	if canCharge() then
		chargeStart = os.clock()
		charged = false
	end
end

local function releaseCharge()
	local wasCharged = charged
	chargeStart = nil
	charged = false
	clearChargeFx()
	if wasCharged and canCharge() then
		doSpin()
	end
end

local function isAttackInput(input: InputObject): boolean
	return input.UserInputType == Enum.UserInputType.MouseButton1 or input.KeyCode == Enum.KeyCode.F or input.KeyCode == Enum.KeyCode.ButtonR2
end

local function hookAttackButton()
	-- ekrandaki Attack butonu (client/Combat/SwordController): basılı tut / bırak
	task.spawn(function()
		local pg = player:WaitForChild("PlayerGui")
		local sg = pg:WaitForChild("SwordGui", 30)
		local btn = sg and sg:WaitForChild("Attack", 10)
		if btn and btn:IsA("GuiButton") then
			btn.MouseButton1Down:Connect(beginCharge)
			btn.MouseButton1Up:Connect(releaseCharge)
		end
	end)
end

---------------------------------------------------------------------------------------------
local function start()
	remotes = ReplicatedStorage:WaitForChild("DungeonRemotes", 30)
	if not remotes then
		warn("[FairyClient] DungeonRemotes bulunamadı")
		return
	end
	remotes = {
		FairyOpen = remotes:WaitForChild("FairyOpen"),
		FairyUpgrade = remotes:WaitForChild("FairyUpgrade"),
		Spin = remotes:WaitForChild("Spin"),
	}
	remotes.FairyOpen.OnClientEvent:Connect(show)
	remotes.Spin.OnClientEvent:Connect(function(who)
		if who ~= player and typeof(who) == "Instance" and who.Character then
			local r = who.Character:FindFirstChild("HumanoidRootPart")
			if r then
				ring(r.Position - Vector3.new(0, 2.6, 0))
				-- başkasının dönüşü: onun üstünde 3B ses
				local id = (Audio :: any).SpinRelease
				if type(id) == "string" and id ~= "" then
					local s = Instance.new("Sound")
					s.SoundId = id
					s.Volume = (Audio.Volumes :: any).SpinRelease or 0.6
					s.RollOffMaxDistance = 90
					s.Parent = r
					s:Play()
					task.delay(4, function()
						s:Destroy()
					end)
				end
			end
		end
	end)

	for _, b in CollectionService:GetTagged("GreatFairy") do
		trackFairy(b)
	end
	CollectionService:GetInstanceAddedSignal("GreatFairy"):Connect(trackFairy)

	UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and isAttackInput(input) then
			beginCharge()
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if isAttackInput(input) and chargeStart then
			releaseCharge()
		end
	end)
	hookAttackButton()

	local t = 0
	RunService.Heartbeat:Connect(function(dt)
		t += dt
		-- şarj
		if chargeStart and not charged then
			if not canCharge() then
				chargeStart = nil
			elseif os.clock() - chargeStart >= S.chargeTime then
				charged = true
				showCharged()
			end
		end
		-- peri süzülür, yavaşça döner
		for m, base in fairies do
			if m.Parent then
				m:PivotTo(base * CFrame.new(0, math.sin(t * 1.6) * 0.8, 0) * CFrame.Angles(0, math.sin(t * 0.5) * 0.3, 0))
			else
				fairies[m] = nil
			end
		end
		-- menü açıkken periden uzaklaşınca kapat
		if gui and gui.Enabled then
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			if not root or not player:GetAttribute("InDungeon") then
				close()
			end
		end
	end)
end

function FairyClient.Init()
	task.spawn(start) -- remote'ları beklerken diğer client sistemlerini bekletmesin
end

return FairyClient
