--!nonstrict
-- Boss sandığı açılışı (sadece açan oyuncu görür): TIK - TIK - TIK - PATLAMA.
--   1. "Open" -> kamera sandığın önüne yaklaşır, karakter gizlenir
--   2. Her tıkta (fare / dokunma / E / Space) sandık daha sert zıplayıp titrer, kapak aralanır, içinden ışık sızar
--   3. Son tıkta kapak savrulur, nadirliğin renginde ışık fışkırır (Config/Chests: renk, güç, süre, sarsıntı)
--   4. Sandığın adı çıkar (ödül henüz yok: "Loot coming soon"), sandık kaybolur
--   Sandığı sadece sahibi açabilir ("OwnerId"): başkasının sandığında "Open" yazısı gizlenir.
--   Dokunulmazsa IDLE sn sonra kendiliğinden devam eder.
-- Server: Combat/BossLoot. Ortak parçalar (ışık huzmeleri, TAP yazısı...): Effects/LootReveal -> Kit
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = Shared:WaitForChild("Config")
local Chests = require(Config:WaitForChild("Chests"))
local Audio = require(Config:WaitForChild("Audio"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local Kit = require(script.Parent:WaitForChild("LootReveal")).Kit
local ChestAura = require(script.Parent:WaitForChild("ChestAura"))

local BossChestReveal = {}

local IDLE = 6
local CLICK_TIME = 0.38
local OPEN_ANGLE = math.rad(105)

local function fxPart(parent, shape, color)
	local p = Instance.new("Part")
	p.Shape = shape
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Material = Enum.Material.Neon
	p.Color = color
	p.Transparency = 1
	p.Size = Vector3.one * 0.1
	p.Parent = parent
	return p
end

-- Yukarı fışkıran ışık parçacıkları (yıldız değil: ince kıvılcım çizgileri)
local function fountain(parent, color, power)
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/fire_sparks_main.dds"
	e.Color = ColorSequence.new(Color3.new(1, 1, 1), color)
	e.LightEmission = 1
	e.LightInfluence = 0
	e.Brightness = 3
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.7 + power * 0.4), NumberSequenceKeypoint.new(1, 0) })
	e.Lifetime = NumberRange.new(0.7, 1.3)
	e.Speed = NumberRange.new(14 + power * 6, 24 + power * 12)
	e.SpreadAngle = Vector2.new(24, 24)
	e.Acceleration = Vector3.new(0, -26, 0)
	e.EmissionDirection = Enum.NormalId.Top
	e.Rate = 0
	e.Parent = parent
	return e
end

-- Sandığın önünde, duvarın içinde kalmayan bir kamera yeri
local function cameraSpot(pivot: CFrame, center: Vector3, model: Model, k: number): CFrame
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local skip = { model, Workspace:FindFirstChild("Enemies") }
	for _, c in CollectionService:GetTagged("BossChest") do
		table.insert(skip, c)
	end
	for _, p in Players:GetPlayers() do
		table.insert(skip, p.Character)
	end
	params.FilterDescendantsInstances = skip
	local best, bestD
	for _, deg in { 22, -22, 50, -50, 0, 80, -80 } do
		local dir = (pivot.Rotation * CFrame.Angles(0, math.rad(deg), 0)).LookVector
		local off = (dir * 11 + Vector3.new(0, 5, 0)) * k
		local hit = Workspace:Raycast(center, off * 1.1, params)
		local d = if hit then hit.Distance / 1.1 else off.Magnitude
		if not bestD or d > bestD + 0.1 then
			best, bestD = center + off.Unit * math.max(d, 5 * k), d
		end
		if not hit then
			break
		end
	end
	return CFrame.lookAt(best, center + Vector3.new(0, 0.9 * k, 0))
end

local function title(g, R)
	local box = Instance.new("Frame")
	box.AnchorPoint = Vector2.new(0.5, 0.5)
	box.Position = UDim2.new(0.5, 0, 0.16, 100)
	box.Size = UDim2.new(0.9, 0, 0, 110)
	box.BackgroundTransparency = 1
	box.ZIndex = 10
	local sc = Instance.new("UIScale")
	sc.Scale = 0
	sc.Parent = box
	for i, d in { { string.upper(R.name), 62, 54, R.color }, { "Loot coming soon", 28, 24, Color3.new(1, 1, 1) } } do
		local l = Instance.new("TextLabel")
		l.Size = UDim2.new(1, 0, 0, d[2])
		l.Position = UDim2.fromOffset(0, if i == 1 then 0 else 70)
		l.BackgroundTransparency = 1
		l.Font = Enum.Font.FredokaOne
		l.TextScaled = true
		l.Text = d[1]
		l.TextColor3 = d[4]
		l.ZIndex = 10
		local lim = Instance.new("UITextSizeConstraint")
		lim.MaxTextSize = d[3]
		lim.Parent = l
		local st = Instance.new("UIStroke")
		st.Thickness = 3
		st.Color = Color3.fromRGB(20, 22, 30)
		st.Parent = l
		l.Parent = box
	end
	box.Parent = g
	TweenService:Create(sc, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
end

-- cleanup: hata olsa da çağrılacak işler (Init)
local function run(model: Model, rarity: string, cleanup)
	local R = Chests.Rarities[rarity]
	local base, lid = model:WaitForChild("Base", 5), model:WaitForChild("Lid", 5)
	local hinge = model:GetAttribute("Hinge")
	if not R or not base or not lid or typeof(hinge) ~= "CFrame" then
		return
	end
	local prompt = model:FindFirstChildWhichIsA("ProximityPrompt", true)
	if prompt then
		prompt.Enabled = false -- bu oyuncu bir daha açamaz
	end

	local pivot = model:GetPivot()
	local baseRel, lidRel = pivot:ToObjectSpace(base.CFrame), pivot:ToObjectSpace(lid.CFrame)
	local box, size = model:GetBoundingBox()
	local center = box.Position
	local cam = Workspace.CurrentCamera
	local startCf, oldFov = cam.CFrame, cam.FieldOfView
	local K = math.max(1, size.X / 5.3) -- büyük sandıkta kamera uzaklaşır, efektler büyür
	local camCf = cameraSpot(pivot, center, model, K)
	local tag = model:FindFirstChild("OwnerTag", true)
	if tag then
		tag.Enabled = false
	end

	player:SetAttribute("InCutscene", true)
	Kit.lockCharacter(true)
	cam.CameraType = Enum.CameraType.Scriptable
	table.insert(cleanup, function()
		cam.CameraType = Enum.CameraType.Custom
		cam.FieldOfView = oldFov
		Kit.lockCharacter(false)
		player:SetAttribute("InCutscene", false)
	end)

	local fx = Kit.makeFx(center, R.color, R.power > 1)
	fx.sparks.Enabled = false
	for _, b in fx.beams do
		b.part.Color = R.color
	end
	local g, flash, vig = Kit.makeGui()
	vig.Color = R.color
	table.insert(cleanup, function()
		g:Destroy()
		fx.folder:Destroy()
	end)
	local mouth = pivot * CFrame.new(0, hinge.Y, 0)
	fx.core.CFrame = CFrame.new(mouth.Position)
	local sparks = fountain(fx.core, R.color, R.power)
	local inner = fxPart(fx.folder, Enum.PartType.Block, R.color)
	inner.Size = Vector3.new(size.X * 0.72, 0.3, size.Z * 0.6)
	local column = fxPart(fx.folder, Enum.PartType.Cylinder, R.color)
	local ring = fxPart(fx.folder, Enum.PartType.Cylinder, R.color)

	-- her kare: sandık pozu + ışık + kamera (aşağıdaki değişkenlerden)
	local lift, tremble, lidAngle, glow, shake, spin = 0, 0, 0, 0, 0, 0
	local camBlend = 0
	local fade = 0
	local t = 0
	local conn = RunService.RenderStepped:Connect(function(dt)
		t += dt
		if not model.Parent then
			return
		end
		local wob = CFrame.Angles(math.sin(t * 53) * tremble, math.sin(t * 41) * tremble * 0.6, math.sin(t * 61) * tremble)
		local pv = pivot * CFrame.new(0, lift * K, 0) * wob
		base.CFrame = pv * baseRel
		lid.CFrame = pv * hinge * CFrame.Angles(lidAngle, 0, 0) * hinge:Inverse() * lidRel
		inner.CFrame = pv * CFrame.new(0, hinge.Y - 0.35, 0)
		inner.Transparency = 1 - math.clamp(glow * 2, 0, 0.95)
		fx.center = (pv * CFrame.new(0, hinge.Y, 0)).Position
		spin += dt * 0.9
		Kit.updateBeams(fx, glow, spin, K)
		vig.Transparency = 1 - math.clamp(glow, 0, 1) * 0.4
		base.LocalTransparencyModifier = fade
		lid.LocalTransparencyModifier = fade
		shake = math.max(0, shake - shake * dt * 4)
		local s = CFrame.new((math.random() - 0.5) * shake, (math.random() - 0.5) * shake, 0) * CFrame.Angles(0, 0, (math.random() - 0.5) * shake * 0.06)
		cam.CFrame = startCf:Lerp(camCf, camBlend) * s
	end)
	local clicks = 0
	local tapConn = UserInputService.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
			or input.KeyCode == Enum.KeyCode.E or input.KeyCode == Enum.KeyCode.Space or input.KeyCode == Enum.KeyCode.ButtonA then
			clicks += 1
		end
	end)
	table.insert(cleanup, function()
		conn:Disconnect()
		tapConn:Disconnect()
	end)
	-- 0 -> 1 ilerleyen küçük animasyon
	local function animate(dur, fn)
		local t0 = os.clock()
		repeat
			local u = math.clamp((os.clock() - t0) / dur, 0, 1)
			fn(u)
			RunService.RenderStepped:Wait()
		until u >= 1
	end
	local function waitClick(timeout)
		local t0 = os.clock()
		while clicks <= 0 and os.clock() - t0 < timeout do
			task.wait()
		end
		clicks = math.max(0, clicks - 1)
	end

	Kit.play(Audio.Whoosh, 0.6, 1.1)
	animate(0.4, function(u)
		camBlend = 1 - (1 - u) ^ 3
		cam.FieldOfView = oldFov - 12 * camBlend
	end)
	clicks = 0
	local hint, stopHint = Kit.makeTapHint(g)

	-- TIK, TIK, TIK: her biri daha sert
	for i = 1, Chests.Clicks do
		waitClick(IDLE)
		clicks = math.min(clicks, 1) -- en fazla bir tık sıraya girer
		local k = i / Chests.Clicks
		if i == Chests.Clicks then
			stopHint()
			hint:Destroy()
		end
		Kit.play(Audio.ChestShake, 0.5 + k * 0.3, 1 + k * 0.4)
		Kit.play(Audio.RewardPop, 0.5, 0.7 + k * 0.4)
		sparks:Emit(math.floor(6 + 14 * k * R.power))
		shake = math.max(shake, 0.1 + 0.2 * k)
		cam.FieldOfView = oldFov - 12 - 3 * i
		animate(CLICK_TIME, function(u)
			local pop = math.sin(math.pi * u)
			lift = pop * (0.35 + 0.75 * k)
			tremble = (1 - u) * (0.04 + 0.09 * k)
			lidAngle = pop * math.rad(8 + 16 * k)
			glow = math.max(pop * (0.15 + 0.35 * k) * R.power, 0.06 * i)
		end)
		Kit.play(Audio.ShipHit, 0.12 + 0.12 * k, 1.6 - 0.3 * k)
	end

	-- kısa gerilim, sonra kapak savrulur
	animate(0.3, function(u)
		tremble = 0.03 + u * 0.07
		glow = 0.2 + u * 0.2
		lidAngle = u * math.rad(8)
	end)
	tremble = 0
	local big = R.power > 1
	Kit.play(Audio.ChestOpen, 0.85, 1.1)
	Kit.play(if big then Audio.ChestFanfareBig else Audio.ChestFanfare, 0.55)
	if big then
		Kit.play(Audio.ShipBlastLayer, 0.35, 1.2)
	end
	flash.BackgroundColor3 = R.color:Lerp(Color3.new(1, 1, 1), 0.5)
	flash.BackgroundTransparency = 0.45 - 0.15 * R.power
	TweenService:Create(flash, TweenInfo.new(0.45), { BackgroundTransparency = 1 }):Play()
	shake = R.shake * 2
	sparks:Emit(math.floor(60 * R.power))
	sparks.Rate = 55 * R.power
	title(g, R)
	-- yerde genişleyen halka
	local ground = CFrame.new(pivot.Position + Vector3.new(0, 0.15, 0)) * CFrame.Angles(0, 0, math.pi / 2)
	ring.CFrame = ground
	ring.Size = Vector3.new(0.12, 3 * K, 3 * K)
	ring.Transparency = 0.65
	TweenService:Create(ring, TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.new(0.12, (16 + 14 * R.power) * K, (16 + 14 * R.power) * K), Transparency = 1 }):Play()

	local height = 22 + 22 * R.power
	clicks = 0
	local t0 = os.clock()
	while true do
		local e = os.clock() - t0
		-- kapak: hızlı savrul, hafif geri sek
		local u = math.clamp(e / 0.4, 0, 1)
		lidAngle = math.rad(8) + (OPEN_ANGLE - math.rad(8)) * (1 + 2.2 * (u - 1) ^ 3 + 1.2 * (u - 1) ^ 2)
		lift = math.sin(math.pi * math.clamp(e / 0.35, 0, 1)) * 0.5 * R.power
		-- ışık: patlar, sonra süre boyunca nabız gibi atıp söner
		local left = math.clamp((R.burst - e) / 0.5, 0, 1)
		glow = (0.5 + 0.5 * math.exp(-e * 4) + math.sin(e * 14) * 0.05) * math.min(R.power, 1.25) * left
		local w = (1.1 + R.power * 0.9 + math.sin(e * 18) * 0.15) * K * math.min(1, e / 0.12)
		local h = height * math.min(1, e / 0.2)
		column.Size = Vector3.new(math.max(h, 0.1), math.max(w, 0.1), math.max(w, 0.1))
		column.CFrame = CFrame.new(mouth.Position + Vector3.new(0, h / 2, 0)) * CFrame.Angles(0, 0, math.pi / 2)
		column.Transparency = 1 - 0.35 * left
		cam.FieldOfView = oldFov - 21 + 17 * (1 - (1 - math.min(1, e / 0.3)) ^ 3) -- patlamada geri açıl: kapak ve ışık sığsın
		if e > R.burst - 0.5 then
			sparks.Rate = 0
		end
		if e >= R.burst or (e > 1.1 and clicks > 0) then
			break
		end
		RunService.RenderStepped:Wait()
	end

	-- kapanış: sandık solar, kamera geri döner
	sparks.Rate = 0
	local g0, c0 = glow, column.Transparency
	animate(0.45, function(u)
		fade = u
		glow = g0 * (1 - u)
		column.Transparency = c0 + (1 - c0) * u
		camBlend = 1 - u * u * (3 - 2 * u)
		cam.FieldOfView = oldFov - 4 * (1 - u)
	end)
	-- sandık kayboldu ("BossChestDone" gelince server da siler)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.LocalTransparencyModifier = 1
			d.CanCollide = false
		elseif d:IsA("Light") then
			d.Enabled = false
		end
	end
end

-- Başkasının sandığı: "Open" yazısını bu oyuncuda kapat (server da zaten reddeder)
local function watchChest(chest)
	task.spawn(ChestAura.attach, chest)
	if chest:GetAttribute("OwnerId") == player.UserId then
		return
	end
	local function hide(d)
		if d:IsA("ProximityPrompt") then
			d.Enabled = false
		end
	end
	for _, d in chest:GetDescendants() do
		hide(d)
	end
	chest.DescendantAdded:Connect(hide)
end

function BossChestReveal.Init()
	for _, c in CollectionService:GetTagged("BossChest") do
		watchChest(c)
	end
	CollectionService:GetInstanceAddedSignal("BossChest"):Connect(watchChest)
	Remotes.Event("BossChestOpen").OnClientEvent:Connect(function(model, rarity)
		local cleanup = {}
		if model then
			local ok, err = pcall(run, model, rarity, cleanup)
			if not ok then
				warn("[BossChestReveal]", err)
			end
		end
		for i = #cleanup, 1, -1 do
			pcall(cleanup[i])
		end
		player:SetAttribute("InCutscene", false)
		Remotes.Event("BossChestDone"):FireServer()
	end)
end

return BossChestReveal
