local DataStoreService = game:GetService("DataStoreService")
local Debris = game:GetService("Debris")
local MarketplaceService = game:GetService("MarketplaceService")
local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Config"))

type Plot = { cf: CFrame, model: Model, items: Folder, pads: Folder, sign: TextLabel, cashLabel: TextLabel, owner: Player? }
type Data = { cash: number, rebirths: number, owned: { [string]: boolean }, receipts: { string } }
type Profile = { data: Data, plot: Plot, bank: number, canSave: boolean, passes: { [string]: boolean } }

local IS_STUDIO = RunService:IsStudio()
local BELT_SPEED = 9
local WALK_SPEED, FAST_WALK_SPEED = 16, 28

local profiles: { [Player]: Profile } = {}
local plots: { Plot } = {}
local itemById: { [string]: Config.Item } = {}
for _, item in Config.Items do
	itemById[item.id] = item
end

local notify = Instance.new("RemoteEvent")
notify.Name = "Notify"
notify.Parent = ReplicatedStorage
local rebirthRemote = Instance.new("RemoteEvent")
rebirthRemote.Name = "Rebirth"
rebirthRemote.Parent = ReplicatedStorage

-- Candy never bumps into players or other candy, so the belt can't jam.
PhysicsService:RegisterCollisionGroup("Candy")
PhysicsService:RegisterCollisionGroup("Players")
PhysicsService:CollisionGroupSetCollidable("Candy", "Candy", false)
PhysicsService:CollisionGroupSetCollidable("Candy", "Players", false)

---------------------------------------------------------------- building helpers

local function part(parent: Instance, cf: CFrame, size: Vector3, color: Color3, material: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function label(parent: BasePart, text: string, height: number, width: number): TextLabel
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromScale(width, width * 0.4)
	gui.StudsOffset = Vector3.new(0, height, 0)
	gui.MaxDistance = 120
	gui.Parent = parent
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.FredokaOne
	t.TextScaled = true
	t.TextColor3 = Color3.new(1, 1, 1)
	t.TextStrokeTransparency = 0
	t.Text = text
	t.Parent = gui
	return t
end

local function playerFromHit(hit: BasePart): Player?
	local character = hit:FindFirstAncestorOfClass("Model")
	return if character then Players:GetPlayerFromCharacter(character) else nil
end

---------------------------------------------------------------- money

local function multiplier(profile: Profile): number
	local m = 1 + profile.data.rebirths * Config.RebirthBonus
	return if profile.passes.DoubleCash then m * 2 else m
end

local function refresh(player: Player, profile: Profile)
	local stats = player:FindFirstChild("leaderstats")
	if stats then
		(stats:FindFirstChild("Cash") :: IntValue).Value = math.floor(profile.data.cash);
		(stats:FindFirstChild("Rebirths") :: IntValue).Value = profile.data.rebirths
	end
	player:SetAttribute("Multiplier", multiplier(profile))
	player:SetAttribute("RebirthCost", Config.RebirthBaseCost * (profile.data.rebirths + 1))
	profile.plot.cashLabel.Text = "Collect\n$" .. Config.format(profile.bank)
end

local function collect(player: Player, profile: Profile)
	if profile.bank > 0 then
		profile.data.cash += profile.bank
		profile.bank = 0
		refresh(player, profile)
	end
end

local function onCandyCollected(plot: Plot, candy: BasePart)
	local value = candy:GetAttribute("Value")
	if typeof(value) ~= "number" then
		return
	end
	candy:SetAttribute("Value", nil)
	candy:Destroy()
	local player = plot.owner
	local profile = player and profiles[player]
	if player and profile then
		profile.bank += value * multiplier(profile)
		if profile.passes.AutoCollect then
			collect(player, profile)
		else
			refresh(player, profile)
		end
	end
end

---------------------------------------------------------------- items

local function buildDropper(plot: Plot, model: Model, item: Config.Item)
	local x = -26 + (item.slot - 1) * 6
	local color = item.color or Color3.new(1, 1, 1)
	part(model, plot.cf * CFrame.new(x, 4.5, -26), Vector3.new(3, 9, 3), Color3.fromRGB(245, 245, 250))
	part(model, plot.cf * CFrame.new(x, 8, -22.5), Vector3.new(2, 2, 7), color)
	part(model, plot.cf * CFrame.new(x, 6.5, -20), Vector3.new(1.8, 1.5, 1.8), Color3.fromRGB(70, 70, 80))
	local cap = part(model, plot.cf * CFrame.new(x, 10, -26), Vector3.new(4, 4, 4), color, Enum.Material.Neon)
	cap.Shape = Enum.PartType.Ball

	task.spawn(function()
		while model.Parent do
			local candy = Instance.new("Part")
			candy.Size = Vector3.new(1.2, 1.2, 1.2)
			candy.Color = color
			candy.Material = Enum.Material.SmoothPlastic
			candy.CollisionGroup = "Candy"
			candy.CFrame = plot.cf * CFrame.new(x, 5, -20)
			candy:SetAttribute("Value", item.value or 1)
			candy.Parent = model
			candy:SetNetworkOwner(nil) -- the server moves candy, so exploiters can't
			Debris:AddItem(candy, 25)
			task.wait(Config.DropInterval)
		end
	end)
end

local function buildUpgrader(plot: Plot, model: Model, item: Config.Item)
	local x = 6 + (item.slot - 1) * 8
	local color = item.color or Color3.new(1, 1, 1)
	for _, z in { -23.5, -16.5 } do
		part(model, plot.cf * CFrame.new(x, 3.5, z), Vector3.new(2, 7, 1), color)
	end
	part(model, plot.cf * CFrame.new(x, 7.5, -20), Vector3.new(2, 1, 8), color)
	local beam = part(model, plot.cf * CFrame.new(x, 3.5, -20), Vector3.new(1, 6, 6), color, Enum.Material.Neon)
	beam.Transparency = 0.6
	beam.CanCollide = false
	local used = "Used_" .. item.id
	beam.Touched:Connect(function(hit)
		local value = hit:GetAttribute("Value")
		if typeof(value) == "number" and not hit:GetAttribute(used) then
			hit:SetAttribute(used, true)
			hit:SetAttribute("Value", value * (item.multiplier or 1))
			hit.Color = color
		end
	end)
end

local decor: { [string]: (Plot, Model) -> () } = {
	walls = function(plot, model)
		local pink = Color3.fromRGB(255, 180, 215)
		part(model, plot.cf * CFrame.new(0, 5, -34.5), Vector3.new(80, 10, 1), pink)
		part(model, plot.cf * CFrame.new(-39.5, 5, -10), Vector3.new(1, 10, 48), pink)
		part(model, plot.cf * CFrame.new(39.5, 5, -10), Vector3.new(1, 10, 48), pink)
	end,
	canes = function(plot, model)
		for _, x in { -12, 12 } do
			for i = 0, 7 do
				local color = if i % 2 == 0 then Color3.fromRGB(235, 50, 60) else Color3.new(1, 1, 1)
				part(model, plot.cf * CFrame.new(x, 1 + i * 2, 32), Vector3.new(2, 2, 2), color)
			end
		end
		part(model, plot.cf * CFrame.new(0, 17, 32), Vector3.new(26, 2, 2), Color3.fromRGB(235, 50, 60))
	end,
	fountain = function(plot, model)
		local brown = Color3.fromRGB(105, 60, 35)
		for i, width in { 12, 8, 4 } do
			local tier = part(model, plot.cf * CFrame.new(-26, i * 2 - 1, 18) * CFrame.Angles(0, 0, math.pi / 2), Vector3.new(2, width, width), brown)
			tier.Shape = Enum.PartType.Cylinder
		end
	end,
	lollipop = function(plot, model)
		part(model, plot.cf * CFrame.new(26, 9, 18), Vector3.new(1.5, 18, 1.5), Color3.new(1, 1, 1))
		for i, width in { 16, 11, 6 } do
			local color = if i == 2 then Color3.new(1, 1, 1) else Color3.fromRGB(255, 80, 170)
			local disc = part(model, plot.cf * CFrame.new(26, 24, 18) * CFrame.Angles(0, math.pi / 2, 0), Vector3.new(1 + i, width, width), color)
			disc.Shape = Enum.PartType.Cylinder
		end
	end,
}

local function buildItem(plot: Plot, item: Config.Item)
	local model = Instance.new("Model")
	model.Name = item.id
	model.Parent = plot.items
	if item.kind == "dropper" then
		buildDropper(plot, model, item)
	elseif item.kind == "upgrader" then
		buildUpgrader(plot, model, item)
	elseif decor[item.id] then
		decor[item.id](plot, model)
	end
end

local lastWarning: { [Player]: number } = {}
local showPads: (Player, Profile) -> ()

local function buy(player: Player, profile: Profile, item: Config.Item)
	local data = profile.data
	if data.owned[item.id] or (item.requires and not data.owned[item.requires]) then
		return
	end
	if data.cash < item.price then
		if os.clock() - (lastWarning[player] or 0) > 2 then
			lastWarning[player] = os.clock()
			notify:FireClient(player, "You need $" .. Config.format(item.price - data.cash) .. " more")
		end
		return
	end
	data.cash -= item.price
	data.owned[item.id] = true
	buildItem(profile.plot, item)
	refresh(player, profile)
	showPads(player, profile)
	notify:FireClient(player, "Unlocked " .. item.name .. "!")
end

showPads = function(player: Player, profile: Profile)
	local plot = profile.plot
	for _, item in Config.Items do
		local owned = profile.data.owned
		local available = not owned[item.id] and (item.requires == nil or owned[item.requires] == true)
		local existing = plot.pads:FindFirstChild(item.id)
		if existing and not available then
			existing:Destroy()
		elseif available and not existing then
			local x, z = -26 + (item.slot - 1) * 6, -10
			if item.kind == "upgrader" then
				x = 6 + (item.slot - 1) * 8
			elseif item.kind == "decor" then
				x, z = -15 + (item.slot - 1) * 10, 6
			end
			local pad = part(plot.pads, plot.cf * CFrame.new(x, 0.2, z), Vector3.new(4, 0.4, 4), Color3.fromRGB(80, 230, 110), Enum.Material.Neon)
			pad.Name = item.id
			label(pad, item.name .. "\n" .. (if item.price == 0 then "FREE" else "$" .. Config.format(item.price)), 3, 6)
			pad.Touched:Connect(function(hit)
				if playerFromHit(hit) == player and profiles[player] == profile then
					buy(player, profile, item)
				end
			end)
		end
	end
end

---------------------------------------------------------------- plots

local function createPlot(index: number, cf: CFrame)
	local model = Instance.new("Model")
	model.Name = "Plot" .. index
	model.Parent = workspace
	part(model, cf * CFrame.new(0, -0.5, 0), Vector3.new(80, 1, 70), Color3.fromRGB(250, 235, 245))

	local belt = part(model, cf * CFrame.new(0, 0.5, -20), Vector3.new(60, 1, 5), Color3.fromRGB(70, 70, 80))
	belt.AssemblyLinearVelocity = cf.RightVector * BELT_SPEED
	for _, z in { -22.75, -17.25 } do
		part(model, cf * CFrame.new(0, 0.9, z), Vector3.new(60, 1.8, 0.5), Color3.fromRGB(255, 120, 180))
	end
	local bin = part(model, cf * CFrame.new(32, 2.5, -20), Vector3.new(4, 5, 7), Color3.fromRGB(120, 90, 220))
	local cashPad = part(model, cf * CFrame.new(33, 0.2, -10), Vector3.new(6, 0.4, 6), Color3.fromRGB(255, 215, 60), Enum.Material.Neon)
	local post = part(model, cf * CFrame.new(0, 5, 34), Vector3.new(1, 1, 1), Color3.new(1, 1, 1))
	post.Transparency = 1
	post.CanCollide = false

	local items = Instance.new("Folder")
	items.Name = "Items"
	items.Parent = model
	local pads = Instance.new("Folder")
	pads.Name = "Pads"
	pads.Parent = model

	local plot: Plot = {
		cf = cf, model = model, items = items, pads = pads,
		sign = label(post, "Empty Factory", 7, 20),
		cashLabel = label(cashPad, "Collect\n$0", 4, 7),
		owner = nil,
	}
	bin.Touched:Connect(function(hit)
		onCandyCollected(plot, hit)
	end)
	cashPad.Touched:Connect(function(hit)
		local player = playerFromHit(hit)
		local profile = player and profiles[player]
		if player and profile and plot.owner == player then
			collect(player, profile)
		end
	end)
	table.insert(plots, plot)
end

for i, x in { -110, 0, 110 } do
	createPlot(i, CFrame.new(x, 1, -65))
	createPlot(i + 3, CFrame.new(x, 1, 65) * CFrame.Angles(0, math.pi, 0))
end

---------------------------------------------------------------- saving

local store: DataStore? = nil
do
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore("CandyTycoon_v1")
	end)
	if ok then
		store = result
	else
		warn("Saving is off until the game is published:", result)
	end
end

-- Returns the saved data and whether saving is safe. Returns nil if loading failed.
local function load(player: Player): (Data?, boolean)
	local fresh: Data = { cash = 0, rebirths = 0, owned = {}, receipts = {} }
	if not store then
		return fresh, false
	end
	for attempt = 1, 3 do
		local ok, saved = pcall(function()
			return (store :: DataStore):GetAsync("player_" .. player.UserId)
		end)
		if ok then
			if typeof(saved) == "table" then
				fresh.cash = saved.cash or 0
				fresh.rebirths = saved.rebirths or 0
				fresh.owned = saved.owned or {}
				fresh.receipts = saved.receipts or {}
			end
			return fresh, true
		end
		warn("Load failed:", saved)
		if IS_STUDIO then
			return fresh, false
		end
		task.wait(attempt * 2)
	end
	return nil, false
end

local function save(player: Player, profile: Profile): boolean
	if not store or not profile.canSave then
		return false
	end
	local ok, err = pcall(function()
		(store :: DataStore):UpdateAsync("player_" .. player.UserId, function()
			return profile.data
		end)
	end)
	if not ok then
		warn("Save failed:", err)
	end
	return ok
end

---------------------------------------------------------------- Robux purchases

local function applySpeed(player: Player, profile: Profile)
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.WalkSpeed = if profile.passes.Speed then FAST_WALK_SPEED else WALK_SPEED
	end
end

local function grantPass(player: Player, profile: Profile, key: string)
	profile.passes[key] = true
	player:SetAttribute("Pass_" .. key, true)
	applySpeed(player, profile)
	refresh(player, profile)
end

local function ownsPass(player: Player, passId: number): boolean
	local ok, owns = pcall(function()
		return MarketplaceService:UserOwnsGamePassAsync(player.UserId, passId)
	end)
	return ok and owns
end

MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(playerInstance, passId, purchased)
	local player = playerInstance :: Player
	local profile = profiles[player]
	if not purchased or not profile then
		return
	end
	for _, pass in Config.Passes do
		if pass.id ~= 0 and pass.id == passId then
			-- Exploiters can fake this event, so confirm with Roblox before granting.
			for _ = 1, 12 do
				if IS_STUDIO or ownsPass(player, passId) then
					if profiles[player] == profile then
						grantPass(player, profile, pass.key)
						notify:FireClient(player, pass.name .. " is active. Thank you!")
					end
					return
				end
				task.wait(5)
			end
			notify:FireClient(player, "Rejoin the game to activate " .. pass.name)
		end
	end
end)

-- Roblox keeps retrying until this returns PurchaseGranted, so only say that once the cash is saved.
MarketplaceService.ProcessReceipt = function(receipt)
	local player = Players:GetPlayerByUserId(receipt.PlayerId)
	local profile = player and profiles[player]
	if not player or not profile then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local data = profile.data
	if not table.find(data.receipts, receipt.PurchaseId) then
		local product = nil
		for _, p in Config.Products do
			if p.id ~= 0 and p.id == receipt.ProductId then
				product = p
			end
		end
		if not product then
			warn("Unknown product bought:", receipt.ProductId)
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		data.cash += product.cash
		table.insert(data.receipts, receipt.PurchaseId)
		if #data.receipts > 100 then
			table.remove(data.receipts, 1)
		end
		refresh(player, profile)
		notify:FireClient(player, "+$" .. Config.format(product.cash) .. ". Thank you!")
	end
	if save(player, profile) or (IS_STUDIO and not profile.canSave) then
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end
	return Enum.ProductPurchaseDecision.NotProcessedYet
end

---------------------------------------------------------------- rebirth

rebirthRemote.OnServerEvent:Connect(function(player)
	local profile = profiles[player]
	if not profile then
		return
	end
	local cost = Config.RebirthBaseCost * (profile.data.rebirths + 1)
	if profile.data.cash < cost then
		notify:FireClient(player, "Rebirth costs $" .. Config.format(cost))
		return
	end
	profile.data.cash = 0
	profile.data.rebirths += 1
	profile.data.owned = {}
	profile.bank = 0
	profile.plot.items:ClearAllChildren()
	profile.plot.pads:ClearAllChildren()
	refresh(player, profile)
	showPads(player, profile)
	notify:FireClient(player, "Rebirth! You now earn x" .. multiplier(profile) .. " cash")
end)

---------------------------------------------------------------- joining and leaving

local function onCharacter(player: Player, profile: Profile, character: Model)
	local function setGroup(d: Instance)
		if d:IsA("BasePart") then
			d.CollisionGroup = "Players"
		end
	end
	for _, d in character:GetDescendants() do
		setGroup(d)
	end
	character.DescendantAdded:Connect(setGroup)
	character:WaitForChild("Humanoid", 10)
	applySpeed(player, profile)
	task.wait(0.1) -- let Roblox finish its own spawn placement first
	if character.Parent then
		character:PivotTo(profile.plot.cf * CFrame.new(0, 4, 22))
	end
end

local function releasePlot(plot: Plot)
	plot.items:ClearAllChildren()
	plot.pads:ClearAllChildren()
	plot.sign.Text = "Empty Factory"
	plot.cashLabel.Text = "Collect\n$0"
	plot.owner = nil
end

local function onJoin(player: Player)
	local plot: Plot? = nil
	for _, candidate in plots do
		if not candidate.owner then
			plot = candidate
			break
		end
	end
	if not plot then
		player:Kick("This server is full. Please join another one.")
		return
	end
	plot.owner = player

	local data, canSave = load(player)
	if not data then
		releasePlot(plot)
		player:Kick("Your save couldn't be loaded. Please rejoin. Your progress is safe.")
		return
	end
	if player.Parent ~= Players then
		releasePlot(plot)
		return
	end

	local stats = Instance.new("Folder")
	stats.Name = "leaderstats"
	for _, name in { "Cash", "Rebirths" } do
		local v = Instance.new("IntValue")
		v.Name = name
		v.Parent = stats
	end
	stats.Parent = player

	local profile: Profile = { data = data, plot = plot, bank = 0, canSave = canSave, passes = {} }
	profiles[player] = profile
	plot.sign.Text = player.DisplayName .. "'s Candy Factory"
	for _, item in Config.Items do
		if data.owned[item.id] then
			buildItem(plot, item)
		end
	end
	refresh(player, profile)
	showPads(player, profile)

	player.CharacterAdded:Connect(function(character)
		onCharacter(player, profile, character)
	end)
	if player.Character then
		task.spawn(onCharacter, player, profile, player.Character)
	end

	for _, pass in Config.Passes do
		if pass.id ~= 0 and ownsPass(player, pass.id) and profiles[player] == profile then
			grantPass(player, profile, pass.key)
		end
	end
end

Players.PlayerAdded:Connect(onJoin)
for _, player in Players:GetPlayers() do
	task.spawn(onJoin, player)
end

Players.PlayerRemoving:Connect(function(player)
	local profile = profiles[player]
	lastWarning[player] = nil
	if profile then
		collect(player, profile)
		profiles[player] = nil
		releasePlot(profile.plot)
		save(player, profile)
	end
end)

task.spawn(function()
	while task.wait(120) do
		for player, profile in table.clone(profiles) do
			if profiles[player] == profile then
				save(player, profile)
			end
		end
	end
end)

game:BindToClose(function()
	local waiting = 0
	for player, profile in table.clone(profiles) do
		waiting += 1
		task.spawn(function()
			collect(player, profile)
			save(player, profile)
			waiting -= 1
		end)
	end
	while waiting > 0 do
		task.wait()
	end
end)
