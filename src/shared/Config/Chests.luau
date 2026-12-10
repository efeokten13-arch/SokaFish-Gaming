--!strict
-- Boss sandıkları: nadirliğe göre görünüm ve açılış gücü.
--   Hangi boss'tan yüzde kaç düşeceği: Config/Enemies -> <boss>.chests
--   Modeller: ReplicatedStorage.Assets.Chests.BossChest_<Normal|Gold|Legendary>
--     (içinde "Base" ve "Lid" parçaları; önü -Z; "Hinge" attribute'u = kapağın menteşesi, pivota göre)
--   Server: Combat/BossLoot   Açılış: client/Effects/BossChestReveal
local Chests = {}

Chests.Lifetime = 180 -- yerde kalma süresi (sn)
Chests.Clicks = 3 -- açmak için kaç tık

-- burst = kapak açıldıktan sonra ışığın fışkırma süresi (sn), power = ışık huzmesi / parçacık gücü,
-- shake = açılışta kamera sarsıntısı
Chests.Rarities = {
	Normal = { name = "Pirate Chest", color = Color3.fromRGB(170, 210, 255), power = 0.7, burst = 1.6, shake = 0.1 },
	Gold = { name = "Gold Chest", color = Color3.fromRGB(255, 150, 25), power = 1, burst = 2, shake = 0.2 },
	Legendary = { name = "Legendary Chest", color = Color3.fromRGB(205, 70, 255), power = 1.5, burst = 2.8, shake = 0.5 },
} :: { [string]: { name: string, color: Color3, power: number, burst: number, shake: number } }

return Chests
