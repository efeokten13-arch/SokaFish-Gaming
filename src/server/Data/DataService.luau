--!strict
-- Oyuncu verisi: yükle, kaydet, eriş, client'a gönder.
-- Basit DataStore sürümü. İleride ProfileStore'a geçmek önerilir (session lock, veri kaybını önler).
-- NOT: Studio'da kayıt için Game Settings -> Security -> "Enable Studio Access to API Services" açık olmalı.
--      Kapalıysa oyun varsayılan veriyle çalışır, sadece kaydedilmez.
--
-- Client'a giden veri formatı (HUD ve envanter bunu kullanır):
--   {
--     money = 1250, pearls = 7, wood = 12, metal = 3,   -- altın, inci (2. para), malzemeler (çantada yer kaplamaz)
--     storage = { "Cod", "SeaBass" },   -- teknedeki balık id'leri
--     slots = 3,                        -- teknenin slot sayısı
--     protectedSlots = 1,
--     pool = { "Cod" },                 -- havuzdaki balık id'leri
--     poolCapacity = 6,
--     boat = "Kayak", rod = "BranchRod", ownedRods = { "BranchRod" }, bait = "BasicBait",
--   }
-- Veri değiştiren her server kodu sonunda DataService.Push(player) çağırmalı.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = Shared:WaitForChild("Config")
local Economy = require(Config:WaitForChild("Economy"))
local Boats = require(Config:WaitForChild("Boats"))
local Levels = require(Config:WaitForChild("Levels"))
local Remotes = require(Shared:WaitForChild("Remotes"))

local store = DataStoreService:GetDataStore("PlayerData_v1")

export type PlayerData = {
	money: number,
	pearls: number, -- 2. para birimi (sandıklar, nadir balıklar). Büyü, gemi yükseltme, en pahalı oltalar
	wood: number, -- malzeme (sandık, batık gemi enkazı)
	metal: number, -- malzeme (sandık, batık gemi enkazı)
	boat: string,
	rod: string,
	bait: string,
	storage: { string },
	pool: { string },
	ownedBoats: { string },
	ownedRods: { string },
	caught: { [string]: number }, -- koleksiyon kitabı: tür -> tutulan sayı
	tutorial: number, -- 0 = başlamadı, 1 = ada alındı, 2 = tekne alındı
	guide: number?, -- rehber adımı (GuideService): 0 başlamadı, 1 olta, 2 tekne, 3 balık, 4 havuz, 5 bitti
	introDone: boolean?, -- yaşlı balıkçının giriş öğreticisi bitti mi (bitene kadar ada/harita butonları kapalı)
	mermaidDone: boolean?, -- deniz kızı Marina'nın 2. ada öğreticisi bitti mi
	practiceDone: boolean?, -- kapı arkasındaki atış görevinde düşman gemisini batırdı mı
	hasGateKey: boolean?, -- kale kapısının anahtarı (deniz kızı görevinin ödülü, Map/MermaidService)
	mermaidQuest: number?, -- deniz kızı görevi: nil/0 başlamadı, 1 sürüyor, 2 bitti (anahtar verildi)
	mqGiven: { string }?, -- Marina'ya teslim edilenler: "fish" | "shell" | "necklace"
	hasNecklace: boolean?, -- sandıktan çıkan kolye çantada (henüz teslim edilmedi)
	hasShell: boolean?, -- parlayan kabuk çantada (henüz teslim edilmedi)
	shellSpot: number?, -- parlayan kabuğun bu oyuncu için hangi hilal adada olduğu (1-4)
	necklaceTries: number?, -- görev sürerken kolyesiz açılan sandık sayısı
	island3Unlocked: boolean?,
	goldenBlessing: boolean?, -- tapınakta Epic balık feda edildi: sonraki tutulan balık Golden Fish (Map/AltarService) -- atış görevi bitti, 3. ada açıldı (3. ada henüz yapılmadı)
	enchants: { [string]: { id: string, level: number } }?, -- "Sword:RustyCutlass" / "Rod:BranchRod" -> enchant (Shop/EnchantService)
	level: number?, -- oyuncu level'ı (Progress/LevelService, Config/Levels)
	xp: number?, -- bu level içindeki XP
	starterGrant: boolean?, -- eski kayıtlara bir kez başlangıç parası vermek için
	poolLevel: number?, -- havuz kapasitesi yükseltmesi (Economy.PoolUpgradeCosts), kapasite = PoolCapacity + poolLevel
	lastOnline: number,
}

local function defaultData(): PlayerData
	return {
		money = Economy.StartingMoney,
		pearls = 0,
		wood = 0,
		metal = 0,
		boat = Boats.Starter,
		rod = Economy.StarterRod,
		bait = "BasicBait",
		storage = {},
		pool = {},
		ownedBoats = {},
		ownedRods = {}, -- ilk olta Rod Shop'tan bedava alınır (rehber adımı 1)
		caught = {},
		level = 1,
		xp = 0,
		guide = 0,
		tutorial = 0,
		lastOnline = os.time(),
	}
end

local DataService = {}
local cache: { [Player]: PlayerData } = {}

function DataService.Get(player: Player): PlayerData?
	return cache[player]
end

-- Client'a gönderilecek kopya
function DataService.Payload(player: Player): any
	local data = cache[player]
	if not data then
		return nil
	end
	local boat = (Boats :: any)[data.boat]
	return {
		money = data.money,
		pearls = data.pearls or 0,
		wood = data.wood or 0,
		metal = data.metal or 0,
		goldenBlessing = data.goldenBlessing == true,
		mermaidQuest = data.mermaidQuest or 0,
		mqGiven = table.clone(data.mqGiven or {}),
		hasNecklace = data.hasNecklace == true,
		hasShell = data.hasShell == true,
		shellSpot = data.shellSpot,
		hasGateKey = data.hasGateKey == true,
		storage = table.clone(data.storage),
		slots = if boat then boat.slots else 3,
		protectedSlots = Boats.ProtectedSlots,
		pool = table.clone(data.pool),
		poolCapacity = Economy.PoolCapacityFor(data.poolLevel),
		poolLevel = data.poolLevel or 0,
		boat = data.boat,
		ownedBoats = table.clone(data.ownedBoats),
		caught = table.clone(data.caught),
		introDone = data.introDone == true,
		guide = data.guide or 0,
		ownedRods = table.clone(data.ownedRods),
		rod = data.rod,
		bait = data.bait,
		enchants = table.clone(data.enchants or {}),
		level = data.level or 1,
		xp = data.xp or 0,
		xpNeed = Levels.NeedFor(data.level or 1),
		fireJars = (data :: any).fireJars or 0, -- 4. ada: buz deliği eritme kavanozu (Frost/FrostService)
	}
end

-- Güncel veriyi oyuncunun client'ına gönder
function DataService.Push(player: Player)
	local payload = DataService.Payload(player)
	if payload then
		Remotes.Event("DataUpdated"):FireClient(player, payload)
	end
end

-- Eşya / para ver (Config/Items.Defs'teki alan: money, pearls, wood, metal). Push ayrıca çağrılmalı.
function DataService.Give(player: Player, field: string, amount: number)
	local data = cache[player]
	if not data or amount == 0 then
		return
	end
	local d = data :: any
	d[field] = math.max(0, (d[field] or 0) + amount)
end

-- Oyuncuya kısa bildirim gönder (HUD gösterir)
function DataService.Notify(player: Player, text: string, color: Color3?)
	Remotes.Event("Notify"):FireClient(player, text, color)
end

-- Veri yüklenene kadar bekler (en fazla 10 sn)
function DataService.Wait(player: Player): PlayerData?
	local t = 0
	while not cache[player] and t < 10 and player.Parent do
		t += task.wait(0.1)
	end
	return cache[player]
end

local function load(player: Player)
	local ok, result = pcall(function()
		return store:GetAsync(tostring(player.UserId))
	end)
	local data = defaultData()
	if ok and type(result) == "table" then
		for k, v in result do
			(data :: any)[k] = v
		end
	elseif not ok then
		warn("Veri yüklenemedi (Studio'da API erişimi kapalı olabilir):", player.Name, result)
	end
	-- tekneler satılık olmadan önce kaydolmuş oyuncu: ilk kayığı alabilsin diye bir kez başlangıç parası
	if not data.starterGrant then
		data.money = math.max(data.money, Economy.StartingMoney)
		data.starterGrant = true
	end
	-- öğretici / rehber eklenmeden önceki kayıtlar: ada almış oyuncu öğreticiyi tekrar görmesin, oltası olsun
	local legacy = type(result) == "table" and result.guide == nil
	if data.introDone == nil then
		data.introDone = (data.tutorial or 0) >= 1
	end
	if legacy then
		data.guide = if data.introDone then 5 else 0
	end
	-- olta listesi değişti: eski kayıttaki olmayan oltalar başlangıç oltasına döner
	if type(data.ownedRods) ~= "table" then
		data.ownedRods = {}
	end
	local valid = {}
	for _, id in data.ownedRods do
		if (Economy.Rods :: any)[id] and not table.find(valid, id) then
			table.insert(valid, id)
		end
	end
	if legacy and not table.find(valid, Economy.StarterRod) then
		table.insert(valid, 1, Economy.StarterRod)
	end
	data.ownedRods = valid
	-- level sistemi gelmeden önceki kayıtlar: sahip olunan tekne / olta / ada kadar level verilir (açtıkları kilitlenmesin)
	if type(result) == "table" and result.level == nil then
		local lv = 1
		for _, id in data.ownedRods do
			lv = math.max(lv, (Economy.Rods :: any)[id].level or 1)
		end
		for _, id in data.ownedBoats or {} do
			local b = (Boats :: any)[id]
			lv = math.max(lv, if b then b.level or 1 else 1)
		end
		if data.island3Unlocked then
			lv = math.max(lv, 15)
		end
		data.level, data.xp = lv, 0
	end
	if not table.find(valid, data.rod) then
		data.rod = Economy.StarterRod
	end
	-- GEÇİCİ test hediyesi (tek sefer): listedeki test hesabına Lv 30, +1M para, +1000 inci. Testten sonra silinecek.
	local d = data :: any
	if player.Name == "SokaFish1907" and not d.testGrant30 then
		d.testGrant30 = true
		data.level = math.max(data.level or 1, 30)
		data.xp = 0
		data.money += 1000000
		data.pearls = (data.pearls or 0) + 1000
		task.delay(5, function()
			DataService.Notify(player, "Lv 30, +1M money, +1000 pearls (test)")
		end)
	end
	cache[player] = data
	DataService.Push(player)
end

local function save(player: Player)
	local data = cache[player]
	if not data then
		return
	end
	data.lastOnline = os.time()
	local ok, err = pcall(function()
		store:SetAsync(tostring(player.UserId), data)
	end)
	if not ok then
		warn("Veri kaydedilemedi:", player.Name, err)
	end
end

function DataService.Init()
	Players.PlayerAdded:Connect(load)
	-- Server başlamadan önce girmiş oyuncular (Studio'da sık olur)
	for _, p in Players:GetPlayers() do
		if not cache[p] then
			task.spawn(load, p)
		end
	end

	Players.PlayerRemoving:Connect(function(p)
		save(p)
		cache[p] = nil
	end)
	game:BindToClose(function()
		for _, p in Players:GetPlayers() do
			save(p)
		end
	end)

	-- Client "verimi ver" derse: yüklenene kadar en fazla 10 sn bekle
	Remotes.Function("GetPlayerData").OnServerInvoke = function(player: Player)
		local t = 0
		while not cache[player] and t < 10 do
			t += task.wait(0.1)
		end
		return DataService.Payload(player)
	end

	task.spawn(function()
		while true do
			task.wait(Economy.AutosaveSeconds)
			for _, p in Players:GetPlayers() do
				save(p)
			end
		end
	end)
end

return DataService
