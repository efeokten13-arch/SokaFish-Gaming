--!strict
-- Kılıçlar (paldır küldür ilk silahlar). Sayıları buradan değiştir.
--   damage   = vuruş başına hasar (Skeleton Pirate L1 = 50 can)
--   cooldown = iki savuruş arası en kısa süre (sn)
--   range    = önündeki vuruş kutusunun derinliği (stud)
-- Görünüm (look) SwordModelBuilder tarafından kullanılır.
local Swords = {}

-- TEST: herkes 3 kılıca da sahip. Dükkân / ganimet kararı verilince false yap
-- ve SwordService.Owns() içinde oyuncu verisine bağla.
Swords.GiveAllForTesting = true

Swords.Order = { "RustyCutlass", "SteelCutlass", "CaptainCutlass", "BoneCleaver", "Tidecaller" }

-- Tasarım: docs/swords-and-enchants.md. Her kılıcın teması kendi enchant havuzunu ve parlama rengini belirler
-- (Config/Enchants.luau). theme = enchant havuzu, themeColor = enchant parlaması / aura rengi,
-- obtain = nasıl alınır (şimdilik sadece bilgi; dükkân / drop / üretim henüz bağlı değil).

-- 3 vuruşluk kombo: 1 sağdan sola kesme, 2 soldan sağa ters kesme, 3 öne saplama.
-- Vuruşlar arası en az ComboGap sn; ComboReset sn içinde tıklanmazsa kombo başa döner.
-- 3. vuruştan sonra yeni kombo için kılıcın kendi cooldown'u beklenir.
Swords.ComboGap = 0.26
Swords.ComboReset = 1.2
Swords.HitDelay = 0.1 -- savuruş başladıktan sonra vuruşun geldiği an (savurmanın ortası)
Swords.HitWidth = 6 -- vuruş kutusunun genişliği (stud)
Swords.HitHeight = 6
Swords.Knockback = 20 -- düşmanı geri itme hızı
-- 3. vuruş (saplama): dar ama uzun kutu, biraz fazla hasar, hafif öne atılma (geri basılıyorsa yok)
Swords.Thrust = { damageMult = 1.25, width = 3.5, extraRange = 2.5, knockback = 30 }
Swords.ThrustLunge = 14 -- öne atılma hızı (stud/sn); 0 = kapalı

Swords.Sounds = {
	Swing = "rbxassetid://5789211405", -- hızlı kılıç savurma "vuuş"
	Hit = "rbxassetid://9119072660", -- metal çınlama (Pro Sound Effects)
}

Swords.Defs = {
	RustyCutlass = {
		displayName = "Rusty Cutlass", -- Paslı Pala
		tier = 1,
		theme = "Scrap",
		themeColor = Color3.fromRGB(214, 120, 52),
		obtain = "starter",
		damage = 10,
		cooldown = 0.7,
		range = 6.5,
		look = {
			bladeLen = 1.85,
			baseWidth = 0.42,
			tipWidth = 0.6,
			curve = 12,
			tipLen = 0.45,
			thick = 0.07,
			blade = Color3.fromRGB(138, 134, 128),
			bladeMat = "Metal",
			reflect = 0,
			edge = Color3.fromRGB(176, 172, 164),
			rust = Color3.fromRGB(112, 82, 62),
			guard = "rusty",
			guardColor = Color3.fromRGB(88, 72, 60),
			grip = Color3.fromRGB(116, 76, 42),
			wrap = Color3.fromRGB(86, 56, 36),
			trail = Color3.fromRGB(220, 214, 200),
		},
	},
	SteelCutlass = {
		displayName = "Steel Cutlass", -- Çelik Pala
		tier = 2,
		theme = "Frost",
		themeColor = Color3.fromRGB(140, 210, 255),
		obtain = "shop",
		damage = 18,
		cooldown = 0.6,
		range = 7,
		look = {
			bladeLen = 2.4,
			baseWidth = 0.36,
			tipWidth = 0.47,
			curve = 18,
			tipLen = 0.55,
			thick = 0.06,
			blade = Color3.fromRGB(200, 206, 212),
			bladeMat = "Metal",
			edge = Color3.fromRGB(238, 242, 246),
			guard = "brass",
			guardColor = Color3.fromRGB(206, 164, 72),
			grip = Color3.fromRGB(34, 31, 29),
			wrap = Color3.fromRGB(58, 52, 46),
			trail = Color3.fromRGB(235, 245, 255),
		},
	},
	CaptainCutlass = {
		displayName = "Captain's Cutlass", -- Kaptan Palası
		tier = 3,
		theme = "Powder",
		themeColor = Color3.fromRGB(255, 110, 40),
		obtain = "shop",
		damage = 30,
		cooldown = 0.55,
		range = 7.5,
		look = {
			bladeLen = 2.75,
			baseWidth = 0.44,
			tipWidth = 0.62,
			curve = 22,
			tipLen = 0.65,
			thick = 0.065,
			blade = Color3.fromRGB(222, 228, 236),
			bladeMat = "Metal",
			edge = Color3.fromRGB(165, 212, 255),
			engraving = Color3.fromRGB(232, 186, 70),
			guard = "captain",
			guardColor = Color3.fromRGB(232, 184, 66),
			grip = Color3.fromRGB(150, 28, 40),
			wrap = Color3.fromRGB(232, 184, 66),
			gem = Color3.fromRGB(255, 40, 60),
			trail = Color3.fromRGB(255, 220, 130),
		},
	},
	-- TASLAK: değerler ve görünüş Meshy modeli gelene kadar geçici (kodla çizilen yedek pala).
	BoneCleaver = {
		displayName = "Bone Cleaver", -- Kemik Satır
		tier = 4,
		theme = "Curse",
		themeColor = Color3.fromRGB(110, 255, 140),
		obtain = "bossDrop", -- kaptan korsandan nadir drop
		damage = 46, -- ağır ve yavaş: tek vuruşu sert
		cooldown = 0.8,
		range = 8,
		knockbackMult = 1.5, -- (henüz SwordService'e bağlı değil)
		look = {
			bladeLen = 2.6,
			baseWidth = 0.62,
			tipWidth = 0.8,
			curve = 8,
			tipLen = 0.5,
			thick = 0.09,
			blade = Color3.fromRGB(70, 72, 76),
			bladeMat = "Metal",
			reflect = 0,
			edge = Color3.fromRGB(120, 124, 128),
			rust = Color3.fromRGB(46, 58, 48),
			guard = "brass",
			guardColor = Color3.fromRGB(214, 203, 170), -- kemik
			grip = Color3.fromRGB(194, 182, 146),
			wrap = Color3.fromRGB(150, 140, 110),
			trail = Color3.fromRGB(150, 255, 170),
		},
	},
	Tidecaller = {
		displayName = "Tidecaller", -- Gelgit Çağıran
		tier = 5,
		theme = "Tide",
		themeColor = Color3.fromRGB(60, 220, 220),
		obtain = "craft", -- inci + nadir balıkla üretilir
		damage = 34, -- en hızlı: saniye başı en yüksek hasar
		cooldown = 0.45,
		range = 8,
		look = {
			bladeLen = 2.9,
			baseWidth = 0.38,
			tipWidth = 0.55,
			curve = 26,
			tipLen = 0.7,
			thick = 0.06,
			blade = Color3.fromRGB(40, 90, 150),
			bladeMat = "Metal",
			edge = Color3.fromRGB(130, 230, 240),
			engraving = Color3.fromRGB(90, 200, 210),
			guard = "captain",
			guardColor = Color3.fromRGB(240, 130, 120), -- mercan
			grip = Color3.fromRGB(40, 110, 90),
			wrap = Color3.fromRGB(230, 230, 220),
			gem = Color3.fromRGB(235, 240, 255), -- inci
			trail = Color3.fromRGB(120, 240, 255),
		},
	},
}

return Swords
