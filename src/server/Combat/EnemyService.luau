--!nonstrict
-- Düşmanlar (server): 3. adadaki iskelet korsanları doğurur ve yönetir. Ayarlar: Config/Enemies.luau
--   * Ada etkinleşme: bir oyuncu adaya yakınsa doğarlar, kimse kalmayınca kaldırılırlar (performans)
--   * Tek döngü (5 Hz) hepsini yönetir:
--       gezin  -> bölgesinde rastgele bir noktaya yavaşça yürü, dur, etrafa bak ("Look" attribute -> client kafa çevirir)
--       kovala -> oyuncu yakın ve görünüyorsa koş; 5 stud'a gelince saldır
--       saldır -> kılıcı kaldır, rastgele bekle, tepeden çak ("EnemySwing" yayını; hasar çakış anında, önündeki dar kutuda)
--       dön    -> evinden çok uzaklaşınca / hedef kaçınca geri yürü, varınca canı dolar
--   * Ölünce kemikler yere yığılır, solar, Respawn sn sonra kendi bölgesinde yeniden doğar
-- Oyunculara hasar CombatState.Damage ile (can barları görünür). Derin suya girmezler.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local PhysicsService = game:GetService("PhysicsService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))
local Config = require(Shared:WaitForChild("Config"):WaitForChild("Enemies"))
local SwampCfg = require(Shared:WaitForChild("Config"):WaitForChild("Swamp"))
local CombatState = require(Shared:WaitForChild("CombatState"))
local SkeletonModelBuilder = require(Shared:WaitForChild("SkeletonModelBuilder"))

local EnemyService = {}

local GROUP = "Enemies"
local TICK = 0.2
local O = SwampCfg.Origin

local folder: Folder
local enemies = {} -- [model] = state
local islands = {} -- [name] = { cfg, active, lastNear, zones = { {cfg, spots, slots} } }

local function W(x, z, y)
	return Vector3.new(O.X + x, y or 0, O.Z + z)
end

local function flat(v: Vector3)
	return Vector3.new(v.X, 0, v.Z)
end

---------------------------------------------------------------------------------------------
-- Zemin: arazi + yapılar (oyuncular / düşmanlar hariç). Su, çok eğik yüzey, deniz seviyesi altı = geçersiz
local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Exclude
groundParams.IgnoreWater = false
groundParams.RespectCanCollide = true

local function refreshGroundFilter()
	local ex = { folder }
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(ex, p.Character)
		end
	end
	groundParams.FilterDescendantsInstances = ex
end

-- terrainOnly: sadece arazi (ağaç tepelerine / çatılara düşmesin). Kale / tapınak bölgeleri yapıları da sayar.
local terrainParams = RaycastParams.new()
terrainParams.FilterType = Enum.RaycastFilterType.Include
terrainParams.FilterDescendantsInstances = { Workspace.Terrain }
terrainParams.IgnoreWater = false

local function groundAt(x: number, z: number, fromY: number?, terrainOnly: boolean?): Vector3?
	local top = fromY or 120
	local r = Workspace:Raycast(Vector3.new(x, top, z), Vector3.new(0, -(top + 30), 0), if terrainOnly then terrainParams else groundParams)
	if not r then
		return nil
	end
	if r.Material == Enum.Material.Water or r.Position.Y < 0.8 or r.Normal.Y < 0.72 then
		return nil
	end
	return r.Position
end

-- bölge için geçerli yürüme noktaları (bir kez hesaplanır)
local function sampleSpots(cx: number, cz: number, radius: number, fromY: number?, n: number, seed: number)
	local rng = Random.new(seed)
	local spots = {}
	local terrainOnly = fromY == nil
	local c = groundAt(O.X + cx, O.Z + cz, fromY, terrainOnly)
	if c then
		table.insert(spots, c)
	end
	for _ = 1, n * 4 do
		if #spots >= n then
			break
		end
		local a = rng:NextNumber(0, math.pi * 2)
		local d = math.sqrt(rng:NextNumber()) * radius
		local g = groundAt(O.X + cx + math.cos(a) * d, O.Z + cz + math.sin(a) * d, fromY, terrainOnly)
		-- merkezle aynı katta olsun (tapınak üstünden aşağı nokta seçmesin)
		if g and (not c or math.abs(g.Y - c.Y) < 4) then
			table.insert(spots, g)
		end
	end
	return spots
end

---------------------------------------------------------------------------------------------
local function setCollision(model: Model)
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			p.CollisionGroup = GROUP
		end
	end
end

local function spawnEnemy(island, zone, slot)
	if not island.active then
		return
	end
	local def = Config.Types[zone.cfg.type]
	local spots = slot.spots
	if #spots == 0 then
		return
	end
	local home = spots[math.random(1, #spots)]
	local model = SkeletonModelBuilder.Build()
	model.Name = zone.cfg.type
	model:SetAttribute("EnemyType", zone.cfg.type)
	model:SetAttribute("Level", def.level)
	model:SetAttribute("Zone", zone.cfg.name)
	local hum = model:FindFirstChildOfClass("Humanoid")
	hum.MaxHealth = def.maxHealth
	hum.Health = def.maxHealth
	hum.WalkSpeed = def.patrolSpeed
	setCollision(model)
	local yaw = math.random() * math.pi * 2
	model:PivotTo(CFrame.new(home + Vector3.new(0, 3.05, 0)) * CFrame.Angles(0, yaw, 0))
	model.Parent = folder
	local root = model.PrimaryPart
	pcall(function()
		root:SetNetworkOwner(nil)
	end)

	local st = {
		model = model,
		hum = hum,
		root = root,
		def = def,
		island = island,
		zone = zone,
		slot = slot,
		home = home,
		state = "look",
		untilT = os.clock() + math.random() * 2,
		lastAttack = 0,
		lastPos = root.Position,
		stuck = 0,
	}
	enemies[model] = st
	slot.model = model

	hum.Died:Connect(function()
		EnemyService._onDied(st)
	end)
end

function EnemyService._onDied(st)
	if st.dead then
		return
	end
	st.dead = true
	enemies[st.model] = nil
	local model = st.model
	model:SetAttribute("Look", nil)
	-- kemikler yığılsın: eklemleri kopar, uzuvlar çarpışsın
	for _, j in model:GetDescendants() do
		if j:IsA("Motor6D") then
			j:Destroy()
		end
	end
	for _, p in model:GetChildren() do
		if p:IsA("BasePart") and p.Name ~= "HumanoidRootPart" then
			p.CanCollide = true
			p.AssemblyLinearVelocity += Vector3.new(math.random(-6, 6), 4, math.random(-6, 6))
		end
	end
	task.delay(3, function()
		if not model.Parent then
			return
		end
		for _, p in model:GetDescendants() do
			if p:IsA("BasePart") and p.Transparency < 1 then
				TweenService:Create(p, TweenInfo.new(1.2), { Transparency = 1 }):Play()
			elseif p:IsA("PointLight") then
				p.Enabled = false
			end
		end
		task.wait(1.3)
		model:Destroy()
	end)
	local slot = st.slot
	local r = st.def.respawn
	task.delay(math.random(r[1], r[2]), function()
		if slot.model == model then
			slot.model = nil
			spawnEnemy(st.island, st.zone, slot)
		end
	end)
end

---------------------------------------------------------------------------------------------
-- Hedef seçimi
local losParams = RaycastParams.new()
losParams.FilterType = Enum.RaycastFilterType.Exclude
losParams.IgnoreWater = true

local function inWater(pos: Vector3): boolean
	-- oyuncu suda / iskelenin altında yüzüyorsa kovalamaz
	if pos.Y < 1.5 then
		return true
	end
	local g = groundAt(pos.X, pos.Z, pos.Y + 2)
	return g == nil
end

local function canSee(st, char: Model, head: BasePart): boolean
	local from = st.root.Position + Vector3.new(0, 1.5, 0)
	local to = head.Position
	losParams.FilterDescendantsInstances = { folder, char }
	local hit = Workspace:Raycast(from, to - from, losParams)
	return hit == nil
end

local function findTarget(st)
	local best, bestD = nil, st.def.aggroRange
	for _, p in Players:GetPlayers() do
		local char = p.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local root = char and char:FindFirstChild("HumanoidRootPart")
		local head = char and char:FindFirstChild("Head")
		if hum and hum.Health > 0 and root and head and not p:GetAttribute("InCutscene") then
			local d = (root.Position - st.root.Position).Magnitude
			if d < bestD and (root.Position - st.home).Magnitude < st.def.leash and not inWater(root.Position) and canSee(st, char, head) then
				best, bestD = char, d
			end
		end
	end
	return best
end

---------------------------------------------------------------------------------------------
local function face(st, pos: Vector3)
	local r = st.root
	local d = flat(pos - r.Position)
	if d.Magnitude > 0.1 then
		r.CFrame = CFrame.lookAt(r.Position, r.Position + d)
	end
end

local function pickWander(st)
	local spots = st.slot.spots
	for _ = 1, 4 do
		local s = spots[math.random(1, #spots)]
		if (flat(s - st.root.Position)).Magnitude > 4 then
			return s
		end
	end
	return spots[math.random(1, #spots)]
end

local function setState(st, s, dur)
	st.state = s
	st.standing = false
	st.untilT = os.clock() + (dur or 0)
	st.model:SetAttribute("Look", s == "look" or nil)
	st.model:SetAttribute("Aggro", (s == "chase" or s == "attack") or nil)
	if s == "chase" or s == "attack" then
		st.hum.WalkSpeed = st.def.chaseSpeed
	elseif s == "return" then
		st.hum.WalkSpeed = st.def.returnSpeed
	else
		st.hum.WalkSpeed = st.def.patrolSpeed
	end
end

-- Tepeden ağır vuruş: kaldır (windup) -> rastgele bekle (hold) -> çak (slam) -> toparlan (recover).
-- Kaldırıp beklerken iskelet çok yavaş yaklaşır ve hedefe SINIRLI hızla döner (yana kaçan kurtulur).
-- Hasar sadece kılıcın yere değdiği an, iskeletin önündeki dar kutuda kontrol edilir (geri / yana kaçan kurtulur).
local attacking = {} -- [st] = true (Heartbeat'te dönüş / yaklaşma)

local function endAttack(st)
	attacking[st] = nil
	st.atk = nil
	if not st.dead and st.hum.Parent then
		st.hum.AutoRotate = true
	end
end

local function slamHit(st, cf: CFrame)
	local def = st.def
	local hitAny = false
	for _, p in Players:GetPlayers() do
		local char = p.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local troot = char and char:FindFirstChild("HumanoidRootPart")
		if hum and troot and hum.Health > 0 then
			-- iskeletin yerel uzayında: -Z = önü. Kutu biraz dar tutuldu: server oyuncunun konumunu
			-- birkaç kare geç görür, ekranda kaçmış görünen oyuncu vurulmasın.
			local rel = cf:PointToObjectSpace(troot.Position)
			if rel.Z <= 0.8 and rel.Z >= -def.slamReach and math.abs(rel.X) <= def.slamWidth / 2 + 0.5 and math.abs(rel.Y) <= 5 then
				hitAny = true
				CombatState.Damage(char, def.damage, st.model)
				-- hafif geri itme
				troot.AssemblyLinearVelocity += flat(troot.Position - cf.Position).Unit * 22 + Vector3.new(0, 12, 0)
				Remotes.Event("SwordHit"):FireAllClients(char, def.damage, troot.Position + Vector3.new(0, 0.8, 0), nil)
			end
		end
	end
	return hitAny
end

local function attack(st, target: Model)
	local def = st.def
	local hold = def.holdMin + math.random() * (def.holdMax - def.holdMin)
	local strike = def.windup + hold -- çakış başlar
	local impact = strike + def.slam -- kılıç yere değer (hasar anı)
	local total = impact + def.recover
	local now = os.clock()
	st.lastAttack = now + total -- bekleme süresi saldırı BİTİNCE başlar
	setState(st, "attack", total)
	st.hum.WalkSpeed = def.attackWalkSpeed
	st.hum.AutoRotate = false
	face(st, target:GetPivot().Position)
	local token = {}
	-- yön kilidi: beklemenin %60'ından sonra artık dönmez (oyuncu kaçışını görebilsin), yaklaşma sadece kaldırırken
	st.atk = { token = token, target = target, turnUntil = now + def.windup + hold * 0.6, moveUntil = now + def.windup }
	attacking[st] = true
	CombatState.Mark(st.model, 8)
	Remotes.Event("EnemySwing"):FireAllClients(st.model, def.windup, hold, def.slam, def.recover)
	task.delay(def.windup, function()
		if st.atk and st.atk.token == token and not st.dead then
			st.hum.WalkSpeed = 0
			st.hum:MoveTo(st.root.Position)
		end
	end)
	task.delay(impact, function()
		if st.dead or not st.model.Parent or not st.atk or st.atk.token ~= token then
			return
		end
		-- Gecikme telafisi: kutu kılıcın indiği andaki yöne göre, ama oyuncunun konumuna HitLagComp sn sonra
		-- bakılır. Server oyuncunun konumunu ~0.2 sn geç görür; böylece ekranda son anda kaçan oyuncu kurtulur.
		local cf = st.root.CFrame
		task.delay(Config.HitLagComp, function()
			if not st.dead and st.model.Parent then
				slamHit(st, cf)
			end
		end)
	end)
	task.delay(total, function()
		if st.atk and st.atk.token == token then
			endAttack(st)
		end
	end)
end

local function attackStep(dt: number)
	local now = os.clock()
	for st in attacking do
		local a = st.atk
		if st.dead or not a or not st.root.Parent or st.state ~= "attack" then
			endAttack(st)
			continue
		end
		if now >= a.turnUntil then
			continue
		end
		local troot = a.target and a.target:FindFirstChild("HumanoidRootPart")
		if not troot then
			continue
		end
		local r = st.root
		local to = flat(troot.Position - r.Position)
		if to.Magnitude < 0.1 then
			continue
		end
		-- sınırlı hızla hedefe dön
		local look = flat(r.CFrame.LookVector).Unit
		local want = to.Unit
		local ang = math.atan2(look:Cross(want).Y, look:Dot(want))
		local maxStep = math.rad(st.def.turnRate) * dt
		local step = math.clamp(ang, -maxStep, maxStep)
		r.CFrame = CFrame.new(r.Position) * CFrame.Angles(0, step, 0) * (r.CFrame - r.Position)
		-- çok yavaş yaklaş (zaten dibindeyse dur)
		if now < a.moveUntil and to.Magnitude > 3 then
			st.hum:MoveTo(r.Position + flat(r.CFrame.LookVector) * 2)
		else
			st.hum:MoveTo(r.Position)
		end
	end
end

local function think(st, now: number)
	local def, hum, root = st.def, st.hum, st.root
	if hum.Health <= 0 or not root.Parent then
		return
	end
	local pos = root.Position
	local fromHome = flat(pos - st.home).Magnitude

	-- takılma: yürümesi gerekirken ilerlemiyorsa zıpla, uzun sürerse başka yere git
	if (st.state == "walk" or st.state == "chase" or st.state == "return") and not st.standing then
		if (pos - st.lastPos).Magnitude < TICK * 1.2 then
			st.stuck += TICK
			if st.stuck > 0.6 then
				hum.Jump = true
			end
		else
			st.stuck = 0
		end
	else
		st.stuck = 0
	end
	st.lastPos = pos

	-- suya düştüyse / çok uzaklaştıysa eve dön
	if st.state ~= "return" and (fromHome > def.leash or hum:GetState() == Enum.HumanoidStateType.Swimming) then
		st.target = nil
		setState(st, "return")
	end

	if st.state == "return" then
		hum:MoveTo(st.home)
		if fromHome < 4 then
			hum.Health = hum.MaxHealth
			setState(st, "look", 1 + math.random() * 1.5)
		elseif st.stuck > 4 then
			-- hiç ilerleyemiyorsa evine ışınla (kimse görmeden olur genelde)
			root.CFrame = CFrame.new(st.home + Vector3.new(0, 3.05, 0))
			st.stuck = 0
		end
		return
	end

	-- hedef
	local target = st.target
	if target then
		local thum = target:FindFirstChildOfClass("Humanoid")
		local troot = target:FindFirstChild("HumanoidRootPart")
		if not target.Parent or not thum or thum.Health <= 0 or not troot or (troot.Position - pos).Magnitude > def.loseRange or inWater(troot.Position) then
			st.target = nil
			target = nil
			setState(st, "return")
			return
		end
	elseif st.state ~= "attack" then
		target = findTarget(st)
		if target then
			st.target = target
			setState(st, "chase")
		end
	end

	if st.state == "attack" then
		if now < st.untilT then
			return
		end
		setState(st, target and "chase" or "look", target and 0 or 1.5)
	end

	if target then
		local tpos = target:GetPivot().Position
		local d = (tpos - pos).Magnitude
		CombatState.Mark(st.model, 8)
		st.standing = false
		if d <= def.attackRange and now - st.lastAttack >= def.attackCooldown then
			attack(st, target)
		elseif d <= def.attackRange - 1.5 then
			-- yakında bekliyor (bekleme süresi): kasıtlı duruyor, "takıldı" sayılmasın (zıplamasın)
			st.standing = true
			hum:MoveTo(pos)
			face(st, tpos)
		else
			hum:MoveTo(tpos - flat(tpos - pos).Unit * 2.5)
		end
		return
	end

	-- gezinme
	if st.state == "look" then
		if now >= st.untilT then
			st.goal = pickWander(st)
			setState(st, "walk", 9)
			hum:MoveTo(st.goal)
		end
	elseif st.state == "walk" then
		if not st.goal or flat(st.goal - pos).Magnitude < 2.5 or now >= st.untilT or st.stuck > 2.5 then
			-- dur ve etrafa bak; biraz başka yöne dön
			local a = math.random() * math.pi * 2
			hum:MoveTo(pos + Vector3.new(math.cos(a), 0, math.sin(a)) * 1.2)
			setState(st, "look", 2 + math.random() * 3)
		end
	else
		setState(st, "look", 1)
	end
end

---------------------------------------------------------------------------------------------
-- Ada etkinleşme
local function playerNear(center: Vector3, radius: number): boolean
	for _, p in Players:GetPlayers() do
		local c = p.Character
		local r = c and c.PrimaryPart
		if r and flat(r.Position - center).Magnitude < radius then
			return true
		end
	end
	return false
end

local function activate(island)
	island.active = true
	refreshGroundFilter()
	for zi, zone in island.zones do
		if not zone.slots then
			-- noktalar ilk etkinleşmede hesaplanır (harita yüklenmiş olsun)
			local zc = zone.cfg
			zone.slots = {}
			if zc.points then
				for i, p in zc.points do
					table.insert(zone.slots, { spots = sampleSpots(p[1], p[2], p[3] or zc.radius, zc.rayFrom, 10, zi * 100 + i) })
				end
			else
				local spots = sampleSpots(zc.center[1], zc.center[2], zc.radius, zc.rayFrom, 24, zi * 100)
				for _ = 1, zc.count do
					table.insert(zone.slots, { spots = spots })
				end
			end
			for i, s in zone.slots do
				if #s.spots == 0 then
					warn("[EnemyService] " .. zc.name .. " #" .. i .. ": geçerli zemin bulunamadı")
				end
			end
		end
		for _, slot in zone.slots do
			if not slot.model then
				spawnEnemy(island, zone, slot)
			end
		end
	end
end

local function deactivate(island)
	island.active = false
	for model, st in enemies do
		if st.island == island then
			enemies[model] = nil
			model:Destroy()
		end
	end
	for _, zone in island.zones do
		for _, slot in zone.slots or {} do
			slot.model = nil
		end
	end
end

function EnemyService.Init()
	pcall(function()
		PhysicsService:RegisterCollisionGroup(GROUP)
	end)
	PhysicsService:CollisionGroupSetCollidable(GROUP, GROUP, false)
	RunService.Heartbeat:Connect(attackStep)

	folder = Workspace:FindFirstChild("Enemies") or Instance.new("Folder")
	folder.Name = "Enemies"
	folder.Parent = Workspace

	for name, icfg in Config.Islands do
		local zones = {}
		for _, z in icfg.zones do
			table.insert(zones, { cfg = z })
		end
		islands[name] = { name = name, cfg = icfg, center = W(icfg.center[1], icfg.center[2]), active = false, lastNear = 0, zones = zones }
	end

	task.spawn(function()
		local acc = 0
		while true do
			task.wait(TICK)
			local now = os.clock()
			acc += TICK
			if acc >= 1 then
				acc = 0
				for _, isl in islands do
					if playerNear(isl.center, Config.ActivateRadius) then
						isl.lastNear = now
						if not isl.active then
							activate(isl)
						end
					elseif isl.active and (not playerNear(isl.center, Config.DespawnRadius)) and now - isl.lastNear > Config.DespawnDelay then
						deactivate(isl)
					end
				end
			end
			for _, st in enemies do
				local ok, err = pcall(think, st, now)
				if not ok then
					warn("[EnemyService] " .. tostring(err))
				end
			end
		end
	end)
end

return EnemyService
