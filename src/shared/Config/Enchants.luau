--!strict
-- Kılıç enchant'ları (TASLAK). Tasarım: docs/swords-and-enchants.md
-- Henüz oyuna bağlı DEĞİL: istasyon, çevirme (roll), etkiler ve görseller sonra yazılacak.
--
-- Yapı:
--   * Her kılıcın bir teması var (Config/Swords.Defs[id].theme). Tema = o kılıcın enchant havuzu.
--   * Her havuzda 7 seviye: 1 = Sharpness (ortak, tüm kılıçlarda), 2–7 = o temaya özel.
--   * Özel enchant'lar kılıçlar arasında kesişmez.
--   * Görünüşü SEVİYE belirler (Visuals), rengi kılıcın themeColor'ı.
--
-- Sayılar (value, duration, cooldown...) yer tutucu; olasılıklar (Tiers[n].oneIn) henüz kesin değil.
local Enchants = {}

-- Seviyeler. oneIn = "1 in X" temel olasılık (TASLAK, sonra kesinleşecek).
-- luckPow: şans bu seviyeyi ne kadar büyütür (balıktaki gibi: ağırlık × şans^luckPow).
Enchants.Tiers = {
	{ name = "Common", oneIn = 2, luckPow = 0, color = Color3.fromRGB(200, 200, 200) },
	{ name = "Uncommon", oneIn = 10, luckPow = 0.25, color = Color3.fromRGB(90, 200, 90) },
	{ name = "Rare", oneIn = 100, luckPow = 0.5, color = Color3.fromRGB(70, 140, 255) },
	{ name = "Epic", oneIn = 1000, luckPow = 0.7, color = Color3.fromRGB(170, 80, 255) },
	{ name = "Legendary", oneIn = 10000, luckPow = 0.85, color = Color3.fromRGB(255, 190, 40) },
	{ name = "Mythic", oneIn = 100000, luckPow = 1, color = Color3.fromRGB(255, 70, 90) },
	{ name = "Secret", oneIn = 600000, luckPow = 1, color = Color3.fromRGB(80, 255, 230) },
}

-- Etki gücü kılıca göre ölçeklenir (tier 1–5). Nadir enchant'lı başlangıç kılıcı üst kılıçları geçmesin.
Enchants.SwordPower = { 0.6, 0.75, 0.9, 1.0, 1.1 }

-- Görünüş: her seviye bir öncekinin üstüne ekler. Renk = kılıcın themeColor'ı.
Enchants.Visuals = {
	{}, -- 1: değişiklik yok (sadece ismin rengi)
	{ edgeGlow = true }, -- 2: kılıç ağzında hafif parlama
	{ edgeGlow = true, trail = true }, -- 3: + savurma izi
	{ edgeGlow = true, trail = true, motes = true }, -- 4: + süzülen parçacıklar
	{ edgeGlow = true, trail = true, motes = true, pulseLight = true, hitFx = true }, -- 5: + nabız ışık + vuruş efekti
	{ edgeGlow = true, trail = true, motes = true, pulseLight = true, hitFx = true, aura = true }, -- 6: + oyuncu aurası
	{ edgeGlow = true, trail = true, motes = true, pulseLight = true, hitFx = true, aura = true, retexture = true, announce = true, killFx = true }, -- 7: + yeni doku + sunucu duyurusu + öldürme efekti
}

-- Ortak enchant (her havuzun 1. seviyesi)
local Sharpness = { id = "Sharpness", displayName = "Sharpness", effect = "damageMult", value = 1.15 }

-- Tema havuzları: [2..7] o temaya özel. hard = kodlaması zor (en sona).
Enchants.Pools = {
	Scrap = { -- Rusty Cutlass: yeni oyuncuya ekonomi ve yardımcı etkiler
		Sharpness,
		{ id = "Jagged", displayName = "Jagged", effect = "bleed", dps = 2, duration = 3 },
		{ id = "Scavenger", displayName = "Scavenger", effect = "killGold", mult = 1.5 },
		{ id = "Quickdraw", displayName = "Quickdraw", effect = "attackSpeed", mult = 1.2 },
		{ id = "Brawler", displayName = "Brawler", effect = "thrustInterrupt", cooldown = 6 },
		{ id = "LuckyHook", displayName = "Lucky Hook", effect = "pearlDrop", chance = 0.1 },
		{ id = "Tetanus", displayName = "Tetanus", effect = "poisonStack", stacks = 5, burst = 30, cooldown = 4 },
	},
	Frost = { -- Steel Cutlass
		Sharpness,
		{ id = "Chill", displayName = "Chill", effect = "slow", mult = 0.85, duration = 2 },
		{ id = "IceEdge", displayName = "Ice Edge", effect = "bonusVsSlowed", mult = 1.25 },
		{ id = "FrostGuard", displayName = "Frost Guard", effect = "damageReduction", mult = 0.8, duration = 1.5 },
		{ id = "IceShard", displayName = "Ice Shard", effect = "thrustProjectile", damageMult = 0.6, range = 18 },
		{ id = "Shatter", displayName = "Shatter", effect = "slowedKillBurst", radius = 8, slow = 0.7 },
		{ id = "Permafrost", displayName = "Permafrost", effect = "freeze", everyHits = 8, duration = 1.5, cooldown = 8 },
	},
	Powder = { -- Captain's Cutlass
		Sharpness,
		{ id = "Ember", displayName = "Ember", effect = "burn", dps = 3, duration = 3 },
		{ id = "PowderBurn", displayName = "Powder Burn", effect = "bonusVsBurning", mult = 1.25 },
		{ id = "Flintlock", displayName = "Flintlock", effect = "thrustShot", damageMult = 0.8, range = 14, cooldown = 3 },
		{ id = "Broadside", displayName = "Broadside", effect = "comboCone", damageMult = 0.7, range = 10, angle = 60 },
		{ id = "PowderKeg", displayName = "Powder Keg", effect = "killExplosion", radius = 10, damageMult = 0.8 },
		{ id = "DragonsBreath", displayName = "Dragon's Breath", effect = "fireWave", damageMult = 0.4, range = 12, cooldown = 2 },
	},
	Curse = { -- Bone Cleaver: savaşta hayatta kalma
		Sharpness,
		{ id = "Leech", displayName = "Leech", effect = "lifesteal", fraction = 0.05 },
		{ id = "Hex", displayName = "Hex", effect = "curse", mult = 1.2, duration = 4 },
		{ id = "Dread", displayName = "Dread", effect = "fear", chance = 0.15, duration = 1.5, cooldown = 8 },
		{ id = "SoulHarvest", displayName = "Soul Harvest", effect = "killHealSpeed", heal = 15, speedMult = 1.2, duration = 3 },
		{ id = "PhantomStep", displayName = "Phantom Step", effect = "thrustPhase", distance = 10, cooldown = 5, hard = true },
		{ id = "UndyingCrew", displayName = "Undying Crew", effect = "raiseAlly", duration = 10, cooldown = 20, hard = true },
	},
	Tide = { -- Tidecaller: balıkçılığa geri bağlanır
		Sharpness,
		{ id = "Riptide", displayName = "Riptide", effect = "pull", force = 15 },
		{ id = "SeaSpray", displayName = "Sea Spray", effect = "splash", radius = 6, damageMult = 0.3 },
		{ id = "Stormcall", displayName = "Stormcall", effect = "chainLightning", targets = 3, damageMult = 0.5, cooldown = 3 },
		{ id = "TidalWave", displayName = "Tidal Wave", effect = "comboWave", range = 12, knockback = 40 },
		{ id = "FishersBlessing", displayName = "Fisher's Blessing", effect = "fishLuck", mult = 1.15 },
		{ id = "KrakensWrath", displayName = "Kraken's Wrath", effect = "tentacleRoot", radius = 8, duration = 2, cooldown = 10, hard = true },
	},
}

-- Kılıcın havuzu (Swords.Defs[id].theme üzerinden)
function Enchants.PoolFor(theme: string): { any }?
	return (Enchants.Pools :: any)[theme]
end

-- ============================================================
-- ENCHANT İSTASYONU (Ada 3, Workspace.Swamp.EnchantScene)
-- Akış: kürsüde E -> arayüz (Kılıç / Olta sekmesi, eşya, tier) -> Enchant
--       -> demirci örse 3 kez vurur. Her vuruş şanslı ya da ıska; ilk ıskada zincir biter.
--       -> şans = tier şansı × vuruş çarpanı -> seviye çekilir (Tiers[n].oneIn, luckPow)
-- Etkiler (hasar, olta şansı vs.) henüz bağlı değil: şimdilik çekiliş, kayıt ve görünüm.
-- ============================================================

-- Masa kademeleri: daha pahalı = daha yüksek taban şans
Enchants.Stations = {
	-- level = bu masayı kullanmak için gereken oyuncu level'ı (Config/Levels)
	{ name = "Tier I - Apprentice", cost = 1, luck = 1, level = 16 },
	{ name = "Tier II - Voyager", cost = 3, luck = 3, level = 20 },
	{ name = "Tier III - Master", cost = 5, luck = 10, level = 25 },
}

-- Çekiç vuruşları: chances[i] = önceki vuruşlar şanslıyken i. vuruşun şanslı gelme olasılığı.
-- 3'ü birden ≈ 1/96. mult[k] = k şanslı vuruşta şans çarpanı.
-- minLevelAt3 = 3 şanslı vuruşta en az bu seviye (3 = Rare, 1 in 100) garanti.
Enchants.Hammer = {
	chances = { 1 / 3, 1 / 4, 1 / 8 },
	mult = { [0] = 1, 5, 10, 50 },
	minLevelAt3 = 3,
}

-- Olta havuzu (7 seviye). Etkiler henüz bağlı değil; şimdilik sadece parlama.
Enchants.RodPool = {
	{ id = "Lure", displayName = "Lure", effect = "biteSpeed", mult = 1.15 },
	{ id = "Luck", displayName = "Luck", effect = "fishLuck", mult = 1.1 },
	{ id = "Strength", displayName = "Strength", effect = "reelEase", mult = 1.2 },
	{ id = "Shiny", displayName = "Shiny", effect = "shinyChance", mult = 1.5 },
	{ id = "DoubleCatch", displayName = "Double Catch", effect = "doubleCatch", chance = 0.1 },
	{ id = "PearlFinder", displayName = "Pearl Finder", effect = "pearlDrop", chance = 0.05 },
	{ id = "KrakensCall", displayName = "Kraken's Call", effect = "krakenBite", chance = 0.02 },
}

-- "Sword" | "Rod" + eşya id -> o eşyanın havuzu
function Enchants.PoolForItem(kind: string, itemId: string, swordsCfg: any): { any }?
	if kind == "Rod" then
		return Enchants.RodPool
	end
	local def = swordsCfg and swordsCfg.Defs[itemId]
	return def and Enchants.PoolFor(def.theme) or nil
end

-- Seviye olasılıkları (0..1). luck = toplam şans çarpanı. minLevel altı sıfırlanır.
function Enchants.LevelOdds(luck: number, minLevel: number?): { number }
	local w, sum = {}, 0
	for i, t in Enchants.Tiers do
		local v = if i < (minLevel or 1) then 0 else (1 / t.oneIn) * (luck ^ t.luckPow)
		w[i] = v
		sum += v
	end
	for i = 1, #w do
		w[i] /= sum
	end
	return w
end

-- Örs sahnesinin zamanlaması (sn). Client (UI/EnchantUI) oynatır, server (EnchantService) aynı süreyi bekler.
-- intro / perHit, Effects/EnchantScene'deki SEQ_INTRO / SEQ_HIT ile aynı olmalı.
Enchants.Timing = {
	intro = 1.2, -- eşya örse gelir
	perHit = 1.45, -- her çekiç vuruşu
	pause = 0.4, -- vuruşlardan sonra kısa bekleme
	rollerBase = 2.0, -- makara süresi = rollerBase + rollerPerLevel × seviye (nadir sonuç = biraz daha uzun gerilim)
	rollerPerLevel = 0.2,
	landPause = 0.6, -- makara durduktan sonra
	-- sonuç gösterisi: Common/Uncommon kısa, Rare/Epic orta, Legendary ve üstü gösterişli
	reveal = { 1.6, 1.6, 2.6, 2.6, 4.0, 4.0, 4.0 },
	fadeOut = 0.35,
}

function Enchants.RollerTime(level: number): number
	local T = Enchants.Timing
	return T.rollerBase + T.rollerPerLevel * level
end

function Enchants.RevealTime(level: number): number
	return Enchants.Timing.reveal[level] or 2.6
end

-- Bütün sahnenin süresi (hitCount = yapılan vuruş sayısı, ıska dahil)
function Enchants.SequenceTime(hitCount: number, level: number): number
	local T = Enchants.Timing
	return T.intro + hitCount * T.perHit + T.pause + Enchants.RollerTime(level) + T.landPause + Enchants.RevealTime(level) + T.fadeOut
end

-- Çekiçte tam k şanslı vuruş gelme olasılığı (k = 0..3). İlk ıskada zincir biter (EnchantService.rollHits).
function Enchants.HammerOdds(): { [number]: number }
	local c = Enchants.Hammer.chances
	local res = {}
	local reach = 1 -- buraya kadar hepsi şanslı gelme olasılığı
	for k = 0, #c do
		if k < #c then
			res[k] = reach * (1 - c[k + 1])
			reach *= c[k + 1]
		else
			res[k] = reach
		end
	end
	return res
end

-- Bir masada her seviyenin GERÇEK olasılığı (0..1), çekiç bonusu dahil.
-- Server'ın çekilişiyle (EnchantService.request) birebir aynı hesap; arayüz bunu gösterir.
function Enchants.EffectiveOdds(stationLuck: number): { number }
	local eff = {}
	for i = 1, #Enchants.Tiers do
		eff[i] = 0
	end
	local all = #Enchants.Hammer.chances
	for k, pk in Enchants.HammerOdds() do
		local minLevel = if k >= all then Enchants.Hammer.minLevelAt3 else nil
		local o = Enchants.LevelOdds(stationLuck * Enchants.Hammer.mult[k], minLevel)
		for i, p in o do
			eff[i] += pk * p
		end
	end
	return eff
end

-- Seviye çek (rng: Random)
function Enchants.RollLevel(rng: Random, luck: number, minLevel: number?): number
	local odds = Enchants.LevelOdds(luck, minLevel)
	local r = rng:NextNumber()
	for i, p in odds do
		r -= p
		if r <= 0 then
			return i
		end
	end
	return #odds
end

return Enchants
