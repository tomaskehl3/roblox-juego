--!strict
-- Catálogo de especies de peces, sus valores, ingresos en estanque, buffs pasivos y efectos consumibles

local GameConfig = require(script.Parent.GameConfig)

export type BuffMap = {
	Luck: number?, -- +0.10 = +10% suerte
	CoinMultiplier: number?, -- +0.15 = +15% monedas al vender
	FarmMultiplier: number?, -- +0.20 = +20% monedas generadas en estanques
	CastSpeed: number?, -- +0.15 = +15% velocidad de picada
	BarSizeBonus: number?, -- +0.05 = +5% ancho extra en barra de minijuego
	WalkSpeedBonus: number?, -- +0.15 = +15% velocidad al caminar
	WeightBonus: number?, -- +0.20 = +20% peso extra al atrapar peces
}

export type ConsumableEffect = {
	Name: string,
	Duration: number, -- Duración en segundos
	Buffs: BuffMap,
}

export type FishSpecies = {
	Id: string,
	Name: string,
	Rarity: string,
	Description: string,
	BaseSellValue: number,
	BaseIncomePerSec: number,
	MinWeight: number,
	MaxWeight: number,
	PrimaryColor: Color3,
	AccentColor: Color3,
	PassiveBuffs: BuffMap,
	Consumable: ConsumableEffect,
}

export type FishInstance = {
	Uid: string,
	SpeciesId: string,
	Weight: number,
	IsShiny: boolean,
}

local FishDatabase = {}

local SpeciesList: { FishSpecies } = {
	-- COMUNES
	{
		Id = "mojarrita_dorada",
		Name = "Mojarrita Dorada",
		Rarity = "Comun",
		Description = "Pequeña pero brillante. Ideal para empezar a generar monedas en tu primer estanque.",
		BaseSellValue = 15,
		BaseIncomePerSec = 2,
		MinWeight = 0.3,
		MaxWeight = 1.2,
		PrimaryColor = Color3.fromRGB(245, 200, 90),
		AccentColor = Color3.fromRGB(255, 238, 173),
		PassiveBuffs = { CoinMultiplier = 0.05 },
		Consumable = {
			Name = "Brillo Dorado",
			Duration = 60,
			Buffs = { CoinMultiplier = 0.20 },
		},
	},
	{
		Id = "trucha_veloz",
		Name = "Trucha Veloz",
		Rarity = "Comun",
		Description = "Ágil nadadora de río que acelera el ritmo de tus lanzamientos.",
		BaseSellValue = 18,
		BaseIncomePerSec = 3,
		MinWeight = 0.6,
		MaxWeight = 2.4,
		PrimaryColor = Color3.fromRGB(115, 175, 210),
		AccentColor = Color3.fromRGB(220, 240, 255),
		PassiveBuffs = { CastSpeed = 0.08 },
		Consumable = {
			Name = "Reflejos de Río",
			Duration = 60,
			Buffs = { CastSpeed = 0.25 },
		},
	},

	-- POCO COMUNES
	{
		Id = "pez_trebol",
		Name = "Pez Trébol",
		Rarity = "PocoComun",
		Description = "Sus escamas verdes traen buena fortuna a los pescadores pacientes.",
		BaseSellValue = 40,
		BaseIncomePerSec = 5,
		MinWeight = 0.8,
		MaxWeight = 3.0,
		PrimaryColor = Color3.fromRGB(74, 222, 128),
		AccentColor = Color3.fromRGB(187, 247, 208),
		PassiveBuffs = { Luck = 0.12 },
		Consumable = {
			Name = "Suerte de Trébol",
			Duration = 90,
			Buffs = { Luck = 0.35 },
		},
	},
	{
		Id = "carpa_cobre",
		Name = "Carpa de Cobre",
		Rarity = "PocoComun",
		Description = "Robusta y trabajadora; potencia el rendimiento de todos tus estanques.",
		BaseSellValue = 48,
		BaseIncomePerSec = 7,
		MinWeight = 1.5,
		MaxWeight = 5.0,
		PrimaryColor = Color3.fromRGB(217, 119, 6),
		AccentColor = Color3.fromRGB(253, 186, 116),
		PassiveBuffs = { FarmMultiplier = 0.12 },
		Consumable = {
			Name = "Cosecha de Cobre",
			Duration = 90,
			Buffs = { FarmMultiplier = 0.35 },
		},
	},

	-- RAROS
	{
		Id = "globo_electrico",
		Name = "Pez Globo Eléctrico",
		Rarity = "Raro",
		Description = "Emite chispas inofensivas que aceleran tus pasos y tus lanzamientos.",
		BaseSellValue = 110,
		BaseIncomePerSec = 14,
		MinWeight = 1.2,
		MaxWeight = 4.2,
		PrimaryColor = Color3.fromRGB(56, 189, 248),
		AccentColor = Color3.fromRGB(250, 204, 21),
		PassiveBuffs = { WalkSpeedBonus = 0.15, CastSpeed = 0.12 },
		Consumable = {
			Name = "Sobrecarga Marina",
			Duration = 120,
			Buffs = { WalkSpeedBonus = 0.35, CastSpeed = 0.35 },
		},
	},
	{
		Id = "salmon_cristal",
		Name = "Salmón Cristalino",
		Rarity = "Raro",
		Description = "Casi transparente bajo el sol. Atrae especies poco frecuentes.",
		BaseSellValue = 135,
		BaseIncomePerSec = 18,
		MinWeight = 2.5,
		MaxWeight = 8.0,
		PrimaryColor = Color3.fromRGB(125, 211, 252),
		AccentColor = Color3.fromRGB(240, 249, 255),
		PassiveBuffs = { Luck = 0.22 },
		Consumable = {
			Name = "Visión Cristalina",
			Duration = 120,
			Buffs = { Luck = 0.55 },
		},
	},

	-- ÉPICOS
	{
		Id = "koi_oro",
		Name = "Koi de Oro",
		Rarity = "Epico",
		Description = "Símbolo de prosperidad en cualquier granja acuática.",
		BaseSellValue = 290,
		BaseIncomePerSec = 36,
		MinWeight = 3.0,
		MaxWeight = 10.5,
		PrimaryColor = Color3.fromRGB(250, 204, 21),
		AccentColor = Color3.fromRGB(255, 251, 235),
		PassiveBuffs = { CoinMultiplier = 0.25, FarmMultiplier = 0.20 },
		Consumable = {
			Name = "Fiebre de Oro",
			Duration = 150,
			Buffs = { CoinMultiplier = 0.75, FarmMultiplier = 0.40 },
		},
	},
	{
		Id = "anguila_astral",
		Name = "Anguila Astral",
		Rarity = "Epico",
		Description = "Brilla con energía estelar, haciendo mucho más fácil controlar la caña.",
		BaseSellValue = 320,
		BaseIncomePerSec = 42,
		MinWeight = 2.0,
		MaxWeight = 7.5,
		PrimaryColor = Color3.fromRGB(168, 85, 247),
		AccentColor = Color3.fromRGB(233, 213, 255),
		PassiveBuffs = { CastSpeed = 0.22, BarSizeBonus = 0.05 },
		Consumable = {
			Name = "Pulso Astral",
			Duration = 150,
			Buffs = { CastSpeed = 0.45, BarSizeBonus = 0.10 },
		},
	},

	-- LEGENDARIOS
	{
		Id = "dragon_rubi",
		Name = "Pez Dragón Rubí",
		Rarity = "Legendario",
		Description = "Escamas carmesí ardientes que multiplican fortunas y atraen leyendas.",
		BaseSellValue = 780,
		BaseIncomePerSec = 90,
		MinWeight = 6.0,
		MaxWeight = 22.0,
		PrimaryColor = Color3.fromRGB(239, 68, 68),
		AccentColor = Color3.fromRGB(251, 191, 36),
		PassiveBuffs = { CoinMultiplier = 0.40, Luck = 0.35 },
		Consumable = {
			Name = "Aliento Rubí",
			Duration = 180,
			Buffs = { CoinMultiplier = 1.00, Luck = 0.70 },
		},
	},
	{
		Id = "tiburon_prisma",
		Name = "Tiburón Prisma",
		Rarity = "Legendario",
		Description = "Un depredador multicolor que atrae peces gigantescos y dispara tus ingresos.",
		BaseSellValue = 900,
		BaseIncomePerSec = 110,
		MinWeight = 15.0,
		MaxWeight = 48.0,
		PrimaryColor = Color3.fromRGB(45, 212, 191),
		AccentColor = Color3.fromRGB(244, 114, 182),
		PassiveBuffs = { FarmMultiplier = 0.38, WeightBonus = 0.30 },
		Consumable = {
			Name = "Fuerza Prismática",
			Duration = 180,
			Buffs = { FarmMultiplier = 1.00, WeightBonus = 0.65 },
		},
	},

	-- MÍTICOS
	{
		Id = "leviatan_coral",
		Name = "Leviatán de Coral",
		Rarity = "Mitico",
		Description = "Antiguo guardián del arrecife. Su sola presencia transforma tu granja.",
		BaseSellValue = 2400,
		BaseIncomePerSec = 260,
		MinWeight = 35.0,
		MaxWeight = 120.0,
		PrimaryColor = Color3.fromRGB(251, 113, 133),
		AccentColor = Color3.fromRGB(253, 224, 71),
		PassiveBuffs = { CoinMultiplier = 0.60, Luck = 0.50, CastSpeed = 0.30 },
		Consumable = {
			Name = "Frenesí Mítico",
			Duration = 240,
			Buffs = { CoinMultiplier = 1.50, Luck = 1.00, CastSpeed = 0.60 },
		},
	},
	{
		Id = "ballena_celeste",
		Name = "Ballena Celeste",
		Rarity = "Mitico",
		Description = "Majestuosa criatura de aguas profundas que bendice toda tu parcela.",
		BaseSellValue = 3000,
		BaseIncomePerSec = 340,
		MinWeight = 80.0,
		MaxWeight = 250.0,
		PrimaryColor = Color3.fromRGB(96, 165, 250),
		AccentColor = Color3.fromRGB(224, 242, 254),
		PassiveBuffs = { FarmMultiplier = 0.80, Luck = 0.55, BarSizeBonus = 0.08 },
		Consumable = {
			Name = "Bendición Celeste",
			Duration = 240,
			Buffs = { FarmMultiplier = 2.00, Luck = 1.20, BarSizeBonus = 0.12 },
		},
	},
}

FishDatabase.ById = {} :: { [string]: FishSpecies }
FishDatabase.ByRarity = {} :: { [string]: { FishSpecies } }
FishDatabase.All = SpeciesList

for _, rarityId in ipairs(GameConfig.RarityOrder) do
	FishDatabase.ByRarity[rarityId] = {}
end

for _, species in ipairs(SpeciesList) do
	FishDatabase.ById[species.Id] = species
	table.insert(FishDatabase.ByRarity[species.Rarity], species)
end

-- Calcula el factor de escala por peso (0.85x para el mínimo hasta 1.60x para el máximo o superior)
function FishDatabase.GetWeightFactor(species: FishSpecies, weight: number): number
	local span = math.max(species.MaxWeight - species.MinWeight, 0.01)
	local ratio = math.clamp((weight - species.MinWeight) / span, 0, 1.5)
	return 0.85 + ratio * 0.75
end

-- Calcula el valor de venta base de una instancia de pez (antes de multiplicadores del jugador)
function FishDatabase.GetSellValue(fish: FishInstance): number
	local species = FishDatabase.ById[fish.SpeciesId]
	if not species then
		return 1
	end
	local shinyMult = if fish.IsShiny then GameConfig.ShinyMultiplier else 1
	local weightMult = FishDatabase.GetWeightFactor(species, fish.Weight)
	return math.max(1, math.floor(species.BaseSellValue * weightMult * shinyMult + 0.5))
end

-- Calcula el ingreso base por segundo de una instancia de pez en el estanque
function FishDatabase.GetIncomePerSec(fish: FishInstance): number
	local species = FishDatabase.ById[fish.SpeciesId]
	if not species then
		return 0
	end
	local shinyMult = if fish.IsShiny then GameConfig.ShinyMultiplier else 1
	local weightMult = FishDatabase.GetWeightFactor(species, fish.Weight)
	return math.max(1, math.floor(species.BaseIncomePerSec * weightMult * shinyMult * 10 + 0.5) / 10)
end

-- Formatea una tabla de buffs en texto legible para la UI
function FishDatabase.FormatBuffs(buffs: BuffMap): string
	local parts: { string } = {}
	for key, val in pairs(buffs) do
		if typeof(val) == "number" and val ~= 0 then
			local label = GameConfig.StatLabels[key] or key
			local pct = math.floor(val * 100 + 0.5)
			table.insert(parts, string.format("+%d%% %s", pct, label))
		end
	end
	table.sort(parts)
	return table.concat(parts, " • ")
end

return FishDatabase
