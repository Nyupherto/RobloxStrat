--!strict

local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")

export type DeviceKind = "Phone" | "Tablet" | "Desktop" | "Console"

local DeviceController = {}

local managedScales: { UIScale } = {}
local currentKind: DeviceKind = "Desktop"
local currentScale = 1

local function computeDeviceMetrics(): ()
	local camera = workspace.CurrentCamera
	local viewport = if camera then camera.ViewportSize else Vector2.new(1280, 720)
	local minAxis = math.min(viewport.X, viewport.Y)

	if GuiService:IsTenFootInterface() then
		currentKind = "Console"
		currentScale = 1.15
	elseif UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then
		if minAxis <= 540 then
			currentKind = "Phone"
			-- Mantém botões confortáveis para o polegar em celulares compactos
			currentScale = math.clamp(minAxis / 460, 0.78, 1.0)
		else
			currentKind = "Tablet"
			currentScale = math.clamp(minAxis / 760, 0.9, 1.05)
		end
	else
		currentKind = "Desktop"
		currentScale = math.clamp(viewport.Y / 900, 0.85, 1.15)
	end

	for index = #managedScales, 1, -1 do
		local scaleObj = managedScales[index]
		if scaleObj.Parent then
			scaleObj.Scale = currentScale
		else
			table.remove(managedScales, index)
		end
	end
end

function DeviceController.Init(): ()
	computeDeviceMetrics()
end

function DeviceController.Start(): ()
	local function bindCamera(camera: Camera?)
		if not camera then
			return
		end
		camera:GetPropertyChangedSignal("ViewportSize"):Connect(computeDeviceMetrics)
		computeDeviceMetrics()
	end

	bindCamera(workspace.CurrentCamera)
	workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
		bindCamera(workspace.CurrentCamera)
	end)
end

function DeviceController.GetDeviceKind(): DeviceKind
	return currentKind
end

function DeviceController.IsTouchDevice(): boolean
	return currentKind == "Phone" or currentKind == "Tablet"
end

function DeviceController.GetUiScale(): number
	return currentScale
end

function DeviceController.ApplyResponsiveScale(container: Instance): UIScale
	if container:IsA("ScreenGui") then
		container.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	end
	local existing = container:FindFirstChildOfClass("UIScale")
	local scaleObj = existing or Instance.new("UIScale")
	scaleObj.Scale = currentScale
	scaleObj.Parent = container
	if not table.find(managedScales, scaleObj) then
		table.insert(managedScales, scaleObj)
	end
	return scaleObj
end

return DeviceController
