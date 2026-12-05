--!nonstrict
-- Kılıç (client):
--   * Kılıç elindeyken (Equipped == "Sword") sol tık / F / gamepad R2 / sağ alttaki ⚔ Attack butonu = savur
--     (buton Bataklıkta kılıçsız da görünür; basınca en iyi kılıç ele alınır)
--   * 3 vuruşluk kombo (sağdan sola kesme -> soldan sağa ters kesme -> öne saplama), 1.2 sn içinde tıklanmazsa başa döner.
--     Kodla: R15 bel / omuz / dirsek / bilek / sol omuz / boyun Motor6D.Transform; bacaklar serbest, oyuncu hiç
--     sabitlenmez (koşar, yana kaçar, zıplar). Toparlanma zıplama / koşu / eşya değiştirmeyle anında iptal olur.
--     Herkesin savuruşu her client'ta oynatılır (server "SwordSwing" yayını), kendi savuruşun gecikmesiz hemen oynar.
--   * Namlu izi (Trail), "vuuş" sesi, vuruşta kıvılcım + kemik kırıntısı + hasar sayısı + beyaz parlama.
-- Hasara server karar verir: server/Combat/SwordService.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Debris = game:GetService("Debris")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))
local Swords = require(Shared:WaitForChild("Config"):WaitForChild("Swords"))
local SwampCfg = require(Shared:WaitForChild("Config"):WaitForChild("Swamp"))
local MovementCfg = require(Shared:WaitForChild("Config"):WaitForChild("Movement"))

local player = Players.LocalPlayer

local SwordController = {}

local rad = math.rad
local I = CFrame.identity
local YXZ = CFrame.fromEulerAnglesYXZ

---------------------------------------------------------------------------------------------
-- 3 VURUŞLUK KOMBO (R15, kodla)
-- Her vuruş: gerilme (ANTIC) -> çok hızlı savurma (SNAP, Quint Out) -> kısa toparlanma (FOLLOW) -> dinlenmeye dönüş (RECOVER).
-- Eklemler Motor6D.Transform ile, yürüme animasyonunun üstüne oynatılır (bacaklar tamamen serbest).
-- Sağ kolun yürüme sallanması vuruş sırasında bastırılır. Bitince eklemler dinlenme pozuna yumuşakça (Quad) döner.
-- Kafa (Neck) belin ters yönüne döner: bakış hep önde kalır.
--
-- Poz sayıları derece:
--   RS = sağ omuz {x öne kaldır, y yatay (+ sola / - sağa), z dışa aç}   (YXZ sırası: önce kaldır, sonra yatay çevir)
--   RE = sağ dirsek bükülmesi, RW = sağ bilek {x (- namluyu öne yatırır), y, z (namluyu yana yatırır)}
--   W  = bel {x (- öne eğil), y (+ gövde sola döner)}
--   LS = sol omuz {x öne kaldır, y, z (- dışa aç)}
local ANTIC, SNAP, FOLLOW, RECOVER = 0.06, 0.12, 0.12, 0.2
local CANCEL_BLEND = 0.07

local REST = { RS = { 0, 0, 0 }, RE = 0, RW = { 0, 0, 0 }, W = { 0, 0 }, LS = { 0, 0, 0 } }

local HITS = {
	[1] = { -- sağdan sola yatay kesme (hafif çapraz: sağ yukarıdan sol aşağıya)
		antic = { RS = { 88, -100, 0 }, RE = 40, RW = { -95, 0, -10 }, W = { 4, -34 }, LS = { 35, 25, -5 } },
		snap = { RS = { 82, 50, 0 }, RE = 8, RW = { -88, 0, 12 }, W = { -6, 34 }, LS = { 15, 0, -45 } },
		follow = { RS = { 72, 68, 0 }, RE = 22, RW = { -78, 0, 15 }, W = { -4, 40 }, LS = { 10, -5, -40 } },
	},
	[2] = { -- soldan sağa ters kesme (1. vuruşun bittiği sol pozdan kesintisiz)
		antic = { RS = { 88, 80, 0 }, RE = 55, RW = { -80, 0, 25 }, W = { 2, 44 }, LS = { 10, -5, -48 } },
		snap = { RS = { 92, -62, 8 }, RE = 6, RW = { -90, 0, -18 }, W = { -6, -34 }, LS = { 42, 20, 0 } },
		follow = { RS = { 82, -80, 10 }, RE = 20, RW = { -76, 0, -20 }, W = { -3, -40 }, LS = { 38, 25, 0 } },
	},
	[3] = { -- öne düz saplama: dirsek geri, uç öne hizalı -> gövde öne, kol dümdüz
		antic = { RS = { -25, 8, 6 }, RE = 105, RW = { -72, 0, 0 }, W = { 6, -22 }, LS = { 30, 10, -10 } },
		snap = { RS = { 90, 6, 0 }, RE = 0, RW = { -90, 0, 0 }, W = { -16, 10 }, LS = { -40, 0, -22 } },
		follow = { RS = { 86, 6, 0 }, RE = 6, RW = { -88, 0, 0 }, W = { -12, 8 }, LS = { -32, 0, -18 } },
	},
}

local active = {} -- [character] = durum
local lastSwing = -math.huge
local lastCombo = 0
local queued = nil -- erken basılan tık (tampon)
local attackGui

local function outQuad(x)
	return 1 - (1 - x) * (1 - x)
end
local function outQuint(x)
	return 1 - (1 - x) ^ 5
end
local function inOutQuad(x)
	return if x < 0.5 then 2 * x * x else 1 - (-2 * x + 2) ^ 2 / 2
end

local function copyPose(p)
	return {
		RS = { p.RS[1], p.RS[2], p.RS[3] },
		RE = p.RE,
		RW = { p.RW[1], p.RW[2], p.RW[3] },
		W = { p.W[1], p.W[2] },
		LS = { p.LS[1], p.LS[2], p.LS[3] },
	}
end

local function lerp3(a, b, f)
	return { a[1] + (b[1] - a[1]) * f, a[2] + (b[2] - a[2]) * f, a[3] + (b[3] - a[3]) * f }
end

local function lerpPose(a, b, f)
	return {
		RS = lerp3(a.RS, b.RS, f),
		RE = a.RE + (b.RE - a.RE) * f,
		RW = lerp3(a.RW, b.RW, f),
		W = { a.W[1] + (b.W[1] - a.W[1]) * f, a.W[2] + (b.W[2] - a.W[2]) * f },
		LS = lerp3(a.LS, b.LS, f),
	}
end

local function findMotors(char)
	local function m(partName, motorName)
		local p = char:FindFirstChild(partName)
		local mo = p and p:FindFirstChild(motorName)
		-- Not: bu oyunda karakter eklemleri AnimationConstraint (Roblox'un yeni eklem sistemi); ikisinde de Transform var
		return if mo and (mo:IsA("Motor6D") or mo:IsA("AnimationConstraint")) then mo else nil
	end
	return {
		RS = m("RightUpperArm", "RightShoulder"),
		RE = m("RightLowerArm", "RightElbow"),
		RW = m("RightHand", "RightWrist"),
		W = m("UpperTorso", "Waist"),
		LS = m("LeftUpperArm", "LeftShoulder"),
		N = m("Head", "Neck"),
	}
end

local function trailOf(char)
	local sword = char:FindFirstChild("Sword")
	local h = sword and sword.PrimaryPart
	return h and h:FindFirstChild("SwingTrail")
end

local function sound(parent: Instance, id: string, volume: number, speed: number)
	local s = Instance.new("Sound")
	s.SoundId = id
	s.Volume = volume
	s.PlaybackSpeed = speed
	s.RollOffMinDistance = 10
	s.RollOffMaxDistance = 90
	s.Parent = parent
	s:Play()
	Debris:AddItem(s, 3)
end

-- pozu eklemlere uygula. Not: bu oyunda karakter eklemleri AnimationConstraint (C0/C1 yok / salt okunur),
-- bu yüzden Transform kullanılır: Stepped'de (animasyondan sonra) yürüme animasyonunun üstüne eklenir.
-- Sağ kol (omuz/dirsek/bilek) vuruş boyunca animasyondan bağımsızdır (armHold), bel / sol kol / boyun eklenir.
local function applyPose(st, pose, armHold)
	local m = st.motors
	st.written = st.written or {}
	st.base = st.base or {}
	local function set(key, cf, override)
		local motor = m[key]
		if not motor then
			return
		end
		-- animasyon bu kare yazmadıysa (Transform hâlâ bizim değerimiz) önceki tabanı kullan, birikmesin
		local tr = motor.Transform
		local base = if st.written[key] and tr == st.written[key] then (st.base[key] or I) else tr
		st.base[key] = base
		local out = if override then base:Lerp(I, armHold) * cf else base * cf
		motor.Transform = out
		st.written[key] = out
	end
	set("RS", YXZ(rad(pose.RS[1]), rad(pose.RS[2]), rad(pose.RS[3])), true)
	set("RE", CFrame.Angles(rad(pose.RE), 0, 0), true)
	set("RW", CFrame.Angles(rad(pose.RW[1]), rad(pose.RW[2]), rad(pose.RW[3])), true)
	set("W", YXZ(rad(pose.W[1]), rad(pose.W[2]), 0))
	set("LS", YXZ(rad(pose.LS[1]), rad(pose.LS[2]), rad(pose.LS[3])))
	-- kafa telafisi: belin tersine döner, öne/hedefe bakmaya devam eder
	set("N", YXZ(rad(-pose.W[1] * 0.6), rad(-pose.W[2] * 0.75), 0))
end

local function restore(st)
	-- animasyon bir sonraki karede Transform'u kendisi yazar; yazmayan eklemleri sıfırla
	for key, motor in st.motors do
		if motor and st.written and motor.Transform == st.written[key] then
			motor.Transform = st.base and st.base[key] or I
		end
	end
end

local function setTrail(st, on)
	local trail = trailOf(st.char)
	if trail then
		trail.Enabled = on
	end
end

local function playSwing(char: Model, combo: number)
	if not char then
		return
	end
	local hit = HITS[combo] or HITS[1]
	local prev = active[char]
	local motors = prev and prev.motors or findMotors(char)
	if not motors.RS then
		return
	end
	local st = {
		char = char,
		motors = motors,
		hit = hit,
		combo = combo,
		start = os.clock(),
		from = prev and prev.cur and copyPose(prev.cur) or copyPose(REST), -- kesintisiz: bulunduğu pozdan başlar
		written = prev and prev.written,
		base = prev and prev.base,
	}
	st.cur = copyPose(st.from)
	active[char] = st
	local root = char:FindFirstChild("HumanoidRootPart")
	task.delay(ANTIC, function()
		if active[char] == st then
			setTrail(st, true)
			if root then
				sound(root, Swords.Sounds.Swing, 0.6, (combo == 3 and 0.85 or 1) + math.random() * 0.12)
			end
		end
	end)
end

-- toparlanmayı anında bitir (zıplama, koşu, eşya değiştirme)
local function cancelRecovery(char)
	local st = active[char]
	if not st or st.cancelled then
		return
	end
	local el = os.clock() - st.start
	if el < ANTIC + SNAP then
		return -- savurma anı iptal edilmez (kısa zaten)
	end
	st.cancelled = os.clock()
	st.cancelFrom = copyPose(st.cur)
	setTrail(st, false)
end

local function onStepped()
	local now = os.clock()
	for char, st in active do
		if not char.Parent then
			active[char] = nil
			continue
		end
		local el = now - st.start
		local h = st.hit
		local pose, armHold
		if st.cancelled then
			local f = math.clamp((now - st.cancelled) / CANCEL_BLEND, 0, 1)
			pose = lerpPose(st.cancelFrom, REST, outQuad(f))
			armHold = 1 - f
			if f >= 1 then
				pose = nil
			end
		elseif el < ANTIC then
			pose = lerpPose(st.from, h.antic, outQuad(el / ANTIC))
			armHold = 1
		elseif el < ANTIC + SNAP then
			pose = lerpPose(h.antic, h.snap, outQuint((el - ANTIC) / SNAP))
			armHold = 1
		elseif el < ANTIC + SNAP + FOLLOW then
			if st.trailOn ~= false and el > ANTIC + SNAP + 0.03 then
				st.trailOn = false
				setTrail(st, false)
			end
			pose = lerpPose(h.snap, h.follow, outQuad((el - ANTIC - SNAP) / FOLLOW))
			armHold = 1
		elseif el < ANTIC + SNAP + FOLLOW + RECOVER then
			local f = (el - ANTIC - SNAP - FOLLOW) / RECOVER
			pose = lerpPose(h.follow, REST, inOutQuad(f))
			armHold = 1 - f
		end
		if pose then
			st.cur = pose
			applyPose(st, pose, armHold)
		else
			restore(st)
			setTrail(st, false)
			active[char] = nil
		end
	end
end

local function canSwing(): boolean
	if player:GetAttribute("Equipped") ~= "Sword" then
		return false
	end
	if player:GetAttribute("InCutscene") or player:GetAttribute("CannonAiming") then
		return false
	end
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 or hum.Sit or not char:FindFirstChild("Sword") then
		return false
	end
	return Swords.Defs[player:GetAttribute("SwordId") or ""] ~= nil
end

-- sıradaki vuruş no ve ne zaman yapılabileceği
local function nextHit(now)
	local def = Swords.Defs[player:GetAttribute("SwordId") or ""]
	local cd = def and def.cooldown or 0.6
	if now - lastSwing > Swords.ComboReset or lastCombo == 0 then
		return 1, lastSwing + (if lastCombo == 3 then cd else Swords.ComboGap)
	end
	if lastCombo == 3 then
		return 1, lastSwing + cd -- kombo bitti: kılıcın bekleme süresi
	end
	return lastCombo + 1, lastSwing + Swords.ComboGap
end

-- 3. vuruşta hafif öne atılma (geri basılıyorsa hiç yok)
local function lunge()
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not hum or not root or hum.FloorMaterial == Enum.Material.Air then
		return
	end
	if UserInputService:IsKeyDown(Enum.KeyCode.S) or UserInputService:IsKeyDown(Enum.KeyCode.Down) then
		return
	end
	local look = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z).Unit
	if hum.MoveDirection.Magnitude > 0.1 and hum.MoveDirection:Dot(look) < -0.2 then
		return -- joystick / tuş ile geri çekiliyor
	end
	root:ApplyImpulse(look * root.AssemblyMass * Swords.ThrustLunge)
end

function SwordController.Swing()
	if not canSwing() then
		return
	end
	local now = os.clock()
	local combo, readyAt = nextHit(now)
	if now < readyAt then
		-- erken tık: kısa süre tampona al, hazır olunca otomatik vur
		if readyAt - now < 0.22 then
			queued = readyAt
		end
		return
	end
	queued = nil
	lastSwing, lastCombo = now, combo
	playSwing(player.Character, combo)
	Remotes.Event("SwordSwing"):FireServer(combo)
	if combo == 3 then
		task.delay(ANTIC, lunge)
	end
end

---------------------------------------------------------------------------------------------
-- Vuruş efektleri
local fxFolder

local function burst(pos: Vector3, attacker: Player?)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Transparency = 1
	p.Size = Vector3.one * 0.2
	p.Position = pos
	p.Parent = fxFolder
	local att = Instance.new("Attachment")
	att.Parent = p

	local spark = Instance.new("ParticleEmitter")
	spark.Color = ColorSequence.new(Color3.fromRGB(255, 250, 220), Color3.fromRGB(255, 190, 70))
	spark.LightEmission = 1
	spark.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 0) })
	spark.Lifetime = NumberRange.new(0.15, 0.3)
	spark.Speed = NumberRange.new(14, 26)
	spark.SpreadAngle = Vector2.new(180, 180)
	spark.Drag = 6
	spark.Rate = 0
	spark.Shape = Enum.ParticleEmitterShape.Sphere
	spark.Parent = att
	spark:Emit(16)

	local chips = Instance.new("ParticleEmitter")
	chips.Color = ColorSequence.new(Color3.fromRGB(226, 214, 180))
	chips.Size = NumberSequence.new(0.18)
	chips.Lifetime = NumberRange.new(0.4, 0.7)
	chips.Speed = NumberRange.new(8, 14)
	chips.SpreadAngle = Vector2.new(70, 70)
	chips.Acceleration = Vector3.new(0, -40, 0)
	chips.RotSpeed = NumberRange.new(-300, 300)
	chips.Rate = 0
	chips.EmissionDirection = Enum.NormalId.Top
	chips.Parent = att
	chips:Emit(8)

	local flash = Instance.new("PointLight")
	flash.Color = Color3.fromRGB(255, 220, 140)
	flash.Brightness = 3
	flash.Range = 8
	flash.Parent = p
	TweenService:Create(flash, TweenInfo.new(0.2), { Brightness = 0 }):Play()

	sound(p, Swords.Sounds.Hit, 0.55, 0.9 + math.random() * 0.25)
	Debris:AddItem(p, 1.5)
end

local function damageNumber(pos: Vector3, amount: number, mine: boolean, hurtMe: boolean?)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Transparency = 1
	p.Size = Vector3.one * 0.2
	p.Position = pos + Vector3.new((math.random() - 0.5) * 1.2, 1.2, (math.random() - 0.5) * 1.2)
	p.Parent = fxFolder
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.new(2.4, 0, 1.2, 0)
	bb.AlwaysOnTop = true
	bb.LightInfluence = 0
	bb.MaxDistance = 80
	bb.Parent = p
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size = UDim2.fromScale(1, 1)
	t.Font = Enum.Font.FredokaOne
	t.TextScaled = true
	t.Text = tostring(math.floor(amount + 0.5))
	t.TextColor3 = if hurtMe then Color3.fromRGB(255, 80, 70) elseif mine then Color3.fromRGB(255, 226, 90) else Color3.fromRGB(240, 240, 240)
	t.TextStrokeColor3 = Color3.fromRGB(40, 20, 10)
	t.TextStrokeTransparency = 0
	t.Parent = bb
	local sc = Instance.new("UIScale")
	sc.Scale = 0.4
	sc.Parent = t
	TweenService:Create(sc, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	TweenService:Create(p, TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = p.Position + Vector3.new(0, 2.2, 0) }):Play()
	task.delay(0.45, function()
		TweenService:Create(t, TweenInfo.new(0.35), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	end)
	Debris:AddItem(p, 1)
end

local function flashModel(model: Model, red: boolean?)
	local h = Instance.new("Highlight")
	h.FillColor = if red then Color3.fromRGB(255, 60, 50) else Color3.new(1, 1, 1)
	h.FillTransparency = 0.35
	h.OutlineTransparency = 1
	h.DepthMode = Enum.HighlightDepthMode.Occluded
	h.Adornee = model
	h.Parent = fxFolder
	TweenService:Create(h, TweenInfo.new(0.2), { FillTransparency = 1 }):Play()
	Debris:AddItem(h, 0.25)
end

local function shake()
	local cam = Workspace.CurrentCamera
	if not cam then
		return
	end
	local start = os.clock()
	local conn
	conn = RunService.RenderStepped:Connect(function()
		local el = os.clock() - start
		if el > 0.12 then
			conn:Disconnect()
			return
		end
		local a = 0.12 * (1 - el / 0.12)
		cam.CFrame *= CFrame.new((math.random() - 0.5) * a, (math.random() - 0.5) * a, 0)
	end)
end

local function onHit(target: Model, amount: number, pos: Vector3, attacker: Player?)
	if typeof(pos) ~= "Vector3" then
		return
	end
	local mine = attacker == player
	local hurtMe = target ~= nil and target == player.Character -- bir düşman bana vurdu
	burst(pos, attacker)
	damageNumber(pos, amount, mine, hurtMe)
	if typeof(target) == "Instance" and target:IsA("Model") then
		flashModel(target, hurtMe)
	end
	if mine or hurtMe then
		shake()
	end
end

---------------------------------------------------------------------------------------------
-- Saldırı butonu (her platformda): sağ altta ahşap + altın çerçeveli yuvarlak buton, "F" tuş rozeti,
-- bekleme süresi dolarken karartma iner. Kılıç elindeyken veya Bataklık bölgesindeyken görünür.
-- Kılıç yokken basınca sahip olunan en iyi kılıç ele alınır.
local attackBtn, attackShade, attackIcon
local C_WOOD = Color3.fromRGB(92, 58, 30)
local C_GOLD = Color3.fromRGB(232, 184, 72)
local C_CREAM = Color3.fromRGB(255, 238, 196)

local function pressAttack()
	if player:GetAttribute("InCutscene") or player:GetAttribute("CannonAiming") then
		return
	end
	if attackBtn then
		local sc = attackBtn:FindFirstChildOfClass("UIScale")
		if sc then
			sc.Scale = 0.88
			TweenService:Create(sc, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
		end
	end
	if player:GetAttribute("Equipped") ~= "Sword" then
		Remotes.Event("EquipTool"):FireServer("Sword", "best")
		return
	end
	SwordController.Swing()
end

local function buildAttackButton()
	attackGui = Instance.new("ScreenGui")
	attackGui.Name = "SwordGui"
	attackGui.ResetOnSpawn = false
	attackGui.DisplayOrder = 5
	attackGui.Enabled = false
	attackGui.Parent = player:WaitForChild("PlayerGui")

	local b = Instance.new("TextButton")
	b.Name = "Attack"
	b.AnchorPoint = Vector2.new(1, 1)
	b.Position = UDim2.new(1, -28, 1, -150)
	b.Size = UDim2.fromOffset(88, 88)
	b.BackgroundTransparency = 1
	b.Text = ""
	b.AutoButtonColor = false
	b.Parent = attackGui
	Instance.new("UIScale").Parent = b

	local face = Instance.new("CanvasGroup")
	face.Name = "Face"
	face.Size = UDim2.fromScale(1, 1)
	face.BackgroundColor3 = C_WOOD
	face.BackgroundTransparency = 0.05
	face.Parent = b
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0.5, 0)
	c.Parent = face
	local grad = Instance.new("UIGradient")
	grad.Rotation = 90
	grad.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(170, 150, 130))
	grad.Parent = face

	-- bekleme karartması (yukarıdan aşağı çekilir)
	attackShade = Instance.new("Frame")
	attackShade.Name = "Cooldown"
	attackShade.AnchorPoint = Vector2.new(0, 1)
	attackShade.Position = UDim2.fromScale(0, 1)
	attackShade.Size = UDim2.fromScale(1, 0)
	attackShade.BackgroundColor3 = Color3.new(0, 0, 0)
	attackShade.BackgroundTransparency = 0.45
	attackShade.BorderSizePixel = 0
	attackShade.Parent = face

	attackIcon = Instance.new("TextLabel")
	attackIcon.Name = "Icon"
	attackIcon.BackgroundTransparency = 1
	attackIcon.AnchorPoint = Vector2.new(0.5, 0.5)
	attackIcon.Position = UDim2.fromScale(0.5, 0.5)
	attackIcon.Size = UDim2.fromScale(0.62, 0.62)
	attackIcon.Text = "⚔"
	attackIcon.TextScaled = true
	attackIcon.Font = Enum.Font.GothamBold
	attackIcon.TextColor3 = C_CREAM
	attackIcon.ZIndex = 2
	attackIcon.Parent = face

	local ring = Instance.new("Frame")
	ring.Name = "Ring"
	ring.Size = UDim2.fromScale(1, 1)
	ring.BackgroundTransparency = 1
	ring.Parent = b
	local rc = Instance.new("UICorner")
	rc.CornerRadius = UDim.new(0.5, 0)
	rc.Parent = ring
	local st = Instance.new("UIStroke")
	st.Color = C_GOLD
	st.Thickness = 3.5
	st.Parent = ring

	-- tuş rozeti (dümen çarkındaki numaralar gibi)
	local badge = Instance.new("TextLabel")
	badge.Name = "KeyBadge"
	badge.AnchorPoint = Vector2.new(0.5, 0.5)
	badge.Position = UDim2.fromScale(0.16, 0.16)
	badge.Size = UDim2.fromOffset(30, 30)
	badge.BackgroundColor3 = C_GOLD
	badge.Text = if UserInputService.GamepadEnabled and not UserInputService.KeyboardEnabled then "R2" else "F"
	badge.TextScaled = false
	badge.TextSize = 19
	badge.Font = Enum.Font.GothamBlack
	badge.TextColor3 = Color3.fromRGB(60, 36, 16)
	badge.Visible = UserInputService.KeyboardEnabled or UserInputService.GamepadEnabled
	badge.ZIndex = 3
	badge.Parent = b
	local bc = Instance.new("UICorner")
	bc.CornerRadius = UDim.new(0.5, 0)
	bc.Parent = badge
	local bs = Instance.new("UIStroke")
	bs.Color = Color3.fromRGB(60, 36, 16)
	bs.Thickness = 1.5
	bs.Parent = badge

	local label = Instance.new("TextLabel")
	label.Name = "Label"
	label.AnchorPoint = Vector2.new(0.5, 0)
	label.Position = UDim2.new(0.5, 0, 1, 4)
	label.Size = UDim2.new(1, 30, 0, 18)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextSize = 16
	label.TextColor3 = C_CREAM
	label.TextStrokeColor3 = Color3.fromRGB(40, 22, 10)
	label.TextStrokeTransparency = 0.2
	label.Text = "Attack"
	label.Parent = b

	attackBtn = b
	b.Activated:Connect(pressAttack)
end

function SwordController.Init()
	fxFolder = Instance.new("Folder")
	fxFolder.Name = "SwordFX"
	fxFolder.Parent = Workspace

	buildAttackButton()
	-- görünürlük + bekleme karartması
	RunService.Heartbeat:Connect(function()
		local equipped = player:GetAttribute("Equipped") == "Sword"
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		local inSwamp = root ~= nil and SwampCfg.Contains(root.Position)
		local blocked = player:GetAttribute("InCutscene") or player:GetAttribute("CannonAiming")
		attackGui.Enabled = (equipped or inSwamp) and not blocked
		if not attackGui.Enabled then
			return
		end
		attackIcon.TextTransparency = if equipped then 0 else 0.35
		local left = 0
		if equipped then
			local _, readyAt = nextHit(os.clock())
			local span = readyAt - lastSwing
			left = if span > 0 then math.clamp((readyAt - os.clock()) / span, 0, 1) else 0
		end
		attackShade.Size = UDim2.fromScale(1, left)
	end)

	-- Saldırı: sol tık / F / gamepad R2 (kılıç elindeyken). Ekrandaki buton kılıç yoksa kılıcı da ele alır.
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.KeyCode == Enum.KeyCode.ButtonR2 or input.KeyCode == Enum.KeyCode.F then
			SwordController.Swing()
		end
	end)

	-- tampondaki tık + toparlanma iptali (zıplama / koşu / eşya değiştirme)
	RunService.Heartbeat:Connect(function()
		if queued and os.clock() >= queued then
			queued = nil
			SwordController.Swing()
		end
		local char = player.Character
		local st = char and active[char]
		if st and not st.cancelled then
			local hum = char:FindFirstChildOfClass("Humanoid")
			if hum then
				local state = hum:GetState()
				local jumping = hum.Jump or state == Enum.HumanoidStateType.Jumping or state == Enum.HumanoidStateType.Freefall
				local sprintingNow = hum.WalkSpeed >= MovementCfg.SprintSpeed - 0.5 and hum.MoveDirection.Magnitude > 0.1
				if jumping or sprintingNow or player:GetAttribute("Equipped") ~= "Sword" then
					cancelRecovery(char)
				end
			end
		end
	end)

	Remotes.Event("SwordSwing").OnClientEvent:Connect(function(who, combo)
		if who == player or typeof(who) ~= "Instance" then
			return
		end
		playSwing(who.Character, combo)
	end)
	Remotes.Event("SwordHit").OnClientEvent:Connect(onHit)

	RunService.Stepped:Connect(onStepped)
end

return SwordController
