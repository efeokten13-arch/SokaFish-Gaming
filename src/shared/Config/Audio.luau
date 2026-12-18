--!strict
-- Oyun sesleri. Hepsi Roblox Creator Store'daki ücretsiz/lisanslı sesler (APM, Pro Sound Effects vb.).
-- Değiştirmek için sadece numarayı değiştirin.
return {
	-- Arka plan müziği: sırayla çalar, sonra başa döner
	Music = {
		"rbxassetid://1839578771", -- Charming View Ukulele (APM)
		"rbxassetid://1845913205", -- Walking On The Beach - Hawaii ukulele (APM)
	},
	MusicStartVolume = 0.35, -- oyuna ilk girince
	MusicVolume = 0.18, -- birkaç saniye sonra kısılır
	MusicFadeAfter = 20, -- kaç sn sonra kısılsın
	MusicStormVolume = 0.07, -- fırtınanın altındayken (yağmur duyulsun)

	-- ADA MÜZİKLERİ (özgün). Oyuncu adaya/bölgeye girince müzik yumuşakça değişir.
	-- Her ada bir liste: birden fazla parça yazarsan sırayla çalar. Boş ("") kalan ada Warm'ın müziğini çalar.
	-- Warm da boşsa yukarıdaki Music listesi kullanılır.
	IslandMusic = {
		Warm = { "rbxassetid://111167379087001" }, -- Island Breeze
		Coral = { "rbxassetid://108535555472289" }, -- Mermaid Island
		Swamp = { "rbxassetid://78372990857905" }, -- Shrouded Swamp
		Frost = { "rbxassetid://119556851675862" }, -- Frostbite Fjord
		Ashen = { "rbxassetid://76389834772238" }, -- Ashen Caldera
		-- 4. ada zindanı (Config/Dungeon): odaya girince müzik değişir
		FrostArena = { "rbxassetid://122322616095415" }, -- Frost Warden boss savaşı (FrostBoss)
		FrostFountain = { "rbxassetid://111986155711560" }, -- Büyük Peri çeşmesi (FairyFountain)
	},
	MusicCrossfade = 2.5, -- bölge değişince eski müzik bu kadar saniyede söner, yenisi açılır
	IslandRadius = 1200, -- Swamp/Frost/Ashen: Workspace.SeaMapDestinations.<id> parçasına bu kadar yakınsan o adadasın

	Rain = "rbxassetid://5911952995", -- yağmur döngüsü
	RainVolume = 0.7,
	Thunder = { "rbxassetid://139319051979882", "rbxassetid://130457325001606" },
	ThunderVolume = 0.4, -- Ege (13 Ara): biraz kısıldı (eskiden 0.9)

	Splash = "rbxassetid://9125703162", -- balık vurunca / tutunca su sesi
	Reel = "rbxassetid://9114454025", -- olta makarası (çekerken döngü)
	NewFish = "rbxassetid://1839881844", -- yeni tür ilk kez tutulunca kısa fanfar
	CatchJingle = "rbxassetid://1848281810", -- balık tutunca kısa müzik
	HoHo = "rbxassetid://140460517641927", -- yaşlı balıkçının "Ho ho!" kahkahası (öğretici)
	Click = "rbxassetid://88424780620282", -- öğretici / dükkân butonları (eskiden su sesiydi; artık UIClick ile aynı)
	StormCatch = "rbxassetid://130457325001606", -- fırtınada tutunca gök gürültüsü
	Purchase = "rbxassetid://91609406292294", -- olta / tekne alınca para eksilme sesi (retro kasa "ka-ching")

	-- Atış eğitimi (Gunnery Range). Hepsi Creator Store'dan ücretsiz sesler; numarayı değiştirerek başkasıyla değiştirebilirsin.
	Cannon = "rbxassetid://72411732778781", -- top atışı
	ShipHit = "rbxassetid://9120187684", -- gülle tahtaya çarpınca (ahşap parçalanma)
	ShipBlastSmall = "rbxassetid://17520934057", -- zincirleme küçük patlamalar
	ShipBlastBig = "rbxassetid://106108995063585", -- ana patlama (anime / Dragon Ball tarzı)
	ShipBlastLayer = "rbxassetid://83045267644362", -- ana patlamanın altına binen ağır "boom"
	ShipBlastFar = "rbxassetid://71210968604540", -- uzaktan gelen yankı

	-- Eğitim körfezi ortam sesleri (Pro Sound Effects, ücretsiz)
	BayWaterfall = "rbxassetid://9116496316", -- şelale döngüsü (3B, şelalenin dibinde)
	BayCave = "rbxassetid://9112775175", -- mağara ağzındaki ürkütücü uğultu (3B)
	BayAmbience = "rbxassetid://9112828911", -- liman: tahta gıcırtısı, su şıpırtısı (körfezdeyken 2B)

	-- Kale kapısı görevi
	QuestMusic = "rbxassetid://9043602056", -- aksiyon müziği: "Ghost Ship" (APM), kapı açılınca başlar, gemi batınca durur
	QuestMusicVolume = 0.5,
	VictorySting = "rbxassetid://83315768373322", -- "Island 3 unlocked" zafer müziği (APM)
	-- Sandık / enkaz açılışı (client/Effects/LootReveal). Pro Sound Effects + APM, ücretsiz
	ChestShake = "rbxassetid://9120829478", -- sallanırken tahta gıcırtısı
	ChestRiser = "rbxassetid://1837834284", -- açılmadan önce yükselen gerilim
	ChestOpen = "rbxassetid://9120881884", -- kapak açılma gıcırtısı
	ChestFanfare = "rbxassetid://1840076509", -- yeşil / mavi ödül: kısa neşeli müzik
	ChestFanfareBig = "rbxassetid://9041792228", -- mor / sarı ödül: büyük müzik
	Whoosh = "rbxassetid://9120718279", -- kamera kırbaç zoom (Pro Sound Effects)
	-- Kutsamalı atış (client/Effects/CastCinematics), Pro Sound Effects
	UnderwaterDrone = "rbxassetid://9112795400", -- derin su uğultusu (döngü)
	WaterPlunge = "rbxassetid://9119481909", -- yem suya girer
	UnderwaterBubbles = "rbxassetid://9125409816", -- batarken kabarcıklar
	BubbleBurst = "rbxassetid://9120310416", -- Golden Fish yemi yutar
	RewardPop = "rbxassetid://109359226723492", -- her ödül kartı çıkınca "pop"
	GateCreak = "rbxassetid://9120839599", -- ahşap kapı gıcırtısı (yavaş çalınır = dev kapı)
	ChainRattle = "rbxassetid://9116791182", -- vinç zinciri şıngırtısı

	-- ÖZGÜN SESLER (SokaFish ses paketi, kodla sentezlendi). Dosyalar: sokafish-sfx.zip
	-- Yükledikten sonra numarayı "rbxassetid://123..." şeklinde yapıştırın. Boş ("") = sessiz, oyun bozulmaz.
	UIClick = "rbxassetid://88424780620282", -- bütün butonlar (otomatik)
	UIOpen = "rbxassetid://126704293620681", -- menü açılınca (envanter, kitap, harita, dükkân, havuz ekranı)
	UIClose = "rbxassetid://79712232310008", -- menü kapanınca
	NotifyDing = "rbxassetid://133580164220337", -- normal bildirim
	ErrorBonk = "rbxassetid://105574312298944", -- kırmızı (hata) bildirim, depo dolu, uzaktasın
	Cast = "rbxassetid://120700272513083", -- olta atma vuşu (3B, herkes duyar)
	BobberPlop = "rbxassetid://87731663082283", -- şamandıra suya düşer (3B, herkes duyar)
	FishEscape = "rbxassetid://118544104850912", -- balık kaçtı / erken / geç bastın
	SellCoins = "rbxassetid://99832732852599", -- satış ve havuzdan satış (para fışkırması)

	-- ATMOSFER (özgün). Numaraları yükledikten sonra yazın; boş = sessiz.
	PaddleSplash = "rbxassetid://74771576717362", -- kürek suya girince (3B, herkes duyar)
	BoatCreak = "rbxassetid://87911554163890", -- ahşap tekne gıcırtısı, tekne kullanılırken ara ara (3B)
	BoatWater = "rbxassetid://73388106841240", -- tekne giderken su yarılması, hızla açılır (3B, döngü)
	OceanShore = "rbxassetid://128365848372932", -- kıyı dalgaları + martılar (2B ortam döngüsü)
	OceanRegions = { Warm = true, Coral = true }, -- okyanus ortam sesinin çaldığı adalar
	BoatCreakEvery = { 6, 14 }, -- gıcırtı en az / en çok kaç saniyede bir

	-- 4. ADA: FROSTBITE FJORD (özgün, frost-sounds.zip). Boş ("") = sessiz.
	IceMelt = "rbxassetid://95572122775141", -- Fire in a Jar buzu eritir (3B, deliğin başında; server/Frost/FrostService)
	SpinCharge = "rbxassetid://132294870041614", -- spin attack doldu (client/Frost/FairyClient)
	SpinRelease = "rbxassetid://118340816352741", -- spin attack dönüşü (kendin 2B, başkaları 3B)
	KeyGet = "rbxassetid://113673436508703", -- sandıktan Frost Key (3B, sandıkta; server/Frost/DungeonService)
	DoorUnlock = "rbxassetid://111186198529611", -- kilitli kapı / peri kapısı açıldı (3B, varış noktasında)
	FairyUpgrade = "rbxassetid://90267412867845", -- periden yükseltme alındı (3B, peride)
	CaveAmbience = "rbxassetid://90701519909284", -- zindanın içi (2B ortam döngüsü, attribute InDungeon)
	FrostWind = "rbxassetid://89040101649012", -- buzul adasında dışarıda (2B ortam döngüsü)

	-- Ses seviyeleri (0-1). Kulağa göre buradan ayarlayın.
	Volumes = {
		-- Atmosfer: müziğin altında kalacak şekilde kısık. SokaFish ses paketi sayfasındaki mikserle ayarlandı.
		PaddleSplash = 0.28, -- kendi küreğin (diğer oyuncularınki bunun %60'ı)
		BoatCreak = 0.18,
		BoatWater = 0.25, -- tam hızdaki seviye
		OceanShore = 0.15,
		UIClick = 0.35,
		UIOpen = 0.45,
		UIClose = 0.4,
		NotifyDing = 0.4,
		ErrorBonk = 0.35,
		Cast = 0.7,
		BobberPlop = 0.8,
		FishEscape = 0.55,
		SellCoins = 0.6,
		-- 4. ada
		IceMelt = 0.8,
		SpinCharge = 0.5,
		SpinRelease = 0.6,
		KeyGet = 0.6,
		DoorUnlock = 0.7,
		FairyUpgrade = 0.6,
		CaveAmbience = 0.3,
		FrostWind = 0.14,
	},

	-- Açılınca/kapanınca UIOpen/UIClose çalan menüler: ScreenGui adı, ya da "ScreenGui/Çerçeve" (Visible izlenir)
	MenuGuis = {
		"InventoryGui/Backpack",
		"CollectionBookGui",
		"SeaMapGui",
		"ShopGui",
		"PoolScreenGui",
	},
	-- Bu ScreenGui'lerin butonları otomatik tıklama sesi çalmaz (kendi sesleri var)
	NoClickGuis = { "FishingGui", "ShopGui" },
}
