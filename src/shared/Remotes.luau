--!strict
-- Tüm RemoteEvent / RemoteFunction'lar burada tanımlanır.
-- Server bunları oluşturur, client bekler. İsimler tek yerde olduğu için yazım hatası olmaz.
--
-- Kural: Client sadece İSTEK gönderir. Hangi balığın çıktığına, para miktarına vs. server karar verir.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local EVENTS = {
	-- Balık tutma döngüsü
	"CastRequest", -- client -> server: olta at (spot Part'ı)
	"FishBite", -- server -> client: balık vurdu, oyuncu basmalı
	"HookRequest", -- client -> server: oyuncu bastı
	"FishHooked", -- server -> client: takıldı, reeling bar'ı başlat (nadirlik, barSpeed, targetSize)
	"ReelResult", -- client -> server: reeling bitti (true = başarılı)
	"FishCaught", -- server -> client: balık depoya eklendi (fishId)
	"FishingEnded", -- server -> client: döngü bitti, sebep ("early", "late", "escaped", "full", "far", ...)

	-- Ekonomi
	"SellRequest", -- client -> server: slot'taki balığı sat
	"PoolRequest", -- client -> server: slot'taki balığı havuza koy
	"DataUpdated", -- server -> client: para / depo / havuz değişti (DataService.Payload formatında)

	-- Hareket
	"TeleportRequest", -- client -> server: "Island" (kendi adama) | "Main" (ana adaya)
	"SailCinematic", -- server -> client: adalar arası yolculuk animasyonu (boatId, ada adı)
	"GuideTarget", -- server -> client: ok'u bu Part'a çevir (part, etiket). part = nil ise ok kapanır

	-- Arayüz
	"OpenCollection", -- server -> client: koleksiyon kitabını aç (kulübedeki kitaba basınca)
	"Notify", -- server -> client: kısa bildirim (metin, renk)

	-- Giriş öğreticisi (yaşlı balıkçı ile sinematik sohbet)
	"IntroStart", -- server -> client: öğreticiyi başlat
	"MermaidStart", -- server -> client: Marina ile sinematik konuşma (mod "intro"|"quest"|"turnin"|"after", teslim bilgisi)
	"PoolTake", -- client -> server: havuzdaki i. balığı tekneye (envantere) al
	"CoinBurst", -- server -> client: satıştan para geldi (miktar) -> ekranda para animasyonu
	"GuideStep", -- server -> client: rehber adımı (id, görev yazısı, havuz parçası)
	"PracticeState", -- server -> client: atış eğitimi durumu (kind, aşama, vuruş, korsanın cümlesi)
	"PracticeFinale", -- server -> client: hedef gemi battı, anime patlama sahnesi (gemi CFrame, oyuncu id)
	"SellFish", -- client -> server: çantadaki balıkları sat (slot numaraları listesi; nil = hepsi). Balık pazarının yanında olmalı
	"PoolDeposit", -- client -> server: çantadaki balıkları havuza koy (slot listesi; nil = sığdığı kadar). Kendi havuzunun yanında olmalı
	"PoolSell", -- client -> server: havuzdaki i. balığı sat (havuz TV'sinden)
	"PoolUpgrade", -- client -> server: havuz kapasitesini parayla +1 yükselt (havuz TV'sinden)

	-- Eşyalar
	"EquipTool", -- client -> server: dümen çarkından araç seç ("Rod" | "Sword", kılıç id | nil = elleri boşalt)

	-- Kılıç dövüşü (Combat/SwordService, client/Combat/SwordController)
	"SwordSwing", -- client -> server: savur (kombo no) | server -> tüm client'lar: (oyuncu, kombo no, kılıç id) animasyonu oynat
	"SwordHit", -- server -> tüm client'lar: (hedef model, hasar, vuruş noktası, saldıran oyuncu) kıvılcım + hasar sayısı
	"EnemySwing", -- server -> tüm client'lar: (düşman modeli, windup sn) iskelet kılıcını kaldırıp indirir (Combat/EnemyService)
	"EnemyLeap", -- server -> tüm client'lar: (model, kalkış CFrame, iniş noktası, {windup, air, height, radius, recover}) boss sıçraması (çember + iniş efekti)
	"EnemyWhirl", -- server -> tüm client'lar: (model, başlangıç CFrame, bitiş kök konumu, {windup, time, spins, radius, pause}) dönerek ilerleme
	"EnemySlash", -- server -> tüm client'lar: (model, {windup, swing, gap, recover}) iki kılıçla sağ-sol savuruş
	"EnemyKnock", -- server -> o client: (yön) boss inişinden geri savrulma (karakteri client yönettiği için itmeyi client yapar)
	"BossChestOpen", -- server -> client: (sandık modeli, nadirlik) tık-tık-tık açılış (Effects/BossChestReveal)
	"BossChestDone", -- client -> server: açılış sahnesi bitti (düşmanlar yine saldırabilir)
	"LootReveal", -- server -> client: sandık / enkaz açıldı (tür "chest"|"wreck", model, ödüller {id, amount, tier}, en nadir tier)
	"CastCinematic", -- server -> client: özel atış sahnesi (tür "epic"|"golden"|"shark", su noktası, fishId, kutsamalı mı)
	"AltarSacrifice", -- server -> client: balık fedası sahnesi (fishId, sunak parçası, Temple Keeper modeli)
	"LootRevealDone", -- client -> server: oyuncu dokunarak sandığı açtı (model) -> server kapağı açar, veriyi gönderir

	-- Enchant istasyonu (Ada 3, Shop/EnchantService + client/UI/EnchantUI)
	"OpenEnchant", -- server -> client: kürsüde E'ye basıldı, enchant arayüzünü aç
	"LevelUp", -- server -> client: (yeni level, {money, pearls, unlocks {isim}}) level atlama kutlaması (UI/LevelBar)
	"XPGain", -- server -> client: (miktar, sebep?) "+12 XP" yazısı
	"EnchantSequence", -- server -> client: (sonuç {kind, itemId, hits {bool}, mult, luck, level, enchantId, displayName}) örs sahnesi
}

local FUNCTIONS = {
	"GetPlayerData", -- client -> server: güncel veriyi iste
	"IntroAction", -- client -> server: ("mermaid", "Wave"|"Point"|"Cheer"|"done") deniz kızı | "claim" (ada al, ada numarası döner) | "done" (öğretici bitti)
	"ShopAction", -- client -> server: (tür "Rods"|"Boats", id, "buy"|"equip"|"sail") -> (başarılı, mesaj, bakiye)
	"EnchantRequest", -- client -> server: (kind "Sword"|"Rod", itemId, tier 1-3, onay) -> (başarılı, mesaj | "confirm")
}

local folder: Folder
if RunService:IsServer() then
	folder = ReplicatedStorage:FindFirstChild("Remotes") :: Folder
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "Remotes"
		folder.Parent = ReplicatedStorage
	end
	for _, name in EVENTS do
		if not folder:FindFirstChild(name) then
			local e = Instance.new("RemoteEvent")
			e.Name = name
			e.Parent = folder
		end
	end
	for _, name in FUNCTIONS do
		if not folder:FindFirstChild(name) then
			local f = Instance.new("RemoteFunction")
			f.Name = name
			f.Parent = folder
		end
	end
else
	folder = ReplicatedStorage:WaitForChild("Remotes") :: Folder
end

local Remotes = {}

function Remotes.Event(name: string): RemoteEvent
	return folder:WaitForChild(name) :: RemoteEvent
end

function Remotes.Function(name: string): RemoteFunction
	return folder:WaitForChild(name) :: RemoteFunction
end

return Remotes
