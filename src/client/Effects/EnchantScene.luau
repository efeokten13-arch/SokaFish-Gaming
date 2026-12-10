--!nonstrict
-- Ada 3 enchant sahnesi (client): Workspace.Swamp.EnchantScene
--   * Boşta: büyücü kitabın üstünde büyü yapar, 7 sn'de bir asasını savurur, kitabın sayfası döner.
--     Demirci örse vurur (kıvılcım, gül yaprağı, ses).
--   * Enchant sırasında (EnchantScene.PlaySequence): eşya örsün üstünde süzülür, demirci 3 kez vurur.
--     Şanslı vuruş eşyaya iner (pembe patlama), ıska örsün kenarına "tonk" diye iner (gri toz) ve zincir biter.
-- Karakterler Meshy rig'i (mixamo kemikleri). Animasyon kemiklerin Transform'u ile koddan yapılır.
-- Sahne ModelStreamingMode = Persistent (kemikler client'a ancak böyle gelir).
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SwordModelBuilder = require(Shared:WaitForChild("SwordModelBuilder"))
local RodModelBuilder = require(Shared:WaitForChild("RodModelBuilder"))

local EnchantScene = {}

local UP = Vector3.yAxis
local SPARKLE = "rbxasset://textures/particles/sparkles_main.dds"
local HIT_SOUND = "rbxassetid://9113445305"

local scene, fx
local wiz, smith
local swirl, page, pageHinge
local sparkPt, hitSound, sparks, petals, flash
local dust: ParticleEmitter? = nil
local seq = nil -- aktif enchant sahnesi

-- ---------- kemik yardımcıları ----------
local function bones(m)
	local t = {}
	for _, b in m:GetDescendants() do
		if b:IsA("Bone") then
			t[(b.Name:gsub("mixamorig:", ""))] = b
		end
	end
	return t
end

local function rotTo(a: Vector3, b: Vector3): CFrame
	local ax = a:Cross(b)
	local m = ax.Magnitude
	if m < 1e-5 then
		return CFrame.identity
	end
	return CFrame.fromAxisAngle(ax / m, math.acos(math.clamp(a:Dot(b), -1, 1)))
end

local function rot(cf: CFrame): CFrame
	return cf - cf.Position
end

local function rig(model)
	local b = bones(model)
	for _, x in b do
		x.Transform = CFrame.identity
	end
	local r = { b = b, rest = {}, restDir = {} }
	for n, x in b do
		r.rest[n] = rot(x.WorldCFrame)
	end
	local f = b.headfront.WorldPosition - b.Head.WorldPosition
	f = Vector3.new(f.X, 0, f.Z).Unit
	r.f, r.r = f, f:Cross(UP)
	for _, side in { "Left", "Right" } do
		r.restDir[side .. "Arm"] = (b[side .. "ForeArm"].WorldPosition - b[side .. "Arm"].WorldPosition).Unit
		r.restDir[side .. "ForeArm"] = (b[side .. "Hand"].WorldPosition - b[side .. "ForeArm"].WorldPosition).Unit
	end
	r.restUp = (b.Neck.WorldPosition - b.Spine.WorldPosition).Unit
	return r
end

-- Kolu dünya yönlerine çevir: üst kol dU'ya, ön kol dL'ye baksın
local function aim(r, side: string, dU: Vector3, dL: Vector3, parentR: CFrame?)
	parentR = parentR or CFrame.identity
	local b = r.b
	local rr = parentR * r.rest[side .. "Arm"]
	local RU = rotTo(parentR * r.restDir[side .. "Arm"], dU.Unit)
	b[side .. "Arm"].Transform = rr:Inverse() * RU * rr
	local rf = RU * parentR * r.rest[side .. "ForeArm"]
	local RL = rotTo(RU * parentR * r.restDir[side .. "ForeArm"], dL.Unit)
	b[side .. "ForeArm"].Transform = rf:Inverse() * RL * rf
end

local function lean(r, target: Vector3): CFrame
	local R = rotTo(r.restUp, target.Unit)
	local rr = r.rest.Spine
	r.b.Spine.Transform = rr:Inverse() * R * rr
	return R
end

local function ease(t: number): number
	return t * t * (3 - 2 * t)
end

local function playHit(speed: number, volume: number)
	if not hitSound then
		return
	end
	local s = hitSound:Clone()
	s.PlaybackSpeed = speed
	s.Volume = volume
	s.Parent = hitSound.Parent
	s:Play()
	task.delay(0.6, function()
		s:Destroy()
	end)
end

-- ---------- demirci pozu ----------
-- k: 1 = çekiç havada, 0 = vuruş anı. miss = örsün kenarına (yana) iner
local function smithPose(k: number, leanAmt: number, miss: boolean?)
	local f, r = smith.f, smith.r
	local raiseU, raiseL = UP * 0.8 + f * 0.15 + r * 0.35, UP * 0.45 - f * 0.7 + r * 0.1
	local hitU, hitL = f * 0.7 - UP * 0.6 + r * 0.2, f * 0.3 - UP * 0.95
	if miss then
		hitU, hitL = f * 0.5 - UP * 0.65 + r * 0.75, f * 0.15 - UP * 0.9 + r * 0.45
	end
	local R = lean(smith, UP + f * leanAmt)
	aim(smith, "Right", hitU:Lerp(raiseU, k), hitL:Lerp(raiseL, k), R)
	aim(smith, "Left", -UP * 0.85 + f * 0.4 - r * 0.25, f * 0.85 - UP * 0.35 + r * 0.15, R)
end

-- Boşta: sürekli örse vurma döngüsü
local PERIOD = 1.35
local lastPhase = 0
local function idleSmith(clock: number, dt: number)
	local p = (clock % PERIOD) / PERIOD
	local k, leanAmt
	if p < 0.55 then
		k = ease(p / 0.55)
		leanAmt = -0.08 * k
	elseif p < 0.66 then
		k = 1 - ((p - 0.55) / 0.11) ^ 2
		leanAmt = 0.18 * (1 - k)
	else
		k = 0.08 * math.sin((p - 0.66) / 0.34 * math.pi)
		leanAmt = 0.18 * (1 - (p - 0.66) / 0.34)
	end
	smithPose(k, leanAmt)
	if lastPhase < 0.66 and p >= 0.66 then
		if sparks then
			sparks:Emit(25)
		end
		if petals then
			petals:Emit(3)
		end
		playHit(1, 0.45)
		if flash then
			flash.Brightness = 5
		end
	end
	lastPhase = p
end

-- Enchant sahnesi: önce eşya örse gelir, sonra her vuruş SEQ_HIT sn
local SEQ_INTRO = 1.2
local SEQ_HIT = 1.45
local function sequenceSmith(dt: number)
	seq.t += dt
	local t = seq.t - SEQ_INTRO
	local n = #seq.hits
	if t < 0 then
		-- bekleme: çekiç yavaşça kalkar
		smithPose(ease(math.clamp(seq.t / SEQ_INTRO, 0, 1)), -0.06)
		return
	end
	local i = math.floor(t / SEQ_HIT) + 1
	if i > n then
		-- vuruşlar bitti: dinlen
		smithPose(0.15, 0.05, false)
		if not seq.finished then
			seq.finished = true
			if seq.onDone then
				task.spawn(seq.onDone)
			end
		end
		return
	end
	local lucky = seq.hits[i]
	local p = (t - (i - 1) * SEQ_HIT) / SEQ_HIT
	local k, leanAmt
	if p < 0.55 then
		k = ease(p / 0.55)
		leanAmt = -0.1 * k
	elseif p < 0.64 then
		k = 1 - ((p - 0.55) / 0.09) ^ 2
		leanAmt = 0.22 * (1 - k)
	else
		k = 0
		leanAmt = 0.22 * (1 - (p - 0.64) / 0.36)
	end
	smithPose(k, leanAmt, not lucky)
	if not seq.done[i] and p >= 0.64 then
		seq.done[i] = true
		if lucky then
			if sparks then
				sparks:Emit(60 + 30 * i)
			end
			if petals then
				petals:Emit(6 * i)
			end
			if flash then
				flash.Brightness = 8 + 3 * i
			end
			playHit(1 + 0.08 * i, 0.8)
			if seq.item then
				-- eşya parlayıp zıplar
				seq.bump = 1
			end
		else
			if dust then
				dust:Emit(40)
			end
			playHit(0.55, 0.6)
		end
		if seq.onHit then
			task.spawn(seq.onHit, i, lucky)
		end
	end
end

-- ---------- eşya örste ----------
local function anvilTop(): Vector3
	return sparkPt and sparkPt.WorldPosition or Vector3.zero
end

local function buildItem(kind: string, itemId: string): Model?
	local ok, model = pcall(function()
		if kind == "Sword" then
			return SwordModelBuilder.Build(itemId)
		end
		return RodModelBuilder.Build(itemId)
	end)
	if not ok or not model then
		return nil
	end
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
		elseif d:IsA("JointInstance") or d:IsA("WeldConstraint") then
			d:Destroy()
		end
	end
	-- yatay yatır: kılıcın namlusu (+Y) ve oltanın ucu (-Z) -X'e baksın, pivot = modelin ortası
	local base = if kind == "Sword" then CFrame.Angles(0, 0, math.rad(90)) else CFrame.Angles(0, math.rad(90), 0)
	model:PivotTo(base)
	local cf = model:GetBoundingBox()
	model.WorldPivot = CFrame.new(cf.Position) * base
	return model
end

local function placeItem(model: Model, baseRot: CFrame, height: number, spin: number)
	local r = smith.r
	local yaw = math.atan2(r.Z, -r.X) -- -X ekseni örsün uzun kenarına (demircinin sağına) dönsün
	model:PivotTo(CFrame.new(anvilTop() + UP * height) * CFrame.Angles(0, yaw + spin, 0) * baseRot)
end

-- result: EnchantService sonucu. onHit(i, şanslı), onDone() çağrılır.
function EnchantScene.PlaySequence(result, onHit, onDone)
	if not smith then
		if onDone then
			task.spawn(onDone)
		end
		return
	end
	if seq and seq.item then
		seq.item:Destroy()
	end
	local item = buildItem(result.kind, result.itemId)
	seq = { t = 0, hits = result.hits, done = {}, onHit = onHit, onDone = onDone, item = item, bump = 0, baseRot = item and rot(item.WorldPivot) }
	if item then
		item.Name = "EnchantItem"
		item.Parent = fx
	end
end

-- Sahne bitti: eşyayı kaldır, demirci boşta döngüye dönsün
function EnchantScene.EndSequence()
	if seq and seq.item then
		seq.item:Destroy()
	end
	seq = nil
end

function EnchantScene.Item(): Model?
	return seq and seq.item
end

function EnchantScene.AnvilTop(): Vector3
	return anvilTop()
end

function EnchantScene.SmithForward(): (Vector3, Vector3)
	if not smith then
		return Vector3.new(-1, 0, 0), Vector3.new(0, 0, -1)
	end
	return smith.f, smith.r
end

function EnchantScene.Ready(): boolean
	return smith ~= nil
end

-- ---------- kurulum ----------
local function ready(m)
	m:WaitForChild("model")
	repeat
		task.wait(0.2)
	until m.model:FindFirstChild("mixamorig:Hips", true)
	task.wait(0.2)
	return m
end

function EnchantScene.Init()
	task.spawn(function()
		local swamp = Workspace:WaitForChild("Swamp", 120)
		scene = swamp and swamp:WaitForChild("EnchantScene", 120)
		if not scene then
			return
		end
		fx = scene:WaitForChild("FX")
		-- eski Studio script'i (bu modülden önceki sürüm) varsa kapat
		local old = fx:FindFirstChild("EnchantFX")
		if old and old:IsA("Script") then
			old.Enabled = false
		end
		wiz = rig(ready(scene:WaitForChild("Wizard")))
		smith = rig(ready(scene:WaitForChild("Blacksmith")))
		swirl = fx:WaitForChild("WizardSwirl")
		pageHinge = fx:WaitForChild("BookPage")
		page = pageHinge:WaitForChild("Page")
		sparkPt = scene:WaitForChild("AnvilBlade"):FindFirstChild("SparkPoint", true)
		hitSound = sparkPt and sparkPt:FindFirstChild("HammerHit")
		sparks = sparkPt and sparkPt:FindFirstChild("Sparks")
		petals = sparkPt and sparkPt:FindFirstChild("Petals")
		flash = sparkPt and sparkPt:FindFirstChildWhichIsA("PointLight")
		if hitSound then
			hitSound.Volume = 0 -- klonlanarak çalınır
		end
		if sparkPt then
			-- ıska tozu
			local d = Instance.new("ParticleEmitter")
			d.Name = "MissDust"
			d.Rate = 0
			d.Color = ColorSequence.new(Color3.fromRGB(150, 145, 140))
			d.LightInfluence = 1
			d.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 1.2) })
			d.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 1) })
			d.Lifetime = NumberRange.new(0.5, 0.9)
			d.Speed = NumberRange.new(3, 6)
			d.SpreadAngle = Vector2.new(80, 80)
			d.Acceleration = Vector3.new(0, -6, 0)
			d.Texture = "rbxasset://textures/particles/smoke_main.dds"
			d.Parent = sparkPt
			dust = d
		end

		local clock = 0
		local wizBurst, pageFx = false, false
		RunService.RenderStepped:Connect(function(dt)
			clock += dt

			-- BÜYÜCÜ: asa ile ara ara büyü savurma, sol el kitabın üzerinde
			do
				local f, r = wiz.f, wiz.r
				local cyc = clock % 7
				local w = 0
				if cyc > 5.6 then
					w = math.sin((cyc - 5.6) / 1.4 * math.pi)
				end
				local R = lean(wiz, UP + r * 0.05 * math.sin(clock * 1.1) + f * (0.06 + 0.08 * w))
				local s = math.sin(clock * 1.8)
				local swing = math.sin(math.clamp((cyc - 5.6) / 1.4, 0, 1) * math.pi * 2)
				aim(wiz, "Right", r * (0.55 - 0.4 * w) + f * (0.5 + 0.4 * w) + UP * (0.25 + 0.08 * s + 0.5 * w), UP * (0.85 - 0.3 * w) + f * (0.3 + 0.7 * w) + r * (0.05 * s + 0.6 * swing * w), R)
				aim(wiz, "Left", f * 0.7 - UP * 0.4 - r * 0.35, f * 0.95 - UP * (0.2 + 0.12 * math.sin(clock * 3.1)) - r * 0.15, R)
				if w > 0.95 and not wizBurst then
					wizBurst = true
					local e = swirl:FindFirstChild("SwirlSparkles")
					if e then
						e:Emit(60)
					end
				end
				if w < 0.1 then
					wizBurst = false
				end
			end

			-- KİTAP: sayfa çevirme
			do
				local cyc = (clock + 1.5) % 3.5
				if cyc < 0.7 then
					local t = ease(cyc / 0.7)
					page.Transparency = 0
					page.CFrame = pageHinge.CFrame * CFrame.Angles(math.rad(t * 180), 0, 0) * CFrame.new(0, 0, -0.4)
					if not pageFx then
						pageFx = true
						local g = page:FindFirstChild("PageSparkle")
						if g then
							g:Emit(10)
						end
					end
				else
					page.Transparency = 1
					pageFx = false
				end
			end

			-- DEMİRCİ
			if seq then
				sequenceSmith(dt)
				if seq and seq.item then
					seq.bump = math.max(0, seq.bump - dt * 3)
					local h = 1.1 + 0.12 * math.sin(clock * 2.5) + 0.35 * seq.bump
					placeItem(seq.item, seq.baseRot, h, math.sin(clock * 0.8) * 0.15)
				end
			else
				idleSmith(clock, dt)
			end
			if flash then
				flash.Brightness = math.max(2, flash.Brightness - dt * 20)
			end
		end)
	end)
end

return EnchantScene
