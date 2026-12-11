--!strict
-- Tekne: iskeledeki vitrinden satın alma, denize indirme (spawn), sadece sahibi binebilir.
-- Vitrin: Workspace.Pier.Showroom içindeki modeller (MapBuilder kurar). Her birine "Buy / Sail" düğmesi eklenir.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Players = game:GetService("Players")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Swamp = require(Shared:WaitForChild("Config"):WaitForChild("Swamp"))
local Boats = require(Shared:WaitForChild("Config"):WaitForChild("Boats"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local DataService = require(script.Parent.Parent.Data.DataService)
local LevelService = require(script.Parent.Parent.Progress.LevelService)
local MapService = require(script.Parent.Parent.Map.MapService)
local BoatModels = require(script.Parent.BoatModels)
local GuideService = require(script.Parent.Parent.Guide.GuideService)

local BoatService = {}

local spawned: { [Player]: Model } = {}
local GREEN = Color3.fromRGB(120, 230, 150)
local RED = Color3.fromRGB(255, 140, 120)

function BoatService.GetSlotCount(boatId: string): number
	local boat = (Boats :: any)[boatId]
	return boat and boat.slots or 3
end

local function owns(data: any, id: string): boolean
	return table.find(data.ownedBoats, id) ~= nil
end

-- En iyi tekne (slot sayısı için)
local function bestBoat(data: any): string
	local best, order = data.boat, 0
	for _, id in data.ownedBoats do
		local info = (Boats :: any)[id]
		if info and (info.order or 0) > order then
			best, order = id, info.order
		end
	end
	return best
end

local function folder(): Folder
	local f = Workspace:FindFirstChild("Boats") :: Folder?
	if not f then
		f = Instance.new("Folder")
		f.Name = "Boats"
		f.Parent = Workspace
	end
	return f :: Folder
end

local function guardSeat(model: Model, owner: Player)
	local seat = model:FindFirstChildWhichIsA("VehicleSeat", true) :: VehicleSeat?
	if not seat then
		return
	end
	seat:GetPropertyChangedSignal("Occupant"):Connect(function()
		local hum = seat.Occupant
		local p = hum and Players:GetPlayerFromCharacter(hum.Parent)
		if p and p ~= owner then
			hum.Sit = false
			DataService.Notify(p, "This is " .. owner.DisplayName .. "'s boat", RED)
		end
	end)
end

-- Dümen butonu: tekneye yaklaşınca "☸ Steer" çıkar; dokunarak oturma kapalı (yanlışlıkla binilmesin)
local function addSteerPrompt(model: Model, owner: Player)
	local seat = model:FindFirstChildWhichIsA("VehicleSeat", true) :: VehicleSeat?
	if not seat then
		return
	end
	seat.CanTouch = false
	local info = (Boats :: any)[model:GetAttribute("BoatId") :: string]
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "SteerPrompt"
	prompt.ActionText = "☸ Steer"
	prompt.ObjectText = info and info.displayName or "Boat"
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.Parent = seat
	prompt.Triggered:Connect(function(p)
		if p ~= owner then
			DataService.Notify(p, "This is " .. owner.DisplayName .. "'s boat", RED)
			return
		end
		local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
		if hum and not seat.Occupant then
			seat:Sit(hum)
		end
	end)
	seat:GetPropertyChangedSignal("Occupant"):Connect(function()
		prompt.Enabled = seat.Occupant == nil
	end)
end

local function place(player: Player, id: string, cf: CFrame): Model?
	local old = spawned[player]
	if old then
		old:Destroy()
	end
	local model = BoatModels.Build(id, cf, false)
	if not model then
		return nil
	end
	model.Name = player.Name .. "_" .. id
	model:SetAttribute("OwnerUserId", player.UserId)
	model.Parent = folder()
	spawned[player] = model
	guardSeat(model, player)
	addSteerPrompt(model, player)
	return model
end

-- Oyuncu adasına ışınlanınca teknesi adanın iskelesine (Dock) gelir.
-- Teknesi denizde değilse sahip olduğu en iyi tekne oraya çıkarılır.
function BoatService.BringToDock(player: Player, island: Instance)
	local dock = island:FindFirstChild("Dock") :: BasePart?
	local data = DataService.Get(player)
	if not dock or not data or #data.ownedBoats == 0 then
		return
	end
	local look = dock.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z).Unit
	local side = Vector3.new(-flat.Z, 0, flat.X)
	local pos = Vector3.new(dock.Position.X, 0.65, dock.Position.Z) + side * 9 + flat * 2
	local cf = CFrame.lookAt(pos, pos + flat)
	local boat = spawned[player]
	if boat and boat.Parent then
		local seat = boat:FindFirstChildWhichIsA("VehicleSeat", true) :: VehicleSeat?
		if seat and seat.Occupant then
			seat.Occupant.Sit = false
		end
		boat:PivotTo(cf)
		if boat.PrimaryPart then
			boat.PrimaryPart.AssemblyLinearVelocity = Vector3.zero
			boat.PrimaryPart.AssemblyAngularVelocity = Vector3.zero
		end
	else
		place(player, bestBoat(data), cf)
	end
end

-- Teknesini (yoksa en iyi teknesini) verilen yere getirir (haritadan yolculukta kullanılır)
function BoatService.BringTo(player: Player, cf: CFrame)
	local data = DataService.Get(player)
	if not data or #data.ownedBoats == 0 then
		return
	end
	local boat = spawned[player]
	if boat and boat.Parent then
		local seat = boat:FindFirstChildWhichIsA("VehicleSeat", true) :: VehicleSeat?
		if seat and seat.Occupant then
			seat.Occupant.Sit = false
		end
		boat:PivotTo(cf)
		if boat.PrimaryPart then
			boat.PrimaryPart.AssemblyLinearVelocity = Vector3.zero
			boat.PrimaryPart.AssemblyAngularVelocity = Vector3.zero
		end
	else
		place(player, bestBoat(data), cf)
	end
end

local function launch(player: Player, id: string, cf: CFrame)
	local model = place(player, id, cf)
	if not model then
		return
	end
	-- oyuncuyu direkt tekneye oturt
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local seat = model:FindFirstChildWhichIsA("VehicleSeat", true) :: VehicleSeat?
	if hum and seat then
		if hum.SeatPart then
			hum.Sit = false
			task.wait(0.1)
		end
		char:PivotTo(seat.CFrame + Vector3.new(0, 3, 0))
		task.wait(0.2)
		seat:Sit(hum)
	end
end

-- Mağaza arayüzü (ShopAction -> "Boats"): satın al ("buy") veya denize indir ("sail"). Dönüş: ok, mesaj
local function showroomDisplay(id: string): Model?
	local pier = Workspace:FindFirstChild("Pier")
	local showroom = pier and pier:FindFirstChild("Showroom")
	local m = showroom and showroom:FindFirstChild(id)
	return if m and m:IsA("Model") then m else nil
end

-- Geminin denize ineceği yer: oyuncu Ada 3'teyse bataklık limanı, değilse ana iskele
local function launchPoint(player: Player, id: string): CFrame?
	local rng = Random.new()
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root and Swamp.Contains(root.Position) then
		local dest = Workspace:FindFirstChild("SeaMapDestinations")
		local spot = dest and dest:FindFirstChild("Swamp_Boat")
		if spot and spot:IsA("BasePart") then
			return CFrame.new(spot.Position.X + rng:NextNumber(-6, 6), 0.65, spot.Position.Z + rng:NextNumber(-6, 6)) * spot.CFrame.Rotation
		end
	end
	-- Ada 3 gemilerinin ana iskelede vitrini yok: Warship'in yerinden iner
	local display = showroomDisplay(id) or showroomDisplay("Warship")
	if not display then
		return nil
	end
	local base = (display:GetAttribute("Launch") :: CFrame?) or display:GetPivot()
	return base + Vector3.new(rng:NextNumber(0, 30), 0, rng:NextNumber(-8, 8))
end

function BoatService.Shop(player: Player, id: string, action: string): (boolean, string)
	local data = DataService.Get(player)
	local info = (Boats :: any)[id]
	if not data or not info then
		return false, "Unknown boat"
	end
	if action == "buy" or action == "buyPearls" then -- buyPearls: inci ile
		local withPearls = action == "buyPearls"
		if owns(data, id) then
			return false, "You already own this boat"
		end
		if withPearls and not info.pearls or not withPearls and info.pearls and info.price <= 0 then
			return false, "Not sold this way"
		end
		if not LevelService.Check(player, info.level, "the " .. info.displayName) then
			return false, "Level " .. tostring(info.level) .. " needed"
		end
		if withPearls and (data.pearls or 0) < info.pearls then
			DataService.Notify(player, "You need " .. info.pearls .. " pearls for the " .. info.displayName, RED)
			return false, "Not enough pearls"
		end
		if not withPearls and data.money < info.price then
			DataService.Notify(player, "You need $" .. info.price .. " for the " .. info.displayName, RED)
			return false, "Not enough money"
		end
		if withPearls then
			data.pearls -= info.pearls
		else
			data.money -= info.price
		end
		table.insert(data.ownedBoats, id)
		data.boat = bestBoat(data)
		DataService.Notify(player, "You bought the " .. info.displayName .. "!", GREEN)
		DataService.Push(player)
		if ((data :: any).tutorial or 0) < 2 then
			(data :: any).tutorial = 2
		end
		-- rehber: tekne alındı -> balık tutma adımı
		GuideService.Event(player, "boat")
		return true, "Bought " .. info.displayName
	elseif action == "sail" then
		if not owns(data, id) then
			return false, "Buy it first"
		end
		local cf = launchPoint(player, id)
		if not cf then
			return false, "Boat dock not found"
		end
		launch(player, id, cf)
		return true, "Sailing " .. info.displayName
	end
	return false, "Unknown action"
end

-- Arayüzdeki 3D önizleme için her teknenin kopyası ReplicatedStorage.BoatPreviews'a konur
local function buildPreviews()
	local folderName = "BoatPreviews"
	local old = ReplicatedStorage:FindFirstChild(folderName)
	if old then
		old:Destroy()
	end
	local f = Instance.new("Folder")
	f.Name = folderName
	for _, id in (Boats :: any).ShopOrder do
		local ok, model = pcall(function()
			return BoatModels.Build(id, CFrame.new(0, 3000, 0), true)
		end)
		if ok and model then
			model.Name = id
			for _, d in model:GetDescendants() do
				if d:IsA("BasePart") then
					d.Anchored = true
				elseif d:IsA("Script") or d:IsA("LocalScript") or d:IsA("ProximityPrompt") then
					d:Destroy()
				end
			end
			model.Parent = f
		end
	end
	f.Parent = ReplicatedStorage
end

function BoatService.Init()
	buildPreviews()
	task.spawn(function()
		local pier = Workspace:WaitForChild("Pier", 60)
		local showroom = pier and pier:WaitForChild("Showroom", 10)
		if not showroom then
			warn("[BoatService] Workspace.Pier.Showroom yok (MapBuilder.Structures çalıştırılmadı)")
			return
		end
		for _, display in showroom:GetChildren() do
			local id = display:GetAttribute("BoatId") :: string?
			local info = id and (Boats :: any)[id]
			local hull = display:IsA("Model") and display.PrimaryPart
			if info and hull then
				-- Basınca client mağaza arayüzünü açar (client/UI/ShopUI); alım ShopAction ile server'da
				local prompt = Instance.new("ProximityPrompt")
				prompt.Name = "ShopPrompt"
				prompt:SetAttribute("Kind", "Boats")
				prompt:SetAttribute("Id", id)
				prompt.ActionText = "Browse Boats"
				prompt.ObjectText = info.displayName
				prompt.HoldDuration = 0
				prompt.MaxActivationDistance = 26
				prompt.RequiresLineOfSight = false
				prompt.Parent = hull
			end
		end
	end)
	-- Ada 3 limanındaki satılık gemiler: geminin yanında ve tabelasında mağaza düğmesi
	task.spawn(function()
		local swamp = Workspace:WaitForChild("Swamp", 60)
		local harbor = swamp and swamp:WaitForChild("Harbor", 10)
		local berths = harbor and harbor:WaitForChild("Berths", 10)
		for _, berth in berths and berths:GetChildren() or {} do
			local id = berth:GetAttribute("BoatId") :: string?
			local info = id and (Boats :: any)[id]
			if info then
				local ship = berth:FindFirstChild(id :: string)
				local sign = berth:FindFirstChild("PriceSign")
				local spots = {
					{ if ship and ship:IsA("Model") then ship.PrimaryPart else nil, 36 },
					{ sign and sign:FindFirstChild("Board"), 14 },
				}
				for _, s in spots do
					if s[1] then
						local prompt = Instance.new("ProximityPrompt")
						prompt.Name = "ShopPrompt"
						prompt:SetAttribute("Kind", "Boats")
						prompt:SetAttribute("Id", id)
						prompt.ActionText = "Browse Boats"
						prompt.ObjectText = info.displayName
						prompt.MaxActivationDistance = s[2] :: number
						prompt.RequiresLineOfSight = false
						prompt.Parent = s[1] :: Instance
					end
				end
			end
		end
	end)
	-- eski sürümden kalan sahipsiz kayığı kaldır
	local f = Workspace:FindFirstChild("Boats")
	local legacy = f and f:FindFirstChild("Kayak")
	if legacy then
		legacy:Destroy()
	end
	Players.PlayerRemoving:Connect(function(p)
		if spawned[p] then
			spawned[p]:Destroy()
			spawned[p] = nil
		end
	end)
end

return BoatService
