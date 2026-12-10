--!strict
-- Oyuncu level sistemi (server). Ayarlar: Config/Levels.luau
--   LevelService.AddXP(player, miktar, sebep)  -> XP ver, gerekirse level atlat, ödülü ver
--   LevelService.Level(player)                 -> oyuncunun level'ı
--   LevelService.Check(player, gereken, ne)    -> level yetiyor mu (yetmiyorsa bildirim gösterir)
-- Veri: data.level, data.xp (DataService). Client: LevelUp / XPGain remote'ları (client/UI/LevelBar).
--
-- Studio testi (command bar, Server):
--   game.ServerStorage.DevLevel:Invoke(game.Players:GetPlayers()[1], "xp", 500)   -> 500 XP ver
--   game.ServerStorage.DevLevel:Invoke(game.Players:GetPlayers()[1], "set", 15)   -> level'ı 15 yap (ödülsüz)

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = Shared:WaitForChild("Config")
local Levels = require(Config:WaitForChild("Levels"))
local Remotes = require(Shared:WaitForChild("Remotes"))

local DataService = require(script.Parent.Parent.Data.DataService)

local RED = Color3.fromRGB(255, 120, 110)

local LevelService = {}

function LevelService.Level(player: Player): number
	local data = DataService.Get(player) :: any
	return if data then data.level or 1 else 1
end

-- gereken level yetiyor mu? Yetmiyorsa "Reach Level X to ..." bildirimi
function LevelService.Check(player: Player, need: number?, what: string?): boolean
	if not need or need <= 1 then
		return true
	end
	if LevelService.Level(player) >= need then
		return true
	end
	DataService.Notify(player, "Reach Level " .. need .. (if what then " to unlock " .. what else "") .. "!", RED)
	return false
end

function LevelService.UnlocksAt(level: number): { string }
	return Levels.UnlocksAt(level)
end

local function levelUp(player: Player, data: any)
	data.level += 1
	local level = data.level
	local reward = Levels.RewardFor(level)
	if reward.money and reward.money > 0 then
		DataService.Give(player, "money", reward.money)
	end
	if reward.pearls and reward.pearls > 0 then
		DataService.Give(player, "pearls", reward.pearls)
	end
	Remotes.Event("LevelUp"):FireClient(player, level, {
		money = reward.money or 0,
		pearls = reward.pearls or 0,
		unlocks = LevelService.UnlocksAt(level),
	})
end

function LevelService.AddXP(player: Player, amount: number, reason: string?)
	local data = DataService.Get(player) :: any
	amount = math.floor(amount + 0.5)
	if not data or amount <= 0 then
		return
	end
	data.level = data.level or 1
	data.xp = (data.xp or 0) + amount
	Remotes.Event("XPGain"):FireClient(player, amount, reason)
	while data.level < Levels.MaxLevel and data.xp >= Levels.NeedFor(data.level) do
		data.xp -= Levels.NeedFor(data.level)
		levelUp(player, data)
	end
	if data.level >= Levels.MaxLevel then
		data.xp = 0
	end
	DataService.Push(player)
end

-- Balık tutulunca: nadirliğe göre XP, tür ilk kez tutulduysa x3
function LevelService.OnFish(player: Player, rarity: string, firstTime: boolean)
	local xp = (Levels.FishXP :: any)[rarity] or 0
	if firstTime then
		xp *= Levels.FirstCatchMult
	end
	LevelService.AddXP(player, xp, if firstTime then "New fish!" else nil)
end

function LevelService.OnEnemyKilled(players: { Player }, enemyType: string)
	local xp = (Levels.EnemyXP :: any)[enemyType] or Levels.EnemyDefaultXP
	for _, p in players do
		LevelService.AddXP(p, xp)
	end
end

function LevelService.Init()
	if RunService:IsStudio() then
		local dev = Instance.new("BindableFunction")
		dev.Name = "DevLevel"
		dev.OnInvoke = function(player: Player, action: string, n: number)
			local data = DataService.Get(player) :: any
			if not data then
				return "no data"
			end
			if action == "set" then
				data.level = math.clamp(math.floor(n), 1, Levels.MaxLevel)
				data.xp = 0
				DataService.Push(player)
			else
				LevelService.AddXP(player, n, "Dev")
			end
			return data.level, data.xp
		end
		dev.Parent = ServerStorage
	end
end

return LevelService
