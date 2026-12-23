--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MutationsConfig = require(ReplicatedStorage.Shared.Config.MutationsConfig)

local ViewportPreview = {}

local function createViewportShell(
	parent: Instance,
	size: UDim2,
	pos: UDim2,
	borderHex: string?
): ViewportFrame
	local vp = Instance.new("ViewportFrame")
	vp.Size = size
	vp.Position = pos
	vp.BackgroundColor3 = Color3.fromRGB(14, 36, 44)
	vp.BackgroundTransparency = 0.06
	vp.Ambient = Color3.fromRGB(175, 190, 205)
	vp.LightColor = Color3.fromRGB(255, 248, 232)
	vp.LightDirection = Vector3.new(-1, -1.2, -1)
	vp.Parent = parent

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = vp

	local stroke = Instance.new("UIStroke")
	stroke.Color = if borderHex then Color3.fromHex(borderHex) else Color3.fromRGB(142, 108, 62)
	stroke.Transparency = 0.2
	stroke.Thickness = 1.6
	stroke.Parent = vp

	return vp
end

local function mountModelInViewport(vp: ViewportFrame, model: Model, angleOffsetDeg: number): ()
	local worldModel = Instance.new("WorldModel")
	worldModel.Parent = vp

	model:PivotTo(CFrame.Angles(math.rad(12), math.rad(angleOffsetDeg), 0))
	model.Parent = worldModel

	local cf, size = model:GetBoundingBox()
	local maxExtent = math.max(size.X, size.Y, size.Z, 1.4)
	local distance = maxExtent * 1.65

	local cam = Instance.new("Camera")
	cam.FieldOfView = 42
	cam.CFrame = CFrame.lookAt(
		cf.Position + Vector3.new(distance * 0.55, distance * 0.35, distance),
		cf.Position
	)
	cam.Parent = vp
	vp.CurrentCamera = cam
end

function ViewportPreview.CreateRelicIcon(
	parent: Instance,
	relicId: string,
	mutationId: string?,
	isSilhouette: boolean,
	size: UDim2,
	pos: UDim2,
	borderHex: string?
): ViewportFrame
	local vp = createViewportShell(parent, size, pos, if isSilhouette then "#334155" else borderHex)

	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local relicsFolder = if assets then assets:FindFirstChild("Relics") else nil
	local template = if relicsFolder then relicsFolder:FindFirstChild(relicId) else nil

	if template and template:IsA("Model") then
		local clone = template:Clone()
		if isSilhouette then
			vp.ImageColor3 = Color3.fromRGB(16, 36, 44)
			for _, d in ipairs(clone:GetDescendants()) do
				if d:IsA("BasePart") then
					d.Color = Color3.fromRGB(18, 42, 52)
					d.Material = Enum.Material.SmoothPlastic
				end
			end
		elseif mutationId then
			local mut = MutationsConfig.ById[mutationId]
			if mut then
				local col = Color3.fromHex(mut.ColorHex)
				for _, d in ipairs(clone:GetDescendants()) do
					if d:IsA("BasePart") then
						d.Color = col
						d.Material = mut.Material
					end
				end
			end
		end
		mountModelInViewport(vp, clone, 28)
	end

	return vp
end

function ViewportPreview.CreateRodIcon(
	parent: Instance,
	rodId: string,
	size: UDim2,
	pos: UDim2,
	borderHex: string?
): ViewportFrame
	local vp = createViewportShell(parent, size, pos, borderHex)

	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local rodsFolder = if assets then assets:FindFirstChild("Rods") else nil
	local template = if rodsFolder then rodsFolder:FindFirstChild(rodId) else nil

	if template and template:IsA("Model") then
		local clone = template:Clone()
		mountModelInViewport(vp, clone, 18)
	end

	return vp
end

return ViewportPreview
