-- script.lua
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local USERNAME = "offerlove"
local REPO = "scripts"
local CONFIG_URL = "https://raw.githubusercontent.com/"..USERNAME.."/"..REPO.."/main/config.json"

local lp = Players.LocalPlayer
local char = lp.Character or lp.CharacterAdded:Wait()
local root = char:WaitForChild("HumanoidRootPart")
local hum = char:WaitForChild("Humanoid")

local cfg = {}
local lastConfig = ""

local function fetchConfig()
    local ok, raw = pcall(function() return game:HttpGet(CONFIG_URL.."?t="..tick()) end)
    if ok and raw and raw ~= lastConfig then
        lastConfig = raw
        local ok2, decoded = pcall(function() return HttpService:JSONDecode(raw) end)
        if ok2 then cfg = decoded end
    end
end

-- poll toutes les 5 secondes
local timer = 0
RunService.Heartbeat:Connect(function(dt)
    timer = timer + dt
    if timer >= 5 then
        timer = 0
        fetchConfig()
    end
end)

fetchConfig()

-- ESP
local function addESP(player)
    if player == lp then return end
    local function onChar(c)
        local hrp = c:WaitForChild("HumanoidRootPart", 5)
        local h = c:WaitForChild("Humanoid", 5)
        if not hrp then return end
        local bb = Instance.new("BillboardGui", hrp)
        bb.AlwaysOnTop = true
        bb.Size = UDim2.new(0, 120, 0, 50)
        bb.StudsOffset = Vector3.new(0, 3, 0)
        bb.Name = "VANTA_ESP"
        local name = Instance.new("TextLabel", bb)
        name.Size = UDim2.new(1,0,0.5,0)
        name.BackgroundTransparency = 1
        name.TextColor3 = Color3.fromRGB(255, 80, 80)
        name.TextStrokeTransparency = 0
        name.Font = Enum.Font.GothamBold
        name.TextSize = 13
        local hp = Instance.new("TextLabel", bb)
        hp.Size = UDim2.new(1,0,0.5,0)
        hp.Position = UDim2.new(0,0,0.5,0)
        hp.BackgroundTransparency = 1
        hp.TextColor3 = Color3.fromRGB(100, 255, 100)
        hp.TextStrokeTransparency = 0
        hp.Font = Enum.Font.Gotham
        hp.TextSize = 11
        RunService.Heartbeat:Connect(function()
            if not cfg.Visual or not cfg.Visual.ESP then return end
            local espCfg = cfg.Visual.ESP
            bb.Enabled = espCfg.Enabled or false
            if espCfg.Names then name.Text = player.Name else name.Text = "" end
            if espCfg.Health and h then
                hp.Text = math.floor(h.Health).." HP"
            else hp.Text = "" end
            local dist = (hrp.Position - root.Position).Magnitude
            if espCfg.MaxDistance and dist > espCfg.MaxDistance then
                bb.Enabled = false
            end
        end)
    end
    if player.Character then onChar(player.Character) end
    player.CharacterAdded:Connect(onChar)
end

for _, p in pairs(Players:GetPlayers()) do addESP(p) end
Players.PlayerAdded:Connect(addESP)

-- Hitbox Expander
RunService.Heartbeat:Connect(function()
    if not cfg.Combat or not cfg.Combat.HitboxExpander then return end
    local hbCfg = cfg.Combat.HitboxExpander
    if not hbCfg.Enabled then return end
    for _, p in pairs(Players:GetPlayers()) do
        if p ~= lp and p.Character then
            local hrp = p.Character:FindFirstChild("HumanoidRootPart")
            if hrp then
                hrp.Size = Vector3.new(hbCfg.Size, hbCfg.Size, hbCfg.Size)
            end
        end
    end
end)

-- Speed
RunService.Heartbeat:Connect(function()
    if not cfg.Character or not cfg.Character.SpeedHack then return end
    local sCfg = cfg.Character.SpeedHack
    if sCfg.Enabled then
        hum.WalkSpeed = sCfg.Value or 16
    else
        hum.WalkSpeed = 16
    end
end)

-- Inf Jump
UserInputService.JumpRequest:Connect(function()
    if not cfg.Character or not cfg.Character.InfJump then return end
    if cfg.Character.InfJump.Enabled then
        hum:ChangeState(Enum.HumanoidStateType.Jumping)
    end
end)

-- Noclip
RunService.Stepped:Connect(function()
    if not cfg.Character or not cfg.Character.Noclip then return end
    if not cfg.Character.Noclip.Enabled then return end
    for _, part in pairs(char:GetDescendants()) do
        if part:IsA("BasePart") then
            part.CanCollide = false
        end
    end
end)

print("[script] loaded - polling config every 5s")
