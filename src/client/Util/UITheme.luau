--!strict

local TweenService = game:GetService("TweenService")

local AudioController = require(script.Parent.Parent.Controllers.AudioController)

-- =============================================================================
-- DESIGN SYSTEM NÁUTICO "MADEIRA, LATÃO & MAR TURQUESA" (ABYSSAL SALVAGE v1.0)
-- Identidade própria artesanal — ZERO paleta cinza/azul padrão de projeto de IA!
-- =============================================================================
local UITheme = {}

UITheme.Colors = table.freeze({
	-- Madeira de Casco / Mogno Naval + Pergaminho Quente + Oceano Profundo
	SurfaceWoodTop = Color3.fromRGB(58, 39, 27),
	SurfaceWoodBot = Color3.fromRGB(34, 22, 15),
	SurfaceDark = Color3.fromRGB(42, 28, 19), -- Madeira naval rica
	SurfaceDeep = Color3.fromRGB(24, 16, 11), -- Casco interno escuro
	CardDark = Color3.fromRGB(21, 52, 62), -- Azul-petróleo oceânico profundo p/ contraste com madeira!
	CardWarm = Color3.fromRGB(68, 47, 32), -- Madeira clara p/ cartões de destaque
	BorderInk = Color3.fromRGB(20, 12, 8), -- Contorno tinta marrom-escuro cartoon
	BorderBrass = Color3.fromRGB(224, 178, 84), -- Latão náutico / ouro envelhecido
	BorderSubtle = Color3.fromRGB(142, 108, 62), -- Borda bronze suave

	-- Acentos Tropicais Vivos (combinam com o mar turquesa e sol de Solis!)
	CyanTop = Color3.fromRGB(45, 212, 191), -- Água turquesa tropical
	CyanBot = Color3.fromRGB(13, 148, 136),
	EmeraldTop = Color3.fromRGB(74, 222, 128), -- Folha de palmeira / positivo
	EmeraldBot = Color3.fromRGB(21, 128, 61),
	GoldTop = Color3.fromRGB(253, 224, 71), -- Ouro de tesouro
	GoldBot = Color3.fromRGB(202, 138, 4),
	PurpleTop = Color3.fromRGB(216, 114, 244), -- Coral bioluminescente / Pérolas
	PurpleBot = Color3.fromRGB(126, 34, 206),
	PinkTop = Color3.fromRGB(251, 113, 133), -- Coral rosa
	PinkBot = Color3.fromRGB(190, 24, 93),
	DangerTop = Color3.fromRGB(248, 113, 113),
	DangerBot = Color3.fromRGB(185, 28, 28),
	White = Color3.fromRGB(255, 249, 236), -- Creme de pergaminho solar (nunca branco hospitalar!)
	Muted = Color3.fromRGB(214, 196, 168), -- Areia quente legível
})

function UITheme.ApplyTextStroke(label: TextLabel | TextButton, thickness: number?): UIStroke
	local stroke = Instance.new("UIStroke")
	stroke.Color = UITheme.Colors.BorderInk
	stroke.Thickness = thickness or 2.0
	stroke.Transparency = 0.08
	stroke.Parent = label
	return stroke
end

function UITheme.ApplyGlossyFrame(
	frame: GuiObject,
	radius: number,
	borderColor: Color3?,
	thickness: number?
): ()
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = frame

	local stroke = Instance.new("UIStroke")
	stroke.Color = borderColor or UITheme.Colors.BorderBrass
	stroke.Thickness = thickness or 2.4
	stroke.Transparency = 0.08
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = frame
end

function UITheme.ApplyGradient(
	target: GuiObject,
	topColor: Color3,
	botColor: Color3,
	rotation: number?
): UIGradient
	local grad = Instance.new("UIGradient")
	grad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, topColor),
		ColorSequenceKeypoint.new(1, botColor),
	})
	grad.Rotation = rotation or 90
	grad.Parent = target
	return grad
end

-- Textura artesanal de pranchas de madeira + rebites de latão nos cantos!
function UITheme.ApplyNauticalPanelTexture(panel: GuiObject, radius: number): ()
	panel.BackgroundColor3 = UITheme.Colors.White
	UITheme.ApplyGradient(panel, UITheme.Colors.SurfaceWoodTop, UITheme.Colors.SurfaceWoodBot, 90)
	UITheme.ApplyGlossyFrame(panel, radius, UITheme.Colors.BorderBrass, 2.8)

	-- Linhas sutis simulando tábuas horizontais de convés naval
	for i = 1, 3 do
		local seam = Instance.new("Frame")
		seam.Name = `WoodSeam_{i}`
		seam.Size = UDim2.new(1, -12, 0, 2)
		seam.Position = UDim2.new(0, 6, i * 0.25, 0)
		seam.BackgroundColor3 = UITheme.Colors.BorderInk
		seam.BackgroundTransparency = 0.72
		seam.BorderSizePixel = 0
		seam.ZIndex = math.max(1, panel.ZIndex)
		seam.Parent = panel
	end

	-- 4 rebites dourados de latão nos cantos (identidade náutica imediata!)
	local corners = {
		UDim2.new(0, 7, 0, 7),
		UDim2.new(1, -13, 0, 7),
		UDim2.new(0, 7, 1, -13),
		UDim2.new(1, -13, 1, -13),
	}
	for idx, cPos in ipairs(corners) do
		local rivet = Instance.new("Frame")
		rivet.Name = `BrassRivet_{idx}`
		rivet.Size = UDim2.fromOffset(6, 6)
		rivet.Position = cPos
		rivet.BackgroundColor3 = UITheme.Colors.BorderBrass
		rivet.BorderSizePixel = 0
		rivet.ZIndex = math.max(2, panel.ZIndex + 1)
		rivet.Parent = panel
		local rc = Instance.new("UICorner")
		rc.CornerRadius = UDim.new(1, 0)
		rc.Parent = rivet
	end
end

function UITheme.AddTopSheen(parent: GuiObject, radius: number): Frame
	local sheen = Instance.new("Frame")
	sheen.Name = "GlossSheen"
	sheen.Size = UDim2.new(1, -6, 0.38, 0)
	sheen.Position = UDim2.fromOffset(3, 2)
	sheen.BackgroundColor3 = Color3.fromRGB(255, 248, 224)
	sheen.BackgroundTransparency = 0.84
	sheen.BorderSizePixel = 0
	sheen.ZIndex = parent.ZIndex
	sheen.Parent = parent

	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, math.max(4, radius - 2))
	c.Parent = sheen
	return sheen
end

-- Efeito mola tátil (squash & stretch + micro-som pop suave) em todo botão interativo
function UITheme.AttachSpring(btn: GuiButton, playSound: boolean?): ()
	local scale = btn:FindFirstChildOfClass("UIScale")
	if not scale then
		scale = Instance.new("UIScale")
		scale.Scale = 1
		scale.Parent = btn
	end
	local uiScale = scale :: UIScale

	btn.MouseEnter:Connect(function()
		TweenService:Create(
			uiScale,
			TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ Scale = 1.04 }
		):Play()
	end)
	btn.MouseLeave:Connect(function()
		TweenService:Create(
			uiScale,
			TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ Scale = 1.0 }
		):Play()
	end)
	btn.MouseButton1Down:Connect(function()
		TweenService:Create(
			uiScale,
			TweenInfo.new(0.07, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ Scale = 0.93 }
		):Play()
	end)
	btn.Activated:Connect(function()
		if playSound ~= false then
			AudioController.PlaySFX("UIClick")
		end
		uiScale.Scale = 0.94
		TweenService:Create(
			uiScale,
			TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
			{ Scale = 1.0 }
		):Play()
	end)
end

-- Botão estilo Náutico Glossy (texto creme nítido em camada separada do UIGradient!)
function UITheme.MakeGlossyButton(
	parent: Instance,
	text: string,
	topColor: Color3,
	botColor: Color3,
	size: UDim2,
	pos: UDim2,
	onClick: () -> (),
	textSize: number?
): TextButton
	local btn = Instance.new("TextButton")
	btn.Size = size
	btn.Position = pos
	btn.BackgroundTransparency = 1
	btn.Text = ""
	btn.AutoButtonColor = false
	btn.Parent = parent

	local bg = Instance.new("Frame")
	bg.Name = "GlossBg"
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	bg.BorderSizePixel = 0
	bg.ZIndex = math.max(1, btn.ZIndex)
	bg.Parent = btn

	UITheme.ApplyGradient(bg, topColor, botColor, 90)
	UITheme.ApplyGlossyFrame(bg, 10, UITheme.Colors.BorderInk, 2.4)
	UITheme.AddTopSheen(bg, 10)

	local isCompact = size.X.Scale == 0 and size.X.Offset > 0 and size.X.Offset <= 38
	local lbl = Instance.new("TextLabel")
	lbl.Name = "Label"
	lbl.Size = if isCompact then UDim2.fromScale(1, 1) else UDim2.new(1, -10, 1, 0)
	lbl.Position = if isCompact then UDim2.new(0, 0, 0, 0) else UDim2.fromOffset(5, 0)
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.FredokaOne
	lbl.TextSize = textSize or 14
	lbl.TextColor3 = UITheme.Colors.White
	lbl.Text = text
	lbl.TextTruncate = if isCompact then Enum.TextTruncate.None else Enum.TextTruncate.AtEnd
	lbl.ZIndex = bg.ZIndex + 1
	lbl.Parent = btn
	UITheme.ApplyTextStroke(lbl, 1.8)

	UITheme.AttachSpring(btn, true)
	btn.Activated:Connect(onClick)
	return btn
end

-- Modal 100% responsivo p/ Mobile (844x390) e Desktop (nunca corta nas bordas!)
function UITheme.ApplyResponsiveModal(modal: Frame, maxW: number, maxH: number): ()
	modal.AnchorPoint = Vector2.new(0.5, 0.5)
	modal.Position = UDim2.fromScale(0.5, 0.5)
	modal.Size = UDim2.fromScale(0.88, 0.80)

	local constraint = modal:FindFirstChildOfClass("UISizeConstraint")
	if not constraint then
		constraint = Instance.new("UISizeConstraint")
		constraint.Parent = modal
	end
	local sizeConstraint = constraint :: UISizeConstraint
	sizeConstraint.MaxSize = Vector2.new(maxW, maxH)
	sizeConstraint.MinSize = Vector2.new(300, 240)
end

return UITheme
