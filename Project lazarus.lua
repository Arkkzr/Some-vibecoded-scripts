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

local settings = {
    mysteryBox = false,
    weapon = false,
    player = false,
}

local REFRESH_INTERVAL = 0.5

local MENU_X, MENU_Y = 20, 20
local MENU_W = 230
local TITLE_H = 34
local ROW_H = 28
local PAD = 8
local BOX_SIZE = 14
local MENU_KEY = 0xA1

local CONTENT_TOP = TITLE_H + PAD
local MENU_H = CONTENT_TOP + ROW_H * 3 + PAD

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

local globalEnv = getfenv(0)
local previous = globalEnv.__projectLazarus
if previous then
    previous.alive = false
    if previous.connection then
        pcall(function()
            previous.connection:Disconnect()
        end)
    end
    if previous.drawings then
        for i = 1, #previous.drawings do
            local obj = previous.drawings[i]
            pcall(function()
                obj:Remove()
            end)
        end
    end
end
globalEnv.__projectLazarus = INSTANCE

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
title.Outline = true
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
    label.Outline = true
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

applyLayout()
applyState()
applyVisibility()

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

local function refreshAnchor()
    anchor = nil

    local interact = workspaceService:FindFirstChild("Interact")
    local mbox = interact and interact:FindFirstChild("MysteryBox")
    if not mbox then
        return
    end

    local okDesc, parts = pcall(function()
        return mbox:GetDescendants()
    end)
    if not okDesc or not parts then
        return
    end

    local maxY = -math.huge
    local sumX, sumZ, count = 0, 0, 0

    for i = 1, #parts do
        local okPart, partPos, partSize = pcall(function()
            return parts[i].Position, parts[i].Size
        end)
        if okPart and typeof(partPos) == "Vector3" and typeof(partSize) == "Vector3" then
            local top = partPos.Y + partSize.Y / 2
            if top > maxY then
                maxY = top
            end
            sumX = sumX + partPos.X
            sumZ = sumZ + partPos.Z
            count = count + 1
        end
    end

    if count > 0 then
        anchor = Vector3.new(sumX / count, maxY + 0.5, sumZ / count)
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

local function frame()
    local now = tick()

    local menuDown = iskeypressed(MENU_KEY)
    if menuDown and not wasMenuPressed and isrbxactive() then
        menuVisible = not menuVisible
        if not menuVisible then
            dragging = false
        end
        applyVisibility()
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
            end
        end
    end

    wasPressed = pressed

    if not settings.mysteryBox then
        hideAllLabels()
        return
    end

    if not boxLabel then
        local okNew, newLabel = pcall(createLabel, "Mystery Box", Color3.fromRGB(255, 255, 0))
        if okNew then
            boxLabel = newLabel
        end
    end

    local interact = workspaceService:FindFirstChild("Interact")
    local mbox = interact and interact:FindFirstChild("MysteryBox")
    if not mbox then
        hideAllLabels()
        return
    end

    if not anchor or now - lastRefresh >= REFRESH_INTERVAL then
        refreshAnchor()
        lastRefresh = now
    end

    if not anchor then
        hideAllLabels()
        return
    end

    local screenPos, onScreen = WorldToScreen(anchor)
    if not onScreen then
        hideAllLabels()
        return
    end

    local sx = screenPos.X
    local sy = screenPos.Y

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

INSTANCE.connection = RunService.RenderStepped:Connect(function()
    if not INSTANCE.alive then
        return
    end
    local ok, err = pcall(frame)
    if not ok then
        local now = tick()
        if now - lastWarn > 1 then
            lastWarn = now
            warn("ProjectLazarus: " .. tostring(err))
        end
        pcall(hideAllLabels)
    end
end)
