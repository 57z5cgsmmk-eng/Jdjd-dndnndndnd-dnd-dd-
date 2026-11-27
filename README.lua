local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local COLORS = {
    bg          = Color3.fromRGB(8, 8, 10),
    surface     = Color3.fromRGB(18, 18, 22),
    disabled    = Color3.fromRGB(28, 28, 34),
    accentBright= Color3.fromRGB(255, 215, 0),   -- Jaune (Bouton activé)
    text        = Color3.fromRGB(240, 240, 245),
    white       = Color3.fromRGB(255, 255, 255),
    black       = Color3.fromRGB(0, 0, 0),
}

local FONT = Enum.Font.GothamBlack
local BG_IMAGE_ID = "rbxassetid://133146589354241"

-- ============================================================
-- PACKET LAGGER LOGIC
-- ============================================================
local SRC = [==[
local RS = game:GetService("ReplicatedStorage")
local Event
do
    local ok, net = pcall(function()
        return RS:WaitForChild("Packages"):WaitForChild("Net")
    end)
    if ok and net then
        local kids = net:GetChildren()
        Event = kids[6]
    end
end
local state = { running = false, thread = nil, power = 12000, payload = nil }
local function setPower(v)
    local n = math.floor(tonumber(v) or 0)
    if n < 100 then n = 100 end
    if n > 100000 then n = 100000 end
    state.power   = n
    state.payload = table.create(n, function() end)
end
local function start()
    if state.running then return end
    if not Event then return end
    state.running = true
    if not state.payload then
        state.payload = table.create(state.power, function() end)
    end
    state.thread = task.spawn(function()
        while state.running do
            for _ = 1, 3 do
                pcall(function()
                    if Event then Event:FireServer(state.payload) end
                end)
            end
            task.wait(0.01)
        end
    end)
end
local function stop()
    state.running = false
    if state.thread then
        pcall(task.cancel, state.thread)
        state.thread = nil
    end
end
return {
    start     = start,
    stop      = stop,
    isRunning = function() return state.running end,
    setPower  = setPower,
    getPower  = function() return state.power end,
}
]==]

local loader = coroutine.create(function()
    local chunk = loadstring(SRC)
    if not chunk then return end
    local ok, result = pcall(chunk)
    if ok and type(result) == "table" then _G.__ALT = result end
end)
coroutine.resume(loader); loader = nil
local api = _G.__ALT; _G.__ALT = nil

-- ============================================================
-- SETTINGS PERSISTENCE
-- ============================================================
local SETTINGS_FILE       = "IblisHub_Settings.txt"
local LEGACY_KEYBIND_FILE = "SoulHub_Keybind.txt"

local PACKET_POWER_MIN = 100
local PACKET_POWER_MAX = 100000
local packetPower      = 12000

local savedData = {
    position  = UDim2.new(0.5, 0, 0.5, 0),
    active    = false,
    toggleKey = Enum.KeyCode.X,
    panelPos  = UDim2.new(0.5, 150, 0.5, 0), -- Position par défaut du panneau
    isLocked  = false
}

local fileAPIsOK = (type(writefile) == "function" and type(readfile) == "function")

local function loadSettings()
    local data = {
        toggleKey     = nil,
        packetPower   = nil,
        pos           = nil,
        panelPos      = nil,
        isLocked      = false,
    }
    pcall(function()
        local raw = nil
        if isfile and isfile(SETTINGS_FILE) then
            raw = readfile(SETTINGS_FILE)
        end
        if raw and raw ~= "" then
            for line in raw:gmatch("[^\r\n]+") do
                local k, v = line:match("^%s*([%w_]+)%s*=%s*(.-)%s*$")
                if k == "toggleKey" then
                    data.toggleKey = v
                elseif k == "packetPower" then
                    data.packetPower = tonumber(v)
                elseif k == "isLocked" then
                    data.isLocked = (v == "1")
                elseif k == "posScaleX" then
                    data.pos = data.pos or {}
                    data.pos[1] = tonumber(v)
                elseif k == "posOffX" then
                    data.pos = data.pos or {}
                    data.pos[2] = tonumber(v)
                elseif k == "posScaleY" then
                    data.pos = data.pos or {}
                    data.pos[3] = tonumber(v)
                elseif k == "posOffY" then
                    data.pos = data.pos or {}
                    data.pos[4] = tonumber(v)
                elseif k == "panelScaleX" then
                    data.panelPos = data.panelPos or {}
                    data.panelPos[1] = tonumber(v)
                elseif k == "panelOffX" then
                    data.panelPos = data.panelPos or {}
                    data.panelPos[2] = tonumber(v)
                elseif k == "panelScaleY" then
                    data.panelPos = data.panelPos or {}
                    data.panelPos[3] = tonumber(v)
                elseif k == "panelOffY" then
                    data.panelPos = data.panelPos or {}
                    data.panelPos[4] = tonumber(v)
                end
            end
        elseif isfile and isfile(LEGACY_KEYBIND_FILE) then
            local name = readfile(LEGACY_KEYBIND_FILE)
            if name and name ~= "" then data.toggleKey = name end
        end
    end)

    if data.toggleKey then
        local ok, k = pcall(function() return Enum.KeyCode[data.toggleKey] end)
        if ok and k then savedData.toggleKey = k end
    end

    if data.packetPower and data.packetPower > 0 then
        packetPower = math.clamp(math.floor(data.packetPower), PACKET_POWER_MIN, PACKET_POWER_MAX)
    end
    if data.pos and data.pos[1] and data.pos[2] and data.pos[3] and data.pos[4] then
        savedData.position = UDim2.new(data.pos[1], data.pos[2], data.pos[3], data.pos[4])
    end
    if data.panelPos and data.panelPos[1] and data.panelPos[2] and data.panelPos[3] and data.panelPos[4] then
        savedData.panelPos = UDim2.new(data.panelPos[1], data.panelPos[2], data.panelPos[3], data.panelPos[4])
    end
    
    savedData.isLocked = data.isLocked
end

local function saveSettings()
    if not fileAPIsOK then return end
    pcall(function()
        local pos = savedData.position
        local pPos = savedData.panelPos
        writefile(SETTINGS_FILE, table.concat({
            "toggleKey="     .. savedData.toggleKey.Name,
            "packetPower="   .. tostring(packetPower),
            "isLocked="      .. (savedData.isLocked and "1" or "0"),
            "posScaleX="     .. tostring(pos.X.Scale),
            "posOffX="       .. tostring(pos.X.Offset),
            "posScaleY="     .. tostring(pos.Y.Scale),
            "posOffY="       .. tostring(pos.Y.Offset),
            "panelScaleX="   .. tostring(pPos.X.Scale),
            "panelOffX="     .. tostring(pPos.X.Offset),
            "panelScaleY="   .. tostring(pPos.Y.Scale),
            "panelOffY="     .. tostring(pPos.Y.Offset),
        }, "\n"))
    end)
end

loadSettings()

if api and api.setPower then
    pcall(api.setPower, packetPower)
end

-- ============================================================
-- DIMENSIONS
-- ============================================================
local W            = 300
local MAIN_H       = 70
local SP_W         = 240
local SP_H         = 140

local CORNER = UDim.new(0, 8)

-- ============================================================
-- SCREEN GUI
-- ============================================================
local screenGui = Instance.new("ScreenGui")
screenGui.Name           = "IblisHubUI"
screenGui.ResetOnSpawn   = false
screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
screenGui.IgnoreGuiInset = true
screenGui.Parent         = playerGui

-- ============================================================
-- MENU PRINCIPAL (Wrapper)
-- ============================================================
local wrapper = Instance.new("Frame")
wrapper.Name                = "Wrapper"
wrapper.Size                = UDim2.new(0, W, 0, MAIN_H)
wrapper.Position            = savedData.position
wrapper.AnchorPoint         = Vector2.new(0.5, 0)
wrapper.BackgroundTransparency = 1
wrapper.BorderSizePixel     = 0
wrapper.ClipsDescendants    = false
wrapper.Parent              = screenGui

local main = Instance.new("Frame")
main.Name               = "Main"
main.Size               = UDim2.new(0, W, 0, MAIN_H)
main.Position           = UDim2.new(0, 0, 0, 0)
main.BackgroundColor3   = COLORS.bg
main.BorderSizePixel    = 0
main.ClipsDescendants   = false
main.ZIndex             = 2
main.Parent             = wrapper

local mainCorner = Instance.new("UICorner")
mainCorner.CornerRadius = CORNER
mainCorner.Parent       = main

local bgImage = Instance.new("ImageLabel")
bgImage.Size                = UDim2.new(1, 0, 1, 0)
bgImage.BackgroundTransparency = 1
bgImage.Image               = BG_IMAGE_ID
bgImage.ImageTransparency   = 0
bgImage.ScaleType           = Enum.ScaleType.Crop
bgImage.ZIndex              = 2
bgImage.Parent              = main

local bgCorner = Instance.new("UICorner")
bgCorner.CornerRadius = CORNER
bgCorner.Parent       = bgImage

local titleLabel = Instance.new("TextLabel")
titleLabel.Size               = UDim2.new(0, 160, 1, 0)
titleLabel.Position           = UDim2.new(0, 15, 0, 0)
titleLabel.BackgroundTransparency = 1
titleLabel.Font               = FONT
titleLabel.Text               = "IBLIS HUB"
titleLabel.TextColor3         = COLORS.text
titleLabel.TextSize           = 22
titleLabel.TextXAlignment     = Enum.TextXAlignment.Left
titleLabel.TextYAlignment     = Enum.TextYAlignment.Center
titleLabel.TextWrapped        = false
titleLabel.ZIndex             = 5
titleLabel.Parent             = main

local toggleBtn = Instance.new("TextButton")
toggleBtn.Size            = UDim2.new(0, 75, 0, 32)
toggleBtn.Position        = UDim2.new(0, 180, 0.5, 0)
toggleBtn.AnchorPoint     = Vector2.new(0, 0.5)
toggleBtn.BackgroundColor3 = COLORS.disabled
toggleBtn.BorderSizePixel = 0
toggleBtn.Font            = FONT
toggleBtn.Text            = "OFF"
toggleBtn.TextColor3      = COLORS.white
toggleBtn.TextSize        = 12
toggleBtn.AutoButtonColor = false
toggleBtn.ZIndex          = 5
toggleBtn.Parent          = main

local toggleCorner = Instance.new("UICorner")
toggleCorner.CornerRadius = UDim.new(0, 6)
toggleCorner.Parent       = toggleBtn

local gearBtn = Instance.new("TextButton")
gearBtn.Size            = UDim2.new(0, 30, 0, 30)
gearBtn.Position        = UDim2.new(1, -42, 0.5, 0)
gearBtn.AnchorPoint     = Vector2.new(0, 0.5)
gearBtn.BackgroundColor3 = COLORS.surface
gearBtn.BorderSizePixel = 0
gearBtn.Font            = FONT
gearBtn.Text            = "⚙"
gearBtn.TextColor3      = COLORS.white
gearBtn.TextSize        = 18
gearBtn.AutoButtonColor = false
gearBtn.ZIndex          = 5
gearBtn.Parent          = main

local gearCorner = Instance.new("UICorner")
gearCorner.CornerRadius = UDim.new(0, 6)
gearCorner.Parent       = gearBtn

-- ============================================================
-- SETTINGS PANEL (Détaché et flottant)
-- ============================================================
local settingsPanel = Instance.new("Frame")
settingsPanel.Name              = "SettingsPanel"
settingsPanel.Size              = UDim2.new(0, SP_W, 0, SP_H)
settingsPanel.Position          = savedData.panelPos -- Position indépendante
settingsPanel.BackgroundColor3  = COLORS.surface
settingsPanel.BorderSizePixel   = 0
settingsPanel.Visible           = false
settingsPanel.ZIndex            = 10
settingsPanel.ClipsDescendants  = false
settingsPanel.Parent            = screenGui -- Détaché du menu

local spCorner = Instance.new("UICorner")
spCorner.CornerRadius = CORNER
spCorner.Parent       = settingsPanel

local spBg = Instance.new("ImageLabel")
spBg.Size                  = UDim2.new(1, 0, 1, 0)
spBg.BackgroundTransparency = 1
spBg.Image                 = BG_IMAGE_ID
spBg.ImageTransparency     = 0
spBg.ScaleType             = Enum.ScaleType.Crop
spBg.ZIndex                = 10
spBg.Parent                = settingsPanel

local spBgCorner = Instance.new("UICorner")
spBgCorner.CornerRadius = CORNER
spBgCorner.Parent       = spBg

-- ---------- Row 1 : Toggle Key ----------
local kbLabel = Instance.new("TextLabel")
kbLabel.Size               = UDim2.new(0, 100, 0, 30)
kbLabel.Position           = UDim2.new(0, 12, 0, 15)
kbLabel.BackgroundTransparency = 1
kbLabel.Font               = FONT
kbLabel.Text               = "Toggle Key:"
kbLabel.TextColor3         = COLORS.text
kbLabel.TextSize           = 11
kbLabel.TextXAlignment     = Enum.TextXAlignment.Left
kbLabel.TextYAlignment     = Enum.TextYAlignment.Center
kbLabel.ZIndex             = 11
kbLabel.Parent             = settingsPanel

local keybindBtn = Instance.new("TextButton")
keybindBtn.Size            = UDim2.new(0, 90, 0, 26)
keybindBtn.Position        = UDim2.new(1, -12, 0, 30)
keybindBtn.AnchorPoint     = Vector2.new(1, 0.5)
keybindBtn.BackgroundColor3 = COLORS.disabled
keybindBtn.BorderSizePixel = 0
keybindBtn.Font            = FONT
keybindBtn.Text            = "[ " .. savedData.toggleKey.Name .. " ]"
keybindBtn.TextColor3      = COLORS.white
keybindBtn.TextSize        = 11
keybindBtn.AutoButtonColor = false
keybindBtn.ZIndex          = 11
keybindBtn.Parent          = settingsPanel

local kbCorner = Instance.new("UICorner")
kbCorner.CornerRadius = UDim.new(0, 6)
kbCorner.Parent       = keybindBtn

-- ---------- Row 2 : Packet Power ----------
local ppLabel = Instance.new("TextLabel")
ppLabel.Size               = UDim2.new(0, 120, 0, 30)
ppLabel.Position           = UDim2.new(0, 12, 0, 60)
ppLabel.BackgroundTransparency = 1
ppLabel.Font               = FONT
ppLabel.Text               = "Packet Power:"
ppLabel.TextColor3         = COLORS.text
ppLabel.TextSize           = 11
ppLabel.TextXAlignment     = Enum.TextXAlignment.Left
ppLabel.TextYAlignment     = Enum.TextYAlignment.Center
ppLabel.ZIndex             = 11
ppLabel.Parent             = settingsPanel

local ppInput = Instance.new("TextBox")
ppInput.Size            = UDim2.new(0, 90, 0, 26)
ppInput.Position        = UDim2.new(1, -12, 0, 75)
ppInput.AnchorPoint     = Vector2.new(1, 0.5)
ppInput.BackgroundColor3 = COLORS.disabled
ppInput.BorderSizePixel = 0
ppInput.Font            = FONT
ppInput.Text            = tostring(packetPower)
ppInput.TextColor3      = COLORS.white
ppInput.TextSize        = 11
ppInput.ClearTextOnFocus = false
ppInput.ZIndex          = 11
ppInput.Parent          = settingsPanel

local ppCorner = Instance.new("UICorner")
ppCorner.CornerRadius = UDim.new(0, 6)
ppCorner.Parent       = ppInput

-- ---------- Row 3 : Lock UI ----------
local lockLabel = Instance.new("TextLabel")
lockLabel.Size               = UDim2.new(0, 100, 0, 30)
lockLabel.Position           = UDim2.new(0, 12, 0, 105)
lockLabel.BackgroundTransparency = 1
lockLabel.Font               = FONT
lockLabel.Text               = "Lock UI:"
lockLabel.TextColor3         = COLORS.text
lockLabel.TextSize           = 11
lockLabel.TextXAlignment     = Enum.TextXAlignment.Left
lockLabel.TextYAlignment     = Enum.TextYAlignment.Center
lockLabel.ZIndex             = 11
lockLabel.Parent             = settingsPanel

local lockBtn = Instance.new("TextButton")
lockBtn.Size            = UDim2.new(0, 90, 0, 26)
lockBtn.Position        = UDim2.new(1, -12, 0, 120)
lockBtn.AnchorPoint     = Vector2.new(1, 0.5)
lockBtn.BackgroundColor3 = COLORS.disabled
lockBtn.BorderSizePixel = 0
lockBtn.Font            = FONT
lockBtn.Text            = "OFF"
lockBtn.TextColor3      = COLORS.white
lockBtn.TextSize        = 11
lockBtn.AutoButtonColor = false
lockBtn.ZIndex          = 11
lockBtn.Parent          = settingsPanel

local lockCorner = Instance.new("UICorner")
lockCorner.CornerRadius = UDim.new(0, 6)
lockCorner.Parent       = lockBtn

local function updateLockUI()
    if savedData.isLocked then
        lockBtn.BackgroundColor3 = COLORS.accentBright
        lockBtn.TextColor3       = COLORS.black
        lockBtn.Text             = "ON"
    else
        lockBtn.BackgroundColor3 = COLORS.disabled
        lockBtn.TextColor3       = COLORS.white
        lockBtn.Text             = "OFF"
    end
end
updateLockUI()

lockBtn.MouseButton1Click:Connect(function()
    savedData.isLocked = not savedData.isLocked
    updateLockUI()
    saveSettings()
end)

-- ============================================================
-- FLAGS
-- ============================================================
local active       = false
local isBinding    = false
local settingsOpen = false

-- ============================================================
-- PACKET LAGGER TOGGLE
-- ============================================================
local function setActive(state)
    active = state
    if state then
        toggleBtn.BackgroundColor3 = COLORS.accentBright
        toggleBtn.Text             = "ON"
        toggleBtn.TextColor3       = COLORS.black
        if api and api.start then pcall(api.start) end
    else
        toggleBtn.BackgroundColor3 = COLORS.disabled
        toggleBtn.Text             = "OFF"
        toggleBtn.TextColor3       = COLORS.white
        if api and api.stop then pcall(api.stop) end
    end
end

toggleBtn.MouseButton1Click:Connect(function() setActive(not active) end)

-- ============================================================
-- GEAR → TOGGLE SETTINGS
-- ============================================================
gearBtn.MouseButton1Click:Connect(function()
    settingsOpen = not settingsOpen
    settingsPanel.Visible = settingsOpen
    gearBtn.TextColor3 = settingsOpen and COLORS.accentBright or COLORS.white
end)

-- ============================================================
-- KEYBIND
-- ============================================================
keybindBtn.MouseButton1Click:Connect(function()
    if isBinding then return end
    isBinding = true
    keybindBtn.Text      = "Press a key..."
    keybindBtn.TextColor3 = COLORS.accentBright
end)

-- ============================================================
-- PACKET POWER INPUT
-- ============================================================
ppInput.FocusLost:Connect(function()
    local val = tonumber(ppInput.Text)
    if val and val > 0 then
        packetPower = math.clamp(math.floor(val), PACKET_POWER_MIN, PACKET_POWER_MAX)
    end
    ppInput.Text = tostring(packetPower)
    if api and api.setPower then
        pcall(api.setPower, packetPower)
    end
    saveSettings()
end)

-- ============================================================
-- DRAG LOGIC
-- ============================================================
local dragging, dragStart, startPos = false, nil, nil
local isDraggingPanel, panelDragStart, panelStartPos = false, nil, nil

-- Drag du Menu
main.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1
    or input.UserInputType == Enum.UserInputType.Touch then
        if savedData.isLocked then return end
        dragging  = true
        dragStart = input.Position
        startPos  = wrapper.Position
    end
end)

-- Drag du Panneau
settingsPanel.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1
    or input.UserInputType == Enum.UserInputType.Touch then
        if savedData.isLocked then return end
        if input.Target and (input.Target:IsA("TextButton") or input.Target:IsA("TextBox")) then return end
        
        isDraggingPanel = true
        panelDragStart  = input.Position
        panelStartPos   = settingsPanel.Position
    end
end)

UserInputService.InputChanged:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
        if dragging then
            local delta = input.Position - dragStart
            wrapper.Position = UDim2.new(
                startPos.X.Scale, startPos.X.Offset + delta.X,
                startPos.Y.Scale, startPos.Y.Offset + delta.Y
            )
        elseif isDraggingPanel then
            local delta = input.Position - panelDragStart
            settingsPanel.Position = UDim2.new(
                panelStartPos.X.Scale, panelStartPos.X.Offset + delta.X,
                panelStartPos.Y.Scale, panelStartPos.Y.Offset + delta.Y
            )
        end
    end
end)

UserInputService.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1
    or input.UserInputType == Enum.UserInputType.Touch then
        if dragging then
            savedData.position = wrapper.Position
            saveSettings()
        end
        if isDraggingPanel then
            savedData.panelPos = settingsPanel.Position
            saveSettings()
        end
        dragging = false
        isDraggingPanel = false
    end
end)

-- ============================================================
-- GLOBAL INPUT
-- ============================================================
UserInputService.InputBegan:Connect(function(input, gameProcessed)
    if gameProcessed then return end

    if isBinding then
        if input.UserInputType == Enum.UserInputType.Keyboard
        or input.UserInputType == Enum.UserInputType.Gamepad1 then
            savedData.toggleKey  = input.KeyCode
            keybindBtn.Text      = "[ " .. savedData.toggleKey.Name .. " ]"
            keybindBtn.TextColor3 = COLORS.white
            isBinding            = false
            saveSettings()
        end
        return
    end

    if input.KeyCode == savedData.toggleKey then
        setActive(not active)
    end
end)
