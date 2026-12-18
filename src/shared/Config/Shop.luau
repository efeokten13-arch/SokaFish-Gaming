--!strict
-- Mağaza (olta + tekne) arayüzünün yazıları ve istatistik çubuğu sınırları.
-- Fiyat / şans / hız gibi asıl değerler Economy.luau ve Boats.luau'da; burada sadece yazı ve ölçek var.
local Shop = {}

Shop.Merchants = {
	Rods = { name = "Rod Merchant", subtitle = "Rod Shop · Main Island" },
	Boats = { name = "Shipwright Nils", subtitle = "Boat Shop · Main Island" },
}

-- Çubukların dolu sayılacağı en yüksek değerler (arayüzde çubuk boyu = değer / max)
Shop.RodMax = { luck = 8, length = 7.5 }
Shop.BoatMax = { speed = 520, slots = 14, oceans = 3 }

Shop.RodDesc = {
	BranchRod = { tag = "Better than nothing!", text = "A forked branch with a bit of string. Every legend starts somewhere." },
	BambooRod = { tag = "Light and springy.", text = "Old but reliable. Slightly better luck for a few coins." },
	ApprenticeRod = { tag = "Worn by deckhands.", text = "Dark wood and a brass reel. The pirate apprentices swear by it." },
	IronRod = { tag = "Riveted for rough seas.", text = "Strong enough for the big ones. Fish bite more often." },
	CoralRod = { tag = "Straight from the reef.", text = "A bright coral grip and a glowing reel. Rare fish love it." },
	WreckRod = { tag = "Pulled from a wreck.", text = "Mossy and heavy, but it finds treasure others miss." },
	SharkRod = { tag = "Bite back.", text = "Carved from a shark tooth. Big fish think twice." },
	JungleVineRod = { tag = "Twisted from the jungle.", text = "A living vine that never snaps. Fish can't resist its leafy lure." },
	SeashellRod = { tag = "A beachcomber's pride.", text = "Seashells strung on driftwood. Simple, pretty and a bit lucky." },
	ToxicSlimeRod = { tag = "Don't lick it.", text = "Dripping green slime that glows in the dark. Weird fish love it." },
	JellyfishRod = { tag = "Soft but stinging.", text = "A glowing jelly bell for a reel. Rare fish follow the light." },
	WolfFangRod = { tag = "Hunt like a wolf.", text = "Bound with wolf fangs and fur. Made for patient hunters." },
	CannonRod = { tag = "Fire in the hole!", text = "A tiny cannon for a reel. Loud, heavy and surprisingly lucky." },
	TempleJadeRod = { tag = "From the jade temple.", text = "Carved jade with gold inlay. The old spirits guide your line." },
	CrystalShardRod = { tag = "Cold and clear.", text = "A shard of glowing crystal. Epic fish can't look away." },
	MagmaRod = { tag = "Still burning.", text = "Lava cracks glow along the rod. Only the boldest fish bite." },
	PirateCaptainRod = { tag = "Fit for a captain.", text = "Red velvet, gold trim and a golden glow. Every crew wants one." },
	StormEelRod = { tag = "Charged with lightning.", text = "A storm eel coiled around the rod, crackling with blue light." },
	TridentRod = { tag = "The sea god's own.", text = "Poseidon's trident made into a rod. The ocean answers its call." },
	GoldenSkullRod = { tag = "Cursed gold.", text = "A golden skull grins at the tip. Treasure and fortune follow." },
	GhostFlameRod = { tag = "Burns without heat.", text = "Green ghost fire dances on the rod. Haunted fish rise to it." },
	KrakenRod = { tag = "Tamed from the deep.", text = "A kraken's tentacle and its snapping head. The rarest fish fear it." },
	CosmicRuneRod = { tag = "Written in the stars.", text = "Glowing runes from beyond the sky. Luck bends around it." },
	GoldenMarlinRod = { tag = "The ultimate rod.", text = "A solid gold marlin leaps along the rod. The best luck in the sea." },
	AbyssalRod = { tag = "Grown in the abyss.", text = "A living kraken tendril wrapped in violet mist. The deep answers its call." },
}

Shop.BoatDesc = {
	Rowboat = { tag = "Your first boat.", text = "Two oars and a lot of hope. Cheap, slow and reliable." },
	Kayak = { tag = "Fast and nimble.", text = "A sturdy wooden fishing boat with a helm. Faster than rowing and holds more fish." },
	Sloop = { tag = "Sails the deep ocean.", text = "A real sailing ship. Opens the Deep Ocean and carries a big catch." },
	Warship = { tag = "Built for battle.", text = "Cannons, a huge hold and the Mystery Sea. Unlocks Mermaid Island." },
	DenizKurdu = { tag = "Small but fierce.", text = "A quick two-masted hunter with a wolf on the bow. Four cannons." },
	KaraKalyon = { tag = "Black as the deep.", text = "An armed corvette with a huge hold. Four cannons and thick planks." },
	HayaletGemi = { tag = "It never really sank.", text = "A cursed ship wrapped in fog. Only pearls can wake its crew." },
}

return Shop
