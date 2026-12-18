--!nonstrict
-- IceBlock: Buz Mağarası'nda hazine odasının (anahtar sandığının) girişini buzla kapatır.
-- Geçmek için 1 Fire in a Jar ile buzu eritmek gerekir.
--
--   * Haritaya DOKUNMAZ: buz duvarı oyun başlayınca (Play / canlı oyun) oluşturulur.
--   * Her oyuncuya özel: eriten oyuncu için buz kendi ekranında kaybolur ve içinden geçer
--     (client/Frost/IceBlockClient). Diğerleri için buz yerinde durur.
--   * Eritme bu ziyaret için geçerli: zindandan çıkınca ya da ölünce buz yeniden donar
--     (anahtar gibi). Kalıcı olsun istersen KEEP_MELTED = true yap.
--   * Oyuncu attribute: FrostIceMelted = true
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Dungeon = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Dungeon"))
local DataService = require(script.Parent.Parent.Data.DataService)

local JAR_COST = 1 -- kaç kavanoz harcanır
local KEEP_MELTED = false -- true: bir kez eriten için kalıcı olarak açık kalır (data.frostIceMelted)
local DOOR_H = 14 -- MapBuilder/FrostCave'deki kapı yüksekliği

local RED = Color3.fromRGB(255, 140, 120)
local FIRE = Color3.fromRGB(255, 170, 90)
local ICE = Color3.fromRGB(176, 222, 255)
local ICE_DEEP = Color3.fromRGB(120, 180, 230)

local function L(x, y, z)
	return Dungeon.Base + Vector3.new(x, y, z)
end

local function part(parent, name, size, cf, color, collide)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = Enum.Material.Ice
	p.Anchored = true
	p.CanCollide = collide
	p.CanTouch = false
	p.CanQuery = collide
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function build(hall: Instance): Model
	local old = hall:FindFirstChild("TreasureIce")
	if old then
		old:Destroy()
	end
	local D = Dungeon.OpenDoor
	local zWall = Dungeon.Rooms.Hall.z0
	local w = D.x1 - D.x0
	local cx = (D.x0 + D.x1) / 2
	local m = Instance.new("Model")
	m.Name = "TreasureIce"
	local rng = Random.new(1717)

	-- asıl duvar: kapıyı tamamen kapatır (çarpışma burada)
	local wall = part(m, "IceBlock", Vector3.new(w + 0.6, DOOR_H, 3), CFrame.new(L(cx, DOOR_H / 2, zWall)), ICE, true)
	wall.Transparency = 0.25
	wall.Reflectance = 0.2

	-- salon tarafına taşan buz kütleleri (sadece görünüş)
	for _ = 1, 9 do
		local s = rng:NextNumber(2.2, 4.2)
		local pos = L(cx + rng:NextNumber(-w / 2 + 1, w / 2 - 1), rng:NextNumber(1, DOOR_H - 2), zWall + rng:NextNumber(1.2, 2.4))
		local c = part(m, "IceChunk", Vector3.new(s, s * rng:NextNumber(0.8, 1.4), s * 0.8), CFrame.new(pos) * CFrame.Angles(rng:NextNumber(-0.5, 0.5), rng:NextNumber(0, 3), rng:NextNumber(-0.5, 0.5)), ICE:Lerp(ICE_DEEP, rng:NextNumber(0, 0.6)), false)
		c.Transparency = 0.2
	end
	-- tabandaki buz yığını
	for k = -2, 2 do
		local c = part(m, "IceChunk", Vector3.new(2.8, 2, 3.2), CFrame.new(L(cx + k * 2.1, 0.8, zWall + 2.4)) * CFrame.Angles(0, rng:NextNumber(0, 3), rng:NextNumber(-0.3, 0.3)), ICE_DEEP, false)
		c.Transparency = 0.15
	end
	-- üstten sarkan sarkıtlar
	for k = -3, 3 do
		local h = rng:NextNumber(1.5, 3.5)
		local c = part(m, "Icicle", Vector3.new(0.7, h, 0.7), CFrame.new(L(cx + k * 1.4, DOOR_H - h / 2, zWall + 1.9)) * CFrame.Angles(0, math.rad(45), 0), ICE, false)
		c.Transparency = 0.3
	end
	-- içeriden gelen soğuk mavi ışık
	local glow = Instance.new("PointLight")
	glow.Color = Color3.fromRGB(140, 210, 255)
	glow.Brightness = 1.2
	glow.Range = 16
	glow.Parent = wall

	-- eritme düğmesi
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "MeltPrompt"
	prompt.ActionText = "Melt (🔥 " .. JAR_COST .. " Fire Jar)"
	prompt.ObjectText = "Frozen Wall"
	prompt.HoldDuration = 1
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.Parent = wall

	m.PrimaryPart = wall
	pcall(function()
		m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic -- client'a tek parça halinde gelsin
	end)
	CollectionService:AddTag(m, "DungeonIceBlock")
	m.Parent = hall
	return m
end

local function jars(data): number
	return tonumber((data :: any).fireJars) or 0
end

local function melted(player: Player): boolean
	return player:GetAttribute("FrostIceMelted") == true
end

local function onMelt(player: Player)
	if melted(player) then
		return
	end
	local data = DataService.Get(player)
	if not data then
		return
	end
	if jars(data) < JAR_COST then
		DataService.Notify(player, "🧊 Thick ice blocks the way. You need a Fire in a Jar! Buy one at the Frostbite Fjord harbor.", RED)
		return
	end
	;(data :: any).fireJars = jars(data) - JAR_COST
	if KEEP_MELTED then
		(data :: any).frostIceMelted = true
	end
	DataService.Push(player)
	player:SetAttribute("FrostIceMelted", true)
	local left = jars(data)
	DataService.Notify(player, "🔥 The ice melts away! (" .. left .. " jar" .. (if left == 1 then "" else "s") .. " left)", FIRE)
end

local function reset(player: Player)
	local data = DataService.Get(player)
	if KEEP_MELTED and data and (data :: any).frostIceMelted then
		player:SetAttribute("FrostIceMelted", true)
	else
		player:SetAttribute("FrostIceMelted", nil)
	end
end

local function hookPlayer(player: Player)
	reset(player)
	player.CharacterAdded:Connect(function()
		reset(player)
	end)
	-- zindandan çıkınca buz yeniden donar
	player:GetAttributeChangedSignal("InDungeon"):Connect(function()
		if player:GetAttribute("InDungeon") ~= true then
			reset(player)
		end
	end)
end

-- zindanın yüklenmesini bekle (harita place'te hazır, ama emin olalım)
local cave = Workspace:WaitForChild("FrostCave", 30)
local dungeon = cave and cave:WaitForChild("Dungeon", 30)
local hall = dungeon and dungeon:WaitForChild("Hall", 30)
if not hall then
	warn("[IceBlock] FrostCave.Dungeon.Hall bulunamadı; hazine odasının buzu kurulmadı")
	return
end

local m = build(hall)
local prompt = m.PrimaryPart and m.PrimaryPart:FindFirstChild("MeltPrompt")
if prompt then
	prompt.Triggered:Connect(onMelt)
end
for _, p in Players:GetPlayers() do
	task.spawn(hookPlayer, p)
end
Players.PlayerAdded:Connect(hookPlayer)
