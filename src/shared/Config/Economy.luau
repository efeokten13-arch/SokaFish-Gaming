--!strict
-- Genel ekonomi ayarları. Game pass / boost'lar ileride buraya bağlanır.

local Economy = {
	StartingMoney = 10, -- ilk kayığı ($1) hemen alabilsin

	-- Havuz
	PoolCapacity = 5, -- ada başına havuzdaki başlangıç kapasitesi
	-- Havuz TV'sinden parayla kapasite yükseltme: her adım +1 balık (5 -> 12). Fiyatları buradan değiştir.
	PoolUpgradeCosts = { 1000, 5000, 15000, 40000, 100000, 250000, 500000 },
	OfflineEarningsCapHours = 8, -- offline gelir en fazla kaç saatlik birikir

	-- Oltalar (ana adadaki Rod Shop'ta satılır)
	-- luck = şans çarpanı, length = elde görünen boy (stud), order = dükkân sırası
	-- fx = { color, accent } verilirse oltada sis + parçacık + nabız ışığı efekti olur (RodModelBuilder)
	-- 3D model: ReplicatedStorage.Assets.Rods.<id> (place dosyasında). Yoksa look renkleriyle basit olta çizilir.
	StarterRod = "BranchRod",
	-- Dükkân listesi (ShopUI) bu sırayla. 25 olta, her nadirlikte 4 (Mythic 5). Model kütüphanesi: Zibid1e's Place / ModelLibrary.3_Rods
	RodOrder = {
		"BranchRod", "BambooRod", "JungleVineRod", "SeashellRod",
		"ApprenticeRod", "WreckRod", "CoralRod", "ToxicSlimeRod",
		"IronRod", "JellyfishRod", "WolfFangRod", "CannonRod",
		"TempleJadeRod", "SharkRod", "CrystalShardRod", "MagmaRod",
		"PirateCaptainRod", "StormEelRod", "TridentRod", "GoldenSkullRod",
		"GhostFlameRod", "AbyssalRod", "KrakenRod", "CosmicRuneRod", "GoldenMarlinRod",
	},
	-- Ana adadaki olta dükkânının duvarlarında sergilenenler (bina yenilenince güncellenecek)
	RodDisplay = { "BranchRod", "BambooRod", "ApprenticeRod", "WreckRod", "CoralRod", "IronRod", "SharkRod", "AbyssalRod" },
	RarityColors = {
		Common = Color3.fromRGB(200, 200, 200),
		Uncommon = Color3.fromRGB(110, 220, 120),
		Rare = Color3.fromRGB(80, 160, 255),
		Epic = Color3.fromRGB(190, 110, 255),
		Legendary = Color3.fromRGB(255, 190, 50),
		Mythic = Color3.fromRGB(255, 80, 90),
	},
	-- luck dengesi (Aralık 2026): nadirlik içinde küçük, nadirlikler arasında büyük adım.
	--   Luck enchant'ı (x1.1, Config/Enchants.RodPool) bir oltayı aynı nadirlikte bir üst oltaya yaklaştırır
	--   ama asla bir üst nadirliğin ilk oltasını geçmez (ör. Seashell 1.3 x 1.1 = 1.43 < Apprentice 1.45).
	-- level = dükkânda açıldığı oyuncu level'ı (Config/Levels). Bu level'dan önce satın alınamaz.
	Rods = {
		-- Common
		BranchRod = {
			displayName = "Branch Rod", rarity = "Common", level = 1, price = 0, luck = 1.0, length = 5, order = 1,
			look = { shaft = Color3.fromRGB(120, 84, 50), handle = Color3.fromRGB(190, 160, 110), reel = Color3.fromRGB(120, 84, 50) },
		},
		BambooRod = {
			displayName = "Old Bamboo Rod", rarity = "Common", level = 2, price = 150, luck = 1.1, length = 5, order = 2,
			look = { shaft = Color3.fromRGB(205, 180, 110), handle = Color3.fromRGB(150, 120, 90), reel = Color3.fromRGB(140, 100, 60) },
		},
		JungleVineRod = {
			displayName = "Jungle Vine Rod", rarity = "Common", level = 3, price = 300, luck = 1.2, length = 5, order = 3,
			look = { shaft = Color3.fromRGB(96, 140, 60), handle = Color3.fromRGB(110, 80, 50), reel = Color3.fromRGB(70, 110, 45) },
		},
		SeashellRod = {
			displayName = "Seashell Rod", rarity = "Common", level = 3, price = 450, luck = 1.3, length = 5, order = 4,
			look = { shaft = Color3.fromRGB(240, 225, 200), handle = Color3.fromRGB(250, 170, 150), reel = Color3.fromRGB(245, 205, 175) },
		},
		-- Uncommon
		ApprenticeRod = {
			displayName = "Pirate Apprentice Rod", rarity = "Uncommon", level = 5, price = 600, luck = 1.45, length = 5.5, order = 5,
			look = { shaft = Color3.fromRGB(90, 55, 35), handle = Color3.fromRGB(170, 140, 90), reel = Color3.fromRGB(200, 160, 70) },
		},
		WreckRod = {
			displayName = "Shipwreck Rod", rarity = "Uncommon", level = 5, price = 900, luck = 1.6, length = 5.5, order = 6,
			look = { shaft = Color3.fromRGB(90, 110, 70), handle = Color3.fromRGB(110, 70, 45), reel = Color3.fromRGB(150, 90, 50) },
		},
		CoralRod = {
			displayName = "Coral Reef Rod", rarity = "Uncommon", level = 8, price = 1300, luck = 1.75, length = 5.5, order = 7,
			look = { shaft = Color3.fromRGB(245, 240, 235), handle = Color3.fromRGB(255, 130, 170), reel = Color3.fromRGB(80, 220, 210) },
		},
		ToxicSlimeRod = {
			displayName = "Toxic Slime Rod", rarity = "Uncommon", level = 8, price = 1800, luck = 1.9, length = 5.5, order = 8,
			look = { shaft = Color3.fromRGB(70, 60, 80), handle = Color3.fromRGB(50, 45, 60), reel = Color3.fromRGB(140, 235, 60) },
		},
		-- Rare
		IronRod = {
			displayName = "Iron-Riveted Rod", rarity = "Rare", level = 11, price = 2500, luck = 2.1, length = 6, order = 9,
			look = { shaft = Color3.fromRGB(140, 100, 60), handle = Color3.fromRGB(70, 70, 75), reel = Color3.fromRGB(60, 60, 65) },
		},
		JellyfishRod = {
			displayName = "Jellyfish Rod", rarity = "Rare", level = 11, price = 3500, luck = 2.3, length = 6, order = 10,
			look = { shaft = Color3.fromRGB(190, 160, 240), handle = Color3.fromRGB(120, 90, 180), reel = Color3.fromRGB(255, 150, 230) },
		},
		WolfFangRod = {
			displayName = "Wolf Fang Rod", rarity = "Rare", level = 13, price = 5000, luck = 2.5, length = 6, order = 11,
			look = { shaft = Color3.fromRGB(110, 110, 120), handle = Color3.fromRGB(80, 60, 45), reel = Color3.fromRGB(235, 230, 215) },
		},
		CannonRod = {
			displayName = "Cannon Rod", rarity = "Rare", level = 13, price = 6500, luck = 2.7, length = 6, order = 12,
			look = { shaft = Color3.fromRGB(45, 45, 50), handle = Color3.fromRGB(120, 80, 45), reel = Color3.fromRGB(200, 160, 70) },
		},
		-- Epic
		TempleJadeRod = {
			displayName = "Temple Jade Rod", rarity = "Epic", level = 17, price = 9000, luck = 3.0, length = 6.5, order = 13,
			look = { shaft = Color3.fromRGB(60, 170, 120), handle = Color3.fromRGB(200, 165, 80), reel = Color3.fromRGB(40, 130, 90) },
		},
		SharkRod = {
			displayName = "Shark Tooth Rod", rarity = "Epic", level = 17, price = 12000, luck = 3.3, length = 6.5, order = 14,
			look = { shaft = Color3.fromRGB(240, 235, 220), handle = Color3.fromRGB(220, 210, 190), reel = Color3.fromRGB(200, 195, 180) },
		},
		CrystalShardRod = {
			displayName = "Crystal Shard Rod", rarity = "Epic", level = 19, price = 15000, luck = 3.6, length = 6.5, order = 15,
			look = { shaft = Color3.fromRGB(170, 225, 255), handle = Color3.fromRGB(90, 110, 160), reel = Color3.fromRGB(210, 245, 255) },
		},
		MagmaRod = {
			displayName = "Magma Rod", rarity = "Epic", level = 19, price = 19000, luck = 3.9, length = 6.5, order = 16,
			look = { shaft = Color3.fromRGB(50, 35, 35), handle = Color3.fromRGB(70, 45, 40), reel = Color3.fromRGB(255, 110, 30) },
		},
		-- Legendary (sadece Legendary'lerde kendi renginde sis efekti)
		PirateCaptainRod = {
			displayName = "Pirate Captain Rod", rarity = "Legendary", level = 21, price = 24000, luck = 4.3, length = 7, order = 17,
			look = { shaft = Color3.fromRGB(70, 40, 30), handle = Color3.fromRGB(150, 30, 35), reel = Color3.fromRGB(230, 180, 60) },
			fx = { color = Color3.fromRGB(255, 200, 70), accent = Color3.fromRGB(255, 230, 150) },
		},
		StormEelRod = {
			displayName = "Storm Eel Rod", rarity = "Legendary", level = 21, price = 30000, luck = 4.7, length = 7, order = 18,
			look = { shaft = Color3.fromRGB(40, 70, 130), handle = Color3.fromRGB(30, 40, 70), reel = Color3.fromRGB(120, 200, 255) },
			fx = { color = Color3.fromRGB(80, 160, 255), accent = Color3.fromRGB(200, 240, 255) },
		},
		TridentRod = {
			displayName = "Poseidon Trident Rod", rarity = "Legendary", level = 23, price = 37000, luck = 5.1, length = 7, order = 19,
			look = { shaft = Color3.fromRGB(40, 190, 190), handle = Color3.fromRGB(220, 175, 60), reel = Color3.fromRGB(90, 230, 220) },
			fx = { color = Color3.fromRGB(60, 230, 220), accent = Color3.fromRGB(180, 255, 245) },
		},
		GoldenSkullRod = {
			displayName = "Golden Skull Rod", rarity = "Legendary", level = 23, price = 45000, luck = 5.5, length = 7, order = 20,
			look = { shaft = Color3.fromRGB(60, 45, 35), handle = Color3.fromRGB(240, 195, 60), reel = Color3.fromRGB(250, 215, 90) },
			fx = { color = Color3.fromRGB(255, 205, 60), accent = Color3.fromRGB(255, 240, 170) },
		},
		-- Mythic
		GhostFlameRod = {
			displayName = "Ghost Flame Rod", rarity = "Mythic", level = 25, price = 55000, luck = 6.2, length = 7.5, order = 21,
			look = { shaft = Color3.fromRGB(40, 50, 60), handle = Color3.fromRGB(30, 35, 45), reel = Color3.fromRGB(120, 255, 200) },
		},
		AbyssalRod = {
			displayName = "Abyssal Tendril Rod", rarity = "Mythic", level = 25, price = 65000, luck = 6.7, length = 7.5, order = 22,
			look = { shaft = Color3.fromRGB(80, 40, 150), handle = Color3.fromRGB(60, 25, 110), reel = Color3.fromRGB(230, 90, 190) },
			-- olta efekti (RodModelBuilder): mor sis + süzülen parçacıklar + yavaş nabız gibi atan ışık
			fx = { color = Color3.fromRGB(150, 70, 255), accent = Color3.fromRGB(255, 110, 210) },
		},
		KrakenRod = {
			displayName = "Kraken Rod", rarity = "Mythic", level = 28, price = 90000, luck = 7.2, length = 7.5, order = 23,
			look = { shaft = Color3.fromRGB(110, 50, 150), handle = Color3.fromRGB(70, 30, 100), reel = Color3.fromRGB(255, 140, 60) },
		},
		CosmicRuneRod = {
			displayName = "Cosmic Rune Rod", rarity = "Mythic", level = 32, price = 120000, luck = 7.6, length = 7.5, order = 24,
			look = { shaft = Color3.fromRGB(30, 30, 70), handle = Color3.fromRGB(60, 40, 110), reel = Color3.fromRGB(150, 120, 255) },
		},
		GoldenMarlinRod = {
			displayName = "Golden Marlin Rod", rarity = "Mythic", level = 35, price = 160000, luck = 8.0, length = 7.5, order = 25,
			look = { shaft = Color3.fromRGB(230, 185, 60), handle = Color3.fromRGB(150, 100, 40), reel = Color3.fromRGB(255, 225, 120) },
		},
	},
	Baits = {
		BasicBait = { displayName = "Basic Bait", price = 0, luck = 1.0 },
		ShrimpBait = { displayName = "Shrimp Bait", price = 150, luck = 1.2 },
		GlowBait = { displayName = "Glow Bait", price = 1500, luck = 1.6 },
	},

	-- Spot'ların şans çarpanı (uzak = daha iyi balık)
	SpotLuck = { Near = 1.0, Mid = 1.2, Far = 1.5 },

	PoolTickSeconds = 10, -- havuz geliri bu aralıkla eklenir (saniye)

	-- Kayıt
	AutosaveSeconds = 60,
}

-- poolLevel: kaç yükseltme alındı (PlayerData.poolLevel)
function Economy.PoolCapacityFor(poolLevel: number?): number
	return Economy.PoolCapacity + math.clamp(poolLevel or 0, 0, #Economy.PoolUpgradeCosts)
end

return Economy
