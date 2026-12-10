--!nonstrict
-- Boss ölünce düşen sandık.
--   * Hangi sandığın düşeceği ağırlıkla seçilir: Config/Enemies -> <boss>.chests (ör. Normal 40 / Gold 40 / Legendary 20)
--   * Boss'a yeterince vuran HER oyuncuya kendi sandığı düşer (pay: Config/Enemies.LootDamageShare), hepsi aynı nadirlikte.
--     Sandığı sadece sahibi açabilir; üstünde sahibinin adı yazar, açılınca herkes için kaybolur.
--   * Açılış: client/Effects/BossChestReveal ("BossChestOpen"), bitince client "BossChestDone" der
-- Ödül HENÜZ YOK: BossLoot.OnOpen doldurulacak.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Debris = game:GetService("Debris")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))
local Chests = require(Shared:WaitForChild("Config"):WaitForChild("Chests"))
local Levels = require(Shared:WaitForChild("Config"):WaitForChild("Levels"))
local LevelService = require(script.Parent.Parent.Progress.LevelService)

local BossLoot = {}

local DELAY = 1.3 -- boss yere yığıldıktan sonra
local FALL = 0.7
local TAG = "BossChest"
local OPEN_TIMEOUT = 40 -- client "bitti" demezse oyuncu bu kadar sn sonra yine hedef alınabilir

local opening = {} -- [player] = token (sahne sürerken düşmanlar saldırmaz)

local function stopOpening(player: Player, token)
	local cur = opening[player]
	if cur and (token == nil or cur == token) then
		opening[player] = nil
		cur.chest:Destroy()
		player:SetAttribute("InCutscene", false)
	end
end

local function roll(weights: { [string]: number }): string
	local total = 0
	for _, w in weights do
		total += w
	end
	local r = math.random() * total
	local last
	for id, w in weights do
		last = id
		r -= w
		if r < 0 then
			return id
		end
	end
	return last
end

local function templateOf(rarity: string): Model?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local folder = assets and assets:FindFirstChild("Chests")
	return folder and folder:FindFirstChild("BossChest_" .. rarity)
end

-- Model bulunamazsa (Assets.Chests kaydedilmemişse) basit iki parçalı sandık
local function placeholder(): Model
	local m = Instance.new("Model")
	for _, d in { { "Base", 1.8, 0.9 }, { "Lid", 0.9, 2.25 } } do
		local p = Instance.new("Part")
		p.Name = d[1]
		p.Size = Vector3.new(4, d[2], 2.6)
		p.CFrame = CFrame.new(0, d[3], 0)
		p.Color = Color3.fromRGB(92, 58, 34)
		p.Material = Enum.Material.WoodPlanks
		p.Parent = m
	end
	m.PrimaryPart = m:FindFirstChild("Base")
	m.PrimaryPart.PivotOffset = CFrame.new(0, -0.9, 0)
	m:SetAttribute("Hinge", CFrame.new(0, 1.8, 1.3))
	return m
end

-- Ödül buraya gelecek (para / kılıç / enchant ...). rarity: "Normal" | "Gold" | "Legendary"
function BossLoot.OnOpen(_player: Player, _rarity: string) end

-- Sandık yerleri: ilki tam ölüm noktası, sonrakiler çevresinde, birbirine ve duvarlara değmeden
local function findSpots(ground: Vector3, count: number, spacing: number): { Vector3 }
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.RespectCanCollide = true
	local skip = { Workspace:FindFirstChild("Enemies") }
	for _, p in Players:GetPlayers() do
		table.insert(skip, p.Character)
	end
	for _, c in CollectionService:GetTagged(TAG) do
		table.insert(skip, c)
	end
	params.FilterDescendantsInstances = skip
	local spots = { ground }
	local up = Vector3.new(0, 3, 0)
	for ring = 1, 4 do
		local n = 6 * ring
		for i = 0, n - 1 do
			if #spots >= count then
				return spots
			end
			local a = i / n * math.pi * 2
			local dir = Vector3.new(math.cos(a), 0, math.sin(a))
			local off = dir * spacing * ring
			local hit = Workspace:Raycast(ground + up + off, Vector3.new(0, -7, 0), params)
			if hit and math.abs(hit.Position.Y - ground.Y) < 2 and not Workspace:Raycast(ground + up, off + dir * spacing / 2, params) then
				table.insert(spots, hit.Position)
			end
		end
	end
	while #spots < count do -- yer kalmadıysa üst üste (yine de herkes kendininkini açar)
		table.insert(spots, ground)
	end
	return spots
end

local function nameTag(chest: Model, text: string, color: Color3, height: number)
	local b = Instance.new("BillboardGui")
	b.Name = "OwnerTag"
	b.Size = UDim2.fromScale(9, 1.3)
	b.StudsOffsetWorldSpace = Vector3.new(0, height, 0)
	b.MaxDistance = 90
	b.LightInfluence = 0
	local l = Instance.new("TextLabel")
	l.Size = UDim2.fromScale(1, 1)
	l.BackgroundTransparency = 1
	l.Font = Enum.Font.FredokaOne
	l.TextScaled = true
	l.Text = text
	l.TextColor3 = color
	l.TextStrokeTransparency = 0.2
	l.Parent = b
	b.Parent = chest.PrimaryPart
end

local function spawnChest(owner: Player, rarity: string, ground: Vector3, look: Vector3)
	local R = Chests.Rarities[rarity]
	local template = templateOf(rarity)
	if not template then
		warn("[BossLoot] model yok: Assets.Chests.BossChest_" .. rarity)
	end
	local chest = if template then template:Clone() else placeholder()
	chest.Name = "BossChest"
	chest:SetAttribute("Rarity", rarity)
	chest:SetAttribute("OwnerId", owner.UserId)
	CollectionService:AddTag(chest, TAG)
	for _, d in chest:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
		end
	end
	local final = CFrame.lookAt(ground, ground + look) -- pivot tabanda
	chest:PivotTo(final + Vector3.new(0, 7, 0))
	local size = chest:GetExtentsSize()
	nameTag(chest, owner.DisplayName .. "'s chest", R.color, size.Y * 0.5 + 2)

	local light = Instance.new("PointLight")
	light.Color = R.color
	light.Range = 10 + R.power * 6
	light.Brightness = 1.5 + R.power
	light.Parent = chest.PrimaryPart
	chest.Parent = Workspace
	Debris:AddItem(chest, Chests.Lifetime)

	-- yukarıdan düş, hafif sek
	local drop = Instance.new("NumberValue")
	drop.Value = 7
	drop.Changed:Connect(function(y)
		chest:PivotTo(final + Vector3.new(0, y, 0))
	end)
	TweenService:Create(drop, TweenInfo.new(FALL, Enum.EasingStyle.Bounce, Enum.EasingDirection.Out), { Value = 0 }):Play()
	Debris:AddItem(drop, 2)

	task.delay(FALL + 0.2, function()
		if not chest.Parent then
			return
		end
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = "Open"
		prompt.ObjectText = R.name
		prompt.HoldDuration = 0.3
		prompt.MaxActivationDistance = 7.5 + size.X / 2
		prompt.RequiresLineOfSight = false
		prompt.Parent = chest.PrimaryPart -- sahibi olmayanda client gizler (BossChestReveal)
		local opened = false
		prompt.Triggered:Connect(function(player)
			-- sadece sahibi, sadece bir kez
			if player.UserId ~= owner.UserId or opened or opening[player] then
				return
			end
			opened = true
			local token = { chest = chest }
			opening[player] = token
			player:SetAttribute("InCutscene", true)
			BossLoot.OnOpen(player, rarity)
			LevelService.AddXP(player, (Levels.BossChestXP :: any)[rarity] or 0, "Chest")
			Remotes.Event("BossChestOpen"):FireClient(player, chest, rarity)
			task.delay(OPEN_TIMEOUT, stopOpening, player, token)
		end)
	end)
end

-- owners: sandığı hak eden oyuncular. Nadirlik bir kez seçilir, herkese aynı sandıktan bir tane düşer.
function BossLoot.Drop(weights: { [string]: number }, ground: Vector3, look: Vector3, owners: { Player })
	if #owners == 0 then
		return
	end
	local rarity = roll(weights)
	local flatLook = Vector3.new(look.X, 0, look.Z)
	flatLook = if flatLook.Magnitude < 0.01 then -Vector3.zAxis else flatLook.Unit
	task.delay(DELAY, function()
		local template = templateOf(rarity)
		local size = if template then template:GetExtentsSize() else Vector3.new(4, 3, 3)
		local spots = findSpots(ground, #owners, math.max(size.X, size.Z) * 1.2 + 2)
		for i, owner in owners do
			spawnChest(owner, rarity, spots[i], flatLook)
		end
	end)
end

Remotes.Event("BossChestDone").OnServerEvent:Connect(function(player)
	stopOpening(player)
end)
Players.PlayerRemoving:Connect(function(player)
	opening[player] = nil
end)

return BossLoot
