--!nonstrict
-- Sesler (client): kasaba müziği, balık sesleri. Yağmur/gök gürültüsü StormClouds içinde.
-- Ayarlar: Config/Audio.luau
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Audio = require(Shared:WaitForChild("Config"):WaitForChild("Audio"))
local Remotes = require(Shared:WaitForChild("Remotes"))

local SoundController = {}

local player = Players.LocalPlayer
local music: Sound
local baseVolume = Audio.MusicStartVolume
local stormy = false

local function setMusicVolume(v, time)
	TweenService:Create(music, TweenInfo.new(time or 2), { Volume = v }):Play()
end

local function targetVolume()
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
end

function SoundController.IsStormy(): boolean
	return stormy
end

local function startMusic()
	music = Instance.new("Sound")
	music.Name = "TownMusic"
	music.Volume = Audio.MusicStartVolume
	music.Looped = false
	music.Parent = SoundService
	local i = 0
	local function nextTrack()
		i = i % #Audio.Music + 1
		music.SoundId = Audio.Music[i]
		music.TimePosition = 0
		music:Play()
	end
	music.Ended:Connect(nextTrack)
	nextTrack()
	-- ilk girişten bir süre sonra kısılsın
	task.delay(Audio.MusicFadeAfter, function()
		baseVolume = Audio.MusicVolume
		setMusicVolume(targetVolume(), 4)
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
