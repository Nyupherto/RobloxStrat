--!strict

local Lighting = game:GetService("Lighting")
local MaterialService = game:GetService("MaterialService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RelicsConfig = require(ReplicatedStorage.Shared.Config.RelicsConfig)
local RodsConfig = require(ReplicatedStorage.Shared.Config.RodsConfig)
local ZonesConfig = require(ReplicatedStorage.Shared.Config.ZonesConfig)
local ExplorationConfig = require(ReplicatedStorage.Shared.Config.ExplorationConfig)
local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig)

local WorldBootstrapService = {}

local function createPart(props: {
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

-- Constrói passarela/ponte contínua exata entre dois pontos 3D (zero buracos!)
local function buildWalkway(
	parent: Instance,
	name: string,
	fromPos: Vector3,
	toPos: Vector3,
	width: number,
	color: Color3,
	material: Enum.Material
): Part
	local delta = toPos - fromPos
	local length = delta.Magnitude + 2.0
	local mid = (fromPos + toPos) * 0.5
	return createPart({
		Name = name,
		Size = Vector3.new(width, 1.6, length),
		CFrame = CFrame.lookAt(mid, toPos),
		Color = color,
		Material = material,
		Parent = parent,
	})
end

local function addWorldSign(
	parent: BasePart,
	text: string,
	accent: Color3,
	studsSize: Vector2,
	offsetY: number,
	maxDist: number
): TextLabel
	local bb = Instance.new("BillboardGui")
	bb.Name = "SignGui"
	bb.Size = UDim2.fromScale(studsSize.X, studsSize.Y)
	bb.StudsOffset = Vector3.new(0, offsetY, 0)
	bb.AlwaysOnTop = false
	bb.MaxDistance = maxDist
	bb.Parent = parent

	local label = Instance.new("TextLabel")
	label.Name = "Title"
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundColor3 = Color3.fromRGB(11, 18, 32)
	label.BackgroundTransparency = 0.18
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	label.TextColor3 = accent
	label.Text = text
	label.Visible = text ~= ""
	label.Parent = bb

	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0.08, 0)
	pad.PaddingRight = UDim.new(0.08, 0)
	pad.PaddingTop = UDim.new(0.14, 0)
	pad.PaddingBottom = UDim.new(0.14, 0)
	pad.Parent = label

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.26, 0)
	corner.Parent = label

	local stroke = Instance.new("UIStroke")
	stroke.Color = accent
	stroke.Transparency = 0.35
	stroke.Thickness = 1.6
	stroke.Parent = label

	return label
end

local function setupCinematicLighting(): ()
	pcall(function()
		MaterialService.Use2022Materials = true
	end)

	Lighting.ClockTime = 14.6
	Lighting.Brightness = 2.6
	Lighting.GlobalShadows = true
	Lighting.EnvironmentDiffuseScale = 0.75
	Lighting.EnvironmentSpecularScale = 0.85
	Lighting.Ambient = Color3.fromRGB(64, 86, 114)
	Lighting.OutdoorAmbient = Color3.fromRGB(110, 142, 178)
	Lighting.FogEnd = 100000

	if not Lighting:FindFirstChildOfClass("Atmosphere") then
		local atmo = Instance.new("Atmosphere")
		atmo.Density = 0.23
		atmo.Offset = 0.12
		atmo.Color = Color3.fromRGB(186, 230, 253)
		atmo.Decay = Color3.fromRGB(96, 165, 250)
		atmo.Glare = 0.18
		atmo.Haze = 0.9
		atmo.Parent = Lighting
	end

	if not Lighting:FindFirstChildOfClass("SunRaysEffect") then
		local rays = Instance.new("SunRaysEffect")
		rays.Intensity = 0.08
		rays.Spread = 0.72
		rays.Parent = Lighting
	end

	if not Lighting:FindFirstChildOfClass("BloomEffect") then
		local bloom = Instance.new("BloomEffect")
		bloom.Intensity = 0.35
		bloom.Size = 20
		bloom.Threshold = 1.2
		bloom.Parent = Lighting
	end

	if not Lighting:FindFirstChildOfClass("ColorCorrectionEffect") then
		local cc = Instance.new("ColorCorrectionEffect")
		cc.Contrast = 0.08
		cc.Saturation = 0.16
		cc.Brightness = 0.02
		cc.Parent = Lighting
	end
end

-- =============================================================================
-- TEMPLATES 3D DE RELÍQUIAS (40) & SONDAS (6)
-- =============================================================================
local function buildRelicAndRodTemplates(): ()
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
			local model = Instance.new("Model")
			model.Name = def.Id
			local primaryColor = Color3.fromHex(def.BaseColorHex)
			local trimColor = Color3.fromRGB(250, 204, 21)

			local core = createPart({
				Name = "Core",
				Size = Vector3.new(1.8, 1.8, 1.8),
				CFrame = CFrame.new(),
				Color = primaryColor,
				Material = Enum.Material.Metal,
				CanCollide = false,
				Parent = model,
			})
			model.PrimaryPart = core

			if def.Shape == "Crown" then
				core.Size = Vector3.new(2.0, 0.72, 2.0)
				for spike = 1, 5 do
					local ang = math.rad(spike * 72)
					createPart({
						Name = `Spike_{spike}`,
						Size = Vector3.new(0.42, 1.15, 0.42),
						CFrame = CFrame.new(math.cos(ang) * 0.78, 0.78, math.sin(ang) * 0.78),
						Color = trimColor,
						Material = Enum.Material.Neon,
						CanCollide = false,
						Parent = model,
					})
				end
			elseif def.Shape == "Crystal" then
				core.Size = Vector3.new(1.1, 2.9, 1.1)
				core.Material = Enum.Material.Glass
				for shard = 1, 3 do
					local ang = math.rad(shard * 120)
					createPart({
						Name = `Shard_{shard}`,
						Size = Vector3.new(0.65, 1.8, 0.65),
						CFrame = CFrame.new(math.cos(ang) * 0.68, -0.3, math.sin(ang) * 0.68)
							* CFrame.Angles(math.rad(18), ang, 0),
						Color = primaryColor,
						Material = Enum.Material.Neon,
						CanCollide = false,
						Parent = model,
					})
				end
			elseif def.Shape == "Chest" then
				core.Size = Vector3.new(2.4, 1.5, 1.65)
				core.Material = Enum.Material.WoodPlanks
				createPart({
					Name = "GoldBand",
					Size = Vector3.new(2.5, 0.34, 1.75),
					CFrame = CFrame.new(0, 0.42, 0),
					Color = trimColor,
					Material = Enum.Material.Metal,
					CanCollide = false,
					Parent = model,
				})
				createPart({
					Name = "GemClasp",
					Size = Vector3.new(0.46, 0.56, 0.28),
					CFrame = CFrame.new(0, 0.38, -0.84),
					Color = trimColor,
					Material = Enum.Material.Neon,
					CanCollide = false,
					Parent = model,
				})
			elseif def.Shape == "Orb" then
				core.Shape = Enum.PartType.Ball
				core.Size = Vector3.new(1.9, 1.9, 1.9)
				core.Material = Enum.Material.Neon
				createPart({
					Name = "OrbitRing",
					Size = Vector3.new(0.22, 2.7, 2.7),
					CFrame = CFrame.Angles(math.rad(25), 0, math.rad(72)),
					Color = trimColor,
					Material = Enum.Material.Metal,
					Shape = Enum.PartType.Cylinder,
					CanCollide = false,
					Parent = model,
				})
			elseif def.Shape == "Anchor" then
				core.Size = Vector3.new(0.55, 2.8, 0.55)
				createPart({
					Name = "Crossbar",
					Size = Vector3.new(1.85, 0.44, 0.44),
					CFrame = CFrame.new(0, 0.78, 0),
					Color = trimColor,
					Material = Enum.Material.Metal,
					CanCollide = false,
					Parent = model,
				})
				createPart({
					Name = "Fluke",
					Size = Vector3.new(2.35, 0.54, 0.54),
					CFrame = CFrame.new(0, -1.1, 0),
					Color = primaryColor,
					Material = Enum.Material.Metal,
					CanCollide = false,
					Parent = model,
				})
			elseif def.Shape == "Chalice" then
				core.Size = Vector3.new(0.55, 1.4, 0.55)
				createPart({
					Name = "Cup",
					Size = Vector3.new(1.55, 1.15, 1.55),
					CFrame = CFrame.new(0, 0.92, 0),
					Color = primaryColor,
					Material = Enum.Material.Metal,
					CanCollide = false,
					Parent = model,
				})
				createPart({
					Name = "Base",
					Size = Vector3.new(1.35, 0.32, 1.35),
					CFrame = CFrame.new(0, -0.75, 0),
					Color = trimColor,
					Material = Enum.Material.Metal,
					CanCollide = false,
					Parent = model,
				})
			elseif def.Shape == "Monolith" then
				core.Size = Vector3.new(1.4, 3.1, 0.95)
				core.Material = Enum.Material.Slate
				createPart({
					Name = "RuneCore",
					Size = Vector3.new(0.52, 2.0, 1.05),
					CFrame = CFrame.new(0, 0.08, 0),
					Color = trimColor,
					Material = Enum.Material.Neon,
					CanCollide = false,
					Parent = model,
				})
			else
				core.Shape = Enum.PartType.Cylinder
				core.Size = Vector3.new(0.56, 2.15, 2.15)
				core.CFrame = CFrame.Angles(0, 0, math.rad(90))
				createPart({
					Name = "Needle",
					Size = Vector3.new(0.32, 0.22, 1.45),
					CFrame = CFrame.new(0, 0.34, 0),
					Color = Color3.fromRGB(239, 68, 68),
					Material = Enum.Material.Neon,
					CanCollide = false,
					Parent = model,
				})
			end

			model.Parent = relicsFolder
		end
	end

	local rodsFolder = (assets :: Folder):FindFirstChild("Rods")
	if not rodsFolder then
		rodsFolder = Instance.new("Folder")
		rodsFolder.Name = "Rods"
		rodsFolder.Parent = assets
	end

	for _, rod in ipairs(RodsConfig.List) do
		if not (rodsFolder :: Folder):FindFirstChild(rod.Id) then
			local model = Instance.new("Model")
			model.Name = rod.Id
			local accent = Color3.fromHex(rod.ColorHex)

			local shaft = createPart({
				Name = "Shaft",
				Size = Vector3.new(0.24, 4.4, 0.24),
				CFrame = CFrame.new(),
				Color = accent,
				Material = Enum.Material.Metal,
				CanCollide = false,
				Parent = model,
			})
			model.PrimaryPart = shaft

			createPart({
				Name = "Handle",
				Size = Vector3.new(0.40, 1.15, 0.40),
				CFrame = CFrame.new(0, -1.7, 0),
				Color = Color3.fromRGB(30, 41, 59),
				Material = Enum.Material.Fabric,
				CanCollide = false,
				Parent = model,
			})
			createPart({
				Name = "Reel",
				Size = Vector3.new(0.62, 0.62, 0.62),
				CFrame = CFrame.new(0.38, -0.9, 0),
				Color = Color3.fromRGB(250, 204, 21),
				Material = Enum.Material.Metal,
				Shape = Enum.PartType.Ball,
				CanCollide = false,
				Parent = model,
			})
			local tip = createPart({
				Name = "TipGlow",
				Size = Vector3.new(0.42, 0.42, 0.42),
				CFrame = CFrame.new(0, 2.25, 0),
				Color = accent,
				Material = Enum.Material.Neon,
				Shape = Enum.PartType.Ball,
				CanCollide = false,
				Parent = model,
			})
			local tipAtt = Instance.new("Attachment")
			tipAtt.Name = "LineTip"
			tipAtt.Parent = tip

			model.Parent = rodsFolder
		end
	end
end

-- =============================================================================
-- HELPER CONSTRUTORES ARQUITETÔNICOS
-- =============================================================================
local function buildPalmTree(parent: Instance, basePos: Vector3, yawDeg: number, scale: number): ()
	local tree = Instance.new("Model")
	tree.Name = "PalmTree"
	tree.Parent = parent

	local currentCF = CFrame.new(basePos) * CFrame.Angles(0, math.rad(yawDeg), 0)
	for seg = 1, 5 do
		local h = 2.7 * scale
		local w = (1.35 - seg * 0.14) * scale
		currentCF = currentCF * CFrame.Angles(math.rad(6), 0, 0) * CFrame.new(0, h * 0.5, 0)
		createPart({
			Name = `Trunk_{seg}`,
			Size = Vector3.new(w, h, w),
			CFrame = currentCF,
			Color = Color3.fromRGB(132, 92, 56),
			Material = Enum.Material.Wood,
			Parent = tree,
		})
		currentCF = currentCF * CFrame.new(0, h * 0.45, 0)
	end

	for leaf = 1, 7 do
		local leafCF = currentCF
			* CFrame.Angles(0, math.rad(leaf * (360 / 7)), 0)
			* CFrame.Angles(math.rad(26), 0, 0)
			* CFrame.new(0, 0, -3.0 * scale)
		createPart({
			Name = `Frond_{leaf}`,
			Size = Vector3.new(1.6 * scale, 0.32 * scale, 6.0 * scale),
			CFrame = leafCF,
			Color = Color3.fromRGB(36, 152, 74),
			Material = Enum.Material.Grass,
			CanCollide = false,
			Parent = tree,
		})
	end
end

local function buildHarborHouse(
	parent: Instance,
	cframe: CFrame,
	wallColor: Color3,
	roofColor: Color3,
	size: Vector3
): ()
	local house = Instance.new("Model")
	house.Name = "HarborHouse"
	house.Parent = parent

	createPart({
		Name = "Walls",
		Size = size,
		CFrame = cframe * CFrame.new(0, size.Y * 0.5, 0),
		Color = wallColor,
		Material = Enum.Material.Limestone,
		Parent = house,
	})
	createPart({
		Name = "Roof",
		Size = Vector3.new(size.X + 2.4, 2.2, size.Z + 2.4),
		CFrame = cframe * CFrame.new(0, size.Y + 1.1, 0),
		Color = roofColor,
		Material = Enum.Material.Slate,
		Parent = house,
	})
	createPart({
		Name = "Door",
		Size = Vector3.new(3.4, 6.2, 0.5),
		CFrame = cframe * CFrame.new(0, 3.1, -size.Z * 0.5 - 0.1),
		Color = Color3.fromRGB(104, 64, 34),
		Material = Enum.Material.WoodPlanks,
		Parent = house,
	})
	for _, wx in ipairs({ -size.X * 0.28, size.X * 0.28 }) do
		createPart({
			Name = "Window",
			Size = Vector3.new(2.8, 3.2, 0.5),
			CFrame = cframe * CFrame.new(wx, size.Y * 0.58, -size.Z * 0.5 - 0.1),
			Color = Color3.fromRGB(254, 240, 138),
			Material = Enum.Material.Neon,
			Parent = house,
		})
	end
end

local function buildCoralArch(
	parent: Instance,
	centerPos: Vector3,
	yawDeg: number,
	color: Color3,
	span: number
): ()
	local arch = Instance.new("Model")
	arch.Name = "CoralArch"
	arch.Parent = parent

	local baseCF = CFrame.new(centerPos) * CFrame.Angles(0, math.rad(yawDeg), 0)
	local steps = 11
	for i = 0, steps do
		local t = (i / steps) * math.pi
		local x = math.cos(t) * (span * 0.5)
		local y = math.sin(t) * (span * 0.44)
		local segCF = baseCF * CFrame.new(x, y, 0) * CFrame.Angles(0, 0, t - math.pi * 0.5)
		createPart({
			Name = `ArchSeg_{i}`,
			Size = Vector3.new(5.5, 9.5, 5.5),
			CFrame = segCF,
			Color = color,
			Material = Enum.Material.Limestone,
			Parent = arch,
		})
		if i % 2 == 1 then
			createPart({
				Name = `CoralBranch_{i}`,
				Size = Vector3.new(2.2, 7.5, 2.2),
				CFrame = segCF
					* CFrame.new(0, 5.2, 0)
					* CFrame.Angles(math.rad(24), math.rad(i * 35), 0),
				Color = color,
				Material = Enum.Material.Neon,
				CanCollide = false,
				Parent = arch,
			})
		end
	end
end

local function buildBiolumTree(parent: Instance, basePos: Vector3, glowColor: Color3): ()
	local tree = Instance.new("Model")
	tree.Name = "BiolumTree"
	tree.Parent = parent

	createPart({
		Name = "Trunk",
		Size = Vector3.new(3.2, 16, 3.2),
		CFrame = CFrame.new(basePos + Vector3.new(0, 8, 0))
			* CFrame.Angles(math.rad(6), 0, math.rad(-4)),
		Color = Color3.fromRGB(30, 27, 46),
		Material = Enum.Material.Wood,
		Parent = tree,
	})
	local canopy = createPart({
		Name = "Canopy",
		Size = Vector3.new(15, 7, 15),
		CFrame = CFrame.new(basePos + Vector3.new(0, 17, 0)),
		Color = glowColor,
		Material = Enum.Material.Neon,
		Transparency = 0.25,
		Shape = Enum.PartType.Ball,
		CanCollide = false,
		Parent = tree,
	})
	local light = Instance.new("PointLight")
	light.Color = glowColor
	light.Range = 38
	light.Brightness = 1.8
	light.Parent = canopy
end

-- Muralha costeira + Portão Místico físico intransponível entre Biomas
local function buildCanyonGate(
	gatesFolder: Instance,
	worldFolder: Instance,
	zone: ZonesConfig.ZoneDef
): ()
	if not zone.GateZ then
		return
	end
	local gz = zone.GateZ
	local accent = Color3.fromHex(zone.AccentColorHex)
	local wallMat = if zone.Id == "CoralReef"
		then Enum.Material.Limestone
		elseif zone.Id == "VolcanicCaldera" then Enum.Material.Basalt
		else Enum.Material.Slate
	local wallCol = if zone.Id == "CoralReef"
		then Color3.fromRGB(148, 163, 184)
		elseif zone.Id == "VolcanicCaldera" then Color3.fromRGB(30, 35, 44)
		else Color3.fromRGB(24, 24, 42)

	-- Muralhas maciças fechando toda a travessia a Oeste e Leste (Y = -20 até Y = +72!)
	createPart({
		Name = `CliffWallWest_{zone.Id}`,
		Size = Vector3.new(280, 92, 26),
		CFrame = CFrame.new(-158, 26, gz),
		Color = wallCol,
		Material = wallMat,
		Parent = worldFolder,
	})
	createPart({
		Name = `CliffWallEast_{zone.Id}`,
		Size = Vector3.new(280, 92, 26),
		CFrame = CFrame.new(158, 26, gz),
		Color = wallCol,
		Material = wallMat,
		Parent = worldFolder,
	})

	-- Ponte física atravessando a garganta central (X = -18..+18)
	createPart({
		Name = `PassBridge_{zone.Id}`,
		Size = Vector3.new(24, 2.2, 68),
		CFrame = CFrame.new(0, 3.0, gz),
		Color = Color3.fromRGB(110, 78, 48),
		Material = Enum.Material.WoodPlanks,
		Parent = worldFolder,
	})

	-- Pilares e Verga do Arco Monumental
	for _, px in ipairs({ -16, 16 }) do
		createPart({
			Name = `GatePillar_{zone.Id}`,
			Size = Vector3.new(6, 46, 8),
			CFrame = CFrame.new(px, 23, gz),
			Color = wallCol,
			Material = Enum.Material.Marble,
			Parent = worldFolder,
		})
		createPart({
			Name = `GateRuneStrip_{zone.Id}`,
			Size = Vector3.new(1.4, 38, 8.4),
			CFrame = CFrame.new(px, 23, gz),
			Color = accent,
			Material = Enum.Material.Neon,
			CanCollide = false,
			Parent = worldFolder,
		})
	end
	createPart({
		Name = `GateLintel_{zone.Id}`,
		Size = Vector3.new(42, 7, 10),
		CFrame = CFrame.new(0, 48, gz),
		Color = wallCol,
		Material = Enum.Material.Marble,
		Parent = worldFolder,
	})

	-- Teto invisível alto sobre a garganta p/ evitar pulo por cima
	createPart({
		Name = `GateCeiling_{zone.Id}`,
		Size = Vector3.new(40, 26, 26),
		CFrame = CFrame.new(0, 64, gz),
		Color = wallCol,
		Material = wallMat,
		Parent = worldFolder,
	})

	-- A Barreira de Energia Física (controlada localmente por cliente após desbloqueio!)
	local gateBarrier = createPart({
		Name = `Gate_{zone.Id}`,
		Size = Vector3.new(36, 62, 2.5),
		CFrame = CFrame.new(0, 16, gz), -- De Y = -15 (fundo da água) até Y = +47!
		Color = accent,
		Material = Enum.Material.ForceField,
		Transparency = 0.25,
		CanCollide = true,
		Parent = gatesFolder,
	})
	gateBarrier:SetAttribute("ZoneId", zone.Id)

	local reqLabel = if zone.RequiredSecrets > 0
		then `🔒 {zone.Name}\nExige {zone.RequiredSecrets}/15 Segredos de Exploração`
		else `🔒 {zone.Name}\nDesbloquear: {zone.UnlockCost} Moedas`

	addWorldSign(gateBarrier, reqLabel, accent, Vector2.new(22, 5.2), 4, 120)

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "GateUnlockPrompt"
	prompt.ObjectText = zone.Name
	prompt.ActionText = if zone.RequiredSecrets > 0
		then `Abrir Selo ({zone.RequiredSecrets} Segredos)`
		else `Desbloquear ({zone.UnlockCost} Moedas)`
	prompt.MaxActivationDistance = 18
	prompt.HoldDuration = 0.25
	prompt.RequiresLineOfSight = false
	prompt.Parent = gateBarrier
end

-- =============================================================================
-- TERRENO E CONSTRUÇÃO COMPLETA DOS 5 BIOMAS (2.400+ STUDS)
-- =============================================================================
local function buildMonumentalWorld(): ()
	if workspace:FindFirstChild("AbyssalWorld") then
		return
	end

	setupCinematicLighting()

	local terrain = workspace.Terrain
	terrain:Clear()

	terrain.WaterColor = Color3.fromRGB(16, 134, 188)
	terrain.WaterTransparency = 0.62
	terrain.WaterReflectance = 0.85
	terrain.WaterWaveSize = 0.16
	terrain.WaterWaveSpeed = 12

	-- 1. OCEANO CONTÍNUO DE Z = +280 ATÉ Z = -2050 (3 grandes blocos contínuos)
	for _, zChunk in ipairs({ -140, -960, -1720 }) do
		terrain:FillBlock(CFrame.new(0, -24, zChunk), Vector3.new(760, 10, 860), Enum.Material.Sand)
		terrain:FillBlock(CFrame.new(0, -9, zChunk), Vector3.new(760, 18, 860), Enum.Material.Water)
	end

	-- Muralhas laterais externas do Fjord (Oeste X=-245 e Leste X=+245 ao Sul de Z=-160)
	for zCursor = -180, -1940, -160 do
		local mat = if zCursor > -645
			then Enum.Material.Rock
			elseif zCursor > -1095 then Enum.Material.Basalt
			else Enum.Material.Slate
		terrain:FillBall(Vector3.new(-245, 22, zCursor), 58, mat)
		terrain:FillBall(Vector3.new(245, 22, zCursor), 58, mat)
	end

	local world = Instance.new("Folder")
	world.Name = "AbyssalWorld"
	world.Parent = workspace

	local gatesFolder = Instance.new("Folder")
	gatesFolder.Name = "BiomeGates"
	gatesFolder.Parent = world

	local secretsFolder = Instance.new("Folder")
	secretsFolder.Name = "ExplorationSecrets"
	secretsFolder.Parent = world

	-- =========================================================================
	-- BIOMA 1: PORTO DE SOLIS, VILA COSTEIRA, MARINA CURVA, FAROL & CACHOEIRA
	-- =========================================================================
	local b1 = Instance.new("Folder")
	b1.Name = "Biome1_PortoDeSolis"
	b1.Parent = world

	-- Massa de terra principal da Ilha 1
	terrain:FillCylinder(CFrame.new(0, -1, 86), 10, 145, Enum.Material.Sand)
	terrain:FillCylinder(CFrame.new(0, 3.0, 96), 9, 120, Enum.Material.LeafyGrass)
	-- Montanha Oeste do Farol
	terrain:FillCylinder(CFrame.new(-108, 16, 128), 36, 36, Enum.Material.Rock)
	terrain:FillCylinder(CFrame.new(-108, 33, 128), 6, 26, Enum.Material.LeafyGrass)
	-- Falésia Leste da Gruta da Cachoeira (com câmara oca escavada de Ar!)
	terrain:FillBall(Vector3.new(108, 16, 122), 34, Enum.Material.Rock)
	terrain:FillBlock(CFrame.new(104, 8, 114), Vector3.new(20, 12, 26), Enum.Material.Air)

	-- Piso da Gruta da Cachoeira + Cortina de Água translúcida
	createPart({
		Name = "WaterfallCaveFloor",
		Size = Vector3.new(22, 2, 28),
		CFrame = CFrame.new(104, 3.5, 114),
		Color = Color3.fromRGB(71, 85, 105),
		Material = Enum.Material.Slate,
		Parent = b1,
	})
	createPart({
		Name = "WaterfallCurtain",
		Size = Vector3.new(14, 24, 1.2),
		CFrame = CFrame.new(104, 15, 98),
		Color = Color3.fromRGB(125, 211, 252),
		Material = Enum.Material.Glass,
		Transparency = 0.35,
		CanCollide = false, -- Jogador atravessa a cachoeira para achar o Segredo S02!
		Parent = b1,
	})

	-- Rampa/Escadaria serpenteando até o topo do Farol (leva ao Segredo S01!)
	for step = 0, 16 do
		local t = step / 16
		local pos = Vector3.new(-62 - t * 42, 4.5 + t * 31.5, 72 + t * 52)
		createPart({
			Name = `LighthouseStep_{step}`,
			Size = Vector3.new(10, 2.2, 9),
			CFrame = CFrame.new(pos),
			Color = Color3.fromRGB(148, 163, 184),
			Material = Enum.Material.Cobblestone,
			Parent = b1,
		})
	end

	-- Farol de Solis no topo da montanha (-108, 36, 128)
	createPart({
		Name = "LighthouseDeck",
		Size = Vector3.new(24, 2.4, 24),
		CFrame = CFrame.new(-108, 36.8, 128),
		Color = Color3.fromRGB(203, 213, 225),
		Material = Enum.Material.Cobblestone,
		Parent = b1,
	})
	for seg = 1, 4 do
		createPart({
			Name = `LighthouseTower_{seg}`,
			Size = Vector3.new(7.5, 10 - seg * 0.8, 10 - seg * 0.8),
			CFrame = CFrame.new(-114, 38 + seg * 7.2, 134) * CFrame.Angles(0, 0, math.rad(90)),
			Color = if seg % 2 == 1
				then Color3.fromRGB(248, 250, 252)
				else Color3.fromRGB(220, 38, 38),
			Material = Enum.Material.Limestone,
			Shape = Enum.PartType.Cylinder,
			Parent = b1,
		})
	end
	local lhBeacon = createPart({
		Name = "LighthouseBeacon",
		Size = Vector3.new(5.5, 5.5, 5.5),
		CFrame = CFrame.new(-114, 71, 134),
		Color = Color3.fromRGB(253, 224, 71),
		Material = Enum.Material.Neon,
		Shape = Enum.PartType.Ball,
		Parent = b1,
	})
	local lhLight = Instance.new("PointLight")
	lhLight.Color = Color3.fromRGB(253, 224, 71)
	lhLight.Range = 60
	lhLight.Brightness = 2.5
	lhLight.Parent = lhBeacon

	-- Casas Costeiras Mediterrâneas da Vila de Solis
	buildHarborHouse(
		b1,
		CFrame.new(-38, 6.8, 72) * CFrame.Angles(0, math.rad(16), 0),
		Color3.fromRGB(245, 235, 215),
		Color3.fromRGB(185, 68, 42),
		Vector3.new(18, 13, 14)
	)
	buildHarborHouse(
		b1,
		CFrame.new(0, 7.2, 82),
		Color3.fromRGB(224, 242, 254),
		Color3.fromRGB(30, 64, 175),
		Vector3.new(22, 15, 15)
	)
	buildHarborHouse(
		b1,
		CFrame.new(38, 6.8, 72) * CFrame.Angles(0, math.rad(-16), 0),
		Color3.fromRGB(254, 243, 199),
		Color3.fromRGB(180, 83, 9),
		Vector3.new(18, 13, 14)
	)

	buildPalmTree(b1, Vector3.new(-54, 6.5, 48), 25, 1.1)
	buildPalmTree(b1, Vector3.new(56, 6.5, 52), -30, 1.05)
	buildPalmTree(b1, Vector3.new(-22, 7.2, 102), 85, 1.15)
	buildPalmTree(b1, Vector3.new(26, 7.2, 104), -110, 1.1)

	-- Grande Cais Principal de Solis + Píer da Baía Dourada
	createPart({
		Name = "CentralDock",
		Size = Vector3.new(76, 2.2, 40),
		CFrame = CFrame.new(0, 3.0, 10),
		Color = Color3.fromRGB(138, 94, 56),
		Material = Enum.Material.WoodPlanks,
		Parent = b1,
	})
	createPart({
		Name = "CompassPlaza",
		Size = Vector3.new(0.4, 18, 18),
		CFrame = CFrame.new(0, 4.1, 12) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(226, 232, 240),
		Material = Enum.Material.Marble,
		Shape = Enum.PartType.Cylinder,
		Parent = b1,
	})
	createPart({
		Name = "ShallowsPier",
		Size = Vector3.new(14, 2.0, 44),
		CFrame = CFrame.new(0, 3.0, -32),
		Color = Color3.fromRGB(128, 86, 50),
		Material = Enum.Material.WoodPlanks,
		Parent = b1,
	})

	-- Passarela Costeira Oeste ligando o Cais de Solis até o Portão #1 (sem precisar nadar 150m!)
	buildWalkway(
		b1,
		"SolisCoastWalkA",
		Vector3.new(-34, 3.1, -6),
		Vector3.new(-74, 3.1, -98),
		10,
		Color3.fromRGB(132, 88, 52),
		Enum.Material.WoodPlanks
	)
	buildWalkway(
		b1,
		"SolisCoastWalkB",
		Vector3.new(-74, 3.1, -98),
		Vector3.new(0, 3.1, -178),
		10,
		Color3.fromRGB(132, 88, 52),
		Enum.Material.WoodPlanks
	)

	-- Spawn no centro da Praça da Bússola olhando para a Baía Dourada
	local spawnLoc = Instance.new("SpawnLocation")
	spawnLoc.Name = "HubSpawn"
	spawnLoc.Size = Vector3.new(8, 1, 8)
	spawnLoc.CFrame = CFrame.new(0, 4.4, 18)
	spawnLoc.Anchored = true
	spawnLoc.Neutral = true
	spawnLoc.Transparency = 1
	spawnLoc.CanCollide = false
	spawnLoc.Parent = world
	for _, child in ipairs(spawnLoc:GetChildren()) do
		if child:IsA("Decal") then
			child:Destroy()
		end
	end

	-- Tenda do Mercador (-24, 4.1, 10)
	local stallPos = Vector3.new(-25, 4.1, 10)
	local merchantStand = createPart({
		Name = "MerchantStand",
		Size = Vector3.new(10, 3.2, 4.8),
		CFrame = CFrame.new(stallPos + Vector3.new(0, 1.6, 0)),
		Color = Color3.fromRGB(118, 74, 40),
		Material = Enum.Material.WoodPlanks,
		Parent = world,
	})
	for stripe = -2, 2 do
		createPart({
			Name = `Awning_{stripe}`,
			Size = Vector3.new(2.2, 0.55, 6.4),
			CFrame = CFrame.new(stallPos + Vector3.new(stripe * 2.2, 7.8, -0.2))
				* CFrame.Angles(math.rad(10), 0, 0),
			Color = if stripe % 2 == 0
				then Color3.fromRGB(185, 28, 28)
				else Color3.fromRGB(246, 240, 224),
			Material = Enum.Material.Fabric,
			Parent = merchantStand,
		})
	end
	addWorldSign(
		merchantStand,
		"💰 MERCADOR DO PORTO",
		Color3.fromRGB(250, 204, 21),
		Vector2.new(9, 1.9),
		7.8,
		55
	)

	local sellPrompt = Instance.new("ProximityPrompt")
	sellPrompt.Name = "QuickSellPrompt"
	sellPrompt.ActionText = "Vender Relíquias"
	sellPrompt.ObjectText = "Mercador do Porto"
	sellPrompt.MaxActivationDistance = 10
	sellPrompt.HoldDuration = 0
	sellPrompt.Parent = merchantStand

	-- Bigorna Mística de Encantamento (+25, 4.1, 10)
	local anvilStand = createPart({
		Name = "EnchantAnvil",
		Size = Vector3.new(5.5, 3.2, 3.6),
		CFrame = CFrame.new(25, 5.7, 10),
		Color = Color3.fromRGB(51, 65, 85),
		Material = Enum.Material.Metal,
		Parent = world,
	})
	addWorldSign(
		anvilStand,
		"✨ BIGORNA DE ENCANTAMENTO",
		Color3.fromRGB(192, 132, 252),
		Vector2.new(10, 1.9),
		5.5,
		55
	)
	local enchantPrompt = Instance.new("ProximityPrompt")
	enchantPrompt.Name = "QuickEnchantPrompt"
	enchantPrompt.ActionText = `Encantar Sonda ({RodsConfig.EnchantRollCost} Moedas)`
	enchantPrompt.ObjectText = "Forja Arcana"
	enchantPrompt.MaxActivationDistance = 10
	enchantPrompt.HoldDuration = 0.2
	enchantPrompt.Parent = anvilStand

	-- =========================================================================
	-- MARINA LESTE EXCLUSIVA DAS GALERIAS (Balsas ancoradas longe da rota Sul!)
	-- =========================================================================
	createPart({
		Name = "MarinaBoardwalk",
		Size = Vector3.new(168, 2.0, 10),
		CFrame = CFrame.new(122, 3.0, 18),
		Color = Color3.fromRGB(132, 88, 52),
		Material = Enum.Material.WoodPlanks,
		Parent = b1,
	})

	local raftsFolder = Instance.new("Folder")
	raftsFolder.Name = "GalleryRafts"
	raftsFolder.Parent = world

	local totalRafts = GameConfig.TARGET_SERVER_SIZE
	for i = 1, totalRafts do
		local colIdx = math.floor((i - 1) / 2) -- 0..5 ao longo do eixo Leste
		local northSouth = if i % 2 == 1 then 1 else -1
		local raftPos = Vector3.new(62 + colIdx * 25, 1.6, 18 + northSouth * 16)
		local raftCFrame = CFrame.lookAt(raftPos, Vector3.new(raftPos.X, 1.6, 18))

		local raftModel = Instance.new("Model")
		raftModel.Name = `Raft_{i}`
		raftModel.Parent = raftsFolder

		local deck = createPart({
			Name = "Deck",
			Size = Vector3.new(19, 1.6, 14),
			CFrame = raftCFrame,
			Color = Color3.fromRGB(142, 98, 58),
			Material = Enum.Material.WoodPlanks,
			Parent = raftModel,
		})
		raftModel.PrimaryPart = deck
		addWorldSign(deck, "", Color3.fromRGB(186, 230, 253), Vector2.new(9.5, 1.9), 6.2, 50)

		local pedestalsFolder = Instance.new("Folder")
		pedestalsFolder.Name = "Pedestals"
		pedestalsFolder.Parent = raftModel

		for slot = 1, 12 do
			local row = if slot <= 6 then 0 else 1
			local col = ((slot - 1) % 6)
			local ped = createPart({
				Name = `Pedestal_{slot}`,
				Size = Vector3.new(1.8, 1.6, 1.8),
				CFrame = raftCFrame * CFrame.new(-6.6 + col * 2.65, 1.5, -3.0 + row * 6.0),
				Color = if slot <= 6
					then Color3.fromRGB(71, 85, 105)
					else Color3.fromRGB(55, 48, 133),
				Material = Enum.Material.Marble,
				Parent = pedestalsFolder,
			})
			ped:SetAttribute("SlotIndex", slot)
		end
	end

	-- =========================================================================
	-- BIOMA 2: LAGOON DE CORAL & RUÍNAS DE ATLANTE (Z: -210 até -645)
	-- =========================================================================
	local b2 = Instance.new("Folder")
	b2.Name = "Biome2_CoralLagoon"
	b2.Parent = world

	buildCanyonGate(gatesFolder, world, ZonesConfig.ById.CoralReef)

	-- Píer Norte após o Portão #1 + Ilha Leste da Rotunda + Margem Oeste
	createPart({
		Name = "CoralNorthPier",
		Size = Vector3.new(16, 2.0, 56),
		CFrame = CFrame.new(0, 3.0, -252),
		Color = Color3.fromRGB(226, 232, 240),
		Material = Enum.Material.Limestone,
		Parent = b2,
	})

	terrain:FillCylinder(CFrame.new(98, 0, -425), 9, 44, Enum.Material.Sand)
	terrain:FillCylinder(CFrame.new(-112, 0, -350), 9, 38, Enum.Material.Sand)
	terrain:FillCylinder(CFrame.new(-132, 0, -525), 8, 32, Enum.Material.Sand)
	terrain:FillCylinder(CFrame.new(64, 0, -595), 8, 30, Enum.Material.Sand)

	-- Rede completa de pontes de mármore/madeira pelo Lagoon de Coral (exploração fluida a pé!)
	buildWalkway(
		b2,
		"AtlanteanBridgeNorth",
		Vector3.new(0, 3.2, -276),
		Vector3.new(82, 4.2, -412),
		10,
		Color3.fromRGB(214, 211, 209),
		Enum.Material.Marble
	)
	buildWalkway(
		b2,
		"AtlanteanBridgeSouth",
		Vector3.new(82, 4.2, -438),
		Vector3.new(64, 3.8, -588),
		10,
		Color3.fromRGB(214, 211, 209),
		Enum.Material.Marble
	)
	buildWalkway(
		b2,
		"CoralToVolcanoGate",
		Vector3.new(64, 3.8, -598),
		Vector3.new(0, 3.1, -614),
		10,
		Color3.fromRGB(214, 211, 209),
		Enum.Material.Marble
	)
	buildWalkway(
		b2,
		"CoralWestExplorerWalkA",
		Vector3.new(0, 3.2, -276),
		Vector3.new(-106, 4.0, -350),
		9,
		Color3.fromRGB(142, 98, 58),
		Enum.Material.WoodPlanks
	)
	buildWalkway(
		b2,
		"CoralWestExplorerWalkB",
		Vector3.new(-112, 3.8, -366),
		Vector3.new(-132, 3.8, -518),
		8,
		Color3.fromRGB(142, 98, 58),
		Enum.Material.WoodPlanks
	)

	-- Rotunda de Mármore de Atlante (Ilha Leste: 98, 5, -425 -> guarda Segredo S04!)
	createPart({
		Name = "RotundaFloor",
		Size = Vector3.new(3, 38, 38),
		CFrame = CFrame.new(98, 4.5, -425) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(241, 245, 249),
		Material = Enum.Material.Marble,
		Shape = Enum.PartType.Cylinder,
		Parent = b2,
	})
	for col = 1, 8 do
		local ang = math.rad(col * 45)
		local h = if col % 3 == 0 then 11 else 18 -- Algumas colunas quebradas autênticas!
		createPart({
			Name = `AtlantisColumn_{col}`,
			Size = Vector3.new(h, 3.2, 3.2),
			CFrame = CFrame.new(98 + math.cos(ang) * 15, 5.5 + h * 0.5, -425 + math.sin(ang) * 15)
				* CFrame.Angles(0, 0, math.rad(90)),
			Color = Color3.fromRGB(248, 250, 252),
			Material = Enum.Material.Marble,
			Shape = Enum.PartType.Cylinder,
			Parent = b2,
		})
	end

	-- Rampa Oeste sob o Arco de Coral (leva ao Segredo S05 em -92, 11.5, -350)
	createPart({
		Name = "CoralWestRamp",
		Size = Vector3.new(12, 2, 34),
		CFrame = CFrame.new(-102, 7.2, -350) * CFrame.Angles(0, 0, math.rad(-16)),
		Color = Color3.fromRGB(244, 114, 182),
		Material = Enum.Material.Limestone,
		Parent = b2,
	})
	createPart({
		Name = "CoralWestLedge",
		Size = Vector3.new(16, 2.4, 16),
		CFrame = CFrame.new(-92, 9.6, -350),
		Color = Color3.fromRGB(226, 232, 240),
		Material = Enum.Material.Limestone,
		Parent = b2,
	})

	-- 4 Arcos Monumentais de Coral Ramificado
	buildCoralArch(b2, Vector3.new(-75, 2, -350), 22, Color3.fromRGB(244, 114, 182), 76)
	buildCoralArch(b2, Vector3.new(55, 2, -370), -28, Color3.fromRGB(45, 212, 191), 82)
	buildCoralArch(b2, Vector3.new(-45, 2, -495), -15, Color3.fromRGB(56, 189, 248), 86)
	buildCoralArch(b2, Vector3.new(35, 2, -545), 32, Color3.fromRGB(251, 146, 60), 74)

	-- =========================================================================
	-- BIOMA 3: CALDEIRA DE OBSIDIANA & FORJAS TERMAIS (Z: -645 até -1095)
	-- =========================================================================
	local b3 = Instance.new("Folder")
	b3.Name = "Biome3_VolcanicCaldera"
	b3.Parent = world

	buildCanyonGate(gatesFolder, world, ZonesConfig.ById.VolcanicCaldera)

	createPart({
		Name = "ObsidianNorthCauseway",
		Size = Vector3.new(18, 2.2, 62),
		CFrame = CFrame.new(0, 3.0, -690),
		Color = Color3.fromRGB(30, 41, 59),
		Material = Enum.Material.Basalt,
		Parent = b3,
	})

	-- Ilhas de Basalto + Passarelas de Ferro
	terrain:FillCylinder(CFrame.new(-118, 1, -870), 12, 48, Enum.Material.Basalt)
	terrain:FillCylinder(CFrame.new(128, 1, -830), 11, 36, Enum.Material.Basalt)
	terrain:FillCylinder(CFrame.new(44, 0, -1045), 8, 32, Enum.Material.Basalt)

	createPart({
		Name = "ForgeIronBridge",
		Size = Vector3.new(120, 1.8, 10),
		CFrame = CFrame.new(-58, 4.2, -870),
		Color = Color3.fromRGB(51, 65, 85),
		Material = Enum.Material.DiamondPlate,
		Parent = b3,
	})
	buildWalkway(
		b3,
		"CalderaNorthToForge",
		Vector3.new(0, 3.2, -718),
		Vector3.new(-98, 6.2, -854),
		10,
		Color3.fromRGB(51, 65, 85),
		Enum.Material.DiamondPlate
	)
	buildWalkway(
		b3,
		"CalderaForgeToSouth",
		Vector3.new(-98, 6.2, -886),
		Vector3.new(44, 3.8, -1040),
		10,
		Color3.fromRGB(51, 65, 85),
		Enum.Material.DiamondPlate
	)
	buildWalkway(
		b3,
		"CalderaSouthToGate",
		Vector3.new(44, 3.8, -1048),
		Vector3.new(0, 3.1, -1064),
		10,
		Color3.fromRGB(51, 65, 85),
		Enum.Material.DiamondPlate
	)
	buildWalkway(
		b3,
		"CalderaEastLavaWalk",
		Vector3.new(0, 3.2, -718),
		Vector3.new(122, 6.2, -826),
		8,
		Color3.fromRGB(38, 44, 56),
		Enum.Material.Basalt
	)

	-- Ruínas da Forja Titânica (-118, 7, -870 -> guarda Segredo S08)
	createPart({
		Name = "TitanicForgeFloor",
		Size = Vector3.new(44, 3, 44),
		CFrame = CFrame.new(-118, 6.8, -870),
		Color = Color3.fromRGB(24, 28, 38),
		Material = Enum.Material.Basalt,
		Parent = b3,
	})
	createPart({
		Name = "GiantTitanAnvil",
		Size = Vector3.new(10, 8, 18),
		CFrame = CFrame.new(-106, 12, -870),
		Color = Color3.fromRGB(55, 65, 81),
		Material = Enum.Material.Metal,
		Parent = b3,
	})
	createPart({
		Name = "MoltenFurnaceCore",
		Size = Vector3.new(8, 12, 8),
		CFrame = CFrame.new(-132, 13, -870),
		Color = Color3.fromRGB(249, 115, 22),
		Material = Enum.Material.CrackedLava,
		Parent = b3,
	})

	-- Cascatas Verticais de Lava nas Muralhas da Caldeira
	for _, lavaPos in ipairs({
		Vector3.new(-175, 28, -760),
		Vector3.new(172, 28, -830),
		Vector3.new(-172, 28, -980),
		Vector3.new(175, 28, -960),
	}) do
		local stream = createPart({
			Name = "LavaWaterfall",
			Size = Vector3.new(9, 62, 4),
			CFrame = CFrame.new(lavaPos),
			Color = Color3.fromRGB(249, 115, 22),
			Material = Enum.Material.Neon,
			CanCollide = false,
			Parent = b3,
		})
		local lLight = Instance.new("PointLight")
		lLight.Color = Color3.fromRGB(251, 146, 60)
		lLight.Range = 55
		lLight.Brightness = 2.2
		lLight.Parent = stream
	end

	-- Degraus Hexagonais de Basalto ao Norte (-74, 12.5, -735 -> Segredo S10)
	for step = 1, 5 do
		createPart({
			Name = `HexBasaltStep_{step}`,
			Size = Vector3.new(step * 2.2, 11, 11),
			CFrame = CFrame.new(-34 - step * 8, step * 1.1, -735)
				* CFrame.Angles(0, 0, math.rad(90)),
			Color = Color3.fromRGB(38, 44, 56),
			Material = Enum.Material.Basalt,
			Shape = Enum.PartType.Cylinder,
			Parent = b3,
		})
	end

	-- =========================================================================
	-- BIOMA 4: TRINCHEIRA ABISSAL & TEMPLO DO ECLIPSE (Z: -1095 até -1560)
	-- =========================================================================
	local b4 = Instance.new("Folder")
	b4.Name = "Biome4_AbyssalTrench"
	b4.Parent = world

	buildCanyonGate(gatesFolder, world, ZonesConfig.ById.AbyssalTrench)

	createPart({
		Name = "AbyssalRunicPier",
		Size = Vector3.new(18, 2.4, 76),
		CFrame = CFrame.new(0, 3.0, -1145),
		Color = Color3.fromRGB(30, 27, 75),
		Material = Enum.Material.Slate,
		Parent = b4,
	})

	-- Bosque Bioluminescente Leste & Oeste
	terrain:FillCylinder(CFrame.new(134, 1, -1310), 10, 40, Enum.Material.Slate)
	terrain:FillCylinder(CFrame.new(-134, 1, -1310), 10, 36, Enum.Material.Slate)
	buildBiolumTree(b4, Vector3.new(134, 5.5, -1310), Color3.fromRGB(56, 189, 248))
	buildBiolumTree(b4, Vector3.new(146, 5.5, -1332), Color3.fromRGB(168, 85, 247))
	buildBiolumTree(b4, Vector3.new(-134, 5.5, -1310), Color3.fromRGB(168, 85, 247))

	-- Passarelas rúnicas conectando o Píer Norte -> Bosque Bioluminescente -> Templo -> Portão Astral
	buildWalkway(
		b4,
		"AbyssalEastGroveWalkA",
		Vector3.new(0, 3.2, -1180),
		Vector3.new(120, 5.2, -1305),
		10,
		Color3.fromRGB(36, 33, 64),
		Enum.Material.Slate
	)
	buildWalkway(
		b4,
		"AbyssalEastGroveWalkB",
		Vector3.new(120, 5.2, -1318),
		Vector3.new(0, 3.5, -1425),
		10,
		Color3.fromRGB(36, 33, 64),
		Enum.Material.Slate
	)

	-- Templo Gótico do Eclipse ao Sul (Z: -1450 até -1558)
	createPart({
		Name = "TempleApproachBridge",
		Size = Vector3.new(22, 2.5, 68),
		CFrame = CFrame.new(0, 6.2, -1455) * CFrame.Angles(math.rad(8), 0, 0),
		Color = Color3.fromRGB(36, 33, 64),
		Material = Enum.Material.Slate,
		Parent = b4,
	})
	createPart({
		Name = "TempleCourtyard",
		Size = Vector3.new(136, 6, 62),
		CFrame = CFrame.new(0, 8.5, -1512),
		Color = Color3.fromRGB(28, 25, 52),
		Material = Enum.Material.Marble,
		Parent = b4,
	})
	buildWalkway(
		b4,
		"TempleToAstralGateRamp",
		Vector3.new(0, 11.0, -1540),
		Vector3.new(0, 3.2, -1556),
		18,
		Color3.fromRGB(38, 34, 68),
		Enum.Material.Marble
	)

	for _, sideX in ipairs({ -52, -26, 26, 52 }) do
		createPart({
			Name = "GothicPillar",
			Size = Vector3.new(5.5, 36, 5.5),
			CFrame = CFrame.new(sideX, 29, -1495),
			Color = Color3.fromRGB(38, 34, 68),
			Material = Enum.Material.Marble,
			Parent = b4,
		})
		local flame = createPart({
			Name = "EclipseBrazier",
			Size = Vector3.new(3.6, 3.6, 3.6),
			CFrame = CFrame.new(sideX, 15, -1488),
			Color = Color3.fromRGB(168, 85, 247),
			Material = Enum.Material.Neon,
			Shape = Enum.PartType.Ball,
			Parent = b4,
		})
		local pLight = Instance.new("PointLight")
		pLight.Color = Color3.fromRGB(168, 85, 247)
		pLight.Range = 36
		pLight.Brightness = 2
		pLight.Parent = flame
	end

	-- =========================================================================
	-- BIOMA 5 (SECRETO): SANTUÁRIO ASTRAL / CAVERNA ESTELAR (Z: -1560 até -1960)
	-- =========================================================================
	local b5 = Instance.new("Folder")
	b5.Name = "Biome5_AstralSanctuary"
	b5.Parent = world

	buildCanyonGate(gatesFolder, world, ZonesConfig.ById.AstralSanctuary)

	-- Domo Subterrâneo Fechado (Teto Estrelado + Parede Final Sul)
	createPart({
		Name = "SanctuaryVaultCeiling",
		Size = Vector3.new(480, 14, 420),
		CFrame = CFrame.new(0, 92, -1760),
		Color = Color3.fromRGB(12, 10, 28),
		Material = Enum.Material.Slate,
		Parent = b5,
	})
	createPart({
		Name = "SanctuarySouthWall",
		Size = Vector3.new(480, 115, 24),
		CFrame = CFrame.new(0, 42, -1960),
		Color = Color3.fromRGB(15, 12, 34),
		Material = Enum.Material.Slate,
		Parent = b5,
	})

	-- 36 Estrelas Neon incrustadas no teto da catedral subterrânea
	local starRng = Random.new(4207)
	for s = 1, 36 do
		local sx = starRng:NextNumber(-175, 175)
		local sz = starRng:NextNumber(-1925, -1590)
		createPart({
			Name = `VaultStar_{s}`,
			Size = Vector3.new(2.4, 2.4, 2.4),
			CFrame = CFrame.new(sx, 83, sz),
			Color = if s % 3 == 0
				then Color3.fromRGB(236, 72, 153)
				elseif s % 2 == 0 then Color3.fromRGB(250, 204, 21)
				else Color3.fromRGB(125, 211, 252),
			Material = Enum.Material.Neon,
			Shape = Enum.PartType.Ball,
			CanCollide = false,
			Parent = b5,
		})
	end

	-- Anel Planetário Dourado suspenso sobre o Lago Astral
	for r = 1, 16 do
		local ang = math.rad(r * (360 / 16))
		createPart({
			Name = `AstralRing_{r}`,
			Size = Vector3.new(18, 2.4, 3.2),
			CFrame = CFrame.new(0, 44, -1755)
				* CFrame.Angles(math.rad(16), ang, math.rad(10))
				* CFrame.new(0, 0, -68),
			Color = Color3.fromRGB(250, 204, 21),
			Material = Enum.Material.Neon,
			CanCollide = false,
			Parent = b5,
		})
	end

	-- Passarela de Mármore Negro & Ouro + Trono do Arquiteto (-1905 -> Segredo S15)
	createPart({
		Name = "AstralPromenade",
		Size = Vector3.new(20, 2.4, 82),
		CFrame = CFrame.new(0, 3.2, -1605),
		Color = Color3.fromRGB(17, 24, 39),
		Material = Enum.Material.Marble,
		Parent = b5,
	})
	createPart({
		Name = "ArchitectThronePlatform",
		Size = Vector3.new(38, 8, 38),
		CFrame = CFrame.new(0, 5.5, -1905),
		Color = Color3.fromRGB(24, 20, 48),
		Material = Enum.Material.Marble,
		Parent = b5,
	})
	-- Ponte Estelar Translúcida ligando a entrada do Santuário até o Trono do Arquiteto
	buildWalkway(
		b5,
		"AstralLightBridge",
		Vector3.new(0, 3.3, -1644),
		Vector3.new(0, 9.2, -1888),
		12,
		Color3.fromRGB(236, 72, 153),
		Enum.Material.Glass
	)

	-- =========================================================================
	-- OS 15 ALTARES / ARTEFATOS SECRETOS DE EXPLORAÇÃO
	-- =========================================================================
	for _, secret in ipairs(ExplorationConfig.Secrets) do
		local col = Color3.fromHex(secret.ColorHex)
		local node = Instance.new("Model")
		node.Name = `Secret_{secret.Id}`
		node.Parent = secretsFolder

		local plinth = createPart({
			Name = "Plinth",
			Size = Vector3.new(3.2, 2.4, 3.2),
			CFrame = CFrame.new(secret.Position - Vector3.new(0, 1.2, 0)),
			Color = Color3.fromRGB(30, 41, 59),
			Material = Enum.Material.Marble,
			Parent = node,
		})

		local orb = createPart({
			Name = "ArtifactOrb",
			Size = Vector3.new(2.1, 2.1, 2.1),
			CFrame = CFrame.new(secret.Position + Vector3.new(0, 1.1, 0)),
			Color = col,
			Material = Enum.Material.Neon,
			Shape = Enum.PartType.Ball,
			CanCollide = false,
			Parent = node,
		})
		node.PrimaryPart = orb

		local light = Instance.new("PointLight")
		light.Color = col
		light.Range = 22
		light.Brightness = 2.2
		light.Parent = orb

		addWorldSign(orb, `✦ {secret.Name}`, col, Vector2.new(8.5, 1.8), 2.8, 38)

		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "SecretPrompt"
		prompt.ObjectText = "Segredo Ancestral"
		prompt.ActionText = `Coletar: {secret.Name}`
		prompt.MaxActivationDistance = 12
		prompt.HoldDuration = 0.2
		prompt.RequiresLineOfSight = false
		prompt.Parent = plinth
	end
end

function WorldBootstrapService.Init(): ()
	buildRelicAndRodTemplates()
	buildMonumentalWorld()
end

function WorldBootstrapService.Start(): ()
	-- Mundo completo inicializado antes dos Services de Gameplay
end

return WorldBootstrapService
