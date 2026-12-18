--!nonstrict
-- IceBlockClient: hazine odasının buz duvarını (server/Frost/IceBlock) sadece bu oyuncunun ekranında eritir.
-- Oyuncu attribute FrostIceMelted = true olunca: buz erir (buhar + ses), içinden geçilir, düğme gizlenir.
-- Attribute silinince (zindandan çıkış / ölüm) buz geri gelir.
local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer

local Audio
pcall(function()
	Audio = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Audio"))
end)

local function playMelt(at: BasePart)
	local id = Audio and (Audio :: any).IceMelt
	if type(id) == "string" and id ~= "" then
		local s = Instance.new("Sound")
		s.SoundId = id
		s.Volume = (Audio.Volumes and (Audio.Volumes :: any).IceMelt) or 0.8
		s.RollOffMaxDistance = 120
		s.Parent = at
		s:Play()
		Debris:AddItem(s, 10)
	end
	local steam = Instance.new("ParticleEmitter")
	steam.Texture = "rbxasset://textures/particles/smoke_main.dds"
	steam.Color = ColorSequence.new(Color3.fromRGB(235, 245, 255))
	steam.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 1) })
	steam.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2), NumberSequenceKeypoint.new(1, 6) })
	steam.Lifetime = NumberRange.new(1.5, 2.5)
	steam.Speed = NumberRange.new(2, 5)
	steam.SpreadAngle = Vector2.new(60, 60)
	steam.EmissionDirection = Enum.NormalId.Top
	steam.Rate = 0
	steam.Parent = at
	steam:Emit(45)
	local fire = Instance.new("ParticleEmitter")
	fire.Texture = "rbxasset://textures/particles/fire_main.dds"
	fire.Color = ColorSequence.new(Color3.fromRGB(255, 170, 70), Color3.fromRGB(255, 230, 140))
	fire.LightEmission = 1
	fire.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.5), NumberSequenceKeypoint.new(1, 0) })
	fire.Lifetime = NumberRange.new(0.5, 0.9)
	fire.Speed = NumberRange.new(3, 6)
	fire.SpreadAngle = Vector2.new(80, 80)
	fire.Rate = 0
	fire.Parent = at
	fire:Emit(30)
	Debris:AddItem(steam, 4)
	Debris:AddItem(fire, 4)
end

local function apply(model: Instance, animate: boolean)
	local isMelted = player:GetAttribute("FrostIceMelted") == true
	local main = model:IsA("Model") and model.PrimaryPart
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			-- ilk seferde server'daki asıl değerleri sakla
			if d:GetAttribute("OrigT") == nil then
				d:SetAttribute("OrigT", d.Transparency)
				d:SetAttribute("OrigC", d.CanCollide)
			end
			if isMelted then
				d.CanCollide = false
				if animate then
					TweenService:Create(d, TweenInfo.new(1.4, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Transparency = 1 }):Play()
				else
					d.Transparency = 1
				end
			else
				d.Transparency = d:GetAttribute("OrigT")
				d.CanCollide = d:GetAttribute("OrigC")
			end
		elseif d:IsA("ProximityPrompt") then
			d.Enabled = not isMelted
		elseif d:IsA("PointLight") then
			d.Enabled = not isMelted
		end
	end
	if isMelted and animate and main then
		playMelt(main)
	end
end

local function track(model: Instance)
	apply(model, false)
	-- StreamingEnabled: sonradan yüklenen parçalar da doğru duruma gelsin
	model.DescendantAdded:Connect(function()
		task.defer(apply, model, false)
	end)
end

for _, m in CollectionService:GetTagged("DungeonIceBlock") do
	track(m)
end
CollectionService:GetInstanceAddedSignal("DungeonIceBlock"):Connect(track)

player:GetAttributeChangedSignal("FrostIceMelted"):Connect(function()
	for _, m in CollectionService:GetTagged("DungeonIceBlock") do
		apply(m, true)
	end
end)
