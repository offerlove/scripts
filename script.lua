-- Da Hood | Potassium
-- loadstring(game:HttpGet("https://raw.githubusercontent.com/offerlove/scripts/main/script.lua"))()

local HttpService      = game:GetService("HttpService")
local Players          = game:GetService("Players")
local RunService       = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService     = game:GetService("TweenService")
local Camera           = workspace.CurrentCamera

local CONFIG_URL = "https://raw.githubusercontent.com/offerlove/scripts/main/config.json"

local lp   = Players.LocalPlayer
local mouse = lp:GetMouse()

local cfg      = {}
local lastRaw  = ""
local toggles  = {}
local connections = {}

-- ── UTILS ─────────────────────────────────────────────

local keyMap = {}
for _, v in pairs(Enum.KeyCode:GetEnumItems()) do
    keyMap[v.Name] = v
end

local function getKey(k)
    if not k then return Enum.KeyCode.Unknown end
    return keyMap[k] or Enum.KeyCode.Unknown
end

local function getChar()
    return lp.Character
end

local function getRoot()
    local c = getChar()
    return c and c:FindFirstChild("HumanoidRootPart")
end

local function getHum()
    local c = getChar()
    return c and c:FindFirstChildOfClass("Humanoid")
end

local function deepGet(t, ...)
    local cur = t
    for _, k in ipairs({...}) do
        if type(cur) ~= "table" then return nil end
        cur = cur[k]
    end
    return cur
end

local function isOn(...)
    local v = deepGet(cfg, ...)
    if type(v) == "table" then return v.Enabled == true end
    return v == true
end

-- ── CONFIG FETCH ──────────────────────────────────────

local function fetchConfig()
    local ok, raw = pcall(function()
        return game:HttpGet(CONFIG_URL .. "?nc=" .. tostring(tick()))
    end)
    if not ok or not raw or raw == lastRaw then return end
    lastRaw = raw
    local ok2, decoded = pcall(HttpService.JSONDecode, HttpService, raw)
    if ok2 and type(decoded) == "table" then
        cfg = decoded
    end
end

local pollTimer = 0
RunService.Heartbeat:Connect(function(dt)
    pollTimer += dt
    if pollTimer >= 2 then
        pollTimer = 0
        fetchConfig()
    end
end)

fetchConfig()

-- ── TOGGLE INPUT ──────────────────────────────────────

UserInputService.InputBegan:Connect(function(input, gpe)
    if gpe then return end

    local checks = {
        { {"Character","SpeedHack"}, "speed" },
        { {"Character","Fly"},       "fly"   },
        { {"Character","Noclip"},    "noclip"},
        { {"Visual","ESP"},          "esp"   },
        { {"Character","Macro"},     "macro" },
    }

    for _, entry in ipairs(checks) do
        local cfgPath, id = entry[1], entry[2]
        local c = deepGet(cfg, table.unpack(cfgPath))
        if type(c) == "table" and c.Key then
            if input.KeyCode == getKey(c.Key) then
                toggles[id] = not (toggles[id] or false)
            end
        end
    end
end)

-- ── ESP ───────────────────────────────────────────────

local espObjects = {}

local function cleanESP(player)
    if espObjects[player] then
        for _, obj in pairs(espObjects[player]) do
            if obj and obj.Parent then obj:Destroy() end
        end
        espObjects[player] = nil
    end
end

local function buildESP(player)
    if player == lp then return end

    local function setup(character)
        task.wait(0.5)
        cleanESP(player)

        local hrp = character:FindFirstChild("HumanoidRootPart")
        local hum = character:FindFirstChildOfClass("Humanoid")
        if not hrp then return end

        local bb = Instance.new("BillboardGui")
        bb.Name        = "_ESP"
        bb.AlwaysOnTop = true
        bb.Size        = UDim2.new(0, 160, 0, 70)
        bb.StudsOffset = Vector3.new(0, 4, 0)
        bb.Parent      = hrp

        local function lbl(size, pos, color, fontSize)
            local l = Instance.new("TextLabel", bb)
            l.Size                  = size
            l.Position              = pos
            l.BackgroundTransparency = 1
            l.TextColor3            = color
            l.TextStrokeTransparency = 0.5
            l.Font                  = Enum.Font.GothamBold
            l.TextSize              = fontSize or 13
            l.Text                  = ""
            return l
        end

        local nameLbl = lbl(UDim2.new(1,0,0.4,0), UDim2.new(0,0,0,0),   Color3.fromRGB(255,80,80))
        local hpLbl   = lbl(UDim2.new(1,0,0.3,0), UDim2.new(0,0,0.4,0), Color3.fromRGB(80,255,120), 11)
        local distLbl = lbl(UDim2.new(1,0,0.3,0), UDim2.new(0,0,0.7,0), Color3.fromRGB(180,180,180), 10)

        espObjects[player] = {bb}

        local conn
        conn = RunService.Heartbeat:Connect(function()
            if not bb or not bb.Parent then
                conn:Disconnect() return
            end

            local espCfg = deepGet(cfg, "Visual", "ESP")
            local root   = getRoot()

            if not espCfg or not espCfg.Enabled or not root then
                bb.Enabled = false return
            end

            local dist = (hrp.Position - root.Position).Magnitude
            bb.Enabled = dist <= (espCfg.MaxDistance or 1000)

            nameLbl.Text    = espCfg.Names    and player.Name                       or ""
            hpLbl.Text      = espCfg.Health   and hum and (math.floor(hum.Health).." HP") or ""
            distLbl.Text    = espCfg.Distance and (math.floor(dist).."m")           or ""
        end)
    end

    if player.Character then setup(player.Character) end
    player.CharacterAdded:Connect(setup)
    player.CharacterRemoving:Connect(function() cleanESP(player) end)
end

for _, p in pairs(Players:GetPlayers()) do buildESP(p) end
Players.PlayerAdded:Connect(buildESP)
Players.PlayerRemoving:Connect(cleanESP)

-- ── AIM ASSIST ────────────────────────────────────────

local aimConn
RunService.Heartbeat:Connect(function()
    local aCfg = deepGet(cfg, "Combat", "AimAssist")
    if not aCfg or not aCfg.Enabled then return end

    local root = getRoot()
    if not root then return end

    local fov    = aCfg.FOVSize or 300
    local snap   = aCfg.Snappiness or 0.1
    local center = Vector2.new(Camera.ViewportSize.X / 2, Camera.ViewportSize.Y / 2)

    local closest, closestDist = nil, math.huge

    for _, p in pairs(Players:GetPlayers()) do
        if p ~= lp and p.Character then
            local hrp = p.Character:FindFirstChild("HumanoidRootPart")
            local h   = p.Character:FindFirstChildOfClass("Humanoid")
            if hrp and h and h.Health > 0 then
                local sp, onScreen = Camera:WorldToScreenPoint(hrp.Position)
                if onScreen then
                    local d2 = (Vector2.new(sp.X, sp.Y) - center).Magnitude
                    if d2 < fov and d2 < closestDist then
                        closestDist = d2
                        closest = hrp
                    end
                end
            end
        end
    end

    if closest then
        local targetCF = CFrame.new(Camera.CFrame.Position, closest.Position)
        Camera.CFrame = Camera.CFrame:Lerp(targetCF, snap)
    end
end)

-- ── HITBOX EXPANDER ───────────────────────────────────

RunService.Heartbeat:Connect(function()
    local hbCfg = deepGet(cfg, "Combat", "HitboxExpander")
    if not hbCfg or not hbCfg.Enabled then return end
    local s = hbCfg.Size or 4.32
    for _, p in pairs(Players:GetPlayers()) do
        if p ~= lp and p.Character then
            local hrp = p.Character:FindFirstChild("HumanoidRootPart")
            if hrp then hrp.Size = Vector3.new(s, s, s) end
        end
    end
end)

-- ── TRIGGERBOT ────────────────────────────────────────

local tbCooldown = false
RunService.Heartbeat:Connect(function()
    local tbCfg = deepGet(cfg, "Combat", "TriggerBot")
    if not tbCfg or not tbCfg.Enabled or tbCooldown then return end

    local root = getRoot()
    if not root then return end

    local center = Vector2.new(Camera.ViewportSize.X/2, Camera.ViewportSize.Y/2)
    local fov    = 50

    for _, p in pairs(Players:GetPlayers()) do
        if p ~= lp and p.Character then
            local hrp = p.Character:FindFirstChild("HumanoidRootPart")
            local h   = p.Character:FindFirstChildOfClass("Humanoid")
            if hrp and h and h.Health > 0 then
                local sp, onScreen = Camera:WorldToScreenPoint(hrp.Position)
                if onScreen and (Vector2.new(sp.X, sp.Y) - center).Magnitude <= fov then
                    mouse1press()
                    task.wait(0.05)
                    mouse1release()
                    tbCooldown = true
                    local cd = (tbCfg.ClickCooldown or 0) / 1000
                    task.delay(cd, function() tbCooldown = false end)
                    break
                end
            end
        end
    end
end)

-- ── SPEED ─────────────────────────────────────────────

RunService.Heartbeat:Connect(function()
    local sCfg = deepGet(cfg, "Character", "SpeedHack")
    local hum  = getHum()
    if not hum then return end

    if not sCfg or not sCfg.Enabled then
        hum.WalkSpeed = 16 return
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

    hum.WalkSpeed = active and (sCfg.Value or 16) or 16
end)

-- ── INF JUMP ──────────────────────────────────────────

UserInputService.JumpRequest:Connect(function()
    local jCfg = deepGet(cfg, "Character", "InfJump")
    local hum  = getHum()
    if jCfg and jCfg.Enabled and hum then
        hum:ChangeState(Enum.HumanoidStateType.Jumping)
    end
end)

-- ── NOCLIP ────────────────────────────────────────────

RunService.Stepped:Connect(function()
    local nCfg = deepGet(cfg, "Character", "Noclip")
    if not nCfg or not nCfg.Enabled or not toggles["noclip"] then return end
    local char = getChar()
    if not char then return end
    for _, p in pairs(char:GetDescendants()) do
        if p:IsA("BasePart") then p.CanCollide = false end
    end
end)

-- ── FLY ───────────────────────────────────────────────

local flyBG, flyBV, flyActive = nil, nil, false

RunService.Heartbeat:Connect(function()
    local fCfg     = deepGet(cfg, "Character", "Fly")
    local root     = getRoot()
    local shouldFly = fCfg and fCfg.Enabled and (toggles["fly"] or false) and root ~= nil

    if shouldFly and not flyActive then
        flyBG = Instance.new("BodyGyro", root)
        flyBG.MaxTorque = Vector3.new(1e9, 1e9, 1e9)
        flyBG.D = 100
        flyBG.P = 1e4
        flyBV = Instance.new("BodyVelocity", root)
        flyBV.MaxForce  = Vector3.new(1e9, 1e9, 1e9)
        flyBV.Velocity  = Vector3.zero
        flyActive = true

    elseif not shouldFly and flyActive then
        if flyBG then flyBG:Destroy() flyBG = nil end
        if flyBV then flyBV:Destroy() flyBV = nil end
        flyActive = false
    end

    if shouldFly and flyBV and flyBG and root then
        local spd = fCfg.Speed or 60
        local mv  = Vector3.zero
        if UserInputService:IsKeyDown(Enum.KeyCode.W) then mv += Camera.CFrame.LookVector  end
        if UserInputService:IsKeyDown(Enum.KeyCode.S) then mv -= Camera.CFrame.LookVector  end
        if UserInputService:IsKeyDown(Enum.KeyCode.A) then mv -= Camera.CFrame.RightVector end
        if UserInputService:IsKeyDown(Enum.KeyCode.D) then mv += Camera.CFrame.RightVector end
        if UserInputService:IsKeyDown(Enum.KeyCode.Space)       then mv += Vector3.new(0,1,0) end
        if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then mv -= Vector3.new(0,1,0) end
        flyBV.Velocity = mv * spd
        flyBG.CFrame   = Camera.CFrame
    end
end)

-- ── MACRO ─────────────────────────────────────────────

local macroTimer = 0
RunService.Heartbeat:Connect(function(dt)
    local mCfg = deepGet(cfg, "Character", "Macro")
    if not mCfg or not mCfg.Enabled then macroTimer = 0 return end

    local active = false
    if mCfg.Activation == "Hold" then
        active = UserInputService:IsKeyDown(getKey(mCfg.Key))
    elseif mCfg.Activation == "Toggle" then
        active = toggles["macro"] or false
    end

    if not active then macroTimer = 0 return end

    macroTimer += dt
    if macroTimer >= (mCfg.Interval or 0.015) then
        macroTimer = 0
        mouse1press()
        task.wait(0.016)
        mouse1release()
    end
end)

-- ── ANTI STOMP ────────────────────────────────────────

RunService.Heartbeat:Connect(function()
    local asCfg = deepGet(cfg, "Utilities", "AntiStomp")
    if not asCfg or not asCfg.Enabled then return end
    local root = getRoot()
    if root then root.CanBeSeatedIn = false end
end)

-- ── PANIC GROUND ──────────────────────────────────────

UserInputService.InputBegan:Connect(function(input, gpe)
    if gpe then return end
    local pCfg = deepGet(cfg, "Utilities", "PanicGround")
    if not pCfg or not pCfg.Enabled then return end
    if input.KeyCode ~= getKey(pCfg.Key) then return end
    local root = getRoot()
    if not root then return end
    local ray = workspace:Raycast(root.Position, Vector3.new(0, -500, 0))
    if ray then
        root.CFrame = CFrame.new(ray.Position + Vector3.new(0, 3, 0))
    end
end)

-- ── CHAMS ─────────────────────────────────────────────

local chamsParts = {}

local function applyChams(player)
    if player == lp then return end
    local function setup(char)
        task.wait(0.5)
        if chamsParts[player] then
            for _, h in pairs(chamsParts[player]) do
                if h and h.Parent then
                    h.SelectionBox:Destroy()
                end
            end
            chamsParts[player] = {}
        end
        chamsParts[player] = {}
        for _, part in pairs(char:GetDescendants()) do
            if part:IsA("BasePart") then
                local box = Instance.new("SelectionBox")
                box.Adornee    = part
                box.Color3     = Color3.fromRGB(255, 50, 50)
                box.LineThickness = 0.05
                box.SurfaceTransparency = 0.7
                box.SurfaceColor3 = Color3.fromRGB(255, 50, 50)
                box.Parent = part
                table.insert(chamsParts[player], {part=part, SelectionBox=box})
            end
        end
    end
    if player.Character then setup(player.Character) end
    player.CharacterAdded:Connect(setup)
end

RunService.Heartbeat:Connect(function()
    local cCfg = deepGet(cfg, "Visual", "Chams")
    for player, parts in pairs(chamsParts) do
        for _, h in pairs(parts) do
            if h.SelectionBox and h.SelectionBox.Parent then
                h.SelectionBox.Visible = cCfg and cCfg.Enabled or false
            end
        end
    end
end)

for _, p in pairs(Players:GetPlayers()) do applyChams(p) end
Players.PlayerAdded:Connect(applyChams)

print("[script] Da Hood | Potassium | polling 2s")
