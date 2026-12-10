--!nonstrict
-- Enchant'lı kılıç / oltaya nadirlik renginde parlama ekler (server'da çağrılır, herkes görür).
-- Şimdilik sadece ışık + parıltı; seviyeye özel görünüşler (Config/Enchants.Visuals) sonra.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Enchants = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Enchants"))

local EnchantGlow = {}

local SPARKLE = "rbxasset://textures/particles/sparkles_main.dds"

-- Modelin en uzun parçası (kılıç ağzı / olta sapı): parlama oraya
local function mainPart(model: Model): BasePart?
	local best, size = nil, 0
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			local m = d.Size.Magnitude
			if m > size then
				best, size = d, m
			end
		end
	end
	return best
end

function EnchantGlow.Clear(model: Instance?)
	if not model then
		return
	end
	for _, d in model:GetDescendants() do
		if d:GetAttribute("EnchantGlow") then
			d:Destroy()
		end
	end
end

-- level: 1..7 (Enchants.Tiers). nil = parlamayı kaldır
function EnchantGlow.Apply(model: Model?, level: number?)
	if not model then
		return
	end
	EnchantGlow.Clear(model)
	local tier = level and Enchants.Tiers[level]
	local part = mainPart(model)
	if not tier or not part then
		return
	end
	local strength = level / #Enchants.Tiers -- 0.14 .. 1

	local light = Instance.new("PointLight")
	light:SetAttribute("EnchantGlow", true)
	light.Color = tier.color
	light.Range = 4 + 6 * strength
	light.Brightness = 0.6 + 1.6 * strength
	light.Shadows = false
	light.Parent = part

	local e = Instance.new("ParticleEmitter")
	e:SetAttribute("EnchantGlow", true)
	e.Texture = SPARKLE
	e.Color = ColorSequence.new(tier.color)
	e.LightEmission = 1
	e.LightInfluence = 0
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.12 + 0.12 * strength), NumberSequenceKeypoint.new(1, 0) })
	e.Lifetime = NumberRange.new(0.5, 1)
	e.Rate = math.floor(3 + 14 * strength)
	e.Speed = NumberRange.new(0.2, 0.8)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Shape = Enum.ParticleEmitterShape.Box
	e.Parent = part
end

-- Oyuncunun elindeki kılıç / olta için kayıtlı enchant'ı uygula
function EnchantGlow.Refresh(player: Player, enchants: { [string]: any }?)
	local char = player.Character
	if not char then
		return
	end
	enchants = enchants or {}
	local sword = char:FindFirstChild("Sword")
	if sword and sword:IsA("Model") then
		local e = enchants["Sword:" .. tostring(sword:GetAttribute("SwordId"))]
		EnchantGlow.Apply(sword, e and e.level)
	end
	local rod = char:FindFirstChild("Rod")
	if rod and rod:IsA("Model") then
		local e = enchants["Rod:" .. tostring(rod:GetAttribute("RodId"))]
		EnchantGlow.Apply(rod, e and e.level)
	end
end

return EnchantGlow
