--!strict
-- Buz Mağarası zindanı (4. ada, Frostbite Fjord) ve Büyük Peri (Great Fairy) yükseltmeleri.
-- Harita: server/MapBuilder/FrostCave.luau  ->  Studio command bar:
--   require(game.ServerScriptService.Server.MapBuilder).FrostCave()
-- Server: server/Frost/DungeonService.luau · Client: client/Frost/FairyClient.luau · Boss: Config/Enemies (FrostWarden)
--
-- Akış:
--   1) Mağara adacığındaki girişten (E) zindana girilir -> GİRİŞ SALONU
--   2) Salonun kuzeyinde iki kapı: SOL açık (SANDIK ODASI), SAĞ buzla kilitli
--   3) Sandık odasındaki sandıktan Frost Key çıkar (oyuncuya özel, zindandan çıkınca kaybolur)
--   4) Anahtarla kilitli kapıdan BOSS ARENASI'na geçilir: Frost Warden
--   5) Boss'u yenenler (canının en az %10'unu vuranlar) periyi kurtarır (kalıcı) -> kuzey kapısı açılır
--   6) PERİ ÇEŞMESİ: peri oyuncuyu inci karşılığı güçlendirir (can, hız, dönen kılıç saldırısı)
local Dungeon = {}

-- Zindanın dünyadaki yeri (havada, bölge Frost sayılır: X > 11000). Odalar parçalardan yapılır, arazi yok.
Dungeon.Base = Vector3.new(14500, 400, 5400)

-- Odalar (Base'e göre; x doğu, z güney, y = taban). Ölçüler stud.
Dungeon.Rooms = {
	Hall = { x0 = -32, x1 = 32, z0 = -28, z1 = 28, height = 28 }, -- giriş salonu
	ChestRoom = { x0 = -46, x1 = -4, z0 = -70, z1 = -28, height = 22 }, -- sol kapının arkası
	Arena = { x0 = -50, x1 = 50, z0 = -360, z1 = -260, height = 44 }, -- boss arenası (ayrı; kilitli kapıdan ışınlanılır)
	Fountain = { x0 = -36, x1 = 36, z0 = -520, z1 = -448, height = 40 }, -- peri çeşmesi
}
Dungeon.OpenDoor = { x0 = -21, x1 = -11 } -- salonun kuzey duvarında açık kapı (sandık odasına)
Dungeon.LockedDoor = { x0 = 11, x1 = 21 } -- salonun kuzey duvarında kilitli buz kapı
Dungeon.Chest = { -25, -58 } -- sandık odasındaki sandık { x, z }
Dungeon.BossHome = { 0, -318 } -- arenada boss'un yeri { x, z }

-- Dışarıdaki mağara girişi: Config/Frost.Origin'e göre (fiyordun ortasında, kayalık bir adacık)
Dungeon.CaveIsland = { x = -60, z = -560, r = 150, height = 6 }

-- Sandık ve anahtar
Dungeon.KeyName = "Frost Key"
Dungeon.ChestRelock = 5 -- sandığın kapağı kaç sn sonra kapanır (görsel)

-- Büyük Peri yükseltmeleri (bedel: inci). levels = her seviyenin fiyatı (sırayla)
Dungeon.Upgrades = {
	Health = {
		name = "Heart Container",
		icon = "❤️",
		info = "+20 max health per level",
		perLevel = 20, -- her seviye +20 can (temel 100)
		levels = { 5, 10, 20, 35, 50 },
	},
	Speed = {
		name = "Fairy Wings",
		icon = "🪽",
		info = "+6% walk, run and swim speed per level",
		perLevel = 0.06,
		levels = { 5, 10, 20, 35, 50 },
	},
	Spin = {
		name = "Spin Attack",
		icon = "🌀",
		info = "Hold attack, release to spin! Higher levels hit harder",
		levels = { 25, 40, 60 }, -- 1. seviye açar, sonrakiler hasarı artırır
	},
}
Dungeon.UpgradeOrder = { "Health", "Speed", "Spin" }

-- Dönen kılıç saldırısı (Zelda: Ocarina of Time). Kılıç elindeyken saldırı tuşunu basılı tut, bırak.
Dungeon.Spin = {
	chargeTime = 0.9, -- bu kadar basılı tutunca dolar (sn)
	radius = 11, -- etrafındaki vuruş çemberi (stud)
	damageMult = { 2, 2.6, 3.2 }, -- kılıç hasarı çarpanı (Spin seviyesi 1 / 2 / 3)
	cooldown = 1.4, -- iki dönüş arası (sn)
	spinTime = 0.32, -- dönüş animasyonu (sn)
	knockback = 34,
}

function Dungeon.World(x: number, y: number, z: number): Vector3
	return Dungeon.Base + Vector3.new(x, y, z)
end

-- Bir nokta zindanın içinde mi? (kar yağmasın, zindan bayrağı)
function Dungeon.Contains(pos: Vector3): boolean
	local d = pos - Dungeon.Base
	return d.Y > -20 and d.Y < 80 and d.X > -70 and d.X < 70 and d.Z > -560 and d.Z < 60
end

return Dungeon
