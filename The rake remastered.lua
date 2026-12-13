-- Single-instance guard: if a live copy is already running, silently stop.
-- No notify, no cleanup of the working copy -- just refuse to run.
local prev = _G.__rakeRemastered
if prev and prev.alive and (tick() - (prev.lastBeat or 0) < 2) then
    return
end

local STATE = { alive = true, conn = nil, lastBeat = tick() }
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
local MAX_DRAWINGS = 1200

-- Drawing.new is called directly, exactly like the old working script.
-- Wrapping bridge calls in pcall (previous version) is what can deadlock an
-- external executor: the call yields internally and pcall cannot resume it.
local function createDrawing(kind)
    if #allDrawings >= MAX_DRAWINGS then
        return nil
    end
    local obj = Drawing.new(kind)
    if obj then
        allDrawings[#allDrawings + 1] = obj
    end
    return obj
end

local function createTransientDrawing(kind)
    return Drawing.new(kind)
end

-- Same lifecycle as the old working script: an ESP drawing exists only while
-- its target exists, and is really :Remove()d once the target is gone. Keeping
-- hundreds of drawings alive forever is what the old script never did.
local function getSquare()
    return createDrawing("Square")
end

local function getText()
    return createDrawing("Text")
end

local function removeDrawing(obj)
    if not obj then
        return
    end
    obj.Visible = false
    obj:Remove()
    for i = #allDrawings, 1, -1 do
        if allDrawings[i] == obj then
            table.remove(allDrawings, i)
            break
        end
    end
end

local function addBox(color, thickness)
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

-- Each list keeps live entries. A drawing is created ONCE per target and is
-- only removed when that target disappears. There is no rebuild churn during
-- gameplay anymore -- that constant create/remove was what made the external
-- degrade and eventually crash.
local monsterData = {}
local flareData = {}
local crateData = {}
local scrapData = {}
local trapData = {}
local locationData = {}

-- Kept for compatibility with the diffing code; the position pass runs every
-- frame now, exactly like the old working script.
local espDirty = true

-- Removal is queued and drained a few per frame. When a wave of scrap/crates
-- disappears at once, the old code called Drawing:Remove() hundreds of times
-- inside a single frame -- that burst is what could lock the bridge up.
local pendingRemovals = {}
local pendingRemovalCount = 0
local REMOVALS_PER_FRAME = 6

local function queueRemove(obj)
    if not obj then
        return
    end
    obj.Visible = false
    pendingRemovalCount = pendingRemovalCount + 1
    pendingRemovals[pendingRemovalCount] = obj
end

local function flushRemovals(limit)
    local done = 0
    while pendingRemovalCount > 0 and done < limit do
        local obj = pendingRemovals[pendingRemovalCount]
        pendingRemovals[pendingRemovalCount] = nil
        pendingRemovalCount = pendingRemovalCount - 1
        removeDrawing(obj)
        done = done + 1
    end
end

local function releaseSquare(obj)
    queueRemove(obj)
end

local function releaseText(obj)
    queueRemove(obj)
end

local function removeEntryObjects(e)
    releaseSquare(e.box)
    releaseText(e.label)
    releaseText(e.hpLabel)
    releaseText(e.distLabel)
    releaseText(e.itemsLabel)
end

local function clearList(list)
    for i = #list, 1, -1 do
        removeEntryObjects(list[i])
        list[i] = nil
    end
    espDirty = true
end

local function clearESP()
    clearList(monsterData)
    clearList(flareData)
    clearList(crateData)
    clearList(scrapData)
    clearList(trapData)
    clearList(locationData)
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

local timerText = createTransientDrawing("Text")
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

local voltText = createTransientDrawing("Text")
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
            if power:FindFirstChild(item.name) then
                total = total + item.cost
            end
        end
    end
    return total
end

-- Direct reads. pcall around a property read on an instance that lives behind
-- the executor bridge can deadlock the whole script; the old script never
-- wrapped these either.
local function readLevelValue(level)
    if not level then
        return nil
    end
    local text = level.Text
    if type(text) == "string" and text ~= "" then
        return text
    end
    local value = level.Value
    if value ~= nil then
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
    -- Strictly the known path. No recursive FindFirstChild(..., true): that
    -- walks the tree through the external bridge and can block the whole
    -- script for seconds (or hang it) when the tool contains many children.
    return node
end

local function findVoltTool(container)
    if not container then
        return nil
    end
    local direct = container:FindFirstChild("Voltmeter")
    if direct then
        return direct
    end
    -- Direct children only. A recursive FindFirstChild("Voltmeter", true)
    -- walked the whole player/PlayerGui tree through the external bridge and
    -- could block the script for seconds (or hang it) -- it is gone.
    local children = container:GetChildren()
    for i = 1, #children do
        local child = children[i]
        local name = child.Name
        if type(name) == "string" and string.find(string.lower(name), "volt", 1, true) then
            return child
        end
    end
    return nil
end

-- Cache the resolved Level label per player so we do not traverse the
-- instance tree every half-second.
local voltCache = {}

local function readVoltFrom(container)
    local tool = findVoltTool(container)
    if not tool then
        return nil, nil
    end
    local level = findVoltLevel(tool)
    local text = readLevelValue(level)
    if text ~= nil then
        text = tostring(text):gsub("%s+$", "")
        if text ~= "" then
            return text, level
        end
    end
    return nil, nil
end

local function voltsForPlayer(plr)
    local now = tick()
    local cache = voltCache[plr]
    if cache then
        local level = cache.level
        if level and level.Parent then
            local text = readLevelValue(level)
            if text ~= nil then
                text = tostring(text):gsub("%s+$", "")
                if text ~= "" then
                    return text
                end
            end
            cache.level = nil
        elseif cache.missAt and now - cache.missAt < 5 then
            return nil
        end
    end

    local text, level = readVoltFrom(plr:FindFirstChild("Backpack"))
    if not text then
        text, level = readVoltFrom(plr.Character)
    end
    if text then
        voltCache[plr] = { level = level }
        return text
    end
    voltCache[plr] = { missAt = now }
    return nil
end

local lastTimerAt = 0
local lastVoltAt = 0
local lastTimerX = nil
local lastVoltX = nil
local lastVoltY = nil

local function pruneVoltCache()
    for plr in pairs(voltCache) do
        if not plr.Parent then
            voltCache[plr] = nil
        end
    end
end

local cachedViewport = nil
local lastViewportAt = 0

local function updateTimer(now)
    if now - lastViewportAt >= 1 then
        lastViewportAt = now
        cachedViewport = camera and camera.ViewportSize
    end
    local viewport = cachedViewport
    local centerX = viewport and viewport.X / 2 or 0

    if timerText then
        if settings.timer then
            if viewport and lastTimerX ~= centerX then
                lastTimerX = centerX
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
            local y = settings.timer and 44 or 20
            if viewport and (lastVoltX ~= centerX or lastVoltY ~= y) then
                lastVoltX = centerX
                lastVoltY = y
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

local MAX_CRATES = 24
local MAX_SCRAP = 60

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

-- ---------------- entry factories ----------------

local function addMonsterEntry(t)
    local rakeColor = getColor("rakeColor", COL.red)
    local box, label, hpLabel, distLabel
    if settings.rakeBox then
        box = addBox(rakeColor, 2)
    end
    if settings.rakeName then
        label = addText("Rake", rakeColor, 14, true, true)
    end
    if settings.rakeHP then
        hpLabel = addText("HP: " .. tostring(math.floor(t.humanoid.Health)), COL.white, 12, true, true)
    end
    if settings.rakeDist then
        distLabel = addText("", COL.white, 11, false, true)
    end
    return { box = box, label = label, hpLabel = hpLabel, distLabel = distLabel,
             part = t.part, humanoid = t.humanoid, c = {} }
end

local function addFlareEntry(t)
    local flareColor = getColor("flareColor", COL.orange)
    local box, distLabel
    if settings.flareBox then
        box = addBox(flareColor, 2)
    end
    local label = addText("Flare Gun", flareColor, 11, true, true)
    if settings.flareDist then
        distLabel = addText("", flareColor, 10, false, true)
    end
    return { box = box, label = label, distLabel = distLabel, part = t.part, c = {} }
end

local function addCrateEntry(t)
    local crate = t.crate
    local crateColor = getColor("crateColor", COL.brown)
    local box, itemsLabel, distLabel
    local itemsText = ""
    if settings.crateBox then
        box = addBox(crateColor, 2)
    end
    local label = addText("Crate", crateColor, 14, true, true)
    if settings.crateItems then
        itemsLabel = addText("", Color3.fromRGB(200, 200, 200), 10, false, true)
        local folder = crate:FindFirstChild("Items_Folder")
        if folder then
            local names = {}
            for _, item in ipairs(folder:GetChildren()) do
                names[#names + 1] = item.Name
            end
            if #names > 0 then
                itemsText = table.concat(names, ", ")
                itemsLabel.Text = itemsText
            end
        end
    end
    if settings.crateDist then
        distLabel = addText("", COL.white, 10, false, true)
    end
    return { box = box, label = label, itemsLabel = itemsLabel, itemsText = itemsText,
             crate = crate, distLabel = distLabel, part = t.part, c = {} }
end

local function addScrapEntry(t)
    local scrapColor = getColor("scrapColor", COL.brown)
    local label = addText("Scrap", scrapColor, 11, true, true)
    local distLabel
    if settings.scrapDist then
        distLabel = addText("", COL.white, 10, false, true)
    end
    return { label = label, distLabel = distLabel, part = t.part, c = {} }
end

local function addTrapEntry(t)
    local trapColor = getColor("trapColor", COL.silver)
    local box, distLabel
    if settings.trapBox then
        box = addBox(trapColor, 2)
    end
    local label = addText("Trap", trapColor, 12, true, true)
    if settings.trapDist then
        distLabel = addText("", trapColor, 10, false, true)
    end
    return { box = box, label = label, distLabel = distLabel, part = t.part, c = {} }
end

local function addLocationEntry(t)
    local loc = t.loc
    local color = getColor(loc.colorKey, Color3.fromRGB(110, 165, 255))
    local label = addText(loc.label, color, 12, true, true)
    return { label = label, part = t.part, c = {} }
end

-- ---------------- target collection ----------------

local function collectMonster()
    local list = {}
    if not settings.rake then
        return list
    end
    local rake = game.Workspace:FindFirstChild("Rake")
    if not rake then
        return list
    end
    local rootPart = rake:FindFirstChild("HumanoidRootPart")
    local humanoid = rake:FindFirstChildWhichIsA("Humanoid")
    if rootPart and humanoid then
        list[1] = { part = rootPart, humanoid = humanoid }
    end
    return list
end

local function collectFlare()
    local list = {}
    if not settings.flare then
        return list
    end
    local flare = game.Workspace:FindFirstChild("FlareGunPickUp")
    local part = flare and partOf(flare)
    if part then
        list[1] = { part = part }
    end
    return list
end

local function collectCrates()
    local list = {}
    if not settings.crates then
        return list
    end
    local debris = game.Workspace:FindFirstChild("Debris")
    local supplyCrates = debris and debris:FindFirstChild("SupplyCrates")
    if not supplyCrates then
        return list
    end
    for _, crate in ipairs(supplyCrates:GetChildren()) do
        if #list >= MAX_CRATES then
            break
        end
        if crate:IsA("Model") and crate.Name == "Box" then
            local part = partOf(crate)
            if part then
                list[#list + 1] = { part = part, crate = crate }
            end
        end
    end
    return list
end

local function collectScrap()
    local list = {}
    if not settings.scrap then
        return list
    end
    local filter = game.Workspace:FindFirstChild("Filter")
    local scrapSpawns = filter and filter:FindFirstChild("ScrapSpawns")
    if not scrapSpawns then
        return list
    end
    for _, child in ipairs(scrapSpawns:GetChildren()) do
        if #list >= MAX_SCRAP then
            break
        end
        if string.find(child.Name, "ItemSpawn", 1, true) then
            for _, item in ipairs(child:GetChildren()) do
                if #list >= MAX_SCRAP then
                    break
                end
                if string.find(item.Name, "Scrap", 1, true) then
                    local part = partOf(item)
                    if part then
                        list[#list + 1] = { part = part }
                    end
                end
            end
        end
    end
    return list
end

local function collectTraps()
    local list = {}
    if not settings.traps then
        return list
    end
    local debris = game.Workspace:FindFirstChild("Debris")
    local traps = debris and debris:FindFirstChild("Traps")
    local trapModel = traps and traps:FindFirstChild("RakeTrapModel")
    local part = trapModel and partOf(trapModel)
    if part then
        list[1] = { part = part }
    end
    return list
end

local function collectLocations()
    local list = {}
    for _, loc in ipairs(LOCATIONS) do
        if settings[loc.key] then
            local inst = resolvePath(loc.path)
            local part = inst and partOf(inst)
            if part then
                list[#list + 1] = { part = part, loc = loc }
            end
        end
    end
    return list
end

-- ---------------- rebuild-on-change ----------------
-- Same mechanism as the old working script: count the targets and rebuild a
-- category only when that count changes (or one of its tracked parts is gone).
-- There are no instance-keyed tables here anymore. Comparing Instance
-- userdata as table keys is exactly the kind of thing that goes through the
-- executor bridge and can stall the whole script.
local function entryBroken(e)
    local part = e.part
    return part == nil or part.Parent == nil
end

local function listBroken(list)
    for i = 1, #list do
        if entryBroken(list[i]) then
            return true
        end
    end
    return false
end

local function rebuildList(list, targets, addFn)
    clearList(list)
    for i = 1, #targets do
        local e = addFn(targets[i])
        if e then
            list[#list + 1] = e
        end
    end
end

local function updateESP()
    clearESP()
    rebuildList(monsterData, collectMonster(), addMonsterEntry)
    rebuildList(flareData, collectFlare(), addFlareEntry)
    rebuildList(crateData, collectCrates(), addCrateEntry)
    rebuildList(scrapData, collectScrap(), addScrapEntry)
    rebuildList(trapData, collectTraps(), addTrapEntry)
    rebuildList(locationData, collectLocations(), addLocationEntry)
end
-- Pre-built strings avoid allocating a new "12m" every refresh.
local DIST_TEXT = {}
for i = 0, 400 do
    DIST_TEXT[i] = i .. "m"
end

-- A NaN or absurd coordinate would be passed straight into the external's
-- renderer, which can lock it up. Reject anything that is not a sane world
-- position before WorldToScreen / Drawing.Position ever see it.
-- part.Position can return nil for an instance that is being destroyed at
-- that exact moment (seen as "attempt to index nil with 'X'"). A NaN Vector3
-- is a safe stand-in: sanePos rejects it, so the entry is simply hidden.
local NO_POS = Vector3.new(0 / 0, 0 / 0, 0 / 0)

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

-- ------------------------------------------------------------
-- Projection is done in pure Lua now. Calling WorldToScreen from the
-- external bridge froze the whole overlay after ~13 minutes of steady use
-- (proved by an isolated test: 270k calls, then dead). The camera is read
-- once per ESP update, then every object is projected with plain math.
-- ------------------------------------------------------------
local camX, camY, camZ = 0, 0, 0
local lookX, lookY, lookZ = 0, 0, -1
local rightX, rightY, rightZ = 1, 0, 0
local upX, upY, upZ = 0, 1, 0
local viewX, viewY = 1920, 1080
local tanHalf = 0.5
local tanAspect = 0.8
local fovDeg = 70

local function refreshCamera()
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

local function screenNow(pos)
    if not sanePos(pos) then
        return nil, nil, false
    end
    return projectPoint(pos.X, pos.Y, pos.Z)
end

local lastDistAt = 0

-- Plain scalar math: subtracting two Vector3s for a distance allocated a new
-- userdata for every entity every frame. That constant churn was piling garbage
-- into the external over a long session.
local function dist3(ax, ay, az, bx, by, bz)
    local dx, dy, dz = ax - bx, ay - by, az - bz
    return math.sqrt(dx * dx + dy * dy + dz * dz)
end

-- Exactly like the old working script: write every frame. Delta skipping was
-- making the ESP visibly step/pause, so it is gone.
local function putPos(obj, c, i, x, y)
    if obj then
        obj.Position = Vector2.new(x, y)
    end
end

local function putSize(obj, c, i, w, h)
    if obj then
        obj.Size = Vector2.new(w, h)
    end
end

local function putVis(obj, c, i, visible)
    if obj then
        obj.Visible = visible
    end
end

local lastPosAt = 0

local function updatePositions(now)
    now = now or tick()
    -- The overlay can call this at 1000+ Hz. ESP updates at 120 Hz: smooth to
    -- the eye and still ~10x less bridge traffic than per-frame updates.
    -- (WorldToScreen was removed entirely; projection is pure Lua.)
    if now - lastPosAt < 1 / 120 then
        return
    end
    lastPosAt = now
    local updateDist = (now - lastDistAt) >= 0.2
    if updateDist then
        lastDistAt = now
    end
    camera = game.Workspace.CurrentCamera or camera
    if not camera then
        return
    end
    refreshCamera()
    local char = player and player.Character
    local playerPart = char and char:FindFirstChild("HumanoidRootPart")
    local playerPos = playerPart and playerPart.Position
    local playerX, playerY, playerZ
    if playerPos then
        playerX, playerY, playerZ = playerPos.X, playerPos.Y, playerPos.Z
    end

    for _, data in ipairs(monsterData) do
        local part = data.part
        local box, label, hpLabel, distLabel = data.box, data.label, data.hpLabel, data.distLabel
        local c = data.c
        if part and part.Parent then
            local pos = part.Position or NO_POS
            local px, py, pz = pos.X, pos.Y, pos.Z
            local sx, sy, onScreen = screenNow(pos)
            if onScreen and sx then
                local size = math.clamp(1500 / math.max(dist3(camX, camY, camZ, px, py, pz), 1), 20, 120)
                local hasBox = box ~= nil
                local labelY = sy - (hasBox and size / 2 or 0) - 6
                local hpY, distY
                if hasBox then
                    hpY = sy + size / 2 + 8
                    distY = sy + size / 2 + 24
                else
                    hpY = labelY + 16
                    distY = hpY + 14
                end
                putPos(box, c, 1, sx - size / 2, sy - size / 2)
                putSize(box, c, 3, size, size)
                putVis(box, c, 5, true)
                putPos(label, c, 6, sx, labelY)
                putVis(label, c, 8, true)
                if hpLabel then
                    local humanoid = data.humanoid
                    if humanoid then
                        local hp = math.floor(humanoid.Health)
                        if data.hpVal ~= hp then
                            data.hpVal = hp
                            hpLabel.Text = "HP: " .. tostring(hp)
                        end
                        putPos(hpLabel, c, 9, sx, hpY)
                        putVis(hpLabel, c, 11, true)
                    else
                        putVis(hpLabel, c, 11, false)
                    end
                end
                if distLabel then
                    if playerPos then
                        if updateDist or not data.distInt then
                            local distInt = math.floor(dist3(playerX, playerY, playerZ, px, py, pz) + 0.5)
                            if data.distInt ~= distInt then
                                data.distInt = distInt
                                distLabel.Text = DIST_TEXT[distInt] or (tostring(distInt) .. "m")
                            end
                        end
                        putPos(distLabel, c, 12, sx, distY)
                        putVis(distLabel, c, 14, true)
                    else
                        putVis(distLabel, c, 14, false)
                    end
                end
            else
                putVis(box, c, 5, false)
                putVis(label, c, 8, false)
                putVis(hpLabel, c, 11, false)
                putVis(distLabel, c, 14, false)
            end
        else
            putVis(box, c, 5, false)
            putVis(label, c, 8, false)
            putVis(hpLabel, c, 11, false)
            putVis(distLabel, c, 14, false)
        end
    end

    for _, data in ipairs(flareData) do
        local part = data.part
        local box, label, distLabel = data.box, data.label, data.distLabel
        local c = data.c
        if part and part.Parent then
            local pos = part.Position or NO_POS
            local px, py, pz = pos.X, pos.Y, pos.Z
            local sx, sy, onScreen = screenNow(pos)
            if onScreen and sx then
                local size = math.clamp(700 / math.max(dist3(camX, camY, camZ, px, py, pz), 1), 10, 46)
                local hasBox = box ~= nil
                local labelY = sy - (hasBox and size / 2 or 0) - 12
                local distY
                if hasBox then
                    distY = sy + size / 2 + 10
                else
                    distY = labelY + 14
                end
                putPos(box, c, 1, sx - size / 2, sy - size / 2)
                putSize(box, c, 3, size, size)
                putVis(box, c, 5, true)
                putPos(label, c, 6, sx, labelY)
                putVis(label, c, 8, true)
                if distLabel then
                    if playerPos then
                        if updateDist or not data.distInt then
                            local distInt = math.floor(dist3(playerX, playerY, playerZ, px, py, pz) + 0.5)
                            if data.distInt ~= distInt then
                                data.distInt = distInt
                                distLabel.Text = DIST_TEXT[distInt] or (tostring(distInt) .. "m")
                            end
                        end
                        putPos(distLabel, c, 12, sx, distY)
                        putVis(distLabel, c, 14, true)
                    else
                        putVis(distLabel, c, 14, false)
                    end
                end
            else
                putVis(box, c, 5, false)
                putVis(label, c, 8, false)
                putVis(distLabel, c, 14, false)
            end
        else
            putVis(box, c, 5, false)
            putVis(label, c, 8, false)
            putVis(distLabel, c, 14, false)
        end
    end

    for _, data in ipairs(crateData) do
        local part = data.part
        local box, label, itemsLabel, distLabel = data.box, data.label, data.itemsLabel, data.distLabel
        local c = data.c
        if part and part.Parent then
            local pos = part.Position or NO_POS
            local px, py, pz = pos.X, pos.Y, pos.Z
            local sx, sy, onScreen = screenNow(pos)
            if onScreen and sx then
                local size = math.clamp(1500 / math.max(dist3(camX, camY, camZ, px, py, pz), 1), 15, 80)
                local hasBox = box ~= nil
                local labelY = sy - (hasBox and size / 2 or 0) - 18
                local itemsY, distY
                if hasBox then
                    itemsY = sy + size / 2 + 8
                    distY = sy + size / 2 + 24
                else
                    itemsY = labelY + 16
                    distY = itemsY + 14
                end
                putPos(box, c, 1, sx - size / 2, sy - size / 2)
                putSize(box, c, 3, size, size)
                putVis(box, c, 5, true)
                putPos(label, c, 6, sx, labelY)
                putVis(label, c, 8, true)
                if itemsLabel then
                    if itemsLabel.Text ~= "" then
                        putPos(itemsLabel, c, 15, sx, itemsY)
                        putVis(itemsLabel, c, 17, true)
                    else
                        putVis(itemsLabel, c, 17, false)
                    end
                end
                if distLabel then
                    if playerPos then
                        if updateDist or not data.distInt then
                            local distInt = math.floor(dist3(playerX, playerY, playerZ, px, py, pz) + 0.5)
                            if data.distInt ~= distInt then
                                data.distInt = distInt
                                distLabel.Text = DIST_TEXT[distInt] or (tostring(distInt) .. "m")
                            end
                        end
                        putPos(distLabel, c, 12, sx, distY)
                        putVis(distLabel, c, 14, true)
                    else
                        putVis(distLabel, c, 14, false)
                    end
                end
            else
                putVis(box, c, 5, false)
                putVis(label, c, 8, false)
                putVis(itemsLabel, c, 17, false)
                putVis(distLabel, c, 14, false)
            end
        else
            putVis(box, c, 5, false)
            putVis(label, c, 8, false)
            putVis(itemsLabel, c, 17, false)
            putVis(distLabel, c, 14, false)
        end
    end

    for _, data in ipairs(scrapData) do
        local part = data.part
        local label, distLabel = data.label, data.distLabel
        local c = data.c
        if part and part.Parent then
            local pos = part.Position or NO_POS
            local px, py, pz = pos.X, pos.Y, pos.Z
            local sx, sy, onScreen = screenNow(pos)
            if onScreen and sx then
                putPos(label, c, 6, sx, sy + 15)
                putVis(label, c, 8, true)
                if distLabel then
                    if playerPos then
                        if updateDist or not data.distInt then
                            local distInt = math.floor(dist3(playerX, playerY, playerZ, px, py, pz) + 0.5)
                            if data.distInt ~= distInt then
                                data.distInt = distInt
                                distLabel.Text = DIST_TEXT[distInt] or (tostring(distInt) .. "m")
                            end
                        end
                        putPos(distLabel, c, 12, sx, sy + 30)
                        putVis(distLabel, c, 14, true)
                    else
                        putVis(distLabel, c, 14, false)
                    end
                end
            else
                putVis(label, c, 8, false)
                putVis(distLabel, c, 14, false)
            end
        else
            putVis(label, c, 8, false)
            putVis(distLabel, c, 14, false)
        end
    end

    for _, data in ipairs(trapData) do
        local part = data.part
        local box, label, distLabel = data.box, data.label, data.distLabel
        local c = data.c
        if part and part.Parent then
            local pos = part.Position or NO_POS
            local px, py, pz = pos.X, pos.Y, pos.Z
            local sx, sy, onScreen = screenNow(pos)
            if onScreen and sx then
                local size = math.clamp(800 / math.max(dist3(camX, camY, camZ, px, py, pz), 1), 16, 50)
                local hasBox = box ~= nil
                local labelY = sy - (hasBox and size / 2 or 0) - 14
                local distY
                if hasBox then
                    distY = sy + size / 2 + 10
                else
                    distY = labelY + 14
                end
                putPos(box, c, 1, sx - size / 2, sy - size / 2)
                putSize(box, c, 3, size, size)
                putVis(box, c, 5, true)
                putPos(label, c, 6, sx, labelY)
                putVis(label, c, 8, true)
                if distLabel then
                    if playerPos then
                        if updateDist or not data.distInt then
                            local distInt = math.floor(dist3(playerX, playerY, playerZ, px, py, pz) + 0.5)
                            if data.distInt ~= distInt then
                                data.distInt = distInt
                                distLabel.Text = DIST_TEXT[distInt] or (tostring(distInt) .. "m")
                            end
                        end
                        putPos(distLabel, c, 12, sx, distY)
                        putVis(distLabel, c, 14, true)
                    else
                        putVis(distLabel, c, 14, false)
                    end
                end
            else
                putVis(box, c, 5, false)
                putVis(label, c, 8, false)
                putVis(distLabel, c, 14, false)
            end
        else
            putVis(box, c, 5, false)
            putVis(label, c, 8, false)
            putVis(distLabel, c, 14, false)
        end
    end

    for _, data in ipairs(locationData) do
        local part = data.part
        local label = data.label
        local c = data.c
        if part and part.Parent then
            local pos = part.Position or NO_POS
            local px, py, pz = pos.X, pos.Y, pos.Z
            local sx, sy, onScreen = screenNow(pos)
            if onScreen and sx then
                putPos(label, c, 6, sx, sy)
                putVis(label, c, 8, true)
            else
                putVis(label, c, 8, false)
            end
        else
            putVis(label, c, 8, false)
        end
    end
end

local lastScanAt = 0
local scanInterval = 0.5
-- Cheap counters: names only, exactly like the per-frame checks the old
-- script did. No part resolving and no recursive searches in here, so a scan
-- costs a handful of bridge reads no matter how big the world is.
local function countCrates()
    local debris = game.Workspace:FindFirstChild("Debris")
    local supplyCrates = debris and debris:FindFirstChild("SupplyCrates")
    if not supplyCrates then
        return 0
    end
    local n = 0
    for _, crate in ipairs(supplyCrates:GetChildren()) do
        if crate.Name == "Box" then
            n = n + 1
            if n >= MAX_CRATES then
                break
            end
        end
    end
    return n
end

local function countScrap()
    local filter = game.Workspace:FindFirstChild("Filter")
    local scrapSpawns = filter and filter:FindFirstChild("ScrapSpawns")
    if not scrapSpawns then
        return 0
    end
    local n = 0
    for _, child in ipairs(scrapSpawns:GetChildren()) do
        if string.find(child.Name, "ItemSpawn", 1, true) then
            for _, item in ipairs(child:GetChildren()) do
                if string.find(item.Name, "Scrap", 1, true) then
                    n = n + 1
                    if n >= MAX_SCRAP then
                        return n
                    end
                end
            end
        end
    end
    return n
end

local function locationSig()
    local sig = 0
    for i = 1, #LOCATIONS do
        local loc = LOCATIONS[i]
        if settings[loc.key] and resolvePath(loc.path) then
            sig = sig + 2 ^ (i - 1)
        end
    end
    return sig
end

local lastCrateCount = -1
local lastScrapCount = -1
local lastLocationSig = -1
local lastFlareOn = nil
local lastTrapOn = nil
local lastRakeOn = nil

local function scanWorld(now)
    if not anyESP() then
        return
    end
    if now - lastScanAt < scanInterval then
        return
    end
    lastScanAt = now

    if settings.rake then
        local on = game.Workspace:FindFirstChild("Rake") ~= nil
        if on ~= lastRakeOn or listBroken(monsterData) then
            lastRakeOn = on
            rebuildList(monsterData, collectMonster(), addMonsterEntry)
        end
    elseif #monsterData > 0 then
        clearList(monsterData)
        lastRakeOn = nil
    end

    if settings.flare then
        local on = game.Workspace:FindFirstChild("FlareGunPickUp") ~= nil
        if on ~= lastFlareOn or listBroken(flareData) then
            lastFlareOn = on
            rebuildList(flareData, collectFlare(), addFlareEntry)
        end
    elseif #flareData > 0 then
        clearList(flareData)
        lastFlareOn = nil
    end

    if settings.traps then
        local debris = game.Workspace:FindFirstChild("Debris")
        local traps = debris and debris:FindFirstChild("Traps")
        local on = traps ~= nil and traps:FindFirstChild("RakeTrapModel") ~= nil
        if on ~= lastTrapOn or listBroken(trapData) then
            lastTrapOn = on
            rebuildList(trapData, collectTraps(), addTrapEntry)
        end
    elseif #trapData > 0 then
        clearList(trapData)
        lastTrapOn = nil
    end

    if anyLocation() then
        local sig = locationSig()
        if sig ~= lastLocationSig or listBroken(locationData) then
            lastLocationSig = sig
            rebuildList(locationData, collectLocations(), addLocationEntry)
        end
    elseif #locationData > 0 then
        clearList(locationData)
        lastLocationSig = -1
    end

    if settings.crates then
        local n = countCrates()
        if n ~= lastCrateCount or listBroken(crateData) then
            lastCrateCount = n
            rebuildList(crateData, collectCrates(), addCrateEntry)
        end
    elseif #crateData > 0 then
        clearList(crateData)
        lastCrateCount = -1
    end

    if settings.scrap then
        local n = countScrap()
        if n ~= lastScrapCount or listBroken(scrapData) then
            lastScrapCount = n
            rebuildList(scrapData, collectScrap(), addScrapEntry)
        end
    elseif #scrapData > 0 then
        clearList(scrapData)
        lastScrapCount = -1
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
    prevS = 0,
    prevT = 0,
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

local function destroyUI()
    for i = 1, #UI.squares do
        local obj = UI.squares[i]
        if obj then
            obj:Remove()
        end
    end
    for i = 1, #UI.texts do
        local obj = UI.texts[i]
        if obj then
            obj:Remove()
        end
    end
    UI.squares = {}
    UI.texts = {}
    UI.usedS = 0
    UI.usedT = 0
    UI.prevS = 0
    UI.prevT = 0
    UI.hitboxes = {}
    UI.hoverId = nil
    UI.pickerRect = nil
end

-- Menu drawings live for the whole session and are only hidden/shown. Creating
-- and destroying hundreds of Drawing objects every time the menu opens was
-- piling work up inside the external, which is what made it slower over time.
-- Each property is also only written when it actually changed (gui.lua does
-- the same): moving the mouse over the menu no longer rewrites every object.
local UICache = setmetatable({}, { __mode = "k" })

local function uiCacheEntry(obj)
    local c = UICache[obj]
    if not c then
        c = {}
        UICache[obj] = c
    end
    return c
end

local function uiSet(obj, field, value)
    local c = uiCacheEntry(obj)
    if c[field] ~= value then
        c[field] = value
        obj[field] = value
    end
end

local function uiSetPos(obj, x, y)
    local c = uiCacheEntry(obj)
    if c.px ~= x or c.py ~= y then
        c.px, c.py = x, y
        obj.Position = Vector2.new(x, y)
    end
end

local function uiSetSize(obj, w, h)
    local c = uiCacheEntry(obj)
    if c.pw ~= w or c.ph ~= h then
        c.pw, c.ph = w, h
        obj.Size = Vector2.new(w, h)
    end
end

local function uiSquare(color, z, filled, thickness)
    UI.usedS = UI.usedS + 1
    local obj = UI.squares[UI.usedS]
    if not obj then
        obj = createTransientDrawing("Square")
        UI.squares[UI.usedS] = obj
    end
    if obj then
        uiSet(obj, "Color", color)
        uiSet(obj, "Filled", filled ~= false)
        uiSet(obj, "Thickness", thickness or 1)
        uiSet(obj, "Outline", false)
        uiSet(obj, "ZIndex", z or 10)
        uiSet(obj, "Visible", true)
    end
    return obj
end

local function uiText(text, color, size, bold, center, z)
    UI.usedT = UI.usedT + 1
    local obj = UI.texts[UI.usedT]
    if not obj then
        obj = createTransientDrawing("Text")
        UI.texts[UI.usedT] = obj
    end
    if obj then
        uiSet(obj, "Text", text or "")
        uiSet(obj, "Color", color)
        uiSet(obj, "Outline", false)
        uiSet(obj, "Font", bold and Drawing.Fonts.SystemBold or Drawing.Fonts.System)
        uiSet(obj, "Size", size or 12)
        uiSet(obj, "Center", center and true or false)
        uiSet(obj, "ZIndex", z or 30)
        uiSet(obj, "Visible", true)
    end
    return obj
end

local function beginUI()
    UI.prevS = UI.usedS
    UI.prevT = UI.usedT
    UI.usedS = 0
    UI.usedT = 0
    UI.hitboxes = {}
end

-- Objects from the previous layout that the new one did not reuse are simply
-- hidden at the end. No hide-everything pass on each redraw.
local function finishUI()
    for i = UI.usedS + 1, UI.prevS do
        local obj = UI.squares[i]
        if obj then
            uiSet(obj, "Visible", false)
        end
    end
    for i = UI.usedT + 1, UI.prevT do
        local obj = UI.texts[i]
        if obj then
            uiSet(obj, "Visible", false)
        end
    end
    UI.prevS = UI.usedS
    UI.prevT = UI.usedT
end

-- Closing the menu only hides the drawings. They stay allocated and are reused
-- on the next open, exactly like the pooled menu in gui.lua.
local function hideUI()
    for i = 1, #UI.squares do
        local obj = UI.squares[i]
        if obj then
            uiSet(obj, "Visible", false)
        end
    end
    for i = 1, #UI.texts do
        local obj = UI.texts[i]
        if obj then
            uiSet(obj, "Visible", false)
        end
    end
    UI.usedS = 0
    UI.usedT = 0
    UI.prevS = 0
    UI.prevT = 0
    UI.hitboxes = {}
    UI.hoverId = nil
    UI.picker = nil
    UI.pickerDrag = nil
end

local function uiRect(color, x, y, w, h, z, filled, thickness)
    local obj = uiSquare(color, z, filled, thickness)
    if obj then
        uiSetPos(obj, x, y)
        uiSetSize(obj, w, h)
    end
    return obj
end

local function uiLabel(text, color, size, bold, x, y, center, z)
    local obj = uiText(text, color, size, bold, center, z)
    if obj then
        uiSetPos(obj, x, y)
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
    -- No file write here: this runs on every mouse move. Settings are saved
    -- once the drag ends.
    layoutMenu()
end

local function startCapture()
    UI.capturing = true
    UI.captureIgnore = {}
    for _, vk in ipairs(CAPTURE_KEYS) do
        if iskeypressed(vk) then
            UI.captureIgnore[vk] = true
        end
    end
    UI.status = "Press any key, Esc to cancel"
    layoutMenu()
end

local function pollCapture()
    for _, vk in ipairs(CAPTURE_KEYS) do
        local down = iskeypressed(vk)
        if down then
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
    updateESP()
end

local function resetToDefaults()
    for key, value in pairs(defaults) do
        settings[key] = value
    end
    saveSettings()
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
        saveSettings()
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
            UI.picker = nil
            UI.pickerDrag = nil
            -- Hide the menu drawings and keep them for reuse.
            hideUI()
            return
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
        finishUI()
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

    finishUI()
end

-- ============================================================
-- Main loop
-- ============================================================

local function menuKeyDownNow()
    return iskeypressed(settings.menuKey) and true or false
end

STATE.cleanup = function()
    clearESP()
    destroyUI()
    if timerText then
        pcall(function()
            timerText:Remove()
        end)
    end
    if voltText then
        pcall(function()
            voltText:Remove()
        end)
    end
    for i = 1, #allDrawings do
        allDrawings[i]:Remove()
    end
    allDrawings = {}
end

updateESP()
-- Menu drawings are NOT created here: while you play with the menu closed the
-- overlay then holds zero menu Drawing objects, exactly like the old script.
-- layoutMenu() runs the first time the menu is opened.

pcall(function()
    notify("The rake remastered loaded. " .. keyName(settings.menuKey) .. " for menu.", "The rake remastered", 4)
end)

local menuKeyDown = false
local lastPressed = false
local lastInputAt = 0
local lastCaptureAt = 0

-- Named (not a per-frame closure) so the hot path allocates nothing.
local function onRender()
    if not STATE.alive then
        return
    end
    local now = tick()
    STATE.lastBeat = now

    -- Exactly like the other working menu in this folder: mouse and clicks
    -- every frame while the menu is open. Only the toggle key is sampled at
    -- 20 Hz while playing, and the ESP itself runs every frame regardless.
    local menuOpen = menu.visible or UI.capturing
    local focused, down, polled = true, false, false
    if menuOpen or (now - lastInputAt >= 0.05) then
        lastInputAt = now
        polled = true
        down = menuKeyDownNow()
    end
    local pressed, mx, my = false, 0, 0
    if menuOpen then
        pressed = ismouse1pressed()
        if mouse then
            mx = mouse.X
            my = mouse.Y
        end
    end

    if UI.capturing then
        -- ~30 Hz: key capture scans ~245 virtual keys per pass, doing that
        -- every frame is pure bridge traffic.
        if focused and now - lastCaptureAt >= 0.03 then
            lastCaptureAt = now
            pollCapture()
        end
    else
        if UI.justBound then
            if polled then
                menuKeyDown = down
                UI.justBound = false
            end
        elseif polled and down and not menuKeyDown and focused then
            menu.visible = not menu.visible
            menu.dragging = false
            UI.hoverId = nil
            if menu.visible then
                layoutMenu()
            else
                UI.expanded = nil
                UI.picker = nil
                UI.pickerDrag = nil
                -- Hide the menu drawings instead of destroying them: repeated
                -- Drawing.new/Remove on every open/close was slowly loading
                -- the external up. They are reused next time.
                hideUI()
            end
        end
        if polled then
            menuKeyDown = down
        end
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
                    saveSettings()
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

    if pendingRemovalCount > 0 then
        -- Small trickle normally; if a lot is queued (map change, all ESP was
        -- cleared) drain faster so nothing invisible lingers for seconds.
        local limit = REMOVALS_PER_FRAME + math.floor(pendingRemovalCount / 25)
        flushRemovals(limit)
    end
end

STATE.conn = runService.RenderStepped:Connect(onRender)
