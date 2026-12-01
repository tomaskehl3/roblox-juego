--!strict
-- Minijuego de pesca de barra/timing: mantené Click / Espacio / Pantalla para mantener al pez dentro de la zona verde

local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Remotes)

local UIHelpers = require(script.Parent.UIHelpers)

local FishingMinigame = {}

local fishingRemote = Remotes.GetEvent("FishingAction")

local isWaiting = false
local isPlaying = false
local isHolding = false
local renderConn: RBXScriptConnection? = nil

-- Referencias UI
local waitBanner: Frame
local gameFrame: Frame
local rarityLabel: TextLabel
local catchZone: Frame
local fishMarker: TextLabel
local progressFill: Frame
local holdBtn: TextButton

local function setHolding(state: boolean)
	isHolding = state
	if holdBtn then
		holdBtn.BackgroundColor3 = if state then UIHelpers.Theme.Green else UIHelpers.Theme.Accent
		holdBtn.Text = if state then "⬆️ MANTENIENDO (Soltá para bajar)" else "MANTENÉ CLICK / ESPACIO"
	end
end

local function stopMinigame()
	isPlaying = false
	isWaiting = false
	setHolding(false)
	if renderConn then
		renderConn:Disconnect()
		renderConn = nil
	end
	if waitBanner then
		waitBanner.Visible = false
	end
	if gameFrame then
		gameFrame.Visible = false
	end
end

function FishingMinigame.IsBusy(): boolean
	return isWaiting or isPlaying
end

function FishingMinigame.ShowWaiting()
	stopMinigame()
	isWaiting = true
	waitBanner.Visible = true
end

function FishingMinigame.StartBite(data: {
	RarityId: string,
	RarityName: string,
	RarityColor: Color3,
	BarWidth: number,
	FishSpeed: number,
	FishMoveInterval: { number },
	IsShinyHint: boolean?,
})
	stopMinigame()
	isPlaying = true
	gameFrame.Visible = true

	local shinyTxt = if data.IsShinyHint then " ✨ BRILLANTE" else ""
	rarityLabel.Text = "🎣 ¡PICÓ! Rareza: " .. data.RarityName .. shinyTxt
	rarityLabel.TextColor3 = data.RarityColor

	local stroke = gameFrame:FindFirstChildOfClass("UIStroke")
	if stroke then
		stroke.Color = data.RarityColor
	end

	local barWidth = math.clamp(data.BarWidth or 0.22, 0.12, 0.48)
	catchZone.Size = UDim2.new(barWidth, 0, 1, -4)

	local barPos = 0.5 - barWidth * 0.5
	local barVel = 0
	local fishPos = 0.5
	local fishTarget = math.clamp(0.2 + math.random() * 0.6, 0.08, 0.92)
	local nextMoveTimer = 0.5
	local progress = 0.32

	local fishSpeed = data.FishSpeed or 0.45
	local minInt = (data.FishMoveInterval and data.FishMoveInterval[1]) or 0.8
	local maxInt = (data.FishMoveInterval and data.FishMoveInterval[2]) or 1.5

	renderConn = RunService.RenderStepped:Connect(function(dt: number)
		dt = math.min(dt, 0.05)

		-- Física de la zona verde del jugador (aceleración derecha al mantener, izquierda al soltar)
		local accel = if isHolding then 3.4 else -3.1
		barVel = math.clamp(barVel + accel * dt, -1.15, 1.15)
		barPos += barVel * dt

		if barPos < 0 then
			barPos = 0
			barVel = math.max(0, -barVel * 0.25)
		elseif barPos > 1 - barWidth then
			barPos = 1 - barWidth
			barVel = math.min(0, -barVel * 0.25)
		end

		-- Movimiento dinámico del pez
		nextMoveTimer -= dt
		if nextMoveTimer <= 0 or math.abs(fishTarget - fishPos) < 0.02 then
			fishTarget = 0.06 + math.random() * 0.88
			nextMoveTimer = minInt + math.random() * (maxInt - minInt)
		end

		local diff = fishTarget - fishPos
		local step = fishSpeed * dt
		if math.abs(diff) <= step then
			fishPos = fishTarget
		else
			fishPos += (if diff > 0 then 1 else -1) * step
		end

		-- Comprobar si el pez está dentro de la zona verde
		local inside = fishPos >= (barPos - 0.02) and fishPos <= (barPos + barWidth + 0.02)
		if inside then
			progress = math.min(1, progress + 0.34 * dt)
			catchZone.BackgroundColor3 = Color3.fromRGB(74, 222, 128)
		else
			progress = math.max(0, progress - 0.20 * dt)
			catchZone.BackgroundColor3 = Color3.fromRGB(248, 113, 113)
		end

		-- Actualizar visuales
		catchZone.Position = UDim2.new(barPos, 0, 0, 2)
		fishMarker.Position = UDim2.new(fishPos, -18, 0.5, -18)
		progressFill.Size = UDim2.new(progress, 0, 1, 0)

		if progress >= 1 then
			stopMinigame()
			fishingRemote:FireServer("CompleteMinigame", { Success = true })
		elseif progress <= 0 then
			stopMinigame()
			fishingRemote:FireServer("CompleteMinigame", { Success = false })
		end
	end)
end

function FishingMinigame.HandleResult()
	stopMinigame()
end

function FishingMinigame.Init(screenGui: ScreenGui)
	-- Banner de espera mientras la boya está en el agua
	waitBanner = Instance.new("Frame")
	waitBanner.Name = "WaitBanner"
	waitBanner.Size = UDim2.fromOffset(320, 64)
	waitBanner.Position = UDim2.new(0.5, -160, 0.72, 0)
	waitBanner.BackgroundColor3 = UIHelpers.Theme.BgDark
	waitBanner.BackgroundTransparency = 0.1
	waitBanner.Visible = false
	waitBanner.Parent = screenGui
	UIHelpers.AddCorner(waitBanner, 12)
	UIHelpers.AddStroke(waitBanner, UIHelpers.Theme.Accent, 2)

	local waitText = UIHelpers.MakeLabel(waitBanner, "🎣 Esperando que pique un pez...", 15, UIHelpers.Theme.TextMain, Enum.Font.GothamBold, Enum.TextXAlignment.Left)
	waitText.Size = UDim2.new(1, -106, 1, 0)
	waitText.Position = UDim2.fromOffset(14, 0)

	local cancelBtn = UIHelpers.MakeButton(waitBanner, "Cancelar", UIHelpers.Theme.Red, UDim2.fromOffset(82, 34), function()
		stopMinigame()
		fishingRemote:FireServer("CancelCast")
	end)
	cancelBtn.Position = UDim2.new(1, -94, 0.5, -17)

	-- Panel del minijuego
	gameFrame = Instance.new("Frame")
	gameFrame.Name = "FishingMinigameFrame"
	gameFrame.Size = UDim2.fromOffset(440, 178)
	gameFrame.Position = UDim2.new(0.5, -220, 0.66, 0)
	gameFrame.BackgroundColor3 = UIHelpers.Theme.BgDark
	gameFrame.BackgroundTransparency = 0.06
	gameFrame.Visible = false
	gameFrame.Parent = screenGui
	UIHelpers.AddCorner(gameFrame, 14)
	UIHelpers.AddStroke(gameFrame, UIHelpers.Theme.Accent, 2.5)
	UIHelpers.AddPadding(gameFrame, 14)

	rarityLabel = UIHelpers.MakeLabel(gameFrame, "🎣 ¡PICÓ!", 18, UIHelpers.Theme.Gold, Enum.Font.GothamBold, Enum.TextXAlignment.Center)
	rarityLabel.Size = UDim2.new(1, 0, 0, 26)

	-- Pista horizontal de pesca
	local track = Instance.new("Frame")
	track.Name = "Track"
	track.Size = UDim2.new(1, 0, 0, 44)
	track.Position = UDim2.fromOffset(0, 34)
	track.BackgroundColor3 = UIHelpers.Theme.BgCard
	track.ClipsDescendants = true
	track.Parent = gameFrame
	UIHelpers.AddCorner(track, 10)
	UIHelpers.AddStroke(track, UIHelpers.Theme.Border, 1.5)

	catchZone = Instance.new("Frame")
	catchZone.Name = "CatchZone"
	catchZone.Size = UDim2.new(0.22, 0, 1, -4)
	catchZone.Position = UDim2.new(0.4, 0, 0, 2)
	catchZone.BackgroundColor3 = UIHelpers.Theme.Green
	catchZone.BackgroundTransparency = 0.25
	catchZone.Parent = track
	UIHelpers.AddCorner(catchZone, 8)
	UIHelpers.AddStroke(catchZone, Color3.fromRGB(255, 255, 255), 1.5, 0.3)

	fishMarker = Instance.new("TextLabel")
	fishMarker.Name = "FishMarker"
	fishMarker.Size = UDim2.fromOffset(36, 36)
	fishMarker.Position = UDim2.new(0.5, -18, 0.5, -18)
	fishMarker.BackgroundTransparency = 1
	fishMarker.Text = "🐟"
	fishMarker.TextScaled = true
	fishMarker.ZIndex = 3
	fishMarker.Parent = track

	-- Barra de progreso de captura
	local progBg = Instance.new("Frame")
	progBg.Name = "ProgressBg"
	progBg.Size = UDim2.new(1, 0, 0, 16)
	progBg.Position = UDim2.fromOffset(0, 88)
	progBg.BackgroundColor3 = UIHelpers.Theme.BgCard
	progBg.ClipsDescendants = true
	progBg.Parent = gameFrame
	UIHelpers.AddCorner(progBg, 8)

	progressFill = Instance.new("Frame")
	progressFill.Name = "ProgressFill"
	progressFill.Size = UDim2.new(0.32, 0, 1, 0)
	progressFill.BackgroundColor3 = UIHelpers.Theme.Gold
	progressFill.Parent = progBg
	UIHelpers.AddCorner(progressFill, 8)

	-- Botón grande táctil / visual
	holdBtn = Instance.new("TextButton")
	holdBtn.Size = UDim2.new(1, 0, 0, 36)
	holdBtn.Position = UDim2.fromOffset(0, 114)
	holdBtn.BackgroundColor3 = UIHelpers.Theme.Accent
	holdBtn.Font = Enum.Font.GothamBold
	holdBtn.TextSize = 14
	holdBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	holdBtn.Text = "MANTENÉ CLICK / ESPACIO"
	holdBtn.AutoButtonColor = false
	holdBtn.Parent = gameFrame
	UIHelpers.AddCorner(holdBtn, 8)

	holdBtn.MouseButton1Down:Connect(function()
		if isPlaying then
			setHolding(true)
		end
	end)
	holdBtn.MouseButton1Up:Connect(function()
		setHolding(false)
	end)

	-- Controles globales de Mouse, Touch y Espacio mientras el minijuego está activo
	UserInputService.InputBegan:Connect(function(input, _gameProcessed)
		if not isPlaying then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
			or input.KeyCode == Enum.KeyCode.Space
		then
			setHolding(true)
		end
	end)

	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
			or input.KeyCode == Enum.KeyCode.Space
		then
			setHolding(false)
		end
	end)
end

return FishingMinigame
