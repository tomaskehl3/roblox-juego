--!strict
-- Punto de entrada del cliente de AquaGranja

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Remotes)

local FishingMinigame = require(script.FishingMinigame)
local HudController = require(script.HudController)

-- Crear ScreenGui raíz
local screenGui = Instance.new("ScreenGui")
screenGui.Name = "AquaGranjaUI"
screenGui.ResetOnSpawn = false
screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
screenGui.Parent = playerGui

FishingMinigame.Init(screenGui)
HudController.Init(screenGui)

-- Conectar Remotes del servidor
local stateRemote = Remotes.GetEvent("StateUpdated")
local notifyRemote = Remotes.GetEvent("Notify")
local fishingRemote = Remotes.GetEvent("FishingAction")
local openUIRemote = Remotes.GetEvent("OpenUI")
local invRemote = Remotes.GetFunction("InventoryAction")

stateRemote.OnClientEvent:Connect(function(newState)
	HudController.UpdateState(newState)
end)

notifyRemote.OnClientEvent:Connect(function(payload)
	if type(payload) == "table" then
		HudController.ShowToast(
			tostring(payload.Title or "Aviso"),
			tostring(payload.Message or ""),
			payload.Color
		)
	end
end)

openUIRemote.OnClientEvent:Connect(function(tabName: string)
	HudController.OpenTab(tabName)
end)

fishingRemote.OnClientEvent:Connect(function(eventType: string, payload: any)
	if eventType == "CastStarted" then
		FishingMinigame.ShowWaiting()
	elseif eventType == "BiteStarted" and type(payload) == "table" then
		FishingMinigame.StartBite(payload)
	elseif eventType == "CatchResult" then
		FishingMinigame.HandleResult()
	end
end)

-- Conectar activación de cualquier Caña de Pescar (Tool) equipada en el personaje
local boundTools: { [Tool]: boolean } = {}

local function bindTool(tool: Instance)
	if not tool:IsA("Tool") or not tool:GetAttribute("IsFishingRod") or boundTools[tool] then
		return
	end
	boundTools[tool] = true
	tool.Activated:Connect(function()
		if not FishingMinigame.IsBusy() then
			fishingRemote:FireServer("StartCast")
		end
	end)
end

local function watchContainer(container: Instance)
	for _, child in ipairs(container:GetChildren()) do
		bindTool(child)
	end
	container.ChildAdded:Connect(bindTool)
end

local backpack = player:WaitForChild("Backpack")
watchContainer(backpack)

player.CharacterAdded:Connect(function(character)
	watchContainer(character)
end)
if player.Character then
	watchContainer(player.Character)
end

-- Solicitar estado inicial al servidor
task.spawn(function()
	local ok, initialState = pcall(function()
		return invRemote:InvokeServer("GetState")
	end)
	if ok and initialState then
		HudController.UpdateState(initialState)
	end
end)

print("[AquaGranja] Cliente listo.")
