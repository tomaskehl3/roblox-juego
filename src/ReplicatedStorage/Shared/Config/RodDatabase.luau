--!strict
-- Catálogo de cañas de pescar progresivas

export type RodConfig = {
	Id: string,
	Name: string,
	Price: number,
	Description: string,
	Color: Color3,
	AccentColor: Color3,
	Luck: number, -- Bono de suerte (+0.25 = +25%)
	CastSpeed: number, -- Velocidad de picada (+0.20 = +20%)
	BarSizeBonus: number, -- Ancho extra en la barra del minijuego
	WeightBonus: number, -- Bono al peso de peces atrapados
}

local RodDatabase = {}

local Rods: { RodConfig } = {
	{
		Id = "bambu",
		Name = "Caña de Bambú",
		Price = 0,
		Description = "Ligera y confiable para dar tus primeros pasos en el muelle.",
		Color = Color3.fromRGB(161, 136, 95),
		AccentColor = Color3.fromRGB(110, 88, 56),
		Luck = 0,
		CastSpeed = 0,
		BarSizeBonus = 0,
		WeightBonus = 0,
	},
	{
		Id = "fibra",
		Name = "Caña de Fibra Marina",
		Price = 250,
		Description = "Más flexible y rápida. Ideal para atrapar peces Poco Comunes y Raros.",
		Color = Color3.fromRGB(56, 189, 248),
		AccentColor = Color3.fromRGB(14, 116, 144),
		Luck = 0.25,
		CastSpeed = 0.15,
		BarSizeBonus = 0.03,
		WeightBonus = 0.10,
	},
	{
		Id = "coral",
		Name = "Caña de Coral Vivo",
		Price = 950,
		Description = "Forjada con arrecifes brillantes; atrae peces Épicos con mayor estabilidad.",
		Color = Color3.fromRGB(244, 114, 182),
		AccentColor = Color3.fromRGB(251, 146, 60),
		Luck = 0.60,
		CastSpeed = 0.30,
		BarSizeBonus = 0.06,
		WeightBonus = 0.25,
	},
	{
		Id = "dorada",
		Name = "Caña Real Dorada",
		Price = 3200,
		Description = "Caña de lujo que aumenta drásticamente la suerte y el tamaño de tus capturas.",
		Color = Color3.fromRGB(250, 204, 21),
		AccentColor = Color3.fromRGB(217, 119, 6),
		Luck = 1.15,
		CastSpeed = 0.50,
		BarSizeBonus = 0.09,
		WeightBonus = 0.45,
	},
	{
		Id = "abisal",
		Name = "Caña Abisal Mítica",
		Price = 10000,
		Description = "Reliquia de las profundidades diseñada para cazar especies Míticas.",
		Color = Color3.fromRGB(168, 85, 247),
		AccentColor = Color3.fromRGB(56, 189, 248),
		Luck = 2.00,
		CastSpeed = 0.75,
		BarSizeBonus = 0.12,
		WeightBonus = 0.75,
	},
}

RodDatabase.All = Rods
RodDatabase.ById = {} :: { [string]: RodConfig }

for _, rod in ipairs(Rods) do
	RodDatabase.ById[rod.Id] = rod
end

return RodDatabase
