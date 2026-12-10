--!nonstrict
-- 3. ada (Shrouded Swamp) atmosferi: oyuncu bataklığa girince alacakaranlık, yeşilimsi sis ve renk ayarı;
-- çıkınca eski ayarlara döner. Sadece bu oyuncunun ekranında değişir. Ayarlar: Config/Swamp.luau (Atmosphere)
-- Başlangıç koyunun içinde sis azalır, ışık ısınır (Config/Swamp.HarborAtmosphere).
-- Ayrıca deniz fenerinin ışığını ve Lanetli Koy'daki girdap halkalarını döndürür (tag "SwampSpin", attribute SpinSpeed = derece/sn).
-- Su rengi RegionWater'da.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Swamp = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Swamp"))
-- 4. ada (Frostbite Fjord) da burada: soğuk mavi ışık, pus ve kar yağışı (Config/Frost.Atmosphere, Frost.Snow)
local Frost = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Frost"))

local SwampAtmosphere = {}

local zone = nil -- nil (normal) | "Swamp" | "Frost"
local inSwamp = false
local inHarbor = false -- başlangıç koyunun içi (sıcak ışık, az sis)
local home -- oyun açılışındaki ışık ayarları
local FADE = TweenInfo.new(2.5, Enum.EasingStyle.Sine)

local function effect(class)
	return Lighting:FindFirstChildOfClass(class)
end

local function snapshot()
	local s = {
		lighting = {
			ClockTime = Lighting.ClockTime,
			Brightness = Lighting.Brightness,
			Ambient = Lighting.Ambient,
			OutdoorAmbient = Lighting.OutdoorAmbient,
			ExposureCompensation = Lighting.ExposureCompensation,
		},
	}
	local atm = effect("Atmosphere")
	if atm then
		s.atm = { Density = atm.Density, Offset = atm.Offset, Color = atm.Color, Decay = atm.Decay, Glare = atm.Glare, Haze = atm.Haze }
	end
	local cc = effect("ColorCorrectionEffect")
	if cc then
		s.cc = { TintColor = cc.TintColor, Saturation = cc.Saturation, Contrast = cc.Contrast, Brightness = cc.Brightness }
	end
	local bloom = effect("BloomEffect")
	if bloom then
		s.bloom = { Intensity = bloom.Intensity, Threshold = bloom.Threshold }
	end
	return s
end

local function swampTarget(harbor)
	local A = Swamp.Atmosphere
	if harbor then
		A = setmetatable(table.clone(Swamp.HarborAtmosphere), { __index = Swamp.Atmosphere })
	end
	return {
		lighting = {
			ClockTime = A.ClockTime,
			Brightness = A.Brightness,
			Ambient = A.Ambient,
			OutdoorAmbient = A.OutdoorAmbient,
			ExposureCompensation = A.ExposureCompensation,
		},
		atm = { Density = A.atmDensity, Offset = A.atmOffset, Color = A.atmColor, Decay = A.atmDecay, Glare = A.atmGlare, Haze = A.atmHaze },
		cc = { TintColor = A.ccTint, Saturation = A.ccSaturation, Contrast = A.ccContrast, Brightness = A.ccBrightness },
		bloom = { Intensity = A.bloomIntensity, Threshold = A.bloomThreshold },
	}
end

local function frostTarget()
	local A = Frost.Atmosphere
	return {
		lighting = {
			ClockTime = A.ClockTime,
			Brightness = A.Brightness,
			Ambient = A.Ambient,
			OutdoorAmbient = A.OutdoorAmbient,
			ExposureCompensation = A.ExposureCompensation,
		},
		atm = { Density = A.atmDensity, Offset = A.atmOffset, Color = A.atmColor, Decay = A.atmDecay, Glare = A.atmGlare, Haze = A.atmHaze },
		cc = { TintColor = A.ccTint, Saturation = A.ccSaturation, Contrast = A.ccContrast, Brightness = A.ccBrightness },
		bloom = { Intensity = A.bloomIntensity, Threshold = A.bloomThreshold },
	}
end

local function regionAt(pos)
	if Frost.Contains(pos) then
		return "Frost"
	elseif Swamp.Contains(pos) then
		return "Swamp"
	end
	return nil
end

-- kar yağışı: kameranın üstünde gezen görünmez kutudan düşen tanecikler (sadece bu oyuncunun ekranında)
local snowPart, snowFx
local function makeSnow()
	snowPart = Instance.new("Part")
	snowPart.Name = "FrostSnow"
	snowPart.Anchored = true
	snowPart.CanCollide = false
	snowPart.CanQuery = false
	snowPart.CanTouch = false
	snowPart.Transparency = 1
	snowPart.Size = Vector3.new(140, 1, 140)
	snowFx = Instance.new("ParticleEmitter")
	snowFx.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	snowFx.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255))
	snowFx.LightEmission = 0.3
	snowFx.Size = NumberSequence.new(0.35)
	snowFx.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(0.85, 0.3), NumberSequenceKeypoint.new(1, 1) })
	snowFx.Lifetime = NumberRange.new(6, 8)
	snowFx.Speed = NumberRange.new(5, 8)
	snowFx.EmissionDirection = Enum.NormalId.Bottom
	snowFx.SpreadAngle = Vector2.new(12, 12)
	snowFx.Acceleration = Vector3.new(1.5, 0, 0.8)
	snowFx.RotSpeed = NumberRange.new(-40, 40)
	snowFx.Rate = 180
	snowFx.Enabled = false
	snowFx.Parent = snowPart
	snowPart.Parent = Workspace.CurrentCamera
end

local function apply(s)
	TweenService:Create(Lighting, FADE, s.lighting):Play()
	for key, class in { atm = "Atmosphere", cc = "ColorCorrectionEffect", bloom = "BloomEffect" } do
		local e = effect(class)
		if e and s[key] then
			TweenService:Create(e, FADE, s[key]):Play()
		end
	end
end

-- girdap halkaları
local spinners = {}
local function track(m)
	if m:IsA("Model") then
		spinners[m] = m:GetPivot()
	end
end

function SwampAtmosphere.Init()
	home = snapshot()
	makeSnow()
	for _, m in CollectionService:GetTagged("SwampSpin") do
		track(m)
	end
	CollectionService:GetInstanceAddedSignal("SwampSpin"):Connect(track)
	CollectionService:GetInstanceRemovedSignal("SwampSpin"):Connect(function(m)
		spinners[m] = nil
	end)

	local acc = 0
	local angle = 0
	RunService.RenderStepped:Connect(function(dt)
		acc += dt
		if acc >= 0.5 then
			acc = 0
			local cam = Workspace.CurrentCamera
			local now = cam and regionAt(cam.CFrame.Position)
			if now ~= zone then
				if zone == nil then
					home = snapshot() -- o anki ayarları sakla (ör. fırtına sonrası)
				end
				zone = now
				inSwamp = now == "Swamp"
				inHarbor = inSwamp and Swamp.InHarbor(cam.CFrame.Position)
				if now == "Swamp" then
					apply(swampTarget(inHarbor))
				elseif now == "Frost" then
					apply(frostTarget())
				else
					apply(home)
				end
			elseif inSwamp then
				local h = Swamp.InHarbor(cam.CFrame.Position)
				if h ~= inHarbor then
					inHarbor = h
					apply(swampTarget(h))
				end
			end
		end
		-- kar: Frost bölgesinde ama mağara zindanının içinde değil (server attribute InDungeon)
		if snowFx then
			local want = zone == "Frost" and Frost.Snow == true and Players.LocalPlayer:GetAttribute("InDungeon") ~= true
			if snowFx.Enabled ~= want then
				snowFx.Enabled = want
			end
		end
		if zone == "Frost" and snowPart then
			local cam = Workspace.CurrentCamera
			if cam then
				if snowPart.Parent ~= cam then
					snowPart.Parent = cam
				end
				local p = cam.CFrame.Position + cam.CFrame.LookVector * 30
				snowPart.CFrame = CFrame.new(p.X, cam.CFrame.Position.Y + 35, p.Z)
			end
		end
		if inSwamp then
			angle += dt
			for m, base in spinners do
				if m.Parent then
					local speed = m:GetAttribute("SpinSpeed") or 30
					m:PivotTo(base * CFrame.Angles(0, math.rad(speed * angle), 0))
				end
			end
		end
	end)
end

return SwampAtmosphere
