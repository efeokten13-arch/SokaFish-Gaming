--!strict
-- Gemi savaşı (server). Ayarlar: Config/ShipBattle · Görsel/arayüz: client/Combat/BattleClient
--   * Her teknenin canı var (attribute "HP" / "MaxHP"); gövdenin üstünde can barı (bölgedeyken ya da hasarlıyken görünür)
--   * Gülle bir tekneye çarpınca (CannonService hit handler): iki tekne de Pirate Waters'taysa hasar
--   * Can bitince tekne batar: korumalı slot dışındaki balıklar denize sandık olarak düşer (herkes toplayabilir),
--     sahibi ana limanda doğar ve bir süre korunur
-- Teknelerin durumu attribute'larda: InZone (Pirate Waters içinde mi), Sinking

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = Shared:WaitForChild("Config")
local Cfg = require(Config:WaitForChild("ShipBattle"))
local BoatsCfg = require(Config:WaitForChild("Boats"))

local Server = script.Parent.Parent
local DataService = require(Server.Data.DataService)
local LevelService = require(Server.Progress.LevelService)
local Levels = require(Config:WaitForChild("Levels"))
local BoatService = require(Server.Boat.BoatService)
local CannonService = require(Server.Combat.CannonService)

local BattleService = {}

local RED = Color3.fromRGB(255, 110, 100)
local GOLD = Color3.fromRGB(255, 205, 80)

local remote: RemoteEvent
local shieldUntil: { [Player]: number } = {}
local crates: Folder
-- İsabet oranı: Pirate Waters'ta yapılan atışlar / gemiye isabet eden atışlar (bu sunucuda)
local stats: { [Player]: { shots: number, hits: number } } = {}

local function statsOf(player: Player)
	local s = stats[player]
	if not s then
		s = { shots = 0, hits = 0 }
		stats[player] = s
	end
	return s
end

local function sendStats(player: Player)
	local s = statsOf(player)
	remote:FireClient(player, "stats", { shots = s.shots, hits = s.hits })
end

local function boatsFolder(): Instance?
	return Workspace:FindFirstChild("Boats")
end

local function ownerOf(boat: Instance): Player?
	local id = boat:GetAttribute("OwnerUserId")
	return if typeof(id) == "number" then Players:GetPlayerByUserId(id) else nil
end

-- Çarpılan parça hangi oyuncu teknesine ait? (teknenin parçası ya da teknede oturan oyuncunun karakteri)
local function boatOf(inst: Instance): Model?
	local folder = boatsFolder()
	if not folder then
		return nil
	end
	local cur: Instance? = inst
	while cur and cur.Parent ~= folder do
		cur = cur.Parent
	end
	if cur and cur:IsA("Model") then
		return cur
	end
	local char = inst:FindFirstAncestorOfClass("Model")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local seat = hum and hum.SeatPart
	if seat and seat:IsDescendantOf(folder) then
		return boatOf(seat)
	end
	return nil
end

local function playerBoat(player: Player): Model?
	local folder = boatsFolder()
	for _, b in folder and folder:GetChildren() or {} do
		if b:IsA("Model") and b:GetAttribute("OwnerUserId") == player.UserId then
			return b
		end
	end
	return nil
end

-- Can barı: gövdenin üstünde, herkes görür
local function healthBar(boat: Model): BillboardGui?
	local hull = boat.PrimaryPart
	if not hull then
		return nil
	end
	local gui = hull:FindFirstChild("HealthBar") :: BillboardGui?
	if gui then
		return gui
	end
	local size = boat:GetExtentsSize()
	local g = Instance.new("BillboardGui")
	g.Name = "HealthBar"
	g.Size = UDim2.fromOffset(130, 30)
	g.StudsOffset = Vector3.new(0, math.min(size.Y, 30) + 2, 0)
	g.MaxDistance = 450
	g.Enabled = false
	local name = Instance.new("TextLabel")
	name.Name = "Owner"
	name.Size = UDim2.new(1, 0, 0, 14)
	name.BackgroundTransparency = 1
	name.Font = Enum.Font.FredokaOne
	name.TextScaled = true
	name.TextColor3 = Color3.new(1, 1, 1)
	name.TextStrokeTransparency = 0.3
	local owner = ownerOf(boat)
	name.Text = if owner then owner.DisplayName else ""
	name.Parent = g
	local bg = Instance.new("Frame")
	bg.Name = "Bar"
	bg.Position = UDim2.fromOffset(0, 16)
	bg.Size = UDim2.new(1, 0, 0, 12)
	bg.BackgroundColor3 = Color3.fromRGB(30, 20, 20)
	bg.BorderSizePixel = 0
	bg.Parent = g
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0.5, 0)
	c.Parent = bg
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = Color3.fromRGB(90, 210, 90)
	fill.BorderSizePixel = 0
	fill.Parent = bg
	local c2 = Instance.new("UICorner")
	c2.CornerRadius = UDim.new(0.5, 0)
	c2.Parent = fill
	g.Parent = hull
	return g
end

local function refreshBar(boat: Model)
	local g = healthBar(boat)
	if not g then
		return
	end
	local hp = (boat:GetAttribute("HP") :: number?) or 1
	local max = (boat:GetAttribute("MaxHP") :: number?) or 1
	local k = math.clamp(hp / max, 0, 1)
	local fill = (g :: any).Bar.Fill :: Frame
	fill.Size = UDim2.fromScale(k, 1)
	fill.BackgroundColor3 = if k > 0.6 then Color3.fromRGB(90, 210, 90) elseif k > 0.3 then Color3.fromRGB(240, 200, 60) else Color3.fromRGB(230, 70, 60)
	g.Enabled = boat:GetAttribute("InZone") == true or k < 1
end

-- Teknenin canını ilk kez ayarla (yeni çıkan teknede)
local function ensureHP(boat: Model)
	if boat:GetAttribute("MaxHP") then
		return
	end
	local id = boat:GetAttribute("BoatId")
	local max = (typeof(id) == "string" and (Cfg.HP :: any)[id]) or 100
	boat:SetAttribute("MaxHP", max)
	boat:SetAttribute("HP", max)
	refreshBar(boat)
end

-- Hasar görünümü: canı azaldıkça gövdeden duman, sonra ateş
local function damageLook(boat: Model)
	local hull = boat.PrimaryPart
	if not hull then
		return
	end
	local k = ((boat:GetAttribute("HP") :: number?) or 1) / ((boat:GetAttribute("MaxHP") :: number?) or 1)
	if k < 0.6 and not hull:FindFirstChild("BattleSmoke") then
		local s = Instance.new("Smoke")
		s.Name = "BattleSmoke"
		s.Color = Color3.fromRGB(60, 60, 60)
		s.Opacity = 0.35
		s.RiseVelocity = 6
		s.Size = 6
		s.Parent = hull
	end
	if k < 0.3 and not hull:FindFirstChild("BattleFire") then
		local f = Instance.new("Fire")
		f.Name = "BattleFire"
		f.Size = 8
		f.Heat = 12
		f.Parent = hull
	end
end

local function blast(pos: Vector3)
	local e = Instance.new("Explosion")
	e.Position = pos
	e.BlastRadius = 4
	e.BlastPressure = 0
	e.DestroyJointRadiusPercent = 0
	e.ExplosionType = Enum.ExplosionType.NoCraters
	e.Parent = Workspace
end

-- Düşen balık sandığı: denizde yüzer, yaklaşan herkes "Collect fish" ile alabilir (teknesinde yer kadar)
local function spawnCrate(pos: Vector3, fishIds: { string }, fromName: string)
	local box = Instance.new("Part")
	box.Name = "FishCrate"
	box.Size = Vector3.new(4, 3, 4)
	box.Color = Color3.fromRGB(140, 96, 54)
	box.Material = Enum.Material.WoodPlanks
	box.Anchored = true
	box.CanCollide = false
	box.CFrame = CFrame.new(pos.X, 0.8, pos.Z) * CFrame.Angles(0, math.random() * math.pi, 0)
	local remaining = table.clone(fishIds)

	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(180, 40)
	gui.StudsOffset = Vector3.new(0, 4, 0)
	gui.MaxDistance = 300
	gui.Parent = box
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = GOLD
	label.TextStrokeTransparency = 0.2
	label.Parent = gui
	local function relabel()
		label.Text = string.format("🐟 %s's fish (%d)", fromName, #remaining)
	end
	relabel()

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Collect fish"
	prompt.ObjectText = "Fish crate"
	prompt.HoldDuration = 0.5
	prompt.MaxActivationDistance = 22 -- tekneden alınabilsin
	prompt.RequiresLineOfSight = false
	prompt.Parent = box
	prompt.Triggered:Connect(function(p)
		local data = DataService.Get(p) :: any
		if not data then
			return
		end
		local free = BoatService.GetSlotCount(data.boat) - #data.storage
		if free <= 0 then
			DataService.Notify(p, "Your boat is full!", RED)
			return
		end
		local n = 0
		while free > 0 and #remaining > 0 do
			table.insert(data.storage, table.remove(remaining) :: string)
			free -= 1
			n += 1
		end
		DataService.Push(p)
		DataService.Notify(p, string.format("🐟 Collected %d fish!", n), GOLD)
		if #remaining == 0 then
			box:Destroy()
		else
			relabel()
		end
	end)
	box.Parent = crates
	task.delay(Cfg.CrateLifetime, function()
		if box.Parent then
			box:Destroy()
		end
	end)
end

-- Tekne batar
local function sink(boat: Model, killer: Player?)
	boat:SetAttribute("Sinking", true)
	local owner = ownerOf(boat)
	local pivot = boat:GetPivot()

	-- herkesi koltuklardan kaldır
	for _, s in boat:GetDescendants() do
		if s:IsA("Seat") or s:IsA("VehicleSeat") then
			local occ = s.Occupant
			if occ then
				local w = s:FindFirstChild("SeatWeld")
				if w then
					w:Destroy()
				end
				occ.Sit = false
			end
		end
	end

	-- korumalı slot dışındaki balıklar denize düşer
	local lost: { string } = {}
	if owner then
		local data = DataService.Get(owner) :: any
		if data then
			while #data.storage > BoatsCfg.ProtectedSlots do
				table.insert(lost, table.remove(data.storage) :: string)
			end
			DataService.Push(owner)
		end
	end
	if #lost > 0 then
		spawnCrate(pivot.Position, lost, owner and owner.DisplayName or "Someone")
	end

	-- bildirimler
	if owner then
		local lostText = if #lost > 0 then string.format(" You lost %d fish, they're floating in a crate!", #lost) else ""
		DataService.Notify(owner, "💥 Your ship sank!" .. lostText, RED)
		remote:FireClient(owner, "sunk", { by = killer and killer.DisplayName })
	end
	if killer then
		DataService.Notify(killer, string.format("🏴‍☠️ You sank %s's ship!", owner and owner.DisplayName or "a"), GOLD)
		remote:FireClient(killer, "kill", { name = owner and owner.DisplayName })
	end

	-- sahibi yakındaysa (teknede ya da güvertede) ana limana döner ve korunur
	if owner then
		local char = owner.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		local near = root and (root.Position - pivot.Position).Magnitude < 80
		task.delay(1.5, function()
			shieldUntil[owner] = os.clock() + Cfg.ShieldSeconds
			if near and owner.Character then
				local sp = Workspace:FindFirstChildOfClass("SpawnLocation")
				if sp then
					owner.Character:PivotTo(sp.CFrame + Vector3.new(0, 4, 0))
				end
			end
		end)
	end

	-- batma sahnesi: patlamalar, yana yatıp suya gömülme
	CollectionService:RemoveTag(boat, "Kayak")
	for _, p in boat:GetDescendants() do
		if p:IsA("BasePart") then
			p.Anchored = true
		end
	end
	local size = boat:GetExtentsSize()
	for i = 1, 3 do
		task.delay((i - 1) * 0.35, function()
			blast(pivot.Position + Vector3.new(math.random(-6, 6), 3, math.random(-6, 6)))
		end)
	end
	task.spawn(function()
		local t = 0
		local roll = if math.random() < 0.5 then 1 else -1
		while t < Cfg.SinkTime and boat.Parent do
			t += task.wait(0.05)
			local k = math.min(t / Cfg.SinkTime, 1)
			boat:PivotTo(pivot * CFrame.new(0, -k * (size.Y + 6), 0) * CFrame.Angles(k * 0.25, 0, roll * k * 0.6))
		end
		boat:Destroy()
	end)
end

-- Gülle çarptı (CannonService). true = bu çarpmayı biz hallettik
local function onHit(player: Player, inst: Instance, pos: Vector3): boolean
	local target = boatOf(inst)
	if not target or target:GetAttribute("Sinking") then
		return false
	end
	local mine = playerBoat(player)
	if target == mine then
		return false
	end
	-- iki gemi de Pirate Waters'ta olmalı
	if not target:GetAttribute("InZone") or not (mine and mine:GetAttribute("InZone")) then
		remote:FireClient(player, "safe")
		return false
	end
	local victim = ownerOf(target)
	if victim and (shieldUntil[victim] or 0) > os.clock() then
		remote:FireClient(player, "shield", { name = victim.DisplayName })
		return false
	end
	ensureHP(target)
	local max = target:GetAttribute("MaxHP") :: number
	local hp = math.max(0, (target:GetAttribute("HP") :: number) - Cfg.Damage)
	target:SetAttribute("HP", hp)
	blast(pos)
	CannonService.Sfx(pos, "rbxassetid://9120618797", 0.6, 1.2, 3) -- sıçrama/çarpma sesi
	refreshBar(target)
	damageLook(target)
	local s = statsOf(player)
	s.hits += 1
	remote:FireClient(player, "hit", { dmg = Cfg.Damage, hp = hp, max = max, name = victim and victim.DisplayName })
	sendStats(player)
	if victim then
		remote:FireClient(victim, "hurt", { dmg = Cfg.Damage, hp = hp, max = max, by = player.DisplayName })
	end
	if hp <= 0 then
		LevelService.AddXP(player, Levels.ShipSinkXP, "Ship sunk")
		sink(target, player)
	end
	return true
end

-- Teknelerin bölgede olup olmadığını izle
local function watchZones()
	while true do
		task.wait(0.5)
		local folder = boatsFolder()
		for _, b in folder and folder:GetChildren() or {} do
			if b:IsA("Model") and b.PrimaryPart and not b:GetAttribute("Sinking") then
				ensureHP(b)
				local inZone = Cfg.InZone(b.PrimaryPart.Position)
				if (b:GetAttribute("InZone") == true) ~= inZone then
					b:SetAttribute("InZone", inZone)
					refreshBar(b)
				end
			end
		end
	end
end

-- Sadece Studio: tek başına test için. Command bar (Server):
--   game.ServerStorage.DevBattle:Fire()            -> Warship'inle Pirate Waters'a git, önüne hedef gemi (Sloop) koy
--   game.ServerStorage.DevBattle:Fire(nil, "Warship") -> hedef gemi türünü seç
local function setupDev()
	local ServerStorage = game:GetService("ServerStorage")
	local ev = ServerStorage:FindFirstChild("DevBattle") or Instance.new("BindableEvent")
	ev.Name = "DevBattle"
	ev.Parent = ServerStorage
	;(ev :: BindableEvent).Event:Connect(function(name, targetId)
		local player = (name and Players:FindFirstChild(name)) or Players:GetPlayers()[1]
		local data = player and DataService.Wait(player) :: any
		if not player or not data then
			return
		end
		if not table.find(data.ownedBoats, "Warship") then
			table.insert(data.ownedBoats, "Warship")
		end
		data.boat = "Warship"
		DataService.Push(player)
		-- bölgenin içinde, ana adanın doğusunda bir nokta
		local r = Cfg.Zone.MinRadius + 200
		local at = Cfg.Zone.Center + Vector3.new(0, 0, -r)
		local old = playerBoat(player)
		if old and old:GetAttribute("BoatId") ~= "Warship" then
			old:Destroy()
		end
		BoatService.BringTo(player, CFrame.lookAt(Vector3.new(at.X, 0.65, at.Z), Vector3.new(at.X + 100, 0.65, at.Z)))
		task.wait(0.5)
		local boat = playerBoat(player)
		local seat = boat and boat:FindFirstChildWhichIsA("VehicleSeat", true)
		local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if seat and hum then
			player.Character:PivotTo(seat.CFrame + Vector3.new(0, 3, 0))
			task.wait(0.2)
			seat:Sit(hum)
		end
		-- hedef: sahipsiz tekne, teknenin sağ tarafında (toplar yanlara ateş eder)
		local BoatModels = require(Server.Boat.BoatModels)
		local tid = if typeof(targetId) == "string" then targetId else "Sloop"
		local tpos = Vector3.new(at.X, 0.65, at.Z + 90)
		local target = BoatModels.Build(tid, CFrame.lookAt(tpos, tpos + Vector3.new(1, 0, 0)), false)
		if target then
			target.Name = "DevTarget_" .. tid
			target:SetAttribute("OwnerUserId", 0)
			target.Parent = boatsFolder() or Workspace
		end
		DataService.Notify(player, "[Dev] Target ship placed. Walk to a cannon, R = aim, F = fire!", GOLD)
	end)
end

function BattleService.Init()
	if game:GetService("RunService"):IsStudio() then
		setupDev()
	end
	local folder = ReplicatedStorage:FindFirstChild("CombatRemotes") or Instance.new("Folder")
	folder.Name = "CombatRemotes"
	folder.Parent = ReplicatedStorage
	local ev = folder:FindFirstChild("Battle") or Instance.new("RemoteEvent")
	ev.Name = "Battle"
	ev.Parent = folder
	remote = ev :: RemoteEvent

	local old = Workspace:FindFirstChild("BattleCrates")
	if old then
		old:Destroy()
	end
	crates = Instance.new("Folder")
	crates.Name = "BattleCrates"
	crates.Parent = Workspace

	CannonService.AddHitHandler(onHit)
	-- sadece Pirate Waters'taki atışlar sayılır
	CannonService.AddFireListener(function(player: Player, boat: Model)
		if boat:GetAttribute("InZone") then
			statsOf(player).shots += 1
			sendStats(player)
		end
	end)
	Players.PlayerRemoving:Connect(function(p)
		shieldUntil[p] = nil
		stats[p] = nil
	end)
	task.spawn(watchZones)
end

return BattleService
