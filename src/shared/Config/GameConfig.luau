--!strict

local GameConfig = table.freeze({
	-- Substituir pelo ID numérico do Grupo Roblox criado no Dia 0
	GROUP_ID = 0,
	TARGET_SERVER_SIZE = 12,

	-- Multiplicadores sociais e limites anti-exploit
	FRIEND_BOOST_PER_FRIEND = 0.10,
	FRIEND_BOOST_MAX = 0.40,
	MIN_SALVAGE_DURATION_SECONDS = 2.8,
	OFFLINE_GALLERY_CAP_SECONDS = 4 * 3600,

	-- Etapas oficiais do funil de onboarding (AnalyticsService)
	ONBOARDING_STEPS = table.freeze({
		[1] = "JoinedExperience",
		[2] = "FirstSalvageCast",
		[3] = "FirstRelicCaught",
		[4] = "FirstRodUpgrade",
		[5] = "FirstGalleryPedestal",
	}),
})

return GameConfig
