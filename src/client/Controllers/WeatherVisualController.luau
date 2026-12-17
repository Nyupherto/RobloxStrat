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

local function buildWeatherBanner(): ()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "WeatherBannerUI"
	screenGui.ResetOnSpawn = false
	screenGui.IgnoreGuiInset = true
	screenGui.Parent = playerGui
	DeviceController.ApplyResponsiveScale(screenGui)

	local label = Instance.new("TextLabel")
	label.Name = "WeatherBanner"
	label.Size = UDim2.fromOffset(320, 34)
	label.Position = UDim2.new(0.5, -160, 0, 14)
	label.BackgroundColor3 = Color3.fromRGB(15, 23, 42)
	label.BackgroundTransparency = 0.2
	label.Font = Enum.Font.GothamBold
	label.TextSize = 14
	label.TextColor3 = Color3.fromRGB(186, 230, 253)
	label.Text = "🌊 Mar Calmo · 1.0x Sorte"
	label.Parent = screenGui

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = label
	bannerLabel = label
end

local function applyLightingForWeather(weatherId: string): ()
	local def = WeatherConfig.ById[weatherId] or WeatherConfig.ById.Clear
	local tweenInfo = TweenInfo.new(2.5, Enum.EasingStyle.Sine, Enum.EasingDirection.Out)
	TweenService:Create(Lighting, tweenInfo, {
		ClockTime = def.ClockTime,
		Brightness = def.Brightness,
		Ambient = Color3.fromHex(def.AmbientHex),
		OutdoorAmbient = Color3.fromHex(def.AmbientHex),
		FogColor = Color3.fromHex(def.FogColorHex),
	}):Play()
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
					"🌦️ %s · %.2fx Sorte · %02d:%02d",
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
