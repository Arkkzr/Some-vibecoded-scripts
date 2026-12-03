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
    enabled = false,
    maxDistance = 2000,
    resolveNames = true,
    showMilitaryCrate = false,
    showLoot = false,
    showResources = false,
    showSleepers = false,
    showSleepingBags = false,
    showAnimals = false,
    showSoldiers = false,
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
    resourceFilter = {},
    animalFilter = {},
}

local SAVE_FILE = "Catastrophia_saved_settings.txt"
local settingsDirty = false
local lastSave = 0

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
            elseif kind == "t" and type(current) == "table" then
                local list = {}
                for part in string.gmatch(raw, "[^,]+") do
                    list[#list + 1] = part
                end
                settings[key] = list
            end
        end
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

local CRUMB_FILE = "Catastrophia_crash_trail.txt"
local crumbs = {}
local lastCrumb = nil
local crumbSeq = 0

local function crumb(text)
    if text == lastCrumb then
        return
    end
    lastCrumb = text
    crumbSeq = crumbSeq + 1
    crumbs[#crumbs + 1] = string.format("%d %s", crumbSeq, text)
    if #crumbs > 120 then
        table.remove(crumbs, 1)
    end
end

local function flushCrumbs(extra)
    local out = {}
    for i = 1, #crumbs do
        out[i] = crumbs[i]
    end
    if extra then
        out[#out + 1] = extra
    end
    pcall(function()
        writefile(CRUMB_FILE, table.concat(out, "\n") .. "\n")
    end)
end

local function dnew(kind)
    local ok, obj = pcall(Drawing.new, kind)
    if not ok or not obj then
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

local MONSTER_COLORS = {
    ["Zombie"] = Color3.fromRGB(144, 238, 144),
    ["Ghost"] = Color3.fromRGB(200, 200, 200),
}

local RESOURCE_COLORS = {
    ["StoneOre"] = Color3.fromRGB(200, 200, 200),
    ["IronOre"] = Color3.fromRGB(200, 150, 50),
    ["SulfurOre"] = Color3.fromRGB(255, 255, 0),
    ["Barrel"] = Color3.fromRGB(255, 140, 0),
    ["Golden berry"] = Color3.fromRGB(255, 205, 40),
    ["Grass"] = Color3.fromRGB(34, 139, 34),
}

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
	["Stone wall"] = Color3.fromRGB(255, 131, 244),
	["Stone doorway"] = Color3.fromRGB(255, 131, 244),
	["Stone ceiling"] = Color3.fromRGB(255, 131, 244),
	["Stone window"] = Color3.fromRGB(255, 131, 244),
	["Foundation"] = Color3.fromRGB(255, 131, 244),
	["Wooden door"] = Color3.fromRGB(255, 131, 244),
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

local IGNORED_ITEMS = {
    ["Rock"] = true,
    ["Torch"] = true,
}

local espData = {}
local targets = {}
local buildTargets = nil
local scanPlayerPos = nil
local dirty = true
local lastScan = 0
local lastWarn = 0
local player = game.Players.LocalPlayer
local mouse = player and player:GetMouse()

local LABEL_Y_OFFSET = -12
local SOLDIER_Y_OFFSET = -12
local RESCAN_INTERVAL = 2
local RENDER_INTERVAL = 1 / 120
local lastRenderAt = 0
local frameCounter = 0
local doorCache = {}
local lastDoorScan = 0

local function instPosition(inst)
    return inst.Position
end

local function instChildren(inst)
    return inst:GetChildren()
end

local function instChild(parent, name)
    return parent:FindFirstChild(name)
end

local function instName(inst)
    return inst.Name
end

local function instPrimary(inst)
    return inst.PrimaryPart
end

local function instText(inst)
    return inst.Text
end

local function instValue(inst)
    return inst.Value
end

local function instCharacter(plr)
    return plr.Character
end

local function isPart(inst)
    if not inst then
        return false
    end
    local ok, pos = pcall(instPosition, inst)
    return ok and typeof(pos) == "Vector3"
end

local function childrenOf(inst)
    local ok, kids = pcall(instChildren, inst)
    if ok and kids then
        return kids
    end
    return {}
end

local function findFirst(parent, name)
    if not parent then
        return nil
    end
    local ok, child = pcall(instChild, parent, name)
    if ok then
        return child
    end
    return nil
end

local function nameOf(inst)
    local ok, name = pcall(instName, inst)
    if ok then
        return name
    end
    return nil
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
    local okPrimary, primary = pcall(instPrimary, model)
    if okPrimary and isPart(primary) then
        return primary
    end
    local kids = childrenOf(model)
    for i = 1, #kids do
        if isPart(kids[i]) then
            return kids[i]
        end
    end
    return nil
end

local function addTarget(part, text, color, dynamic, maxDist, yOffset)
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
    }
    if not entry.dynamic then
        local ok, pos = pcall(instPosition, part)
        entry.pos = ok and pos or nil
        if scanPlayerPos and entry.pos then
            local limit = maxDist or settings.maxDistance
            if limit and limit > 0 then
                local dx = scanPlayerPos.X - entry.pos.X
                local dy = scanPlayerPos.Y - entry.pos.Y
                local dz = scanPlayerPos.Z - entry.pos.Z
                local reach = limit + 100
                if dx * dx + dy * dy + dz * dz > reach * reach then
                    return
                end
            end
        end
    end
    list[#list + 1] = entry
end

local NAMES_FILE = "Catastrophia_names_cache.txt"
local nameCache = {}
local nameQueue = {}
local nameQueued = {}
local nameRetry = {}
local nameAttempts = {}
local nameDead = {}
local nameWrites = 0
local httpDelay = 1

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
            nameCache[id] = name
        end
    end
end

local function saveNameCache()
    local lines = {}
    for id, name in pairs(nameCache) do
        lines[#lines + 1] = id .. "=" .. name
    end
    table.sort(lines)
    pcall(function()
        writefile(NAMES_FILE, table.concat(lines, "\n") .. "\n")
    end)
end

local function requestName(id)
    if not settings.resolveNames then
        return
    end
    if nameCache[id] or nameQueued[id] or nameDead[id] or nameRetry[id] then
        return
    end
    if #nameQueue > 400 then
        return
    end
    nameQueued[id] = true
    nameQueue[#nameQueue + 1] = id
end

local function modelUserId(model)
    local raw = nameOf(model)
    if not raw then
        return nil
    end
    local id = string.match(raw, "^%s*(%d+)%s*$")
    if id then
        return id
    end
    id = string.match(raw, "(%d%d%d%d%d%d*)")
    if id then
        return id
    end
    return nil
end

local function playerLabel(model, fallback)
    local id = modelUserId(model)
    if not id then
        return fallback
    end
    local cached = nameCache[id]
    if cached then
        return cached
    end
    requestName(id)
    return fallback
end

loadNameCache()
saveNameCache()

task.spawn(function()
    while STATE.alive do
        local now = tick()
        for id, readyAt in pairs(nameRetry) do
            if now >= readyAt then
                nameRetry[id] = nil
                if not nameQueued[id] and not nameCache[id] and not nameDead[id] then
                    nameQueued[id] = true
                    nameQueue[#nameQueue + 1] = id
                end
            end
        end

        local id = table.remove(nameQueue, 1)
        if id then
            nameQueued[id] = nil
            local ok, body = pcall(function()
                return game:HttpGet("https://users.roblox.com/v1/users/" .. id)
            end)
            local name = nil
            if ok and type(body) == "string" then
                name = string.match(body, '"name":"([^"]+)"')
            end
            if name and #name > 0 and name ~= "null" then
                nameCache[id] = name
                nameAttempts[id] = nil
                nameWrites = nameWrites + 1
                httpDelay = 1
                if nameWrites >= 8 then
                    nameWrites = 0
                    saveNameCache()
                end
            else
                local attempts = (nameAttempts[id] or 0) + 1
                if attempts >= 4 then
                    nameAttempts[id] = nil
                    nameDead[id] = true
                else
                    nameAttempts[id] = attempts
                    nameRetry[id] = tick() + attempts * 15
                end
                if type(body) == "string" and (string.find(body, "429", 1, true) or string.find(body, "Too Many Requests", 1, true)) then
                    httpDelay = math.min(httpDelay + 1, 6)
                end
            end
            pcall(function()
                task.wait(httpDelay)
            end)
        else
            task.wait(0.5)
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

local function getResourceColor(resourceName)
    for key, color in pairs(RESOURCE_COLORS) do
        if string.find(resourceName, key) then
            return color
        end
    end
    return Color3.fromRGB(255, 255, 255)
end

local function matchesFilter(name, filters)
    if #filters == 0 then
        return true
    end
    for i = 1, #filters do
        if string.find(name, filters[i]) then
            return true
        end
    end
    return false
end

local function rebuildTargets()
    if not settings.enabled then
        targets = {}
        buildTargets = nil
        return
    end

    buildTargets = {}

    scanPlayerPos = nil
    if player then
        local okChar, char = pcall(instCharacter, player)
        if okChar and char then
            local hrp = findFirst(char, "HumanoidRootPart")
            if hrp then
                local okPos, pos = pcall(instPosition, hrp)
                if okPos then
                    scanPlayerPos = pos
                end
            end
        end
    end

    local ws = game.Workspace

    if settings.showMilitaryCrate then
        local folder = findFirst(ws, "Soldiers")
        if folder then
            local kids = childrenOf(folder)
            for i = 1, #kids do
                local child = kids[i]
                if nameOf(child) == "MilitaryCrate" and isPart(child) then
                    addTarget(child, "Military Crate", Color3.fromRGB(85, 107, 47), false)
                end
            end
        end
    end

    if settings.showLoot then
        local folder = findFirst(ws, "Loot")
        if folder then
            local kids = childrenOf(folder)
            for i = 1, #kids do
                local item = kids[i]
                local itemName = nameOf(item)
                if itemName and not IGNORED_ITEMS[itemName] then
                    local part = partFrom(item, "Handle")
                    if part then
                        addTarget(part, itemName, getItemColor(itemName), false)
                    end
                end
            end
        end
    end

    if settings.showResources then
        local folder = findFirst(ws, "Suroviny")
        if folder then
            local kids = childrenOf(folder)
            for i = 1, #kids do
                local obj = kids[i]
                if isPart(obj) then
                    local objName = nameOf(obj)
                    if objName and matchesFilter(objName, settings.resourceFilter) then
                        addTarget(obj, objName, getResourceColor(objName), false)
                    end
                else
                    local berry = findFirst(obj, "goldenberry")
                    if isPart(berry) and matchesFilter("Golden berry", settings.resourceFilter) then
                        addTarget(berry, "Golden berry", getResourceColor("Golden berry"), false)
                    end
                end
            end
        end
    end

    if settings.showSleepers then
        local folder = findFirst(ws, "Sleepers")
        if folder then
            local kids = childrenOf(folder)
            for i = 1, #kids do
                local part = partFrom(kids[i], "HumanoidRootPart")
                if part then
                    addTarget(part, playerLabel(kids[i], "Sleeper"), Color3.fromRGB(245, 222, 179), true)
                end
            end
        end
    end

    if settings.showSleepingBags then
        local folder = findFirst(ws, "SleepingBags")
        if folder then
            local kids = childrenOf(folder)
            for i = 1, #kids do
                local part = partFrom(kids[i], nil)
                if part then
                    addTarget(part, playerLabel(kids[i], "Sleeping bag"), Color3.fromRGB(0, 255, 0), false)
                end
            end
        end
    end

    if settings.showAnimals then
        local folder = findFirst(ws, "Animals")
        if folder then
            local kids = childrenOf(folder)
            for i = 1, #kids do
                local animal = kids[i]
                local animalType = getAnimalType(animal)
                if matchesFilter(animalType, settings.animalFilter) then
                    local part = partFrom(animal, "AnimalMesh")
                    if part then
                        addTarget(part, animalType, ANIMAL_COLORS[animalType] or Color3.fromRGB(255, 200, 100), true)
                    end
                end
            end
        end
    end

    if settings.showSoldiers then
        local root = findFirst(ws, "Soldiers")
        local folder = root and findFirst(root, "Soldiers")
        if not folder then
            folder = root
        end
        if folder then
            local kids = childrenOf(folder)
            for i = 1, #kids do
                local part = partFrom(kids[i], "HumanoidRootPart")
                if part then
                    addTarget(part, "Soldier", Color3.fromRGB(255, 0, 0), true, nil, SOLDIER_Y_OFFSET)
                end
            end
        end
    end

    if settings.showMonsters then
        local folder = findFirst(ws, "Monsters")
        if folder then
            local kids = childrenOf(folder)
            for i = 1, #kids do
                local monster = kids[i]
                local monsterName = nameOf(monster)
                local part = partFrom(monster, "HumanoidRootPart")
                if part and monsterName then
                    addTarget(part, monsterName, MONSTER_COLORS[monsterName] or Color3.fromRGB(255, 255, 255), true)
                end
            end
        end
    end

    if settings.showProtectionSigns then
        local folder = findFirst(ws, "ProtectingSigns")
        if folder then
            local kids = childrenOf(folder)
            for i = 1, #kids do
                local sign = kids[i]
                if isPart(sign) then
                    local names = {}
                    local gui = findFirst(sign, "SurfaceGui")
                    if gui then
                        for n = 1, 4 do
                            local label = findFirst(gui, "jmeno" .. n)
                            if label then
                                local okText, text = pcall(instText, label)
                                if okText and text and text ~= "" and not string.find(text, "Failed") and not string.find(text, "failed") and tonumber(text) == nil then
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

    if settings.showRaidLogger then
        local folder = findFirst(ws, "Items")
        if folder then
            local kids = childrenOf(folder)
            for i = 1, #kids do
                local child = kids[i]
                local childName = nameOf(child)
                if childName and string.find(childName, "RaidLogger") then
                    local part = partFrom(child, "Main1")
                    if part then
                        addTarget(part, "Raid Logger", Color3.fromRGB(220, 240, 255), false)
                    end
                end
            end
        end
    end

    if settings.showTripBomb then
        local folder = findFirst(ws, "Items")
        local tripBomb = folder and findFirst(folder, "TripBomb")
        if tripBomb then
            local part = nil
            if isPart(tripBomb) then
                part = tripBomb
            else
                part = partFrom(tripBomb, nil)
            end
            if part then
                addTarget(part, "Trip Bomb", Color3.fromRGB(200, 0, 0), false)
            end
        end
    end

    if settings.showDoors then
        if lastDoorScan == 0 or tick() - lastDoorScan > 10 then
            doorCache = {}
            local buildings = findFirst(ws, "Buildings")
            if buildings then
                local bKids = childrenOf(buildings)
                for i = 1, #bKids do
                    local cKids = childrenOf(bKids[i])
                    for j = 1, #cKids do
                        local child = cKids[j]
                        local childName = nameOf(child)
                        if childName == "Doorway" or childName == "StoneDoorway" then
                            local pKids = childrenOf(child)
                            for k = 1, #pKids do
                                local node = pKids[k]
                                if isPart(node) then
                                    local doorName = nameOf(node)
                                    if doorName == "Door" or doorName == "MetalDoor" then
                                        doorCache[#doorCache + 1] = { part = node, name = doorName }
                                    end
                                else
                                    local inner = childrenOf(node)
                                    for m = 1, #inner do
                                        local innerNode = inner[m]
                                        if isPart(innerNode) then
                                            local doorName = nameOf(innerNode)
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
            lastDoorScan = tick()
        end

        for i = 1, #doorCache do
            local door = doorCache[i]
            local hp = 0
            local hpValue = findFirst(door.part, "HP")
            if hpValue then
                local okHp, value = pcall(instValue, hpValue)
                if okHp and typeof(value) == "number" then
                    hp = value
                end
            end
            local text = door.name
            if settings.showDoorHP and hp > 0 then
                text = door.name .. "\nHP: " .. hp
            end
            addTarget(door.part, text, DOOR_COLORS[door.name] or Color3.fromRGB(255, 255, 255), false, settings.doorMaxDistance)
        end
    end

    if settings.showChestSmall or settings.showChestLarge or settings.showChestPrivate or settings.showChestStrong then
        local items = findFirst(ws, "Items")
        if items then
            local kids = childrenOf(items)
            for i = 1, #kids do
                local obj = kids[i]
                local objName = nameOf(obj)
                if objName and CHEST_COLORS[objName] then
                    local wanted = (settings.showChestSmall and objName == "ChestSmall")
                        or (settings.showChestLarge and objName == "ChestLarge")
                        or (settings.showChestPrivate and objName == "ChestPrivate")
                        or (settings.showChestStrong and objName == "ChestStrong")
                    if wanted then
                        local part = partFrom(obj, "ChestBody")
                        if part then
                            addTarget(part, objName, CHEST_COLORS[objName], false)
                        end
                    end
                end
            end
        end
    end

    targets = buildTargets
    buildTargets = nil
end

local MAX_LABELS = 120

local function getOrCreateLabel(index)
    if index > MAX_LABELS then
        return nil
    end
    return espData[index]
end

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

local function getPlayerPosition()
    if not player then
        return nil
    end
    local okChar, char = pcall(instCharacter, player)
    if not okChar or not char then
        return nil
    end
    local hrp = findFirst(char, "HumanoidRootPart")
    if not hrp then
        return nil
    end
    local okPos, pos = pcall(instPosition, hrp)
    if okPos then
        return pos
    end
    return nil
end

local function renderESP()
    frameCounter = frameCounter + 1
    local used = 0
    local playerPos = getPlayerPosition()
    local camera = game.Workspace.CurrentCamera
    local viewport = camera and camera.ViewportSize
    local vw = viewport and viewport.X or 1920
    local vh = viewport and viewport.Y or 1080

    for i = 1, #targets do
        local target = targets[i]
        local pos = target.pos
        if target.dynamic or not pos then
            local okPos, livePos = pcall(instPosition, target.part)
            if okPos then
                pos = livePos
            elseif target.dynamic then
                pos = nil
            end
        end

        if pos then
            local limit = target.maxDist or settings.maxDistance
            local show = true
            if playerPos and limit > 0 then
                local dx = playerPos.X - pos.X
                local dy = playerPos.Y - pos.Y
                local dz = playerPos.Z - pos.Z
                show = dx * dx + dy * dy + dz * dz <= limit * limit
            end

            if show then
                local screenPos, onScreen = WorldToScreen(pos)
                if onScreen then
                    used = used + 1
                    local data = getOrCreateLabel(used)
                    if data then
                        if data.text ~= target.text then
                            data.label.Text = target.text
                            data.text = target.text
                        end

                        local colorKey = target.colorKey
                        if data.colorKey ~= colorKey then
                            data.label.Color = target.color
                            data.colorKey = colorKey
                        end

                        local sx = math.floor(screenPos.X + 0.5)
                        local sy = math.floor(screenPos.Y + 0.5) + (target.yOffset or LABEL_Y_OFFSET)
                        if sx > -vw - 100 and sx < vw + 100 and sy > -vh - 100 and sy < vh + 100 then
                            if data.x ~= sx or data.y ~= sy then
                                data.label.Position = Vector2.new(sx, sy)
                                data.x = sx
                                data.y = sy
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

    for i = used + 1, #espData do
        local data = espData[i]
        if data.visible then
            data.label.Visible = false
            data.visible = false
        end
    end
end

local function clearESP()
    hideAll()
end

local function updateESP()
    dirty = true
end

local RunService = game:GetService("RunService")

local MENU_KEY = 0xA1
local MENU_W = 560
local MENU_H = 470
local TITLE_H = 34
local SIDEBAR_W = 132
local ROW_H = 22
local SLIDER_H = 30
local CHECK = 13
local POPUP_ROWS = 6

local COL = {
    title = Color3.fromRGB(13, 13, 15),
    sidebar = Color3.fromRGB(25, 25, 28),
    content = Color3.fromRGB(32, 32, 35),
    border = Color3.fromRGB(52, 52, 58),
    text = Color3.fromRGB(226, 226, 232),
    muted = Color3.fromRGB(150, 150, 158),
    accent = Color3.fromRGB(64, 124, 190),
    hover = Color3.fromRGB(48, 48, 54),
    track = Color3.fromRGB(46, 46, 51),
    panel = Color3.fromRGB(28, 28, 31),
}

local menu = {
    x = 80,
    y = 80,
    visible = true,
    tab = 1,
    dragging = false,
    dragDX = 0,
    dragDY = 0,
    openPopup = nil,
    popupPage = 1,
    activeSlider = nil,
    hoverItem = nil,
    wasPressed = false,
    wasMenuPressed = false,
}

local RESOURCE_OPTIONS = { "StoneOre", "IronOre", "SulfurOre", "Barrel", "Golden berry", "Grass" }
local ANIMAL_OPTIONS = { "Pig", "Wolf", "Bear", "Alligator", "Chicken" }

local uiTabs = {
    {
        name = "Visuals",
        items = {
            { kind = "toggle", label = "Master Enable", key = "enabled", master = true },
            { kind = "section", label = "Farm" },
            { kind = "toggle", label = "Military Crate", key = "showMilitaryCrate" },
            { kind = "toggle", label = "Loot", key = "showLoot" },
            { kind = "toggle", label = "Resources", key = "showResources" },
            { kind = "multi", label = "Resource Types", key = "resourceFilter", options = RESOURCE_OPTIONS },
            { kind = "section", label = "Mobs" },
            { kind = "toggle", label = "Soldiers", key = "showSoldiers" },
            { kind = "toggle", label = "Animals", key = "showAnimals" },
            { kind = "multi", label = "Animal Types", key = "animalFilter", options = ANIMAL_OPTIONS },
            { kind = "toggle", label = "Monsters", key = "showMonsters" },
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
            { kind = "toggle", label = "Doors (Laggy)", key = "showDoors" },
            { kind = "toggle", label = "Show Door HP", key = "showDoorHP" },
            { kind = "slider", label = "Door Max Distance", key = "doorMaxDistance", min = 100, max = 3000, step = 50, decimals = 0 },
            { kind = "toggle", label = "Protection Signs", key = "showProtectionSigns" },
            { kind = "toggle", label = "Raid Logger", key = "showRaidLogger" },
            { kind = "toggle", label = "Trip Bomb", key = "showTripBomb" },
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
        },
    },
}

local function dtext(text, size, color, bold, z)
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
    t.ZIndex = z or 20
    return t
end

local function drect(color, z)
    local s = dnew("Square")
    if not s then
        return nil
    end
    s.Filled = true
    s.Color = color
    s.Outline = false
    s.Visible = false
    s.ZIndex = z or 12
    return s
end

local chrome = {}
chrome.bg = drect(COL.content, 10)
chrome.titleBar = drect(COL.title, 11)
chrome.sidebar = drect(COL.sidebar, 11)
chrome.divider = drect(COL.border, 12)
chrome.titleText = dtext("Catastrophia", 15, COL.text, true)
chrome.hint = dtext("R-SHIFT", 11, COL.muted, false)

local hoverRect = drect(COL.hover, 15)
hoverRect.Transparency = 0.25

for i = 1, #uiTabs do
    local tab = uiTabs[i]
    tab.bg = drect(COL.sidebar, 12)
    tab.text = dtext(tab.name, 13, COL.muted, false)
end

for ti = 1, #uiTabs do
    local tab = uiTabs[ti]
    for ii = 1, #tab.items do
        local item = tab.items[ii]
        if item.kind == "section" then
            item.text = dtext(item.label, 12, COL.muted, true)
        elseif item.kind == "toggle" then
            item.box = drect(COL.track, 16)
            item.text = dtext(item.label, 13, COL.text, false)
        elseif item.kind == "slider" then
            item.text = dtext(item.label, 13, COL.text, false)
            item.valueText = dtext("", 12, COL.muted, false)
            item.track = drect(COL.track, 16)
            item.fill = drect(COL.accent, 17)
        elseif item.kind == "multi" then
            item.text = dtext(item.label, 13, COL.text, false)
            item.valueText = dtext("", 12, COL.muted, false)
            item.arrow = dtext("v", 12, COL.muted, false)
            item.selected = {}
            local current = settings[item.key]
            local hasCurrent = current ~= nil and #current > 0
            for oi = 1, #item.options do
                item.selected[item.options[oi]] = not hasCurrent
            end
            if hasCurrent then
                for oi = 1, #current do
                    item.selected[current[oi]] = true
                end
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

    for i = 1, #uiTabs do
        local tab = uiTabs[i]
        tab.bg.Visible = v
        tab.text.Visible = v
        local active = i == menu.tab
        for ii = 1, #tab.items do
            local item = tab.items[ii]
            local show = v and active
            item.visible = show
            if item.kind == "section" then
                item.text.Visible = show
            elseif item.kind == "toggle" then
                item.box.Visible = show
                item.text.Visible = show
            elseif item.kind == "slider" then
                item.text.Visible = show
                item.valueText.Visible = show
                item.track.Visible = show
                item.fill.Visible = show
            elseif item.kind == "multi" then
                item.text.Visible = show
                item.valueText.Visible = show
                item.arrow.Visible = show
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
        popup.options[i].box.Visible = showRow
        popup.options[i].text.Visible = showRow
    end
    local many = pv and #menu.openPopup.options > POPUP_ROWS
    popup.prev.Visible = many
    popup.next.Visible = many
    popup.page.Visible = many
end

local function layoutPopup()
    local w = menu.openPopup
    if not w then
        return
    end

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

    local px = w.x
    local pw = w.w
    local ph = 26 + rowsOnPage * 22 + 24
    local py = w.y + w.h + 2
    if py + ph > menu.y + MENU_H then
        py = w.y - ph - 2
    end

    popup.bg.Position = Vector2.new(px, py)
    popup.bg.Size = Vector2.new(pw, ph)
    popup.title.Text = w.label
    popup.title.Position = Vector2.new(px + 10, py + 6)

    for i = 1, POPUP_ROWS do
        local row = popup.options[i]
        if i <= rowsOnPage then
            local index = (menu.popupPage - 1) * POPUP_ROWS + i
            local option = w.options[index]
            row.index = index
            row.text.Text = option or ""
            row.box.Position = Vector2.new(px + 10, py + 26 + (i - 1) * 22 + 3)
            row.box.Size = Vector2.new(12, 12)
            row.box.Color = w.selected[option] and COL.accent or COL.track
            row.text.Position = Vector2.new(px + 28, py + 26 + (i - 1) * 22 + 1)
            row.ax = px
            row.ay = py + 26 + (i - 1) * 22
            row.aw = pw
            row.ah = 22
            row.text.Visible = menu.visible
            row.box.Visible = menu.visible
        else
            row.index = nil
            row.text.Visible = false
            row.box.Visible = false
        end
    end

    popup.prev.Position = Vector2.new(px + 10, py + ph - 19)
    popup.next.Position = Vector2.new(px + pw - 24, py + ph - 19)
    popup.page.Text = menu.popupPage .. "/" .. pages
    popup.page.Position = Vector2.new(px + pw / 2 - 12, py + ph - 19)
end

local function layoutMenu()
    local x = menu.x
    local y = menu.y

    chrome.bg.Position = Vector2.new(x, y)
    chrome.bg.Size = Vector2.new(MENU_W, MENU_H)
    chrome.titleBar.Position = Vector2.new(x, y)
    chrome.titleBar.Size = Vector2.new(MENU_W, TITLE_H)
    chrome.sidebar.Position = Vector2.new(x, y + TITLE_H)
    chrome.sidebar.Size = Vector2.new(SIDEBAR_W, MENU_H - TITLE_H)
    chrome.divider.Position = Vector2.new(x + SIDEBAR_W, y + TITLE_H)
    chrome.divider.Size = Vector2.new(1, MENU_H - TITLE_H)
    chrome.titleText.Position = Vector2.new(x + 14, y + 9)
    chrome.hint.Position = Vector2.new(x + MENU_W - 62, y + 11)

    for i = 1, #uiTabs do
        local tab = uiTabs[i]
        tab.x = x + 8
        tab.y = y + TITLE_H + 10 + (i - 1) * 28
        tab.w = SIDEBAR_W - 16
        tab.h = 24
        tab.bg.Position = Vector2.new(tab.x, tab.y)
        tab.bg.Size = Vector2.new(tab.w, tab.h)
        tab.text.Position = Vector2.new(tab.x + 12, tab.y + 5)
    end

    local active = uiTabs[menu.tab]
    local cx = x + SIDEBAR_W + 14
    local cw = MENU_W - SIDEBAR_W - 28
    local cy = y + TITLE_H + 10

    for i = 1, #active.items do
        local item = active.items[i]
        item.x = cx
        item.y = cy
        item.w = cw
        if item.kind == "slider" then
            item.h = SLIDER_H
        else
            item.h = ROW_H
        end

        if item.kind == "section" then
            item.text.Position = Vector2.new(cx, cy + 4)
        elseif item.kind == "toggle" then
            item.box.Position = Vector2.new(cx, cy + 5)
            item.box.Size = Vector2.new(CHECK, CHECK)
            item.text.Position = Vector2.new(cx + CHECK + 10, cy + 4)
        elseif item.kind == "slider" then
            item.text.Position = Vector2.new(cx, cy + 3)
            item.valueText.Position = Vector2.new(cx + cw - 70, cy + 3)
            item.track.Position = Vector2.new(cx, cy + 21)
            item.track.Size = Vector2.new(cw, 4)
            item.fill.Position = Vector2.new(cx, cy + 21)
        elseif item.kind == "multi" then
            item.text.Position = Vector2.new(cx, cy + 4)
            item.valueText.Position = Vector2.new(cx + cw - 120, cy + 4)
            item.arrow.Position = Vector2.new(cx + cw - 14, cy + 4)
        end

        cy = cy + item.h
    end

    layoutPopup()
end

local function refreshWidgets()
    for i = 1, #uiTabs do
        local tab = uiTabs[i]
        local active = i == menu.tab
        if tab.active ~= active then
            tab.active = active
            tab.bg.Color = active and COL.hover or COL.sidebar
            tab.text.Color = active and COL.text or COL.muted
            tab.text.Font = active and Drawing.Fonts.SystemBold or Drawing.Fonts.System
        end
    end

    local tab = uiTabs[menu.tab]
    for i = 1, #tab.items do
        local item = tab.items[i]
        if item.kind == "toggle" then
            local on = settings[item.key] == true
            if item.on ~= on then
                item.on = on
                item.box.Color = on and COL.accent or COL.track
            end
        elseif item.kind == "slider" then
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
            local fw = math.floor(item.w * t)
            if item.fillW ~= fw then
                item.fillW = fw
                item.fill.Size = Vector2.new(fw, 4)
            end
        elseif item.kind == "multi" then
            local count = 0
            for oi = 1, #item.options do
                if item.selected[item.options[oi]] then
                    count = count + 1
                end
            end
            local text
            if count == 0 or count == #item.options then
                text = "All"
            else
                text = count .. " selected"
            end
            if item.valueLabel ~= text then
                item.valueLabel = text
                item.valueText.Text = text
            end
            local arrow = menu.openPopup == item and "^" or "v"
            if item.arrowLabel ~= arrow then
                item.arrowLabel = arrow
                item.arrow.Text = arrow
            end
        end
    end
end

local function activateToggle(item)
    local value = not settings[item.key]
    settings[item.key] = value
    settingsDirty = true
    if item.master then
        if not value then
            clearESP()
        else
            updateESP()
        end
    else
        updateESP()
    end
end

local function setSliderFromMouse(item, mx)
    local t = (mx - item.x) / item.w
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
        updateESP()
    end
end

local function openPopup(item)
    menu.openPopup = item
    menu.popupPage = 1
    applyVisibility()
    layoutPopup()
end

local function inside(mx, my, rx, ry, rw, rh)
    return mx >= rx and mx <= rx + rw and my >= ry and my <= ry + rh
end

local function menuFrame(mx, my, pressed)
    local clicked = pressed and not menu.wasPressed
    menu.wasPressed = pressed
    hoverRect.Visible = false

    if not menu.visible then
        return
    end

    if menu.openPopup then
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
                        w.selected[option] = not w.selected[option]
                        syncMulti(w)
                        handled = true
                        break
                    end
                end
                if not handled and pages > 1 then
                    if inside(mx, my, popup.prev.Position.X, popup.prev.Position.Y, 16, 18) then
                        menu.popupPage = menu.popupPage - 1
                        handled = true
                    elseif inside(mx, my, popup.next.Position.X, popup.next.Position.Y, 16, 18) then
                        menu.popupPage = menu.popupPage + 1
                        handled = true
                    end
                end
                if handled then
                    layoutPopup()
                else
                    menu.openPopup = nil
                    applyVisibility()
                end
            else
                menu.openPopup = nil
                applyVisibility()
            end
        end
        return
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
        if inside(mx, my, menu.x, menu.y, MENU_W, TITLE_H) then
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
                    applyVisibility()
                    layoutMenu()
                end
                return
            end
        end

        local tab = uiTabs[menu.tab]
        for i = 1, #tab.items do
            local item = tab.items[i]
            if item.kind ~= "section" and inside(mx, my, item.x, item.y, item.w, item.h) then
                if item.kind == "toggle" then
                    activateToggle(item)
                elseif item.kind == "multi" then
                    openPopup(item)
                elseif item.kind == "slider" then
                    menu.activeSlider = item
                    setSliderFromMouse(item, mx)
                end
                return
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
        if item.kind ~= "section" and inside(mx, my, item.x, item.y - 1, item.w, item.h + 2) then
            hoverItem = item
            break
        end
    end
    menu.hoverItem = hoverItem

    if hoverItem then
        hoverRect.Position = Vector2.new(hoverItem.x - 6, hoverItem.y - 1)
        hoverRect.Size = Vector2.new(hoverItem.w + 12, hoverItem.h + 2)
        hoverRect.Visible = true
    end
end

applyVisibility()
layoutMenu()
refreshWidgets()

STATE.conn = RunService.RenderStepped:Connect(function()
    if not STATE.alive then
        return
    end
    local ok, err = pcall(function()
        local mx = mouse and mouse.X or 0
        local my = mouse and mouse.Y or 0
        local pressed = ismouse1pressed()

        local menuDown = iskeypressed(MENU_KEY)
        if menuDown and not menu.wasMenuPressed and isrbxactive() then
            menu.visible = not menu.visible
            menu.dragging = false
            menu.activeSlider = nil
            if not menu.visible then
                menu.openPopup = nil
            end
            applyVisibility()
            layoutMenu()
        end
        menu.wasMenuPressed = menuDown

        if menu.visible and isrbxactive() then
            menuFrame(mx, my, pressed)
        else
            menu.wasPressed = pressed
            hoverRect.Visible = false
        end

        refreshWidgets()

        local now = tick()
        if settingsDirty and now - lastSave >= 0.4 then
            lastSave = now
            saveSettings()
        end

        if dirty or now - lastScan >= RESCAN_INTERVAL then
            dirty = false
            lastScan = now
            crumb("scan")
            pcall(rebuildTargets)
            crumb("scan done")
        end

        if settings.enabled then
            if now - lastRenderAt >= RENDER_INTERVAL then
                lastRenderAt = now
                renderESP()
            end
        else
            hideAll()
        end
    end)

    if not ok and tick() - lastWarn > 1 then
        lastWarn = tick()
        crumb("frame error: " .. tostring(err))
        flushCrumbs("alive f=" .. frameCounter)
        warn("ESP: " .. tostring(err))
    end
end)

crumb("loaded")
flushCrumbs("alive f=" .. frameCounter)

task.spawn(function()
    local lastBeat = tick()
    while STATE.alive do
        task.wait(2)
        local now = tick()
        if now - lastBeat < 0.05 then
            break
        end
        lastBeat = now
        flushCrumbs("alive f=" .. frameCounter)
    end
end)
