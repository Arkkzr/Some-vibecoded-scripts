local GAME_ID = 450749276

local okGame, gameId = pcall(function()
    return game.GameId
end)
if not okGame or tonumber(gameId) ~= GAME_ID then
    pcall(function()
        notify("This script only works in Catastrophia.", "Wrong game", 4)
    end)
    return
end

local settings = {
    maxDistance = 2000,
    showMilitaryCrate = false,
    showLoot = false,
    showResources = false,
    showSleepers = false,
    showSleepingBags = false,
    resolveNames = false,
    showAnimals = false,
    showSoldiers = false,
    showSoldierHP = true,
    showMonsters = false,
    showChestSmall = false,
    showChestLarge = false,
    showChestPrivate = false,
    showChestStrong = false,
    showProtectionSigns = false,
    showRaidLogger = false,
    showTripBomb = false,
    showDoors = false,
    showDoorHP = true,
    doorMaxDistance = 500,
    resourceFilter = { "StoneOre", "IronOre", "SulfurOre", "Barrel", "Golden berry", "Grass" },
    animalFilter = { "Pig", "Wolf", "Bear", "Alligator", "Chicken" },
    monsterFilter = { "Zombie", "Ghost" },
    showPlayers = false,
    aimEnabled = false,
    aimDistance = 600,
    aimFovShow = true,
    aimFov = 120,
    aimSmooth = 15,
    aimPredict = 55,
    playerName = true,
    playerBox = true,
    playerHealth = true,
    playerHealthText = true,
    playerDistance = true,
    playerMaxDistance = 5000,
    colorPlayerName = "ebebf0",
    colorPlayerBox = "00e5ff",
    colorPlayerHealth = "7cff4d",
    colorPlayerHealthText = "7cff4d",
    colorPlayerDistance = "ffd24d",
    menuKey = 0xA1,
    accent = "407cbe",
    menuFont = "system",
    lang = "en",
    langScope = { "Menu", "ESP" },
    animOff = false,
    blockInput = false,
    scoreboard = false,
    scoreboardLocal = true,
    funcBinds = "",
    bindListX = 24,
    bindListY = 140,
    showBindList = true,
    showTooltips = false,
    tooltipDelay = 0.5,
    colorScoreboardLocal = "ff8c42",
    lootColors = {},
    lootHidden = {},
    playerList = {},
    colorWhitelist = "5fa8ff",
    colorHighPriority = "ff4d4d",
    colorSoldier = "ff0000",
    colorResStoneOre = "c8c8c8",
    colorResIronOre = "c89632",
    colorResSulfurOre = "ffff00",
    colorResBarrel = "ff8c00",
    colorResGoldenBerry = "ffcd28",
    colorResGrass = "228b22",
    colorAnimalPig = "ffb6c1",
    colorAnimalWolf = "c8c8c8",
    colorAnimalBear = "8b4513",
    colorAnimalAlligator = "009600",
    colorAnimalChicken = "ffc864",
    colorMonsterZombie = "90ee90",
    colorMonsterGhost = "c8c8c8",
}

local SAVE_FILE = "Catastrophia_saved_settings.txt"
local settingsDirty = false

local function loadSettings()
    local okFile, hasFile = pcall(function()
        return isfile(SAVE_FILE)
    end)
    if not okFile or not hasFile then
        return
    end
    local okRead, data = pcall(function()
        return readfile(SAVE_FILE)
    end)
    if not okRead or type(data) ~= "string" then
        return
    end
    for line in string.gmatch(data, "[^\r\n]+") do
        local key, kind, raw = string.match(line, "^([%w_]+)=(%a):(.*)$")
        if key and kind and settings[key] ~= nil then
            local current = settings[key]
            if kind == "b" and type(current) == "boolean" then
                settings[key] = raw == "true"
            elseif kind == "n" and type(current) == "number" then
                local num = tonumber(raw)
                if num then
                    settings[key] = num
                end
            elseif kind == "s" and type(current) == "string" then
                settings[key] = raw
            elseif kind == "t" and type(current) == "table" then
                local list = {}
                for part in string.gmatch(raw, "[^,]+") do
                    list[#list + 1] = part
                end
                settings[key] = list
            end
        end
    end
    if settings.menuFont ~= "system" and settings.menuFont ~= "mono" then
        settings.menuFont = "system"
    end
end

local function saveSettings()
    local lines = {}
    for key, value in pairs(settings) do
        local t = type(value)
        if t == "boolean" then
            lines[#lines + 1] = key .. "=b:" .. (value and "true" or "false")
        elseif t == "number" then
            lines[#lines + 1] = key .. "=n:" .. tostring(value)
        elseif t == "string" then
            lines[#lines + 1] = key .. "=s:" .. value
        elseif t == "table" then
            lines[#lines + 1] = key .. "=t:" .. table.concat(value, ",")
        end
    end
    table.sort(lines)
    pcall(function()
        writefile(SAVE_FILE, table.concat(lines, "\n") .. "\n")
    end)
    settingsDirty = false
end

loadSettings()
saveSettings()

local STATE = { alive = true, drawings = {}, conn = nil }
local STATE_ENV = getfenv(0)
local prevState = STATE_ENV.__catastrophiaState
if prevState then
    prevState.alive = false
    if prevState.conn then
        pcall(function()
            prevState.conn:Disconnect()
        end)
        prevState.conn = nil
    end
    if prevState.releaseInputBlock then
        pcall(prevState.releaseInputBlock)
        prevState.releaseInputBlock = nil
    end
    local oldDrawings = prevState.drawings
    prevState.drawings = nil
    if oldDrawings then
        pcall(function()
            task.wait(0.15)
        end)
        for i = 1, #oldDrawings do
            pcall(function()
                oldDrawings[i]:Remove()
            end)
        end
    end
end
STATE_ENV.__catastrophiaState = STATE

local function dnew(kind)
    local obj = Drawing.new(kind)
    if not obj then
        return nil
    end
    STATE.drawings[#STATE.drawings + 1] = obj
    return obj
end

local ANIMAL_COLORS = {
    ["Pig"] = Color3.fromRGB(255, 182, 193),
    ["Wolf"] = Color3.fromRGB(200, 200, 200),
    ["Bear"] = Color3.fromRGB(139, 69, 19),
    ["Alligator"] = Color3.fromRGB(0, 150, 0),
    ["Chicken"] = Color3.fromRGB(255, 200, 100),
}
ANIMAL_COLORS.keys = {
    ["Pig"] = "colorAnimalPig",
    ["Wolf"] = "colorAnimalWolf",
    ["Bear"] = "colorAnimalBear",
    ["Alligator"] = "colorAnimalAlligator",
    ["Chicken"] = "colorAnimalChicken",
}

local MONSTER_COLORS = {
    ["Zombie"] = Color3.fromRGB(144, 238, 144),
    ["Ghost"] = Color3.fromRGB(200, 200, 200),
}
MONSTER_COLORS.keys = {
    ["Zombie"] = "colorMonsterZombie",
    ["Ghost"] = "colorMonsterGhost",
}
MONSTER_COLORS.options = { "Zombie", "Ghost" }

local RESOURCE_COLORS = {
    ["StoneOre"] = Color3.fromRGB(200, 200, 200),
    ["IronOre"] = Color3.fromRGB(200, 150, 50),
    ["SulfurOre"] = Color3.fromRGB(255, 255, 0),
    ["Barrel"] = Color3.fromRGB(255, 140, 0),
    ["Golden berry"] = Color3.fromRGB(255, 205, 40),
    ["Grass"] = Color3.fromRGB(34, 139, 34),
}

local RESOURCE_COLOR_KEYS = {
    ["StoneOre"] = "colorResStoneOre",
    ["IronOre"] = "colorResIronOre",
    ["SulfurOre"] = "colorResSulfurOre",
    ["Barrel"] = "colorResBarrel",
    ["Golden berry"] = "colorResGoldenBerry",
    ["Grass"] = "colorResGrass",
}

local function parseHexColor(hex, dr, dg, db)
    if type(hex) == "string" then
        local r, g, b = string.match(hex, "^(%x%x)(%x%x)(%x%x)$")
        if r then
            return tonumber(r, 16), tonumber(g, 16), tonumber(b, 16)
        end
    end
    return dr or 255, dg or 255, db or 255
end

local USEFUL_ITEMS = {
    ["ChestStrong"] = Color3.fromRGB(255, 0, 0),
    ["ChestTrade"] = Color3.fromRGB(255, 0, 0),
    ["ChestLarge"] = Color3.fromRGB(255, 165, 0),
    ["Medkit"] = Color3.fromRGB(255, 165, 0),
    ["RepairHammer"] = Color3.fromRGB(255, 131, 244),
    ["SmgAmmo"] = Color3.fromRGB(255, 165, 0),
    ["MilitaryPants"] = Color3.fromRGB(255, 165, 0),
    ["WaterBottle"] = Color3.fromRGB(0, 150, 255),
    ["IronAxe"] = Color3.fromRGB(255, 0, 0),
    ["Steak"] = Color3.fromRGB(200, 100, 50),
    ["IronPickAxe"] = Color3.fromRGB(255, 0, 0),
    ["Sulfur"] = Color3.fromRGB(255, 165, 0),
    ["Ectoplasm"] = Color3.fromRGB(0, 200, 255),
    ["CrateKey"] = Color3.fromRGB(255, 0, 0),
    ["PistolAmmo"] = Color3.fromRGB(255, 165, 0),
    ["MetalDoor"] = Color3.fromRGB(255, 0, 0),
    ["PajamaShirt"] = Color3.fromRGB(255, 0, 0),
    ["PajamaPants"] = Color3.fromRGB(255, 0, 0),
    ["KevlarShirt"] = Color3.fromRGB(255, 0, 0),
    ["AssaultRifle"] = Color3.fromRGB(255, 0, 0),
    ["Revolver"] = Color3.fromRGB(255, 0, 0),
    ["Shotgun"] = Color3.fromRGB(255, 0, 0),
    ["Dynamite"] = Color3.fromRGB(255, 0, 0),
    ["ShotgunAmmo"] = Color3.fromRGB(255, 165, 0),
    ["MilitaryShirt"] = Color3.fromRGB(255, 165, 0),
    ["Iron"] = Color3.fromRGB(255, 0, 0),
    ["Foundation"] = Color3.fromRGB(255, 131, 244),
    ["Door"] = Color3.fromRGB(255, 131, 244),
    ["Doorway"] = Color3.fromRGB(255, 131, 244),
    ["Wall"] = Color3.fromRGB(255, 131, 244),
    ["Window"] = Color3.fromRGB(255, 131, 244),
    ["Ceiling"] = Color3.fromRGB(255, 131, 244),
    ["StoneWall"] = Color3.fromRGB(255, 131, 244),
    ["StoneDoorway"] = Color3.fromRGB(255, 131, 244),
    ["StoneCeiling"] = Color3.fromRGB(255, 131, 244),
    ["StoneWindow"] = Color3.fromRGB(255, 131, 244),
    ["DarekMaly"] = Color3.fromRGB(110, 225, 140),
    ["DarekStredni"] = Color3.fromRGB(255, 215, 95),
    ["DarekVelky"] = Color3.fromRGB(255, 70, 70),
    ["Stone"] = Color3.fromRGB(160, 160, 165),
    ["Wood"] = Color3.fromRGB(170, 120, 70),
    ["IronOre"] = Color3.fromRGB(200, 150, 50),
    ["SulfurOre"] = Color3.fromRGB(255, 255, 0),
    ["XmasShirt"] = Color3.fromRGB(220, 50, 50),
    ["XmasPants"] = Color3.fromRGB(50, 170, 80),
    ["Snowball"] = Color3.fromRGB(200, 230, 255),
    ["XmasLights"] = Color3.fromRGB(255, 200, 80),
    ["Seeds"] = Color3.fromRGB(210, 180, 100),
    ["Gingerbread"] = Color3.fromRGB(190, 120, 70),
    ["Grass"] = Color3.fromRGB(34, 139, 34),
    ["Berry"] = Color3.fromRGB(200, 60, 90),
    ["Meat"] = Color3.fromRGB(220, 90, 90),
    ["Fat"] = Color3.fromRGB(240, 230, 170),
    ["Hide"] = Color3.fromRGB(150, 100, 60),
}

local LOOT_DISPLAY = {
    ["DarekMaly"] = "Small Gift",
    ["DarekStredni"] = "Medium Gift",
    ["DarekVelky"] = "Big Gift",
    ["Door"] = "WoodenDoor",
    ["Doorway"] = "WoodenDoorway",
    ["Wall"] = "WoodenWall",
    ["Window"] = "WoodenWindow",
    ["Ceiling"] = "WoodenCeiling",
}

local CHEST_COLORS = {
    ["ChestSmall"] = Color3.fromRGB(255, 215, 0),
    ["ChestLarge"] = Color3.fromRGB(255, 200, 0),
    ["ChestPrivate"] = Color3.fromRGB(255, 180, 0),
    ["ChestStrong"] = Color3.fromRGB(255, 160, 0),
}

local DOOR_COLORS = {
    ["Door"] = Color3.fromRGB(255, 200, 100),
    ["MetalDoor"] = Color3.fromRGB(200, 200, 255),
}

local LOOT_CATEGORIES = {
    {
        name = "Tools",
        items = {
            "Rock", "Torch", "RepairHammer", "BoxLabel", "StoneAxe", "StonePickAxe",
            "IronAxe", "IronPickAxe", "Binocular", "Ladder", "TripBomb", "Lock",
        },
    },
    {
        name = "Building",
        items = {
            "Foundation", "Stairs", "Door", "MetalDoor", "Wall", "Window", "Doorway", "Ceiling",
            "StoneWall", "StoneWindow", "StoneDoorway", "StoneCeiling", "Ramp", "Roof", "Fence", "StoneFence",
        },
    },
    {
        name = "Items",
        items = {
            "Campfire", "Furnace", "SleepingBag", "ProtectingSign",
            "ChestSmall", "ChestLarge", "ChestPrivate", "ChestStrong", "ChestTrade",
            "Planter", "RaidLogger", "Clock", "Lantern", "Mirror",
        },
    },
    {
        name = "Materials",
        items = {
            "Cloth", "String", "Bandage", "Medkit", "Gunpowder", "Fat", "Hide", "Iron", "Sulfur",
            "Stone", "Wood", "IronOre", "SulfurOre", "Grass",
        },
    },
    {
        name = "Clothing",
        items = {
            "RaggedShirt", "RaggedPants", "MilitaryShirt", "MilitaryPants",
            "KevlarShirt", "KevlarPants", "PajamaShirt", "PajamaPants",
            "XmasShirt", "XmasPants",
        },
    },
    {
        name = "Weapons",
        items = {
            "Bow", "Arrow", "Crossbow", "Bolt", "Revolver", "PistolAmmo",
            "Shotgun", "ShotgunAmmo", "SubmachineGun", "SmgAmmo", "AssaultRifle", "RifleAmmo",
            "Grenade", "Dynamite",
        },
    },
    {
        name = "Other",
        items = {
            "WaterBottle", "Steak", "Meat", "Ectoplasm", "CrateKey",
            "Snowball", "XmasLights", "Seeds",
            "DarekMaly", "DarekStredni", "DarekVelky",
            "Gingerbread", "Berry",
        },
    },
}

local IGNORED_ITEMS = {}

local WORKSPACE = game.Workspace
local player = game.Players.LocalPlayer
local mouse = player and player:GetMouse()
local localName = player and player.Name

local espData = {}
local targets = {}
local buildTargets = nil
local scanPlayerPos = nil
local cachedPlayerPos = nil
local lastPlayerPosAt = 0
local dirty = true
local lastScan = 0
local charactersFolder = nil

local LABEL_Y_OFFSET = -12
local SOLDIER_Y_OFFSET = -12
local RESCAN_INTERVAL = 2
local RENDER_INTERVAL = 1 / 120
local lastRenderAt = 0
local doorCache = {}
local lastDoorScan = 0
local scanCo = nil
local scanBudget = 0
local SCAN_CHUNK = 24

local function scanYield()
    scanBudget = scanBudget + 1
    if scanBudget >= SCAN_CHUNK then
        scanBudget = 0
        coroutine.yield()
    end
end

local camX, camY, camZ = 0, 0, 0
local lookX, lookY, lookZ = 0, 0, -1
local rightX, rightY, rightZ = 1, 0, 0
local upX, upY, upZ = 0, 1, 0
local viewX, viewY = 1920, 1080
local tanHalf = 0.5
local tanAspect = 0.8
local fovDeg = 70

local function refreshCamera()
    local camera = WORKSPACE.CurrentCamera
    if not camera then
        return false
    end
    local cf = camera.CFrame
    local pos = cf.Position
    camX, camY, camZ = pos.X, pos.Y, pos.Z
    local look = cf.LookVector
    lookX, lookY, lookZ = look.X, look.Y, look.Z
    local right = cf.RightVector
    rightX, rightY, rightZ = right.X, right.Y, right.Z
    local up = cf.UpVector
    upX, upY, upZ = up.X, up.Y, up.Z
    local vp = camera.ViewportSize
    viewX, viewY = vp.X, vp.Y
    local fov = camera.FieldOfView
    if type(fov) == "number" and fov > 1 and fov < 179 then
        fovDeg = fov
    end
    tanHalf = math.tan(math.rad(fovDeg) / 2)
    tanAspect = tanHalf * (viewX / viewY)
    return true
end

local function projectPoint(px, py, pz)
    local dx, dy, dz = px - camX, py - camY, pz - camZ
    local zc = dx * lookX + dy * lookY + dz * lookZ
    if zc <= 0.15 then
        return nil, nil, false
    end
    local invZ = 1 / zc
    local xc = dx * rightX + dy * rightY + dz * rightZ
    local yc = dx * upX + dy * upY + dz * upZ
    return viewX * 0.5 + (xc * invZ / tanAspect) * viewX * 0.5,
           viewY * 0.5 - (yc * invZ / tanHalf) * viewY * 0.5,
           true
end

local function sanePos(pos)
    if not pos then
        return false
    end
    local x, y, z = pos.X, pos.Y, pos.Z
    if x ~= x or y ~= y or z ~= z then
        return false
    end
    if math.abs(x) > 1000000 or math.abs(y) > 1000000 or math.abs(z) > 1000000 then
        return false
    end
    return true
end

local function distSq3(ax, ay, az, bx, by, bz)
    local dx, dy, dz = ax - bx, ay - by, az - bz
    return dx * dx + dy * dy + dz * dz
end

local function childrenOf(inst)
    if not inst then
        return {}
    end
    local kids = inst:GetChildren()
    if kids then
        return kids
    end
    return {}
end

local function findFirst(parent, name)
    if not parent then
        return nil
    end
    return parent:FindFirstChild(name)
end

local function isPart(inst)
    if not inst then
        return false
    end
    return inst:IsA("BasePart") == true
end

local function partFrom(model, preferredName)
    if not model then
        return nil
    end
    if preferredName then
        local preferred = findFirst(model, preferredName)
        if isPart(preferred) then
            return preferred
        end
    end
    if model:IsA("Model") then
        local primary = model.PrimaryPart
        if isPart(primary) then
            return primary
        end
    end
    local kids = childrenOf(model)
    for i = 1, #kids do
        if isPart(kids[i]) then
            return kids[i]
        end
    end
    return nil
end

local function addTarget(part, text, color, dynamic, maxDist, yOffset, hpPart)
    if not part then
        return
    end
    local list = buildTargets or targets
    if #list >= 500 and dynamic ~= true then
        return
    end
    local entry = {
        part = part,
        text = text,
        color = color,
        colorKey = color.R .. "," .. color.G .. "," .. color.B,
        dynamic = dynamic == true,
        maxDist = maxDist,
        yOffset = yOffset or LABEL_Y_OFFSET,
        hpPart = hpPart,
    }
    if not entry.dynamic then
        local pos = part.Position
        if sanePos(pos) then
            entry.pos = pos
            if scanPlayerPos then
                local limit = maxDist or settings.maxDistance
                if limit and limit > 0 then
                    local reach = limit + 100
                    if distSq3(scanPlayerPos.X, scanPlayerPos.Y, scanPlayerPos.Z, pos.X, pos.Y, pos.Z) > reach * reach then
                        return
                    end
                end
            end
        else
            return
        end
    end
    list[#list + 1] = entry
end

local NAMES_FILE = "Catastrophia_names_cache.txt"
local NS = {
    cache = {},
    queue = {},
    queued = {},
    retry = {},
    attempts = {},
    dead = {},
    writes = 0,
    delay = 1,
}

local function loadNameCache()
    local okFile, hasFile = pcall(function()
        return isfile(NAMES_FILE)
    end)
    if not okFile or not hasFile then
        return
    end
    local okRead, data = pcall(function()
        return readfile(NAMES_FILE)
    end)
    if not okRead or type(data) ~= "string" then
        return
    end
    for line in string.gmatch(data, "[^\r\n]+") do
        local id, name = string.match(line, "^(%d+)=(.*)$")
        if id and name and #name > 0 then
            NS.cache[id] = name
        end
    end
end

local function saveNameCache()
    local lines = {}
    for id, name in pairs(NS.cache) do
        lines[#lines + 1] = id .. "=" .. name
    end
    table.sort(lines)
    NS.writes = 0
    pcall(function()
        writefile(NAMES_FILE, table.concat(lines, "\n") .. "\n")
    end)
end

local function requestName(id)
    if STATE.bindActive("resolveNames") ~= true then
        return
    end
    if NS.cache[id] or NS.queued[id] or NS.dead[id] or NS.retry[id] then
        return
    end
    if #NS.queue > 500 then
        return
    end
    NS.queued[id] = true
    NS.queue[#NS.queue + 1] = id
end

local function modelUserId(model)
    local raw = model.Name
    if type(raw) ~= "string" then
        return nil
    end
    return string.match(raw, "^%s*(%d+)%s*$")
end

local function playerLabel(model, fallback)
    local id = modelUserId(model)
    if not id then
        return fallback
    end
    local cached = NS.cache[id]
    if cached then
        return cached
    end
    requestName(id)
    return fallback
end

loadNameCache()

task.spawn(function()
    while STATE.alive do
        local bindActive = STATE.bindActive
        if not bindActive or bindActive("resolveNames") ~= true then
            if NS.writes > 0 then
                saveNameCache()
            end
            task.wait(0.5)
        else
            local now = tick()
            for id, readyAt in pairs(NS.retry) do
                if now >= readyAt then
                    NS.retry[id] = nil
                    if not NS.queued[id] and not NS.cache[id] and not NS.dead[id] then
                        if #NS.queue <= 500 then
                            NS.queued[id] = true
                            NS.queue[#NS.queue + 1] = id
                        end
                    end
                end
            end

            local id = table.remove(NS.queue, 1)
            if id then
                NS.queued[id] = nil
                local ok, body = pcall(function()
                    return httpget("https://users.roblox.com/v1/users/" .. id)
                end)
                local name = nil
                if ok and type(body) == "string" then
                    name = string.match(body, '"name":"([^"]+)"')
                end
                if name and #name > 0 and name ~= "null" then
                    NS.cache[id] = name
                    NS.attempts[id] = nil
                    NS.writes = NS.writes + 1
                    NS.delay = 1
                    if NS.writes >= 4 then
                        saveNameCache()
                    end
                else
                    local attempts = (NS.attempts[id] or 0) + 1
                    if attempts >= 4 then
                        NS.attempts[id] = nil
                        NS.dead[id] = true
                    else
                        NS.attempts[id] = attempts
                        NS.retry[id] = tick() + attempts * 15
                    end
                    if type(body) == "string" and (string.find(body, "429", 1, true) or string.find(body, "Too Many Requests", 1, true)) then
                        NS.delay = math.min(NS.delay + 1, 6)
                    end
                end
                task.wait(NS.delay)
            else
                if NS.writes > 0 then
                    saveNameCache()
                end
                task.wait(0.5)
            end
        end
    end
end)

local function getAnimalType(model)
    local scriptNames = { "WolfAI", "PigAI", "ChickenAI", "BearAI", "AlligatorAI" }
    for i = 1, #scriptNames do
        if findFirst(model, scriptNames[i]) then
            return (string.gsub(scriptNames[i], "AI", ""))
        end
    end
    return "Animal"
end

local NORMALIZED_ITEMS = {}
for key, color in pairs(USEFUL_ITEMS) do
    local norm = string.lower(key):gsub("[^%w]", "")
    if NORMALIZED_ITEMS[norm] == nil then
        NORMALIZED_ITEMS[norm] = color
    end
end

local itemColorCache = {}

local function getItemColor(itemName)
    local cached = itemColorCache[itemName]
    if cached then
        return cached
    end
    local color = USEFUL_ITEMS[itemName]
    local norm = string.lower(itemName):gsub("[^%w]", "")
    if not color then
        color = NORMALIZED_ITEMS[norm]
    end
    if not color and norm ~= "" then
        for key, value in pairs(NORMALIZED_ITEMS) do
            if string.find(norm, key, 1, true) then
                color = value
                break
            end
        end
    end
    if not color then
        if string.find(norm, "ammo", 1, true) then
            color = Color3.fromRGB(255, 165, 0)
        elseif string.find(norm, "rifle", 1, true) or string.find(norm, "smg", 1, true) or string.find(norm, "gun", 1, true) then
            color = Color3.fromRGB(255, 0, 0)
        end
    end
    color = color or Color3.fromRGB(255, 255, 255)
    itemColorCache[itemName] = color
    return color
end

local loot = {
    groups = {},
    roster = {},
    pages = 1,
    hidden = {},
    colors = {},
    ccache = {},
    open = false,
    win = nil,
}

function loot.loadState()
    loot.hidden = {}
    loot.colors = {}
    local rh = settings.lootHidden
    if type(rh) == "table" then
        for i = 1, #rh do
            local nm = tostring(rh[i])
            if nm ~= "" then
                loot.hidden[nm] = true
            end
        end
    end
    local rc = settings.lootColors
    if type(rc) == "table" then
        for i = 1, #rc do
            local nm, hex = string.match(tostring(rc[i]), "^(.-)=(%x%x%x%x%x%x)$")
            if nm and nm ~= "" and hex then
                loot.colors[nm] = hex
            end
        end
    end
    loot.buildRoster()
end

function loot.saveState()
    local h = {}
    for nm in pairs(loot.hidden) do
        h[#h + 1] = nm
    end
    table.sort(h)
    settings.lootHidden = h
    local c = {}
    for nm, hex in pairs(loot.colors) do
        c[#c + 1] = nm .. "=" .. hex
    end
    table.sort(c)
    settings.lootColors = c
    settingsDirty = true
end

function loot.colorFor(name)
    local hex = loot.colors[name]
    local key = name .. "|" .. tostring(hex)
    local c = loot.ccache[key]
    if c then
        return c
    end
    if type(hex) == "string" then
        local r, g, b = string.match(hex, "^(%x%x)(%x%x)(%x%x)$")
        if r then
            c = Color3.fromRGB(tonumber(r, 16), tonumber(g, 16), tonumber(b, 16))
        end
    end
    if not c then
        c = getItemColor(name)
    end
    loot.ccache[key] = c
    return c
end

function loot.buildRoster()
    local seen = {}
    local groups = {}
    local flat = {}
    local other = nil
    local function addTo(group, nm)
        if type(nm) ~= "string" or nm == "" or IGNORED_ITEMS[nm] or seen[nm] then
            return
        end
        seen[nm] = true
        group.items[#group.items + 1] = nm
        flat[#flat + 1] = nm
    end
    for ci = 1, #LOOT_CATEGORIES do
        local cat = LOOT_CATEGORIES[ci]
        local g = { name = cat.name, items = {} }
        for ii = 1, #cat.items do
            addTo(g, cat.items[ii])
        end
        if #g.items > 0 then
            groups[#groups + 1] = g
            if cat.name == "Other" then
                other = g
            end
        end
    end
    local extras = {}
    for nm in pairs(loot.colors) do
        if not seen[nm] then
            extras[#extras + 1] = nm
        end
    end
    for nm in pairs(loot.hidden) do
        if not seen[nm] then
            extras[#extras + 1] = nm
        end
    end
    if #extras > 0 then
        table.sort(extras)
        if not other then
            other = { name = "Other", items = {} }
            groups[#groups + 1] = other
        end
        for i = 1, #extras do
            addTo(other, extras[i])
        end
    end
    loot.groups = groups
    loot.roster = flat
    loot.pages = 1
end

loot.loadState()

local resourceColorCache = {}

local function getResourceColor(resourceName)
    local setKey = RESOURCE_COLOR_KEYS[resourceName]
    if not setKey then
        for key, sk in pairs(RESOURCE_COLOR_KEYS) do
            if string.find(resourceName, key, 1, true) then
                setKey = sk
                break
            end
        end
    end
    local hex = setKey and tostring(settings[setKey] or "") or ""
    local cacheKey = resourceName .. "|" .. hex
    local cached = resourceColorCache[cacheKey]
    if cached then
        return cached
    end
    local base = RESOURCE_COLORS[resourceName]
    if not base then
        for key, value in pairs(RESOURCE_COLORS) do
            if string.find(resourceName, key, 1, true) then
                base = value
                break
            end
        end
    end
    local r, g, b = 255, 255, 255
    if base then
        r = math.floor(base.R * 255 + 0.5)
        g = math.floor(base.G * 255 + 0.5)
        b = math.floor(base.B * 255 + 0.5)
    end
    if setKey then
        r, g, b = parseHexColor(hex, r, g, b)
    end
    local color = Color3.fromRGB(r, g, b)
    resourceColorCache[cacheKey] = color
    return color
end

local function matchesFilter(name, filters)
    if #filters == 0 then
        return false
    end
    for i = 1, #filters do
        if string.find(name, filters[i], 1, true) then
            return true
        end
    end
    return false
end

local function rebuildTargets()
    scanBudget = 0
    buildTargets = {}
    scanPlayerPos = cachedPlayerPos

    if STATE.bindActive("showMilitaryCrate") then
        local folder = findFirst(WORKSPACE, "Soldiers")
        if folder then
            local kids = childrenOf(folder)
            for i = 1, #kids do
                scanYield()
                local child = kids[i]
                if child.Name == "MilitaryCrate" and isPart(child) then
                    addTarget(child, loot.trEsp("Military Crate"), Color3.fromRGB(85, 107, 47), false)
                end
            end
        end
    end

    if STATE.bindActive("showLoot") then
        local folder = findFirst(WORKSPACE, "Loot")
        if folder then
            local kids = childrenOf(folder)
            for i = 1, #kids do
                scanYield()
                local item = kids[i]
                local itemName = item.Name
                if itemName and not IGNORED_ITEMS[itemName] then
                    if not loot.hidden[itemName] then
                        local part = partFrom(item, "Handle")
                        if part then
                            addTarget(part, loot.trEsp(LOOT_DISPLAY[itemName] or itemName), loot.colorFor(itemName), false)
                        end
                    end
                end
            end
        end
    end

    if STATE.bindActive("showResources") then
        local folder = findFirst(WORKSPACE, "Suroviny")
        if folder then
            local kids = childrenOf(folder)
            for i = 1, #kids do
                scanYield()
                local obj = kids[i]
                if isPart(obj) then
                    local objName = obj.Name
                    if objName and matchesFilter(objName, settings.resourceFilter) then
                        addTarget(obj, loot.trEsp(objName), getResourceColor(objName), false)
                    end
                else
                    local berry = findFirst(obj, "goldenberry")
                    if isPart(berry) and matchesFilter("Golden berry", settings.resourceFilter) then
                        addTarget(berry, loot.trEsp("Golden berry"), getResourceColor("Golden berry"), false)
                    end
                end
            end
        end
    end

    if STATE.bindActive("showSleepers") then
        local folder = findFirst(WORKSPACE, "Sleepers")
        if folder then
            local kids = childrenOf(folder)
            for i = 1, #kids do
                scanYield()
                local part = partFrom(kids[i], "HumanoidRootPart")
                if part then
                    addTarget(part, playerLabel(kids[i], loot.trEsp("Sleeper")), Color3.fromRGB(245, 222, 179), true)
                end
            end
        end
    end

    if STATE.bindActive("showSleepingBags") then
        local folder = findFirst(WORKSPACE, "SleepingBags")
        if folder then
            local kids = childrenOf(folder)
            for i = 1, #kids do
                scanYield()
                local part = partFrom(kids[i], nil)
                if part then
                    addTarget(part, playerLabel(kids[i], loot.trEsp("Sleeping bag")), Color3.fromRGB(0, 255, 0), false)
                end
            end
        end
    end

    if STATE.bindActive("showAnimals") then
        local folder = findFirst(WORKSPACE, "Animals")
        if folder then
            local kids = childrenOf(folder)
            for i = 1, #kids do
                scanYield()
                local animal = kids[i]
                local animalType = getAnimalType(animal)
                if matchesFilter(animalType, settings.animalFilter) then
                    local part = partFrom(animal, "AnimalMesh")
                    if part then
                        local def = ANIMAL_COLORS[animalType]
                        local dr, dg, db = 255, 200, 100
                        if def then
                            dr = math.floor(def.R * 255 + 0.5)
                            dg = math.floor(def.G * 255 + 0.5)
                            db = math.floor(def.B * 255 + 0.5)
                        end
                        local ck = ANIMAL_COLORS.keys[animalType]
                        local cr, cg, cb = parseHexColor(ck and settings[ck], dr, dg, db)
                        addTarget(part, loot.trEsp(animalType), Color3.fromRGB(cr, cg, cb), true)
                    end
                end
            end
        end
    end

    if STATE.bindActive("showSoldiers") then
        local root = findFirst(WORKSPACE, "Soldiers")
        local folder = root and findFirst(root, "Soldiers")
        if not folder then
            folder = root
        end
        if folder then
            local kids = childrenOf(folder)
            local sr, sg, sb = parseHexColor(settings.colorSoldier, 255, 0, 0)
            local soldierColor = Color3.fromRGB(sr, sg, sb)
            for i = 1, #kids do
                scanYield()
                local part = partFrom(kids[i], "HumanoidRootPart")
                if part then
                    local soldierHum = nil
                    pcall(function()
                        soldierHum = kids[i]:FindFirstChildOfClass("Humanoid") or kids[i]:FindFirstChild("Humanoid")
                    end)
                    addTarget(part, loot.trEsp("Soldier"), soldierColor, true, nil, SOLDIER_Y_OFFSET, soldierHum)
                end
            end
        end
    end

    if STATE.bindActive("showMonsters") then
        local folder = findFirst(WORKSPACE, "Monsters")
        if folder then
            local kids = childrenOf(folder)
            for i = 1, #kids do
                scanYield()
                local monster = kids[i]
                local monsterName = monster.Name
                local part = partFrom(monster, "HumanoidRootPart")
                if part and monsterName and matchesFilter(monsterName, settings.monsterFilter) then
                    local def = MONSTER_COLORS[monsterName]
                    local dr, dg, db = 255, 255, 255
                    if def then
                        dr = math.floor(def.R * 255 + 0.5)
                        dg = math.floor(def.G * 255 + 0.5)
                        db = math.floor(def.B * 255 + 0.5)
                    end
                    local ck = MONSTER_COLORS.keys[monsterName]
                    local cr, cg, cb = parseHexColor(ck and settings[ck], dr, dg, db)
                    addTarget(part, loot.trEsp(monsterName), Color3.fromRGB(cr, cg, cb), true)
                end
            end
        end
    end

    if STATE.bindActive("showProtectionSigns") then
        local folder = findFirst(WORKSPACE, "ProtectingSigns")
        if folder then
            local kids = childrenOf(folder)
            for i = 1, #kids do
                scanYield()
                local sign = kids[i]
                if isPart(sign) then
                    local names = {}
                    local gui = findFirst(sign, "SurfaceGui")
                    if gui then
                        for n = 1, 4 do
                            local label = findFirst(gui, "jmeno" .. n)
                            if label and (label:IsA("TextLabel") or label:IsA("TextButton")) then
                                local text = label.Text
                                if type(text) == "string" and text ~= "" and not string.find(text, "Failed", 1, true) and not string.find(text, "failed", 1, true) and tonumber(text) == nil then
                                    names[#names + 1] = text
                                end
                            end
                        end
                    end
                    if #names > 0 then
                        addTarget(sign, table.concat(names, "\n"), Color3.fromRGB(255, 50, 50), false)
                    end
                end
            end
        end
    end

    if STATE.bindActive("showRaidLogger") or STATE.bindActive("showTripBomb") then
        local folder = findFirst(WORKSPACE, "Items")
        if folder then
            local kids = childrenOf(folder)
            for i = 1, #kids do
                scanYield()
                local child = kids[i]
                local childName = child.Name
                if STATE.bindActive("showRaidLogger") and childName and string.find(childName, "RaidLogger", 1, true) then
                    local part = partFrom(child, "Main1")
                    if part then
                        addTarget(part, loot.trEsp("Raid Logger"), Color3.fromRGB(220, 240, 255), false)
                    end
                end
                if STATE.bindActive("showTripBomb") and childName == "TripBomb" then
                    local part = isPart(child) and child or partFrom(child, nil)
                    if part then
                        addTarget(part, loot.trEsp("Trip Bomb"), Color3.fromRGB(200, 0, 0), false)
                    end
                end
            end
        end
    end

    if STATE.bindActive("showDoors") then
        local now = tick()
        if lastDoorScan == 0 or now - lastDoorScan > 10 then
            doorCache = {}
            local buildings = findFirst(WORKSPACE, "Buildings")
            if buildings then
                local bKids = childrenOf(buildings)
                for i = 1, #bKids do
                    scanYield()
                    local cKids = childrenOf(bKids[i])
                    for j = 1, #cKids do
                        scanYield()
                        local child = cKids[j]
                        local childName = child.Name
                        if childName == "Doorway" or childName == "StoneDoorway" then
                            local pKids = childrenOf(child)
                            for k = 1, #pKids do
                                scanYield()
                                local node = pKids[k]
                                if isPart(node) then
                                    local doorName = node.Name
                                    if doorName == "Door" or doorName == "MetalDoor" then
                                        doorCache[#doorCache + 1] = { part = node, name = doorName }
                                    end
                                else
                                    local inner = childrenOf(node)
                                    for m = 1, #inner do
                                        scanYield()
                                        local innerNode = inner[m]
                                        if isPart(innerNode) then
                                            local doorName = innerNode.Name
                                            if doorName == "Door" or doorName == "MetalDoor" then
                                                doorCache[#doorCache + 1] = { part = innerNode, name = doorName }
                                            end
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
            lastDoorScan = now
        end

        for i = 1, #doorCache do
            scanYield()
            local door = doorCache[i]
            local text = loot.trEsp(door.name)
            if STATE.bindActive("showDoorHP") then
                local hpValue = findFirst(door.part, "HP")
                if hpValue and hpValue:IsA("ValueBase") then
                    local value = hpValue.Value
                    if type(value) == "number" and value > 0 then
                        text = loot.trEsp(door.name) .. "\n" .. loot.trEsp("HP: ") .. value
                    end
                end
            end
            addTarget(door.part, text, DOOR_COLORS[door.name] or Color3.fromRGB(255, 255, 255), false, settings.doorMaxDistance)
        end
    end

    if STATE.bindActive("showChestSmall") or STATE.bindActive("showChestLarge") or STATE.bindActive("showChestPrivate") or STATE.bindActive("showChestStrong") then
        local items = findFirst(WORKSPACE, "Items")
        if items then
            local kids = childrenOf(items)
            for i = 1, #kids do
                scanYield()
                local obj = kids[i]
                local objName = obj.Name
                if objName and CHEST_COLORS[objName] then
                    local wanted = (STATE.bindActive("showChestSmall") and objName == "ChestSmall")
                        or (STATE.bindActive("showChestLarge") and objName == "ChestLarge")
                        or (STATE.bindActive("showChestPrivate") and objName == "ChestPrivate")
                        or (STATE.bindActive("showChestStrong") and objName == "ChestStrong")
                    if wanted then
                        local part = partFrom(obj, "ChestBody")
                        if part then
                            addTarget(part, loot.trEsp(objName), CHEST_COLORS[objName], false)
                        end
                    end
                end
            end
        end
    end

    targets = buildTargets
    buildTargets = nil
end

local function startScan()
    if scanCo then
        return
    end
    buildTargets = nil
    scanBudget = 0
    scanCo = coroutine.create(rebuildTargets)
end

local function stepScan()
    if not scanCo then
        return
    end
    local ok, err = coroutine.resume(scanCo)
    if not ok then
        scanCo = nil
        buildTargets = nil
    elseif coroutine.status(scanCo) == "dead" then
        scanCo = nil
    end
end

local MAX_LABELS = 120
local labelTemplate = {}

local function buildLabelPool()
    for i = 1, MAX_LABELS do
        local label = dnew("Text")
        if not label then
            break
        end
        label.Outline = true
        label.Font = Drawing.Fonts.SystemBold
        label.Size = 11
        label.Center = true
        label.Visible = false
        espData[i] = {
            label = label,
            text = nil,
            colorKey = nil,
            x = nil,
            y = nil,
            visible = false,
        }
    end
end

buildLabelPool()

local function hideAll()
    for i = 1, #espData do
        local data = espData[i]
        if data.visible then
            data.label.Visible = false
            data.visible = false
        end
    end
end

local function renderESP()
    if not refreshCamera() then
        hideAll()
        return
    end
    local used = 0
    local pPos = cachedPlayerPos
    local vw, vh = viewX, viewY

    for i = 1, #targets do
        local target = targets[i]
        local part = target.part
        if part and part.Parent then
            local pos = target.pos
            if target.dynamic or not pos then
                pos = part.Position
            end
            if sanePos(pos) then
                local show = true
                local limit = target.maxDist or settings.maxDistance
                if pPos and limit and limit > 0 then
                    show = distSq3(pPos.X, pPos.Y, pPos.Z, pos.X, pos.Y, pos.Z) <= limit * limit
                end
                if show then
                    local sx, sy, ok = projectPoint(pos.X, pos.Y, pos.Z)
                    if ok then
                        used = used + 1
                        if used <= MAX_LABELS then
                            local data = espData[used]
                            local targetText = target.text
                            if target.hpPart and settings.showSoldierHP == true then
                                local okHp, hpNow = pcall(function()
                                    return target.hpPart.Health
                                end)
                                if okHp and type(hpNow) == "number" then
                                    targetText = target.text .. "\n" .. loot.trEsp("HP: ") .. math.floor(math.max(0, hpNow) + 0.5)
                                end
                            end
                            if data.text ~= targetText then
                                data.label.Text = targetText
                                data.text = targetText
                            end
                            local colorKey = target.colorKey
                            if data.colorKey ~= colorKey then
                                data.label.Color = target.color
                                data.colorKey = colorKey
                            end
                            local ix = math.floor(sx + 0.5)
                            local iy = math.floor(sy + 0.5) + (target.yOffset or LABEL_Y_OFFSET)
                            if ix > -vw - 100 and ix < vw + 100 and iy > -vh - 100 and iy < vh + 100 then
                                if data.x ~= ix or data.y ~= iy then
                                    data.label.Position = Vector2.new(ix, iy)
                                    data.x = ix
                                    data.y = iy
                                end
                                if not data.visible then
                                    data.label.Visible = true
                                    data.visible = true
                                end
                            elseif data.visible then
                                data.label.Visible = false
                                data.visible = false
                            end
                        end
                    end
                end
            end
        end
    end

    local last = used
    if last > MAX_LABELS then
        last = MAX_LABELS
    end
    for i = last + 1, #espData do
        local data = espData[i]
        if data.visible then
            data.label.Visible = false
            data.visible = false
        end
    end
end

local PLAYER_MAX = 40
local playerUI = {}
local PLAYER_COL_NAME = Color3.fromRGB(235, 235, 240)
local PLAYER_COL_BOX = Color3.fromRGB(0, 229, 255)
local PLAYER_COL_HP = Color3.fromRGB(124, 255, 77)
local PLAYER_COL_DIST = Color3.fromRGB(255, 210, 77)

local playerStatus = {}
local plist = { roster = {}, pages = 1, page = 1, lastAt = 0, slots = 10 }
local TAG = {
    labels = { none = "None", whitelist = "Whitelist", high = "High priority" },
    options = { "None", "Whitelist", "High priority" },
    values = { "none", "whitelist", "high" },
}

local function loadPlayerList()
    playerStatus = {}
    local raw = settings.playerList
    if type(raw) == "table" then
        for i = 1, #raw do
            local nm, st = string.match(tostring(raw[i]), "^(.-)=([%a]+)$")
            if nm and nm ~= "" and (st == "whitelist" or st == "high") then
                playerStatus[string.lower(nm)] = st
            end
        end
    end
end

local function savePlayerList()
    local list = {}
    for key, st in pairs(playerStatus) do
        if st == "whitelist" or st == "high" then
            list[#list + 1] = key .. "=" .. st
        end
    end
    table.sort(list)
    settings.playerList = list
    settingsDirty = true
end

local function getPlayerTag(name)
    if type(name) ~= "string" then
        return nil
    end
    return playerStatus[string.lower(name)]
end

local function setPlayerTag(name, tag)
    if type(name) ~= "string" or name == "" then
        return
    end
    local key = string.lower(name)
    if tag == "whitelist" or tag == "high" then
        playerStatus[key] = tag
    else
        playerStatus[key] = nil
    end
    savePlayerList()
    saveSettings()
end

local tagColorCache = {}
local function colorFromHexCached(hex, dr, dg, db)
    local hk = tostring(hex) .. "|" .. tostring(dr) .. "|" .. tostring(dg) .. "|" .. tostring(db)
    local c = tagColorCache[hk]
    if not c then
        local r, g, b = parseHexColor(hex, dr, dg, db)
        c = Color3.fromRGB(r, g, b)
        tagColorCache[hk] = c
    end
    return c, hk
end

local function tagStyle(tag)
    if tag == "whitelist" then
        local c, key = colorFromHexCached(settings.colorWhitelist, 95, 168, 255)
        return c, "wl:" .. key
    elseif tag == "high" then
        local c, key = colorFromHexCached(settings.colorHighPriority, 255, 77, 77)
        return c, "hi:" .. key
    end
    return nil, nil
end

local umap = { names = {}, chars = {}, at = 0 }
umap.playerOf = setmetatable({}, { __mode = "k" })
local function refreshUserIdNames(force)
    local now = tick()
    if not force and now - umap.at < 2 then
        return
    end
    umap.at = now
    local map = {}
    local chars = {}
    local okP, players = pcall(function()
        return game.Players:GetPlayers()
    end)
    if okP and type(players) == "table" then
        for i = 1, #players do
            local p = players[i]
            local okN, nm = pcall(function()
                return p.Name
            end)
            if okN and type(nm) == "string" and nm ~= "" then
                local okId, uid = pcall(function()
                    return p.UserId
                end)
                if okId and type(uid) == "number" then
                    map[tostring(uid)] = nm
                end
                local okC, ch = pcall(function()
                    return p.Character
                end)
                if okC and ch then
                    chars[ch] = nm
                end
            end
        end
    end
    umap.names = map
    umap.chars = chars
end

local function characterLabel(model)
    local nm = umap.chars[model]
    if nm then
        return nm
    end
    local cached = umap.playerOf[model]
    if cached then
        return cached
    elseif cached == nil then
        local okP, pl = pcall(function()
            return game.Players:GetPlayerFromCharacter(model)
        end)
        if okP and pl then
            local okN, pnm = pcall(function()
                return pl.Name
            end)
            if okN and type(pnm) == "string" and pnm ~= "" then
                umap.playerOf[model] = pnm
                return pnm
            end
        end
        umap.playerOf[model] = false
    end
    local id = modelUserId(model)
    if id then
        local nm2 = umap.names[id]
        if nm2 then
            return nm2
        end
    end
    return playerLabel(model, model.Name)
end

local function collectPlayerListRoster(force)
    local now = tick()
    if not force and now - plist.lastAt < 0.5 then
        return
    end
    plist.lastAt = now
    refreshUserIdNames(true)
    local seen = {}
    local out = {}
    local myKey = localName and string.lower(localName) or nil
    local function add(nm)
        if type(nm) ~= "string" or nm == "" then
            return
        end
        local key = string.lower(nm)
        if key == myKey or seen[key] then
            return
        end
        seen[key] = true
        out[#out + 1] = nm
    end
    local okP, players = pcall(function()
        return game.Players:GetPlayers()
    end)
    if okP and type(players) == "table" then
        for i = 1, #players do
            local okN, nm = pcall(function()
                return players[i].Name
            end)
            if okN then
                add(nm)
            end
        end
    end
    table.sort(out, function(a, b)
        return string.lower(a) < string.lower(b)
    end)
    plist.roster = out
    local pages = math.max(1, math.ceil(#out / plist.slots))
    plist.pages = pages
    if plist.page > pages then
        plist.page = pages
    end
    if plist.page < 1 then
        plist.page = 1
    end
end

loadPlayerList()

local playerColors = { key = nil }
local function refreshPlayerColors()
    local cName = tostring(settings.colorPlayerName)
    local cBox = tostring(settings.colorPlayerBox)
    local cHp = tostring(settings.colorPlayerHealth)
    local cHpText = tostring(settings.colorPlayerHealthText)
    local cDist = tostring(settings.colorPlayerDistance)
    local key = cName .. "|" .. cBox .. "|" .. cHp .. "|" .. cHpText .. "|" .. cDist
    if playerColors.key ~= key then
        playerColors.key = key
        local r, g, b = parseHexColor(cName, 235, 235, 240)
        playerColors.name = Color3.fromRGB(r, g, b)
        r, g, b = parseHexColor(cBox, 0, 229, 255)
        playerColors.box = Color3.fromRGB(r, g, b)
        r, g, b = parseHexColor(cHp, 124, 255, 77)
        playerColors.hp = Color3.fromRGB(r, g, b)
        r, g, b = parseHexColor(cHpText, 124, 255, 77)
        playerColors.hpText = Color3.fromRGB(r, g, b)
        r, g, b = parseHexColor(cDist, 255, 210, 77)
        playerColors.dist = Color3.fromRGB(r, g, b)
        playerColors.nameKey = cName
        playerColors.boxKey = cBox
        playerColors.hpKey = cHp
        playerColors.hpTextKey = cHpText
        playerColors.distKey = cDist
    end
    return playerColors
end

local function configPlayerLabel(label, color)
    label.Outline = true
    label.Font = Drawing.Fonts.SystemBold
    label.Size = 11
    label.Center = true
    label.ZIndex = 6
    label.Color = color
    label.Visible = false
end

local function buildPlayerPool()
    for i = 1, PLAYER_MAX do
        local box = dnew("Square")
        if not box then
            break
        end
        box.Filled = false
        box.Thickness = 1
        box.Color = PLAYER_COL_BOX
        box.ZIndex = 5
        box.Visible = false
        local hpBar = dnew("Square")
        if not hpBar then
            break
        end
        hpBar.Filled = true
        hpBar.Color = PLAYER_COL_HP
        hpBar.ZIndex = 6
        hpBar.Visible = false
        local nameLabel = dnew("Text")
        local distLabel = dnew("Text")
        local hpLabel = dnew("Text")
        if not nameLabel or not distLabel or not hpLabel then
            break
        end
        configPlayerLabel(nameLabel, PLAYER_COL_NAME)
        configPlayerLabel(distLabel, PLAYER_COL_DIST)
        configPlayerLabel(hpLabel, PLAYER_COL_HP)
        playerUI[i] = {
            box = box,
            hpBar = hpBar,
            name = nameLabel,
            dist = distLabel,
            hp = hpLabel,
            boxX = nil,
            boxY = nil,
            boxW = nil,
            boxH = nil,
            boxVisible = false,
            barX = nil,
            barY = nil,
            barW = nil,
            barH = nil,
            barVisible = false,
            boxCk = nil,
            barCk = nil,
            text = { "", "", "" },
            colKey = { nil, nil, nil },
            px = { nil, nil, nil },
            py = { nil, nil, nil },
            visible = { false, false, false },
            hpModel = nil,
            hpAt = 0,
            health = nil,
            maxHealth = nil,
        }
    end
end

buildPlayerPool()

local function hidePlayers()
    for i = 1, #playerUI do
        local ui = playerUI[i]
        if ui.boxVisible then
            ui.box.Visible = false
            ui.boxVisible = false
        end
        if ui.barVisible then
            ui.hpBar.Visible = false
            ui.barVisible = false
        end
        for k = 1, 3 do
            if ui.visible[k] then
                local obj = k == 1 and ui.name or (k == 2 and ui.dist or ui.hp)
                obj.Visible = false
                ui.visible[k] = false
            end
        end
    end
end

local function putPlayerText(ui, k, obj, text, x, y, show, color, colorKey)
    if show and text ~= "" then
        if ui.text[k] ~= text then
            obj.Text = text
            ui.text[k] = text
        end
        if ui.colKey[k] ~= colorKey then
            ui.colKey[k] = colorKey
            obj.Color = color
        end
        local ix = math.floor(x + 0.5)
        local iy = math.floor(y + 0.5)
        if ui.px[k] ~= ix or ui.py[k] ~= iy then
            obj.Position = Vector2.new(ix, iy)
            ui.px[k] = ix
            ui.py[k] = iy
        end
        if not ui.visible[k] then
            obj.Visible = true
            ui.visible[k] = true
        end
    elseif ui.visible[k] then
        obj.Visible = false
        ui.visible[k] = false
    end
end

local function renderPlayers(now)
    refreshUserIdNames()
    local pc = refreshPlayerColors()
    local used = 0
    if STATE.bindActive("showPlayers") and charactersFolder and charactersFolder.Parent then
        local maxD = tonumber(settings.playerMaxDistance) or 0
        local limitSq = nil
        if maxD > 0 then
            limitSq = maxD * maxD
        end
        local pPos = cachedPlayerPos
        local vw, vh = viewX, viewY
        local kids = charactersFolder:GetChildren()
        local myChar = player and player.Character

        for i = 1, #kids do
            local model = kids[i]
            local label = characterLabel(model)
            if model ~= myChar and label ~= localName then
                local part = model:FindFirstChild("HumanoidRootPart")
                if part and part.Parent then
                    local pos = part.Position
                    if sanePos(pos) then
                        local dSq = nil
                        if pPos then
                            dSq = distSq3(pPos.X, pPos.Y, pPos.Z, pos.X, pos.Y, pos.Z)
                        end
                        if not limitSq or not dSq or dSq <= limitSq then
                            local cx, cy, ok1 = projectPoint(pos.X, pos.Y, pos.Z)
                            local _, headY, ok2 = projectPoint(pos.X, pos.Y + 2.5, pos.Z)
                            local _, feetY, ok3 = projectPoint(pos.X, pos.Y - 2.5, pos.Z)
                            if ok1 and ok2 and ok3 then
                                used = used + 1
                                if used <= PLAYER_MAX then
                                    local ui = playerUI[used]
                                    if ui then
                                        local dist = dSq and math.sqrt(dSq) or 0
                                        local tag = getPlayerTag(label)
                                        local tcol, tkey = tagStyle(tag)
                                        if tcol then
                                            if ui.boxCk ~= tkey then
                                                ui.boxCk = tkey
                                                ui.box.Color = tcol
                                            end
                                        elseif ui.boxCk ~= pc.boxKey then
                                            ui.boxCk = pc.boxKey
                                            ui.box.Color = pc.box
                                        end
                                        if tcol then
                                            if ui.barCk ~= tkey then
                                                ui.barCk = tkey
                                                ui.hpBar.Color = tcol
                                            end
                                        elseif ui.barCk ~= pc.hpKey then
                                            ui.barCk = pc.hpKey
                                            ui.hpBar.Color = pc.hp
                                        end

                                        local topY = headY
                                        local botY = feetY
                                        if botY < topY then
                                            topY, botY = botY, topY
                                        end
                                        local bh = botY - topY
                                        if bh < 10 then
                                            bh = 10
                                        elseif bh > vh * 0.9 then
                                            bh = vh * 0.9
                                        end
                                        local bw = bh * 0.55
                                        if bw < 6 then
                                            bw = 6
                                        elseif bw > vw * 0.5 then
                                            bw = vw * 0.5
                                        end
                                        local bx = cx - bw * 0.5
                                        local by = cy - bh * 0.5
                                        local ix, iy = math.floor(bx + 0.5), math.floor(by + 0.5)
                                        local iw, ih = math.floor(bw + 0.5), math.floor(bh + 0.5)

                                        local onScreen = cx > -vw and cx < vw * 2 and cy > -vh and cy < vh * 2
                                        local inView = ix > -iw - 50 and ix < vw + 50 and iy > -ih - 50 and iy < vh + 50

                                        local showBox = settings.playerBox and inView and onScreen
                                        if ui.boxVisible ~= showBox then
                                            ui.box.Visible = showBox
                                            ui.boxVisible = showBox
                                        end
                                        if showBox then
                                            if ui.boxX ~= ix or ui.boxY ~= iy then
                                                ui.box.Position = Vector2.new(ix, iy)
                                                ui.boxX = ix
                                                ui.boxY = iy
                                            end
                                            if ui.boxW ~= iw or ui.boxH ~= ih then
                                                ui.box.Size = Vector2.new(iw, ih)
                                                ui.boxW = iw
                                                ui.boxH = ih
                                            end
                                        end

                                        if ui.hpModel ~= model or now - ui.hpAt > 0.25 then
                                            ui.hpModel = model
                                            ui.hpAt = now
                                            local hum = model:FindFirstChild("Humanoid")
                                            if hum then
                                                local h = hum.Health
                                                local mh = hum.MaxHealth
                                                ui.health = (type(h) == "number") and h or nil
                                                ui.maxHealth = (type(mh) == "number") and mh or nil
                                            else
                                                ui.health = nil
                                                ui.maxHealth = nil
                                            end
                                        end

                                        local showBar = false
                                        local barH = 0
                                        if settings.playerHealth and ui.health and onScreen then
                                            local ratio = 0
                                            local mh = ui.maxHealth or 100
                                            if mh > 0 then
                                                ratio = ui.health / mh
                                            end
                                            if ratio < 0 then
                                                ratio = 0
                                            elseif ratio > 1 then
                                                ratio = 1
                                            end
                                            barH = math.floor(bh * ratio + 0.5)
                                            if barH < 0 then
                                                barH = 0
                                            end
                                            showBar = barH > 0
                                        end
                                        if ui.barVisible ~= showBar then
                                            ui.hpBar.Visible = showBar
                                            ui.barVisible = showBar
                                        end
                                        if showBar then
                                            local barW = 3
                                            local barX = ix - barW - 3
                                            local barY = iy + ih - barH
                                            if ui.barX ~= barX or ui.barY ~= barY then
                                                ui.hpBar.Position = Vector2.new(barX, barY)
                                                ui.barX = barX
                                                ui.barY = barY
                                            end
                                            if ui.barW ~= barW or ui.barH ~= barH then
                                                ui.hpBar.Size = Vector2.new(barW, barH)
                                                ui.barW = barW
                                                ui.barH = barH
                                            end
                                        end

                                        local nameText = settings.playerName and label or ""
                                        local distText = settings.playerDistance and (math.floor(dist + 0.5) .. loot.trEsp("m")) or ""
                                        local nameColor, nameKey = pc.name, pc.nameKey
                                        local distColor, distKey = pc.dist, pc.distKey
                                        local hpTextColor, hpTextKey = pc.hpText, pc.hpTextKey
                                        if tcol then
                                            nameColor, nameKey = tcol, tkey .. "n"
                                            distColor, distKey = tcol, tkey .. "d"
                                            hpTextColor, hpTextKey = tcol, tkey .. "h"
                                        end
                                        local hpText = ""
                                        if settings.playerHealthText and ui.health then
                                            hpText = math.floor(ui.health + 0.5) .. loot.trEsp(" HP")
                                        end
                                        local hpX = showBar and (ix - 25) or (ix - 21)

                                        putPlayerText(ui, 1, ui.name, nameText, cx, topY - 12, inView and onScreen, nameColor, nameKey)
                                        putPlayerText(ui, 2, ui.dist, distText, cx, botY + 12, inView and onScreen, distColor, distKey)
                                        putPlayerText(ui, 3, ui.hp, hpText, hpX, cy - 1, inView and onScreen, hpTextColor, hpTextKey)
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end

    local last = used
    if last > PLAYER_MAX then
        last = PLAYER_MAX
    end
    for i = last + 1, #playerUI do
        local ui = playerUI[i]
        if ui.boxVisible then
            ui.box.Visible = false
            ui.boxVisible = false
        end
        if ui.barVisible then
            ui.hpBar.Visible = false
            ui.barVisible = false
        end
        for k = 1, 3 do
            if ui.visible[k] then
                local obj = k == 1 and ui.name or (k == 2 and ui.dist or ui.hp)
                obj.Visible = false
                ui.visible[k] = false
            end
        end
    end
end

local function clearESP()
    hideAll()
    hidePlayers()
end

local function updateESP()
    dirty = true
end

local RunService = game:GetService("RunService")

local MENU_KEY_DEFAULT = 0xA1

local KEY_NAMES = {
    [0x04] = "Mouse3", [0x05] = "Mouse4", [0x06] = "Mouse5",
    [0x08] = "Backspace", [0x09] = "Tab", [0x0D] = "Enter",
    [0x10] = "Shift", [0x11] = "Ctrl", [0x12] = "Alt",
    [0x13] = "Pause", [0x14] = "CapsLock", [0x1B] = "Esc",
    [0x20] = "Space", [0x21] = "PageUp", [0x22] = "PageDown",
    [0x23] = "End", [0x24] = "Home", [0x25] = "Left", [0x26] = "Up",
    [0x27] = "Right", [0x28] = "Down", [0x2C] = "PrintScreen",
    [0x2D] = "Insert", [0x2E] = "Delete", [0x5B] = "LWin",
    [0x5C] = "RWin", [0x5D] = "Menu", [0x90] = "NumLock",
    [0x91] = "ScrollLock", [0xA0] = "LShift", [0xA1] = "RShift",
    [0xA2] = "LCtrl", [0xA3] = "RCtrl", [0xA4] = "LAlt", [0xA5] = "RAlt",
    [0xBA] = ";", [0xBB] = "=", [0xBC] = ",", [0xBD] = "-", [0xBE] = ".",
    [0xBF] = "/", [0xC0] = "`", [0xDB] = "[", [0xDC] = "\\", [0xDD] = "]",
    [0xDE] = "'",
}
for i = 0, 9 do
    KEY_NAMES[0x30 + i] = tostring(i)
end
for i = 0, 25 do
    KEY_NAMES[0x41 + i] = string.char(65 + i)
end
for i = 0, 9 do
    KEY_NAMES[0x60 + i] = "Num" .. i
end
for i = 1, 24 do
    KEY_NAMES[0x6F + i] = "F" .. i
end

local function keyName(vk)
    return KEY_NAMES[vk] or ("VK" .. tostring(vk))
end

local CAPTURE_KEYS = { 0x04, 0x05, 0x06 }
for vk = 8, 254 do
    if vk ~= 0x10 and vk ~= 0x11 and vk ~= 0x12 then
        CAPTURE_KEYS[#CAPTURE_KEYS + 1] = vk
    end
end

local BLOCKED_KEYS = {
    [0x01] = true, [0x02] = true, [0x04] = true, [0x05] = true, [0x06] = true,
    [0x1B] = true, [0x09] = true,
    [0x57] = true, [0x41] = true, [0x53] = true, [0x44] = true,
    [0x20] = true,
}

STATE.bindBlocked = {
    [0x01] = true, [0x02] = true,
    [0x20] = true,
    [0x57] = true, [0x41] = true, [0x53] = true, [0x44] = true,
}

do
    local k = settings.menuKey
    if type(k) ~= "number" or BLOCKED_KEYS[k] then
        settings.menuKey = MENU_KEY_DEFAULT
    elseif k == 0x10 then
        settings.menuKey = 0xA0
    elseif k == 0x11 then
        settings.menuKey = 0xA2
    elseif k == 0x12 then
        settings.menuKey = 0xA4
    end
end

local function colorToHex(r, g, b)
    return string.format("%02x%02x%02x", r, g, b)
end

local BASE_W = 560
local BASE_H = 490
local BASE_TITLE_H = 34
local BASE_SIDEBAR_W = 132
local BASE_ROW_H = 22
local BASE_SLIDER_H = 30
local BASE_CHECK = 13
local POPUP_ROWS = 6

local COL = (function()
    local r, g, b = parseHexColor(settings.accent, 64, 124, 190)
    return {
        title = Color3.fromRGB(11, 11, 14),
        sidebar = Color3.fromRGB(19, 19, 23),
        content = Color3.fromRGB(25, 25, 29),
        border = Color3.fromRGB(52, 52, 58),
        text = Color3.fromRGB(226, 226, 232),
        muted = Color3.fromRGB(150, 150, 158),
        accent = Color3.fromRGB(r, g, b),
        accentKey = r .. "," .. g .. "," .. b,
        hover = Color3.fromRGB(48, 48, 54),
        track = Color3.fromRGB(46, 46, 51),
        field = Color3.fromRGB(33, 33, 38),
        panel = Color3.fromRGB(21, 21, 25),
        white = Color3.fromRGB(255, 255, 255),
    }
end)()

local menu = {
    x = 80,
    y = 80,
    w = BASE_W,
    h = BASE_H,
    S = 1,
    visible = true,
    tab = 1,
    dragging = false,
    dragDX = 0,
    dragDY = 0,
    openPopup = nil,
    popupPage = 1,
    activeSlider = nil,
    hoverItem = nil,
    expanded = nil,
    picker = nil,
    capturing = false,
    captureIgnore = nil,
    captureMsg = nil,
    justBound = false,
    keyDown = false,
    wasPressed = false,
    wasRightPressed = false,
    bindPop = nil,
    captureBind = nil,
    binds = {},
    bindItems = {},
}

menu.ru = {
    ["Player"] = "Игрок", ["Visuals"] = "Визуал", ["Raid"] = "Рейд", ["Settings"] = "Настройки",
    ["Player list"] = "Список игроков", ["Interface"] = "Интерфейс",
    ["Players"] = "Игроки", ["Colors"] = "Цвета", ["Farm"] = "Фарм", ["Mobs"] = "Мобы", ["Chests"] = "Сундуки", ["Base"] = "База",
    ["Players ESP"] = "ESP игроков", ["Name"] = "Имя", ["Box"] = "Бокс", ["Health Bar"] = "Полоса HP", ["Health Text"] = "Текст HP", ["Distance"] = "Дистанция",
    ["Player Distance"] = "Дист. до игрока",
    ["Whitelist Color"] = "Цвет друга", ["High Priority Color"] = "Цвет приоритета",
    ["Military Crate"] = "Военный ящик", ["Loot"] = "Лут", ["Loot types"] = "Типы лута",
    ["Resources"] = "Ресурсы", ["Resource Types"] = "Типы ресурсов",
    ["Soldiers"] = "Солдаты", ["Show HP"] = "Показывать HP", ["Animals"] = "Животные", ["Animal Types"] = "Типы животных",
    ["Monsters"] = "Монстры", ["Monster Types"] = "Типы монстров",
    ["Local player"] = "Локальный игрок", ["Keybind"] = "Клавиша", ["Keybind Type"] = "Режим клавиши",
    ["Toggle"] = "Переключение", ["Hold"] = "Удержание",
    ["Chest Small"] = "Маленький сундук", ["Chest Large"] = "Большой сундук", ["Chest Private"] = "Личный шкафчик", ["Chest Strong"] = "Сейф",
    ["Doors"] = "Двери", ["Show Door HP"] = "HP дверей", ["Door Max Distance"] = "Дист. до дверей",
    ["Protection Signs"] = "Таблички защиты", ["Raid Logger"] = "Рейд логгер", ["Trip Bomb"] = "Липкая бомба",
    ["Sleepers"] = "Спящие", ["Sleeping Bags"] = "Спальники",
    ["Max Distance"] = "Макс. дистанция", ["Resolve nicknames"] = "Корректировать имена",
    ["Accent Color"] = "Акцентный цвет", ["Menu Font"] = "Шрифт меню", ["Remove animations"] = "Убрать анимации", ["Menu Keybind"] = "Клавиша меню",
    ["Block input if menu open"] = "Блокировать ввод пока открыта меню",
    ["Language"] = "Язык", ["English"] = "English",
    ["Translation"] = "Перевод", ["Menu"] = "Меню", ["ESP"] = "ESP",
    ["Always"] = "Всегда", ["Key"] = "Клавиша", ["Type"] = "Тип", ["Unbound"] = "Не назначена",
    ["Keybinds"] = "Клавиши", ["Scoreboard"] = "Скорборд", ["Keybind list"] = "Список клавиш",
    ["Show tooltips"] = "Показывать подсказки", ["Tooltip delay"] = "Задержка подсказок",
    ["Show in list"] = "Показывать в списке",
    ["Forbidden key"] = "Клавиша запрещена", ["Menu key"] = "Клавиша меню",
    ["Door"] = "Дверь", ["Soldier"] = "Солдат", ["Sleeper"] = "Спящий", ["Sleeping bag"] = "Спальник", ["Animal"] = "Животное",
    [" HP"] = " ХП", ["m"] = "м", ["HP: "] = "ХП: ",
    ["All"] = "Все", [" selected"] = " выбр.", ["Press a key..."] = "Нажмите клавишу...", ["PRESS KEY"] = "КЛАВИША...",
    ["Click outside to close"] = "Клик мимо: закрыть", ["Color"] = "Цвет",
    ["Click row: show/hide, swatch: color"] = "Клик: вкл/выкл, свотч: цвет",
    ["None"] = "Нет", ["Whitelist"] = "Друг", ["High priority"] = "Приоритет",
    ["StoneOre"] = "Каменная руда", ["IronOre"] = "Железная руда", ["SulfurOre"] = "Серная руда", ["Barrel"] = "Бочка", ["Golden berry"] = "Золотая ягода", ["Grass"] = "Трава",
    ["Pig"] = "Свинья", ["Wolf"] = "Волк", ["Bear"] = "Медведь", ["Alligator"] = "Аллигатор", ["Chicken"] = "Курица",
    ["Zombie"] = "Зомби", ["Ghost"] = "Призрак",
    ["Page "] = "Стр. ", ["  (click to switch)"] = "  (клик: листать)",
    ["Tools"] = "Инструменты", ["Building"] = "Постройки", ["Items"] = "Предметы", ["Materials"] = "Материалы", ["Clothing"] = "Одежда", ["Weapons"] = "Оружие", ["Other"] = "Прочее",
    ["Small Gift"] = "Малый подарок", ["Medium Gift"] = "Средний подарок", ["Big Gift"] = "Большой подарок",
    ["WoodenDoor"] = "Деревянная дверь", ["WoodenDoorway"] = "Деревянный проём", ["WoodenWall"] = "Деревянная стена", ["WoodenWindow"] = "Деревянное окно", ["WoodenCeiling"] = "Деревянный потолок",
    ["Rock"] = "Камень", ["Torch"] = "Факел", ["RepairHammer"] = "Молоток", ["BoxLabel"] = "Табличка",
    ["StoneAxe"] = "Каменный топор", ["StonePickAxe"] = "Каменная кирка", ["IronAxe"] = "Железный топор", ["IronPickAxe"] = "Железная кирка",
    ["Binocular"] = "Бинокль", ["Ladder"] = "Лестница", ["Lock"] = "Замок", ["TripBomb"] = "Липкая бомба",
    ["Stairs"] = "Лестница", ["MetalDoor"] = "Железная дверь", ["StoneWall"] = "Каменная стена", ["StoneWindow"] = "Каменное окно",
    ["StoneDoorway"] = "Каменный проём", ["StoneCeiling"] = "Каменный потолок", ["Ramp"] = "Рампа", ["Roof"] = "Крыша",
    ["Fence"] = "Забор", ["StoneFence"] = "Каменный забор",
    ["Campfire"] = "Костёр", ["Furnace"] = "Печь", ["SleepingBag"] = "Спальник", ["ProtectingSign"] = "Табличка защиты",
    ["ChestSmall"] = "Маленький сундук", ["ChestLarge"] = "Большой сундук", ["ChestPrivate"] = "Личный шкафчик",
    ["ChestStrong"] = "Сейф", ["ChestTrade"] = "Трейд бутка", ["Planter"] = "Грядка", ["RaidLogger"] = "Рейд логгер",
    ["Clock"] = "Часы", ["Lantern"] = "Фонарь", ["Mirror"] = "Зеркало",
    ["Cloth"] = "Ткань", ["String"] = "Нитки", ["Bandage"] = "Бинт", ["Medkit"] = "Аптечка", ["Hide"] = "Шкура",
    ["Stone"] = "Камень", ["Wood"] = "Дерево",
    ["RaggedShirt"] = "Рваная рубашка", ["RaggedPants"] = "Рваные штаны", ["MilitaryShirt"] = "Военная рубашка", ["MilitaryPants"] = "Военные штаны",
    ["KevlarShirt"] = "Кевларовая рубашка", ["KevlarPants"] = "Кевларовые штаны", ["PajamaShirt"] = "Пижамная рубашка", ["PajamaPants"] = "Пижамные штаны",
    ["XmasShirt"] = "Новогодняя рубашка", ["XmasPants"] = "Новогодние штаны",
    ["Bow"] = "Лук", ["Arrow"] = "Стрела", ["Crossbow"] = "Арбалет", ["Bolt"] = "Болт", ["Revolver"] = "Револьвер",
    ["PistolAmmo"] = "Патроны пистолета", ["Shotgun"] = "Дробовик", ["ShotgunAmmo"] = "Патроны дробовика",
    ["SubmachineGun"] = "Пистолет-пулемёт", ["SmgAmmo"] = "Патроны ПП", ["AssaultRifle"] = "Автомат", ["RifleAmmo"] = "Патроны автомата",
    ["Grenade"] = "Граната",
    ["WaterBottle"] = "Бутылка воды", ["Steak"] = "Стейк", ["Meat"] = "Мясо", ["Ectoplasm"] = "Эктоплазма",
    ["CrateKey"] = "Ключ от ящика", ["Snowball"] = "Снежок", ["XmasLights"] = "Гирлянда", ["Seeds"] = "Семена",
    ["Gingerbread"] = "Пряник", ["Berry"] = "Ягода",
    ["Raid calculator"] = "Калькулятор рейда",
    ["Combat"] = "Комбат", ["Aim assist"] = "Аим ассист", ["Enabled"] = "Включено",
    ["Show FOV"] = "Показывать FOV", ["Size"] = "Размер", ["Smoothness"] = "Плавность",
    ["Prediction"] = "Предсказание",
    ["Use - / + to count, Reset to clear"] = "Кнопки - / +: количество, Сброс: очистить",
    ["Buildings"] = "Постройки", ["Reset"] = "Сброс",
    ["Foundation"] = "Фундамент", ["Wooden Wall"] = "Дерев. стена", ["Wooden Doorway"] = "Дерев. проём", ["Wooden Ceiling"] = "Дерев. потолок", ["Wooden Door"] = "Дерев. дверь",
    ["Stone Wall"] = "Кам. стена", ["Stone Doorway"] = "Кам. проём", ["Stone Ceiling"] = "Кам. потолок", ["Metal Door"] = "Жел. дверь",
    [" dyn"] = " дин.",
    ["Dynamite"] = "Динамит", ["Iron"] = "Железо", ["Iron ore"] = "Жел. руда", ["Thread"] = "Нитки", ["Gunpowder"] = "Порох", ["Sulfur"] = "Сера", ["Sulfur ore"] = "Сер. руда", ["Fat"] = "Жир",
    [" (1 craft)"] = " (1 крафт)", [" crafts)"] = " кр.)",
}
menu.tr = function(text)
    if settings.lang == "ru" and menu.scopeMenu then
        return menu.ru[text] or text
    end
    return text
end
menu.trEsp = function(text)
    if settings.lang == "ru" and menu.scopeEsp then
        return menu.ru[text] or text
    end
    return text
end
loot.trEsp = menu.trEsp

menu.anim = {}
menu.animAt = nil
menu.hov = { x = 0, y = 0, w = 0, h = 0, a = 0, init = false }
menu.hoverRect = nil
menu.hoverOwner = nil
menu.prevHoverOwner = nil
menu.hoverTab = nil
menu.hoverSub = nil

menu.animTo = function(key, target, rate, dt)
    if STATE.bindActive("animOff") then
        menu.anim[key] = target
        return target
    end
    local cur = menu.anim[key]
    if cur == nil then
        cur = 0
    end
    if cur ~= target then
        local step = rate * dt
        if cur < target then
            cur = cur + step
            if cur > target then
                cur = target
            end
        else
            cur = cur - step
            if cur < target then
                cur = target
            end
        end
        menu.anim[key] = cur
    end
    return cur
end

menu.mix = function(a, b, t)
    if t <= 0 then
        return a
    end
    if t >= 1 then
        return b
    end
    return Color3.fromRGB(
        math.floor((a.R + (b.R - a.R) * t) * 255 + 0.5),
        math.floor((a.G + (b.G - a.G) * t) * 255 + 0.5),
        math.floor((a.B + (b.B - a.B) * t) * 255 + 0.5)
    )
end
COL.mix = menu.mix

menu.animRect = function(h, target, rect, baseAlpha, dt)
    if STATE.bindActive("animOff") then
        if target then
            h.x, h.y, h.w, h.h, h.init = target.x, target.y, target.w, target.h, true
            h.a = 1
        else
            h.a = 0
        end
    elseif target then
        if not h.init then
            h.x, h.y, h.w, h.h, h.init = target.x, target.y, target.w, target.h, true
        end
        local k = 1 - math.exp(-dt * 22)
        h.x = h.x + (target.x - h.x) * k
        h.y = h.y + (target.y - h.y) * k
        h.w = h.w + (target.w - h.w) * k
        h.h = h.h + (target.h - h.h) * k
        h.a = h.a + (1 - h.a) * (1 - math.exp(-dt * 18))
    else
        h.a = h.a + (0 - h.a) * (1 - math.exp(-dt * 14))
        if h.a < 0.01 then
            h.a = 0
        end
    end
    if h.a > 0.01 then
        rect.Position = Vector2.new(math.floor(h.x + 0.5), math.floor(h.y + 0.5))
        rect.Size = Vector2.new(math.max(0, math.floor(h.w + 0.5)), math.max(0, math.floor(h.h + 0.5)))
        rect.Transparency = h.a * baseAlpha
        rect.Visible = true
    else
        rect.Visible = false
    end
end

menu.fontPresets = {
    { value = "system", label = "System", w = 1.0 },
    { value = "mono", label = "Monospace", w = 1.16 },
}
menu.fonts = {}
menu.fontOptLabels = {}
menu.fontOptValues = {}
menu.fontRegular = Drawing.Fonts and Drawing.Fonts.System or nil
menu.fontBold = Drawing.Fonts and (Drawing.Fonts.SystemBold or Drawing.Fonts.System) or nil
menu.fontW = 1
menu.fontActive = nil
;(function()
    local F = Drawing.Fonts or {}
    for i = 1, #menu.fontPresets do
        local p = menu.fontPresets[i]
        local avail = (p.value == "system" and F.System ~= nil) or (p.value == "mono" and F.Monospace ~= nil)
        if avail then
            menu.fonts[#menu.fonts + 1] = p
        end
    end
    if #menu.fonts == 0 then
        menu.fonts[1] = menu.fontPresets[1]
    end
    for i = 1, #menu.fonts do
        menu.fontOptLabels[i] = menu.fonts[i].label
        menu.fontOptValues[i] = menu.fonts[i].value
    end
end)()

local RESOURCE_OPTIONS = { "StoneOre", "IronOre", "SulfurOre", "Barrel", "Golden berry", "Grass" }
local ANIMAL_OPTIONS = { "Pig", "Wolf", "Bear", "Alligator", "Chicken" }

local uiTabs = {
    {
        name = "Combat",
        items = {
            { kind = "section", label = "Aim assist" },
            { kind = "toggle", label = "Enabled", key = "aimEnabled" },
            { kind = "slider", label = "Distance", key = "aimDistance", min = 50, max = 2000, step = 10, decimals = 0 },
            { kind = "section", label = "FOV" },
            { kind = "toggle", label = "Show FOV", key = "aimFovShow" },
            { kind = "slider", label = "Size", key = "aimFov", min = 20, max = 600, step = 5, decimals = 0 },
            { kind = "section", label = "Smoothing" },
            { kind = "slider", label = "Smoothness", key = "aimSmooth", min = 1, max = 100, step = 1, decimals = 0 },
            { kind = "slider", label = "Prediction", key = "aimPredict", min = 0, max = 100, step = 1, decimals = 0 },
        },
    },
    {
        name = "Player",
        subs = {
            {
                name = "ESP",
                items = {
                    {
                        kind = "toggle",
                        label = "Players ESP",
                        key = "showPlayers",
                        options = {
                            { label = "Name", key = "playerName", colorKey = "colorPlayerName" },
                            { label = "Box", key = "playerBox", colorKey = "colorPlayerBox" },
                            { label = "Health Bar", key = "playerHealth", colorKey = "colorPlayerHealth" },
                            { label = "Health Text", key = "playerHealthText", colorKey = "colorPlayerHealthText" },
                            { label = "Distance", key = "playerDistance", colorKey = "colorPlayerDistance" },
                        },
                    },
                    { kind = "slider", label = "Player Distance", key = "playerMaxDistance", min = 0, max = 5000, step = 50, decimals = 0 },
                },
            },
            {
                name = "Player list",
                items = {
                    { kind = "section", label = "Players" },
                    { kind = "playerrow", slot = 1 },
                    { kind = "playerrow", slot = 2 },
                    { kind = "playerrow", slot = 3 },
                    { kind = "playerrow", slot = 4 },
                    { kind = "playerrow", slot = 5 },
                    { kind = "playerrow", slot = 6 },
                    { kind = "playerrow", slot = 7 },
                    { kind = "playerrow", slot = 8 },
                    { kind = "playerrow", slot = 9 },
                    { kind = "playerrow", slot = 10 },
                    { kind = "section", label = "Colors" },
                    { kind = "openpick", label = "Whitelist Color", key = "colorWhitelist", dr = 95, dg = 168, db = 255 },
                    { kind = "openpick", label = "High Priority Color", key = "colorHighPriority", dr = 255, dg = 77, db = 77 },
                },
            },
        },
    },
    {
        name = "Visuals",
        subs = {
            {
                name = "ESP",
                items = {
                    { kind = "section", label = "Farm" },
                    { kind = "toggle", label = "Military Crate", key = "showMilitaryCrate" },
                    { kind = "toggle", label = "Loot", key = "showLoot" },
                    { kind = "button", label = "Loot types", action = "loot" },
                    { kind = "toggle", label = "Resources", key = "showResources" },
                    { kind = "multi", label = "Resource Types", key = "resourceFilter", options = RESOURCE_OPTIONS, colorKeys = RESOURCE_COLOR_KEYS },
                    { kind = "section", label = "Mobs" },
                    { kind = "toggle", label = "Soldiers", key = "showSoldiers", colorKey = "colorSoldier", options = { { label = "Show HP", key = "showSoldierHP" } } },
                    { kind = "toggle", label = "Animals", key = "showAnimals" },
                    { kind = "multi", label = "Animal Types", key = "animalFilter", options = ANIMAL_OPTIONS, colorKeys = ANIMAL_COLORS.keys },
                    { kind = "toggle", label = "Monsters", key = "showMonsters" },
                    { kind = "multi", label = "Monster Types", key = "monsterFilter", options = MONSTER_COLORS.options, colorKeys = MONSTER_COLORS.keys },
                },
            },
            {
                name = "Interface",
                items = {
                    {
                        kind = "toggle",
                        label = "Scoreboard",
                        key = "scoreboard",
                        options = {
                            { label = "Local player", key = "scoreboardLocal", colorKey = "colorScoreboardLocal" },
                        },
                    },
                    { kind = "toggle", label = "Keybind list", key = "showBindList" },
                    {
                        kind = "toggle",
                        label = "Show tooltips",
                        key = "showTooltips",
                        options = {
                            { kind = "slider", label = "Tooltip delay", key = "tooltipDelay", min = 0, max = 5, step = 0.25, decimals = 2 },
                        },
                    },
                },
            },
        },
    },
    {
        name = "Raid",
        items = {
            { kind = "section", label = "Chests" },
            { kind = "toggle", label = "Chest Small", key = "showChestSmall" },
            { kind = "toggle", label = "Chest Large", key = "showChestLarge" },
            { kind = "toggle", label = "Chest Private", key = "showChestPrivate" },
            { kind = "toggle", label = "Chest Strong", key = "showChestStrong" },
            { kind = "section", label = "Base" },
            { kind = "toggle", label = "Doors", key = "showDoors" },
            { kind = "toggle", label = "Show Door HP", key = "showDoorHP" },
            { kind = "slider", label = "Door Max Distance", key = "doorMaxDistance", min = 100, max = 3000, step = 50, decimals = 0 },
            { kind = "toggle", label = "Protection Signs", key = "showProtectionSigns" },
            { kind = "toggle", label = "Raid Logger", key = "showRaidLogger" },
            { kind = "toggle", label = "Trip Bomb", key = "showTripBomb" },
            { kind = "button", label = "Raid calculator", action = "raidcalc" },
            { kind = "section", label = "Players" },
            { kind = "toggle", label = "Sleepers", key = "showSleepers" },
            { kind = "toggle", label = "Sleeping Bags", key = "showSleepingBags" },
        },
    },
    {
        name = "Settings",
        items = {
            { kind = "slider", label = "Max Distance", key = "maxDistance", min = 100, max = 3000, step = 50, decimals = 0 },
            { kind = "toggle", label = "Resolve nicknames", key = "resolveNames" },
            { kind = "section", label = "Interface" },
            { kind = "openpick", label = "Accent Color", key = "accent" },
            { kind = "choice", label = "Menu Font", key = "menuFont", options = menu.fontOptLabels, values = menu.fontOptValues },
            { kind = "toggle", label = "Remove animations", key = "animOff" },
            { kind = "toggle", label = "Block input if menu open", key = "blockInput" },
            { kind = "keybind", label = "Menu Keybind", key = "menuKey" },
            { kind = "choice", label = "Language", key = "lang", options = { "English", "Русский" }, values = { "en", "ru" } },
            { kind = "multi", label = "Translation", key = "langScope", options = { "Menu", "ESP" } },
        },
    },
}

for i = 1, #uiTabs do
    local tab = uiTabs[i]
    if tab.subs then
        tab.subIdx = 1
        tab.items = tab.subs[1].items
    end
end

STATE.bindActive = function(key)
    if settings[key] ~= true then
        return false
    end
    local b = menu.binds[key]
    if not b or b.type == "always" then
        return true
    end
    if not b.vk or b.vk == 0 then
        return false
    end
    if b.type == "toggle" then
        return b.on == true
    elseif b.type == "hold" then
        return b.down == true
    end
    return true
end

(function()
    local items = {}
    for ti = 1, #uiTabs do
        local tab = uiTabs[ti]
        local groups = tab.subs
        if not groups then
            groups = { tab }
        end
        for gi = 1, #groups do
            local list = groups[gi].items
            for ii = 1, #list do
                local item = list[ii]
                if item.kind == "toggle" and item.key and item.key ~= "showBindList" then
                    items[#items + 1] = item
                end
            end
        end
    end
    menu.bindItems = items
    for i = 1, #items do
        menu.binds[items[i].key] = { vk = 0, type = "always", on = false, down = false, prev = false, show = true }
    end
    for token in string.gmatch(tostring(settings.funcBinds or ""), "[^,]+") do
        local k, vk, ty, fl = string.match(token, "^([%w_]+):(%d+):([ath]):?([%w]*)")
        if k and menu.binds[k] then
            local b = menu.binds[k]
            vk = tonumber(vk) or 0
            if vk ~= 0 and (STATE.bindBlocked[vk] or vk < 3 or vk == 0x10 or vk == 0x11 or vk == 0x12 or vk > 254 or vk == settings.menuKey) then
                vk = 0
            end
            b.vk = vk
            b.type = ty == "t" and "toggle" or (ty == "h" and "hold" or "always")
            b.show = fl ~= "0"
        end
    end
end)()

menu.saveBinds = function()
    local parts = {}
    for i = 1, #menu.bindItems do
        local key = menu.bindItems[i].key
        local b = menu.binds[key]
        if b then
            local tl = b.type == "toggle" and "t" or (b.type == "hold" and "h" or "a")
            local sl = b.show == false and "0" or "1"
            parts[#parts + 1] = key .. ":" .. tostring(b.vk or 0) .. ":" .. tl .. ":" .. sl
        end
    end
    settings.funcBinds = table.concat(parts, ",")
    settingsDirty = true
end

local sizedTexts = {}

local function dtext(text, size, color, bold, z)
    local t = dnew("Text")
    if not t then
        return nil
    end
    t.Text = text
    t.Size = size
    t.Color = color
    t.Font = bold and menu.fontBold or menu.fontRegular
    t.Outline = false
    t.Center = false
    t.Visible = false
    t.ZIndex = z or 20
    sizedTexts[#sizedTexts + 1] = { obj = t, size = size, bold = bold and true or false }
    return t
end

menu.applyFont = function()
    local chosen = menu.fonts[1]
    for i = 1, #menu.fonts do
        if menu.fonts[i].value == settings.menuFont then
            chosen = menu.fonts[i]
            break
        end
    end
    if settings.menuFont ~= chosen.value then
        settings.menuFont = chosen.value
        settingsDirty = true
    end
    local F = Drawing.Fonts or {}
    local reg, bold
    if chosen.value == "mono" then
        reg = F.Monospace or F.System
        bold = F.MonospaceBold or reg
    else
        reg = F.System
        bold = F.SystemBold or reg
    end
    menu.fontRegular, menu.fontBold, menu.fontW = reg, bold, chosen.w
    menu.fontActive = chosen.value
    for i = 1, #sizedTexts do
        local e = sizedTexts[i]
        e.obj.Font = e.bold and bold or reg
    end
end

local function drect(color, z)
    local s = dnew("Square")
    if not s then
        return nil
    end
    s.Filled = true
    s.Color = color
    s.Outline = false
    s.Transparency = 1
    s.Visible = false
    s.ZIndex = z or 12
    return s
end

local widthCache = {}

local CHAR_W = {
    [" "] = 278, ["!"] = 278, ['"'] = 355, ["#"] = 556, ["$"] = 556, ["%"] = 889,
    ["&"] = 667, ["'"] = 191, ["("] = 333, [")"] = 333, ["*"] = 389, ["+"] = 584,
    [","] = 278, ["-"] = 333, ["."] = 278, ["/"] = 278, [":"] = 278, [";"] = 278,
    ["<"] = 584, ["="] = 584, [">"] = 584, ["?"] = 556, ["@"] = 1015, ["["] = 278,
    ["\\"] = 278, ["]"] = 278, ["^"] = 469, ["_"] = 556, ["`"] = 333, ["{"] = 334,
    ["|"] = 260, ["}"] = 334, ["~"] = 584,
    ["A"] = 667, ["B"] = 667, ["C"] = 722, ["D"] = 722, ["E"] = 667, ["F"] = 611,
    ["G"] = 778, ["H"] = 722, ["I"] = 278, ["J"] = 500, ["K"] = 667, ["L"] = 556,
    ["M"] = 833, ["N"] = 722, ["O"] = 778, ["P"] = 667, ["Q"] = 778, ["R"] = 722,
    ["S"] = 667, ["T"] = 611, ["U"] = 722, ["V"] = 667, ["W"] = 944, ["X"] = 667,
    ["Y"] = 667, ["Z"] = 611,
    ["a"] = 556, ["b"] = 556, ["c"] = 500, ["d"] = 556, ["e"] = 556, ["f"] = 278,
    ["g"] = 556, ["h"] = 556, ["i"] = 222, ["j"] = 222, ["k"] = 500, ["l"] = 222,
    ["m"] = 833, ["n"] = 556, ["o"] = 556, ["p"] = 556, ["q"] = 556, ["r"] = 333,
    ["s"] = 500, ["t"] = 278, ["u"] = 556, ["v"] = 500, ["w"] = 722, ["x"] = 500,
    ["y"] = 500, ["z"] = 500,
}
for d = 0, 9 do
    CHAR_W[tostring(d)] = 556
end

local function measureText(text, baseSize, bold, S)
    text = tostring(text)
    local size = math.max(8, math.floor(baseSize * (S or 1) + 0.5))
    local key = text .. "|" .. size .. "|" .. (bold and "b" or "n")
    local cached = widthCache[key]
    if cached then
        return cached
    end
    local total = 0
    local i = 1
    local n = #text
    while i <= n do
        local b = string.byte(text, i)
        if b < 0x80 then
            total = total + (CHAR_W[string.sub(text, i, i)] or 556)
            i = i + 1
        elseif b >= 0xF0 then
            total = total + 1100
            i = i + 4
        elseif b >= 0xE0 then
            total = total + 1000
            i = i + 3
        elseif b >= 0xC0 then
            total = total + 620
            i = i + 2
        else
            i = i + 1
        end
    end
    local w = total * size * 0.00086
    if bold then
        w = w * 1.04
    end
    widthCache[key] = w
    return w
end

menu.textW = function(text, baseSize, bold, S)
    return measureText(text, baseSize, bold, S) * (menu.fontW or 1)
end

local chrome = {}
chrome.bg = drect(COL.content, 10)
chrome.titleBar = drect(COL.title, 11)
chrome.sidebar = drect(COL.sidebar, 11)
chrome.divider = drect(COL.border, 12)
chrome.titleText = dtext("Catastrophia", 15, COL.text, true, 20)
chrome.hint = dtext("RShift", 11, COL.muted, false, 20)

;(function()
    local pink = Color3.fromRGB(255, 200, 235)
    menu.rim = {}
    for i = 1, 10 do
        local s = dnew("Square")
        if s then
            s.Filled = false
            s.Thickness = 1
            s.Color = pink
            s.Transparency = 0.08
            s.Outline = false
            s.Visible = false
            s.ZIndex = 9
            menu.rim[i] = s
        end
    end
    menu.titleRule = {}
    local segs = 12
    local c0 = Color3.fromRGB(34, 34, 38)
    for i = 1, segs do
        local s = drect(COL.mix(c0, COL.accent, (i - 1) / (segs - 1)), 12)
        if s then
            menu.titleRule[i] = s
        end
    end
end)()

local hoverRect = drect(COL.hover, 15)
hoverRect.Transparency = 0.35

menu.resetHover = function()
    menu.hoverTab = nil
    menu.hoverSub = nil
    menu.hoverRect = nil
    menu.hoverOwner = nil
    menu.hov.a = 0
    menu.hov.init = false
    hoverRect.Visible = false
end

for i = 1, #uiTabs do
    local tab = uiTabs[i]
    tab.bg = drect(COL.sidebar, 12)
    tab.line = drect(COL.accent, 13)
    tab.text = dtext(tab.name, 13, COL.muted, false, 20)
end

for ti = 1, #uiTabs do
    local tab = uiTabs[ti]
    if tab.subs then
        for si = 1, #tab.subs do
            local sub = tab.subs[si]
            sub.bg = drect(COL.sidebar, 15)
            sub.text = dtext(sub.name, 12, COL.muted, false, 20)
        end
    end
    local groups = tab.subs
    if not groups then
        groups = { { items = tab.items } }
    end
    for gi = 1, #groups do
        local groupItems = groups[gi].items
        for ii = 1, #groupItems do
            local item = groupItems[ii]
        if item.kind == "section" then
            item.text = dtext(item.label, 12, COL.muted, true, 20)
        elseif item.kind == "toggle" then
            item.box = drect(COL.track, 16)
            item.bindBg = drect(COL.field, 15)
            item.bindBg.Visible = false
            item.text = dtext(item.label, 13, COL.text, false, 20)
            item.bindText = dtext("", 11, COL.muted, false, 20)
            if item.colorKey then
                item.colorBtn = drect(COL.muted, 16)
            end
            if item.options then
                item.gearBg = drect(COL.track, 16)
                item.gearText = dtext("...", 11, COL.muted, true, 20)
                item.panel = drect(COL.panel, 14)
                for oi = 1, #item.options do
                    local opt = item.options[oi]
                    if opt.kind == "slider" then
                        opt.text = dtext(opt.label, 12, COL.text, false, 20)
                        opt.valueText = dtext("0.00", 11, COL.white, true, 20)
                        opt.valueText.Center = false
                        opt.track = drect(COL.field, 16)
                        opt.fill = drect(COL.accent, 17)
                        opt.knob = drect(COL.white, 18)
                    else
                        opt.box = drect(COL.track, 16)
                        opt.text = dtext(opt.label, 12, COL.text, false, 20)
                        if opt.colorKey then
                            opt.colorBtn = drect(COL.muted, 16)
                        end
                    end
                end
            end
        elseif item.kind == "slider" then
            item.text = dtext(item.label, 13, COL.text, false, 20)
            item.valueText = dtext("", 12, COL.white, true, 20)
            item.valueText.Outline = true
            item.valueText.Center = true
            item.track = drect(COL.field, 16)
            item.fill = drect(COL.accent, 17)
            item.knob = drect(COL.white, 18)
        elseif item.kind == "multi" then
            item.text = dtext(item.label, 13, COL.text, false, 20)
            item.valueText = dtext("", 12, COL.muted, false, 20)
            item.arrow = dtext("v", 12, COL.muted, false, 20)
            item.selected = {}
            local current = settings[item.key]
            local hasCurrent = type(current) == "table" and #current > 0
            for oi = 1, #item.options do
                item.selected[item.options[oi]] = not hasCurrent
            end
            if hasCurrent then
                for oi = 1, #current do
                    item.selected[current[oi]] = true
                end
            end
        elseif item.kind == "choice" then
            item.text = dtext(item.label, 13, COL.text, false, 20)
            item.valueText = dtext("", 12, COL.muted, false, 20)
            item.arrow = dtext("v", 12, COL.muted, false, 20)
        elseif item.kind == "keybind" then
            item.text = dtext(item.label, 13, COL.text, false, 20)
            item.valueText = dtext("", 12, COL.muted, false, 20)
            item.arrow = dtext(">", 12, COL.muted, false, 20)
        elseif item.kind == "playerrow" then
            item.text = dtext("", 13, COL.text, false, 20)
            item.valueText = dtext("", 12, COL.muted, false, 20)
            item.arrow = dtext(">", 12, COL.muted, false, 20)
        elseif item.kind == "pager" then
            item.text = dtext("", 12, COL.muted, false, 20)
        elseif item.kind == "button" then
            item.text = dtext(item.label, 13, COL.text, false, 20)
            item.arrow = dtext(">", 12, COL.muted, false, 20)
        elseif item.kind == "openpick" then
            item.text = dtext(item.label, 13, COL.text, false, 20)
            item.hex = dtext("", 12, COL.muted, false, 20)
            item.swatch = drect(COL.accent, 16)
        end
        end
    end
end

local popup = {}
popup.bg = drect(COL.panel, 30)
popup.title = dtext("", 12, COL.muted, true, 32)
popup.options = {}
for i = 1, POPUP_ROWS do
    popup.options[i] = {
        box = drect(COL.track, 32),
        text = dtext("", 13, COL.text, false, 32),
        swatch = drect(COL.white, 32),
        ax = 0,
        ay = 0,
        aw = 0,
        ah = 0,
        index = nil,
    }
end
popup.prev = dtext("<", 14, COL.text, true, 33)
popup.next = dtext(">", 14, COL.text, true, 33)
popup.page = dtext("", 11, COL.muted, false, 33)
popup.hover = drect(COL.hover, 31)
popup.hover.Transparency = 0.35
popup.hover.Visible = false
popup.hov = { x = 0, y = 0, w = 0, h = 0, a = 0, init = false }
popup.hoverTarget = nil
popup.resetHover = function()
    popup.hoverTarget = nil
    popup.hov.a = 0
    popup.hov.init = false
    popup.hover.Visible = false
end

local picker = {}
picker.bg = drect(COL.panel, 34)
picker.title = dtext("", 12, COL.text, true, 36)
picker.preview = drect(COL.white, 36)
picker.hex = dtext("#FFFFFF", 12, COL.muted, false, 36)
picker.hint = dtext("Click outside to close", 10, COL.muted, false, 36)
picker.labels = {}
picker.tracks = {}
picker.fills = {}
picker.values = {}
for _, ch in ipairs({ "r", "g", "b" }) do
    picker.labels[ch] = dtext(string.upper(ch), 11, COL.muted, true, 36)
    picker.tracks[ch] = drect(COL.track, 35)
    picker.fills[ch] = drect(COL.accent, 36)
    picker.values[ch] = dtext("0", 11, COL.text, false, 36)
end

(function()
menu.bpUI = {}
menu.bpUI.bg = drect(COL.panel, 40)
menu.bpUI.title = dtext("", 12, COL.text, true, 42)
menu.bpUI.lblKey = dtext("Key", 12, COL.muted, false, 42)
menu.bpUI.keyBg = drect(COL.track, 42)
menu.bpUI.keyVal = dtext("Unbound", 12, COL.text, false, 43)
menu.bpUI.lblType = dtext("Type", 12, COL.muted, false, 42)
menu.bpUI.lblShow = dtext("Show in list", 12, COL.muted, false, 42)
menu.bpUI.showBg = drect(COL.track, 42)
menu.bpUI.hint = dtext("Click outside to close", 10, COL.muted, false, 42)
menu.bpUI.typeBtns = {}
for i = 1, 3 do
    menu.bpUI.typeBtns[i] = { bg = drect(COL.track, 42), text = dtext("", 11, COL.text, false, 43) }
end
menu.bpUI.typeValues = { "always", "toggle", "hold" }
menu.bpUI.typeLabels = { "Always", "Toggle", "Hold" }

menu.setBindPopVisible = function(v)
    menu.bpUI.bg.Visible = v
    menu.bpUI.title.Visible = v
    menu.bpUI.lblKey.Visible = v
    menu.bpUI.keyBg.Visible = v
    menu.bpUI.keyVal.Visible = v
    menu.bpUI.lblType.Visible = v
    menu.bpUI.lblShow.Visible = v
    menu.bpUI.showBg.Visible = v
    menu.bpUI.hint.Visible = v
    for i = 1, #menu.bpUI.typeBtns do
        menu.bpUI.typeBtns[i].bg.Visible = v
        menu.bpUI.typeBtns[i].text.Visible = v
    end
end
menu.setBindPopVisible(false)

menu.layoutBindPop = function()
    local pop = menu.bindPop
    if not pop then
        return
    end
    local item = pop.item
    local S = menu.S or 1
    local rowH = math.max(22, math.floor(26 * S + 0.5))
    local headerH = math.max(20, math.floor(26 * S + 0.5))
    local hintH = math.max(16, math.floor(20 * S + 0.5))
    local pad = math.floor(10 * S + 0.5)
    local px = item.x
    local pw = item.w
    local ph = headerH + rowH * 3 + hintH
    local py = item.y + item.h + math.floor(2 * S + 0.5)
    if py + ph > viewY - 2 then
        py = item.y - ph - math.floor(2 * S + 0.5)
    end
    if py < 2 then
        py = 2
    end
    if py + ph > viewY - 2 then
        py = math.max(2, viewY - 2 - ph)
    end
    menu.bpUI.x, menu.bpUI.y, menu.bpUI.w, menu.bpUI.h = px, py, pw, ph
    menu.bpUI.bg.Position = Vector2.new(px, py)
    menu.bpUI.bg.Size = Vector2.new(pw, ph)
    menu.bpUI.title.Text = menu.tr(item.label) .. " - " .. menu.tr("Keybind")
    menu.bpUI.lblKey.Text = menu.tr("Key")
    menu.bpUI.lblType.Text = menu.tr("Type")
    menu.bpUI.lblShow.Text = menu.tr("Show in list")
    menu.bpUI.hint.Text = menu.tr("Click outside to close")
    menu.bpUI.title.Position = Vector2.new(px + pad, py + math.floor(6 * S + 0.5))

    local rightW = math.floor(pw * 0.5)
    local valX = px + pw - pad - rightW
    local textOff = math.floor((rowH - 11 * S) / 2 + 1 * S + 0.5)
    local function rowY(r)
        return py + headerH + (r - 1) * rowH
    end

    local y1 = rowY(1)
    menu.bpUI.lblKey.Position = Vector2.new(px + pad, y1 + textOff)
    menu.bpUI.keyBg.Position = Vector2.new(valX, y1 + math.floor(2 * S + 0.5))
    menu.bpUI.keyBg.Size = Vector2.new(rightW, rowH - math.floor(4 * S + 0.5))
    menu.bpUI.keyVal.Position = Vector2.new(valX + math.floor(8 * S + 0.5), y1 + textOff)
    menu.bpUI.keyHit = { x = valX - 2, y = y1, w = rightW + 4, h = rowH }

    local gap = math.floor(4 * S + 0.5)
    local y2 = rowY(2)
    menu.bpUI.lblType.Position = Vector2.new(px + pad, y2 + textOff)
    local bw = math.floor((rightW - gap * 2) / 3)
    for i = 1, 3 do
        local btn = menu.bpUI.typeBtns[i]
        local bx = valX + (i - 1) * (bw + gap)
        btn.bg.Position = Vector2.new(bx, y2 + math.floor(2 * S + 0.5))
        btn.bg.Size = Vector2.new(bw, rowH - math.floor(4 * S + 0.5))
        btn.tx, btn.ty, btn.tw, btn.th = bx, y2 + math.floor(2 * S + 0.5), bw, rowH - math.floor(4 * S + 0.5)
        btn.text.Text = menu.tr(menu.bpUI.typeLabels[i])
        local tw = menu.textW(btn.text.Text, 11, false, S)
        btn.text.Position = Vector2.new(bx + math.floor((bw - tw) / 2 + 0.5), y2 + textOff)
    end

    local y3 = rowY(3)
    local fbShow = menu.binds[pop.key]
    local showOn = fbShow and fbShow.show ~= false
    local check = math.max(8, math.floor(13 * S + 0.5))
    menu.bpUI.lblShow.Position = Vector2.new(px + pad, y3 + textOff)
    menu.bpUI.showBg.Position = Vector2.new(px + pw - pad - check, y3 + math.floor((rowH - check) / 2))
    menu.bpUI.showBg.Size = Vector2.new(check, check)
    menu.bpUI.showHit = { x = px + pad, y = y3, w = pw - pad * 2, h = rowH }
    menu.bpUI.showBg.Color = showOn and COL.accent or COL.track
    menu.bpUI.showCk = tostring(showOn) .. "|" .. tostring(COL.accentKey)

    menu.bpUI.hint.Position = Vector2.new(px + pad, py + ph - hintH + math.floor(4 * S + 0.5))
end

menu.blUI = { rows = {} }
menu.blUI.bg = drect(COL.panel, 58)
menu.blUI.titleBar = drect(COL.title, 59)
menu.blUI.title = dtext("Keybind list", 12, Color3.fromRGB(245, 220, 238), true, 62)
for i = 1, math.max(1, #menu.bindItems) do
    menu.blUI.rows[i] = {
        bar = drect(COL.accent, 61),
        text = dtext("", 11, COL.text, false, 62),
    }
end
menu.bindList = {
    x = tonumber(settings.bindListX) or 24,
    y = tonumber(settings.bindListY) or 140,
    w = 0,
    h = 0,
    titleH = 0,
    entries = {},
    visible = false,
    dragging = false,
    dragDX = 0,
    dragDY = 0,
    wasPressed = false,
}

menu.updateBindList = function()
    local list = menu.bindList
    local entries = {}
    for i = 1, #menu.bindItems do
        local item = menu.bindItems[i]
        local b = menu.binds[item.key]
        if b and b.vk and b.vk ~= 0 and b.show ~= false and STATE.bindActive(item.key) then
            entries[#entries + 1] = { item = item, b = b }
        end
    end
    list.entries = entries
    local n = #entries
    local show = settings.showBindList == true and (n > 0 or menu.visible)
    list.visible = show
    menu.blUI.bg.Visible = show
    menu.blUI.titleBar.Visible = show
    menu.blUI.title.Visible = show
    for i = 1, #menu.blUI.rows do
        local row = menu.blUI.rows[i]
        row.bar.Visible = show and i <= n
        row.text.Visible = show and i <= n
    end
    if not show then
        list.dragging = false
        list.w, list.h = 0, 0
        return
    end
    local pad = 9
    local rowH = 21
    local titleH = 24
    local titleText = menu.tr("Keybind list")
    if menu.blUI.title.Text ~= titleText then
        menu.blUI.title.Text = titleText
    end
    if menu.blUI.fontKey ~= menu.fontActive then
        menu.blUI.fontKey = menu.fontActive
        menu.blUI.title.Font = menu.fontBold
    end
    local maxW = menu.textW(titleText, 12, true, 1)
    for i = 1, n do
        local e = entries[i]
        local txt = menu.tr(e.item.label) .. "  [" .. keyName(e.b.vk) .. "]"
        local tw = menu.textW(txt, 11, false, 1)
        if tw > maxW then
            maxW = tw
        end
    end
    local w = math.ceil(maxW) + pad * 2 + 6
    local h = titleH + n * rowH + 2
    local vw, vh = viewX, viewY
    if list.x > vw - 4 - w then
        list.x = vw - 4 - w
    end
    if list.x < 4 then
        list.x = 4
    end
    if list.y > vh - 4 - h then
        list.y = vh - 4 - h
    end
    if list.y < 4 then
        list.y = 4
    end
    list.w, list.h, list.titleH = w, h, titleH
    local x, y = list.x, list.y
    menu.blUI.bg.Position = Vector2.new(x, y)
    menu.blUI.bg.Size = Vector2.new(w, h)
    menu.blUI.titleBar.Position = Vector2.new(x, y)
    menu.blUI.titleBar.Size = Vector2.new(w, titleH)
    menu.blUI.title.Position = Vector2.new(x + pad, y + 5)
    local key = tostring(menu.langActive) .. "|" .. tostring(COL.accentKey) .. "|" .. tostring(menu.fontActive)
    for i = 1, n do
        local e = entries[i]
        local row = menu.blUI.rows[i]
        local ry = y + titleH + (i - 1) * rowH
        local txt = menu.tr(e.item.label) .. "  [" .. keyName(e.b.vk) .. "]"
        local active = STATE.bindActive(e.item.key)
        local ck = key .. "|" .. tostring(x) .. "," .. tostring(y) .. "|" .. tostring(active) .. "|" .. tostring(e.b.type) .. "|" .. tostring(e.b.vk) .. "|" .. tostring(e.item.key)
        if row.shown ~= ck then
            row.shown = ck
            row.text.Text = txt
            row.text.Font = menu.fontRegular
            row.text.Position = Vector2.new(x + pad + 6, ry + 4)
            row.text.Color = active and COL.accent or COL.text
            row.bar.Position = Vector2.new(x + pad, ry + 4)
            row.bar.Size = Vector2.new(2, rowH - 8)
            row.bar.Color = active and COL.accent or COL.track
        end
    end
    for i = n + 1, #menu.blUI.rows do
        local row = menu.blUI.rows[i]
        row.shown = nil
    end
end

end)()

local lootWin = { rows = {} }
lootWin.bg = drect(COL.panel, 21)
lootWin.titleBar = drect(COL.title, 22)
lootWin.title = dtext("Loot types", 13, COL.text, true, 24)
lootWin.hint = dtext("Click row: show/hide, swatch: color", 10, COL.muted, false, 24)
lootWin.close = drect(COL.track, 23)
lootWin.closeText = dtext("x", 12, COL.text, true, 24)
lootWin.hover = drect(COL.hover, 22)
lootWin.hover.Transparency = 0.35
lootWin.hov = { x = 0, y = 0, w = 0, h = 0, a = 0, init = false }
lootWin.hoverTarget = nil
lootWin.resetHover = function()
    lootWin.hoverTarget = nil
    lootWin.hov.a = 0
    lootWin.hov.init = false
    lootWin.hover.Visible = false
end
lootWin.prev = drect(COL.track, 23)
lootWin.prevText = dtext("<", 13, COL.text, true, 24)
lootWin.next = drect(COL.track, 23)
lootWin.nextText = dtext(">", 13, COL.text, true, 24)
lootWin.page = dtext("", 11, COL.muted, false, 24)
lootWin.headers = {}
for i = 1, #LOOT_CATEGORIES + 1 do
    lootWin.headers[i] = dtext("", 12, COL.muted, true, 24)
end
lootWin.rows = {}
for i = 1, math.max(1, #loot.roster) do
    lootWin.rows[i] = {
        text = dtext("", 12, COL.text, false, 24),
        swatch = drect(COL.white, 25),
        box = drect(COL.track, 25),
        rx = 0,
        ry = 0,
        rw = 0,
        rh = 0,
        nm = nil,
    }
end

;(function()
    local rc = {
        open = false,
        win = nil,
        buildings = {
            { name = "Foundation", dyn = 10 },
            { name = "Wooden Wall", dyn = 4 },
            { name = "Wooden Doorway", dyn = 4 },
            { name = "Wooden Ceiling", dyn = 4 },
            { name = "Wooden Door", dyn = 2 },
            { name = "Stone Wall", dyn = 8 },
            { name = "Stone Doorway", dyn = 8 },
            { name = "Stone Ceiling", dyn = 8 },
            { name = "Metal Door", dyn = 4 },
        },
        counts = {},
        rows = {},
        results = {},
        values = {},
        result = {},
    }

    rc.bg = drect(COL.panel, 21)
    rc.titleBar = drect(COL.title, 22)
    rc.title = dtext("Raid calculator", 13, COL.text, true, 25)
    rc.hint = dtext("Use - / + to count, Reset to clear", 10, COL.muted, false, 25)
    rc.close = drect(COL.track, 23)
    rc.closeText = dtext("x", 12, COL.text, true, 25)
    rc.hover = drect(COL.hover, 24)
    rc.hover.Transparency = 0.35
    rc.hov = { x = 0, y = 0, w = 0, h = 0, a = 0, init = false }
    rc.hoverTarget = nil
    rc.resetHover = function()
        rc.hoverTarget = nil
        rc.hov.a = 0
        rc.hov.init = false
        rc.hover.Visible = false
    end
    rc.headL = dtext("Buildings", 11, COL.muted, true, 25)
    rc.headR = dtext("Resources", 11, COL.muted, true, 25)
    rc.resetBg = drect(COL.track, 23)
    rc.resetText = dtext("Reset", 11, COL.text, false, 25)

    for i = 1, #rc.buildings do
        rc.counts[i] = 0
        rc.rows[i] = {
            label = dtext(rc.buildings[i].name, 12, COL.text, false, 25),
            cost = dtext(tostring(rc.buildings[i].dyn) .. menu.tr(" dyn"), 11, COL.muted, false, 25),
            minus = drect(COL.track, 23),
            minusText = dtext("-", 12, COL.text, true, 25),
            count = dtext("0", 12, COL.muted, true, 25),
            plus = drect(COL.track, 23),
            plusText = dtext("+", 12, COL.text, true, 25),
        }
    end

    local resultDefs = {
        { key = "dyn", label = "Dynamite", bold = true, accent = true },
        { key = "iron", label = "Iron" },
        { key = "ironOre", label = "Iron ore", muted = true },
        { key = "thread", label = "Thread" },
        { key = "grass", label = "Grass", muted = true },
        { key = "powder", label = "Gunpowder" },
        { key = "sulfur", label = "Sulfur", muted = true },
        { key = "sulfurOre", label = "Sulfur ore", muted = true },
        { key = "fat", label = "Fat", muted = true },
    }
    for i = 1, #resultDefs do
        local def = resultDefs[i]
        rc.results[i] = {
            key = def.key,
            eng = def.label,
            bold = def.bold == true,
            accent = def.accent == true,
            label = dtext(def.label, 12, def.muted and COL.muted or COL.text, def.bold == true, 25),
            value = dtext("0", 12, def.accent and COL.accent or COL.text, def.bold == true, 25),
        }
    end

    rc.recalc = function()
        local dyn = 0
        for i = 1, #rc.buildings do
            dyn = dyn + (rc.counts[i] or 0) * rc.buildings[i].dyn
        end
        local iron = dyn * 25
        local ironBatches = math.ceil(iron / 25)
        local ironOre = ironBatches * 250
        local thread = dyn * 25
        local threadBatches = math.ceil(thread / 10)
        local grass = threadBatches * 200
        local powder = dyn * 100
        local powderBatches = math.ceil(powder / 20)
        local fat = powderBatches * 5
        local sulfur = powderBatches * 10
        local sulfurOre = math.ceil(sulfur / 10) * 100
        local function craft(n)
            if n <= 0 then
                return ""
            elseif n == 1 then
                return menu.tr(" (1 craft)")
            end
            return " (" .. tostring(n) .. menu.tr(" crafts)")
        end
        rc.result.dyn = tostring(dyn)
        rc.result.iron = tostring(iron) .. craft(ironBatches)
        rc.result.ironOre = tostring(ironOre)
        rc.result.thread = tostring(thread) .. craft(threadBatches)
        rc.result.grass = tostring(grass)
        rc.result.powder = tostring(powder) .. craft(powderBatches)
        rc.result.sulfur = tostring(sulfur)
        rc.result.sulfurOre = tostring(sulfurOre)
        rc.result.fat = tostring(fat)
        for i = 1, #rc.results do
            rc.values[i] = rc.result[rc.results[i].key] or ""
        end
    end

    rc.layout = function()
        local S = menu.S or 1
        local vw, vh = viewX, viewY
        if vw < 320 then
            vw = 320
        end
        if vh < 240 then
            vh = 240
        end
        local pad = math.floor(12 * S + 0.5)
        local titleH = math.max(26, math.floor(32 * S + 0.5))
        local headH = math.max(14, math.floor(20 * S + 0.5))
        local rowH = math.max(15, math.floor(22 * S + 0.5))
        local gap = math.floor(14 * S + 0.5)
        local leftW = math.max(170, math.floor(208 * S + 0.5))
        local rightW = math.max(170, math.floor(226 * S + 0.5))
        local bodyRows = #rc.results
        if #rc.buildings + 1 > bodyRows then
            bodyRows = #rc.buildings + 1
        end
        local body = headH + bodyRows * rowH
        local maxBody = vh - 8 - titleH - math.floor(8 * S + 0.5)
        if body > maxBody and body > 0 and maxBody > 0 then
            local k = maxBody / body
            rowH = math.max(13, math.floor(rowH * k))
            headH = math.max(13, math.floor(headH * k))
            body = headH + bodyRows * rowH
        end
        local w = pad * 2 + leftW + gap + rightW
        local h = titleH + math.floor(4 * S + 0.5) + body + math.floor(8 * S + 0.5)
        local win = rc.win
        if not win or win.S ~= S then
            local ix = menu.x + menu.w + math.floor(12 * S + 0.5)
            if ix + w > vw - 8 then
                ix = math.floor((vw - w) / 2 + 0.5)
            end
            local iy = menu.y
            if iy + h > vh - 8 then
                iy = math.floor((vh - h) / 2 + 0.5)
            end
            rc.win = {
                S = S,
                x = ix,
                y = iy,
                w = w,
                h = h,
                dragging = false,
                dragDX = 0,
                dragDY = 0,
            }
            win = rc.win
        end
        win.w, win.h = w, h
        if win.x > vw - 4 - w then
            win.x = vw - 4 - w
        end
        if win.x < 4 then
            win.x = 4
        end
        if win.y > vh - 4 - h then
            win.y = vh - 4 - h
        end
        if win.y < 4 then
            win.y = 4
        end
        local x, y = win.x, win.y

        rc.bg.Position = Vector2.new(x, y)
        rc.bg.Size = Vector2.new(w, h)
        rc.titleBar.Position = Vector2.new(x, y)
        rc.titleBar.Size = Vector2.new(w, titleH)
        rc.title.Position = Vector2.new(x + pad, y + math.floor((titleH - 13 * S) / 2 + 1 * S + 0.5))

        local cs = math.max(14, math.floor(18 * S + 0.5))
        local cx = x + w - pad - cs
        local cy = y + math.floor((titleH - cs) / 2)
        rc.close.Position = Vector2.new(cx, cy)
        rc.close.Size = Vector2.new(cs, cs)
        rc.closeText.Position = Vector2.new(cx + math.floor(cs * 0.36), cy + math.floor(cs * 0.12))
        rc.cx, rc.cy, rc.cw, rc.ch = cx, cy, cs, cs

        local hintW = menu.textW(rc.hint.Text, 10, false, S)
        rc.hint.Position = Vector2.new(cx - math.floor(10 * S + 0.5) - hintW, y + math.floor((titleH - 10 * S) / 2 + 1 * S + 0.5))

        local startY = y + titleH + math.floor(4 * S + 0.5)
        local colL = x + pad
        local colR = colL + leftW + gap
        rc.headL.Position = Vector2.new(colL + math.floor(2 * S + 0.5), startY + math.floor((headH - 11 * S) / 2 + 0.5))
        rc.headR.Position = Vector2.new(colR + math.floor(2 * S + 0.5), startY + math.floor((headH - 11 * S) / 2 + 0.5))

        local box = math.max(12, math.floor(17 * S + 0.5))
        local fieldW = math.max(22, math.floor(30 * S + 0.5))
        for i = 1, #rc.buildings do
            local r = rc.rows[i]
            local ry = startY + headH + (i - 1) * rowH
            r.rx, r.ry, r.rw, r.rh = colL, ry, leftW, rowH
            r.label.Position = Vector2.new(colL + math.floor(3 * S + 0.5), ry + math.floor((rowH - 12 * S) / 2 + 0.5))
            local plusX = colL + leftW - box
            local minusX = plusX - math.floor(3 * S + 0.5) - fieldW - math.floor(3 * S + 0.5) - box
            local by = ry + math.floor((rowH - box) / 2)
            r.minus.Position = Vector2.new(minusX, by)
            r.minus.Size = Vector2.new(box, box)
            r.plus.Position = Vector2.new(plusX, by)
            r.plus.Size = Vector2.new(box, box)
            r.minusHit = { x = minusX - 2, y = ry, w = box + 4, h = rowH }
            r.plusHit = { x = plusX - 2, y = ry, w = box + 4, h = rowH }
            local fieldX = minusX + box + math.floor(3 * S + 0.5)
            r.countCx = fieldX + math.floor(fieldW / 2)
            r.countY = ry + math.floor((rowH - 12 * S) / 2 + 0.5)
            r.countLabel = nil
            local tw = menu.textW(r.minusText.Text, 12, true, S)
            r.minusText.Position = Vector2.new(minusX + math.floor((box - tw) / 2 + 0.5), ry + math.floor((rowH - 12 * S) / 2 + 0.5))
            tw = menu.textW(r.plusText.Text, 12, true, S)
            r.plusText.Position = Vector2.new(plusX + math.floor((box - tw) / 2 + 0.5), ry + math.floor((rowH - 12 * S) / 2 + 0.5))
            local costW = menu.textW(r.cost.Text, 11, false, S)
            r.cost.Position = Vector2.new(minusX - math.floor(6 * S + 0.5) - costW, ry + math.floor((rowH - 11 * S) / 2 + 1 * S + 0.5))
        end

        local rsH = math.max(14, math.floor(20 * S + 0.5))
        if rsH > rowH - math.floor(2 * S + 0.5) then
            rsH = math.max(12, rowH - math.floor(2 * S + 0.5))
        end
        local rsW = math.max(56, math.floor(76 * S + 0.5))
        local rsX = colL + math.floor(2 * S + 0.5)
        local rsY = startY + headH + #rc.buildings * rowH + math.floor(2 * S + 0.5)
        local bodyEnd = startY + headH + bodyRows * rowH
        if rsY + rsH > bodyEnd then
            rsY = bodyEnd - rsH
        end
        rc.resetBg.Position = Vector2.new(rsX, rsY)
        rc.resetBg.Size = Vector2.new(rsW, rsH)
        local rtw = menu.textW(rc.resetText.Text, 11, false, S)
        rc.resetText.Position = Vector2.new(rsX + math.floor((rsW - rtw) / 2 + 0.5), rsY + math.floor((rsH - 11 * S) / 2 + 1 * S + 0.5))
        rc.resetHit = { x = colL, y = rsY, w = rsW + 4, h = rsH }

        for i = 1, #rc.results do
            local r = rc.results[i]
            local ry = startY + headH + (i - 1) * rowH
            r.ry = ry
            r.rh = rowH
            r.label.Position = Vector2.new(colR + math.floor(3 * S + 0.5), ry + math.floor((rowH - 12 * S) / 2 + 0.5))
            r.valueRight = colR + rightW - math.floor(3 * S + 0.5)
            r.valueY = ry + math.floor((rowH - 12 * S) / 2 + 0.5)
            r.shown = nil
        end
    end

    rc.recalc()
    menu.raidCalc = rc
end)()

menu.applyFont()

menu.applyLang = function()
    if settings.lang ~= "ru" then
        settings.lang = "en"
    end
    local scope = settings.langScope
    local hasScope = type(scope) == "table" and #scope > 0
    menu.scopeMenu = not hasScope
    menu.scopeEsp = not hasScope
    local scopeKey = ""
    if hasScope then
        for si = 1, #scope do
            if scope[si] == "Menu" then
                menu.scopeMenu = true
            elseif scope[si] == "ESP" then
                menu.scopeEsp = true
            end
            scopeKey = scopeKey .. tostring(scope[si]) .. ","
        end
    end
    local activeKey = settings.lang .. "|" .. scopeKey
    local changed = menu.langActive ~= nil and menu.langActive ~= activeKey
    menu.langActive = activeKey
    if changed then
        dirty = true
    end
    local tr = menu.tr
    for i = 1, #uiTabs do
        local tab = uiTabs[i]
        tab.text.Text = tr(tab.name)
        if tab.subs then
            for si = 1, #tab.subs do
                tab.subs[si].text.Text = tr(tab.subs[si].name)
            end
        end
        local groups = tab.subs
        if not groups then
            groups = { { items = tab.items } }
        end
        for gi = 1, #groups do
            local items = groups[gi].items
            for ii = 1, #items do
                local item = items[ii]
                item.hidden = (item.key == "langScope" and settings.lang ~= "ru") or nil
                if item.text and item.kind ~= "playerrow" and item.kind ~= "pager" then
                    item.text.Text = tr(item.label)
                end
                if item.options then
                    for oi = 1, #item.options do
                        local opt = item.options[oi]
                        if opt.text and opt.label then
                            opt.text.Text = tr(opt.label)
                        end
                    end
                end
            end
        end
    end
    picker.hint.Text = tr("Click outside to close")
    lootWin.title.Text = tr("Loot types")
    lootWin.hint.Text = tr("Click row: show/hide, swatch: color")
    local rc = menu.raidCalc
    rc.title.Text = tr("Raid calculator")
    rc.hint.Text = tr("Use - / + to count, Reset to clear")
    rc.headL.Text = tr("Buildings")
    rc.headR.Text = tr("Resources")
    rc.resetText.Text = tr("Reset")
    for i = 1, #rc.buildings do
        rc.rows[i].label.Text = tr(rc.buildings[i].name)
        rc.rows[i].cost.Text = tostring(rc.buildings[i].dyn) .. tr(" dyn")
    end
    for i = 1, #rc.results do
        rc.results[i].label.Text = tr(rc.results[i].eng)
    end
    for i = 1, #lootWin.rows do
        lootWin.rows[i].nameLabel = nil
    end
    local pk = menu.picker
    if pk then
        picker.title.Text = tr(pk.title) .. " " .. tr("Color")
    end
    rc.recalc()
end

menu.applyLang()

menu.tipEn = {
    aimEnabled = "Turns aim assist on or off. While enabled, it smoothly moves your mouse toward the best target inside the FOV.",
    aimDistance = "Maximum distance to a target. Targets farther than this value are ignored by aim assist.",
    aimFovShow = "Draws the FOV circle on screen so you can see the aim assist area.",
    aimFov = "Radius of the aim assist FOV in pixels. Only targets inside this circle can be selected.",
    aimSmooth = "Makes aim assist smoother and softer. The higher the value, the slower and gentler the aim moves.",
    aimPredict = "Predicts where the target will be based on its current part velocity. 55 is the normal value.",
    showPlayers = "Shows players through walls with the selected elements: name, box, health and distance.",
    playerName = "Shows the player's nickname above their ESP.",
    playerBox = "Draws a box around each player.",
    playerHealth = "Shows a health bar next to each player.",
    playerHealthText = "Shows the player's health as a number.",
    playerDistance = "Shows the distance from you to the player in meters.",
    playerMaxDistance = "Maximum distance at which players are shown by ESP. 0 means no limit.",
    playerrow = "Click to assign a tag to this player: friend (whitelist), high priority, or none. Whitelisted players are ignored by aim assist.",
    colorWhitelist = "Color used to highlight whitelisted players (friends) in ESP.",
    colorHighPriority = "Color used to highlight high priority players. Aim assist targets them first.",
    showMilitaryCrate = "Shows military crates on the map.",
    showLoot = "Shows loot containers and items on the map.",
    loot = "Opens a list where you can choose which loot items to show and set their colors.",
    showResources = "Shows gatherable resources on the map.",
    resourceFilter = "Choose which resource types are shown by ESP.",
    showSoldiers = "Shows NPC soldiers and their health.",
showSoldierHP = "Shows the soldier's health below its ESP label.",
    showAnimals = "Shows animals on the map.",
    animalFilter = "Choose which animal types are shown by ESP.",
    showMonsters = "Shows monsters on the map.",
    monsterFilter = "Choose which monster types are shown by ESP.",
    scoreboard = "Shows the players currently on the server and their health.",
    scoreboardLocal = "Highlights your own row on the scoreboard with a custom color.",
    showBindList = "Shows the list of keybinds that are active right now.",
    showTooltips = "Shows a short description when you hover over a setting. The delay can be changed in its settings (...).",
    tooltipDelay = "How long you need to hover over a setting before its tooltip appears. 0 means instant.",
    showChestSmall = "Shows small chests on the map.",
    showChestLarge = "Shows large chests on the map.",
    showChestPrivate = "Shows private chests (lockers) on the map.",
    showChestStrong = "Shows strong chests (safes) on the map.",
    showDoors = "Shows doors on the map.",
    showDoorHP = "Shows door health next to the door.",
    doorMaxDistance = "Maximum distance at which doors are shown.",
    showProtectionSigns = "Shows protection signs around bases.",
    showRaidLogger = "Highlights raid logger objects.",
    showTripBomb = "Shows trip bombs placed on the map.",
    raidcalc = "Opens a calculator that estimates the resources needed to destroy buildings.",
    showSleepers = "Shows sleeping players and their names.",
    showSleepingBags = "Shows sleeping bags owned by players.",
    maxDistance = "Maximum distance for world ESP objects such as crates, loot, resources and doors.",
    resolveNames = "Resolves usernames on sleepers and sleeping bags by sending requests to Roblox sites. This feature WILL cause lag because such requests are not cheap.",
    accent = "Changes the accent color used in the menu and interface.",
    menuFont = "Changes the font used in the menu.",
    animOff = "Removes smooth animations in the menu. Enable this option if animations annoy you.",
    blockInput = "Blocks all Roblox input while the menu is open. Only the menu works: clicks, keybinds and character controls in the game are ignored.",
    menuKey = "Key used to open and close the menu. Click to bind a new key.",
    lang = "Changes the language of the menu.",
    langScope = "Choose which parts are translated: the menu, ESP, or both.",
    pager = "Click to switch to the next page of players.",
}

menu.tipRu = {
    aimEnabled = "Включает или выключает аим ассист. Пока он включён, прицел плавно ведётся к лучшей цели внутри FOV.",
    aimDistance = "Максимальная дистанция до цели. Цели дальше этого значения игнорируются аим ассистом.",
    aimFovShow = "Рисует круг FOV на экране, чтобы было видно зону работы аим ассиста.",
    aimFov = "Радиус FOV аим ассиста в пикселях. Выбираются только цели внутри этого круга.",
    aimSmooth = "Сглаживает аим, делая его мягче и слабее реагирующим. Чем выше число, тем медленнее и мягче движение прицела.",
    aimPredict = "Предсказывает, куда сместится цель, учитывая скорость её части. 55 это нормальное значение. Чем выше, тем сильнее предсказание.",
    showPlayers = "Показывает игроков через стены с выбранными элементами: имя, бокс, здоровье и дистанция.",
    playerName = "Показывает ник игрока над его ESP.",
    playerBox = "Рисует бокс вокруг игрока.",
    playerHealth = "Показывает полосу здоровья рядом с игроком.",
    playerHealthText = "Показывает здоровье игрока числом.",
    playerDistance = "Показывает расстояние от вас до игрока в метрах.",
    playerMaxDistance = "Максимальная дистанция, на которой игроки показываются в ESP. 0 значит без ограничений.",
    playerrow = "Клик назначает игроку метку: друг (белый список), приоритет или ничего. Игроки из белого списка игнорируются аим ассистом.",
    colorWhitelist = "Цвет, которым выделяются игроки из белого списка (друзья) в ESP.",
    colorHighPriority = "Цвет, которым выделяются приоритетные игроки. Аим ассист выбирает их первыми.",
    showMilitaryCrate = "Показывает военные ящики на карте.",
    showLoot = "Показывает контейнеры и предметы лута на карте.",
    loot = "Открывает список, где можно выбрать, какие предметы лута показывать, и настроить их цвета.",
    showResources = "Показывает добываемые ресурсы на карте.",
    resourceFilter = "Выберите, какие типы ресурсов показываются в ESP.",
    showSoldiers = "Показывает NPC-солдат и их здоровье.",
    showSoldierHP = "Показывает здоровье солдата под его ESP-подписью.",
    showAnimals = "Показывает животных на карте.",
    animalFilter = "Выберите, какие виды животных показываются в ESP.",
    showMonsters = "Показывает монстров на карте.",
    monsterFilter = "Выберите, какие виды монстров показываются в ESP.",
    scoreboard = "Показывает игроков, которые сейчас на сервере, и их здоровье.",
    scoreboardLocal = "Выделяет вашу строку в скорборде отдельным цветом.",
    showBindList = "Показывает список биндов, которые сейчас активны.",
    showTooltips = "Показывает краткое описание при наведении на функцию. Задержку можно изменить в настройках (...).",
    tooltipDelay = "Через сколько секунд после наведения появится подсказка. 0 значит показывать сразу.",
    showChestSmall = "Показывает маленькие сундуки на карте.",
    showChestLarge = "Показывает большие сундуки на карте.",
    showChestPrivate = "Показывает личные шкафчики на карте.",
    showChestStrong = "Показывает сейфы на карте.",
    showDoors = "Показывает двери на карте.",
    showDoorHP = "Показывает здоровье двери рядом с ней.",
    doorMaxDistance = "Максимальная дистанция, на которой показываются двери.",
    showProtectionSigns = "Показывает таблички защиты вокруг баз.",
    showRaidLogger = "Подсвечивает объекты рейд логгера.",
    showTripBomb = "Показывает установленные липкие бомбы на карте.",
    raidcalc = "Открывает калькулятор, который считает ресурсы для разрушения построек.",
    showSleepers = "Показывает спящих игроков и их имена.",
    showSleepingBags = "Показывает спальники игроков.",
    maxDistance = "Максимальная дистанция для объектов мира в ESP: ящики, лут, ресурсы и двери.",
    resolveNames = "Корректирует имена на спящих и спальниках через запросы к сайтам Roblox. Скрипт БУДЕТ лагать: такие запросы слишком дорогие.",
    accent = "Меняет акцентный цвет меню и интерфейса.",
    menuFont = "Меняет шрифт меню.",
    animOff = "Убирает плавные анимации в меню. Включите, если анимации вас раздражают.",
    blockInput = "Полностью блокирует ввод в игру, пока меню открыто. Работает только меню: клики, горячие клавиши и управление персонажем в игре игнорируются.",
    menuKey = "Клавиша открытия и закрытия меню. Нажмите, чтобы назначить новую.",
    lang = "Меняет язык меню.",
    langScope = "Выберите, что переводить: меню, ESP или всё вместе.",
    pager = "Нажмите, чтобы перейти на следующую страницу игроков.",
}

menu.tooltip = {
    key = nil,
    text = nil,
    started = 0,
    pendingKey = nil,
    pendingN = 0,
    shown = false,
    lineKey = nil,
    lines = {},
    w = 0,
    h = 0,
    alpha = 0,
}
menu.tooltip.bg = drect(COL.panel, 95)
menu.tooltip.bg.Transparency = 0.96
menu.tooltip.bar = drect(COL.accent, 96)
menu.tooltip.texts = {}
for i = 1, 8 do
    menu.tooltip.texts[i] = dtext("", 12, COL.text, false, 97)
end
menu.tooltip.textFade = pcall(function()
    menu.tooltip.texts[1].Transparency = 1
end)

menu.tooltipKeyFor = function(item)
    if not item then
        return nil
    end
    if item.key then
        return item.key
    end
    if item.action then
        return item.action
    end
    if item.label then
        return item.label
    end
    if item.kind == "playerrow" then
        return nil
    end
    if item.kind == "pager" then
        return "pager"
    end
    return nil
end

menu.tooltipTextFor = function(key)
    local en = menu.tipEn[key]
    local ru = menu.tipRu[key]
    if settings.lang == "ru" and menu.scopeMenu then
        return ru or en
    end
    return en or ru
end

menu.wrapTooltip = function(text, maxW, S)
    local lines = {}
    local cur = ""
    for word in string.gmatch(text, "%S+") do
        local cand = cur == "" and word or (cur .. " " .. word)
        if menu.textW(cand, 12, false, S) <= maxW or cur == "" then
            cur = cand
        else
            lines[#lines + 1] = cur
            cur = word
        end
    end
    if cur ~= "" then
        lines[#lines + 1] = cur
    end
    return lines
end

menu.hideTooltip = function()
    menu.tooltip.bg.Visible = false
    menu.tooltip.bar.Visible = false
    for i = 1, #menu.tooltip.texts do
        menu.tooltip.texts[i].Visible = false
    end
end

menu.updateTooltip = function(now, dt)
    local tip = menu.tooltip
    local enabled = settings.showTooltips == true
    if not enabled or not menu.visible then
        tip.key = nil
        tip.tab = nil
        tip.text = nil
        tip.pendingKey = nil
        tip.pendingN = 0
        tip.shown = false
        tip.alpha = 0
        menu.hideTooltip()
        return
    end
    local detected = nil
    local inPane = false
    local blocked = menu.openPopup ~= nil or menu.picker ~= nil or menu.bindPop ~= nil or menu.capturing or menu.dragging or (menu.raidCalc and menu.raidCalc.open) or (loot and loot.open)
    if not blocked and mouse then
        local mx, my = mouse.X, mouse.Y
        local tab = uiTabs[menu.tab]
        if tab then
            inPane = tab.paneX ~= nil and mx >= tab.paneX - 2 and mx <= tab.paneX + tab.paneW + 2 and my >= tab.paneTop - 2 and my <= tab.paneBottom + 2
            for i = 1, #tab.items do
                local item = tab.items[i]
                local bandH = item.h
                if item == menu.expanded then
                    bandH = item.rowH or item.h
                end
                if item.kind ~= "section" and item.h ~= 0 and not item.hidden and mx >= item.x and mx <= item.x + item.w and my >= item.y and my < item.y + bandH then
                    detected = item
                    break
                end
            end
            if not detected and menu.expanded and menu.expanded.options then
                local expandedHere = false
                for i = 1, #tab.items do
                    if tab.items[i] == menu.expanded then
                        expandedHere = true
                        break
                    end
                end
                if expandedHere then
                    for oi = 1, #menu.expanded.options do
                        local opt = menu.expanded.options[oi]
                        if opt.hx and opt.hy and mx >= opt.hx and mx <= opt.hx + opt.hw and my >= opt.hy and my <= opt.hy + opt.hh then
                            detected = opt
                            break
                        end
                    end
                end
            end
        end
    end
    local key = nil
    if detected then
        key = menu.tooltipKeyFor(detected)
        if key and not (menu.tipEn[key] or menu.tipRu[key]) then
            key = nil
        end
    end
    if key ~= tip.key then
        local need = 3
        if key == nil then
            need = 2
        elseif tip.shown == true and tip.alpha > 0.01 then
            need = 9
        end
        if key == tip.pendingKey then
            tip.pendingN = (tip.pendingN or 0) + 1
        else
            tip.pendingKey = key
            tip.pendingN = 1
        end
        if tip.pendingN >= need then
            local wasShown = tip.shown == true and tip.alpha > 0.01 and tip.key ~= nil
            tip.key = key
            tip.tab = key and menu.tab or nil
            tip.pendingKey = key
            tip.pendingN = 0
            tip.text = key and menu.tooltipTextFor(key) or nil
            tip.lineKey = nil
            if key and wasShown then
                tip.shown = true
            else
                tip.started = now
                tip.shown = false
                if key then
                    tip.alpha = 0
                end
            end
        end
    else
        tip.pendingKey = key
        tip.pendingN = 0
    end
    if tip.key and tip.text then
        local textNow = menu.tooltipTextFor(tip.key)
        if textNow and textNow ~= tip.text then
            tip.text = textNow
            tip.lineKey = nil
        end
    end
    local delay = tonumber(settings.tooltipDelay) or 0
    if delay < 0 then
        delay = 0
    elseif delay > 5 then
        delay = 5
    end
    if tip.key and tip.text and not tip.shown and now - tip.started >= delay then
        tip.shown = true
    end
    local want = tip.key ~= nil and tip.shown == true and tip.text ~= nil
    local off = STATE.bindActive("animOff")
    if off then
        tip.alpha = want and 1 or 0
    elseif want then
        tip.alpha = tip.alpha + (1 - tip.alpha) * (1 - math.exp(-dt * 18))
        if tip.alpha > 0.995 then
            tip.alpha = 1
        end
    else
        tip.alpha = tip.alpha + (0 - tip.alpha) * (1 - math.exp(-dt * 32))
        if tip.alpha < 0.01 then
            tip.alpha = 0
        end
    end
    if tip.alpha <= 0.01 then
        menu.hideTooltip()
        return
    end
    local S = menu.S or 1
    local lineKey = tip.text .. "|" .. tostring(menu.fontActive) .. "|" .. tostring(S) .. "|" .. tostring(settings.lang) .. "|" .. tostring(menu.scopeMenu)
    if tip.lineKey ~= lineKey then
        tip.lineKey = lineKey
        local maxW = math.floor(290 * S + 0.5)
        tip.lines = menu.wrapTooltip(tip.text, maxW, S)
        if #tip.lines > #tip.texts then
            local extra = table.remove(tip.lines, #tip.texts + 1)
            while extra do
                tip.lines[#tip.lines] = tip.lines[#tip.lines] .. " " .. extra
                extra = table.remove(tip.lines, #tip.texts + 1)
            end
        end
        local maxLineW = 0
        for i = 1, #tip.lines do
            local lw = menu.textW(tip.lines[i], 12, false, S)
            if lw > maxLineW then
                maxLineW = lw
            end
        end
        local padX = math.floor(11 * S + 0.5)
        local barW = math.max(2, math.floor(2 * S + 0.5))
        local lineH = math.floor(16 * S + 0.5)
        tip.w = math.ceil(maxLineW) + padX * 2 + barW
        tip.h = #tip.lines * lineH + math.floor(14 * S + 0.5)
    end
    local padX = math.floor(11 * S + 0.5)
    local barW = math.max(2, math.floor(2 * S + 0.5))
    local lineH = math.floor(16 * S + 0.5)
    local padY = math.floor(7 * S + 0.5)
    local mx, my = 0, 0
    if mouse then
        mx = mouse.X
        my = mouse.Y
    end
    local gap = math.floor(14 * S + 0.5)
    local x = mx - tip.w - gap
    if x < 4 then
        x = mx + gap + 6
        if x + tip.w > viewX - 4 then
            x = viewX - 4 - tip.w
        end
        if x < 4 then
            x = 4
        end
    end
    local y = my - math.floor(tip.h / 2)
    if y < 4 then
        y = 4
    elseif y + tip.h > viewY - 4 then
        y = viewY - 4 - tip.h
        if y < 4 then
            y = 4
        end
    end
    if not off then
        x = x + (1 - tip.alpha) * 6 * S
    end
    x = math.floor(x + 0.5)
    y = math.floor(y + 0.5)
    local a = tip.alpha
    tip.bg.Position = Vector2.new(x, y)
    tip.bg.Size = Vector2.new(tip.w, tip.h)
    tip.bg.Transparency = a * 0.96
    tip.bg.Visible = true
    tip.bar.Position = Vector2.new(x, y)
    tip.bar.Size = Vector2.new(barW, tip.h)
    tip.bar.Color = COL.accent
    tip.bar.Transparency = a
    tip.bar.Visible = true
    for i = 1, #tip.texts do
        local t = tip.texts[i]
        if i <= #tip.lines then
            if t.Text ~= tip.lines[i] then
                t.Text = tip.lines[i]
            end
            t.Position = Vector2.new(x + padX + barW, y + padY + (i - 1) * lineH)
            t.Color = COL.text
            if tip.textFade then
                t.Transparency = a
            end
            t.Visible = true
        else
            t.Visible = false
        end
    end
end

menu.refreshSlider = function(item, accKey)
    local value = settings[item.key] or item.min
    local text
    if item.decimals == 0 then
        text = tostring(math.floor(value + 0.5))
    else
        text = string.format("%." .. item.decimals .. "f", value)
    end
    if item.valueLabel ~= text then
        item.valueLabel = text
        item.valueText.Text = text
    end
    local t = (value - item.min) / (item.max - item.min)
    if t < 0 then
        t = 0
    elseif t > 1 then
        t = 1
    end
    local th = item.trackH or 16
    local tw = item.trackW or item.w
    local tx = item.track.Position.X
    local ty = item.track.Position.Y
    local travel = math.max(0, tw - th)
    local kx = math.floor(tx + t * travel + 0.5)
    local fw = math.floor(th / 2 + t * travel + 0.5)
    if fw < 0 then
        fw = 0
    elseif fw > tw then
        fw = tw
    end
    if item.fillW ~= fw or item.fillH ~= th then
        item.fillW = fw
        item.fillH = th
        item.fill.Size = Vector2.new(fw, th)
    end
    if item.fillX ~= tx or item.fillY ~= ty then
        item.fillX, item.fillY = tx, ty
        item.fill.Position = Vector2.new(tx, ty)
    end
    if item.knobX ~= kx or item.knobY ~= ty or item.knobS ~= th then
        item.knobX, item.knobY, item.knobS = kx, ty, th
        item.knob.Position = Vector2.new(kx, ty)
        item.knob.Size = Vector2.new(th, th)
    end
    if item.fillAccent ~= accKey then
        item.fillAccent = accKey
        item.fill.Color = COL.accent
    end
end

local function syncMulti(w)
    local list = {}
    for i = 1, #w.options do
        if w.selected[w.options[i]] then
            list[#list + 1] = w.options[i]
        end
    end
    settings[w.key] = list
    settingsDirty = true
    updateESP()
end

local function applyVisibility()
    local v = menu.visible
    chrome.bg.Visible = v
    chrome.titleBar.Visible = v
    chrome.sidebar.Visible = v
    chrome.divider.Visible = v
    chrome.titleText.Visible = v
    chrome.hint.Visible = v
    for i = 1, #menu.rim do
        menu.rim[i].Visible = v
    end
    for i = 1, #menu.titleRule do
        menu.titleRule[i].Visible = v
    end

    for i = 1, #uiTabs do
        local tab = uiTabs[i]
        tab.bg.Visible = v
        tab.line.Visible = v
        tab.text.Visible = v
        local active = i == menu.tab
        if tab.subs then
            for si = 1, #tab.subs do
                local sub = tab.subs[si]
                sub.bg.Visible = v and active
                sub.text.Visible = v and active
            end
        end
        local groups = tab.subs
        if not groups then
            groups = { { items = tab.items } }
        end
        for gi = 1, #groups do
            local groupItems = groups[gi].items
            local groupShow = v and active and ((not tab.subs) or gi == (tab.subIdx or 1))
            for ii = 1, #groupItems do
                local item = groupItems[ii]
                local show = groupShow and not item.hidden
                if item.kind == "section" then
                    item.text.Visible = show
                elseif item.kind == "toggle" then
                    item.box.Visible = show
                    item.bindBg.Visible = show and (item.bindLabel or "") ~= ""
                    item.text.Visible = show
                    if item.bindText then
                        item.bindText.Visible = show and (item.bindLabel or "") ~= ""
                    end
                    if item.colorBtn then
                        item.colorBtn.Visible = show
                    end
                    if item.options then
                        item.gearBg.Visible = show
                        item.gearText.Visible = show
                        local subShow = show and menu.expanded == item
                        item.panel.Visible = subShow
                        for oi = 1, #item.options do
                            local opt = item.options[oi]
                            if opt.kind == "slider" then
                                opt.text.Visible = subShow
                                opt.valueText.Visible = subShow
                                opt.track.Visible = subShow
                                opt.fill.Visible = subShow
                                opt.knob.Visible = subShow
                            else
                                opt.box.Visible = subShow
                                opt.text.Visible = subShow
                                if opt.colorBtn then
                                    opt.colorBtn.Visible = subShow
                                end
                            end
                        end
                    end
                elseif item.kind == "slider" then
                    item.text.Visible = show
                    item.valueText.Visible = show
                    item.track.Visible = show
                    item.fill.Visible = show
                    item.knob.Visible = show
                elseif item.kind == "multi" or item.kind == "choice" or item.kind == "keybind" then
                    item.text.Visible = show
                    item.valueText.Visible = show
                    item.arrow.Visible = show
                elseif item.kind == "playerrow" then
                    local rowShow = show and item.playerName ~= nil
                    item.text.Visible = rowShow
                    item.valueText.Visible = rowShow
                    item.arrow.Visible = rowShow
                elseif item.kind == "pager" then
                    item.text.Visible = show
                elseif item.kind == "button" then
                    item.text.Visible = show
                    item.arrow.Visible = show
                elseif item.kind == "openpick" then
                    item.text.Visible = show
                    item.hex.Visible = show
                    item.swatch.Visible = show
                end
            end
        end
    end

    local pv = v and menu.openPopup ~= nil
    popup.bg.Visible = pv
    popup.title.Visible = pv
    local rowsOnPage = 0
    if pv then
        rowsOnPage = math.min(POPUP_ROWS, #menu.openPopup.options - (menu.popupPage - 1) * POPUP_ROWS)
        if rowsOnPage < 0 then
            rowsOnPage = 0
        end
    end
    for i = 1, POPUP_ROWS do
        local showRow = pv and i <= rowsOnPage
        local row = popup.options[i]
        local pw = menu.openPopup
        local option = pw and pw.options[(menu.popupPage - 1) * POPUP_ROWS + i]
        local hasSwatch = pw and pw.colorKeys and option and pw.colorKeys[option] ~= nil
        row.box.Visible = showRow
        row.text.Visible = showRow
        row.swatch.Visible = showRow and hasSwatch == true
    end
    local many = pv and #menu.openPopup.options > POPUP_ROWS
    popup.prev.Visible = many
    popup.next.Visible = many
    popup.page.Visible = many
    popup.hover.Visible = false

    local pkShow = v and menu.picker ~= nil
    picker.bg.Visible = pkShow
    picker.title.Visible = pkShow
    picker.preview.Visible = pkShow
    picker.hex.Visible = pkShow
    picker.hint.Visible = pkShow
    for _, ch in ipairs({ "r", "g", "b" }) do
        picker.labels[ch].Visible = pkShow
        picker.tracks[ch].Visible = pkShow
        picker.fills[ch].Visible = pkShow
        picker.values[ch].Visible = pkShow
    end

    local lw = v and loot.open
    lootWin.bg.Visible = lw
    lootWin.titleBar.Visible = lw
    lootWin.title.Visible = lw
    lootWin.hint.Visible = lw
    lootWin.close.Visible = lw
    lootWin.closeText.Visible = lw
    lootWin.hover.Visible = false
    local lwMany = lw and loot.pages > 1
    lootWin.prev.Visible = lwMany
    lootWin.prevText.Visible = lwMany
    lootWin.next.Visible = lwMany
    lootWin.nextText.Visible = lwMany
    lootWin.page.Visible = lwMany
    for i = 1, #lootWin.headers do
        lootWin.headers[i].Visible = lw and i <= #loot.groups
    end
    for i = 1, #lootWin.rows do
        local r = lootWin.rows[i]
        r.text.Visible = false
        r.swatch.Visible = false
        r.box.Visible = false
    end

    local rc = menu.raidCalc
    local rw = v and rc.open
    rc.bg.Visible = rw
    rc.titleBar.Visible = rw
    rc.title.Visible = rw
    rc.hint.Visible = rw
    rc.close.Visible = rw
    rc.closeText.Visible = rw
    rc.hover.Visible = false
    rc.headL.Visible = rw
    rc.headR.Visible = rw
    rc.resetBg.Visible = rw
    rc.resetText.Visible = rw
    for i = 1, #rc.rows do
        local r = rc.rows[i]
        r.label.Visible = false
        r.cost.Visible = false
        r.minus.Visible = false
        r.minusText.Visible = false
        r.count.Visible = false
        r.plus.Visible = false
        r.plusText.Visible = false
    end
    for i = 1, #rc.results do
        local r = rc.results[i]
        r.label.Visible = false
        r.value.Visible = false
    end

    menu.setBindPopVisible(v and menu.bindPop ~= nil)
end

local function layoutPopup()
    local w = menu.openPopup
    if not w then
        return
    end
    local S = menu.S or 1
    local total = #w.options
    local pages = math.max(1, math.ceil(total / POPUP_ROWS))
    if menu.popupPage > pages then
        menu.popupPage = pages
    end
    if menu.popupPage < 1 then
        menu.popupPage = 1
    end
    local rowsOnPage = math.min(POPUP_ROWS, total - (menu.popupPage - 1) * POPUP_ROWS)
    if rowsOnPage < 0 then
        rowsOnPage = 0
    end

    local rowH = math.max(16, math.floor(22 * S + 0.5))
    local headerH = math.max(20, math.floor(26 * S + 0.5))
    local footerH = math.max(20, math.floor(24 * S + 0.5))
    local px = w.item.x
    local pw = w.item.w
    local ph = headerH + rowsOnPage * rowH + footerH
    local downY = w.item.downY or (w.item.y + w.item.h)
    local upY = w.item.upY or w.item.y
    local py = downY + math.floor(2 * S + 0.5)
    local menuBottom = menu.y + menu.h
    if py + ph > menuBottom then
        py = upY - ph - math.floor(2 * S + 0.5)
    end
    if py < 2 then
        py = 2
    end
    if py + ph > viewY - 2 then
        py = math.max(2, viewY - 2 - ph)
    end

    popup.bg.Position = Vector2.new(px, py)
    popup.bg.Size = Vector2.new(pw, ph)
    popup.title.Text = menu.tr(w.label)
    popup.title.Position = Vector2.new(px + math.floor(10 * S + 0.5), py + math.floor(6 * S + 0.5))

    local boxSize = math.max(8, math.floor(12 * S + 0.5))
    for i = 1, POPUP_ROWS do
        local row = popup.options[i]
        if i <= rowsOnPage then
            local index = (menu.popupPage - 1) * POPUP_ROWS + i
            local option = w.options[index]
            local ry = py + headerH + (i - 1) * rowH
            row.index = index
            row.text.Text = (option and menu.tr(option)) or ""
            row.box.Position = Vector2.new(px + math.floor(10 * S + 0.5), ry + math.floor((rowH - boxSize) / 2))
            row.box.Size = Vector2.new(boxSize, boxSize)
            row.box.Color = w.selected[option] and COL.accent or COL.track
            row.text.Position = Vector2.new(px + math.floor(28 * S + 0.5), ry + math.floor(3 * S + 0.5))
            row.ax = px
            row.ay = ry
            row.aw = pw
            row.ah = rowH
            local ckey = w.colorKeys and w.colorKeys[option]
            if ckey then
                local swSize = math.max(8, math.floor(12 * S + 0.5))
                local swX = px + pw - math.floor(10 * S + 0.5) - swSize
                row.swatch.Position = Vector2.new(swX, ry + math.floor((rowH - swSize) / 2))
                row.swatch.Size = Vector2.new(swSize, swSize)
                row.colorSetting = ckey
                row.cbx = swX - math.floor(4 * S + 0.5)
                row.cby = ry
                row.cbw = swSize + math.floor(8 * S + 0.5)
                row.cbh = rowH
                row.swatch.Visible = menu.visible
            else
                row.colorSetting = nil
                row.cbx = nil
                row.swatch.Visible = false
            end
            row.text.Visible = menu.visible
            row.box.Visible = menu.visible
        else
            row.index = nil
            row.colorSetting = nil
            row.cbx = nil
            row.text.Visible = false
            row.box.Visible = false
            row.swatch.Visible = false
        end
    end

    local navY = py + ph - footerH + math.floor(2 * S + 0.5)
    popup.prev.Position = Vector2.new(px + math.floor(10 * S + 0.5), navY)
    popup.next.Position = Vector2.new(px + pw - math.floor(22 * S + 0.5), navY)
    popup.page.Text = menu.popupPage .. "/" .. pages
    popup.page.Position = Vector2.new(px + pw / 2 - math.floor(10 * S + 0.5), navY + math.floor(2 * S + 0.5))
end

local function layoutPicker()
    local pk = menu.picker
    if not pk then
        return
    end
    local S = menu.S or 1
    local item = pk.item
    local pw = item.w
    local ph = math.max(140, math.floor(178 * S + 0.5))
    local px = item.x
    local py = item.y + item.h + math.floor(4 * S + 0.5)
    local vw, vh = viewX, viewY
    if px + pw > vw - 4 then
        px = vw - 4 - pw
    end
    if px < 4 then
        px = 4
    end
    if py + ph > vh - 4 then
        py = item.y - ph - math.floor(4 * S + 0.5)
    end
    if py < 4 then
        py = 4
    end
    pk.x, pk.y, pk.w, pk.h = px, py, pw, ph

    picker.bg.Position = Vector2.new(px, py)
    picker.bg.Size = Vector2.new(pw, ph)
    picker.title.Text = menu.tr(pk.title) .. " " .. menu.tr("Color")
    picker.title.Position = Vector2.new(px + math.floor(12 * S + 0.5), py + math.floor(8 * S + 0.5))

    local prevSize = math.max(18, math.floor(30 * S + 0.5))
    picker.preview.Position = Vector2.new(px + math.floor(12 * S + 0.5), py + math.floor(34 * S + 0.5))
    picker.preview.Size = Vector2.new(prevSize, prevSize)
    picker.hex.Position = Vector2.new(px + math.floor(50 * S + 0.5), py + math.floor(42 * S + 0.5))

    local trackX = px + math.floor(42 * S + 0.5)
    local trackW = math.max(40, pw - math.floor(104 * S + 0.5))
    local trackH = math.max(4, math.floor(8 * S + 0.5))
    local chs = { "r", "g", "b" }
    for i = 1, 3 do
        local ch = chs[i]
        local ty = py + math.floor((76 + (i - 1) * 24) * S + 0.5)
        picker.labels[ch].Position = Vector2.new(px + math.floor(12 * S + 0.5), ty - math.floor(4 * S + 0.5))
        picker.tracks[ch].Position = Vector2.new(trackX, ty)
        picker.tracks[ch].Size = Vector2.new(trackW, trackH)
        picker.fills[ch].Position = Vector2.new(trackX, ty)
        picker.values[ch].Position = Vector2.new(px + pw - math.floor(44 * S + 0.5), ty - math.floor(4 * S + 0.5))
        pk.tracks[ch] = { x = trackX, y = ty, w = trackW, h = trackH }
    end
    picker.hint.Position = Vector2.new(px + math.floor(12 * S + 0.5), py + ph - math.floor(20 * S + 0.5))
end

local function layoutLootWin()
    if not loot.open then
        return
    end
    local S = menu.S or 1
    local vw, vh = viewX, viewY
    if vw < 320 then
        vw = 320
    end
    if vh < 240 then
        vh = 240
    end
    local pad = math.floor(12 * S + 0.5)
    local titleH = math.max(26, math.floor(32 * S + 0.5))
    local footH = 0
    if loot.pages > 1 then
        footH = math.max(22, math.floor(28 * S + 0.5))
    end
    local rowH = math.max(15, math.floor(20 * S + 0.5))
    local headH = math.max(14, math.floor(20 * S + 0.5))
    local colGap = math.floor(8 * S + 0.5)
    local sw = math.max(8, math.floor(12 * S + 0.5))
    local check = math.max(8, math.floor(13 * S + 0.5))
    local padL = math.floor(4 * S + 0.5)
    local gapNS = math.floor(5 * S + 0.5)
    local gapSC = math.floor(4 * S + 0.5)
    local padR = math.floor(2 * S + 0.5)
    local cols = math.max(1, #loot.groups)
    local nameScale = 1.05
    local maxNameW = 0
    for gi = 1, #loot.groups do
        local items = loot.groups[gi].items
        for ii = 1, #items do
            local nm = items[ii]
            local tw = menu.textW(menu.tr(LOOT_DISPLAY[nm] or nm), 12, false, S) * nameScale
            if tw > maxNameW then
                maxNameW = tw
            end
        end
    end
    local colW = padL + math.ceil(maxNameW) + gapNS + sw + gapSC + check + padR
    local minColW = math.max(120, math.floor(136 * S + 0.5))
    if colW < minColW then
        colW = minColW
    end
    local colsTotal = cols * colW
    local maxItems = 0
    for gi = 1, #loot.groups do
        local cnt = #loot.groups[gi].items
        if cnt > maxItems then
            maxItems = cnt
        end
    end
    local body = headH + maxItems * rowH
    local maxBody = vh - 8 - titleH - footH - math.floor(8 * S + 0.5)
    if body > maxBody and body > 0 and maxBody > 0 then
        local k = maxBody / body
        rowH = math.max(13, math.floor(rowH * k))
        headH = math.max(13, math.floor(headH * k))
        body = headH + maxItems * rowH
    end
    local w = pad * 2 + colsTotal + (cols - 1) * colGap
    local h = titleH + math.floor(4 * S + 0.5) + body + footH + math.floor(4 * S + 0.5)
    local win = loot.win
    if not win or win.S ~= S then
        local ix = menu.x + menu.w + math.floor(12 * S + 0.5)
        if ix + w > vw - 8 then
            ix = math.floor((vw - w) / 2 + 0.5)
        end
        local iy = menu.y
        if iy + h > vh - 8 then
            iy = math.floor((vh - h) / 2 + 0.5)
        end
        loot.win = {
            S = S,
            x = ix,
            y = iy,
            w = w,
            h = h,
            dragging = false,
            dragDX = 0,
            dragDY = 0,
        }
        win = loot.win
    end
    win.w, win.h = w, h
    if win.x > vw - 4 - w then
        win.x = vw - 4 - w
    end
    if win.x < 4 then
        win.x = 4
    end
    if win.y > vh - 4 - h then
        win.y = vh - 4 - h
    end
    if win.y < 4 then
        win.y = 4
    end
    local x, y = win.x, win.y

    lootWin.bg.Position = Vector2.new(x, y)
    lootWin.bg.Size = Vector2.new(w, h)
    lootWin.titleBar.Position = Vector2.new(x, y)
    lootWin.titleBar.Size = Vector2.new(w, titleH)
    lootWin.title.Position = Vector2.new(x + pad, y + math.floor((titleH - 13 * S) / 2 + 1 * S + 0.5))

    local cs = math.max(14, math.floor(18 * S + 0.5))
    local cx = x + w - pad - cs
    local cy = y + math.floor((titleH - cs) / 2)
    lootWin.close.Position = Vector2.new(cx, cy)
    lootWin.close.Size = Vector2.new(cs, cs)
    lootWin.closeText.Position = Vector2.new(cx + math.floor(cs * 0.36), cy + math.floor(cs * 0.12))
    lootWin.cx, lootWin.cy, lootWin.cw, lootWin.ch = cx, cy, cs, cs

    local hintText = lootWin.hint.Text
    local hintW = menu.textW(hintText, 10, false, S)
    lootWin.hint.Position = Vector2.new(cx - math.floor(10 * S + 0.5) - hintW, y + math.floor((titleH - 10 * S) / 2 + 1 * S + 0.5))

    local startY = y + titleH + math.floor(4 * S + 0.5)
    local gy = startY
    local flatIdx = 0
    for gi = 1, #loot.groups do
        local g = loot.groups[gi]
        local rx = x + pad + (gi - 1) * (colW + colGap)
        local ht = lootWin.headers[gi]
        if ht then
            ht.Text = menu.tr(g.name)
            ht.Position = Vector2.new(rx + math.floor(2 * S + 0.5), gy + math.floor((headH - 12 * S) / 2 + 0.5))
        end
        for ii = 1, #g.items do
            flatIdx = flatIdx + 1
            local r = lootWin.rows[flatIdx]
            if r then
                local ry = gy + headH + (ii - 1) * rowH
                r.rx, r.ry, r.rw, r.rh = rx, ry, colW, rowH
                r.text.Position = Vector2.new(rx + padL, ry + math.floor((rowH - 12 * S) / 2 + 0.5))
                local bx = rx + colW - check - padR
                r.box.Position = Vector2.new(bx, ry + math.floor((rowH - check) / 2))
                r.box.Size = Vector2.new(check, check)
                local sx = rx + padL + gapNS
                local sy = ry + math.floor((rowH - sw) / 2)
                r.swatch.Position = Vector2.new(sx, sy)
                r.swatch.Size = Vector2.new(sw, sw)
                r.nameLabel = nil
            end
        end
    end

    if footH > 0 then
        local ns = math.max(18, math.floor(24 * S + 0.5))
        local navY = y + h - footH + math.floor(2 * S + 0.5)
        local nx = x + pad
        lootWin.prev.Position = Vector2.new(nx, navY)
        lootWin.prev.Size = Vector2.new(ns, ns)
        lootWin.prevText.Position = Vector2.new(nx + math.floor(ns * 0.34), navY + math.floor(2 * S + 0.5))
        local nx2 = x + w - pad - ns
        lootWin.next.Position = Vector2.new(nx2, navY)
        lootWin.next.Size = Vector2.new(ns, ns)
        lootWin.nextText.Position = Vector2.new(nx2 + math.floor(ns * 0.34), navY + math.floor(2 * S + 0.5))
        lootWin.ns = ns
        lootWin.page.Position = Vector2.new(x + math.floor(w / 2 - 24 * S + 0.5), navY + math.floor(5 * S + 0.5))
    else
        lootWin.ns = nil
    end
end

local function layoutMenu()
    local vw, vh = viewX, viewY
    if vw < 320 then
        vw = 320
    end
    if vh < 240 then
        vh = 240
    end

    local S = 1
    local maxS = math.min((vw - 16) / BASE_W, (vh - 16) / BASE_H)
    if maxS > 0.5 and S > maxS then
        S = maxS
    end
    menu.S = S

    local mw = math.floor(BASE_W * S + 0.5)
    local mh = math.floor(BASE_H * S + 0.5)
    menu.w, menu.h = mw, mh

    local mx, my = menu.x, menu.y
    local maxX = vw - 4 - mw
    local maxY = vh - 4 - mh
    if maxX < 4 then
        maxX = 4
    end
    if maxY < 4 then
        maxY = 4
    end
    if mx > maxX then
        mx = maxX
    elseif mx < 4 then
        mx = 4
    end
    if my > maxY then
        my = maxY
    elseif my < 4 then
        my = 4
    end
    menu.x, menu.y = mx, my

    for i = 1, #sizedTexts do
        local e = sizedTexts[i]
        local sz = math.max(8, math.floor(e.size * S + 0.5))
        if e.cur ~= sz then
            e.cur = sz
            e.obj.Size = sz
        end
    end

    local titleH = math.floor(BASE_TITLE_H * S + 0.5)
    local sidebarW = math.floor(BASE_SIDEBAR_W * S + 0.5)
    local rowH = math.floor(BASE_ROW_H * S + 0.5)
    local sliderH = math.floor(BASE_SLIDER_H * S + 0.5)
    local check = math.floor(BASE_CHECK * S + 0.5)
    if check < 8 then
        check = 8
    end
    local pad = math.floor(14 * S + 0.5)
    local small = math.floor(4 * S + 0.5)
    local rowGap = math.max(2, math.floor(4 * S + 0.5))

    chrome.bg.Position = Vector2.new(mx, my)
    chrome.bg.Size = Vector2.new(mw, mh)
    chrome.titleBar.Position = Vector2.new(mx, my)
    chrome.titleBar.Size = Vector2.new(mw, titleH)
    chrome.sidebar.Position = Vector2.new(mx, my + titleH)
    chrome.sidebar.Size = Vector2.new(sidebarW, mh - titleH)
    chrome.divider.Position = Vector2.new(mx + sidebarW, my + titleH)
    chrome.divider.Size = Vector2.new(1, mh - titleH)
    chrome.titleText.Position = Vector2.new(mx + pad, my + math.floor(9 * S + 0.5))
    for i = 1, #menu.rim do
        local rim = menu.rim[i]
        rim.Position = Vector2.new(mx - i, my - i)
        rim.Size = Vector2.new(mw + i * 2, mh + i * 2)
        rim.Color = COL.accent
        rim.Transparency = 0.085 * (11 - i) / 10
        rim.Visible = menu.visible
    end
    local ruleX = mx + math.floor(8 * S + 0.5)
    local ruleW = mw - math.floor(12 * S + 0.5)
    local ruleY = my + titleH - math.max(1, math.floor(2 * S + 0.5))
    local ruleH = math.max(1, math.floor(1 * S + 0.5))
    local segs = #menu.titleRule
    local prevEdge = 0
    for i = 1, segs do
        local edge = math.floor(ruleW * i / segs + 0.5)
        local seg = menu.titleRule[i]
        seg.Position = Vector2.new(ruleX + prevEdge, ruleY)
        seg.Size = Vector2.new(math.max(1, edge - prevEdge), ruleH)
        seg.Visible = menu.visible
        prevEdge = edge
    end
    local hintText = menu.capturing and menu.tr("PRESS KEY") or keyName(settings.menuKey)
    if chrome.hintText ~= hintText then
        chrome.hintText = hintText
        chrome.hint.Text = hintText
    end
    local hintW = menu.textW(hintText, 11, false, S)
    chrome.hint.Position = Vector2.new(mx + mw - pad - hintW, my + math.floor(11 * S + 0.5))

    local tabGap = math.floor(28 * S + 0.5)
    for i = 1, #uiTabs do
        local tab = uiTabs[i]
        tab.x = mx + math.floor(8 * S + 0.5)
        tab.y = my + titleH + math.floor(10 * S + 0.5) + (i - 1) * tabGap
        tab.w = sidebarW - math.floor(16 * S + 0.5)
        tab.h = math.floor(24 * S + 0.5)
        tab.bg.Position = Vector2.new(tab.x, tab.y)
        tab.bg.Size = Vector2.new(tab.w, tab.h)
        tab.text.Position = Vector2.new(tab.x + math.floor(12 * S + 0.5), tab.y + math.floor(5 * S + 0.5))
    end

    local active = uiTabs[menu.tab]
    local cx = mx + sidebarW + math.floor(14 * S + 0.5)
    local cw = mw - sidebarW - math.floor(28 * S + 0.5)
    local cy = my + titleH + math.floor(10 * S + 0.5)
    active.paneX = cx
    active.paneW = cw
    active.paneTop = cy
    active.paneBottom = my + mh - pad

    if active.subs then
        local subH = math.max(18, math.floor(22 * S + 0.5))
        local subGap = math.floor(6 * S + 0.5)
        local minW = math.floor(50 * S + 0.5)
        local sx = cx
        for si = 1, #active.subs do
            local sub = active.subs[si]
            local tw = menu.textW(menu.tr(sub.name), 12, true, S)
            local sw = math.floor(tw + 16 * S + 0.5)
            if sw < minW then
                sw = minW
            end
            if sw > cw then
                sw = cw
            end
            sub.x = sx
            sub.y = cy
            sub.w = sw
            sub.h = subH
            sub.bg.Position = Vector2.new(sx, cy)
            sub.bg.Size = Vector2.new(sw, subH)
            sub.text.Center = true
            sub.text.Position = Vector2.new(sx + math.floor(sw / 2 + 0.5), cy + math.floor((subH - 12 * S) / 2 + 3 * S + 0.5))
            sx = sx + sw + subGap
        end
        cy = cy + subH + math.floor(8 * S + 0.5)
    end

    for i = 1, #active.items do
        local item = active.items[i]
        item.hidden = (item.key == "langScope" and settings.lang ~= "ru") or nil
        item.x = cx
        item.y = cy
        item.w = cw
        item.rowH = rowH
        if item.kind == "slider" then
            item.h = sliderH + rowGap
        else
            item.h = rowH + rowGap
        end

        if item.kind == "section" then
            item.text.Position = Vector2.new(cx, cy + small)
        elseif item.kind == "toggle" then
            local oy = math.floor((rowH - check) / 2)
            item.box.Position = Vector2.new(cx + cw - check, cy + oy)
            item.box.Size = Vector2.new(check, check)
            item.text.Position = Vector2.new(cx, cy + small)
            if item.colorBtn then
                local swSize = math.max(8, math.floor(13 * S + 0.5))
                local labelW = menu.textW(menu.tr(item.label), 13, false, S)
                local swX = cx + labelW + math.floor(8 * S + 0.5)
                local swY = cy + math.floor((rowH - swSize) / 2)
                item.colorBtn.Position = Vector2.new(swX, swY)
                item.colorBtn.Size = Vector2.new(swSize, swSize)
                item.cbx = swX - math.floor(4 * S + 0.5)
                item.cby = cy
                item.cbw = swSize + math.floor(8 * S + 0.5)
                item.cbh = rowH
            end
            if item.options then
                local gs = math.max(12, math.floor(18 * S + 0.5))
                local gx = cx + cw - check - math.floor(8 * S + 0.5) - gs
                local gy = cy + math.floor((rowH - gs) / 2)
                item.gearBg.Position = Vector2.new(gx, gy)
                item.gearBg.Size = Vector2.new(gs, gs)
                item.gearText.Position = Vector2.new(gx + math.floor(gs * 0.2), gy + math.floor(gs * 0.18))
                item.gearX, item.gearY, item.gearW, item.gearH = gx, gy, gs, gs
                if menu.expanded == item then
                    local optH = math.max(18, math.floor(24 * S + 0.5))
                    local slOptH = math.max(30, math.floor(38 * S + 0.5))
                    local pH = math.floor(10 * S + 0.5)
                    for oi = 1, #item.options do
                        if item.options[oi].kind == "slider" then
                            pH = pH + slOptH
                        else
                            pH = pH + optH
                        end
                    end
                    item.h = rowH + pH + rowGap
                    item.panel.Position = Vector2.new(cx, cy + rowH + math.floor(2 * S + 0.5))
                    item.panel.Size = Vector2.new(cw, pH - math.floor(4 * S + 0.5))
                    local sy0 = cy + rowH + math.floor(4 * S + 0.5)
                    local sCheck = math.max(8, math.floor(11 * S + 0.5))
                    local ry = sy0
                    for oi = 1, #item.options do
                        local opt = item.options[oi]
                        local textX = cx + math.floor(18 * S + 0.5)
                        if opt.kind == "slider" then
                            local trackX = textX
                            local trackW = cw - math.floor(36 * S + 0.5)
                            local trackH = math.max(10, math.floor(14 * S + 0.5))
                            local trackY = ry + math.floor(22 * S + 0.5)
                            opt.text.Position = Vector2.new(textX, ry + math.floor(3 * S + 0.5))
                            opt.valueText.Position = Vector2.new(cx + cw - math.floor(50 * S + 0.5), ry + math.floor(3 * S + 0.5))
                            opt.track.Position = Vector2.new(trackX, trackY)
                            opt.track.Size = Vector2.new(trackW, trackH)
                            opt.trackH = trackH
                            opt.trackW = trackW
                            opt.x = trackX
                            opt.w = trackW
                            opt.y = ry
                            opt.h = slOptH
                            opt.rowH = slOptH
                            opt.hx, opt.hy, opt.hw, opt.hh = trackX - math.floor(6 * S + 0.5), ry, trackW + math.floor(12 * S + 0.5), slOptH
                            ry = ry + slOptH
                        else
                            opt.box.Position = Vector2.new(cx + cw - math.floor(14 * S + 0.5) - sCheck, ry + math.floor((optH - sCheck) / 2))
                            opt.box.Size = Vector2.new(sCheck, sCheck)
                            opt.text.Position = Vector2.new(textX, ry + math.floor((optH - 12 * S) / 2))
                            if opt.colorBtn then
                                local swSize = math.max(8, math.floor(13 * S + 0.5))
                                local labelW = menu.textW(menu.tr(opt.label), 12, false, S)
                                local swX = textX + labelW + math.floor(8 * S + 0.5)
                                opt.colorBtn.Position = Vector2.new(swX, ry + math.floor((optH - swSize) / 2))
                                opt.colorBtn.Size = Vector2.new(swSize, swSize)
                                opt.cbx = swX - math.floor(4 * S + 0.5)
                                opt.cby = ry
                                opt.cbw = swSize + math.floor(8 * S + 0.5)
                                opt.cbh = optH
                            end
                            opt.hx, opt.hy, opt.hw, opt.hh = cx + math.floor(8 * S + 0.5), ry, cw - math.floor(16 * S + 0.5), optH
                            ry = ry + optH
                        end
                    end
                else
                    item.h = rowH + rowGap
                end
            end
            if item.bindText then
                local bw = menu.textW(item.bindText.Text or "", 11, false, S)
                local right = cx + cw - check - math.floor(8 * S + 0.5)
                if item.options then
                    right = right - math.max(12, math.floor(18 * S + 0.5)) - math.floor(8 * S + 0.5)
                end
                item.bindText.Position = Vector2.new(right - bw, cy + math.floor(3 * S + 0.5))
                local navH = math.max(14, math.floor(16 * S + 0.5))
                local navPad = math.floor(5 * S + 0.5)
                item.bindBg.Position = Vector2.new(math.floor(right - bw) - navPad, cy + math.floor((rowH - navH) / 2 + 0.5))
                item.bindBg.Size = Vector2.new(bw + navPad * 2, navH)
            end
        elseif item.kind == "slider" then
            item.text.Position = Vector2.new(cx, cy + math.floor(1 * S + 0.5))
            local trackH = math.max(12, math.floor(16 * S + 0.5))
            local ty = cy + math.floor(16 * S + 0.5)
            item.track.Position = Vector2.new(cx, ty)
            item.track.Size = Vector2.new(cw, trackH)
            item.valueText.Position = Vector2.new(cx + math.floor(cw / 2 + 0.5), ty + math.floor((trackH - 12 * S) / 2 + 2.5 * S + 0.5))
            item.trackH = trackH
            item.trackW = cw
        elseif item.kind == "playerrow" then
            collectPlayerListRoster()
            local idx = (plist.page - 1) * plist.slots + (item.slot or 0)
            if plist.roster[idx] then
                item.text.Position = Vector2.new(cx, cy + small)
                local valW = menu.textW(menu.tr("High priority"), 12, false, S)
                item.valueText.Position = Vector2.new(cx + cw - valW - math.floor(24 * S + 0.5), cy + small)
                item.arrow.Position = Vector2.new(cx + cw - math.floor(12 * S + 0.5), cy + small)
                item.h = rowH + rowGap
            else
                item.h = 0
            end
        elseif item.kind == "button" then
            item.text.Center = false
            item.text.Position = Vector2.new(cx, cy + small)
            item.arrow.Position = Vector2.new(cx + cw - math.floor(16 * S + 0.5), cy + math.floor((rowH - 12 * S) / 2 + 1 * S + 0.5))
        elseif item.kind == "multi" or item.kind == "choice" or item.kind == "keybind" then
            item.text.Position = Vector2.new(cx, cy + math.floor((rowH - 13 * S) / 2 + 1 * S + 0.5))
            local reserve = "99" .. menu.tr(" selected")
            if item.kind == "choice" then
                reserve = menu.tr("Toggle")
            elseif item.kind == "keybind" then
                reserve = menu.tr("Press a key...")
            end
            local valW = menu.textW(reserve, 12, false, S)
            item.valueText.Position = Vector2.new(cx + cw - valW - math.floor(26 * S + 0.5), cy + math.floor((rowH - 12 * S) / 2 + 1 * S + 0.5))
            item.arrow.Position = Vector2.new(cx + cw - math.floor(16 * S + 0.5), cy + math.floor((rowH - 12 * S) / 2 + 1 * S + 0.5))
        elseif item.kind == "pager" then
            item.text.Position = Vector2.new(cx, cy + small)
        elseif item.kind == "openpick" then
            item.text.Position = Vector2.new(cx, cy + small)
            local sw = math.max(8, math.floor(16 * S + 0.5))
            local sx = cx + cw - sw
            local sy = cy + math.floor((rowH - sw) / 2)
            item.swatch.Position = Vector2.new(sx, sy)
            item.swatch.Size = Vector2.new(sw, sw)
            local hw = menu.textW("#FFFFFF", 12, false, S)
            item.hex.Position = Vector2.new(sx - math.floor(8 * S + 0.5) - hw, cy + small)
        end

        if item.hidden then
            item.h = 0
            item.rowH = 0
        end
        cy = cy + item.h
    end

    layoutPopup()
    layoutPicker()
    layoutLootWin()
    menu.raidCalc.layout()
    menu.layoutBindPop()
end

local function refreshWidgets()
    local S = menu.S or 1
    if menu.fontActive ~= settings.menuFont then
        menu.applyFont()
        layoutMenu()
    end
    local scopeList = settings.langScope
    local scopeKey = ""
    if type(scopeList) == "table" then
        for si = 1, #scopeList do
            scopeKey = scopeKey .. tostring(scopeList[si]) .. ","
        end
    end
    if menu.langActive ~= (settings.lang .. "|" .. scopeKey) then
        menu.applyLang()
        layoutMenu()
        applyVisibility()
    end
    local animNow = tick()
    local dt = animNow - (menu.animAt or animNow)
    if dt < 0 then
        dt = 0
    elseif dt > 0.05 then
        dt = 0.05
    end
    menu.animAt = animNow

    local ar2, ag2, ab2 = parseHexColor(settings.accent, 64, 124, 190)
    local accKey = ar2 .. "," .. ag2 .. "," .. ab2
    if COL.accentKey ~= accKey then
        COL.accentKey = accKey
        COL.accent = Color3.fromRGB(ar2, ag2, ab2)
        if menu.rim then
            for i = 1, #menu.rim do
                menu.rim[i].Color = COL.accent
            end
        end
        if menu.titleRule then
            local ruleC0 = Color3.fromRGB(34, 34, 38)
            local ruleN = #menu.titleRule
            for i = 1, ruleN do
                menu.titleRule[i].Color = COL.mix(ruleC0, COL.accent, ruleN > 1 and (i - 1) / (ruleN - 1) or 1)
            end
        end
    end

    for i = 1, #uiTabs do
        local tab = uiTabs[i]
        local active = i == menu.tab
        local ht = menu.animTo("tabH" .. i, (menu.hoverTab == i and not active) and 1 or 0, 3.2, dt)
        local st = menu.animTo("tabS" .. i, active and 1 or 0, 3.2, dt)
        local key = math.floor(ht * 64 + 0.5) * 100 + math.floor(st * 64 + 0.5)
        if tab.drawnT ~= key or tab.accKey ~= accKey or tab.fontKey ~= menu.fontActive or tab.drawnScale ~= S then
            tab.drawnT = key
            tab.accKey = accKey
            tab.fontKey = menu.fontActive
            tab.drawnScale = S
            tab.active = active
            tab.bg.Color = COL.mix(COL.sidebar, COL.hover, math.max(st, ht * 0.5))
            local tc = COL.mix(COL.muted, COL.text, ht)
            tab.text.Color = COL.mix(tc, COL.accent, st)
            tab.text.Font = active and menu.fontBold or menu.fontRegular
            tab.line.Color = COL.accent
        end
        local lw = math.floor(tab.w * (0.25 + 0.75 * st) + 0.5)
        tab.line.Position = Vector2.new(tab.x + math.floor((tab.w - lw) / 2), tab.y + tab.h - 2)
        tab.line.Size = Vector2.new(lw, 2)
        tab.line.Transparency = st
        if tab.subs then
            for si = 1, #tab.subs do
                local sub = tab.subs[si]
                local on = si == (tab.subIdx or 1)
                local sht = menu.animTo("subH" .. i .. "_" .. si, (tab.active and menu.hoverSub == si) and 1 or 0, 3.2, dt)
                local sst = menu.animTo("subS" .. i .. "_" .. si, on and 1 or 0, 3.2, dt)
                local skey = math.floor(sht * 64 + 0.5) * 100 + math.floor(sst * 64 + 0.5)
                if sub.drawnT ~= skey or sub.accKey ~= accKey or sub.fontKey ~= menu.fontActive or sub.drawnScale ~= S then
                    sub.drawnT = skey
                    sub.accKey = accKey
                    sub.fontKey = menu.fontActive
                    sub.drawnScale = S
                    sub.active = on
                    local bt = sst
                    if sht * 0.55 > bt then
                        bt = sht * 0.55
                    end
                    sub.bg.Color = COL.mix(COL.track, COL.hover, bt)
                    local tc2 = COL.mix(COL.muted, COL.text, sht)
                    sub.text.Color = COL.mix(tc2, COL.accent, sst)
                    sub.text.Font = on and menu.fontBold or menu.fontRegular
                end
            end
        end
    end

    menu.animRect(menu.hov, (menu.visible and menu.hoverRect) or nil, hoverRect, 0.35, dt)
    menu.animRect(popup.hov, (menu.visible and menu.openPopup) and popup.hoverTarget or nil, popup.hover, 0.35, dt)
    local owner = (menu.visible and menu.hoverOwner) or nil
    if menu.prevHoverOwner ~= owner then
        local p = menu.prevHoverOwner
        if p then
            if p.text then
                if p.kind == "pager" then
                    p.text.Color = plist.pages > 1 and COL.text or COL.muted
                else
                    p.text.Color = COL.text
                end
            end
            if p.arrow then
                p.arrow.Color = COL.muted
            end
        end
        menu.prevHoverOwner = owner
    end
    if owner then
        local t = menu.hov.a
        if owner.text then
            owner.text.Color = COL.mix(COL.text, COL.white, t * 0.8)
        end
        if owner.arrow then
            owner.arrow.Color = COL.mix(COL.muted, COL.text, t)
        end
    end

    menu.updateTooltip(animNow, dt)

    local tab = uiTabs[menu.tab]
    for i = 1, #tab.items do
        local item = tab.items[i]
        if item.hidden then
            if item.text then
                item.text.Visible = false
            end
            if item.valueText then
                item.valueText.Visible = false
            end
            if item.arrow then
                item.arrow.Visible = false
            end
            if item.box then
                item.box.Visible = false
            end
            if item.track then
                item.track.Visible = false
            end
            if item.fill then
                item.fill.Visible = false
            end
            if item.swatch then
                item.swatch.Visible = false
            end
            if item.hex then
                item.hex.Visible = false
            end
            if item.bindBg then
                item.bindBg.Visible = false
            end
            if item.knob then
                item.knob.Visible = false
            end
        end
        if item.kind == "toggle" then
            local on = settings[item.key] == true
            if item.on ~= on or item.accKey ~= accKey then
                item.on = on
                item.accKey = accKey
                item.box.Color = on and COL.accent or COL.track
            end
            local fb = menu.binds[item.key]
            local badge = ""
            if fb and fb.vk and fb.vk ~= 0 then
                badge = "[" .. keyName(fb.vk) .. "]"
            end
            if item.bindLabel ~= badge then
                item.bindLabel = badge
                item.bindText.Text = badge
                item.bindText.Visible = menu.visible and badge ~= ""
                item.bindBg.Visible = menu.visible and badge ~= ""
                layoutMenu()
            end
            local fActive = on and STATE.bindActive(item.key)
            local fColKey = tostring(fActive) .. "|" .. accKey .. "|" .. menu.fontActive
            if item.bindColKey ~= fColKey then
                item.bindColKey = fColKey
                item.bindText.Color = fActive and COL.accent or COL.muted
            end
            if item.bindFontKey ~= menu.fontActive then
                item.bindFontKey = menu.fontActive
                if item.bindText then
                    item.bindText.Font = menu.fontRegular
                end
            end
            if item.colorBtn then
                local ck = tostring(settings[item.colorKey])
                if item.swatchKey ~= ck then
                    item.swatchKey = ck
                    local rr, gg, bb = parseHexColor(ck, 255, 0, 0)
                    item.colorBtn.Color = Color3.fromRGB(rr, gg, bb)
                end
            end
            if item.options then
                for oi = 1, #item.options do
                    local opt = item.options[oi]
                    if opt.kind == "slider" then
                        menu.refreshSlider(opt, accKey)
                    else
                        local onv = settings[opt.key] == true
                        if opt.on ~= onv or opt.accKey ~= accKey then
                            opt.on = onv
                            opt.accKey = accKey
                            opt.box.Color = onv and COL.accent or COL.track
                        end
                        if opt.colorBtn then
                            local ck = tostring(settings[opt.colorKey])
                            if opt.swatchKey ~= ck then
                                opt.swatchKey = ck
                                local rr, gg, bb = parseHexColor(ck, 150, 150, 158)
                                opt.colorBtn.Color = Color3.fromRGB(rr, gg, bb)
                            end
                        end
                    end
                end
                local gearOpen = menu.expanded == item
                if item.gearOpen ~= gearOpen then
                    item.gearOpen = gearOpen
                    item.gearBg.Color = gearOpen and COL.hover or COL.track
                end
            end
        elseif item.kind == "slider" then
            menu.refreshSlider(item, accKey)
        elseif item.kind == "multi" then
            local count = 0
            for oi = 1, #item.options do
                if item.selected[item.options[oi]] then
                    count = count + 1
                end
            end
            local text
            if count == 0 then
                if item.key == "langScope" then
                    text = menu.tr("All")
                else
                    text = menu.tr("None")
                end
            elseif count == #item.options then
                text = menu.tr("All")
            else
                text = count .. menu.tr(" selected")
            end
            if item.valueLabel ~= text then
                item.valueLabel = text
                item.valueText.Text = text
            end
            local open = menu.openPopup and menu.openPopup.item == item
            local arrow = open and "^" or "v"
            if item.arrowLabel ~= arrow then
                item.arrowLabel = arrow
                item.arrow.Text = arrow
            end
        elseif item.kind == "choice" then
            local value = settings[item.key]
            local text = menu.tr(item.options[1] or "")
            if item.values then
                for oi = 1, #item.options do
                    if item.values[oi] == value then
                        text = menu.tr(item.options[oi])
                        break
                    end
                end
            end
            if item.valueLabel ~= text then
                item.valueLabel = text
                item.valueText.Text = text
            end
            local open = menu.openPopup and menu.openPopup.item == item
            local arrow = open and "^" or "v"
            if item.arrowLabel ~= arrow then
                item.arrowLabel = arrow
                item.arrow.Text = arrow
            end
        elseif item.kind == "keybind" then
            local text
            local captureKey = menu.captureKey or "menuKey"
            if menu.capturing and captureKey == item.key then
                text = menu.tr(menu.captureMsg or "Press a key...")
            else
                text = keyName(settings[item.key] or 0)
            end
            if item.valueLabel ~= text then
                item.valueLabel = text
                item.valueText.Text = text
            end
        elseif item.kind == "playerrow" then
            collectPlayerListRoster()
            local idx = (plist.page - 1) * plist.slots + (item.slot or 0)
            local nm = plist.roster[idx]
            local had = item.playerName ~= nil
            local has = nm ~= nil
            if had ~= has then
                plist.needsLayout = true
            end
            local text = ""
            local valueText = ""
            local valueColor = COL.muted
            local colKey = "none"
            local tag = "none"
            item.playerName = nm
            if nm then
                text = nm
                tag = getPlayerTag(nm) or "none"
                valueText = menu.tr(TAG.labels[tag] or "None")
                local tc, tkey = tagStyle(tag)
                if tc then
                    valueColor = tc
                    colKey = tkey
                end
            end
            if item.nameLabel ~= text then
                item.nameLabel = text
                item.text.Text = text
            end
            if item.valueLabel ~= valueText then
                item.valueLabel = valueText
                item.valueText.Text = valueText
            end
            if item.valueColKey ~= colKey then
                item.valueColKey = colKey
                item.valueText.Color = valueColor
            end
            item.text.Visible = has and menu.visible
            item.valueText.Visible = has and menu.visible
            item.arrow.Visible = has and menu.visible
        elseif item.kind == "pager" then
            collectPlayerListRoster()
            local text = menu.tr("Page ") .. tostring(plist.page) .. "/" .. tostring(plist.pages)
            if plist.pages > 1 then
                text = text .. menu.tr("  (click to switch)")
            end
            if item.pageLabel ~= text then
                item.pageLabel = text
                item.text.Text = text
            end
            local pk = tostring(plist.pages > 1)
            if item.pageColorKey ~= pk then
                item.pageColorKey = pk
                item.text.Color = plist.pages > 1 and COL.text or COL.muted
            end
        elseif item.kind == "openpick" then
            local dr, dg, db = item.dr or 64, item.dg or 124, item.db or 190
            local cr, cg, cb = parseHexColor(settings[item.key], dr, dg, db)
            local colorKey = cr .. "," .. cg .. "," .. cb
            if item.swatchAccent ~= colorKey then
                item.swatchAccent = colorKey
                item.swatch.Color = Color3.fromRGB(cr, cg, cb)
                local hex = "#" .. string.upper(string.format("%02x%02x%02x", cr, cg, cb))
                if item.hexText ~= hex then
                    item.hexText = hex
                    item.hex.Text = hex
                end
            end
        end
    end

    if loot.open then
        menu.animRect(lootWin.hov, (menu.visible and lootWin.hoverTarget) or nil, lootWin.hover, 0.35, dt)
        local sw = math.max(8, math.floor(12 * S + 0.5))
        local padL = math.floor(4 * S + 0.5)
        local gapNS = math.floor(5 * S + 0.5)
        local nameScale = 1.05
        for i = 1, #lootWin.rows do
            local r = lootWin.rows[i]
            local nm = loot.roster[i]
            local show = menu.visible and nm ~= nil
            r.nm = nm
            r.text.Visible = show
            r.swatch.Visible = show
            r.box.Visible = show
            if nm then
                local text = menu.tr(LOOT_DISPLAY[nm] or nm)
                if r.fontKey ~= menu.fontActive then
                    r.fontKey = menu.fontActive
                    r.nameLabel = nil
                end
                if r.nameLabel ~= text then
                    r.nameLabel = text
                    r.text.Text = text
                    local nameW = menu.textW(text, 12, false, S) * nameScale
                    local sx = r.rx + padL + math.floor(nameW + 0.5) + gapNS
                    local sy = r.ry + math.floor((r.rh - sw) / 2)
                    r.swatch.Position = Vector2.new(sx, sy)
                    r.swatch.Size = Vector2.new(sw, sw)
                    r.swx, r.swy, r.sww, r.swh = sx - 3, r.ry, sw + 6, r.rh
                end
                local on = not loot.hidden[nm]
                if r.on ~= on or r.accKey ~= accKey then
                    r.on = on
                    r.accKey = accKey
                    r.box.Color = on and COL.accent or COL.track
                    r.text.Color = on and COL.text or COL.muted
                end
                local hex = loot.colors[nm] or "default"
                if r.swatchKey ~= hex then
                    r.swatchKey = hex
                    r.swatch.Color = loot.colorFor(nm)
                end
            else
                r.nameLabel = nil
                r.swatchKey = nil
                r.swx = nil
            end
        end
    end

    local rc = menu.raidCalc
    if rc.open then
        menu.animRect(rc.hov, (menu.visible and rc.hoverTarget) or nil, rc.hover, 0.35, dt)
        local show = menu.visible
        rc.headL.Visible = show
        rc.headR.Visible = show
        rc.resetBg.Visible = show
        rc.resetText.Visible = show
        for i = 1, #rc.rows do
            local r = rc.rows[i]
            r.label.Visible = show
            r.cost.Visible = show
            r.minus.Visible = show
            r.minusText.Visible = show
            r.count.Visible = show
            r.plus.Visible = show
            r.plusText.Visible = show
            local c = rc.counts[i] or 0
            local cs = tostring(c)
            if r.countLabel ~= cs then
                r.countLabel = cs
                r.count.Text = cs
                r.count.Position = Vector2.new(r.countCx - math.floor(menu.textW(cs, 12, true, S) / 2 + 0.5), r.countY)
            end
            local ck = tostring(c > 0) .. "|" .. accKey .. "|" .. menu.fontActive
            if r.countKey ~= ck then
                r.countKey = ck
                r.count.Color = c > 0 and COL.accent or COL.muted
            end
        end
        for i = 1, #rc.results do
            local r = rc.results[i]
            r.label.Visible = show
            r.value.Visible = show
            local txt = rc.values[i] or ""
            local vk = txt .. "|" .. accKey .. "|" .. menu.fontActive
            if r.shown ~= vk then
                r.shown = vk
                r.value.Text = txt
                local vw = menu.textW(txt, 12, r.bold, S)
                r.value.Position = Vector2.new(r.valueRight - vw, r.valueY)
                if r.accent then
                    r.value.Color = COL.accent
                end
            end
        end
    end

    local pw = menu.openPopup
    if pw and pw.colorKeys then
        local rows = math.min(POPUP_ROWS, #pw.options - (menu.popupPage - 1) * POPUP_ROWS)
        for i = 1, rows do
            local row = popup.options[i]
            if row.colorSetting then
                local rr, gg, bb = parseHexColor(settings[row.colorSetting], 255, 255, 255)
                local ck = rr .. "," .. gg .. "," .. bb
                if row.swatchKey ~= ck then
                    row.swatchKey = ck
                    row.swatch.Color = Color3.fromRGB(rr, gg, bb)
                end
            end
        end
    end

    local bpOpen = menu.bindPop
    menu.setBindPopVisible(menu.visible and bpOpen ~= nil)
    if menu.visible and bpOpen then
        local fb = menu.binds[bpOpen.key]
        if fb then
            local ktext
            local isCap = menu.capturing and menu.captureBind == bpOpen.key
            if isCap then
                ktext = menu.tr(menu.captureMsg or "Press a key...")
            elseif not fb.vk or fb.vk == 0 then
                ktext = menu.tr("Unbound")
            else
                ktext = keyName(fb.vk)
            end
            if menu.bpUI.keyLabel ~= ktext then
                menu.bpUI.keyLabel = ktext
                menu.bpUI.keyVal.Text = ktext
            end
            local keyColKey = tostring(isCap) .. "|" .. accKey
            if menu.bpUI.keyColKey ~= keyColKey then
                menu.bpUI.keyColKey = keyColKey
                menu.bpUI.keyBg.Color = isCap and COL.accent or COL.track
                menu.bpUI.keyVal.Color = isCap and COL.white or COL.text
            end
            for i = 1, 3 do
                local btn = menu.bpUI.typeBtns[i]
                local sel = fb.type == menu.bpUI.typeValues[i]
                local ck = tostring(sel) .. "|" .. accKey
                if btn.ck ~= ck then
                    btn.ck = ck
                    btn.bg.Color = sel and COL.accent or COL.track
                    btn.text.Color = sel and COL.white or COL.text
                end
            end
            local showOn = fb.show ~= false
            local showCk = tostring(showOn) .. "|" .. accKey
            if menu.bpUI.showCk ~= showCk then
                menu.bpUI.showCk = showCk
                menu.bpUI.showBg.Color = showOn and COL.accent or COL.track
            end
        end
    end

    local pk = menu.picker
    if pk then
        local key = pk.r .. "," .. pk.g .. "," .. pk.b
        if picker.lastKey ~= key or picker.lastScale ~= S then
            picker.lastKey = key
            picker.lastScale = S
            local col = Color3.fromRGB(pk.r, pk.g, pk.b)
            picker.preview.Color = col
            picker.hex.Text = string.format("#%02X%02X%02X", pk.r, pk.g, pk.b)
            for _, ch in ipairs({ "r", "g", "b" }) do
                local tr = pk.tracks[ch]
                if tr then
                    local v = pk[ch]
                    picker.fills[ch].Size = Vector2.new(math.max(0, math.floor(tr.w * v / 255 + 0.5)), tr.h)
                    picker.fills[ch].Color = col
                    picker.values[ch].Text = tostring(v)
                end
            end
        end
    else
        picker.lastKey = nil
    end
end

local SCOREBOARD_MAX_ROWS = 24

local sbd = {
    open = false,
    keyDown = false,
    visible = false,
    lastUpdate = 0,
    rows = {},
    static = {},
}

local function sbdRect(color, z)
    local s = dnew("Square")
    if not s then
        return nil
    end
    s.Filled = true
    s.Color = color
    s.Outline = false
    s.Transparency = 1
    s.Visible = false
    s.ZIndex = z or 6
    return s
end

local function sbdText(text, size, color, bold, z)
    local t = dnew("Text")
    if not t then
        return nil
    end
    t.Text = text
    t.Size = size
    t.Color = color
    t.Font = bold and Drawing.Fonts.SystemBold or Drawing.Fonts.System
    t.Outline = false
    t.Center = false
    t.Visible = false
    t.ZIndex = z or 9
    return t
end

local sbdBg = sbdRect(Color3.fromRGB(8, 8, 12), 6)
if sbdBg then
    sbdBg.Transparency = 0.45
end
local sbdColBg = sbdRect(Color3.fromRGB(24, 24, 32), 7)
local sbdCount = sbdText("", 11, Color3.fromRGB(190, 190, 204), false, 9)
local sbdColName = sbdText("PLAYER", 11, Color3.fromRGB(165, 165, 178), true, 9)
local sbdColHp = sbdText("HEALTH", 11, Color3.fromRGB(165, 165, 178), true, 9)
if sbdColHp then
    sbdColHp.Center = true
end
local sbdFooter = sbdText("", 11, Color3.fromRGB(175, 175, 188), false, 9)

sbd.static = {
    sbdBg, sbdColBg, sbdCount,
    sbdColName, sbdColHp, sbdFooter,
}

for i = 1, SCOREBOARD_MAX_ROWS do
    local row = {
        bg = sbdRect(Color3.fromRGB(20, 20, 27), 7),
        strip = sbdRect(Color3.fromRGB(255, 140, 66), 8),
        name = sbdText("", 13, Color3.fromRGB(235, 235, 242), false, 9),
        hpText = sbdText("", 12, Color3.fromRGB(120, 225, 120), false, 9),
        hpBg = sbdRect(Color3.fromRGB(45, 45, 56), 8),
        hpFill = sbdRect(Color3.fromRGB(120, 225, 120), 9),
    }
    if row.hpText then
        row.hpText.Center = true
    end
    if row.bg then
        row.bg.Transparency = 0.42
    end
    sbd.rows[i] = row
end

local function hideScoreboard()
    if not sbd.visible then
        return
    end
    sbd.visible = false
    for i = 1, #sbd.static do
        local obj = sbd.static[i]
        if obj and obj.Visible then
            obj.Visible = false
        end
    end
    for i = 1, #sbd.rows do
        local row = sbd.rows[i]
        if row.bg then row.bg.Visible = false end
        if row.strip then row.strip.Visible = false end
        if row.name then row.name.Visible = false end
        if row.hpText then row.hpText.Visible = false end
        if row.hpBg then row.hpBg.Visible = false end
        if row.hpFill then row.hpFill.Visible = false end
    end
end

local function collectScoreboardEntries()
    refreshUserIdNames(true)
    local entries = {}
    if not charactersFolder or not charactersFolder.Parent then
        return entries
    end
    local valid = {}
    local havePlayerList = false
    local okP, players = pcall(function()
        return game.Players:GetPlayers()
    end)
    if okP and type(players) == "table" then
        havePlayerList = true
        for i = 1, #players do
            local okN, nm = pcall(function()
                return players[i].Name
            end)
            if okN and type(nm) == "string" and nm ~= "" then
                valid[string.lower(nm)] = true
            end
        end
    end
    local myChar = player and player.Character
    local kids = charactersFolder:GetChildren()
    for i = 1, #kids do
        local model = kids[i]
        local okName, mname = pcall(function()
            return model.Name
        end)
        if okName and type(mname) == "string" and mname ~= "" then
            local lbl = characterLabel(model)
            local isLocal = (model == myChar) or (localName ~= nil and lbl == localName)
            local online = isLocal or (not havePlayerList) or valid[string.lower(lbl)] == true
            if online and ((not isLocal) or settings.scoreboardLocal == true) then
                local hum = nil
                local okHum, h = pcall(function()
                    return model:FindFirstChild("Humanoid")
                end)
                if okHum then
                    hum = h
                end
                local hp = nil
                local maxHp = nil
                if hum then
                    local ok1, hv = pcall(function()
                        return hum.Health
                    end)
                    if ok1 and type(hv) == "number" then
                        hp = hv
                    end
                    local ok2, mhv = pcall(function()
                        return hum.MaxHealth
                    end)
                    if ok2 and type(mhv) == "number" then
                        maxHp = mhv
                    end
                end
                entries[#entries + 1] = {
                    name = lbl,
                    tag = getPlayerTag(lbl),
                    localPlayer = isLocal,
                    hp = hp,
                    maxHp = maxHp,
                }
            end
        end
    end
    table.sort(entries, function(a, b)
        if a.localPlayer ~= b.localPlayer then
            return a.localPlayer
        end
        return string.lower(a.name) < string.lower(b.name)
    end)
    return entries
end

local function renderScoreboard(now)
    if not STATE.bindActive("scoreboard") then
        sbd.open = false
        hideScoreboard()
        return
    end
    if not sbd.open then
        sbd.open = true
        sbd.lastUpdate = 0
    end
    if sbd.visible and now - sbd.lastUpdate < 0.1 then
        return
    end
    sbd.lastUpdate = now

    local vw, vh = viewX, viewY
    if not vw or not vh or vw < 120 or vh < 120 then
        hideScoreboard()
        return
    end

    local entries = collectScoreboardEntries()
    local count = #entries

    local W = math.min(540, math.floor(vw - 40 + 0.5))
    if W < 280 then
        W = math.max(200, math.floor(vw - 16 + 0.5))
    end
    if W < 200 then
        W = 200
    end
    local pad = 16
    local titleH = 16
    local colH = 24
    local rowH = 26
    local extraH = (count == 0) and 24 or 0
    local maxH = vh - 24
    if maxH < 180 then
        maxH = vh - 8
    end

    local shown = count
    if shown > SCOREBOARD_MAX_ROWS then
        shown = SCOREBOARD_MAX_ROWS
    end
    local avail = maxH - titleH - colH - 10 - extraH
    if shown > 0 and shown * 16 > avail then
        shown = math.max(1, math.floor(avail / 16))
    end
    if count > shown then
        extraH = 24
        avail = maxH - titleH - colH - 10 - extraH
        if shown > 0 and shown * 16 > avail then
            shown = math.max(1, math.floor(avail / 16))
        end
    end
    if shown > 0 and shown * rowH > avail then
        rowH = math.max(14, math.floor(avail / shown))
    end

    local H = titleH + colH + shown * rowH + 10 + extraH
    if H > maxH then
        H = maxH
    end
    local x = math.floor((vw - W) / 2 + 0.5)
    local y = math.floor((vh - H) / 2 + 0.5)

    local lr, lg, lb = parseHexColor(settings.colorScoreboardLocal, 255, 140, 66)
    local localColor = Color3.fromRGB(lr, lg, lb)
    local otherNameColor = Color3.fromRGB(235, 235, 242)

    sbd.visible = true
    if sbdBg then
        sbdBg.Position = Vector2.new(x, y)
        sbdBg.Size = Vector2.new(W, H)
        sbdBg.Visible = true
    end
    if sbdColBg then
        sbdColBg.Position = Vector2.new(x, y + titleH)
        sbdColBg.Size = Vector2.new(W, colH)
        sbdColBg.Visible = true
    end
    if sbdCount then
        local countText = tostring(count) .. (count == 1 and " player" or " players")
        sbdCount.Text = countText
        local cw = measureText(countText, 11, false, 1)
        sbdCount.Position = Vector2.new(math.floor(x + W - pad - cw + 0.5), y + 2)
        sbdCount.Visible = true
    end
    if sbdColName then
        sbdColName.Position = Vector2.new(x + pad + 2, y + titleH + 6)
        sbdColName.Visible = true
    end

    local rightEdge = x + W - pad
    local hpTextW = 76
    local hpTextCx = rightEdge - math.floor(hpTextW * 0.5)
    local barW = math.min(160, math.max(70, math.floor((W - 260) * 0.65 + 0.5)))
    local barX = rightEdge - hpTextW - 8 - barW
    if sbdColHp then
        sbdColHp.Position = Vector2.new(hpTextCx, y + titleH + 8)
        sbdColHp.Visible = true
    end

    local rowY = y + titleH + colH
    local nameSize = rowH >= 24 and 13 or 12
    local hpSize = rowH >= 24 and 12 or 11
    local barH = 6
    if rowH < 20 then
        barH = 4
    end

    for i = 1, SCOREBOARD_MAX_ROWS do
        local row = sbd.rows[i]
        if i <= shown then
            local e = entries[i]
            local ry = rowY + (i - 1) * rowH
            local isLocal = e.localPlayer
            local tagCol = nil
            if not isLocal then
                tagCol = tagStyle(e.tag)
            end
            local nameColor = otherNameColor
            local nameKey = "other"
            if isLocal then
                nameColor = localColor
                nameKey = "local:" .. tostring(settings.colorScoreboardLocal)
            elseif tagCol then
                nameColor = tagCol
            end

            if row.bg then
                row.bg.Position = Vector2.new(x + 8, ry + 1)
                row.bg.Size = Vector2.new(W - 16, rowH - 2)
                row.bg.Color = (i % 2 == 0) and Color3.fromRGB(25, 25, 34) or Color3.fromRGB(19, 19, 26)
                row.bg.Visible = true
            end
            if row.strip then
                if isLocal then
                    row.strip.Color = localColor
                    row.strip.Position = Vector2.new(x + 10, ry + 3)
                    row.strip.Size = Vector2.new(3, math.max(4, rowH - 6))
                    row.strip.Visible = true
                else
                    row.strip.Visible = false
                end
            end
            if row.name then
                row.name.Text = e.name
                row.name.Size = nameSize
                row.name.Font = isLocal and Drawing.Fonts.SystemBold or Drawing.Fonts.System
                row.name.Color = nameColor
                row.name.Position = Vector2.new(x + pad + 2, ry + math.floor((rowH - nameSize) / 2))
                row.name.Visible = true
            end

            local hasHp = e.hp ~= nil and e.maxHp ~= nil and e.maxHp > 0
            local ratio = 0
            if hasHp then
                ratio = e.hp / e.maxHp
                if ratio < 0 then
                    ratio = 0
                elseif ratio > 1 then
                    ratio = 1
                end
            end
            local hpColor
            if isLocal then
                hpColor = localColor
            elseif tagCol then
                hpColor = tagCol
            elseif ratio > 0.5 then
                hpColor = Color3.fromRGB(120, 225, 120)
            elseif ratio > 0.25 then
                hpColor = Color3.fromRGB(255, 205, 90)
            else
                hpColor = Color3.fromRGB(255, 90, 90)
            end

            if row.hpText then
                if hasHp then
                    row.hpText.Text = tostring(math.floor(math.max(0, e.hp) + 0.5)) .. " HP"
                else
                    row.hpText.Text = "--"
                end
                row.hpText.Size = hpSize
                row.hpText.Color = hpColor
                row.hpText.Position = Vector2.new(hpTextCx, ry + math.floor((rowH - hpSize) / 2))
                row.hpText.Visible = true
            end
            if row.hpBg then
                row.hpBg.Position = Vector2.new(barX, ry + math.floor((rowH - barH) / 2))
                row.hpBg.Size = Vector2.new(barW, barH)
                row.hpBg.Visible = true
            end
            if row.hpFill then
                local fillW = math.floor(barW * ratio + 0.5)
                if fillW < 0 then
                    fillW = 0
                elseif fillW > barW then
                    fillW = barW
                end
                row.hpFill.Position = Vector2.new(barX, ry + math.floor((rowH - barH) / 2))
                row.hpFill.Size = Vector2.new(fillW, barH)
                row.hpFill.Color = hpColor
                row.hpFill.Visible = hasHp and fillW > 0
            end
        else
            if row.bg then row.bg.Visible = false end
            if row.strip then row.strip.Visible = false end
            if row.name then row.name.Visible = false end
            if row.hpText then row.hpText.Visible = false end
            if row.hpBg then row.hpBg.Visible = false end
            if row.hpFill then row.hpFill.Visible = false end
        end
    end

    if sbdFooter then
        local footerText = nil
        if count == 0 then
            footerText = "No players on the map"
        elseif count > shown then
            footerText = "+" .. tostring(count - shown) .. " more"
        end
        if footerText then
            sbdFooter.Text = footerText
            sbdFooter.Position = Vector2.new(x + pad + 2, rowY + shown * rowH + 5)
            sbdFooter.Visible = true
        else
            sbdFooter.Visible = false
        end
    end
end

local function activateToggle(item)
    settings[item.key] = not settings[item.key]
    settingsDirty = true
    updateESP()
end

local function setSliderFromMouse(item, mx)
    local th = item.trackH or 16
    local travel = item.w - th
    if travel < 1 then
        travel = 1
    end
    local t = (mx - item.x - th / 2) / travel
    if t < 0 then
        t = 0
    elseif t > 1 then
        t = 1
    end
    local value = item.min + t * (item.max - item.min)
    if item.step and item.step > 0 then
        value = math.floor(value / item.step + 0.5) * item.step
    end
    if value < item.min then
        value = item.min
    elseif value > item.max then
        value = item.max
    end
    if settings[item.key] ~= value then
        settings[item.key] = value
        settingsDirty = true
    end
end

menu.openBindPop = function(item)
    menu.openPopup = nil
    popup.resetHover()
    menu.picker = nil
    menu.bindPop = { item = item, key = item.key }
    applyVisibility()
    layoutMenu()
    refreshWidgets()
end

menu.closeBindPop = function()
    menu.bindPop = nil
    if menu.capturing and menu.captureBind then
        menu.capturing = false
        menu.captureMsg = nil
        menu.captureKey = nil
    end
    menu.captureBind = nil
    menu.setBindPopVisible(false)
end

local function openPopup(item)
    popup.resetHover()
    menu.openPopup = {
        item = item,
        label = item.label,
        options = item.options,
        selected = item.selected,
        colorKeys = item.colorKeys,
        key = item.key,
        choice = false,
    }
    menu.popupPage = 1
    applyVisibility()
    layoutPopup()
    refreshWidgets()
end

local function openChoice(item)
    local current = settings[item.key]
    local idx = 1
    if item.values then
        local found = false
        for i = 1, #item.values do
            if item.values[i] == current then
                idx = i
                found = true
                break
            end
        end
        if not found and type(current) == "number" then
            local best = math.huge
            for i = 1, #item.values do
                local d = math.abs(item.values[i] - current)
                if d < best then
                    best = d
                    idx = i
                end
            end
        end
    end
    local selected = {}
    selected[item.options[idx]] = true
    popup.resetHover()
    menu.openPopup = {
        item = item,
        label = item.label,
        options = item.options,
        selected = selected,
        values = item.values,
        key = item.key,
        choice = true,
    }
    menu.popupPage = 1
    applyVisibility()
    layoutPopup()
    refreshWidgets()
end

local function openTagChoice(item)
    local nm = item.playerName
    if not nm then
        return
    end
    local current = getPlayerTag(nm) or "none"
    local selected = {}
    selected[TAG.labels[current] or "None"] = true
    popup.resetHover()
    menu.openPopup = {
        item = item,
        label = nm,
        options = TAG.options,
        selected = selected,
        values = TAG.values,
        choice = true,
        tagName = nm,
    }
    menu.popupPage = 1
    applyVisibility()
    layoutPopup()
    refreshWidgets()
end

local function applyChoice(w, label)
    local values = w.values
    for i = 1, #w.options do
        if w.options[i] == label then
            if w.tagName then
                setPlayerTag(w.tagName, values[i])
            else
                settings[w.key] = values[i]
                settingsDirty = true
            end
            break
        end
    end
    menu.openPopup = nil
    popup.resetHover()
    applyVisibility()
    layoutMenu()
    refreshWidgets()
end

local function openPicker(item)
    local r, g, b
    if item.getColor then
        r, g, b = item.getColor()
        r = tonumber(r) or 255
        g = tonumber(g) or 255
        b = tonumber(b) or 255
    else
        r, g, b = parseHexColor(settings[item.key], 64, 124, 190)
    end
    menu.picker = {
        item = item,
        key = item.key,
        setColor = item.setColor,
        title = item.label,
        r = r,
        g = g,
        b = b,
        tracks = {},
    }
    picker.lastKey = nil
    applyVisibility()
    layoutPicker()
    refreshWidgets()
end

local function updatePickerFromMouse(mx)
    local pk = menu.picker
    if not pk or not pk.drag then
        return
    end
    local tr = pk.tracks[pk.drag]
    if not tr or tr.w <= 0 then
        return
    end
    local ratio = (mx - tr.x) / tr.w
    if ratio < 0 then
        ratio = 0
    elseif ratio > 1 then
        ratio = 1
    end
    local v = math.floor(ratio * 255 + 0.5)
    if pk[pk.drag] ~= v then
        pk[pk.drag] = v
        local hex = colorToHex(pk.r, pk.g, pk.b)
        if pk.setColor then
            pk.setColor(hex)
        else
            settings[pk.key] = hex
        end
        settingsDirty = true
    end
end

local function startCapture(key, asBind)
    menu.capturing = true
    menu.captureKey = key or "menuKey"
    menu.captureBind = asBind and key or nil
    menu.captureIgnore = {}
    menu.captureMsg = "Press a key..."
    for i = 1, #CAPTURE_KEYS do
        local vk = CAPTURE_KEYS[i]
        if iskeypressed(vk) then
            menu.captureIgnore[vk] = true
        end
    end
    layoutMenu()
    refreshWidgets()
end

local function pollCapture(focused)
    if not focused then
        return
    end
    local ignore = menu.captureIgnore
    if not ignore then
        ignore = {}
        menu.captureIgnore = ignore
    end
    local targetKey = menu.captureKey or "menuKey"
    for i = 1, #CAPTURE_KEYS do
        local vk = CAPTURE_KEYS[i]
        local down = iskeypressed(vk) and true or false
        if down then
            if not ignore[vk] then
                if vk == 0x1B then
                    if menu.captureBind then
                        local fb = menu.binds[menu.captureBind]
                        if fb then
                            fb.vk = 0
                            fb.on = false
                            fb.down = false
                            fb.prev = true
                            menu.saveBinds()
                            saveSettings()
                            dirty = true
                        end
                    end
                    menu.capturing = false
                    menu.captureMsg = nil
                    menu.captureKey = nil
                    menu.captureBind = nil
                    layoutMenu()
                    refreshWidgets()
                    return
                elseif menu.captureBind then
                    local fb = menu.binds[menu.captureBind]
                    if not fb then
                        menu.capturing = false
                        menu.captureMsg = nil
                        menu.captureKey = nil
                        menu.captureBind = nil
                        layoutMenu()
                        refreshWidgets()
                        return
                    end
                    if STATE.bindBlocked[vk] or vk == 0x01 or vk == 0x02 then
                        menu.captureMsg = "Forbidden key"
                        refreshWidgets()
                    elseif vk == settings.menuKey then
                        menu.captureMsg = "Menu key"
                        refreshWidgets()
                    else
                        fb.vk = vk
                        fb.on = false
                        fb.down = false
                        fb.prev = true
                        menu.saveBinds()
                        saveSettings()
                        menu.capturing = false
                        menu.captureMsg = nil
                        menu.captureKey = nil
                        menu.captureBind = nil
                        menu.justBound = true
                        menu.keyDown = true
                        layoutMenu()
                        refreshWidgets()
                    end
                    return
                elseif targetKey ~= "menuKey" or not BLOCKED_KEYS[vk] then
                    settings[targetKey] = vk
                    settingsDirty = true
                    saveSettings()
                    menu.capturing = false
                    menu.captureMsg = nil
                    menu.captureKey = nil
                    menu.justBound = true
                    menu.keyDown = true
                    layoutMenu()
                    refreshWidgets()
                    return
                end
            end
        elseif ignore[vk] then
            ignore[vk] = nil
        end
    end
end

local function inside(mx, my, rx, ry, rw, rh)
    return mx >= rx and mx <= rx + rw and my >= ry and my <= ry + rh
end

local function menuFrame(mx, my, pressed, rightPressed)
    local clicked = pressed and not menu.wasPressed
    menu.wasPressed = pressed
    rightPressed = rightPressed and true or false
    local rightClicked = rightPressed and not menu.wasRightPressed
    menu.wasRightPressed = rightPressed

    if not menu.visible then
        return
    end

    local S = menu.S or 1
    menu.hoverTab = nil
    menu.hoverSub = nil
    menu.hoverRect = nil
    menu.hoverOwner = nil

    local bl = menu.bindList
    if bl.dragging then
        return
    end
    if bl.visible and clicked and inside(mx, my, bl.x, bl.y, bl.w, bl.h) then
        return
    end

    if menu.bindPop then
        if clicked then
            local pop = menu.bindPop
            local fb = menu.binds[pop.key]
            if not fb then
                menu.closeBindPop()
                applyVisibility()
                return
            end
            if menu.bpUI.keyHit and inside(mx, my, menu.bpUI.keyHit.x, menu.bpUI.keyHit.y, menu.bpUI.keyHit.w, menu.bpUI.keyHit.h) then
                startCapture(pop.key, true)
                return
            end
            if menu.bpUI.showHit and inside(mx, my, menu.bpUI.showHit.x, menu.bpUI.showHit.y, menu.bpUI.showHit.w, menu.bpUI.showHit.h) then
                fb.show = not (fb.show ~= false)
                menu.saveBinds()
                saveSettings()
                refreshWidgets()
                return
            end
            local hit = false
            for i = 1, 3 do
                local btn = menu.bpUI.typeBtns[i]
                if btn.tx and inside(mx, my, btn.tx, btn.ty, btn.tw, btn.th) then
                    if fb.type ~= menu.bpUI.typeValues[i] then
                        fb.type = menu.bpUI.typeValues[i]
                        fb.on = false
                        fb.down = false
                        fb.prev = true
                        menu.saveBinds()
                        saveSettings()
                        dirty = true
                    end
                    refreshWidgets()
                    hit = true
                    break
                end
            end
            if not hit and not inside(mx, my, menu.bpUI.x, menu.bpUI.y, menu.bpUI.w, menu.bpUI.h) then
                menu.closeBindPop()
                applyVisibility()
                return
            end
            return
        end
        if rightClicked then
            menu.closeBindPop()
            applyVisibility()
            refreshWidgets()
        end
        return
    end

    if menu.picker then
        local pk = menu.picker
        lootWin.hoverTarget = nil
        menu.raidCalc.hoverTarget = nil
        if clicked then
            if inside(mx, my, pk.x, pk.y, pk.w, pk.h) then
                local chs = { "r", "g", "b" }
                for i = 1, 3 do
                    local ch = chs[i]
                    local tr = pk.tracks[ch]
                    if tr and inside(mx, my, tr.x - 4, tr.y - 8, tr.w + 8, tr.h + 16) then
                        pk.drag = ch
                        updatePickerFromMouse(mx)
                        return
                    end
                end
                return
            else
                menu.picker = nil
                applyVisibility()
                return
            end
        end
        if pk.drag then
            if pressed then
                updatePickerFromMouse(mx)
            else
                pk.drag = nil
                settingsDirty = true
                dirty = true
            end
        end
        return
    end

    local rc = menu.raidCalc
    if rc.open then
        local win = rc.win
        if clicked then
            if win and inside(mx, my, win.x, win.y, win.w, win.h) then
                if rc.cx and inside(mx, my, rc.cx, rc.cy, rc.cw, rc.ch) then
                    rc.open = false
                    win.dragging = false
                    rc.resetHover()
                    applyVisibility()
                    refreshWidgets()
                    return
                end
                if inside(mx, my, win.x, win.y, win.w, math.max(26, math.floor(32 * S + 0.5))) then
                    win.dragging = true
                    win.dragDX = mx - win.x
                    win.dragDY = my - win.y
                    rc.resetHover()
                    return
                end
                if rc.resetHit and inside(mx, my, rc.resetHit.x, rc.resetHit.y, rc.resetHit.w, rc.resetHit.h) then
                    for i = 1, #rc.buildings do
                        rc.counts[i] = 0
                    end
                    rc.recalc()
                    rc.hoverTarget = { x = rc.resetHit.x + 2, y = rc.resetHit.y, w = rc.resetHit.w - 4, h = rc.resetHit.h }
                    refreshWidgets()
                    return
                end
                for i = 1, #rc.rows do
                    local r = rc.rows[i]
                    if r.plusHit and inside(mx, my, r.plusHit.x, r.plusHit.y, r.plusHit.w, r.plusHit.h) then
                        local c = (rc.counts[i] or 0) + 1
                        if c > 999 then
                            c = 999
                        end
                        rc.counts[i] = c
                        rc.recalc()
                        rc.hoverTarget = { x = r.rx - 2, y = r.ry - 1, w = r.rw + 4, h = r.rh + 2 }
                        refreshWidgets()
                        return
                    end
                    if r.minusHit and inside(mx, my, r.minusHit.x, r.minusHit.y, r.minusHit.w, r.minusHit.h) then
                        local c = (rc.counts[i] or 0) - 1
                        if c < 0 then
                            c = 0
                        end
                        rc.counts[i] = c
                        rc.recalc()
                        rc.hoverTarget = { x = r.rx - 2, y = r.ry - 1, w = r.rw + 4, h = r.rh + 2 }
                        refreshWidgets()
                        return
                    end
                end
                return
            else
                rc.open = false
                if win then
                    win.dragging = false
                end
                rc.resetHover()
                applyVisibility()
                refreshWidgets()
                return
            end
        end
        if win and win.dragging then
            rc.hoverTarget = nil
            if pressed then
                local nx = mx - win.dragDX
                local ny = my - win.dragDY
                local vw, vh = viewX, viewY
                if nx > vw - 4 - win.w then
                    nx = vw - 4 - win.w
                end
                if nx < 4 then
                    nx = 4
                end
                if ny > vh - 4 - win.h then
                    ny = vh - 4 - win.h
                end
                if ny < 4 then
                    ny = 4
                end
                if nx ~= win.x or ny ~= win.y then
                    win.x = nx
                    win.y = ny
                    rc.layout()
                end
            else
                win.dragging = false
            end
        end
        local target = nil
        if win and not win.dragging then
            if rc.cx and inside(mx, my, rc.cx - 2, rc.cy - 2, rc.cw + 4, rc.ch + 4) then
                target = { x = rc.cx - 2, y = rc.cy - 2, w = rc.cw + 4, h = rc.ch + 4 }
            elseif rc.resetHit and inside(mx, my, rc.resetHit.x, rc.resetHit.y, rc.resetHit.w, rc.resetHit.h) then
                target = { x = rc.resetHit.x + 2, y = rc.resetHit.y, w = rc.resetHit.w - 4, h = rc.resetHit.h }
            else
                for i = 1, #rc.rows do
                    local r = rc.rows[i]
                    if inside(mx, my, r.rx, r.ry, r.rw, r.rh) then
                        target = { x = r.rx - 2, y = r.ry - 1, w = r.rw + 4, h = r.rh + 2 }
                        break
                    end
                end
            end
        end
        rc.hoverTarget = target
        return
    end

    if loot.open then
        local win = loot.win
        if clicked then
            if win and inside(mx, my, win.x, win.y, win.w, win.h) then
                if lootWin.cx and inside(mx, my, lootWin.cx, lootWin.cy, lootWin.cw, lootWin.ch) then
                    loot.open = false
                    win.dragging = false
                    lootWin.resetHover()
                    applyVisibility()
                    refreshWidgets()
                    return
                end
                if inside(mx, my, win.x, win.y, win.w, math.max(26, math.floor(32 * S + 0.5))) then
                    win.dragging = true
                    win.dragDX = mx - win.x
                    win.dragDY = my - win.y
                    lootWin.hoverTarget = nil
                    return
                end
                for i = 1, #lootWin.rows do
                    local r = lootWin.rows[i]
                    local nm = r.nm
                    if nm and inside(mx, my, r.rx, r.ry, r.rw, r.rh) then
                        if r.swx and inside(mx, my, r.swx, r.swy, r.sww, r.swh) then
                            openPicker({
                                label = LOOT_DISPLAY[nm] or nm,
                                x = r.rx + math.floor(4 * S + 0.5),
                                y = r.ry,
                                h = r.rh,
                                w = r.rw,
                                downY = r.ry + r.rh,
                                upY = r.ry,
                                getColor = function()
                                    local c = loot.colorFor(nm)
                                    local function to255(v)
                                        v = tonumber(v) or 1
                                        if v <= 1 then
                                            v = v * 255
                                        end
                                        if v < 0 then
                                            v = 0
                                        elseif v > 255 then
                                            v = 255
                                        end
                                        return math.floor(v + 0.5)
                                    end
                                    return to255(c.R), to255(c.G), to255(c.B)
                                end,
                                setColor = function(hex)
                                    loot.colors[nm] = hex
                                    loot.saveState()
                                    dirty = true
                                end,
                            })
                        else
                            if loot.hidden[nm] then
                                loot.hidden[nm] = nil
                            else
                                loot.hidden[nm] = true
                            end
                            loot.saveState()
                            dirty = true
                            refreshWidgets()
                        end
                        return
                    end
                end
                return
            else
                loot.open = false
                if win then
                    win.dragging = false
                end
                lootWin.resetHover()
                applyVisibility()
                refreshWidgets()
                return
            end
        end
        if win and win.dragging then
            lootWin.hoverTarget = nil
            if pressed then
                local nx = mx - win.dragDX
                local ny = my - win.dragDY
                local vw, vh = viewX, viewY
                if nx > vw - 4 - win.w then
                    nx = vw - 4 - win.w
                end
                if nx < 4 then
                    nx = 4
                end
                if ny > vh - 4 - win.h then
                    ny = vh - 4 - win.h
                end
                if ny < 4 then
                    ny = 4
                end
                if nx ~= win.x or ny ~= win.y then
                    win.x = nx
                    win.y = ny
                    layoutLootWin()
                end
            else
                win.dragging = false
            end
        end
        local target = nil
        if win and not win.dragging then
            for i = 1, #lootWin.rows do
                local r = lootWin.rows[i]
                if r.nm and inside(mx, my, r.rx, r.ry, r.rw, r.rh) then
                    target = { x = r.rx - 2, y = r.ry - 1, w = r.rw + 4, h = r.rh + 2 }
                    break
                end
            end
        end
        lootWin.hoverTarget = target
        return
    end

    if menu.openPopup then
        local hp = popup.bg.Position
        local hs = popup.bg.Size
        popup.hoverTarget = nil
        if inside(mx, my, hp.X, hp.Y, hs.X, hs.Y) then
            local hoverRows = math.min(POPUP_ROWS, #menu.openPopup.options - (menu.popupPage - 1) * POPUP_ROWS)
            for i = 1, hoverRows do
                local row = popup.options[i]
                if row.index and inside(mx, my, row.ax, row.ay, row.aw, row.ah) then
                    popup.hoverTarget = { x = row.ax + 4, y = row.ay + 1, w = row.aw - 8, h = row.ah - 2 }
                    menu.hoverOwner = row
                    break
                end
            end
        end
        if clicked then
            local px = popup.bg.Position.X
            local py = popup.bg.Position.Y
            local pw = popup.bg.Size.X
            local ph = popup.bg.Size.Y
            if inside(mx, my, px, py, pw, ph) then
                local w = menu.openPopup
                local pages = math.max(1, math.ceil(#w.options / POPUP_ROWS))
                local rowsOnPage = math.min(POPUP_ROWS, #w.options - (menu.popupPage - 1) * POPUP_ROWS)
                local handled = false
                for i = 1, rowsOnPage do
                    local row = popup.options[i]
                    if inside(mx, my, row.ax, row.ay, row.aw, row.ah) then
                        local option = w.options[row.index]
                        if row.colorSetting and row.cbx and inside(mx, my, row.cbx, row.cby, row.cbw, row.cbh) then
                            openPicker({
                                key = row.colorSetting,
                                label = tostring(option),
                                x = row.ax,
                                y = row.ay,
                                h = row.ah,
                                w = row.aw,
                                downY = row.ay + row.ah,
                                upY = row.ay,
                            })
                            return
                        end
                        if w.choice then
                            applyChoice(w, option)
                            return
                        end
                        w.selected[option] = not w.selected[option]
                        syncMulti(w)
                        handled = true
                        break
                    end
                end
                if not handled and pages > 1 then
                    local navW = math.max(16, math.floor(18 * S + 0.5))
                    local navH = math.max(16, math.floor(20 * S + 0.5))
                    if inside(mx, my, popup.prev.Position.X, popup.prev.Position.Y, navW, navH) then
                        menu.popupPage = menu.popupPage - 1
                        handled = true
                    elseif inside(mx, my, popup.next.Position.X, popup.next.Position.Y, navW, navH) then
                        menu.popupPage = menu.popupPage + 1
                        handled = true
                    end
                end
                if handled then
                    layoutPopup()
                    refreshWidgets()
                else
                    menu.openPopup = nil
                    popup.resetHover()
                    applyVisibility()
                end
            else
                menu.openPopup = nil
                popup.resetHover()
                applyVisibility()
            end
        end
        return
    end

    if rightClicked then
        local rtab = uiTabs[menu.tab]
        for i = 1, #rtab.items do
            local item = rtab.items[i]
            if item.kind == "toggle" and item.h ~= 0 and not item.hidden and menu.binds[item.key] and inside(mx, my, item.x, item.y, item.w, item.rowH or item.h) then
                menu.openBindPop(item)
                return
            end
        end
    end

    if menu.dragging then
        if pressed then
            local nx = mx - menu.dragDX
            local ny = my - menu.dragDY
            if nx ~= menu.x or ny ~= menu.y then
                menu.x = nx
                menu.y = ny
                layoutMenu()
            end
        else
            menu.dragging = false
        end
    elseif clicked then
        if inside(mx, my, menu.x, menu.y, menu.w, BASE_TITLE_H * S) then
            menu.dragging = true
            menu.dragDX = mx - menu.x
            menu.dragDY = my - menu.y
            return
        end

        for i = 1, #uiTabs do
            local tab = uiTabs[i]
            if inside(mx, my, tab.x, tab.y, tab.w, tab.h) then
                if menu.tab ~= i then
                    menu.tab = i
                    menu.openPopup = nil
                    menu.bindPop = nil
                    menu.picker = nil
                    menu.expanded = nil
                    applyVisibility()
                    layoutMenu()
                    refreshWidgets()
                end
                return
            end
        end

        local tab = uiTabs[menu.tab]
        if tab.subs then
            for si = 1, #tab.subs do
                local sub = tab.subs[si]
                if inside(mx, my, sub.x, sub.y, sub.w, sub.h) then
                    if tab.subIdx ~= si then
                        tab.subIdx = si
                        tab.items = tab.subs[si].items
                        menu.openPopup = nil
                        menu.bindPop = nil
                        menu.picker = nil
                        menu.expanded = nil
                        applyVisibility()
                        layoutMenu()
                        refreshWidgets()
                    end
                    return
                end
            end
        end

        local tab = uiTabs[menu.tab]
        for i = 1, #tab.items do
            local item = tab.items[i]
            if item.kind ~= "section" and item.h ~= 0 then
                if item.options and item.kind == "toggle" and item.gearX and inside(mx, my, item.gearX, item.gearY, item.gearW, item.gearH) then
                    if menu.expanded == item then
                        menu.expanded = nil
                    else
                        menu.expanded = item
                    end
                    applyVisibility()
                    layoutMenu()
                    refreshWidgets()
                    return
                end
                if item.kind == "toggle" and item.colorKey and item.cbx and inside(mx, my, item.cbx, item.cby, item.cbw, item.cbh) then
                    openPicker({
                        key = item.colorKey,
                        label = item.label,
                        x = item.x,
                        y = item.y,
                        h = item.h,
                        w = item.w,
                        downY = item.y + item.h,
                        upY = item.y,
                    })
                    return
                end
                if menu.expanded == item and item.options then
                    for oi = 1, #item.options do
                        local opt = item.options[oi]
                        if opt.colorKey and opt.cbx and inside(mx, my, opt.cbx, opt.cby, opt.cbw, opt.cbh) then
                            openPicker({
                                key = opt.colorKey,
                                label = opt.label,
                                x = item.x,
                                y = item.y,
                                h = item.h,
                                w = item.w,
                                downY = item.y + item.h,
                                upY = item.y,
                            })
                            return
                        end
                        if opt.hx and inside(mx, my, opt.hx, opt.hy, opt.hw, opt.hh) then
                            if opt.kind == "slider" then
                                menu.activeSlider = opt
                                setSliderFromMouse(opt, mx)
                            else
                                settings[opt.key] = not settings[opt.key]
                                settingsDirty = true
                                updateESP()
                            end
                            return
                        end
                    end
                end
                local hitH = item.kind == "slider" and item.h or item.rowH
                if item.h ~= 0 and inside(mx, my, item.x, item.y, item.w, hitH) then
                    if item.kind == "toggle" then
                        activateToggle(item)
                    elseif item.kind == "multi" then
                        openPopup(item)
                    elseif item.kind == "choice" then
                        openChoice(item)
                    elseif item.kind == "keybind" then
                        startCapture(item.key or "menuKey")
                    elseif item.kind == "openpick" then
                        openPicker(item)
                    elseif item.kind == "playerrow" then
                        openTagChoice(item)
                    elseif item.kind == "button" then
                        if item.action == "loot" then
                            loot.open = true
                            menu.raidCalc.open = false
                            menu.raidCalc.resetHover()
                            menu.openPopup = nil
                            menu.picker = nil
                            menu.expanded = nil
                            applyVisibility()
                            layoutLootWin()
                            refreshWidgets()
                        elseif item.action == "raidcalc" then
                            menu.raidCalc.open = true
                            loot.open = false
                            lootWin.resetHover()
                            menu.openPopup = nil
                            menu.picker = nil
                            menu.expanded = nil
                            applyVisibility()
                            menu.raidCalc.layout()
                            refreshWidgets()
                        end
                    elseif item.kind == "pager" then
                        collectPlayerListRoster(true)
                        if plist.pages > 1 then
                            plist.page = plist.page % plist.pages + 1
                            refreshWidgets()
                        end
                    elseif item.kind == "slider" then
                        menu.activeSlider = item
                        setSliderFromMouse(item, mx)
                    end
                    return
                end
            end
        end
    end

    if not menu.dragging then
        for i = 1, #uiTabs do
            local tab = uiTabs[i]
            if inside(mx, my, tab.x, tab.y, tab.w, tab.h) then
                menu.hoverTab = i
                break
            end
        end
        local atab = uiTabs[menu.tab]
        if atab.subs then
            for si = 1, #atab.subs do
                local sub = atab.subs[si]
                if inside(mx, my, sub.x, sub.y, sub.w, sub.h) then
                    menu.hoverSub = si
                    break
                end
            end
        end
    end

    if menu.activeSlider then
        if pressed then
            setSliderFromMouse(menu.activeSlider, mx)
        else
            menu.activeSlider = nil
        end
    end

    local hoverItem = nil
    local tab = uiTabs[menu.tab]
    for i = 1, #tab.items do
        local item = tab.items[i]
        local hoverH = item.kind == "slider" and item.h or (item.rowH or item.h)
        if item.kind ~= "section" and item.h ~= 0 and inside(mx, my, item.x, item.y - 1, item.w, hoverH + 2) then
            hoverItem = item
            break
        end
    end
    if menu.activeSlider then
        hoverItem = menu.activeSlider
    end
    menu.hoverItem = hoverItem

    if hoverItem then
        local hrH = hoverItem.kind == "slider" and hoverItem.h or (hoverItem.rowH or hoverItem.h)
        menu.hoverRect = { x = hoverItem.x - 6, y = hoverItem.y - 1, w = hoverItem.w + 12, h = hrH + 2 }
        menu.hoverOwner = hoverItem
    elseif menu.expanded and menu.expanded.options then
        local expandedHere = false
        for i = 1, #tab.items do
            if tab.items[i] == menu.expanded then
                expandedHere = true
                break
            end
        end
        if expandedHere then
            for oi = 1, #menu.expanded.options do
                local opt = menu.expanded.options[oi]
                if opt.hx and opt.hy and inside(mx, my, opt.hx, opt.hy, opt.hw, opt.hh) then
                    menu.hoverRect = { x = opt.hx + 2, y = opt.hy + 2, w = opt.hw - 4, h = opt.hh - 4 }
                    menu.hoverOwner = opt
                    break
                end
            end
        end
    end
end

refreshCamera()
applyVisibility()
layoutMenu()
refreshWidgets()

local lastInputAt = 0
local lastMenuAt = 0
local lastCaptureAt = 0
local TOGGLE_INTERVAL = 1 / 30
local MENU_INTERVAL = 1 / 120
local lastSave = 0

local function refreshPlayerPos(now)
    if now - lastPlayerPosAt < 0.1 then
        return
    end
    lastPlayerPosAt = now
    local pos = nil
    if player then
        local char = player.Character
        if char then
            local hrp = char:FindFirstChild("HumanoidRootPart")
            if hrp then
                local p = hrp.Position
                if sanePos(p) then
                    pos = p
                end
            end
        end
    end
    cachedPlayerPos = pos
end

local function closeMenu()
    menu.visible = false
    menu.keyUpSince = nil
    menu.dragging = false
    menu.activeSlider = nil
    menu.openPopup = nil
    menu.bindPop = nil
    menu.picker = nil
    menu.resetHover()
    popup.resetHover()
    lootWin.resetHover()
    menu.raidCalc.resetHover()
    applyVisibility()
    layoutMenu()
    refreshWidgets()
end

local function openMenu()
    menu.visible = true
    menu.keyUpSince = nil
    menu.dragging = false
    menu.activeSlider = nil
    menu.resetHover()
    menu.raidCalc.resetHover()
    menu.animAt = nil
    layoutMenu()
    applyVisibility()
    refreshWidgets()
end

;(function()
    local fovRects = {}
    local fovCount = 144
    for i = 1, fovCount do
        local r = drect(COL.accent, 70)
        r.Visible = false
        r.Transparency = 0.6
        fovRects[i] = r
    end
    local aim = {}
    menu.aim = aim

    local function hideFov()
        for i = 1, fovCount do
            if fovRects[i].Visible then
                fovRects[i].Visible = false
            end
        end
    end

    local function drawFov()
        local radius = tonumber(settings.aimFov) or 120
        if radius < 20 then
            radius = 20
        end
        local cx, cy = viewX * 0.5, viewY * 0.5
        local spacing = 2 * math.pi * radius / fovCount
        local dot = math.max(2, math.min(8, math.floor(spacing * 0.8 + 0.5)))
        local halfDot = dot * 0.5
        for i = 1, fovCount do
            local ang = (i - 1) / fovCount * math.pi * 2
            local r = fovRects[i]
            r.Position = Vector2.new(math.floor(cx + math.cos(ang) * radius - halfDot + 0.5), math.floor(cy + math.sin(ang) * radius - halfDot + 0.5))
            r.Size = Vector2.new(dot, dot)
            r.Color = COL.accent
            r.Visible = true
        end
    end

    local function findTarget()
        if not charactersFolder or not charactersFolder.Parent then
            return nil
        end
        local okKids, kids = pcall(function()
            return charactersFolder:GetChildren()
        end)
        if not okKids or type(kids) ~= "table" then
            return nil
        end
        local myChar = player and player.Character
        local fov = tonumber(settings.aimFov) or 120
        local maxDist = tonumber(settings.aimDistance) or 600
        local maxDistSq = maxDist * maxDist
        local cx, cy = viewX * 0.5, viewY * 0.5
        local best, bestScore, bestHigh = nil, nil, false
        for i = 1, #kids do
            local model = kids[i]
            if model ~= myChar then
                local label = characterLabel(model)
                local tag = getPlayerTag(label)
                if tag ~= "whitelist" then
                    local okCheck, alive, part, vel = pcall(function()
                        local hum = model:FindFirstChildOfClass("Humanoid") or model:FindFirstChild("Humanoid")
                        if not hum or hum.Health <= 0 then
                            return false, nil
                        end
                        local p = model:FindFirstChild("UpperTorso") or model:FindFirstChild("Torso") or model:FindFirstChild("HumanoidRootPart")
                        if not p or not p.Parent then
                            return false, nil
                        end
                        local v = nil
                        local okV, av = pcall(function()
                            return p.AssemblyLinearVelocity
                        end)
                        if okV and av and av.X then
                            v = av
                        end
                        return true, p, v
                    end)
                    if okCheck and alive and part then
                        local pos = part.Position
                        if sanePos(pos) then
                            local dx3, dy3, dz3 = pos.X - camX, pos.Y - camY, pos.Z - camZ
                            if dx3 * dx3 + dy3 * dy3 + dz3 * dz3 <= maxDistSq then
                                local ax, ay, az = pos.X, pos.Y, pos.Z
                                local pred = tonumber(settings.aimPredict) or 0
                                if pred > 0 and vel then
                                    local lead = pred * 0.004
                                    ax = ax + vel.X * lead
                                    ay = ay + vel.Y * lead
                                    az = az + vel.Z * lead
                                end
                                local sx, sy, ok = projectPoint(ax, ay, az)
                                if ok and sx and sy then
                                    local dx = sx - cx
                                    local dy = sy - cy
                                    local d2 = dx * dx + dy * dy
                                    if d2 <= fov * fov then
                                        local high = tag == "high"
                                        local better = false
                                        if not best then
                                            better = true
                                        elseif high and not bestHigh then
                                            better = true
                                        elseif high == bestHigh and d2 < bestScore then
                                            better = true
                                        end
                                        if better then
                                            bestScore = d2
                                            bestHigh = high
                                            best = { pos = pos, dx = dx, dy = dy }
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
        return best
    end

    aim.step = function(now)
        local active = STATE.bindActive("aimEnabled")
        if not active or menu.visible or menu.capturing or not isrbxactive() then
            hideFov()
            aim.lastAt = now
            return
        end
        if not refreshCamera() then
            hideFov()
            aim.lastAt = now
            return
        end
        if settings.aimFovShow == true then
            drawFov()
        else
            hideFov()
        end
        local target = findTarget()
        if not target then
            aim.lastAt = now
            return
        end
        local last = aim.lastAt or now
        aim.lastAt = now
        local dt = now - last
        if dt < 0 or dt > 0.1 then
            dt = 1 / 60
        end
        local smooth = tonumber(settings.aimSmooth) or 15
        if smooth < 1 then
            smooth = 1
        end
        local base = 1 / (smooth ^ 0.55)
        local alpha = 1 - (1 - base) ^ (dt * 60)
        if alpha > 1 then
            alpha = 1
        elseif alpha < 0 then
            alpha = 0
        end
        local okM, mover = pcall(function()
            return mousemoverel
        end)
        if not okM or type(mover) ~= "function" then
            return
        end
        local mx = target.dx * alpha
        local my = target.dy * alpha
        if smooth <= 1 then
            if math.abs(target.dx) < 0.5 and math.abs(target.dy) < 0.5 then
                return
            end
            mx = target.dx
            my = target.dy
        elseif math.abs(mx) < 0.2 and math.abs(my) < 0.2 then
            return
        end
        pcall(mover, mx, my)
    end
end)()

local inputBlock = { active = false }

local function setInputBlock(on)
    on = on and true or false
    if inputBlock.active == on then
        return
    end
    inputBlock.active = on
    if type(setrobloxinput) ~= "function" then
        return
    end
    pcall(setrobloxinput, not on)
end

STATE.releaseInputBlock = function()
    setInputBlock(false)
end

STATE.conn = RunService.RenderStepped:Connect(function()
    if not STATE.alive then
        return
    end
    local now = tick()

    refreshPlayerPos(now)
    if menu.aim then
        menu.aim.step(now)
    end

    if now - lastInputAt >= TOGGLE_INTERVAL then
        lastInputAt = now
        local focused = isrbxactive() and true or false
        local menuDown = false
        if focused then
            menuDown = iskeypressed(settings.menuKey) and true or false
        end

        do
            local changed = false
            local capturing = menu.capturing
            for i = 1, #menu.bindItems do
                local key = menu.bindItems[i].key
                local b = menu.binds[key]
                if b then
                    local master = settings[key] == true
                    if b.type == "always" or not b.vk or b.vk == 0 then
                        if b.on then
                            b.on = false
                            changed = true
                        end
                        if b.down then
                            b.down = false
                            changed = true
                        end
                        b.prev = false
                    else
                        local down = focused and iskeypressed(b.vk) and true or false
                        if b.type == "hold" then
                            local nd = (focused and not capturing and master and down) and true or false
                            if b.down ~= nd then
                                b.down = nd
                                changed = true
                            end
                        elseif capturing then
                            if b.on and not master then
                                b.on = false
                                changed = true
                            end
                        elseif not master then
                            if b.on then
                                b.on = false
                                changed = true
                            end
                        elseif down and not b.prev then
                            b.on = not b.on
                            changed = true
                        end
                        b.prev = down
                    end
                end
            end
            if changed then
                dirty = true
            end
        end

        if not menu.visible and not menu.capturing then
            menu.wasRightPressed = focused and ismouse2pressed() and true or false
        end

        if menu.capturing then
            if focused and now - lastCaptureAt >= 0.03 then
                lastCaptureAt = now
                pollCapture(focused)
            end
            menu.resetHover()
            popup.resetHover()
            lootWin.resetHover()
            menu.raidCalc.resetHover()
        elseif menu.justBound then
            menu.justBound = false
            menu.keyDown = menuDown
            menu.keyUpSince = nil
        else
            if focused and menuDown then
                menu.keyUpSince = nil
                if not menu.keyDown then
                    menu.keyDown = true
                    if menu.visible then
                        closeMenu()
                    else
                        openMenu()
                    end
                end
            elseif menu.keyDown then
                if not menu.keyUpSince then
                    menu.keyUpSince = now
                end
                if now - menu.keyUpSince >= 0.08 then
                    menu.keyDown = false
                    menu.keyUpSince = nil
                end
            end
        end
    end

    local menuOpen = menu.visible or menu.capturing
    if menuOpen then
        if now - lastMenuAt >= MENU_INTERVAL then
            lastMenuAt = now
            local focused = isrbxactive() and true or false
            local mx, my = 0, 0
            if mouse then
                mx = mouse.X
                my = mouse.Y
            end
            local pressed = ismouse1pressed() and true or false
            local rightPressed = ismouse2pressed() and true or false
            if menu.capturing then
                menu.wasPressed = pressed
                menu.wasRightPressed = rightPressed
                menu.resetHover()
            else
                if menu.visible and focused then
                    menuFrame(mx, my, pressed, rightPressed)
                else
                    menu.wasPressed = pressed
                    menu.wasRightPressed = rightPressed
                    menu.resetHover()
                    popup.resetHover()
                    lootWin.resetHover()
                    menu.raidCalc.resetHover()
                end
            end
            if menu.visible or menu.capturing then
                refreshWidgets()
            end
            if plist.needsLayout and menu.visible and not menu.capturing then
                plist.needsLayout = false
                layoutMenu()
                refreshWidgets()
            end
            if settingsDirty and now - lastSave >= 0.4 then
                lastSave = now
                saveSettings()
            end
        end
    end

    do
        local bl = menu.bindList
        if mouse then
            local focusedNow = isrbxactive() and true or false
            local bmx, bmy = mouse.X, mouse.Y
            local bpress = focusedNow and ismouse1pressed() and true or false
            if menu.capturing then
                bl.dragging = false
            elseif bl.dragging then
                if bpress then
                    local nx = bmx - bl.dragDX
                    local ny = bmy - bl.dragDY
                    if nx > viewX - 4 - bl.w then
                        nx = viewX - 4 - bl.w
                    end
                    if nx < 4 then
                        nx = 4
                    end
                    if ny > viewY - 4 - bl.h then
                        ny = viewY - 4 - bl.h
                    end
                    if ny < 4 then
                        ny = 4
                    end
                    if nx ~= bl.x or ny ~= bl.y then
                        bl.x, bl.y = nx, ny
                        settings.bindListX = nx
                        settings.bindListY = ny
                        settingsDirty = true
                    end
                else
                    bl.dragging = false
                    if settingsDirty then
                        saveSettings()
                    end
                end
            elseif bl.visible and focusedNow and bpress and not bl.wasPressed and bl.titleH and inside(bmx, bmy, bl.x, bl.y, bl.w, bl.titleH) then
                bl.dragging = true
                bl.dragDX = bmx - bl.x
                bl.dragDY = bmy - bl.y
            end
            bl.wasPressed = bpress
        end
    end
    menu.updateBindList()

    renderScoreboard(now)

    if scanCo then
        stepScan()
        if dirty then
            scanCo = nil
            buildTargets = nil
            dirty = false
            lastScan = now
            charactersFolder = WORKSPACE:FindFirstChild("Characters")
            startScan()
            stepScan()
        end
    elseif dirty or now - lastScan >= RESCAN_INTERVAL then
        dirty = false
        lastScan = now
        charactersFolder = WORKSPACE:FindFirstChild("Characters")
        startScan()
        stepScan()
    end

    if now - lastRenderAt >= RENDER_INTERVAL then
        lastRenderAt = now
        renderESP()
        renderPlayers(now)
    end
    setInputBlock(settings.blockInput == true and menu.visible)
end)
