local PLACE_ID = 443406476

local okPlace, placeId = pcall(function()
    return game.PlaceId
end)
if not okPlace or tonumber(placeId) ~= PLACE_ID then
    pcall(function()
        notify("This script only works in Project Lazarus.", "Wrong game", 4)
    end)
    return
end

local RunService = game:GetService("RunService")
local workspaceService = game:GetService("Workspace")
local player = game:GetService("Players").LocalPlayer
local mouse = player and player:GetMouse()

local CRUMB_FILE = "projectlazarus_crash_trail.txt"
local crumbBuffer = {}
local crumbReady = false
local crumbJob = "?"
local crumbLast = nil

local function crumb(step)
    if not crumbReady then
        return
    end
    local text = tostring(step)
    if text == crumbLast then
        return
    end
    crumbLast = text
    pcall(function()
        local okStamp, stamp = pcall(os.date, "%m-%d %H:%M:%S")
        crumbBuffer[#crumbBuffer + 1] = (okStamp and stamp or "?") .. "  " .. crumbJob .. "  " .. string.sub(text, 1, 150)
        local from = #crumbBuffer - 299
        if from < 1 then
            from = 1
        end
        local out = {}
        for i = from, #crumbBuffer do
            out[#out + 1] = crumbBuffer[i]
        end
        writefile(CRUMB_FILE, table.concat(out, "\n") .. "\n")
        if #crumbBuffer > 300 then
            crumbBuffer = out
        end
    end)
end

pcall(function()
    local okJob, job = pcall(function()
        return game.JobId
    end)
    if okJob and type(job) == "string" then
        crumbJob = string.sub(job, 1, 8)
    end
    local okRead, body = pcall(function()
        return readfile(CRUMB_FILE)
    end)
    if okRead and type(body) == "string" then
        for line in string.gmatch(body, "[^\n]+") do
            crumbBuffer[#crumbBuffer + 1] = line
        end
        if #crumbBuffer > 300 then
            local kept = {}
            for i = #crumbBuffer - 299, #crumbBuffer do
                kept[#kept + 1] = crumbBuffer[i]
            end
            crumbBuffer = kept
        end
    end
    crumbReady = true
end)

pcall(function()
    _G.__projectLazarusCrumb = crumb
end)

local espState = nil

local function setEspState(state)
    if state == espState then
        return
    end
    espState = state
    crumb("esp: " .. state)
end

crumb("load: start")

local settings = {
    mysteryBox = false,
    weapon = false,
    player = false,
    hints = false,
}

local REFRESH_INTERVAL = 0.5

local MENU_X, MENU_Y = 20, 20
local MENU_W = 230
local TITLE_H = 34
local ROW_H = 28
local PAD = 8
local BOX_SIZE = 14
local MENU_KEY = 0xA1
local MENU_KEY_HINTS = 0x09

local CONTENT_TOP = TITLE_H + PAD
local MENU_H = CONTENT_TOP + ROW_H * 4 + PAD

local WHITE = Color3.fromRGB(255, 255, 255)
local RED = Color3.fromRGB(255, 70, 70)
local PLAYER_COLOR = Color3.fromRGB(140, 220, 255)

local RED_WEAPONS = {
    ["frostbite"] = true,
}

local INSTANCE = {
    alive = true,
    drawings = {},
    connection = nil,
}

local function sharedEnv()
    local ok, env = pcall(function()
        return getgenv()
    end)
    if ok and type(env) == "table" then
        return env
    end
    return getfenv(0)
end

local globalEnv = sharedEnv()
local rootEnv = getfenv(0)
local previous = globalEnv.__projectLazarus or rootEnv.__projectLazarus
if previous then
    crumb("reload: stop old")
    previous.alive = false
    if previous.connection then
        pcall(function()
            previous.connection:Disconnect()
        end)
        previous.connection = nil
    end
    local oldDrawings = previous.drawings
    previous.drawings = nil
    if oldDrawings then
        pcall(function()
            task.wait(0.2)
        end)
        for i = 1, #oldDrawings do
            pcall(function()
                oldDrawings[i]:Remove()
            end)
        end
    end
end
globalEnv.__projectLazarus = INSTANCE
if rootEnv ~= globalEnv then
    rootEnv.__projectLazarus = INSTANCE
end

local function newDrawing(kind)
    local obj = Drawing.new(kind)
    INSTANCE.drawings[#INSTANCE.drawings + 1] = obj
    return obj
end

local rows = {}

local panel = newDrawing("Square")
panel.Filled = true
panel.Color = Color3.fromRGB(22, 22, 28)
panel.ZIndex = 9

local title = newDrawing("Text")
title.Text = "Project Lazarus"
title.Font = Drawing.Fonts.SystemBold
title.Size = 15
title.Color = Color3.fromRGB(235, 235, 245)
title.Outline = false
title.ZIndex = 11

local separator = newDrawing("Line")
separator.Thickness = 1
separator.Color = Color3.fromRGB(52, 52, 64)
separator.ZIndex = 10

local rowHover = newDrawing("Square")
rowHover.Filled = true
rowHover.Color = Color3.fromRGB(38, 38, 48)
rowHover.ZIndex = 10
rowHover.Visible = false

local function rowTop(index)
    return MENU_Y + CONTENT_TOP + (index - 1) * ROW_H
end

local menuVisible = true
local hoveredRow = 0

local function applyLayout()
    panel.Position = Vector2.new(MENU_X, MENU_Y)
    panel.Size = Vector2.new(MENU_W, MENU_H)
    title.Position = Vector2.new(MENU_X + 14, MENU_Y + 9)
    separator.From = Vector2.new(MENU_X, MENU_Y + TITLE_H)
    separator.To = Vector2.new(MENU_X + MENU_W, MENU_Y + TITLE_H)

    for i = 1, #rows do
        local row = rows[i]
        local top = rowTop(i)
        row.label.Position = Vector2.new(MENU_X + 14, top + 7)
        row.check.Position = Vector2.new(MENU_X + MENU_W - 14 - BOX_SIZE, top + 7)
    end

    if hoveredRow > 0 then
        rowHover.Position = Vector2.new(MENU_X + 6, rowTop(hoveredRow))
        rowHover.Size = Vector2.new(MENU_W - 12, ROW_H)
    end
end

local function applyState()
    for i = 1, #rows do
        local row = rows[i]
        if settings[row.key] then
            row.check.Color = Color3.fromRGB(80, 200, 120)
        else
            row.check.Color = Color3.fromRGB(58, 58, 70)
        end
    end
end

local function applyVisibility()
    panel.Visible = menuVisible
    title.Visible = menuVisible
    separator.Visible = menuVisible
    for i = 1, #rows do
        rows[i].label.Visible = menuVisible
        rows[i].check.Visible = menuVisible
    end
    if not menuVisible then
        rowHover.Visible = false
        hoveredRow = 0
    end
end

local function createRow(labelText, key)
    local label = newDrawing("Text")
    label.Text = labelText
    label.Font = Drawing.Fonts.System
    label.Size = 14
    label.Color = Color3.fromRGB(210, 210, 220)
    label.Outline = false
    label.ZIndex = 11

    local check = newDrawing("Square")
    check.Filled = true
    check.Size = Vector2.new(BOX_SIZE, BOX_SIZE)
    check.ZIndex = 11

    rows[#rows + 1] = {
        key = key,
        label = label,
        check = check,
    }
end

createRow("Mystery Box", "mysteryBox")
createRow("Weapon", "weapon")
createRow("Player", "player")
createRow("Show weapon hints", "hints")

applyLayout()
applyState()
applyVisibility()
crumb("load: menu ready")

local function createLabel(text, color)
    local l = newDrawing("Text")
    l.Color = color
    l.Font = Drawing.Fonts.System
    l.Size = 13
    l.Outline = true
    l.Center = true
    l.Text = text
    l.Visible = false
    l.ZIndex = 5
    return l
end

local okBox, boxLabel = pcall(createLabel, "Mystery Box", Color3.fromRGB(255, 255, 0))
local okWeapon, weaponLabel = pcall(createLabel, "", WHITE)
local okPlayer, playerLabel = pcall(createLabel, "", PLAYER_COLOR)

if not okBox then boxLabel = nil end
if not okWeapon then weaponLabel = nil end
if not okPlayer then playerLabel = nil end

local anchor = nil
local lastRefresh = 0
local cachedBox = nil
local cachedAnchorPart = nil
local cachedMissAt = 0
local lastX = nil
local lastY = nil
local weaponState = { text = nil, colorKey = nil, x = nil, y = nil, shown = false }
local playerState = { text = nil, colorKey = nil, x = nil, y = nil, shown = false }
local boxShown = false
local wasPressed = false
local wasMenuPressed = false
local dragging = false
local dragStartX = 0
local dragStartY = 0
local baseX = MENU_X
local baseY = MENU_Y
local lastMx = -1
local lastMy = -1

local function insideRect(mx, my, rx, ry, rw, rh)
    return mx >= rx and mx <= rx + rw and my >= ry and my <= ry + rh
end

local function finiteNumber(value)
    return type(value) == "number" and value == value and value > -math.huge and value < math.huge
end

local function isBasePart(inst)
    if not inst then
        return false
    end
    local ok, result = pcall(function()
        return inst:IsA("BasePart")
    end)
    return ok and result == true
end

local function resolveAnchorPart(mbox)
    if isBasePart(mbox) then
        return mbox
    end

    local okPrimary, primary = pcall(function()
        return mbox.PrimaryPart
    end)
    if okPrimary and isBasePart(primary) then
        return primary
    end

    local okChild, child = pcall(function()
        return mbox:FindFirstChildWhichIsA("BasePart", false)
    end)
    if okChild and isBasePart(child) then
        return child
    end

    local okAny, anyPart = pcall(function()
        return mbox:FindFirstChildWhichIsA("BasePart", true)
    end)
    if okAny and isBasePart(anyPart) then
        return anyPart
    end

    return nil
end

local function refreshAnchor()
    anchor = nil

    local interact = workspaceService:FindFirstChild("Interact")
    local mbox = interact and interact:FindFirstChild("MysteryBox")
    if not mbox then
        cachedBox = nil
        cachedAnchorPart = nil
        return
    end

    local now = tick()
    if mbox ~= cachedBox or (not cachedAnchorPart and now - cachedMissAt > 5) then
        cachedBox = mbox
        crumb("anchor: resolve")
        cachedAnchorPart = resolveAnchorPart(mbox)
        if not cachedAnchorPart then
            cachedMissAt = now
            crumb("anchor: none")
        end
    end

    local part = cachedAnchorPart
    if not part then
        return
    end

    local okPos, pos, size, parent = pcall(function()
        return part.Position, part.Size, part.Parent
    end)
    if not okPos or not parent or typeof(pos) ~= "Vector3" then
        cachedAnchorPart = nil
        cachedMissAt = now
        crumb("anchor: lost")
        return
    end

    local top = pos.Y
    if typeof(size) == "Vector3" and finiteNumber(size.Y) then
        top = pos.Y + size.Y / 2
    end

    if finiteNumber(pos.X) and finiteNumber(top) and finiteNumber(pos.Z) then
        anchor = Vector3.new(pos.X, top + 0.5, pos.Z)
    end
end

local function readPromptValue(mbox, name)
    local prompt = mbox and mbox:FindFirstChild("Prompt")
    if not prompt then
        return nil
    end
    local valueObj = prompt:FindFirstChild(name)
    if not valueObj then
        return nil
    end
    local ok, value = pcall(function()
        return valueObj.Value
    end)
    if ok and typeof(value) == "string" then
        return value
    end
    return nil
end

local function weaponColor(text)
    if not text then
        return WHITE
    end
    local lower = string.lower(text)
    for name in pairs(RED_WEAPONS) do
        if string.find(lower, name, 1, true) then
            return RED
        end
    end
    return WHITE
end

local function hideLabel(obj)
    if obj and obj.Visible then
        pcall(function()
            obj.Visible = false
        end)
    end
end

local function hideAllLabels()
    hideLabel(boxLabel)
    hideLabel(weaponLabel)
    hideLabel(playerLabel)
    boxShown = false
    weaponState.shown = false
    playerState.shown = false
end

local function placeLine(obj, state, sx, sy, text, color, colorKey)
    if not obj then
        return
    end
    if not text or text == "" then
        if state.shown then
            obj.Visible = false
            state.shown = false
        end
        return
    end
    if state.text ~= text then
        obj.Text = text
        state.text = text
    end
    if state.colorKey ~= colorKey then
        obj.Color = color
        state.colorKey = colorKey
    end
    if state.x ~= sx or state.y ~= sy then
        obj.Position = Vector2.new(sx, sy)
        state.x = sx
        state.y = sy
    end
    if not state.shown then
        obj.Visible = true
        state.shown = true
    end
end

local VOID_HINT = {
    title = "Вызов из пустоты",
    subtitle = "Модуль нулевого вливания",
    description = "Конвертирует оружие в двух-стрельное: стреляет выстрелом темной энергии, второй выстрел взрывается и замедляет зомби.",
    color = Color3.fromRGB(190, 130, 255),
    stats = {
        "Патроны: 12 / 96",
        "Прямое: 1500",
        "Сплеш: 500-2000",
        "Голова: 4.5x",
        "Тело: 1.0x",
        "Руки/ноги: 0.75x",
    },
}

local HELL_HINT = {
    title = "Адский стервятник",
    subtitle = "Модуль дьявольской печати",
    description = "Последний патрон в обойме имеет уменьшенный разброс и 666% урона.",
    color = Color3.fromRGB(235, 70, 70),
    stats = {
        "Патроны: 7 / 126",
        "Урон: 1300-666",
        "Сплеш: нет",
        "Голова: 3.5x",
        "Тело: 1.5x",
        "Руки/ноги: 1.25x",
    },
}

local GALLOWS_HINT = {
    title = "Виселица",
    subtitle = "Модуль палача",
    description = "Первый выстрел после перезарядки наносит 250% урона при прицеливании. Бонус сохраняется при попадании в голову.",
    color = Color3.fromRGB(235, 70, 70),
    stats = {
        "Патроны: 5 / 130",
        "Урон: 1400-600",
        "Сплеш: нет",
        "Голова: 3.5x",
        "Тело: 1.35x",
        "Руки/ноги: 1.25x",
    },
}

local POLYMER_HINT = {
    title = "Синтетический Полимер",
    subtitle = "Модуль ЭКО кобры",
    description = "Конвертирует оружие в полностью автоматическое. Повышает скорость движения персонажа на 15%, пока оружие в руках.",
    color = Color3.fromRGB(235, 70, 70),
    stats = {
        "Патроны: 24 / 240",
        "Урон: 300-200",
        "Сплеш: нет",
        "Голова: 3.5x",
        "Тело: 1.0x",
        "Руки/ноги: 1.0x",
    },
}

local RATKING_HINT = {
    title = "Крысиный король",
    subtitle = "Модуль паразита",
    description = "Получайте повышенный урон и управляемость оружием, когда у союзников поблизости тоже присутствует Крысиный король. Моментальная перезарядка после убийства дарует кратковременное ускорение.",
    color = Color3.fromRGB(235, 70, 70),
    stats = {
        "Патроны: 12 / 300",
        "Урон: 330-100",
        "Сплеш: нет",
        "Голова: 3.5x",
        "Тело: 1.0x",
        "Руки/ноги: 1.0x",
    },
}

local TORRENT_HINT = {
    title = "Торрент",
    subtitle = "Модуль улучшения 50 убийств",
    description = "После 50 убийств получаете 50% снижение отдачи и наносите на 125% больше урона.",
    color = Color3.fromRGB(235, 70, 70),
    stats = {
        "Патроны: 30 / 240",
        "Урон: 180-100",
        "Сплеш: нет",
        "Голова: 5.0x",
        "Тело: 1.0x",
        "Руки/ноги: 1.0x",
    },
}

local GHOST_HINT = {
    title = "Призрак",
    subtitle = "Модуль удара в спину",
    description = "Наносит на 350% больше урона против зомби, которые не смотрят на вас. Перезарядка с полностью пустого магазина даёт невидимость от зомби на 5 секунд.",
    color = Color3.fromRGB(235, 70, 70),
    stats = {
        "Патроны: 20 / 240",
        "Урон: 250-140",
        "Сплеш: нет",
        "Голова: 5.0x",
        "Тело: 1.0x",
        "Руки/ноги: 1.0x",
    },
}

local TRIUMVIRATE_HINT = {
    title = "Триумвират",
    subtitle = "Модуль тройной стрельбы",
    description = "Каждый третий выстрел наносит на 150% урона больше.",
    color = Color3.fromRGB(235, 70, 70),
    stats = {
        "Патроны: 30 / 180",
        "Урон: 300-100",
        "Сплеш: нет",
        "Голова: 3.5x",
        "Тело: 1.0x",
        "Руки/ноги: 1.0x",
    },
}

local MONTAGUE_HINT = {
    title = "Монтекки и Капулетти",
    subtitle = "Модуль звёздная пара",
    description = "В каждой руке по одному оружию, уменьшена точность.",
    color = Color3.fromRGB(235, 70, 70),
    stats = {
        "Патроны: 64 / 640",
        "Урон: 200-80",
        "Сплеш: нет",
        "Голова: 5.0x",
        "Тело: 1.0x",
        "Руки/ноги: 1.0x",
    },
}

local P90_HINT = {
    title = "П90 чан",
    subtitle = "Модуль ЛЛЕНН",
    description = "Убийства повышают урон на 10% на 5 секунд, вплоть до 150% урона за каждое убийство.",
    color = Color3.fromRGB(235, 70, 70),
    stats = {
        "Патроны: 100 / 500",
        "Урон: 165-100",
        "Сплеш: нет",
        "Голова: 5.0x",
        "Тело: 1.0x",
        "Руки/ноги: 1.0x",
    },
}

local BADGER_HINT = {
    title = "Небрежная ошибка",
    subtitle = "Модуль скрытного устранения",
    description = "Первые 25% патронов наносят на 175% больше урона по голове.",
    color = Color3.fromRGB(235, 70, 70),
    stats = {
        "Патроны: 40 / 360",
        "Урон: 190-140",
        "Сплеш: нет",
        "Голова: 5.0x",
        "Тело: 1.0x",
        "Руки/ноги: 1.0x",
    },
}

local SMILE_HINT = {
    title = "Приторная улыбка",
    subtitle = "Модуль ложного предлога",
    description = "Конвертирует оружие из очередей по 3 пули в очереди по 4 пули. Выстрелы в голову гарантируют, что следующий выстрел нанесёт на 180% больше урона, с немного повышенной скорострельностью.",
    color = Color3.fromRGB(235, 70, 70),
    stats = {
        "Патроны: 40 / 360",
        "Урон: 220-100",
        "Сплеш: нет",
        "Голова: 5.0x",
        "Тело: 1.0x",
        "Руки/ноги: 1.0x",
    },
}

local PERPETUAL_HINT = {
    title = "Вечное движение",
    subtitle = "Модуль неумолимости",
    description = "Бег частично перезаряжает обойму и немного повышает управляемость оружия.",
    color = Color3.fromRGB(235, 70, 70),
    stats = {
        "Патроны: 32 / 384",
        "Урон: 230-80",
        "Сплеш: нет",
        "Голова: 5.0x",
        "Тело: 1.0x",
        "Руки/ноги: 1.0x",
    },
}

local REVOLUTION_HINT = {
    title = "Революция",
    subtitle = "Модуль львиного сердца",
    description = "Убийства навсегда повышают урон на 1%, вплоть до 200%.",
    color = Color3.fromRGB(235, 70, 70),
    stats = {
        "Патроны: 45 / 360",
        "Урон: 225-150",
        "Сплеш: нет",
        "Голова: 5.0x",
        "Тело: 1.0x",
        "Руки/ноги: 1.0x",
    },
}

local COURAGE_HINT = {
    title = "Тихая отвага",
    subtitle = "Модуль тихого нападения",
    description = "Первые 25% патронов наносят на 150% урона больше.",
    color = Color3.fromRGB(235, 70, 70),
    stats = {
        "Патроны: 20 / 380",
        "Урон: 225-120",
        "Сплеш: нет",
        "Голова: 5.0x",
        "Тело: 1.0x",
        "Руки/ноги: 1.0x",
    },
}

local AGGRESSION_HINT = {
    title = "Агрессия",
    subtitle = "Модуль адреналина",
    description = "Убийства дают быструю скорость на 3 секунды.",
    color = Color3.fromRGB(235, 70, 70),
    stats = {
        "Патроны: 42 / 378",
        "Урон: 220-135",
        "Сплеш: нет",
        "Голова: 5.0x",
        "Тело: 1.0x",
        "Руки/ноги: 1.0x",
    },
}

local DEEPWATER_HINT = {
    title = "Рыба глубин",
    subtitle = "Модуль проклятия утонувших",
    description = "Когда в обойме осталась нижняя половина патронов, оружие стреляет медленнее и наносит на 200% урона больше. Повышенная мобильность при прицеливании.",
    color = Color3.fromRGB(235, 70, 70),
    stats = {
        "Патроны: 45 / 360",
        "Урон: 180-90",
        "Сплеш: нет",
        "Голова: 5.0x",
        "Тело: 1.0x",
        "Руки/ноги: 1.0x",
    },
}

local HUNTER_HINT = {
    title = "Охотник убийца",
    subtitle = "Модуль тактического манёвра",
    description = "Тактическая перезарядка дарует скорость на 3 секунды в зависимости от количества израсходованных патронов.",
    color = Color3.fromRGB(235, 70, 70),
    stats = {
        "Патроны: 40 / 360",
        "Урон: 210-150",
        "Сплеш: нет",
        "Голова: 5.0x",
        "Тело: 1.0x",
        "Руки/ноги: 1.0x",
    },
}

local INSTITUTION_HINT = {
    title = "Институция",
    subtitle = "Модуль улучшения 50 убийств",
    description = "Конвертирует оружие в полностью автоматическое и улучшает урон на 125%, как только достигаешь 50 убийств.",
    color = Color3.fromRGB(235, 70, 70),
    stats = {
        "Патроны: 30 / 330",
        "Урон: 210-150",
        "Сплеш: нет",
        "Голова: 5.0x",
        "Тело: 1.0x",
        "Руки/ноги: 1.0x",
    },
}

local DEADWALKER_HINT = {
    title = "Ходячий мертвец",
    subtitle = "Модуль пронзателя черепов",
    description = "Повторяющиеся убийства в голову без промахов увеличивают урон на 24% и уменьшают разброс от бедра, стакается до 14 раз. Перезаряжает по 2 пули за раз.",
    color = Color3.fromRGB(235, 70, 70),
    stats = {
        "Патроны: 14 / 154",
        "Урон: 336-140",
        "Сплеш: нет",
        "Голова: 8.0x",
        "Тело: 2.0x",
        "Руки/ноги: 1.2x",
    },
}

local FORTRESS_HINT = {
    title = "Крепость",
    subtitle = "Модуль защитника",
    description = "Выстрелы имеют 20% шанс замедлить цель и нанести на 200% урона больше.",
    color = Color3.fromRGB(235, 70, 70),
    stats = {
        "Патроны: 35 / 490",
        "Урон: 225-150",
        "Сплеш: нет",
        "Голова: 5.0x",
        "Тело: 1.0x",
        "Руки/ноги: 1.0x",
    },
}

local SILENCE_HINT = {
    title = "Оглушающая тишина",
    subtitle = "Модуль тихого нападения",
    description = "Первые 25% обоймы наносят на 150% урона больше.",
    color = Color3.fromRGB(235, 70, 70),
    stats = {
        "Патроны: 30 / 360",
        "Урон: 500-250",
        "Сплеш: нет",
        "Голова: 5.0x",
        "Тело: 1.0x",
        "Руки/ноги: 1.0x",
    },
}

local LONE_HINT = {
    title = "Одинокий выживший",
    subtitle = "Модуль раздражения",
    description = "Конвертирует оружие в пяти-стрельное, может выпустить 5 выстрелов разом. Разброс повышен. Массивно увеличивает боезапас патронов.",
    color = Color3.fromRGB(235, 70, 70),
    stats = {
        "Патроны: 10 / 180",
        "Урон: 2080-160",
        "Сплеш: нет",
        "Голова: 1.5x",
        "Тело: 1.0x",
        "Руки/ноги: 1.0x",
    },
}

local DEATHREMIND_HINT = {
    title = "Напоминание о смерти",
    subtitle = "Модуль пулевой стрельбы",
    description = "Стреляет одной мощной пулей вместо дроби. Перезаряжает по 2 патрона за раз.",
    color = Color3.fromRGB(235, 70, 70),
    stats = {
        "Патроны: 10 / 60",
        "Урон: 2250-1500",
        "Сплеш: нет",
        "Голова: 2.25x",
        "Тело: 1.0x",
        "Руки/ноги: 1.0x",
    },
}

local BESTDAYS_HINT = {
    title = "Лучшие дни",
    subtitle = "Модуль лучшего завтрашнего дня",
    description = "Первый выстрел после перезарядки имеет повышенную дистанцию и меньший разброс. Перезаряжает по 4 патрона за раз.",
    color = Color3.fromRGB(235, 70, 70),
    stats = {
        "Патроны: 12 / 168",
        "Урон: 2560-120",
        "Сплеш: нет",
        "Голова: 2.75x",
        "Тело: 1.0x",
        "Руки/ноги: 1.0x",
    },
}

local BLUNT_HINT = {
    title = "Тупая травма",
    subtitle = "Модуль применения силы",
    description = "Наносит на 500% урона больше против оглушённых врагов. Первый выстрел стреляет мешком с бобами, который оглушает при касании.",
    color = Color3.fromRGB(235, 70, 70),
    stats = {
        "Патроны: 7 / 175",
        "Урон: 3840-90",
        "Мешок: +1536",
        "Голова: 2.75x",
        "Голова мешок: 4.5x",
        "Тело: 1.0x",
        "Руки/ноги: 0.8x",
    },
}

local MACHETE_HINT = {
    title = "Мачете",
    subtitle = "Флешеттный модуль",
    description = "Стреляет флешеттными патронами, снаряжёнными мелкими дротиками, что даёт значительно лучшую простреливаемость.",
    color = Color3.fromRGB(235, 70, 70),
    stats = {
        "Патроны: 7 / 175",
        "Урон: 3720-360",
        "Сплеш: нет",
        "Голова: 2.75x",
        "Тело: 1.0x",
        "Руки/ноги: 1.0x",
    },
}

local LIMIT_HINT = {
    title = "Предел",
    subtitle = "Модуль правосудия",
    description = "При прицеливании значительно понижает разброс. Убийства в голову повышают урон в тело на 25% на 5 секунд, до 7 раз.",
    color = Color3.fromRGB(235, 70, 70),
    stats = {
        "Патроны: 7 / 126",
        "Урон: 4800-3600",
        "Сплеш: нет",
        "Голова: 2.75x",
        "Тело: 1.0x",
        "Руки/ноги: 1.0x",
    },
}

local HEADLINER_HINT = {
    title = "Гвоздь программы",
    subtitle = "Модуль ФРАГ-12",
    description = "Стреляет одним взрывным выстрелом вместо дроби. Убийства в голову гарантируют улучшения до 4, которые повышают силу взрыва последней пули.",
    color = Color3.fromRGB(235, 70, 70),
    stats = {
        "Патроны: 3 / 72",
        "Урон: 2600-1200",
        "Сплеш: 3200-2400",
        "Голова: 2.25x",
        "Тело: 1.0x",
        "Руки/ноги: 1.0x",
    },
}

local TIMEFLIES_HINT = {
    title = "Время летит",
    subtitle = "Модуль бегущего времени",
    description = "Конвертирует оружие в полностью автоматическое. Стреляет выстрелом птички, повышая количество вылетающих дробинок. Перезаряжает по 2 патрона за раз.",
    color = Color3.fromRGB(235, 70, 70),
    stats = {
        "Патроны: 24 / 216",
        "Урон: 3120-120",
        "Сплеш: нет",
        "Голова: 1.5x",
        "Тело: 1.0x",
        "Руки/ноги: 1.0x",
    },
}

local USURPER_HINT = {
    title = "Узурпатор",
    subtitle = "Модуль парящего кинжала",
    description = "Убийства даруют кратковременную скорость на 2 секунды. Каждые 4 убийства даруют на 150% больше урона на 5 секунд.",
    color = Color3.fromRGB(235, 70, 70),
    stats = {
        "Патроны: 20 / 160",
        "Урон: 2400-120",
        "Сплеш: нет",
        "Голова: 1.5x",
        "Тело: 1.0x",
        "Руки/ноги: 1.0x",
    },
}

local ARCTIC_HINT = {
    title = "Арктический огонёк",
    subtitle = "Модуль быстрого прицеливания",
    description = "Моментальная стрельба после прицеливания наносит на 175% урона больше. Попадание в голову запускает воздушный гудок.",
    color = Color3.fromRGB(235, 70, 70),
    stats = {
        "Патроны: 8 / 72",
        "Урон: 1000",
        "Сплеш: нет",
        "Голова: 12.5x",
        "Тело: 3.0x",
        "Руки/ноги: 1.75x",
    },
}

local YOKO_HINT = {
    title = "Йоко лаганн",
    subtitle = "Модуль анти материального патрона",
    description = "Стрельба при статичной стойке выпускает анти материальный выстрел, который взрывается и очень хорошо простреливает.",
    color = Color3.fromRGB(235, 70, 70),
    stats = {
        "Патроны: 10 / 80",
        "Урон: 1200",
        "Сплеш: 2500-2000",
        "Голова: 12.5x",
        "Тело: 3.0x",
        "Руки/ноги: 1.75x",
    },
}

local DRAGON_HINT = {
    title = "Взгляд дракона",
    subtitle = "Модуль мульти убийств в голову",
    description = "Два попадания в голову одной пулей перезаряжают один патрон.",
    color = Color3.fromRGB(235, 70, 70),
    stats = {
        "Патроны: 10 / 80",
        "Урон: 1000",
        "Сплеш: нет",
        "Голова: 10.0x",
        "Тело: 3.0x",
        "Руки/ноги: 1.75x",
    },
}

local NIHIL_HINT = {
    title = "Нигилистическое существование",
    subtitle = "Модуль 360",
    description = "Разворот на 360 градусов дарует кратковременное улучшение: на 175% урона больше и немного пониженный разброс от бедра.",
    color = Color3.fromRGB(235, 70, 70),
    stats = {
        "Патроны: 7 / 84",
        "Урон: 1100",
        "Сплеш: нет",
        "Голова: 15.0x",
        "Тело: 3.0x",
        "Руки/ноги: 1.75x",
    },
}

local SWEETSORROW_HINT = {
    title = "Сладкая печаль",
    subtitle = "Модуль пустоты",
    description = "150% скорострельности на оставшиеся 35% обоймы.",
    color = Color3.fromRGB(235, 70, 70),
    stats = {
        "Патроны: 30 / 210",
        "Урон: 200-140",
        "Сплеш: нет",
        "Голова: 7.5x",
        "Тело: 1.5x",
        "Руки/ноги: 1.0x",
    },
}

local ASHES_HINT = {
    title = "Порох к пороху",
    subtitle = "Модуль пыли к пыли",
    description = "Стреляет медленнее и наносит на 200% урона больше, пока находишься в прицеле.",
    color = Color3.fromRGB(235, 70, 70),
    stats = {
        "Патроны: 20 / 340",
        "Урон: 350-80",
        "Сплеш: нет",
        "Голова: 7.5x",
        "Тело: 4.5x",
        "Руки/ноги: 1.0x",
    },
}

local DANISHDOG_HINT = {
    title = "Датская собака",
    subtitle = "Модуль борзой",
    description = "Наносит на 160% урона больше, пока находишься в прицеливании. Конвертирует оружие в полностью автоматическое, если стрелять от бедра.",
    color = Color3.fromRGB(235, 70, 70),
    stats = {
        "Патроны: 20 / 380",
        "Урон: 360-250",
        "Сплеш: нет",
        "Голова: 7.5x",
        "Тело: 1.5x",
        "Руки/ноги: 1.0x",
    },
}

local CONCORD_HINT = {
    title = "Конкордский гимн",
    subtitle = "Модуль чёрного пороха",
    description = "Попадание гарантирует, что следующая пуля нанесёт на 150% больше урона. Повышается до 350% урона после попадания в голову.",
    color = Color3.fromRGB(235, 70, 70),
    stats = {
        "Патроны: 1 / 96",
        "Урон: 1200-650",
        "Сплеш: нет",
        "Голова: 12.5x",
        "Тело: 4.5x",
        "Руки/ноги: 1.75x",
    },
}

local SPEAR_HINT = {
    title = "Копьё лонгина",
    subtitle = "Модуль острия копья",
    description = "Первый выстрел каждой очереди имеет повышенную простреливаемость и наносит на 250% урона больше.",
    color = Color3.fromRGB(235, 70, 70),
    stats = {
        "Патроны: 20 / 340",
        "Урон: 240-200",
        "Сплеш: нет",
        "Голова: 7.5x",
        "Тело: 1.5x",
        "Руки/ноги: 1.0x",
    },
}

local TACHANKA_HINT = {
    title = "Гордость тачанки",
    subtitle = "Модуль господства",
    description = "При прицеливании не двигаясь пулемёт устанавливается на сошку. В установленном положении наносит на 150% урона больше и снижает отдачу на 40%.",
    color = Color3.fromRGB(235, 70, 70),
    stats = {
        "Патроны: 70 / 700",
        "Урон: 225-190",
        "Сплеш: нет",
        "Голова: 4.0x",
        "Тело: 1.5x",
        "Руки/ноги: 1.0x",
    },
}

local CHAINSAW_HINT = {
    title = "Бензопила",
    subtitle = "Модуль бешенства",
    description = "Убийства повышают скорострельность на 125% на 1 секунду.",
    color = Color3.fromRGB(235, 70, 70),
    stats = {
        "Патроны: 150 / 600",
        "Урон: 350-200",
        "Сплеш: нет",
        "Голова: 4.0x",
        "Тело: 1.5x",
        "Руки/ноги: 1.0x",
    },
}

local INSATIABLE_HINT = {
    title = "Ненасытный",
    subtitle = "Модуль свиньи",
    description = "Пока курок удерживается нажатым, накапливаются стаки Аппетита. Стаки повышают скорострельность и точность стрельбы от бедра ценой снижения мобильности. При максимальном числе стаков наносится на 200% урона больше.",
    color = Color3.fromRGB(235, 70, 70),
    stats = {
        "Патроны: 200 / 1000",
        "Урон: 420-360",
        "Сплеш: нет",
        "Голова: 4.0x",
        "Тело: 1.5x",
        "Руки/ноги: 1.0x",
    },
}

local SCAVENGER_HINT = {
    title = "Разрушитель",
    subtitle = "Модуль мусорщика",
    description = "Убийства имеют 20% шанс вернуть 10 патронов в обойму. По мере опустошения обоймы мобильность и управляемость повышаются.",
    color = Color3.fromRGB(235, 70, 70),
    stats = {
        "Патроны: 125 / 625",
        "Урон: 200-140",
        "Сплеш: нет",
        "Голова: 4.0x",
        "Тело: 1.5x",
        "Руки/ноги: 1.0x",
    },
}

local SLEDGE_HINT = {
    title = "Кувалда",
    subtitle = "Модуль боевых кошмаров",
    description = "150% скорострельности для первых 7 патронов каждой очереди. Когда в обойме осталось меньше 70%, первые 7 патронов также наносят на 170% больше урона.",
    color = Color3.fromRGB(235, 70, 70),
    stats = {
        "Патроны: 100 / 800",
        "Урон: 250-190",
        "Сплеш: нет",
        "Голова: 4.0x",
        "Тело: 1.5x",
        "Руки/ноги: 1.0x",
    },
}

local GOODINTENT_HINT = {
    title = "Благие намерения",
    subtitle = "Модуль адского пламени",
    description = "Конвертирует оружие в полностью автоматическое. Уменьшенный разброс. Перезаряжает все патроны за один раз.",
    color = Color3.fromRGB(235, 70, 70),
    stats = {
        "Патроны: 6 / 48",
        "Урон: 3000",
        "Сплеш: 5000-2000",
        "Голова: 3.0x",
        "Тело: 1.0x",
        "Руки/ноги: 1.0x",
    },
}

local PHANTOM_HINT = {
    title = "Фантомный крест",
    subtitle = "Модуль охотника за головами",
    description = "Убийства в голову навсегда повышают урон в голову на 0.50%, стакается бесконечно. Улучшенный болт, который может простреливать, после 100 убийств в голову.",
    color = Color3.fromRGB(235, 70, 70),
    stats = {
        "Патроны: 1 / 96",
        "Урон: 1500",
        "Улучш. болт: 3000",
        "Голова: 12.5x",
        "Тело: 3.0x",
        "Руки/ноги: 1.75x",
    },
}

local MARTIAL_HINT = {
    title = "Военное положение",
    subtitle = "Модуль превышения силы",
    description = "Наносит на 500% больше урона против оглушённых врагов. Последний патрон выпускает резиновые шарики, которые могут оглушить врага.",
    color = Color3.fromRGB(235, 70, 70),
    stats = {
        "Патроны: 6 / 96",
        "Урон: 3500",
        "Шарики: 42000 (12x)",
        "Голова: 6.0x",
        "Тело: 1.0x",
        "Руки/ноги: 0.8x",
    },
}

local MYFAULT_HINT = {
    title = "Моя вина",
    subtitle = "Модуль повторного толчка",
    description = "Гранаты вызывают отложенный вторичный взрыв.",
    color = Color3.fromRGB(235, 70, 70),
    stats = {
        "Патроны: 6 / 48",
        "Урон: 5000",
        "Сплеш: 4000-2500",
        "Голова: 3.0x",
        "Тело: 1.0x",
        "Руки/ноги: 1.0x",
    },
}

local RENOVATOR_HINT = {
    title = "Реноватор",
    subtitle = "Модуль деконструкции",
    description = "Гвозди детонируют после небольшого времени. Стакается до 7 гвоздей, вызывая ещё более мощный взрыв.",
    color = Color3.fromRGB(235, 70, 70),
    stats = {
        "Патроны: 24 / 360",
        "Урон: 350",
        "Сплеш: 1450-600",
        "Супер сплеш: 20000-4000",
        "Голова: 5.0x",
        "Тело: 1.0x",
        "Руки/ноги: 1.0x",
    },
}

local REVELATION_HINT = {
    title = "Откровение",
    subtitle = "Модуль пророка конца",
    description = "Потребляет патроны, чтобы со временем накопить стак для армагеддона, улучшая следующую боеголовку.",
    color = Color3.fromRGB(235, 70, 70),
    stats = {
        "Патроны: 1 / 63",
        "Урон: 2000",
        "Сплеш: 6000-2000",
        "Доп. сплеш: 3500-1000",
        "Голова: 3.0x",
        "Тело: 1.0x",
        "Руки/ноги: 1.0x",
    },
}

local ISCARIOT_HINT = {
    title = "Поцелуй искариота",
    subtitle = "Модуль разрушителя",
    description = "Сплеш урон наносит 25% от максимального здоровья цели как бонусный урон.",
    color = Color3.fromRGB(255, 90, 90),
    stats = {
        "Патроны: 40 / 160",
        "Урон: 1000",
        "Сплеш: 2000-300",
        "Голова: 4.25x",
        "Тело: 1.0x",
        "Руки/ноги: 0.8x",
    },
}

local ABSOLUTEZERO_HINT = {
    title = "Абсолютный ноль",
    subtitle = "Модуль чёрного льда",
    description = "Улучшенная заморозка.",
    color = Color3.fromRGB(90, 180, 255),
    stats = {
        "Патроны: 6 / 48",
        "Урон: 100% макс.",
        "Сплеш: 100% макс.",
        "Голова: 1.0x",
        "Тело: 1.0x",
        "Руки/ноги: 1.0x",
    },
}

local SHOCKWAVE_HINT = {
    title = "Ударная волна",
    subtitle = "Модуль ударной волны",
    description = "Выстрел создаёт ударную волну, наносящую ещё больше урона.",
    color = Color3.fromRGB(235, 70, 70),
    stats = {
        "Патроны: 1 / 96",
        "Урон: 1250-400",
        "Сплеш: 5200-2500",
        "Голова: 8.5x",
        "Тело: 1.75x",
        "Руки/ноги: 1.0x",
    },
}

local MIDNIGHTSUN_HINT = {
    title = "Полуночное солнце",
    subtitle = "Модуль солнечного взрыва",
    description = "Дротики взрываются на прикосновении. Убийства вызывают огненные взрывы.",
    color = Color3.fromRGB(255, 150, 50),
    stats = {
        "Патроны: 12 / 120",
        "Урон: 360",
        "Сплеш: 4000-3600",
        "Поджог: 9000-4000",
        "Голова: 7.5x",
        "Тело: 1.5x",
        "Руки/ноги: 1.0x",
    },
}

local WEAPON_HINTS = {
    ["Beretta M9"] = VOID_HINT,
    ["Вызов из пустоты"] = VOID_HINT,
    ["Desert Eagle"] = HELL_HINT,
    ["Адский стервятник"] = HELL_HINT,
    ["S&W 500"] = GALLOWS_HINT,
    ["Виселица"] = GALLOWS_HINT,
    ["Glock 17"] = POLYMER_HINT,
    ["Синтетический Полимер"] = POLYMER_HINT,
    ["Makarov PM"] = RATKING_HINT,
    ["Крысиный король"] = RATKING_HINT,
    ["TEC-9"] = TORRENT_HINT,
    ["Торрент"] = TORRENT_HINT,
    ["Laugo Alien"] = GHOST_HINT,
    ["Призрак"] = GHOST_HINT,
    ["B93 Raffica"] = TRIUMVIRATE_HINT,
    ["Триумвират"] = TRIUMVIRATE_HINT,
    ["MAC-10"] = MONTAGUE_HINT,
    ["Монтекки и Капулетти"] = MONTAGUE_HINT,
    ["P90"] = P90_HINT,
    ["П90 чан"] = P90_HINT,
    ["Honey Badger"] = BADGER_HINT,
    ["Небрежная ошибка"] = BADGER_HINT,
    ["FAMAE SAF"] = SMILE_HINT,
    ["Приторная улыбка"] = SMILE_HINT,
    ["PM-9"] = PERPETUAL_HINT,
    ["Вечное движение"] = PERPETUAL_HINT,
    ["AK-47"] = REVOLUTION_HINT,
    ["Революция"] = REVOLUTION_HINT,
    ["ASM Val"] = COURAGE_HINT,
    ["Тихая отвага"] = COURAGE_HINT,
    ["AUG A3"] = AGGRESSION_HINT,
    ["Агрессия"] = AGGRESSION_HINT,
    ["F2000"] = DEEPWATER_HINT,
    ["Рыба глубин"] = DEEPWATER_HINT,
    ["HK416"] = HUNTER_HINT,
    ["Охотник убийца"] = HUNTER_HINT,
    ["M16A4"] = INSTITUTION_HINT,
    ["Институция"] = INSTITUTION_HINT,
    ["Marlin 30-30 Repeater"] = DEADWALKER_HINT,
    ["Ходячий мертвец"] = DEADWALKER_HINT,
    ["Masada"] = FORTRESS_HINT,
    ["Крепость"] = FORTRESS_HINT,
    ["SL9SD"] = SILENCE_HINT,
    ["Оглушающая тишина"] = SILENCE_HINT,
    ["Ranger"] = LONE_HINT,
    ["Одинокий выживший"] = LONE_HINT,
    ["Remington 870"] = DEATHREMIND_HINT,
    ["Напоминание о смерти"] = DEATHREMIND_HINT,
    ["Benelli M4"] = BESTDAYS_HINT,
    ["Лучшие дни"] = BESTDAYS_HINT,
    ["\"Less Lethal\" CQB"] = BLUNT_HINT,
    ["Less Lethal CQB"] = BLUNT_HINT,
    ["Тупая травма"] = BLUNT_HINT,
    ["M26 MASS"] = MACHETE_HINT,
    ["Мачете"] = MACHETE_HINT,
    ["Model 1887"] = LIMIT_HINT,
    ["Предел"] = LIMIT_HINT,
    ["Super-Shorty"] = HEADLINER_HINT,
    ["Гвоздь программы"] = HEADLINER_HINT,
    ["TS12"] = TIMEFLIES_HINT,
    ["Время летит"] = TIMEFLIES_HINT,
    ["USAS-12"] = USURPER_HINT,
    ["Узурпатор"] = USURPER_HINT,
    ["AWP"] = ARCTIC_HINT,
    ["Арктический огонёк"] = ARCTIC_HINT,
    ["Barrett .50cal"] = YOKO_HINT,
    ["Barrett"] = YOKO_HINT,
    ["Йоко лаганн"] = YOKO_HINT,
    ["Dragunov SVU"] = DRAGON_HINT,
    ["Dragunov"] = DRAGON_HINT,
    ["Взгляд дракона"] = DRAGON_HINT,
    ["M200 Intervention"] = NIHIL_HINT,
    ["M200"] = NIHIL_HINT,
    ["Нигилистическое существование"] = NIHIL_HINT,
    ["SA58 OSW"] = SWEETSORROW_HINT,
    ["Сладкая печаль"] = SWEETSORROW_HINT,
    ["ASh-12.7"] = ASHES_HINT,
    ["Порох к пороху"] = ASHES_HINT,
    ["G3A3"] = DANISHDOG_HINT,
    ["Датская собака"] = DANISHDOG_HINT,
    ["Kentucky Long Rifle"] = CONCORD_HINT,
    ["Конкордский гимн"] = CONCORD_HINT,
    ["MCX-SPEAR"] = SPEAR_HINT,
    ["Копьё лонгина"] = SPEAR_HINT,
    ["DP-27"] = TACHANKA_HINT,
    ["Гордость тачанки"] = TACHANKA_HINT,
    ["M249 SAW"] = CHAINSAW_HINT,
    ["Бензопила"] = CHAINSAW_HINT,
    ["M60E6"] = INSATIABLE_HINT,
    ["Ненасытный"] = INSATIABLE_HINT,
    ["RPD"] = SCAVENGER_HINT,
    ["Разрушитель"] = SCAVENGER_HINT,
    ["SCAR-HAMR"] = SLEDGE_HINT,
    ["Кувалда"] = SLEDGE_HINT,
    ["Carl-Gustaf M2"] = GOODINTENT_HINT,
    ["Благие намерения"] = GOODINTENT_HINT,
    ["Crossbow"] = PHANTOM_HINT,
    ["Фантомный крест"] = PHANTOM_HINT,
    ["MGL-LTL Anti-Riot"] = MARTIAL_HINT,
    ["MGL-LTL"] = MARTIAL_HINT,
    ["Военное положение"] = MARTIAL_HINT,
    ["Milkor MGL Mk 1"] = MYFAULT_HINT,
    ["Milkor MGL"] = MYFAULT_HINT,
    ["Моя вина"] = MYFAULT_HINT,
    ["Nail Gun"] = RENOVATOR_HINT,
    ["Реноватор"] = RENOVATOR_HINT,
    ["RPG-7"] = REVELATION_HINT,
    ["Откровение"] = REVELATION_HINT,
    ["Ray Gun"] = ISCARIOT_HINT,
    ["Поцелуй искариота"] = ISCARIOT_HINT,
    ["Frostbite"] = ABSOLUTEZERO_HINT,
    ["Абсолютный ноль"] = ABSOLUTEZERO_HINT,
    ["The Whizzbanger"] = SHOCKWAVE_HINT,
    ["Ударная волна"] = SHOCKWAVE_HINT,
    ["The Maverick"] = MIDNIGHTSUN_HINT,
    ["Полуночное солнце"] = MIDNIGHTSUN_HINT,
}

local function findHint(name)
    local direct = WEAPON_HINTS[name] or WEAPON_HINTS[string.lower(name)]
    if direct then
        return direct
    end
    local lowerName = string.lower(name)
    for key, info in pairs(WEAPON_HINTS) do
        if string.find(lowerName, string.lower(key), 1, true) then
            return info
        end
    end
    return nil
end

local HINT_W = 400
local STATS_W = 200
local HINT_GAP = 10
local HINT_TITLE_Y = 12
local HINT_SUB_Y = 32
local HINT_LINE_TOP = 50
local HINT_LINE_H = 15
local HINT_PAD_BOTTOM = 10
local STATS_TOP = 14
local STATS_LINE_H = 17
local STATS_PAD_BOTTOM = 12

local hintPanel = nil
local hintTitle = nil
local hintSub = nil
local hintLines = nil
local statsPanel = nil
local statsRows = nil

local function ensureHintObjects()
    if hintPanel then
        return
    end

    hintPanel = newDrawing("Square")
    hintPanel.Filled = true
    hintPanel.Color = Color3.fromRGB(8, 8, 10)
    hintPanel.Transparency = 0.15
    hintPanel.ZIndex = 4
    hintPanel.Visible = false

    hintTitle = newDrawing("Text")
    hintTitle.Font = Drawing.Fonts.SystemBold
    hintTitle.Size = 16
    hintTitle.Outline = false
    hintTitle.Center = true
    hintTitle.ZIndex = 6
    hintTitle.Visible = false

    hintSub = newDrawing("Text")
    hintSub.Font = Drawing.Fonts.System
    hintSub.Size = 12
    hintSub.Color = Color3.fromRGB(185, 185, 195)
    hintSub.Outline = false
    hintSub.Center = true
    hintSub.ZIndex = 6
    hintSub.Visible = false

    hintLines = {}
    for i = 1, 5 do
        local line = newDrawing("Text")
        line.Font = Drawing.Fonts.System
        line.Size = 12
        line.Color = Color3.fromRGB(215, 215, 225)
        line.Outline = false
        line.Center = true
        line.ZIndex = 6
        line.Visible = false
        hintLines[i] = line
    end

    statsPanel = newDrawing("Square")
    statsPanel.Filled = true
    statsPanel.Color = Color3.fromRGB(8, 8, 10)
    statsPanel.Transparency = 0.15
    statsPanel.ZIndex = 4
    statsPanel.Visible = false

    statsRows = {}
    for i = 1, 7 do
        local row = newDrawing("Text")
        row.Font = Drawing.Fonts.System
        row.Size = 12
        row.Color = Color3.fromRGB(210, 215, 225)
        row.Outline = false
        row.ZIndex = 6
        row.Visible = false
        statsRows[i] = row
    end
end

pcall(ensureHintObjects)
local hintsReady = hintPanel ~= nil
    and hintTitle ~= nil
    and hintSub ~= nil
    and hintLines ~= nil
    and statsPanel ~= nil
    and statsRows ~= nil
if not hintsReady then
    hintPanel = nil
    hintTitle = nil
    hintSub = nil
    hintLines = nil
    statsPanel = nil
    statsRows = nil
end
crumb("load: hints " .. (hintsReady and "ready" or "failed"))

local hintState = { key = nil, width = 0, height = 0 }

local function trimText(text)
    local trimmed = string.gsub(text, "^%s+", "")
    return string.gsub(trimmed, "%s+$", "")
end

local function wrapText(text, maxChars)
    local lines = {}
    for word in string.gmatch(text, "%S+") do
        local last = lines[#lines]
        if last and #last + 1 + #word <= maxChars then
            lines[#lines] = last .. " " .. word
        else
            lines[#lines + 1] = word
        end
    end
    return lines
end

local function getWeaponName()
    if not player then
        return nil
    end
    local ok, name = pcall(function()
        local gui = player:FindFirstChild("PlayerGui")
        local hud = gui and gui:FindFirstChild("HUD")
        local ammo = hud and hud:FindFirstChild("Ammo")
        local obj = ammo and ammo:FindFirstChild("WeaponName")
        if not obj then
            return nil
        end
        local okText, text = pcall(function()
            return obj.Text
        end)
        if okText and typeof(text) == "string" then
            return text
        end
        local okValue, value = pcall(function()
            return obj.Value
        end)
        if okValue and typeof(value) == "string" then
            return value
        end
        return nil
    end)
    if ok and typeof(name) == "string" and name ~= "" then
        return name
    end
    return nil
end

local function hideHint()
    if hintState.key == nil then
        return
    end
    hintState.key = nil
    if not hintPanel then
        return
    end
    crumb("hint: hide")
    hintPanel.Visible = false
    hintTitle.Visible = false
    hintSub.Visible = false
    for i = 1, #hintLines do
        hintLines[i].Visible = false
    end
    statsPanel.Visible = false
    for i = 1, #statsRows do
        statsRows[i].Visible = false
    end
end

local function showHint(info, key)
    if not hintsReady then
        return
    end

    local camera = workspaceService.CurrentCamera
    local viewport = camera and camera.ViewportSize
    if not viewport then
        return
    end

    local vw = viewport.X
    local vh = viewport.Y
    if hintState.key == key and hintState.width == vw and hintState.height == vh then
        return
    end

    local lines = wrapText(info.description, 58)
    while #lines > #hintLines do
        table.remove(lines)
    end

    local statCount = #info.stats
    if statCount > #statsRows then
        statCount = #statsRows
    end

    local groupW = HINT_W + HINT_GAP + STATS_W
    local left = math.floor(vw / 2 - groupW / 2)
    local top = math.floor(vh * 0.70)
    local centerX = left + HINT_W / 2
    local hintH = HINT_LINE_TOP + #lines * HINT_LINE_H + HINT_PAD_BOTTOM
    local statsH = STATS_TOP + statCount * STATS_LINE_H + STATS_PAD_BOTTOM
    local statsLeft = left + HINT_W + HINT_GAP

    hintPanel.Position = Vector2.new(left, top)
    hintPanel.Size = Vector2.new(HINT_W, hintH)
    hintPanel.Visible = true

    hintTitle.Text = info.title
    hintTitle.Color = info.color
    hintTitle.Position = Vector2.new(centerX, top + HINT_TITLE_Y)
    hintTitle.Visible = true

    hintSub.Text = info.subtitle
    hintSub.Position = Vector2.new(centerX, top + HINT_SUB_Y)
    hintSub.Visible = true

    for i = 1, #hintLines do
        local line = hintLines[i]
        if i <= #lines then
            line.Text = lines[i]
            line.Position = Vector2.new(centerX, top + HINT_LINE_TOP + (i - 1) * HINT_LINE_H)
            line.Visible = true
        else
            line.Visible = false
        end
    end

    statsPanel.Position = Vector2.new(statsLeft, top)
    statsPanel.Size = Vector2.new(STATS_W, statsH)
    statsPanel.Visible = true

    for i = 1, #statsRows do
        local row = statsRows[i]
        if i <= statCount then
            row.Text = info.stats[i]
            row.Position = Vector2.new(statsLeft + 12, top + STATS_TOP + (i - 1) * STATS_LINE_H)
            row.Visible = true
        else
            row.Visible = false
        end
    end

    hintState.key = key
    hintState.width = vw
    hintState.height = vh
    crumb("hint: " .. tostring(key))
end

local lastHintCheck = 0
local hintNameCache = nil
local hintInfoCache = nil

local function updateHint()
    local now = tick()
    if now - lastHintCheck < 0.1 then
        return
    end
    lastHintCheck = now

    local name = getWeaponName()
    if not name then
        hintNameCache = nil
        hintInfoCache = nil
        hideHint()
        return
    end
    local trimmed = trimText(name)
    if trimmed ~= hintNameCache then
        hintNameCache = trimmed
        hintInfoCache = findHint(trimmed)
    end
    if not hintInfoCache then
        hideHint()
        return
    end
    showHint(hintInfoCache, trimmed)
end

local function frame()
    local now = tick()

    local menuDown = iskeypressed(MENU_KEY)
    if menuDown and not wasMenuPressed and isrbxactive() then
        menuVisible = not menuVisible
        if not menuVisible then
            dragging = false
        end
        applyVisibility()
        crumb("menu: " .. (menuVisible and "shown" or "hidden"))
    end
    wasMenuPressed = menuDown

    local mx = mouse and mouse.X or 0
    local my = mouse and mouse.Y or 0
    local pressed = ismouse1pressed()
    local clicked = pressed and not wasPressed
    local moved = mx ~= lastMx or my ~= lastMy
    lastMx = mx
    lastMy = my

    if menuVisible and moved then
        local newHover = 0
        for i = 1, #rows do
            if insideRect(mx, my, MENU_X + 6, rowTop(i), MENU_W - 12, ROW_H) then
                newHover = i
                break
            end
        end
        if newHover ~= hoveredRow then
            hoveredRow = newHover
            if hoveredRow > 0 then
                rowHover.Position = Vector2.new(MENU_X + 6, rowTop(hoveredRow))
                rowHover.Size = Vector2.new(MENU_W - 12, ROW_H)
                rowHover.Visible = true
            else
                rowHover.Visible = false
            end
        end
    end

    if menuVisible then
        if dragging then
            if pressed then
                MENU_X = baseX + (mx - dragStartX)
                MENU_Y = baseY + (my - dragStartY)
                applyLayout()
            else
                dragging = false
            end
        elseif clicked and isrbxactive() then
            if insideRect(mx, my, MENU_X, MENU_Y, MENU_W, TITLE_H) then
                dragging = true
                dragStartX = mx
                dragStartY = my
                baseX = MENU_X
                baseY = MENU_Y
            elseif hoveredRow > 0 then
                local row = rows[hoveredRow]
                settings[row.key] = not settings[row.key]
                applyState()
                crumb("toggle: " .. row.key .. "=" .. tostring(settings[row.key]))
            end
        end
    end

    wasPressed = pressed

    if settings.hints and iskeypressed(MENU_KEY_HINTS) then
        updateHint()
    else
        hideHint()
    end

    if not settings.mysteryBox then
        setEspState("off")
        hideAllLabels()
        return
    end

    if not boxLabel then
        setEspState("nolabel")
        hideAllLabels()
        return
    end

    local interact = workspaceService:FindFirstChild("Interact")
    local mbox = interact and interact:FindFirstChild("MysteryBox")
    if not mbox then
        setEspState("nobox")
        hideAllLabels()
        return
    end

    if now - lastRefresh >= REFRESH_INTERVAL then
        refreshAnchor()
        lastRefresh = now
    end

    if not anchor then
        setEspState("noanchor")
        hideAllLabels()
        return
    end

    local screenPos, onScreen = WorldToScreen(anchor)
    if not onScreen or not screenPos then
        setEspState("offscreen")
        hideAllLabels()
        return
    end

    local sx = screenPos.X
    local sy = screenPos.Y
    if not finiteNumber(sx) or not finiteNumber(sy) then
        setEspState("nan")
        hideAllLabels()
        return
    end

    local camera = workspaceService.CurrentCamera
    local viewport = camera and camera.ViewportSize
    local vw = viewport and viewport.X or 1920
    local vh = viewport and viewport.Y or 1080
    if sx < -4000 or sy < -4000 or sx > vw + 4000 or sy > vh + 4000 then
        setEspState("bounds")
        hideAllLabels()
        return
    end

    setEspState("onscreen")

    if boxLabel then
        if lastX ~= sx or lastY ~= sy then
            boxLabel.Position = Vector2.new(sx, sy)
            lastX = sx
            lastY = sy
        end
        if not boxShown then
            boxLabel.Visible = true
            boxShown = true
        end
    end

    local weaponText = nil
    local playerText = nil
    if settings.weapon then
        weaponText = readPromptValue(mbox, "Weapon")
    end
    if settings.player then
        playerText = readPromptValue(mbox, "Player")
    end

    if playerText then
        local trimmed = string.gsub(playerText, "^%s+", "")
        trimmed = string.gsub(trimmed, "%s+$", "")
        if player and trimmed == player.Name then
            weaponText = nil
            playerText = nil
        end
    end

    placeLine(weaponLabel, weaponState, sx, sy + 17, weaponText, weaponColor(weaponText), weaponText)
    placeLine(playerLabel, playerState, sx, sy + 33, playerText, PLAYER_COLOR, "player")
end

local lastWarn = 0
local frameCount = 0

crumb("loop: connecting")

if globalEnv.__projectLazarus ~= INSTANCE then
    INSTANCE.alive = false
    for i = 1, #INSTANCE.drawings do
        local obj = INSTANCE.drawings[i]
        pcall(function()
            obj:Remove()
        end)
    end
    return
end

INSTANCE.connection = RunService.RenderStepped:Connect(function()
    if not INSTANCE.alive then
        return
    end
    frameCount = frameCount + 1
    local started = tick()
    local ok, err = pcall(frame)
    if not ok then
        local now = tick()
        if now - lastWarn > 5 then
            lastWarn = now
            warn("ProjectLazarus: " .. tostring(err))
            crumb("error: " .. tostring(err))
        end
        pcall(hideAllLabels)
    end
    local elapsed = tick() - started
    if elapsed > 5 then
        INSTANCE.alive = false
        if INSTANCE.connection then
            pcall(function()
                INSTANCE.connection:Disconnect()
            end)
            INSTANCE.connection = nil
        end
        pcall(hideAllLabels)
        crumb("stall: " .. tostring(elapsed))
        warn("ProjectLazarus: stopped after a stalled frame")
    end
end)
crumb("loop: running")

pcall(function()
    task.spawn(function()
        local lastBeat = tick()
        local fast = 0
        while INSTANCE.alive do
            task.wait(2)
            local nowBeat = tick()
            if nowBeat - lastBeat < 0.05 then
                fast = fast + 1
                if fast > 50 then
                    break
                end
            else
                fast = 0
                lastBeat = nowBeat
            end
            if INSTANCE.alive then
                crumb("alive f=" .. frameCount .. " mb=" .. tostring(settings.mysteryBox) .. " wh=" .. tostring(settings.hints) .. " esp=" .. tostring(espState))
            end
        end
    end)
end)
