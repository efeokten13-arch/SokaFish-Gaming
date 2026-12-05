--!nonstrict
-- Kılıç 3D modelini Part'lardan kodla üretir. Görünüm: Config/Swords.luau -> Defs[id].look
--
-- Kılıç yerel ekseni: +Y = namlu yönü (yukarı), -Z = keskin ağız, +Z = sırt, X = kalınlık.
-- Orijin = siper (guard) hizası. Kabza aşağıda (-Y).
-- Handle (görünmez, PrimaryPart) kabzanın ortasında: ele kaynak bu parçaya yapılır.
-- Handle içinde "TrailBase" / "TrailTip" attachment'ları: savururken iz (Trail) bunlara bağlı.
--
-- Kullanım: local sword = SwordModelBuilder.Build("SteelCutlass")
-- Önce ReplicatedStorage.Assets.Swords.<id> 3D modeli aranır (Handle + TrailBase/TrailTip).
-- Bulunamazsa aşağıdaki Part kılıcı çizilir.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = script.Parent
local Swords = require(Shared:WaitForChild("Config"):WaitForChild("Swords"))

local SwordModelBuilder = {}

local GRIP_LEN = 0.62
local HANDLE_Y = -GRIP_LEN / 2 - 0.04

local function mat(name: string?): Enum.Material
	if name and Enum.Material[name] then
		return Enum.Material[name]
	end
	return Enum.Material.SmoothPlastic
end

local function prepare(model: Model)
	local handle = model.PrimaryPart
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = false
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.Massless = true
			if d ~= handle then
				local w = Instance.new("WeldConstraint")
				w.Part0 = handle
				w.Part1 = d
				w.Parent = d
			end
		end
	end
end

local function template(id: string): Model?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local folder = assets and assets:FindFirstChild("Swords")
	local t = folder and folder:FindFirstChild(id)
	if t and t:IsA("Model") and t.PrimaryPart then
		return t
	end
	return nil
end

function SwordModelBuilder.Build(id: string): Model
	local def = Swords.Defs[id] or Swords.Defs[Swords.Order[1]]
	local t = template(id)
	if t then
		local m = t:Clone()
		m.Name = "Sword"
		m:SetAttribute("SwordId", id)
		prepare(m)
		return m
	end

	local L = def.look
	local model = Instance.new("Model")
	model.Name = "Sword"
	model:SetAttribute("SwordId", id)

	local function part(name, kind, size, cf, color, material, extra)
		local p
		if kind == "Wedge" then
			p = Instance.new("WedgePart")
		else
			p = Instance.new("Part")
			if kind == "Ball" then
				p.Shape = Enum.PartType.Ball
			elseif kind == "Cylinder" then
				p.Shape = Enum.PartType.Cylinder
			end
		end
		p.Name = name
		p.Size = size
		p.CFrame = cf
		p.Color = color
		p.Material = material or Enum.Material.SmoothPlastic
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		if extra then
			for k, v in extra do
				p[k] = v
			end
		end
		p.Parent = model
		return p
	end
	local function cyl(name, a: Vector3, b: Vector3, dia, color, material)
		local len = (b - a).Magnitude + dia * 0.4
		local cf = CFrame.lookAt((a + b) / 2, b + Vector3.new(0.0007, 0, 0.0011)) * CFrame.Angles(0, math.rad(90), 0)
		return part(name, "Cylinder", Vector3.new(len, dia, dia), cf, color, material)
	end
	-- Y eksenli halka/disk (kabza sargısı, kapak)
	local function ring(name, y, h, dia, color, material, tilt)
		return part(name, "Cylinder", Vector3.new(h, dia, dia),
			CFrame.new(0, y, 0) * CFrame.Angles(math.rad(tilt or 0), 0, 0) * CFrame.Angles(0, 0, math.rad(90)), color, material)
	end

	local handle = part("Handle", "Block", Vector3.new(0.2, GRIP_LEN, 0.2), CFrame.new(0, HANDLE_Y, 0), Color3.new(0, 0, 0))
	handle.Transparency = 1
	model.PrimaryPart = handle

	------------------------------------------------------------------ namlu
	local bladeMat = mat(L.bladeMat)
	local metalReflect = L.reflect or (if L.bladeMat == "Metal" then 0.12 else 0)
	local n = 6
	local segLen = L.bladeLen / n
	local spineZ = L.baseWidth / 2 -- sırt hattı sabit; namlu ağıza doğru genişler
	local cf = CFrame.new(0, 0.1, 0)
	for i = 1, n do
		cf = cf * CFrame.Angles(math.rad(L.curve / n), 0, 0)
		local w = L.baseWidth + (L.tipWidth - L.baseWidth) * ((i - 0.5) / n)
		part("Blade", "Block", Vector3.new(L.thick, segLen + 0.03, w), cf * CFrame.new(0, segLen / 2, spineZ - w / 2), L.blade, bladeMat, { Reflectance = metalReflect })
		-- bileylenmiş ağız (açık renk şerit); paslı kılıçta 2. parça "kırık" (şerit yok)
		if not (L.guard == "rusty" and (i == 2 or i == 3)) then
			part("Edge", "Block", Vector3.new(L.thick + 0.012, segLen + 0.03, 0.06), cf * CFrame.new(0, segLen / 2, spineZ - w + 0.03), L.edge, Enum.Material.Metal, { Reflectance = 0.15 })
		end
		if L.engraving and i <= 3 then
			part("Engraving", "Block", Vector3.new(L.thick + 0.014, segLen * 0.9, 0.035), cf * CFrame.new(0, segLen / 2, spineZ - 0.08), L.engraving, Enum.Material.Metal, { Reflectance = 0.1 })
		end
		if L.rust and (i == 1 or i == 4 or i == 5) then
			part("Rust", "Block", Vector3.new(L.thick + 0.014, segLen * 0.32, w * 0.3), cf * CFrame.new(0, segLen * (i == 1 and 0.6 or 0.35), spineZ - w * 0.4), L.rust, Enum.Material.CorrodedMetal)
		end
		cf = cf * CFrame.new(0, segLen, 0)
	end
	-- uç: sırt tarafında sivri (WedgePart'ın sivri kenarı +Z üstte)
	part("BladeTip", "Wedge", Vector3.new(L.thick, L.tipLen, L.tipWidth), cf * CFrame.new(0, L.tipLen / 2, spineZ - L.tipWidth / 2), L.blade, bladeMat, { Reflectance = metalReflect })
	if L.guard == "steel" or L.guard == "brass" then
		-- uca yakın küçük çentik
		part("Notch", "Block", Vector3.new(L.thick + 0.014, 0.08, 0.1), cf * CFrame.new(0, -0.25, spineZ - 0.03), Color3.fromRGB(120, 124, 130), Enum.Material.Metal)
	end
	if L.rust then
		-- çentikli ağız: koyu küçük kertikler
		for _, y in { -0.35, -1.1 } do
			part("Chip", "Wedge", Vector3.new(L.thick + 0.014, 0.14, 0.09), cf * CFrame.new(0, y, spineZ - L.tipWidth + 0.04) * CFrame.Angles(0, math.rad(180), 0), Color3.fromRGB(60, 52, 46), Enum.Material.CorrodedMetal)
		end
	end
	local tipPos = (cf * CFrame.new(0, L.tipLen * 0.8, spineZ - 0.08)).Position

	------------------------------------------------------------------ siper (guard)
	local G = L.guardColor
	local gMat = if L.guard == "rusty" then Enum.Material.CorrodedMetal else Enum.Material.Metal
	part("Crossbar", "Block", Vector3.new(0.13, 0.12, 0.6), CFrame.new(0, 0.04, -0.04), G, gMat)
	-- D şeklinde parmak koruması (ağız tarafında, kabza boyunca aşağı)
	local bow = {
		Vector3.new(0, 0.04, -0.33),
		Vector3.new(0, -0.14, -0.45),
		Vector3.new(0, -0.5, -0.44),
		Vector3.new(0, -GRIP_LEN - 0.12, -0.16),
	}
	local bowDia = if L.guard == "captain" then 0.09 else 0.075
	for i = 1, #bow - 1 do
		cyl("KnuckleBow", bow[i], bow[i + 1], bowDia, G, gMat)
	end
	-- sırt tarafında kıvrık kuyruk (quillon)
	cyl("Quillon", Vector3.new(0, 0.04, 0.24), Vector3.new(0, 0.12, 0.36), 0.07, G, gMat)
	part("QuillonCurl", "Ball", Vector3.new(0.12, 0.12, 0.12), CFrame.new(0, 0.15, 0.38), G, gMat)

	if L.guard == "brass" then
		-- perçinler
		for _, p in { bow[2], (bow[2] + bow[3]) / 2, bow[3] } do
			part("Rivet", "Ball", Vector3.new(0.1, 0.1, 0.1), CFrame.new(p), Color3.fromRGB(150, 112, 46), Enum.Material.Metal)
		end
	elseif L.guard == "captain" then
		-- süslü sepet: ikinci kıvrım + kabuk plaka + altın kuru kafa
		cyl("Scroll", Vector3.new(0, 0.02, -0.18), Vector3.new(0, -0.3, -0.38), 0.06, G, gMat)
		cyl("Scroll", Vector3.new(0, -0.3, -0.38), Vector3.new(0, -0.5, -0.3), 0.06, G, gMat)
		part("Shell", "Cylinder", Vector3.new(0.05, 0.62, 0.62), CFrame.new(0, 0.0, -0.2) * CFrame.Angles(0, 0, 0), G, gMat, { Reflectance = 0.1 })
		for _, sx in { 1, -1 } do
			part("Skull", "Ball", Vector3.new(0.17, 0.17, 0.17), CFrame.new(sx * 0.04, 0.02, -0.22), Color3.fromRGB(250, 214, 120), Enum.Material.Metal)
			for _, ez in { -0.03, 0.03 } do
				part("SkullEye", "Ball", Vector3.new(0.045, 0.045, 0.045), CFrame.new(sx * 0.12, 0.04, -0.22 + ez), Color3.fromRGB(40, 26, 10), Enum.Material.SmoothPlastic)
			end
		end
	end

	------------------------------------------------------------------ kabza
	ring("Grip", -GRIP_LEN / 2 - 0.02, GRIP_LEN, 0.17, L.grip, if L.guard == "rusty" then Enum.Material.Wood else Enum.Material.Fabric)
	local wraps = if L.guard == "captain" then 5 else 3
	for i = 1, wraps do
		local y = -0.08 - (GRIP_LEN - 0.12) * (i - 1) / math.max(wraps - 1, 1)
		ring("Wrap", y, if L.guard == "captain" then 0.03 else 0.06, 0.19, L.wrap,
			if L.guard == "captain" then Enum.Material.Metal else Enum.Material.Fabric, if i % 2 == 0 then -14 else 14)
	end

	------------------------------------------------------------------ topuz (pommel)
	local py = -GRIP_LEN - 0.1
	if L.guard == "rusty" then
		ring("PommelCap", py + 0.02, 0.1, 0.22, G, gMat)
		part("Pommel", "Ball", Vector3.new(0.15, 0.15, 0.15), CFrame.new(0, py - 0.05, 0), G, gMat)
	elseif L.guard == "brass" then
		part("Pommel", "Ball", Vector3.new(0.22, 0.22, 0.22), CFrame.new(0, py - 0.03, 0), G, gMat, { Reflectance = 0.1 })
	else
		ring("PommelCup", py + 0.02, 0.12, 0.24, G, gMat)
		local gem = part("Gem", "Ball", Vector3.new(0.18, 0.18, 0.18), CFrame.new(0, py - 0.07, 0), L.gem, Enum.Material.Neon)
		local light = Instance.new("PointLight")
		light.Color = L.gem
		light.Brightness = 1.2
		light.Range = 4
		light.Shadows = false
		light.Parent = gem
	end

	------------------------------------------------------------------ savurma izi
	local hcf = handle.CFrame
	local a0 = Instance.new("Attachment")
	a0.Name = "TrailBase"
	a0.Position = hcf:PointToObjectSpace(Vector3.new(0, 0.5, spineZ - L.baseWidth / 2))
	a0.Parent = handle
	local a1 = Instance.new("Attachment")
	a1.Name = "TrailTip"
	a1.Position = hcf:PointToObjectSpace(tipPos)
	a1.Parent = handle
	local trail = Instance.new("Trail")
	trail.Name = "SwingTrail"
	trail.Attachment0 = a0
	trail.Attachment1 = a1
	trail.Color = ColorSequence.new(Color3.new(1, 1, 1), L.trail)
	trail.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.25),
		NumberSequenceKeypoint.new(1, 1),
	})
	trail.Lifetime = 0.16
	trail.MinLength = 0.05
	trail.LightEmission = 0.5
	trail.FaceCamera = false
	trail.Enabled = false
	trail.Parent = handle

	prepare(model)
	return model
end

return SwordModelBuilder
