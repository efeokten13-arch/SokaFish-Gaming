--!nonstrict
-- Düşman animasyonları (client, kodla): Workspace.Enemies içindeki R6 iskeletler.
--   * Yürürken / koşarken kol-bacak sallama (hıza göre)
--   * "Look" attribute'u varken (devriyede durunca) kafayı sağa sola çevirip etrafa bakma
--   * "EnemySwing" yayını (windup, hold, slam, recover): kılıcı başının üstüne kaldırır, rastgele süre bekler
--     (kırmızı parlama giderek artar = uyarı), tepeden yere çakar (toz + güm + yakındakilere kamera sarsıntısı),
--     kısa süre kılıç yerde kalır, sonra normal poza döner
-- Hareket ve hasar server'da: server/Combat/EnemyService.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))
local Swords = require(Shared:WaitForChild("Config"):WaitForChild("Swords"))
local EnemiesCfg = require(Shared:WaitForChild("Config"):WaitForChild("Enemies"))

local EnemyAnimator = {}

local A = CFrame.Angles
local MAX_DIST = 180 -- bundan uzaktakiler animasyonsuz (performans)

local rigs = {} -- [model] = rig

local function track(model: Instance)
	if not model:IsA("Model") or rigs[model] then
		return
	end
	local torso = model:WaitForChild("Torso", 5)
	local root = model:WaitForChild("HumanoidRootPart", 5)
	if not torso or not root then
		return
	end
	local function m(name, parent)
		return (parent or torso):FindFirstChild(name)
	end
	rigs[model] = {
		root = root,
		RS = m("Right Shoulder"),
		LS = m("Left Shoulder"),
		RH = m("Right Hip"),
		LH = m("Left Hip"),
		Neck = m("Neck"),
		RJ = m("RootJoint", root),
		phase = math.random() * 6,
		amp = 0,
		look = 0,
		seed = math.random() * 10,
	}
end

local function sound(parent: Instance, id: string, volume: number, speed: number)
	local s = Instance.new("Sound")
	s.SoundId = id
	s.Volume = volume
	s.PlaybackSpeed = speed
	s.RollOffMinDistance = 10
	s.RollOffMaxDistance = 80
	s.Parent = parent
	s:Play()
	Debris:AddItem(s, 3)
end

-- Vuruş anı efekti: toz bulutu + derin "güm" + yakındaki oyuncuya hafif kamera sarsıntısı
local fxParams = RaycastParams.new()
fxParams.FilterType = Enum.RaycastFilterType.Exclude
fxParams.IgnoreWater = false

local shakeUntil, shakeMag = 0, 0
local function impactFx(rig, model: Model)
	local root = rig.root
	if not root.Parent then
		return
	end
	local cf = root.CFrame
	local from = (cf * CFrame.new(0, 0, -3.6)).Position + Vector3.new(0, 2, 0)
	local ignore = { model, Workspace:FindFirstChild("Enemies") }
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(ignore, p.Character)
		end
	end
	fxParams.FilterDescendantsInstances = ignore
	local hit = Workspace:Raycast(from, Vector3.new(0, -9, 0), fxParams)
	local pos = if hit then hit.Position else from - Vector3.new(0, 5, 0)
	local dustColor = if hit and hit.Instance:IsA("BasePart") and hit.Instance ~= Workspace.Terrain then hit.Instance.Color:Lerp(Color3.fromRGB(200, 190, 170), 0.5) else Color3.fromRGB(190, 175, 150)

	local holder = Instance.new("Part")
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanQuery = false
	holder.CanTouch = false
	holder.Transparency = 1
	holder.Size = Vector3.new(0.2, 0.2, 0.2)
	holder.CFrame = CFrame.new(pos)
	holder.Parent = Workspace
	Debris:AddItem(holder, 2.5)
	sound(holder, EnemiesCfg.Sounds.Slam, 0.9, 0.9 + math.random() * 0.15)

	-- toz topları: dışa doğru açılıp solar
	for i = 1, 9 do
		local a = (i / 9) * math.pi * 2 + math.random() * 0.4
		local dir = Vector3.new(math.cos(a), 0, math.sin(a))
		local b = Instance.new("Part")
		b.Shape = Enum.PartType.Ball
		b.Anchored = true
		b.CanCollide = false
		b.CanQuery = false
		b.CanTouch = false
		b.Material = Enum.Material.SmoothPlastic
		b.Color = dustColor
		b.Transparency = 0.35
		local sz = 0.8 + math.random() * 0.6
		b.Size = Vector3.new(sz, sz, sz)
		b.CFrame = CFrame.new(pos + dir * 0.6 + Vector3.new(0, 0.3, 0))
		b.Parent = holder
		local dur = 0.45 + math.random() * 0.2
		TweenService:Create(b, TweenInfo.new(dur, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Size = Vector3.new(sz, sz, sz) * 3,
			CFrame = CFrame.new(pos + dir * (2.4 + math.random()) + Vector3.new(0, 0.9 + math.random() * 0.6, 0)),
			Transparency = 1,
		}):Play()
	end
	-- yere yayılan halka
	local ring = Instance.new("Part")
	ring.Shape = Enum.PartType.Cylinder
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.CanTouch = false
	ring.Material = Enum.Material.SmoothPlastic
	ring.Color = dustColor
	ring.Transparency = 0.45
	ring.Size = Vector3.new(0.15, 1.5, 1.5)
	ring.CFrame = CFrame.new(pos + Vector3.new(0, 0.08, 0)) * CFrame.Angles(0, 0, math.pi / 2)
	ring.Parent = holder
	TweenService:Create(ring, TweenInfo.new(0.4, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.15, 8, 8),
		Transparency = 1,
	}):Play()

	-- kamera sarsıntısı (yakındaysa, mesafeyle azalır)
	local me = Players.LocalPlayer.Character
	local myRoot = me and me:FindFirstChild("HumanoidRootPart")
	if myRoot then
		local d = (myRoot.Position - pos).Magnitude
		if d < 22 then
			shakeMag = math.max(shakeMag, 0.35 * (1 - d / 22))
			shakeUntil = os.clock() + 0.25
		end
	end
end

local function onSwing(model: Model, windup: number, hold: number?, slam: number?, recover: number?)
	if typeof(model) ~= "Instance" then
		return
	end
	track(model)
	local rig = rigs[model]
	if not rig then
		return
	end
	local sw = {
		start = os.clock(),
		W = tonumber(windup) or 0.35,
		H = tonumber(hold) or 0.4,
		S = tonumber(slam) or 0.13,
		R = tonumber(recover) or 0.45,
	}
	rig.swing = sw
	local strike = sw.W + sw.H
	-- uyarı: kılıç kırmızı parlar, beklerken giderek güçlenir
	local cutlass = model:FindFirstChild("Cutlass")
	if cutlass then
		local h = Instance.new("Highlight")
		h.FillColor = Color3.fromRGB(255, 70, 50)
		h.OutlineColor = Color3.fromRGB(255, 120, 80)
		h.FillTransparency = 0.95
		h.OutlineTransparency = 0.8
		h.DepthMode = Enum.HighlightDepthMode.Occluded
		h.Adornee = cutlass
		h.Parent = cutlass
		TweenService:Create(h, TweenInfo.new(strike, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { FillTransparency = 0.15, OutlineTransparency = 0 }):Play()
		task.delay(strike + sw.S + 0.05, function()
			TweenService:Create(h, TweenInfo.new(0.25), { FillTransparency = 1, OutlineTransparency = 1 }):Play()
		end)
		Debris:AddItem(h, strike + sw.S + 0.5)
	end
	task.delay(math.max(0, strike - 0.04), function()
		if rig.root.Parent and rig.swing == sw then
			sound(rig.root, Swords.Sounds.Swing, 0.7, 0.62 + math.random() * 0.08)
		end
	end)
	task.delay(strike + sw.S, function()
		if rig.root.Parent and rig.swing == sw and rig.RS and rig.RS.Parent then
			impactFx(rig, model)
		end
	end)
end

-- Saldırı pozu. Döner: { rs (sağ omuz, +: öne/yukarı), ls (sol omuz, -: öne/yukarı), lsOut (sol kol yana),
--   lean (gövde, +: öne), nod (kafa) }, ağırlık (0..1)
local RAISED = { rs = 3.0, ls = -1.25, lsOut = 0.35, lean = -0.26, nod = 0.18 }
local SLAMMED = { rs = 0.55, ls = 0.55, lsOut = 0.15, lean = 0.5, nod = -0.3 }
local BLEND_OUT = 0.25

local function lerpP(a, b, k)
	return {
		rs = a.rs + (b.rs - a.rs) * k,
		ls = a.ls + (b.ls - a.ls) * k,
		lsOut = a.lsOut + (b.lsOut - a.lsOut) * k,
		lean = a.lean + (b.lean - a.lean) * k,
		nod = a.nod + (b.nod - a.nod) * k,
	}
end

local function swingPose(sw, now, base)
	local e = now - sw.start
	local W, H, S, R = sw.W, sw.H, sw.S, sw.R
	if e < W then
		-- kaldır (hızlı başlayıp yavaşlayan)
		local t = e / W
		local k = 1 - (1 - t) * (1 - t)
		return lerpP(base, RAISED, k), 1
	elseif e < W + H then
		-- bekle: hafif titreme, sona doğru artar
		local p = (e - W) / math.max(H, 0.01)
		local tr = math.sin(e * 55) * (0.015 + 0.035 * p)
		local pose = lerpP(RAISED, RAISED, 0)
		pose.rs += tr + 0.06 * p -- biraz daha geriye gerilir
		pose.lean -= 0.04 * p
		return pose, 1
	elseif e < W + H + S then
		-- çak: giderek hızlanan ağır iniş
		local t = (e - W - H) / S
		local k = t * t * t
		local from = lerpP(RAISED, RAISED, 0)
		from.rs += 0.06
		from.lean -= 0.04
		return lerpP(from, SLAMMED, k), 1
	elseif e < W + H + S + R then
		-- toparlanma: kılıç yerde, hafif sekme
		local t = (e - W - H - S) / R
		local bounce = math.sin(math.min(t * 4, 1) * math.pi) * 0.12
		local pose = lerpP(SLAMMED, SLAMMED, 0)
		pose.rs += bounce
		pose.lean -= bounce * 0.4
		return pose, 1
	elseif e < W + H + S + R + BLEND_OUT then
		local t = (e - W - H - S - R) / BLEND_OUT
		return lerpP(SLAMMED, base, t * t * (3 - 2 * t)), 1
	end
	return nil
end

local function onStepped(_, dt)
	local cam = Workspace.CurrentCamera
	local camPos = cam and cam.CFrame.Position or Vector3.zero
	local now = os.clock()
	for model, rig in rigs do
		if not model.Parent or not rig.root.Parent then
			rigs[model] = nil
			continue
		end
		if not rig.RS or not rig.RS.Parent then
			continue -- öldü, eklemler koptu
		end
		if (rig.root.Position - camPos).Magnitude > MAX_DIST then
			continue
		end
		-- yürüme
		local v = rig.root.AssemblyLinearVelocity
		local speed = Vector3.new(v.X, 0, v.Z).Magnitude
		local targetAmp = math.clamp(speed / 12, 0, 1) * 0.85
		rig.amp += (targetAmp - rig.amp) * math.min(1, dt * 8)
		rig.phase += dt * (3 + speed * 0.62)
		local a = math.sin(rig.phase) * rig.amp
		local idle = math.sin(now * 1.6 + rig.seed) * 0.04 * (1 - rig.amp)

		-- etrafa bakma
		local lookTarget = if model:GetAttribute("Look") then 1 else 0
		rig.look += (lookTarget - rig.look) * math.min(1, dt * 3)
		local t = now * 0.9 + rig.seed
		local yaw = (math.sin(t) * 0.75 + math.sin(t * 2.3) * 0.2) * rig.look
		local tilt = math.sin(t * 1.7) * 0.12 * rig.look + idle

		local rsAngle = 0.25 + a * 0.45 -- kılıçlı kol hafif önde, az sallanır
		local lean = 0.06 * rig.amp -- koşarken hafif öne eğik
		local lsAngle, lsOut, nod = a + idle, 0, tilt
		if rig.swing then
			local base = { rs = rsAngle, ls = lsAngle, lsOut = 0, lean = lean, nod = tilt }
			local pose = swingPose(rig.swing, now, base)
			if pose then
				rsAngle, lsAngle, lsOut, lean, nod = pose.rs, pose.ls, pose.lsOut, pose.lean, pose.nod
				yaw = 0
			else
				rig.swing = nil
			end
		end

		rig.RS.Transform = A(0, 0, rsAngle)
		if rig.LS then
			rig.LS.Transform = A(lsOut, 0, lsAngle)
		end
		if rig.RH then
			rig.RH.Transform = A(0, 0, -a)
		end
		if rig.LH then
			rig.LH.Transform = A(0, 0, -a)
		end
		if rig.Neck then
			rig.Neck.Transform = A(nod, 0, yaw)
		end
		if rig.RJ then
			rig.RJ.Transform = A(lean, 0, 0)
		end
	end
end

function EnemyAnimator.Init()
	task.spawn(function() -- Main.client'ı bekletmesin
		local folder = Workspace:WaitForChild("Enemies", 60)
		if folder then
			for _, m in folder:GetChildren() do
				task.spawn(track, m)
			end
			folder.ChildAdded:Connect(function(m)
				task.spawn(track, m)
			end)
		end
	end)
	Remotes.Event("EnemySwing").OnClientEvent:Connect(onSwing)
	RunService.Stepped:Connect(onStepped)
	-- ağır vuruş sarsıntısı (kamera kontrolünden sonra, her karede yeniden uygulanır)
	RunService:BindToRenderStep("EnemySlamShake", Enum.RenderPriority.Camera.Value + 1, function()
		local left = shakeUntil - os.clock()
		if left <= 0 then
			shakeMag = 0
			return
		end
		local cam = Workspace.CurrentCamera
		if cam then
			local a = shakeMag * (left / 0.25)
			cam.CFrame *= CFrame.new((math.random() - 0.5) * a, (math.random() - 0.5) * a, 0)
		end
	end)
end

return EnemyAnimator
