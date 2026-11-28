local camera = game.Workspace.CurrentCamera
local player = game.Players.LocalPlayer
local httpService = game:GetService("HttpService")

local specBackground = Drawing.new("Square")
specBackground.Filled = true
specBackground.Color = Color3.fromRGB(0, 0, 0)
specBackground.Transparency = 0.5
specBackground.Visible = true
specBackground.Thickness = 0

local specText = Drawing.new("Text")
specText.Outline = true
specText.Font = Drawing.Fonts.SystemBold
specText.Size = 14
specText.Center = false
specText.Color = Color3.fromRGB(255, 255, 255)
specText.Visible = true

local function updateSpectatorHud()
    local spectators = player:GetAttribute("Spectators") or 0

    specText.Text = "Spectators: " .. tostring(spectators)

    local viewport = camera.ViewportSize
    local textWidth = 105
    local textHeight = 20
    local padding = 8

    local bgX = padding + 10
    local bgY = (viewport.Y / 2) - (textHeight / 2)

    specBackground.Position = Vector2.new(bgX, bgY)
    specBackground.Size = Vector2.new(textWidth, textHeight)
    specBackground.Visible = true

    specText.Position = Vector2.new(bgX + 6, bgY + 2)
    specText.Visible = true
end

local enemyBackground = Drawing.new("Square")
enemyBackground.Filled = true
enemyBackground.Color = Color3.fromRGB(0, 0, 0)
enemyBackground.Transparency = 0.5
enemyBackground.Visible = false
enemyBackground.Thickness = 0

local enemyTitle = Drawing.new("Text")
enemyTitle.Outline = true
enemyTitle.Font = Drawing.Fonts.SystemBold
enemyTitle.Size = 14
enemyTitle.Center = false
enemyTitle.Color = Color3.fromRGB(255, 255, 255)
enemyTitle.Visible = false

local enemyData = {}

local WEAPONS_WITH_AMMO = {
    ["AK-47"] = true,
    ["M4A4"] = true,
    ["M4A1-S"] = true,
    ["AWP"] = true,
    ["SSG 08"] = true,
    ["AUG"] = true,
    ["SG 553"] = true,
    ["Glock-18"] = true,
    ["USP-S"] = true,
    ["P250"] = true,
    ["Five-SeveN"] = true,
    ["Tec-9"] = true,
    ["Desert Eagle"] = true,
    ["R8 Revolver"] = true,
    ["Dual Berettas"] = true,
    ["CZ75-Auto"] = true,
    ["Galil AR"] = true,
    ["FAMAS"] = true,
    ["MAC-10"] = true,
    ["MP9"] = true,
    ["MP7"] = true,
    ["UMP-45"] = true,
    ["P90"] = true,
    ["Negev"] = true,
    ["M249"] = true,
    ["SCAR-20"] = true,
    ["G3SG1"] = true,
    ["Nova"] = true,
    ["XM1014"] = true,
    ["MAG-7"] = true,
    ["Sawed-Off"] = true,
}

local SLOT_NAMES = { "Slot1", "Slot2", "Slot3", "Slot4", "Slot5" }

local function getOrCreateLabels(index)
    if not enemyData[index] then
        local nameLabel = Drawing.new("Text")
        nameLabel.Outline = true
        nameLabel.Font = Drawing.Fonts.SystemBold
        nameLabel.Size = 13
        nameLabel.Center = false
        nameLabel.Color = Color3.fromRGB(255, 255, 255)
        nameLabel.Visible = false

        local slotLabels = {}
        for i = 1, 5 do
            local slotLabel = Drawing.new("Text")
            slotLabel.Outline = true
            slotLabel.Font = Drawing.Fonts.SystemBold
            slotLabel.Size = 12
            slotLabel.Center = false
            slotLabel.Color = Color3.fromRGB(255, 255, 255)
            slotLabel.Visible = false
            table.insert(slotLabels, slotLabel)
        end

        local moneyLabel = Drawing.new("Text")
        moneyLabel.Outline = true
        moneyLabel.Font = Drawing.Fonts.SystemBold
        moneyLabel.Size = 12
        moneyLabel.Center = false
        moneyLabel.Color = Color3.fromRGB(100, 255, 100)
        moneyLabel.Visible = false

        enemyData[index] = {
            name = nameLabel,
            slots = slotLabels,
            money = moneyLabel,
        }
    end
    return enemyData[index]
end

local function parseSlot(slotJson)
    if not slotJson or slotJson == "" then
        return nil
    end
    local ok, data = pcall(function() return httpService:JSONDecode(slotJson) end)
    if not ok or not data or type(data) ~= "table" then
        return nil
    end
    return data.Weapon
end

local function parseCurrent(equippedJson)
    if not equippedJson or equippedJson == "" then
        return nil
    end
    local ok, data = pcall(function() return httpService:JSONDecode(equippedJson) end)
    if not ok or not data or type(data) ~= "table" then
        return nil
    end
    return data
end

local function isPlayerDead(p)
    local playerDead = p:GetAttribute("Dead")
    if playerDead == true then return true end
    local char = p.Character
    if char then
        local charDead = char:GetAttribute("Dead")
        if charDead == true then return true end
    end
    return false
end

local enemyUpdateInterval = 0.15
local lastEnemyUpdate = 0

local function updateEnemyHud()
    if not iskeypressed(0x09) then
        enemyBackground.Visible = false
        enemyTitle.Visible = false
        for _, data in pairs(enemyData) do
            data.name.Visible = false
            for _, slot in ipairs(data.slots) do
                slot.Visible = false
            end
            data.money.Visible = false
        end
        return
    end

    local now = tick()
    if now - lastEnemyUpdate < enemyUpdateInterval then return end
    lastEnemyUpdate = now

    local myTeam = player:GetAttribute("Team")
    if not myTeam then
        enemyBackground.Visible = false
        enemyTitle.Visible = false
        for _, data in pairs(enemyData) do
            data.name.Visible = false
            for _, slot in ipairs(data.slots) do
                slot.Visible = false
            end
            data.money.Visible = false
        end
        return
    end

    local enemies = {}
    for _, p in ipairs(game.Players:GetPlayers()) do
        if p ~= player then
            local team = p:GetAttribute("Team")
            if team and team ~= myTeam then
                local equippedJson = p:GetAttribute("CurrentEquipped")
                local currentData = parseCurrent(equippedJson)
                local currentName = currentData and currentData.Name or nil
                local currentRounds = currentData and currentData.Rounds
                local currentCapacity = currentData and currentData.Capacity

                local slots = {}
                for i, slotName in ipairs(SLOT_NAMES) do
                    local slotJson = p:GetAttribute(slotName)
                    local slotWeapon = parseSlot(slotJson)
                    local text = "Empty"
                    local equipped = false
                    local isC4 = false
                    if slotWeapon then
                        if slotWeapon == "C4" then
                            text = "C4"
                            isC4 = true
                        elseif slotWeapon == currentName and WEAPONS_WITH_AMMO[slotWeapon] and currentRounds and currentCapacity then
                            text = slotWeapon .. " (" .. currentRounds .. "/" .. currentCapacity .. ")"
                            equipped = true
                        else
                            text = slotWeapon
                            if slotWeapon == currentName then
                                equipped = true
                            end
                        end
                    end
                    slots[i] = {
                        text = text,
                        equipped = equipped,
                        isC4 = isC4,
                    }
                end

                local money = p:GetAttribute("Money") or 0
                local dead = isPlayerDead(p)
                local displayName = p.Name
                if dead then
                    displayName = p.Name .. " (DEAD)"
                end

                table.insert(enemies, {
                    name = displayName,
                    slots = slots,
                    money = money,
                })
            end
        end
    end

    local viewport = camera.ViewportSize
    local padding = 10
    local nameHeight = 22
    local slotHeight = 16
    local moneyHeight = 18
    local blockHeight = nameHeight + (slotHeight * 5) + moneyHeight + 6
    local headerHeight = 30

    local maxWidth = 220
    for _, enemy in ipairs(enemies) do
        local nameWidth = #enemy.name * 8 + 20
        local w = nameWidth
        for _, slot in ipairs(enemy.slots) do
            local slotWidth = (#slot.text + 4) * 7 + 20
            if slotWidth > w then w = slotWidth end
        end
        local moneyWidth = #("$" .. tostring(enemy.money)) * 7 + 20
        if moneyWidth > w then w = moneyWidth end
        if w > maxWidth then
            maxWidth = w
        end
    end

    local totalHeight = headerHeight + (#enemies * blockHeight) + padding
    local bgX = viewport.X - maxWidth - padding - 10
    local bgY = (viewport.Y / 2) - (totalHeight / 2)

    enemyBackground.Position = Vector2.new(bgX, bgY)
    enemyBackground.Size = Vector2.new(maxWidth, totalHeight)
    enemyBackground.Visible = true

    enemyTitle.Text = "Enemies (" .. #enemies .. ")"
    enemyTitle.Position = Vector2.new(bgX + 8, bgY + 6)
    enemyTitle.Visible = true

    local yOffset = bgY + headerHeight
    for i, enemy in ipairs(enemies) do
        local data = getOrCreateLabels(i)
        data.name.Text = enemy.name
        data.name.Position = Vector2.new(bgX + 8, yOffset)
        data.name.Visible = true

        local slotY = yOffset + nameHeight
        for j, slot in ipairs(enemy.slots) do
            local slotLabel = data.slots[j]
            slotLabel.Text = "[" .. j .. "] " .. slot.text
            slotLabel.Position = Vector2.new(bgX + 16, slotY)
            if slot.isC4 then
                slotLabel.Color = Color3.fromRGB(255, 0, 0)
            elseif slot.equipped then
                slotLabel.Color = Color3.fromRGB(255, 165, 0)
            else
                slotLabel.Color = Color3.fromRGB(255, 255, 255)
            end
            slotLabel.Visible = true
            slotY = slotY + slotHeight
        end

        data.money.Text = "$" .. tostring(enemy.money)
        data.money.Position = Vector2.new(bgX + 16, slotY)
        data.money.Visible = true

        yOffset = yOffset + blockHeight
    end

    for idx, data in pairs(enemyData) do
        if idx > #enemies then
            data.name.Visible = false
            for _, slot in ipairs(data.slots) do
                slot.Visible = false
            end
            data.money.Visible = false
        end
    end
end

local bombTitle = Drawing.new("Text")
bombTitle.Outline = true
bombTitle.Font = Drawing.Fonts.SystemBold
bombTitle.Size = 12
bombTitle.Center = true
bombTitle.Color = Color3.fromRGB(255, 50, 50)
bombTitle.Visible = false

local bombTimerText = Drawing.new("Text")
bombTimerText.Outline = true
bombTimerText.Font = Drawing.Fonts.SystemBold
bombTimerText.Size = 18
bombTimerText.Center = true
bombTimerText.Color = Color3.fromRGB(255, 50, 50)
bombTimerText.Visible = false

local function formatTime(seconds)
    if not seconds then return "0:00" end
    seconds = math.max(0, math.floor(seconds))
    local mins = math.floor(seconds / 60)
    local secs = seconds % 60
    return string.format("%d:%02d", mins, secs)
end

local bombUpdateInterval = 0.1
local lastBombUpdate = 0

local function updateBombTimer()
    local now = tick()
    if now - lastBombUpdate < bombUpdateInterval then return end
    lastBombUpdate = now

    local gameState = game.Workspace:GetAttribute("GameState")
    local timer = game.Workspace:GetAttribute("Timer") or 0

    local isBombPlanted = false
    if gameState == "Round In Progress" and timer <= 40 then
        isBombPlanted = true
    end

    if not isBombPlanted then
        bombTitle.Visible = false
        bombTimerText.Visible = false
        return
    end

    local viewport = camera.ViewportSize
    local y = 130

    bombTitle.Text = "BOMB PLANTED"
    bombTitle.Position = Vector2.new(viewport.X / 2, y)
    bombTitle.Visible = true

    bombTimerText.Text = formatTime(timer)
    bombTimerText.Position = Vector2.new(viewport.X / 2, y + 16)
    bombTimerText.Visible = true
end

local RunService = game:GetService("RunService")
RunService.RenderStepped:Connect(function()
    updateSpectatorHud()
    updateEnemyHud()
    updateBombTimer()
end)
