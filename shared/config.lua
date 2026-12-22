Config = {}

-- Every day a few of the 50 places in shared/locations.lua have a dealer. The same ones for everybody, also after a restart.
Config.DealersPerDay = 5     -- the game has 3
Config.Apart = 1000.0        -- metres between two dealers on the same day, as in the game
Config.NewDayHour = 6        -- the hour (0 to 23, UTC) at which the dealers move and the prices change

-- What dealers buy. Every dealer buys everything, and pays extra for one of them (premium).
-- min, max: dollars each; the price of the day lies between them. rsg-economy's fare multiplier is applied on top.
-- limit: how many one character can sell to one dealer a day. premium: how likely it is the one that pays extra (as in the game).
-- item: added to rsg-inventory when it does not exist yet. Change it later in the rsg-admin item editor.
Config.Products = {
    { name = 'weed_bag', min = 13, max = 18, limit = 20, premium = 30,
        item = { label = 'Bag of weed', weight = 5, stack = 50, description = 'A few grams in a small bag. Street dealers buy it.' } },
    { name = 'acid_tabs', min = 13, max = 18, limit = 20, premium = 35,
        item = { label = 'Acid tabs', weight = 1, stack = 50, description = 'A strip of printed paper in foil. Street dealers buy it.' } },
    { name = 'meth_bag', min = 24, max = 32, limit = 10, premium = 20,
        item = { label = 'Bag of meth', weight = 2, stack = 50, description = 'A small bag of crystals. Street dealers buy it.' } },
    { name = 'coke_bag', min = 32, max = 42, limit = 8, premium = 15,
        item = { label = 'Bag of cocaine', weight = 2, stack = 50, description = 'A small bag of white powder. Street dealers buy it.' } },
}
Config.PremiumFactor = 1.5   -- the game doubles the price
Config.PayTo = 'cash'        -- 'cash' or 'bank'

-- Somebody may see a deal and call the police.
Config.Police = {
    chance = 20,             -- percent for every deal, however much is sold in it (0: never)
    quiet = 60,              -- seconds before the same dealer can be reported again
    job = 'police',
    blip = { sprite = 51, colour = 47, scale = 1.0, seconds = 120 }, -- on their map; false for none
}
Config.BlockedJobs = { 'police', 'ambulance' } -- dealers do not talk to whoever is working one of these

-- Reputation for the first deal with each dealer a day (needs rsg-reputation): points per track. Negative numbers take reputation away. false for none.
Config.Reputation = { street = 2, citizen = -2 }

Config.UseTarget = true      -- rsg-target on the dealer; without it a prompt and the E key are used
Config.Distance = 2.0        -- metres from the dealer
Config.BlipRange = 500.0     -- a dealer shows on the map within this many metres (false: never, players have to find them)
Config.Blip = { sprite = 51, colour = 27, scale = 0.8 }

Config.Ace = 'rsg.admin'     -- permission for the staff command
Config.TestCommand = 'streetdealer' -- /streetdealer <1-50>: puts a dealer there until the day ends, clears what you sold there and sets a waypoint (false for none)

-- Discord log (rsg-core webhook channel "streetdealer").
Config.LogSale = true
Config.LogSaleMin = 0        -- only deals of at least this many dollars
Config.LogAdmin = true       -- the staff command
