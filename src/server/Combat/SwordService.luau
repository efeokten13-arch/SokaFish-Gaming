--!nonstrict
-- Kılıç dövüşü (server):
--   * Dümen çarkı "EquipTool"("Sword", kılıçId) -> kılıç modelini sağ ele kaynakla, Equipped = "Sword", SwordId = id
--   * Client "SwordSwing"(kombo) -> bekleme süresi / sahiplik kontrolü -> tüm client'lara animasyon yayını
--     -> HitDelay sonra oyuncunun önündeki kutuda DÜŞMAN arar (oyunculara hasar YOK, PvP kapalı)
--     -> CombatState.Damage + hafif geri itme + "SwordHit" yayını (kıvılcım, ses, hasar sayısı client'ta)
-- Düşman = CollectionService "Enemy" tag'i veya "EnemyType" attribute'u olan, Humanoid'li Model.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))
local Swords = require(Shared:WaitForChild("Config"):WaitForChild("Swords"))
local SwordModelBuilder = require(Shared:WaitForChild("SwordModelBuilder"))
local CombatState = require(Shared:WaitForChild("CombatState"))
local EnchantGlow = require(Shared:WaitForChild("EnchantGlow"))
local DataService = require(script.Parent.Parent.Data.DataService)

local SwordService = {}

local lastSwing: { [Player]: number } = {}
local lastCombo: { [Player]: number } = {}

local function isEnemy(model: Instance): boolean
	return model:IsA("Model") and (CollectionService:HasTag(model, "Enemy") or model:GetAttribute("EnemyType") ~= nil)
end

-- Oyuncu bu kılıca sahip mi? (Şimdilik test bayrağı; ileride oyuncu verisine bağlanacak)
function SwordService.Owns(player: Player, id: string): boolean
	if not Swords.Defs[id] then
		return false
	end
	if Swords.GiveAllForTesting then
		return true
	end
	return false
end

local function firstOwned(player: Player): string?
	for _, id in Swords.Order do
		if SwordService.Owns(player, id) then
			return id
		end
	end
	return nil
end

local function removeSword(char: Model?)
	if not char then
		return
	end
	for _, c in char:GetChildren() do
		if c.Name == "Sword" and c:IsA("Model") then
			c:Destroy()
		end
	end
end

local function attachSword(player: Player, id: string)
	local char = player.Character
	if not char then
		return
	end
	local hand = char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm")
	if not hand then
		return
	end
	local cur = char:FindFirstChild("Sword")
	if cur and cur:GetAttribute("SwordId") == id then
		return
	end
	removeSword(char)
	local sword = SwordModelBuilder.Build(id)
	local handle = sword.PrimaryPart
	-- kılıcın +Y'si (namlu) elin önüne (-Z) baksın, ağız aşağıda
	local gripOffset = if hand.Name == "RightHand" then CFrame.new(0, -0.12, 0) else CFrame.new(0, -1, 0)
	local c0 = gripOffset * CFrame.Angles(math.rad(-90), 0, 0)
	sword:PivotTo(hand.CFrame * c0) -- pivot = PrimaryPart (Handle)
	local weld = Instance.new("Weld")
	weld.Name = "SwordGrip"
	weld.Part0 = hand
	weld.Part1 = handle
	weld.C0 = c0
	weld.C1 = CFrame.new()
	weld.Parent = handle
	sword.Parent = char
	-- enchant'lıysa nadirlik renginde parlasın
	local data = DataService.Get(player)
	local ench = data and data.enchants and data.enchants["Sword:" .. id]
	EnchantGlow.Apply(sword, ench and ench.level)
end

-- sahip olunan en iyi kılıç (saldırı butonuna kılıçsız basınca)
local function bestOwned(player: Player): string?
	for i = #Swords.Order, 1, -1 do
		if SwordService.Owns(player, Swords.Order[i]) then
			return Swords.Order[i]
		end
	end
	return nil
end

local function equip(player: Player, wanted: any)
	if wanted == "best" then
		wanted = bestOwned(player)
	end
	local id = if type(wanted) == "string" and SwordService.Owns(player, wanted) then wanted else nil
	id = id or player:GetAttribute("SwordId") or firstOwned(player)
	if not id or not SwordService.Owns(player, id) then
		player:SetAttribute("Equipped", nil)
		return
	end
	player:SetAttribute("SwordId", id)
	player:SetAttribute("Equipped", "Sword")
	attachSword(player, id)
end

local function hitEnemies(player: Player, char: Model, def, combo: number)
	local root = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	local look = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	if look.Magnitude < 0.01 then
		return
	end
	look = look.Unit
	-- 3. vuruş (saplama): dar ama uzun kutu, biraz fazla hasar
	local thrust = combo == 3
	local range = if thrust then def.range + Swords.Thrust.extraRange else def.range
	local width = if thrust then Swords.Thrust.width else Swords.HitWidth
	local damage = if thrust then math.floor(def.damage * Swords.Thrust.damageMult + 0.5) else def.damage
	local knock = if thrust then Swords.Thrust.knockback else Swords.Knockback
	local center = root.Position + look * (range / 2)
	local box = CFrame.lookAt(center, center + look)
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { char }
	local parts = Workspace:GetPartBoundsInBox(box, Vector3.new(width, Swords.HitHeight, range), params)
	local done = {}
	for _, p in parts do
		-- parçadan yukarı çıkıp düşman modelini bul (süs parçaları uzuvların altında olabilir)
		local m = p.Parent
		while m and m ~= Workspace and not isEnemy(m) do
			m = m.Parent
		end
		if m and m ~= Workspace and not done[m] and isEnemy(m) and not Players:GetPlayerFromCharacter(m) then
			done[m] = true
			local hum = m:FindFirstChildOfClass("Humanoid")
			if hum and hum.Health > 0 then
				local tRoot = (m:FindFirstChild("HumanoidRootPart") or m.PrimaryPart) :: BasePart?
				local hitPos = if tRoot then tRoot.Position + Vector3.new(0, 0.5, 0) else p.Position
				CombatState.Damage(m, damage, char)
				CombatState.Mark(m, 8) -- düşman biraz daha uzun "savaşta" kalsın
				if tRoot and not tRoot.Anchored then
					tRoot.AssemblyLinearVelocity += look * knock + Vector3.new(0, 8, 0)
				end
				Remotes.Event("SwordHit"):FireAllClients(m, damage, hitPos, player)
			end
		end
	end
end

local function onSwing(player: Player, combo: any)
	if player:GetAttribute("Equipped") ~= "Sword" or player:GetAttribute("InCutscene") then
		return
	end
	local id = player:GetAttribute("SwordId")
	local def = id and Swords.Defs[id]
	if not def or not SwordService.Owns(player, id) then
		return
	end
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not char or not hum or hum.Health <= 0 or not char:FindFirstChild("Sword") then
		return
	end
	local now = os.clock()
	-- kombo kontrolü: 1 -> 2 -> 3 sırası, vuruşlar arası en az ComboGap; 3'ten sonra kılıcın cooldown'u.
	-- Ağ gecikmesi için %20 tolerans. Sıra dışı istek reddedilir (spam yok).
	combo = if combo == 2 or combo == 3 then combo else 1
	local last = lastSwing[player]
	local prev = lastCombo[player] or 0
	if last then
		local gap = now - last
		local chained = gap <= Swords.ComboReset + 0.3
		local need
		if combo == 1 then
			need = if prev == 3 and chained then def.cooldown * 0.8 else Swords.ComboGap * 0.8
		elseif combo == prev + 1 and chained then
			need = Swords.ComboGap * 0.8
		else
			return
		end
		if gap < need then
			return
		end
	elseif combo ~= 1 then
		return
	end
	lastSwing[player] = now
	lastCombo[player] = combo
	CombatState.Mark(char)
	Remotes.Event("SwordSwing"):FireAllClients(player, combo, id)
	task.delay(Swords.HitDelay, function()
		if char.Parent and hum.Health > 0 and player:GetAttribute("Equipped") == "Sword" then
			hitEnemies(player, char, def, combo)
		end
	end)
end

function SwordService.Init()
	Remotes.Event("EquipTool").OnServerEvent:Connect(function(player, tool, swordId)
		if tool == "Sword" then
			equip(player, swordId)
		else
			-- olta / boş el: kılıcı kaldır (Equipped'i FishingService ayarlar)
			removeSword(player.Character)
		end
	end)
	Remotes.Event("SwordSwing").OnServerEvent:Connect(onSwing)

	local function hook(player: Player)
		player.CharacterAdded:Connect(function(char)
			if player:GetAttribute("Equipped") == "Sword" then
				char:WaitForChild("RightHand", 5)
				task.wait(0.2)
				local id = player:GetAttribute("SwordId")
				if id and player:GetAttribute("Equipped") == "Sword" then
					attachSword(player, id)
				end
			end
		end)
	end
	Players.PlayerAdded:Connect(hook)
	for _, p in Players:GetPlayers() do
		hook(p)
	end
	Players.PlayerRemoving:Connect(function(p)
		lastSwing[p] = nil
		lastCombo[p] = nil
	end)
end

return SwordService
