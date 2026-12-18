--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local RelicsConfig = require(ReplicatedStorage.Shared.Config.RelicsConfig)
local MutationsConfig = require(ReplicatedStorage.Shared.Config.MutationsConfig)
local RodsConfig = require(ReplicatedStorage.Shared.Config.RodsConfig)
local BoatsConfig = require(ReplicatedStorage.Shared.Config.BoatsConfig)
local ZonesConfig = require(ReplicatedStorage.Shared.Config.ZonesConfig)
local ExplorationConfig = require(ReplicatedStorage.Shared.Config.ExplorationConfig)
local MonetizationConfig = require(ReplicatedStorage.Shared.Config.MonetizationConfig)
local RetentionConfig = require(ReplicatedStorage.Shared.Config.RetentionConfig)
local RelicValueCalc = require(ReplicatedStorage.Shared.Util.RelicValueCalc)

local ViewportPreview = require(script.Parent.Parent.Util.ViewportPreview)
local AudioController = require(script.Parent.AudioController)
local DeviceController = require(script.Parent.DeviceController)
local StateController = require(script.Parent.StateController)

local HUDController = {}

local coinsLabel: TextLabel? = nil
local topCoinsCard: Frame? = nil
local lastDisplayedCoins: number? = nil
local levelLabel: TextLabel? = nil
local galleryIncomeBtn: TextButton? = nil
local modalFrame: Frame? = nil
local modalTitle: TextLabel? = nil
local modalScroll: ScrollingFrame? = nil
local activeModal: string? = nil

local tradeToggleCallback: (() -> ())? = nil

-- Design System Dark-Ocean Glassmorphism (conforto visual + destaque seletivo)
local SURFACE_DARK = Color3.fromRGB(11, 18, 32)
local CARD_DARK = Color3.fromRGB(19, 29, 49)
local BORDER_SUBTLE = Color3.fromRGB(51, 65, 85)

function HUDController.SetTradeToggleCallback(fn: () -> ()): ()
	tradeToggleCallback = fn
end

local function styleGlass(
	frame: GuiObject,
	radius: number,
	borderColor: Color3,
	transparency: number?
): ()
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = frame

	local stroke = Instance.new("UIStroke")
	stroke.Color = borderColor
	stroke.Transparency = transparency or 0.45
	stroke.Thickness = 1.4
	stroke.Parent = frame
end

local function clearScroll(): ()
	if not modalScroll then
		return
	end
	for _, child in ipairs(modalScroll:GetChildren()) do
		if
			not child:IsA("UIListLayout")
			and not child:IsA("UIPadding")
			and not child:IsA("UIGridLayout")
		then
			child:Destroy()
		end
	end
end

local function ensureListLayout(): ()
	if not modalScroll then
		return
	end
	local grid = modalScroll:FindFirstChildOfClass("UIGridLayout")
	if grid then
		grid:Destroy()
	end
	if not modalScroll:FindFirstChildOfClass("UIListLayout") then
		local layout = Instance.new("UIListLayout")
		layout.Padding = UDim.new(0, 8)
		layout.Parent = modalScroll
	end
end

local function ensureGridLayout(): ()
	if not modalScroll then
		return
	end
	local list = modalScroll:FindFirstChildOfClass("UIListLayout")
	if list then
		list:Destroy()
	end
	if not modalScroll:FindFirstChildOfClass("UIGridLayout") then
		local grid = Instance.new("UIGridLayout")
		grid.CellSize = UDim2.fromOffset(146, 134)
		grid.CellPadding = UDim2.fromOffset(8, 8)
		grid.Parent = modalScroll
	end
end

local function makeRowCard(parent: Instance, height: number, accentColor: Color3?): Frame
	local card = Instance.new("Frame")
	card.Size = UDim2.new(1, -6, 0, height)
	card.BackgroundColor3 = CARD_DARK
	card.BackgroundTransparency = 0.08
	card.Parent = parent
	styleGlass(card, 11, accentColor or BORDER_SUBTLE, 0.5)
	return card
end

local function makePillButton(
	parent: Instance,
	text: string,
	bg: Color3,
	size: UDim2,
	pos: UDim2,
	onClick: () -> ()
): TextButton
	local btn = Instance.new("TextButton")
	btn.Size = size
	btn.Position = pos
	btn.BackgroundColor3 = bg
	btn.TextColor3 = Color3.fromRGB(248, 250, 252)
	btn.Font = Enum.Font.GothamBold
	btn.TextSize = 12
	btn.Text = text
	btn.AutoButtonColor = true
	btn.Parent = parent
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = btn
	btn.Activated:Connect(onClick)
	return btn
end

local function renderModalContent(): ()
	local profile = StateController.GetProfile()
	local policy = StateController.GetPolicy()
	if not profile or not modalScroll or not modalTitle or not activeModal then
		return
	end

	clearScroll()

	if activeModal == "Inventory" then
		ensureListLayout()
		local invCount = 0
		for _ in pairs(profile.Inventory.Relics) do
			invCount += 1
		end
		modalTitle.Text = `🎒 Mochila ({invCount}/{profile.Inventory.MaxRelics})`

		local topCard = makeRowCard(modalScroll, 48, Color3.fromRGB(34, 197, 94))
		makePillButton(
			topCard,
			"💰 Vender Todas",
			Color3.fromRGB(22, 163, 74),
			UDim2.new(0.5, -12, 0, 34),
			UDim2.fromOffset(8, 7),
			function()
				Remotes.Get("ShopAction"):FireServer("SellAllUnlocked")
			end
		)
		makePillButton(
			topCard,
			"📦 Guardar no Barco",
			Color3.fromRGB(2, 132, 199),
			UDim2.new(0.5, -12, 0, 34),
			UDim2.new(0.5, 4, 0, 7),
			function()
				Remotes.Get("BoatAction"):FireServer("StoreAll")
			end
		)

		local nextSlot = 1
		for slot = 1, 12 do
			if not profile.Gallery.Pedestals[tostring(slot)] then
				nextSlot = slot
				break
			end
		end

		local hasAny = false
		for guid, relic in pairs(profile.Inventory.Relics) do
			local def = RelicsConfig.ById[relic.RelicId]
			if def then
				hasAny = true
				local rarityHex = RelicsConfig.RarityColors[def.Rarity] or "#94A3B8"
				local card = makeRowCard(modalScroll, 84, Color3.fromHex(rarityHex))

				-- Miniatura 3D ao vivo da Relíquia (com mutação exata!)
				ViewportPreview.CreateRelicIcon(
					card,
					relic.RelicId,
					relic.MutationId,
					false,
					UDim2.fromOffset(66, 66),
					UDim2.fromOffset(9, 9),
					rarityHex
				)

				local mut = if relic.MutationId then MutationsConfig.ById[relic.MutationId] else nil
				local mutTag = if mut then `[{mut.Name}] ` else ""
				local sellVal = RelicValueCalc.GetSellValue(relic)
				local isHeld = profile.Inventory.EquippedRelicGuid == guid

				local lbl = Instance.new("TextLabel")
				lbl.Size = UDim2.new(1, -92, 0, 34)
				lbl.Position = UDim2.fromOffset(84, 6)
				lbl.BackgroundTransparency = 1
				lbl.TextXAlignment = Enum.TextXAlignment.Left
				lbl.TextYAlignment = Enum.TextYAlignment.Top
				lbl.TextWrapped = true
				lbl.Font = Enum.Font.GothamBold
				lbl.TextSize = 13
				lbl.TextColor3 = Color3.fromHex(rarityHex)
				lbl.Text =
					`{if relic.Locked then "🔒 " else ""}{mutTag}{def.Name}\n{string.format(
						"%.1fkg",
						relic.WeightKg
					)}  ·  {RelicValueCalc.FormatNumber(sellVal)} moedas`
				lbl.Parent = card

				makePillButton(
					card,
					if isHeld then "Guardar" else "✋ Mão",
					Color3.fromRGB(79, 70, 229),
					UDim2.fromOffset(78, 28),
					UDim2.fromOffset(84, 48),
					function()
						Remotes.Get("HoldRelicRequest"):FireServer(guid)
					end
				)
				makePillButton(
					card,
					`🏛️ Slot {nextSlot}`,
					Color3.fromRGB(14, 116, 144),
					UDim2.fromOffset(82, 28),
					UDim2.fromOffset(168, 48),
					function()
						Remotes.Get("GalleryAction")
							:FireServer("PlaceRelic", tostring(nextSlot), guid)
					end
				)
				makePillButton(
					card,
					if relic.Locked then "Destravar" else "Travar",
					Color3.fromRGB(51, 65, 85),
					UDim2.fromOffset(76, 28),
					UDim2.fromOffset(256, 48),
					function()
						Remotes.Get("ShopAction"):FireServer("ToggleLock", guid)
					end
				)
				if not relic.Locked then
					makePillButton(
						card,
						"Vender",
						Color3.fromRGB(22, 163, 74),
						UDim2.fromOffset(70, 28),
						UDim2.fromOffset(338, 48),
						function()
							Remotes.Get("ShopAction"):FireServer("SellOne", guid)
						end
					)
				end
			end
		end

		if not hasAny then
			local empty = makeRowCard(modalScroll, 54)
			local lbl = Instance.new("TextLabel")
			lbl.Size = UDim2.new(1, -20, 1, 0)
			lbl.Position = UDim2.fromOffset(10, 0)
			lbl.BackgroundTransparency = 1
			lbl.Font = Enum.Font.GothamMedium
			lbl.TextSize = 13
			lbl.TextColor3 = Color3.fromRGB(148, 163, 184)
			lbl.Text = "Sua mochila está vazia — clique em ⚓ LANÇAR SONDA!"
			lbl.Parent = empty
		end
	elseif activeModal == "Boats" then
		ensureListLayout()
		local ownedBoats = profile.Inventory.Boats or {}
		local equippedBoat = profile.Inventory.EquippedBoat or ""
		local boatCargo = profile.Inventory.BoatCargo or {}
		local activeBoatDef = BoatsConfig.ById[equippedBoat]
		local cargoUsed = 0
		for _ in pairs(boatCargo) do
			cargoUsed += 1
		end
		local cargoCap = if activeBoatDef then activeBoatDef.CargoCapacity else 0

		modalTitle.Text = `⛵ Barcos & Baú de Carga ({cargoUsed}/{cargoCap})`

		-- Card de Controle Rápido: Lançar Barco + Guardar/Retirar Carga
		local tipCard = makeRowCard(modalScroll, 88, Color3.fromRGB(56, 189, 248))
		local tipLbl = Instance.new("TextLabel")
		tipLbl.Size = UDim2.new(1, -24, 0, 34)
		tipLbl.Position = UDim2.fromOffset(12, 6)
		tipLbl.BackgroundTransparency = 1
		tipLbl.TextXAlignment = Enum.TextXAlignment.Left
		tipLbl.TextWrapped = true
		tipLbl.Font = Enum.Font.GothamMedium
		tipLbl.TextSize = 11
		tipLbl.TextColor3 = Color3.fromRGB(186, 230, 253)
		tipLbl.Text = if activeBoatDef
			then `Barco equipado: {activeBoatDef.Name} ({cargoUsed}/{cargoCap} no Baú). Guarde relíquias no barco, venda sua mochila e volte p/ buscar o resto!`
			else "Compre seu 1º barco abaixo (150💰) para navegar até outros mares e carregar relíquias extras!"
		tipLbl.Parent = tipCard

		makePillButton(
			tipCard,
			"⛵ Lançar/Guardar",
			Color3.fromRGB(2, 132, 199),
			UDim2.new(0.33, -8, 0, 32),
			UDim2.fromOffset(8, 48),
			function()
				Remotes.Get("BoatAction"):FireServer("ToggleSpawn")
				if modalFrame then
					modalFrame.Visible = false
					activeModal = nil
				end
			end
		)
		makePillButton(
			tipCard,
			"⬇️ Guardar Tudo",
			Color3.fromRGB(14, 116, 144),
			UDim2.new(0.33, -8, 0, 32),
			UDim2.new(0.33, 4, 0, 48),
			function()
				Remotes.Get("BoatAction"):FireServer("StoreAll")
			end
		)
		makePillButton(
			tipCard,
			"⬆️ Retirar p/ Mochila",
			Color3.fromRGB(22, 163, 74),
			UDim2.new(0.34, -10, 0, 32),
			UDim2.new(0.66, 4, 0, 48),
			function()
				Remotes.Get("BoatAction"):FireServer("TakeAll")
			end
		)

		-- Lista de Relíquias atualmente guardadas no Baú do Barco (se houver)
		if cargoUsed > 0 then
			for guid, relic in pairs(boatCargo) do
				local def = RelicsConfig.ById[relic.RelicId]
				if def then
					local rCol = Color3.fromHex(RelicsConfig.RarityColors[def.Rarity] or "#94A3B8")
					local cCard = makeRowCard(modalScroll, 48, rCol)
					local cLbl = Instance.new("TextLabel")
					cLbl.Size = UDim2.new(1, -110, 1, 0)
					cLbl.Position = UDim2.fromOffset(12, 0)
					cLbl.BackgroundTransparency = 1
					cLbl.TextXAlignment = Enum.TextXAlignment.Left
					cLbl.Font = Enum.Font.GothamBold
					cLbl.TextSize = 12
					cLbl.TextColor3 = rCol
					cLbl.Text = `📦 {def.Name} ({string.format("%.1fkg", relic.WeightKg)})`
					cLbl.Parent = cCard

					makePillButton(
						cCard,
						"Retirar",
						Color3.fromRGB(22, 163, 74),
						UDim2.fromOffset(88, 30),
						UDim2.new(1, -98, 0.5, -15),
						function()
							Remotes.Get("BoatAction"):FireServer("TakeRelic", guid)
						end
					)
				end
			end
		end

		for _, boat in ipairs(BoatsConfig.List) do
			local owned = ownedBoats[boat.Id] == true
			local equipped = equippedBoat == boat.Id
			local accent = Color3.fromHex(boat.AccentColorHex)
			local card = makeRowCard(modalScroll, 76, accent)

			local nameLbl = Instance.new("TextLabel")
			nameLbl.Size = UDim2.new(1, -140, 0, 22)
			nameLbl.Position = UDim2.fromOffset(12, 8)
			nameLbl.BackgroundTransparency = 1
			nameLbl.TextXAlignment = Enum.TextXAlignment.Left
			nameLbl.Font = Enum.Font.GothamBold
			nameLbl.TextSize = 13
			nameLbl.TextColor3 = accent
			nameLbl.Text = `⛵ {boat.Name} · {boat.MaxSpeed}/s · 📦+{boat.CargoCapacity}`
			nameLbl.Parent = card

			local descLbl = Instance.new("TextLabel")
			descLbl.Size = UDim2.new(1, -140, 0, 36)
			descLbl.Position = UDim2.fromOffset(12, 32)
			descLbl.BackgroundTransparency = 1
			descLbl.TextXAlignment = Enum.TextXAlignment.Left
			descLbl.TextWrapped = true
			descLbl.Font = Enum.Font.Gotham
			descLbl.TextSize = 11
			descLbl.TextColor3 = Color3.fromRGB(148, 163, 184)
			descLbl.Text = boat.Description
			descLbl.Parent = card

			if equipped then
				makePillButton(
					card,
					"✓ Equipado",
					Color3.fromRGB(22, 163, 74),
					UDim2.fromOffset(116, 34),
					UDim2.new(1, -126, 0.5, -17),
					function()
						Remotes.Get("BoatAction"):FireServer("ToggleSpawn")
					end
				)
			elseif owned then
				makePillButton(
					card,
					"Equipar",
					Color3.fromRGB(59, 130, 246),
					UDim2.fromOffset(116, 34),
					UDim2.new(1, -126, 0.5, -17),
					function()
						Remotes.Get("BoatAction"):FireServer("Equip", boat.Id)
					end
				)
			else
				makePillButton(
					card,
					`Comprar ({boat.PriceCoins}💰)`,
					Color3.fromRGB(217, 119, 6),
					UDim2.fromOffset(116, 34),
					UDim2.new(1, -126, 0.5, -17),
					function()
						Remotes.Get("BoatAction"):FireServer("Buy", boat.Id)
					end
				)
			end
		end
	elseif activeModal == "Gear" then
		ensureListLayout()
		modalTitle.Text = "⚓ Sondas, Encantamento & Zonas"

		for _, rod in ipairs(RodsConfig.List) do
			local owned = profile.Inventory.Rods[rod.Id] == true
			local equipped = profile.Inventory.EquippedRod == rod.Id
			local card =
				makeRowCard(modalScroll, 74, if equipped then Color3.fromHex(rod.ColorHex) else nil)

			-- Miniatura 3D ao vivo da Sonda!
			ViewportPreview.CreateRodIcon(
				card,
				rod.Id,
				UDim2.fromOffset(56, 56),
				UDim2.fromOffset(9, 9),
				rod.ColorHex
			)

			local lbl = Instance.new("TextLabel")
			lbl.Size = UDim2.new(1, -190, 1, -10)
			lbl.Position = UDim2.fromOffset(74, 5)
			lbl.BackgroundTransparency = 1
			lbl.TextXAlignment = Enum.TextXAlignment.Left
			lbl.TextWrapped = true
			lbl.Font = Enum.Font.GothamBold
			lbl.TextSize = 13
			lbl.TextColor3 = Color3.fromRGB(241, 245, 249)
			lbl.Text =
				`{rod.Name} ({rod.LuckMultiplier}x Sorte · {rod.MaxKg}kg)\n{rod.Description}`
			lbl.Parent = card

			local btnText = if equipped
				then "Equipada"
				elseif owned then "Equipar"
				else `{RelicValueCalc.FormatNumber(rod.Cost)}💰`
			local btnColor = if equipped
				then Color3.fromRGB(51, 65, 85)
				elseif owned then Color3.fromRGB(14, 165, 233)
				else Color3.fromRGB(22, 163, 74)
			makePillButton(
				card,
				btnText,
				btnColor,
				UDim2.fromOffset(102, 36),
				UDim2.new(1, -112, 0.5, -18),
				function()
					if owned and not equipped then
						Remotes.Get("ShopAction"):FireServer("EquipRod", rod.Id)
					elseif not owned then
						Remotes.Get("ShopAction"):FireServer("BuyRod", rod.Id)
					end
				end
			)
		end

		local encCard = makeRowCard(modalScroll, 58, Color3.fromRGB(168, 85, 247))
		local currentEnchant = profile.Inventory.RodEnchants[profile.Inventory.EquippedRod]
			or "Nenhum"
		local encLbl = Instance.new("TextLabel")
		encLbl.Size = UDim2.new(1, -24, 1, -8)
		encLbl.Position = UDim2.fromOffset(12, 4)
		encLbl.BackgroundTransparency = 1
		encLbl.TextXAlignment = Enum.TextXAlignment.Left
		encLbl.TextWrapped = true
		encLbl.Font = Enum.Font.GothamMedium
		encLbl.TextSize = 12
		encLbl.TextColor3 = Color3.fromRGB(216, 180, 254)
		encLbl.Text =
			`✨ Encantamento Atual: {currentEnchant}\nVá até a Bigorna Arcana no Cais do Porto ({RodsConfig.EnchantRollCost}💰) para encantar!`
		encLbl.Parent = encCard

		for _, totem in ipairs(RetentionConfig.TotemSinks) do
			local tCard = makeRowCard(modalScroll, 56, Color3.fromRGB(245, 158, 11))
			local tLbl = Instance.new("TextLabel")
			tLbl.Size = UDim2.new(1, -135, 1, -8)
			tLbl.Position = UDim2.fromOffset(12, 4)
			tLbl.BackgroundTransparency = 1
			tLbl.TextXAlignment = Enum.TextXAlignment.Left
			tLbl.Font = Enum.Font.GothamBold
			tLbl.TextSize = 12
			tLbl.TextColor3 = Color3.fromRGB(253, 224, 71)
			tLbl.Text = `🗿 {totem.Name}\n{totem.Description}`
			tLbl.Parent = tCard
			makePillButton(
				tCard,
				`{totem.CostCoins}💰`,
				Color3.fromRGB(217, 119, 6),
				UDim2.fromOffset(108, 34),
				UDim2.new(1, -118, 0.5, -17),
				function()
					Remotes.Get("ShopAction"):FireServer("BuyTotem", totem.Id)
				end
			)
		end

		for _, zone in ipairs(ZonesConfig.List) do
			local unlocked = profile.Progression.UnlockedZones[zone.Id] == true
			local zCard = makeRowCard(modalScroll, 60, Color3.fromHex(zone.AccentColorHex))
			local zLbl = Instance.new("TextLabel")
			zLbl.Size = UDim2.new(1, -135, 1, -8)
			zLbl.Position = UDim2.fromOffset(12, 4)
			zLbl.BackgroundTransparency = 1
			zLbl.TextXAlignment = Enum.TextXAlignment.Left
			zLbl.TextWrapped = true
			zLbl.Font = Enum.Font.GothamBold
			zLbl.TextSize = 12
			zLbl.TextColor3 = Color3.fromHex(zone.AccentColorHex)
			local reqStr = if unlocked
				then "Desbloqueada"
				elseif zone.RequiredSecrets > 0 then `Exige {zone.RequiredSecrets} Segredos`
				else `{zone.UnlockCost}💰`
			zLbl.Text = `🌊 {zone.Name} ({reqStr})\n{zone.Description}`
			zLbl.Parent = zCard
			makePillButton(
				zCard,
				if unlocked then "Teleportar" else "Desbloquear",
				if unlocked then Color3.fromRGB(14, 165, 233) else Color3.fromRGB(22, 163, 74),
				UDim2.fromOffset(108, 34),
				UDim2.new(1, -118, 0.5, -17),
				function()
					Remotes.Get("ShopAction")
						:FireServer(if unlocked then "TeleportZone" else "UnlockZone", zone.Id)
				end
			)
		end
	elseif activeModal == "Explore" then
		ensureListLayout()
		local foundMap = profile.Catalog.DiscoveredSecrets or {}
		local foundCount = 0
		for _ in pairs(foundMap) do
			foundCount += 1
		end
		local permBonusPct =
			math.floor(foundCount * ExplorationConfig.LuckBonusPerSecret * 100 + 0.5)
		modalTitle.Text =
			`🧭 Exploração ({foundCount}/{ExplorationConfig.TotalSecrets} Segredos · +{permBonusPct}% Sorte)`

		local summary = makeRowCard(modalScroll, 56, Color3.fromRGB(236, 72, 153))
		local sumLbl = Instance.new("TextLabel")
		sumLbl.Size = UDim2.new(1, -20, 1, -8)
		sumLbl.Position = UDim2.fromOffset(10, 4)
		sumLbl.BackgroundTransparency = 1
		sumLbl.TextXAlignment = Enum.TextXAlignment.Left
		sumLbl.TextWrapped = true
		sumLbl.Font = Enum.Font.GothamBold
		sumLbl.TextSize = 12
		sumLbl.TextColor3 = Color3.fromRGB(244, 114, 182)
		sumLbl.Text =
			`✦ Santuário Astral Secreto: {math.min(foundCount, 8)}/8 Segredos necessários para romper o Portão Rúnico no fundo do Templo do Eclipse!`
		sumLbl.Parent = summary

		for _, sec in ipairs(ExplorationConfig.Secrets) do
			local isFound = foundMap[sec.Id] == true
			local zoneDef = ZonesConfig.ById[sec.ZoneId]
			local zName = if zoneDef then zoneDef.Name else sec.ZoneId
			local card = makeRowCard(
				modalScroll,
				64,
				if isFound then Color3.fromHex(sec.ColorHex) else BORDER_SUBTLE
			)

			local lbl = Instance.new("TextLabel")
			lbl.Size = UDim2.new(1, -24, 1, -10)
			lbl.Position = UDim2.fromOffset(12, 5)
			lbl.BackgroundTransparency = 1
			lbl.TextXAlignment = Enum.TextXAlignment.Left
			lbl.TextWrapped = true
			lbl.Font = Enum.Font.GothamBold
			lbl.TextSize = 12
			lbl.TextColor3 = if isFound
				then Color3.fromHex(sec.ColorHex)
				else Color3.fromRGB(203, 213, 225)
			lbl.Text = if isFound
				then `✓ [{zName}] {sec.Name} (+5% Sorte)\n"{sec.Lore}"`
				else `🔒 [{zName}] ??? (+{sec.RewardCoins}💰 & +5% Sorte)\n💡 Pista: {sec.Hint}`
			lbl.Parent = card
		end
	elseif activeModal == "Catalog" then
		-- Grade visual 3 colunas com Miniaturas 3D e Silhuetas misteriosas!
		ensureGridLayout()
		local discoveredCount = 0
		for _ in pairs(profile.Catalog.DiscoveredRelics) do
			discoveredCount += 1
		end
		modalTitle.Text =
			`📖 Catálogo de Relíquias ({discoveredCount}/{RelicsConfig.TotalCount})`

		for _, def in ipairs(RelicsConfig.List) do
			local found = profile.Catalog.DiscoveredRelics[def.Id] == true
			local rarityHex = RelicsConfig.RarityColors[def.Rarity] or "#94A3B8"

			local cell = Instance.new("Frame")
			cell.BackgroundColor3 = CARD_DARK
			cell.BackgroundTransparency = 0.08
			cell.Parent = modalScroll
			styleGlass(cell, 11, if found then Color3.fromHex(rarityHex) else BORDER_SUBTLE, 0.4)

			ViewportPreview.CreateRelicIcon(
				cell,
				def.Id,
				nil,
				not found,
				UDim2.fromOffset(72, 72),
				UDim2.new(0.5, -36, 0, 8),
				if found then rarityHex else "#334155"
			)

			local lbl = Instance.new("TextLabel")
			lbl.Size = UDim2.new(1, -10, 0, 44)
			lbl.Position = UDim2.fromOffset(5, 84)
			lbl.BackgroundTransparency = 1
			lbl.TextWrapped = true
			lbl.Font = Enum.Font.GothamBold
			lbl.TextSize = 11
			lbl.TextColor3 = if found
				then Color3.fromHex(rarityHex)
				else Color3.fromRGB(100, 116, 139)
			lbl.Text = if found then `{def.Name}\n[{def.Rarity}]` else `???\n[{def.Rarity}]`
			lbl.Parent = cell
		end
	elseif activeModal == "Shop" then
		ensureListLayout()
		modalTitle.Text = "💎 Loja — Passes, Climas & Forever Pack"

		local fpStep = profile.Entitlements.ForeverPackStep
		local fpTier = MonetizationConfig.ForeverPack[fpStep]
		if fpTier then
			local fpCard = makeRowCard(modalScroll, 62, Color3.fromRGB(250, 204, 21))
			local fpLbl = Instance.new("TextLabel")
			fpLbl.Size = UDim2.new(1, -130, 1, -8)
			fpLbl.Position = UDim2.fromOffset(12, 4)
			fpLbl.BackgroundTransparency = 1
			fpLbl.TextXAlignment = Enum.TextXAlignment.Left
			fpLbl.TextWrapped = true
			fpLbl.Font = Enum.Font.GothamBold
			fpLbl.TextSize = 13
			fpLbl.TextColor3 = Color3.fromRGB(253, 224, 71)
			fpLbl.Text = `🎁 Forever Pack (Passo {fpTier.Step}): {fpTier.RewardLabel}`
			fpLbl.Parent = fpCard
			makePillButton(
				fpCard,
				if fpTier.IsFree then "GRÁTIS!" else `{fpTier.DisplayRobux} R$`,
				Color3.fromRGB(22, 163, 74),
				UDim2.fromOffset(108, 36),
				UDim2.new(1, -118, 0.5, -18),
				function()
					if fpTier.IsFree then
						Remotes.Get("MonetizationAction"):FireServer("ClaimFreeForeverPack")
					elseif fpTier.ProductKey then
						Remotes.Get("MonetizationAction")
							:FireServer("BuyProduct", fpTier.ProductKey)
					end
				end
			)
		end

		for _, prod in ipairs(MonetizationConfig.Products) do
			local blocked = prod.IsPaidRandom
				and policy ~= nil
				and policy.ArePaidRandomItemsRestricted
			local alreadyStarter = prod.Key == "StarterPack"
				and profile.Entitlements.Flags.BoughtStarterPack == true
			if not blocked and not alreadyStarter and not string.find(prod.Key, "ForeverPack") then
				local pCard = makeRowCard(modalScroll, 58, Color3.fromRGB(99, 102, 241))
				local pLbl = Instance.new("TextLabel")
				pLbl.Size = UDim2.new(1, -125, 1, -8)
				pLbl.Position = UDim2.fromOffset(12, 4)
				pLbl.BackgroundTransparency = 1
				pLbl.TextXAlignment = Enum.TextXAlignment.Left
				pLbl.TextWrapped = true
				pLbl.Font = Enum.Font.GothamBold
				pLbl.TextSize = 12
				pLbl.TextColor3 = Color3.fromRGB(241, 245, 249)
				pLbl.Text = `{prod.Name}\n{prod.Description}`
				pLbl.Parent = pCard
				makePillButton(
					pCard,
					`{prod.DisplayRobux} R$`,
					Color3.fromRGB(79, 70, 229),
					UDim2.fromOffset(100, 34),
					UDim2.new(1, -110, 0.5, -17),
					function()
						Remotes.Get("MonetizationAction"):FireServer("BuyProduct", prod.Key)
					end
				)
			end
		end

		for _, pass in ipairs(MonetizationConfig.Passes) do
			local owned = profile.Entitlements.GiftedPasses[pass.Key] == true
			local gCard = makeRowCard(modalScroll, 58, Color3.fromRGB(56, 189, 248))
			local gLbl = Instance.new("TextLabel")
			gLbl.Size = UDim2.new(1, -125, 1, -8)
			gLbl.Position = UDim2.fromOffset(12, 4)
			gLbl.BackgroundTransparency = 1
			gLbl.TextXAlignment = Enum.TextXAlignment.Left
			gLbl.TextWrapped = true
			gLbl.Font = Enum.Font.GothamBold
			gLbl.TextSize = 12
			gLbl.TextColor3 = Color3.fromRGB(186, 230, 253)
			gLbl.Text = `⭐ {pass.Name}\n{pass.Description}`
			gLbl.Parent = gCard
			makePillButton(
				gCard,
				if owned then "Ativo" else `{pass.DisplayRobux} R$`,
				if owned then Color3.fromRGB(51, 65, 85) else Color3.fromRGB(14, 165, 233),
				UDim2.fromOffset(100, 34),
				UDim2.new(1, -110, 0.5, -17),
				function()
					if not owned then
						Remotes.Get("MonetizationAction"):FireServer("BuyPass", pass.Key)
					end
				end
			)
		end
	elseif activeModal == "Rewards" then
		ensureListLayout()
		modalTitle.Text = "🎁 Recompensas, Códigos & Season Pass"

		local actionsCard = makeRowCard(modalScroll, 52)
		makePillButton(
			actionsCard,
			`📅 Diário (Dia {profile.Retention.LoginStreak})`,
			Color3.fromRGB(22, 163, 74),
			UDim2.fromOffset(145, 36),
			UDim2.fromOffset(8, 8),
			function()
				Remotes.Get("RetentionAction"):FireServer("ClaimDaily")
			end
		)
		makePillButton(
			actionsCard,
			"👥 Baú Grupo",
			Color3.fromRGB(14, 165, 233),
			UDim2.fromOffset(130, 36),
			UDim2.fromOffset(161, 8),
			function()
				Remotes.Get("RetentionAction"):FireServer("ClaimGroupChest")
			end
		)
		makePillButton(
			actionsCard,
			"⭐ Baú VIP",
			Color3.fromRGB(217, 119, 6),
			UDim2.fromOffset(125, 36),
			UDim2.fromOffset(299, 8),
			function()
				Remotes.Get("RetentionAction"):FireServer("ClaimVipDaily")
			end
		)

		local codeCard = makeRowCard(modalScroll, 52)
		local codeBox = Instance.new("TextBox")
		codeBox.Size = UDim2.new(1, -128, 0, 34)
		codeBox.Position = UDim2.fromOffset(10, 9)
		codeBox.BackgroundColor3 = SURFACE_DARK
		codeBox.TextColor3 = Color3.fromRGB(248, 250, 252)
		codeBox.PlaceholderText = "Digite seu código..."
		codeBox.Font = Enum.Font.GothamBold
		codeBox.TextSize = 13
		codeBox.Text = ""
		codeBox.Parent = codeCard
		styleGlass(codeBox, 8, BORDER_SUBTLE, 0.4)

		makePillButton(
			codeCard,
			"Resgatar",
			Color3.fromRGB(79, 70, 229),
			UDim2.fromOffset(102, 34),
			UDim2.new(1, -112, 0, 9),
			function()
				if #codeBox.Text > 0 then
					Remotes.Get("RetentionAction"):FireServer("RedeemCode", codeBox.Text)
					codeBox.Text = ""
				end
			end
		)

		for _, chest in ipairs(RetentionConfig.SessionChests) do
			local cCard = makeRowCard(modalScroll, 48)
			local cLbl = Instance.new("TextLabel")
			cLbl.Size = UDim2.new(1, -120, 1, 0)
			cLbl.Position = UDim2.fromOffset(12, 0)
			cLbl.BackgroundTransparency = 1
			cLbl.TextXAlignment = Enum.TextXAlignment.Left
			cLbl.Font = Enum.Font.GothamBold
			cLbl.TextSize = 12
			cLbl.TextColor3 = Color3.fromRGB(226, 232, 240)
			cLbl.Text = `⏱️ Baú {chest.Label}  ·  +{chest.RewardCoins} moedas`
			cLbl.Parent = cCard
			makePillButton(
				cCard,
				"Coletar",
				Color3.fromRGB(22, 163, 74),
				UDim2.fromOffset(96, 32),
				UDim2.new(1, -106, 0.5, -16),
				function()
					Remotes.Get("RetentionAction"):FireServer("ClaimSessionChest", chest.Id)
				end
			)
		end

		for i = 1, 10 do
			local tier = RetentionConfig.SeasonTiers[i]
			local unlocked = profile.Retention.SeasonXP >= tier.RequiredXP
			local sCard = makeRowCard(modalScroll, 48)
			local sLbl = Instance.new("TextLabel")
			sLbl.Size = UDim2.new(1, -195, 1, 0)
			sLbl.Position = UDim2.fromOffset(12, 0)
			sLbl.BackgroundTransparency = 1
			sLbl.TextXAlignment = Enum.TextXAlignment.Left
			sLbl.Font = Enum.Font.GothamBold
			sLbl.TextSize = 12
			sLbl.TextColor3 = if unlocked
				then Color3.fromRGB(34, 197, 94)
				else Color3.fromRGB(148, 163, 184)
			sLbl.Text = `🏆 Nível {tier.Tier} ({tier.RequiredXP} XP)`
			sLbl.Parent = sCard
			makePillButton(
				sCard,
				"Grátis",
				Color3.fromRGB(14, 165, 233),
				UDim2.fromOffset(84, 30),
				UDim2.new(1, -182, 0.5, -15),
				function()
					Remotes.Get("RetentionAction")
						:FireServer("ClaimSeasonTier", { Tier = tier.Tier, IsPremium = false })
				end
			)
			makePillButton(
				sCard,
				"Premium",
				Color3.fromRGB(217, 119, 6),
				UDim2.fromOffset(84, 30),
				UDim2.new(1, -92, 0.5, -15),
				function()
					Remotes.Get("RetentionAction")
						:FireServer("ClaimSeasonTier", { Tier = tier.Tier, IsPremium = true })
				end
			)
		end
	end
end

local function toggleModal(name: string): ()
	if not modalFrame then
		return
	end
	if activeModal == name and modalFrame.Visible then
		modalFrame.Visible = false
		activeModal = nil
	else
		activeModal = name
		modalFrame.Visible = true
		renderModalContent()
	end
end

local function spawnCoinDeltaFloat(delta: number): ()
	if not topCoinsCard or delta == 0 then
		return
	end
	local isGain = delta > 0
	local tag = Instance.new("TextLabel")
	tag.Size = UDim2.fromOffset(130, 24)
	tag.Position = UDim2.new(0, 14, 1, 2)
	tag.BackgroundTransparency = 1
	tag.TextXAlignment = Enum.TextXAlignment.Left
	tag.Font = Enum.Font.GothamBold
	tag.TextSize = 14
	tag.TextColor3 = if isGain then Color3.fromRGB(74, 222, 128) else Color3.fromRGB(125, 211, 252)
	tag.TextStrokeTransparency = 0.4
	tag.Text = if isGain
		then `+{RelicValueCalc.FormatNumber(delta)}💰`
		else `-{RelicValueCalc.FormatNumber(math.abs(delta))}💰`
	tag.Parent = topCoinsCard

	local tw = TweenService:Create(
		tag,
		TweenInfo.new(0.85, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Position = UDim2.new(0, 14, 1, -26), TextTransparency = 1, TextStrokeTransparency = 1 }
	)
	tw:Play()
	tw.Completed:Connect(function()
		if tag.Parent then
			tag:Destroy()
		end
	end)

	-- Pop suave e alegre + som de moeda quando ganha dinheiro (sem tremer!)
	if isGain then
		AudioController.PlaySFX("CoinGain")
		topCoinsCard.Size = UDim2.fromOffset(224, 44)
		TweenService:Create(
			topCoinsCard,
			TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
			{ Size = UDim2.fromOffset(216, 40) }
		):Play()
	end
end

local function refreshTopHud(): ()
	local profile = StateController.GetProfile()
	if not profile then
		return
	end
	if coinsLabel then
		local newCoins = profile.Currency.Coins
		if lastDisplayedCoins ~= nil and newCoins ~= lastDisplayedCoins then
			spawnCoinDeltaFloat(newCoins - lastDisplayedCoins)
		end
		lastDisplayedCoins = newCoins
		coinsLabel.Text = `💰  {RelicValueCalc.FormatNumber(newCoins)}`
	end
	if levelLabel then
		levelLabel.Text = `Nv. {profile.Progression.Level}`
	end
	if galleryIncomeBtn then
		local unclaimed = math.floor(profile.Gallery.UnclaimedIncome)
		galleryIncomeBtn.Text = `🏛️  Galeria: +{RelicValueCalc.FormatNumber(unclaimed)}`
	end
	if modalFrame and modalFrame.Visible then
		renderModalContent()
	end
end

local function buildHud(): ()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "AbyssalHUD"
	screenGui.ResetOnSpawn = false
	screenGui.IgnoreGuiInset = false -- ZERO sobreposição com a Topbar do Roblox!
	screenGui.Parent = playerGui
	DeviceController.ApplyResponsiveScale(screenGui)

	-- Painel de Moedas & Nível (canto superior esquerdo, 100% abaixo da Topbar)
	local topCard = Instance.new("Frame")
	topCard.Size = UDim2.fromOffset(216, 40)
	topCard.Position = UDim2.fromOffset(14, 10)
	topCard.BackgroundColor3 = SURFACE_DARK
	topCard.BackgroundTransparency = 0.14
	topCard.Parent = screenGui
	styleGlass(topCard, 12, Color3.fromRGB(250, 204, 21), 0.45)
	topCoinsCard = topCard

	local coins = Instance.new("TextLabel")
	coins.Size = UDim2.new(0.68, -10, 1, 0)
	coins.Position = UDim2.fromOffset(12, 0)
	coins.BackgroundTransparency = 1
	coins.TextXAlignment = Enum.TextXAlignment.Left
	coins.Font = Enum.Font.GothamBold
	coins.TextSize = 15
	coins.TextColor3 = Color3.fromRGB(253, 224, 71)
	coins.Text = "💰  0"
	coins.Parent = topCard
	coinsLabel = coins

	local lvl = Instance.new("TextLabel")
	lvl.Size = UDim2.new(0.32, -8, 1, 0)
	lvl.Position = UDim2.new(0.68, 0, 0, 0)
	lvl.BackgroundTransparency = 1
	lvl.TextXAlignment = Enum.TextXAlignment.Right
	lvl.Font = Enum.Font.GothamMedium
	lvl.TextSize = 12
	lvl.TextColor3 = Color3.fromRGB(148, 163, 184)
	lvl.Text = "Nv. 1"
	lvl.Parent = topCard
	levelLabel = lvl

	local galBtn = Instance.new("TextButton")
	galBtn.Size = UDim2.fromOffset(216, 32)
	galBtn.Position = UDim2.fromOffset(14, 56)
	galBtn.BackgroundColor3 = SURFACE_DARK
	galBtn.BackgroundTransparency = 0.16
	galBtn.TextColor3 = Color3.fromRGB(125, 211, 252)
	galBtn.Font = Enum.Font.GothamMedium
	galBtn.TextSize = 12
	galBtn.Text = "🏛️  Galeria: +0"
	galBtn.Parent = screenGui
	styleGlass(galBtn, 10, Color3.fromRGB(56, 189, 248), 0.45)
	galBtn.Activated:Connect(function()
		Remotes.Get("GalleryAction"):FireServer("ClaimIncome")
	end)
	galleryIncomeBtn = galBtn

	-- Botão de Mixer de Áudio (🔊) + Painel com 3 canais independentes (Música / Mar / SFX)
	local audioBtn = Instance.new("TextButton")
	audioBtn.Name = "AudioMixerButton"
	audioBtn.Size = UDim2.fromOffset(40, 40)
	audioBtn.Position = UDim2.fromOffset(238, 10)
	audioBtn.BackgroundColor3 = SURFACE_DARK
	audioBtn.BackgroundTransparency = 0.14
	audioBtn.TextColor3 = Color3.fromRGB(241, 245, 249)
	audioBtn.Font = Enum.Font.GothamBold
	audioBtn.TextSize = 16
	audioBtn.Text = "🔊"
	audioBtn.Parent = screenGui
	styleGlass(audioBtn, 12, BORDER_SUBTLE, 0.45)

	local mixerPanel = Instance.new("Frame")
	mixerPanel.Name = "AudioMixerPanel"
	mixerPanel.Size = UDim2.fromOffset(252, 168)
	mixerPanel.Position = UDim2.fromOffset(238, 56)
	mixerPanel.BackgroundColor3 = SURFACE_DARK
	mixerPanel.BackgroundTransparency = 0.06
	mixerPanel.Visible = false
	mixerPanel.ZIndex = 20
	mixerPanel.Parent = screenGui
	styleGlass(mixerPanel, 12, Color3.fromRGB(56, 189, 248), 0.35)

	local mixerTitle = Instance.new("TextLabel")
	mixerTitle.Size = UDim2.new(1, -16, 0, 24)
	mixerTitle.Position = UDim2.fromOffset(10, 6)
	mixerTitle.BackgroundTransparency = 1
	mixerTitle.TextXAlignment = Enum.TextXAlignment.Left
	mixerTitle.Font = Enum.Font.GothamBold
	mixerTitle.TextSize = 12
	mixerTitle.TextColor3 = Color3.fromRGB(186, 230, 253)
	mixerTitle.Text = "🎛️  Mixer de Volume"
	mixerTitle.ZIndex = 21
	mixerTitle.Parent = mixerPanel

	local channels: { { Key: AudioController.AudioChannel, Label: string, Color: Color3 } } = {
		{ Key = "Music", Label = "🎵 Música", Color = Color3.fromRGB(99, 102, 241) },
		{ Key = "Ambience", Label = "🌊 Mar/Barco", Color = Color3.fromRGB(56, 189, 248) },
		{ Key = "SFX", Label = "🔔 Efeitos", Color = Color3.fromRGB(52, 211, 153) },
	}

	local function refreshAudioIcon(): ()
		audioBtn.Text = if AudioController.IsAllMuted() then "🔇" else "🔊"
	end

	for idx, ch in ipairs(channels) do
		local rowY = 32 + (idx - 1) * 44
		local row = Instance.new("Frame")
		row.Size = UDim2.new(1, -16, 0, 38)
		row.Position = UDim2.fromOffset(8, rowY)
		row.BackgroundColor3 = CARD_DARK
		row.BackgroundTransparency = 0.2
		row.ZIndex = 21
		row.Parent = mixerPanel
		styleGlass(row, 8, BORDER_SUBTLE, 0.55)

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.fromOffset(84, 20)
		lbl.Position = UDim2.fromOffset(8, 2)
		lbl.BackgroundTransparency = 1
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.Font = Enum.Font.GothamBold
		lbl.TextSize = 11
		lbl.TextColor3 = Color3.fromRGB(226, 232, 240)
		lbl.Text = ch.Label
		lbl.ZIndex = 22
		lbl.Parent = row

		local pctLbl = Instance.new("TextLabel")
		pctLbl.Size = UDim2.fromOffset(42, 20)
		pctLbl.Position = UDim2.fromOffset(92, 2)
		pctLbl.BackgroundTransparency = 1
		pctLbl.TextXAlignment = Enum.TextXAlignment.Right
		pctLbl.Font = Enum.Font.GothamMedium
		pctLbl.TextSize = 11
		pctLbl.TextColor3 = ch.Color
		pctLbl.ZIndex = 22
		pctLbl.Parent = row

		local barBg = Instance.new("Frame")
		barBg.Size = UDim2.fromOffset(126, 6)
		barBg.Position = UDim2.fromOffset(8, 25)
		barBg.BackgroundColor3 = Color3.fromRGB(30, 41, 59)
		barBg.ZIndex = 22
		barBg.Parent = row
		local bCorner = Instance.new("UICorner")
		bCorner.CornerRadius = UDim.new(1, 0)
		bCorner.Parent = barBg

		local barFill = Instance.new("Frame")
		barFill.Size = UDim2.new(0.75, 0, 1, 0)
		barFill.BackgroundColor3 = ch.Color
		barFill.ZIndex = 23
		barFill.Parent = barBg
		local fCorner = Instance.new("UICorner")
		fCorner.CornerRadius = UDim.new(1, 0)
		fCorner.Parent = barFill

		local chMuteBtn = Instance.new("TextButton")
		chMuteBtn.Size = UDim2.fromOffset(26, 26)
		chMuteBtn.Position = UDim2.new(1, -90, 0.5, -13)
		chMuteBtn.BackgroundColor3 = Color3.fromRGB(30, 41, 59)
		chMuteBtn.TextColor3 = Color3.fromRGB(241, 245, 249)
		chMuteBtn.Font = Enum.Font.GothamBold
		chMuteBtn.TextSize = 12
		chMuteBtn.ZIndex = 22
		chMuteBtn.Parent = row
		local cmCorner = Instance.new("UICorner")
		cmCorner.CornerRadius = UDim.new(0, 6)
		cmCorner.Parent = chMuteBtn

		local minusBtn = Instance.new("TextButton")
		minusBtn.Size = UDim2.fromOffset(26, 26)
		minusBtn.Position = UDim2.new(1, -60, 0.5, -13)
		minusBtn.BackgroundColor3 = Color3.fromRGB(51, 65, 85)
		minusBtn.TextColor3 = Color3.fromRGB(248, 250, 252)
		minusBtn.Font = Enum.Font.GothamBold
		minusBtn.TextSize = 14
		minusBtn.Text = "-"
		minusBtn.ZIndex = 22
		minusBtn.Parent = row
		local mnCorner = Instance.new("UICorner")
		mnCorner.CornerRadius = UDim.new(0, 6)
		mnCorner.Parent = minusBtn

		local plusBtn = Instance.new("TextButton")
		plusBtn.Size = UDim2.fromOffset(26, 26)
		plusBtn.Position = UDim2.new(1, -30, 0.5, -13)
		plusBtn.BackgroundColor3 = Color3.fromRGB(51, 65, 85)
		plusBtn.TextColor3 = Color3.fromRGB(248, 250, 252)
		plusBtn.Font = Enum.Font.GothamBold
		plusBtn.TextSize = 14
		plusBtn.Text = "+"
		plusBtn.ZIndex = 22
		plusBtn.Parent = row
		local plCorner = Instance.new("UICorner")
		plCorner.CornerRadius = UDim.new(0, 6)
		plCorner.Parent = plusBtn

		local function syncRow(): ()
			local vol, isMuted = AudioController.GetChannelState(ch.Key)
			local eff = if isMuted then 0 else vol
			pctLbl.Text = `{math.floor(eff * 100 + 0.5)}%`
			barFill.Size = UDim2.new(eff, 0, 1, 0)
			chMuteBtn.Text = if isMuted then "🔇" else "🔊"
			refreshAudioIcon()
		end

		chMuteBtn.Activated:Connect(function()
			AudioController.ToggleChannelMute(ch.Key)
			syncRow()
		end)
		minusBtn.Activated:Connect(function()
			local vol = AudioController.GetChannelState(ch.Key)
			AudioController.SetChannelVolume(ch.Key, vol - 0.1)
			syncRow()
		end)
		plusBtn.Activated:Connect(function()
			local vol = AudioController.GetChannelState(ch.Key)
			AudioController.SetChannelVolume(ch.Key, vol + 0.1)
			syncRow()
		end)

		syncRow()
	end

	audioBtn.Activated:Connect(function()
		mixerPanel.Visible = not mixerPanel.Visible
	end)

	-- Dock Lateral Esquerdo Unificado (Dark-Glass com barra de acento fina — sem "arco-íris chapado"!)
	local nav = Instance.new("Frame")
	nav.Size = UDim2.fromOffset(126, 364)
	nav.Position = UDim2.new(0, 14, 0.5, -156)
	nav.BackgroundTransparency = 1
	nav.Parent = screenGui

	local navLayout = Instance.new("UIListLayout")
	navLayout.Padding = UDim.new(0, 7)
	navLayout.Parent = nav

	local buttons = {
		{ Label = "🎒  Mochila", Key = "Inventory", Accent = Color3.fromRGB(56, 189, 248) },
		{ Label = "⚓  Sondas", Key = "Gear", Accent = Color3.fromRGB(34, 211, 238) },
		{ Label = "⛵  Barcos", Key = "Boats", Accent = Color3.fromRGB(20, 184, 166) },
		{ Label = "🧭  Explorar", Key = "Explore", Accent = Color3.fromRGB(244, 114, 182) },
		{ Label = "📖  Catálogo", Key = "Catalog", Accent = Color3.fromRGB(129, 140, 248) },
		{ Label = "💎  Loja", Key = "Shop", Accent = Color3.fromRGB(192, 132, 252) },
		{ Label = "🎁  Prêmios", Key = "Rewards", Accent = Color3.fromRGB(52, 211, 153) },
		{ Label = "🤝  Trocas", Key = "Trade", Accent = Color3.fromRGB(251, 191, 36) },
	}

	for _, b in ipairs(buttons) do
		local btn = Instance.new("TextButton")
		btn.Size = UDim2.new(1, 0, 0, 38)
		btn.BackgroundColor3 = SURFACE_DARK
		btn.BackgroundTransparency = 0.14
		btn.TextColor3 = Color3.fromRGB(241, 245, 249)
		btn.TextXAlignment = Enum.TextXAlignment.Left
		btn.Font = Enum.Font.GothamMedium
		btn.TextSize = 13
		btn.Text = `   {b.Label}`
		btn.AutoButtonColor = false
		btn.Parent = nav
		styleGlass(btn, 10, BORDER_SUBTLE, 0.4)

		-- Filete lateral colorido elegante
		local accentBar = Instance.new("Frame")
		accentBar.Size = UDim2.new(0, 4, 0.62, 0)
		accentBar.Position = UDim2.new(0, 4, 0.19, 0)
		accentBar.BackgroundColor3 = b.Accent
		accentBar.BorderSizePixel = 0
		accentBar.Parent = btn
		local acCorner = Instance.new("UICorner")
		acCorner.CornerRadius = UDim.new(1, 0)
		acCorner.Parent = accentBar

		btn.MouseEnter:Connect(function()
			TweenService:Create(btn, TweenInfo.new(0.12), { BackgroundColor3 = CARD_DARK }):Play()
		end)
		btn.MouseLeave:Connect(function()
			TweenService:Create(btn, TweenInfo.new(0.12), { BackgroundColor3 = SURFACE_DARK })
				:Play()
		end)
		btn.Activated:Connect(function()
			if b.Key == "Trade" then
				if tradeToggleCallback then
					tradeToggleCallback()
				end
			else
				toggleModal(b.Key)
			end
		end)
	end

	-- Botão rápido ergonômico "⛵ Barco" ao lado esquerdo do botão Lançar Sonda (PC + Mobile)
	local quickBoatBtn = Instance.new("TextButton")
	quickBoatBtn.Name = "QuickBoatButton"
	quickBoatBtn.Size = UDim2.fromOffset(88, 44)
	quickBoatBtn.Position = UDim2.new(0.5, -206, 1, -71)
	quickBoatBtn.BackgroundColor3 = SURFACE_DARK
	quickBoatBtn.BackgroundTransparency = 0.14
	quickBoatBtn.TextColor3 = Color3.fromRGB(241, 245, 249)
	quickBoatBtn.Font = Enum.Font.GothamBold
	quickBoatBtn.TextSize = 13
	quickBoatBtn.Text = "⛵ Barco"
	quickBoatBtn.Parent = screenGui
	styleGlass(quickBoatBtn, 22, Color3.fromRGB(20, 184, 166), 0.3)
	quickBoatBtn.Activated:Connect(function()
		Remotes.Get("BoatAction"):FireServer("ToggleSpawn")
	end)

	-- Modal Dark-Ocean Glass central (mais espaçoso p/ cards 3D)
	local modal = Instance.new("Frame")
	modal.Name = "MainModal"
	modal.Size = UDim2.fromOffset(486, 404)
	modal.Position = UDim2.new(0.5, -243, 0.5, -202)
	modal.BackgroundColor3 = SURFACE_DARK
	modal.BackgroundTransparency = 0.05
	modal.Visible = false
	modal.Parent = screenGui
	styleGlass(modal, 16, Color3.fromRGB(56, 189, 248), 0.35)
	modalFrame = modal

	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, -56, 0, 42)
	title.Position = UDim2.fromOffset(16, 6)
	title.BackgroundTransparency = 1
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Font = Enum.Font.GothamBold
	title.TextSize = 15
	title.TextColor3 = Color3.fromRGB(248, 250, 252)
	title.Parent = modal
	modalTitle = title

	makePillButton(
		modal,
		"✕",
		Color3.fromRGB(51, 65, 85),
		UDim2.fromOffset(32, 32),
		UDim2.new(1, -42, 0, 10),
		function()
			modal.Visible = false
			activeModal = nil
		end
	)

	local scroll = Instance.new("ScrollingFrame")
	scroll.Size = UDim2.new(1, -24, 1, -60)
	scroll.Position = UDim2.fromOffset(12, 50)
	scroll.BackgroundTransparency = 1
	scroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.ScrollBarThickness = 5
	scroll.ScrollBarImageColor3 = Color3.fromRGB(100, 116, 139)
	scroll.Parent = modal
	modalScroll = scroll
	ensureListLayout()
end

function HUDController.Init(): ()
	-- Sem dependências síncronas
end

function HUDController.Start(): ()
	buildHud()
	StateController.OnChanged(refreshTopHud)
	refreshTopHud()
end

return HUDController
