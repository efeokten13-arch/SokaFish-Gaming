--!nonstrict
-- Kemikli (skinned mesh, Meshy / Mixamo iskeleti) düşmanların pozları. EnemyAnimator kullanır.
--   * Koşma: FBX'ten çıkarılan kareler (shared/EnemyAnims). Yürüme = duruş ile koşmanın karışımı.
--   * Duruş, kılıç kaldırma, yere çakma ve ölüm pozları aşağıda YÖN olarak yazılı (POSES).
-- Uzay: mesh'in kendi uzayı. +Y yukarı, -Z ön, +X sağ. Boylar model boyuna oranlı.
-- Kılıç: HumanoidRootPart.SwordGrip (Motor6D) her karede sağ el kemiğine taşınır; iki kılıçlılarda SwordGrip2 sol ele.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EnemyAnims = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("EnemyAnims")

local SkinnedRig = {}
SkinnedRig.__index = SkinnedRig

local V = Vector3.new

-- lean = gövde öne eğimi (derece), twist = gövde dönüşü, hips = kalça eğimi
-- kol yönleri gövdeye göre, bacak yönleri dünyaya göre. blade = namlu yönü, edge = keskin ağız yönü (gövdeye göre)
-- hipY verilmezse ayaklar otomatik yere oturur
local POSES = {
	Idle = {
		lean = 10, head = -6,
		RightArm = V(0.3, -0.95, -0.05), RightForeArm = V(0.12, -0.75, -0.65),
		LeftArm = V(-0.32, -0.95, 0.08), LeftForeArm = V(-0.2, -0.93, -0.3),
		LeftUpLeg = V(-0.2, -0.95, -0.2), LeftLeg = V(-0.06, -0.96, 0.25),
		RightUpLeg = V(0.22, -0.96, 0.02), RightLeg = V(0.08, -0.95, 0.3),
		blade = V(-0.05, 0.25, -1), edge = V(0, -1, -0.25),
	},
	Raised = {
		lean = -14, twist = -14, head = 12,
		RightArm = V(0.38, 0.9, 0.05), RightForeArm = V(-0.12, 0.85, 0.5),
		LeftArm = V(-0.55, -0.1, -0.85), LeftForeArm = V(-0.1, 0.35, -0.95),
		LeftUpLeg = V(-0.2, -0.85, -0.45), LeftLeg = V(-0.05, -0.97, 0.2),
		RightUpLeg = V(0.25, -0.95, 0.15), RightLeg = V(0.1, -0.85, 0.5),
		blade = V(-0.1, 0.6, 0.8), edge = V(0, 0.8, -0.6),
	},
	Slammed = {
		lean = 42, twist = 12, head = -22,
		RightArm = V(0.08, -0.15, -1), RightForeArm = V(-0.12, -0.3, -0.95),
		LeftArm = V(-0.6, -0.5, 0.6), LeftForeArm = V(-0.45, -0.6, 0.65),
		LeftUpLeg = V(-0.2, -0.65, -0.75), LeftLeg = V(-0.05, -1, 0.12),
		RightUpLeg = V(0.2, -0.9, 0.35), RightLeg = V(0.08, -0.6, 0.8),
		blade = V(-0.05, 0.05, -1), edge = V(0, -1, -0.05),
	},
	-- ölüm: önce dizlerinin üstüne çöker, sonra yüzüstü yığılır
	Kneel = {
		lean = 28, twist = 8, head = 30, hipY = 0.27,
		RightArm = V(0.35, -0.95, 0), RightForeArm = V(0.2, -0.95, -0.2),
		LeftArm = V(-0.35, -0.95, 0.1), LeftForeArm = V(-0.25, -0.95, -0.1),
		LeftUpLeg = V(-0.2, -0.9, -0.35), LeftLeg = V(-0.05, -0.12, 1),
		RightUpLeg = V(0.22, -0.95, -0.2), RightLeg = V(0.08, -0.1, 1),
		blade = V(0, 0, -1), edge = V(0, -1, 0),
	},
	Dead = {
		hips = 84, lean = 4, twist = 10, head = 4, hipY = 0.075,
		RightArm = V(0.85, 0.5, -0.1), RightForeArm = V(0.2, 0.98, -0.05),
		LeftArm = V(-0.95, -0.2, -0.1), LeftForeArm = V(-0.6, 0.8, -0.05),
		LeftUpLeg = V(-0.3, 0, 1), LeftLeg = V(-0.12, -0.02, 1),
		RightUpLeg = V(0.42, 0.02, 0.9), RightLeg = V(-0.25, -0.02, 1),
		blade = V(0, 1, 0), edge = V(0, 0, -1),
	},
}

-- boss sıçraması
POSES.Crouch = {
	lean = 34, head = -24,
	RightArm = V(0.6, -0.6, 0.55), RightForeArm = V(0.4, -0.7, 0.5),
	LeftArm = V(-0.6, -0.6, 0.55), LeftForeArm = V(-0.4, -0.75, 0.4),
	LeftUpLeg = V(-0.4, -0.45, -0.8), LeftLeg = V(0.02, -0.8, 0.6),
	RightUpLeg = V(0.4, -0.45, -0.8), RightLeg = V(-0.02, -0.8, 0.6),
	blade = V(0.2, -0.2, 1), edge = V(0, -1, -0.2),
}
POSES.Air = {
	lean = -10, head = 16, hipY = 0.42,
	RightArm = V(0.5, 0.85, -0.1), RightForeArm = V(0.05, 0.95, 0.3),
	LeftArm = V(-0.6, 0.8, -0.1), LeftForeArm = V(-0.1, 0.95, -0.2),
	LeftUpLeg = V(-0.3, -0.5, -0.8), LeftLeg = V(-0.05, -0.8, 0.6),
	RightUpLeg = V(0.3, -0.85, -0.3), RightLeg = V(0.05, -0.5, 0.85),
	blade = V(-0.1, 0.7, 0.7), edge = V(0, 0.7, -0.7),
}
POSES.Land = {
	lean = 46, head = -30,
	RightArm = V(0.3, -0.35, -0.9), RightForeArm = V(0.05, -0.5, -0.85),
	LeftArm = V(-0.55, -0.5, -0.65), LeftForeArm = V(-0.2, -0.75, -0.6),
	LeftUpLeg = V(-0.5, -0.4, -0.75), LeftLeg = V(0.02, -0.85, 0.5),
	RightUpLeg = V(0.5, -0.4, -0.75), RightLeg = V(-0.02, -0.85, 0.5),
	blade = V(0, 0.1, -1), edge = V(0, -1, -0.1),
}

-- iki kılıçlı boss: kurulma, kollar açık dönüş, dönüş sonrası soluklanma.
-- blade2 / edge2 = sol eldeki kılıç (verilmezse sağdakinin aynası)
POSES.SpinWind = {
	lean = 22, twist = -38, head = -10,
	RightArm = V(0.8, -0.35, 0.5), RightForeArm = V(0.75, -0.1, 0.65),
	LeftArm = V(-0.35, -0.3, -0.9), LeftForeArm = V(0.6, -0.1, -0.8),
	LeftUpLeg = V(-0.4, -0.7, -0.6), LeftLeg = V(-0.05, -0.9, 0.4),
	RightUpLeg = V(0.42, -0.8, 0.2), RightLeg = V(0.1, -0.85, 0.5),
	blade = V(0.7, 0.15, 0.7), edge = V(0.7, 0, -0.7),
	blade2 = V(0.95, 0.15, -0.3), edge2 = V(-0.3, 0, -0.95),
}
POSES.Spin = {
	lean = 0, head = -4, -- kılıçlar aşağı eğik: oyuncu boyunda süpürsün, uçlar dönüşün gerisinde
	RightArm = V(0.75, -0.65, -0.1), RightForeArm = V(0.82, -0.55, -0.1),
	LeftArm = V(-0.75, -0.65, 0.1), LeftForeArm = V(-0.82, -0.55, 0.1),
	LeftUpLeg = V(-0.28, -0.9, -0.35), LeftLeg = V(-0.05, -0.92, 0.35),
	RightUpLeg = V(0.28, -0.95, 0.1), RightLeg = V(0.05, -0.85, 0.5),
	blade = V(0.78, -0.4, 0.48), edge = V(0, 0, -1),
	blade2 = V(-0.78, -0.4, -0.48), edge2 = V(0, 0, 1),
}
-- iki savuruş: sağ kılıç sağ üstten sol alta, sonra sol kılıç sol üstten sağ alta (twist +: sola döner)
POSES.SlashWind = {
	lean = 4, twist = -42, head = 0,
	RightArm = V(0.75, 0.55, 0.35), RightForeArm = V(0.35, 0.85, 0.35),
	LeftArm = V(-0.35, -0.5, -0.8), LeftForeArm = V(0.45, -0.05, -0.9),
	LeftUpLeg = V(-0.25, -0.85, -0.45), LeftLeg = V(-0.05, -0.95, 0.25),
	RightUpLeg = V(0.3, -0.92, 0.2), RightLeg = V(0.1, -0.85, 0.5),
	blade = V(0.35, 0.75, 0.55), edge = V(-0.2, 0.5, -0.85),
	blade2 = V(0.6, 0.35, -0.7), edge2 = V(-0.6, 0, -0.8),
}
POSES.SlashRight = {
	lean = 34, twist = 44, head = -14,
	RightArm = V(0.15, -0.45, -0.9), RightForeArm = V(-0.3, -0.5, -0.8),
	LeftArm = V(-0.8, -0.3, 0.5), LeftForeArm = V(-0.6, 0.1, 0.75),
	LeftUpLeg = V(-0.25, -0.7, -0.7), LeftLeg = V(-0.05, -0.98, 0.15),
	RightUpLeg = V(0.25, -0.88, 0.4), RightLeg = V(0.1, -0.65, 0.75),
	blade = V(-0.5, -0.4, -0.75), edge = V(-0.8, -0.2, 0.5),
	blade2 = V(-0.4, 0.4, 0.8), edge2 = V(-0.7, 0.5, -0.5),
}
POSES.SlashWind2 = {
	lean = 8, twist = 42, head = -2,
	RightArm = V(0.35, -0.6, -0.7), RightForeArm = V(-0.4, -0.2, -0.9),
	LeftArm = V(-0.75, 0.55, 0.35), LeftForeArm = V(-0.35, 0.85, 0.35),
	LeftUpLeg = V(-0.28, -0.85, -0.5), LeftLeg = V(-0.05, -0.95, 0.25),
	RightUpLeg = V(0.28, -0.92, 0.25), RightLeg = V(0.1, -0.8, 0.55),
	blade = V(-0.6, 0.1, -0.8), edge = V(0.6, -0.4, -0.6),
	blade2 = V(-0.35, 0.75, 0.55), edge2 = V(0.2, 0.5, -0.85),
}
POSES.SlashLeft = {
	lean = 34, twist = -44, head = -14,
	RightArm = V(0.8, -0.35, 0.45), RightForeArm = V(0.65, -0.3, 0.65),
	LeftArm = V(-0.15, -0.45, -0.9), LeftForeArm = V(0.3, -0.5, -0.8),
	LeftUpLeg = V(-0.25, -0.88, 0.1), LeftLeg = V(-0.08, -0.75, 0.6),
	RightUpLeg = V(0.28, -0.7, -0.65), RightLeg = V(0.05, -0.98, 0.15),
	blade = V(0.5, -0.1, 0.85), edge = V(0.5, -0.8, 0.2),
	blade2 = V(0.5, -0.4, -0.75), edge2 = V(0.8, -0.2, 0.5),
}
POSES.Dizzy = {
	lean = 44, head = 14,
	RightArm = V(0.4, -0.88, -0.35), RightForeArm = V(0.15, -0.95, -0.35),
	LeftArm = V(-0.4, -0.88, -0.35), LeftForeArm = V(-0.15, -0.95, -0.35),
	LeftUpLeg = V(-0.32, -0.75, -0.6), LeftLeg = V(-0.02, -0.88, 0.48),
	RightUpLeg = V(0.34, -0.8, -0.45), RightLeg = V(0.02, -0.86, 0.5),
	blade = V(0.35, -0.2, -0.95), edge = V(0, -1, 0.2),
}

-- gövdesi geniş olanlar için farklar (RunAnim adına göre)
local OVERRIDES = {
	DreadhookRun = {
		Idle = {
			lean = 6,
			RightArm = V(0.62, -0.8, -0.05), RightForeArm = V(0.3, -0.75, -0.6),
			LeftArm = V(-0.65, -0.78, 0), LeftForeArm = V(-0.3, -0.75, -0.6),
			LeftUpLeg = V(-0.22, -0.97, -0.05), LeftLeg = V(-0.04, -1, 0.04),
		},
		Kneel = { hipY = 0.24 },
		Dead = { hipY = 0.13 },
	},
	WraithRun = {
		Idle = {
			lean = 14,
			RightArm = V(0.5, -0.85, 0), RightForeArm = V(0.4, -0.75, -0.5),
			LeftArm = V(-0.5, -0.85, 0), LeftForeArm = V(-0.4, -0.75, -0.5),
			LeftUpLeg = V(-0.28, -0.9, -0.3), LeftLeg = V(-0.04, -0.94, 0.3),
			RightUpLeg = V(0.28, -0.94, 0), RightLeg = V(0.06, -0.94, 0.3),
			blade = V(0.4, -0.1, -0.9), edge = V(0, -1, 0.1),
		},
	},
}

local TORSO = { LeftArm = true, RightArm = true, LeftForeArm = true, RightForeArm = true }

local function short(name: string): string
	return (name:gsub("^mixamorig:", ""))
end

local function rotBetween(a: Vector3, b: Vector3): CFrame
	a, b = a.Unit, b.Unit
	local axis = a:Cross(b)
	if axis.Magnitude < 1e-4 then
		return if a:Dot(b) > 0 then CFrame.identity else CFrame.Angles(math.pi, 0, 0)
	end
	return CFrame.fromAxisAngle(axis.Unit, math.acos(math.clamp(a:Dot(b), -1, 1)))
end

-- iskelet verisi + hazır pozlar: aynı mesh için bir kez hesaplanır
local cache = {}

local function buildPose(sk, p)
	local d, world, out = {}, {}, {}
	for i, name in sk.names do
		local par = sk.parent[i]
		local dp = if par then d[par] else CFrame.identity
		local w0 = sk.world[i].Rotation
		local di = dp
		if name == "Hips" then
			di = CFrame.Angles(-math.rad(p.hips or 0), 0, 0)
		elseif name == "Spine" or name == "Spine1" or name == "Spine2" then
			di = dp * CFrame.Angles(-math.rad((p.lean or 0) / 3), math.rad((p.twist or 0) / 3), 0)
		elseif name == "Head" then
			di = dp * CFrame.Angles(-math.rad(p.head or 0), 0, 0)
		elseif p[name] then
			local ref = if TORSO[name] then d[sk.index.Spine2] else CFrame.identity
			di = ref * rotBetween(w0.YVector, p[name])
		elseif (name == "LeftFoot" or name == "RightFoot") and not p.hipY then
			di = CFrame.identity -- tabanlar yere düz
		end
		d[i] = di
		local w = di * w0
		local pos = if par then (world[par] * sk.rest[i].Position) else sk.rest[i].Position
		world[i] = CFrame.new(pos) * w
		out[i] = sk.rest[i].Rotation:Inverse() * (if par then world[par].Rotation:Inverse() else CFrame.identity) * w
	end
	-- kalça yüksekliği
	local dy
	if p.hipY then
		dy = (sk.floor + p.hipY * sk.height) - sk.rest[1].Position.Y
	else
		local low, low0 = math.huge, math.huge
		for _, n in { "LeftToeBase", "RightToeBase" } do
			low = math.min(low, world[sk.index[n]].Position.Y)
			low0 = math.min(low0, sk.world[sk.index[n]].Position.Y)
		end
		dy = low0 - low
	end
	out[1] = CFrame.new(sk.rest[1].Rotation:Inverse() * V(0, dy, 0)) * out[1]
	-- kılıcın ele göre duruşu (+Y namlu, -Z ağız)
	local torso = d[sk.index.Spine2]
	local function grip(handName, blade, edge)
		local y = (torso * blade).Unit
		local z = -(torso * edge)
		z = (z - y * z:Dot(y)).Unit
		local hand = world[sk.index[handName]]
		return CFrame.new(0, sk.height * 0.05, 0) * (hand.Rotation:Inverse() * CFrame.fromMatrix(Vector3.zero, y:Cross(z), y, z))
	end
	out.grip = grip("RightHand", p.blade, p.edge)
	out.grip2 = grip("LeftHand", p.blade2 or p.blade * V(-1, 1, 1), p.edge2 or p.edge * V(-1, 1, 1))
	return out
end

local function skeleton(mesh: MeshPart, animName: string)
	local key = mesh.MeshId .. animName .. math.round(mesh.Size.Y * 100)
	if cache[key] then
		return cache[key]
	end
	local anim = require(EnemyAnims:WaitForChild(animName))
	local byName = {}
	for _, b in mesh:GetDescendants() do
		if b:IsA("Bone") then
			byName[short(b.Name)] = b
		end
	end
	local sk = { names = anim.bones, index = {}, parent = {}, rest = {}, world = {}, height = mesh.Size.Y, floor = -mesh.Size.Y / 2, poses = {}, run = {}, duration = anim.duration }
	for i, name in anim.bones do
		local b = byName[name]
		if not b then
			return nil -- kemikler henüz gelmedi
		end
		sk.index[name] = i
		sk.parent[i] = if b.Parent:IsA("Bone") then sk.index[short(b.Parent.Name)] else nil
		sk.rest[i] = b.CFrame
		sk.world[i] = if sk.parent[i] then sk.world[sk.parent[i]] * b.CFrame else b.CFrame
	end
	local over = OVERRIDES[animName] or {}
	for name, p in POSES do
		if over[name] then
			p = table.clone(p)
			for k, v in over[name] do
				p[k] = v
			end
		end
		sk.poses[name] = buildPose(sk, p)
	end
	local hipInv = sk.rest[1].Rotation:Inverse()
	for f, q in anim.frames do
		local fr = {}
		for i = 1, #anim.bones do
			local o = (i - 1) * 4
			fr[i] = CFrame.new(0, 0, 0, q[o + 1], q[o + 2], q[o + 3], q[o + 4])
		end
		fr[1] = CFrame.new(hipInv * V(0, anim.bob[f] * sk.height, 0)) * fr[1]
		sk.run[f] = fr
	end
	-- el zincirleri (kılıçlar için)
	local function chainTo(name)
		local chain, i = {}, sk.index[name]
		while i do
			table.insert(chain, 1, i)
			i = sk.parent[i]
		end
		return chain
	end
	sk.chain, sk.chain2 = chainTo("RightHand"), chainTo("LeftHand")
	cache[key] = sk
	return sk
end

function SkinnedRig.new(model: Model)
	local mesh = model:WaitForChild("Skin", 5)
	local root = model:WaitForChild("HumanoidRootPart", 5)
	if not mesh or not root then
		return nil
	end
	local sk
	for _ = 1, 50 do
		sk = skeleton(mesh, model:GetAttribute("RunAnim") or "CorsairRun")
		if sk then
			break
		end
		task.wait(0.1)
	end
	if not sk then
		return nil
	end
	local self = setmetatable({ sk = sk, mesh = mesh, root = root, bones = {}, pose = {}, time = math.random() * sk.duration }, SkinnedRig)
	for _, b in mesh:GetDescendants() do
		if b:IsA("Bone") and sk.index[short(b.Name)] then
			self.bones[sk.index[short(b.Name)]] = b
		end
	end
	self.motor = root:WaitForChild("SwordGrip", 5)
	self.motor2 = if model:GetAttribute("SwordId2") then root:WaitForChild("SwordGrip2", 5) else nil
	self.offset = root.CFrame:ToObjectSpace(mesh.CFrame)
	return self
end

-- self.pose = duruş ile koşmanın karışımı (run 0..1)
function SkinnedRig:Locomotion(dt: number, run: number, rate: number)
	local sk, pose = self.sk, self.pose
	self.time = (self.time + dt * rate) % sk.duration
	local idle = sk.poses.Idle
	local n = #sk.run - 1
	local t = self.time / sk.duration * n
	local f = math.min(math.floor(t), n - 1)
	local a, b, k = sk.run[f + 1], sk.run[f + 2], t - f
	for i = 1, #sk.names do
		pose[i] = if run < 0.01 then idle[i] else idle[i]:Lerp(a[i]:Lerp(b[i], k), run)
	end
	pose.grip, pose.grip2 = idle.grip, idle.grip2
end

-- self.pose'u hazır poza doğru karıştır
function SkinnedRig:Blend(name: string, k: number)
	local target, pose = self.sk.poses[name], self.pose
	if k <= 0 then
		return
	end
	for i = 1, #self.sk.names do
		pose[i] = pose[i]:Lerp(target[i], k)
	end
	pose.grip = pose.grip:Lerp(target.grip, k)
	pose.grip2 = pose.grip2:Lerp(target.grip2, k)
end

-- bir kemiği mesh uzayındaki eksenlerde ek olarak döndür (kafa çevirme, nefes, titreme)
function SkinnedRig:Rotate(name: string, rot: CFrame)
	local i = self.sk.index[name]
	local w = self.sk.world[i].Rotation
	self.pose[i] = self.pose[i] * (w:Inverse() * rot * w)
end

function SkinnedRig:Apply()
	local sk, pose = self.sk, self.pose
	for i, b in self.bones do
		b.Transform = pose[i]
	end
	local function hold(m, chain, grip)
		if m and m.Parent then
			local cf = self.offset
			for _, i in chain do
				cf = cf * sk.rest[i] * pose[i]
			end
			m.Transform = m.C0:Inverse() * cf * grip * m.C1
		end
	end
	hold(self.motor, sk.chain, pose.grip)
	hold(self.motor2, sk.chain2, pose.grip2)
end

return SkinnedRig
