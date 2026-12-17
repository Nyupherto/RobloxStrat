--!strict

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Types = require(ReplicatedStorage.Shared.Types)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local WeatherConfig = require(ReplicatedStorage.Shared.Config.WeatherConfig)
local DeviceController = require(script.Parent.DeviceController)

type WeatherState = Types.WeatherState

local WeatherVisualController = {}

local currentState: WeatherState? = nil
local bannerLabel: TextLabel? = nil
local bannerStroke: UIStroke? = nil

local function buildWeatherBanner(): ()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "WeatherBannerUI"
	screenGui.ResetOnSpawn = false
	screenGui.IgnoreGuiInset = false -- Respeita a Topbar nativa do Roblox!
	screenGui.Parent = playerGui
	DeviceController.ApplyResponsiveScale(screenGui)

	local pill = Instance.new("Frame")
	pill.Name = "WeatherPill"
	pill.Size = UDim2.fromOffset(300, 32)
	pill.Position = UDim2.new(0.5, -150, 0, 8)
	pill.BackgroundColor3 = Color3.fromRGB(11, 18, 32)
	pill.BackgroundTransparency = 0.16
	pill.Parent = screenGui

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = pill

	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(56, 189, 248)
	stroke.Transparency = 0.4
	stroke.Thickness = 1.4
	stroke.Parent = pill
	bannerStroke = stroke

	local label = Instance.new("TextLabel")
	label.Size = UDim2.new(1, -16, 1, 0)
	label.Position = UDim2.fromOffset(8, 0)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamMedium
	label.TextSize = 13
	label.TextColor3 = Color3.fromRGB(224, 242, 254)
	label.Text = "Mar Calmo  ·  1.00x Sorte"
	label.Parent = pill
	bannerLabel = label
end

local function applyLightingForWeather(weatherId: string): ()
	local def = WeatherConfig.ById[weatherId] or WeatherConfig.ById.Clear
	local tweenInfo = TweenInfo.new(2.5, Enum.EasingStyle.Sine, Enum.EasingDirection.Out)

	TweenService:Create(Lighting, tweenInfo, {
		ClockTime = def.ClockTime,
		Brightness = def.Brightness,
		Ambient = Color3.fromHex(def.AmbientHex):Lerp(Color3.fromRGB(65, 85, 110), 0.45),
		OutdoorAmbient = Color3.fromHex(def.AmbientHex):Lerp(Color3.fromRGB(115, 145, 175), 0.45),
	}):Play()

	local atmo = Lighting:FindFirstChildOfClass("Atmosphere")
	if atmo then
		TweenService:Create(atmo, tweenInfo, {
			Color = Color3.fromHex(def.FogColorHex),
			Density = if weatherId == "Clear" then 0.24 else 0.34,
		}):Play()
	end

	if bannerStroke then
		bannerStroke.Color = Color3.fromHex(def.AmbientHex)
	end
end

function WeatherVisualController.Init(): ()
	-- Sem dependências síncronas
end

function WeatherVisualController.Start(): ()
	buildWeatherBanner()

	Remotes.Get("WeatherUpdate").OnClientEvent:Connect(function(state: WeatherState)
		if type(state) ~= "table" or type(state.WeatherId) ~= "string" then
			return
		end
		currentState = state
		applyLightingForWeather(state.WeatherId)
	end)

	task.spawn(function()
		while true do
			task.wait(1)
			if currentState and bannerLabel then
				local def = WeatherConfig.ById[currentState.WeatherId] or WeatherConfig.ById.Clear
				local remaining = math.max(0, math.floor(currentState.EndsAt - os.time()))
				local mins = math.floor(remaining / 60)
				local secs = remaining % 60
				bannerLabel.Text = string.format(
					"%s  ·  %.2fx Sorte  ·  %02d:%02d",
					def.Name,
					def.LuckMultiplier,
					mins,
					secs
				)
			end
		end
	end)
end

return WeatherVisualController
