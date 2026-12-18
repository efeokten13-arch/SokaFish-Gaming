-- Küçük etkileşim kutuları (Ege, 13 Ara: "E / B tuşları biraz ufalsın").
-- Tüm ProximityPrompt'lar bu istemcide Custom stile çevrilir ve Roblox'un varsayılan kutusunun
-- yaklaşık %65'i boyutunda, aynı görünümde bir kutu çizilir. Tuşla tetikleme Roblox'ta kalır;
-- dokunmatik/fare için kutuya basınca InputHoldBegin/End çağrılır. Basılı tutma süresi halka dolarak gösterilir.

local ProximityPromptService = game:GetService("ProximityPromptService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local Players = game:GetService("Players")

local PromptStyle = {}

local S = 0.65 -- varsayılan boyuta göre ölçek
local H = math.floor(72 * S) -- kutu yüksekliği
local KEY = math.floor(52 * S) -- tuş dairesi

local GAMEPAD_NAMES = {
	[Enum.KeyCode.ButtonX] = "X",
	[Enum.KeyCode.ButtonY] = "Y",
	[Enum.KeyCode.ButtonA] = "A",
	[Enum.KeyCode.ButtonB] = "B",
}

local function keyText(prompt: ProximityPrompt, inputType: Enum.ProximityPromptInputType): string
	if inputType == Enum.ProximityPromptInputType.Gamepad then
		return GAMEPAD_NAMES[prompt.GamepadKeyCode] or prompt.GamepadKeyCode.Name
	elseif inputType == Enum.ProximityPromptInputType.Touch then
		return "👆"
	end
	local k = prompt.KeyboardKeyCode
	local s = UserInputService:GetStringForKeyCode(k)
	if s == nil or s == "" then
		s = k.Name
	end
	return string.upper(s)
end

local function make(class: string, props: { [string]: any }, parent: Instance?)
	local o = Instance.new(class)
	for k, v in props do
		(o :: any)[k] = v
	end
	o.Parent = parent
	return o
end

local function build(prompt: ProximityPrompt, inputType: Enum.ProximityPromptInputType, gui: Instance)
	local bb = make("BillboardGui", {
		Name = "Prompt",
		AlwaysOnTop = true,
		Active = true,
		ResetOnSpawn = false,
		Size = UDim2.fromOffset(10, H),
		SizeOffset = Vector2.new(prompt.UIOffset.X / 100, prompt.UIOffset.Y / 100),
		Adornee = prompt.Parent,
	}, nil)

	local frame = make("TextButton", {
		Name = "Frame",
		AutoButtonColor = false,
		Text = "",
		BackgroundColor3 = Color3.fromRGB(20, 20, 20),
		BackgroundTransparency = 0.25,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
	}, bb)
	make("UICorner", { CornerRadius = UDim.new(0, math.floor(10 * S)) }, frame)
	local scale = make("UIScale", { Scale = 0.85 }, frame)

	-- tuş dairesi + ilerleme halkası
	local pad = math.floor((H - KEY) / 2)
	local keyBg = make("Frame", {
		Name = "KeyBg",
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		BackgroundTransparency = 0.82,
		Position = UDim2.fromOffset(pad, pad),
		Size = UDim2.fromOffset(KEY, KEY),
	}, frame)
	make("UICorner", { CornerRadius = UDim.new(1, 0) }, keyBg)
	local ring = make("UIStroke", { Color = Color3.fromRGB(255, 255, 255), Thickness = 2, Transparency = 0.75 }, keyBg)
	local keyBox = make("Frame", {
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(math.floor(KEY * 0.62), math.floor(KEY * 0.62)),
	}, keyBg)
	make("UICorner", { CornerRadius = UDim.new(0, 4) }, keyBox)
	make("UIStroke", { Color = Color3.fromRGB(255, 255, 255), Thickness = 1.5 }, keyBox)
	make("TextLabel", {
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Font = Enum.Font.GothamMedium,
		TextScaled = true,
		TextColor3 = Color3.fromRGB(255, 255, 255),
		Text = keyText(prompt, inputType),
	}, keyBox)
	-- basılı tutma: dairenin ortasından büyüyen dolgu
	local fill = make("Frame", {
		Name = "Fill",
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		BackgroundTransparency = 0.6,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0, 0),
		ZIndex = 0,
	}, keyBg)
	make("UICorner", { CornerRadius = UDim.new(1, 0) }, fill)

	local textX = pad + KEY + math.floor(12 * S)
	local objText = make("TextLabel", {
		Name = "ObjectText",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(textX, math.floor(H * 0.16)),
		Size = UDim2.new(1, -textX, 0, math.floor(H * 0.28)),
		Font = Enum.Font.GothamMedium,
		TextSize = math.floor(19 * S + 1),
		TextColor3 = Color3.fromRGB(200, 200, 200),
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = prompt.ObjectText,
	}, frame)
	local actText = make("TextLabel", {
		Name = "ActionText",
		BackgroundTransparency = 1,
		Position = UDim2.new(0, textX, 0, 0),
		Size = UDim2.new(1, -textX, 1, 0),
		Font = Enum.Font.GothamMedium,
		TextSize = math.floor(28 * S + 1),
		TextColor3 = Color3.fromRGB(255, 255, 255),
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = prompt.ActionText,
	}, frame)

	local function relayout()
		objText.Text = prompt.ObjectText
		actText.Text = prompt.ActionText
		local hasObj = prompt.ObjectText ~= ""
		objText.Visible = hasObj
		actText.Position = UDim2.new(0, textX, 0, hasObj and math.floor(H * 0.2) or 0)
		actText.Size = UDim2.new(1, -textX, hasObj and 0.7 or 1, 0)
		local w1 = game:GetService("TextService"):GetTextSize(prompt.ActionText, actText.TextSize, actText.Font, Vector2.new(1000, 100)).X
		local w2 = hasObj and game:GetService("TextService"):GetTextSize(prompt.ObjectText, objText.TextSize, objText.Font, Vector2.new(1000, 100)).X or 0
		bb.Size = UDim2.fromOffset(textX + math.max(w1, w2) + math.floor(24 * S), H)
	end
	relayout()

	local conns = {}
	table.insert(conns, prompt:GetPropertyChangedSignal("ActionText"):Connect(relayout))
	table.insert(conns, prompt:GetPropertyChangedSignal("ObjectText"):Connect(relayout))

	local holdTween
	table.insert(conns, prompt.PromptButtonHoldBegan:Connect(function()
		if prompt.HoldDuration > 0 then
			fill.Size = UDim2.fromScale(0, 0)
			holdTween = TweenService:Create(fill, TweenInfo.new(prompt.HoldDuration, Enum.EasingStyle.Linear), { Size = UDim2.fromScale(1, 1) })
			holdTween:Play()
			ring.Transparency = 0.3
		end
	end))
	table.insert(conns, prompt.PromptButtonHoldEnded:Connect(function()
		if holdTween then
			holdTween:Cancel()
			holdTween = nil
		end
		fill.Size = UDim2.fromScale(0, 0)
		ring.Transparency = 0.75
	end))
	table.insert(conns, prompt.Triggered:Connect(function()
		TweenService:Create(scale, TweenInfo.new(0.08), { Scale = 0.92 }):Play()
		task.delay(0.08, function()
			TweenService:Create(scale, TweenInfo.new(0.1), { Scale = 1 }):Play()
		end)
	end))

	-- dokunmatik / fare ile basma
	if inputType == Enum.ProximityPromptInputType.Touch or prompt.ClickablePrompt then
		frame.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
				prompt:InputHoldBegin()
			end
		end)
		frame.InputEnded:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
				prompt:InputHoldEnd()
			end
		end)
	end

	bb.Parent = gui
	TweenService:Create(scale, TweenInfo.new(0.12, Enum.EasingStyle.Back), { Scale = 1 }):Play()

	return function()
		for _, c in conns do
			c:Disconnect()
		end
		if holdTween then
			holdTween:Cancel()
		end
		bb:Destroy()
	end
end

local function makeCustom(p: Instance)
	if p:IsA("ProximityPrompt") and p.Style == Enum.ProximityPromptStyle.Default then
		p.Style = Enum.ProximityPromptStyle.Custom
		p:SetAttribute("SmallPrompt", true)
	end
end

function PromptStyle.Init()
	-- BillboardGui'ler ScreenGui içinde çizilmez; PlayerGui altında bir klasörde durur
	local gui = Instance.new("Folder")
	gui.Name = "SmallPrompts"
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	for _, d in workspace:GetDescendants() do
		makeCustom(d)
	end
	workspace.DescendantAdded:Connect(makeCustom)

	local active = {}
	ProximityPromptService.PromptShown:Connect(function(prompt, inputType)
		if not prompt:GetAttribute("SmallPrompt") then
			return
		end
		if active[prompt] then
			active[prompt]()
		end
		active[prompt] = build(prompt, inputType, gui)
		prompt.PromptHidden:Once(function()
			if active[prompt] then
				active[prompt]()
				active[prompt] = nil
			end
		end)
	end)
end

return PromptStyle
