--!nonstrict
-- 4. ada (Frostbite Fjord): Fire in a Jar satışı ve buz deliklerinin eritilmesi. Ayarlar: Config/Frost.luau
--   * Limandaki tezgâh (tag "FrostJarShop"): para karşılığı Fire in a Jar (data.fireJars)
--   * Buz delikleri (tag "FrostIceHole", Workspace.FishingSpots.Frost): Frozen = true iken olta atılamaz
--     (FishingService + client ReelingController bakar). Oyuncu kapağa E ile 1 kavanoz harcar ->
--     delik Hole.MeltSeconds boyunca açık (herkes balık tutabilir), sonra yeniden donar.
--   * Adaya ilk gelişte FireJar.freeOnFirstVisit kavanoz hediye (data.frostGift)
-- Görünüş: Workspace.Frost.IceHoles.<deliğin adı> (Lid = buz kapağı). Harita: server/MapBuilder/Frost.luau
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Frost = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Frost"))
local DataService = require(script.Parent.Parent.Data.DataService)
local Audio = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Audio"))
local Debris = game:GetService("Debris")

-- Config/Audio'daki sesi bir parçanın üstünde 3B çal (yakındakiler duyar)
local function sound3D(name: string, parent: Instance?)
	local id = (Audio :: any)[name]
	if type(id) ~= "string" or id == "" or not parent then
		return
	end
	local s = Instance.new("Sound")
	s.Name = name
	s.SoundId = id
	s.Volume = (Audio.Volumes :: any)[name] or 0.6
	s.RollOffMode = Enum.RollOffMode.InverseTapered
	s.RollOffMinDistance = 12
	s.RollOffMaxDistance = 160
	s.Parent = parent
	s:Play()
	Debris:AddItem(s, 10)
end

local FrostService = {}

local RED = Color3.fromRGB(255, 140, 120)
local FIRE = Color3.fromRGB(255, 170, 90)
local ICE = Color3.fromRGB(170, 225, 255)

local busy: { [Instance]: boolean } = {}

local function jars(data): number
	return (data :: any).fireJars or 0
end

local function visualOf(spot: BasePart): Model?
	local root = Workspace:FindFirstChild("Frost")
	local holes = root and root:FindFirstChild("IceHoles")
	local m = holes and holes:FindFirstChild(spot.Name)
	return m
end

local function fmt(sec: number): string
	sec = math.max(0, math.floor(sec))
	return string.format("%d:%02d", sec // 60, sec % 60)
end

-- erime anındaki ateş + buhar patlaması
local function burst(pos: Vector3)
	local p = Instance.new("Part")
	p.Name = "MeltFx"
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Transparency = 1
	p.Size = Vector3.new(1, 1, 1)
	p.Position = pos
	local fire = Instance.new("Fire")
	fire.Size = 9
	fire.Heat = 14
	fire.Color = Color3.fromRGB(170, 110, 255)
	fire.SecondaryColor = Color3.fromRGB(255, 150, 80)
	fire.Parent = p
	local steam = Instance.new("ParticleEmitter")
	steam.Texture = "rbxasset://textures/particles/smoke_main.dds"
	steam.Rate = 0
	steam.Lifetime = NumberRange.new(2, 3.5)
	steam.Speed = NumberRange.new(6, 12)
	steam.SpreadAngle = Vector2.new(35, 35)
	steam.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 3), NumberSequenceKeypoint.new(1, 10) })
	steam.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 1) })
	steam.Color = ColorSequence.new(Color3.fromRGB(235, 242, 250))
	steam.Parent = p
	local light = Instance.new("PointLight")
	light.Color = FIRE
	light.Brightness = 3
	light.Range = 24
	light.Parent = p
	p.Parent = Workspace
	steam:Emit(30)
	task.delay(1.6, function()
		fire.Enabled = false
		TweenService:Create(light, TweenInfo.new(1), { Brightness = 0 }):Play()
	end)
	task.delay(4, function()
		p:Destroy()
	end)
end

local function setTimer(spot: BasePart, text: string?)
	local gui = spot:FindFirstChild("MeltTimer")
	if not text then
		if gui then
			gui:Destroy()
		end
		return
	end
	if not gui then
		gui = Instance.new("BillboardGui")
		gui.Name = "MeltTimer"
		gui.Size = UDim2.fromOffset(120, 34)
		gui.StudsOffset = Vector3.new(0, 4, 0)
		gui.MaxDistance = 90
		gui.AlwaysOnTop = false
		local t = Instance.new("TextLabel")
		t.Name = "Text"
		t.Size = UDim2.fromScale(1, 1)
		t.BackgroundTransparency = 1
		t.Font = Enum.Font.FredokaOne
		t.TextScaled = true
		t.TextColor3 = Color3.fromRGB(255, 220, 160)
		t.TextStrokeTransparency = 0.3
		t.Parent = gui
		gui.Parent = spot
	end
	local label = gui:FindFirstChild("Text")
	if label and label:IsA("TextLabel") then
		label.Text = text
	end
end

local function freeze(spot: BasePart)
	spot:SetAttribute("Frozen", true)
	spot:SetAttribute("MeltedUntil", nil)
	setTimer(spot, nil)
	local m = visualOf(spot)
	local lid = m and m:FindFirstChild("Lid")
	if lid and lid:IsA("BasePart") then
		lid.CanCollide = true
		TweenService:Create(lid, TweenInfo.new(1.5), { Transparency = 0.08 }):Play()
		local prompt = lid:FindFirstChild("MeltPrompt")
		if prompt then
			prompt.Enabled = true
		end
	end
	local shadow = m and m:FindFirstChild("FrozenShadow")
	if shadow and shadow:IsA("BasePart") then
		shadow.Transparency = 0.5
	end
end

local function melt(player: Player, spot: BasePart)
	if busy[spot] or spot:GetAttribute("Frozen") ~= true then
		return
	end
	local data = DataService.Get(player)
	if not data then
		return
	end
	if jars(data) <= 0 then
		DataService.Notify(player, "You need a Fire in a Jar! Buy one at the Frostbite Fjord harbor.", RED)
		return
	end
	busy[spot] = true
	;(data :: any).fireJars = jars(data) - 1
	DataService.Push(player)
	local left = jars(data)
	DataService.Notify(player, "🔥 The ice melts! Fish here for rare catches. (" .. left .. " jar" .. (if left == 1 then "" else "s") .. " left)", FIRE)

	local m = visualOf(spot)
	local lid = m and m:FindFirstChild("Lid")
	local fx = m and m:FindFirstChild("FxPoint")
	burst(if fx then fx.Position else spot.Position + Vector3.new(0, 1, 0))
	sound3D("IceMelt", fx or spot)
	if lid and lid:IsA("BasePart") then
		local prompt = lid:FindFirstChild("MeltPrompt")
		if prompt then
			prompt.Enabled = false
		end
		lid.CanCollide = false
		TweenService:Create(lid, TweenInfo.new(1.2), { Transparency = 1 }):Play()
	end
	local shadow = m and m:FindFirstChild("FrozenShadow")
	if shadow and shadow:IsA("BasePart") then
		shadow.Transparency = 1
	end

	local untilT = os.clock() + Frost.Hole.MeltSeconds
	spot:SetAttribute("Frozen", false)
	spot:SetAttribute("MeltedUntil", os.time() + Frost.Hole.MeltSeconds)
	task.spawn(function()
		while spot.Parent and os.clock() < untilT do
			setTimer(spot, "🔥 " .. fmt(untilT - os.clock()))
			task.wait(1)
		end
		if spot.Parent then
			freeze(spot)
		end
		busy[spot] = nil
	end)
end

-- Bir buz deliği: kapağa eritme butonu
local function setupHole(spot: Instance)
	if not spot:IsA("BasePart") then
		return
	end
	spot:SetAttribute("Frozen", true)
	local m = visualOf(spot)
	if not m then
		-- görünüş henüz yüklenmemiş olabilir (büyük harita): biraz bekle
		local root = Workspace:WaitForChild("Frost", 10)
		local holes = root and root:WaitForChild("IceHoles", 10)
		m = holes and holes:WaitForChild(spot.Name, 10)
	end
	local lid = m and m:FindFirstChild("Lid")
	local host = if lid and lid:IsA("BasePart") then lid else spot
	if host:FindFirstChild("MeltPrompt") then
		return
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "MeltPrompt"
	prompt.ActionText = "Melt Ice"
	prompt.ObjectText = "Frozen Ice Hole (uses 1 🔥)"
	prompt.HoldDuration = 0.8
	prompt.MaxActivationDistance = Frost.Hole.PromptDistance
	prompt.RequiresLineOfSight = false
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.Parent = host
	prompt.Triggered:Connect(function(player)
		melt(player, spot :: BasePart)
	end)
end

-- Limandaki tezgâh: Fire in a Jar satın al
local function setupShop(point: Instance)
	if not point:IsA("BasePart") or point:FindFirstChild("BuyPrompt") then
		return
	end
	local price = Frost.FireJar.price
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "BuyPrompt"
	prompt.ActionText = "Buy ($" .. price .. ")"
	prompt.ObjectText = Frost.FireJar.name
	prompt.HoldDuration = 0.3
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.Parent = point
	prompt.Triggered:Connect(function(player)
		local data = DataService.Get(player)
		if not data then
			return
		end
		if jars(data) >= Frost.FireJar.max then
			DataService.Notify(player, "You can't carry more than " .. Frost.FireJar.max .. " jars!", RED)
			return
		end
		if data.money < price then
			DataService.Notify(player, "Not enough money! A Fire in a Jar costs $" .. price .. ".", RED)
			return
		end
		data.money -= price
		;(data :: any).fireJars = jars(data) + 1
		DataService.Push(player)
		DataService.Notify(player, "🔥 Bought a Fire in a Jar! (" .. jars(data) .. " total)", FIRE)
	end)
end

-- Adaya ilk geliş hediyesi
local function checkGift(player: Player)
	local data = DataService.Get(player)
	if not data or (data :: any).frostGift then
		return
	end
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root or not Frost.Contains(root.Position) then
		return
	end
	local n = Frost.FireJar.freeOnFirstVisit
	;(data :: any).frostGift = true
	;(data :: any).fireJars = math.min(jars(data) + n, Frost.FireJar.max)
	DataService.Push(player)
	DataService.Notify(player, "❄️ Welcome to Frostbite Fjord! Here are " .. n .. " free Fire in a Jar. Melt the ice holes on the islets!", ICE)
end

function FrostService.Init()
	for _, spot in CollectionService:GetTagged("FrostIceHole") do
		task.spawn(setupHole, spot)
	end
	CollectionService:GetInstanceAddedSignal("FrostIceHole"):Connect(function(spot)
		task.spawn(setupHole, spot)
	end)
	for _, p in CollectionService:GetTagged("FrostJarShop") do
		setupShop(p)
	end
	CollectionService:GetInstanceAddedSignal("FrostJarShop"):Connect(setupShop)

	task.spawn(function()
		while true do
			task.wait(2)
			for _, player in Players:GetPlayers() do
				checkGift(player)
			end
		end
	end)
end

return FrostService
