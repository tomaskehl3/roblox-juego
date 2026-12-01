--!strict
-- Administración centralizada de RemoteEvents y RemoteFunctions

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local FOLDER_NAME = "GameRemotes"

local REMOTE_SPECS = {
	StateUpdated = "RemoteEvent",
	Notify = "RemoteEvent",
	FishingAction = "RemoteEvent",
	OpenUI = "RemoteEvent",
	FarmAction = "RemoteFunction",
	InventoryAction = "RemoteFunction",
	ShopAction = "RemoteFunction",
}

local Remotes = {}

local cachedFolder: Folder? = nil

local function getFolder(): Folder
	if cachedFolder then
		return cachedFolder
	end

	if RunService:IsServer() then
		local existing = ReplicatedStorage:FindFirstChild(FOLDER_NAME)
		if existing and existing:IsA("Folder") then
			cachedFolder = existing
			return existing
		end
		local folder = Instance.new("Folder")
		folder.Name = FOLDER_NAME
		folder.Parent = ReplicatedStorage
		cachedFolder = folder
		return folder
	else
		local folder = ReplicatedStorage:WaitForChild(FOLDER_NAME) :: Folder
		cachedFolder = folder
		return folder
	end
end

function Remotes.InitServer()
	assert(RunService:IsServer(), "Remotes.InitServer solo puede ejecutarse en el servidor")
	local folder = getFolder()
	for name, className in pairs(REMOTE_SPECS) do
		if not folder:FindFirstChild(name) then
			local remote = Instance.new(className)
			remote.Name = name
			remote.Parent = folder
		end
	end
end

function Remotes.GetEvent(name: string): RemoteEvent
	local folder = getFolder()
	local inst = if RunService:IsServer() then folder:FindFirstChild(name) else folder:WaitForChild(name)
	assert(inst and inst:IsA("RemoteEvent"), "RemoteEvent no encontrado: " .. name)
	return inst
end

function Remotes.GetFunction(name: string): RemoteFunction
	local folder = getFolder()
	local inst = if RunService:IsServer() then folder:FindFirstChild(name) else folder:WaitForChild(name)
	assert(inst and inst:IsA("RemoteFunction"), "RemoteFunction no encontrado: " .. name)
	return inst
end

return Remotes
