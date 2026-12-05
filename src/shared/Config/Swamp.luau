--!strict
-- 3. ada: Shrouded Swamp (Bataklık & Savaş Takımadası). Mermaid Island'ın kuzeyinde ayrı bir deniz.
-- Builder: server/MapBuilder/Swamp.luau  ->  Studio command bar:
--   require(game.ServerScriptService.Server.MapBuilder).Swamp()          -- hepsi
--   require(game.ServerScriptService.Server.MapBuilder).Swamp("terrain") -- sadece arazi
--   require(game.ServerScriptService.Server.MapBuilder).Swamp("props")   -- sadece yapılar / ağaçlar
-- Tüm {x, z} değerleri Origin'e göre stud (X doğu, Z güney). Su yüzeyi y = 0.
-- Köprü YOK: bütün adalar sadece tekneyle gidilir.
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

	-- 1) Güvenli liman (alt orta): güney kıyısından denize uzanan yarım ay ada
	Harbor = {
		x = 0, z = 1100, r = 150, -- ana yarım daire (kuzey kıyısı z = 950); güneyi ormana bağlı
		pierTip = 740, -- orta iskelenin kuzey ucu (z)
		spawn = { 0, 1022 }, -- oyuncunun ışınlandığı yer (meydan)
		boat = { 0, 690 }, -- teknenin geldiği yer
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
	-- Bölge sınırı: X > MinX ve Z < MaxZ ise oyuncu Bataklıkta (Mermaid Island bunun güneyinde kalır)
	Region = { MinX = 3000, MaxZ = -2700 },
}

function Swamp.Contains(pos: Vector3): boolean
	return pos.X > Swamp.Region.MinX and pos.Z < Swamp.Region.MaxZ
end

return Swamp
