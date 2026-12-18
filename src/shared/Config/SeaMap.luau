--!strict
-- Korsan haritası (ada seçimi) ayarları. Yeni ada eklemek = listeye yeni satır.
--
-- Her ada:
--   id            benzersiz ad (boşluksuz)
--   name          haritada görünen ad
--   x, y          haritadaki yeri, 0-1 arası (x: 0 sol, 1 sağ; y: 0 üst, 1 alt)
--   level         açılması için gereken tekne seviyesi (0 = baştan açık)
--   playerLevel   ayrıca gereken oyuncu level'ı (Config/Levels)
--   image         kendi ada görselin: "rbxassetid://123..." (boş "" ise ada elle çizilir)
--   description   seçince altta görünen kısa yazı
--   travel        nereye ışınlanılır:
--                   "Main"  -> ana ada (spawn)
--                   "Dest"  -> Workspace.SeaMapDestinations içindeki, id ile aynı isimli Part
--                   nil     -> henüz yapılmadı ("coming soon" mesajı)
--   seed          elle çizilen adanın şekli (farklı sayı = farklı şekil)
--   theme         elle çizilen portrenin stili

export type SeaIsland = {
	id: string,
	name: string,
	x: number,
	y: number,
	level: number,
	playerLevel: number?,
	image: string,
	description: string,
	travel: string?,
	lockedMessage: string?, -- kilitliyken gösterilecek özel yazı (yoksa LockedMessage)
	attribute: string?, -- ayrıca bu oyuncu attribute'u true olmalı (ör. "Island3Unlocked")
	seed: number,
	theme: string?,
}

local SeaMap = {}

-- Adalar arası yolculuk animasyonu (client: Effects/SailCinematic, server: SeaMapService)
SeaMap.Sail = {
	PivotAt = 2.3, -- server oyuncuyu bu saniyede ışınlar (ekran o an bembeyaz)
	SailTime = 2.2, -- teknenin denizde süzüldüğü süre
	Distance = 170, -- bu sürede gittiği yol (stud)
	Bell = "rbxassetid://133862401282144", -- gemi çanı (ding ding)
	Spray = "rbxassetid://9120618797", -- dalga / su fışkırması
}

-- Tekne seviyeleri: oyuncunun sahip olduğu en yüksek seviyeli tekne sayılır
SeaMap.BoatLevels = {
	Rowboat = 1,
	Kayak = 2, -- Fishing Skiff
	Sloop = 3,
	Warship = 4,
	DenizKurdu = 5,
	KaraKalyon = 6,
	HayaletGemi = 7,
}

-- Kilitli adaya tıklayınca çıkan yazı (%d = gereken seviye)
SeaMap.LockedMessage = "You need a Level %d boat to unlock this island!"
SeaMap.PlayerLevelMessage = "Reach Level %d to sail to %s!"
SeaMap.ComingSoonMessage = "This island hasn't been charted yet. Coming soon!"

-- Parşömen için kendi görselini kullanmak istersen buraya yaz ("" = kodla çizilir)
SeaMap.ParchmentImage = ""

-- theme: elle çizilen portrenin stili ("tropical", "coral", "swamp", "ice", "volcano")
SeaMap.Islands = {
	{ id = "Warm", name = "Warm Waters", x = 0.16, y = 0.34, level = 0, image = "", theme = "tropical", seed = 1, travel = "Main",
		description = "The peaceful starting seas. Rich with common fish, gentle waves, and busy docks." },
	{ id = "Coral", name = "Mermaid Island", x = 0.35, y = 0.66, level = 4, playerLevel = 10, image = "", theme = "coral", seed = 2, travel = "Dest",
		lockedMessage = "Buy the Warship to unlock Mermaid Island!",
		description = "Temples, wrecks and coral. The mermaid guards a sealed mountain pass." },
	{ id = "Swamp", name = "Shrouded Swamp", x = 0.53, y = 0.34, level = 4, playerLevel = 15, image = "", theme = "swamp", seed = 3, travel = "Dest",
		attribute = "Island3Unlocked", -- Mermaid Island kapı görevi bitince açılır (PracticeService)
		lockedMessage = "Sink the enemy ship behind the Mermaid Island gate to unlock the Swamp!",
		description = "A misty swamp archipelago. Ancient temples, cursed wrecks and pirate ships." },
	{ id = "Frost", name = "Frostbite Fjord", x = 0.71, y = 0.66, level = 3, playerLevel = 28, image = "", theme = "ice", seed = 4, travel = "Dest",
		description = "Icy fjords and glacier islets. Melt the frozen ice holes with a Fire in a Jar for rare fish!" },
	{ id = "Ashen", name = "Ashen Caldera", x = 0.88, y = 0.34, level = 4, playerLevel = 35, image = "", theme = "volcano", seed = 5,
		description = "A burning volcano. Legendary fish swim in the hot sea." },
}

-- Oyuncunun tekne seviyesi (sahip olunan teknelerden en yükseği)
function SeaMap.BoatLevel(ownedBoats: { string }?): number
	local best = 0
	for _, id in ownedBoats or {} do
		best = math.max(best, SeaMap.BoatLevels[id] or 0)
	end
	return best
end

function SeaMap.Get(id: string): SeaIsland?
	for _, isl in SeaMap.Islands do
		if isl.id == id then
			return isl :: any
		end
	end
	return nil
end

return SeaMap
