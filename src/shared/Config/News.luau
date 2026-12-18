--!strict
-- Meydandaki haber panosu slaytları (NewsBoardService 3 sn'de bir sırayla gösterir).
-- image: "rbxassetid://..." (boşsa sadece renkli arka plan + yazı). Yeni güncelleme = listeye bir satır ekle.
local News = {}

News.Interval = 3 -- sn
News.Angle = 45 -- meydanda konum (derece; 0 = doğu, 90 = güney). Lider tablosu 225'te, bu tam karşısı.
News.Distance = 35

News.Slides = {
	{ image = "rbxassetid://133951663735888", title = "NEW: Island 3 - Shrouded Swamp", text = "Sail into the fog and fight cursed pirates!" },
	{ image = "rbxassetid://97567090802452", title = "Pirate Treasure", text = "Defeat pirates and open their chests for rare loot" },
	{ image = "rbxassetid://130418895276010", title = "Enchant Your Rod", text = "Visit the enchant altar for luck, speed and more" },
	{ image = "rbxassetid://120392495860091", title = "New Rods", text = "Bigger rods, better fish. Check the Rod Shop!" },
	{ image = "rbxassetid://73175971710747", title = "New Ships", text = "Sea Wolf, Black Corvette and the Ghost Ship" },
	{ image = "rbxassetid://125540346789393", title = "Captain's Road", text = "Level up to unlock rods, boats and islands" },
}

return News
