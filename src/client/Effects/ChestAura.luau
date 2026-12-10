--!nonstrict
-- Yerdeki boss sandığının çevresi: hafif parıltı + yerde yavaşça akan sis (nadirliğin renginde, Config/Chests -> color / power).
-- Sadece bu client'ta çizilir; sandığın modeline parça eklemez (açılış animasyonu modelin ölçüsünü kullanır).
-- BossChestReveal her sandık için attach çağırır; sandık silinince kendiliğinden temizlenir.
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Chests = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Chests"))

local ChestAura = {}

local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local GLINT = "rbxasset://textures/particles/sparkles_main.dds"
local LAND_TIME = 0.75 -- sandığın düşüp yere oturması (server BossLoot.FALL)

local function seq(...)
	local k = {}
	for _, p in { ... } do
		table.insert(k, NumberSequenceKeypoint.new(p[1], p[2], p[3] or 0))
	end
	return NumberSequence.new(k)
end

function ChestAura.attach(chest: Model)
	local R = Chests.Rarities[chest:GetAttribute("Rarity")]
	if not R then
		return
	end
	task.wait(LAND_TIME)
	if not chest.Parent then
		return
	end
	local size = chest:GetExtentsSize()
	local w = math.max(size.X, size.Z)

	local area = Instance.new("Part")
	area.Name = "ChestAura"
	area.Anchored, area.CanCollide, area.CanQuery, area.CanTouch, area.CastShadow = true, false, false, false, false
	area.Transparency = 1
	area.Size = Vector3.new(w * 1.5, 0.3, w * 1.5)
	area.CFrame = chest:GetPivot() + Vector3.new(0, 0.5, 0)

	local soft = R.color:Lerp(Color3.new(1, 1, 1), 0.25)
	-- alçak sis: yerde yayılır, yükselmez
	local mist = Instance.new("ParticleEmitter")
	mist.Texture = SMOKE
	mist.Color = ColorSequence.new(soft, R.color)
	mist.LightEmission = 0.25
	mist.LightInfluence = 0.1
	mist.Brightness = 1.6
	mist.Transparency = seq({ 0, 1 }, { 0.25, 0.55, 0.05 }, { 0.7, 0.68, 0.05 }, { 1, 1 })
	mist.Size = seq({ 0, w * 0.5 }, { 1, w, w * 0.1 })
	mist.Squash = seq({ 0, -0.6 }, { 1, -0.9 }) -- yassı bulut
	mist.Lifetime = NumberRange.new(3.5, 5)
	mist.Rate = 7 + 4 * R.power
	mist.Speed = NumberRange.new(0.5, 1.1)
	mist.Shape = Enum.ParticleEmitterShape.Cylinder
	mist.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	mist.EmissionDirection = Enum.NormalId.Right
	mist.SpreadAngle = Vector2.new(0, 180)
	mist.Rotation = NumberRange.new(-12, 12)
	mist.RotSpeed = NumberRange.new(-5, 5)
	mist.Drag = 0.3
	mist.Parent = area

	-- seyrek, yavaş yükselen ışıltı
	local glint = Instance.new("ParticleEmitter")
	glint.Texture = GLINT
	glint.Color = ColorSequence.new(soft)
	glint.LightEmission = 1
	glint.LightInfluence = 0
	glint.Transparency = seq({ 0, 1 }, { 0.3, 0.35 }, { 1, 1 })
	glint.Size = seq({ 0, 0.15 }, { 0.4, 0.35 }, { 1, 0 })
	glint.Lifetime = NumberRange.new(1.8, 2.8)
	glint.Rate = 3 + 3 * R.power
	glint.Speed = NumberRange.new(0.8, 1.8)
	glint.EmissionDirection = Enum.NormalId.Top
	glint.SpreadAngle = Vector2.new(15, 15)
	glint.Parent = area

	-- yavaş nabız atan ışık
	local light = Instance.new("PointLight")
	light.Color = R.color
	light.Range = 7 + w
	light.Brightness = 0.5
	light.Shadows = false
	light.Parent = area
	TweenService:Create(light, TweenInfo.new(1.7, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Brightness = 1.2 + 0.8 * R.power }):Play()
	area.Parent = Workspace

	local conn
	conn = chest.AncestryChanged:Connect(function(_, parent)
		if parent then
			return
		end
		conn:Disconnect()
		mist.Enabled, glint.Enabled = false, false
		TweenService:Create(light, TweenInfo.new(0.5), { Brightness = 0 }):Play()
		Debris:AddItem(area, 5)
	end)
end

return ChestAura
