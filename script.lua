--[[
    =====================================================
    Da Hood Script | Potassium Executor
    Author  : offerlove
    GitHub  : https://github.com/offerlove/scripts
    Config  : https://raw.githubusercontent.com/offerlove/scripts/main/config.json
    Inject  : loadstring(game:HttpGet("https://raw.githubusercontent.com/offerlove/scripts/main/script.lua"))()
    Poll    : every 2 seconds via jsDelivr (instant cache)
    =====================================================
]]--

-- ═══════════════════════════════════════════════════════
--  SERVICES
-- ═══════════════════════════════════════════════════════

local Players          = game:GetService("Players")
local RunService       = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local HttpService      = game:GetService("HttpService")
local TweenService     = game:GetService("TweenService")
local Lighting         = game:GetService("Lighting")
local StarterGui       = game:GetService("StarterGui")
local GuiService       = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- ═══════════════════════════════════════════════════════
--  CONSTANTS
-- ═══════════════════════════════════════════════════════

local CONFIG_URL   = "https://raw.githubusercontent.com/offerlove/scripts/main/config.json"
local SCRIPT_NAME  = "[DaHood]"
local POLL_RATE    = 2       -- seconds between config fetches
local VERSION      = "2.0.0"

-- ═══════════════════════════════════════════════════════
--  GLOBALS
-- ═══════════════════════════════════════════════════════

local lp           = Players.LocalPlayer
local mouse        = lp:GetMouse()
local Camera       = workspace.CurrentCamera
local cfg          = {}
local lastRaw      = ""
local toggles      = {}
local pollTimer    = 0
local connections  = {}
local espObjects   = {}
local chamsParts   = {}
local flyBG        = nil
local flyBV        = nil
local flyActive    = false
local macroTimer   = 0
local tbCooldown   = false
local noclipActive = false
local rageModeOn   = false
local wallBangOn   = false

-- ═══════════════════════════════════════════════════════
--  UTILITY FUNCTIONS
-- ═══════════════════════════════════════════════════════

-- safely get a nested value from a table using dot-path keys
local function deepGet(t, ...)
    local cur = t
    for _, k in ipairs({...}) do
        if type(cur) ~= "table" then return nil end
        cur = cur[k]
        if cur == nil then return nil end
    end
    return cur
end

-- check if a feature is enabled in config
local function isOn(...)
    local v = deepGet(cfg, ...)
    if type(v) == "table" then return v.Enabled == true end
    return v == true
end

-- get current character (safe)
local function getChar()
    return lp.Character
end

-- get HumanoidRootPart (safe)
local function getRoot()
    local c = getChar()
    if not c then return nil end
    return c:FindFirstChild("HumanoidRootPart")
end

-- get Humanoid (safe)
local function getHum()
    local c = getChar()
    if not c then return nil end
    return c:FindFirstChildOfClass("Humanoid")
end

-- map key name string to KeyCode enum
local keyMap = {}
for _, v in pairs(Enum.KeyCode:GetEnumItems()) do
    keyMap[v.Name] = v
end

local function getKey(k)
    if not k or k == "None" then return Enum.KeyCode.Unknown end
    return keyMap[k] or Enum.KeyCode.Unknown
end

-- world to screen (returns Vector2, bool)
local function worldToScreen(pos)
    local sp, vis = Camera:WorldToScreenPoint(pos)
    return Vector2.new(sp.X, sp.Y), vis, sp.Z
end

-- screen center
local function screenCenter()
    return Vector2.new(Camera.ViewportSize.X / 2, Camera.ViewportSize.Y / 2)
end

-- distance between two Vector3 positions
local function dist3(a, b)
    return (a - b).Magnitude
end

-- clamp a number
local function clamp(v, mn, mx)
    return math.max(mn, math.min(mx, v))
end

-- round to decimals
local function round(n, dec)
    local m = 10 ^ (dec or 0)
    return math.floor(n * m + 0.5) / m
end

-- print with prefix
local function log(msg)
    print(SCRIPT_NAME .. " " .. tostring(msg))
end

-- notification (safe)
local function notify(title, text, dur)
    pcall(function()
        StarterGui:SetCore("SendNotification", {
            Title    = title or SCRIPT_NAME,
            Text     = text  or "",
            Duration = dur   or 3,
        })
    end)
end

-- disconnect a list of connections
local function disconnectAll(list)
    for _, c in pairs(list) do
        if c and typeof(c) == "RBXScriptConnection" then
            pcall(function() c:Disconnect() end)
        end
    end
end

-- safely destroy an instance
local function safeDestroy(obj)
    if obj and obj.Parent then
        pcall(function() obj:Destroy() end)
    end
end

-- get all alive enemy players
local function getEnemies()
    local list = {}
    for _, p in pairs(Players:GetPlayers()) do
        if p ~= lp and p.Character then
            local h   = p.Character:FindFirstChildOfClass("Humanoid")
            local hrp = p.Character:FindFirstChild("HumanoidRootPart")
            if h and hrp and h.Health > 0 then
                table.insert(list, p)
            end
        end
    end
    return list
end

-- get closest enemy to screen center within fov
local function getClosestToCenter(fovRadius)
    local center  = screenCenter()
    local closest = nil
    local minDist = fovRadius or math.huge
    for _, p in pairs(getEnemies()) do
        local hrp = p.Character:FindFirstChild("HumanoidRootPart")
        if hrp then
            local sp, vis = worldToScreen(hrp.Position)
            if vis then
                local d = (sp - center).Magnitude
                if d < minDist then
                    minDist = d
                    closest = p
                end
            end
        end
    end
    return closest, minDist
end

-- ═══════════════════════════════════════════════════════
--  CONFIG SYSTEM
-- ═══════════════════════════════════════════════════════

local function fetchConfig()
    local ok, raw = pcall(function()
        return game:HttpGet(CONFIG_URL .. "?nc=" .. tostring(math.random(1, 2147483647)))
    end)

    if not ok or not raw then return end
    if raw == lastRaw then return end

    local ok2, decoded = pcall(function()
        return HttpService:JSONDecode(raw)
    end)

    if ok2 and type(decoded) == "table" then
        cfg     = decoded
        lastRaw = raw
        log("config updated")
    end
end

-- poll every POLL_RATE seconds
RunService.Heartbeat:Connect(function(dt)
    pollTimer += dt
    if pollTimer >= POLL_RATE then
        pollTimer = 0
        fetchConfig()
    end
end)

-- initial fetch
fetchConfig()

-- ═══════════════════════════════════════════════════════
--  TOGGLE INPUT SYSTEM
-- ═══════════════════════════════════════════════════════

local toggleBindings = {
    { path = {"Character","SpeedHack"}, id = "speed"  },
    { path = {"Character","Fly"},       id = "fly"    },
    { path = {"Character","Noclip"},    id = "noclip" },
    { path = {"Visual","ESP"},          id = "esp"    },
    { path = {"Character","Macro"},     id = "macro"  },
    { path = {"Combat","AimAssist"},    id = "aim"    },
    { path = {"Visual","Chams"},        id = "chams"  },
}

UserInputService.InputBegan:Connect(function(input, gpe)
    if gpe then return end

    for _, binding in ipairs(toggleBindings) do
        local c = deepGet(cfg, table.unpack(binding.path))
        if type(c) == "table" and c.Key then
            local act = c.Activation or "Toggle"
            if input.KeyCode == getKey(c.Key) then
                if act == "Toggle" then
                    toggles[binding.id] = not (toggles[binding.id] or false)
                    log(binding.id .. " -> " .. tostring(toggles[binding.id]))
                end
            end
        end
    end

    -- panic ground
    local pCfg = deepGet(cfg, "Utilities", "PanicGround")
    if pCfg and pCfg.Enabled and input.KeyCode == getKey(pCfg.Key) then
        local root = getRoot()
        if root then
            local ray = workspace:Raycast(root.Position, Vector3.new(0, -500, 0))
            if ray then
                root.CFrame = CFrame.new(ray.Position + Vector3.new(0, 3, 0))
                notify(SCRIPT_NAME, "Panic ground!")
            end
        end
    end
end)

-- ═══════════════════════════════════════════════════════
--  ESP SYSTEM
-- ═══════════════════════════════════════════════════════

local function cleanESP(player)
    if espObjects[player] then
        for _, obj in pairs(espObjects[player]) do
            safeDestroy(obj)
        end
        espObjects[player] = nil
    end
end

local function makeLabel(parent, size, pos, color, fontSize)
    local l = Instance.new("TextLabel", parent)
    l.Size                   = size
    l.Position               = pos
    l.BackgroundTransparency = 1
    l.TextColor3             = color
    l.TextStrokeTransparency = 0.4
    l.TextStrokeColor3       = Color3.new(0, 0, 0)
    l.Font                   = Enum.Font.GothamBold
    l.TextSize               = fontSize or 13
    l.Text                   = ""
    l.TextXAlignment         = Enum.TextXAlignment.Center
    return l
end

local function buildESP(player)
    if player == lp then return end

    local function setup(character)
        task.wait(0.5)
        cleanESP(player)

        local hrp = character:FindFirstChild("HumanoidRootPart")
        local hum = character:FindFirstChildOfClass("Humanoid")
        if not hrp or not hum then return end

        local bb = Instance.new("BillboardGui")
        bb.Name         = "_VANTA_ESP"
        bb.AlwaysOnTop  = true
        bb.Size         = UDim2.new(0, 180, 0, 80)
        bb.StudsOffset  = Vector3.new(0, 4.5, 0)
        bb.Enabled      = false
        bb.Parent       = hrp

        local nameLbl = makeLabel(bb,
            UDim2.new(1, 0, 0.35, 0),
            UDim2.new(0, 0, 0, 0),
            Color3.fromRGB(255, 70, 70), 14)

        local hpLbl = makeLabel(bb,
            UDim2.new(1, 0, 0.3, 0),
            UDim2.new(0, 0, 0.35, 0),
            Color3.fromRGB(80, 255, 120), 11)

        local distLbl = makeLabel(bb,
            UDim2.new(1, 0, 0.25, 0),
            UDim2.new(0, 0, 0.65, 0),
            Color3.fromRGB(180, 180, 180), 10)

        local weapLbl = makeLabel(bb,
            UDim2.new(1, 0, 0.2, 0),
            UDim2.new(0, 0, 0.82, 0),
            Color3.fromRGB(255, 200, 80), 9)

        -- health bar frame
        local barFrame = Instance.new("Frame", bb)
        barFrame.Size = UDim2.new(1, 0, 0.08, 0)
        barFrame.Position = UDim2.new(0, 0, 0.92, 0)
        barFrame.BackgroundColor3 = Color3.fromRGB(50, 50, 50)
        barFrame.BorderSizePixel = 0

        local barFill = Instance.new("Frame", barFrame)
        barFill.Size = UDim2.new(1, 0, 1, 0)
        barFill.BackgroundColor3 = Color3.fromRGB(80, 255, 120)
        barFill.BorderSizePixel = 0

        espObjects[player] = {bb, barFrame}

        local conn
        conn = RunService.Heartbeat:Connect(function()
            if not bb or not bb.Parent then
                pcall(function() conn:Disconnect() end) return
            end

            local espCfg = deepGet(cfg, "Visual", "ESP")
            local root   = getRoot()

            if not espCfg or not espCfg.Enabled or not root then
                bb.Enabled = false return
            end

            local d = dist3(hrp.Position, root.Position)
            local maxD = espCfg.MaxDistance or 1000

            bb.Enabled = d <= maxD

            -- name
            nameLbl.Visible = espCfg.Names == true
            nameLbl.Text    = player.Name

            -- health
            local hp    = hum.Health
            local maxHp = hum.MaxHealth
            local hpPct = maxHp > 0 and (hp / maxHp) or 0
            hpLbl.Visible = espCfg.Health == true
            hpLbl.Text    = math.floor(hp) .. " / " .. math.floor(maxHp)
            hpLbl.TextColor3 = Color3.fromRGB(
                clamp(255 - math.floor(hpPct * 255), 80, 255),
                clamp(math.floor(hpPct * 255), 80, 255),
                80)

            barFrame.Visible = espCfg.Health == true
            barFill.Size = UDim2.new(hpPct, 0, 1, 0)
            barFill.BackgroundColor3 = hpLbl.TextColor3

            -- distance
            distLbl.Visible = espCfg.Distance == true
            distLbl.Text    = round(d, 1) .. "m"

            -- weapon (Da Hood specific — look for tool in character)
            local tool = character:FindFirstChildOfClass("Tool")
            weapLbl.Visible = true
            weapLbl.Text    = tool and ("[" .. tool.Name .. "]") or ""
        end)
    end

    if player.Character then setup(player.Character) end
    player.CharacterAdded:Connect(setup)
    player.CharacterRemoving:Connect(function() cleanESP(player) end)
end

for _, p in pairs(Players:GetPlayers()) do buildESP(p) end
Players.PlayerAdded:Connect(buildESP)
Players.PlayerRemoving:Connect(cleanESP)

-- ═══════════════════════════════════════════════════════
--  CHAMS SYSTEM (SelectionBox per part)
-- ═══════════════════════════════════════════════════════

local function cleanChams(player)
    if chamsParts[player] then
        for _, obj in pairs(chamsParts[player]) do
            safeDestroy(obj)
        end
        chamsParts[player] = nil
    end
end

local function applyChams(player)
    if player == lp then return end

    local function setup(character)
        task.wait(0.5)
        cleanChams(player)
        chamsParts[player] = {}

        for _, part in pairs(character:GetDescendants()) do
            if part:IsA("BasePart") then
                local box = Instance.new("SelectionBox")
                box.Adornee             = part
                box.Color3              = Color3.fromRGB(255, 50, 50)
                box.LineThickness       = 0.04
                box.SurfaceTransparency = 0.75
                box.SurfaceColor3       = Color3.fromRGB(255, 50, 50)
                box.Visible             = false
                box.Parent              = part
                table.insert(chamsParts[player], box)
            end
        end
    end

    if player.Character then setup(player.Character) end
    player.CharacterAdded:Connect(setup)
    player.CharacterRemoving:Connect(function() cleanChams(player) end)
end

for _, p in pairs(Players:GetPlayers()) do applyChams(p) end
Players.PlayerAdded:Connect(applyChams)
Players.PlayerRemoving:Connect(cleanChams)

-- update chams visibility every frame
RunService.Heartbeat:Connect(function()
    local cCfg = deepGet(cfg, "Visual", "Chams")
    local on   = cCfg and cCfg.Enabled or false
    for _, boxes in pairs(chamsParts) do
        for _, box in pairs(boxes) do
            if box and box.Parent then
                box.Visible = on
            end
        end
    end
end)

-- ═══════════════════════════════════════════════════════
--  HITBOX EXPANDER
-- ═══════════════════════════════════════════════════════

RunService.Heartbeat:Connect(function()
    local hbCfg = deepGet(cfg, "Combat", "HitboxExpander")
    if not hbCfg or not hbCfg.Enabled then return end

    local s = hbCfg.Size or 4.32

    for _, p in pairs(Players:GetPlayers()) do
        if p ~= lp and p.Character then
            local hrp = p.Character:FindFirstChild("HumanoidRootPart")
            if hrp then
                hrp.Size = Vector3.new(s, s, s)
            end
        end
    end
end)

-- ═══════════════════════════════════════════════════════
--  AIM ASSIST (camera lerp, no metamethod needed)
-- ═══════════════════════════════════════════════════════

RunService.Heartbeat:Connect(function()
    local aCfg = deepGet(cfg, "Combat", "AimAssist")
    if not aCfg or not aCfg.Enabled then return end

    local root = getRoot()
    if not root then return end

    local fov  = aCfg.FOVSize    or 300
    local snap = aCfg.Snappiness or 0.1

    local target, _ = getClosestToCenter(fov)
    if not target then return end

    local hrp = target.Character and target.Character:FindFirstChild("HumanoidRootPart")
    if not hrp then return end

    local targetCF = CFrame.new(Camera.CFrame.Position, hrp.Position)
    Camera.CFrame  = Camera.CFrame:Lerp(targetCF, clamp(snap, 0.001, 1))
end)

-- ═══════════════════════════════════════════════════════
--  TRIGGERBOT
-- ═══════════════════════════════════════════════════════

RunService.Heartbeat:Connect(function()
    local tbCfg = deepGet(cfg, "Combat", "TriggerBot")
    if not tbCfg or not tbCfg.Enabled or tbCooldown then return end

    local root = getRoot()
    if not root then return end

    local fov    = 50
    local target, d = getClosestToCenter(fov)
    if not target then return end

    tbCooldown = true
    mouse1press()
    task.wait(0.05)
    mouse1release()

    local cd = ((tbCfg.ClickCooldown or 0) / 1000)
    task.delay(math.max(cd, 0.05), function()
        tbCooldown = false
    end)
end)

-- ═══════════════════════════════════════════════════════
--  SPEED HACK
-- ═══════════════════════════════════════════════════════

local DEFAULT_SPEED = 16

RunService.Heartbeat:Connect(function()
    local sCfg = deepGet(cfg, "Character", "SpeedHack")
    local hum  = getHum()
    if not hum then return end

    if not sCfg or not sCfg.Enabled then
        hum.WalkSpeed = DEFAULT_SPEED
        return
    end

    local act    = sCfg.Activation or "Toggle"
    local active = false

    if act == "Always" then
        active = true
    elseif act == "Hold" then
        active = UserInputService:IsKeyDown(getKey(sCfg.Key))
    elseif act == "Toggle" then
        active = toggles["speed"] or false
    end

    hum.WalkSpeed = active and (sCfg.Value or DEFAULT_SPEED) or DEFAULT_SPEED
end)

-- ═══════════════════════════════════════════════════════
--  INFINITE JUMP
-- ═══════════════════════════════════════════════════════

UserInputService.JumpRequest:Connect(function()
    local jCfg = deepGet(cfg, "Character", "InfJump")
    local hum  = getHum()
    if jCfg and jCfg.Enabled and hum then
        hum:ChangeState(Enum.HumanoidStateType.Jumping)
    end
end)

-- ═══════════════════════════════════════════════════════
--  NOCLIP
-- ═══════════════════════════════════════════════════════

RunService.Stepped:Connect(function()
    local nCfg = deepGet(cfg, "Character", "Noclip")
    if not nCfg or not nCfg.Enabled then return end
    if not toggles["noclip"] then return end

    local char = getChar()
    if not char then return end

    for _, part in pairs(char:GetDescendants()) do
        if part:IsA("BasePart") then
            part.CanCollide = false
        end
    end
end)

-- ═══════════════════════════════════════════════════════
--  FLY
-- ═══════════════════════════════════════════════════════

RunService.Heartbeat:Connect(function()
    local fCfg     = deepGet(cfg, "Character", "Fly")
    local root     = getRoot()
    local shouldFly = fCfg
        and fCfg.Enabled
        and (toggles["fly"] or false)
        and root ~= nil

    -- activate
    if shouldFly and not flyActive then
        flyBG = Instance.new("BodyGyro", root)
        flyBG.MaxTorque = Vector3.new(1e9, 1e9, 1e9)
        flyBG.D = 100
        flyBG.P = 1e4

        flyBV = Instance.new("BodyVelocity", root)
        flyBV.MaxForce = Vector3.new(1e9, 1e9, 1e9)
        flyBV.Velocity = Vector3.zero

        flyActive = true
        log("fly ON")
    end

    -- deactivate
    if not shouldFly and flyActive then
        safeDestroy(flyBG) flyBG = nil
        safeDestroy(flyBV) flyBV = nil
        flyActive = false
        log("fly OFF")
    end

    -- move
    if shouldFly and flyBV and flyBG and root then
        local spd = fCfg.Speed or 60
        local mv  = Vector3.zero

        if UserInputService:IsKeyDown(Enum.KeyCode.W) then
            mv += Camera.CFrame.LookVector
        end
        if UserInputService:IsKeyDown(Enum.KeyCode.S) then
            mv -= Camera.CFrame.LookVector
        end
        if UserInputService:IsKeyDown(Enum.KeyCode.A) then
            mv -= Camera.CFrame.RightVector
        end
        if UserInputService:IsKeyDown(Enum.KeyCode.D) then
            mv += Camera.CFrame.RightVector
        end
        if UserInputService:IsKeyDown(Enum.KeyCode.Space) then
            mv += Vector3.new(0, 1, 0)
        end
        if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then
            mv -= Vector3.new(0, 1, 0)
        end

        if mv.Magnitude > 0 then
            mv = mv.Unit
        end

        flyBV.Velocity = mv * spd
        flyBG.CFrame   = Camera.CFrame
    end
end)

-- ═══════════════════════════════════════════════════════
--  MACRO (auto click)
-- ═══════════════════════════════════════════════════════

RunService.Heartbeat:Connect(function(dt)
    local mCfg = deepGet(cfg, "Character", "Macro")
    if not mCfg or not mCfg.Enabled then
        macroTimer = 0 return
    end

    local active = false
    local act    = mCfg.Activation or "Hold"

    if act == "Hold" then
        active = UserInputService:IsKeyDown(getKey(mCfg.Key))
    elseif act == "Toggle" then
        active = toggles["macro"] or false
    end

    if not active then
        macroTimer = 0 return
    end

    macroTimer += dt
    local interval = mCfg.Interval or 0.015

    if macroTimer >= interval then
        macroTimer = 0
        mouse1press()
        task.wait(0.016)
        mouse1release()
    end
end)

-- ═══════════════════════════════════════════════════════
--  ANTI STOMP
-- ═══════════════════════════════════════════════════════

RunService.Heartbeat:Connect(function()
    local asCfg = deepGet(cfg, "Utilities", "AntiStomp")
    if not asCfg or not asCfg.Enabled then return end

    local root = getRoot()
    if root then
        root.CanBeSeatedIn = false
    end
end)

-- ═══════════════════════════════════════════════════════
--  PANIC GROUND (handled in InputBegan above)
-- ═══════════════════════════════════════════════════════

-- ═══════════════════════════════════════════════════════
--  REPORT SYSTEM
-- ═══════════════════════════════════════════════════════

local function setupReportSystem()
    local rCfg = deepGet(cfg, "Utilities", "ReportSystem")
    if not rCfg or not rCfg.Enabled then return end

    -- Da Hood uses RemoteEvents for reporting
    -- listen for incoming report remotes
    local rs = ReplicatedStorage:FindFirstChild("Events")
    if not rs then return end

    local reportEvent = rs:FindFirstChild("ReportPlayer")
    if not reportEvent then return end

    reportEvent.OnClientEvent:Connect(function(reporter)
        if rCfg.Notify then
            notify(SCRIPT_NAME, reporter.Name .. " reported you!", 4)
        end
        if rCfg.ReportBack then
            pcall(function()
                reportEvent:FireServer(reporter)
            end)
        end
    end)
end

task.delay(3, setupReportSystem)

-- ═══════════════════════════════════════════════════════
--  FOV CIRCLE (visual indicator for aim assist / silent aim)
-- ═══════════════════════════════════════════════════════

local fovCircle = Drawing.new("Circle")
fovCircle.Visible   = false
fovCircle.Thickness = 1
fovCircle.Color     = Color3.fromRGB(255, 255, 255)
fovCircle.Filled    = false
fovCircle.NumSides  = 64

RunService.Heartbeat:Connect(function()
    local aCfg  = deepGet(cfg, "Combat", "AimAssist")
    local saCfg = deepGet(cfg, "Combat", "SilentAim")

    local showFov = (aCfg and aCfg.Enabled) or (saCfg and saCfg.Enabled)
    local fovSize = 300

    if aCfg and aCfg.Enabled then fovSize = aCfg.FOVSize or 300 end
    if saCfg and saCfg.Enabled then fovSize = saCfg.FOVSize or 134 end

    fovCircle.Visible  = showFov or false
    fovCircle.Radius   = fovSize
    fovCircle.Position = screenCenter()
end)

-- ═══════════════════════════════════════════════════════
--  CROSSHAIR
-- ═══════════════════════════════════════════════════════

local crosshairLines = {}
do
    local function makeLine(color)
        local l = Drawing.new("Line")
        l.Visible   = false
        l.Color     = color or Color3.fromRGB(255, 255, 255)
        l.Thickness = 1
        return l
    end
    crosshairLines.h = makeLine(Color3.fromRGB(255, 255, 255))
    crosshairLines.v = makeLine(Color3.fromRGB(255, 255, 255))
    crosshairLines.dot = Drawing.new("Circle")
    crosshairLines.dot.Visible   = false
    crosshairLines.dot.Radius    = 2
    crosshairLines.dot.Filled    = true
    crosshairLines.dot.Color     = Color3.fromRGB(255, 80, 80)
    crosshairLines.dot.NumSides  = 16
end

local CROSSHAIR_SIZE = 10
local CROSSHAIR_GAP  = 3

RunService.Heartbeat:Connect(function()
    local vCfg = deepGet(cfg, "Visual", "Crosshair")
    local show = vCfg and vCfg.Enabled or false
    local c    = screenCenter()

    crosshairLines.h.Visible = show
    crosshairLines.v.Visible = show
    crosshairLines.dot.Visible = show

    if show then
        crosshairLines.h.From     = Vector2.new(c.X - CROSSHAIR_SIZE, c.Y)
        crosshairLines.h.To       = Vector2.new(c.X - CROSSHAIR_GAP,  c.Y)
        crosshairLines.v.From     = Vector2.new(c.X, c.Y - CROSSHAIR_SIZE)
        crosshairLines.v.To       = Vector2.new(c.X, c.Y - CROSSHAIR_GAP)
        crosshairLines.dot.Position = c

        local col = vCfg.Color
        if col then
            local color = Color3.fromRGB(col[1] or 255, col[2] or 255, col[3] or 255)
            crosshairLines.h.Color   = color
            crosshairLines.v.Color   = color
        end
    end
end)

-- ═══════════════════════════════════════════════════════
--  CHARACTER RESPAWN HANDLER
-- ═══════════════════════════════════════════════════════

lp.CharacterAdded:Connect(function(newChar)
    char = newChar
    task.wait(0.5)

    -- re-apply speed if it was on
    local sCfg = deepGet(cfg, "Character", "SpeedHack")
    local hum  = newChar:FindFirstChildOfClass("Humanoid")
    if sCfg and sCfg.Enabled and hum and toggles["speed"] then
        hum.WalkSpeed = sCfg.Value or 16
    end

    -- reset fly on respawn
    if flyActive then
        safeDestroy(flyBG) flyBG = nil
        safeDestroy(flyBV) flyBV = nil
        flyActive = false
        toggles["fly"] = false
    end

    log("character respawned — features reset")
end)

-- ═══════════════════════════════════════════════════════
--  STARTUP NOTIFICATION
-- ═══════════════════════════════════════════════════════

task.delay(1, function()
    notify(SCRIPT_NAME, "Loaded v" .. VERSION .. " | polling every " .. POLL_RATE .. "s", 4)
    log("loaded v" .. VERSION)
end)

-- ═══════════════════════════════════════════════════════
--  END
-- ═══════════════════════════════════════════════════════
