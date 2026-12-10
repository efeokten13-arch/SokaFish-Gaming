--!nonstrict
-- Enchant istasyonu (Ada 3, Workspace.Swamp.EnchantScene):
--   * Örsün yanında ProximityPrompt (E) -> client'a "OpenEnchant" (arayüz client/UI/EnchantUI)
--   * "EnchantRequest"(kind, itemId, tier, onay) -> sahiplik, mesafe, inci kontrolü
--     -> 3 çekiç vuruşu (Config/Enchants.Hammer): ilk ıskada zincir biter
--     -> şans = masa şansı × vuruş çarpanı -> seviye çekilir -> eşyaya kaydedilir
--     -> client'a "EnchantSequence" (örs sahnesi sonucu gösterir)
-- Etkiler (hasar, olta şansı) henüz bağlı değil; şimdilik çekiliş, kayıt ve parlama.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = Shared:WaitForChild("Config")
local Remotes = require(Shared:WaitForChild("Remotes"))
local Enchants = require(Config:WaitForChild("Enchants"))
local Swords = require(Config:WaitForChild("Swords"))
local Economy = require(Config:WaitForChild("Economy"))
local EnchantGlow = require(Shared:WaitForChild("EnchantGlow"))

local Server = script.Parent.Parent
local DataService = require(Server.Data.DataService)
local LevelService = require(Server.Progress.LevelService)
local SwordService = require(Server.Combat.SwordService)

local EnchantService = {}

local MAX_DISTANCE = 30 -- örse bu kadar yakın olmalı
-- Örs sahnesinin süresi (client/UI/EnchantUI ile aynı zamanlama): giriş + vuruşlar + makara + sonuç kartı.
-- Bu süre bitmeden yeni enchant yok; parlama ve sunucu duyurusu sahne bitince.
local function sequenceTime(hitCount: number, level: number): number
	return 1.2 + hitCount * 1.45 + 0.4 + (2.2 + 0.25 * level) + 0.7 + 4.3
end
local ANNOUNCE_LEVEL = 6 -- bu seviye ve üstü (Mythic, Secret) herkese duyurulur

local rng = Random.new()
local busyUntil: { [Player]: number } = {}
local anvil: BasePart? = nil

local function findAnvil(): BasePart?
	local swamp = Workspace:FindFirstChild("Swamp")
	local scene = swamp and swamp:FindFirstChild("EnchantScene")
	local model = scene and scene:FindFirstChild("AnvilBlade")
	return model and model:FindFirstChildWhichIsA("BasePart", true)
end

local function owns(player: Player, data, kind: string, itemId: string): boolean
	if kind == "Sword" then
		return SwordService.Owns(player, itemId)
	elseif kind == "Rod" then
		if not (Economy.Rods :: any)[itemId] then
			return false
		end
		return data.rod == itemId or table.find(data.ownedRods, itemId) ~= nil
	end
	return false
end

local function near(player: Player): boolean
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	return root ~= nil and anvil ~= nil and (root.Position - anvil.Position).Magnitude <= MAX_DISTANCE
end

-- 3 çekiç vuruşu: ilk ıskada biter. Dönüş: vuruş listesi, şanslı vuruş sayısı
local function rollHits(): ({ boolean }, number)
	local hits, lucky = {}, 0
	for i, chance in Enchants.Hammer.chances do
		if rng:NextNumber() < chance then
			lucky += 1
			hits[i] = true
		else
			hits[i] = false
			break
		end
	end
	return hits, lucky
end

local function request(player: Player, kind: any, itemId: any, tier: any, confirm: any)
	if type(kind) ~= "string" or type(itemId) ~= "string" or type(tier) ~= "number" then
		return false, "Invalid request"
	end
	local data = DataService.Get(player)
	local station = Enchants.Stations[tier]
	if not data or not station then
		return false, "Invalid request"
	end
	if (busyUntil[player] or 0) > os.clock() then
		return false, "The blacksmith is still working"
	end
	if not near(player) then
		return false, "Get closer to the anvil"
	end
	if not owns(player, data, kind, itemId) then
		return false, "You don't own that item"
	end
	local pool = Enchants.PoolForItem(kind, itemId, Swords)
	if not pool then
		return false, "This item can't be enchanted"
	end
	if LevelService.Level(player) < ((station :: any).level or 1) then
		return false, "Reach Level " .. (station :: any).level .. " to use " .. station.name
	end
	if (data.pearls or 0) < station.cost then
		return false, "Not enough pearls"
	end
	data.enchants = data.enchants or {}
	local key = kind .. ":" .. itemId
	local old = data.enchants[key]
	-- eski enchant Rare veya üstüyse önce onay iste
	if old and old.level >= 3 and confirm ~= true then
		return false, "confirm"
	end

	data.pearls -= station.cost
	local hits, lucky = rollHits()
	local mult = Enchants.Hammer.mult[lucky]
	local luck = station.luck * mult
	local minLevel = if lucky >= #Enchants.Hammer.chances then Enchants.Hammer.minLevelAt3 else nil
	local level = Enchants.RollLevel(rng, luck, minLevel)
	local ench = pool[level]
	data.enchants[key] = { id = ench.id, level = level }

	local seqTime = sequenceTime(#hits, level)
	busyUntil[player] = os.clock() + seqTime - 0.5
	DataService.Push(player)
	Remotes.Event("EnchantSequence"):FireClient(player, {
		kind = kind,
		itemId = itemId,
		hits = hits,
		lucky = lucky,
		mult = mult,
		luck = luck,
		level = level,
		enchantId = ench.id,
		displayName = ench.displayName,
		oldLevel = old and old.level or nil,
	})
	-- elde tutuluyorsa parlama sahne bitince değişsin
	task.delay(seqTime - 1, function()
		if player.Parent then
			EnchantGlow.Refresh(player, data.enchants)
		end
	end)
	-- çok nadir sonuç: sahne bitince tüm sunucuya duyuru
	if level >= ANNOUNCE_LEVEL then
		local tier = Enchants.Tiers[level]
		task.delay(seqTime, function()
			local text = string.format("✦ %s enchanted %s (%s)!", player.DisplayName, ench.displayName, tier.name)
			for _, p in Players:GetPlayers() do
				DataService.Notify(p, text, tier.color)
			end
		end)
	end
	return true, "ok"
end

function EnchantService.Init()
	Remotes.Function("EnchantRequest").OnServerInvoke = request
	Players.PlayerRemoving:Connect(function(p)
		busyUntil[p] = nil
	end)

	task.spawn(function()
		-- sahne place dosyasında; harita kurulumu bitene kadar bekle
		local t = 0
		while not anvil and t < 60 do
			anvil = findAnvil()
			if not anvil then
				t += task.wait(1)
			end
		end
		if not anvil then
			warn("[EnchantService] Örs bulunamadı (Workspace.Swamp.EnchantScene.AnvilBlade)")
			return
		end
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "EnchantPrompt"
		prompt.ActionText = "Enchant"
		prompt.ObjectText = "Blacksmith"
		prompt.KeyboardKeyCode = Enum.KeyCode.E
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = 12
		prompt.RequiresLineOfSight = false
		prompt.Parent = anvil
		prompt.Triggered:Connect(function(player)
			Remotes.Event("OpenEnchant"):FireClient(player)
		end)
	end)
end

return EnchantService
