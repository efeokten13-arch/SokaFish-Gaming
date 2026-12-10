--!nonstrict
-- Sağ üstte dümen çarkı level rozeti + ahşap çerçeveli XP barı, "+12 XP" yazıları ve level atlama kutlaması.
-- Veri: DataUpdated (level, xp, xpNeed). Olaylar: XPGain (miktar, sebep), LevelUp (level, {money, pearls, unlocks}).
-- Barın üstüne tıklayınca level haritası açılır (LevelBar.OpenMap).
-- Server: server/Progress/LevelService.luau   Ayarlar: Config/Levels.luau
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Remotes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Remotes"))
local Levels = require(ReplicatedStorage.Shared:WaitForChild("Config"):WaitForChild("Levels"))
local Economy = require(ReplicatedStorage.Shared.Config:WaitForChild("Economy"))
local RodModelBuilder = require(ReplicatedStorage.Shared:WaitForChild("RodModelBuilder"))

local player = Players.LocalPlayer

local GOLD = Color3.fromRGB(255, 200, 58)
local GOLD_DARK = Color3.fromRGB(150, 95, 10)
local XP_A = Color3.fromRGB(51, 212, 255)
local XP_B = Color3.fromRGB(124, 241, 200)
local PANEL = Color3.fromRGB(18, 24, 34)

local LevelBar = {}

local gui, badgeLabel, fill, xpText, gainHolder, banner
local shown = { level = 0, xp = 0, need = 1 }

local function corner(p, r)
	local c = Instance.new("UICorner")
	c.CornerRadius = r or UDim.new(0.5, 0)
	c.Parent = p
end

local function stroke(p, color, t, tr)
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = t
	s.Transparency = tr or 0
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = p
	return s
end

local function textStroke(lbl, color, t)
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = t
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	s.Parent = lbl
end

local function label(parent, text, font, color)
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Font = font or Enum.Font.GothamBold
	l.Text = text
	l.TextColor3 = color or Color3.new(1, 1, 1)
	l.TextScaled = true
	l.Parent = parent
	return l
end

local WOOD_DARK = Color3.fromRGB(52, 30, 14)
local WOOD_A = Color3.fromRGB(150, 98, 52)
local WOOD_B = Color3.fromRGB(96, 60, 30)

local function gradient(p, a, b, rot)
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new(a, b)
	g.Rotation = rot or 90
	g.Parent = p
	return g
end

-- Sağ üst: dümen çarkı rozetinde level, yanında ahşap çerçeveli su dolgulu XP barı (Ege'nin referansı, küçük boy)
local function build()
	gui = Instance.new("ScreenGui")
	gui.Name = "LevelHUD"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 6
	gui.IgnoreGuiInset = true
	gui.Parent = player:WaitForChild("PlayerGui")

	local holder = Instance.new("Frame")
	holder.Name = "LevelBar"
	holder.AnchorPoint = Vector2.new(1, 0)
	holder.Position = UDim2.new(1, -14, 0, 10)
	holder.Size = UDim2.fromOffset(200, 44)
	holder.BackgroundTransparency = 1
	holder.Parent = gui

	-- ahşap çerçeve
	local frame = Instance.new("Frame")
	frame.Name = "Frame"
	frame.Position = UDim2.fromOffset(26, 9)
	frame.Size = UDim2.new(1, -26, 0, 26)
	frame.BackgroundColor3 = Color3.new(1, 1, 1)
	corner(frame, UDim.new(0, 8))
	gradient(frame, WOOD_A, WOOD_B)
	stroke(frame, WOOD_DARK, 2.5)
	frame.Parent = holder

	local track = Instance.new("Frame")
	track.Name = "Track"
	track.Position = UDim2.fromOffset(22, 5)
	track.Size = UDim2.new(1, -27, 1, -10)
	track.BackgroundColor3 = Color3.fromRGB(14, 30, 44)
	track.ClipsDescendants = true
	corner(track, UDim.new(0, 5))
	track.Parent = frame

	fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(0, 1)
	fill.BackgroundColor3 = Color3.new(1, 1, 1)
	fill.BorderSizePixel = 0
	corner(fill, UDim.new(0, 5))
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(30, 150, 190)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(70, 215, 235)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(150, 245, 250)),
	})
	g.Parent = fill
	fill.Parent = track
	-- suyun üstündeki parlak şerit
	local gloss = Instance.new("Frame")
	gloss.Size = UDim2.new(1, 0, 0.35, 0)
	gloss.BackgroundColor3 = Color3.new(1, 1, 1)
	gloss.BackgroundTransparency = 0.75
	gloss.BorderSizePixel = 0
	gloss.Parent = fill

	xpText = label(track, "0 / 45 XP", Enum.Font.FredokaOne)
	xpText.Size = UDim2.new(1, -8, 1, -2)
	xpText.Position = UDim2.fromOffset(4, 1)
	xpText.ZIndex = 3
	textStroke(xpText, Color3.fromRGB(8, 22, 34), 1.5)

	-- dümen çarkı: 8 kulp + ahşap halka + altın göbek
	local wheel = Instance.new("Frame")
	wheel.Name = "Wheel"
	wheel.Size = UDim2.fromOffset(44, 44)
	wheel.BackgroundTransparency = 1
	wheel.ZIndex = 4
	wheel.Parent = holder
	for i = 0, 7 do
		local a = math.rad(i * 45)
		local h = Instance.new("Frame")
		h.AnchorPoint = Vector2.new(0.5, 0.5)
		h.Position = UDim2.new(0.5, math.sin(a) * 19, 0.5, -math.cos(a) * 19)
		h.Size = UDim2.fromOffset(6, 10)
		h.Rotation = i * 45
		h.BackgroundColor3 = Color3.fromRGB(120, 76, 38)
		h.BorderSizePixel = 0
		h.ZIndex = 4
		corner(h, UDim.new(0.5, 0))
		stroke(h, WOOD_DARK, 1)
		h.Parent = wheel
	end
	local ring = Instance.new("Frame")
	ring.AnchorPoint = Vector2.new(0.5, 0.5)
	ring.Position = UDim2.fromScale(0.5, 0.5)
	ring.Size = UDim2.fromOffset(34, 34)
	ring.BackgroundColor3 = Color3.new(1, 1, 1)
	ring.ZIndex = 5
	corner(ring)
	gradient(ring, WOOD_A, WOOD_B, 45)
	stroke(ring, WOOD_DARK, 2)
	ring.Parent = wheel
	local hub = Instance.new("Frame")
	hub.AnchorPoint = Vector2.new(0.5, 0.5)
	hub.Position = UDim2.fromScale(0.5, 0.5)
	hub.Size = UDim2.fromOffset(27, 27)
	hub.BackgroundColor3 = Color3.new(1, 1, 1)
	hub.ZIndex = 6
	corner(hub)
	gradient(hub, Color3.fromRGB(255, 232, 150), Color3.fromRGB(214, 146, 30), 45)
	stroke(hub, Color3.fromRGB(140, 86, 10), 1.5)
	hub.Parent = wheel
	badgeLabel = label(hub, "1", Enum.Font.FredokaOne, Color3.fromRGB(70, 38, 0))
	badgeLabel.Size = UDim2.new(1, -4, 0.62, 0)
	badgeLabel.Position = UDim2.fromOffset(2, 2)
	badgeLabel.ZIndex = 7
	local lvl = label(hub, "LVL", Enum.Font.GothamBlack, Color3.fromRGB(110, 62, 6))
	lvl.Size = UDim2.new(1, 0, 0.28, 0)
	lvl.Position = UDim2.fromScale(0, 0.66)
	lvl.ZIndex = 7

	-- "+12 XP" yazıları: barın altında, sağa yaslı
	gainHolder = Instance.new("Frame")
	gainHolder.BackgroundTransparency = 1
	gainHolder.AnchorPoint = Vector2.new(1, 0)
	gainHolder.Position = UDim2.new(1, 0, 1, 2)
	gainHolder.Size = UDim2.fromOffset(170, 22)
	gainHolder.Parent = holder

	-- tıklayınca level haritası
	local hit = Instance.new("TextButton")
	hit.Name = "OpenMap"
	hit.Text = ""
	hit.BackgroundTransparency = 1
	hit.Size = UDim2.fromScale(1, 1)
	hit.ZIndex = 10
	hit.Parent = holder
	hit.MouseButton1Click:Connect(function()
		LevelBar.OpenMap()
	end)
end

local function setBar(level, xp, need, animate)
	shown.level, shown.xp, shown.need = level, xp, need
	badgeLabel.Text = tostring(level)
	local frac = if need > 0 then math.clamp(xp / need, 0, 1) else 1
	xpText.Text = if need > 0 then string.format("%d / %d XP", xp, need) else "MAX LEVEL"
	if animate then
		TweenService:Create(fill, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = UDim2.fromScale(frac, 1) }):Play()
	else
		fill.Size = UDim2.fromScale(frac, 1)
	end
end

local function popGain(amount, reason)
	local l = label(gainHolder, "+" .. amount .. " XP" .. (if reason then "  " .. reason else ""), Enum.Font.GothamBlack, XP_B)
	l.Size = UDim2.new(1, 0, 1, 0)
	l.TextScaled = false
	l.TextSize = 16
	l.TextXAlignment = Enum.TextXAlignment.Right
	textStroke(l, Color3.fromRGB(10, 30, 40), 2)
	TweenService:Create(l, TweenInfo.new(1.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Position = UDim2.fromOffset(0, 18),
		TextTransparency = 1,
	}):Play()
	task.delay(1.3, function()
		l:Destroy()
	end)
end

-- Level atlama: ekranın ortasında altın halka + "LEVEL 8!" + açılanlar
local queue, playing = {}, false
local function playBanner(level, info)
	playing = true
	if banner then
		banner:Destroy()
	end
	banner = Instance.new("Frame")
	banner.Name = "LevelUp"
	banner.AnchorPoint = Vector2.new(0.5, 0.5)
	banner.Position = UDim2.fromScale(0.5, 0.36)
	banner.Size = UDim2.fromOffset(420, 200)
	banner.BackgroundTransparency = 1
	banner.Parent = gui

	local ring = Instance.new("Frame")
	ring.AnchorPoint = Vector2.new(0.5, 0.5)
	ring.Position = UDim2.fromScale(0.5, 0.3)
	ring.Size = UDim2.fromOffset(40, 40)
	ring.BackgroundTransparency = 1
	corner(ring)
	local rs = stroke(ring, GOLD, 6)
	ring.Parent = banner
	TweenService:Create(ring, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = UDim2.fromOffset(360, 360) }):Play()
	TweenService:Create(rs, TweenInfo.new(0.9), { Transparency = 1, Thickness = 1 }):Play()

	local title = label(banner, "LEVEL " .. level .. "!", Enum.Font.FredokaOne, GOLD)
	title.AnchorPoint = Vector2.new(0.5, 0.5)
	title.Position = UDim2.fromScale(0.5, 0.3)
	title.Size = UDim2.fromOffset(200, 34)
	textStroke(title, Color3.fromRGB(90, 50, 0), 3)
	TweenService:Create(title, TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Size = UDim2.fromOffset(380, 70) }):Play()

	local lines = {}
	for _, u in info.unlocks or {} do
		table.insert(lines, "Unlocked: " .. u)
	end
	local gifts = {}
	if (info.money or 0) > 0 then
		table.insert(gifts, "+$" .. info.money)
	end
	if (info.pearls or 0) > 0 then
		table.insert(gifts, "+" .. info.pearls .. " pearls")
	end
	if #gifts > 0 then
		table.insert(lines, table.concat(gifts, "   "))
	end
	local sub = label(banner, table.concat(lines, "\n"), Enum.Font.GothamBold, Color3.new(1, 1, 1))
	sub.AnchorPoint = Vector2.new(0.5, 0)
	sub.Position = UDim2.fromScale(0.5, 0.52)
	sub.Size = UDim2.fromOffset(400, math.min(#lines, 4) * 24)
	sub.TextScaled = false
	sub.TextSize = 20
	sub.TextWrapped = true
	textStroke(sub, Color3.fromRGB(10, 20, 30), 2.5)

	task.delay(3.2, function()
		for _, l in { title, sub } do
			TweenService:Create(l, TweenInfo.new(0.5), { TextTransparency = 1 }):Play()
		end
		task.wait(0.6)
		if banner then
			banner:Destroy()
			banner = nil
		end
		playing = false
		local nxt = table.remove(queue, 1)
		if nxt then
			playBanner(nxt[1], nxt[2])
		end
	end)
end


---------------------------------------------------------------------------------------------
-- Level haritası (level barına tıklayınca): geçilen level'lar + sonraki Levels.MapLookahead level, gerisi sisli
---------------------------------------------------------------------------------------------
local mapGui, mapScroll
local ROW_ZONE, ROW_FOG = 56, 110

local function zoneStarting(l)
	for _, z in Levels.Zones do
		if z.from == l then
			return z
		end
	end
	return nil
end

local function money(n)
	local s = tostring(math.floor(n)):reverse():gsub("(%d%d%d)", "%1,"):reverse()
	return "$" .. (if s:sub(1, 1) == "," then s:sub(2) else s)
end

local RarityColors = Economy.RarityColors
local TILE_W, TILE_H, VIEW_H = 112, 132, 92

local function gifts(l)
	if l == 1 then
		return "Start your journey!"
	end
	local r = Levels.RewardFor(l)
	local g = {}
	if (r.money or 0) > 0 then
		table.insert(g, "+" .. money(r.money))
	end
	if (r.pearls or 0) > 0 then
		table.insert(g, "+" .. r.pearls .. " Pearls")
	end
	return table.concat(g, "   ")
end

local function items(l)
	if l == 1 then
		return {
			{ kind = "rod", id = "BranchRod", name = "Branch Rod", rarity = "Common" },
			{ kind = "boat", id = "Rowboat", name = "Rowboat" },
		}
	end
	return Levels.UnlockItems(l)
end

-- 3D önizleme (ShopUI ile aynı poz)
local function fillView(vp, it)
	local m
	if it.kind == "rod" then
		local ok, res = pcall(RodModelBuilder.Build, it.id)
		m = ok and res or nil
	elseif it.kind == "boat" then
		local folder = ReplicatedStorage:FindFirstChild("BoatPreviews")
		local src = folder and folder:FindFirstChild(it.id)
		m = src and src:Clone()
	end
	if not m then
		return false
	end
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
		elseif d:IsA("Beam") or d:IsA("Attachment") or d:IsA("Script") or d:IsA("LocalScript") or d:IsA("Sound") or d:IsA("ProximityPrompt") or d:IsA("ParticleEmitter") then
			d:Destroy()
		end
	end
	local bbcf, size = m:GetBoundingBox()
	local off = m:GetPivot():ToObjectSpace(bbcf)
	local rot = CFrame.Angles(0, if it.kind == "rod" then 0.7 else 2.4, 0)
	if it.kind == "rod" then
		rot = rot * CFrame.Angles(0, 0, math.rad(-18)) * CFrame.Angles(math.rad(90), 0, 0)
	end
	m:PivotTo(rot * off:Inverse())
	m.Parent = vp
	local cam = Instance.new("Camera")
	cam.FieldOfView = 38
	cam.Parent = vp
	vp.CurrentCamera = cam
	local d = math.max(size.Magnitude / 2, 1) * (if it.kind == "rod" then 1.45 else 2.4)
	cam.CFrame = CFrame.lookAt(Vector3.new(0, d * 0.28, d), Vector3.zero)
	vp.Ambient = Color3.fromRGB(150, 150, 160)
	vp.LightColor = Color3.fromRGB(255, 244, 224)
	vp.LightDirection = Vector3.new(-0.5, -1, -0.6)
	return true
end

local KIND_TEXT = { island = "NEW ISLAND", boat = "NEW BOAT", enchant = "ENCHANTING" }
local GLYPH = { island = "🏝️", boat = "⛵", enchant = "✨", rod = "🎣" }

local function tile(parent, it, locked)
	local accent = if it.kind == "rod" then (RarityColors[it.rarity] or GOLD)
		elseif it.kind == "island" then Color3.fromRGB(90, 220, 160)
		elseif it.kind == "boat" then Color3.fromRGB(120, 200, 255)
		else Color3.fromRGB(200, 140, 255)
	local f = Instance.new("Frame")
	f.Size = UDim2.fromOffset(TILE_W, TILE_H)
	f.BackgroundColor3 = Color3.new(1, 1, 1)
	f.ZIndex = 3
	corner(f, UDim.new(0, 10))
	gradient(f, accent:Lerp(Color3.fromRGB(30, 40, 55), 0.45), Color3.fromRGB(16, 24, 36), 90)
	stroke(f, accent, 2, if locked then 0.35 else 0)

	local view = Instance.new("ViewportFrame")
	view.BackgroundTransparency = 1
	view.Size = UDim2.new(1, -8, 0, VIEW_H)
	view.Position = UDim2.fromOffset(4, 4)
	view.ZIndex = 4
	view.Parent = f
	if not fillView(view, it) then
		local g = label(view, GLYPH[it.kind] or "?", Enum.Font.GothamBold)
		g.Size = UDim2.fromScale(0.62, 0.62)
		g.AnchorPoint = Vector2.new(0.5, 0.5)
		g.Position = UDim2.fromScale(0.5, 0.52)
		g.ZIndex = 5
	end
	if locked then
		view.ImageColor3 = Color3.fromRGB(175, 180, 190)
	end

	local top = KIND_TEXT[it.kind] or string.upper(it.rarity or "")
	local tag = label(f, top, Enum.Font.GothamBlack, accent)
	tag.TextScaled = false
	tag.TextSize = 10
	tag.Size = UDim2.new(1, -8, 0, 12)
	tag.Position = UDim2.fromOffset(4, 4)
	tag.TextXAlignment = Enum.TextXAlignment.Left
	tag.ZIndex = 6
	textStroke(tag, Color3.fromRGB(10, 14, 20), 1.2)

	local nm = label(f, it.name, Enum.Font.GothamBold, Color3.new(1, 1, 1))
	nm.TextScaled = false
	nm.TextSize = 12
	nm.TextWrapped = true
	nm.Size = UDim2.new(1, -8, 0, TILE_H - VIEW_H - 8)
	nm.Position = UDim2.fromOffset(4, VIEW_H + 4)
	nm.ZIndex = 5
	textStroke(nm, Color3.fromRGB(10, 14, 20), 1)

	if locked then
		local lock = label(f, "🔒", Enum.Font.GothamBold)
		lock.Size = UDim2.fromOffset(20, 20)
		lock.AnchorPoint = Vector2.new(1, 0)
		lock.Position = UDim2.new(1, -4, 0, 3)
		lock.ZIndex = 7
	end
	f.Parent = parent
	return f
end

local SERIF = Font.new("rbxasset://fonts/families/Merriweather.json", Enum.FontWeight.Bold)
local CHART = Color3.fromRGB(12, 58, 74) -- harita çizgileri (koyu deniz)
local GOLD_TRIM_A = Color3.fromRGB(240, 205, 120)
local GOLD_TRIM_B = Color3.fromRGB(150, 104, 40)
local ROPE_A = Color3.fromRGB(214, 176, 118)
local ROPE_B = Color3.fromRGB(150, 112, 62)

local function box(parent, pos, size, color, tr, z)
	local f = Instance.new("Frame")
	f.Position = pos
	f.Size = size
	f.BackgroundColor3 = color
	f.BackgroundTransparency = tr or 0
	f.BorderSizePixel = 0
	f.ZIndex = z or 1
	f.Parent = parent
	return f
end

-- içi boş halka (UIStroke). clip = "top"/"bottom" → yarım halka
local function ring(parent, center, d, color, t, tr, z, clip)
	local holder = parent
	local pos = center
	if clip then
		holder = box(parent, UDim2.new(center.X.Scale, center.X.Offset - d / 2 - t, center.Y.Scale, center.Y.Offset - (if clip == "top" then d / 2 + t else 0)), UDim2.fromOffset(d + t * 2, d / 2 + t), Color3.new(), 1, z)
		holder.ClipsDescendants = true
		pos = UDim2.new(0, d / 2 + t, 0, if clip == "top" then d / 2 + t else 0)
	end
	local r = Instance.new("Frame")
	r.AnchorPoint = Vector2.new(0.5, 0.5)
	r.Position = pos
	r.Size = UDim2.fromOffset(d, d)
	r.BackgroundTransparency = 1
	r.ZIndex = z or 1
	corner(r)
	local s = stroke(r, color, t, tr)
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	r.Parent = holder
	return r
end

-- dümen çarkı: kulplar + halka + göbek. pal = { handle, ringA, ringB, hubA, hubB, edge }
local function wheelIcon(parent, size, z, pal)
	local w = Instance.new("Frame")
	w.AnchorPoint = Vector2.new(0.5, 0.5)
	w.Size = UDim2.fromOffset(size, size)
	w.BackgroundTransparency = 1
	w.ZIndex = z
	w.Parent = parent
	for i = 0, 7 do
		local a = math.rad(i * 45)
		local h = Instance.new("Frame")
		h.AnchorPoint = Vector2.new(0.5, 0.5)
		h.Position = UDim2.new(0.5, math.sin(a) * size * 0.42, 0.5, -math.cos(a) * size * 0.42)
		h.Size = UDim2.fromOffset(size * 0.13, size * 0.24)
		h.Rotation = i * 45
		h.BackgroundColor3 = pal.handle
		h.BorderSizePixel = 0
		h.ZIndex = z
		corner(h)
		stroke(h, pal.edge, 1.5)
		h.Parent = w
	end
	local r = Instance.new("Frame")
	r.AnchorPoint = Vector2.new(0.5, 0.5)
	r.Position = UDim2.fromScale(0.5, 0.5)
	r.Size = UDim2.fromScale(0.74, 0.74)
	r.BackgroundColor3 = Color3.new(1, 1, 1)
	r.ZIndex = z + 1
	corner(r)
	gradient(r, pal.ringA, pal.ringB, 45)
	stroke(r, pal.edge, 2)
	r.Parent = w
	local hub = Instance.new("Frame")
	hub.AnchorPoint = Vector2.new(0.5, 0.5)
	hub.Position = UDim2.fromScale(0.5, 0.5)
	hub.Size = UDim2.fromScale(0.58, 0.58)
	hub.BackgroundColor3 = Color3.new(1, 1, 1)
	hub.ZIndex = z + 2
	corner(hub)
	gradient(hub, pal.hubA, pal.hubB, 45)
	stroke(hub, pal.edge, 1.5)
	hub.Parent = w
	return w, hub
end

-- halat: kenar boyunca eğik örgü
local function rope(parent, pos, size, vertical, z)
	local r = box(parent, pos, size, ROPE_B, 0, z)
	corner(r)
	gradient(r, ROPE_A, ROPE_B, if vertical then 0 else 90)
	stroke(r, Color3.fromRGB(90, 62, 30), 1)
	r.ClipsDescendants = true
	for k = 0, 40 do
		local s = box(r, if vertical then UDim2.new(0.5, 0, 0, k * 9) else UDim2.new(0, k * 9, 0.5, 0), UDim2.fromOffset(3, 18), Color3.fromRGB(110, 78, 40), 0.35, z + 1)
		s.AnchorPoint = Vector2.new(0.5, 0.5)
		s.Rotation = if vertical then 60 else 30
	end
	return r
end

-- pirinç köşe plakası + perçinler
local function cornerPlate(parent, ax, ay, z)
	local p = Instance.new("Frame")
	p.AnchorPoint = Vector2.new(ax, ay)
	p.Position = UDim2.new(ax, if ax == 0 then -6 else 6, ay, if ay == 0 then -6 else 6)
	p.Size = UDim2.fromOffset(54, 54)
	p.BackgroundTransparency = 1
	p.ZIndex = z
	p.Parent = parent
	local h = box(p, UDim2.new(0, 0, ay, if ay == 0 then 0 else -16), UDim2.new(1, 0, 0, 16), Color3.new(1, 1, 1), 0, z)
	gradient(h, GOLD_TRIM_A, GOLD_TRIM_B, 90)
	stroke(h, Color3.fromRGB(90, 58, 18), 1.5)
	corner(h, UDim.new(0, 4))
	local v = box(p, UDim2.new(ax, if ax == 0 then 0 else -16, 0, 0), UDim2.new(0, 16, 1, 0), Color3.new(1, 1, 1), 0, z)
	gradient(v, GOLD_TRIM_A, GOLD_TRIM_B, 0)
	stroke(v, Color3.fromRGB(90, 58, 18), 1.5)
	corner(v, UDim.new(0, 4))
	for _, o in { { 8, 8 }, { 38, 8 }, { 8, 38 } } do
		local x = if ax == 0 then o[1] else 54 - o[1]
		local y = if ay == 0 then o[2] else 54 - o[2]
		local rv = box(p, UDim2.fromOffset(x, y), UDim2.fromOffset(7, 7), Color3.fromRGB(110, 76, 26), 0, z + 1)
		rv.AnchorPoint = Vector2.new(0.5, 0.5)
		corner(rv)
		stroke(rv, Color3.fromRGB(255, 232, 160), 1, 0.3)
	end
end

-- deniz haritası arka planı (sabit, kaymaz)
local function chartBackground(sea)
	local bg = box(sea, UDim2.new(), UDim2.fromScale(1, 1), Color3.new(), 1, 1)
	bg.Name = "Chart"
	bg.ClipsDescendants = true
	-- ızgara
	for k = 1, 15 do
		box(bg, UDim2.fromScale(k / 16, 0), UDim2.new(0, 1, 1, 0), Color3.fromRGB(120, 200, 215), 0.86, 1)
	end
	for k = 1, 9 do
		box(bg, UDim2.fromScale(0, k / 10), UDim2.new(1, 0, 0, 1), Color3.fromRGB(120, 200, 215), 0.86, 1)
	end
	-- kara parçaları: üst üste binen yuvarlak lekeler
	local land = Color3.fromRGB(22, 84, 100)
	local function blob(parts)
		for _, b in parts do
			local f = box(bg, UDim2.fromScale(b[1], b[2]), UDim2.fromScale(b[3], b[4]), land, 0.25, 1)
			f.AnchorPoint = Vector2.new(0.5, 0.5)
			corner(f, UDim.new(0.5, 0))
			stroke(f, Color3.fromRGB(80, 160, 175), 1.5, 0.6)
		end
	end
	blob({ { 0.08, 0.1, 0.28, 0.32 }, { 0.2, 0.05, 0.22, 0.2 }, { 0.03, 0.3, 0.14, 0.3 }, { 0.3, 0.12, 0.12, 0.14 } })
	blob({ { 0.95, 0.92, 0.3, 0.4 }, { 0.84, 0.98, 0.2, 0.22 }, { 0.99, 0.72, 0.12, 0.24 } })
	blob({ { 0.2, 0.28, 0.04, 0.05 }, { 0.22, 0.31, 0.03, 0.035 }, { 0.78, 0.66, 0.035, 0.05 } })
	-- eski rotalar (kesik çizgi)
	for k = 0, 34 do
		local t = k / 34
		local d = box(bg, UDim2.fromScale(0.02 + t * 0.5, 0.42 + math.sin(t * 6) * 0.08), UDim2.fromOffset(9, 2), Color3.fromRGB(160, 220, 230), 0.6, 1)
		d.Rotation = math.deg(math.atan(math.cos(t * 6) * 0.08 * 6 * 0.6))
	end
	for k = 0, 28 do
		local t = k / 28
		box(bg, UDim2.fromScale(0.62 + t * 0.36, 0.58 - math.sin(t * 3.1) * 0.12), UDim2.fromOffset(9, 2), Color3.fromRGB(160, 220, 230), 0.6, 1)
	end
	-- dalga işaretleri
	for _, w in { { 0.38, 0.22 }, { 0.6, 0.12 }, { 0.72, 0.36 }, { 0.25, 0.62 }, { 0.5, 0.8 }, { 0.68, 0.9 }, { 0.12, 0.55 } } do
		local l = label(bg, "~ ~", Enum.Font.GothamBlack, Color3.fromRGB(150, 215, 228))
		l.AnchorPoint = Vector2.new(0.5, 0.5)
		l.Position = UDim2.fromScale(w[1], w[2])
		l.Size = UDim2.fromOffset(46, 22)
		l.TextTransparency = 0.55
		l.ZIndex = 1
	end
	-- pusula gülü (sol alt)
	local cp = box(bg, UDim2.new(0.1, 0, 0.8, 0), UDim2.fromOffset(150, 150), Color3.new(), 1, 1)
	cp.AnchorPoint = Vector2.new(0.5, 0.5)
	local cu = UDim2.fromScale(0.5, 0.5)
	ring(cp, cu, 104, CHART, 2.5, 0.25, 1)
	ring(cp, cu, 84, CHART, 1.5, 0.35, 1)
	ring(cp, cu, 22, CHART, 3, 0.2, 1)
	for k = 0, 7 do
		local long = k % 2 == 0
		local n = box(cp, cu, UDim2.fromOffset(if long then 10 else 6, if long then 132 else 78), CHART, 0.2, 1)
		n.AnchorPoint = Vector2.new(0.5, 0.5)
		n.Rotation = k * 45
		local g = Instance.new("UIGradient")
		g.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(1, 0.6) })
		g.Rotation = 90
		g.Parent = n
	end
	for _, d in { { "N", 0.5, -0.02 }, { "S", 0.5, 1.02 }, { "E", 1.02, 0.5 }, { "W", -0.02, 0.5 } } do
		local l = label(cp, d[1], Enum.Font.GothamBlack, CHART)
		l.FontFace = SERIF
		l.AnchorPoint = Vector2.new(0.5, 0.5)
		l.Position = UDim2.fromScale(d[2], d[3])
		l.Size = UDim2.fromOffset(20, 20)
		l.TextTransparency = 0.15
		l.ZIndex = 1
	end
	-- deniz canavarı (sağ üst): 3 kambur + baş
	local sv = box(bg, UDim2.new(0.86, 0, 0.2, 0), UDim2.fromOffset(170, 80), Color3.new(), 1, 1)
	sv.AnchorPoint = Vector2.new(0.5, 0.5)
	for k, hx in { 30, 72, 112 } do
		local d = 34 - k * 4
		ring(sv, UDim2.fromOffset(hx, 52), d, CHART, 6, 0.15, 1, "top")
	end
	local neck = box(sv, UDim2.fromOffset(136, 18), UDim2.fromOffset(9, 36), CHART, 0.15, 1)
	neck.Rotation = 12
	corner(neck)
	local head = box(sv, UDim2.fromOffset(134, 6), UDim2.fromOffset(30, 16), CHART, 0.15, 1)
	head.Rotation = -12
	corner(head)
	local eye = box(head, UDim2.fromOffset(18, 4), UDim2.fromOffset(4, 4), Color3.fromRGB(170, 230, 240), 0.2, 1)
	corner(eye)
	for k = 0, 3 do
		local fin = box(sv, UDim2.fromOffset(124 + k * 6, 2 - k * 2), UDim2.fromOffset(4, 10), CHART, 0.25, 1)
		fin.Rotation = -30
	end
	local tail = box(sv, UDim2.fromOffset(2, 40), UDim2.fromOffset(16, 6), CHART, 0.15, 1)
	tail.Rotation = -35
	corner(tail)
	for k = 0, 4 do
		box(sv, UDim2.fromOffset(4 + k * 32, 60), UDim2.fromOffset(18, 2), Color3.fromRGB(150, 215, 228), 0.5, 1)
	end
	-- çapa (sağ alt)
	local an = box(bg, UDim2.new(0.76, 0, 0.78, 0), UDim2.fromOffset(70, 90), Color3.new(), 1, 1)
	an.AnchorPoint = Vector2.new(0.5, 0.5)
	ring(an, UDim2.fromOffset(35, 10), 14, CHART, 3, 0.15, 1)
	box(an, UDim2.fromOffset(32, 17), UDim2.fromOffset(6, 62), CHART, 0.15, 1)
	box(an, UDim2.fromOffset(18, 28), UDim2.fromOffset(34, 5), CHART, 0.15, 1)
	ring(an, UDim2.fromOffset(35, 58), 52, CHART, 5, 0.15, 1, "bottom")
	for _, s in { -1, 1 } do
		local tip = box(an, UDim2.fromOffset(35 + s * 26 - 4, 52), UDim2.fromOffset(9, 9), CHART, 0.15, 1)
		tip.Rotation = 45
	end
end

local function buildMap()
	mapGui = Instance.new("ScreenGui")
	mapGui.Name = "LevelMap"
	mapGui.ResetOnSpawn = false
	mapGui.DisplayOrder = 20
	mapGui.IgnoreGuiInset = true
	mapGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	mapGui.Enabled = false
	mapGui.Parent = player:WaitForChild("PlayerGui")

	local dim = Instance.new("TextButton")
	dim.Text = ""
	dim.AutoButtonColor = false
	dim.Size = UDim2.fromScale(1, 1)
	dim.BackgroundColor3 = Color3.new(0, 0, 0)
	dim.BackgroundTransparency = 0.45
	dim.Parent = mapGui
	dim.MouseButton1Click:Connect(function()
		mapGui.Enabled = false
	end)

	local panel = Instance.new("Frame")
	panel.Name = "Panel"
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.55)
	panel.Size = UDim2.fromScale(0.9, 0.84)
	panel.BackgroundColor3 = Color3.new(1, 1, 1)
	corner(panel, UDim.new(0, 10))
	gradient(panel, WOOD_A, WOOD_B)
	stroke(panel, WOOD_DARK, 4)
	local lim = Instance.new("UISizeConstraint")
	lim.MaxSize = Vector2.new(900, 760)
	lim.Parent = panel
	panel.Parent = mapGui
	-- ahşap damarları
	for k, yy in { 0.18, 0.37, 0.55, 0.71, 0.88 } do
		box(panel, UDim2.new(0, 6, yy, 0), UDim2.new(1, -12, 0, 2), WOOD_DARK, 0.75 + (k % 2) * 0.08, 1)
	end

	-- başlık tahtası
	local plank = box(panel, UDim2.fromOffset(12, 10), UDim2.new(1, -24, 0, 70), Color3.new(1, 1, 1), 0, 2)
	corner(plank, UDim.new(0, 8))
	gradient(plank, Color3.fromRGB(176, 120, 66), Color3.fromRGB(120, 78, 40), 90)
	stroke(plank, WOOD_DARK, 2.5)
	for _, yy in { 0.3, 0.62, 0.85 } do
		box(plank, UDim2.new(0.02, 0, yy, 0), UDim2.new(0.96, 0, 0, 1), WOOD_DARK, 0.7, 2)
	end
	local name = player.DisplayName ~= "" and player.DisplayName or player.Name
	local title = label(plank, name .. "'s Road", Enum.Font.GothamBold, Color3.fromRGB(255, 226, 140))
	title.FontFace = SERIF
	title.Position = UDim2.fromOffset(18, 4)
	title.Size = UDim2.new(1, -150, 0, 40)
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.ZIndex = 3
	textStroke(title, Color3.fromRGB(60, 30, 6), 2.5)
	local tg = Instance.new("UIGradient")
	tg.Color = ColorSequence.new(Color3.fromRGB(255, 244, 200), Color3.fromRGB(232, 172, 60))
	tg.Rotation = 90
	tg.Parent = title
	local sub = label(plank, "Level up to unlock new rods, boats and islands", Enum.Font.GothamBold, Color3.fromRGB(255, 240, 212))
	sub.Position = UDim2.fromOffset(20, 45)
	sub.Size = UDim2.new(1, -160, 0, 18)
	sub.TextXAlignment = Enum.TextXAlignment.Left
	sub.ZIndex = 3
	textStroke(sub, Color3.fromRGB(60, 30, 6), 1)
	local deco = wheelIcon(plank, 54, 3, {
		handle = Color3.fromRGB(205, 160, 90), ringA = Color3.fromRGB(214, 168, 96), ringB = Color3.fromRGB(150, 104, 52),
		hubA = Color3.fromRGB(240, 205, 120), hubB = Color3.fromRGB(170, 120, 50), edge = Color3.fromRGB(70, 44, 18),
	})
	deco.Position = UDim2.new(1, -110, 0.5, 0)

	-- mühür kapat butonu
	local close = Instance.new("TextButton")
	close.AnchorPoint = Vector2.new(0.5, 0.5)
	close.Position = UDim2.new(1, -46, 0, 44)
	close.Size = UDim2.fromOffset(54, 54)
	close.BackgroundColor3 = Color3.new(1, 1, 1)
	close.Text = ""
	close.ZIndex = 6
	corner(close)
	gradient(close, Color3.fromRGB(232, 70, 60), Color3.fromRGB(150, 24, 22), 45)
	stroke(close, Color3.fromRGB(100, 14, 12), 3)
	close.Parent = panel
	for k = 0, 11 do -- mumun dalgalı kenarı
		local a = math.rad(k * 30)
		local bump = box(close, UDim2.new(0.5, math.sin(a) * 26, 0.5, -math.cos(a) * 26), UDim2.fromOffset(12, 12), Color3.fromRGB(170, 34, 30), 0, 5)
		bump.AnchorPoint = Vector2.new(0.5, 0.5)
		corner(bump)
	end
	ring(close, UDim2.fromScale(0.5, 0.5), 38, Color3.fromRGB(255, 150, 140), 2, 0.5, 7)
	local x = label(close, "X", Enum.Font.FredokaOne, Color3.new(1, 1, 1))
	x.Size = UDim2.fromScale(0.5, 0.5)
	x.AnchorPoint = Vector2.new(0.5, 0.5)
	x.Position = UDim2.fromScale(0.5, 0.5)
	x.ZIndex = 8
	textStroke(x, Color3.fromRGB(100, 14, 12), 2)
	close.MouseButton1Click:Connect(function()
		mapGui.Enabled = false
	end)

	-- harita kağıdı: deniz
	local sea = Instance.new("Frame")
	sea.Position = UDim2.fromOffset(20, 90)
	sea.Size = UDim2.new(1, -40, 1, -110)
	sea.BackgroundColor3 = Color3.new(1, 1, 1)
	sea.ClipsDescendants = true
	sea.ZIndex = 2
	corner(sea, UDim.new(0, 6))
	gradient(sea, Color3.fromRGB(34, 126, 148), Color3.fromRGB(16, 64, 90))
	stroke(sea, GOLD_TRIM_B, 3)
	sea.Parent = panel
	chartBackground(sea)

	-- halatlar ve pirinç köşeler
	rope(panel, UDim2.new(0, -7, 0, 50), UDim2.new(0, 10, 1, -100), true, 4)
	rope(panel, UDim2.new(1, -3, 0, 50), UDim2.new(0, 10, 1, -100), true, 4)
	rope(panel, UDim2.new(0, 60, 1, -3), UDim2.new(1, -120, 0, 9), false, 4)
	for _, c in { { 0, 0 }, { 1, 0 }, { 0, 1 }, { 1, 1 } } do
		cornerPlate(panel, c[1], c[2], 5)
	end

	mapScroll = Instance.new("ScrollingFrame")
	mapScroll.Size = UDim2.fromScale(1, 1)
	mapScroll.BackgroundTransparency = 1
	mapScroll.BorderSizePixel = 0
	mapScroll.ScrollBarThickness = 7
	mapScroll.ScrollBarImageColor3 = GOLD
	mapScroll.ScrollingDirection = Enum.ScrollingDirection.Y
	mapScroll.ZIndex = 2
	mapScroll.Parent = sea
end

local function coin(parent, l, size, state)
	local pal
	if state == "next" then
		pal = { handle = Color3.fromRGB(150, 165, 180), ringA = Color3.fromRGB(170, 184, 198), ringB = Color3.fromRGB(96, 110, 126),
			hubA = Color3.fromRGB(70, 84, 102), hubB = Color3.fromRGB(36, 46, 60), edge = Color3.fromRGB(40, 50, 62) }
	elseif state == "now" then
		pal = { handle = Color3.fromRGB(240, 196, 100), ringA = Color3.fromRGB(255, 226, 140), ringB = Color3.fromRGB(196, 132, 36),
			hubA = Color3.fromRGB(30, 70, 110), hubB = Color3.fromRGB(12, 34, 60), edge = Color3.fromRGB(110, 66, 10) }
	else
		pal = { handle = Color3.fromRGB(160, 106, 56), ringA = Color3.fromRGB(255, 226, 140), ringB = Color3.fromRGB(200, 136, 34),
			hubA = Color3.fromRGB(255, 236, 170), hubB = Color3.fromRGB(220, 156, 40), edge = Color3.fromRGB(90, 54, 14) }
	end
	local w, hub = wheelIcon(parent, size, 3, pal)
	if state == "now" then -- parıltı: iç içe yumuşak halkalar
		for k = 1, 4 do
			ring(w, UDim2.fromScale(0.5, 0.5), size * (0.95 + k * 0.17), Color3.fromRGB(255, 214, 110), 6, 0.45 + k * 0.12, 2)
		end
	end
	local t = label(hub, tostring(l), Enum.Font.FredokaOne, if state == "next" then Color3.fromRGB(220, 230, 240) elseif state == "now" then Color3.fromRGB(255, 220, 120) else Color3.fromRGB(70, 38, 0))
	t.Size = UDim2.new(1, -6, 1, -8)
	t.Position = UDim2.fromOffset(3, 4)
	t.ZIndex = 6
	if state ~= "done" then
		textStroke(t, Color3.fromRGB(10, 20, 34), 1.5)
	end
	return w
end

local rendered = 0

local function renderMap(level)
	rendered = level
	mapScroll:ClearAllChildren()
	local W = math.max(mapScroll.AbsoluteSize.X - 10, 300)
	local maxShow = math.min(Levels.MaxLevel, level + Levels.MapLookahead)
	local y, i, nodes, nowY = 14, 0, {}, 0
	for l = 1, maxShow do
		local z = zoneStarting(l)
		if z then
			local h = Instance.new("Frame")
			h.Position = UDim2.fromOffset(10, y + 6)
			h.Size = UDim2.new(1, -24, 0, ROW_ZONE - 8)
			h.BackgroundColor3 = z.color
			h.BackgroundTransparency = 0.1
			h.ZIndex = 2
			corner(h, UDim.new(0, 10))
			stroke(h, Color3.fromRGB(20, 20, 30), 2, 0.3)
			local t = label(h, z.name, Enum.Font.FredokaOne, Color3.new(1, 1, 1))
			t.Size = UDim2.new(1, -16, 1, -10)
			t.Position = UDim2.fromOffset(8, 5)
			t.ZIndex = 3
			textStroke(t, Color3.fromRGB(20, 20, 30), 2.5)
			h.Parent = mapScroll
			y += ROW_ZONE + 6
		end
		local state = if l < level then "done" elseif l == level then "now" else "next"
		local size = if state == "now" then 70 else 58
		local x = W * 0.5 + math.sin(i * 0.9) * W * 0.3
		i += 1
		local list = items(l)
		local left = x < W / 2 -- kart daha geniş tarafta
		local cw = math.min(if left then W - (x + size / 2 + 14) - 6 else x - size / 2 - 14 - 6, 560)
		local perRow = math.max(1, math.floor((cw - 12 + 8) / (TILE_W + 8)))
		local rows = if #list > 0 then math.ceil(#list / perRow) else 0
		cw = math.min(cw, math.max(250, 16 + math.min(#list, perRow) * (TILE_W + 8) - 8))
		local ch = 38 + rows * (TILE_H + 8) + (if rows > 0 then 4 else 0)
		local rowH = math.max(ch, size) + 26
		local cy = y + rowH / 2

		local c = coin(mapScroll, l, size, state)
		c.Position = UDim2.fromOffset(x, cy)
		table.insert(nodes, { x, cy, state })
		if state == "now" then
			nowY = cy
			local here = label(mapScroll, "YOU", Enum.Font.GothamBlack, GOLD)
			here.AnchorPoint = Vector2.new(0.5, 1)
			here.Position = UDim2.fromOffset(x, cy - size / 2 - 2)
			here.Size = UDim2.fromOffset(60, 16)
			here.ZIndex = 4
			textStroke(here, Color3.fromRGB(40, 20, 0), 1.8)
		end

		local card = Instance.new("Frame")
		card.ZIndex = 2
		card.BackgroundColor3 = Color3.fromRGB(16, 38, 60)
		card.BackgroundTransparency = if state == "next" then 0.25 else 0.06
		corner(card, UDim.new(0, 12))
		stroke(card, if state == "now" then GOLD elseif state == "done" then Color3.fromRGB(196, 150, 70) else Color3.fromRGB(110, 140, 160), if state == "now" then 3 else 2, if state == "next" then 0.4 else 0)
		card.AnchorPoint = Vector2.new(if left then 0 else 1, 0.5)
		card.Size = UDim2.fromOffset(cw, ch)
		card.Position = UDim2.fromOffset(if left then x + size / 2 + 14 else x - size / 2 - 14, cy)
		gradient(card, Color3.fromRGB(255, 255, 255), Color3.fromRGB(200, 210, 220), 90)
		if state == "now" then
			local plq = Instance.new("Frame")
			plq.AnchorPoint = Vector2.new(0.5, 0.5)
			plq.Position = UDim2.new(0.5, 0, 0, -6)
			plq.Size = UDim2.fromOffset(170, 22)
			plq.BackgroundColor3 = Color3.fromRGB(14, 34, 54)
			plq.ZIndex = 6
			corner(plq, UDim.new(0, 6))
			stroke(plq, GOLD, 2)
			local pt = label(plq, "LEVEL REWARDS", Enum.Font.GothamBlack, GOLD)
			pt.Size = UDim2.new(1, -16, 1, -8)
			pt.Position = UDim2.fromOffset(8, 4)
			pt.ZIndex = 7
			plq.Parent = card
		end
		local head = label(card, "LEVEL " .. l, Enum.Font.FredokaOne, if state == "next" then Color3.fromRGB(200, 215, 225) else GOLD)
		head.TextScaled = false
		head.TextSize = 20
		head.Size = UDim2.new(0.4, 0, 0, 24)
		head.Position = UDim2.fromOffset(10, if state == "now" then 11 else 7)
		head.TextXAlignment = Enum.TextXAlignment.Left
		head.ZIndex = 3
		textStroke(head, Color3.fromRGB(30, 16, 0), 1.5)
		local gl = label(card, gifts(l), Enum.Font.GothamBold, if state == "next" then Color3.fromRGB(175, 200, 210) else Color3.fromRGB(255, 220, 120))
		gl.TextScaled = false
		gl.TextSize = 16
		gl.Size = UDim2.new(0.6, -12, 0, 24)
		gl.Position = UDim2.new(0.4, 0, 0, if state == "now" then 11 else 7)
		gl.TextXAlignment = Enum.TextXAlignment.Right
		gl.ZIndex = 3
		if #list > 0 then
			local holder = Instance.new("Frame")
			holder.BackgroundTransparency = 1
			holder.Position = UDim2.fromOffset(8, 38)
			holder.Size = UDim2.new(1, -16, 1, -42)
			holder.ZIndex = 3
			holder.Parent = card
			local grid = Instance.new("UIGridLayout")
			grid.CellSize = UDim2.fromOffset(TILE_W, TILE_H)
			grid.CellPadding = UDim2.fromOffset(8, 8)
			grid.SortOrder = Enum.SortOrder.LayoutOrder
			grid.HorizontalAlignment = if left then Enum.HorizontalAlignment.Left else Enum.HorizontalAlignment.Right
			grid.Parent = holder
			for k, it in list do
				tile(holder, it, state == "next").LayoutOrder = k
			end
		end
		card.Parent = mapScroll
		y += rowH
	end
	-- sis: gerisi gizli
	if maxShow < Levels.MaxLevel then
		local fog = Instance.new("Frame")
		fog.Position = UDim2.fromOffset(0, y)
		fog.Size = UDim2.new(1, 0, 0, ROW_FOG + 30)
		fog.BackgroundColor3 = Color3.fromRGB(210, 225, 230)
		fog.ZIndex = 5
		local fg = Instance.new("UIGradient")
		fg.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.35, 0.35), NumberSequenceKeypoint.new(1, 0.1) })
		fg.Rotation = 90
		fg.Parent = fog
		local t = label(fog, "The rest of the map is lost in the fog...\nReach Level " .. (level + 1) .. " to reveal more", Enum.Font.GothamBold, Color3.fromRGB(30, 50, 66))
		t.TextScaled = false
		t.TextSize = 18
		t.Size = UDim2.new(1, -20, 0, 48)
		t.Position = UDim2.new(0, 10, 1, -58)
		t.ZIndex = 6
		fog.Parent = mapScroll
		table.insert(nodes, { W * 0.5 + math.sin(i * 0.9) * W * 0.3, y + ROW_FOG * 0.45, "next" })
		y += ROW_FOG + 30
	end
	-- kesik çizgili rota: geçilen kısım altın, ileri kısım parlak mavi
	for k = 2, #nodes do
		local p0, p1 = nodes[k - 1], nodes[k]
		local dx, dy = p1[1] - p0[1], p1[2] - p0[2]
		local len = math.sqrt(dx * dx + dy * dy)
		local n = math.floor(len / 20)
		local ahead = p1[3] == "next"
		local col = if ahead then Color3.fromRGB(130, 230, 255) else Color3.fromRGB(255, 222, 120)
		local rot = math.deg(math.atan2(dy, dx))
		for j = 1, n - 1 do
			local t = j / n
			local d = Instance.new("Frame")
			d.AnchorPoint = Vector2.new(0.5, 0.5)
			d.Position = UDim2.fromOffset(p0[1] + dx * t, p0[2] + dy * t)
			d.Size = UDim2.fromOffset(12, 5)
			d.Rotation = rot
			d.BackgroundColor3 = col
			d.BackgroundTransparency = if ahead then 0.2 else 0.05
			d.BorderSizePixel = 0
			d.ZIndex = 1
			corner(d)
			if ahead then
				stroke(d, Color3.fromRGB(130, 230, 255), 2, 0.75)
			end
			d.Parent = mapScroll
		end
	end
	mapScroll.CanvasSize = UDim2.fromOffset(0, y + 14)
	mapScroll.CanvasPosition = Vector2.new(0, math.max(0, nowY - mapScroll.AbsoluteSize.Y * 0.45))
end

function LevelBar.OpenMap()
	if not mapGui then
		buildMap()
	end
	mapGui.Enabled = true
	task.defer(function()
		local lv = math.max(shown.level, 1)
		if lv ~= rendered then
			renderMap(lv)
		end
	end)
end

function LevelBar.Init()
	build()
	setBar(1, 0, 45, false)

	local function apply(d)
		if type(d) == "table" and d.level then
			setBar(d.level, d.xp or 0, d.xpNeed or 0, d.level == shown.level)
		end
	end
	Remotes.Event("DataUpdated").OnClientEvent:Connect(apply)
	task.spawn(function()
		local ok, d = pcall(function()
			return Remotes.Function("GetPlayerData"):InvokeServer()
		end)
		if ok then
			apply(d)
		end
	end)

	Remotes.Event("XPGain").OnClientEvent:Connect(function(amount, reason)
		popGain(amount, reason)
	end)
	Remotes.Event("LevelUp").OnClientEvent:Connect(function(level, info)
		if mapGui and mapGui.Enabled then
			task.defer(renderMap, level)
		end
		if playing then
			table.insert(queue, { level, info or {} })
		else
			playBanner(level, info or {})
		end
	end)
end

return LevelBar
