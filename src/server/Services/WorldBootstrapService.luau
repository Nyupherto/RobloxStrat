--!strict

local Lighting = game:GetService("Lighting")
local MaterialService = game:GetService("MaterialService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RelicsConfig = require(ReplicatedStorage.Shared.Config.RelicsConfig)
local RodsConfig = require(ReplicatedStorage.Shared.Config.RodsConfig)
local ZonesConfig = require(ReplicatedStorage.Shared.Config.ZonesConfig)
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

-- Placa 3D em escala real do mundo (studs), nunca pixels fixos gigantes!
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
	label.BackgroundTransparency = 0.22
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	label.TextColor3 = accent
	label.Text = text
	label.Visible = text ~= ""
	label.Parent = bb

	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0.08, 0)
	padding.PaddingRight = UDim.new(0.08, 0)
	padding.PaddingTop = UDim.new(0.14, 0)
	padding.PaddingBottom = UDim.new(0.14, 0)
	padding.Parent = label

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.28, 0)
	corner.Parent = label

	local stroke = Instance.new("UIStroke")
	stroke.Color = accent
	stroke.Transparency = 0.4
	stroke.Thickness = 1.5
	stroke.Parent = label

	return label
end

local function setupCinematicLighting(): ()
	pcall(function()
		MaterialService.Use2022Materials = true
	end)

	Lighting.ClockTime = 14.8
	Lighting.Brightness = 2.6
	Lighting.GlobalShadows = true
	Lighting.EnvironmentDiffuseScale = 0.75
	Lighting.EnvironmentSpecularScale = 0.85
	Lighting.Ambient = Color3.fromRGB(64, 86, 114)
	Lighting.OutdoorAmbient = Color3.fromRGB(110, 142, 178)
	Lighting.FogEnd = 100000 -- Desativa fog legado acinzentado

	if not Lighting:FindFirstChildOfClass("Atmosphere") then
		local atmo = Instance.new("Atmosphere")
		atmo.Density = 0.24
		atmo.Offset = 0.12
		atmo.Color = Color3.fromRGB(185, 224, 255)
		atmo.Decay = Color3.fromRGB(98, 162, 224)
		atmo.Glare = 0.18
		atmo.Haze = 0.9
		atmo.Parent = Lighting
	end

	if not Lighting:FindFirstChildOfClass("SunRaysEffect") then
		local rays = Instance.new("SunRaysEffect")
		rays.Intensity = 0.09
		rays.Spread = 0.75
		rays.Parent = Lighting
	end

	if not Lighting:FindFirstChildOfClass("BloomEffect") then
		local bloom = Instance.new("BloomEffect")
		bloom.Intensity = 0.36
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

local function buildRealTerrainArchipelago(): ()
	local terrain = workspace.Terrain
	terrain:Clear()

	-- Água real do motor do Roblox (ondas, reflexo solar e transparência cristalina)
	terrain.WaterColor = Color3.fromRGB(16, 134, 188)
	terrain.WaterTransparency = 0.65
	terrain.WaterReflectance = 0.85
	terrain.WaterWaveSize = 0.16
	terrain.WaterWaveSpeed = 12

	-- Leito arenoso + volume de oceano (superfície em Y = 0)
	terrain:FillBlock(CFrame.new(0, -24, -85), Vector3.new(920, 12, 920), Enum.Material.Sand)
	terrain:FillBlock(CFrame.new(0, -9, -85), Vector3.new(920, 18, 920), Enum.Material.Water)

	-- Ilha principal (praia de areia suave + colina gramada + falésias de rocha)
	terrain:FillCylinder(CFrame.new(0, -1.5, 64), 10, 66, Enum.Material.Sand)
	terrain:FillCylinder(CFrame.new(0, 2.5, 72), 11, 50, Enum.Material.LeafyGrass)
	terrain:FillBall(Vector3.new(-32, 6, 76), 24, Enum.Material.LeafyGrass)
	terrain:FillBall(Vector3.new(34, 5, 78), 22, Enum.Material.LeafyGrass)

	-- Rochas costeiras orgânicas emoldurando a ilha e o farol
	terrain:FillBall(Vector3.new(-48, 4, 56), 17, Enum.Material.Rock)
	terrain:FillBall(Vector3.new(-54, 8, 70), 19, Enum.Material.Basalt)
	terrain:FillBall(Vector3.new(50, 3, 52), 15, Enum.Material.Rock)
	terrain:FillBall(Vector3.new(18, 9, 102), 24, Enum.Material.Rock)

	-- Ilhotas reais de terreno nas Zonas 2 (Recife Coralino) e 3 (Fenda Abissal)
	local reef = ZonesConfig.ById.CoralReef
	if reef then
		local pos = reef.Center + Vector3.new(0, -1, reef.Radius * 0.58)
		terrain:FillCylinder(CFrame.new(pos), 8, 22, Enum.Material.Sand)
		terrain:FillBall(pos + Vector3.new(10, 4, 6), 9, Enum.Material.Rock)
	end

	local trench = ZonesConfig.ById.AbyssalTrench
	if trench then
		local pos = trench.Center + Vector3.new(0, -1, trench.Radius * 0.58)
		terrain:FillCylinder(CFrame.new(pos), 9, 24, Enum.Material.Basalt)
		terrain:FillBall(pos + Vector3.new(-12, 6, 8), 11, Enum.Material.Slate)
	end
end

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

	-- Cocos
	for c = 1, 3 do
		local ang = math.rad(c * 120)
		createPart({
			Name = `Coconut_{c}`,
			Size = Vector3.new(0.85, 0.85, 0.85) * scale,
			CFrame = currentCF
				* CFrame.new(math.cos(ang) * 0.7 * scale, -0.4 * scale, math.sin(ang) * 0.7 * scale),
			Color = Color3.fromRGB(92, 60, 34),
			Material = Enum.Material.Wood,
			Shape = Enum.PartType.Ball,
			CanCollide = false,
			Parent = tree,
		})
	end

	for leaf = 1, 7 do
		local leafCF = currentCF
			* CFrame.Angles(0, math.rad(leaf * (360 / 7)), 0)
			* CFrame.Angles(math.rad(26), 0, 0)
			* CFrame.new(0, 0, -2.9 * scale)
		createPart({
			Name = `Frond_{leaf}`,
			Size = Vector3.new(1.55 * scale, 0.32 * scale, 5.8 * scale),
			CFrame = leafCF,
			Color = Color3.fromRGB(36, 152, 74),
			Material = Enum.Material.Grass,
			CanCollide = false,
			Parent = tree,
		})
	end
end

local function buildLighthouse(parent: Instance, basePos: Vector3): ()
	local lh = Instance.new("Model")
	lh.Name = "HarborLighthouse"
	lh.Parent = parent

	local yCursor = basePos.Y
	local colors = {
		Color3.fromRGB(241, 245, 249),
		Color3.fromRGB(210, 42, 42),
		Color3.fromRGB(241, 245, 249),
		Color3.fromRGB(210, 42, 42),
	}
	for i, col in ipairs(colors) do
		local diameter = 10.5 - i * 0.9
		createPart({
			Name = `TowerSeg_{i}`,
			Size = Vector3.new(7.2, diameter, diameter),
			CFrame = CFrame.new(basePos.X, yCursor + 3.6, basePos.Z)
				* CFrame.Angles(0, 0, math.rad(90)),
			Color = col,
			Material = Enum.Material.Limestone,
			Shape = Enum.PartType.Cylinder,
			Parent = lh,
		})
		yCursor += 7.0
	end

	createPart({
		Name = "GalleryRing",
		Size = Vector3.new(1.2, 8.6, 8.6),
		CFrame = CFrame.new(basePos.X, yCursor + 0.6, basePos.Z)
			* CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(30, 41, 59),
		Material = Enum.Material.Metal,
		Shape = Enum.PartType.Cylinder,
		Parent = lh,
	})

	local beacon = createPart({
		Name = "BeaconLight",
		Size = Vector3.new(5.2, 5.2, 5.2),
		CFrame = CFrame.new(basePos.X, yCursor + 3.4, basePos.Z),
		Color = Color3.fromRGB(253, 224, 71),
		Material = Enum.Material.Neon,
		Shape = Enum.PartType.Ball,
		Parent = lh,
	})
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(253, 224, 71)
	light.Range = 60
	light.Brightness = 2.4
	light.Parent = beacon

	createPart({
		Name = "Roof",
		Size = Vector3.new(1.8, 7.8, 7.8),
		CFrame = CFrame.new(basePos.X, yCursor + 6.4, basePos.Z)
			* CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(30, 41, 59),
		Material = Enum.Material.Metal,
		Shape = Enum.PartType.Cylinder,
		Parent = lh,
	})
end

local function buildDockedBoat(parent: Instance, cframe: CFrame): ()
	local boat = Instance.new("Model")
	boat.Name = "HarborBoat"
	boat.Parent = parent

	createPart({
		Name = "Hull",
		Size = Vector3.new(6.2, 2.2, 13.5),
		CFrame = cframe,
		Color = Color3.fromRGB(122, 74, 42),
		Material = Enum.Material.WoodPlanks,
		Parent = boat,
	})
	createPart({
		Name = "Bow",
		Size = Vector3.new(4.4, 2.2, 3.6),
		CFrame = cframe * CFrame.new(0, 0.2, -7.8),
		Color = Color3.fromRGB(122, 74, 42),
		Material = Enum.Material.WoodPlanks,
		Parent = boat,
	})
	createPart({
		Name = "Cabin",
		Size = Vector3.new(4.4, 3.6, 4.6),
		CFrame = cframe * CFrame.new(0, 2.8, 2.5),
		Color = Color3.fromRGB(238, 242, 248),
		Material = Enum.Material.Wood,
		Parent = boat,
	})
	createPart({
		Name = "CabinRoof",
		Size = Vector3.new(5.0, 0.6, 5.2),
		CFrame = cframe * CFrame.new(0, 4.8, 2.5),
		Color = Color3.fromRGB(14, 116, 144),
		Material = Enum.Material.Metal,
		Parent = boat,
	})
	createPart({
		Name = "Mast",
		Size = Vector3.new(0.45, 9.5, 0.45),
		CFrame = cframe * CFrame.new(0, 5.2, -2.5),
		Color = Color3.fromRGB(92, 58, 32),
		Material = Enum.Material.Wood,
		Parent = boat,
	})
end

local function buildRelicAndRodTemplates(): ()
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	if not assets then
		assets = Instance.new("Folder")
		assets.Name = "Assets"
		assets.Parent = ReplicatedStorage
	end

	-- 24 Modelos 3D Multi-Peças de Relíquias (usados no Mundo 3D e nos ViewportFrames!)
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

	-- 5 Modelos 3D de Sondas (usados nos ViewportFrames da Loja de Sondas!)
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
				Size = Vector3.new(0.26, 4.2, 0.26),
				CFrame = CFrame.Angles(0, 0, math.rad(35)),
				Color = accent,
				Material = Enum.Material.Metal,
				CanCollide = false,
				Parent = model,
			})
			model.PrimaryPart = shaft

			createPart({
				Name = "Handle",
				Size = Vector3.new(0.42, 1.1, 0.42),
				CFrame = shaft.CFrame * CFrame.new(0, -1.7, 0),
				Color = Color3.fromRGB(30, 41, 59),
				Material = Enum.Material.Fabric,
				CanCollide = false,
				Parent = model,
			})
			createPart({
				Name = "Reel",
				Size = Vector3.new(0.65, 0.65, 0.65),
				CFrame = shaft.CFrame * CFrame.new(0.4, -0.9, 0),
				Color = Color3.fromRGB(250, 204, 21),
				Material = Enum.Material.Metal,
				Shape = Enum.PartType.Ball,
				CanCollide = false,
				Parent = model,
			})
			createPart({
				Name = "TipGlow",
				Size = Vector3.new(0.45, 0.45, 0.45),
				CFrame = shaft.CFrame * CFrame.new(0, 2.15, 0),
				Color = accent,
				Material = Enum.Material.Neon,
				Shape = Enum.PartType.Ball,
				CanCollide = false,
				Parent = model,
			})

			model.Parent = rodsFolder
		end
	end
end

local function buildHarborWorld(): ()
	if workspace:FindFirstChild("AbyssalWorld") then
		return
	end

	setupCinematicLighting()
	buildRealTerrainArchipelago()

	local world = Instance.new("Folder")
	world.Name = "AbyssalWorld"
	world.Parent = workspace

	-- Ilha decorada (Farol + Palmeiras sobre o Terreno real)
	local decor = Instance.new("Model")
	decor.Name = "IslandDecor"
	decor.Parent = world

	buildLighthouse(decor, Vector3.new(-52, 14, 68))
	buildPalmTree(decor, Vector3.new(26, 7.5, 48), 25, 1.05)
	buildPalmTree(decor, Vector3.new(-24, 7.5, 46), -35, 0.95)
	buildPalmTree(decor, Vector3.new(12, 8.2, 82), 110, 1.12)
	buildPalmTree(decor, Vector3.new(-14, 8.2, 86), -130, 1.05)
	buildDockedBoat(decor, CFrame.new(36, 0.6, -12) * CFrame.Angles(0, math.rad(15), 0))

	-- =========================================================================
	-- CAIS CENTRAL DETALHADO (WoodPlanks PBR, Pilares na água real, Píer e Lanternas)
	-- =========================================================================
	local dockModel = Instance.new("Model")
	dockModel.Name = "HarborDock"
	dockModel.Parent = world

	createPart({
		Name = "CentralDock",
		Size = Vector3.new(58, 2.0, 36),
		CFrame = CFrame.new(0, 3.0, 4),
		Color = Color3.fromRGB(138, 94, 56),
		Material = Enum.Material.WoodPlanks,
		Parent = dockModel,
	})
	createPart({
		Name = "DockTrim",
		Size = Vector3.new(59.4, 0.7, 37.4),
		CFrame = CFrame.new(0, 3.7, 4),
		Color = Color3.fromRGB(98, 64, 36),
		Material = Enum.Material.Wood,
		CanCollide = false,
		Parent = dockModel,
	})

	-- Passarela ligando o cais à praia de areia
	createPart({
		Name = "BeachBridge",
		Size = Vector3.new(14, 1.6, 16),
		CFrame = CFrame.new(0, 3.3, 28) * CFrame.Angles(math.rad(-6), 0, 0),
		Color = Color3.fromRGB(130, 88, 52),
		Material = Enum.Material.WoodPlanks,
		Parent = dockModel,
	})

	-- Píer frontal mirando o mar aberto (horizonte 100% limpo!)
	createPart({
		Name = "ShallowsPier",
		Size = Vector3.new(12, 1.8, 34),
		CFrame = CFrame.new(0, 3.0, -30),
		Color = Color3.fromRGB(128, 86, 50),
		Material = Enum.Material.WoodPlanks,
		Parent = dockModel,
	})

	-- Pilares fincados no mar real
	for _, pPos in ipairs({
		Vector3.new(-27.5, -2, -12.5),
		Vector3.new(27.5, -2, -12.5),
		Vector3.new(-27.5, -2, 20.5),
		Vector3.new(27.5, -2, 20.5),
		Vector3.new(-5.5, -2, -46),
		Vector3.new(5.5, -2, -46),
		Vector3.new(-5.5, -2, -26),
		Vector3.new(5.5, -2, -26),
	}) do
		createPart({
			Name = "DockPillar",
			Size = Vector3.new(2.0, 14, 2.0),
			CFrame = CFrame.new(pPos),
			Color = Color3.fromRGB(82, 54, 32),
			Material = Enum.Material.Wood,
			Parent = dockModel,
		})
	end

	-- Spawn discreto e invisível no piso de madeira olhando para o mar aberto
	local spawnLoc = Instance.new("SpawnLocation")
	spawnLoc.Name = "HubSpawn"
	spawnLoc.Size = Vector3.new(8, 1, 8)
	spawnLoc.CFrame = CFrame.new(0, 3.8, 14)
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

	-- =========================================================================
	-- TENDA COMPLETA DO MERCADOR (Lateral esquerda, sem atrapalhar o spawn)
	-- =========================================================================
	local stallPos = Vector3.new(-19, 4.0, 6)
	local merchantStand = createPart({
		Name = "MerchantStand",
		Size = Vector3.new(9, 3.2, 4.4),
		CFrame = CFrame.new(stallPos + Vector3.new(0, 1.6, 0)),
		Color = Color3.fromRGB(118, 74, 40),
		Material = Enum.Material.WoodPlanks,
		Parent = world,
	})

	for _, sx in ipairs({ -4.0, 4.0 }) do
		for _, sz in ipairs({ -1.8, 1.8 }) do
			createPart({
				Name = "StallPost",
				Size = Vector3.new(0.6, 7.6, 0.6),
				CFrame = CFrame.new(stallPos + Vector3.new(sx, 3.8, sz)),
				Color = Color3.fromRGB(84, 52, 28),
				Material = Enum.Material.Wood,
				Parent = merchantStand,
			})
		end
	end
	for stripe = -2, 2 do
		createPart({
			Name = `Awning_{stripe}`,
			Size = Vector3.new(2.0, 0.55, 6.2),
			CFrame = CFrame.new(stallPos + Vector3.new(stripe * 2.0, 7.9, -0.2))
				* CFrame.Angles(math.rad(10), 0, 0),
			Color = if stripe % 2 == 0
				then Color3.fromRGB(185, 28, 28)
				else Color3.fromRGB(246, 240, 224),
			Material = Enum.Material.Fabric,
			Parent = merchantStand,
		})
	end

	-- Caixotes e barril ao lado da tenda
	createPart({
		Name = "MerchantCrate",
		Size = Vector3.new(2.6, 2.6, 2.6),
		CFrame = CFrame.new(stallPos + Vector3.new(6.2, 1.3, 0.5))
			* CFrame.Angles(0, math.rad(18), 0),
		Color = Color3.fromRGB(148, 100, 56),
		Material = Enum.Material.WoodPlanks,
		Parent = merchantStand,
	})
	createPart({
		Name = "MerchantBarrel",
		Size = Vector3.new(2.8, 2.2, 2.2),
		CFrame = CFrame.new(stallPos + Vector3.new(-6.0, 1.4, 0.4))
			* CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(110, 68, 36),
		Material = Enum.Material.WoodPlanks,
		Shape = Enum.PartType.Cylinder,
		Parent = merchantStand,
	})

	addWorldSign(
		merchantStand,
		"💰 MERCADOR",
		Color3.fromRGB(250, 204, 21),
		Vector2.new(8.2, 1.8),
		7.8,
		50
	)

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "QuickSellPrompt"
	prompt.ActionText = "Vender Relíquias"
	prompt.ObjectText = "Mercador do Cais"
	prompt.MaxActivationDistance = 9
	prompt.HoldDuration = 0
	prompt.Parent = merchantStand

	-- Postes de lanterna aconchegantes
	for _, lPos in ipairs({
		Vector3.new(-26, 4.0, -11),
		Vector3.new(26, 4.0, -11),
		Vector3.new(-5.2, 4.0, -45),
		Vector3.new(5.2, 4.0, -45),
	}) do
		local post = createPart({
			Name = "LanternPost",
			Size = Vector3.new(0.75, 7.6, 0.75),
			CFrame = CFrame.new(lPos + Vector3.new(0, 3.8, 0)),
			Color = Color3.fromRGB(40, 50, 68),
			Material = Enum.Material.Metal,
			Parent = dockModel,
		})
		local arm = createPart({
			Name = "LanternArm",
			Size = Vector3.new(0.45, 0.45, 2.0),
			CFrame = CFrame.new(lPos + Vector3.new(0, 7.3, -0.7)),
			Color = Color3.fromRGB(40, 50, 68),
			Material = Enum.Material.Metal,
			Parent = post,
		})
		local bulb = createPart({
			Name = "LanternBulb",
			Size = Vector3.new(1.25, 1.55, 1.25),
			CFrame = CFrame.new(lPos + Vector3.new(0, 6.4, -1.4)),
			Color = Color3.fromRGB(255, 216, 118),
			Material = Enum.Material.Neon,
			Parent = arm,
		})
		local light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(255, 205, 110)
		light.Range = 28
		light.Brightness = 1.4
		light.Parent = bulb
	end

	-- Marcadores temáticos das 3 Zonas de Profundidade
	local zonesFolder = Instance.new("Folder")
	zonesFolder.Name = "Zones"
	zonesFolder.Parent = world

	for _, zone in ipairs(ZonesConfig.List) do
		local buoy = createPart({
			Name = zone.Id,
			Size = Vector3.new(2.8, 6.2, 2.8),
			CFrame = CFrame.new(zone.Center + Vector3.new(0, 3.0, 0)),
			Color = Color3.fromHex(zone.AccentColorHex),
			Material = Enum.Material.Neon,
			CanCollide = false,
			Parent = zonesFolder,
		})
		addWorldSign(
			buoy,
			`🌊 {zone.Name}`,
			Color3.fromHex(zone.AccentColorHex),
			Vector2.new(10.5, 2.1),
			5.6,
			130
		)

		if zone.UnlockCost > 0 then
			for k = 1, 5 do
				local ang = math.rad(k * 72)
				local spirePos = zone.Center
					+ Vector3.new(math.cos(ang) * 28, 4, math.sin(ang) * 28)
				createPart({
					Name = `ZoneSpire_{k}`,
					Size = Vector3.new(3.8, 12 + (k % 3) * 4, 3.8),
					CFrame = CFrame.new(spirePos) * CFrame.Angles(math.rad(10), ang, 0),
					Color = Color3.fromHex(zone.AccentColorHex),
					Material = if zone.Id == "CoralReef"
						then Enum.Material.Glass
						else Enum.Material.Basalt,
					Parent = zonesFolder,
				})
			end
		end
	end

	-- =========================================================================
	-- 12 BALSAS / GALERIAS FLUTUANTES (Nas alas laterais — horizonte 100% limpo!)
	-- Balsas vazias ficam SEM placa flutuante (zero poluição visual!)
	-- =========================================================================
	local raftsFolder = Instance.new("Folder")
	raftsFolder.Name = "GalleryRafts"
	raftsFolder.Parent = world

	local totalRafts = GameConfig.TARGET_SERVER_SIZE
	for i = 1, totalRafts do
		local side = if i <= 6 then 1 else -1
		local idxInWing = ((i - 1) % 6)
		local raftPos = Vector3.new(side * (54 + idxInWing * 28), 1.6, -12 - idxInWing * 10)
		local raftCFrame = CFrame.lookAt(raftPos, raftPos + Vector3.new(0, 0, -10))

		local raftModel = Instance.new("Model")
		raftModel.Name = `Raft_{i}`
		raftModel.Parent = raftsFolder

		local deck = createPart({
			Name = "Deck",
			Size = Vector3.new(20, 1.6, 15),
			CFrame = raftCFrame,
			Color = Color3.fromRGB(142, 98, 58),
			Material = Enum.Material.WoodPlanks,
			Parent = raftModel,
		})
		raftModel.PrimaryPart = deck

		for _, lx in ipairs({ -9.8, 9.8 }) do
			createPart({
				Name = "FloatLog",
				Size = Vector3.new(15.6, 2.2, 2.2),
				CFrame = raftCFrame * CFrame.new(lx, -0.4, 0) * CFrame.Angles(0, math.rad(90), 0),
				Color = Color3.fromRGB(94, 60, 34),
				Material = Enum.Material.Wood,
				Shape = Enum.PartType.Cylinder,
				Parent = raftModel,
			})
		end

		-- Inicializa oculta enquanto vazia; GalleryService mostra apenas quando ocupada
		addWorldSign(deck, "", Color3.fromRGB(186, 230, 253), Vector2.new(9.5, 1.9), 6.2, 55)

		local pedestalsFolder = Instance.new("Folder")
		pedestalsFolder.Name = "Pedestals"
		pedestalsFolder.Parent = raftModel

		for slot = 1, 12 do
			local row = if slot <= 6 then 0 else 1
			local col = ((slot - 1) % 6)
			local localOffset = Vector3.new(-7.0 + col * 2.8, 1.5, -3.2 + row * 6.4)
			local ped = createPart({
				Name = `Pedestal_{slot}`,
				Size = Vector3.new(1.9, 1.6, 1.9),
				CFrame = raftCFrame * CFrame.new(localOffset),
				Color = if slot <= 6
					then Color3.fromRGB(71, 85, 105)
					else Color3.fromRGB(55, 48, 133),
				Material = Enum.Material.Marble,
				Parent = pedestalsFolder,
			})
			createPart({
				Name = "TopPlate",
				Size = Vector3.new(2.1, 0.25, 2.1),
				CFrame = ped.CFrame * CFrame.new(0, 0.9, 0),
				Color = if slot <= 6
					then Color3.fromRGB(148, 163, 184)
					else Color3.fromRGB(129, 140, 248),
				Material = Enum.Material.Metal,
				CanCollide = false,
				Parent = ped,
			})
			ped:SetAttribute("SlotIndex", slot)
		end
	end
end

function WorldBootstrapService.Init(): ()
	buildRelicAndRodTemplates()
	buildHarborWorld()
end

function WorldBootstrapService.Start(): ()
	-- Mapa, terreno real e templates 3D prontos no Init
end

return WorldBootstrapService
