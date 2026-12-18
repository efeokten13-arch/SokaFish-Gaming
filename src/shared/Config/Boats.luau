--!strict
-- Tekne seviyeleri.
-- slots: depolama slotu sayısı (1 tanesi korumalı)
-- speed: en yüksek hız (stud/sn). Karakter yürüyüşü 16.
-- turnIdle (isteğe bağlı): dururken dönüş hızı (varsayılan 0.18; hareket halinde tam hız)
-- oceans: bu tekneyle girilebilen okyanuslar
-- level: satın almak için gereken oyuncu level'ı (Config/Levels)
-- pearls: inci fiyatı. price > 0 ise para YA DA inci ile alınır; price = 0 ise sadece inci
-- market: özel market gemisi (dükkânda "Market" yazar)

local Boats = {
	Rowboat = { displayName = "Rowboat", level = 1, price = 1, slots = 3, speed = 215, oceans = { "Warm" }, order = 1 },
	Kayak = { displayName = "Fishing Skiff", level = 4, price = 100, slots = 5, speed = 312, oceans = { "Warm" }, order = 2 },
	Sloop = { displayName = "Sloop", level = 6, price = 2500, slots = 7, speed = 371, oceans = { "Warm", "Deep" }, order = 3 },
	-- GEÇİCİ (DEV): Warship hızı 5x (429 -> 2145). Test için; sonra 429 yap.
	Warship = { displayName = "Warship", level = 10, price = 50000, slots = 9, speed = 2145, oceans = { "Warm", "Deep", "Mystery" }, order = 4 },
	-- Ada 3 (Swamp) gemileri. Model: ServerStorage.ShipTemplates.<id>
	DenizKurdu = { displayName = "Sea Wolf", level = 16, price = 250000, pearls = 500, slots = 10, speed = 450, oceans = { "Warm", "Deep", "Mystery" }, order = 5 },
	KaraKalyon = { displayName = "Black Corvette", level = 20, price = 300000, pearls = 650, slots = 12, speed = 480, oceans = { "Warm", "Deep", "Mystery" }, order = 6 },
	-- Ghost Ship sadece 1000 inci ile (özel market gemisi)
	HayaletGemi = { displayName = "Ghost Ship", level = 24, price = 0, pearls = 1000, market = true, slots = 14, speed = 520, oceans = { "Warm", "Deep", "Mystery" }, order = 7 },
}

Boats.ProtectedSlots = 1
Boats.Starter = "Rowboat" -- slot sayısı için varsayılan; tekne artık iskeleden satın alınır
-- İskelede sergilenen ve satılan tekneler (sırayla slip 1, 2, 3)
Boats.ShopOrder = { "Rowboat", "Kayak", "Sloop", "Warship", "DenizKurdu", "KaraKalyon", "HayaletGemi" }

return Boats
