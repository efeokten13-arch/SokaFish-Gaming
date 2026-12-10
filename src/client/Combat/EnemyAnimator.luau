--!nonstrict
-- Düşman animasyonları (client, kodla): Workspace.Enemies içindeki R6 iskeletler.
--   * Yürürken / koşarken kol-bacak sallama (hıza göre)
--   * "Look" attribute'u varken (devriyede durunca) kafayı sağa sola çevirip etrafa bakma
--   * "EnemySwing" yayını (windup, hold, slam, recover): kılıcı başının üstüne kaldırır, rastgele süre bekler
--     (kırmızı parlama giderek artar = uyarı), tepeden yere çakar (toz + güm + yakındakilere kamera sarsıntısı),
--     kısa süre kılıç yerde kalır, sonra normal poza döner
-- İki tür gövde: eski parça iskelet (R6 eklemleri) ve kemikli model ("Skin" mesh'i; pozlar: SkinnedRig.luau).
-- Kemikli modelde ölüm de burada: "Dying" attribute'u gelince diz çöküp yere yığılır.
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

local SkinnedRig = require(script.Parent:WaitForChild("SkinnedRig"))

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
	if model:GetAttribute("Skinned") then
		local skin = SkinnedRig.new(model)
		if skin and model.Parent and not rigs[model] then
			rigs[model] = { root = root, skin = skin, amp = 0, look = 0, seed = math.random() * 10, acc = 0 }
		end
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
-- at / scale: boss sıçramasında iniş noktası ve çember büyüklüğü (yoksa kılıcın değdiği yer)
local function impactFx(rig, model: Model, at: Vector3?, scale: number?)
	local root = rig.root
	if not root.Parent then
		return
	end
	local cf = root.CFrame
	local body = root.Size.Y / 2 -- 1 = normal iskelet
	local k = scale or body
	local from = (at or (cf * CFrame.new(0, 0, -3.6 * body)).Position) + Vector3.new(0, 2, 0)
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
	sound(holder, EnemiesCfg.Sounds.Slam, if scale then 1.6 else 0.9, (if k > 1.2 then 0.7 else 0.9) + math.random() * 0.15)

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
		local sz = (0.8 + math.random() * 0.6) * math.sqrt(k)
		b.Size = Vector3.new(sz, sz, sz)
		b.CFrame = CFrame.new(pos + dir * 0.6 + Vector3.new(0, 0.3, 0))
		b.Parent = holder
		local dur = 0.45 + math.random() * 0.2
		TweenService:Create(b, TweenInfo.new(dur, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Size = Vector3.new(sz, sz, sz) * 3,
			CFrame = CFrame.new(pos + dir * (2.4 + math.random()) * k + Vector3.new(0, 0.9 + math.random() * 0.6, 0)),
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
		Size = Vector3.new(0.15, 8 * k, 8 * k),
		Transparency = 1,
	}):Play()

	-- kamera sarsıntısı (yakındaysa, mesafeyle azalır)
	local me = Players.LocalPlayer.Character
	local myRoot = me and me:FindFirstChild("HumanoidRootPart")
	if myRoot then
		local d = (myRoot.Position - pos).Magnitude
		local reach = 22 * math.sqrt(k)
		if d < reach then
			shakeMag = math.max(shakeMag, 0.35 * math.sqrt(k) * (1 - d / reach))
			shakeUntil = os.clock() + 0.25
		end
	end
end

-- Saldırı uyarısı: kılıç giderek parlar. Boss'ta soluk kehribar (göze batmasın), iskelette eski kırmızı.
local function warnGlow(model: Model, sword: Instance, dur: number, life: number)
	local boss = model:GetAttribute("Boss")
	local h = Instance.new("Highlight")
	h.FillColor = if boss then Color3.fromRGB(214, 150, 104) else Color3.fromRGB(255, 70, 50)
	h.OutlineColor = if boss then Color3.fromRGB(232, 186, 140) else Color3.fromRGB(255, 120, 80)
	h.FillTransparency = if boss then 1 else 0.95
	h.OutlineTransparency = if boss then 1 else 0.8
	h.DepthMode = Enum.HighlightDepthMode.Occluded
	h.Adornee = sword
	h.Parent = sword
	TweenService:Create(h, TweenInfo.new(dur, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { FillTransparency = if boss then 0.7 else 0.15, OutlineTransparency = if boss then 0.6 else 0 }):Play()
	task.delay(life, function()
		TweenService:Create(h, TweenInfo.new(0.25), { FillTransparency = 1, OutlineTransparency = 1 }):Play()
	end)
	Debris:AddItem(h, life + 0.45)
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
	-- uyarı: beklerken giderek güçlenir
	local cutlass = model:FindFirstChild("Cutlass")
	if cutlass then
		warnGlow(model, cutlass, strike, strike + sw.S + 0.05)
	end
	task.delay(math.max(0, strike - 0.04), function()
		if rig.root.Parent and rig.swing == sw then
			sound(rig.root, Swords.Sounds.Swing, 0.7, 0.62 + math.random() * 0.08)
		end
	end)
	task.delay(strike + sw.S, function()
		if rig.root.Parent and rig.swing == sw and not model:GetAttribute("Dying") and (rig.skin or (rig.RS and rig.RS.Parent)) then
			impactFx(rig, model)
		end
	end)
end

-- Boss sıçraması: çömel -> kavisle uç (kök parçayı bu client taşır, server'da sabit) -> in, sarsıntı.
-- Havadayken yerde soluk çember: dış halka = hasar alanı, içi iniş anında dolar.
--
-- Yer uyarısı (çember / şerit): düz kırmızı parça yerine yere serili yarı saydam yüzey.
-- Kenarda ince soluk çizgi, içeride çok hafif dolgu. Renk ve saydamlık buradan:
local WARN_COLOR = Color3.fromRGB(206, 134, 92)
local WARN_AREA = 0.86 -- tüm alan
local WARN_FILL = 0.76 -- zamanla dolan kısım
local WARN_EDGE = 0.55 -- kenar çizgisi

-- cf: alanın ortası (yerde), size: genişlik x uzunluk. Döner: parça, dolan çerçeve
local function groundWarn(cf: CFrame, width: number, length: number, round: boolean)
	local p = Instance.new("Part")
	p.Name = "AttackWarning"
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Transparency = 1
	p.Size = Vector3.new(width, 0.1, length)
	p.CFrame = cf
	local g = Instance.new("SurfaceGui")
	g.Face = Enum.NormalId.Top
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = 16
	g.LightInfluence = 0.25
	g.MaxDistance = 250
	g.Parent = p
	local function frame(t: number)
		local f = Instance.new("Frame")
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.Position = UDim2.fromScale(0.5, 0.5)
		f.Size = UDim2.new(1, -6, 1, -6)
		f.BackgroundColor3 = WARN_COLOR
		f.BackgroundTransparency = 1
		f.BorderSizePixel = 0
		local c = Instance.new("UICorner")
		c.CornerRadius = if round then UDim.new(0.5, 0) else UDim.new(0, 28)
		c.Parent = f
		f.Parent = g
		TweenService:Create(f, TweenInfo.new(0.15), { BackgroundTransparency = t }):Play()
		return f
	end
	local area = frame(WARN_AREA)
	local edge = Instance.new("UIStroke")
	edge.Color = WARN_COLOR:Lerp(Color3.new(1, 1, 1), 0.2)
	edge.Thickness = 2.5
	edge.Transparency = WARN_EDGE
	edge.Parent = area
	local fill = frame(WARN_FILL)
	p.Parent = Workspace
	return p, fill
end

local function fadeWarn(p: BasePart)
	for _, d in p:GetDescendants() do
		if d:IsA("Frame") then
			TweenService:Create(d, TweenInfo.new(0.2), { BackgroundTransparency = 1 }):Play()
		elseif d:IsA("UIStroke") then
			TweenService:Create(d, TweenInfo.new(0.2), { Transparency = 1 }):Play()
		end
	end
	Debris:AddItem(p, 0.25)
end

local function onLeap(model: Model, from: CFrame, land: Vector3, L)
	if typeof(model) ~= "Instance" then
		return
	end
	track(model)
	local rig = rigs[model]
	if not rig or not rig.skin then
		return
	end
	local lp = { start = os.clock(), from = from, to = from.Rotation + land + Vector3.new(0, rig.root.Size.Y * 1.5 + 0.05, 0), L = L }
	rig.swing = nil
	rig.leap = lp
	local area, fill = groundWarn(CFrame.new(land + Vector3.new(0, 0.12, 0)), L.radius * 2, L.radius * 2, true)
	fill.Size = UDim2.fromScale(0.05, 0.05)
	TweenService:Create(fill, TweenInfo.new(L.windup + L.air, Enum.EasingStyle.Linear), { Size = UDim2.new(1, -6, 1, -6) }):Play()
	task.delay(L.windup, function()
		if rig.leap == lp and rig.root.Parent then
			sound(rig.root, Swords.Sounds.Swing, 0.9, 0.45)
		end
	end)
	task.delay(L.windup + L.air, function()
		fadeWarn(area)
		if rig.leap == lp and rig.root.Parent and not model:GetAttribute("Dying") then
			impactFx(rig, model, land, L.radius / 4)
		end
	end)
end

-- Dönerek ilerleme (iki kılıçlı boss): kurul -> kılıçlar açık, döne döne düz çizgide git -> (varsa) soluklan.
-- Kök parçayı bu client taşır (server'da sabit, bitince yeni yerine konur). Yerdeki şerit = hasar alanı.
local function whirlFx(model: Model, on: boolean)
	for _, n in { "Cutlass", "Cutlass2" } do
		local sword = model:FindFirstChild(n)
		local trail = sword and sword:FindFirstChild("SwingTrail", true)
		if trail then
			trail.Lifetime = 0.22
			trail.Enabled = on
		end
	end
	local root = model:FindFirstChild("HumanoidRootPart")
	local dust = root and root:FindFirstChild("WhirlDust", true)
	if dust then
		dust.Enabled = on
	end
end

local function makeDust(root: BasePart)
	if root:FindFirstChild("WhirlDust", true) then
		return
	end
	local att = Instance.new("Attachment")
	att.Position = Vector3.new(0, -root.Size.Y * 1.5 + 0.4, 0)
	local e = Instance.new("ParticleEmitter")
	e.Name = "WhirlDust"
	e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	e.Color = ColorSequence.new(Color3.fromRGB(190, 200, 185))
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 1) })
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.5), NumberSequenceKeypoint.new(1, 5) })
	e.Lifetime = NumberRange.new(0.4, 0.8)
	e.Speed = NumberRange.new(8, 14)
	e.SpreadAngle = Vector2.new(180, 10)
	e.EmissionDirection = Enum.NormalId.Front
	e.Rate = 45
	e.Enabled = false
	e.Parent = att
	att.Parent = root
end

local function onWhirl(model: Model, from: CFrame, to: Vector3, C)
	if typeof(model) ~= "Instance" then
		return
	end
	track(model)
	local rig = rigs[model]
	if not rig or not rig.skin then
		return
	end
	local w = { start = os.clock(), from = from, to = from.Rotation + to, C = C }
	w.dizzy = rig.whirl ~= nil -- soluklanırken atılmaya geçiyor
	rig.swing, rig.slash = nil, nil
	rig.whirl = w
	makeDust(rig.root)
	-- uyarı: şerit, hazırlık boyunca boss'tan uca doğru dolar; kılıçlar hafif parlar
	local len = (to - from.Position).Magnitude + C.radius
	local ground = from * CFrame.new(0, -rig.root.Size.Y * 1.5 + 0.12, -len / 2)
	local area, fill = groundWarn(ground, C.radius * 2, len, false)
	-- üst yüzde V ekseni parçanın +Z'sine gider: boss tarafı alttadır
	fill.AnchorPoint = Vector2.new(0.5, 1)
	fill.Position = UDim2.new(0.5, 0, 1, -3)
	fill.Size = UDim2.new(1, -6, 0.04, 0)
	TweenService:Create(fill, TweenInfo.new(C.windup, Enum.EasingStyle.Linear), { Size = UDim2.new(1, -6, 1, -6) }):Play()
	task.delay(C.windup + C.time * 0.6, fadeWarn, area)
	for _, n in { "Cutlass", "Cutlass2" } do
		local sword = model:FindFirstChild(n)
		if sword then
			warnGlow(model, sword, C.windup, C.windup + C.time * 0.5)
		end
	end
	task.delay(C.windup, function()
		if rig.whirl ~= w or model:GetAttribute("Dying") then
			return
		end
		whirlFx(model, true)
		-- her yarım turda bir "vuuş"
		for _ = 1, C.spins * 2 do
			if rig.whirl ~= w or not rig.root.Parent or model:GetAttribute("Dying") then
				break
			end
			sound(rig.root, Swords.Sounds.Swing, 0.8, 0.6 + math.random() * 0.15)
			task.wait(C.time / (C.spins * 2))
		end
		if rig.whirl == w then
			whirlFx(model, false)
		end
	end)
end

-- İki kılıçla savuruş: kurul -> sağ kılıç -> kısa ara -> sol kılıç -> toparlan. Yürümeyle karışır.
local function onSlash(model: Model, C)
	if typeof(model) ~= "Instance" then
		return
	end
	track(model)
	local rig = rigs[model]
	if not rig or not rig.skin then
		return
	end
	local sl = { start = os.clock(), C = C }
	rig.swing = nil
	rig.slash = sl
	local first = C.windup
	local second = C.windup + C.swing + C.gap
	for i, at in { first, second } do
		local sword = model:FindFirstChild(if i == 1 then "Cutlass" else "Cutlass2")
		if not sword then
			continue
		end
		task.delay(if i == 1 then 0 else first + C.swing, function()
			if rig.slash == sl and not model:GetAttribute("Dying") then
				local dur = if i == 1 then C.windup else C.gap
				warnGlow(model, sword, dur, dur + C.swing)
			end
		end)
		local trail = sword:FindFirstChild("SwingTrail", true)
		task.delay(at, function()
			if rig.slash ~= sl or not rig.root.Parent or model:GetAttribute("Dying") then
				return
			end
			sound(rig.root, Swords.Sounds.Swing, 0.8, (if i == 1 then 0.66 else 0.74) + math.random() * 0.06)
			if trail then
				trail.Lifetime = 0.2
				trail.Enabled = true
				task.wait(C.swing + 0.08)
				if not rig.whirl then
					trail.Enabled = false
				end
			end
		end)
	end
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

-- Kemikli model: aynı zamanlama, pozlar SkinnedRig'den
local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

local function stepSkinned(model, rig, dt, now)
	local skin = rig.skin
	if model:GetAttribute("Dying") then
		rig.diedAt = rig.diedAt or now
		if rig.leap then -- havada öldü: server'daki yerine in
			local lp = rig.leap
			rig.leap = nil
			rig.root.CFrame = if now - lp.start < lp.L.windup + lp.L.air then lp.from else lp.to
		end
		if rig.whirl then
			local w = rig.whirl
			rig.whirl = nil
			whirlFx(model, false)
			rig.root.CFrame = if now - w.start < w.C.windup + w.C.time then w.from else w.to
		end
		local e = now - rig.diedAt
		if e > 1.2 then
			return -- yığıldı, poz sabit
		end
		if not rig.deathBase then
			rig.deathBase = if skin.pose[1] then table.clone(skin.pose) else nil
			if not rig.deathBase then
				skin:Locomotion(0, 0, 1)
				rig.deathBase = table.clone(skin.pose)
			end
		end
		for k, v in rig.deathBase do
			skin.pose[k] = v
		end
		skin:Blend("Kneel", smooth(e / 0.4))
		local t = math.clamp((e - 0.35) / 0.55, 0, 1)
		skin:Blend("Dead", t * t)
		skin:Apply()
		return
	end

	local lp = rig.leap
	if lp then
		local L = lp.L
		local e = now - lp.start
		skin:Locomotion(dt, 0, 1)
		rig.amp = 0
		if e < L.windup then
			skin:Blend("Crouch", smooth(e / (L.windup * 0.7)))
		elseif e < L.windup + L.air then
			local t = (e - L.windup) / L.air
			rig.root.CFrame = lp.from:Lerp(lp.to, t) + Vector3.new(0, 4 * L.height * t * (1 - t), 0)
			skin:Blend("Crouch", 1)
			skin:Blend("Air", smooth(t / 0.25))
			skin:Blend("Land", smooth((t - 0.75) / 0.25))
		elseif e < L.windup + L.air + L.recover then
			if not lp.landed then
				lp.landed = true
				rig.root.CFrame = lp.to
			end
			local t = (e - L.windup - L.air) / L.recover
			skin:Blend("Land", 1 - smooth((t - 0.5) / 0.5))
		else
			rig.leap = nil
		end
		skin:Apply()
		return
	end

	local w = rig.whirl
	if w then
		local C = w.C
		local e = now - w.start
		skin:Locomotion(dt, 0, 1)
		rig.amp = 0
		if e < C.windup then
			local k = smooth(e / (C.windup * 0.7))
			rig.root.CFrame = w.from
			if w.dizzy then
				skin:Blend("Dizzy", 1 - k)
			end
			skin:Blend("SpinWind", k)
		elseif e < C.windup + C.time then
			local t = (e - C.windup) / C.time
			rig.root.CFrame = w.from:Lerp(w.to, t) * A(0, t * C.spins * math.pi * 2, 0)
			skin:Blend("SpinWind", 1)
			skin:Blend("Spin", smooth(t * C.spins * 2))
		else
			if not w.landed then
				w.landed = true
				rig.root.CFrame = w.to
			end
			local r = e - C.windup - C.time
			if r < C.pause then
				-- soluklanma: öne yığılır, sallanır, omuzları inip kalkar
				skin:Blend("Spin", 1)
				skin:Blend("Dizzy", smooth(r / 0.35))
				skin:Rotate("Spine", A(math.sin(r * 5) * 0.05, 0, math.sin(r * 2.6) * 0.09 * math.max(0.3, 1 - r / 2.5)))
				skin:Rotate("Head", A(0, math.sin(r * 2.6 + 1) * 0.2, 0))
			elseif r < C.pause + 0.3 then
				skin:Blend(if C.pause > 0 then "Dizzy" else "Spin", 1 - smooth((r - C.pause) / 0.3))
			else
				rig.whirl = nil
			end
		end
		skin:Apply()
		return
	end

	local v = rig.root.AssemblyLinearVelocity
	local speed = Vector3.new(v.X, 0, v.Z).Magnitude
	local target = math.clamp(speed / 12, 0, 1)
	rig.amp += (target - rig.amp) * math.min(1, dt * 8)
	skin:Locomotion(dt, rig.amp, 0.45 + speed * 0.055)

	local lookTarget = if model:GetAttribute("Look") then 1 else 0
	local sw = rig.swing
	if sw then
		lookTarget = 0
		local e = now - sw.start
		local W, H, S, R = sw.W, sw.H, sw.S, sw.R
		if e < W then
			local t = e / W
			skin:Blend("Raised", 1 - (1 - t) * (1 - t))
		elseif e < W + H then
			skin:Blend("Raised", 1)
			local p = (e - W) / math.max(H, 0.01)
			skin:Rotate("RightArm", A(math.sin(e * 55) * (0.015 + 0.035 * p) + 0.06 * p, 0, 0))
		elseif e < W + H + S then
			local t = (e - W - H) / S
			skin:Blend("Raised", 1)
			skin:Blend("Slammed", t * t * t)
		elseif e < W + H + S + R then
			local t = (e - W - H - S) / R
			skin:Blend("Slammed", 1)
			skin:Rotate("RightArm", A(math.sin(math.min(t * 4, 1) * math.pi) * 0.12, 0, 0))
		elseif e < W + H + S + R + BLEND_OUT then
			skin:Blend("Slammed", 1 - smooth((e - W - H - S - R) / BLEND_OUT))
		else
			rig.swing = nil
		end
	end
	local sl = rig.slash
	if sl then
		lookTarget = 0
		local C = sl.C
		local e = now - sl.start
		local hit1 = C.windup + C.swing
		local wind2 = hit1 + C.gap
		local hit2 = wind2 + C.swing
		if e < C.windup then
			local t = e / C.windup
			skin:Blend("SlashWind", 1 - (1 - t) * (1 - t))
		elseif e < hit1 then
			skin:Blend("SlashWind", 1)
			skin:Blend("SlashRight", smooth((e - C.windup) / C.swing))
		elseif e < wind2 then
			-- sağ savuruşun ucunda: sol kılıç geride kurulur
			skin:Blend("SlashRight", 1)
			skin:Blend("SlashWind2", smooth((e - hit1) / (C.gap * 0.8)))
		elseif e < hit2 then
			skin:Blend("SlashWind2", 1)
			skin:Blend("SlashLeft", smooth((e - wind2) / C.swing))
		elseif e < hit2 + C.recover then
			local t = (e - hit2) / C.recover
			skin:Blend("SlashLeft", 1 - smooth((t - 0.45) / 0.55))
		else
			rig.slash = nil
		end
	end
	rig.look += (lookTarget - rig.look) * math.min(1, dt * 3)
	local t = now * 0.9 + rig.seed
	if rig.look > 0.01 then
		local yaw = (math.sin(t) * 0.75 + math.sin(t * 2.3) * 0.2) * rig.look
		skin:Rotate("Neck", A(0, yaw * 0.4, 0))
		skin:Rotate("Head", A(math.sin(t * 1.7) * 0.1 * rig.look, yaw * 0.6, 0))
	end
	if not rig.swing and not rig.slash then
		skin:Rotate("Spine1", A(math.sin(now * 1.6 + rig.seed) * 0.03 * (1 - rig.amp), 0, 0)) -- nefes
	end
	skin:Apply()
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
		if rig.skin then
			-- uzaktakiler daha seyrek güncellenir (performans)
			local d = (rig.root.Position - camPos).Magnitude
			rig.acc += dt
			if d <= MAX_DIST and rig.acc >= (if d > 120 then 1 / 15 elseif d > 70 then 1 / 30 else 0) then
				stepSkinned(model, rig, rig.acc, now)
				rig.acc = 0
			end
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
	Remotes.Event("EnemyLeap").OnClientEvent:Connect(onLeap)
	Remotes.Event("EnemyWhirl").OnClientEvent:Connect(onWhirl)
	Remotes.Event("EnemySlash").OnClientEvent:Connect(onSlash)
	Remotes.Event("EnemyKnock").OnClientEvent:Connect(function(dir: Vector3)
		local char = Players.LocalPlayer.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		if not root or root.Anchored then
			return
		end
		-- kısa süre yatay hızı zorla: boss'un altından çıkar, duvara çarparsa durur
		root.AssemblyLinearVelocity = dir * 42 + Vector3.new(0, 24, 0)
		local att = Instance.new("Attachment")
		att.Parent = root
		local lv = Instance.new("LinearVelocity")
		lv.Attachment0 = att
		lv.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane
		lv.PrimaryTangentAxis = Vector3.xAxis
		lv.SecondaryTangentAxis = Vector3.zAxis
		lv.PlaneVelocity = Vector2.new(dir.X, dir.Z) * 42
		lv.MaxForce = root.AssemblyMass * 900
		lv.Parent = att
		Debris:AddItem(att, 0.25)
	end)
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
