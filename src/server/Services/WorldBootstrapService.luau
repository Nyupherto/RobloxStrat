--!strict

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local MaterialService = game:GetService("MaterialService")
local PhysicsService = game:GetService("PhysicsService")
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

local function createWedge(props: {
	Name: string,
	Size: Vector3,
	CFrame: CFrame,
	Color: Color3,
	Material: Enum.Material?,
	CanCollide: boolean?,
	Parent: Instance,
}): WedgePart
	local wedge = Instance.new("WedgePart")
	wedge.Name = props.Name
	wedge.Size = props.Size
	wedge.CFrame = props.CFrame
	wedge.Color = props.Color
	wedge.Material = props.Material or Enum.Material.SmoothPlastic
	wedge.CanCollide = if props.CanCollide ~= nil then props.CanCollide else true
	wedge.Anchored = true
	wedge.TopSurface = Enum.SurfaceType.Smooth
	wedge.BottomSurface = Enum.SurfaceType.Smooth
	wedge.Parent = props.Parent
	return wedge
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

	-- Clima Final de Tarde / Havaí Golden Hour (sol dourado quente, zero céu padrão do Roblox!)
	Lighting.ClockTime = 17.1
	Lighting.GeographicLatitude = 21.3 -- Latitude do Havaí!
	Lighting.Brightness = 2.55
	Lighting.GlobalShadows = true
	Lighting.EnvironmentDiffuseScale = 0.80
	Lighting.EnvironmentSpecularScale = 0.90
	Lighting.Ambient = Color3.fromRGB(98, 86, 94)
	Lighting.OutdoorAmbient = Color3.fromRGB(168, 134, 114)
	Lighting.FogEnd = 100000

	-- Skybox customizada de pôr do sol tropical (IDs verificados no Creator Store!)
	local existingSky = Lighting:FindFirstChildOfClass("Sky")
	if existingSky then
		existingSky:Destroy()
	end
	local sky = Instance.new("Sky")
	sky.Name = "HawaiiSunsetSky"
	sky.SkyboxBk = "rbxassetid://15502525195"
	sky.SkyboxDn = "rbxassetid://15502522797"
	sky.SkyboxFt = "rbxassetid://15502524520"
	sky.SkyboxLf = "rbxassetid://15502522129"
	sky.SkyboxRt = "rbxassetid://15502523711"
	sky.SkyboxUp = "rbxassetid://15502526102"
	sky.SunTextureId = "rbxasset://sky/sun.jpg"
	sky.MoonTextureId = "rbxasset://sky/moon.jpg"
	sky.SunAngularSize = 20
	sky.StarCount = 3000
	sky.Parent = Lighting

	-- Nuvens volumétricas tropicais aquecidas pelo pôr do sol
	local existingClouds = workspace.Terrain:FindFirstChildOfClass("Clouds")
	if existingClouds then
		existingClouds:Destroy()
	end
	local clouds = Instance.new("Clouds")
	clouds.Cover = 0.52
	clouds.Density = 0.45
	clouds.Color = Color3.fromRGB(255, 224, 198)
	clouds.Parent = workspace.Terrain

	local atmo = Lighting:FindFirstChildOfClass("Atmosphere")
	if not atmo then
		atmo = Instance.new("Atmosphere")
		atmo.Parent = Lighting
	end
	(atmo :: Atmosphere).Density = 0.25;
	(atmo :: Atmosphere).Offset = 0.14;
	(atmo :: Atmosphere).Color = Color3.fromRGB(255, 212, 174);
	(atmo :: Atmosphere).Decay = Color3.fromRGB(218, 128, 88);
	(atmo :: Atmosphere).Glare = 0.26;
	(atmo :: Atmosphere).Haze = 1.15

	local rays = Lighting:FindFirstChildOfClass("SunRaysEffect")
	if not rays then
		rays = Instance.new("SunRaysEffect")
		rays.Parent = Lighting
	end
	(rays :: SunRaysEffect).Intensity = 0.07;
	(rays :: SunRaysEffect).Spread = 0.65

	local bloom = Lighting:FindFirstChildOfClass("BloomEffect")
	if not bloom then
		bloom = Instance.new("BloomEffect")
		bloom.Parent = Lighting
	end
	(bloom :: BloomEffect).Intensity = 0.24;
	(bloom :: BloomEffect).Size = 18;
	(bloom :: BloomEffect).Threshold = 1.55

	local cc = Lighting:FindFirstChildOfClass("ColorCorrectionEffect")
	if not cc then
		cc = Instance.new("ColorCorrectionEffect")
		cc.Parent = Lighting
	end
	(cc :: ColorCorrectionEffect).Contrast = 0.08;
	(cc :: ColorCorrectionEffect).Saturation = 0.18;
	(cc :: ColorCorrectionEffect).Brightness = 0.02;
	(cc :: ColorCorrectionEffect).TintColor = Color3.fromRGB(255, 246, 236)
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

	-- Raiz / colar discreto de solo ao redor do tronco (sem esferas laterais!)
	createPart({
		Name = "RootCollar",
		Size = Vector3.new(0.8 * scale, 2.8 * scale, 2.8 * scale),
		CFrame = CFrame.new(basePos + Vector3.new(0, 0.1 * scale, 0))
			* CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(98, 72, 46),
		Material = Enum.Material.Ground,
		Shape = Enum.PartType.Cylinder,
		CanCollide = false,
		Parent = tree,
	})

	-- Tronco curvo orgânico em 5 segmentos cônicos
	local currentCF = CFrame.new(basePos) * CFrame.Angles(0, math.rad(yawDeg), 0)
	for seg = 1, 5 do
		local h = 2.8 * scale
		local w = (1.42 - seg * 0.14) * scale
		currentCF = currentCF
			* CFrame.Angles(math.rad(7.5), 0, math.rad(1.5))
			* CFrame.new(0, h * 0.5, 0)
		createPart({
			Name = `Trunk_{seg}`,
			Size = Vector3.new(h, w, w),
			CFrame = currentCF * CFrame.Angles(0, 0, math.rad(90)),
			Color = if seg % 2 == 0
				then Color3.fromRGB(118, 80, 48)
				else Color3.fromRGB(134, 94, 58),
			Material = Enum.Material.Wood,
			Shape = Enum.PartType.Cylinder,
			Parent = tree,
		})
		currentCF = currentCF * CFrame.new(0, h * 0.44, 0)
	end

	-- Cacho de 3 cocos sob a copa
	for c = 1, 3 do
		local cAng = math.rad(c * 120)
		createPart({
			Name = `Coconut_{c}`,
			Size = Vector3.new(0.85 * scale, 0.95 * scale, 0.85 * scale),
			CFrame = currentCF * CFrame.new(
				math.cos(cAng) * 0.65 * scale,
				-0.45 * scale,
				math.sin(cAng) * 0.65 * scale
			),
			Color = Color3.fromRGB(86, 52, 26),
			Material = Enum.Material.Wood,
			Shape = Enum.PartType.Ball,
			CanCollide = false,
			Parent = tree,
		})
	end

	-- Copa em 2 camadas: 6 folhas inferiores arqueadas (2 segmentos cada) + 5 superiores
	for leaf = 1, 6 do
		local baseLeafCF = currentCF * CFrame.Angles(0, math.rad(leaf * 60), 0)
		local innerCF = baseLeafCF
			* CFrame.Angles(math.rad(14), 0, 0)
			* CFrame.new(0, 0, -2.2 * scale)
		createPart({
			Name = `FrondLowA_{leaf}`,
			Size = Vector3.new(1.55 * scale, 0.24 * scale, 4.4 * scale),
			CFrame = innerCF,
			Color = Color3.fromRGB(32, 138, 66),
			Material = Enum.Material.Grass,
			CanCollide = false,
			Parent = tree,
		})
		local tipCF = innerCF
			* CFrame.new(0, 0, -2.0 * scale)
			* CFrame.Angles(math.rad(-34), 0, 0)
			* CFrame.new(0, 0, -1.8 * scale)
		createPart({
			Name = `FrondLowB_{leaf}`,
			Size = Vector3.new(1.15 * scale, 0.20 * scale, 3.6 * scale),
			CFrame = tipCF,
			Color = Color3.fromRGB(26, 118, 56),
			Material = Enum.Material.Grass,
			CanCollide = false,
			Parent = tree,
		})
	end

	for leaf = 1, 5 do
		local topLeafCF = currentCF
			* CFrame.Angles(0, math.rad(leaf * 72 + 30), 0)
			* CFrame.Angles(math.rad(34), 0, 0)
			* CFrame.new(0, 0.2 * scale, -1.8 * scale)
		createPart({
			Name = `FrondTop_{leaf}`,
			Size = Vector3.new(1.25 * scale, 0.22 * scale, 3.8 * scale),
			CFrame = topLeafCF,
			Color = Color3.fromRGB(52, 168, 84),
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

	local timberColor = Color3.fromRGB(92, 58, 34)
	local stoneColor = Color3.fromRGB(120, 128, 138)
	local trimColor = Color3.fromRGB(232, 224, 210)
	local baseTopY = 1.4

	-- 1. Alicerce sólido de pedra cravado fundo no morro (zero casas flutuando)
	createPart({
		Name = "StoneFoundation",
		Size = Vector3.new(size.X + 1.4, 7.2, size.Z + 1.4),
		CFrame = cframe * CFrame.new(0, baseTopY - 3.6, 0),
		Color = stoneColor,
		Material = Enum.Material.Cobblestone,
		Parent = house,
	})

	-- 2. Corpo principal em reboco fosco (Concrete) + vigas aparentes de madeira
	createPart({
		Name = "Walls",
		Size = size,
		CFrame = cframe * CFrame.new(0, baseTopY + size.Y * 0.5, 0),
		Color = wallColor,
		Material = Enum.Material.Concrete,
		Parent = house,
	})
	for _, cx in ipairs({ -size.X * 0.5, size.X * 0.5 }) do
		for _, cz in ipairs({ -size.Z * 0.5, size.Z * 0.5 }) do
			createPart({
				Name = "CornerBeam",
				Size = Vector3.new(0.85, size.Y + 0.3, 0.85),
				CFrame = cframe * CFrame.new(cx, baseTopY + size.Y * 0.5, cz),
				Color = timberColor,
				Material = Enum.Material.WoodPlanks,
				Parent = house,
			})
		end
	end
	createPart({
		Name = "TopTrim",
		Size = Vector3.new(size.X + 0.9, 0.75, size.Z + 0.9),
		CFrame = cframe * CFrame.new(0, baseTopY + size.Y + 0.1, 0),
		Color = timberColor,
		Material = Enum.Material.WoodPlanks,
		Parent = house,
	})

	-- 3. Telhado inclinado de duas águas (beiral generoso + frontões triangulares + chaminé)
	local roofRise = math.max(5.2, size.X * 0.30)
	local halfSpan = size.X * 0.5 + 1.8
	local slopeLen = math.sqrt(halfSpan * halfSpan + roofRise * roofRise)
	local slopeAngle = math.atan2(roofRise, halfSpan)
	local eaveY = baseTopY + size.Y + 0.25

	-- Frontões triangulares perfeitamente alinhados ao ângulo do telhado (sem "orelhas" vazando!)
	local gableHeight = (size.X * 0.5) * math.tan(slopeAngle)
	for _, gz in ipairs({ -size.Z * 0.5 + 0.35, size.Z * 0.5 - 0.35 }) do
		createWedge({
			Name = "GableLeft",
			Size = Vector3.new(0.7, gableHeight, size.X * 0.5),
			CFrame = cframe
				* CFrame.new(-size.X * 0.25, eaveY + gableHeight * 0.5, gz)
				* CFrame.Angles(0, math.rad(90), 0),
			Color = wallColor,
			Material = Enum.Material.Concrete,
			Parent = house,
		})
		createWedge({
			Name = "GableRight",
			Size = Vector3.new(0.7, gableHeight, size.X * 0.5),
			CFrame = cframe
				* CFrame.new(size.X * 0.25, eaveY + gableHeight * 0.5, gz)
				* CFrame.Angles(0, math.rad(-90), 0),
			Color = wallColor,
			Material = Enum.Material.Concrete,
			Parent = house,
		})
	end

	-- Duas águas inclinadas do telhado com beiral
	createPart({
		Name = "RoofSlopeLeft",
		Size = Vector3.new(slopeLen, 0.95, size.Z + 3.2),
		CFrame = cframe
			* CFrame.new(-halfSpan * 0.5, eaveY + roofRise * 0.5 + 0.3, 0)
			* CFrame.Angles(0, 0, slopeAngle),
		Color = roofColor,
		Material = Enum.Material.Slate,
		Parent = house,
	})
	createPart({
		Name = "RoofSlopeRight",
		Size = Vector3.new(slopeLen, 0.95, size.Z + 3.2),
		CFrame = cframe
			* CFrame.new(halfSpan * 0.5, eaveY + roofRise * 0.5 + 0.3, 0)
			* CFrame.Angles(0, 0, -slopeAngle),
		Color = roofColor,
		Material = Enum.Material.Slate,
		Parent = house,
	})
	-- Cumeeira de madeira no topo do telhado
	createPart({
		Name = "RoofRidge",
		Size = Vector3.new(1.1, 1.0, size.Z + 3.4),
		CFrame = cframe * CFrame.new(0, eaveY + roofRise + 0.45, 0),
		Color = timberColor,
		Material = Enum.Material.WoodPlanks,
		Parent = house,
	})
	-- Chaminé de pedra lateral
	createPart({
		Name = "Chimney",
		Size = Vector3.new(2.2, roofRise + 3.2, 2.2),
		CFrame = cframe * CFrame.new(size.X * 0.28, eaveY + roofRise * 0.6 + 1.0, size.Z * 0.18),
		Color = stoneColor,
		Material = Enum.Material.Cobblestone,
		Parent = house,
	})
	createPart({
		Name = "ChimneyCap",
		Size = Vector3.new(2.7, 0.55, 2.7),
		CFrame = cframe * CFrame.new(size.X * 0.28, eaveY + roofRise + 2.6, size.Z * 0.18),
		Color = Color3.fromRGB(71, 85, 105),
		Material = Enum.Material.Slate,
		Parent = house,
	})

	-- 4. Varanda frontal + degrau de pedra + porta emoldurada + lanterna quente
	local frontZ = -size.Z * 0.5
	createPart({
		Name = "PorchDeck",
		Size = Vector3.new(6.8, 0.8, 3.6),
		CFrame = cframe * CFrame.new(0, baseTopY + 0.15, frontZ - 1.8),
		Color = timberColor,
		Material = Enum.Material.WoodPlanks,
		Parent = house,
	})
	createPart({
		Name = "PorchStep",
		Size = Vector3.new(5.2, 1.2, 1.6),
		CFrame = cframe * CFrame.new(0, baseTopY - 0.55, frontZ - 3.9),
		Color = stoneColor,
		Material = Enum.Material.Cobblestone,
		Parent = house,
	})
	for _, px in ipairs({ -2.9, 2.9 }) do
		createPart({
			Name = "PorchPost",
			Size = Vector3.new(0.55, 7.2, 0.55),
			CFrame = cframe * CFrame.new(px, baseTopY + 3.8, frontZ - 3.2),
			Color = timberColor,
			Material = Enum.Material.WoodPlanks,
			Parent = house,
		})
	end
	createPart({
		Name = "PorchAwning",
		Size = Vector3.new(7.4, 0.45, 4.0),
		CFrame = cframe
			* CFrame.new(0, baseTopY + 7.45, frontZ - 1.9)
			* CFrame.Angles(math.rad(14), 0, 0),
		Color = roofColor,
		Material = Enum.Material.Slate,
		Parent = house,
	})
	-- Porta com batente e maçaneta de latão
	createPart({
		Name = "DoorFrame",
		Size = Vector3.new(4.1, 6.7, 0.45),
		CFrame = cframe * CFrame.new(0, baseTopY + 3.45, frontZ - 0.08),
		Color = timberColor,
		Material = Enum.Material.WoodPlanks,
		Parent = house,
	})
	createPart({
		Name = "Door",
		Size = Vector3.new(3.4, 6.2, 0.55),
		CFrame = cframe * CFrame.new(0, baseTopY + 3.2, frontZ - 0.14),
		Color = Color3.fromRGB(118, 72, 38),
		Material = Enum.Material.WoodPlanks,
		Parent = house,
	})
	createPart({
		Name = "DoorHandle",
		Size = Vector3.new(0.28, 0.28, 0.35),
		CFrame = cframe * CFrame.new(1.15, baseTopY + 3.1, frontZ - 0.45),
		Color = Color3.fromRGB(234, 179, 8),
		Material = Enum.Material.Metal,
		Shape = Enum.PartType.Ball,
		CanCollide = false,
		Parent = house,
	})
	-- Lanterna quente pendurada na varanda
	local lantern = createPart({
		Name = "PorchLantern",
		Size = Vector3.new(0.65, 0.9, 0.65),
		CFrame = cframe * CFrame.new(2.2, baseTopY + 6.4, frontZ - 2.6),
		Color = Color3.fromRGB(255, 214, 138),
		Material = Enum.Material.Glass,
		CanCollide = false,
		Parent = house,
	})
	local pLight = Instance.new("PointLight")
	pLight.Color = Color3.fromRGB(255, 210, 140)
	pLight.Range = 14
	pLight.Brightness = 0.65
	pLight.Parent = lantern

	-- 5. Janelas com moldura, peitoril e caixilhos em cruz (vidro âmbar quente, ZERO neon branco estourado!)
	for _, wx in ipairs({ -size.X * 0.31, size.X * 0.31 }) do
		local wy = baseTopY + size.Y * 0.56
		createPart({
			Name = "WindowFrame",
			Size = Vector3.new(3.3, 3.6, 0.35),
			CFrame = cframe * CFrame.new(wx, wy, frontZ - 0.08),
			Color = trimColor,
			Material = Enum.Material.WoodPlanks,
			Parent = house,
		})
		createPart({
			Name = "WindowGlass",
			Size = Vector3.new(2.7, 3.0, 0.42),
			CFrame = cframe * CFrame.new(wx, wy, frontZ - 0.12),
			Color = Color3.fromRGB(246, 198, 126),
			Material = Enum.Material.SmoothPlastic,
			Parent = house,
		})
		createPart({
			Name = "WindowMullionV",
			Size = Vector3.new(0.22, 3.0, 0.50),
			CFrame = cframe * CFrame.new(wx, wy, frontZ - 0.14),
			Color = timberColor,
			Material = Enum.Material.WoodPlanks,
			CanCollide = false,
			Parent = house,
		})
		createPart({
			Name = "WindowMullionH",
			Size = Vector3.new(2.7, 0.22, 0.50),
			CFrame = cframe * CFrame.new(wx, wy, frontZ - 0.14),
			Color = timberColor,
			Material = Enum.Material.WoodPlanks,
			CanCollide = false,
			Parent = house,
		})
		createPart({
			Name = "WindowSill",
			Size = Vector3.new(3.7, 0.36, 0.85),
			CFrame = cframe * CFrame.new(wx, wy - 1.82, frontZ - 0.28),
			Color = timberColor,
			Material = Enum.Material.WoodPlanks,
			Parent = house,
		})
	end
end

-- Arcos rochosos da Caverna de Cristais + drusas cristalinas facetadas (brilho parcimonioso, ZERO blocos neon!)
local function buildCoralArch(
	parent: Instance,
	centerPos: Vector3,
	yawDeg: number,
	color: Color3,
	span: number
): ()
	local arch = Instance.new("Model")
	arch.Name = "CrystalCavernArch"
	arch.Parent = parent

	local baseCF = CFrame.new(centerPos) * CFrame.Angles(0, math.rad(yawDeg), 0)
	local steps = 11
	for i = 0, steps do
		local t = (i / steps) * math.pi
		local x = math.cos(t) * (span * 0.5)
		local y = math.sin(t) * (span * 0.44)
		local segCF = baseCF * CFrame.new(x, y, 0) * CFrame.Angles(0, 0, t - math.pi * 0.5)
		createPart({
			Name = `CavernRib_{i}`,
			Size = Vector3.new(6.8, 10.5, 7.2),
			CFrame = segCF,
			Color = Color3.fromRGB(44, 54, 62),
			Material = Enum.Material.Slate,
			Parent = arch,
		})
		if i % 3 == 1 then
			-- Drusa cristalina translúcida (Glass + núcleo suave — brilho elegante sem estourar!)
			local shard = createPart({
				Name = `CrystalSpire_{i}`,
				Size = Vector3.new(2.0, 6.2, 2.0),
				CFrame = segCF
					* CFrame.new(0, 4.4, 0)
					* CFrame.Angles(math.rad(18), math.rad(i * 40), math.rad(-14)),
				Color = color,
				Material = Enum.Material.Glass,
				Transparency = 0.18,
				CanCollide = false,
				Parent = arch,
			})
			createPart({
				Name = `CrystalCore_{i}`,
				Size = Vector3.new(0.8, 4.2, 0.8),
				CFrame = shard.CFrame,
				Color = color,
				Material = Enum.Material.Neon,
				Transparency = 0.45,
				CanCollide = false,
				Parent = arch,
			})
			local cLight = Instance.new("PointLight")
			cLight.Color = color
			cLight.Range = 28
			cLight.Brightness = 0.9
			cLight.Parent = shard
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
	local terrainRockMat = if zone.Id == "CoralReef"
		then Enum.Material.Rock
		elseif zone.Id == "VolcanicCaldera" then Enum.Material.Basalt
		else Enum.Material.Slate
	local wallCol = if zone.Id == "CoralReef"
		then Color3.fromRGB(148, 163, 184)
		elseif zone.Id == "VolcanicCaldera" then Color3.fromRGB(30, 35, 44)
		else Color3.fromRGB(24, 24, 42)

	-- 1. Falésias escalonadas naturais (ZERO "bolhas cinzas" uniformes!)
	local terrain = workspace.Terrain
	terrain:FillBlock(CFrame.new(-328, 18, gz), Vector3.new(588, 62, 54), terrainRockMat)
	terrain:FillBlock(CFrame.new(328, 18, gz), Vector3.new(588, 62, 54), terrainRockMat)
	-- Segundo degrau rochoso recuado p/ silhueta de penhasco escalonado
	terrain:FillBlock(CFrame.new(-342, 48, gz), Vector3.new(560, 46, 32), terrainRockMat)
	terrain:FillBlock(CFrame.new(342, 48, gz), Vector3.new(560, 46, 32), terrainRockMat)
	for _, side in ipairs({ -1, 1 }) do
		for tier = 1, 3 do
			local xOff = side * (46 + tier * 58)
			createPart({
				Name = `CliffCrag_{zone.Id}_{side}_{tier}`,
				Size = Vector3.new(32 + tier * 10, 42 + tier * 12, 26),
				CFrame = CFrame.new(xOff, 18 + tier * 6, gz + side * ((tier % 2) * 8 - 4))
					* CFrame.Angles(
						math.rad(tier * 4),
						math.rad(side * 12 * tier),
						math.rad(side * 7)
					),
				Color = wallCol,
				Material = wallMat,
				Parent = worldFolder,
			})
		end
	end

	-- Núcleo de colisão anti-clip embutido nas falésias (X = -620..-34 e +34..+620)
	createPart({
		Name = `CliffWallWest_{zone.Id}`,
		Size = Vector3.new(586, 120, 24),
		CFrame = CFrame.new(-327, 40, gz),
		Color = wallCol,
		Material = wallMat,
		Transparency = 1,
		Parent = worldFolder,
	})
	createPart({
		Name = `CliffWallEast_{zone.Id}`,
		Size = Vector3.new(586, 120, 24),
		CFrame = CFrame.new(327, 40, gz),
		Color = wallCol,
		Material = wallMat,
		Transparency = 1,
		Parent = worldFolder,
	})

	-- Pilares e Verga do Arco Monumental Temático (com coroa gótica ou cristalina!)
	for _, px in ipairs({ -34, 34 }) do
		createPart({
			Name = `GatePillar_{zone.Id}`,
			Size = Vector3.new(9.5, 56, 14),
			CFrame = CFrame.new(px, 26, gz),
			Color = wallCol,
			Material = wallMat,
			Parent = worldFolder,
		})
		createPart({
			Name = `GateCap_{zone.Id}`,
			Size = Vector3.new(12, 4, 16.5),
			CFrame = CFrame.new(px, 55, gz),
			Color = wallCol:Lerp(accent, 0.2),
			Material = Enum.Material.Marble,
			Parent = worldFolder,
		})
		createPart({
			Name = `GateRuneStrip_{zone.Id}`,
			Size = Vector3.new(1.6, 42, 14.5),
			CFrame = CFrame.new(px, 26, gz),
			Color = accent,
			Material = Enum.Material.Neon,
			Transparency = 0.25,
			CanCollide = false,
			Parent = worldFolder,
		})
	end
	createPart({
		Name = `GateLintel_{zone.Id}`,
		Size = Vector3.new(80, 9, 14),
		CFrame = CFrame.new(0, 56, gz),
		Color = wallCol,
		Material = wallMat,
		Parent = worldFolder,
	})
	-- Coroa arquitetônica no topo do arco (diferencia visualmente cada portão!)
	createPart({
		Name = `GateKeystone_{zone.Id}`,
		Size = Vector3.new(14, 10, 15.5),
		CFrame = CFrame.new(0, 62, gz) * CFrame.Angles(0, 0, math.rad(45)),
		Color = accent,
		Material = Enum.Material.Glass,
		Transparency = 0.15,
		CanCollide = false,
		Parent = worldFolder,
	})

	-- Teto invisível alto sobre o canal marítimo p/ evitar pulo por cima
	createPart({
		Name = `GateCeiling_{zone.Id}`,
		Size = Vector3.new(72, 34, 28),
		CFrame = CFrame.new(0, 74, gz),
		Color = wallCol,
		Material = wallMat,
		Transparency = 1,
		Parent = worldFolder,
	})

	-- Ancoragem lógica invisível do portão (prompt + placa + atributo DoorStyle)
	local doorStyle = if zone.Id == "VolcanicCaldera" then "SinkSteam" else "SlideSplit"
	local gateBarrier = createPart({
		Name = `Gate_{zone.Id}`,
		Size = Vector3.new(64, 62, 3.0),
		CFrame = CFrame.new(0, 22, gz),
		Color = accent,
		Material = Enum.Material.ForceField,
		Transparency = 1, -- Visual agora é 100% dos Portões Físicos 3D articulados abaixo!
		CanCollide = false,
		Parent = gatesFolder,
	})
	gateBarrier:SetAttribute("ZoneId", zone.Id)
	gateBarrier:SetAttribute("DoorStyle", doorStyle)
	pcall(function()
		PhysicsService:RegisterCollisionGroup("BiomeGate")
		PhysicsService:CollisionGroupSetCollidable("Default", "BiomeGate", false)
	end)
	gateBarrier.CollisionGroup = "BiomeGate"

	-- =========================================================================
	-- PORTÕES FÍSICOS 3D TEMÁTICOS ARTICULADOS (Abertos pela Cutscene de 4s!)
	-- =========================================================================
	local doorsFolder = Instance.new("Folder")
	doorsFolder.Name = "PhysicalDoors"
	doorsFolder.Parent = gateBarrier

	local function makePhysicalDoorPart(
		name: string,
		size: Vector3,
		closedCF: CFrame,
		openOffset: Vector3,
		color: Color3,
		mat: Enum.Material
	): Part
		local p = createPart({
			Name = name,
			Size = size,
			CFrame = closedCF,
			Color = color,
			Material = mat,
			CanCollide = false, -- Servidor nunca trava barco; cliente ativa CanCollide = not unlocked!
			Parent = doorsFolder,
		})
		p.CollisionGroup = "BiomeGate"
		p:SetAttribute("ClosedCF", closedCF)
		p:SetAttribute("OpenCF", closedCF + openOffset)
		return p
	end

	if doorStyle == "SinkSteam" then
		-- Comporta Vulcânica de Basalto & Ferro com runas incandescentes que afunda no mar!
		local sinkVec = Vector3.new(0, -54, 0)
		makePhysicalDoorPart(
			"DoorSingle",
			Vector3.new(60, 48, 4.4),
			CFrame.new(0, 24, gz),
			sinkVec,
			Color3.fromRGB(34, 32, 38),
			Enum.Material.Basalt
		)
		for _, rx in ipairs({ -18, 0, 18 }) do
			makePhysicalDoorPart(
				`DoorEmberBar_{rx}`,
				Vector3.new(2.2, 44, 5.0),
				CFrame.new(rx, 24, gz),
				sinkVec,
				Color3.fromRGB(249, 115, 22),
				Enum.Material.CrackedLava
			)
		end
	else
		-- Portas Duplas Monumentais (deslizam lateralmente para dentro dos penhascos!)
		local doorColor = if zone.Id == "CoralReef"
			then Color3.fromRGB(38, 62, 72)
			elseif zone.Id == "AbyssalTrench" then Color3.fromRGB(26, 22, 46)
			else Color3.fromRGB(34, 24, 58)
		local doorMat = if zone.Id == "CoralReef"
			then Enum.Material.Slate
			elseif zone.Id == "AbyssalTrench" then Enum.Material.Marble
			else Enum.Material.Metal
		local trimColor = if zone.Id == "AstralSanctuary"
			then Color3.fromRGB(234, 184, 62)
			else accent

		for _, side in ipairs({ -1, 1 }) do
			local openShift = Vector3.new(side * 34, 0, 0)
			makePhysicalDoorPart(
				if side < 0 then "DoorLeft" else "DoorRight",
				Vector3.new(30, 50, 4.2),
				CFrame.new(side * 15.2, 24, gz),
				openShift,
				doorColor,
				doorMat
			)
			-- Friso rúnico / cristalino na folha da porta
			makePhysicalDoorPart(
				`DoorInlay_{side}`,
				Vector3.new(4.2, 34, 4.8),
				CFrame.new(side * 6.5, 24, gz),
				openShift,
				trimColor,
				Enum.Material.Glass
			)
			-- Medalhão central partido ao meio que se separa quando a porta abre!
			makePhysicalDoorPart(
				`DoorSealHalf_{side}`,
				Vector3.new(4.8, 12, 5.2),
				CFrame.new(side * 2.6, 22, gz),
				openShift,
				trimColor,
				Enum.Material.Neon
			)
		end
	end

	local reqParts: { string } = {}
	if zone.RequiredLevel > 1 then
		table.insert(reqParts, `Nv.{zone.RequiredLevel}`)
	end
	if zone.RequiredSecrets > 0 then
		table.insert(reqParts, `{zone.RequiredSecrets} Segredos`)
	end
	if zone.UnlockCost > 0 then
		table.insert(reqParts, `{zone.UnlockCost} Moedas`)
	end
	local reqSummary = table.concat(reqParts, " · ")
	local reqLabel = `🔒 {zone.Name}\n{reqSummary}`

	addWorldSign(gateBarrier, reqLabel, accent, Vector2.new(24, 5.4), 4, 120)

	-- Prompt posicionado na altura da água (Y = 4) com alcance de 42 studs p/ desbloquear direto do Barco!
	local promptAtt = Instance.new("Attachment")
	promptAtt.Name = "GatePromptAnchor"
	promptAtt.Position = Vector3.new(0, -12, 0)
	promptAtt.Parent = gateBarrier

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "GateUnlockPrompt"
	prompt.ObjectText = zone.Name
	prompt.ActionText = `Desbloquear ({reqSummary})`
	prompt.MaxActivationDistance = 42
	prompt.HoldDuration = 0.2
	prompt.RequiresLineOfSight = false
	prompt.Parent = promptAtt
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

	-- 1. OCEANO CONTÍNUO AMPLO DE 1.400 STUDS DE LARGURA (Z = +280 ATÉ Z = -2120)
	for _, zChunk in ipairs({ -140, -960, -1720 }) do
		terrain:FillBlock(
			CFrame.new(0, -24, zChunk),
			Vector3.new(1400, 10, 880),
			Enum.Material.Sand
		)
		terrain:FillBlock(
			CFrame.new(0, -9, zChunk),
			Vector3.new(1400, 18, 880),
			Enum.Material.Water
		)
	end

	-- Muralhas laterais diegéticas monumentais (X = -610..-340 e +340..+610 -> Mar aberto de 680 studs de largura em cada bioma!)
	terrain:FillBlock(CFrame.new(-475, 26, -1145), Vector3.new(270, 110, 1980), Enum.Material.Rock)
	terrain:FillBlock(CFrame.new(475, 26, -1145), Vector3.new(270, 110, 1980), Enum.Material.Rock)
	for zCursor = -190, -1980, -110 do
		local mat = if zCursor > -645
			then Enum.Material.Rock
			elseif zCursor > -1095 then Enum.Material.Basalt
			else Enum.Material.Slate
		terrain:FillBall(Vector3.new(-345, 28, zCursor), 58, mat)
		terrain:FillBall(Vector3.new(345, 28, zCursor), 58, mat)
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

	-- Massa de terra principal da Ilha 1 (recuada p/ Z=+122 para manter o Cais & Mercador 100% livres!)
	terrain:FillCylinder(CFrame.new(0, -1, 114), 10, 92, Enum.Material.Sand)
	terrain:FillCylinder(CFrame.new(0, 3.2, 122), 8, 78, Enum.Material.LeafyGrass)
	-- Escavação explícita de Ar sobre toda a faixa do Cais Central, Mercador, Bigorna e Praça
	terrain:FillBlock(CFrame.new(0, 9.0, 4), Vector3.new(124, 14, 48), Enum.Material.Air)

	-- Montanha Oeste do Farol (esculpida com camadas rochosas orgânicas)
	terrain:FillCylinder(CFrame.new(-108, 16, 128), 36, 36, Enum.Material.Rock)
	terrain:FillBall(Vector3.new(-92, 15, 112), 20, Enum.Material.Rock)
	terrain:FillBall(Vector3.new(-124, 14, 116), 22, Enum.Material.Rock)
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

	-- Escadaria Maciça de Pedra + Corrimão Náutico chegando 100% livre até o topo do Farol!
	local stairStart = Vector3.new(-46, 7.2, 62)
	local stairEnd = Vector3.new(-82, 36.2, 104)
	local stairDir = (stairEnd - stairStart)
	local stairFlatDir = Vector3.new(stairDir.X, 0, stairDir.Z).Unit
	local stairRight = stairFlatDir:Cross(Vector3.new(0, 1, 0)).Unit
	local stairYaw = math.atan2(-stairFlatDir.X, -stairFlatDir.Z)

	for step = 0, 18 do
		local t = step / 18
		local topPos = stairStart:Lerp(stairEnd, t)
		-- Escava passagem aérea sobre cada degrau para o penhasco nunca engolir a escada!
		terrain:FillBlock(
			CFrame.new(topPos + Vector3.new(0, 6.2, 0)),
			Vector3.new(13, 11, 10),
			Enum.Material.Air
		)

		local colHeight = math.max(4, topPos.Y - 2.0)
		local stepCF = CFrame.new(topPos.X, 2.0 + colHeight * 0.5, topPos.Z)
			* CFrame.Angles(0, stairYaw, 0)

		createPart({
			Name = `LighthouseStepBase_{step}`,
			Size = Vector3.new(10.5, colHeight, 5.4),
			CFrame = stepCF,
			Color = Color3.fromRGB(115, 126, 140),
			Material = Enum.Material.Cobblestone,
			Parent = b1,
		})
		createPart({
			Name = `LighthouseStep_{step}`,
			Size = Vector3.new(11.2, 0.7, 6.0),
			CFrame = CFrame.new(topPos) * CFrame.Angles(0, stairYaw, 0),
			Color = Color3.fromRGB(148, 163, 184),
			Material = Enum.Material.Slate,
			Parent = b1,
		})

		if step % 3 == 0 then
			for _, side in ipairs({ -5.2, 5.2 }) do
				local postBase = topPos + stairRight * side
				createPart({
					Name = `StairPost_{step}_{side}`,
					Size = Vector3.new(0.65, 4.0, 0.65),
					CFrame = CFrame.new(postBase + Vector3.new(0, 2.1, 0)),
					Color = Color3.fromRGB(92, 58, 34),
					Material = Enum.Material.WoodPlanks,
					Parent = b1,
				})
				if (step == 0 or step == 9 or step == 18) and side > 0 then
					local lamp = createPart({
						Name = `StairLantern_{step}`,
						Size = Vector3.new(0.9, 1.1, 0.9),
						CFrame = CFrame.new(postBase + Vector3.new(0, 4.5, 0)),
						Color = Color3.fromRGB(255, 222, 150),
						Material = Enum.Material.Glass,
						CanCollide = false,
						Parent = b1,
					})
					local lLight = Instance.new("PointLight")
					lLight.Color = Color3.fromRGB(255, 215, 145)
					lLight.Range = 16
					lLight.Brightness = 0.7
					lLight.Parent = lamp
				end
			end
		end
	end

	-- Passarela de pedra no topo ligando o último degrau diretamente ao Deck do Farol!
	buildWalkway(
		b1,
		"LighthouseTopBridge",
		Vector3.new(-82, 36.2, 104),
		Vector3.new(-102, 36.4, 122),
		11,
		Color3.fromRGB(148, 163, 184),
		Enum.Material.Cobblestone
	)

	-- Corrimãos inclinados contínuos nas duas laterais da escadaria
	for _, side in ipairs({ -5.2, 5.2 }) do
		local rA = stairStart + stairRight * side + Vector3.new(0, 3.6, 0)
		local rB = stairEnd + stairRight * side + Vector3.new(0, 3.6, 0)
		local rMid = (rA + rB) * 0.5
		createPart({
			Name = `StairRail_{side}`,
			Size = Vector3.new(0.42, 0.42, (rB - rA).Magnitude + 1.0),
			CFrame = CFrame.lookAt(rMid, rB),
			Color = Color3.fromRGB(122, 82, 48),
			Material = Enum.Material.WoodPlanks,
			Parent = b1,
		})
	end

	-- Farol de Solis Detalhado e Fosco no topo da montanha (-108, 36, 128) — ZERO estouro de luz!
	createPart({
		Name = "LighthouseDeck",
		Size = Vector3.new(26, 2.8, 26),
		CFrame = CFrame.new(-108, 36.4, 128),
		Color = Color3.fromRGB(148, 163, 184),
		Material = Enum.Material.Cobblestone,
		Parent = b1,
	})
	-- Base octogonal de pedra + porta arqueada
	createPart({
		Name = "LighthouseStoneBase",
		Size = Vector3.new(6.5, 11.4, 11.4),
		CFrame = CFrame.new(-114, 40.5, 134) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(115, 126, 140),
		Material = Enum.Material.Cobblestone,
		Shape = Enum.PartType.Cylinder,
		Parent = b1,
	})
	createPart({
		Name = "LighthouseDoor",
		Size = Vector3.new(2.8, 5.2, 0.8),
		CFrame = CFrame.new(-110, 40.1, 130) * CFrame.Angles(0, math.rad(-45), 0),
		Color = Color3.fromRGB(96, 58, 32),
		Material = Enum.Material.WoodPlanks,
		Parent = b1,
	})
	-- 5 anéis cônicos em Concrete fosco (sem estourar Bloom!)
	for seg = 1, 5 do
		local diam = 10.2 - seg * 0.85
		createPart({
			Name = `LighthouseTower_{seg}`,
			Size = Vector3.new(5.6, diam, diam),
			CFrame = CFrame.new(-114, 41.2 + seg * 5.4, 134) * CFrame.Angles(0, 0, math.rad(90)),
			Color = if seg % 2 == 1
				then Color3.fromRGB(224, 228, 234)
				else Color3.fromRGB(186, 42, 42),
			Material = Enum.Material.Concrete,
			Shape = Enum.PartType.Cylinder,
			Parent = b1,
		})
	end
	-- Varanda de ferro escuro + cúpula de vidro + teto cônico
	createPart({
		Name = "LighthouseGallery",
		Size = Vector3.new(1.1, 9.6, 9.6),
		CFrame = CFrame.new(-114, 71.2, 134) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(30, 41, 59),
		Material = Enum.Material.Metal,
		Shape = Enum.PartType.Cylinder,
		Parent = b1,
	})
	for rp = 1, 8 do
		local ang = math.rad(rp * 45)
		createPart({
			Name = `GalleryRailPost_{rp}`,
			Size = Vector3.new(0.32, 2.6, 0.32),
			CFrame = CFrame.new(-114 + math.cos(ang) * 4.4, 73.0, 134 + math.sin(ang) * 4.4),
			Color = Color3.fromRGB(30, 41, 59),
			Material = Enum.Material.Metal,
			Parent = b1,
		})
	end
	createPart({
		Name = "LighthouseGlassRoom",
		Size = Vector3.new(5.0, 5.8, 5.8),
		CFrame = CFrame.new(-114, 74.2, 134) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(203, 213, 225),
		Material = Enum.Material.Glass,
		Transparency = 0.45,
		Shape = Enum.PartType.Cylinder,
		Parent = b1,
	})
	createPart({
		Name = "LighthouseCapRoof",
		Size = Vector3.new(2.2, 6.8, 6.8),
		CFrame = CFrame.new(-114, 77.6, 134) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(30, 41, 59),
		Material = Enum.Material.Metal,
		Shape = Enum.PartType.Cylinder,
		Parent = b1,
	})
	local lhBeacon = createPart({
		Name = "LighthouseBeacon",
		Size = Vector3.new(3.2, 3.2, 3.2),
		CFrame = CFrame.new(-114, 74.2, 134),
		Color = Color3.fromRGB(255, 226, 156),
		Material = Enum.Material.Neon,
		Shape = Enum.PartType.Ball,
		CanCollide = false,
		Parent = b1,
	})
	local lhLight = Instance.new("PointLight")
	lhLight.Color = Color3.fromRGB(255, 228, 165)
	lhLight.Range = 26
	lhLight.Brightness = 1.0
	lhLight.Parent = lhBeacon

	-- Casas Costeiras Estilizadas da Vila de Solis (posicionadas sobre o platô verde recuado Z=76..92)
	buildHarborHouse(
		b1,
		CFrame.new(-36, 7.1, 78) * CFrame.Angles(0, math.rad(18), 0),
		Color3.fromRGB(242, 232, 212),
		Color3.fromRGB(168, 62, 42),
		Vector3.new(17, 11.5, 13.5)
	)
	buildHarborHouse(
		b1,
		CFrame.new(0, 7.2, 92),
		Color3.fromRGB(228, 238, 246),
		Color3.fromRGB(38, 72, 138),
		Vector3.new(21, 13.0, 14.5)
	)
	buildHarborHouse(
		b1,
		CFrame.new(36, 7.1, 78) * CFrame.Angles(0, math.rad(-18), 0),
		Color3.fromRGB(246, 236, 206),
		Color3.fromRGB(48, 112, 86),
		Vector3.new(17, 11.5, 13.5)
	)

	-- Escada / Rampa de pedra conectando o Cais Central (Z=30, Y=4.1) ao Platô da Vila (Z=50, Y=7.2)
	for s = 0, 5 do
		local t = s / 5
		createPart({
			Name = `HarborEntryStep_{s}`,
			Size = Vector3.new(14, 1.8 + t * 3.0, 4.4),
			CFrame = CFrame.new(0, 3.2 + t * 2.0, 31 + t * 18),
			Color = Color3.fromRGB(148, 163, 184),
			Material = Enum.Material.Cobblestone,
			Parent = b1,
		})
	end

	-- Trilha de pedras (Cobblestone) ligando Cais → Praça da Vila → Casas → Escadaria do Farol
	local pathPoints = {
		Vector3.new(0, 7.15, 54),
		Vector3.new(0, 7.15, 62),
		Vector3.new(0, 7.15, 70),
		Vector3.new(-12, 7.15, 66),
		Vector3.new(-24, 7.15, 66),
		Vector3.new(-40, 7.15, 68),
		Vector3.new(-52, 7.15, 71),
		Vector3.new(12, 7.15, 66),
		Vector3.new(24, 7.15, 66),
	}
	for idx, pPos in ipairs(pathPoints) do
		createPart({
			Name = `VillageStonePath_{idx}`,
			Size = Vector3.new(0.4, 8.6, 8.6),
			CFrame = CFrame.new(pPos) * CFrame.Angles(0, 0, math.rad(90)),
			Color = Color3.fromRGB(168, 174, 182),
			Material = Enum.Material.Cobblestone,
			Shape = Enum.PartType.Cylinder,
			Parent = b1,
		})
	end

	-- Props náuticos na praça da vila (barris, caixotes, postes com lanterna quente e arbustos costeiros)
	local barrelPositions = {
		Vector3.new(-15, 8.4, 58),
		Vector3.new(-17.4, 8.4, 59.2),
		Vector3.new(16, 8.4, 57),
		Vector3.new(25, 8.4, 70),
		Vector3.new(-24, 8.4, 72),
	}
	for idx, bPos in ipairs(barrelPositions) do
		createPart({
			Name = `HarborBarrel_{idx}`,
			Size = Vector3.new(2.4, 2.0, 2.0),
			CFrame = CFrame.new(bPos) * CFrame.Angles(0, 0, math.rad(90)),
			Color = Color3.fromRGB(118, 76, 42),
			Material = Enum.Material.WoodPlanks,
			Shape = Enum.PartType.Cylinder,
			Parent = b1,
		})
	end
	local lampPosts = {
		Vector3.new(-9, 7.2, 52),
		Vector3.new(9, 7.2, 52),
		Vector3.new(-28, 7.2, 62),
		Vector3.new(28, 7.2, 62),
	}
	for idx, lpPos in ipairs(lampPosts) do
		createPart({
			Name = `VillageLampPost_{idx}`,
			Size = Vector3.new(0.55, 8.2, 0.55),
			CFrame = CFrame.new(lpPos + Vector3.new(0, 4.1, 0)),
			Color = Color3.fromRGB(38, 48, 64),
			Material = Enum.Material.Metal,
			Parent = b1,
		})
		local bulb = createPart({
			Name = `VillageLampBulb_{idx}`,
			Size = Vector3.new(1.0, 1.2, 1.0),
			CFrame = CFrame.new(lpPos + Vector3.new(0, 8.4, 0)),
			Color = Color3.fromRGB(255, 220, 148),
			Material = Enum.Material.Glass,
			CanCollide = false,
			Parent = b1,
		})
		local vl = Instance.new("PointLight")
		vl.Color = Color3.fromRGB(255, 214, 140)
		vl.Range = 20
		vl.Brightness = 0.85
		vl.Parent = bulb
	end

	buildPalmTree(b1, Vector3.new(-50, 7.0, 56), 25, 1.15)
	buildPalmTree(b1, Vector3.new(52, 7.0, 58), -32, 1.10)
	buildPalmTree(b1, Vector3.new(-22, 7.2, 108), 85, 1.18)
	buildPalmTree(b1, Vector3.new(26, 7.2, 110), -110, 1.12)
	buildPalmTree(b1, Vector3.new(60, 7.0, 84), -70, 1.05)

	-- =========================================================================
	-- ARQUIPÉLAGO DE SOLIS (4 Ilhotas Tropicais navegáveis ao redor do Porto!)
	-- Mantém o Porto ancorado em (0, 4, 18) p/ ZERO quebra de Spawn/FTUE/Marina!
	-- =========================================================================
	-- Ilhota 1: Ilha da Vigia (Noroeste: -250, -35)
	terrain:FillCylinder(CFrame.new(-250, -1, -35), 11, 56, Enum.Material.Sand)
	terrain:FillCylinder(CFrame.new(-250, 3.6, -35), 6, 38, Enum.Material.LeafyGrass)
	buildPalmTree(b1, Vector3.new(-264, 6.2, -45), 40, 1.15)
	buildPalmTree(b1, Vector3.new(-234, 6.2, -24), -35, 1.05)
	createPart({
		Name = "LookoutTowerBase",
		Size = Vector3.new(10, 14, 10),
		CFrame = CFrame.new(-250, 13.0, -35),
		Color = Color3.fromRGB(118, 78, 46),
		Material = Enum.Material.WoodPlanks,
		Parent = b1,
	})
	createPart({
		Name = "LookoutTowerRoof",
		Size = Vector3.new(13, 2.2, 13),
		CFrame = CFrame.new(-250, 21.0, -35),
		Color = Color3.fromRGB(168, 62, 42),
		Material = Enum.Material.WoodPlanks,
		Parent = b1,
	})

	-- Ilhota 2: Atol das Tartarugas (Oeste: -240, -130) — marca a entrada da Gruta Submersa de Solis!
	terrain:FillCylinder(CFrame.new(-240, -1, -130), 9, 46, Enum.Material.Sand)
	terrain:FillCylinder(CFrame.new(-240, 2.8, -130), 5, 28, Enum.Material.LeafyGrass)
	buildPalmTree(b1, Vector3.new(-248, 5.2, -136), 65, 1.05)
	buildPalmTree(b1, Vector3.new(-230, 5.2, -124), -50, 0.95)

	-- Ilhota 3: Enseada do Naufrágio (Leste: 245, -115)
	terrain:FillCylinder(CFrame.new(245, -1, -115), 10, 52, Enum.Material.Sand)
	terrain:FillCylinder(CFrame.new(245, 3.2, -115), 5, 32, Enum.Material.LeafyGrass)
	buildPalmTree(b1, Vector3.new(258, 5.6, -126), -70, 1.12)
	createPart({
		Name = "BeachedWreckHull",
		Size = Vector3.new(12, 6, 22),
		CFrame = CFrame.new(224, 3.2, -106)
			* CFrame.Angles(math.rad(8), math.rad(38), math.rad(16)),
		Color = Color3.fromRGB(84, 54, 32),
		Material = Enum.Material.WoodPlanks,
		Parent = b1,
	})
	createPart({
		Name = "BeachedWreckMast",
		Size = Vector3.new(16, 1.1, 1.1),
		CFrame = CFrame.new(224, 9.8, -106)
			* CFrame.Angles(math.rad(12), math.rad(38), math.rad(72)),
		Color = Color3.fromRGB(72, 46, 28),
		Material = Enum.Material.Wood,
		Shape = Enum.PartType.Cylinder,
		Parent = b1,
	})

	-- Ilhota 4: Baía das Palmeiras (Nordeste além da Marina: 285, -18)
	terrain:FillCylinder(CFrame.new(285, -1, -18), 10, 48, Enum.Material.Sand)
	terrain:FillCylinder(CFrame.new(285, 3.2, -18), 5, 30, Enum.Material.LeafyGrass)
	buildPalmTree(b1, Vector3.new(275, 5.6, -24), 25, 1.18)
	buildPalmTree(b1, Vector3.new(294, 5.6, -12), -60, 1.08)

	-- Grande Cais Principal de Solis + Píer da Baía Dourada
	createPart({
		Name = "CentralDock",
		Size = Vector3.new(76, 2.2, 40),
		CFrame = CFrame.new(0, 3.0, 10),
		Color = Color3.fromRGB(138, 94, 56),
		Material = Enum.Material.WoodPlanks,
		Parent = b1,
	})
	-- Rosa dos Ventos artesanal em Arenito + Latão Náutico na Praça do Cais!
	createPart({
		Name = "CompassPlazaRim",
		Size = Vector3.new(0.42, 18.6, 18.6),
		CFrame = CFrame.new(0, 4.08, 12) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(196, 148, 62),
		Material = Enum.Material.Metal,
		Shape = Enum.PartType.Cylinder,
		Parent = b1,
	})
	createPart({
		Name = "CompassPlaza",
		Size = Vector3.new(0.46, 16.8, 16.8),
		CFrame = CFrame.new(0, 4.10, 12) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(218, 198, 162),
		Material = Enum.Material.Sandstone,
		Shape = Enum.PartType.Cylinder,
		Parent = b1,
	})
	for _, angDeg in ipairs({ 0, 90, 45, 135 }) do
		local isCardinal = angDeg == 0 or angDeg == 90
		createPart({
			Name = `CompassNeedle_{angDeg}`,
			Size = Vector3.new(
				if isCardinal then 14.2 else 10.0,
				0.08,
				if isCardinal then 1.3 else 0.7
			),
			CFrame = CFrame.new(0, 4.35, 12) * CFrame.Angles(0, math.rad(angDeg), 0),
			Color = if isCardinal then Color3.fromRGB(168, 118, 42) else Color3.fromRGB(48, 86, 98),
			Material = Enum.Material.Metal,
			CanCollide = false,
			Parent = b1,
		})
	end
	createPart({
		Name = "CompassMedallion",
		Size = Vector3.new(0.54, 3.6, 3.6),
		CFrame = CFrame.new(0, 4.14, 12) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(232, 184, 72),
		Material = Enum.Material.Metal,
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

	-- Sem passarela para o Portão #1: acesso aos próximos biomas é 100% via BARCO!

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

	-- =========================================================================
	-- TENDA DO MERCADOR DO PORTO (-25, 4.1, 10) — 4 Pilares, Props & NPC!
	-- =========================================================================
	local stallPos = Vector3.new(-25, 4.1, 10)
	local merchantStand = createPart({
		Name = "MerchantStand",
		Size = Vector3.new(10.5, 3.2, 4.4),
		CFrame = CFrame.new(stallPos + Vector3.new(0, 1.6, 0)),
		Color = Color3.fromRGB(118, 74, 40),
		Material = Enum.Material.WoodPlanks,
		Parent = world,
	})
	-- Tampo com moldura + 4 pilares sólidos sustentando o toldo (zero toldo flutuando!)
	createPart({
		Name = "CounterTop",
		Size = Vector3.new(11.2, 0.45, 5.2),
		CFrame = CFrame.new(stallPos + Vector3.new(0, 3.35, 0)),
		Color = Color3.fromRGB(146, 98, 56),
		Material = Enum.Material.WoodPlanks,
		Parent = merchantStand,
	})
	for _, px in ipairs({ -5.0, 5.0 }) do
		for _, pz in ipairs({ -2.1, 2.5 }) do
			local pHeight = if pz < 0 then 8.2 else 7.4
			createPart({
				Name = "StallPillar",
				Size = Vector3.new(0.65, pHeight, 0.65),
				CFrame = CFrame.new(stallPos + Vector3.new(px, pHeight * 0.5, pz)),
				Color = Color3.fromRGB(88, 54, 28),
				Material = Enum.Material.WoodPlanks,
				Parent = merchantStand,
			})
		end
	end
	-- Vigas superiores + toldo listrado inclinado
	createPart({
		Name = "FrontBeam",
		Size = Vector3.new(11.0, 0.55, 0.65),
		CFrame = CFrame.new(stallPos + Vector3.new(0, 8.1, -2.1)),
		Color = Color3.fromRGB(88, 54, 28),
		Material = Enum.Material.WoodPlanks,
		Parent = merchantStand,
	})
	for stripe = -2, 2 do
		createPart({
			Name = `Awning_{stripe}`,
			Size = Vector3.new(2.25, 0.48, 6.4),
			CFrame = CFrame.new(stallPos + Vector3.new(stripe * 2.25, 8.1, 0.2))
				* CFrame.Angles(math.rad(-10), 0, 0),
			Color = if stripe % 2 == 0
				then Color3.fromRGB(185, 36, 36)
				else Color3.fromRGB(246, 240, 224),
			Material = Enum.Material.Fabric,
			Parent = merchantStand,
		})
	end
	-- Lanternas quentes penduradas + Balança dourada + Sacos de moedas + Caixotes
	for _, lx in ipairs({ -4.2, 4.2 }) do
		local lamp = createPart({
			Name = "StallLantern",
			Size = Vector3.new(0.75, 0.95, 0.75),
			CFrame = CFrame.new(stallPos + Vector3.new(lx, 7.2, -2.1)),
			Color = Color3.fromRGB(255, 220, 145),
			Material = Enum.Material.Glass,
			CanCollide = false,
			Parent = merchantStand,
		})
		local sLight = Instance.new("PointLight")
		sLight.Color = Color3.fromRGB(255, 212, 138)
		sLight.Range = 18
		sLight.Brightness = 0.85
		sLight.Parent = lamp
	end
	-- Balança dourada no balcão
	createPart({
		Name = "GoldScaleStem",
		Size = Vector3.new(0.25, 1.5, 0.25),
		CFrame = CFrame.new(stallPos + Vector3.new(-3.2, 4.3, -0.5)),
		Color = Color3.fromRGB(234, 179, 8),
		Material = Enum.Material.Metal,
		CanCollide = false,
		Parent = merchantStand,
	})
	createPart({
		Name = "GoldScaleBar",
		Size = Vector3.new(1.8, 0.18, 0.18),
		CFrame = CFrame.new(stallPos + Vector3.new(-3.2, 4.95, -0.5)),
		Color = Color3.fromRGB(234, 179, 8),
		Material = Enum.Material.Metal,
		CanCollide = false,
		Parent = merchantStand,
	})
	-- Sacos de moedas & caixote lateral
	createPart({
		Name = "CoinSack",
		Size = Vector3.new(1.3, 1.2, 1.3),
		CFrame = CFrame.new(stallPos + Vector3.new(3.1, 4.1, -0.4)),
		Color = Color3.fromRGB(202, 162, 92),
		Material = Enum.Material.Fabric,
		Shape = Enum.PartType.Ball,
		CanCollide = false,
		Parent = merchantStand,
	})
	createPart({
		Name = "MerchantCrate",
		Size = Vector3.new(2.6, 2.4, 2.6),
		CFrame = CFrame.new(stallPos + Vector3.new(-6.8, 1.2, 0.6))
			* CFrame.Angles(0, math.rad(14), 0),
		Color = Color3.fromRGB(132, 88, 52),
		Material = Enum.Material.WoodPlanks,
		Parent = merchantStand,
	})
	-- NPC Estilizado do Mercador atrás do balcão (olhando para -Z)
	createPart({
		Name = "MerchantBody",
		Size = Vector3.new(2.2, 2.6, 1.2),
		CFrame = CFrame.new(stallPos + Vector3.new(0, 4.3, 1.8)),
		Color = Color3.fromRGB(30, 58, 138),
		Material = Enum.Material.Fabric,
		CanCollide = false,
		Parent = merchantStand,
	})
	createPart({
		Name = "MerchantHead",
		Size = Vector3.new(1.5, 1.5, 1.5),
		CFrame = CFrame.new(stallPos + Vector3.new(0, 6.25, 1.8)),
		Color = Color3.fromRGB(246, 206, 172),
		Material = Enum.Material.SmoothPlastic,
		Shape = Enum.PartType.Ball,
		CanCollide = false,
		Parent = merchantStand,
	})
	createPart({
		Name = "MerchantHatBrim",
		Size = Vector3.new(0.22, 2.0, 2.0),
		CFrame = CFrame.new(stallPos + Vector3.new(0, 6.95, 1.8))
			* CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(15, 23, 42),
		Material = Enum.Material.Fabric,
		Shape = Enum.PartType.Cylinder,
		CanCollide = false,
		Parent = merchantStand,
	})
	createPart({
		Name = "MerchantHatTop",
		Size = Vector3.new(0.75, 1.5, 1.5),
		CFrame = CFrame.new(stallPos + Vector3.new(0, 7.35, 1.8))
			* CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(234, 179, 8),
		Material = Enum.Material.Fabric,
		Shape = Enum.PartType.Cylinder,
		CanCollide = false,
		Parent = merchantStand,
	})

	addWorldSign(
		merchantStand,
		"💰 MERCADOR DO PORTO",
		Color3.fromRGB(250, 204, 21),
		Vector2.new(9.5, 1.9),
		8.6,
		55
	)

	local sellPrompt = Instance.new("ProximityPrompt")
	sellPrompt.Name = "QuickSellPrompt"
	sellPrompt.ActionText = "Vender Relíquias"
	sellPrompt.ObjectText = "Mercador do Porto"
	sellPrompt.MaxActivationDistance = 10
	sellPrompt.HoldDuration = 0
	sellPrompt.Parent = merchantStand

	-- =========================================================================
	-- FORJA & BIGORNA ARCANA (+25, 4.1, 10) — Bigorna Esculpida + Braseiro!
	-- =========================================================================
	local anvilBasePos = Vector3.new(25, 4.1, 10)
	local anvilStand = createPart({
		Name = "EnchantAnvil",
		Size = Vector3.new(8.2, 1.0, 8.2),
		CFrame = CFrame.new(anvilBasePos + Vector3.new(0, 0.5, 0)),
		Color = Color3.fromRGB(71, 85, 105),
		Material = Enum.Material.Cobblestone,
		Parent = world,
	})
	-- Círculo rúnico lilás brilhante sobre o pedestal
	createPart({
		Name = "RunicRing",
		Size = Vector3.new(0.16, 7.2, 7.2),
		CFrame = CFrame.new(anvilBasePos + Vector3.new(0, 1.04, 0))
			* CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(168, 85, 247),
		Material = Enum.Material.Neon,
		Transparency = 0.25,
		Shape = Enum.PartType.Cylinder,
		CanCollide = false,
		Parent = anvilStand,
	})
	-- Bigorna esculpida em 3 peças reais (base larga + cintura + mesa + chifre!)
	createPart({
		Name = "AnvilFoot",
		Size = Vector3.new(4.4, 0.9, 2.8),
		CFrame = CFrame.new(anvilBasePos + Vector3.new(0, 1.45, 0)),
		Color = Color3.fromRGB(36, 44, 58),
		Material = Enum.Material.Metal,
		Parent = anvilStand,
	})
	createPart({
		Name = "AnvilWaist",
		Size = Vector3.new(2.4, 1.3, 1.7),
		CFrame = CFrame.new(anvilBasePos + Vector3.new(0, 2.5, 0)),
		Color = Color3.fromRGB(48, 58, 76),
		Material = Enum.Material.Metal,
		Parent = anvilStand,
	})
	createPart({
		Name = "AnvilFace",
		Size = Vector3.new(4.8, 1.15, 2.5),
		CFrame = CFrame.new(anvilBasePos + Vector3.new(-0.3, 3.6, 0)),
		Color = Color3.fromRGB(58, 70, 92),
		Material = Enum.Material.Metal,
		Parent = anvilStand,
	})
	createWedge({
		Name = "AnvilHorn",
		Size = Vector3.new(1.8, 1.1, 2.4),
		CFrame = CFrame.new(anvilBasePos + Vector3.new(3.2, 3.6, 0))
			* CFrame.Angles(0, math.rad(-90), math.rad(180)),
		Color = Color3.fromRGB(58, 70, 92),
		Material = Enum.Material.Metal,
		Parent = anvilStand,
	})
	-- Martelo Rúnico apoiado na bigorna
	createPart({
		Name = "HammerHandle",
		Size = Vector3.new(0.28, 2.4, 0.28),
		CFrame = CFrame.new(anvilBasePos + Vector3.new(-1.0, 4.4, 0.3))
			* CFrame.Angles(0, math.rad(18), math.rad(68)),
		Color = Color3.fromRGB(118, 74, 40),
		Material = Enum.Material.WoodPlanks,
		CanCollide = false,
		Parent = anvilStand,
	})
	createPart({
		Name = "HammerHead",
		Size = Vector3.new(0.9, 0.75, 1.4),
		CFrame = CFrame.new(anvilBasePos + Vector3.new(0.1, 4.75, 0.3))
			* CFrame.Angles(0, math.rad(18), math.rad(-12)),
		Color = Color3.fromRGB(192, 132, 252),
		Material = Enum.Material.Neon,
		CanCollide = false,
		Parent = anvilStand,
	})
	-- Braseiro Arcano lateral com cristais + partículas místicas subindo
	local brazier = createPart({
		Name = "ArcaneBrazier",
		Size = Vector3.new(2.2, 2.2, 2.2),
		CFrame = CFrame.new(anvilBasePos + Vector3.new(-4.8, 1.4, 2.6)),
		Color = Color3.fromRGB(30, 41, 59),
		Material = Enum.Material.Metal,
		Parent = anvilStand,
	})
	local arcaneFlame = createPart({
		Name = "ArcaneCrystalFlame",
		Size = Vector3.new(1.4, 2.0, 1.4),
		CFrame = CFrame.new(anvilBasePos + Vector3.new(-4.8, 3.0, 2.6))
			* CFrame.Angles(math.rad(12), math.rad(25), 0),
		Color = Color3.fromRGB(192, 132, 252),
		Material = Enum.Material.Neon,
		CanCollide = false,
		Parent = brazier,
	})
	local anvilLight = Instance.new("PointLight")
	anvilLight.Color = Color3.fromRGB(192, 132, 252)
	anvilLight.Range = 20
	anvilLight.Brightness = 1.15
	anvilLight.Parent = arcaneFlame

	local arcaneSparks = Instance.new("ParticleEmitter")
	arcaneSparks.Color =
		ColorSequence.new(Color3.fromRGB(192, 132, 252), Color3.fromRGB(56, 189, 248))
	arcaneSparks.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.35),
		NumberSequenceKeypoint.new(1, 0),
	})
	arcaneSparks.Lifetime = NumberRange.new(1.0, 1.8)
	arcaneSparks.Speed = NumberRange.new(2, 4.5)
	arcaneSparks.Rate = 10
	arcaneSparks.Parent = arcaneFlame

	addWorldSign(
		anvilStand,
		"✨ BIGORNA DE ENCANTAMENTO",
		Color3.fromRGB(192, 132, 252),
		Vector2.new(10.5, 1.9),
		6.8,
		55
	)
	local enchantPrompt = Instance.new("ProximityPrompt")
	enchantPrompt.Name = "QuickEnchantPrompt"
	enchantPrompt.ActionText = `Encantar Sonda ({RodsConfig.EnchantRollCost} Moedas)`
	enchantPrompt.ObjectText = "Forja Arcana"
	enchantPrompt.MaxActivationDistance = 12
	enchantPrompt.HoldDuration = 0.2
	enchantPrompt.Parent = anvilStand

	-- =========================================================================
	-- PLACA 3D NÁUTICA "NEXT UPDATE! Notify Here!" (Retenção D7/D30 + SurfaceGui)
	-- =========================================================================
	local boardCF = CFrame.new(20, 4.1, 18) * CFrame.Angles(0, math.rad(-32), 0)
	for _, bx in ipairs({ -4.5, 4.5 }) do
		createPart({
			Name = "UpdateBoardPost",
			Size = Vector3.new(0.75, 7.8, 0.75),
			CFrame = boardCF * CFrame.new(bx, 3.9, 0),
			Color = Color3.fromRGB(78, 48, 26),
			Material = Enum.Material.WoodPlanks,
			Parent = b1,
		})
	end
	local updateBoard = createPart({
		Name = "UpdateNotifyBoard",
		Size = Vector3.new(9.6, 5.2, 0.7),
		CFrame = boardCF * CFrame.new(0, 5.6, 0),
		Color = Color3.fromRGB(58, 38, 24),
		Material = Enum.Material.WoodPlanks,
		Parent = world,
	})
	createPart({
		Name = "UpdateBoardBrassFrame",
		Size = Vector3.new(10.1, 5.7, 0.45),
		CFrame = boardCF * CFrame.new(0, 5.6, 0.04),
		Color = Color3.fromRGB(224, 178, 84),
		Material = Enum.Material.Metal,
		CanCollide = false,
		Parent = updateBoard,
	})
	-- Pintura frontal diretamente na placa de madeira via SurfaceGui (legível de longe e de perto!)
	for _, face in ipairs({ Enum.NormalId.Front, Enum.NormalId.Back }) do
		local sGui = Instance.new("SurfaceGui")
		sGui.Name = `BoardFace_{face.Name}`
		sGui.Face = face
		sGui.CanvasSize = Vector2.new(640, 340)
		sGui.LightInfluence = 0.25
		sGui.Parent = updateBoard

		local bg = Instance.new("Frame")
		bg.Size = UDim2.fromScale(1, 1)
		bg.BackgroundColor3 = Color3.fromRGB(21, 52, 62)
		bg.BorderSizePixel = 0
		bg.Parent = sGui

		local headline = Instance.new("TextLabel")
		headline.Size = UDim2.new(1, -40, 0, 96)
		headline.Position = UDim2.fromOffset(20, 26)
		headline.BackgroundTransparency = 1
		headline.Font = Enum.Font.FredokaOne
		headline.TextScaled = true
		headline.TextColor3 = Color3.fromRGB(253, 224, 71)
		headline.Text = "🔔 PRÓXIMO UPDATE!"
		headline.Parent = bg
		local hStroke = Instance.new("UIStroke")
		hStroke.Color = Color3.fromRGB(20, 12, 8)
		hStroke.Thickness = 5
		hStroke.Parent = headline

		local subLbl = Instance.new("TextLabel")
		subLbl.Size = UDim2.new(1, -48, 0, 108)
		subLbl.Position = UDim2.fromOffset(24, 126)
		subLbl.BackgroundTransparency = 1
		subLbl.Font = Enum.Font.GothamBold
		subLbl.TextWrapped = true
		subLbl.TextScaled = true
		subLbl.TextColor3 = Color3.fromRGB(255, 249, 236)
		subLbl.Text = "Novos Mares, Barcos Épicos\ne Relíquias Secretas toda semana!"
		subLbl.Parent = bg

		local ctaPill = Instance.new("TextLabel")
		ctaPill.Size = UDim2.new(0.76, 0, 0, 66)
		ctaPill.Position = UDim2.new(0.12, 0, 1, -86)
		ctaPill.BackgroundColor3 = Color3.fromRGB(21, 128, 61)
		ctaPill.Font = Enum.Font.FredokaOne
		ctaPill.TextScaled = true
		ctaPill.TextColor3 = Color3.fromRGB(255, 249, 236)
		ctaPill.Text = "Aproxime-se [E] · ATIVAR AVISO"
		ctaPill.Parent = bg
		local cCorner = Instance.new("UICorner")
		cCorner.CornerRadius = UDim.new(0, 18)
		cCorner.Parent = ctaPill
	end
	local notifyPrompt = Instance.new("ProximityPrompt")
	notifyPrompt.Name = "NotifyUpdatePrompt"
	notifyPrompt.ObjectText = "Atualização Semanal"
	notifyPrompt.ActionText = "🔔 Ativar Notificação do Roblox"
	notifyPrompt.MaxActivationDistance = 12
	notifyPrompt.HoldDuration = 0
	notifyPrompt.Parent = updateBoard

	-- =========================================================================
	-- MARINA LESTE EXCLUSIVA DAS GALERIAS (Pórtico Iluminado + Postes + Balsas!)
	-- =========================================================================
	createPart({
		Name = "MarinaBoardwalk",
		Size = Vector3.new(168, 2.0, 10),
		CFrame = CFrame.new(122, 3.0, 18),
		Color = Color3.fromRGB(132, 88, 52),
		Material = Enum.Material.WoodPlanks,
		Parent = b1,
	})

	-- Pórtico de entrada autoexplicativo da Marina das Galerias (X = 44, Z = 13..23)
	for _, az in ipairs({ 13, 23 }) do
		createPart({
			Name = "MarinaArchPost",
			Size = Vector3.new(1.2, 12.5, 1.2),
			CFrame = CFrame.new(44, 9.8, az),
			Color = Color3.fromRGB(92, 58, 34),
			Material = Enum.Material.WoodPlanks,
			Parent = b1,
		})
	end
	local archBeam = createPart({
		Name = "MarinaArchBeam",
		Size = Vector3.new(1.5, 1.6, 13.0),
		CFrame = CFrame.new(44, 15.8, 18),
		Color = Color3.fromRGB(92, 58, 34),
		Material = Enum.Material.WoodPlanks,
		Parent = b1,
	})
	addWorldSign(
		archBeam,
		"🏛️ MARINA DAS GALERIAS\nExponha Relíquias · Ganhe 💰 Passivos!",
		Color3.fromRGB(125, 211, 252),
		Vector2.new(14, 3.2),
		3.0,
		85
	)

	-- Postes de luz quente ao longo da passarela da Marina (bonito de dia e de noite!)
	for _, mx in ipairs({ 60, 90, 120, 150, 180 }) do
		createPart({
			Name = `MarinaLampPost_{mx}`,
			Size = Vector3.new(0.55, 7.6, 0.55),
			CFrame = CFrame.new(mx, 7.8, 13.6),
			Color = Color3.fromRGB(38, 48, 64),
			Material = Enum.Material.Metal,
			Parent = b1,
		})
		local mBulb = createPart({
			Name = `MarinaLampBulb_{mx}`,
			Size = Vector3.new(0.95, 1.1, 0.95),
			CFrame = CFrame.new(mx, 11.8, 13.6),
			Color = Color3.fromRGB(255, 222, 150),
			Material = Enum.Material.Glass,
			CanCollide = false,
			Parent = b1,
		})
		local mLight = Instance.new("PointLight")
		mLight.Color = Color3.fromRGB(255, 214, 140)
		mLight.Range = 22
		mLight.Brightness = 0.85
		mLight.Parent = mBulb
	end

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
	-- BIOMA 2: LAGOON DE CORAL & RUÍNAS DE ATLANTE (Mar aberto 680 studs — 100% por BARCO!)
	-- =========================================================================
	local b2 = Instance.new("Folder")
	b2.Name = "Biome2_CoralLagoon"
	b2.Parent = world

	buildCanyonGate(gatesFolder, world, ZonesConfig.ById.CoralReef)

	-- Ilhas amplas e imersivas espalhadas pelo grande Lagoon de Coral (sem pontes entre elas!)
	terrain:FillCylinder(CFrame.new(118, 0, -425), 10, 74, Enum.Material.Sand)
	terrain:FillCylinder(CFrame.new(118, 3.2, -425), 7, 56, Enum.Material.LeafyGrass)
	terrain:FillCylinder(CFrame.new(-138, 0, -350), 10, 66, Enum.Material.Sand)
	terrain:FillCylinder(CFrame.new(-160, 0, -535), 9, 58, Enum.Material.Sand)
	terrain:FillCylinder(CFrame.new(120, 0, -585), 9, 52, Enum.Material.Sand)

	-- Pequenos píeres de atracação nas ilhas do Bioma 2 para estacionar o barco
	createPart({
		Name = "CoralEastBoatDock",
		Size = Vector3.new(24, 1.8, 10),
		CFrame = CFrame.new(44, 2.2, -425),
		Color = Color3.fromRGB(138, 94, 56),
		Material = Enum.Material.WoodPlanks,
		Parent = b2,
	})
	createPart({
		Name = "CoralWestBoatDock",
		Size = Vector3.new(24, 1.8, 10),
		CFrame = CFrame.new(-74, 2.2, -350),
		Color = Color3.fromRGB(138, 94, 56),
		Material = Enum.Material.WoodPlanks,
		Parent = b2,
	})

	-- Rotunda Clássica de Atlante (pódio escalonado ACIMA da grama -> ZERO clipping + colunas foscas com base e capitel!)
	local stoneWarm = Color3.fromRGB(204, 194, 174)
	local stoneTrim = Color3.fromRGB(168, 158, 140)
	createPart({
		Name = "RotundaStep1",
		Size = Vector3.new(2.2, 42, 42),
		CFrame = CFrame.new(98, 6.2, -425) * CFrame.Angles(0, 0, math.rad(90)),
		Color = stoneTrim,
		Material = Enum.Material.Limestone,
		Shape = Enum.PartType.Cylinder,
		Parent = b2,
	})
	createPart({
		Name = "RotundaFloor",
		Size = Vector3.new(1.8, 36, 36),
		CFrame = CFrame.new(98, 7.6, -425) * CFrame.Angles(0, 0, math.rad(90)),
		Color = stoneWarm,
		Material = Enum.Material.Limestone,
		Shape = Enum.PartType.Cylinder,
		Parent = b2,
	})
	createPart({
		Name = "RotundaCenterAltar",
		Size = Vector3.new(1.2, 10, 10),
		CFrame = CFrame.new(98, 8.6, -425) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(132, 156, 158),
		Material = Enum.Material.Slate,
		Shape = Enum.PartType.Cylinder,
		Parent = b2,
	})
	for col = 1, 8 do
		local ang = math.rad(col * 45)
		local cx = 98 + math.cos(ang) * 14.8
		local cz = -425 + math.sin(ang) * 14.8
		local h = if col % 3 == 0 then 9.5 else 16.5 -- Colunas quebradas orgânicas
		-- Base quadrada clássica
		createPart({
			Name = `AtlantisColBase_{col}`,
			Size = Vector3.new(3.8, 1.4, 3.8),
			CFrame = CFrame.new(cx, 8.7, cz),
			Color = stoneTrim,
			Material = Enum.Material.Limestone,
			Parent = b2,
		})
		-- Fuste de calcário fosco (nunca branco neon!)
		createPart({
			Name = `AtlantisColumn_{col}`,
			Size = Vector3.new(h, 2.7, 2.7),
			CFrame = CFrame.new(cx, 9.4 + h * 0.5, cz) * CFrame.Angles(0, 0, math.rad(90)),
			Color = stoneWarm,
			Material = Enum.Material.Limestone,
			Shape = Enum.PartType.Cylinder,
			Parent = b2,
		})
		-- Capitel dórico no topo das colunas íntegras
		if col % 3 ~= 0 then
			createPart({
				Name = `AtlantisColCap_{col}`,
				Size = Vector3.new(3.9, 1.2, 3.9),
				CFrame = CFrame.new(cx, 9.4 + h + 0.5, cz),
				Color = stoneTrim,
				Material = Enum.Material.Limestone,
				Parent = b2,
			})
		end
	end
	-- Caixotes náufragos na ilha sudeste (para abrigar o Segredo S07 Diário do Mergulhador em terra firme!)
	createPart({
		Name = "DiverShipwreckCrate",
		Size = Vector3.new(3.6, 2.4, 3.2),
		CFrame = CFrame.new(98, 5.4, -580) * CFrame.Angles(0, math.rad(22), 0),
		Color = Color3.fromRGB(118, 76, 44),
		Material = Enum.Material.WoodPlanks,
		Parent = b2,
	})
	createPart({
		Name = "DiverFallenPillar",
		Size = Vector3.new(10.5, 2.4, 2.4),
		CFrame = CFrame.new(104, 5.1, -584) * CFrame.Angles(0, math.rad(-32), math.rad(8)),
		Color = stoneWarm,
		Material = Enum.Material.Limestone,
		Shape = Enum.PartType.Cylinder,
		Parent = b2,
	})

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

	-- 4 Arcos Rochosos com Drusas Cristalinas + Teto Parcial de Caverna com Claraboias Naturais!
	buildCoralArch(b2, Vector3.new(-75, 2, -350), 22, Color3.fromRGB(45, 212, 191), 76)
	buildCoralArch(b2, Vector3.new(55, 2, -370), -28, Color3.fromRGB(56, 189, 248), 82)
	buildCoralArch(b2, Vector3.new(-45, 2, -495), -15, Color3.fromRGB(167, 139, 250), 86)
	buildCoralArch(b2, Vector3.new(35, 2, -545), 32, Color3.fromRGB(45, 212, 191), 74)

	-- Abóbada de Caverna Marítima sobre o Bioma 2 com 3 amplas claraboias centrais (mais escuro e misterioso!)
	for _, roofZ in ipairs({ -280, -430, -575 }) do
		for _, side in ipairs({ -1, 1 }) do
			createPart({
				Name = `CrystalCavernCeiling_{roofZ}_{side}`,
				Size = Vector3.new(260, 16, 138),
				CFrame = CFrame.new(side * 168, 76, roofZ)
					* CFrame.Angles(0, 0, math.rad(side * -8)),
				Color = Color3.fromRGB(32, 42, 50),
				Material = Enum.Material.Slate,
				CanCollide = false,
				Parent = b2,
			})
		end
	end
	-- Cristais pendurados nas bordas da caverna (brilho elegante com parcimônia!)
	for cIdx, cPos in ipairs({
		Vector3.new(-120, 62, -310),
		Vector3.new(115, 60, -340),
		Vector3.new(-110, 62, -470),
		Vector3.new(122, 60, -510),
	}) do
		local stalactite = createPart({
			Name = `CavernCrystalDrop_{cIdx}`,
			Size = Vector3.new(3.6, 14, 3.6),
			CFrame = CFrame.new(cPos) * CFrame.Angles(math.rad(8), math.rad(cIdx * 35), 0),
			Color = if cIdx % 2 == 0
				then Color3.fromRGB(45, 212, 191)
				else Color3.fromRGB(167, 139, 250),
			Material = Enum.Material.Glass,
			Transparency = 0.22,
			CanCollide = false,
			Parent = b2,
		})
		local pL = Instance.new("PointLight")
		pL.Color = stalactite.Color
		pL.Range = 42
		pL.Brightness = 0.85
		pL.Parent = stalactite
	end

	-- =========================================================================
	-- BIOMA 3: CALDEIRA DE OBSIDIANA & FORJAS TERMAIS (Mar aberto 680 studs — 100% por BARCO!)
	-- =========================================================================
	local b3 = Instance.new("Folder")
	b3.Name = "Biome3_VolcanicCaldera"
	b3.Parent = world

	buildCanyonGate(gatesFolder, world, ZonesConfig.ById.VolcanicCaldera)

	-- Grandes Ilhas Vulcânicas de Basalto com píeres de atracação (sem pontes ligando!)
	terrain:FillCylinder(CFrame.new(-140, 1, -870), 12, 76, Enum.Material.Basalt)
	terrain:FillCylinder(CFrame.new(155, 1, -830), 11, 64, Enum.Material.Basalt)
	terrain:FillCylinder(CFrame.new(110, 0, -1010), 9, 54, Enum.Material.Basalt)

	createPart({
		Name = "ForgeBoatDock",
		Size = Vector3.new(26, 2.0, 12),
		CFrame = CFrame.new(-64, 2.2, -870),
		Color = Color3.fromRGB(51, 65, 85),
		Material = Enum.Material.DiamondPlate,
		Parent = b3,
	})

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

	-- 6 Fontes Termais de Vapor espalhadas pelo mar quente da Caldeira (clima de fonte termal!)
	for vIdx, ventPos in ipairs({
		Vector3.new(-55, 0.3, -760),
		Vector3.new(52, 0.3, -790),
		Vector3.new(-28, 0.3, -860),
		Vector3.new(64, 0.3, -910),
		Vector3.new(-48, 0.3, -965),
		Vector3.new(24, 0.3, -1010),
	}) do
		local vent = createPart({
			Name = `ThermalSteamVent_{vIdx}`,
			Size = Vector3.new(16, 1, 16),
			CFrame = CFrame.new(ventPos),
			Color = Color3.fromRGB(255, 255, 255),
			Transparency = 1,
			CanCollide = false,
			Parent = b3,
		})
		local steam = Instance.new("ParticleEmitter")
		steam.Color =
			ColorSequence.new(Color3.fromRGB(246, 236, 224), Color3.fromRGB(254, 215, 170))
		steam.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 4.5),
			NumberSequenceKeypoint.new(1, 12.0),
		})
		steam.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.72),
			NumberSequenceKeypoint.new(0.5, 0.80),
			NumberSequenceKeypoint.new(1, 1),
		})
		steam.Lifetime = NumberRange.new(3.2, 5.2)
		steam.Speed = NumberRange.new(2.2, 4.2)
		steam.SpreadAngle = Vector2.new(22, 22)
		steam.Rate = 4 -- Enxuto p/ manter 60fps no celular!
		steam.Parent = vent
	end

	-- =========================================================================
	-- BIOMA 4: TRINCHEIRA ABISSAL & TEMPLO DO ECLIPSE (Mar aberto 680 studs — 100% por BARCO!)
	-- =========================================================================
	local b4 = Instance.new("Folder")
	b4.Name = "Biome4_AbyssalTrench"
	b4.Parent = world

	buildCanyonGate(gatesFolder, world, ZonesConfig.ById.AbyssalTrench)

	-- Grandes Ilhas Bioluminescentes Leste & Oeste (sem pontes entre elas!)
	terrain:FillCylinder(CFrame.new(165, 1, -1310), 10, 68, Enum.Material.Slate)
	terrain:FillCylinder(CFrame.new(-165, 1, -1310), 10, 64, Enum.Material.Slate)
	buildBiolumTree(b4, Vector3.new(150, 5.5, -1310), Color3.fromRGB(56, 189, 248))
	buildBiolumTree(b4, Vector3.new(178, 5.5, -1332), Color3.fromRGB(168, 85, 247))
	buildBiolumTree(b4, Vector3.new(-155, 5.5, -1310), Color3.fromRGB(168, 85, 247))

	-- =========================================================================
	-- TEMPLO GÓTICO MONUMENTAL DO ECLIPSE (Print 4 REFEITO: Ilha, Cais, 3 Platôs, Arcos Ogivais & Lanternas!)
	-- =========================================================================
	terrain:FillCylinder(CFrame.new(0, -1, -1482), 10, 92, Enum.Material.Slate)
	-- Píer de atracação integrado ao Templo
	createPart({
		Name = "EclipseTempleDock",
		Size = Vector3.new(22, 2.0, 26),
		CFrame = CFrame.new(0, 2.4, -1418),
		Color = Color3.fromRGB(48, 42, 68),
		Material = Enum.Material.Slate,
		Parent = b4,
	})
	-- 3 Terraços escalonados em mármore escuro + escadaria central monumental
	createPart({
		Name = "TempleTerrace1",
		Size = Vector3.new(142, 4.2, 72),
		CFrame = CFrame.new(0, 4.4, -1478),
		Color = Color3.fromRGB(30, 27, 50),
		Material = Enum.Material.Slate,
		Parent = b4,
	})
	createPart({
		Name = "TempleTerrace2",
		Size = Vector3.new(112, 3.6, 54),
		CFrame = CFrame.new(0, 7.6, -1486),
		Color = Color3.fromRGB(38, 34, 62),
		Material = Enum.Material.Marble,
		Parent = b4,
	})
	createPart({
		Name = "TempleTerrace3Altar",
		Size = Vector3.new(54, 3.0, 34),
		CFrame = CFrame.new(0, 10.6, -1494),
		Color = Color3.fromRGB(46, 40, 76),
		Material = Enum.Material.Marble,
		Parent = b4,
	})
	for st = 1, 4 do
		createPart({
			Name = `EclipseStair_{st}`,
			Size = Vector3.new(24, 1.4, 4.0),
			CFrame = CFrame.new(0, 3.5 + st * 1.6, -1434 - st * 4.2),
			Color = Color3.fromRGB(64, 58, 92),
			Material = Enum.Material.Marble,
			Parent = b4,
		})
	end
	-- Colunata Gótica esculpida (pedestal + fuste + capitel + arcos ogivais + lanternas pendentes!)
	for _, sideX in ipairs({ -48, -24, 24, 48 }) do
		for _, pz in ipairs({ -1466, -1498 }) do
			local baseY = if pz == -1466 then 6.5 else 9.5
			createPart({
				Name = "GothicPedestal",
				Size = Vector3.new(7.4, 2.6, 7.4),
				CFrame = CFrame.new(sideX, baseY + 1.3, pz),
				Color = Color3.fromRGB(52, 46, 82),
				Material = Enum.Material.Slate,
				Parent = b4,
			})
			createPart({
				Name = "GothicPillar",
				Size = Vector3.new(4.8, 32, 4.8),
				CFrame = CFrame.new(sideX, baseY + 18.5, pz),
				Color = Color3.fromRGB(36, 32, 62),
				Material = Enum.Material.Marble,
				Parent = b4,
			})
			createPart({
				Name = "GothicCapital",
				Size = Vector3.new(7.2, 2.2, 7.2),
				CFrame = CFrame.new(sideX, baseY + 35.0, pz),
				Color = Color3.fromRGB(68, 60, 104),
				Material = Enum.Material.Marble,
				Parent = b4,
			})
		end
		-- Viga superior conectando frente e fundo
		createPart({
			Name = "GothicArchBeam",
			Size = Vector3.new(4.2, 3.8, 36),
			CFrame = CFrame.new(sideX, 44.5, -1482),
			Color = Color3.fromRGB(46, 40, 74),
			Material = Enum.Material.Slate,
			Parent = b4,
		})
		-- Lanterna gótica de ferro com fogo violeta suave (não bolinha rosa crua!)
		createPart({
			Name = "LanternFrame",
			Size = Vector3.new(2.2, 3.8, 2.2),
			CFrame = CFrame.new(sideX, 16.5, -1462),
			Color = Color3.fromRGB(24, 22, 32),
			Material = Enum.Material.Metal,
			Parent = b4,
		})
		local flame = createPart({
			Name = "EclipseBrazier",
			Size = Vector3.new(1.5, 2.4, 1.5),
			CFrame = CFrame.new(sideX, 16.5, -1462),
			Color = Color3.fromRGB(168, 85, 247),
			Material = Enum.Material.Neon,
			CanCollide = false,
			Parent = b4,
		})
		local pLight = Instance.new("PointLight")
		pLight.Color = Color3.fromRGB(168, 85, 247)
		pLight.Range = 36
		pLight.Brightness = 1.5
		pLight.Parent = flame
	end
	-- Grande Arco Ogival Gótico central sobre o Altar do Eclipse!
	for _, angSide in ipairs({ -1, 1 }) do
		createPart({
			Name = `EclipsePointedArch_{angSide}`,
			Size = Vector3.new(28, 4.2, 5.2),
			CFrame = CFrame.new(angSide * 11, 52, -1498)
				* CFrame.Angles(0, 0, math.rad(angSide * -34)),
			Color = Color3.fromRGB(58, 50, 92),
			Material = Enum.Material.Marble,
			Parent = b4,
		})
	end
	-- Monólito Central do Eclipse no topo do altar
	createPart({
		Name = "EclipseAltarRing",
		Size = Vector3.new(1.4, 14, 14),
		CFrame = CFrame.new(0, 12.3, -1494) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(168, 85, 247),
		Material = Enum.Material.Glass,
		Transparency = 0.25,
		Shape = Enum.PartType.Cylinder,
		Parent = b4,
	})

	-- =========================================================================
	-- BIOMA 5 (SECRETO): SANTUÁRIO ASTRAL / CAVERNA ESTELAR (Z: -1560 até -1960)
	-- =========================================================================
	local b5 = Instance.new("Folder")
	b5.Name = "Biome5_AstralSanctuary"
	b5.Parent = world

	buildCanyonGate(gatesFolder, world, ZonesConfig.ById.AstralSanctuary)

	-- Domo Subterrâneo Fechado (Teto Estrelado Amplo + Parede Final Sul)
	createPart({
		Name = "SanctuaryVaultCeiling",
		Size = Vector3.new(740, 14, 440),
		CFrame = CFrame.new(0, 92, -1760),
		Color = Color3.fromRGB(12, 10, 28),
		Material = Enum.Material.Slate,
		Parent = b5,
	})
	createPart({
		Name = "SanctuarySouthWall",
		Size = Vector3.new(740, 115, 24),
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

	-- Observatório Astral Escalonado do Arquiteto (-1905 -> Segredo S15!)
	createPart({
		Name = "ArchitectBaseStep",
		Size = Vector3.new(4.2, 68, 68),
		CFrame = CFrame.new(0, 3.0, -1905) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(28, 22, 54),
		Material = Enum.Material.Marble,
		Shape = Enum.PartType.Cylinder,
		Parent = b5,
	})
	createPart({
		Name = "ArchitectThronePlatform",
		Size = Vector3.new(3.6, 52, 52),
		CFrame = CFrame.new(0, 6.2, -1905) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(38, 30, 72),
		Material = Enum.Material.Marble,
		Shape = Enum.PartType.Cylinder,
		Parent = b5,
	})
	createPart({
		Name = "ArchitectGoldRing",
		Size = Vector3.new(0.4, 34, 34),
		CFrame = CFrame.new(0, 8.2, -1905) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(234, 184, 62),
		Material = Enum.Material.Metal,
		Shape = Enum.PartType.Cylinder,
		CanCollide = false,
		Parent = b5,
	})
	for ap = 1, 6 do
		local ang = math.rad(ap * 60)
		createPart({
			Name = `AstralObservatoryPillar_{ap}`,
			Size = Vector3.new(22, 2.8, 2.8),
			CFrame = CFrame.new(math.cos(ang) * 21, 18, -1905 + math.sin(ang) * 21)
				* CFrame.Angles(0, 0, math.rad(90)),
			Color = Color3.fromRGB(234, 184, 62),
			Material = Enum.Material.Metal,
			Shape = Enum.PartType.Cylinder,
			Parent = b5,
		})
	end

	-- =========================================================================
	-- OS 15 SEGREDOS TEMÁTICOS ESCULPIDOS (Com Raycast de Solo + Segredo de Verdade!)
	-- Sem esferas neon genéricas e sem placas gigantes entregando a posição de longe!
	-- =========================================================================
	local groundRayParams = RaycastParams.new()
	groundRayParams.FilterType = Enum.RaycastFilterType.Exclude
	groundRayParams.FilterDescendantsInstances = { secretsFolder }
	groundRayParams.IgnoreWater = true

	for _, secret in ipairs(ExplorationConfig.Secrets) do
		local col = Color3.fromHex(secret.ColorHex)
		local node = Instance.new("Model")
		node.Name = `Secret_{secret.Id}`
		node.Parent = secretsFolder

		-- Snap automático ao solo firme via Raycast (impossível flutuar fora de uma ilha!)
		local hit = workspace:Raycast(
			Vector3.new(secret.Position.X, secret.Position.Y + 26, secret.Position.Z),
			Vector3.new(0, -64, 0),
			groundRayParams
		)
		local basePos = if hit then hit.Position else secret.Position

		-- Base discreta natural (ancora o ProximityPrompt em contato real com o terreno)
		local plinth = createPart({
			Name = "Plinth",
			Size = Vector3.new(2.2, 0.45, 2.2),
			CFrame = CFrame.new(basePos + Vector3.new(0, 0.22, 0)),
			Color = Color3.fromRGB(72, 64, 56),
			Material = Enum.Material.Rock,
			CanCollide = false,
			Transparency = 0.85,
			Parent = node,
		})

		local visualRoot: BasePart
		local kind = secret.PropKind
		if kind == "Book" then
			-- Diário / Códice de couro aberto com páginas creme e fita dourada!
			local coverL = createPart({
				Name = "ArtifactVisual",
				Size = Vector3.new(1.5, 0.16, 1.9),
				CFrame = CFrame.new(basePos + Vector3.new(-0.55, 0.55, 0))
					* CFrame.Angles(0, math.rad(18), math.rad(16)),
				Color = Color3.fromRGB(96, 48, 28),
				Material = Enum.Material.Leather,
				CanCollide = false,
				Parent = node,
			})
			createPart({
				Name = "BookCoverR",
				Size = Vector3.new(1.5, 0.16, 1.9),
				CFrame = CFrame.new(basePos + Vector3.new(0.55, 0.55, 0))
					* CFrame.Angles(0, math.rad(18), math.rad(-16)),
				Color = Color3.fromRGB(96, 48, 28),
				Material = Enum.Material.Leather,
				CanCollide = false,
				Parent = node,
			})
			createPart({
				Name = "BookPages",
				Size = Vector3.new(2.1, 0.22, 1.72),
				CFrame = CFrame.new(basePos + Vector3.new(0, 0.64, 0))
					* CFrame.Angles(0, math.rad(18), 0),
				Color = Color3.fromRGB(246, 236, 210),
				Material = Enum.Material.Sandstone,
				CanCollide = false,
				Parent = node,
			})
			createPart({
				Name = "BookSeal",
				Size = Vector3.new(0.28, 0.26, 0.85),
				CFrame = CFrame.new(basePos + Vector3.new(0, 0.68, 0.35))
					* CFrame.Angles(0, math.rad(18), 0),
				Color = col,
				Material = Enum.Material.Neon,
				CanCollide = false,
				Parent = node,
			})
			visualRoot = coverL
		elseif kind == "Seashell" then
			-- Concha espiralada perolada escondida entre 2 pedras costeiras!
			for r = 1, 3 do
				local ang = math.rad(r * 115)
				createPart({
					Name = `ShellRock_{r}`,
					Size = Vector3.new(2.2, 1.4, 2.0),
					CFrame = CFrame.new(
						basePos + Vector3.new(math.cos(ang) * 1.4, 0.5, math.sin(ang) * 1.4)
					),
					Color = Color3.fromRGB(128, 122, 112),
					Material = Enum.Material.Rock,
					CanCollide = false,
					Parent = node,
				})
			end
			visualRoot = createPart({
				Name = "ArtifactVisual",
				Size = Vector3.new(1.5, 1.0, 1.8),
				CFrame = CFrame.new(basePos + Vector3.new(0, 0.65, 0))
					* CFrame.Angles(math.rad(-12), math.rad(35), 0),
				Color = Color3.fromRGB(238, 224, 206),
				Material = Enum.Material.Marble,
				Shape = Enum.PartType.Ball,
				CanCollide = false,
				Parent = node,
			})
			createPart({
				Name = "ShellSpiral",
				Size = Vector3.new(0.95, 0.8, 1.25),
				CFrame = CFrame.new(basePos + Vector3.new(0.35, 0.82, 0.25))
					* CFrame.Angles(0, math.rad(45), math.rad(25)),
				Color = col,
				Material = Enum.Material.Glass,
				Shape = Enum.PartType.Ball,
				CanCollide = false,
				Parent = node,
			})
		elseif kind == "PearlClam" then
			-- Ostra gigante aberta com Pérola de Atlante cintilante!
			createPart({
				Name = "ClamBottom",
				Size = Vector3.new(2.8, 0.55, 2.6),
				CFrame = CFrame.new(basePos + Vector3.new(0, 0.38, 0)),
				Color = Color3.fromRGB(186, 178, 168),
				Material = Enum.Material.Limestone,
				CanCollide = false,
				Parent = node,
			})
			createPart({
				Name = "ClamLid",
				Size = Vector3.new(2.7, 0.45, 2.4),
				CFrame = CFrame.new(basePos + Vector3.new(0, 1.45, -1.1))
					* CFrame.Angles(math.rad(-58), 0, 0),
				Color = Color3.fromRGB(168, 162, 154),
				Material = Enum.Material.Limestone,
				CanCollide = false,
				Parent = node,
			})
			visualRoot = createPart({
				Name = "ArtifactVisual",
				Size = Vector3.new(1.35, 1.35, 1.35),
				CFrame = CFrame.new(basePos + Vector3.new(0, 1.05, 0.1)),
				Color = col,
				Material = Enum.Material.Glass,
				Shape = Enum.PartType.Ball,
				CanCollide = false,
				Parent = node,
			})
		elseif kind == "Telescope" then
			-- Luneta náutica de latão sobre tripé de madeira
			visualRoot = createPart({
				Name = "ArtifactVisual",
				Size = Vector3.new(2.6, 0.55, 0.55),
				CFrame = CFrame.new(basePos + Vector3.new(0, 1.85, 0))
					* CFrame.Angles(0, math.rad(45), math.rad(14)),
				Color = Color3.fromRGB(218, 172, 68),
				Material = Enum.Material.Metal,
				Shape = Enum.PartType.Cylinder,
				CanCollide = false,
				Parent = node,
			})
			createPart({
				Name = "TelescopeStand",
				Size = Vector3.new(0.28, 1.75, 0.28),
				CFrame = CFrame.new(basePos + Vector3.new(0, 0.9, 0)),
				Color = Color3.fromRGB(88, 56, 32),
				Material = Enum.Material.Wood,
				CanCollide = false,
				Parent = node,
			})
		elseif kind == "Crystal" or kind == "Heart" then
			-- Drusa de cristais facetados (brilho suave e elegante)
			visualRoot = createPart({
				Name = "ArtifactVisual",
				Size = Vector3.new(0.9, 2.3, 0.9),
				CFrame = CFrame.new(basePos + Vector3.new(0, 1.15, 0))
					* CFrame.Angles(math.rad(10), math.rad(25), math.rad(-8)),
				Color = col,
				Material = Enum.Material.Glass,
				CanCollide = false,
				Parent = node,
			})
			for side = -1, 1, 2 do
				createPart({
					Name = "CrystalShard",
					Size = Vector3.new(0.6, 1.5, 0.6),
					CFrame = CFrame.new(basePos + Vector3.new(side * 0.65, 0.75, side * 0.25))
						* CFrame.Angles(math.rad(-18), 0, math.rad(side * 28)),
					Color = col,
					Material = Enum.Material.Neon,
					Transparency = 0.22,
					CanCollide = false,
					Parent = node,
				})
			end
		elseif kind == "Brazier" then
			-- Braseiro de ferro forjado com brasas vivas
			createPart({
				Name = "BrazierBowl",
				Size = Vector3.new(1.0, 2.4, 2.4),
				CFrame = CFrame.new(basePos + Vector3.new(0, 0.95, 0))
					* CFrame.Angles(0, 0, math.rad(90)),
				Color = Color3.fromRGB(36, 38, 44),
				Material = Enum.Material.Metal,
				Shape = Enum.PartType.Cylinder,
				CanCollide = false,
				Parent = node,
			})
			visualRoot = createPart({
				Name = "ArtifactVisual",
				Size = Vector3.new(1.5, 0.85, 1.5),
				CFrame = CFrame.new(basePos + Vector3.new(0, 1.45, 0)),
				Color = col,
				Material = Enum.Material.CrackedLava,
				Shape = Enum.PartType.Ball,
				CanCollide = false,
				Parent = node,
			})
		elseif kind == "Coin" or kind == "Astrolabe" then
			-- Medalhão / Astrolábio antigo em latão
			visualRoot = createPart({
				Name = "ArtifactVisual",
				Size = Vector3.new(0.28, 1.9, 1.9),
				CFrame = CFrame.new(basePos + Vector3.new(0, 1.15, 0))
					* CFrame.Angles(0, math.rad(35), math.rad(15)),
				Color = Color3.fromRGB(234, 184, 62),
				Material = Enum.Material.Metal,
				Shape = Enum.PartType.Cylinder,
				CanCollide = false,
				Parent = node,
			})
		elseif kind == "Key" then
			-- Chave forjada de ferro negro
			visualRoot = createPart({
				Name = "ArtifactVisual",
				Size = Vector3.new(0.28, 0.28, 2.2),
				CFrame = CFrame.new(basePos + Vector3.new(0, 0.55, 0))
					* CFrame.Angles(0, math.rad(42), 0),
				Color = Color3.fromRGB(48, 52, 62),
				Material = Enum.Material.Metal,
				CanCollide = false,
				Parent = node,
			})
			createPart({
				Name = "KeyRing",
				Size = Vector3.new(0.24, 0.95, 0.95),
				CFrame = CFrame.new(basePos + Vector3.new(-0.65, 0.55, -0.75))
					* CFrame.Angles(0, math.rad(42), math.rad(90)),
				Color = Color3.fromRGB(224, 178, 84),
				Material = Enum.Material.Metal,
				Shape = Enum.PartType.Cylinder,
				CanCollide = false,
				Parent = node,
			})
		elseif kind == "Lotus" then
			-- Flor Bioluminescente em pétalas
			visualRoot = createPart({
				Name = "ArtifactVisual",
				Size = Vector3.new(0.9, 0.7, 0.9),
				CFrame = CFrame.new(basePos + Vector3.new(0, 0.65, 0)),
				Color = col,
				Material = Enum.Material.Neon,
				Shape = Enum.PartType.Ball,
				CanCollide = false,
				Parent = node,
			})
			for p = 1, 5 do
				local a = math.rad(p * 72)
				createPart({
					Name = `Petal_{p}`,
					Size = Vector3.new(0.65, 0.18, 1.3),
					CFrame = CFrame.new(
						basePos + Vector3.new(math.cos(a) * 0.75, 0.52, math.sin(a) * 0.75)
					) * CFrame.Angles(math.rad(-18), -a + math.rad(90), 0),
					Color = col,
					Material = Enum.Material.Glass,
					CanCollide = false,
					Parent = node,
				})
			end
		else
			-- Pedra Rúnica esculpida
			visualRoot = createPart({
				Name = "ArtifactVisual",
				Size = Vector3.new(1.5, 2.3, 0.65),
				CFrame = CFrame.new(basePos + Vector3.new(0, 1.15, 0))
					* CFrame.Angles(0, math.rad(25), math.rad(-6)),
				Color = Color3.fromRGB(42, 46, 56),
				Material = Enum.Material.Basalt,
				CanCollide = false,
				Parent = node,
			})
			createPart({
				Name = "RuneGlow",
				Size = Vector3.new(0.8, 1.3, 0.72),
				CFrame = CFrame.new(basePos + Vector3.new(0, 1.2, 0))
					* CFrame.Angles(0, math.rad(25), math.rad(-6)),
				Color = col,
				Material = Enum.Material.Neon,
				Transparency = 0.25,
				CanCollide = false,
				Parent = node,
			})
		end
		node.PrimaryPart = visualRoot

		-- Brilho sutil de curta distância (segredo de verdade: ZERO placa entregando de longe!)
		local light = Instance.new("PointLight")
		light.Color = col
		light.Range = 11
		light.Brightness = 0.9
		light.Parent = visualRoot

		local glint = Instance.new("ParticleEmitter")
		glint.Name = "SecretGlint"
		glint.Color = ColorSequence.new(col, Color3.fromRGB(255, 249, 236))
		glint.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.22),
			NumberSequenceKeypoint.new(1, 0),
		})
		glint.Lifetime = NumberRange.new(0.8, 1.4)
		glint.Speed = NumberRange.new(0.6, 1.5)
		glint.Rate = 4
		glint.LightEmission = 0.7
		glint.Parent = visualRoot

		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "SecretPrompt"
		prompt.ObjectText = "Segredo Descoberto"
		prompt.ActionText = `Examinar: {secret.Name}`
		prompt.MaxActivationDistance = 10
		prompt.HoldDuration = 0.2
		prompt.RequiresLineOfSight = false
		prompt.Parent = plinth
	end

	-- =========================================================================
	-- 3 CAVERNAS SUBMERSAS + FENDAS DE BOLHAS DE OXIGÊNIO + 15 COLETÁVEIS À MÃO!
	-- =========================================================================
	local forageFolder = Instance.new("Folder")
	forageFolder.Name = "ForageNodes"
	forageFolder.Parent = world

	local underwaterCaves = {
		{
			Name = "GrutaSubmersa_Solis",
			ZoneId = "Shallows",
			Center = Vector3.new(-165, -15, -125),
			Color = Color3.fromRGB(45, 212, 191),
			RockColor = Color3.fromRGB(68, 76, 82),
			ItemLabel = "Ostra Submersa",
		},
		{
			Name = "GrutaSubmersa_Cristal",
			ZoneId = "CoralReef",
			Center = Vector3.new(-125, -15, -440),
			Color = Color3.fromRGB(167, 139, 250),
			RockColor = Color3.fromRGB(42, 54, 64),
			ItemLabel = "Drusa Submersa",
		},
		{
			Name = "GrutaSubmersa_Termal",
			ZoneId = "VolcanicCaldera",
			Center = Vector3.new(115, -15, -900),
			Color = Color3.fromRGB(251, 146, 60),
			RockColor = Color3.fromRGB(36, 32, 38),
			ItemLabel = "Ânfora Termal",
		},
	}

	for cIdx, cave in ipairs(underwaterCaves) do
		local cFolder = Instance.new("Folder")
		cFolder.Name = cave.Name
		cFolder.Parent = world

		-- Arco rochoso submerso que forma a gruta no fundo do mar (Y = -17..-5)
		for seg = -2, 2 do
			local ang = math.rad(seg * 32)
			createPart({
				Name = `CaveRib_{seg}`,
				Size = Vector3.new(9, 14, 34),
				CFrame = CFrame.new(
					cave.Center + Vector3.new(math.sin(ang) * 20, math.cos(ang) * 11, 0)
				) * CFrame.Angles(0, 0, -ang),
				Color = cave.RockColor,
				Material = Enum.Material.Rock,
				Parent = cFolder,
			})
		end

		-- Boia discreta na superfície marcando a área de mergulho
		local buoy = createPart({
			Name = `DiveMarkerBuoy_{cIdx}`,
			Size = Vector3.new(3.2, 2.2, 3.2),
			CFrame = CFrame.new(cave.Center.X, 0.7, cave.Center.Z),
			Color = cave.Color,
			Material = Enum.Material.SmoothPlastic,
			Shape = Enum.PartType.Cylinder,
			CanCollide = false,
			Parent = cFolder,
		})
		addWorldSign(
			buoy,
			`🫧 Gruta Submersa · Mergulhe!`,
			cave.Color,
			Vector2.new(11, 2.4),
			3.2,
			95
		)

		-- 2 Fendas de Bolhas de Oxigênio (recarregam 100% do Fôlego ao encostar!)
		for vSide = -1, 1, 2 do
			local vent = createPart({
				Name = `AirBubbleVent_{cIdx}_{vSide}`,
				Size = Vector3.new(4.2, 1.4, 4.2),
				CFrame = CFrame.new(cave.Center + Vector3.new(vSide * 10, -2.5, vSide * 6)),
				Color = Color3.fromRGB(224, 242, 254),
				Material = Enum.Material.Rock,
				Shape = Enum.PartType.Cylinder,
				CanCollide = false,
				Parent = cFolder,
			})
			CollectionService:AddTag(vent, "AirBubbleVent")

			local bubbles = Instance.new("ParticleEmitter")
			bubbles.Color = ColorSequence.new(Color3.fromRGB(224, 242, 254), cave.Color)
			bubbles.Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.55),
				NumberSequenceKeypoint.new(1, 1.1),
			})
			bubbles.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.2),
				NumberSequenceKeypoint.new(1, 0.9),
			})
			bubbles.Lifetime = NumberRange.new(2.2, 3.6)
			bubbles.Speed = NumberRange.new(5, 9)
			bubbles.SpreadAngle = Vector2.new(14, 14)
			bubbles.Rate = 8
			bubbles.Parent = vent

			local vLight = Instance.new("PointLight")
			vLight.Color = Color3.fromRGB(186, 230, 253)
			vLight.Range = 20
			vLight.Brightness = 1.1
			vLight.Parent = vent
		end

		-- 5 Nós de Coleta Manual (Ostras / Drusas / Ânforas no chão da caverna!)
		for fIdx = 1, 5 do
			local fAng = math.rad(fIdx * 72)
			local fPos = cave.Center + Vector3.new(math.cos(fAng) * 11, -2.2, math.sin(fAng) * 12)
			local fModel = Instance.new("Model")
			fModel.Name = `Forage_{cave.ZoneId}_{fIdx}`
			fModel:SetAttribute("ZoneId", cave.ZoneId)
			fModel.Parent = forageFolder

			local shell = createPart({
				Name = "ForageCore",
				Size = Vector3.new(2.2, 1.5, 2.2),
				CFrame = CFrame.new(fPos) * CFrame.Angles(0, fAng, 0),
				Color = cave.Color,
				Material = Enum.Material.Glass,
				Shape = Enum.PartType.Ball,
				CanCollide = false,
				Parent = fModel,
			})
			fModel.PrimaryPart = shell

			local fLight = Instance.new("PointLight")
			fLight.Color = cave.Color
			fLight.Range = 14
			fLight.Brightness = 1.0
			fLight.Parent = shell

			local fPrompt = Instance.new("ProximityPrompt")
			fPrompt.Name = "ForagePrompt"
			fPrompt.ObjectText = cave.ItemLabel
			fPrompt.ActionText = "🫧 Coletar à Mão"
			fPrompt.MaxActivationDistance = 12
			fPrompt.HoldDuration = 0.25
			fPrompt.RequiresLineOfSight = false
			fPrompt.Parent = shell
		end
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
