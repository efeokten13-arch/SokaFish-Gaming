--!nonstrict
-- Düşmanlar (server): 3. adadaki iskelet korsanları doğurur ve yönetir. Ayarlar: Config/Enemies.luau
--   * Ada etkinleşme: bir oyuncu adaya yakınsa doğarlar, kimse kalmayınca kaldırılırlar (performans)
--   * Tek döngü (5 Hz) hepsini yönetir:
--       gezin  -> bölgesinde rastgele bir noktaya yavaşça yürü, dur, etrafa bak ("Look" attribute -> client kafa çevirir)
--       kovala -> oyuncu yakın ve görünüyorsa koş; 5 stud'a gelince saldır
--       saldır -> kılıcı kaldır, rastgele bekle, tepeden çak ("EnemySwing" yayını; hasar çakış anında, önündeki dar kutuda)
--       dön    -> evinden çok uzaklaşınca / hedef kaçınca geri yürü, varınca canı dolar
--   * Boss (def.leap): oyuncunun yerine sıçrar ("EnemyLeap" yayını, kavis client'ta çizilir; hasar inişte, çemberde)
--   * Boss ölünce sandık düşer (Combat/BossLoot)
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
local BossLoot = require(script.Parent:WaitForChild("BossLoot"))
local LevelService = require(script.Parent.Parent.Progress.LevelService)
local PathfindingService = game:GetService("PathfindingService")

local EnemyService = {}
EnemyService.OnKilled = nil :: ((string, { Player }, Model) -> ())?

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
	if not island.active or slot.model then
		return
	end
	local def = Config.Types[zone.cfg.type]
	local spots = slot.spots
	if #spots == 0 then
		return
	end
	local home = spots[math.random(1, #spots)]
	local model = SkeletonModelBuilder.Build(def.template)
	model.Name = zone.cfg.type
	model:SetAttribute("EnemyType", zone.cfg.type)
	model:SetAttribute("Level", def.level)
	model:SetAttribute("Zone", zone.cfg.name)
	-- isteğe bağlı renkli parıltı (ör. 4. adanın buz boss'u)
	if def.highlight then
		local hl = Instance.new("Highlight")
		hl.Name = "EnemyTint"
		hl.FillColor = def.highlight
		hl.FillTransparency = 0.7
		hl.OutlineColor = def.highlight
		hl.OutlineTransparency = 0.4
		hl.DepthMode = Enum.HighlightDepthMode.Occluded
		hl.Parent = model
	end
	local hum = model:FindFirstChildOfClass("Humanoid")
	hum.MaxHealth = def.maxHealth
	hum.Health = def.maxHealth
	hum.WalkSpeed = def.patrolSpeed
	setCollision(model)
	-- kök parçanın yerden yüksekliği (R6: 3 stud; büyütülmüş boss'ta orantılı)
	local rootY = model.PrimaryPart.Size.Y * 1.5
	local yaw = math.random() * math.pi * 2
	model:PivotTo(CFrame.new(home + Vector3.new(0, rootY + 0.05, 0)) * CFrame.Angles(0, yaw, 0))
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
		rootY = rootY,
		attacks = 0,
		damageBy = {}, -- [UserId] = { player, dealt } (boss sandığı payı)
		nextLeap = 0,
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

-- Sandığı kimler hak etti: canın en az LootDamageShare kadarını vuranlar (kimse ulaşamadıysa en çok vuran)
local function lootOwners(st)
	local need = st.def.maxHealth * Config.LootDamageShare
	local owners, best = {}, nil
	for _, d in st.damageBy do
		if d.player.Parent then
			if d.dealt >= need then
				table.insert(owners, d.player)
			end
			if not best or d.dealt > best.dealt then
				best = d
			end
		end
	end
	if #owners == 0 and best then
		table.insert(owners, best.player)
	end
	return owners
end

CombatState.OnDamage = function(target, dealt, attacker)
	local st = enemies[target]
	local player = attacker and Players:GetPlayerFromCharacter(attacker)
	if st and player and st.def.chests then
		local d = st.damageBy[player.UserId]
		if not d then
			d = { dealt = 0 }
			st.damageBy[player.UserId] = d
		end
		d.player = player
		d.dealt += dealt
	end
end

function EnemyService._onDied(st)
	if st.dead then
		return
	end
	st.dead = true
	enemies[st.model] = nil
	LevelService.OnEnemyKilled(lootOwners(st), st.model:GetAttribute("EnemyType") or "")
	-- başka sistemler için (ör. 4. ada zindanı: boss ölünce peri kurtulur, Frost/DungeonService)
	if EnemyService.OnKilled then
		task.spawn(EnemyService.OnKilled, st.model:GetAttribute("EnemyType") or "", lootOwners(st), st.model)
	end
	local model = st.model
	model:SetAttribute("Look", nil)
	if model:GetAttribute("Skinned") then
		-- kemikli model: olduğu yerde sabitlenir, yığılma animasyonu client'ta ("Dying")
		model:SetAttribute("Dying", true)
		local root = st.root
		for _, p in model:GetChildren() do
			if p:IsA("BasePart") then
				p.CanCollide = false
				p.CanQuery = false
			end
		end
		local g = groundAt(root.Position.X, root.Position.Z, root.Position.Y + 1)
		root.AssemblyLinearVelocity = Vector3.zero
		root.Anchored = true
		if g and math.abs(root.Position.Y - st.rootY - g.Y) < 8 then
			root.CFrame = root.CFrame - Vector3.new(0, root.Position.Y - st.rootY - g.Y, 0)
		end
		if st.def.chests then
			BossLoot.Drop(st.def.chests, g or (root.Position - Vector3.new(0, st.rootY, 0)), root.CFrame.LookVector, lootOwners(st))
		end
	else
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
	local wait = math.random(r[1], r[2])
	if st.def.boss then
		slot.readyAt = os.clock() + wait -- adadan çıkıp dönünce boss erken doğmasın (activate)
	end
	task.delay(wait, function()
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

-- topFloorOnly: oyuncu boss'un katından aşağıda mı?
local function offFloor(st, char: Model): boolean
	return st.def.topFloorOnly == true and char:GetPivot().Position.Y < st.home.Y
end

local function findTarget(st)
	local best, bestD = nil, st.def.aggroRange
	for _, p in Players:GetPlayers() do
		local char = p.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local root = char and char:FindFirstChild("HumanoidRootPart")
		local head = char and char:FindFirstChild("Head")
		if hum and hum.Health > 0 and root and head and not p:GetAttribute("InCutscene") and not offFloor(st, char) then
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

-- Sandık açılış sahnesindeki oyuncunun peşini bırak
local function openingChest(char: Model): boolean
	local p = Players:GetPlayerFromCharacter(char)
	return p ~= nil and p:GetAttribute("InCutscene") == true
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

-- box: { damage, reach, width } (verilmezse ağır vuruşun kutusu)
local function slamHit(st, cf: CFrame, box)
	local def = st.def
	local damage, reach, width = def.damage, def.slamReach, def.slamWidth
	if box then
		damage, reach, width = box.damage, box.reach, box.width
	end
	local hitAny = false
	for _, p in Players:GetPlayers() do
		local char = p.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local troot = char and char:FindFirstChild("HumanoidRootPart")
		if hum and troot and hum.Health > 0 then
			-- iskeletin yerel uzayında: -Z = önü. Kutu biraz dar tutuldu: server oyuncunun konumunu
			-- birkaç kare geç görür, ekranda kaçmış görünen oyuncu vurulmasın.
			local rel = cf:PointToObjectSpace(troot.Position)
			if rel.Z <= 0.8 * st.rootY / 3 and rel.Z >= -reach and math.abs(rel.X) <= width / 2 + 0.5 and math.abs(rel.Y) <= 5 * st.rootY / 3 then
				hitAny = true
				CombatState.Damage(char, damage, st.model)
				-- hafif geri itme
				troot.AssemblyLinearVelocity += flat(troot.Position - cf.Position).Unit * 22 + Vector3.new(0, 12, 0)
				Remotes.Event("SwordHit"):FireAllClients(char, damage, troot.Position + Vector3.new(0, 0.8, 0), nil)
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

-- İki kılıçla savuruş: sağ, sonra sol. Hasar her savuruşun sonunda öndeki kutuda kontrol edilir.
local function slash(st, target: Model)
	local S = st.def.slash
	local first = S.windup + S.swing
	local second = first + S.gap + S.swing
	local total = second + S.recover
	local now = os.clock()
	st.lastAttack = now + total
	setState(st, "attack", total)
	st.hum.WalkSpeed = S.walk
	st.hum.AutoRotate = false
	local token = {}
	-- ikinci savuruşa kadar sınırlı hızla oyuncuya döner; savururken dönmez
	st.atk = { token = token, target = target, turnUntil = now + S.windup * 0.8, moveUntil = now + S.windup * 0.8 }
	attacking[st] = true
	CombatState.Mark(st.model, 8)
	Remotes.Event("EnemySlash"):FireAllClients(st.model, { windup = S.windup, swing = S.swing, gap = S.gap, recover = S.recover })
	local function mine()
		return not st.dead and st.model.Parent and st.atk and st.atk.token == token
	end
	task.delay(S.windup * 0.8, function()
		if mine() then
			st.hum:MoveTo(st.root.Position)
		end
	end)
	task.delay(first, function()
		if mine() then
			st.atk.turnUntil = os.clock() + S.gap * 0.7
			st.atk.moveUntil = st.atk.turnUntil
		end
	end)
	for _, at in { first, second } do
		task.delay(at, function()
			if not mine() then
				return
			end
			local cf = st.root.CFrame
			task.delay(Config.HitLagComp, function()
				if not st.dead and st.model.Parent then
					slamHit(st, cf, S)
				end
			end)
		end)
	end
	task.delay(total, function()
		if mine() then
			endAttack(st)
		end
	end)
end

-- Boss sıçraması. Kök parça server'da sabitlenir; kavisi her client kendi çizer (akıcı), server inişte yerine koyar.
local function leap(st, target: Model): boolean
	local L = st.def.leap
	local root = st.root
	local troot = target:FindFirstChild("HumanoidRootPart")
	if not troot then
		return false
	end
	local now = os.clock()
	local total = L.windup + L.air + L.recover
	st.nextLeap = now + total + L.cooldown
	st.lastAttack = now + total
	setState(st, "attack", total)
	st.leaping = true
	st.hum:MoveTo(root.Position)
	face(st, troot.Position)
	root.AssemblyLinearVelocity = Vector3.zero
	root.Anchored = true
	CombatState.Mark(st.model, 8)
	-- iniş yeri: çömelirken oyuncunun olduğu yer (zemini geçerliyse)
	local g = groundAt(troot.Position.X, troot.Position.Z, troot.Position.Y + 2)
	local land = if g and math.abs(g.Y - (root.Position.Y - st.rootY)) < 8 then g else root.Position - Vector3.new(0, st.rootY, 0)
	local from = root.CFrame
	Remotes.Event("EnemyLeap"):FireAllClients(st.model, from, land, { windup = L.windup, air = L.air, height = L.height, radius = L.radius, recover = L.recover })
	task.delay(L.windup + L.air, function()
		if st.dead or not st.model.Parent then
			return
		end
		root.CFrame = from.Rotation + land + Vector3.new(0, st.rootY + 0.05, 0)
		task.wait(Config.HitLagComp)
		if st.dead or not st.model.Parent then
			return
		end
		for _, p in Players:GetPlayers() do
			local char = p.Character
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			local r = char and char:FindFirstChild("HumanoidRootPart")
			if hum and r and hum.Health > 0 then
				local d = flat(r.Position - land)
				if d.Magnitude <= L.radius and math.abs(r.Position.Y - land.Y) < 8 then
					CombatState.Damage(char, L.damage, st.model)
					local dir = if d.Magnitude > 0.5 then d.Unit else from.LookVector
					Remotes.Event("EnemyKnock"):FireClient(p, dir)
					Remotes.Event("SwordHit"):FireAllClients(char, L.damage, r.Position + Vector3.new(0, 0.8, 0), nil)
				end
			end
		end
	end)
	task.delay(total, function()
		st.leaping = false
		if not st.dead and root.Parent then
			root.Anchored = false
			pcall(function()
				root:SetNetworkOwner(nil)
			end)
		end
	end)
	return true
end

-- Dönerek ilerleme (iki kılıçlı boss): cyclone -> soluklanma -> lunge. Ayarlar: Config/Enemies -> whirl
-- Düz çizgide en fazla want stud; duvara / molozun dibine / katın kenarına gelmeden durur.
local function clearLength(st, dir: Vector3, want: number): number
	refreshGroundFilter()
	local pos = st.root.Position
	local floorY = pos.Y - st.rootY
	local side = dir:Cross(Vector3.yAxis) * 2
	local len = want
	local hit = Workspace:Spherecast(Vector3.new(pos.X, floorY + 4.2, pos.Z), 2.5, dir * (want + 2), groundParams)
	if hit then
		len = math.min(len, hit.Distance - 1.5)
	end
	for s = 1, math.floor(want) + 3 do
		if s - 3 > len then
			break
		end
		for _, off in { Vector3.zero, side, -side } do
			local p = pos + dir * s + off
			local g = groundAt(p.X, p.Z, floorY + 6)
			if not g or math.abs(g.Y - floorY) > 1.5 then
				return math.max(0, math.min(len, s - 3))
			end
		end
	end
	return math.max(0, len)
end

-- Bir dönüş: yayınla, yol boyunca hasarı kontrol et, sonunda kökü yeni yere koy (bitene kadar bekler)
local function spin(st, S, dir: Vector3, len: number, pause: number)
	local root = st.root
	local W = st.def.whirl
	local from = CFrame.lookAt(root.Position, root.Position + dir)
	local to = from.Position + dir * len
	local time = S.time * math.max(len / S.length, 0.45)
	root.CFrame = from
	Remotes.Event("EnemyWhirl"):FireAllClients(st.model, from, to, { windup = S.windup, time = time, spins = math.max(1, math.round(S.spins * time / S.time)), radius = W.radius, pause = pause })
	task.wait(S.windup)
	local t0 = os.clock()
	local hitBy = {}
	local placed = false
	while not st.dead and root.Parent do
		-- gecikme telafisi: oyuncunun konumu server'a geç gelir, boss'un da o anki yerine bakılır
		local e = os.clock() - t0
		if e >= time and not placed then
			placed = true
			root.CFrame = from + dir * len
		end
		local t = (e - Config.HitLagComp) / time
		if t >= 0 then
			local at = from.Position + dir * len * math.min(t, 1)
			for _, p in Players:GetPlayers() do
				local char = p.Character
				local hum = char and char:FindFirstChildOfClass("Humanoid")
				local r = char and char:FindFirstChild("HumanoidRootPart")
				if hum and r and hum.Health > 0 and not hitBy[p] then
					local d = flat(r.Position - at)
					if d.Magnitude <= W.radius and math.abs(r.Position.Y - (at.Y - st.rootY)) < 8 then
						hitBy[p] = true
						CombatState.Damage(char, S.damage, st.model)
						Remotes.Event("SwordHit"):FireAllClients(char, S.damage, r.Position + Vector3.new(0, 0.8, 0), nil)
						if S.knock then
							Remotes.Event("EnemyKnock"):FireClient(p, dir)
						end
					end
				end
			end
		end
		if t >= 1 then
			break
		end
		RunService.Heartbeat:Wait()
	end
end

-- Duvarların etrafından yürü (boss). Yol arada bir yeniden hesaplanır; bulunamazsa düz yürür.
local function walkTo(st, goal: Vector3)
	if not st.def.pathfind then
		st.hum:MoveTo(goal)
		return
	end
	local now = os.clock()
	if not st.pathBusy and now >= (st.nextPath or 0) then
		st.pathBusy = true
		st.nextPath = now + 0.6
		task.spawn(function()
			-- önce duvarlardan uzak yol; yoksa dar geçitlerden geçen
			local found
			for _, radius in { 3.5, 2.3 } do
				local path = PathfindingService:CreatePath({ AgentRadius = radius, AgentHeight = 10, AgentCanJump = false })
				local ok = pcall(function()
					path:ComputeAsync(st.root.Position - Vector3.new(0, st.rootY - 1, 0), goal)
				end)
				if ok and path.Status == Enum.PathStatus.Success then
					found = path:GetWaypoints()
					break
				end
			end
			st.path = found
			st.pathI = 2
			st.pathBusy = false
		end)
	end
	local wp = st.path
	while wp and wp[st.pathI] and flat(wp[st.pathI].Position - st.root.Position).Magnitude < 3 do
		st.pathI += 1
	end
	st.hum:MoveTo(if wp and wp[st.pathI] then wp[st.pathI].Position else goal)
end

-- Hedefe doğru yön, uzaklık ve o yöndeki boş yol (en fazla want)
local function aimAt(st, target: Model, want: number)
	local troot = target:FindFirstChild("HumanoidRootPart")
	local to = troot and flat(troot.Position - st.root.Position)
	if not to or to.Magnitude < 0.1 then
		return nil, 0, 0
	end
	return to.Unit, to.Magnitude, clearLength(st, to.Unit, want)
end

local function release(st)
	if st.root.Parent then
		st.root.Anchored = false
		pcall(function()
			st.root:SetNetworkOwner(nil)
		end)
	end
end

local function hold(st)
	local root = st.root
	st.hum:MoveTo(root.Position)
	root.AssemblyLinearVelocity = Vector3.zero
	root.Anchored = true
	-- vurulunca / iterken eğrilmiş olabilir: ayaklar tam yere
	local g = groundAt(root.Position.X, root.Position.Z, root.Position.Y)
	if g and math.abs(root.Position.Y - st.rootY - g.Y) < 3 then
		root.CFrame = CFrame.new(g + Vector3.new(0, st.rootY + 0.05, 0)) * root.CFrame.Rotation
	end
end

-- Atılma: boyu oyuncuya yetecek kadar. Yetmiyorsa (duvar / çok uzak) önce koşup yaklaşır. Döner: yapıldı mı
local function lunge(st, target: Model): boolean
	local S = st.def.whirl.lunge
	local function valid()
		local hum = target.Parent and target:FindFirstChildOfClass("Humanoid")
		return not st.dead and st.root.Parent and hum and hum.Health > 0 and not openingChest(target) and not offFloor(st, target)
			and flat(target:GetPivot().Position - st.home).Magnitude <= st.def.leash + 5
	end
	local t0 = os.clock()
	local running = false
	while valid() do
		local dir, d = aimAt(st, target, 0)
		if not dir then
			return false
		end
		local len = clearLength(st, dir, math.clamp(d + S.overshoot, S.minLength, S.maxLength))
		if len >= 6 and len + st.def.whirl.radius * 0.5 >= d then
			if running then
				hold(st)
			end
			CombatState.Mark(st.model, 8)
			spin(st, S, dir, len, 0)
			return true
		end
		if d <= st.def.slash.range or os.clock() - t0 > S.chase then
			return false -- dibinde ama yer yok: savuruş yapar
		end
		if not running then
			running = true
			release(st)
			st.hum.WalkSpeed = st.def.chaseSpeed * 1.3
		end
		walkTo(st, target:GetPivot().Position)
		task.wait(0.1)
	end
	return false
end

local function whirl(st, target: Model, dir: Vector3, len: number)
	local W = st.def.whirl
	st.leaping = true
	setState(st, "attack", 0)
	hold(st)
	CombatState.Mark(st.model, 12)
	task.spawn(function()
		local pause = W.pauseMin + math.random() * (W.pauseMax - W.pauseMin)
		spin(st, W.cyclone, dir, len, pause)
		task.wait(pause)
		local did = not st.dead and lunge(st, target)
		if did then
			task.wait(W.recover)
		end
		if st.dead or not st.root.Parent then
			return
		end
		st.leaping = false
		st.lastAttack = if did then os.clock() else 0
		release(st)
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
		if now < a.moveUntil and to.Magnitude > (st.def.standoff or 3) then
			st.hum:MoveTo(r.Position + flat(r.CFrame.LookVector) * 2)
		elseif now < a.moveUntil and st.def.slash and to.Magnitude < st.def.standoff * 0.75 then
			-- oyuncunun üstündeyse geri çekil (arkasında aynı katta zemin varsa)
			local back = r.Position - flat(r.CFrame.LookVector).Unit * 4
			local g = groundAt(back.X, back.Z, r.Position.Y)
			st.hum:MoveTo(if g and math.abs(g.Y - (r.Position.Y - st.rootY)) < 1.5 then back else r.Position)
		else
			st.hum:MoveTo(r.Position)
		end
	end
end

local function think(st, now: number)
	local def, hum, root = st.def, st.hum, st.root
	if hum.Health <= 0 or not root.Parent or st.leaping then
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
		walkTo(st, st.home)
		if fromHome < 4 then
			hum.Health = hum.MaxHealth
			st.damageBy = {} -- canı doldu: hasar payları da sıfırlanır
			setState(st, "look", 1 + math.random() * 1.5)
		elseif st.stuck > 4 then
			-- hiç ilerleyemiyorsa evine ışınla (kimse görmeden olur genelde)
			root.CFrame = CFrame.new(st.home + Vector3.new(0, st.rootY + 0.05, 0))
			st.stuck = 0
		end
		return
	end

	-- hedef
	local target = st.target
	if target then
		local thum = target:FindFirstChildOfClass("Humanoid")
		local troot = target:FindFirstChild("HumanoidRootPart")
		if not target.Parent or not thum or thum.Health <= 0 or not troot or openingChest(target) or offFloor(st, target) or (troot.Position - pos).Magnitude > def.loseRange or inWater(troot.Position) or (def.keepInLeash and flat(troot.Position - st.home).Magnitude > def.leash + 5) then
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
		local ready = now - st.lastAttack >= def.attackCooldown
		local L = def.leap
		local wantLeap = false
		if L and ready and now >= st.nextLeap then
			local far = d >= L.minRange and d <= L.maxRange
			local near = d <= def.attackRange and st.attacks % L.everyNth == L.everyNth - 1
			local head = target:FindFirstChild("Head")
			wantLeap = (far or near) and head ~= nil and canSee(st, target, head)
		end
		if wantLeap and leap(st, target) then
			st.attacks += 1
		elseif def.whirl then
			local head = target:FindFirstChild("Head")
			local sees = head ~= nil and canSee(st, target, head)
			local near = d <= def.slash.range
			if ready and sees and d <= def.attackRange then
				local dir, dist, len = aimAt(st, target, def.whirl.cyclone.length)
				-- dönmeye yer var mı: yol yeterince uzun ya da en azından oyuncuya yetiyor
				local open = dir ~= nil and (len >= def.whirl.minLength or (not near and len >= dist - 3))
				st.row = st.row or 0
				if dir and near and not open and st.row >= (st.rowMax or 1) then
					-- oyuncunun arkası duvar: şerit yine üstünden geçecek kadar yana çevrilir, en açık yön seçilir
					for _, deg in { 25, -25, 50, -50, 75, -75, 90, -90 } do
						if dist * math.abs(math.sin(math.rad(deg))) <= def.whirl.radius - 2 then
							local d2 = (CFrame.Angles(0, math.rad(deg), 0) * dir).Unit
							local l2 = clearLength(st, d2, def.whirl.cyclone.length)
							if l2 >= def.whirl.minLength and (not open or l2 > len + 3) then
								dir, len, open = d2, l2, true
							end
						end
					end
				end
				if near and (not open or st.row < (st.rowMax or 1)) then
					st.attacks += 1
					st.row += 1
					slash(st, target)
					return
				elseif open then
					st.attacks += 1
					st.row = 0
					st.rowMax = math.random(1, def.slash.maxRow)
					whirl(st, target, dir, len)
					return
				end
			end
			if sees and d <= def.standoff + 3 then
				st.standing = true
				hum:MoveTo(pos)
				face(st, tpos)
			elseif sees then
				walkTo(st, tpos - flat(tpos - pos).Unit * def.standoff)
			else
				walkTo(st, tpos) -- köşenin arkasında: görene kadar dolan
			end
		elseif d <= def.attackRange and ready then
			st.attacks += 1
			attack(st, target)
		elseif d <= def.attackRange - 1.5 then
			-- yakında bekliyor (bekleme süresi): kasıtlı duruyor, "takıldı" sayılmasın (zıplamasın)
			st.standing = true
			hum:MoveTo(pos)
			face(st, tpos)
		else
			walkTo(st, tpos - flat(tpos - pos).Unit * ((def.standoff or 3) - 0.5))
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
				local left = (slot.readyAt or 0) - os.clock()
				if left > 0 then
					task.delay(left, spawnEnemy, island, zone, slot)
				else
					spawnEnemy(island, zone, slot)
				end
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
