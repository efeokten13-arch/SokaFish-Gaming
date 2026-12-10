--!nonstrict
-- 3. ada (Shrouded Swamp) atmosferi: oyuncu bataklığa girince alacakaranlık, yeşilimsi sis ve renk ayarı;
-- çıkınca eski ayarlara döner. Sadece bu oyuncunun ekranında değişir. Ayarlar: Config/Swamp.luau (Atmosphere)
-- Başlangıç koyunun içinde sis azalır, ışık ısınır (Config/Swamp.HarborAtmosphere).
-- Ayrıca deniz fenerinin ışığını ve Lanetli Koy'daki girdap halkalarını döndürür (tag "SwampSpin", attribute SpinSpeed = derece/sn).
-- Su rengi RegionWater'da.
local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Swamp = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Swamp"))

local SwampAtmosphere = {}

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
			local now = cam ~= nil and Swamp.Contains(cam.CFrame.Position)
			if now ~= inSwamp then
				inSwamp = now
				inHarbor = now and Swamp.InHarbor(cam.CFrame.Position)
				if now then
					home = snapshot() -- o anki ayarları sakla (ör. fırtına sonrası)
					apply(swampTarget(inHarbor))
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
