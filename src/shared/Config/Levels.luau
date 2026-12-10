--!strict
-- Oyuncu level sistemi (Aralık 2026). Tasarım: "Level Yolu Haritası" sayfası.
-- Server: server/Progress/LevelService.luau   Client: client/UI/LevelBar.luau
--
-- Neyin hangi level'da açıldığı kendi config'inde durur:
--   oltalar  -> Config/Economy.Rods[id].level
--   tekneler -> Config/Boats[id].level
--   adalar   -> Config/SeaMap.Islands[i].playerLevel
--   enchant  -> Config/Enchants.Stations[i].level
-- Burada: XP eğrisi, XP kaynakları ve level ödülleri (para / inci).
local Levels = {}

Levels.MaxLevel = 40

-- Bir sonraki level için gereken XP: Need[L] = L'den L+1'e geçmek için.
-- Hedef süreler (aktif oyun): Level 4 ~10 dk, Level 10 ~45 dk, Level 16 (ilk enchant) ~1.5 saat, Level 25 ~5 saat.
-- Varsayım: dakikada ~45 XP (Warm Waters), ~110 (Mermaid Island), ~220 (Swamp), ~300 (sonrası).
Levels.Need = {
	45, 90, 135, 180, 225, 250, 270, 300, 320, -- 1-9   Warm Waters (her level 1-7 dk)
	880, 920, 990, 1040, 1100, -- 10-14 Mermaid Island (8-10 dk)
	2200, 2400, 2650, 2850, 3100, 3300, 3500, 3750, 3950, 4200, -- 15-24 Shrouded Swamp (10-19 dk)
	6000, 6300, 6600, 6900, 7200, 7500, 7800, 8100, 8400, 8700, 9000, 9300, 9600, 9900, 10200, -- 25-39
}

function Levels.NeedFor(level: number): number
	return Levels.Need[level] or 0 -- 0 = en yüksek level
end

-- XP kaynakları
Levels.FishXP = { Common = 5, Uncommon = 12, Rare = 30, Epic = 75, Legendary = 200 }
Levels.FirstCatchMult = 3 -- bir tür ilk kez tutulunca (koleksiyon kitabına ilk giriş)
Levels.EnemyXP = { SkeletonPirate = 20, Dreadhook = 400, BoneboundWraith = 400, FrostSkeleton = 60, FrostWarden = 400 }
Levels.EnemyDefaultXP = 20
Levels.BossChestXP = { Normal = 40, Gold = 120, Legendary = 400 }
Levels.TreasureChestXP = 40 -- adalardaki hazine sandıkları
Levels.WreckXP = 25 -- batık enkazı kurtarma
Levels.ShipSinkXP = 250 -- top savaşında gemi batırmak
Levels.GateShipXP = 300 -- Mermaid Island kapısının arkasındaki gemiyi batırmak (bir kez)

-- Level ödülleri: [level] = { money = $, pearls = inci }. Her level en az biraz para verir.
-- Olta / tekne / ada / enchant kilitleri ayrıca otomatik duyurulur.
Levels.Rewards = {
	[2] = { money = 100 },
	[3] = { money = 100 },
	[4] = { money = 150 },
	[5] = { money = 200, pearls = 3 },
	[6] = { money = 300 },
	[7] = { money = 400, pearls = 2 },
	[8] = { money = 500 },
	[9] = { money = 600, pearls = 10 },
	[10] = { money = 1000 },
	[11] = { money = 800 },
	[12] = { money = 900, pearls = 5 },
	[13] = { money = 1000 },
	[14] = { money = 1500 },
	[15] = { money = 2000, pearls = 5 },
	[16] = { money = 1500, pearls = 3 }, -- ilk enchant'lar için
	[17] = { money = 2000 },
	[18] = { money = 3000 },
	[19] = { money = 2500 },
	[20] = { money = 4000, pearls = 10 },
	[21] = { money = 3000 },
	[22] = { money = 5000 },
	[23] = { money = 4000 },
	[24] = { money = 5000, pearls = 10 },
	[25] = { money = 10000, pearls = 10 },
}
-- 26 ve sonrası: level × 400 para, her 5 level'da 10 inci
function Levels.RewardFor(level: number): { money: number?, pearls: number? }
	local r = Levels.Rewards[level]
	if r then
		return r
	end
	if level > 25 then
		return { money = level * 400, pearls = if level % 5 == 0 then 10 else nil }
	end
	return {}
end

-- Bu level'da açılan şeyler (isim listesi). Server (level atlama ekranı) ve client (level haritası) kullanır.
-- Bu level'da açılanlar, haritada görsel kart olarak: { kind = "island"|"boat"|"rod"|"enchant", id, name, rarity? }
function Levels.UnlockItems(level: number): { any }
	local Config = script.Parent
	local Economy = require(Config:WaitForChild("Economy")) :: any
	local Boats = require(Config:WaitForChild("Boats")) :: any
	local SeaMap = require(Config:WaitForChild("SeaMap")) :: any
	local Enchants = require(Config:WaitForChild("Enchants")) :: any
	local out = {}
	for _, isl in SeaMap.Islands do
		if isl.playerLevel == level then
			table.insert(out, { kind = "island", id = isl.id, name = isl.name })
		end
	end
	for _, id in Boats.ShopOrder do
		local b = Boats[id]
		if b and b.level == level and level > 1 then
			table.insert(out, { kind = "boat", id = id, name = b.displayName })
		end
	end
	for _, id in Economy.RodOrder do
		local d = Economy.Rods[id]
		if d and d.level == level then
			table.insert(out, { kind = "rod", id = id, name = d.displayName, rarity = d.rarity })
		end
	end
	for _, st in Enchants.Stations do
		if st.level == level then
			table.insert(out, { kind = "enchant", id = st.name, name = "Enchant " .. st.name })
		end
	end
	return out
end

function Levels.UnlocksAt(level: number): { string }
	local out = {}
	for _, it in Levels.UnlockItems(level) do
		table.insert(out, it.name)
	end
	return out
end

-- Harita bölgeleri: adanın açıldığı level'dan başlar (Config/SeaMap playerLevel)
Levels.Zones = {
	{ from = 1, name = "Warm Waters", color = Color3.fromRGB(40, 170, 200) },
	{ from = 10, name = "Mermaid Island", color = Color3.fromRGB(255, 120, 150) },
	{ from = 15, name = "Shrouded Swamp", color = Color3.fromRGB(110, 160, 90) },
	{ from = 28, name = "Frostbite Fjord", color = Color3.fromRGB(150, 210, 240) },
	{ from = 35, name = "Ashen Caldera", color = Color3.fromRGB(240, 110, 60) },
}
Levels.MapLookahead = 3 -- haritada mevcut level'dan sonra kaç level görünür (gerisi sisli)

return Levels
