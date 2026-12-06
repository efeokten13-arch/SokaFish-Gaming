--!strict
-- Olta 3D modelini Part'lardan kodla üretir. Renkler Config/Economy.luau -> Rods[...].look
-- Olta -Z yönünde uzanır. Handle = PrimaryPart (tutma noktası).
-- Uçta "TipAttachment" var: misina (Beam) buraya bağlanır.
--
-- Kullanım: local rod = RodModelBuilder.Build("IronRod")
-- Önce ReplicatedStorage.Assets.Rods.<id> 3D modeli aranır (Handle + Mesh + TipAttachment).
-- Bulunamazsa aşağıdaki basit Part oltası çizilir.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = script.Parent
local Economy = require(Shared:WaitForChild("Config"):WaitForChild("Economy"))

local RodModelBuilder = {}

local TweenService = game:GetService("TweenService")

-- Efsanevi üstü oltalar için efekt (Economy.Rods[id].fx = { color, accent }):
--   * gövde boyunca 3 noktadan yavaşça yükselen yumuşak sis
--   * ince, süzülen parlak parçacıklar (accent rengi karışık)
--   * gövdenin ortasında yavaşça nabız gibi parlayıp sönen ışık
-- Noktalar Handle -> TipAttachment hattı üzerinde, bu yüzden her boyda doğru yerde.
local function addFx(model: Model, fx: any)
	local handle = model.PrimaryPart
	local tip = model:FindFirstChild("TipAttachment", true) :: Attachment?
	if not handle or not tip then
		return
	end
	local color: Color3 = fx.color or Color3.fromRGB(150, 70, 255)
	local accent: Color3 = fx.accent or color
	local tipPos = tip.WorldPosition
	local function point(name: string, f: number): Attachment
		local a = Instance.new("Attachment")
		a.Name = name
		a.WorldPosition = handle.Position:Lerp(tipPos, f)
		a.Parent = handle
		return a
	end
	local len = (tipPos - handle.Position).Magnitude
	local k = math.clamp(len / 8, 0.6, 1.6) -- boyutlar oltanın boyuyla ölçeklensin

	for i, f in { 0.3, 0.6, 0.9 } do
		local mist = Instance.new("ParticleEmitter")
		mist.Name = "Mist"
		mist.Texture = "rbxasset://textures/particles/smoke_main.dds"
		mist.Color = ColorSequence.new(color, color:Lerp(Color3.new(0, 0, 0), 0.35))
		mist.LightEmission = 0.45
		mist.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.72), NumberSequenceKeypoint.new(1, 1) })
		mist.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6 * k), NumberSequenceKeypoint.new(1, 1.8 * k) })
		mist.Lifetime = NumberRange.new(1.6, 2.6)
		mist.Rate = 5
		mist.Speed = NumberRange.new(0.3, 0.8)
		mist.SpreadAngle = Vector2.new(180, 180)
		mist.Acceleration = Vector3.new(0, 0.6, 0)
		mist.Drag = 1.5
		mist.Rotation = NumberRange.new(0, 360)
		mist.RotSpeed = NumberRange.new(-20, 20)
		mist.LockedToPart = false
		mist.Parent = point("FxMist" .. i, f)
	end

	local sp = Instance.new("ParticleEmitter")
	sp.Name = "Motes"
	sp.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	sp.Color = ColorSequence.new(accent, color)
	sp.LightEmission = 1
	sp.LightInfluence = 0
	sp.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.2, 0.15), NumberSequenceKeypoint.new(1, 1) })
	sp.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.18 * k), NumberSequenceKeypoint.new(1, 0.05 * k) })
	sp.Lifetime = NumberRange.new(1.2, 2.2)
	sp.Rate = 7
	sp.Speed = NumberRange.new(0.4, 1.2)
	sp.SpreadAngle = Vector2.new(180, 180)
	sp.Acceleration = Vector3.new(0, 0.9, 0)
	sp.Drag = 0.8
	sp.Parent = point("FxMotes", 0.75)

	local glow = Instance.new("PointLight")
	glow.Name = "PulseLight"
	glow.Color = color
	glow.Range = 7 * k
	glow.Brightness = 0.6
	glow.Shadows = false
	glow.Parent = point("FxLight", 0.65)
	TweenService:Create(glow, TweenInfo.new(1.6, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Brightness = 2.2 }):Play()
end

local function newPart(model: Model, name: string, size: Vector3, color: Color3, reflect: number): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Reflectance = reflect
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.Anchored = false
	p.Parent = model
	return p
end

local function template(rodId: string): Model?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local folder = assets and assets:FindFirstChild("Rods")
	local t = folder and folder:FindFirstChild(rodId)
	if t and t:IsA("Model") and t.PrimaryPart then
		return t
	end
	return nil
end

-- 3D modelin kendi boyu (Handle'dan uca)
local function templateLength(m: Model): number
	local att = m:FindFirstChild("TipAttachment", true) :: Attachment?
	return if att then math.abs(att.Position.Z) / 0.88 else 8
end

-- length verilirse olta o boya ölçeklenir (elde / vitrinde farklı boy için)
function RodModelBuilder.Build(rodId: string, length: number?): Model
	local rods = Economy.Rods :: any
	local def = rods[rodId] or rods[Economy.StarterRod]
	local t = template(rodId) or template(Economy.StarterRod)
	if t then
		local model = t:Clone()
		model.Name = "Rod"
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") then
				d.Anchored = false
				d.CanCollide = false
				d.CanQuery = false
				d.CanTouch = false
				d.Massless = true
			end
		end
		local want = length or def.length
		if want then
			model:ScaleTo(model:GetScale() * want / templateLength(t))
		end
		if def.fx then
			addFx(model, def.fx)
		end
		return model
	end
	local look = def.look
	local reflect = look.reflect or 0

	local model = Instance.new("Model")
	model.Name = "Rod"

	local handle = newPart(model, "Handle", Vector3.new(0.22, 0.22, 1.1), look.handle, 0)
	handle.CFrame = CFrame.new()
	model.PrimaryPart = handle

	local function add(name: string, size: Vector3, color: Color3, offset: CFrame, shape: Enum.PartType?): Part
		local p = newPart(model, name, size, color, reflect)
		if shape then
			p.Shape = shape
		end
		p.CFrame = offset
		local w = Instance.new("WeldConstraint")
		w.Part0 = handle
		w.Part1 = p
		w.Parent = p
		return p
	end

	add("Reel", Vector3.new(0.32, 0.32, 0.32), look.reel, CFrame.new(0, -0.22, -0.2), Enum.PartType.Ball)
	add("Shaft", Vector3.new(0.12, 0.12, 3), look.shaft, CFrame.new(0, 0, -0.55 - 1.5))
	local tip = add("Tip", Vector3.new(0.07, 0.07, 2.5), look.shaft, CFrame.new(0, 0, -3.55 - 1.25))

	local att = Instance.new("Attachment")
	att.Name = "TipAttachment"
	att.Position = Vector3.new(0, 0, -1.25)
	att.Parent = tip

	if def.fx then
		addFx(model, def.fx)
	end
	return model
end

return RodModelBuilder
