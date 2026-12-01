--!strict
-- Punto de entrada del servidor de AquaGranja

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Remotes)

-- 1. Inicializar Remotes antes de que los clientes los busquen
Remotes.InitServer()

local WorldBuilder = require(script.WorldBuilder)
local DataService = require(script.DataService)
local BuffService = require(script.BuffService)
local FarmService = require(script.FarmService)
local FishingService = require(script.FishingService)
local ShopService = require(script.ShopService)

-- 2. Construir el mapa inicial (Isla, Muelle, Lago, Tienda y Parcelas de Granja)
local world = WorldBuilder.Build()

-- 3. Inicializar servicios
FarmService.Init(world)
FishingService.Init(world)
ShopService.Init()

local function onPlayerAdded(player: Player)
	DataService.LoadPlayer(player)
	FarmService.AssignPlot(player)

	player.CharacterAdded:Connect(function()
		task.wait(0.15)
		FishingService.GiveEquippedRod(player)
		BuffService.ApplyCharacterStats(player)
	end)

	if player.Character then
		FishingService.GiveEquippedRod(player)
		BuffService.ApplyCharacterStats(player)
	end

	-- Enviar estado inicial tras un breve momento para asegurar carga del cliente
	task.delay(0.5, function()
		if player.Parent == Players then
			BuffService.PushState(player)
			BuffService.Notify(
				player,
				"🌊 ¡Bienvenido a AquaGranja!",
				"Caminá al Muelle para pescar y usá tus peces en los Estanques o consumilos para activar buffs.",
				Color3.fromRGB(56, 189, 248)
			)
		end
	end)
end

local function onPlayerRemoving(player: Player)
	FishingService.CleanupPlayer(player)
	FarmService.ReleasePlot(player)
	DataService.UnloadPlayer(player)
end

Players.PlayerAdded:Connect(onPlayerAdded)
Players.PlayerRemoving:Connect(onPlayerRemoving)

-- Por si ya había jugadores al iniciar en Roblox Studio
for _, player in ipairs(Players:GetPlayers()) do
	task.spawn(onPlayerAdded, player)
end

game:BindToClose(function()
	for _, player in ipairs(Players:GetPlayers()) do
		DataService.SavePlayer(player)
	end
end)

print("[AquaGranja] Servidor inicializado correctamente.")
