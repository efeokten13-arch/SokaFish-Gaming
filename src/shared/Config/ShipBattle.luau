--!strict
-- Gemi savaşı ayarları. Server: server/Combat/BattleService · Client: client/Combat/BattleClient
--
-- Savaş sadece "Pirate Waters" içinde olur: ilk denizin dış halkası (ana adadan MinRadius'tan uzak).
-- Ana ada, oyuncu adaları (~700 stud) ve Mermaid Island güvenli. Mystery Ocean yapılınca Zone buraya taşınır.
-- İki gemi de bölgedeyse gülle hasar verir. Gemi canı biterse batar:
--   * korumalı slot (Boats.ProtectedSlots) dışındaki balıklar denize sandık olarak düşer, herkes toplayabilir
--   * sahibi ana limanda (SpawnLocation) doğar ve ShieldSeconds boyunca hasar almaz
local Atoll = require(script.Parent:WaitForChild("Atoll"))

local ShipBattle = {
	Zone = {
		Center = Vector3.new(0, 0, 0),
		MinRadius = 1300, -- bundan uzak = Pirate Waters (deniz kenarı ~1800, Far balık bölgesi 1150'den başlar)
	},

	-- Gemi canı (Config/Boats id'leri). Warship ve Ada 3 gemilerinde top var: küçük tekneler bölgede savunmasız.
	HP = { Rowboat = 60, Kayak = 80, Sloop = 150, Warship = 300, DenizKurdu = 400, KaraKalyon = 550, HayaletGemi = 750 },
	Damage = 25, -- bir gülle isabeti

	ShieldSeconds = 15, -- batıp yeniden doğunca korunma süresi
	SinkTime = 4, -- batma sahnesi (sn)
	CrateLifetime = 120, -- düşen balık sandığı kaç sn denizde kalır

	-- Bölge sınırı: kırmızı şamandıralar (sadece görsel, client)
	BuoySpacing = 80,
}

-- Bu nokta Pirate Waters içinde mi? (ilk deniz; Mermaid Island tarafı hariç)
function ShipBattle.InZone(pos: Vector3): boolean
	if pos.X > Atoll.RegionMinX then
		return false
	end
	local c = ShipBattle.Zone.Center
	return Vector2.new(pos.X - c.X, pos.Z - c.Z).Magnitude >= ShipBattle.Zone.MinRadius
end

return ShipBattle
