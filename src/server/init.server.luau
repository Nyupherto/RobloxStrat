--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local WorldBootstrapService = require(script.Services.WorldBootstrapService)
local PolicyComplianceService = require(script.Services.PolicyComplianceService)
local TelemetryService = require(script.Services.TelemetryService)
local DataService = require(script.Services.DataService)
local AnnouncementService = require(script.Services.AnnouncementService)
local WeatherService = require(script.Services.WeatherService)
local AreaEventService = require(script.Services.AreaEventService)
local ExplorationService = require(script.Services.ExplorationService)
local ForagingService = require(script.Services.ForagingService)
local BoatService = require(script.Services.BoatService)
local SkillTreeService = require(script.Services.SkillTreeService)
local MonetizationService = require(script.Services.MonetizationService)
local RetentionService = require(script.Services.RetentionService)
local TradeService = require(script.Services.TradeService)
local SalvageService = require(script.Services.SalvageService)
local GalleryService = require(script.Services.GalleryService)
local AdminService = require(script.Services.AdminService)

type ServiceModule = {
	Init: () -> (),
	Start: () -> (),
}

local SERVICES: { ServiceModule } = {
	WorldBootstrapService,
	PolicyComplianceService,
	TelemetryService,
	DataService,
	AnnouncementService,
	WeatherService,
	AreaEventService,
	ExplorationService,
	ForagingService,
	BoatService,
	SkillTreeService,
	MonetizationService,
	RetentionService,
	TradeService,
	SalvageService,
	GalleryService,
	AdminService,
}

Remotes.Init()

RetentionService.SetPassChecker(MonetizationService.HasPass)
BoatService.SetPassChecker(MonetizationService.HasPass)
SkillTreeService.SetPassChecker(MonetizationService.HasPass)
SalvageService.SetHooks({
	HasPass = MonetizationService.HasPass,
	GetServerLuck = MonetizationService.GetServerLuckMultiplier,
	GetFriendBoost = RetentionService.GetFriendBoost,
	IsInTrade = TradeService.IsInTrade,
})
GalleryService.SetHooks({
	HasPass = MonetizationService.HasPass,
	IsInTrade = TradeService.IsInTrade,
})

for _, service in ipairs(SERVICES) do
	service.Init()
end

for _, service in ipairs(SERVICES) do
	service.Start()
end
