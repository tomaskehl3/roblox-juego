--!strict
-- Utilidades de construcción de interfaz moderna para AquaGranja

local UIHelpers = {}

UIHelpers.Theme = {
	BgDark = Color3.fromRGB(15, 23, 42),
	BgPanel = Color3.fromRGB(22, 33, 56),
	BgCard = Color3.fromRGB(30, 41, 68),
	Border = Color3.fromRGB(51, 65, 85),
	Accent = Color3.fromRGB(56, 189, 248),
	Gold = Color3.fromRGB(250, 204, 21),
	Green = Color3.fromRGB(34, 197, 94),
	Purple = Color3.fromRGB(168, 85, 247),
	Red = Color3.fromRGB(239, 68, 68),
	TextMain = Color3.fromRGB(248, 250, 252),
	TextMuted = Color3.fromRGB(148, 163, 184),
}

function UIHelpers.AddCorner(parent: GuiObject, radius: number?): UICorner
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius or 10)
	c.Parent = parent
	return c
end

function UIHelpers.AddStroke(parent: GuiObject, color: Color3?, thickness: number?, transparency: number?): UIStroke
	local s = Instance.new("UIStroke")
	s.Color = color or UIHelpers.Theme.Border
	s.Thickness = thickness or 1.5
	s.Transparency = transparency or 0
	s.Parent = parent
	return s
end

function UIHelpers.AddPadding(parent: GuiObject, all: number?, horizontal: number?, vertical: number?): UIPadding
	local p = Instance.new("UIPadding")
	local h = horizontal or all or 10
	local v = vertical or all or 10
	p.PaddingLeft = UDim.new(0, h)
	p.PaddingRight = UDim.new(0, h)
	p.PaddingTop = UDim.new(0, v)
	p.PaddingBottom = UDim.new(0, v)
	p.Parent = parent
	return p
end

function UIHelpers.MakeButton(parent: Instance, text: string, color: Color3, size: UDim2, onClick: () -> ()): TextButton
	local btn = Instance.new("TextButton")
	btn.Size = size
	btn.BackgroundColor3 = color
	btn.Font = Enum.Font.GothamBold
	btn.TextSize = 14
	btn.TextColor3 = Color3.fromRGB(255, 255, 255)
	btn.Text = text
	btn.AutoButtonColor = true
	btn.Parent = parent
	UIHelpers.AddCorner(btn, 8)
	btn.MouseButton1Click:Connect(onClick)
	return btn
end

function UIHelpers.MakeLabel(parent: Instance, text: string, textSize: number?, color: Color3?, font: Enum.Font?, alignX: Enum.TextXAlignment?): TextLabel
	local lbl = Instance.new("TextLabel")
	lbl.BackgroundTransparency = 1
	lbl.Font = font or Enum.Font.GothamMedium
	lbl.TextSize = textSize or 14
	lbl.TextColor3 = color or UIHelpers.Theme.TextMain
	lbl.TextXAlignment = alignX or Enum.TextXAlignment.Left
	lbl.TextYAlignment = Enum.TextYAlignment.Center
	lbl.Text = text
	lbl.Parent = parent
	return lbl
end

return UIHelpers
