--!nonstrict
-- Enchant görselleri (client, sadece arayüz). Görsel yüklemeye gerek yok: Roblox'un yerleşik dokuları
-- (ateş, duman, parıltı) renklendirilip hareket ettirilir, önüne eşyanın 3D modeli konur.
--   EnchantVisual.Style(kind, itemId, level)      -> tema adı, renk
--   EnchantVisual.Emblem(parent, style, color, level, zIndex) -> temaya özel animasyonlu amblem (Frame)
--   EnchantVisual.BuildItem(kind, itemId)         -> eşyanın 3D modeli (ortalanmış, çapraz duruşta)
--   EnchantVisual.ItemViewport(parent, model, zIndex) -> modeli gösteren ViewportFrame
--     Not: ViewportFrame ilk çizimde birkaç saniye gecikebilir; hızlı kayan makarada kullanılmaz, sadece durağan yerlerde.
-- Kullananlar: UI/EnchantUI (masa önizlemesi, makara kutuları, sonuç kartı)
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = Shared:WaitForChild("Config")
local Swords = require(Config:WaitForChild("Swords"))
local SwordModelBuilder = require(Shared:WaitForChild("SwordModelBuilder"))
local RodModelBuilder = require(Shared:WaitForChild("RodModelBuilder"))

local EnchantVisual = {}

local FIRE = "rbxasset://textures/particles/fire_main.dds"
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local SPARKLE = "rbxasset://textures/particles/sparkles_main.dds"

local STEEL = Color3.fromRGB(235, 240, 255)
local ROD = Color3.fromRGB(80, 200, 255)
local WHITE = Color3.new(1, 1, 1)

-- Tema katmanları: { doku, büyüklük, saydamlık, hareket, hız, renk karışımı? }
--   spin = döner · pulse = nefes alır · jitter = kıvılcım gibi sıçrar · flicker = alev gibi titrer
--   rise = yukarı süzülür · wave = dalga gibi sallanır
--   renk karışımı: katman rengi tema renginin bu renge doğru yarı yarıya karışımı (yoksa tema rengi)
-- 1. katman her temada büyük parıltı halesi (koyu zeminde canlı görünsün diye). Seviye 1-3'te ilk 2 katman, 4+ hepsi.
local YELLOW = Color3.fromRGB(255, 225, 90)
local STYLES = {
	Steel = { -- Sharpness (her kılıçta 1. seviye): çelik parıltısı
		{ SPARKLE, 1.5, 0.35, "spin", 0.3 },
		{ SPARKLE, 0.8, 0.15, "pulse", 3, WHITE },
		{ SPARKLE, 0.5, 0.3, "spin", -1.4, WHITE },
	},
	Scrap = { -- Rusty Cutlass: turuncu kıvılcımlar
		{ SPARKLE, 1.5, 0.3, "pulse", 2 },
		{ SPARKLE, 0.8, 0.1, "jitter", 14, YELLOW },
		{ SPARKLE, 0.5, 0.15, "jitter", 18, YELLOW },
	},
	Frost = { -- Steel Cutlass: buz parıltısı
		{ SPARKLE, 1.5, 0.3, "spin", 0.25 },
		{ SPARKLE, 0.9, 0.15, "spin", -0.6, WHITE },
		{ SMOKE, 1.2, 0.6, "pulse", 1, WHITE },
	},
	Powder = { -- Captain's Cutlass: alev. Ateş dokusu arayüzde sönük kalıyor (3D'de ışık ekleyerek parlıyor);
		-- bu yüzden parıltı halesi + titreyen 🔥 (testte en temiz görünen)
		{ SPARKLE, 1.6, 0.15, "pulse", 2.5, YELLOW },
		{ "text:🔥", 0.62, 0, "flame", 7 },
		{ SPARKLE, 0.4, 0.2, "rise", 1.6, YELLOW },
		{ SPARKLE, 0.3, 0.3, "rise", 2.1, YELLOW },
	},
	Curse = { -- Bone Cleaver: hayalet dumanı
		{ SPARKLE, 1.5, 0.3, "pulse", 1.5 },
		{ SMOKE, 1.1, 0.25, "spin", 0.3 },
		{ SMOKE, 0.8, 0.2, "spin", -0.5, WHITE },
	},
	Tide = { -- Tidecaller: dalga
		{ SPARKLE, 1.5, 0.3, "spin", 0.4 },
		{ SMOKE, 1.0, 0.3, "wave", 1.4 },
		{ SPARKLE, 0.45, 0.25, "rise", 1.2, WHITE },
	},
	Rod = { -- oltalar: su kabarcıkları
		{ SPARKLE, 1.4, 0.3, "pulse", 2 },
		{ SPARKLE, 0.8, 0.15, "rise", 1.2, WHITE },
		{ SMOKE, 1.0, 0.5, "wave", 1 },
	},
}

-- Her enchant'ın ikonu (rozet). Roblox yeni emojileri göstermiyor: hepsi eski, her yerde görünen emojiler.
local ICONS = {
	Sharpness = "🗡️",
	-- Rusty Cutlass
	Jagged = "🔪", Scavenger = "💰", Quickdraw = "⚡", Brawler = "👊", LuckyHook = "🍀", Tetanus = "☠️",
	-- Steel Cutlass
	Chill = "💨", IceEdge = "❄️", FrostGuard = "🛡️", IceShard = "💎", Shatter = "💥", Permafrost = "⛄",
	-- Captain's Cutlass
	Ember = "🔥", PowderBurn = "♨️", Flintlock = "🔫", Broadside = "💣", PowderKeg = "💥", DragonsBreath = "🐉",
	-- Bone Cleaver
	Leech = "🦇", Hex = "🔮", Dread = "😱", SoulHarvest = "👻", PhantomStep = "🌫️", UndyingCrew = "💀",
	-- Tidecaller
	Riptide = "🌀", SeaSpray = "💦", Stormcall = "⛈️", TidalWave = "🌊", FishersBlessing = "🐟", KrakensWrath = "🐙",
	-- Oltalar
	Lure = "🎣", Luck = "🍀", Strength = "💪", Shiny = "✨", DoubleCatch = "🐠", PearlFinder = "🦪", KrakensCall = "🐙",
}

function EnchantVisual.Icon(enchantId: string?): string
	return enchantId and ICONS[enchantId] or "✨"
end

-- Yuvarlak ikon rozeti (nadirlik renginde çerçeve). Dönüş: rozet, içindeki yazı (ikon değiştirmek için)
function EnchantVisual.Badge(parent: Instance, enchantId: string?, color: Color3, sizePx: number, zIndex: number?): (Frame, TextLabel)
	local z = zIndex or 1
	local b = Instance.new("Frame")
	b.Name = "Badge"
	b.AnchorPoint = Vector2.new(1, 0)
	b.Position = UDim2.new(1, -2, 0, 2)
	b.Size = UDim2.fromOffset(sizePx, sizePx)
	b.BackgroundColor3 = color:Lerp(Color3.new(0, 0, 0), 0.45)
	b.ZIndex = z
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0.5, 0)
	c.Parent = b
	local s = Instance.new("UIStroke")
	s.Name = "Ring"
	s.Color = color
	s.Thickness = 2
	s.Parent = b
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.AnchorPoint = Vector2.new(0.5, 0.5)
	t.Position = UDim2.fromScale(0.5, 0.52)
	t.Size = UDim2.fromScale(0.72, 0.72)
	t.TextScaled = true
	t.Text = EnchantVisual.Icon(enchantId)
	t.ZIndex = z + 1
	t.Parent = b
	b.Parent = parent
	return b, t
end

-- Eşyanın enchant teması ve rengi. Kılıçta 1. seviye (Sharpness) çelik görünür.
function EnchantVisual.Style(kind: string, itemId: string, level: number?): (string, Color3)
	if kind == "Rod" then
		return "Rod", ROD
	end
	if level == 1 then
		return "Steel", STEEL
	end
	local def = Swords.Defs[itemId]
	return def and def.theme or "Steel", def and def.themeColor or STEEL
end

-- ---------- amblem (tek döngüde güncellenir) ----------
local active = {}
local loop = nil

local function update()
	local now = os.clock()
	for i = #active, 1, -1 do
		local e = active[i]
		if not e.holder.Parent then
			table.remove(active, i)
			continue
		end
		local t = now - e.t0
		for _, L in e.layers do
			local img, s, base, sp, ph = L.img, L.size, L.base, L.speed, L.phase
			if L.kind == "spin" then
				img.Rotation = ph * 57 + t * sp * 60
			elseif L.kind == "pulse" then
				local w = math.sin(t * sp + ph)
				img.ImageTransparency = math.clamp(base + 0.15 * w, 0, 1)
				img.Size = UDim2.fromScale(s * (1 + 0.06 * w), s * (1 + 0.06 * w))
			elseif L.kind == "jitter" then
				if now >= L.next then
					L.next = now + 1 / sp
					img.Rotation = math.random(0, 360)
					img.Position = UDim2.fromScale(0.5 + (math.random() - 0.5) * 0.12, 0.5 + (math.random() - 0.5) * 0.12)
					img.ImageTransparency = math.clamp(base + math.random() * 0.25, 0, 1)
				end
			elseif L.kind == "flicker" then
				local n = math.noise(t * sp * 0.3, ph)
				img.Size = UDim2.fromScale(s * (1 + 0.08 * n), s * (1.1 + 0.14 * math.sin(t * sp + ph)))
				img.Position = UDim2.fromScale(0.5, 0.48 - 0.03 * math.sin(t * sp * 0.7 + ph))
				img.ImageTransparency = math.clamp(base + 0.12 * n, 0, 1)
			elseif L.kind == "rise" then
				local k = (t * sp * 0.35 + ph) % 1
				img.Position = UDim2.fromScale(0.5 + 0.1 * math.sin(ph * 7 + t * 2), 0.8 - 0.6 * k)
				img.ImageTransparency = math.clamp(base + 0.6 * k, 0, 1)
			elseif L.kind == "flame" then -- yazı katmanı (🔥): sallanır ve nefes alır
				img.Rotation = 4 * math.sin(t * sp * 0.85 + ph)
				img.Size = UDim2.fromScale(s * (1 + 0.05 * math.sin(t * sp * 1.3 + ph)), s * (1 + 0.08 * math.sin(t * sp + ph)))
			elseif L.kind == "wave" then
				img.Position = UDim2.fromScale(0.5 + 0.08 * math.sin(t * sp + ph), 0.5)
				img.Rotation = 12 * math.sin(t * sp * 0.8 + ph)
			end
		end
	end
	if #active == 0 and loop then
		loop:Disconnect()
		loop = nil
	end
end

-- Temaya özel animasyonlu amblem. level 1..7: seviye arttıkça daha parlak, büyük ve çok katmanlı.
function EnchantVisual.Emblem(parent: Instance, style: string, color: Color3, level: number?, zIndex: number?): Frame
	local lv = level or 1
	local k = math.clamp((lv - 1) / 6, 0, 1)
	local holder = Instance.new("Frame")
	holder.Name = "Emblem"
	holder.BackgroundTransparency = 1
	holder.Size = UDim2.fromScale(1, 1)
	holder.ZIndex = zIndex or 1
	local spec = STYLES[style] or STYLES.Steel
	local count = if lv >= 4 then #spec else math.min(2, #spec)
	local layers = {}
	for i = 1, count do
		local L = spec[i]
		local s = L[2] * (0.85 + 0.3 * k)
		local base = math.clamp(L[3] + (1 - k) * 0.25, 0, 0.95)
		local img
		if string.sub(L[1], 1, 5) == "text:" then
			-- yazı / emoji katmanı (örn. 🔥)
			img = Instance.new("TextLabel")
			img.BackgroundTransparency = 1
			img.Text = string.sub(L[1], 6)
			img.TextScaled = true
			img.TextTransparency = base
		else
			img = Instance.new("ImageLabel")
			img.BackgroundTransparency = 1
			img.Image = L[1]
			img.ImageColor3 = if L[6] then color:Lerp(L[6], 0.5) else color
			img.ImageTransparency = base
		end
		img.AnchorPoint = Vector2.new(0.5, 0.5)
		img.Position = UDim2.fromScale(0.5, 0.5)
		img.Size = UDim2.fromScale(s, s)
		img.ZIndex = zIndex or 1
		img.Parent = holder
		table.insert(layers, { img = img, size = s, base = base, kind = L[4], speed = L[5], phase = math.random() * 6, next = 0 })
	end
	holder.Parent = parent
	table.insert(active, { holder = holder, layers = layers, t0 = os.clock() })
	if not loop then
		loop = RunService.RenderStepped:Connect(update)
	end
	return holder
end

-- ---------- 3D eşya ----------
-- Kılıç çapraz (namlu sağ üste), olta yan yatık. Model orijinde ortalanır.
function EnchantVisual.BuildItem(kind: string, itemId: string): Model?
	local ok, m = pcall(function()
		return if kind == "Sword" then SwordModelBuilder.Build(itemId) else RodModelBuilder.Build(itemId)
	end)
	if not ok or not m then
		return nil
	end
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
		end
	end
	local base = if kind == "Sword" then CFrame.Angles(0, 0, math.rad(-45)) else CFrame.Angles(0, math.rad(90), 0) * CFrame.Angles(0, 0, math.rad(35))
	m:PivotTo(base)
	local cf = m:GetBoundingBox()
	m:PivotTo(m:GetPivot() - cf.Position)
	return m
end

function EnchantVisual.ItemViewport(parent: Instance, model: Model?, zIndex: number?): ViewportFrame
	local vp = Instance.new("ViewportFrame")
	vp.BackgroundTransparency = 1
	vp.Size = UDim2.fromScale(1, 1)
	vp.ZIndex = zIndex or 1
	vp.Ambient = Color3.fromRGB(200, 200, 210)
	vp.LightColor = WHITE
	vp.LightDirection = Vector3.new(-1, -1, -1)
	local cam = Instance.new("Camera")
	cam.FieldOfView = 40
	cam.Parent = vp
	vp.CurrentCamera = cam
	if model then
		local _, size = model:GetBoundingBox()
		cam.CFrame = CFrame.lookAt(Vector3.new(0, 0, size.Magnitude * 1.2), Vector3.zero) -- kutudan taşmasın
		model.Parent = vp
	end
	vp.Parent = parent
	return vp
end

return EnchantVisual
