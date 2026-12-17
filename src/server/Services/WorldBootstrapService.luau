--!strict

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RelicsConfig = require(ReplicatedStorage.Shared.Config.RelicsConfig)
local ZonesConfig = require(ReplicatedStorage.Shared.Config.ZonesConfig)
local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig)

local WorldBootstrapService = {}

local function createAnchoredPart(props: {
	Name: string,
	Size: Vector3,
	CFrame: CFrame,
	Color: Color3,
	Material: Enum.Material?,
	Transparency: number?,
	CanCollide: boolean?,
	Shape: Enum.PartType?,
	Parent: Instance,
}): Part
	local part = Instance.new("Part")
	part.Name = props.Name
	part.Size = props.Size
	part.CFrame = props.CFrame
	part.Color = props.Color
	part.Material = props.Material or Enum.Material.SmoothPlastic
	part.Transparency = props.Transparency or 0
	part.CanCollide = if props.CanCollide ~= nil then props.CanCollide else true
	if props.Shape then
		part.Shape = props.Shape
	end
	part.Anchored = true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = props.Parent
	return part
end

local function addLabelBillboard(
	parent: BasePart,
	text: string,
	accent: Color3,
	offsetY: number
): TextLabel
	local bb = Instance.new("BillboardGui")
	bb.Name = "SignGui"
	bb.Size = UDim2.fromOffset(220, 46)
	bb.StudsOffset = Vector3.new(0, offsetY, 0)
	bb.AlwaysOnTop = false
	bb.MaxDistance = 160
	bb.Parent = parent

	local label = Instance.new("TextLabel")
	label.Name = "Title"
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundColor3 = Color3.fromRGB(15, 23, 42)
	label.BackgroundTransparency = 0.25
	label.Font = Enum.Font.GothamBold
	label.TextSize = 15
	label.TextScaled = true
	label.TextColor3 = accent
	label.Text = text
	label.Parent = bb

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = label
	return label
end

local function buildRelicTemplates(): ()
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	if not assets then
		assets = Instance.new("Folder")
		assets.Name = "Assets"
		assets.Parent = ReplicatedStorage
	end

	local relicsFolder = (assets :: Folder):FindFirstChild("Relics")
	if not relicsFolder then
		relicsFolder = Instance.new("Folder")
		relicsFolder.Name = "Relics"
		relicsFolder.Parent = assets
	end

	for _, def in ipairs(RelicsConfig.List) do
		if not (relicsFolder :: Folder):FindFirstChild(def.Id) then
			local part = Instance.new("Part")
			part.Name = def.Id
			part.Color = Color3.fromHex(def.BaseColorHex)
			part.Material = Enum.Material.SmoothPlastic
			part.Anchored = true
			part.CanCollide = false

			if def.Shape == "Orb" then
				part.Shape = Enum.PartType.Ball
				part.Size = Vector3.new(2.0, 2.0, 2.0)
			elseif def.Shape == "Crystal" then
				part.Size = Vector3.new(1.4, 2.6, 1.4)
				part.Material = Enum.Material.Glass
			elseif def.Shape == "Crown" then
				part.Shape = Enum.PartType.Cylinder
				part.Size = Vector3.new(1.2, 2.2, 2.2)
				part.Material = Enum.Material.Metal
			elseif def.Shape == "Chest" then
				part.Size = Vector3.new(2.4, 1.6, 1.6)
				part.Material = Enum.Material.WoodPlanks
			elseif def.Shape == "Monolith" then
				part.Size = Vector3.new(1.4, 3.0, 1.2)
				part.Material = Enum.Material.Slate
			elseif def.Shape == "Anchor" then
				part.Size = Vector3.new(2.2, 2.4, 0.8)
				part.Material = Enum.Material.Metal
			elseif def.Shape == "Chalice" then
				part.Shape = Enum.PartType.Cylinder
				part.Size = Vector3.new(2.2, 1.5, 1.5)
				part.Material = Enum.Material.Metal
			else
				-- Compass
				part.Shape = Enum.PartType.Cylinder
				part.Size = Vector3.new(0.6, 2.0, 2.0)
				part.Material = Enum.Material.Metal
			end

			part.Parent = relicsFolder
		end
	end
end

local function buildArchipelagoGreybox(): ()
	if workspace:FindFirstChild("AbyssalWorld") then
		return
	end

	local world = Instance.new("Folder")
	world.Name = "AbyssalWorld"
	world.Parent = workspace

	-- Iluminação limpa inicial
	Lighting.ClockTime = 13.5
	Lighting.Brightness = 2.4
	Lighting.FogEnd = 650

	-- Oceano estilizado (camada visual + fundo)
	createAnchoredPart({
		Name = "OceanFloor",
		Size = Vector3.new(900, 4, 900),
		CFrame = CFrame.new(0, -18, -120),
		Color = Color3.fromRGB(15, 23, 42),
		Material = Enum.Material.Sand,
		Parent = world,
	})

	createAnchoredPart({
		Name = "OceanSurface",
		Size = Vector3.new(900, 1, 900),
		CFrame = CFrame.new(0, 0, -120),
		Color = Color3.fromRGB(14, 165, 233),
		Material = Enum.Material.Glass,
		Transparency = 0.35,
		CanCollide = false,
		Parent = world,
	})

	-- Cais Central (Hub Social)
	local dock = createAnchoredPart({
		Name = "CentralDock",
		Size = Vector3.new(64, 3, 42),
		CFrame = CFrame.new(0, 2.5, 0),
		Color = Color3.fromRGB(146, 102, 62),
		Material = Enum.Material.WoodPlanks,
		Parent = world,
	})

	-- Pier estendido para a água das Águas Rasas
	createAnchoredPart({
		Name = "ShallowsPier",
		Size = Vector3.new(14, 2.5, 36),
		CFrame = CFrame.new(0, 2.5, -36),
		Color = Color3.fromRGB(133, 91, 54),
		Material = Enum.Material.WoodPlanks,
		Parent = world,
	})

	-- SpawnLocation limpo no centro do Cais
	local spawnLoc = Instance.new("SpawnLocation")
	spawnLoc.Name = "HubSpawn"
	spawnLoc.Size = Vector3.new(10, 1, 10)
	spawnLoc.CFrame = CFrame.new(0, 4.5, 6)
	spawnLoc.Anchored = true
	spawnLoc.Neutral = true
	spawnLoc.Material = Enum.Material.SmoothPlastic
	spawnLoc.Color = Color3.fromRGB(56, 189, 248)
	spawnLoc.Parent = world

	-- Balcão do Mercador (Venda & Sondas)
	local merchantStand = createAnchoredPart({
		Name = "MerchantStand",
		Size = Vector3.new(10, 4, 6),
		CFrame = CFrame.new(-18, 6, -8),
		Color = Color3.fromRGB(180, 83, 9),
		Material = Enum.Material.Wood,
		Parent = world,
	})
	addLabelBillboard(merchantStand, "💰 MERCADOR & SONDAS", Color3.fromRGB(250, 204, 21), 5)

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "QuickSellPrompt"
	prompt.ActionText = "Vender Relíquias"
	prompt.ObjectText = "Mercador do Cais"
	prompt.MaxActivationDistance = 14
	prompt.HoldDuration = 0
	prompt.Parent = merchantStand

	-- Lanterna decorativa no Cais
	for _, xPos in ipairs({ -28, 28 }) do
		local post = createAnchoredPart({
			Name = "DockLantern",
			Size = Vector3.new(1.5, 10, 1.5),
			CFrame = CFrame.new(xPos, 9, -18),
			Color = Color3.fromRGB(30, 41, 59),
			Material = Enum.Material.Metal,
			Parent = world,
		})
		local bulb = createAnchoredPart({
			Name = "LanternBulb",
			Size = Vector3.new(2.2, 2.2, 2.2),
			CFrame = CFrame.new(xPos, 14.5, -18),
			Color = Color3.fromRGB(253, 224, 71),
			Material = Enum.Material.Neon,
			Shape = Enum.PartType.Ball,
			Parent = post,
		})
		local light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(253, 224, 71)
		light.Range = 36
		light.Brightness = 1.6
		light.Parent = bulb
	end

	-- Marcadores das 3 Zonas de Profundidade
	local zonesFolder = Instance.new("Folder")
	zonesFolder.Name = "Zones"
	zonesFolder.Parent = world

	for _, zone in ipairs(ZonesConfig.List) do
		local buoy = createAnchoredPart({
			Name = zone.Id,
			Size = Vector3.new(6, 8, 6),
			CFrame = CFrame.new(zone.Center + Vector3.new(0, 4, 0)),
			Color = Color3.fromHex(zone.AccentColorHex),
			Material = Enum.Material.Neon,
			Shape = Enum.PartType.Cylinder,
			CanCollide = false,
			Parent = zonesFolder,
		})
		local costTag = if zone.UnlockCost > 0 then ` ({zone.UnlockCost} moedas)` else " (Livre)"
		addLabelBillboard(buoy, `🌊 {zone.Name}{costTag}`, Color3.fromHex(zone.AccentColorHex), 7)

		-- Plataforma de apoio em zonas avançadas
		if zone.UnlockCost > 0 then
			createAnchoredPart({
				Name = `{zone.Id}_Platform`,
				Size = Vector3.new(26, 3, 26),
				CFrame = CFrame.new(zone.Center + Vector3.new(0, 2.5, zone.Radius * 0.65)),
				Color = Color3.fromRGB(51, 65, 85),
				Material = Enum.Material.Slate,
				Parent = zonesFolder,
			})
		end
	end

	-- 12 Balsas / Galerias Flutuantes em arco ao redor do Cais Central
	local raftsFolder = Instance.new("Folder")
	raftsFolder.Name = "GalleryRafts"
	raftsFolder.Parent = world

	local totalRafts = GameConfig.TARGET_SERVER_SIZE
	for i = 1, totalRafts do
		local angle = math.rad(-75 + ((i - 1) / math.max(1, totalRafts - 1)) * 150)
		local radius = 64
		local raftPos = Vector3.new(math.sin(angle) * radius, 2.2, 22 + math.cos(angle) * radius)
		local raftCFrame = CFrame.lookAt(raftPos, dock.Position)

		local raftModel = Instance.new("Model")
		raftModel.Name = `Raft_{i}`
		raftModel.Parent = raftsFolder

		local deck = createAnchoredPart({
			Name = "Deck",
			Size = Vector3.new(22, 2, 16),
			CFrame = raftCFrame,
			Color = Color3.fromRGB(161, 114, 70),
			Material = Enum.Material.WoodPlanks,
			Parent = raftModel,
		})
		raftModel.PrimaryPart = deck
		addLabelBillboard(deck, `Galeria Livre #{i}`, Color3.fromRGB(226, 232, 240), 7)

		-- 12 Pedestais (2 fileiras x 6) por balsa
		local pedestalsFolder = Instance.new("Folder")
		pedestalsFolder.Name = "Pedestals"
		pedestalsFolder.Parent = raftModel

		for slot = 1, 12 do
			local row = if slot <= 6 then 0 else 1
			local col = ((slot - 1) % 6)
			local localOffset = Vector3.new(-7.5 + col * 3.0, 2.0, -3.5 + row * 7.0)
			local ped = createAnchoredPart({
				Name = `Pedestal_{slot}`,
				Size = Vector3.new(2.2, 2.0, 2.2),
				CFrame = raftCFrame * CFrame.new(localOffset),
				Color = if slot <= 6
					then Color3.fromRGB(71, 85, 105)
					else Color3.fromRGB(49, 46, 129),
				Material = Enum.Material.Slate,
				Parent = pedestalsFolder,
			})
			ped:SetAttribute("SlotIndex", slot)
		end
	end
end

function WorldBootstrapService.Init(): ()
	buildRelicTemplates()
	buildArchipelagoGreybox()
end

function WorldBootstrapService.Start(): ()
	-- Mapa e templates já prontos no Init antes dos demais Services
end

return WorldBootstrapService
