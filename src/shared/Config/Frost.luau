--!strict
-- 4. ada: Frostbite Fjord (Buzul Fiyordu). Mermaid Island'ın çok doğusunda ayrı bir deniz.
-- Builder: server/MapBuilder/Frost.luau  ->  Studio command bar:
--   require(game.ServerScriptService.Server.MapBuilder).Frost()            -- hepsi
--   require(game.ServerScriptService.Server.MapBuilder).Frost("terrain")   -- sadece arazi
--   require(game.ServerScriptService.Server.MapBuilder).Frost("props")     -- sadece yapılar, buz delikleri, işaretler
-- Tüm {x, z} değerleri Origin'e göre stud (X doğu, Z güney). Su yüzeyi y = 0.
--
-- Oynanış: buzul adacıklarında DONMUŞ buz delikleri var. Oyuncu limandaki tezgâhtan "Fire in a Jar" alır,
-- deliğin yanında E (ya da dokun) ile buzu eritir; delik MeltSeconds boyunca açık kalır ve orada tutulan
-- balıklar daha değerlidir (HoleLuck + sadece deliklerde çıkan balıklar, Config/Fish "Hole").
-- Sunucu: server/Frost/FrostService.luau
local Frost = {
	Origin = Vector3.new(14500, 0, 1500),
	SeabedY = -40,
	-- Bölgenin tamamı (önce temizlenip suyla dolar; kıyıyı ve kayalıkları Border çizer)
	Clear = { x0 = -2300, z0 = -1900, x1 = 2300, z1 = 1900 },
	-- Kıyı şekli: elips + gürültü. bays: { açı (0 doğu, 90 güney, 180 batı, 270 kuzey), genişlik (derece), derinlik (+ fiyort, - burun) }
	-- Fiyortlar: karaya derin giren dar su kolları. calm: kıyının sakin kaldığı yön (liman, güney)
	Coast = {
		cx = 0, cz = 0, a = 1650, b = 1300,
		bays = { { 200, 5, 420 }, { 250, 4, 450 }, { 315, 5, 400 }, { 20, 4, 440 }, { 140, 6, 300 }, { 170, 9, -220 }, { 45, 10, -200 }, { 285, 12, -160 } },
		calm = { { 90, 32 } },
	},
	CliffHeight = 150, -- kıyı kayalıklarının en yüksek yeri (dış kenarda)

	-- 1) Liman (güney): kar kaplı düzlük, tahta iskele, kulübeler, Fire in a Jar tezgâhı
	Harbor = {
		x = 0, z = 1180, r = 190, -- düzlüğün merkezi ve yarıçapı
		groundY = 5, -- düzlüğün yüksekliği
		spawn = { 0, 1160 }, -- oyuncunun ışınlandığı yer (kuzeye, iskeleye bakar)
		pier = { x = 0, z0 = 1010, z1 = 860, w = 12 }, -- iskele: z0 karada, z1 denizde
		boat = { -26, 880 }, -- oyuncunun teknesi: iskelenin sol yanı
		deckY = 6.5,
		cabins = { { -95, 1215, 20 }, { 92, 1230, -15 }, { -140, 1130, 50 }, { 140, 1150, -55 }, { -40, 1275, 5 } }, -- { x, z, yön (derece) }
		market = { -62, 1080, 25 }, -- balık satma tezgâhı { x, z, yön } (SellService, "FishMarket" tag'i)
		lighthouse = { 150, 1090 }, -- deniz feneri (düzlüğün doğu ucu)
		waterfall = { -70, 1360, 28 }, -- donmuş şelale: arkadaki kayalığın yüzü { x, z, genişlik }
		fire = { 0, 1105 },
		jarStall = { 58, 1110, -30 }, -- Fire in a Jar tezgâhı { x, z, yön }
	},

	-- 2) Buzul adacıkları: { x, z, yarıçap, delik sayısı }. Her adacıkta düz, karlı bir tepe ve donmuş buz delikleri
	Islets = {
		{ -880, -260, 120, 3 },
		{ -380, -720, 95, 2 },
		{ 320, -520, 130, 3 },
		{ 920, -180, 105, 2 },
		{ -1150, 150, 85, 1 },
		{ 720, 520, 100, 2 },
		{ -330, 260, 90, 2 },
		{ 1100, -650, 80, 1 },
		{ 40, -120, 70, 1 },
	},
	IsletHeight = 4.5, -- adacık tepesinin su üstündeki yüksekliği (delikler bu düzlükte)

	-- 3) Balina Mezarlığı (batı): dev balina iskeletleri, terk edilmiş balinacı kampı, hazine sandıkları, buz iskeletleri
	--    (düşmanlar: Config/Enemies Islands.WhaleGraveyard)
	Graveyard = {
		x = -750, z = 500, r = 170, height = 5,
		-- balina iskeletleri: { x, z, yön (derece), boy }
		whales = { { -780, 450, 25, 96 }, { -690, 590, -60, 72 }, { -860, 590, 140, 54 } },
		camp = { -650, 410 }, -- balinacı kampı (çadır, ateş, zıpkınlar)
		-- hazine sandıkları: { x, z, yön, Tier } (TreasureService; Tier = Config/Treasure)
		chests = { { -800, 452, 20, "Large" }, { -700, 610, -60, "Medium" }, { -640, 420, 0, "Medium" } },
	},

	-- 4) Buzdağları (denizde yüzen) { x, z, boy } ve kaya kuleleri { x, z, grup yarıçapı }
	Icebergs = {
		{ -450, 840, 26 }, { 480, 760, 20 }, { -1350, -300, 34 }, { 1450, 150, 30 }, { -150, -1100, 40 },
		{ 650, -1000, 28 }, { -850, -850, 24 }, { 950, 700, 22 }, { -1100, 780, 30 }, { 200, 300, 14 },
		{ -700, 120, 16 }, { 560, 120, 18 },
	},
	Outcrops = { { -1250, 550, 80 }, { 1400, -300, 90 }, { -1100, -750, 70 }, { 1150, 350, 55 } },

	-- Buz delikleri ve Fire in a Jar
	Hole = {
		diameter = 9, -- delik çapı (stud)
		MeltSeconds = 180, -- eritilen delik bu kadar açık kalır (sonra yeniden donar)
		Luck = 2, -- deliğe atılan oltada şans çarpanı (nadir balık şansı artar)
		PromptDistance = 12,
	},
	FireJar = {
		name = "Fire in a Jar",
		price = 1500, -- limandaki tezgâhta fiyatı ($). Bir delik ~3 dk açık kalır; ekonomiye göre ayarla
		max = 10, -- en fazla taşınabilen kavanoz
		freeOnFirstVisit = 2, -- adaya ilk gelişte hediye (bir kez)
	},

	-- Su rengi ve atmosfer (sadece oyuncu bu bölgedeyken, sadece onun ekranında)
	Water = {
		color = Color3.fromRGB(54, 118, 148), -- buz mavisi
		transparency = 0.12,
		reflectance = 0.25,
		waveSize = 0.08,
		waveSpeed = 6,
	},
	Atmosphere = {
		ClockTime = 17.4, -- alacakaranlık: alçak kış güneşi, gökte kuzey ışıkları görünsün
		Brightness = 2.6,
		Ambient = Color3.fromRGB(118, 132, 158),
		OutdoorAmbient = Color3.fromRGB(150, 166, 192),
		ExposureCompensation = 0.2,
		atmDensity = 0.34, -- soğuk, mavimsi pus
		atmOffset = 0.15,
		atmColor = Color3.fromRGB(212, 226, 242),
		atmDecay = Color3.fromRGB(150, 176, 206),
		atmGlare = 0.1,
		atmHaze = 1.6,
		ccTint = Color3.fromRGB(226, 238, 255),
		ccSaturation = -0.1,
		ccContrast = 0.08,
		ccBrightness = 0.02,
		bloomIntensity = 0.7,
		bloomThreshold = 1.2,
	},
	Snow = true, -- bölgedeyken kar yağar (client)
	-- Kuzey ışıkları (aurora): bölgedeyken gökyüzünde dalgalanan perdeler (client/Effects/SwampAtmosphere)
	Aurora = {
		enabled = true,
		distance = 1100, -- oyuncudan uzaklık (kuzeyde). Atmosfer pusu uzağı soldurur; görünmezse küçült
		height = 420, -- perdelerin ortası (oyuncunun üstünde)
		width = 2400, -- toplam genişlik
		bands = 3, -- üst üste kaç perde
		colors = { Color3.fromRGB(90, 255, 170), Color3.fromRGB(80, 210, 255), Color3.fromRGB(190, 120, 255) },
	},

	-- Bölge sınırı: X > MinX ise oyuncu Buzul Fiyordunda (Mermaid Island atolü X ~9400'de biter)
	Region = { MinX = 11000 },
}

function Frost.Contains(pos: Vector3): boolean
	return pos.X > Frost.Region.MinX
end

return Frost
