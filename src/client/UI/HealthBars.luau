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

-- dolgu rengi: yeşil -> sarı -> turuncu -> kırmızı (arada yumuşak geçiş)
local FILL = {
	{ 0.00, Color3.fromRGB(206, 52, 52) },
	{ 0.22, Color3.fromRGB(222, 76, 50) },
	{ 0.42, Color3.fromRGB(236, 142, 58) },
	{ 0.65, Color3.fromRGB(232, 200, 84) },
	{ 0.90, Color3.fromRGB(98, 200, 112) },
	{ 1.00, Color3.fromRGB(88, 196, 110) },
}
local C_CHIP = Color3.fromRGB(255, 240, 214) -- az önce kaybedilen can
local C_BACK = Color3.fromRGB(20, 19, 24)
local C_RIM = Color3.fromRGB(8, 8, 11)
local C_TRIM = Color3.fromRGB(92, 92, 104) -- oyuncu / iskelet çerçevesi
local C_GOLD = Color3.fromRGB(206, 164, 88) -- boss çerçevesi
local C_GOLD_DARK = Color3.fromRGB(122, 86, 40)
local C_NAME = Color3.fromRGB(240, 236, 226)
local C_NAME_BOSS = Color3.fromRGB(246, 222, 170)

local CHIP_DELAY = 0.45 -- sn: kaybedilen can bu kadar bekleyip süzülür
local LOW = 0.25 -- altında dolgu hafifçe nabız atar

local entries = {} -- [Model] = entry
local guiParent

local function healthColor(p: number): Color3
	for i = 2, #FILL do
		local a, b = FILL[i - 1], FILL[i]
		if p <= b[1] then
			return a[2]:Lerp(b[2], math.clamp((p - a[1]) / (b[1] - a[1]), 0, 1))
		end
	end
	return FILL[#FILL][2]
end

local function corner(parent, r)
	local c = Instance.new("UICorner")
	c.CornerRadius = r or UDim.new(0.5, 0)
	c.Parent = parent
	return c
end

-- Ölçüler stud cinsinden verilir (çizgi kalınlıkları da): bar uzaklaşınca her şey birlikte küçülür.
-- cx, cy: kutunun ortası, W x H: billboard'un ölçüsü
local function box(parent, name, color, W, H, cx, cy, w, h, z, r)
	local f = Instance.new("Frame")
	f.Name = name
	f.BackgroundColor3 = color
	f.BorderSizePixel = 0
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromScale(cx / W, cy / H)
	f.Size = UDim2.fromScale(w / W, h / H)
	f.ZIndex = z
	f.Parent = parent
	corner(f, r)
	return f
end

local function shade(parent, rotation, color, transparency)
	local g = Instance.new("UIGradient")
	g.Rotation = rotation
	if color then
		g.Color = color
	end
	if transparency then
		g.Transparency = transparency
	end
	g.Parent = parent
	return g
end

-- Dolgu kesilmez, saydamlıkla "doldurulur": yuvarlak uçlar her oranda düzgün kalır
local function setLevel(frame, grad, p: number)
	frame.Visible = p > 0.002
	if p >= 0.998 then
		grad.Transparency = NumberSequence.new(0)
	elseif p > 0.002 then
		local e = math.min(p + 0.006, 0.999)
		grad.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(math.min(p, e - 0.0005), 0),
			NumberSequenceKeypoint.new(e, 1),
			NumberSequenceKeypoint.new(1, 1),
		})
	end
end

local function tween(obj, t, props, style)
	local tw = TweenService:Create(obj, TweenInfo.new(t, style or Enum.EasingStyle.Quad, Enum.EasingDirection.Out), props)
	tw:Play()
	return tw
end

local function label(parent, text, color, W, H, cx, cy, w, h, z)
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.AnchorPoint = Vector2.new(0.5, 0.5)
	l.Position = UDim2.fromScale(cx / W, cy / H)
	l.Size = UDim2.fromScale(w / W, h / H)
	l.Font = Enum.Font.FredokaOne
	l.TextScaled = true
	l.Text = text
	l.TextColor3 = color
	l.TextStrokeColor3 = C_RIM
	l.TextStrokeTransparency = 0.35
	l.ZIndex = z
	l.Parent = parent
	return l
end

local function buildGui(model: Model, head: BasePart, isEnemy: boolean, isSelf: boolean)
	local hum = model:FindFirstChildOfClass("Humanoid")
	local boss = isEnemy and model:GetAttribute("Boss") == true
	local level = model:GetAttribute("Level")
	-- billboard ölçüsü (stud), bar ölçüsü ve yeri
	local W, H, bw, bh, cy
	if boss then
		W, H, bw, bh, cy = 12.4, 2.5, 9.6, 0.62, 1.78
	elseif isEnemy then
		W, H, bw, bh, cy = 4.8, 1.1, 3.7, 0.27, 0.84
	else
		W, H, bw, bh, cy = 3.7, 0.5, 3.3, 0.27, 0.25
	end

	local bb = Instance.new("BillboardGui")
	bb.Name = "HealthBar_" .. model.Name
	bb.Adornee = head
	bb.AlwaysOnTop = true
	bb.LightInfluence = 0
	bb.MaxDistance = if boss then 140 else MAX_DISTANCE
	bb.ResetOnSpawn = false
	bb.Enabled = false
	bb.Size = UDim2.fromScale(W, H)
	-- oyuncunun isim etiketi Roblox'un kendi nameplate'inde kalır; bar onun hemen üstünde
	bb.StudsOffsetWorldSpace = Vector3.new(0, if boss then 4.6 elseif isEnemy then 2.3 elseif isSelf then 2.0 else 2.55, 0)

	local root = Instance.new("CanvasGroup")
	root.Name = "Root"
	root.Size = UDim2.fromScale(1, 1)
	root.BackgroundTransparency = 1
	root.GroupTransparency = 1
	root.Parent = bb

	local cx = if isEnemy and not boss then W / 2 + 0.22 else W / 2
	local trim = if boss then 0.09 else 0.035
	local rim = if boss then 0.07 else 0.04

	-- çerçeve: dış koyu kenar > ince süs çizgisi > koyu yatak
	local outer = box(root, "Rim", C_RIM, W, H, cx, cy, bw + 2 * (trim + rim), bh + 2 * (trim + rim), 1)
	outer.BackgroundTransparency = 0.25
	local edge = box(root, "Trim", Color3.new(1, 1, 1), W, H, cx, cy, bw + 2 * trim, bh + 2 * trim, 2)
	if boss then
		shade(edge, 90, ColorSequence.new({
			ColorSequenceKeypoint.new(0, C_GOLD:Lerp(Color3.new(1, 1, 1), 0.35)),
			ColorSequenceKeypoint.new(0.5, C_GOLD),
			ColorSequenceKeypoint.new(1, C_GOLD_DARK),
		}))
	else
		shade(edge, 90, ColorSequence.new(C_TRIM, C_TRIM:Lerp(C_RIM, 0.6)))
	end
	local back = box(root, "Back", Color3.new(1, 1, 1), W, H, cx, cy, bw, bh, 3)
	shade(back, 90, ColorSequence.new(C_RIM, C_BACK:Lerp(Color3.new(1, 1, 1), 0.08))) -- üstte iç gölge

	local chip = box(root, "Chip", C_CHIP, W, H, cx, cy, bw, bh, 4)
	local chipG = shade(chip, 0)
	local fill = box(root, "Fill", FILL[#FILL][2], W, H, cx, cy, bw, bh, 5)
	local fillG = shade(fill, 0)

	-- hacim: altı hafif koyu, üstte ince parlaklık (tüm cam boyunca)
	local low = box(root, "Shade", Color3.new(0, 0, 0), W, H, cx, cy, bw, bh, 6)
	shade(low, 90, nil, NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.45, 1), NumberSequenceKeypoint.new(1, 0.62) }))
	local gloss = box(root, "Gloss", Color3.new(1, 1, 1), W, H, cx, cy - bh * 0.24, bw - bh * 0.5, bh * 0.28, 7)
	shade(gloss, 90, nil, NumberSequence.new(0.68, 0.94))

	if boss then
		-- çeyrek çizgileri
		for _, q in { 0.25, 0.5, 0.75 } do
			local t = box(root, "Tick", C_RIM, W, H, cx - bw / 2 + bw * q, cy, 0.05, bh, 8, UDim.new(0, 0))
			t.BackgroundTransparency = 0.5
		end
		-- iki uçta altın baklava
		for _, sx in { -1, 1 } do
			local x = cx + sx * (bw / 2 + 0.1)
			for i, d in { { C_RIM, 0.74 }, { C_GOLD, 0.6 }, { C_BACK, 0.36 }, { C_GOLD, 0.16 } } do
				if sx == -1 and i > 2 then
					break -- solda madalyon var
				end
				box(root, "Gem", d[1], W, H, x, cy, d[2], d[2], 9 + i, UDim.new(0.08, 0)).Rotation = 45
			end
		end
		-- solda kuru kafa madalyonu
		local mx = cx - bw / 2 - 0.12
		box(root, "Medal", C_RIM, W, H, mx, cy, 1.42, 1.42, 14)
		local ring = box(root, "Medal", Color3.new(1, 1, 1), W, H, mx, cy, 1.28, 1.28, 15)
		shade(ring, 60, ColorSequence.new(C_GOLD:Lerp(Color3.new(1, 1, 1), 0.35), C_GOLD_DARK))
		box(root, "Medal", C_BACK, W, H, mx, cy, 1.06, 1.06, 16)
		label(root, "💀", Color3.new(1, 1, 1), W, H, mx, cy, 0.8, 0.8, 17).TextStrokeTransparency = 1
	end

	if isEnemy then
		local display = (hum and hum.DisplayName ~= "" and hum.DisplayName) or model.Name
		if boss then
			local name = label(root, display, C_NAME_BOSS, W, H, cx, 0.72, 9.4, 0.98, 10)
			if typeof(level) == "number" then
				name.RichText = true
				name.Text = string.format('%s  <font color="#CEA458">Lv.%d</font>', display, level)
			end
		else
			label(root, display, C_NAME, W, H, cx, 0.36, bw, 0.46, 10)
			if typeof(level) == "number" then
				-- seviye: barın solunda küçük rozet
				local mx = cx - bw / 2 - 0.1
				box(root, "Badge", C_RIM, W, H, mx, cy - 0.04, 0.6, 0.6, 14, UDim.new(0.5, 0)).BackgroundTransparency = 0.1
				box(root, "Badge", C_TRIM, W, H, mx, cy - 0.04, 0.52, 0.52, 15)
				box(root, "Badge", C_BACK, W, H, mx, cy - 0.04, 0.45, 0.45, 16)
				label(root, tostring(level), C_GOLD, W, H, mx, cy - 0.04, 0.4, 0.36, 17)
			end
		end
	end

	bb.Parent = guiParent
	return bb, root, fill, fillG, chip, chipG
end

local function draw(e)
	setLevel(e.fill, e.fillG, e.cur)
	setLevel(e.chip, e.chipG, e.chipP)
	e.fill.BackgroundColor3 = healthColor(e.cur)
end

local function setFraction(e, instant: boolean)
	local hum = e.hum
	local p = math.clamp(hum.Health / math.max(hum.MaxHealth, 1), 0, 1)
	if instant then
		e.frac, e.cur, e.chipP = p, p, p
		draw(e)
		return
	end
	if p < e.frac then
		e.chipAt = os.clock() + CHIP_DELAY
	end
	e.frac = p
	e.moving = true
end

-- her karede sadece değişen / düşük canlı barlar
local function animate(e, dt: number, now: number)
	if e.moving then
		e.cur += (e.frac - e.cur) * (1 - math.exp(-dt * 16))
		if math.abs(e.cur - e.frac) < 0.002 then
			e.cur = e.frac
		end
		if e.chipP <= e.cur then
			e.chipP = e.cur
		elseif now >= e.chipAt then
			e.chipP = math.max(e.cur, e.chipP - dt * math.max(0.12, (e.chipP - e.cur) * 5))
		end
		if e.cur == e.frac and e.chipP == e.cur then
			e.moving = false
		end
		draw(e)
	end
	if e.shown and e.cur > 0 and e.cur < LOW then
		e.fill.BackgroundColor3 = healthColor(e.cur):Lerp(Color3.fromRGB(255, 170, 140), 0.18 + 0.18 * math.sin(now * 6))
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
		local bb, root, fill, fillG, chip, chipG = buildGui(model, head, isEnemy, isSelf)
		local e = {
			model = model,
			hum = hum,
			bb = bb,
			root = root,
			fill = fill,
			fillG = fillG,
			chip = chip,
			chipG = chipG,
			chipAt = 0,
			moving = false,
			isEnemy = isEnemy,
			lastHit = -math.huge,
			diedAt = nil,
			shown = false,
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
		local now = os.clock()
		for _, e in entries do
			if not e.pending and e.bb and e.bb.Enabled then
				animate(e, dt, now)
			end
		end
		acc += dt
		if acc < 0.1 then
			return
		end
		acc = 0
		for _, e in entries do
			if not e.pending and e.bb then
				setShown(e, shouldShow(e, now))
			end
		end
	end)
end

return HealthBars
