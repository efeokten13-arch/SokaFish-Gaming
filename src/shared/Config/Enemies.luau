--!strict
-- Düşmanlar (3. ada: Shrouded Swamp). Sayıları ve yerleri buradan değiştir.
-- Server: server/Combat/EnemyService.luau  |  Görünüm: shared/SkeletonModelBuilder.luau
-- Animasyon (yürüme, etrafa bakma, saldırı): client/Combat/EnemyAnimator.luau
--
-- Tüm {x, z} değerleri Config/Swamp.Origin'e (6000, 0, -5200) göre stud. Yükseklik oyunda ışınla bulunur.
-- Limandan kuzeye bakınca: SAĞ ada = Karanlık Harabe (Ruin, kale), SOL ada = Yeşim Tapınağı (Jade).
local Enemies = {}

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
}

-- Ada etkinleşme: bir oyuncu adanın merkezine bu kadar yakınsa o adanın düşmanları doğar / çalışır.
-- Kimse kalmazsa (DespawnRadius dışında, DespawnDelay sn) düşmanlar kaldırılır (performans).
-- Gecikme telafisi (sn): ağır vuruşta hasar kontrolü, kılıcın yere değmesinden bu kadar sonra yapılır
-- (server oyuncunun konumunu geç görür; ekranda kaçan oyuncu vurulmasın).
Enemies.HitLagComp = 0.15

Enemies.Sounds = {
	Slam = "rbxassetid://9114036511", -- kılıç yere çarpınca derin "güm" (Pro Sound Effects)
}

Enemies.ActivateRadius = 480 -- ada yarıçapı (~230) + 250
Enemies.DespawnRadius = 600
Enemies.DespawnDelay = 20

Enemies.Islands = {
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
				points = { { 1031, -36 }, { 1031, 36 }, { 981, -40 }, { 977, 40 } },
				radius = 9,
				rayFrom = 40, -- duvar tepelerine değil avluya düşsün
			},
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
				points = { { -1192, -390, 5 }, { -1160, -380, 6 }, { -1152, -404, 8 }, { -1148, -332, 8 } },
				radius = 8,
				rayFrom = 34,
			},
		},
	},
}

return Enemies
