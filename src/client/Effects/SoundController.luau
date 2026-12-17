--!nonstrict
-- Sesler (client): kasaba müziği, balık sesleri. Yağmur/gök gürültüsü StormClouds içinde.
-- Ayarlar: Config/Audio.luau
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Audio = require(Shared:WaitForChild("Config"):WaitForChild("Audio"))
local Atoll = require(Shared:WaitForChild("Config"):WaitForChild("Atoll"))
local Swamp = require(Shared:WaitForChild("Config"):WaitForChild("Swamp"))
local Frost = require(Shared:WaitForChild("Config"):WaitForChild("Frost"))
local Dungeon = require(Shared:WaitForChild("Config"):WaitForChild("Dungeon"))
local Remotes = require(Shared:WaitForChild("Remotes"))

local SoundController = {}

local player = Players.LocalPlayer
local music: Sound
local baseVolume = Audio.MusicStartVolume
local stormy = false

local function setMusicVolume(v, time)
	TweenService:Create(music, TweenInfo.new(time or 2), { Volume = v }):Play()
end

local ducked = false -- görev müziği (QuestMusic) çalarken ada müziği susar
local currentRegionId: string? = nil -- şu anki bölge (aşağıda güncellenir)
local updateOcean: (string) -> () -- aşağıda tanımlanır (SetStormy kullanır)

local function targetVolume()
	if ducked then
		return 0
	end
	return if stormy then Audio.MusicStormVolume else baseVolume
end

-- Tek seferlik ses (2D)
function SoundController.Play(id: string?, volume: number?, pitch: number?)
	if not id or id == "" then
		return nil
	end
	local s = Instance.new("Sound")
	s.SoundId = id
	s.Volume = volume or 0.6
	s.PlaybackSpeed = pitch or 1
	s.Parent = SoundService
	s:Play()
	s.Ended:Once(function()
		s:Destroy()
	end)
	task.delay(15, function()
		if s.Parent then
			s:Destroy()
		end
	end)
	return s
end

-- StormClouds çağırır: oyuncu bulutun altına girip çıkınca müzik kısılır/açılır
function SoundController.SetStormy(on: boolean)
	if on == stormy then
		return
	end
	stormy = on
	if music then
		setMusicVolume(targetVolume(), 1.5)
	end
	if currentRegionId then
		updateOcean(currentRegionId)
	end
end

function SoundController.IsStormy(): boolean
	return stormy
end

-- Ada müzikleri ------------------------------------------------------------
-- Oyuncunun bulunduğu bölge: Coral = atol (RegionWater ile aynı kural), diğer adalar
-- Workspace.SeaMapDestinations.<id> parçasına yakınlıkla, hiçbiri değilse Warm.
local function currentRegion(): string
	local cam = Workspace.CurrentCamera
	local pos = cam and cam.CFrame.Position or Vector3.zero
	-- 4. ada zindanı: boss arenası ve peri çeşmesi kendi müziğini çalar
	local function inRoom(R): boolean
		local d = pos - Dungeon.Base
		return d.X > R.x0 - 4 and d.X < R.x1 + 4 and d.Z > R.z0 - 4 and d.Z < R.z1 + 4 and d.Y > -15 and d.Y < R.height + 15
	end
	if inRoom(Dungeon.Rooms.Arena) then
		return "FrostArena"
	end
	if inRoom(Dungeon.Rooms.Fountain) then
		return "FrostFountain"
	end
	if Frost.Contains(pos) then
		return "Frost"
	end
	if Swamp.Contains(pos) then
		return "Swamp"
	end
	if pos.X > Atoll.RegionMinX then
		return "Coral"
	end
	local dest = Workspace:FindFirstChild("SeaMapDestinations")
	if dest then
		for id in Audio.IslandMusic or {} do
			if id ~= "Warm" and id ~= "Coral" then
				local p = dest:FindFirstChild(id)
				if p and p:IsA("BasePart") and (p.Position - pos).Magnitude < (Audio.IslandRadius or 1200) then
					return id
				end
			end
		end
	end
	return "Warm"
end

local function listFor(region: string): { string }
	local out = {}
	local l = (Audio.IslandMusic or {})[region]
	for _, id in (if type(l) == "string" then { l } else l or {}) do
		if id ~= "" then
			table.insert(out, id)
		end
	end
	if #out == 0 and region ~= "Warm" then
		return listFor("Warm")
	end
	if #out == 0 then
		for _, id in Audio.Music or {} do
			if id ~= "" then
				table.insert(out, id)
			end
		end
	end
	return out
end

local trackIndex = {}

local function playRegion(region: string)
	currentRegionId = region
	local list = listFor(region)
	if #list == 0 then
		return
	end
	-- aynı parça zaten çalıyorsa (ör. müziği olmayan ada Warm'ınkine düştü) kesme
	if music and music.Parent and table.find(list, music.SoundId) then
		return
	end
	local i = (trackIndex[region] or 0) % #list + 1
	trackIndex[region] = i
	local s = Instance.new("Sound")
	s.Name = "Music_" .. region
	s.SoundId = list[i]
	s.Volume = 0
	s.Looped = #list == 1
	s.Parent = SoundService
	s.Ended:Connect(function()
		if music == s and #list > 1 then
			local j = trackIndex[region] % #list + 1
			trackIndex[region] = j
			s.SoundId = list[j]
			s.TimePosition = 0
			s:Play()
		end
	end)
	s:Play()
	local old = music
	music = s
	local fade = TweenInfo.new(Audio.MusicCrossfade or 2.5)
	TweenService:Create(s, fade, { Volume = targetVolume() }):Play()
	if old then
		local t = TweenService:Create(old, fade, { Volume = 0 })
		t.Completed:Connect(function()
			old:Destroy()
		end)
		t:Play()
	end
end

-- Okyanus ortam sesi: Audio.OceanRegions'taki adalarda çalar, diğerlerinde söner
local ocean: Sound? = nil
updateOcean = function(region: string)
	if not ocean then
		return
	end
	local on = (Audio.OceanRegions or {})[region] == true
	local vol = ((Audio.Volumes or {}).OceanShore or 0.3) * (if stormy then 0.5 else 1)
	TweenService:Create(ocean, TweenInfo.new(Audio.MusicCrossfade or 2.5), { Volume = if on then vol else 0 }):Play()
end

-- 4. ada ortam sesleri: dışarıda rüzgar (FrostWind), zindanın içinde mağara uğultusu (CaveAmbience)
local frostAmb: { [string]: Sound } = {}
local frostTarget: { [string]: number } = {}
local function updateFrostAmbience(region: string)
	local inside = player:GetAttribute("InDungeon") == true
	local frosty = region == "Frost" or region == "FrostArena" or region == "FrostFountain"
	local want = {
		FrostWind = if frosty and not inside then ((Audio.Volumes or {}).FrostWind or 0.14) * (if stormy then 0.5 else 1) else 0,
		CaveAmbience = if frosty and inside then ((Audio.Volumes or {}).CaveAmbience or 0.3) * (if region == "FrostFountain" then 0.5 else 1) else 0,
	}
	for name, vol in want do
		local id = (Audio :: any)[name]
		if type(id) == "string" and id ~= "" then
			local s = frostAmb[name]
			if not s then
				s = Instance.new("Sound")
				s.Name = name
				s.SoundId = id
				s.Looped = true
				s.Volume = 0
				s.Parent = SoundService
				s:Play()
				frostAmb[name] = s
			end
			if frostTarget[name] ~= vol then
				frostTarget[name] = vol
				TweenService:Create(s, TweenInfo.new(Audio.MusicCrossfade or 2.5), { Volume = vol }):Play()
			end
		end
	end
end

-- Görev müziği SoundService'e "QuestMusic" adıyla eklenir (Combat/GateCinematics): o sürece ada müziğini kıs
local function watchQuestMusic()
	local function onSound(c: Instance)
		if not c:IsA("Sound") or c.Name ~= "QuestMusic" then
			return
		end
		ducked = true
		setMusicVolume(0, 1.5)
		local function release()
			if ducked then
				ducked = false
				if music then
					setMusicVolume(targetVolume(), 3)
				end
			end
		end
		c.Destroying:Connect(release)
		c.AncestryChanged:Connect(function(_, parent)
			if parent == nil then
				release()
			end
		end)
	end
	for _, c in SoundService:GetChildren() do
		onSound(c)
	end
	SoundService.ChildAdded:Connect(onSound)
end

local function startMusic()
	watchQuestMusic()
	if Audio.OceanShore and Audio.OceanShore ~= "" then
		ocean = Instance.new("Sound")
		ocean.Name = "OceanAmbience"
		ocean.SoundId = Audio.OceanShore
		ocean.Looped = true
		ocean.Volume = 0
		ocean.Parent = SoundService
		ocean:Play()
	end
	playRegion(currentRegion())
	updateOcean(currentRegion())
	-- ilk girişten bir süre sonra kısılsın
	task.delay(Audio.MusicFadeAfter, function()
		baseVolume = Audio.MusicVolume
		if music then
			setMusicVolume(targetVolume(), 4)
		end
	end)
	-- saniyede bir bölge kontrolü
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 1 then
			return
		end
		acc = 0
		local r = currentRegion()
		if r ~= currentRegionId then
			playRegion(r)
			updateOcean(r)
		end
		updateFrostAmbience(r)
	end)
end

-- Config/Audio'daki isimle çal (ses seviyesi Audio.Volumes'tan). Küçük perde farkı tekrarı doğal yapar.
local lastPlayed = {}
function SoundController.Sfx(name: string, minGap: number?)
	local now = os.clock()
	if minGap and lastPlayed[name] and now - lastPlayed[name] < minGap then
		return nil
	end
	lastPlayed[name] = now
	local vols = Audio.Volumes or {}
	return SoundController.Play(Audio[name], vols[name] or 0.5, 0.96 + math.random() * 0.08)
end

-- Bütün butonlara otomatik tıklama sesi (Audio.NoClickGuis hariç, ya da NoClickSound attribute'u olanlar)
local function hookButton(b: Instance)
	if not b:IsA("GuiButton") or b:GetAttribute("ClickHooked") then
		return
	end
	local sg = b:FindFirstAncestorWhichIsA("ScreenGui")
	if sg and table.find(Audio.NoClickGuis or {}, sg.Name) then
		return
	end
	b:SetAttribute("ClickHooked", true)
	b.Activated:Connect(function()
		if not b:GetAttribute("NoClickSound") then
			SoundController.Sfx("UIClick", 0.05)
		end
	end)
end

-- Menü açılış/kapanış sesleri: Audio.MenuGuis listesindeki ScreenGui (Enabled) ya da çerçeveyi (Visible) izler
local function hookMenu(inst: Instance)
	local path
	for _, p in Audio.MenuGuis or {} do
		local sgName, frameName = string.match(p, "^([^/]+)/?(.*)$")
		if frameName == "" and inst:IsA("ScreenGui") and inst.Name == sgName then
			path = "Enabled"
		elseif frameName ~= "" and inst:IsA("GuiObject") and inst.Name == frameName
			and inst.Parent and inst.Parent.Name == sgName then
			path = "Visible"
		end
	end
	if not path or inst:GetAttribute("MenuHooked") then
		return
	end
	inst:SetAttribute("MenuHooked", true)
	local was = (inst :: any)[path]
	inst:GetPropertyChangedSignal(path):Connect(function()
		local now = (inst :: any)[path]
		if now ~= was then
			was = now
			SoundController.Sfx(if now then "UIOpen" else "UIClose", 0.15)
		end
	end)
end

local function watchGui()
	local pg = player:WaitForChild("PlayerGui")
	local function hook(d)
		hookButton(d)
		hookMenu(d)
	end
	for _, d in pg:GetDescendants() do
		hook(d)
	end
	pg.DescendantAdded:Connect(hook)
end

-- Bildirim rengine göre ses: kırmızı = hata, altın = para (CoinBurst zaten çalar), diğerleri = ding
local function onNotify(_text, color)
	if typeof(color) == "Color3" then
		local r, g, b = color.R * 255, color.G * 255, color.B * 255
		if r > 200 and g < 175 and b < 160 then
			SoundController.Sfx("ErrorBonk", 0.3)
			return
		end
		if r > 230 and g > 180 and b < 140 then
			return
		end
	end
	SoundController.Sfx("NotifyDing", 0.4)
end

function SoundController.Init()
	startMusic()
	task.spawn(watchGui)
	Remotes.Event("Notify").OnClientEvent:Connect(onNotify)
	-- satış (pazar ve havuz TV'si): para sesi
	Remotes.Event("CoinBurst").OnClientEvent:Connect(function()
		SoundController.Sfx("SellCoins", 0.2)
	end)
	-- balık kaçtı / zamanlama kaçtı
	Remotes.Event("FishingEnded").OnClientEvent:Connect(function(reason)
		if reason == "early" or reason == "late" or reason == "escaped" then
			SoundController.Sfx("FishEscape", 0.3)
		elseif reason == "full" or reason == "far" then
			SoundController.Sfx("ErrorBonk", 0.3)
		end
	end)
	-- balık vurdu: su sesi
	Remotes.Event("FishBite").OnClientEvent:Connect(function()
		SoundController.Play(Audio.Splash, 0.5, 1.15)
	end)
	-- balık tutuldu: su sesi + kısa müzik; fırtınadaysa gök gürültüsü de
	Remotes.Event("FishCaught").OnClientEvent:Connect(function()
		SoundController.Play(Audio.Splash, 0.7, 0.9)
		task.delay(0.15, function()
			SoundController.Play(Audio.CatchJingle, 0.45)
		end)
		if stormy then
			SoundController.Play(Audio.StormCatch, 0.8, 1.1)
		end
	end)
end

return SoundController
