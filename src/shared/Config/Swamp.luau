--!strict
-- 3. ada: Shrouded Swamp (Bataklık & Savaş Takımadası). Mermaid Island'ın kuzeyinde ayrı bir deniz.
-- Builder: server/MapBuilder/Swamp.luau  ->  Studio command bar:
--   require(game.ServerScriptService.Server.MapBuilder).Swamp()          -- hepsi
--   require(game.ServerScriptService.Server.MapBuilder).Swamp("terrain") -- sadece arazi
--   require(game.ServerScriptService.Server.MapBuilder).Swamp("props")   -- sadece yapılar / ağaçlar
-- Tüm {x, z} değerleri Origin'e göre stud (X doğu, Z güney). Su yüzeyi y = 0.
-- Adalar arasında köprü YOK: sadece tekneyle gidilir (asma köprü sadece başlangıç koyunun içinde).
local Swamp = {
	Origin = Vector3.new(6000, 0, -5200),
	SeabedY = -40,
	-- Bölgenin tamamı (önce temizlenip suyla dolar; kıyıyı ve ormanı Coast çizer)
	Clear = { x0 = -2500, z0 = -1900, x1 = 2500, z1 = 1900 },
	-- Kıyı şekli: merkez + elips yarıçapları (yaklaşık 3900 x 2760 deniz), açıya bağlı gürültü ile bozulur.
	-- bays: { açı (derece; 0 doğu, 90 güney, 180 batı, 270 kuzey), genişlik (derece), derinlik (+ koy / fiyort, - burun) }
	-- calm: kıyının sakin kaldığı yönler (liman)
	Coast = {
		cx = 0, cz = -40, a = 1950, b = 1380,
		bays = { { 215, 6, 420 }, { 335, 8, 350 }, { 28, 6, 300 }, { 125, 6, 320 }, { 145, 9, -240 }, { 50, 9, -240 }, { 300, 12, -200 }, { 242, 6, 300 }, { 350, 8, -180 } },
		calm = { { 90, 35 } },
	},
	Islets = 12, -- kıyıya yakın dağınık bataklık adacıkları

	-- 1) Başlangıç koyu (alt orta): hilal kayalıkla çevrili sıcak kamp + tarak şeklinde iskele + 3 satılık gemi
	-- Builder: server/MapBuilder/SwampHarbor.luau, gemiler: MapBuilder/Ships.luau
	Harbor = {
		x = 0, z = 1100, r = 150, -- liman bölgesinin merkezi (orman ve adacıklar buradan uzak durur)
		spawn = { 0, 1062 }, -- oyuncunun ışınlandığı yer; kuzeye (iskeleye ve açık denize) bakar
		boat = { -104, 830 }, -- oyuncunun teknesi: 1. rıhtımın sol yanı
		deckY = 7.6, -- iskele üstü (kamp zemini arazide ~7.2 çıkıyor)
		groundY = 5, -- kamp zemini (arazi yüzeyi bunun ~2 üstünde oluşur; patika yükseklikleri de öyle)
		-- hilal kayalığın sırtı: { x, z, yükseklik, genişlik }; batı burnundan arkayı dolanıp doğu burnuna
		ridge = {
			{ -212, 866, 17, 34 }, { -205, 925, 21, 30 }, { -180, 990, 30, 32 }, { -150, 1065, 38, 34 }, { -105, 1135, 45, 36 },
			{ -30, 1168, 40, 34 }, { 55, 1160, 47, 36 }, { 120, 1115, 41, 34 }, { 155, 1045, 35, 32 }, { 180, 980, 29, 30 },
			{ 196, 920, 20, 27 }, { 190, 868, 9, 22 },
		},
		-- taş patikalar: { x, z, yükseklik }, w = yarı genişlik
		paths = {
			main = { w = 6, pts = { { 0, 1078, 5 }, { 4, 1045, 5 }, { -3, 1012, 5 }, { 0, 984, 5 } } },
			head = { w = 5, pts = { { -4, 1022, 5 }, { -55, 1012, 5 }, { -112, 1000, 5.5 }, { -150, 968, 10 }, { -180, 925, 15 }, { -196, 886, 15 } } },
			enchant = { w = 4, pts = { { 2, 1034, 5 }, { 28, 1036, 5 }, { 50, 1042, 5 } } },
		},
		headland = { -207, 868, 24, 15 }, -- deniz fenerinin düzlüğü { x, z, yarıçap, yükseklik }
		fire = { -32, 1044 },
		enchant = { 60, 1044 }, -- boş enchant alanı (NPC ve örs sonra)
		plaza = { x0 = -118, x1 = 132, z0 = 862, z1 = 902 }, -- ana iskele meydanı
		-- satılık gemiler: soldan sağa büyür. x = parmak iskele, len = uzunluğu, w = genişliği (en çok 12: DockService sınırı)
		-- price / pearls sadece tabela yazısı; asıl fiyat Config/Boats'ta (ikisini birlikte değiştir)
		berths = {
			{ id = "DenizKurdu", name = "SEA WOLF", info = "Small  •  Agile", price = 250000, pearls = 500, x = -80, len = 46, w = 10 },
			{ id = "KaraKalyon", name = "BLACK CORVETTE", info = "Medium  •  Armed", price = 300000, pearls = 650, x = 0, len = 76, w = 12 },
			{ id = "HayaletGemi", name = "GHOST SHIP", info = "Market Special", price = 0, pearls = 1000, x = 84, len = 108, w = 12 },
		},
	},

	-- 2) Lanetli Koy (üst): yüksek kayalıklarla çevrili yuvarlak koy, girişi güneyde ve geniş
	Cove = {
		x = 0, z = -930, -- koyun merkezi (girdap burada)
		innerR = 400, -- su alanı yarıçapı
		wallR = 300, -- kaya halkasının kalınlığı
		height = 200, -- kayalıkların yüksekliği
		-- güneydeki giriş: batı ve doğu yanı farklı açıda biter (simetrik değil); iç kenarda ~600 stud genişlik
		mouthL = 42,
		mouthR = 68,
		-- koy içi / girişteki kaya kuleleri: { açı, coveR çarpanı, grup yarıçapı }
		stacks = { { 128, 1.05, 45 }, { 30, 1.25, 38 }, { 200, 0.78, 26 } },
	},

	-- 3) Yeşim Tapınağı adası (sol orta) + en soldaki küçük ada
	-- kuzeybatıya kaymış, büyük ve uzun; kumsal doğu-kuzeydoğuda
	Jade = { x = -1150, z = -360, r = 235, cove = { 175, -55 } },
	LeftIslet = { x = -1520, z = 330, r = 75 },

	-- 4) Karanlık Harabe adası (sağ orta)
	-- güneydoğuya kaymış, daha küçük ve sarp; kumsal + çürük iskele batı-güneybatıda
	Ruin = { x = 980, z = 10, r = 200, cove = { -160, 60 } },

	-- 5) Kenarlardaki kayalıklar ve yarı batık gemiler (salvage)
	-- deniz kayası kulesi grupları { x, z, grup yarıçapı }
	Outcrops = { { -1560, 760, 105 }, { 1600, 880, 80 }, { -1330, -1010, 75 }, { 1450, -820, 115 }, { 1330, 360, 45 }, { -860, 880, 50 }, { -420, -420, 32 }, { 560, 700, 40 }, { 300, -170, 24 } },
	Wrecks = {
		{ x = -1350, z = 560, yaw = 35 },
		{ x = 1420, z = 640, yaw = -50 },
		{ x = -620, z = 1180, yaw = 80 },
		{ x = 880, z = -620, yaw = 15 },
	},

	-- Su rengi ve atmosfer (sadece oyuncu bu bölgedeyken, sadece onun ekranında)
	Water = {
		color = Color3.fromRGB(22, 65, 68), -- koyu bataklık yeşili / turkuaz
		transparency = 0.3,
		reflectance = 0.05,
		waveSize = 0.12,
		waveSpeed = 7,
	},
	Atmosphere = {
		ClockTime = 17.5, -- loş akşamüstü
		Brightness = 2.2,
		Ambient = Color3.fromRGB(96, 116, 110),
		OutdoorAmbient = Color3.fromRGB(122, 146, 136),
		ExposureCompensation = 0.25,
		atmDensity = 0.35, -- yeşilimsi gri sis (büyütürsen uzak adalar kaybolur)
		atmOffset = 0.2,
		atmColor = Color3.fromRGB(142, 160, 148),
		atmDecay = Color3.fromRGB(118, 140, 130),
		atmGlare = 0,
		atmHaze = 2,
		ccTint = Color3.fromRGB(205, 228, 212),
		ccSaturation = -0.12,
		ccContrast = 0.14,
		ccBrightness = -0.03,
		bloomIntensity = 0.9,
		bloomThreshold = 1.1,
	},
	-- Başlangıç koyunun içi: sis dışarıda kalır, ışık sıcak ve sarı (yazılmayanlar Atmosphere'den gelir)
	HarborAtmosphere = {
		x = 0, z = 985, r = 250, -- kamera bu dairenin içindeyken
		Brightness = 2.5,
		Ambient = Color3.fromRGB(124, 110, 94),
		OutdoorAmbient = Color3.fromRGB(150, 138, 118),
		ExposureCompensation = 0.3,
		atmDensity = 0.24,
		atmColor = Color3.fromRGB(196, 180, 150),
		atmDecay = Color3.fromRGB(150, 130, 104),
		atmHaze = 1.2,
		ccTint = Color3.fromRGB(255, 238, 212),
		ccSaturation = 0.08,
		ccContrast = 0.1,
		ccBrightness = 0,
	},
	-- Bölge sınırı: X > MinX ve Z < MaxZ ise oyuncu Bataklıkta (Mermaid Island bunun güneyinde kalır)
	Region = { MinX = 3000, MaxZ = -2700 },
}

function Swamp.Contains(pos: Vector3): boolean
	return pos.X > Swamp.Region.MinX and pos.Z < Swamp.Region.MaxZ
end

-- başlangıç koyunun içinde mi?
function Swamp.InHarbor(pos: Vector3): boolean
	local H = Swamp.HarborAtmosphere
	local dx, dz = pos.X - Swamp.Origin.X - H.x, pos.Z - Swamp.Origin.Z - H.z
	return dx * dx + dz * dz < H.r * H.r
end

return Swamp
