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

Swords.Order = { "RustyCutlass", "SteelCutlass", "CaptainCutlass" }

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
}

return Swords
