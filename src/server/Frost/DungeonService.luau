--!nonstrict
-- Buz Mağarası zindanı ve Büyük Peri (4. ada). Ayarlar: Config/Dungeon.luau · Harita: MapBuilder/FrostCave.luau
--   * Kapılar (tag "DungeonPortal", attribute Target = "Hall" | "Outside"): E ile ışınlar
--   * Sandık (tag "DungeonKeyChest"): oyuncuya Frost Key verir (attribute FrostKey, zindandan çıkınca / ölünce kaybolur)
--   * Kilitli buz kapı (tag "DungeonLockedDoor"): anahtarı olan boss arenasına geçer
--   * Boss (Config/Enemies FrostWarden) ölünce: hak edenlerin data.fairyRescued = true (kalıcı)
--   * Peri kapısı (tag "DungeonFairyGate"): periyi kurtaranlar çeşmeye geçer
--   * Büyük Peri (tag "GreatFairy"): yükseltme menüsü (inci). data.fairy = { Health, Speed, Spin }
--       Health -> Humanoid.MaxHealth · Speed -> oyuncu attribute SpeedMult (client/Movement) · Spin -> attribute SpinLevel
--   * Dönen kılıç saldırısı: client "Spin" isteği -> bekleme / kılıç kontrolü -> etraftaki düşmanlara hasar
-- Kendi remote'ları: ReplicatedStorage.DungeonRemotes (FairyOpen, FairyUpgrade, Spin)
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Dungeon = require(Shared:WaitForChild("Config"):WaitForChild("Dungeon"))
local Swords = require(Shared:WaitForChild("Config"):WaitForChild("Swords"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local CombatState = require(Shared:WaitForChild("CombatState"))
local DataService = require(script.Parent.Parent.Data.DataService)
local LevelService = require(script.Parent.Parent.Progress.LevelService)
local EnemyService = require(script.Parent.Parent.Combat.EnemyService)
local Audio = require(Shared:WaitForChild("Config"):WaitForChild("Audio"))
local Debris = game:GetService("Debris")

-- Config/Audio'daki sesi bir parçanın üstünde 3B çal (yakındakiler duyar)
local function sound3D(name: string, parent: Instance?)
	local id = (Audio :: any)[name]
	if type(id) ~= "string" or id == "" or not parent then
		return
	end
	local s = Instance.new("Sound")
	s.Name = name
	s.SoundId = id
	s.Volume = (Audio.Volumes :: any)[name] or 0.6
	s.RollOffMode = Enum.RollOffMode.InverseTapered
	s.RollOffMinDistance = 12
	s.RollOffMaxDistance = 160
	s.Parent = parent
	s:Play()
	Debris:AddItem(s, 10)
end

local DungeonService = {}

local RED = Color3.fromRGB(255, 140, 120)
local ICE = Color3.fromRGB(170, 225, 255)
local GOLD = Color3.fromRGB(255, 215, 120)
local PINK = Color3.fromRGB(255, 180, 235)
local BASE_HEALTH = 100
local BOSS_XP = 600

local remotes: Folder
local lastSpin: { [Player]: number } = {}

local function event(name: string): RemoteEvent
	return remotes:FindFirstChild(name) :: RemoteEvent
end

local function marker(name: string): BasePart?
	local root = Workspace:FindFirstChild("FrostCave")
	local mk = root and root:FindFirstChild("Markers")
	local p = mk and mk:FindFirstChild(name)
	return if p and p:IsA("BasePart") then p else nil
end

local function fairyData(data)
	local f = (data :: any).fairy
	if type(f) ~= "table" then
		f = { Health = 0, Speed = 0, Spin = 0 }
		;(data :: any).fairy = f
	end
	return f
end

-- yükseltmeleri karaktere uygula (doğunca ve satın alınca)
local function apply(player: Player)
	local data = DataService.Get(player)
	if not data then
		return
	end
	local f = fairyData(data)
	local U = Dungeon.Upgrades
	player:SetAttribute("SpeedMult", 1 + (f.Speed or 0) * U.Speed.perLevel)
	player:SetAttribute("SpinLevel", f.Spin or 0)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if hum then
		local max = BASE_HEALTH + (f.Health or 0) * U.Health.perLevel
		if hum.MaxHealth ~= max then
			local grew = max > hum.MaxHealth
			hum.MaxHealth = max
			if grew and hum.Health > 0 then
				hum.Health = max
			end
		end
	end
end

local function teleport(player: Player, markerName: string): boolean
	local m = marker(markerName)
	local char = player.Character
	if not m or not char or not char.PrimaryPart then
		DataService.Notify(player, "The cave isn't ready yet. (Run MapBuilder.FrostCave() in Studio)", RED)
		return false
	end
	char:PivotTo(m.CFrame + Vector3.new(0, 3.5, 0))
	player:SetAttribute("InDungeon", Dungeon.Contains(m.Position))
	return true
end

local function prompt(parent: Instance, action: string, object: string, hold: number?): ProximityPrompt
	local old = parent:FindFirstChildOfClass("ProximityPrompt")
	if old then
		old:Destroy()
	end
	local p = Instance.new("ProximityPrompt")
	p.ActionText = action
	p.ObjectText = object
	p.HoldDuration = hold or 0
	p.MaxActivationDistance = 11
	p.RequiresLineOfSight = false
	p.KeyboardKeyCode = Enum.KeyCode.E
	p.Parent = parent
	return p
end

---------------------------------------------------------------------------------------------
-- Kapılar, sandık, kilit, peri kapısı

local function setupPortal(part: Instance)
	if not part:IsA("BasePart") then
		return
	end
	local target = part:GetAttribute("Target")
	local label = part:GetAttribute("Label") or "Door"
	local action = if target == "Outside" then "Leave" else "Enter"
	local p = prompt(part, action, label, 0.3)
	p.Triggered:Connect(function(player)
		if target == "Outside" then
			player:SetAttribute("FrostKey", nil)
			teleport(player, "OutsideSpawn")
			player:SetAttribute("InDungeon", false)
		elseif target == "Hall" then
			if teleport(player, "HallSpawn") and not Dungeon.Contains(part.Position) then
				DataService.Notify(player, "❄️ The Ice Cave. Find the key, defeat the guardian and free the fairy!", ICE)
			end
		end
	end)
end

local function setupChest(base: Instance)
	if not base:IsA("BasePart") then
		return
	end
	local chest = base.Parent
	local lid = chest and chest:FindFirstChild("Lid")
	local opening = false
	local p = prompt(base, "Open", "Chest", 0.6)
	p.Triggered:Connect(function(player)
		if player:GetAttribute("FrostKey") then
			DataService.Notify(player, "🗝️ You already have the " .. Dungeon.KeyName .. ". Use it on the frozen door!", ICE)
			return
		end
		player:SetAttribute("FrostKey", true)
		sound3D("KeyGet", base)
		DataService.Notify(player, "🗝️ You found the " .. Dungeon.KeyName .. "! Unlock the frozen door.", GOLD)
		-- kapak açılır, parıltı, birkaç saniye sonra kapanır (herkes kendi anahtarını alabilir)
		if lid and lid:IsA("BasePart") and not opening then
			opening = true
			local closed = lid:GetAttribute("ClosedCF") or lid.CFrame
			local hinge = closed * CFrame.new(0, -0.6, -1.75)
			local openCF = hinge * CFrame.Angles(math.rad(-75), 0, 0) * CFrame.new(0, 0.6, 1.75)
			TweenService:Create(lid, TweenInfo.new(0.5, Enum.EasingStyle.Back), { CFrame = openCF }):Play()
			local glow = Instance.new("PointLight")
			glow.Color = GOLD
			glow.Brightness = 3
			glow.Range = 18
			glow.Parent = base
			local fx = Instance.new("ParticleEmitter")
			fx.Texture = "rbxasset://textures/particles/sparkles_main.dds"
			fx.Color = ColorSequence.new(GOLD)
			fx.LightEmission = 1
			fx.Rate = 0
			fx.Speed = NumberRange.new(6, 10)
			fx.Lifetime = NumberRange.new(0.8, 1.4)
			fx.SpreadAngle = Vector2.new(40, 40)
			fx.EmissionDirection = Enum.NormalId.Top
			fx.Parent = base
			fx:Emit(40)
			task.delay(Dungeon.ChestRelock, function()
				TweenService:Create(lid, TweenInfo.new(0.4), { CFrame = closed }):Play()
				glow:Destroy()
				task.delay(1.5, function()
					fx:Destroy()
				end)
				opening = false
			end)
		end
	end)
end

local function setupLockedDoor(door: Instance)
	if not door:IsA("BasePart") then
		return
	end
	local p = prompt(door, "Unlock", "Frozen Door", 0.8)
	p.Triggered:Connect(function(player)
		if not player:GetAttribute("FrostKey") then
			DataService.Notify(player, "🔒 It's frozen shut. Find the " .. Dungeon.KeyName .. " in the treasure room!", RED)
			return
		end
		if teleport(player, "ArenaSpawn") then
			sound3D("DoorUnlock", marker("ArenaSpawn"))
			DataService.Notify(player, "⚔️ The Frost Warden guards the fairy. Defeat it!", ICE)
		end
	end)
end

local function setupGate(gate: Instance)
	if not gate:IsA("BasePart") then
		return
	end
	local p = prompt(gate, "Enter", "Fairy Fountain", 0.3)
	p.Triggered:Connect(function(player)
		local data = DataService.Get(player)
		if not data or not (data :: any).fairyRescued then
			DataService.Notify(player, "🧊 Sealed by ice. Defeat the Frost Warden to free the fairy!", RED)
			return
		end
		if teleport(player, "FountainSpawn") then
			sound3D("DoorUnlock", marker("FountainSpawn"))
		end
	end)
end

---------------------------------------------------------------------------------------------
-- Büyük Peri

local function menuPayload(player: Player)
	local data = DataService.Get(player)
	if not data then
		return nil
	end
	local f = fairyData(data)
	local list = {}
	for _, id in Dungeon.UpgradeOrder do
		local u = Dungeon.Upgrades[id]
		local lv = f[id] or 0
		table.insert(list, {
			id = id,
			name = u.name,
			icon = u.icon,
			info = u.info,
			level = lv,
			max = #u.levels,
			cost = u.levels[lv + 1], -- nil = en üst seviye
		})
	end
	return { pearls = data.pearls or 0, upgrades = list }
end

local function setupFairy(body: Instance)
	if not body:IsA("BasePart") then
		return
	end
	local p = prompt(body, "Talk", "Great Fairy", 0)
	p.MaxActivationDistance = 30 -- peri havuzun ortasında, kenardan konuşulabilsin
	p.Triggered:Connect(function(player)
		local data = DataService.Get(player)
		if not data or not (data :: any).fairyRescued then
			return
		end
		event("FairyOpen"):FireClient(player, menuPayload(player))
	end)
end

local function onUpgrade(player: Player, id: any)
	if type(id) ~= "string" or not Dungeon.Upgrades[id] then
		return
	end
	local data = DataService.Get(player)
	if not data or not (data :: any).fairyRescued then
		return
	end
	-- peri çeşmesinin yakınında olmalı
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local fm = marker("FountainSpawn")
	if not root or not fm or (root.Position - fm.Position).Magnitude > 90 then
		return
	end
	local f = fairyData(data)
	local u = Dungeon.Upgrades[id]
	local lv = f[id] or 0
	local cost = u.levels[lv + 1]
	if not cost then
		DataService.Notify(player, u.name .. " is already at max level!", GOLD)
	elseif (data.pearls or 0) < cost then
		DataService.Notify(player, "Not enough pearls! You need 🦪 " .. cost .. ".", RED)
	else
		data.pearls -= cost
		f[id] = lv + 1
		apply(player)
		DataService.Push(player)
		sound3D("FairyUpgrade", CollectionService:GetTagged("GreatFairy")[1] or fm)
		local msg = if id == "Spin" and lv == 0
			then "✨ You learned the Spin Attack! Hold attack, then release."
			else "✨ " .. u.name .. " upgraded to level " .. (lv + 1) .. "!"
		DataService.Notify(player, msg, PINK)
	end
	event("FairyOpen"):FireClient(player, menuPayload(player))
end

---------------------------------------------------------------------------------------------
-- Boss yenilince periyi kurtar

local function onKilled(enemyType: string, owners: { Player })
	if enemyType ~= "FrostWarden" then
		return
	end
	for _, player in owners do
		local data = DataService.Get(player)
		if data then
			LevelService.AddXP(player, BOSS_XP)
			if not (data :: any).fairyRescued then
				(data :: any).fairyRescued = true
				DataService.Push(player)
				DataService.Notify(player, "🧚 The fairy is free! Go through the north gate to the Fairy Fountain.", PINK)
			else
				DataService.Notify(player, "⚔️ Frost Warden defeated!", ICE)
			end
		end
	end
end

---------------------------------------------------------------------------------------------
-- Dönen kılıç saldırısı (server doğrulaması + hasar)

local function isEnemy(model: Instance): boolean
	return model:IsA("Model") and (CollectionService:HasTag(model, "Enemy") or model:GetAttribute("EnemyType") ~= nil)
end

local function onSpin(player: Player)
	local level = player:GetAttribute("SpinLevel") or 0
	if level <= 0 or player:GetAttribute("Equipped") ~= "Sword" or player:GetAttribute("InCutscene") then
		return
	end
	local def = Swords.Defs[player:GetAttribute("SwordId") or ""]
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not def or not hum or hum.Health <= 0 or not root or not char:FindFirstChild("Sword") then
		return
	end
	local S = Dungeon.Spin
	local now = os.clock()
	if lastSpin[player] and now - lastSpin[player] < S.cooldown * 0.8 then
		return
	end
	lastSpin[player] = now
	CombatState.Mark(char)
	event("Spin"):FireAllClients(player)
	local mult = S.damageMult[math.clamp(level, 1, #S.damageMult)]
	local damage = math.floor(def.damage * mult + 0.5)
	task.delay(S.spinTime * 0.4, function()
		if not char.Parent or hum.Health <= 0 then
			return
		end
		local params = OverlapParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { char }
		local done = {}
		for _, p in Workspace:GetPartBoundsInRadius(root.Position, S.radius, params) do
			local m = p.Parent
			while m and m ~= Workspace and not isEnemy(m) do
				m = m.Parent
			end
			if m and m ~= Workspace and not done[m] and not Players:GetPlayerFromCharacter(m) then
				done[m] = true
				local ehum = m:FindFirstChildOfClass("Humanoid")
				if ehum and ehum.Health > 0 then
					local tRoot = (m:FindFirstChild("HumanoidRootPart") or m.PrimaryPart) :: BasePart?
					local hitPos = if tRoot then tRoot.Position + Vector3.new(0, 0.5, 0) else p.Position
					CombatState.Damage(m, damage, char)
					CombatState.Mark(m, 8)
					if tRoot and not tRoot.Anchored then
						local away = tRoot.Position - root.Position
						away = Vector3.new(away.X, 0, away.Z)
						if away.Magnitude > 0.1 then
							tRoot.AssemblyLinearVelocity += away.Unit * S.knockback + Vector3.new(0, 10, 0)
						end
					end
					Remotes.Event("SwordHit"):FireAllClients(m, damage, hitPos, player)
				end
			end
		end
	end)
end

---------------------------------------------------------------------------------------------
local function hookTag(name: string, fn)
	for _, inst in CollectionService:GetTagged(name) do
		task.spawn(fn, inst)
	end
	CollectionService:GetInstanceAddedSignal(name):Connect(function(inst)
		task.spawn(fn, inst)
	end)
end

function DungeonService.Init()
	remotes = ReplicatedStorage:FindFirstChild("DungeonRemotes") or Instance.new("Folder")
	remotes.Name = "DungeonRemotes"
	for _, name in { "FairyOpen", "FairyUpgrade", "Spin" } do
		if not remotes:FindFirstChild(name) then
			local e = Instance.new("RemoteEvent")
			e.Name = name
			e.Parent = remotes
		end
	end
	remotes.Parent = ReplicatedStorage

	event("FairyUpgrade").OnServerEvent:Connect(onUpgrade)
	event("Spin").OnServerEvent:Connect(onSpin)
	EnemyService.OnKilled = onKilled

	hookTag("DungeonPortal", setupPortal)
	hookTag("DungeonKeyChest", setupChest)
	hookTag("DungeonLockedDoor", setupLockedDoor)
	hookTag("DungeonFairyGate", setupGate)
	hookTag("GreatFairy", setupFairy)

	local function onPlayer(player: Player)
		player.CharacterAdded:Connect(function(char)
			-- ölünce / yeniden doğunca anahtar kaybolur, zindan dışındasın
			player:SetAttribute("FrostKey", nil)
			player:SetAttribute("InDungeon", false)
			char:WaitForChild("Humanoid", 10)
			-- veri yüklenene kadar bekle (ilk giriş)
			for _ = 1, 50 do
				if DataService.Get(player) then
					break
				end
				task.wait(0.2)
			end
			apply(player)
		end)
		if player.Character then
			task.spawn(apply, player)
		end
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, p in Players:GetPlayers() do
		onPlayer(p)
	end
	Players.PlayerRemoving:Connect(function(p)
		lastSpin[p] = nil
	end)

	-- zindanda mı? (kar yağmasın, client bakar)
	task.spawn(function()
		while true do
			task.wait(1)
			for _, p in Players:GetPlayers() do
				local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
				local inside = root ~= nil and Dungeon.Contains(root.Position)
				if (p:GetAttribute("InDungeon") == true) ~= inside then
					p:SetAttribute("InDungeon", inside)
				end
			end
		end
	end)
end

return DungeonService
