-- fopascc | Da Hood | v18 | Potassium
-- loadstring(game:HttpGet("https://raw.githubusercontent.com/offerlove/scripts/main/script.lua"))()
-- INSERT = menu | C = camlock | Q = speed | T = aim viewer

-- ── executor globals ──────────────────────────────────────────────
local _hook    = hookmetamethod
local _closure = newcclosure
local _draw    = Drawing

-- ── services ──────────────────────────────────────────────────────
local Players      = game:GetService("Players")
local UIS          = game:GetService("UserInputService")
local RunService   = game:GetService("RunService")
local HttpService  = game:GetService("HttpService")
local lp           = Players.LocalPlayer
local cam          = workspace.CurrentCamera
local mouse        = lp:GetMouse()

-- ── remote config ─────────────────────────────────────────────────
local CONFIG_URL = "https://raw.githubusercontent.com/offerlove/scripts/main/config.json"
local lastRaw    = ""
local remoteCfg  = {}
local pollTimer  = 0

local function fetchConfig()
    local ok, raw = pcall(function()
        return game:HttpGet(CONFIG_URL .. "?nc=" .. tostring(math.random(1, 2147483647)))
    end)
    if not ok or not raw or raw == lastRaw then return end
    local ok2, decoded = pcall(HttpService.JSONDecode, HttpService, raw)
    if ok2 and type(decoded) == "table" then
        remoteCfg = decoded
        lastRaw   = raw
    end
end

-- poll every 1 second
RunService.Heartbeat:Connect(function(dt)
    pollTimer += dt
    if pollTimer >= 1 then
        pollTimer = 0
        task.spawn(fetchConfig)
    end
end)

task.spawn(fetchConfig)

-- ── local cfg (source of truth for UI) ───────────────────────────
local cfg = {
    SA  = {on=false, range=631},
    CL  = {on=false, range=1000, snap=0.12, wall=true},
    HB  = {on=false, size=30, transparent=true, color=Color3.fromRGB(255,0,0)},
    ESP = {on=false, names=true, health=true, box=false},
    SPD = {on=false, amt=40},
    WJ  = {on=false, power=1.4},
    NJC = false,
    AT  = false,
    HL  = false,
    FLY = {on=false, speed=60},
    NC  = {on=false},
    IJ  = false,
    AV  = {on=false},
}

-- apply remote config values into local cfg every poll
local function applyRemoteCfg()
    local r = remoteCfg
    if not r or type(r) ~= "table" then return end

    local function rb(t, k) return type(t) == "table" and t[k] == true end
    local function rn(t, k, def) return type(t) == "table" and type(t[k]) == "number" and t[k] or def end

    local SA  = r.Combat and r.Combat.SilentAim
    local CL  = r.Combat and r.Combat.AimAssist
    local HB  = r.Combat and r.Combat.HitboxExpander
    local ESP = r.Visual and r.Visual.ESP
    local SPD = r.Character and r.Character.SpeedHack
    local FLY = r.Character and r.Character.Fly
    local NC  = r.Character and r.Character.Noclip
    local IJ  = r.Character and r.Character.InfJump
    local AV  = r.Visual and r.Visual.AimViewer

    if SA  then cfg.SA.on    = rb(SA,  "Enabled"); cfg.SA.range  = rn(SA,  "FOVSize",  631)  end
    if CL  then cfg.CL.on    = rb(CL,  "Enabled"); cfg.CL.snap   = rn(CL,  "Snappiness",0.12) end
    if HB  then
        cfg.HB.on          = rb(HB,  "Enabled")
        cfg.HB.size        = rn(HB,  "Size",       30)
        cfg.HB.transparent = rb(HB,  "Transparent") or false
    end
    if ESP then
        cfg.ESP.on     = rb(ESP, "Enabled")
        cfg.ESP.names  = rb(ESP, "Names")
        cfg.ESP.health = rb(ESP, "Health")
        cfg.ESP.box    = rb(ESP, "Box")
    end
    if SPD then cfg.SPD.on  = rb(SPD, "Enabled"); cfg.SPD.amt   = rn(SPD, "Value", 40)   end
    if FLY then cfg.FLY.on  = rb(FLY, "Enabled"); cfg.FLY.speed = rn(FLY, "Speed", 60)   end
    if NC  then cfg.NC.on   = rb(NC,  "Enabled") end
    if IJ  then cfg.IJ      = rb(IJ,  "Enabled") end
    if AV  then cfg.AV.on   = rb(AV,  "Enabled") end
end

RunService.Heartbeat:Connect(function()
    if remoteCfg and next(remoteCfg) then
        applyRemoteCfg()
    end
end)

-- ── helpers ───────────────────────────────────────────────────────
local function getChar() return lp.Character end
local function getRoot() local c=getChar() return c and c:FindFirstChild("HumanoidRootPart") end
local function getHum()  local c=getChar() return c and c:FindFirstChildOfClass("Humanoid") end

local function isAlive(p)
    if not p or not p.Character then return false end
    local h = p.Character:FindFirstChildOfClass("Humanoid")
    return h and h.Health > 0
end

local function getEnemies()
    local t = {}
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= lp and isAlive(p) then t[#t+1] = p end
    end
    return t
end

local function stripBrackets(s)
    return s:gsub("%[",""):gsub("%]",""):lower()
end

local function getClosestEnemy(range)
    local center = Vector2.new(cam.ViewportSize.X/2, cam.ViewportSize.Y/2)
    local best, minD = nil, math.huge
    for _, p in ipairs(getEnemies()) do
        local root = p.Character:FindFirstChild("HumanoidRootPart")
        if root then
            local sp, on = cam:WorldToViewportPoint(root.Position)
            if on and sp.Z > 0 then
                local sd = (Vector2.new(sp.X, sp.Y) - center).Magnitude
                local myR = getRoot()
                local wd = myR and (root.Position - myR.Position).Magnitude or 0
                if sd < minD and wd <= range then minD = sd; best = p end
            end
        end
    end
    return best
end

local function getClosestEnemyMouse()
    local best, minD = nil, math.huge
    for _, p in ipairs(getEnemies()) do
        if p.Character and p.Character:FindFirstChild("HumanoidRootPart") then
            local sp = cam:WorldToViewportPoint(p.Character.PrimaryPart.Position)
            local d = (Vector2.new(sp.X, sp.Y) - Vector2.new(mouse.X, mouse.Y)).Magnitude
            if d < minD then minD = d; best = p end
        end
    end
    return best
end

local function getClosestPart(player)
    if not player or not player.Character then return nil end
    local center = Vector2.new(cam.ViewportSize.X/2, cam.ViewportSize.Y/2)
    local best, minD = nil, math.huge
    for _, part in ipairs(player.Character:GetDescendants()) do
        if part:IsA("BasePart") and part.Name ~= "HumanoidRootPart" then
            local sp, on = cam:WorldToViewportPoint(part.Position)
            if on and sp.Z > 0 then
                local d = (Vector2.new(sp.X, sp.Y) - center).Magnitude
                if d < minD then minD = d; best = part end
            end
        end
    end
    return best or player.Character:FindFirstChild("Head")
end

local function newDraw(kind, props)
    local o = _draw.new(kind)
    for k, v in pairs(props) do o[k] = v end
    return o
end

-- ── game state ────────────────────────────────────────────────────
local camlockTarget  = nil
local targetedPlayer = nil
local espObjects     = {}
local _saPart        = nil
local _saTimer       = 0
local _tESP          = 0
local _tHB           = 0

-- ─────────────────────────────────────────────────────────────────
--  UI
-- ─────────────────────────────────────────────────────────────────
local gui = Instance.new("ScreenGui")
gui.Name           = "fopascc"
gui.ResetOnSpawn   = false
gui.DisplayOrder   = 999
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
local ok2, gh = pcall(gethui)
gui.Parent = (ok2 and gh) or lp:WaitForChild("PlayerGui")

local function new(cls, props, parent)
    local o = Instance.new(cls)
    for k, v in pairs(props) do o[k] = v end
    if parent then o.Parent = parent end
    return o
end
local function corner(r, p) new("UICorner", {CornerRadius=UDim.new(0,r)}, p) end
local function stroke(c, p) new("UIStroke", {Color=c, Thickness=1}, p) end
local function pad(l, r, t, b, p)
    new("UIPadding", {
        PaddingLeft=UDim.new(0,l), PaddingRight=UDim.new(0,r),
        PaddingTop=UDim.new(0,t),  PaddingBottom=UDim.new(0,b)
    }, p)
end

local COL = {
    BG    = Color3.fromRGB(10,10,12),
    PANEL = Color3.fromRGB(16,16,20),
    BORD  = Color3.fromRGB(38,38,48),
    TAB_A = Color3.fromRGB(30,30,38),
    TAB_I = Color3.fromRGB(14,14,18),
    TEXT  = Color3.fromRGB(220,220,230),
    DIM   = Color3.fromRGB(90,90,100),
    ON    = Color3.fromRGB(139,149,246),
    OFF   = Color3.fromRGB(38,38,48),
    SLBG  = Color3.fromRGB(30,30,40),
    SLFL  = Color3.fromRGB(139,149,246),
    TITLE = Color3.fromRGB(14,14,18),
    GREEN = Color3.fromRGB(80,220,120),
    RED   = Color3.fromRGB(220,80,80),
}

local win = new("Frame", {
    Size=UDim2.new(0,520,0,600),
    Position=UDim2.new(0,100,0,60),
    BackgroundColor3=COL.BG,
    BorderSizePixel=0,
    Active=true,
    Draggable=true,
}, gui)
corner(8, win)
stroke(COL.BORD, win)

local tbar = new("Frame", {
    Size=UDim2.new(1,0,0,32),
    BackgroundColor3=COL.TITLE,
    BorderSizePixel=0,
}, win)
corner(8, tbar)
new("Frame", {
    Size=UDim2.new(1,0,0,8),
    Position=UDim2.new(0,0,1,-8),
    BackgroundColor3=COL.TITLE,
    BorderSizePixel=0
}, tbar)
new("TextLabel", {
    Size=UDim2.new(1,-40,1,0),
    BackgroundTransparency=1,
    Text="  fopascc  ·  da hood  ·  v18",
    TextColor3=COL.TEXT,
    Font=Enum.Font.GothamBold,
    TextSize=13,
    TextXAlignment=Enum.TextXAlignment.Left,
}, tbar)
local xBtn = new("TextButton", {
    Size=UDim2.new(0,22,0,22),
    Position=UDim2.new(1,-26,0,5),
    BackgroundColor3=Color3.fromRGB(55,55,65),
    Text="×",
    TextColor3=COL.TEXT,
    Font=Enum.Font.GothamBold,
    TextSize=14,
    BorderSizePixel=0,
}, tbar)
corner(5, xBtn)
xBtn.MouseButton1Click:Connect(function() win.Visible = false end)

-- config status bar
local cfgBar = new("Frame", {
    Size=UDim2.new(1,0,0,22),
    Position=UDim2.new(0,0,0,32),
    BackgroundColor3=Color3.fromRGB(12,12,16),
    BorderSizePixel=0,
}, win)
local cfgLbl = new("TextLabel", {
    Size=UDim2.new(1,-10,1,0),
    Position=UDim2.new(0,8,0,0),
    BackgroundTransparency=1,
    Text="● config: waiting...",
    TextColor3=COL.DIM,
    Font=Enum.Font.Gotham,
    TextSize=10,
    TextXAlignment=Enum.TextXAlignment.Left,
}, cfgBar)

-- update status label when config changes
RunService.Heartbeat:Connect(function()
    if lastRaw ~= "" then
        cfgLbl.Text = "● config: live"
        cfgLbl.TextColor3 = COL.GREEN
    end
end)

local tabbar = new("Frame", {
    Size=UDim2.new(1,0,0,30),
    Position=UDim2.new(0,0,0,54),
    BackgroundColor3=COL.PANEL,
    BorderSizePixel=0,
}, win)
stroke(COL.BORD, tabbar)
new("UIListLayout", {
    FillDirection=Enum.FillDirection.Horizontal,
    SortOrder=Enum.SortOrder.LayoutOrder,
    Padding=UDim.new(0,0)
}, tabbar)

local content = new("ScrollingFrame", {
    Size=UDim2.new(1,0,1,-84),
    Position=UDim2.new(0,0,0,84),
    BackgroundTransparency=1,
    BorderSizePixel=0,
    ScrollBarThickness=3,
    ScrollBarImageColor3=COL.BORD,
    CanvasSize=UDim2.new(0,0,0,0),
    AutomaticCanvasSize=Enum.AutomaticSize.Y,
}, win)
new("UIListLayout", {SortOrder=Enum.SortOrder.LayoutOrder, Padding=UDim.new(0,0)}, content)
pad(14,14,8,12, content)

-- ── UI primitives ──────────────────────────────────────────────────
local function divider(txt, o)
    local f = new("Frame", {Size=UDim2.new(1,0,0,24), BackgroundTransparency=1, LayoutOrder=o}, content)
    new("TextLabel", {Size=UDim2.new(1,0,1,0), BackgroundTransparency=1,
        Text=txt, TextColor3=COL.DIM, Font=Enum.Font.GothamBold,
        TextSize=10, TextXAlignment=Enum.TextXAlignment.Left}, f)
    new("Frame", {Size=UDim2.new(1,0,0,1), Position=UDim2.new(0,0,1,-1),
        BackgroundColor3=COL.BORD, BorderSizePixel=0}, f)
end

local function spacer(o, h)
    new("Frame", {Size=UDim2.new(1,0,0,h or 6),
        BackgroundTransparency=1, LayoutOrder=o}, content)
end

local function lbl(txt, o)
    new("TextLabel", {Size=UDim2.new(1,0,0,18), BackgroundTransparency=1,
        Text=txt, TextColor3=COL.DIM, Font=Enum.Font.Gotham,
        TextSize=11, TextXAlignment=Enum.TextXAlignment.Left, LayoutOrder=o}, content)
end

local function toggle(label, val, o, cb)
    local f = new("Frame", {Size=UDim2.new(1,0,0,30), BackgroundTransparency=1, LayoutOrder=o}, content)
    new("TextLabel", {Size=UDim2.new(1,-50,1,0), BackgroundTransparency=1,
        Text=label, TextColor3=COL.TEXT, Font=Enum.Font.Gotham,
        TextSize=13, TextXAlignment=Enum.TextXAlignment.Left}, f)
    local track = new("Frame", {
        Size=UDim2.new(0,38,0,20),
        Position=UDim2.new(1,-38,0.5,-10),
        BackgroundColor3=val and COL.ON or COL.OFF,
        BorderSizePixel=0
    }, f)
    corner(10, track); stroke(COL.BORD, track)
    local knob = new("Frame", {
        Size=UDim2.new(0,14,0,14),
        Position=val and UDim2.new(1,-16,0.5,-7) or UDim2.new(0,2,0.5,-7),
        BackgroundColor3=Color3.fromRGB(255,255,255),
        BorderSizePixel=0
    }, track)
    corner(7, knob)
    local v = val
    local btn = new("TextButton", {Size=UDim2.new(1,0,1,0), BackgroundTransparency=1, Text=""}, f)
    btn.MouseButton1Click:Connect(function()
        v = not v
        track.BackgroundColor3 = v and COL.ON or COL.OFF
        knob.Position = v and UDim2.new(1,-16,0.5,-7) or UDim2.new(0,2,0.5,-7)
        cb(v)
    end)
    return {setValue=function(nv)
        v = nv
        track.BackgroundColor3 = v and COL.ON or COL.OFF
        knob.Position = v and UDim2.new(1,-16,0.5,-7) or UDim2.new(0,2,0.5,-7)
    end}
end

local function slider(label, initV, minV, maxV, o, cb)
    local f = new("Frame", {Size=UDim2.new(1,0,0,44), BackgroundTransparency=1, LayoutOrder=o}, content)
    local lbel = new("TextLabel", {Size=UDim2.new(1,0,0,16), BackgroundTransparency=1,
        Text=label.." — "..math.floor(initV),
        TextColor3=COL.TEXT, Font=Enum.Font.Gotham,
        TextSize=12, TextXAlignment=Enum.TextXAlignment.Left}, f)
    local track = new("Frame", {
        Size=UDim2.new(1,0,0,6), Position=UDim2.new(0,0,0,22),
        BackgroundColor3=COL.SLBG, BorderSizePixel=0}, f)
    corner(3, track)
    local fill = new("Frame", {
        Size=UDim2.new((initV-minV)/(maxV-minV),0,1,0),
        BackgroundColor3=COL.SLFL, BorderSizePixel=0}, track)
    corner(3, fill)
    local dragging = false
    local btn = new("TextButton", {
        Size=UDim2.new(1,0,0,24), Position=UDim2.new(0,0,0,18),
        BackgroundTransparency=1, Text=""}, f)
    local function upd(mx)
        local r = math.clamp((mx - track.AbsolutePosition.X) / track.AbsoluteSize.X, 0, 1)
        fill.Size = UDim2.new(r,0,1,0)
        local v = minV + r*(maxV-minV)
        lbel.Text = label.." — "..math.floor(v)
        cb(math.floor(v))
    end
    btn.MouseButton1Down:Connect(function() dragging=true; upd(UIS:GetMouseLocation().X) end)
    UIS.InputChanged:Connect(function(i)
        if dragging and i.UserInputType==Enum.UserInputType.MouseMovement then
            upd(UIS:GetMouseLocation().X)
        end
    end)
    UIS.InputEnded:Connect(function(i)
        if i.UserInputType==Enum.UserInputType.MouseButton1 then dragging=false end
    end)
end

local function inputRow(placeholder, btnText, o, cb)
    local f = new("Frame", {Size=UDim2.new(1,0,0,32), BackgroundTransparency=1, LayoutOrder=o}, content)
    local box = new("TextBox", {
        Size=UDim2.new(1,-90,1,0),
        BackgroundColor3=COL.PANEL, BorderSizePixel=0,
        PlaceholderText=placeholder, Text="",
        TextColor3=COL.TEXT, PlaceholderColor3=COL.DIM,
        Font=Enum.Font.Gotham, TextSize=12,
        ClearTextOnFocus=false}, f)
    corner(5, box); stroke(COL.BORD, box); pad(8,8,0,0, box)
    local btn2 = new("TextButton", {
        Size=UDim2.new(0,82,1,0), Position=UDim2.new(1,-82,0,0),
        BackgroundColor3=COL.TAB_A, Text=btnText,
        TextColor3=COL.TEXT, Font=Enum.Font.GothamBold,
        TextSize=11, BorderSizePixel=0}, f)
    corner(5, btn2); stroke(COL.BORD, btn2)
    btn2.MouseButton1Click:Connect(function() cb(box.Text) end)
    return box
end

local function statusRow(o)
    return new("TextLabel", {
        Size=UDim2.new(1,0,0,16), BackgroundTransparency=1,
        Text="", TextColor3=COL.DIM, Font=Enum.Font.Gotham,
        TextSize=11, TextXAlignment=Enum.TextXAlignment.Left, LayoutOrder=o}, content)
end

-- ── tabs ───────────────────────────────────────────────────────────
local TABS     = {"Combat","Movement","Visuals","Player","Misc"}
local activeTab = "Combat"
local tabBtns  = {}
local toggleRefs = {}

for i, name in ipairs(TABS) do
    local btn = new("TextButton", {
        Size=UDim2.new(1/#TABS,0,1,0),
        BackgroundColor3=name==activeTab and COL.TAB_A or COL.TAB_I,
        Text=name, TextColor3=name==activeTab and COL.TEXT or COL.DIM,
        Font=Enum.Font.GothamBold, TextSize=10,
        BorderSizePixel=0, LayoutOrder=i}, tabbar)
    tabBtns[name] = btn
end

local function clearContent()
    for _, c in ipairs(content:GetChildren()) do
        if c:IsA("Frame") or c:IsA("TextLabel") or c:IsA("TextButton") then c:Destroy() end
    end
end

local function buildTab(name)
    clearContent(); toggleRefs = {}
    local o = 0
    local function nxt() o=o+1; return o end

    -- ── COMBAT ────────────────────────────────────────────────────
    if name == "Combat" then
        divider("SILENT AIM", nxt()); spacer(nxt())
        local sa = toggle("Silent Aim", cfg.SA.on, nxt(), function(v) cfg.SA.on=v end)
        toggleRefs.SA = sa; spacer(nxt())
        slider("SA Range", cfg.SA.range, 100, 1500, nxt(), function(v) cfg.SA.range=v end)
        spacer(nxt()); spacer(nxt())

        divider("CAMLOCK", nxt()); spacer(nxt())
        local cl = toggle("Camlock", cfg.CL.on, nxt(), function(v)
            cfg.CL.on=v
            if not v then camlockTarget=nil; targetedPlayer=nil end
        end)
        toggleRefs.CL = cl
        lbl("C  —  lock / unlock nearest", nxt()); spacer(nxt())
        slider("CL Range", cfg.CL.range, 100, 2000, nxt(), function(v) cfg.CL.range=v end); spacer(nxt())
        slider("Snappiness", cfg.CL.snap*100, 1, 30, nxt(), function(v) cfg.CL.snap=v/100 end); spacer(nxt())
        toggle("Wall Check", cfg.CL.wall, nxt(), function(v) cfg.CL.wall=v end)
        spacer(nxt()); spacer(nxt())

        divider("HITBOX", nxt()); spacer(nxt())
        toggle("Hitbox Expander", cfg.HB.on, nxt(), function(v)
            cfg.HB.on=v
            if not v then clearHitboxes() end
        end); spacer(nxt())
        toggle("Transparent Hitbox", cfg.HB.transparent, nxt(), function(v)
            cfg.HB.transparent=v
        end); spacer(nxt())
        lbl("transparent = invisible box   off = red box", nxt()); spacer(nxt())
        local function makeHBSlider(o2, initV, cb2)
            local f = new("Frame", {Size=UDim2.new(1,0,0,44), BackgroundTransparency=1, LayoutOrder=o2}, content)
            local lbel2 = new("TextLabel", {Size=UDim2.new(1,0,0,16), BackgroundTransparency=1,
                Text="Size — "..initV, TextColor3=COL.TEXT, Font=Enum.Font.Gotham,
                TextSize=12, TextXAlignment=Enum.TextXAlignment.Left}, f)
            local track2 = new("Frame", {Size=UDim2.new(1,0,0,6), Position=UDim2.new(0,0,0,22),
                BackgroundColor3=COL.SLBG, BorderSizePixel=0}, f)
            corner(3, track2)
            local pct = (initV-5)/95
            local fill2 = new("Frame", {Size=UDim2.new(pct,0,1,0),
                BackgroundColor3=Color3.fromRGB(220,60,60), BorderSizePixel=0}, track2)
            corner(3, fill2)
            local dragging2 = false
            local btn3 = new("TextButton", {Size=UDim2.new(1,0,0,24),
                Position=UDim2.new(0,0,0,18), BackgroundTransparency=1, Text=""}, f)
            local function upd2(mx)
                local r = math.clamp((mx-track2.AbsolutePosition.X)/track2.AbsoluteSize.X, 0, 1)
                fill2.Size = UDim2.new(r,0,1,0)
                local v = math.floor(5+r*95)
                lbel2.Text = "Size — "..v
                cb2(v)
            end
            btn3.MouseButton1Down:Connect(function() dragging2=true; upd2(UIS:GetMouseLocation().X) end)
            UIS.InputChanged:Connect(function(i)
                if dragging2 and i.UserInputType==Enum.UserInputType.MouseMovement then
                    upd2(UIS:GetMouseLocation().X)
                end
            end)
            UIS.InputEnded:Connect(function(i)
                if i.UserInputType==Enum.UserInputType.MouseButton1 then dragging2=false end
            end)
        end
        makeHBSlider(nxt(), cfg.HB.size, function(v) cfg.HB.size=v end)
        spacer(nxt()); spacer(nxt())

        divider("AIM VIEWER", nxt()); spacer(nxt())
        local av = toggle("Aim Viewer", cfg.AV.on, nxt(), function(v)
            cfg.AV.on=v
            if v then avTarget=getClosestEnemyMouse()
            else avTarget=nil; aimLine.Transparency=1 end
        end)
        toggleRefs.AV = av
        lbl("T  —  quick toggle | shows enemy aim line", nxt())

    -- ── MOVEMENT ──────────────────────────────────────────────────
    elseif name == "Movement" then
        divider("SPEED", nxt()); spacer(nxt())
        local sp = toggle("Speed Hack", cfg.SPD.on, nxt(), function(v)
            cfg.SPD.on=v
            if not v then local h=getHum(); if h then h.WalkSpeed=16 end end
        end)
        toggleRefs.SPD = sp
        lbl("Q  —  quick toggle", nxt()); spacer(nxt())
        slider("Walk Speed", cfg.SPD.amt, 16, 150, nxt(), function(v) cfg.SPD.amt=v end)
        spacer(nxt()); spacer(nxt())

        divider("FLY", nxt()); spacer(nxt())
        toggle("Fly", cfg.FLY.on, nxt(), function(v)
            cfg.FLY.on=v
            if v then startFly() else stopFly() end
        end); spacer(nxt())
        slider("Fly Speed", cfg.FLY.speed, 10, 400, nxt(), function(v) cfg.FLY.speed=v end)
        lbl("WASD + Space / LeftShift", nxt())
        spacer(nxt()); spacer(nxt())

        divider("JUMP & MISC", nxt()); spacer(nxt())
        toggle("Wall Jump", cfg.WJ.on, nxt(), function(v) cfg.WJ.on=v end); spacer(nxt())
        slider("Jump Power", cfg.WJ.power*10, 10, 30, nxt(), function(v) cfg.WJ.power=v/10 end); spacer(nxt())
        toggle("No Jump Cooldown", cfg.NJC, nxt(), function(v) cfg.NJC=v end); spacer(nxt())
        toggle("Infinite Jump", cfg.IJ, nxt(), function(v) cfg.IJ=v end); spacer(nxt())
        toggle("Anti Trip", cfg.AT, nxt(), function(v) cfg.AT=v end); spacer(nxt())
        toggle("Noclip", cfg.NC.on, nxt(), function(v)
            cfg.NC.on=v
            if v then startNoclip() else stopNoclip() end
        end)

    -- ── VISUALS ───────────────────────────────────────────────────
    elseif name == "Visuals" then
        divider("ESP", nxt()); spacer(nxt())
        local espT = toggle("ESP Enabled", cfg.ESP.on, nxt(), function(v)
            cfg.ESP.on=v
            if not v then for _, p in ipairs(Players:GetPlayers()) do clearESP(p) end end
        end)
        toggleRefs.ESP = espT; spacer(nxt())
        toggle("Names", cfg.ESP.names, nxt(), function(v)
            cfg.ESP.names=v
            for _, p in ipairs(Players:GetPlayers()) do clearESP(p) end
        end); spacer(nxt())
        toggle("Health Bar", cfg.ESP.health, nxt(), function(v)
            cfg.ESP.health=v
            for _, p in ipairs(Players:GetPlayers()) do clearESP(p) end
        end); spacer(nxt())
        toggle("Box ESP", cfg.ESP.box, nxt(), function(v)
            cfg.ESP.box=v
            for _, p in ipairs(Players:GetPlayers()) do clearESP(p) end
        end)

    -- ── PLAYER ────────────────────────────────────────────────────
    elseif name == "Player" then
        divider("APPEARANCE", nxt()); spacer(nxt())
        toggle("Headless", cfg.HL, nxt(), function(v) cfg.HL=v; applyHeadless() end)
        spacer(nxt()); spacer(nxt())

        divider("RESET", nxt()); spacer(nxt())
        local rb = new("TextButton", {
            Size=UDim2.new(1,0,0,30),
            BackgroundColor3=COL.PANEL,
            Text="Reset Character",
            TextColor3=COL.TEXT,
            Font=Enum.Font.GothamBold,
            TextSize=12,
            BorderSizePixel=0,
            LayoutOrder=nxt()
        }, content)
        corner(6, rb); stroke(COL.BORD, rb)
        rb.MouseButton1Click:Connect(function()
            local h = getHum(); if h then h.Health=0 end
        end)
        spacer(nxt()); spacer(nxt())

        divider("CHAR STEALER", nxt()); spacer(nxt())
        lbl("Copy someone's outfit by username", nxt()); spacer(nxt())
        local cs = statusRow(nxt()); spacer(nxt())
        inputRow("username", "Copy", nxt(), function(txt)
            if txt=="" then cs.Text="enter a username"; cs.TextColor3=COL.RED; return end
            cs.Text="copying..."; cs.TextColor3=COL.DIM
            task.spawn(function()
                local ok3, msg = copyCharacter(txt)
                cs.Text  = ok3 and "copied: "..txt or "failed: "..msg
                cs.TextColor3 = ok3 and COL.GREEN or COL.RED
            end)
        end)

    -- ── MISC ──────────────────────────────────────────────────────
    elseif name == "Misc" then
        divider("HOTKEYS", nxt()); spacer(nxt())
        lbl("C         camlock lock / unlock", nxt())
        lbl("T         aim viewer toggle", nxt())
        lbl("Q         speed hack toggle", nxt())
        lbl("INSERT    show / hide menu", nxt())
        spacer(nxt()); spacer(nxt())
        divider("REMOTE CONFIG", nxt()); spacer(nxt())
        lbl("config polls every 1s from GitHub", nxt())
        lbl("panel: http://127.0.0.1/panel.html", nxt())
        lbl("save on panel → updates ingame in ~1s", nxt())
        spacer(nxt()); spacer(nxt())
        divider("INFO", nxt()); spacer(nxt())
        lbl("fopascc v18 | potassium | da hood", nxt())
        lbl("silent aim: closest part, spread safe", nxt())
        lbl("hitbox: transparent or red, size slider", nxt())
        lbl("aim viewer: see where enemy is aiming", nxt())
    end
end

local function switchTab(name)
    activeTab = name
    for _, n in ipairs(TABS) do
        tabBtns[n].BackgroundColor3 = n==name and COL.TAB_A or COL.TAB_I
        tabBtns[n].TextColor3       = n==name and COL.TEXT  or COL.DIM
    end
    buildTab(name)
end

for _, name in ipairs(TABS) do
    tabBtns[name].MouseButton1Click:Connect(function() switchTab(name) end)
end

-- ─────────────────────────────────────────────────────────────────
--  AIM VIEWER
-- ─────────────────────────────────────────────────────────────────
local avTarget = nil

local aimLine = Instance.new("Part")
aimLine.Name         = "fopascc_AimLine"
aimLine.Anchored     = true
aimLine.CanCollide   = false
aimLine.CanQuery     = false
aimLine.CastShadow   = false
aimLine.Size         = Vector3.new(0.08,0.08,0.08)
aimLine.Color        = Color3.fromRGB(255,0,0)
aimLine.Material     = Enum.Material.Neon
aimLine.Transparency = 1
aimLine.Parent       = workspace

local function drawAimLine(from, to)
    local m = (from-to).Magnitude
    if m < 0.1 then aimLine.Transparency=1; return end
    aimLine.Size         = Vector3.new(0.08,0.08,m)
    aimLine.CFrame       = CFrame.new(from:Lerp(to, 0.5), to)
    aimLine.Transparency = 0
end

RunService.Heartbeat:Connect(function()
    if not cfg.AV.on or not avTarget then aimLine.Transparency=1; return end
    local char   = avTarget.Character
    local myChar = lp.Character
    if not char or not myChar or not myChar:FindFirstChild("HumanoidRootPart") then
        aimLine.Transparency=1; return
    end
    local hum = char:FindFirstChildOfClass("Humanoid")
    if not hum or hum.Health<=0 then avTarget=nil; aimLine.Transparency=1; return end
    local head = char:FindFirstChild("Head")
    if not head then aimLine.Transparency=1; return end
    local bodyFX  = char:FindFirstChild("BodyEffects")
    local mousePos = bodyFX and bodyFX:FindFirstChild("MousePos")
    if not mousePos then aimLine.Transparency=1; return end
    local hasGun = char:FindFirstChild("GunScript", true) ~= nil
    if not hasGun then aimLine.Transparency=1; return end
    drawAimLine(head.Position, mousePos.Value)
end)

-- ─────────────────────────────────────────────────────────────────
--  HITBOX — transparent OR red, with SelectionBox outline
-- ─────────────────────────────────────────────────────────────────
local hitboxObjects = {}

local function applyHitbox(player)
    if not player.Character then return end
    local hrp = player.Character:FindFirstChild("HumanoidRootPart")
    local hum = player.Character:FindFirstChildOfClass("Humanoid")
    if not hrp or not hum or hum.Health <= 0 then return end

    local s = cfg.HB.size
    hrp.Size       = Vector3.new(s, s, s)
    hrp.CanCollide = false

    if cfg.HB.transparent then
        -- invisible hitbox — no color, fully transparent
        hrp.Transparency = 1
        local box = hrp:FindFirstChild("HB_Box")
        if box then box:Destroy() end
    else
        -- red visible hitbox with outline
        hrp.Transparency = 0.5
        hrp.Color        = Color3.fromRGB(255, 0, 0)
        if not hrp:FindFirstChild("HB_Box") then
            local box = Instance.new("SelectionBox")
            box.Name           = "HB_Box"
            box.Adornee        = hrp
            box.LineThickness  = 0.05
            box.Color3         = Color3.fromRGB(0, 0, 0)
            box.Parent         = hrp
        end
    end

    hitboxObjects[player] = hrp
end

local function resetHitbox(player)
    if player.Character then
        local hrp = player.Character:FindFirstChild("HumanoidRootPart")
        if hrp then
            hrp.Size         = Vector3.new(2,2,1)
            hrp.Transparency = 1
            hrp.Color        = Color3.fromRGB(163,162,165)
            hrp.CanCollide   = false
            local box = hrp:FindFirstChild("HB_Box")
            if box then box:Destroy() end
        end
    end
    hitboxObjects[player] = nil
end

function clearHitboxes()
    for p in pairs(hitboxObjects) do resetHitbox(p) end
    hitboxObjects = {}
end

Players.PlayerRemoving:Connect(function(p) hitboxObjects[p]=nil end)

-- ─────────────────────────────────────────────────────────────────
--  ESP — Drawing overlay
-- ─────────────────────────────────────────────────────────────────
function clearESP(player)
    if espObjects[player] then
        for _, obj in pairs(espObjects[player]) do
            pcall(function() obj:Remove() end)
        end
        espObjects[player] = nil
    end
end

local function createESP(player)
    clearESP(player)
    local objs = {}
    if cfg.ESP.names then
        objs.name = newDraw("Text", {
            Size=13, Center=true, Outline=true,
            OutlineColor=Color3.fromRGB(0,0,0),
            Color=Color3.fromRGB(255,255,255), Visible=false
        })
    end
    if cfg.ESP.health then
        objs.barBg = newDraw("Line", {Thickness=2, Color=Color3.fromRGB(30,30,30), Visible=false})
        objs.bar   = newDraw("Line", {Thickness=2, Color=Color3.fromRGB(0,255,0),  Visible=false})
    end
    if cfg.ESP.box then
        objs.box = newDraw("Square", {
            Thickness=1, Color=Color3.fromRGB(255,255,255),
            Filled=false, Visible=false
        })
    end
    espObjects[player] = objs
end

local function updateESP()
    for _, p in ipairs(Players:GetPlayers()) do
        if p == lp then continue end
        if not cfg.ESP.on then clearESP(p); continue end
        if not espObjects[p] then createESP(p) end
        local objs = espObjects[p]; if not objs then continue end
        if not p.Character or not p.Character:FindFirstChild("HumanoidRootPart") then
            for _, o in pairs(objs) do o.Visible=false end; continue
        end
        local root = p.Character.HumanoidRootPart
        local hum  = p.Character:FindFirstChildOfClass("Humanoid")
        local head = p.Character:FindFirstChild("Head")
        local sp, on = cam:WorldToViewportPoint(root.Position)
        if not on or sp.Z < 0 then
            for _, o in pairs(objs) do o.Visible=false end; continue
        end
        if objs.name then
            local hx, hy = sp.X, sp.Y-30
            if head then
                local hsp = cam:WorldToViewportPoint(head.Position)
                hx, hy = hsp.X, hsp.Y-16
            end
            objs.name.Text     = p.DisplayName
            objs.name.Position = Vector2.new(hx, hy)
            objs.name.Color    = (p==targetedPlayer)
                and Color3.fromRGB(255,50,50)
                or  Color3.fromRGB(255,255,255)
            objs.name.Visible  = true
        end
        if objs.bar and hum then
            local ratio = math.clamp(hum.Health/hum.MaxHealth, 0, 1)
            local barH  = 40
            local x     = sp.X - 24
            local yTop  = sp.Y - barH/2
            objs.barBg.From = Vector2.new(x,yTop)
            objs.barBg.To   = Vector2.new(x,yTop+barH)
            objs.barBg.Visible = true
            objs.bar.From   = Vector2.new(x,yTop+barH)
            objs.bar.To     = Vector2.new(x,yTop+barH-barH*ratio)
            objs.bar.Color  = Color3.fromHSV(ratio*0.33,1,1)
            objs.bar.Visible = true
        end
        if objs.box then
            local scale = 1/sp.Z
            local w = 50*scale*100; local h = 80*scale*100
            objs.box.Position = Vector2.new(sp.X-w/2, sp.Y-h/2)
            objs.box.Size     = Vector2.new(w, h)
            objs.box.Visible  = true
        end
    end
end

Players.PlayerRemoving:Connect(function(p) clearESP(p) end)

-- ─────────────────────────────────────────────────────────────────
--  SILENT AIM
-- ─────────────────────────────────────────────────────────────────
local function setupSilentAim()
    if not _hook then return end
    local old
    old = _hook(game, "__namecall", _closure(function(self, ...)
        local method = getnamecallmethod()
        local args   = {...}
        if cfg.SA.on and _saPart and self == workspace then
            local ok3, aimPos = pcall(function() return _saPart.Position end)
            if ok3 and aimPos then
                if method == "Raycast" then
                    if typeof(args[1])=="Vector3" and typeof(args[2])=="Vector3" then
                        local dir = aimPos - args[1]
                        if dir.Magnitude > 0.5 then args[2]=dir.Unit*args[2].Magnitude end
                    end
                elseif method=="FindPartOnRayWithIgnoreList" or method=="FindPartOnRay" then
                    local ray = args[1]
                    if ray then
                        local dir = aimPos - ray.Origin
                        if dir.Magnitude > 0.5 then
                            args[1] = Ray.new(ray.Origin, dir.Unit*ray.Direction.Magnitude)
                        end
                    end
                end
            end
        end
        return old(self, table.unpack(args))
    end))
end
pcall(setupSilentAim)

-- ─────────────────────────────────────────────────────────────────
--  CAMLOCK
-- ─────────────────────────────────────────────────────────────────
local CAMLOCK_WEAPONS = {"double-barrel sg","tactricalshotgun","tacticalshotgun","revolver"}
local _weaponOk = false; local _wallBlocked = false
local _tCW = 0;          local _tCWall = 0

local function camlockWeaponOk()
    local char = lp.Character; if not char then return false end
    for _, obj in ipairs(char:GetChildren()) do
        if obj:IsA("Tool") then
            local nm = stripBrackets(obj.Name)
            for _, w in ipairs(CAMLOCK_WEAPONS) do
                if nm:find(w,1,true) then return true end
            end
        end
    end
    return false
end

local function wallBetween(root)
    if not root then return true end
    local origin = cam.CFrame.Position
    local dir    = root.Position - origin
    local params = RaycastParams.new()
    params.FilterType                  = Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances  = {lp.Character}
    local result = workspace:Raycast(origin, dir, params)
    if not result then return false end
    local model = result.Instance:FindFirstAncestorOfClass("Model")
    for _, p in ipairs(Players:GetPlayers()) do
        if p~=lp and p.Character==model then return false end
    end
    return true
end

local function clearCamlock()
    camlockTarget=nil; targetedPlayer=nil; cfg.CL.on=false
    if toggleRefs.CL then toggleRefs.CL.setValue(false) end
end

local function bindDeathWatch(player)
    if not player then return end
    local function watchChar(char)
        local hum = char:FindFirstChildOfClass("Humanoid"); if not hum then return end
        hum.Died:Connect(function()
            if camlockTarget==player then clearCamlock() end
        end)
        hum:GetPropertyChangedSignal("Health"):Connect(function()
            if camlockTarget==player and hum.Health<=0 then clearCamlock() end
        end)
    end
    if player.Character then watchChar(player.Character) end
    player.CharacterAdded:Connect(function(c) task.wait(0.05); watchChar(c) end)
    player.CharacterRemoving:Connect(function()
        if camlockTarget==player then clearCamlock() end
    end)
end

Players.PlayerRemoving:Connect(function(p)
    if camlockTarget==p then clearCamlock() end
    if targetedPlayer==p then targetedPlayer=nil end
end)

RunService.RenderStepped:Connect(function(dt)
    if not cfg.CL.on then return end
    _tCW += dt
    if _tCW >= 0.25 then _weaponOk=camlockWeaponOk(); _tCW=0 end
    if not _weaponOk then return end
    if not camlockTarget then return end
    if not isAlive(camlockTarget) then clearCamlock(); return end
    local char = camlockTarget.Character
    local root = char and char:FindFirstChild("HumanoidRootPart")
    if not root then clearCamlock(); return end
    if cfg.CL.wall then
        _tCWall += dt
        if _tCWall >= 0.1 then _wallBlocked=wallBetween(root); _tCWall=0 end
        if _wallBlocked then return end
    end
    local head   = char:FindFirstChild("Head")
    local aimPos = head and head.Position or root.Position
    cam.CFrame   = cam.CFrame:Lerp(CFrame.new(cam.CFrame.Position, aimPos), cfg.CL.snap)
end)

local function handleC()
    if cfg.CL.on and camlockTarget then clearCamlock(); return end
    local enemy = getClosestEnemy(cfg.CL.range)
    if not enemy then return end
    camlockTarget=enemy; targetedPlayer=enemy; cfg.CL.on=true
    if toggleRefs.CL then toggleRefs.CL.setValue(true) end
    bindDeathWatch(enemy)
end

-- ─────────────────────────────────────────────────────────────────
--  FLY
-- ─────────────────────────────────────────────────────────────────
local flyConn = nil

function startFly()
    if flyConn then return end
    flyConn = RunService.RenderStepped:Connect(function()
        local r = getRoot(); local h = getHum()
        if not r or not h then return end
        h.PlatformStand = true
        local dir = Vector3.zero
        if UIS:IsKeyDown(Enum.KeyCode.W)         then dir += cam.CFrame.LookVector  end
        if UIS:IsKeyDown(Enum.KeyCode.S)         then dir -= cam.CFrame.LookVector  end
        if UIS:IsKeyDown(Enum.KeyCode.A)         then dir -= cam.CFrame.RightVector end
        if UIS:IsKeyDown(Enum.KeyCode.D)         then dir += cam.CFrame.RightVector end
        if UIS:IsKeyDown(Enum.KeyCode.Space)     then dir += Vector3.new(0,1,0)     end
        if UIS:IsKeyDown(Enum.KeyCode.LeftShift) then dir -= Vector3.new(0,1,0)     end
        r.Velocity = dir.Magnitude > 0 and dir.Unit*cfg.FLY.speed or Vector3.zero
    end)
end

function stopFly()
    if flyConn then flyConn:Disconnect(); flyConn=nil end
    local h = getHum(); if h then h.PlatformStand=false end
    local r = getRoot(); if r then r.Velocity=Vector3.zero end
end

-- ─────────────────────────────────────────────────────────────────
--  NOCLIP
-- ─────────────────────────────────────────────────────────────────
local noclipConn = nil

function startNoclip()
    if noclipConn then return end
    noclipConn = RunService.Stepped:Connect(function()
        local char = getChar(); if not char then return end
        for _, p in ipairs(char:GetDescendants()) do
            if p:IsA("BasePart") then p.CanCollide=false end
        end
    end)
end

function stopNoclip()
    if noclipConn then noclipConn:Disconnect(); noclipConn=nil end
end

-- ─────────────────────────────────────────────────────────────────
--  HEADLESS
-- ─────────────────────────────────────────────────────────────────
function applyHeadless()
    local char = getChar(); if not char then return end
    local head = char:FindFirstChild("Head")
    if head and cfg.HL then
        head.Size = Vector3.new(0.001,0.001,0.001)
        head.LocalTransparencyModifier = 1
        local mesh = head:FindFirstChildOfClass("SpecialMesh")
        if mesh then mesh.Scale=Vector3.zero end
    end
end

if lp.Character then task.wait(1); applyHeadless() end
lp.CharacterAdded:Connect(function() task.wait(1); applyHeadless() end)

-- ─────────────────────────────────────────────────────────────────
--  CHAR STEALER
-- ─────────────────────────────────────────────────────────────────
function copyCharacter(targetName)
    local char = getChar(); if not char then return false,"no char" end
    local target = nil
    for _, p in ipairs(Players:GetPlayers()) do
        if p.Name:lower()==targetName:lower() or
           p.DisplayName:lower()==targetName:lower() then
            target=p; break
        end
    end
    if not target then return false,"player not found" end
    local tChar = target.Character; if not tChar then return false,"no char" end
    local tColors = tChar:FindFirstChildOfClass("BodyColors")
    local myColors = char:FindFirstChildOfClass("BodyColors")
    if tColors and myColors then
        for _, prop in ipairs({"HeadColor3","TorsoColor3","LeftArmColor3",
            "RightArmColor3","LeftLegColor3","RightLegColor3"}) do
            pcall(function() myColors[prop]=tColors[prop] end)
        end
    end
    for _, cls in ipairs({"Shirt","Pants","ShirtGraphic"}) do
        local tItem  = tChar:FindFirstChildOfClass(cls)
        local myItem = char:FindFirstChildOfClass(cls)
        if tItem then
            if myItem then
                for _, prop in ipairs({"ShirtTemplate","PantsTemplate","Graphic"}) do
                    pcall(function() myItem[prop]=tItem[prop] end)
                end
            else
                local c = tItem:Clone(); c.Parent=char
            end
        end
    end
    for _, acc in ipairs(char:GetChildren()) do
        if acc:IsA("Accessory") then acc:Destroy() end
    end
    for _, acc in ipairs(tChar:GetChildren()) do
        if acc:IsA("Accessory") then local c=acc:Clone(); c.Parent=char end
    end
    local tHead  = tChar:FindFirstChild("Head")
    local myHead = char:FindFirstChild("Head")
    if tHead and myHead then
        local tFace  = tHead:FindFirstChild("face")
        local myFace = myHead:FindFirstChild("face")
        if tFace and myFace then pcall(function() myFace.Texture=tFace.Texture end) end
    end
    return true,"done"
end

-- ─────────────────────────────────────────────────────────────────
--  HEARTBEAT LOOP
-- ─────────────────────────────────────────────────────────────────
RunService.Heartbeat:Connect(function(dt)
    local hum  = getHum()
    local root = getRoot()

    if hum and not cfg.FLY.on then
        hum.WalkSpeed = cfg.SPD.on and cfg.SPD.amt or 16
        if cfg.NJC then hum:SetAttribute("JumpCooldown",0) end
        if cfg.IJ and UIS:IsKeyDown(Enum.KeyCode.Space) then
            hum:ChangeState(Enum.HumanoidStateType.Jumping)
        end
    end

    if root and cfg.AT then root.RotVelocity=Vector3.zero end

    -- silent aim cache
    if cfg.SA.on then
        _saTimer += dt
        if _saTimer >= 0.1 then
            local enemy = getClosestEnemy(cfg.SA.range)
            _saPart = enemy and getClosestPart(enemy) or nil
            _saTimer = 0
        end
        if _saPart and not _saPart.Parent then _saPart=nil end
    else
        _saPart = nil
    end

    -- hitbox per-frame
    if cfg.HB.on then
        for _, p in ipairs(Players:GetPlayers()) do
            if p ~= lp then applyHitbox(p) end
        end
    end

    -- ESP throttled to 20fps
    _tESP += dt
    if _tESP >= 0.05 then updateESP(); _tESP=0 end
end)

-- ─────────────────────────────────────────────────────────────────
--  WALL JUMP + INPUT
-- ─────────────────────────────────────────────────────────────────
UIS.InputBegan:Connect(function(i, gp)
    if gp then return end

    if i.KeyCode == Enum.KeyCode.Space and cfg.WJ.on then
        local hum  = getHum()
        local root = getRoot()
        if hum and root then
            local params = RaycastParams.new()
            params.FilterType                 = Enum.RaycastFilterType.Exclude
            params.FilterDescendantsInstances = {lp.Character}
            local result = workspace:Raycast(root.Position, root.CFrame.LookVector*3, params)
            if result then
                root.Velocity = Vector3.new(
                    root.CFrame.LookVector.X*-80, 80, root.CFrame.LookVector.Z*-80)
            else
                hum.JumpPower = 80*cfg.WJ.power
                hum:ChangeState(Enum.HumanoidStateType.Jumping)
                task.delay(0.1, function() if hum then hum.JumpPower=50 end end)
            end
        end
    end

    if i.KeyCode == Enum.KeyCode.C then handleC() end

    if i.KeyCode == Enum.KeyCode.T then
        cfg.AV.on = not cfg.AV.on
        if cfg.AV.on then avTarget=getClosestEnemyMouse()
        else avTarget=nil; aimLine.Transparency=1 end
        if toggleRefs.AV then toggleRefs.AV.setValue(cfg.AV.on) end
    end

    if i.KeyCode == Enum.KeyCode.Q then
        cfg.SPD.on = not cfg.SPD.on
        if not cfg.SPD.on then local h=getHum(); if h then h.WalkSpeed=16 end end
        if toggleRefs.SPD then toggleRefs.SPD.setValue(cfg.SPD.on) end
    end

    if i.KeyCode == Enum.KeyCode.Insert then
        win.Visible = not win.Visible
    end
end)

-- ─────────────────────────────────────────────────────────────────
--  BOOT
-- ─────────────────────────────────────────────────────────────────
switchTab("Combat")
print("[fopascc v18] loaded — INSERT=menu | C=camlock | T=aimviewer | Q=speed | config polls 1s")
