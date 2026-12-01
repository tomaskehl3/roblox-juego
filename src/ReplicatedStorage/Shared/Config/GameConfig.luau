--!strict
-- Configuración general del juego AquaGranja (Pesca + Estanques + Buffs)

local GameConfig = {}

GameConfig.StartingCoins = 50
GameConfig.StartingPondSlots = 3
GameConfig.MaxPondSlots = 6
GameConfig.MaxInventorySize = 100
GameConfig.ShinyChance = 0.06 -- 6% probabilidad base de pez brillante
GameConfig.ShinyMultiplier = 1.5 -- x1.5 valor de venta e ingreso de estanque

-- Costo para desbloquear el slot N (4, 5, 6)
GameConfig.PondSlotPrices = {
	[4] = 350,
	[5] = 1200,
	[6] = 3500,
}

-- Configuración de rarezas: orden, color UI, peso de probabilidad base y dificultad del minijuego
GameConfig.Rarities = {
	Comun = {
		Id = "Comun",
		DisplayName = "Común",
		Order = 1,
		Color = Color3.fromRGB(148, 163, 184),
		Weight = 52,
		MinigameBarWidth = 0.25,
		FishSpeed = 0.34,
		FishMoveInterval = { 1.2, 2.0 },
	},
	PocoComun = {
		Id = "PocoComun",
		DisplayName = "Poco Común",
		Order = 2,
		Color = Color3.fromRGB(74, 222, 128),
		Weight = 26,
		MinigameBarWidth = 0.22,
		FishSpeed = 0.45,
		FishMoveInterval = { 0.9, 1.6 },
	},
	Raro = {
		Id = "Raro",
		DisplayName = "Raro",
		Order = 3,
		Color = Color3.fromRGB(56, 189, 248),
		Weight = 13,
		MinigameBarWidth = 0.19,
		FishSpeed = 0.58,
		FishMoveInterval = { 0.7, 1.3 },
	},
	Epico = {
		Id = "Epico",
		DisplayName = "Épico",
		Order = 4,
		Color = Color3.fromRGB(192, 132, 252),
		Weight = 6,
		MinigameBarWidth = 0.16,
		FishSpeed = 0.72,
		FishMoveInterval = { 0.55, 1.05 },
	},
	Legendario = {
		Id = "Legendario",
		DisplayName = "Legendario",
		Order = 5,
		Color = Color3.fromRGB(251, 191, 36),
		Weight = 2.4,
		MinigameBarWidth = 0.14,
		FishSpeed = 0.88,
		FishMoveInterval = { 0.45, 0.85 },
	},
	Mitico = {
		Id = "Mitico",
		DisplayName = "Mítico",
		Order = 6,
		Color = Color3.fromRGB(251, 113, 133),
		Weight = 0.6,
		MinigameBarWidth = 0.12,
		FishSpeed = 1.05,
		FishMoveInterval = { 0.35, 0.7 },
	},
}

GameConfig.RarityOrder = { "Comun", "PocoComun", "Raro", "Epico", "Legendario", "Mitico" }

-- Parámetros de pesca y movimiento
GameConfig.Fishing = {
	BaseBiteTimeMin = 2.5,
	BaseBiteTimeMax = 5.5,
	MinBiteTime = 0.8,
	MaxFishingDistanceFromWater = 75,
	BaseWalkSpeed = 16,
	MaxWalkSpeed = 36,
	FarmTickSeconds = 1, -- Cada cuántos segundos generan monedas los estanques
}

-- Etiquetas legibles para estadísticas y buffs
GameConfig.StatLabels = {
	Luck = "Suerte",
	CoinMultiplier = "Monedas",
	FarmMultiplier = "Ingreso Granja",
	CastSpeed = "Vel. Pesca",
	BarSizeBonus = "Barra Minijuego",
	WalkSpeedBonus = "Vel. Movimiento",
	WeightBonus = "Peso de Peces",
}

return GameConfig
