--!strict
-- Düşmanlar (3. ada: Shrouded Swamp). Sayıları ve yerleri buradan değiştir.
-- Server: server/Combat/EnemyService.luau  |  Görünüm: shared/SkeletonModelBuilder.luau
-- Animasyon (yürüme, etrafa bakma, saldırı): client/Combat/EnemyAnimator.luau
--
-- Tüm {x, z} değerleri Config/Swamp.Origin'e (6000, 0, -5200) göre stud. Yükseklik oyunda ışınla bulunur.
-- Limandan kuzeye bakınca: SAĞ ada = Karanlık Harabe (Ruin, kale), SOL ada = Yeşim Tapınağı (Jade).
local Enemies = {}

-- 4. ada zindanı (Buz Mağarası) koordinatları Config/Dungeon'dan hesaplanır (aşağıda Islands.FrostCave)
local DungeonCfg = require(script.Parent:WaitForChild("Dungeon"))
local SwampCfg = require(script.Parent:WaitForChild("Swamp"))
local FrostCfg = require(script.Parent:WaitForChild("Frost"))
-- Config/Frost'taki (Frost.Origin'e göre) bir noktayı bu dosyanın düzenine (Swamp.Origin'e göre) çevirir
local function frostXZ(x: number, z: number): { number }
	return { FrostCfg.Origin.X + x - SwampCfg.Origin.X, FrostCfg.Origin.Z + z - SwampCfg.Origin.Z }
end
local GY = FrostCfg.Graveyard

Enemies.Types = {
	SkeletonPirate = {
		level = 1,
		maxHealth = 50,
		damage = 12, -- tepeden ağır vuruş başına (yavaş ve kaçılabilir olduğu için eskisinden yüksek)
		attackCooldown = 0.6, -- bir saldırı BİTTİKTEN sonra yenisine kadar
		attackRange = 5, -- bu kadar yaklaşınca saldırır
		-- Saldırı: kılıcı başının üstüne kaldır (windup) -> rastgele bekle (hold) -> aşağı çak (slam) -> toparlan (recover)
		windup = 0.4,
		holdMin = 0.1, -- bekleme her saldırıda server'da rastgele seçilir (oyuncu zamanlamayı ezberleyemesin)
		holdMax = 1.0,
		slam = 0.13, -- hasar bu sürenin SONUNDA (kılıç yere değdiği an) kontrol edilir
		recover = 0.45, -- vuruştan sonra kılıç yerde, iskelet savunmasız
		attackWalkSpeed = 3, -- kaldırıp beklerken çok yavaş yaklaşır
		turnRate = 100, -- derece/sn: kaldırıp beklerken hedefe bu hızla döner (yana kaçan oyuncu kurtulur)
		slamReach = 5.5, -- vuruş kutusu: önüne doğru uzunluk
		slamWidth = 3.5, -- vuruş kutusu: genişlik (dar)
		patrolSpeed = 8, -- etrafta gezinirken
		chaseSpeed = 12, -- oyuncuyu kovalarken
		returnSpeed = 10,
		aggroRange = 25, -- oyuncuyu bu mesafede (ve görüyorsa) fark eder
		loseRange = 40, -- hedef bu kadar uzaklaşırsa bırakır
		leash = 60, -- evinden bu kadar uzaklaşınca geri döner (dönünce canı dolar)
		respawn = { 30, 45 }, -- ölünce kaç sn sonra kendi bölgesinde yeniden doğar
	},

	-- BOSS: kalenin ortasındaki kancalı kaptan. 1. saldırı kılıçla ağır vuruş (iskeletinki gibi, daha geniş),
	-- 2. saldırı (leap) oyuncunun durduğu yere sıçrama: yerde kırmızı çember, inince çemberdekilere hasar.
	Dreadhook = {
		template = "Dreadhook", -- ReplicatedStorage.Assets.Enemies.<ad>
		boss = true, -- büyük can barı
		level = 5,
		maxHealth = 400,
		damage = 20, -- kılıç vuruşu
		attackCooldown = 0.9,
		attackRange = 10,
		standoff = 7, -- oyuncuya bundan fazla sokulmaz (iri gövde içine girmesin)
		windup = 0.55,
		holdMin = 0.3,
		holdMax = 0.8,
		slam = 0.16,
		recover = 0.7,
		attackWalkSpeed = 3,
		turnRate = 90,
		slamReach = 12,
		slamWidth = 9,
		leap = {
			damage = 25,
			radius = 12, -- çemberin yarıçapı = hasar alanı
			windup = 0.6, -- çömelme
			air = 1.0, -- havada kalma (çember bu sürede dolar; oyuncu koşup çıkabilir)
			height = 14,
			recover = 0.9, -- inişten sonra savunmasız
			cooldown = 8,
			minRange = 14, -- oyuncu bu kadar uzaktaysa sıçrar...
			maxRange = 35,
			everyNth = 3, -- ...ya da yakındayken her 3. saldırıda
		},
		patrolSpeed = 7,
		chaseSpeed = 14,
		returnSpeed = 14,
		aggroRange = 35,
		loseRange = 60,
		leash = 50, -- kaleden çıkmaz; oyuncu dışarı kaçarsa döner, canı dolar
		keepInLeash = true,
		pathfind = true, -- iç duvarların etrafından dolaşır
		respawn = { 180, 180 }, -- 3 dakika
		-- ölünce düşen sandık, yüzde (Combat/BossLoot; sandık ayarları: Config/Chests)
		chests = { Normal = 40, Gold = 40, Legendary = 20 },
	},

	-- BOSS: tapınağın tepesindeki iki kılıçlı iskelet.
	-- Yakındayken (ya da dönüşün önü duvarla kapalıysa) slash: sağ, sonra sol kılıçla iki savuruş.
	-- Önü açıkken whirl dizisi:
	--   cyclone: yerde kırmızı şerit -> kılıçlar açık, kendi etrafında dönerek şerit boyunca düz ilerler (yön değiştirmez)
	--   pause:   olduğu yerde soluklanır, savunmasız (oyuncunun vurma fırsatı)
	--   lunge:   oyuncunun O ANKİ yerine doğru, yine dönerek hızlı düz atılma + geri savurma.
	--            Boyu oyuncunun uzaklığına göre uzar; arada duvar varsa / çok uzaktaysa önce koşup yaklaşır.
	-- Duvara ve tapınağın kenarına gelince durur. Her dönüş bir oyuncuya en fazla bir kez vurur.
	BoneboundWraith = {
		template = "BoneboundWraith",
		boss = true,
		level = 5,
		maxHealth = 400,
		attackCooldown = 1.2, -- atılmadan sonra yeni diziye kadar
		attackRange = 24, -- bu mesafeden diziyi başlatır
		standoff = 7,
		turnRate = 110, -- savuruşa hazırlanırken dönüş hızı (derece/sn)
		slash = {
			range = 11.5, -- oyuncu bu kadar yakındaysa
			damage = 14, -- savuruş başına
			windup = 0.55, -- ilk savuruşun uyarısı
			swing = 0.16,
			gap = 0.45, -- iki savuruş arası
			recover = 0.6,
			reach = 13, -- vuruş kutusu: öne uzunluk
			width = 13,
			maxRow = 2, -- önü açıksa üst üste en fazla bu kadar, sonra dönüş
			walk = 9, -- hazırlanırken yaklaşma / geri çekilme hızı
		},
		whirl = {
			minLength = 14, -- dönüşün önünde en az bu kadar boş yol yoksa dönmez
			radius = 8, -- dönen kılıçların erişimi = şeridin yarı genişliği
			cyclone = { damage = 18, windup = 0.8, length = 28, time = 1.15, spins = 4 }, -- 28 stud = 5-6 karakter boyu
			pauseMin = 1.7, -- + atılmanın hazırlığı (0.8) = toplam 2.5-3 sn
			pauseMax = 2.2,
			-- length / time / spins = 20 stud için; uzağa atılırken süre ve tur aynı oranda artar (hız 40 stud/sn)
			lunge = { damage = 22, windup = 0.8, length = 20, time = 0.5, spins = 2, knock = true, overshoot = 5, minLength = 12, maxLength = 42, chase = 3 }, -- chase: önce koşarak yaklaşma süresi (en çok, sn)
			recover = 0.7,
		},
		patrolSpeed = 7,
		chaseSpeed = 14,
		returnSpeed = 14,
		aggroRange = 35,
		loseRange = 65,
		leash = 55,
		keepInLeash = true,
		topFloorOnly = true, -- alt basamaklara inen oyuncuyu bırakır (tapınağın tepesinden ayrılmaz)
		pathfind = true,
		respawn = { 180, 180 },
		chests = { Normal = 40, Gold = 40, Legendary = 20 },
	},
}

-- 4. ada (Balina Mezarlığı): buzla kaplı iskelet korsan. SkeletonPirate'in hareketleri, daha güçlü (level 28 bölgesi).
Enemies.Types.FrostSkeleton = table.clone(Enemies.Types.SkeletonPirate)
Enemies.Types.FrostSkeleton.level = 25
Enemies.Types.FrostSkeleton.maxHealth = 180
Enemies.Types.FrostSkeleton.damage = 22
Enemies.Types.FrostSkeleton.chaseSpeed = 13
Enemies.Types.FrostSkeleton.highlight = Color3.fromRGB(150, 215, 255)
Enemies.Types.FrostSkeleton.respawn = { 40, 60 }

-- BOSS (4. ada, Buz Mağarası): buz zırhlı kaptan. Dreadhook'un modeli ve saldırıları, daha güçlü; buz mavisi parlar.
-- Yenenler periyi kurtarır (server/Frost/DungeonService).
Enemies.Types.FrostWarden = {
	template = "Dreadhook",
	boss = true,
	displayName = "Frost Warden",
	highlight = Color3.fromRGB(120, 210, 255), -- modelin üstüne buz mavisi parıltı (EnemyService)
	level = 30,
	maxHealth = 1200,
	damage = 28,
	attackCooldown = 0.8,
	attackRange = 10,
	standoff = 7,
	windup = 0.5,
	holdMin = 0.25,
	holdMax = 0.7,
	slam = 0.16,
	recover = 0.65,
	attackWalkSpeed = 3,
	turnRate = 95,
	slamReach = 12,
	slamWidth = 9,
	leap = {
		damage = 32,
		radius = 13,
		windup = 0.55,
		air = 0.95,
		height = 14,
		recover = 0.85,
		cooldown = 7,
		minRange = 14,
		maxRange = 38,
		everyNth = 3,
	},
	patrolSpeed = 7,
	chaseSpeed = 15,
	returnSpeed = 15,
	aggroRange = 45,
	loseRange = 70,
	leash = 46, -- arenadan çıkmaz (arena 100 x 100)
	keepInLeash = true,
	pathfind = true,
	respawn = { 120, 120 }, -- 2 dakika
	chests = { Normal = 20, Gold = 50, Legendary = 30 },
}

-- Ada etkinleşme: bir oyuncu adanın merkezine bu kadar yakınsa o adanın düşmanları doğar / çalışır.
-- Kimse kalmazsa (DespawnRadius dışında, DespawnDelay sn) düşmanlar kaldırılır (performans).
-- Gecikme telafisi (sn): ağır vuruşta hasar kontrolü, kılıcın yere değmesinden bu kadar sonra yapılır
-- (server oyuncunun konumunu geç görür; ekranda kaçan oyuncu vurulmasın).
Enemies.HitLagComp = 0.15

-- Boss sandığı: boss'un canının en az bu kadarını vuran HERKESE kendi sandığı düşer (hepsi aynı nadirlikte).
-- 0.10 = %10 (Dreadhook'ta 40 hasar). %20 için 0.20, "bir kere vurmak yeter" için 0 yaz.
Enemies.LootDamageShare = 0.10

Enemies.Sounds = {
	Slam = "rbxassetid://9114036511", -- kılıç yere çarpınca derin "güm" (Pro Sound Effects)
}

Enemies.ActivateRadius = 480 -- ada yarıçapı (~230) + 250
Enemies.DespawnRadius = 600
Enemies.DespawnDelay = 20

Enemies.Islands = {
	-- 4. ada: Balina Mezarlığı (Config/Frost.Graveyard). Buz iskeletleri kemiklerin arasında ve balinacı kampında dolaşır.
	WhaleGraveyard = {
		center = frostXZ(GY.x, GY.z),
		zones = {
			{ name = "WhaleBones", kind = "ground", type = "FrostSkeleton", count = 4, center = frostXZ(GY.x - 20, GY.z + 10), radius = 70 },
			{ name = "WhaleCamp", kind = "ground", type = "FrostSkeleton", count = 2, center = frostXZ(GY.camp[1], GY.camp[2]), radius = 22 },
		},
	},
	-- 4. ada: Buz Mağarası boss arenası (Config/Dungeon). Koordinatlar Swamp.Origin'e göre olmalı, o yüzden hesaplanır.
	FrostCave = {
		center = {
			DungeonCfg.Base.X + DungeonCfg.BossHome[1] - SwampCfg.Origin.X,
			DungeonCfg.Base.Z + DungeonCfg.BossHome[2] - SwampCfg.Origin.Z,
		},
		zones = {
			{
				name = "FrostCaveBoss",
				kind = "castle",
				type = "FrostWarden",
				points = {
					{
						DungeonCfg.Base.X + DungeonCfg.BossHome[1] - SwampCfg.Origin.X,
						DungeonCfg.Base.Z + DungeonCfg.BossHome[2] - SwampCfg.Origin.Z,
					},
				},
				radius = 8,
				rayFrom = DungeonCfg.Base.Y + 12, -- arenanın tavanının altından (zemin Base.Y'de)
			},
		},
	},
	Ruin = { -- SAĞ ada: Karanlık Harabe (kale)
		center = { 980, 10 },
		zones = {
			-- kumsal (batı kıyısı, iskelenin yanı)
			{ name = "RuinBeach", kind = "beach", type = "SkeletonPirate", count = 3, center = { 802, 60 }, radius = 24 },
			-- toprak alan (kumsal ile kale arası, güneybatı)
			{ name = "RuinDirt", kind = "ground", type = "SkeletonPirate", count = 2, center = { 885, 92 }, radius = 24 },
			-- kalenin avlusu (surların içi): her iskelet kendi noktasının etrafında dolaşır
			{
				name = "RuinCastle",
				kind = "castle",
				type = "SkeletonPirate",
				points = { { 959, 36 }, { 959, -36 }, { 1009, 40 } },
				radius = 9,
				rayFrom = 40, -- duvar tepelerine değil avluya düşsün
			},
			-- iç kalenin ortası: boss
			{ name = "RuinBoss", kind = "castle", type = "Dreadhook", points = { { 1005, 0 } }, radius = 7, rayFrom = 22 },
		},
	},
	Jade = { -- SOL ada: Yeşim Tapınağı
		center = { -1150, -360 },
		zones = {
			-- kumsal (doğu kıyısı)
			{ name = "JadeBeach", kind = "beach", type = "SkeletonPirate", count = 3, center = { -980, -412 }, radius = 24 },
			-- toprak alan (tapınağın güneyi)
			{ name = "JadeDirt", kind = "ground", type = "SkeletonPirate", count = 2, center = { -1185, -238 }, radius = 24 },
			-- tapınağın en üst katı (harabe): yan koridor, iç oda, ön ve arka şerit. { x, z, yarıçap }
			{
				name = "JadeTemple",
				kind = "castle",
				type = "SkeletonPirate",
				points = { { -1192, -390, 5 }, { -1152, -404, 8 }, { -1148, -332, 8 } },
				radius = 8,
				rayFrom = 34,
			},
			-- tapınağın ortası: boss
			{ name = "JadeBoss", kind = "castle", type = "BoneboundWraith", points = { { -1156, -364 } }, radius = 8, rayFrom = 34 },
		},
	},
}

return Enemies
