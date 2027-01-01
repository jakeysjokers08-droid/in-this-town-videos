-- Change prices, payouts and Robux IDs here. You shouldn't need to touch the other scripts.
local Config = {}

export type Item = {
	id: string,
	name: string,
	price: number,
	requires: string?, -- item that must be owned before this pad appears
	kind: string, -- "dropper", "upgrader" or "decor"
	slot: number, -- position in the factory: droppers 1-5, upgraders 1-3, decor 1-4
	value: number?, -- droppers: cash per candy
	multiplier: number?, -- upgraders: multiplies candy value
	color: Color3?,
}

Config.DropInterval = 1.5 -- seconds between candies
Config.RebirthBaseCost = 500000 -- goes up by this much every rebirth
Config.RebirthBonus = 0.5 -- +50% cash per rebirth

Config.Items = {
	{ id = "dropper1", name = "Gumdrop Dropper", price = 0, kind = "dropper", slot = 1, value = 2, color = Color3.fromRGB(255, 90, 90) },
	{ id = "dropper2", name = "Mint Dropper", price = 60, requires = "dropper1", kind = "dropper", slot = 2, value = 4, color = Color3.fromRGB(110, 255, 190) },
	{ id = "walls", name = "Factory Walls", price = 200, requires = "dropper2", kind = "decor", slot = 1 },
	{ id = "upgrader1", name = "Sugar Coater (x1.5)", price = 400, requires = "dropper2", kind = "upgrader", slot = 1, multiplier = 1.5, color = Color3.fromRGB(255, 255, 255) },
	{ id = "dropper3", name = "Caramel Dropper", price = 800, requires = "upgrader1", kind = "dropper", slot = 3, value = 12, color = Color3.fromRGB(225, 140, 50) },
	{ id = "upgrader2", name = "Chocolate Dipper (x2)", price = 3000, requires = "dropper3", kind = "upgrader", slot = 2, multiplier = 2, color = Color3.fromRGB(120, 70, 40) },
	{ id = "canes", name = "Candy Cane Gate", price = 5000, requires = "walls", kind = "decor", slot = 2 },
	{ id = "dropper4", name = "Bubblegum Dropper", price = 8000, requires = "upgrader2", kind = "dropper", slot = 4, value = 40, color = Color3.fromRGB(255, 120, 210) },
	{ id = "fountain", name = "Chocolate Fountain", price = 20000, requires = "canes", kind = "decor", slot = 3 },
	{ id = "dropper5", name = "Rainbow Rock Dropper", price = 45000, requires = "dropper4", kind = "dropper", slot = 5, value = 150, color = Color3.fromRGB(130, 110, 255) },
	{ id = "upgrader3", name = "Golden Wrapper (x2)", price = 120000, requires = "dropper5", kind = "upgrader", slot = 3, multiplier = 2, color = Color3.fromRGB(255, 205, 50) },
	{ id = "lollipop", name = "Giant Lollipop", price = 300000, requires = "upgrader3", kind = "decor", slot = 4 },
} :: { Item }

-- ROBUX SHOP
-- Make these on create.roblox.com (your game > Monetization), then replace each 0 with the real ID.
-- While an ID is 0, the shop shows "Coming soon" and nothing can be bought.
-- Prices are set on the website, not here.

-- Game passes: bought once, kept forever.
Config.Passes = {
	{ key = "DoubleCash", id = 0, name = "2x Cash", description = "Every candy pays double" },
	{ key = "AutoCollect", id = 0, name = "Auto Collect", description = "Cash goes straight to you" },
	{ key = "Speed", id = 0, name = "Sugar Rush", description = "Run much faster" },
}

-- Developer products: can be bought again and again.
Config.Products = {
	{ id = 0, name = "Small Cash Pack", cash = 2500 },
	{ id = 0, name = "Big Cash Pack", cash = 25000 },
	{ id = 0, name = "Mega Cash Pack", cash = 250000 },
}

function Config.format(n: number): string
	for _, unit in { { 1e12, "T" }, { 1e9, "B" }, { 1e6, "M" }, { 1e3, "K" } } do
		local size, suffix = unit[1] :: number, unit[2] :: string
		if n >= size then
			return (string.gsub(string.format("%.2f", math.floor(n / size * 100) / 100), "%.?0+$", "")) .. suffix
		end
	end
	return tostring(math.floor(n))
end

return Config
