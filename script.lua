-- script.lua | offerlove/scripts
-- loadstring(game:HttpGet("https://raw.githubusercontent.com/offerlove/scripts/main/script.lua"))()

local HttpService      = game:GetService("HttpService")
local Players          = game:GetService("Players")
local RunService       = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local CONFIG_URL = "https://raw.githubusercontent.com/offerlove/scripts/main/config.json"

local lp   = Players.LocalPlayer
local char = lp.Character or lp.CharacterAdded:Wait()
local root = char:WaitForChild("HumanoidRootPart")
local hum  = char:WaitForChild("Humanoid")

local cfg = {}
local lastRaw = ""

-- ── CONFIG FETCH ──────────────────────────────────────
local function fetchConfig()
    local ok, raw = pcall(function()
        return game:HttpGet(CONFIG_URL .. "?t=" .. tostring(os.time()))
    end)
    if ok and raw and raw ~= lastRaw then
        lastRaw = raw
        local ok2, decoded = pcall(function() return HttpService:JSONDecode(raw) end)
        if ok2 then cfg = decoded end
    end
end

local pollTimer = 0
RunService.Heartbeat:Connect(function(dt)
    pollTimer = pollTimer + dt
    if pollTimer >= 2 then pollTimer = 0 fetchConfig() end
end)
fetchConfig()

-- ── KEY MAP ───────────────────────────────────────────
local keyMap = {}
for _, v in pairs(Enum.KeyCode:GetEnumItems()) do keyMap[v.Name] = v end
local function getKey(k) return keyMap[k] or Enum.KeyCode.Unknown end

-- ── TOGGLE STATES ─────────────────────────────────────
local toggleStates = {}

UserInputService.InputBegan:Connect(function(input, gpe)
    if gpe then return end
    local function check(cfgPath, id)
        local c = cfg
        for _, k in ipairs(cfgPath) do
            if type(c) ~= "table" then return end
            c = c[k]
        end
        if type(c) == "table" and c.Key then
            if input.KeyCode == getKey(c.Key) then
                toggleStates[id] = not (toggleStates[id] or false)
            end
        end
    end
    check({"Character","SpeedHack"}, "speed")
    check({"Character","Fly"}, "fly")
    check({"Character","Noclip"}, "noclip")
    check({"Visual","ESP"}, "esp")
    check({"Character","Macro"}, "macro")
end)

-- ── ESP ───────────────────────────────────────────────
local espBillboards = {}
local function removeESP(player)
    if espBillboards[player] then espBillboards[player]:Destroy() espBillboards[player] = nil end
end

local function addESP(player)
    if player == lp then return end
    local function onChar(c)
        task.wait(0.5)
        local hrp = c:FindFirstChild("HumanoidRootPart")
        local h   = c:FindFirstChild("Humanoid")
        if not hrp then return end
        if espBillboards[player] then espBillboards[player]:Destroy() end
        local bb = Instance.new("BillboardGui")
        bb.Name = "VANTA_ESP"
        bb.AlwaysOnTop = true
        bb.Size = UDim2.new(0, 140, 0, 60)
        bb.StudsOffset = Vector3.new(0, 3.5, 0)
        bb.Parent = hrp
        espBillboards[player] = bb
        local nameLbl = Instance.new("TextLabel", bb)
        nameLbl.Size = UDim2.new(1,0,0.45,0)
        nameLbl.BackgroundTransparency = 1
        nameLbl.TextColor3 = Color3.fromRGB(255,80,80)
        nameLbl.TextStrokeTransparency = 0
        nameLbl.Font = Enum.Font.GothamBold
        nameLbl.TextSize = 13
        local hpLbl = Instance.new("TextLabel", bb)
        hpLbl.Size = UDim2.new(1,0,0.3,0)
        hpLbl.Position = UDim2.new(0,0,0.45,0)
        hpLbl.BackgroundTransparency = 1
        hpLbl.TextColor3 = Color3.fromRGB(100,255,100)
        hpLbl.TextStrokeTransparency = 0
        hpLbl.Font = Enum.Font.Gotham
        hpLbl.TextSize = 11
        local distLbl = Instance.new("TextLabel", bb)
        distLbl.Size = UDim2.new(1,0,0.25,0)
        distLbl.Position = UDim2.new(0,0,0.75,0)
        distLbl.BackgroundTransparency = 1
        distLbl.TextColor3 = Color3.fromRGB(180,180,180)
        distLbl.TextStrokeTransparency = 0
        distLbl.Font = Enum.Font.Gotham
        distLbl.TextSize = 10
        RunService.Heartbeat:Connect(function()
            if not bb or not bb.Parent then return end
            local espCfg = cfg.Visual and cfg.Visual.ESP
            if not espCfg or not espCfg.Enabled then bb.Enabled = false return end
            local dist = root and (hrp.Position - root.Position).Magnitude or 0
            bb.Enabled = dist <= (espCfg.MaxDistance or 1000)
            nameLbl.Visible = espCfg.Names == true
            nameLbl.Text = player.Name
            hpLbl.Visible = espCfg.Health == true
            if h then hpLbl.Text = math.floor(h.Health).." HP" end
            distLbl.Visible = espCfg.Distance == true
            distLbl.Text = math.floor(dist).."m"
        end)
    end
    if player.Character then onChar(player.Character) end
    player.CharacterAdded:Connect(onChar)
    player.CharacterRemoving:Connect(function() removeESP(player) end)
end
for _, p in pairs(Players:GetPlayers()) do addESP(p) end
Players.PlayerAdded:Connect(addESP)
Players.PlayerRemoving:Connect(removeESP)

-- ── HITBOX EXPANDER ───────────────────────────────────
RunService.Heartbeat:Connect(function()
    local hbCfg = cfg.Combat and cfg.Combat.HitboxExpander
    if not hbCfg or not hbCfg.Enabled then return end
    for _, p in pairs(Players:GetPlayers()) do
        if p ~= lp and p.Character then
            local hrp = p.Character:FindFirstChild("HumanoidRootPart")
            if hrp then local s = hbCfg.Size or 4.32 hrp.Size = Vector3.new(s,s,s) end
        end
    end
end)

-- ── SILENT AIM ────────────────────────────────────────
local saMT = getrawmetatable(game)
local saOld = saMT.__namecall
setreadonly(saMT, false)
saMT.__namecall = newcclosure(function(self, ...)
    local args = {...}
    local method = getnamecallmethod()
    local saCfg = cfg.Combat and cfg.Combat.SilentAim
    if method == "FireServer" and saCfg and saCfg.Enabled then
        local closest, closestDist = nil, math.huge
        for _, p in pairs(Players:GetPlayers()) do
            if p ~= lp and p.Character then
                local hrp = p.Character:FindFirstChild("HumanoidRootPart")
                if hrp then
                    local d = (hrp.Position - root.Position).Magnitude
                    if d < closestDist then closestDist = d closest = hrp end
                end
            end
        end
        if closest then
            local fov = saCfg.FOVSize or 134
            local sp = workspace.CurrentCamera:WorldToScreenPoint(closest.Position)
            local c = workspace.CurrentCamera.ViewportSize / 2
            if (Vector2.new(sp.X, sp.Y) - c).Magnitude <= fov then
                for i, v in pairs(args) do
                    if typeof(v) == "Instance" and v:IsA("BasePart") then args[i] = closest end
                    if typeof(v) == "CFrame" then args[i] = closest.CFrame end
                    if typeof(v) == "Vector3" then args[i] = closest.Position end
                end
            end
        end
    end
    return saOld(self, unpack(args))
end)
setreadonly(saMT, true)

-- ── SPEED ─────────────────────────────────────────────
RunService.Heartbeat:Connect(function()
    local sCfg = cfg.Character and cfg.Character.SpeedHack
    if not sCfg or not sCfg.Enabled then
        hum.WalkSpeed = 16 return
    end
    local active = false
    local act = sCfg.Activation or "Toggle"
    if act == "Always" then active = true
    elseif act == "Hold" then active = UserInputService:IsKeyDown(getKey(sCfg.Key or "Q"))
    elseif act == "Toggle" then active = toggleStates["speed"] or false end
    hum.WalkSpeed = active and (sCfg.Value or 16) or 16
end)

-- ── INF JUMP ──────────────────────────────────────────
UserInputService.JumpRequest:Connect(function()
    local jCfg = cfg.Character and cfg.Character.InfJump
    if jCfg and jCfg.Enabled then hum:ChangeState(Enum.HumanoidStateType.Jumping) end
end)

-- ── NOCLIP ────────────────────────────────────────────
RunService.Stepped:Connect(function()
    local nCfg = cfg.Character and cfg.Character.Noclip
    if not nCfg or not nCfg.Enabled or not toggleStates["noclip"] then return end
    for _, part in pairs(char:GetDescendants()) do
        if part:IsA("BasePart") then part.CanCollide = false end
    end
end)

-- ── FLY ───────────────────────────────────────────────
-- bodymovers created ONLY when fly activates, destroyed when it deactivates
local flyBG, flyBV
local flyActive = false

RunService.Heartbeat:Connect(function()
    local fCfg = cfg.Character and cfg.Character.Fly
    local shouldFly = fCfg and fCfg.Enabled and (toggleStates["fly"] or false)

    if shouldFly and not flyActive then
        -- activate
        flyBG = Instance.new("BodyGyro", root)
        flyBG.MaxTorque = Vector3.new(1e9,1e9,1e9)
        flyBG.D = 100 flyBG.P = 1e4
        flyBV = Instance.new("BodyVelocity", root)
        flyBV.MaxForce = Vector3.new(1e9,1e9,1e9)
        flyBV.Velocity = Vector3.zero
        flyActive = true
    elseif not shouldFly and flyActive then
        -- deactivate — destroy so they stop affecting physics
        if flyBG then flyBG:Destroy() flyBG = nil end
        if flyBV then flyBV:Destroy() flyBV = nil end
        flyActive = false
    end

    if shouldFly and flyBV and flyBG then
        local cam = workspace.CurrentCamera
        local spd = fCfg.Speed or 60
        local mv = Vector3.zero
        if UserInputService:IsKeyDown(Enum.KeyCode.W) then mv = mv + cam.CFrame.LookVector end
        if UserInputService:IsKeyDown(Enum.KeyCode.S) then mv = mv - cam.CFrame.LookVector end
        if UserInputService:IsKeyDown(Enum.KeyCode.A) then mv = mv - cam.CFrame.RightVector end
        if UserInputService:IsKeyDown(Enum.KeyCode.D) then mv = mv + cam.CFrame.RightVector end
        if UserInputService:IsKeyDown(Enum.KeyCode.Space) then mv = mv + Vector3.new(0,1,0) end
        if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then mv = mv - Vector3.new(0,1,0) end
        flyBV.Velocity = mv * spd
        flyBG.CFrame = cam.CFrame
    end
end)

-- ── MACRO ─────────────────────────────────────────────
local macroTimer = 0
RunService.Heartbeat:Connect(function(dt)
    local mCfg = cfg.Character and cfg.Character.Macro
    if not mCfg or not mCfg.Enabled then return end
    local active = false
    if mCfg.Activation == "Hold" then active = UserInputService:IsKeyDown(getKey(mCfg.Key or "B"))
    elseif mCfg.Activation == "Toggle" then active = toggleStates["macro"] or false end
    if not active then macroTimer = 0 return end
    macroTimer = macroTimer + dt
    if macroTimer >= (mCfg.Interval or 0.015) then
        macroTimer = 0
        mouse1click()
    end
end)

-- ── ANTI STOMP ────────────────────────────────────────
RunService.Heartbeat:Connect(function()
    local asCfg = cfg.Utilities and cfg.Utilities.AntiStomp
    if not asCfg or not asCfg.Enabled then return end
    local hrp = char:FindFirstChild("HumanoidRootPart")
    if hrp then hrp.CanBeSeatedIn = false end
end)

print("[script] loaded — polling every 2s")
