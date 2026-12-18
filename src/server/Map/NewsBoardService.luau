--!strict
-- Meydanda haber/güncelleme panosu: Config/News.Slides'taki görselleri her News.Interval saniyede bir
-- yumuşak geçişle değiştirir. Haritaya dokunmaz; Workspace.PlazaNewsBoard modelini kendisi kurar.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local Map = require(Config:WaitForChild("Map"))
local News = require(Config:WaitForChild("News"))

local NewsBoardService = {}

local WOOD = Color3.fromRGB(110, 76, 46)
local BOARD = Color3.fromRGB(28, 48, 66)
local CREAM = Color3.fromRGB(255, 244, 220)
local GOLD = Color3.fromRGB(255, 205, 80)
local BG = { Color3.fromRGB(34, 86, 110), Color3.fromRGB(70, 46, 96), Color3.fromRGB(40, 96, 70), Color3.fromRGB(110, 60, 40) }

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

type Layer = { frame: Frame, image: ImageLabel, title: TextLabel, text: TextLabel }

-- Bir slayt katmanı: tam ekran görsel + altta yarı saydam şerit (başlık + açıklama)
local function layer(parent: Instance, z: number): Layer
	local frame = Instance.new("Frame")
	frame.Size = UDim2.fromScale(1, 1)
	frame.BorderSizePixel = 0
	frame.BackgroundColor3 = BG[1]
	frame.ZIndex = z
	frame.Parent = parent
	local image = Instance.new("ImageLabel")
	image.Size = UDim2.fromScale(1, 1)
	image.BackgroundTransparency = 1
	image.ScaleType = Enum.ScaleType.Crop
	image.ZIndex = z
	image.Parent = frame
	local strip = Instance.new("Frame")
	strip.AnchorPoint = Vector2.new(0, 1)
	strip.Position = UDim2.fromScale(0, 1)
	strip.Size = UDim2.fromScale(1, 0.3)
	strip.BackgroundColor3 = Color3.new(0, 0, 0)
	strip.BackgroundTransparency = 0.35
	strip.BorderSizePixel = 0
	strip.ZIndex = z
	strip.Parent = frame
	local title = Instance.new("TextLabel")
	title.BackgroundTransparency = 1
	title.Position = UDim2.fromScale(0.04, 0.06)
	title.Size = UDim2.fromScale(0.92, 0.5)
	title.Font = Enum.Font.FredokaOne
	title.TextScaled = true
	title.TextColor3 = GOLD
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.ZIndex = z
	title.Parent = strip
	local text = Instance.new("TextLabel")
	text.BackgroundTransparency = 1
	text.Position = UDim2.fromScale(0.04, 0.56)
	text.Size = UDim2.fromScale(0.92, 0.36)
	text.Font = Enum.Font.GothamMedium
	text.TextScaled = true
	text.TextColor3 = CREAM
	text.TextXAlignment = Enum.TextXAlignment.Left
	text.ZIndex = z
	text.Parent = strip
	return { frame = frame, image = image, title = title, text = text }
end

local function show(l: Layer, i: number)
	local s = News.Slides[i]
	l.frame.BackgroundColor3 = BG[(i - 1) % #BG + 1]
	l.image.Image = s.image or ""
	l.title.Text = s.title
	l.text.Text = s.text
	-- görselin kendi büyük yazısı var: alt şerit sadece görselsiz slaytta görünsün
	local strip = l.title.Parent :: Frame
	strip.Visible = (s.image or "") == ""
end

-- katmanın tüm saydamlığını ayarla (0 = görünür, 1 = gizli)
local function fade(l: Layer, t: number, time: number)
	local info = TweenInfo.new(time, Enum.EasingStyle.Quad)
	TweenService:Create(l.frame, info, { BackgroundTransparency = t }):Play()
	TweenService:Create(l.image, info, { ImageTransparency = t }):Play()
	TweenService:Create(l.title, info, { TextTransparency = t }):Play()
	TweenService:Create(l.text, info, { TextTransparency = t }):Play()
	local strip = l.title.Parent :: Frame
	TweenService:Create(strip, info, { BackgroundTransparency = 0.35 + 0.65 * t }):Play()
end

local function build(): (Layer, Layer)
	local old = Workspace:FindFirstChild("PlazaNewsBoard")
	if old then
		old:Destroy()
	end
	local P = Map.Plaza
	local g = Map.GrassY
	local center = Vector3.new(P.x, g, P.z)
	local a = math.rad(News.Angle)
	local pos = center + Vector3.new(math.cos(a) * News.Distance, 0, math.sin(a) * News.Distance)
	local face = CFrame.lookAt(pos, Vector3.new(center.X, g, center.Z))

	local model = Instance.new("Model")
	model.Name = "PlazaNewsBoard"
	local W, H, LIFT = 16, 9, 4.5 -- çiçekliğin bitkileri alt kenarı kapatmasın
	for _, side in { -1, 1 } do
		part(model, "Post", Vector3.new(0.9, LIFT + H + 1, 0.9), face * CFrame.new(side * (W / 2 + 0.2), (LIFT + H + 1) / 2, 0.3), WOOD, Enum.Material.Wood)
	end
	part(model, "Frame", Vector3.new(W + 0.8, H + 0.8, 0.4), face * CFrame.new(0, LIFT + H / 2, 0.15), WOOD, Enum.Material.Wood)
	part(model, "Roof", Vector3.new(W + 2.4, 0.5, 2.2), face * CFrame.new(0, LIFT + H + 0.9, 0.2), Color3.fromRGB(176, 84, 60), Enum.Material.Slate)
	local header = part(model, "Header", Vector3.new(7, 1.4, 0.3), face * CFrame.new(0, LIFT + H + 1.9, 0.2), WOOD, Enum.Material.WoodPlanks)
	local board = part(model, "Board", Vector3.new(W, H, 0.3), face * CFrame.new(0, LIFT + H / 2, 0), BOARD, Enum.Material.WoodPlanks)

	local hg = Instance.new("SurfaceGui")
	hg.Face = Enum.NormalId.Front
	hg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	hg.PixelsPerStud = 40
	hg.LightInfluence = 0.3
	hg.Parent = header
	local ht = Instance.new("TextLabel")
	ht.BackgroundTransparency = 1
	ht.Size = UDim2.fromScale(1, 1)
	ht.Font = Enum.Font.FredokaOne
	ht.TextScaled = true
	ht.TextColor3 = GOLD
	ht.Text = "📰 NEWS"
	ht.Parent = hg

	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 50
	gui.LightInfluence = 0.15
	gui.ClipsDescendants = true
	gui.Parent = board
	local back = layer(gui, 1)
	local front = layer(gui, 2)

	model.PrimaryPart = board
	model.Parent = Workspace
	return back, front
end

function NewsBoardService.Init()
	if #News.Slides == 0 then
		return
	end
	local back, front = build()
	local i = 1
	show(front, i)
	fade(back, 1, 0)
	if #News.Slides < 2 then
		return
	end
	task.spawn(function()
		while true do
			task.wait(News.Interval)
			i = i % #News.Slides + 1
			-- arkadaki katmana yeni slaytı koy, öndekini söndür, sonra rolleri değiştir
			show(back, i)
			fade(back, 0, 0)
			back.frame.ZIndex, front.frame.ZIndex = 1, 2
			fade(front, 1, 0.6)
			task.wait(0.65)
			back, front = front, back
			for _, d in front.frame:GetDescendants() do
				if d:IsA("GuiObject") then
					d.ZIndex = 2
				end
			end
			front.frame.ZIndex = 2
			for _, d in back.frame:GetDescendants() do
				if d:IsA("GuiObject") then
					d.ZIndex = 1
				end
			end
			back.frame.ZIndex = 1
		end
	end)
end

return NewsBoardService
