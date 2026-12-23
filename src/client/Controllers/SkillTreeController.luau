--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local SkillTreeConfig = require(ReplicatedStorage.Shared.Config.SkillTreeConfig)
local UITheme = require(script.Parent.Parent.Util.UITheme)
local DeviceController = require(script.Parent.DeviceController)
local StateController = require(script.Parent.StateController)
local AudioController = require(script.Parent.AudioController)

local SkillTreeController = {}

local overlayFrame: Frame? = nil
local pearlsBannerLbl: TextLabel? = nil
local canvasFrame: Frame? = nil
local detailTitleLbl: TextLabel? = nil
local detailDescLbl: TextLabel? = nil
local unlockBtn: TextButton? = nil
local selectedNodeId: string? = "Core"

local HEX_STEP_X = 76
local HEX_STEP_Y = 66

local function axialToPixel(q: number, r: number): (number, number)
	local x = HEX_STEP_X * (q + r * 0.5)
	local y = HEX_STEP_Y * r
	return x, y
end

local function isNodeVisible(
	node: SkillTreeConfig.SkillNodeDef,
	unlocked: { [string]: boolean }
): (boolean, boolean)
	if unlocked[node.Id] then
		return true, true
	end
	if not node.ParentId or unlocked[node.ParentId] then
		-- Nó na fronteira: visível e comprável!
		return true, false
	end
	-- Além da fronteira: Fog of War ("?") — gera curiosidade!
	return false, false
end

local function renderTree(): ()
	local profile = StateController.GetProfile()
	if not profile or not canvasFrame or not pearlsBannerLbl then
		return
	end

	local unlocked = profile.Progression.UnlockedSkills or { Core = true }
	local pearls = profile.Currency.Pearls or 0
	pearlsBannerLbl.Text = `⭐  {pearls} Pérolas`

	for _, child in ipairs(canvasFrame:GetChildren()) do
		child:Destroy()
	end

	local centerX = 270
	local centerY = 175

	-- 1. Linhas de conexão entre nós (pai -> filho)
	for _, node in ipairs(SkillTreeConfig.List) do
		if node.ParentId then
			local parent = SkillTreeConfig.ById[node.ParentId]
			if parent then
				local x1, y1 = axialToPixel(parent.Q, parent.R)
				local x2, y2 = axialToPixel(node.Q, node.R)
				local dx = x2 - x1
				local dy = y2 - y1
				local dist = math.sqrt(dx * dx + dy * dy)
				local midX = centerX + (x1 + x2) * 0.5
				local midY = centerY + (y1 + y2) * 0.5
				local angle = math.deg(math.atan2(dy, dx))

				local line = Instance.new("Frame")
				line.Name = `Link_{node.Id}`
				line.AnchorPoint = Vector2.new(0.5, 0.5)
				line.Size = UDim2.fromOffset(dist, 5)
				line.Position = UDim2.fromOffset(midX, midY)
				line.Rotation = angle
				line.BorderSizePixel = 0
				line.ZIndex = 1
				line.BackgroundColor3 = if unlocked[node.Id]
					then Color3.fromHex(node.ColorHex)
					elseif unlocked[parent.Id] then UITheme.Colors.BorderSubtle
					else Color3.fromRGB(16, 40, 50)
				line.Parent = canvasFrame
			end
		end
	end

	-- 2. Nós hexagonais (estilizados em formato pílula octogonal/hex + Fog of War "?")
	for _, node in ipairs(SkillTreeConfig.List) do
		local revealed, owned = isNodeVisible(node, unlocked)
		local canAfford = revealed and not owned and pearls >= node.CostPearls
		local px, py = axialToPixel(node.Q, node.R)

		local btn = Instance.new("TextButton")
		btn.Name = `Node_{node.Id}`
		btn.AnchorPoint = Vector2.new(0.5, 0.5)
		btn.Size = UDim2.fromOffset(64, 58)
		btn.Position = UDim2.fromOffset(centerX + px, centerY + py)
		btn.AutoButtonColor = false
		btn.Text = ""
		btn.ZIndex = 3
		btn.Parent = canvasFrame

		local nodeColor = if owned
			then Color3.fromHex(node.ColorHex)
			elseif revealed then UITheme.Colors.CardDark
			else Color3.fromRGB(14, 34, 42)
		local borderCol = if selectedNodeId == node.Id
			then UITheme.Colors.White
			elseif owned then Color3.fromHex(node.ColorHex)
			elseif canAfford then UITheme.Colors.GoldTop
			else UITheme.Colors.BorderSubtle

		btn.BackgroundColor3 = nodeColor
		UITheme.ApplyGlossyFrame(btn, 16, borderCol, if selectedNodeId == node.Id then 3.2 else 2.4)
		if owned or canAfford then
			UITheme.AddTopSheen(btn, 16)
		end

		local iconLbl = Instance.new("TextLabel")
		iconLbl.Size = UDim2.new(1, 0, 0, 28)
		iconLbl.Position = UDim2.fromOffset(0, 6)
		iconLbl.BackgroundTransparency = 1
		iconLbl.Font = Enum.Font.FredokaOne
		iconLbl.TextSize = if revealed then 21 else 24
		iconLbl.TextColor3 = if revealed
			then Color3.fromRGB(255, 255, 255)
			else Color3.fromRGB(100, 116, 139)
		iconLbl.Text = if revealed then node.Icon else "?"
		iconLbl.ZIndex = 4
		iconLbl.Parent = btn
		UITheme.ApplyTextStroke(iconLbl, 1.5)

		local subLbl = Instance.new("TextLabel")
		subLbl.Size = UDim2.new(1, -6, 0, 18)
		subLbl.Position = UDim2.fromOffset(3, 36)
		subLbl.BackgroundTransparency = 1
		subLbl.Font = Enum.Font.GothamBold
		subLbl.TextSize = 10
		subLbl.TextColor3 = if owned
			then Color3.fromRGB(255, 255, 255)
			elseif canAfford then Color3.fromRGB(253, 224, 71)
			else Color3.fromRGB(148, 163, 184)
		subLbl.Text = if owned then "ATIVO" elseif revealed then `⭐{node.CostPearls}` else "???"
		subLbl.ZIndex = 4
		subLbl.Parent = btn
		UITheme.ApplyTextStroke(subLbl, 1.2)

		UITheme.AttachSpring(btn, true)
		btn.Activated:Connect(function()
			selectedNodeId = node.Id
			renderTree()
		end)
	end

	-- 3. Rodapé de detalhe & compra do nó selecionado
	local sel = if selectedNodeId
		then SkillTreeConfig.ById[selectedNodeId]
		else SkillTreeConfig.ById.Core
	if sel and detailTitleLbl and detailDescLbl and unlockBtn then
		local revealed, owned = isNodeVisible(sel, unlocked)
		local btnLbl = unlockBtn:FindFirstChild("Label")
		if not revealed then
			detailTitleLbl.Text = "❓ Melhoria Misteriosa"
			detailDescLbl.Text = "Desbloqueie o nó anterior conectado para revelar este poder!"
			unlockBtn.Visible = false
		elseif owned then
			detailTitleLbl.Text = `{sel.Icon} {sel.Name}  (✓ Ativo)`
			detailDescLbl.Text = sel.Description
			unlockBtn.Visible = false
		else
			detailTitleLbl.Text = `{sel.Icon} {sel.Name}  ·  Custo: ⭐ {sel.CostPearls}`
			detailDescLbl.Text = sel.Description
			unlockBtn.Visible = true
			if btnLbl and btnLbl:IsA("TextLabel") then
				btnLbl.Text = `DESBLOQUEAR (⭐{sel.CostPearls})`
			end
		end
	end
end

function SkillTreeController.Toggle(): ()
	if not overlayFrame then
		return
	end
	overlayFrame.Visible = not overlayFrame.Visible
	if overlayFrame.Visible then
		renderTree()
	end
end

function SkillTreeController.Open(): ()
	if not overlayFrame then
		return
	end
	overlayFrame.Visible = true
	renderTree()
end

function SkillTreeController.Close(): ()
	if overlayFrame then
		overlayFrame.Visible = false
	end
end

local function buildUI(): ()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	local gui = Instance.new("ScreenGui")
	gui.Name = "SkillTreeUI"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = false
	gui.DisplayOrder = 15
	gui.Parent = playerGui
	DeviceController.ApplyResponsiveScale(gui)

	local modal = Instance.new("Frame")
	modal.Name = "SkillTreeModal"
	modal.Visible = false
	modal.Parent = gui
	UITheme.ApplyResponsiveModal(modal, 560, 440)
	UITheme.ApplyNauticalPanelTexture(modal, 18)
	overlayFrame = modal

	-- Cabeçalho Náutico Glossy com saldo de Pérolas
	local header = Instance.new("Frame")
	header.Size = UDim2.new(1, 0, 0, 48)
	header.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	header.ZIndex = 3
	header.Parent = modal
	UITheme.ApplyGradient(header, Color3.fromRGB(76, 52, 34), Color3.fromRGB(42, 28, 19), 90)
	UITheme.ApplyGlossyFrame(header, 16, UITheme.Colors.BorderBrass, 2.2)

	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(0.58, 0, 1, 0)
	title.Position = UDim2.fromOffset(14, 0)
	title.BackgroundTransparency = 1
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Font = Enum.Font.FredokaOne
	title.TextSize = 18
	title.TextColor3 = UITheme.Colors.White
	title.Text = "🌟 Árvore de Evolução"
	title.Parent = header
	UITheme.ApplyTextStroke(title, 2)

	local pLbl = Instance.new("TextLabel")
	pLbl.Size = UDim2.fromOffset(140, 30)
	pLbl.Position = UDim2.new(1, -192, 0.5, -15)
	pLbl.BackgroundColor3 = UITheme.Colors.SurfaceDeep
	pLbl.Font = Enum.Font.FredokaOne
	pLbl.TextSize = 14
	pLbl.TextColor3 = UITheme.Colors.GoldTop
	pLbl.Text = "⭐  0 Pérolas"
	pLbl.Parent = header
	UITheme.ApplyGlossyFrame(pLbl, 10, UITheme.Colors.GoldTop, 1.8)
	UITheme.ApplyTextStroke(pLbl, 1.4)
	pearlsBannerLbl = pLbl

	UITheme.MakeGlossyButton(
		header,
		"X",
		UITheme.Colors.DangerTop,
		UITheme.Colors.DangerBot,
		UDim2.fromOffset(34, 34),
		UDim2.new(1, -42, 0.5, -17),
		function()
			modal.Visible = false
		end,
		16
	)

	-- Área rolável da Grade Hexagonal (funciona perfeito no dedo em celulares!)
	local scroll = Instance.new("ScrollingFrame")
	scroll.Size = UDim2.new(1, -16, 1, -138)
	scroll.Position = UDim2.fromOffset(8, 54)
	scroll.BackgroundColor3 = UITheme.Colors.SurfaceDeep
	scroll.BackgroundTransparency = 0.25
	scroll.CanvasSize = UDim2.fromOffset(540, 420)
	scroll.ScrollBarThickness = 5
	scroll.Parent = modal
	UITheme.ApplyGlossyFrame(scroll, 12, UITheme.Colors.BorderSubtle, 1.6)

	local canvas = Instance.new("Frame")
	canvas.Size = UDim2.fromOffset(540, 420)
	canvas.BackgroundTransparency = 1
	canvas.Parent = scroll
	canvasFrame = canvas

	-- Rodapé de inspeção + botão de compra
	local footer = Instance.new("Frame")
	footer.Size = UDim2.new(1, -16, 0, 74)
	footer.Position = UDim2.new(0, 8, 1, -80)
	footer.BackgroundColor3 = UITheme.Colors.CardDark
	footer.Parent = modal
	UITheme.ApplyGlossyFrame(footer, 12, UITheme.Colors.BorderSubtle, 1.8)

	local dTitle = Instance.new("TextLabel")
	dTitle.Size = UDim2.new(1, -184, 0, 24)
	dTitle.Position = UDim2.fromOffset(12, 8)
	dTitle.BackgroundTransparency = 1
	dTitle.TextXAlignment = Enum.TextXAlignment.Left
	dTitle.Font = Enum.Font.FredokaOne
	dTitle.TextSize = 15
	dTitle.TextColor3 = UITheme.Colors.GoldTop
	dTitle.Text = ""
	dTitle.Parent = footer
	UITheme.ApplyTextStroke(dTitle, 1.5)
	detailTitleLbl = dTitle

	local dDesc = Instance.new("TextLabel")
	dDesc.Size = UDim2.new(1, -184, 0, 36)
	dDesc.Position = UDim2.fromOffset(12, 32)
	dDesc.BackgroundTransparency = 1
	dDesc.TextXAlignment = Enum.TextXAlignment.Left
	dDesc.TextYAlignment = Enum.TextYAlignment.Top
	dDesc.TextWrapped = true
	dDesc.Font = Enum.Font.GothamMedium
	dDesc.TextSize = 12
	dDesc.TextColor3 = UITheme.Colors.Muted
	dDesc.Text = ""
	dDesc.Parent = footer
	detailDescLbl = dDesc

	unlockBtn = UITheme.MakeGlossyButton(
		footer,
		"DESBLOQUEAR",
		UITheme.Colors.EmeraldTop,
		UITheme.Colors.EmeraldBot,
		UDim2.fromOffset(164, 44),
		UDim2.new(1, -174, 0.5, -22),
		function()
			if selectedNodeId then
				AudioController.PlaySFX("SkillUnlock")
				Remotes.Get("SkillTreeAction"):FireServer("Unlock", selectedNodeId)
			end
		end,
		13
	)
end

function SkillTreeController.Init(): ()
	-- Sem dependências síncronas
end

function SkillTreeController.Start(): ()
	buildUI()
	StateController.OnChanged(function()
		if overlayFrame and overlayFrame.Visible then
			renderTree()
		end
	end)
end

return SkillTreeController
