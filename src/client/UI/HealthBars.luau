--!nonstrict
-- Kafa üstü can barları: tüm oyuncu karakterleri (kendin dahil) + düşmanlar.
-- Düşman = CollectionService tag "Enemy" VEYA "EnemyType" attribute'u olan Model (ör. SkeletonPirate_L1).
--
-- Sadece savaşta görünür:
--   * Humanoid hasar alınca açılır (Health düşüşü; tüm client'lara zaten replicate olur)
--   * Model/Humanoid "InCombat" = true ya da "CombatUntil" ileride ise açık kalır (Shared/CombatState.Mark)
--   * Son hasar/savaştan HIDE_AFTER sn sonra yavaşça kapanır; ölünce kısa süre sonra kapanır.
-- Roblox'un varsayılan kafa üstü can göstergesi kapatılır (çift bar olmasın).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local CollectionService = game:GetService("CollectionService")

local CombatState = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CombatState"))

local player = Players.LocalPlayer

local HealthBars = {}

local HIDE_AFTER = 5 -- sn: son hasardan sonra açık kalma süresi
local DEATH_LINGER = 1.2 -- sn: ölünce bar bu kadar görünür kalır
local MAX_DISTANCE = 60
local ENEMY_TAG = "Enemy"

local C_GREEN = Color3.fromRGB(96, 222, 92)
local C_YELLOW = Color3.fromRGB(250, 206, 64)
local C_RED = Color3.fromRGB(232, 64, 52)
local C_TRAIL = Color3.fromRGB(255, 236, 196)
local C_BACK = Color3.fromRGB(24, 18, 16)
local C_EDGE = Color3.fromRGB(10, 7, 6)
local C_NAME_ENEMY = Color3.fromRGB(255, 228, 190)
local C_NAME_PLAYER = Color3.fromRGB(235, 245, 255)

local entries = {} -- [Model] = entry
local guiParent

local function healthColor(p: number): Color3
	if p > 0.5 then
		return C_YELLOW:Lerp(C_GREEN, (p - 0.5) / 0.5)
	end
	return C_RED:Lerp(C_YELLOW, p / 0.5)
end

local function corner(parent, r)
	local c = Instance.new("UICorner")
	c.CornerRadius = r or UDim.new(0.5, 0)
	c.Parent = parent
	return c
end

local function tween(obj, t, props, style)
	local tw = TweenService:Create(obj, TweenInfo.new(t, style or Enum.EasingStyle.Quad, Enum.EasingDirection.Out), props)
	tw:Play()
	return tw
end

local function buildGui(model: Model, head: BasePart, isEnemy: boolean, isSelf: boolean)
	local hum = model:FindFirstChildOfClass("Humanoid")
	local bb = Instance.new("BillboardGui")
	bb.Name = "HealthBar_" .. model.Name
	bb.Adornee = head
	bb.AlwaysOnTop = true
	bb.LightInfluence = 0
	bb.MaxDistance = MAX_DISTANCE
	bb.ResetOnSpawn = false
	bb.Enabled = false
	if isEnemy then
		bb.Size = UDim2.new(4.4, 0, 1.15, 0)
		bb.StudsOffsetWorldSpace = Vector3.new(0, 2.3, 0)
	else
		-- oyuncunun isim etiketi Roblox'un kendi nameplate'inde kalır; bar onun hemen üstünde
		bb.Size = UDim2.new(3.6, 0, 0.42, 0)
		bb.StudsOffsetWorldSpace = Vector3.new(0, isSelf and 2.0 or 2.55, 0)
	end

	local root = Instance.new("CanvasGroup")
	root.Name = "Root"
	root.Size = UDim2.fromScale(1, 1)
	root.BackgroundTransparency = 1
	root.GroupTransparency = 1
	root.Parent = bb

	local barTop = 0
	if isEnemy then
		local level = model:GetAttribute("Level")
		local display = (hum and hum.DisplayName ~= "" and hum.DisplayName) or model.Name
		local name = Instance.new("TextLabel")
		name.Name = "Name"
		name.BackgroundTransparency = 1
		name.Size = UDim2.fromScale(1, 0.5)
		name.Font = Enum.Font.FredokaOne
		name.TextScaled = true
		name.RichText = true
		name.TextColor3 = C_NAME_ENEMY
		name.TextStrokeColor3 = C_EDGE
		name.TextStrokeTransparency = 0.15
		if typeof(level) == "number" then
			name.Text = string.format('<font color="#FFC24A">Lv.%d</font>  %s', level, display)
		else
			name.Text = display
		end
		name.Parent = root
		barTop = 0.54
	end

	local back = Instance.new("Frame")
	back.Name = "Back"
	back.BackgroundColor3 = C_BACK
	back.BackgroundTransparency = 0.2
	back.BorderSizePixel = 0
	back.Position = UDim2.fromScale(0, barTop)
	back.Size = UDim2.fromScale(1, 1 - barTop)
	back.Parent = root
	corner(back)
	local st = Instance.new("UIStroke")
	st.Color = C_EDGE
	st.Thickness = 2
	st.Parent = back

	-- iç dolgu alanı (kenardan biraz içeride)
	local inner = Instance.new("Frame")
	inner.Name = "Inner"
	inner.BackgroundTransparency = 1
	inner.AnchorPoint = Vector2.new(0.5, 0.5)
	inner.Position = UDim2.fromScale(0.5, 0.5)
	inner.Size = UDim2.new(1, -4, 1, -4)
	inner.ClipsDescendants = false
	inner.Parent = back

	local trail = Instance.new("Frame")
	trail.Name = "Trail"
	trail.BackgroundColor3 = C_TRAIL
	trail.BorderSizePixel = 0
	trail.Size = UDim2.fromScale(1, 1)
	trail.Parent = inner
	corner(trail)

	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.BackgroundColor3 = C_GREEN
	fill.BorderSizePixel = 0
	fill.Size = UDim2.fromScale(1, 1)
	fill.Parent = inner
	corner(fill)
	local grad = Instance.new("UIGradient") -- üstte parlak, altta koyu: hafif "jöle" görünüm
	grad.Rotation = 90
	grad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
		ColorSequenceKeypoint.new(0.45, Color3.fromRGB(235, 235, 235)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(150, 150, 150)),
	})
	grad.Parent = fill

	local shine = Instance.new("Frame")
	shine.Name = "Shine"
	shine.BackgroundColor3 = Color3.new(1, 1, 1)
	shine.BackgroundTransparency = 0.72
	shine.BorderSizePixel = 0
	shine.AnchorPoint = Vector2.new(0.5, 0)
	shine.Position = UDim2.fromScale(0.5, 0.12)
	shine.Size = UDim2.fromScale(0.94, 0.26)
	shine.Parent = inner
	corner(shine)

	bb.Parent = guiParent
	return bb, root, fill, trail
end

local function setFraction(e, instant: boolean)
	local hum = e.hum
	local max = math.max(hum.MaxHealth, 1)
	local p = math.clamp(hum.Health / max, 0, 1)
	local prev = e.frac or p
	e.frac = p
	local size = UDim2.fromScale(p, 1)
	e.fill.Visible = p > 0.001
	if instant then
		e.fill.Size = size
		e.trail.Size = size
		e.fill.BackgroundColor3 = healthColor(p)
		return
	end
	tween(e.fill, 0.15, { Size = size, BackgroundColor3 = healthColor(p) })
	if p < prev then
		-- hasar izi: kısa bekleyip aşağı süzülür
		e.trailToken += 1
		local token = e.trailToken
		task.delay(0.45, function()
			if e.trailToken == token and e.trail.Parent then
				tween(e.trail, 0.45, { Size = size }, Enum.EasingStyle.Sine)
			end
		end)
	else
		e.trail.Size = size
	end
end

local function setShown(e, show: boolean)
	if e.shown == show then
		return
	end
	e.shown = show
	e.fadeToken += 1
	local token = e.fadeToken
	if show then
		e.bb.Enabled = true
		tween(e.root, 0.2, { GroupTransparency = 0 })
	else
		tween(e.root, 0.5, { GroupTransparency = 1 })
		task.delay(0.55, function()
			if e.fadeToken == token then
				e.bb.Enabled = false
			end
		end)
	end
end

local function remove(model)
	local e = entries[model]
	if not e then
		return
	end
	entries[model] = nil
	for _, c in e.conns or {} do
		c:Disconnect()
	end
	if e.bb then
		e.bb:Destroy()
	end
end

local function track(model: Model, isEnemy: boolean)
	if entries[model] then
		return
	end
	entries[model] = { pending = true }
	task.spawn(function()
		local hum = model:FindFirstChildOfClass("Humanoid") or model:WaitForChild("Humanoid", 10)
		local head = model:FindFirstChild("Head") or model:WaitForChild("Head", 10)
		if not hum or not head or not model.Parent or entries[model] == nil then
			entries[model] = nil
			return
		end
		-- varsayılan Roblox göstergesini kapat (sadece bu client'ta)
		hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
		if isEnemy then
			hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		end

		local isSelf = model == player.Character
		local bb, root, fill, trail = buildGui(model, head, isEnemy, isSelf)
		local e = {
			model = model,
			hum = hum,
			bb = bb,
			root = root,
			fill = fill,
			trail = trail,
			isEnemy = isEnemy,
			lastHit = -math.huge,
			diedAt = nil,
			shown = false,
			trailToken = 0,
			fadeToken = 0,
			conns = {},
		}
		entries[model] = e
		e.lastHealth = hum.Health
		setFraction(e, true)

		table.insert(e.conns, hum.HealthChanged:Connect(function(h)
			if h < (e.lastHealth or h) - 0.01 then
				e.lastHit = os.clock()
			end
			e.lastHealth = h
			setFraction(e, false)
		end))
		table.insert(e.conns, hum:GetPropertyChangedSignal("MaxHealth"):Connect(function()
			setFraction(e, false)
		end))
		table.insert(e.conns, hum.Died:Connect(function()
			e.diedAt = os.clock()
			e.lastHit = os.clock()
		end))
		table.insert(e.conns, model.AncestryChanged:Connect(function(_, parent)
			if not parent then
				remove(model)
			end
		end))
		table.insert(e.conns, head.AncestryChanged:Connect(function(_, parent)
			if not parent then
				remove(model)
			end
		end))
	end)
end

local function isEnemyModel(inst): boolean
	return inst:IsA("Model") and (CollectionService:HasTag(inst, ENEMY_TAG) or inst:GetAttribute("EnemyType") ~= nil)
end

local function shouldShow(e, now: number): boolean
	if e.diedAt then
		return now - e.diedAt < DEATH_LINGER
	end
	if e.hum.Health <= 0 then
		return false
	end
	if now - e.lastHit < HIDE_AFTER then
		return true
	end
	return CombatState.IsInCombat(e.model) or CombatState.IsInCombat(e.hum)
end

function HealthBars.Init()
	guiParent = player:WaitForChild("PlayerGui")

	-- oyuncular
	local function hookPlayer(p: Player)
		if p.Character then
			track(p.Character, false)
		end
		p.CharacterAdded:Connect(function(char)
			track(char, false)
		end)
		p.CharacterRemoving:Connect(remove)
	end
	for _, p in Players:GetPlayers() do
		hookPlayer(p)
	end
	Players.PlayerAdded:Connect(hookPlayer)

	-- düşmanlar: tag ile
	for _, m in CollectionService:GetTagged(ENEMY_TAG) do
		if m:IsA("Model") then
			track(m, true)
		end
	end
	CollectionService:GetInstanceAddedSignal(ENEMY_TAG):Connect(function(m)
		if m:IsA("Model") then
			track(m, true)
		end
	end)
	-- düşmanlar: EnemyType attribute ile (tag unutulsa da çalışsın)
	for _, d in workspace:GetDescendants() do
		if d:IsA("Model") and d:GetAttribute("EnemyType") ~= nil then
			track(d, true)
		end
	end
	workspace.DescendantAdded:Connect(function(d)
		if d:IsA("Model") and isEnemyModel(d) then
			track(d, true)
		end
	end)

	-- görünürlük kontrolü (10 Hz yeter)
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 0.1 then
			return
		end
		acc = 0
		local now = os.clock()
		for _, e in entries do
			if not e.pending and e.bb then
				setShown(e, shouldShow(e, now))
			end
		end
	end)
end

return HealthBars
