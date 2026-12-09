local STATE = { alive = true, conn = nil }
local prev = _G.__rakeRemastered
if prev then
    prev.alive = false
    if prev.conn then
        pcall(function()
            prev.conn:Disconnect()
        end)
    end
    if prev.cleanup then
        pcall(prev.cleanup)
    end
end
_G.__rakeRemastered = STATE

local PLACE_ID = 2413927524
if game.PlaceId ~= PLACE_ID then
    pcall(function()
        notify("The Rake Remastered: wrong place (" .. tostring(game.PlaceId) .. ")",
            "The Rake Remastered", 5)
    end)
    return
end

local players = game:GetService("Players")
local runService = game:GetService("RunService")
local player = players.LocalPlayer
local camera = game.Workspace.CurrentCamera
local mouse = nil
pcall(function()
    mouse = player and player:GetMouse()
end)

local SETTINGS_FILE = "TheRake_settings.txt"

-- ============================================================
-- Key names / key capture helpers
-- ============================================================

local KEY_NAMES = {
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
    [0xDE] = "'", [0x01] = "LMB", [0x02] = "RMB", [0x04] = "MMB",
    [0x05] = "M4", [0x06] = "M5",
}
for i = 0, 9 do KEY_NAMES[0x30 + i] = tostring(i) end
for i = 0, 25 do KEY_NAMES[0x41 + i] = string.char(65 + i) end
for i = 0, 9 do KEY_NAMES[0x60 + i] = "Num" .. i end
for i = 1, 24 do KEY_NAMES[0x6F + i] = "F" .. i end

local function keyName(vk)
    return KEY_NAMES[vk] or ("VK" .. tostring(vk))
end

local CAPTURE_KEYS = {}
for vk = 8, 254 do
    -- Skip generic Shift/Ctrl/Alt so left/right versions bind separately.
    if vk ~= 0x10 and vk ~= 0x11 and vk ~= 0x12 then
        CAPTURE_KEYS[#CAPTURE_KEYS + 1] = vk
    end
end

-- Mouse buttons and main gameplay keys are reserved and cannot be bound.
local BLOCKED_KEYS = {
    [0x01] = true, [0x02] = true, [0x04] = true, [0x05] = true, [0x06] = true,
    [0x1B] = true, [0x09] = true, -- Esc, Tab
    [0x57] = true, [0x41] = true, [0x53] = true, [0x44] = true, -- W A S D
    [0x20] = true, -- Space
}

-- ============================================================
-- Settings
-- ============================================================

local settings = {
    menuKey = 0xA1,
    timer = true,
    volts = true,

    accent = "82,142,214",
    rakeColor = "238,74,74",
    flareColor = "236,158,66",
    crateColor = "178,136,92",
    scrapColor = "178,136,92",
    trapColor = "190,196,204",

    rake = true,
    rakeBox = true,
    rakeName = true,
    rakeHP = true,
    rakeDist = true,

    flare = true,
    flareBox = true,
    flareDist = false,

    crates = true,
    crateBox = true,
    crateItems = true,
    crateDist = false,

    scrap = true,
    scrapDist = false,

    traps = true,
    trapBox = true,
    trapDist = false,

    locPower = true,
    locPowerColor = "110,165,255",
    locSafeHouse = true,
    locSafeHouseColor = "110,165,255",
    locTower = true,
    locTowerColor = "110,165,255",
    locShop = true,
    locShopColor = "110,165,255",
    locBaseCamp = true,
    locBaseCampColor = "110,165,255",
}

local defaults = {}
for key, value in pairs(settings) do
    defaults[key] = value
end

local function loadSettings()
    pcall(function()
        if not isfile(SETTINGS_FILE) then
            return
        end
        local text = readfile(SETTINGS_FILE)
        for key, value in string.gmatch(text, "([%w_]+)%s*=%s*([^\r\n]+)") do
            value = string.match(value, "^%s*(.-)%s*$") or value
            if settings[key] ~= nil then
                if value == "true" then
                    settings[key] = true
                elseif value == "false" then
                    settings[key] = false
                elseif tonumber(value) then
                    settings[key] = tonumber(value)
                else
                    settings[key] = value
                end
            end
        end
    end)
end

local function saveSettings()
    local parts = {}
    for key, value in pairs(settings) do
        parts[#parts + 1] = key .. "=" .. tostring(value)
    end
    table.sort(parts)
    pcall(writefile, SETTINGS_FILE, table.concat(parts, "\n") .. "\n")
end

loadSettings()

if type(settings.menuKey) ~= "number" or BLOCKED_KEYS[settings.menuKey] then
    settings.menuKey = 0xA1
elseif settings.menuKey == 0x10 then
    settings.menuKey = 0xA1
elseif settings.menuKey == 0x11 then
    settings.menuKey = 0xA3
elseif settings.menuKey == 0x12 then
    settings.menuKey = 0xA5
end

-- ============================================================
-- Colors and drawing pools
-- ============================================================

local COL = {
    panel = Color3.fromRGB(18, 18, 21),
    side = Color3.fromRGB(24, 24, 28),
    card = Color3.fromRGB(32, 32, 37),
    cardHover = Color3.fromRGB(42, 42, 48),
    border = Color3.fromRGB(48, 48, 55),
    title = Color3.fromRGB(232, 232, 238),
    text = Color3.fromRGB(214, 214, 222),
    muted = Color3.fromRGB(132, 132, 142),
    accent = Color3.fromRGB(82, 142, 214),
    on = Color3.fromRGB(72, 126, 190),
    off = Color3.fromRGB(48, 48, 54),
    red = Color3.fromRGB(238, 74, 74),
    white = Color3.fromRGB(245, 245, 248),
    orange = Color3.fromRGB(236, 158, 66),
    brown = Color3.fromRGB(178, 136, 92),
    silver = Color3.fromRGB(190, 196, 204),
}

local function getColor(key, fallback)
    local value = settings[key]
    if type(value) == "string" then
        local r, g, b = string.match(value, "^(%d+),(%d+),(%d+)$")
        if r then
            r, g, b = tonumber(r), tonumber(g), tonumber(b)
            if r and g and b and r <= 255 and g <= 255 and b <= 255 then
                return Color3.fromRGB(r, g, b)
            end
        end
    end
    return fallback
end

local function colorToStr(color)
    return string.format("%d,%d,%d",
        math.floor(color.R * 255 + 0.5),
        math.floor(color.G * 255 + 0.5),
        math.floor(color.B * 255 + 0.5))
end

local allDrawings = {}
local freeSquares = {}
local freeTexts = {}
local activeSquares = {}
local activeTexts = {}

local function createDrawing(kind)
    local ok, obj = pcall(Drawing.new, kind)
    if ok and obj then
        allDrawings[#allDrawings + 1] = obj
        return obj
    end
    return nil
end

local function getSquare()
    local obj = table.remove(freeSquares)
    if not obj then
        obj = createDrawing("Square")
    end
    if obj then
        activeSquares[#activeSquares + 1] = obj
    end
    return obj
end

local function getText()
    local obj = table.remove(freeTexts)
    if not obj then
        obj = createDrawing("Text")
    end
    if obj then
        activeTexts[#activeTexts + 1] = obj
    end
    return obj
end

local function addBox(color, thickness)
    if #activeSquares >= 120 then
        return nil
    end
    local box = getSquare()
    if not box then
        return nil
    end
    box.Thickness = thickness or 2
    box.Color = color
    box.Filled = false
    box.Outline = false
    box.ZIndex = 5
    box.Visible = false
    return box
end

local function addText(text, color, size, bold, center)
    if #activeTexts >= 220 then
        return nil
    end
    local label = getText()
    if not label then
        return nil
    end
    local value = text or ""
    if label.Text ~= value then
        label.Text = value
    end
    label.Color = color
    label.Outline = true
    label.Font = bold and Drawing.Fonts.SystemBold or Drawing.Fonts.System
    label.Size = size or 12
    label.Center = center and true or false
    label.ZIndex = 6
    label.Visible = false
    return label
end

-- ============================================================
-- ESP data
-- ============================================================

local monsterData = {}
local flareData = {}
local crateData = {}
local scrapData = {}
local trapData = {}
local locationData = {}

local function clearESP()
    for i = 1, #activeSquares do
        local obj = activeSquares[i]
        if obj then
            pcall(function()
                obj.Visible = false
            end)
            freeSquares[#freeSquares + 1] = obj
        end
    end
    for i = 1, #activeTexts do
        local obj = activeTexts[i]
        if obj then
            pcall(function()
                obj.Visible = false
            end)
            freeTexts[#freeTexts + 1] = obj
        end
    end
    activeSquares = {}
    activeTexts = {}
    monsterData = {}
    flareData = {}
    crateData = {}
    scrapData = {}
    trapData = {}
    locationData = {}
end

local function anyLocation()
    return settings.locPower or settings.locSafeHouse or settings.locTower or settings.locShop or settings.locBaseCamp
end

local function anyESP()
    return settings.rake or settings.flare or settings.crates or settings.scrap or settings.traps or anyLocation()
end

-- ============================================================
-- Timer
-- ============================================================

local timerText = createDrawing("Text")
if timerText then
    timerText.Text = "Time: --"
    timerText.Color = COL.white
    timerText.Outline = true
    timerText.Font = Drawing.Fonts.SystemBold
    timerText.Size = 18
    timerText.Center = true
    timerText.ZIndex = 6
    timerText.Visible = settings.timer
end

local voltText = createDrawing("Text")
if voltText then
    voltText.Text = ""
    voltText.Color = Color3.fromRGB(150, 125, 255)
    voltText.Outline = true
    voltText.Font = Drawing.Fonts.SystemBold
    voltText.Size = 16
    voltText.Center = true
    voltText.ZIndex = 6
    voltText.Visible = false
end

local POWER_VALUES = {
    { name = "UsingSHLight", cost = 1 },
    { name = "UsingSHDoor", cost = 3 },
    { name = "UsingTowerLight", cost = 1 },
    { name = "UsingTowerRadar", cost = 3 },
}

local function formatClock(value)
    local total = tonumber(value)
    if not total then
        return nil
    end
    total = math.max(0, math.floor(total))
    local minutes = math.floor(total / 60)
    local seconds = total % 60
    return string.format("%d:%02d", minutes, seconds)
end

local function powerUsage()
    local total = 0
    local power = game.ReplicatedStorage:FindFirstChild("PowerValues")
    if power then
        for _, item in ipairs(POWER_VALUES) do
            local flag = power:FindFirstChild(item.name)
            if flag then
                local ok, value = pcall(function()
                    return flag.Value
                end)
                if ok and value then
                    total = total + item.cost
                end
            end
        end
    end
    return total
end

local function readLevelValue(level)
    if not level then
        return nil
    end
    local ok, text = pcall(function()
        return level.Text
    end)
    if ok and type(text) == "string" then
        return text
    end
    local ok2, value = pcall(function()
        return level.Value
    end)
    if ok2 and value ~= nil then
        return tostring(value)
    end
    return nil
end

local function findVoltLevel(tool)
    if not tool then
        return nil
    end
    local node = tool
    for _, name in ipairs({ "Handle", "Glass", "SurfaceGui", "MainFrame", "Frame", "Level" }) do
        if not node then
            break
        end
        node = node:FindFirstChild(name)
    end
    if node then
        return node
    end
    -- Search only inside the tool subtree, never the whole player.
    local ok, level = pcall(function()
        return tool:FindFirstChild("Level", true)
    end)
    if ok then
        return level
    end
    return nil
end

local function findVoltTool(container)
    if not container then
        return nil
    end
    local direct = container:FindFirstChild("Voltmeter")
    if direct then
        return direct
    end
    local ok, children = pcall(function()
        return container:GetChildren()
    end)
    if ok and children then
        for _, child in ipairs(children) do
            local name = string.lower(tostring(child.Name))
            if string.find(name, "volt", 1, true) then
                return child
            end
        end
    end
    return nil
end

-- Cache the resolved Level label per player so we do not traverse the
-- instance tree every half-second (this used to hammer the external).
local voltCache = {}

local function voltsForPlayer(plr)
    local cache = voltCache[plr]
    if cache and cache.level and cache.level.Parent then
        local text = readLevelValue(cache.level)
        if text ~= nil then
            text = tostring(text):gsub("%s+$", "")
            if text ~= "" then
                return text
            end
        end
        cache.level = nil
    end

    local containers = {}
    local backpack = plr:FindFirstChild("Backpack")
    if backpack then
        containers[#containers + 1] = backpack
    end
    local char = plr.Character
    if char then
        containers[#containers + 1] = char
    end
    local pg = plr:FindFirstChild("PlayerGui")
    if pg then
        containers[#containers + 1] = pg
    end

    for _, container in ipairs(containers) do
        local tool = findVoltTool(container)
        if tool then
            local level = findVoltLevel(tool)
            local text = readLevelValue(level)
            if text ~= nil then
                text = tostring(text):gsub("%s+$", "")
                if text ~= "" then
                    voltCache[plr] = { level = level }
                    return text
                end
            end
        end
    end

    -- Last resort: one recursive lookup per player (cached once found).
    local ok, deepTool = pcall(function()
        return plr:FindFirstChild("Voltmeter", true)
    end)
    if ok and deepTool then
        local level = findVoltLevel(deepTool)
        local text = readLevelValue(level)
        if text ~= nil then
            text = tostring(text):gsub("%s+$", "")
            if text ~= "" then
                voltCache[plr] = { level = level }
                return text
            end
        end
    end
    return nil
end

local lastTimerAt = 0
local lastVoltAt = 0

local function pruneVoltCache()
    for plr in pairs(voltCache) do
        if not plr.Parent then
            voltCache[plr] = nil
        end
    end
end

local function updateTimer(now)
    local viewport = camera and camera.ViewportSize
    local centerX = viewport and viewport.X / 2 or 0

    if timerText then
        if settings.timer then
            if viewport then
                timerText.Position = Vector2.new(centerX, 20)
            end
            if now - lastTimerAt >= 0.1 then
                lastTimerAt = now
                local timer = game.ReplicatedStorage:FindFirstChild("Timer")
                local value = timer and timer.Value or nil
                local clock = formatClock(value)
                local text = "Time: " .. (clock or "--")
                if text ~= timerText.Text then
                    timerText.Text = text
                end
            end
            timerText.Visible = true
        else
            timerText.Visible = false
        end
    end

    if voltText then
        if not settings.volts then
            voltText.Visible = false
        else
            if viewport then
                local y = settings.timer and 44 or 20
                voltText.Position = Vector2.new(centerX, y)
            end
            if now - lastVoltAt >= 0.5 then
                lastVoltAt = now
                pruneVoltCache()
                local volts = nil
                for _, plr in ipairs(players:GetPlayers()) do
                    volts = voltsForPlayer(plr)
                    if volts then
                        break
                    end
                end
                local usage = powerUsage()
                local text = volts and tostring(volts) or "Power left: -"
                if usage > 0 then
                    text = text .. "   |   Usage: " .. tostring(usage)
                end
                if voltText.Text ~= text then
                    voltText.Text = text
                end
                voltText.Visible = true
            end
        end
    end
end

-- ============================================================
-- ESP helpers / builders
-- ============================================================

local function partOf(inst)
    if not inst then
        return nil
    end
    if inst:IsA("BasePart") then
        return inst
    end
    local part = inst:FindFirstChildWhichIsA("BasePart")
    if part then
        return part
    end
    for _, child in ipairs(inst:GetChildren()) do
        if child:IsA("BasePart") then
            return child
        end
    end
    return nil
end

local function addressOf(inst)
    if not inst then
        return 0
    end
    local ok, addr = pcall(function()
        return inst.Address
    end)
    return ok and addr or 0
end

local function updateMonsterESP()
    if not settings.rake then
        return
    end
    local rake = game.Workspace:FindFirstChild("Rake")
    if not rake then
        return
    end
    local rootPart = rake:FindFirstChild("HumanoidRootPart")
    local humanoid = rake:FindFirstChildWhichIsA("Humanoid")
    if not rootPart or not humanoid then
        return
    end

    local rakeColor = getColor("rakeColor", COL.red)
    local box = nil
    if settings.rakeBox then
        box = addBox(rakeColor, 2)
    end
    local label = nil
    if settings.rakeName then
        label = addText("Rake", rakeColor, 14, true, true)
    end
    local hpLabel = nil
    if settings.rakeHP then
        hpLabel = addText("HP: " .. tostring(math.floor(humanoid.Health)), COL.white, 12, true, true)
    end
    local distLabel = nil
    if settings.rakeDist then
        distLabel = addText("", COL.white, 11, false, true)
    end

    monsterData[#monsterData + 1] = {
        box = box,
        label = label,
        hpLabel = hpLabel,
        distLabel = distLabel,
        part = rootPart,
        humanoid = humanoid,
    }
end

local function updateFlareESP()
    if not settings.flare then
        return
    end
    local flare = game.Workspace:FindFirstChild("FlareGunPickUp")
    if not flare then
        return
    end
    local part = partOf(flare)
    if not part then
        return
    end

    local flareColor = getColor("flareColor", COL.orange)
    local box = nil
    if settings.flareBox then
        box = addBox(flareColor, 2)
    end
    local label = addText("Flare Gun", flareColor, 11, true, true)
    local distLabel = nil
    if settings.flareDist then
        distLabel = addText("", flareColor, 10, false, true)
    end

    flareData[#flareData + 1] = {
        box = box,
        label = label,
        distLabel = distLabel,
        part = part,
    }
end

local MAX_CRATES = 24
local MAX_SCRAP = 60

local function updateCrateESP()
    if not settings.crates then
        return
    end
    local debris = game.Workspace:FindFirstChild("Debris")
    local supplyCrates = debris and debris:FindFirstChild("SupplyCrates")
    if not supplyCrates then
        return
    end
    for _, crate in ipairs(supplyCrates:GetChildren()) do
        if #crateData >= MAX_CRATES then
            break
        end
        if crate:IsA("Model") and crate.Name == "Box" then
            local part = partOf(crate)
            if part then
                local crateColor = getColor("crateColor", COL.brown)
                local box = nil
                if settings.crateBox then
                    box = addBox(crateColor, 2)
                end
                local label = addText("Crate", crateColor, 14, true, true)
                local itemsLabel = nil
                if settings.crateItems then
                    itemsLabel = addText("", Color3.fromRGB(200, 200, 200), 10, false, true)
                    local itemsFolder = crate:FindFirstChild("Items_Folder")
                    if itemsFolder and itemsLabel then
                        local names = {}
                        for _, item in ipairs(itemsFolder:GetChildren()) do
                            names[#names + 1] = item.Name
                        end
                        if #names > 0 then
                            itemsLabel.Text = table.concat(names, ", ")
                        end
                    end
                end
                local distLabel = nil
                if settings.crateDist then
                    distLabel = addText("", COL.white, 10, false, true)
                end
                crateData[#crateData + 1] = {
                    box = box,
                    label = label,
                    itemsLabel = itemsLabel,
                    distLabel = distLabel,
                    part = part,
                }
            end
        end
    end
end

local function updateScrapESP()
    if not settings.scrap then
        return
    end
    local filter = game.Workspace:FindFirstChild("Filter")
    local scrapSpawns = filter and filter:FindFirstChild("ScrapSpawns")
    if not scrapSpawns then
        return
    end
    for _, child in ipairs(scrapSpawns:GetChildren()) do
        if #scrapData >= MAX_SCRAP then
            break
        end
        if string.find(child.Name, "ItemSpawn", 1, true) then
            for _, item in ipairs(child:GetChildren()) do
                if #scrapData >= MAX_SCRAP then
                    break
                end
                if string.find(item.Name, "Scrap", 1, true) then
                    local part = partOf(item)
                    if part then
                        local scrapColor = getColor("scrapColor", COL.brown)
                        local label = addText("Scrap", scrapColor, 11, true, true)
                        -- Only track entries we actually draw, otherwise the
                        -- per-frame update list grows with every scrap item.
                        if label then
                            local distLabel = nil
                            if settings.scrapDist then
                                distLabel = addText("", COL.white, 10, false, true)
                            end
                            scrapData[#scrapData + 1] = {
                                label = label,
                                distLabel = distLabel,
                                part = part,
                            }
                        end
                    end
                end
            end
        end
    end
end

local function updateTrapESP()
    if not settings.traps then
        return
    end
    local debris = game.Workspace:FindFirstChild("Debris")
    local traps = debris and debris:FindFirstChild("Traps")
    local trapModel = traps and traps:FindFirstChild("RakeTrapModel")
    if not trapModel then
        return
    end
    local part = partOf(trapModel)
    if not part then
        return
    end

    local trapColor = getColor("trapColor", COL.silver)
    local box = nil
    if settings.trapBox then
        box = addBox(trapColor, 2)
    end
    local label = addText("Trap", trapColor, 12, true, true)
    local distLabel = nil
    if settings.trapDist then
        distLabel = addText("", trapColor, 10, false, true)
    end

    trapData[#trapData + 1] = {
        box = box,
        label = label,
        distLabel = distLabel,
        part = part,
    }
end

local LOCATIONS = {
    { key = "locPower", colorKey = "locPowerColor", label = "Power station",
        path = { "Map", "PowerStation", "StationFolder", "StationSounds" } },
    { key = "locSafeHouse", colorKey = "locSafeHouseColor", label = "Safe house",
        path = { "Map", "SafeHouse", "Folder", "Model" } },
    { key = "locTower", colorKey = "locTowerColor", label = "Observation Tower",
        path = { "Map", "ObservationTower", "Lights" } },
    { key = "locShop", colorKey = "locShopColor", label = "Shop",
        path = { "Map", "Shack", "Parts", "Model" } },
    { key = "locBaseCamp", colorKey = "locBaseCampColor", label = "Base Camp",
        path = { "Map", "BaseCamp", "TargetRegionPart" } },
}

local function resolvePath(names)
    local node = game.Workspace
    for _, name in ipairs(names) do
        if not node then
            return nil
        end
        node = node:FindFirstChild(name)
    end
    return node
end

local function updateLocationESP()
    for _, loc in ipairs(LOCATIONS) do
        if settings[loc.key] then
            local inst = resolvePath(loc.path)
            local part = inst and partOf(inst)
            if part then
                local color = getColor(loc.colorKey, Color3.fromRGB(110, 165, 255))
                local label = addText(loc.label, color, 12, true, true)
                if label then
                    locationData[#locationData + 1] = {
                        label = label,
                        part = part,
                    }
                end
            end
        end
    end
end

local function updateESP()
    clearESP()
    if not anyESP() then
        return
    end
    updateMonsterESP()
    updateFlareESP()
    updateCrateESP()
    updateScrapESP()
    updateTrapESP()
    updateLocationESP()
end

local function hideObject(obj)
    if obj then
        pcall(function()
            obj.Visible = false
        end)
    end
end

-- Text is the most expensive Drawing property to set, so only touch it
-- when the value actually changes and throttle distance readouts.
local function setTextIfChanged(label, text)
    if label and label.Text ~= text then
        label.Text = text
    end
end

local lastDistAt = 0

local function updatePositions(now)
    now = now or tick()
    local updateDist = (now - lastDistAt) >= 0.15
    if updateDist then
        lastDistAt = now
    end
    camera = game.Workspace.CurrentCamera or camera
    if not camera then
        return
    end
    local camPos = camera.Position
    local char = player and player.Character
    local playerPart = char and char:FindFirstChild("HumanoidRootPart")
    local playerPos = playerPart and playerPart.Position or nil

    for _, data in ipairs(monsterData) do
        local part = data.part
        if part and part.Parent then
            local pos = part.Position
            local screenPos, onScreen = WorldToScreen(pos)
            if onScreen and screenPos then
                local distance = (camPos - pos).Magnitude
                local size = math.clamp(1500 / distance, 20, 120)
                local hasBox = data.box ~= nil
                local topY = screenPos.Y - (hasBox and size / 2 or 0)
                local labelY = topY - 6
                local hpY, distY
                if hasBox then
                    hpY = screenPos.Y + size / 2 + 8
                    distY = screenPos.Y + size / 2 + 24
                else
                    hpY = labelY + 16
                    distY = hpY + 14
                end
                if data.box then
                    data.box.Position = Vector2.new(screenPos.X - size / 2, screenPos.Y - size / 2)
                    data.box.Size = Vector2.new(size, size)
                    data.box.Visible = true
                end
                if data.label then
                    data.label.Position = Vector2.new(screenPos.X, labelY)
                    data.label.Visible = true
                end
                if data.hpLabel then
                    setTextIfChanged(data.hpLabel, "HP: " .. tostring(math.floor(data.humanoid.Health)))
                    data.hpLabel.Position = Vector2.new(screenPos.X, hpY)
                    data.hpLabel.Visible = true
                end
                if data.distLabel then
                    if playerPos then
                        if updateDist then
                            setTextIfChanged(data.distLabel, string.format("%.1f", (playerPos - pos).Magnitude) .. "m")
                        end
                        data.distLabel.Position = Vector2.new(screenPos.X, distY)
                        data.distLabel.Visible = true
                    else
                        data.distLabel.Visible = false
                    end
                end
            else
                hideObject(data.box)
                hideObject(data.label)
                hideObject(data.hpLabel)
                hideObject(data.distLabel)
            end
        else
            hideObject(data.box)
            hideObject(data.label)
            hideObject(data.hpLabel)
            hideObject(data.distLabel)
        end
    end

    for _, data in ipairs(flareData) do
        local part = data.part
        if part and part.Parent then
            local pos = part.Position
            local screenPos, onScreen = WorldToScreen(pos)
            if onScreen and screenPos then
                local size = math.clamp(700 / (camPos - pos).Magnitude, 10, 46)
                local hasBox = data.box ~= nil
                local labelY = screenPos.Y - (hasBox and size / 2 or 0) - 12
                local distY = hasBox and (screenPos.Y + size / 2 + 10) or (labelY + 14)
                if data.box then
                    data.box.Position = Vector2.new(screenPos.X - size / 2, screenPos.Y - size / 2)
                    data.box.Size = Vector2.new(size, size)
                    data.box.Visible = true
                end
                if data.label then
                    data.label.Position = Vector2.new(screenPos.X, labelY)
                    data.label.Visible = true
                end
                if data.distLabel then
                    if playerPos then
                        if updateDist then
                            setTextIfChanged(data.distLabel, string.format("%.1f", (playerPos - pos).Magnitude) .. "m")
                        end
                        data.distLabel.Position = Vector2.new(screenPos.X, distY)
                        data.distLabel.Visible = true
                    else
                        data.distLabel.Visible = false
                    end
                end
            else
                hideObject(data.box)
                hideObject(data.label)
                hideObject(data.distLabel)
            end
        else
            hideObject(data.box)
            hideObject(data.label)
            hideObject(data.distLabel)
        end
    end

    for _, data in ipairs(crateData) do
        local part = data.part
        if part and part.Parent then
            local pos = part.Position
            local screenPos, onScreen = WorldToScreen(pos)
            if onScreen and screenPos then
                local distance = (camPos - pos).Magnitude
                local size = math.clamp(1500 / distance, 15, 80)
                local hasBox = data.box ~= nil
                local labelY = screenPos.Y - (hasBox and size / 2 or 0) - 18
                local itemsY = hasBox and (screenPos.Y + size / 2 + 8) or (labelY + 16)
                local distY = hasBox and (screenPos.Y + size / 2 + 24) or (itemsY + 14)
                if data.box then
                    data.box.Position = Vector2.new(screenPos.X - size / 2, screenPos.Y - size / 2)
                    data.box.Size = Vector2.new(size, size)
                    data.box.Visible = true
                end
                if data.label then
                    data.label.Position = Vector2.new(screenPos.X, labelY)
                    data.label.Visible = true
                end
                if data.itemsLabel then
                    if data.itemsLabel.Text ~= "" then
                        data.itemsLabel.Position = Vector2.new(screenPos.X, itemsY)
                        data.itemsLabel.Visible = true
                    else
                        data.itemsLabel.Visible = false
                    end
                end
                if data.distLabel then
                    if playerPos then
                        if updateDist then
                            setTextIfChanged(data.distLabel, string.format("%.1f", (playerPos - pos).Magnitude) .. "m")
                        end
                        data.distLabel.Position = Vector2.new(screenPos.X, distY)
                        data.distLabel.Visible = true
                    else
                        data.distLabel.Visible = false
                    end
                end
            else
                hideObject(data.box)
                hideObject(data.label)
                hideObject(data.itemsLabel)
                hideObject(data.distLabel)
            end
        else
            hideObject(data.box)
            hideObject(data.label)
            hideObject(data.itemsLabel)
            hideObject(data.distLabel)
        end
    end

    for _, data in ipairs(scrapData) do
        local part = data.part
        if part and part.Parent then
            local pos = part.Position
            local screenPos, onScreen = WorldToScreen(pos)
            if onScreen and screenPos then
                if data.label then
                    data.label.Position = Vector2.new(screenPos.X, screenPos.Y + 15)
                    data.label.Visible = true
                end
                if data.distLabel then
                    if playerPos then
                        if updateDist then
                            setTextIfChanged(data.distLabel, string.format("%.1f", (playerPos - pos).Magnitude) .. "m")
                        end
                        data.distLabel.Position = Vector2.new(screenPos.X, screenPos.Y + 30)
                        data.distLabel.Visible = true
                    else
                        data.distLabel.Visible = false
                    end
                end
            else
                hideObject(data.label)
                hideObject(data.distLabel)
            end
        else
            hideObject(data.label)
            hideObject(data.distLabel)
        end
    end

    for _, data in ipairs(trapData) do
        local part = data.part
        if part and part.Parent then
            local pos = part.Position
            local screenPos, onScreen = WorldToScreen(pos)
            if onScreen and screenPos then
                local size = math.clamp(800 / (camPos - pos).Magnitude, 16, 50)
                local hasBox = data.box ~= nil
                local labelY = screenPos.Y - (hasBox and size / 2 or 0) - 14
                local distY = hasBox and (screenPos.Y + size / 2 + 10) or (labelY + 14)
                if data.box then
                    data.box.Position = Vector2.new(screenPos.X - size / 2, screenPos.Y - size / 2)
                    data.box.Size = Vector2.new(size, size)
                    data.box.Visible = true
                end
                if data.label then
                    data.label.Position = Vector2.new(screenPos.X, labelY)
                    data.label.Visible = true
                end
                if data.distLabel then
                    if playerPos then
                        if updateDist then
                            setTextIfChanged(data.distLabel, string.format("%.1f", (playerPos - pos).Magnitude) .. "m")
                        end
                        data.distLabel.Position = Vector2.new(screenPos.X, distY)
                        data.distLabel.Visible = true
                    else
                        data.distLabel.Visible = false
                    end
                end
            else
                hideObject(data.box)
                hideObject(data.label)
                hideObject(data.distLabel)
            end
        else
            hideObject(data.box)
            hideObject(data.label)
            hideObject(data.distLabel)
        end
    end

    for _, data in ipairs(locationData) do
        local part = data.part
        if part and part.Parent then
            local pos = part.Position
            local screenPos, onScreen = WorldToScreen(pos)
            if onScreen and screenPos then
                if data.label then
                    data.label.Position = Vector2.new(screenPos.X, screenPos.Y)
                    data.label.Visible = true
                end
            else
                hideObject(data.label)
            end
        else
            hideObject(data.label)
        end
    end
end

local lastScanAt = 0
local lastWorldKey = ""

local function scanWorld(now)
    if not anyESP() then
        return
    end
    if now - lastScanAt < 0.25 then
        return
    end
    lastScanAt = now

    local rake = game.Workspace:FindFirstChild("Rake")
    local flare = game.Workspace:FindFirstChild("FlareGunPickUp")
    local debris = game.Workspace:FindFirstChild("Debris")
    local supplyCrates = debris and debris:FindFirstChild("SupplyCrates")
    local filter = game.Workspace:FindFirstChild("Filter")
    local scrapSpawns = filter and filter:FindFirstChild("ScrapSpawns")
    local traps = debris and debris:FindFirstChild("Traps")
    local trapModel = traps and traps:FindFirstChild("RakeTrapModel")

    local rakeRoot = rake and rake:FindFirstChild("HumanoidRootPart")

    local crateCount = 0
    local crateFirst = 0
    local crateItems = 0
    if supplyCrates then
        for _, crate in ipairs(supplyCrates:GetChildren()) do
            if crateCount >= MAX_CRATES then
                break
            end
            if crate:IsA("Model") and crate.Name == "Box" then
                crateCount = crateCount + 1
                if crateFirst == 0 then
                    crateFirst = addressOf(crate)
                end
                local itemsFolder = crate:FindFirstChild("Items_Folder")
                if itemsFolder then
                    crateItems = crateItems + #itemsFolder:GetChildren()
                end
            end
        end
    end

    local scrapCount = 0
    if scrapSpawns then
        for _, child in ipairs(scrapSpawns:GetChildren()) do
            if scrapCount >= MAX_SCRAP then
                break
            end
            if string.find(child.Name, "ItemSpawn", 1, true) then
                for _, item in ipairs(child:GetChildren()) do
                    if scrapCount >= MAX_SCRAP then
                        break
                    end
                    if string.find(item.Name, "Scrap", 1, true) then
                        scrapCount = scrapCount + 1
                    end
                end
            end
        end
    end

    local keyParts = {
        tostring(addressOf(rake)),
        tostring(rakeRoot and 1 or 0),
        tostring(addressOf(flare)),
        tostring(crateCount),
        tostring(crateFirst),
        tostring(crateItems),
        tostring(scrapCount),
        tostring(addressOf(trapModel)),
    }
    for _, loc in ipairs(LOCATIONS) do
        keyParts[#keyParts + 1] = tostring(addressOf(resolvePath(loc.path)))
    end
    local key = table.concat(keyParts, ":")

    if key ~= lastWorldKey then
        lastWorldKey = key
        updateESP()
    end
end

-- ============================================================
-- Menu data
-- ============================================================

local TABS = {
    {
        name = "Entities",
        group = "VISUALS",
        rows = {
            {
                key = "rake",
                label = "Rake",
                options = {
                    { key = "rakeBox", label = "Box" },
                    { key = "rakeName", label = "Name" },
                    { key = "rakeHP", label = "Health" },
                    { key = "rakeDist", label = "Distance" },
                    { color = "rakeColor", label = "Color" },
                },
            },
        },
    },
    {
        name = "World",
        group = "VISUALS",
        subs = {
            {
                name = "Status",
                rows = {
                    { key = "timer", label = "Timer" },
                    { key = "volts", label = "Voltmeter" },
                },
            },
            {
                name = "Items",
                rows = {
                    {
                        key = "flare",
                        label = "Flare gun",
                        options = {
                            { key = "flareBox", label = "Box" },
                            { key = "flareDist", label = "Distance" },
                            { color = "flareColor", label = "Color" },
                        },
                    },
                    {
                        key = "crates",
                        label = "Supply crates",
                        options = {
                            { key = "crateBox", label = "Box" },
                            { key = "crateItems", label = "Items list" },
                            { key = "crateDist", label = "Distance" },
                            { color = "crateColor", label = "Color" },
                        },
                    },
                    {
                        key = "scrap",
                        label = "Scrap",
                        options = {
                            { key = "scrapDist", label = "Distance" },
                            { color = "scrapColor", label = "Color" },
                        },
                    },
                    {
                        key = "traps",
                        label = "Traps",
                        options = {
                            { key = "trapBox", label = "Box" },
                            { key = "trapDist", label = "Distance" },
                            { color = "trapColor", label = "Color" },
                        },
                    },
                },
            },
            {
                name = "Locations",
                rows = {
                    { key = "locPower", label = "Power station",
                        options = { { color = "locPowerColor", label = "Color" } } },
                    { key = "locSafeHouse", label = "Safe house",
                        options = { { color = "locSafeHouseColor", label = "Color" } } },
                    { key = "locTower", label = "Observation Tower",
                        options = { { color = "locTowerColor", label = "Color" } } },
                    { key = "locShop", label = "Shop",
                        options = { { color = "locShopColor", label = "Color" } } },
                    { key = "locBaseCamp", label = "Base Camp",
                        options = { { color = "locBaseCampColor", label = "Color" } } },
                },
            },
        },
    },
    {
        name = "Settings",
        group = "OTHER",
        rows = {
            { kind = "openpick", colorKey = "accent", label = "Accent color" },
            { kind = "keybind", key = "menuKey", label = "Menu keybind" },
        },
    },
}

local menu = {
    x = 90,
    y = 60,
    w = 720,
    h = 560,
    visible = true,
    tab = "Entities",
    sub = "Status",
    dragging = false,
    dragX = 0,
    dragY = 0,
}

local function currentTab()
    for _, tab in ipairs(TABS) do
        if tab.name == menu.tab then
            return tab
        end
    end
    return TABS[1]
end

local function activeSub(tab)
    if not tab.subs then
        return nil
    end
    for _, sub in ipairs(tab.subs) do
        if sub.name == menu.sub then
            return sub
        end
    end
    return tab.subs[1]
end

local function currentRows(tab)
    local sub = activeSub(tab)
    if sub then
        return sub.rows
    end
    return tab.rows or {}
end

-- ============================================================
-- Menu engine
-- ============================================================

local UI = {
    squares = {},
    texts = {},
    usedS = 0,
    usedT = 0,
    hitboxes = {},
    hoverId = nil,
    expanded = nil,
    capturing = false,
    captureIgnore = {},
    justBound = false,
    status = "Ready",
    picker = nil,
    pickerDrag = nil,
    pickerRect = nil,
}

local function uiSquare(color, z, filled, thickness)
    UI.usedS = UI.usedS + 1
    local obj = UI.squares[UI.usedS]
    if not obj then
        obj = createDrawing("Square")
        UI.squares[UI.usedS] = obj
    end
    if obj then
        obj.Color = color
        obj.Filled = filled ~= false
        obj.Thickness = thickness or 1
        obj.Outline = false
        obj.ZIndex = z or 10
        obj.Visible = true
    end
    return obj
end

local function uiText(text, color, size, bold, center, z)
    UI.usedT = UI.usedT + 1
    local obj = UI.texts[UI.usedT]
    if not obj then
        obj = createDrawing("Text")
        UI.texts[UI.usedT] = obj
    end
    if obj then
        obj.Text = text or ""
        obj.Color = color
        obj.Outline = false
        obj.Font = bold and Drawing.Fonts.SystemBold or Drawing.Fonts.System
        obj.Size = size or 12
        obj.Center = center and true or false
        obj.ZIndex = z or 30
        obj.Visible = true
    end
    return obj
end

local function beginUI()
    for i = 1, UI.usedS do
        local obj = UI.squares[i]
        if obj then
            obj.Visible = false
        end
    end
    for i = 1, UI.usedT do
        local obj = UI.texts[i]
        if obj then
            obj.Visible = false
        end
    end
    UI.usedS = 0
    UI.usedT = 0
    UI.hitboxes = {}
end

local function uiRect(color, x, y, w, h, z, filled, thickness)
    local obj = uiSquare(color, z, filled, thickness)
    if obj then
        obj.Position = Vector2.new(x, y)
        obj.Size = Vector2.new(w, h)
    end
    return obj
end

local function uiLabel(text, color, size, bold, x, y, center, z)
    local obj = uiText(text, color, size, bold, center, z)
    if obj then
        obj.Position = Vector2.new(x, y)
    end
    return obj
end

local function drawCheckbox(x, y, size, on, accent, z)
    uiRect(on and accent or COL.off, x, y, size, size, z)
    uiRect(on and accent or COL.border, x, y, size, size, z + 1, false, 1)
end

local function hit(x, y, w, h, id, kind, data)
    UI.hitboxes[#UI.hitboxes + 1] = {
        x = x, y = y, w = w, h = h,
        id = id, kind = kind, data = data or {},
    }
end

local function inside(mx, my, x, y, w, h)
    return mx >= x and mx <= x + w and my >= y and my <= y + h
end

local function topHit(mx, my)
    for i = #UI.hitboxes, 1, -1 do
        local hb = UI.hitboxes[i]
        if inside(mx, my, hb.x, hb.y, hb.w, hb.h) then
            return hb
        end
    end
    return nil
end

local layoutMenu

local function parseColorStr(value, fallback)
    if type(value) == "string" then
        local r, g, b = string.match(value, "^(%d+),(%d+),(%d+)$")
        if r then
            r, g, b = tonumber(r), tonumber(g), tonumber(b)
            if r and g and b and r <= 255 and g <= 255 and b <= 255 then
                return r, g, b
            end
        end
    end
    local c = fallback or Color3.fromRGB(255, 255, 255)
    return math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5)
end

local function openPicker(key, title, fallback)
    local r, g, b = parseColorStr(settings[key], fallback)
    UI.picker = {
        key = key,
        title = title,
        r = r,
        g = g,
        b = b,
        tracks = {},
    }
    UI.pickerDrag = nil
    UI.status = "Pick a color"
    layoutMenu()
end

local function pickerColor()
    if not UI.picker then
        return COL.white
    end
    return Color3.fromRGB(UI.picker.r, UI.picker.g, UI.picker.b)
end

local function applyPickerMouse(mx)
    if not UI.picker or not UI.pickerDrag then
        return
    end
    local track = UI.picker.tracks[UI.pickerDrag]
    if not track then
        return
    end
    local ratio = math.clamp((mx - track.x) / track.w, 0, 1)
    local value = math.floor(ratio * 255 + 0.5)
    UI.picker[UI.pickerDrag] = value
    settings[UI.picker.key] = colorToStr(pickerColor())
    saveSettings()
    layoutMenu()
end

local function startCapture()
    UI.capturing = true
    UI.captureIgnore = {}
    for _, vk in ipairs(CAPTURE_KEYS) do
        local ok, pressed = pcall(iskeypressed, vk)
        if ok and pressed then
            UI.captureIgnore[vk] = true
        end
    end
    UI.status = "Press any key, Esc to cancel"
    layoutMenu()
end

local function pollCapture()
    for _, vk in ipairs(CAPTURE_KEYS) do
        local ok, pressed = pcall(iskeypressed, vk)
        if ok and pressed then
            if UI.captureIgnore[vk] then
                -- wait until the key that was held on capture start is released
            elseif vk == 0x1B then
                UI.capturing = false
                UI.status = "Bind cancelled"
                layoutMenu()
                return
            elseif not BLOCKED_KEYS[vk] then
                settings.menuKey = vk
                saveSettings()
                UI.capturing = false
                UI.justBound = true
                UI.status = "Menu key: " .. keyName(vk)
                layoutMenu()
                return
            else
                local msg = keyName(vk) .. " is reserved"
                if UI.status ~= msg then
                    UI.status = msg
                    layoutMenu()
                end
            end
        elseif UI.captureIgnore[vk] then
            UI.captureIgnore[vk] = nil
        end
    end
end

local function afterToggle()
    lastWorldKey = ""
    updateESP()
end

local function resetToDefaults()
    for key, value in pairs(defaults) do
        settings[key] = value
    end
    saveSettings()
    lastWorldKey = ""
    updateESP()
    UI.status = "Settings reset"
end

local function act(hb, mx, my)
    local data = hb.data
    if hb.kind == "tab" then
        local tab = TABS[data.tab]
        menu.tab = tab.name
        if tab.subs then
            menu.sub = tab.subs[1].name
        end
        UI.expanded = nil
        UI.status = "Ready"
    elseif hb.kind == "subtab" then
        menu.sub = data.name
        UI.expanded = nil
        UI.status = "Ready"
    elseif hb.kind == "toggle" then
        settings[data.row.key] = not settings[data.row.key]
        saveSettings()
        afterToggle()
        UI.status = "Ready"
    elseif hb.kind == "gear" then
        if UI.expanded == data.rowId then
            UI.expanded = nil
        else
            UI.expanded = data.rowId
        end
    elseif hb.kind == "option" then
        settings[data.opt.key] = not settings[data.opt.key]
        saveSettings()
        afterToggle()
        UI.status = "Ready"
    elseif hb.kind == "openpick" then
        openPicker(data.colorKey, data.title or ("Color: " .. tostring(data.colorKey)), COL.white)
        return
    elseif hb.kind == "slider" then
        if UI.picker then
            UI.pickerDrag = data.channel
            applyPickerMouse(mx or 0)
        end
        return
    elseif hb.kind == "pickerclose" then
        UI.picker = nil
        UI.pickerDrag = nil
        UI.status = "Ready"
    elseif hb.kind == "keybind" then
        UI.picker = nil
        UI.pickerDrag = nil
        startCapture()
        return
    elseif hb.kind == "button" then
        if data.row.action == "reset" then
            resetToDefaults()
        elseif data.row.action == "close" then
            menu.visible = false
            UI.expanded = nil
        end
    end
    layoutMenu()
end

local function handleClick(mx, my)
    if not menu.visible then
        return
    end
    if not inside(mx, my, menu.x, menu.y, menu.w, menu.h) then
        return
    end
    if my <= menu.y + 52 then
        menu.dragging = true
        menu.dragX = mx - menu.x
        menu.dragY = my - menu.y
        return
    end
    if UI.picker and UI.pickerRect then
        local r = UI.pickerRect
        if not inside(mx, my, r.x, r.y, r.w, r.h) then
            UI.picker = nil
            UI.pickerDrag = nil
            UI.status = "Ready"
            layoutMenu()
            return
        end
        local hb = topHit(mx, my)
        if hb and hb.id and string.sub(hb.id, 1, 5) == "pick:" then
            act(hb, mx, my)
        end
        return
    end
    local hb = topHit(mx, my)
    if hb then
        act(hb, mx, my)
    end
end

layoutMenu = function()
    beginUI()
    if not menu.visible then
        return
    end

    local x, y, w, h = menu.x, menu.y, menu.w, menu.h
    local sideW = 230
    local topH = 76
    local contentX = x + sideW + 20
    local contentW = w - sideW - 40
    local accent = getColor("accent", COL.accent)

    uiRect(COL.panel, x, y, w, h, 10)
    uiRect(COL.side, x, y, sideW, h, 11)
    uiRect(COL.border, x, y, w, h, 13, false, 1)
    uiRect(COL.border, x + sideW, y + 12, 1, h - 24, 12)

    uiLabel("The Rake", COL.title, 20, true, x + 22, y + 16, false, 30)
    uiLabel("Remastered", COL.title, 15, true, x + 22, y + 44, false, 30)

    local cy = y + topH + 10
    local lastGroup = nil
    for i, tab in ipairs(TABS) do
        if tab.group ~= lastGroup then
            if lastGroup then
                cy = cy + 10
            end
            uiLabel(tab.group, COL.muted, 10, true, x + 24, cy, false, 30)
            cy = cy + 22
            lastGroup = tab.group
        end
        local active = menu.tab == tab.name
        local id = "tab:" .. i
        local hover = UI.hoverId == id
        uiRect(active and COL.card or (hover and COL.cardHover or COL.side), x + 12, cy, sideW - 24, 34, 20)
        if active then
            uiRect(accent, x + 12, cy, 3, 34, 21)
        end
        uiLabel(tab.name, active and COL.title or COL.text, 13, active, x + 28, cy + 9, false, 30)
        hit(x + 12, cy, sideW - 24, 34, id, "tab", { tab = i })
        cy = cy + 38
    end

    if UI.capturing then
        uiLabel("Press any key, Esc to cancel", COL.orange, 11, false, x + 22, y + h - 30, false, 30)
    end

    local data = currentTab()
    uiLabel(data.name, COL.title, 18, true, contentX, y + 26, false, 30)

    local rowY = y + 64
    if data.subs then
        local subX = contentX
        local subY = y + 56
        local subH = 28
        for si, sub in ipairs(data.subs) do
            local sw = 96
            local active = (activeSub(data) == sub)
            local id = "sub:" .. si
            local hover = UI.hoverId == id
            uiRect(active and COL.card or (hover and COL.cardHover or COL.side), subX, subY, sw, subH, 20)
            if active then
                uiRect(accent, subX, subY + subH - 2, sw, 2, 21)
            end
            uiLabel(sub.name, active and COL.title or COL.text, 12, active, subX + sw / 2, subY + subH / 2, true, 30)
            hit(subX, subY, sw, subH, id, "subtab", { name = sub.name })
            subX = subX + sw + 8
        end
        rowY = y + 96
    end

    for ri, row in ipairs(currentRows(data)) do
        local rowId = "row:" .. menu.tab .. ":" .. (data.subs and menu.sub or "") .. ":" .. ri
        local rowH = 40
        local rowHover = UI.hoverId == rowId
        local gearId = "gear:" .. rowId
        local gearHover = UI.hoverId == gearId

        uiRect(rowHover and COL.cardHover or COL.card, contentX, rowY, contentW, rowH, 20)
        uiLabel(row.label, COL.text, 14, false, contentX + 16, rowY + 12, false, 30)

        local right = contentX + contentW - 14

        if row.kind == "keybind" then
            local pillW = 160
            local pillX = right - pillW
            uiRect(COL.off, pillX, rowY + 8, pillW, 24, 22)
            local shown
            if UI.capturing then
                shown = "Press a key..."
            else
                shown = keyName(settings.menuKey)
            end
            uiLabel(shown, UI.capturing and COL.orange or COL.white, 12, true, pillX + pillW / 2, rowY + rowH / 2, true, 30)
            hit(contentX, rowY, contentW, rowH, rowId, "keybind", { row = row, rowId = rowId })
        elseif row.kind == "openpick" then
            local pillW = 150
            local pillX = right - pillW
            local color = getColor(row.colorKey, COL.white)
            uiRect(COL.off, pillX, rowY + 8, pillW, 24, 22)
            uiRect(color, pillX + 6, rowY + 11, 18, 18, 23)
            uiRect(COL.border, pillX + 6, rowY + 11, 18, 18, 24, false, 1)
            uiLabel(colorToStr(color), COL.text, 11, false, pillX + 30, rowY + 13, false, 30)
            hit(contentX, rowY, contentW, rowH, rowId, "openpick", { colorKey = row.colorKey, title = row.label })
        elseif row.kind == "button" then
            uiLabel(">", COL.muted, 13, false, right - 12, rowY + 11, false, 30)
            hit(contentX, rowY, contentW, rowH, rowId, "button", { row = row, rowId = rowId })
        else
            local on = settings[row.key] and true or false
            local cb = 22
            local cbx = right - cb
            local cby = rowY + (rowH - cb) / 2
            drawCheckbox(cbx, cby, cb, on, accent, 22)

            hit(contentX, rowY, contentW, rowH, rowId, "toggle", { row = row, rowId = rowId })

            if row.options then
                local gs = 24
                local gx = cbx - gs - 10
                local gy = rowY + (rowH - gs) / 2
                uiRect(gearHover and COL.cardHover or COL.off, gx, gy, gs, gs, 22)
                uiLabel("...", gearHover and COL.white or COL.muted, 11, true, gx + gs / 2, gy + 7, true, 30)
                hit(gx, gy, gs, gs, gearId, "gear", { row = row, rowId = rowId })
            end
        end

        rowY = rowY + rowH

        if row.kind ~= "button" and row.kind ~= "keybind" and row.kind ~= "openpick" and row.options and UI.expanded == rowId then
            local optH = 24
            local panelH = #row.options * optH + 14
            uiRect(COL.side, contentX + 10, rowY + 2, contentW - 20, panelH, 12)
            local oy = rowY + 9
            for oi, opt in ipairs(row.options) do
                local oid = "opt:" .. rowId .. ":" .. oi
                if UI.hoverId == oid then
                    uiRect(COL.cardHover, contentX + 14, oy, contentW - 28, optH, 13)
                end
                uiLabel(opt.label, COL.text, 12, false, contentX + 28, oy + 5, false, 30)

                if opt.color then
                    local color = getColor(opt.color, COL.white)
                    local sw = 16
                    local sx = contentX + contentW - 24 - sw
                    local sy = oy + (optH - sw) / 2
                    uiRect(color, sx, sy, sw, sw, 14)
                    uiRect(COL.border, sx, sy, sw, sw, 15, false, 1)
                    hit(contentX + 10, oy, contentW - 20, optH, oid, "openpick",
                        { colorKey = opt.color, title = row.label .. " color" })
                else
                    local onv = settings[opt.key] and true or false
                    local cb = 16
                    local cbx = contentX + contentW - 24 - cb
                    local cby = oy + (optH - cb) / 2
                    drawCheckbox(cbx, cby, cb, onv, accent, 14)
                    hit(contentX + 10, oy, contentW - 20, optH, oid, "option", { opt = opt })
                end
                oy = oy + optH
            end
            rowY = rowY + panelH + 8
        else
            rowY = rowY + 8
        end
    end

    if UI.picker then
        local px, py, pw, ph = contentX, y + 64, contentW, 280
        UI.pickerRect = { x = px, y = py, w = pw, h = ph }
        uiRect(COL.panel, px, py, pw, ph, 40)
        uiRect(COL.border, px, py, pw, ph, 41, false, 1)

        uiLabel(UI.picker.title, COL.title, 16, true, px + 18, py + 14, false, 45)

        local current = pickerColor()
        uiRect(current, px + 18, py + 44, 72, 30, 41)
        uiRect(COL.border, px + 18, py + 44, 72, 30, 42, false, 1)
        uiLabel(string.format("%d, %d, %d", UI.picker.r, UI.picker.g, UI.picker.b),
            COL.text, 12, false, px + 100, py + 54, false, 45)

        local trackW = pw - 160
        local trackX = px + 52
        local channels = { "r", "g", "b" }
        for i, ch in ipairs(channels) do
            local sy = py + 104 + (i - 1) * 42
            uiLabel(string.upper(ch), COL.text, 12, true, px + 18, sy - 4, false, 45)

            local segments = 12
            local segW = trackW / segments
            for s = 0, segments - 1 do
                local v = math.floor(s / (segments - 1) * 255)
                local col
                if ch == "r" then
                    col = Color3.fromRGB(v, UI.picker.g, UI.picker.b)
                elseif ch == "g" then
                    col = Color3.fromRGB(UI.picker.r, v, UI.picker.b)
                else
                    col = Color3.fromRGB(UI.picker.r, UI.picker.g, v)
                end
                uiRect(col, trackX + s * segW, sy, segW + 1, 12, 41)
            end
            uiRect(COL.border, trackX, sy, trackW, 12, 42, false, 1)

            local knobX = trackX + (UI.picker[ch] / 255) * (trackW - 8)
            uiRect(COL.white, knobX, sy - 4, 8, 20, 43)
            uiLabel(tostring(UI.picker[ch]), COL.text, 11, false, trackX + trackW + 12, sy - 2, false, 45)

            UI.picker.tracks[ch] = { x = trackX, w = trackW }
            hit(trackX, sy - 8, trackW, 28, "pick:" .. ch, "slider", { channel = ch })
        end

        local bw, bh = 100, 28
        local bx = px + pw - bw - 18
        local by = py + ph - bh - 10
        uiRect(COL.off, bx, by, bw, bh, 41)
        uiLabel("Close", COL.text, 12, false, bx + bw / 2, by + 8, true, 45)
        hit(bx, by, bw, bh, "pick:close", "pickerclose", {})
    else
        UI.pickerRect = nil
    end
end

-- ============================================================
-- Main loop
-- ============================================================

local function gameFocused()
    if not isrbxactive then
        return true
    end
    local ok, value = pcall(isrbxactive)
    return ok and value and true or (not ok and true) or false
end

local function menuKeyDownNow()
    local ok, value = pcall(iskeypressed, settings.menuKey)
    return ok and value and true or false
end

STATE.cleanup = function()
    clearESP()
    for i = 1, #allDrawings do
        pcall(function()
            allDrawings[i]:Remove()
        end)
    end
    allDrawings = {}
    freeSquares = {}
    freeTexts = {}
    activeSquares = {}
    activeTexts = {}
    UI.squares = {}
    UI.texts = {}
end

updateESP()
layoutMenu()

pcall(function()
    notify("The rake remastered loaded. " .. keyName(settings.menuKey) .. " for menu.", "The rake remastered", 4)
end)

local menuKeyDown = false
local lastPressed = false
local lastWarn = 0

STATE.conn = runService.RenderStepped:Connect(function()
    if not STATE.alive then
        return
    end
    local ok, err = pcall(function()
        local now = tick()
        local focused = gameFocused()
        local mx, my = 0, 0
        if mouse then
            mx = mouse.X
            my = mouse.Y
        end
        local pressed = ismouse1pressed()

        if UI.capturing then
            if focused then
                pollCapture()
            end
        else
            local down = menuKeyDownNow()
            if UI.justBound then
                menuKeyDown = down
                UI.justBound = false
            elseif down and not menuKeyDown and focused then
                menu.visible = not menu.visible
                menu.dragging = false
                UI.hoverId = nil
                if not menu.visible then
                    UI.expanded = nil
                    UI.picker = nil
                    UI.pickerDrag = nil
                end
                layoutMenu()
            end
            menuKeyDown = down
        end

        if menu.visible then
            if not UI.capturing then
                if pressed and not lastPressed and focused then
                    handleClick(mx, my)
                end
                if menu.dragging then
                    if pressed then
                        menu.x = mx - menu.dragX
                        menu.y = my - menu.dragY
                        layoutMenu()
                    else
                        menu.dragging = false
                    end
                end
                if UI.pickerDrag then
                    if pressed then
                        applyPickerMouse(mx)
                    else
                        UI.pickerDrag = nil
                        lastWorldKey = ""
                        updateESP()
                    end
                end
            end
            if focused and not menu.dragging and not UI.capturing and not UI.pickerDrag then
                local hb = topHit(mx, my)
                local id = hb and hb.id or nil
                if id ~= UI.hoverId then
                    UI.hoverId = id
                    layoutMenu()
                end
            end
        else
            menu.dragging = false
            UI.hoverId = nil
        end
        lastPressed = pressed

        updateTimer(now)

        if anyESP() then
            scanWorld(now)
            updatePositions(now)
        end
    end)

    if not ok then
        local now = tick()
        if now - lastWarn > 2 then
            lastWarn = now
            warn("The rake remastered: " .. tostring(err))
        end
    end
end)

while STATE.alive do
    task.wait(1)
end
