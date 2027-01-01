local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local notify = ReplicatedStorage:WaitForChild("Notify") :: RemoteEvent
local rebirthRemote = ReplicatedStorage:WaitForChild("Rebirth") :: RemoteEvent
local player = Players.LocalPlayer

local PINK = Color3.fromRGB(255, 95, 165)
local PURPLE = Color3.fromRGB(120, 90, 220)
local GREEN = Color3.fromRGB(50, 180, 90)
local GREY = Color3.fromRGB(130, 130, 140)
local DARK = Color3.fromRGB(45, 30, 60)

local gui = Instance.new("ScreenGui")
gui.Name = "TycoonGui"
gui.ResetOnSpawn = false
gui.Parent = player:WaitForChild("PlayerGui")

local function style(o: GuiObject, color: Color3, position: UDim2, size: UDim2, parent: Instance)
	o.BackgroundColor3 = color
	o.BorderSizePixel = 0
	o.Position = position
	o.Size = size
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = o
	o.Parent = parent
end

local function styleText(o: TextLabel | TextButton, text: string, size: number)
	local t = o :: any
	t.Font = Enum.Font.FredokaOne
	t.Text = text
	t.TextSize = size
	t.TextColor3 = Color3.new(1, 1, 1)
	t.TextWrapped = true
end

local function newLabel(parent: Instance, text: string, textSize: number, color: Color3, position: UDim2, size: UDim2): TextLabel
	local o = Instance.new("TextLabel")
	style(o, color, position, size, parent)
	styleText(o, text, textSize)
	return o
end

local function newButton(parent: Instance, text: string, textSize: number, color: Color3, position: UDim2, size: UDim2): TextButton
	local o = Instance.new("TextButton")
	style(o, color, position, size, parent)
	styleText(o, text, textSize)
	return o
end

-- Left side: cash, shop and rebirth
local cashLabel = newLabel(gui, "$0", 24, GREEN, UDim2.new(0, 12, 0.5, -80), UDim2.fromOffset(150, 46))
local shopButton = newButton(gui, "Shop", 20, PINK, UDim2.new(0, 12, 0.5, -28), UDim2.fromOffset(150, 42))
local rebirthButton = newButton(gui, "Rebirth", 15, PURPLE, UDim2.new(0, 12, 0.5, 20), UDim2.fromOffset(150, 46))

-- Messages at the top
local toast = newLabel(gui, "", 20, DARK, UDim2.new(0.5, -170, 0, 12), UDim2.fromOffset(340, 44))
toast.Visible = false
local toastId = 0
local function showToast(text: string)
	toastId += 1
	local id = toastId
	toast.Text = text
	toast.Visible = true
	task.delay(3, function()
		if id == toastId then
			toast.Visible = false
		end
	end)
end
notify.OnClientEvent:Connect(showToast)

-- Shop
local shop = Instance.new("Frame")
style(shop, DARK, UDim2.fromScale(0.5, 0.5), UDim2.new(0.9, 0, 0.8, 0), gui)
shop.AnchorPoint = Vector2.new(0.5, 0.5)
shop.Visible = false
local limit = Instance.new("UISizeConstraint")
limit.MaxSize = Vector2.new(440, 480)
limit.Parent = shop
local title = newLabel(shop, "Shop", 26, DARK, UDim2.fromOffset(10, 8), UDim2.new(1, -70, 0, 40))
title.BackgroundTransparency = 1
local close = newButton(shop, "X", 20, PINK, UDim2.new(1, -50, 0, 8), UDim2.fromOffset(40, 40))
local list = Instance.new("ScrollingFrame")
list.BackgroundTransparency = 1
list.BorderSizePixel = 0
list.Position = UDim2.fromOffset(10, 56)
list.Size = UDim2.new(1, -20, 1, -66)
list.CanvasSize = UDim2.new()
list.AutomaticCanvasSize = Enum.AutomaticSize.Y
list.ScrollBarThickness = 6
list.Parent = shop
local layout = Instance.new("UIListLayout")
layout.Padding = UDim.new(0, 8)
layout.SortOrder = Enum.SortOrder.LayoutOrder
layout.Parent = list

local order = 0
local function addRow(name: string, description: string, id: number, infoType: Enum.InfoType, passKey: string?)
	order += 1
	local row = Instance.new("Frame")
	style(row, Color3.fromRGB(75, 55, 100), UDim2.new(), UDim2.new(1, -10, 0, 64), list)
	row.LayoutOrder = order
	local text = newLabel(row, name .. "\n" .. description, 16, DARK, UDim2.fromOffset(10, 4), UDim2.new(1, -140, 1, -8))
	text.BackgroundTransparency = 1
	text.TextXAlignment = Enum.TextXAlignment.Left
	local button = newButton(row, "Coming soon", 15, GREY, UDim2.new(1, -124, 0.5, -20), UDim2.fromOffset(114, 40))
	if id == 0 then
		return
	end

	local price = "Buy"
	local function update()
		local owned = passKey ~= nil and player:GetAttribute("Pass_" .. passKey) == true
		button.Text = if owned then "Owned" else price
		button.BackgroundColor3 = if owned then GREY else GREEN
	end
	update()
	if passKey then
		player:GetAttributeChangedSignal("Pass_" .. passKey):Connect(update)
	end
	task.spawn(function()
		local ok, info = pcall(function()
			return MarketplaceService:GetProductInfoAsync(id, infoType)
		end)
		if ok and info.PriceInRobux then
			price = info.PriceInRobux .. " Robux"
			update()
		end
	end)
	button.Activated:Connect(function()
		if passKey then
			if not player:GetAttribute("Pass_" .. passKey) then
				MarketplaceService:PromptGamePassPurchase(player, id)
			end
		else
			MarketplaceService:PromptProductPurchase(player, id)
		end
	end)
end

for _, pass in Config.Passes do
	addRow(pass.name, pass.description, pass.id, Enum.InfoType.GamePass, pass.key)
end
for _, product in Config.Products do
	addRow(product.name, "+$" .. Config.format(product.cash), product.id, Enum.InfoType.Product, nil)
end

shopButton.Activated:Connect(function()
	shop.Visible = not shop.Visible
end)
close.Activated:Connect(function()
	shop.Visible = false
end)

-- Rebirth resets the factory, so ask for a second click
local confirming = false
local function updateRebirth()
	if not confirming then
		local cost = player:GetAttribute("RebirthCost") or Config.RebirthBaseCost
		local m = player:GetAttribute("Multiplier") or 1
		rebirthButton.Text = "Rebirth $" .. Config.format(cost :: number) .. "\nEarning x" .. tostring(m)
	end
end
updateRebirth()
player:GetAttributeChangedSignal("RebirthCost"):Connect(updateRebirth)
player:GetAttributeChangedSignal("Multiplier"):Connect(updateRebirth)

local cash = player:WaitForChild("leaderstats"):WaitForChild("Cash") :: IntValue
local function updateCash()
	cashLabel.Text = "$" .. Config.format(cash.Value)
end
updateCash()
cash.Changed:Connect(updateCash)

rebirthButton.Activated:Connect(function()
	if confirming then
		confirming = false
		updateRebirth()
		rebirthRemote:FireServer()
		return
	end
	local cost = (player:GetAttribute("RebirthCost") or Config.RebirthBaseCost) :: number
	if cash.Value < cost then
		showToast("Rebirth costs $" .. Config.format(cost))
		return
	end
	confirming = true
	rebirthButton.Text = "Reset factory?\nClick again"
	task.delay(4, function()
		if confirming then
			confirming = false
			updateRebirth()
		end
	end)
end)
