-- ╔══════════════════════════════════════════════════╗
-- ║              S K E B O B   H U B  v5            ║
-- ║   ESP · AIM · TRIGGER · MOVE · VIS · MISC       ║
-- ╚══════════════════════════════════════════════════╝

local Players          = game:GetService("Players")
local RunService       = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService     = game:GetService("TweenService")
local Lighting         = game:GetService("Lighting")
local Camera           = workspace.CurrentCamera
local LocalPlayer      = Players.LocalPlayer

-- ══════════════════════════════════════════
--  CONFIG
-- ══════════════════════════════════════════
local ESPCfg = {
    Enabled = false, Traces = false,
    Color   = Color3.fromRGB(255, 50, 50), Rainbow = false,
}
local AimCfg = {
    Enabled = false, FOV = 120, Smoothness = 8,
    TargetPart = "Head", WallCheck = true,
    VisibleOnly = false, TeamCheck = true,
    PredictVelocity = false, MaxDistance = 2000,
    HoldKey = Enum.KeyCode.LeftAlt,
}
local TriggerCfg = {
    Enabled = false, FOV = 18, Delay = 0.05,
    WallCheck = true, UseKey = false,
    HoldKey = Enum.KeyCode.LeftAlt,
}
local MoveCfg = {
    BHop = false, BHopKey = Enum.KeyCode.Space,
}
local MiscCfg = {
    NoRecoil = false, RecoilStr = 2,
    AntiFlash = false, DebrisCleaner = false,
}
local VisCfg = { FPSBoost = false, RainbowMap = false }
local SkyCfg = { Enabled = false, Color = Color3.fromRGB(255, 255, 255) }

-- ══════════════════════════════════════════
--  SHARED
-- ══════════════════════════════════════════
local RainbowHue = 0
local MapHue     = 0
local OrigParts  = {}
local OrigTex    = {}

local function IsEnemy(plr)
    if plr == LocalPlayer then return false end
    local mc = LocalPlayer.Character; local tc = plr.Character
    if not mc or not tc then return false end
    return mc.Parent.Name ~= tc.Parent.Name
end

local function RayCheck(origin, targetPos)
    local dir    = targetPos - origin
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Blacklist
    params.FilterDescendantsInstances = { LocalPlayer.Character }
    local result = workspace:Raycast(origin, dir, params)
    if result then
        return result.Instance:IsDescendantOf(targetPos.Parent or workspace)
    end
    return true
end

-- ══════════════════════════════════════════
--  ESP
-- ══════════════════════════════════════════
local Boxes  = {}
local Traces = {}

local function CreateBox(plr)
    if Boxes[plr] then return end
    local b = Drawing.new("Square")
    b.Thickness = 1.6; b.Filled = false
    b.Color = ESPCfg.Color; b.Transparency = 1; b.Visible = false
    Boxes[plr] = b
end
local function RemoveBox(plr)
    if Boxes[plr] then Boxes[plr]:Remove(); Boxes[plr] = nil end
end
local function CreateTrace(plr)
    if Traces[plr] then return end
    local l = Drawing.new("Line")
    l.Thickness = 1.2; l.Color = ESPCfg.Color; l.Transparency = 1; l.Visible = false
    Traces[plr] = l
end
local function RemoveTrace(plr)
    if Traces[plr] then Traces[plr]:Remove(); Traces[plr] = nil end
end

RunService.RenderStepped:Connect(function()
    if ESPCfg.Rainbow then
        RainbowHue = (RainbowHue + 0.003) % 1
        ESPCfg.Color = Color3.fromHSV(RainbowHue, 1, 1)
    end
    for plr, box in pairs(Boxes) do
        box.Color = ESPCfg.Color
        if Traces[plr] then Traces[plr].Color = ESPCfg.Color end
        local char = plr.Character
        if not char or not char:FindFirstChild("HumanoidRootPart") or not char:FindFirstChild("Head") then
            box.Visible = false; if Traces[plr] then Traces[plr].Visible = false end; continue
        end
        if not IsEnemy(plr) then
            box.Visible = false; if Traces[plr] then Traces[plr].Visible = false end; continue
        end
        local hrp     = char.HumanoidRootPart; local head = char.Head
        local headPos = Camera:WorldToViewportPoint(head.Position + Vector3.new(0, 0.6, 0))
        local rootPos = Camera:WorldToViewportPoint(hrp.Position)
        local legPos  = Camera:WorldToViewportPoint(hrp.Position - Vector3.new(0, 3.5, 0))
        if rootPos.Z < 0 then
            box.Visible = false; if Traces[plr] then Traces[plr].Visible = false end; continue
        end
        local h = math.abs(headPos.Y - legPos.Y); local w = h * 0.55
        box.Size = Vector2.new(w, h)
        box.Position = Vector2.new(rootPos.X - w/2, rootPos.Y - h/2)
        box.Visible = ESPCfg.Enabled
        if Traces[plr] then
            local mid = Vector2.new(Camera.ViewportSize.X/2, Camera.ViewportSize.Y)
            Traces[plr].From    = mid
            Traces[plr].To      = Vector2.new(rootPos.X, rootPos.Y)
            Traces[plr].Visible = ESPCfg.Traces and ESPCfg.Enabled
        end
    end
end)

Players.PlayerAdded:Connect(function(p) CreateBox(p); CreateTrace(p) end)
Players.PlayerRemoving:Connect(function(p) RemoveBox(p); RemoveTrace(p) end)
for _, p in Players:GetPlayers() do
    if p ~= LocalPlayer then CreateBox(p); CreateTrace(p) end
end

-- ══════════════════════════════════════════
--  AIMBOT  (direct CFrame lock)
-- ══════════════════════════════════════════
local FovCircle           = Drawing.new("Circle")
FovCircle.Radius          = AimCfg.FOV
FovCircle.Thickness       = 1.4
FovCircle.Color           = Color3.fromRGB(255, 255, 255)
FovCircle.Filled          = false
FovCircle.Transparency    = 0.65
FovCircle.Visible         = false

local function FindBestTarget()
    local sc       = Vector2.new(Camera.ViewportSize.X/2, Camera.ViewportSize.Y/2)
    local bestPos  = nil
    local bestDist = AimCfg.FOV

    for _, plr in Players:GetPlayers() do
        if plr == LocalPlayer or not plr.Character then continue end
        if AimCfg.TeamCheck and not IsEnemy(plr) then continue end
        local hum = plr.Character:FindFirstChildOfClass("Humanoid")
        if not hum or hum.Health <= 0 then continue end
        local part = plr.Character:FindFirstChild(AimCfg.TargetPart)
            or plr.Character:FindFirstChild("Head")
        if not part then continue end
        local localRoot = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
        if localRoot and (part.Position - localRoot.Position).Magnitude > AimCfg.MaxDistance then continue end
        if AimCfg.WallCheck then
            local origin = Camera.CFrame.Position
            local d      = (part.Position - origin)
            local params = RaycastParams.new()
            params.FilterType = Enum.RaycastFilterType.Blacklist
            params.FilterDescendantsInstances = { LocalPlayer.Character }
            local result = workspace:Raycast(origin, d, params)
            local visible = not result or result.Instance:IsDescendantOf(plr.Character)
            if not visible then continue end
        end
        local targetPos = part.Position
        if AimCfg.PredictVelocity then
            local hrp = plr.Character:FindFirstChild("HumanoidRootPart")
            if hrp then targetPos = targetPos + hrp.AssemblyLinearVelocity * 0.07 end
        end
        local sp, on = Camera:WorldToViewportPoint(targetPos)
        if not on then continue end
        local dist = (Vector2.new(sp.X, sp.Y) - sc).Magnitude
        if dist < bestDist then bestPos = targetPos; bestDist = dist end
    end
    return bestPos
end

RunService:BindToRenderStep("SkebobAimbot", Enum.RenderPriority.Camera.Value + 1, function()
    local sc = Vector2.new(Camera.ViewportSize.X/2, Camera.ViewportSize.Y/2)
    FovCircle.Position = sc; FovCircle.Radius = AimCfg.FOV; FovCircle.Visible = AimCfg.Enabled
    if not AimCfg.Enabled then return end
    if not UserInputService:IsKeyDown(AimCfg.HoldKey) then return end
    local targetPos = FindBestTarget()
    if not targetPos then return end
    local camPos    = Camera.CFrame.Position
    local targetDir = (targetPos - camPos).Unit
    local currDir   = Camera.CFrame.LookVector
    local t         = math.clamp(1 / math.max(AimCfg.Smoothness, 1), 0.01, 1)
    local newDir    = (currDir + (targetDir - currDir) * t).Unit
    Camera.CFrame   = CFrame.new(camPos, camPos + newDir)
    local char = LocalPlayer.Character
    if char then
        local hrp = char:FindFirstChild("HumanoidRootPart")
        if hrp then
            local flat = Vector3.new(newDir.X, 0, newDir.Z)
            if flat.Magnitude > 0.01 then
                hrp.CFrame = CFrame.new(hrp.Position, hrp.Position + flat)
            end
        end
    end
end)

-- ══════════════════════════════════════════
--  TRIGGERBOT
-- ══════════════════════════════════════════
local trigCooldown = 0

RunService:BindToRenderStep("SkebobTrigger", Enum.RenderPriority.Camera.Value + 2, function()
    if not TriggerCfg.Enabled then return end
    if TriggerCfg.UseKey and not UserInputService:IsKeyDown(TriggerCfg.HoldKey) then return end
    if tick() < trigCooldown then return end
    local sc = Vector2.new(Camera.ViewportSize.X/2, Camera.ViewportSize.Y/2)
    for _, plr in Players:GetPlayers() do
        if plr == LocalPlayer or not plr.Character then continue end
        if not IsEnemy(plr) then continue end
        local hum = plr.Character:FindFirstChildOfClass("Humanoid")
        if not hum or hum.Health <= 0 then continue end
        local head = plr.Character:FindFirstChild("Head")
        if not head then continue end
        if TriggerCfg.WallCheck then
            local origin = Camera.CFrame.Position
            local d      = head.Position - origin
            local params = RaycastParams.new()
            params.FilterType = Enum.RaycastFilterType.Blacklist
            params.FilterDescendantsInstances = { LocalPlayer.Character }
            local result = workspace:Raycast(origin, d, params)
            if result and not result.Instance:IsDescendantOf(plr.Character) then continue end
        end
        local sp, on = Camera:WorldToViewportPoint(head.Position)
        if not on then continue end
        if (Vector2.new(sp.X, sp.Y) - sc).Magnitude <= TriggerCfg.FOV then
            mouse1press()
            task.delay(TriggerCfg.Delay, function() mouse1release() end)
            trigCooldown = tick() + TriggerCfg.Delay + 0.05
            break
        end
    end
end)

-- ══════════════════════════════════════════
--  BHOP
-- ══════════════════════════════════════════
RunService.RenderStepped:Connect(function()
    if not MoveCfg.BHop then return end
    local char = LocalPlayer.Character; if not char then return end
    local hum = char:FindFirstChild("Humanoid"); if not hum then return end
    if UserInputService:IsKeyDown(MoveCfg.BHopKey) then
        if hum.FloorMaterial ~= Enum.Material.Air then hum.Jump = true end
    end
end)

-- ══════════════════════════════════════════
--  NO-RECOIL
-- ══════════════════════════════════════════
local lastCamCF = Camera.CFrame
RunService:BindToRenderStep("SkebobRecoil", Enum.RenderPriority.Camera.Value + 3, function()
    if not MiscCfg.NoRecoil then lastCamCF = Camera.CFrame; return end
    if UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) then
        local lp    = math.asin(math.clamp(lastCamCF.LookVector.Y, -1, 1))
        local cp    = math.asin(math.clamp(Camera.CFrame.LookVector.Y, -1, 1))
        local delta = cp - lp
        if delta > 0.0005 then
            Camera.CFrame = Camera.CFrame * CFrame.Angles(-delta * MiscCfg.RecoilStr, 0, 0)
        end
    end
    lastCamCF = Camera.CFrame
end)

-- ══════════════════════════════════════════
--  ANTI-FLASH
-- ══════════════════════════════════════════
task.spawn(function()
    while true do
        if MiscCfg.AntiFlash then
            local g = LocalPlayer.PlayerGui:FindFirstChild("FlashbangEffect")
            if g then g:Destroy() end
            local e = Lighting:FindFirstChild("FlashbangColorCorrection")
            if e then e:Destroy() end
        end
        task.wait(0.2)
    end
end)

-- ══════════════════════════════════════════
--  DEBRIS CLEANER
-- ══════════════════════════════════════════
task.spawn(function()
    while true do
        if MiscCfg.DebrisCleaner then
            if workspace:FindFirstChild("Debris") then
                for _, folder in workspace.Debris:GetChildren() do
                    if folder.Name:match("Voxel") then
                        folder:ClearAllChildren(); folder:Destroy()
                    end
                end
            end
        end
        task.wait(0.5)
    end
end)

-- ══════════════════════════════════════════
--  FPS BOOST
-- ══════════════════════════════════════════
local function ApplyFPSBoost(on)
    for _, obj in ipairs(workspace:GetDescendants()) do
        if obj:IsA("Decal") or obj:IsA("Texture") then
            if on then
                if OrigTex[obj] == nil then OrigTex[obj] = obj.Transparency end
                obj.Transparency = 1
            else
                if OrigTex[obj] ~= nil then obj.Transparency = OrigTex[obj]; OrigTex[obj] = nil end
            end
        end
        if obj:IsA("BasePart") then
            if on then
                if OrigParts[obj] == nil then OrigParts[obj] = { Color = obj.Color, Material = obj.Material } end
                obj.Color = Color3.fromRGB(175,175,175); obj.Material = Enum.Material.SmoothPlastic
            else
                if OrigParts[obj] ~= nil then
                    obj.Color = OrigParts[obj].Color; obj.Material = OrigParts[obj].Material
                    OrigParts[obj] = nil
                end
            end
        end
    end
end

-- ══════════════════════════════════════════
--  RAINBOW MAP
-- ══════════════════════════════════════════
local RainbowParts = {}
local function SetupRainbowMap(on)
    if on then
        RainbowParts = {}
        for _, o in ipairs(workspace:GetDescendants()) do
            if o:IsA("BasePart") and o.Parent ~= LocalPlayer.Character then
                table.insert(RainbowParts, o)
            end
        end
    else
        for _, o in ipairs(RainbowParts) do
            if OrigParts[o] then
                o.Color = OrigParts[o].Color; o.Material = OrigParts[o].Material
                OrigParts[o] = nil
            end
        end
        RainbowParts = {}
    end
end
local rmTick = 0
RunService.RenderStepped:Connect(function()
    if not VisCfg.RainbowMap then return end
    MapHue = (MapHue + 0.001) % 1; rmTick = rmTick + 1
    if rmTick % 6 ~= 0 then return end
    local n = #RainbowParts; if n == 0 then return end
    for i, o in ipairs(RainbowParts) do
        if o and o.Parent then o.Color = Color3.fromHSV((MapHue + i/n) % 1, 0.7, 0.9) end
    end
end)

-- ══════════════════════════════════════════
--  SKY COLOR
-- ══════════════════════════════════════════
local SkyCC = Lighting:FindFirstChildOfClass("ColorCorrectionEffect")
    or Instance.new("ColorCorrectionEffect", Lighting)
SkyCC.TintColor = Color3.new(1, 1, 1)

local SKY_PRESETS = {
    { name = "Default", color = Color3.fromRGB(255, 255, 255) },
    { name = "Sunset",  color = Color3.fromRGB(255, 135, 65)  },
    { name = "Night",   color = Color3.fromRGB(50,  65,  170) },
    { name = "Dawn",    color = Color3.fromRGB(255, 195, 140) },
    { name = "Storm",   color = Color3.fromRGB(95,  105, 125) },
    { name = "Toxic",   color = Color3.fromRGB(90,  250, 110) },
}

-- ══════════════════════════════════════════
--  ██╗   ██╗██╗
--  ██║   ██║██║
--  ██║   ██║██║
--  ██║   ██║██║
--  ╚██████╔╝██║
--   ╚═════╝ ╚═╝
--  SKEBOB HUB  —  Rayfield-style UI
--  No external library. Fully custom.
-- ══════════════════════════════════════════

-- ── Palette ──────────────────────────────
-- Matches the Rayfield aesthetic: dark charcoal
-- bg, white text, teal accent, subtle borders.
local C = {
    Win       = Color3.fromRGB(36,  36,  40),   -- main window bg
    Header    = Color3.fromRGB(30,  30,  34),   -- title bar
    TabBar    = Color3.fromRGB(30,  30,  34),   -- tab area
    TabActive = Color3.fromRGB(72,  72,  80),   -- active tab pill
    TabInact  = Color3.fromRGB(30,  30,  34),   -- inactive tab
    Row       = Color3.fromRGB(36,  36,  40),   -- setting row bg
    RowHov    = Color3.fromRGB(42,  42,  48),   -- row hover
    Divider   = Color3.fromRGB(48,  48,  54),   -- row separator
    Accent    = Color3.fromRGB(0,   170, 210),  -- teal accent (toggle on, slider)
    AccentDim = Color3.fromRGB(0,   90,  115),  -- dimmed accent bg
    Text      = Color3.fromRGB(240, 240, 245),  -- primary text
    TextSub   = Color3.fromRGB(170, 170, 182),  -- secondary text
    TextMute  = Color3.fromRGB(100, 100, 115),  -- muted text
    Border    = Color3.fromRGB(52,  52,  60),   -- widget borders
    SliderBg  = Color3.fromRGB(50,  50,  58),   -- slider input bg
    White     = Color3.new(1, 1, 1),
    Black     = Color3.new(0, 0, 0),
}

local T0 = TweenInfo.new(0.09, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local T1 = TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local T2 = TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

local function Tw(o, ti, g) TweenService:Create(o, ti, g):Play() end

local function N(cls, props, children)
    local o = Instance.new(cls)
    for k, v in pairs(props) do o[k] = v end
    if children then for _, c in ipairs(children) do c.Parent = o end end
    return o
end

local function Corner(p, r)
    return N("UICorner", { CornerRadius = UDim.new(0, r or 6), Parent = p })
end

local function Divider(parent, y)
    N("Frame", {
        Size = UDim2.new(1, -28, 0, 1),
        Position = UDim2.new(0, 14, 0, y),
        BackgroundColor3 = C.Divider,
        BorderSizePixel = 0, ZIndex = 3,
        Parent = parent,
    })
end

-- ── Root GUI ─────────────────────────────
local Gui = N("ScreenGui", {
    Name = "SkebobHub", ResetOnSpawn = false,
    ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
    IgnoreGuiInset = true,
})
pcall(function() Gui.Parent = game:GetService("CoreGui") end)
if not Gui.Parent then Gui.Parent = LocalPlayer:WaitForChild("PlayerGui") end

-- ══════════════════════════════════════════
--  WINDOW
-- ══════════════════════════════════════════
local WW, WH = 410, 500

local Win = N("Frame", {
    Name = "Win",
    Size = UDim2.fromOffset(WW, WH),
    Position = UDim2.new(0.5, -WW/2, 0.5, -WH/2),
    BackgroundColor3 = C.Win,
    BorderSizePixel = 0,
    ClipsDescendants = true,
    Parent = Gui,
})
Corner(Win, 10)
N("UIStroke", {
    Color = C.Border, Thickness = 1,
    ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
    Parent = Win,
})

-- ── Title bar ─────────────────────────────
local HDR_H = 44
local Hdr = N("Frame", {
    Size = UDim2.new(1, 0, 0, HDR_H),
    BackgroundColor3 = C.Header,
    BorderSizePixel = 0, ZIndex = 6,
    Parent = Win,
})
-- square bottom corners
N("Frame", {
    Size = UDim2.new(1, 0, 0, 10),
    Position = UDim2.new(0, 0, 1, -10),
    BackgroundColor3 = C.Header,
    BorderSizePixel = 0, ZIndex = 5,
    Parent = Hdr,
})
-- bottom border
N("Frame", {
    Size = UDim2.new(1, 0, 0, 1),
    Position = UDim2.new(0, 0, 1, -1),
    BackgroundColor3 = C.Divider,
    BorderSizePixel = 0, ZIndex = 7,
    Parent = Hdr,
})

N("TextLabel", {
    Text = "Skebob Hub",
    Font = Enum.Font.GothamBold, TextSize = 14,
    TextColor3 = C.Text,
    BackgroundTransparency = 1,
    Size = UDim2.new(1, -120, 1, 0),
    Position = UDim2.fromOffset(16, 0),
    TextXAlignment = Enum.TextXAlignment.Left,
    TextYAlignment = Enum.TextYAlignment.Center,
    ZIndex = 7, Parent = Hdr,
})

-- Window control buttons (matching Rayfield style: icon row top-right)
local function WinBtn(icon, xOffset, onClick)
    local btn = N("TextButton", {
        Text = icon, Font = Enum.Font.GothamBold, TextSize = 13,
        TextColor3 = C.TextMute,
        BackgroundTransparency = 1,
        Size = UDim2.fromOffset(28, 28),
        Position = UDim2.new(1, xOffset, 0.5, -14),
        ZIndex = 8, Parent = Hdr,
    })
    btn.MouseEnter:Connect(function() Tw(btn, T0, { TextColor3 = C.Text }) end)
    btn.MouseLeave:Connect(function() Tw(btn, T0, { TextColor3 = C.TextMute }) end)
    btn.MouseButton1Click:Connect(onClick)
    return btn
end

local minimised = false
WinBtn("☽", -90, function() end)  -- decorative, like Rayfield
WinBtn("⬜", -62, function()
    minimised = not minimised
    Tw(Win, T2, { Size = UDim2.fromOffset(WW, minimised and HDR_H or WH) })
end)
WinBtn("✕", -34, function()
    Win.Visible = false
end)

-- ── Drag ─────────────────────────────────
do
    local drag, sm, sp = false, nil, nil
    Hdr.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 then
            drag = true; sm = i.Position; sp = Win.Position
        end
    end)
    UserInputService.InputChanged:Connect(function(i)
        if drag and i.UserInputType == Enum.UserInputType.MouseMovement then
            local d = i.Position - sm
            Win.Position = UDim2.new(sp.X.Scale, sp.X.Offset+d.X, sp.Y.Scale, sp.Y.Offset+d.Y)
        end
    end)
    UserInputService.InputEnded:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 then drag = false end
    end)
end

-- ══════════════════════════════════════════
--  TAB BAR  (horizontal pills, Rayfield-style)
-- ══════════════════════════════════════════
local TAB_H   = 42
local TabBar  = N("Frame", {
    Size = UDim2.new(1, 0, 0, TAB_H),
    Position = UDim2.fromOffset(0, HDR_H),
    BackgroundColor3 = C.TabBar,
    BorderSizePixel = 0, ZIndex = 5,
    Parent = Win,
})
N("Frame", {
    Size = UDim2.new(1, 0, 0, 1),
    Position = UDim2.new(0, 0, 1, -1),
    BackgroundColor3 = C.Divider,
    BorderSizePixel = 0, ZIndex = 6,
    Parent = TabBar,
})

-- ── Content area ─────────────────────────
local CONTENT_Y = HDR_H + TAB_H
local ContentH  = WH - CONTENT_Y

local ContentArea = N("Frame", {
    Size = UDim2.fromOffset(WW, ContentH),
    Position = UDim2.fromOffset(0, CONTENT_Y),
    BackgroundColor3 = C.Win,
    BorderSizePixel = 0, ZIndex = 2,
    Parent = Win,
})

-- ══════════════════════════════════════════
--  COMPONENT LIBRARY
-- ══════════════════════════════════════════

-- Section label (bold, no separator — matches Rayfield style)
local function Section(parent, y, text)
    N("TextLabel", {
        Text = text,
        Font = Enum.Font.GothamBold, TextSize = 13,
        TextColor3 = C.Text,
        BackgroundTransparency = 1,
        Size = UDim2.new(1, -28, 0, 38),
        Position = UDim2.new(0, 14, 0, y),
        TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Center,
        ZIndex = 4, Parent = parent,
    })
end

-- Row container (full-width, has divider at bottom)
local function MakeRow(parent, y, h)
    h = h or 46
    local row = N("Frame", {
        Size = UDim2.new(1, 0, 0, h),
        Position = UDim2.new(0, 0, 0, y),
        BackgroundColor3 = C.Row,
        BorderSizePixel = 0, ZIndex = 3,
        Parent = parent,
    })
    -- bottom divider
    N("Frame", {
        Size = UDim2.new(1, -28, 0, 1),
        Position = UDim2.new(0, 14, 1, -1),
        BackgroundColor3 = C.Divider,
        BorderSizePixel = 0, ZIndex = 4,
        Parent = row,
    })
    -- hover overlay
    local hover = N("TextButton", {
        Text = "", BackgroundColor3 = C.RowHov,
        BackgroundTransparency = 1,
        Size = UDim2.new(1, 0, 1, 0),
        ZIndex = 10, Parent = row,
    })
    hover.MouseEnter:Connect(function() Tw(row, T0, { BackgroundColor3 = C.RowHov }) end)
    hover.MouseLeave:Connect(function() Tw(row, T0, { BackgroundColor3 = C.Row    }) end)
    return row, hover
end

-- Label on left side of a row
local function RowLabel(row, text, sub)
    N("TextLabel", {
        Text = text,
        Font = Enum.Font.GothamSemibold, TextSize = 13,
        TextColor3 = C.Text,
        BackgroundTransparency = 1,
        Size = UDim2.new(0.58, 0, 1, 0),
        Position = UDim2.fromOffset(14, 0),
        TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Center,
        ZIndex = 4, Parent = row,
    })
    if sub then
        N("TextLabel", {
            Text = sub,
            Font = Enum.Font.Gotham, TextSize = 10,
            TextColor3 = C.TextMute,
            BackgroundTransparency = 1,
            Size = UDim2.new(0.58, 0, 0, 14),
            Position = UDim2.new(0, 14, 1, -14),
            TextXAlignment = Enum.TextXAlignment.Left,
            ZIndex = 4, Parent = row,
        })
    end
end

-- ── Toggle ────────────────────────────────
-- Right side: iOS-style track+thumb
local function Toggle(parent, y, label, init, cb)
    local row, hover = MakeRow(parent, y, 46)
    RowLabel(row, label)

    local track = N("Frame", {
        Size = UDim2.fromOffset(44, 24),
        Position = UDim2.new(1, -58, 0.5, -12),
        BackgroundColor3 = init and C.Accent or C.Border,
        BorderSizePixel = 0, ZIndex = 5, Parent = row,
    })
    Corner(track, 12)
    local thumb = N("Frame", {
        Size = UDim2.fromOffset(18, 18),
        Position = init and UDim2.new(0, 23, 0.5, -9) or UDim2.new(0, 3, 0.5, -9),
        BackgroundColor3 = C.White,
        BorderSizePixel = 0, ZIndex = 6, Parent = track,
    })
    Corner(thumb, 9)

    local state = init
    local function Set(v)
        state = v
        Tw(track, T0, { BackgroundColor3 = v and C.Accent or C.Border })
        Tw(thumb, T0, { Position = v and UDim2.new(0,23,0.5,-9) or UDim2.new(0,3,0.5,-9) })
        cb(v)
    end
    hover.MouseButton1Click:Connect(function() Set(not state) end)
    return { Set = Set }
end

-- ── Slider ────────────────────────────────
-- Right side: value badge + draggable pill
local function Slider(parent, y, label, mn, mx, init, suf, step, cb)
    step = step or 1
    local row, hover = MakeRow(parent, y, 46)
    RowLabel(row, label)

    -- value pill (matches Rayfield's "10 example" box)
    local badge = N("Frame", {
        Size = UDim2.fromOffset(110, 28),
        Position = UDim2.new(1, -124, 0.5, -14),
        BackgroundColor3 = C.SliderBg,
        BorderSizePixel = 0, ZIndex = 5, Parent = row,
    })
    Corner(badge, 6)
    N("UIStroke", {
        Color = C.Border, Thickness = 1,
        ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
        Parent = badge,
    })

    -- fill inside badge
    local p0   = math.clamp((init-mn)/(mx-mn), 0, 1)
    local fill = N("Frame", {
        Size = UDim2.new(p0, 0, 1, 0),
        BackgroundColor3 = C.Accent,
        BackgroundTransparency = 0.6,
        BorderSizePixel = 0, ZIndex = 4, Parent = badge,
    })
    Corner(fill, 6)

    local valLbl = N("TextLabel", {
        Text = tostring(init) .. " " .. suf,
        Font = Enum.Font.GothamSemibold, TextSize = 12,
        TextColor3 = C.Text,
        BackgroundTransparency = 1,
        Size = UDim2.new(1, 0, 1, 0),
        TextXAlignment = Enum.TextXAlignment.Center,
        ZIndex = 6, Parent = badge,
    })

    local drag = false
    local function Upd(ax)
        local ap = badge.AbsolutePosition.X
        local as = badge.AbsoluteSize.X
        if as == 0 then return end
        local t   = math.clamp((ax - ap) / as, 0, 1)
        local val = math.floor(mn + t*(mx-mn)/step + 0.5) * step
        val = math.clamp(val, mn, mx)
        local rt  = (val - mn) / (mx - mn)
        fill.Size = UDim2.new(rt, 0, 1, 0)
        valLbl.Text = tostring(val) .. " " .. suf
        cb(val)
    end
    badge.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 then drag = true; Upd(i.Position.X) end
    end)
    UserInputService.InputChanged:Connect(function(i)
        if drag and i.UserInputType == Enum.UserInputType.MouseMovement then Upd(i.Position.X) end
    end)
    UserInputService.InputEnded:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 then drag = false end
    end)
end

-- ── Dropdown (option selector) ────────────
-- Right side: current value + chevron, expands below
local function Dropdown(parent, y, label, opts, init, cb)
    local ITEM_H = 34
    -- outer container (clips children when collapsed)
    local container = N("Frame", {
        Size = UDim2.new(1, 0, 0, 46),
        Position = UDim2.new(0, 0, 0, y),
        BackgroundColor3 = C.Row,
        BorderSizePixel = 0, ZIndex = 3, ClipsDescendants = false,
        Parent = parent,
    })
    -- bottom divider line
    local divLine = N("Frame", {
        Size = UDim2.new(1, -28, 0, 1),
        Position = UDim2.new(0, 14, 0, 45),
        BackgroundColor3 = C.Divider,
        BorderSizePixel = 0, ZIndex = 4,
        Parent = container,
    })

    RowLabel(container, label)

    local curLabel = N("TextLabel", {
        Text = init,
        Font = Enum.Font.GothamSemibold, TextSize = 12,
        TextColor3 = C.Text,
        BackgroundTransparency = 1,
        Size = UDim2.fromOffset(100, 46),
        Position = UDim2.new(1, -132, 0, 0),
        TextXAlignment = Enum.TextXAlignment.Right,
        TextYAlignment = Enum.TextYAlignment.Center,
        ZIndex = 5, Parent = container,
    })

    local chevron = N("TextLabel", {
        Text = "∧",
        Font = Enum.Font.GothamBold, TextSize = 11,
        TextColor3 = C.TextMute,
        BackgroundTransparency = 1,
        Size = UDim2.fromOffset(22, 46),
        Position = UDim2.new(1, -28, 0, 0),
        TextXAlignment = Enum.TextXAlignment.Center,
        TextYAlignment = Enum.TextYAlignment.Center,
        ZIndex = 5, Parent = container,
    })

    -- Dropdown list (shown below row when open)
    local dropList = N("Frame", {
        Size = UDim2.new(1, 0, 0, #opts * ITEM_H),
        Position = UDim2.fromOffset(0, 46),
        BackgroundColor3 = Color3.fromRGB(28, 28, 32),
        BorderSizePixel = 0, ZIndex = 8, Visible = false,
        Parent = container,
    })
    Corner(dropList, 8)
    N("UIStroke", {
        Color = C.Border, Thickness = 1,
        ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
        Parent = dropList,
    })

    for i, opt in ipairs(opts) do
        local item = N("TextButton", {
            Text = opt,
            Font = Enum.Font.GothamSemibold, TextSize = 12,
            TextColor3 = opt == init and C.Accent or C.Text,
            BackgroundTransparency = 1,
            Size = UDim2.new(1, 0, 0, ITEM_H),
            Position = UDim2.fromOffset(0, (i-1) * ITEM_H),
            TextXAlignment = Enum.TextXAlignment.Left,
            ZIndex = 9, Parent = dropList,
        })
        -- indent text
        N("UIPadding", { PaddingLeft = UDim.new(0, 14), Parent = item })

        if i < #opts then
            N("Frame", {
                Size = UDim2.new(1, -20, 0, 1),
                Position = UDim2.new(0, 10, 1, -1),
                BackgroundColor3 = C.Divider,
                BorderSizePixel = 0, ZIndex = 9, Parent = item,
            })
        end
        item.MouseEnter:Connect(function() Tw(item, T0, { BackgroundTransparency = 0.8 }) end)
        item.MouseLeave:Connect(function() Tw(item, T0, { BackgroundTransparency = 1   }) end)
        item.MouseButton1Click:Connect(function()
            curLabel.Text = opt
            dropList.Visible = false
            chevron.Text     = "∧"
            container.ZIndex = 3
            -- reset colors
            for _, c in ipairs(dropList:GetChildren()) do
                if c:IsA("TextButton") then
                    Tw(c, T0, { TextColor3 = c.Text == opt and C.Accent or C.Text })
                end
            end
            cb(opt)
        end)
    end

    local open = false
    local headerBtn = N("TextButton", {
        Text = "", BackgroundTransparency = 1,
        Size = UDim2.new(1, 0, 0, 46), ZIndex = 6,
        Parent = container,
    })
    headerBtn.MouseButton1Click:Connect(function()
        open = not open
        dropList.Visible = open
        chevron.Text     = open and "∨" or "∧"
        container.ZIndex = open and 20 or 3
        divLine.Position = open
            and UDim2.new(0, 14, 0, 46 + #opts * ITEM_H)
            or  UDim2.new(0, 14, 0, 45)
    end)
    headerBtn.MouseEnter:Connect(function() Tw(container, T0, { BackgroundColor3 = C.RowHov }) end)
    headerBtn.MouseLeave:Connect(function() Tw(container, T0, { BackgroundColor3 = C.Row    }) end)
end

-- ── Keybind ───────────────────────────────
local function KeyBind(parent, y, label, init, cb)
    local row, hover = MakeRow(parent, y, 46)
    RowLabel(row, label)

    local kb = N("TextButton", {
        Text = "[ " .. init.Name .. " ]",
        Font = Enum.Font.GothamSemibold, TextSize = 12,
        TextColor3 = C.Text,
        BackgroundColor3 = C.SliderBg,
        BorderSizePixel = 0,
        Size = UDim2.fromOffset(120, 28),
        Position = UDim2.new(1, -134, 0.5, -14),
        ZIndex = 5, Parent = row,
    })
    Corner(kb, 6)
    N("UIStroke", { Color = C.Border, Thickness = 1,
        ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = kb })

    local listening, conn = false, nil
    kb.MouseButton1Click:Connect(function()
        if listening then return end
        listening = true
        kb.Text = "listening..."
        Tw(kb, T0, { TextColor3 = C.Accent, BackgroundColor3 = C.AccentDim })
        conn = UserInputService.InputBegan:Connect(function(inp)
            if inp.UserInputType == Enum.UserInputType.Keyboard then
                listening = false
                kb.Text = "[ " .. inp.KeyCode.Name .. " ]"
                Tw(kb, T0, { TextColor3 = C.Text, BackgroundColor3 = C.SliderBg })
                conn:Disconnect()
                cb(inp.KeyCode)
            end
        end)
    end)
    hover.ZIndex = 1  -- let kb button be clickable
end

-- ── Color Row ─────────────────────────────
local COLOR_LIST = {
    { name = "Red",    col = Color3.fromRGB(255, 60,  60)  },
    { name = "Orange", col = Color3.fromRGB(255, 145, 0)   },
    { name = "Yellow", col = Color3.fromRGB(230, 215, 0)   },
    { name = "Green",  col = Color3.fromRGB(50,  200, 80)  },
    { name = "Blue",   col = Color3.fromRGB(50,  185, 255) },
    { name = "Purple", col = Color3.fromRGB(180, 90,  255) },
    { name = "White",  col = Color3.fromRGB(255, 255, 255) },
}
local _allRings = {}
local _rbBtn, _rbRing = nil, nil

local function ColorRow(parent, y, cfg, colorKey, rainbowKey)
    local row, _ = MakeRow(parent, y, 48)
    RowLabel(row, "ESP Color")

    local SW, GAP = 24, 4
    local rings   = {}
    for i, entry in ipairs(COLOR_LIST) do
        local sw = N("TextButton", {
            Text = "",
            BackgroundColor3 = entry.col,
            BorderSizePixel = 0,
            Size = UDim2.fromOffset(SW, SW),
            Position = UDim2.new(1, -(#COLOR_LIST + 1) * (SW+GAP) + (i-1)*(SW+GAP) - 6, 0.5, -SW/2),
            ZIndex = 5, Parent = row,
        })
        Corner(sw, 5)
        local ring = N("UIStroke", {
            Color = C.White, Thickness = 2,
            ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
            Enabled = (i == 1), Parent = sw,
        })
        rings[i] = ring
        table.insert(_allRings, ring)
        sw.MouseButton1Click:Connect(function()
            for _, r in ipairs(_allRings) do r.Enabled = false end
            ring.Enabled       = true
            cfg[rainbowKey]    = false
            cfg[colorKey]      = entry.col
        end)
    end

    -- Rainbow pill
    local rx = (#COLOR_LIST) * (SW+GAP)
    local rb  = N("TextButton", {
        Text = "R",
        Font = Enum.Font.GothamBold, TextSize = 10,
        TextColor3 = C.White,
        BackgroundColor3 = Color3.fromRGB(28, 28, 46),
        BorderSizePixel = 0,
        Size = UDim2.fromOffset(SW, SW),
        Position = UDim2.new(1, -SW - 10, 0.5, -SW/2),
        ZIndex = 5, Parent = row,
    })
    Corner(rb, 5)
    _rbBtn = rb
    _rbRing = N("UIStroke", {
        Color = C.White, Thickness = 2,
        ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
        Enabled = false, Parent = rb,
    })
    table.insert(_allRings, _rbRing)
    rb.MouseButton1Click:Connect(function()
        for _, r in ipairs(_allRings) do r.Enabled = false end
        _rbRing.Enabled = true
        cfg[rainbowKey] = true
    end)
end

RunService.RenderStepped:Connect(function()
    if _rbBtn and ESPCfg.Rainbow then
        _rbBtn.BackgroundColor3 = Color3.fromHSV(RainbowHue, 0.85, 0.95)
    end
end)

-- ── Sky dropdown-style selector ───────────
local function SkyRow(parent, y, cfg)
    local skyNames = {}
    for _, p in ipairs(SKY_PRESETS) do table.insert(skyNames, p.name) end
    Dropdown(parent, y, "Sky Preset", skyNames, "Default", function(v)
        for _, p in ipairs(SKY_PRESETS) do
            if p.name == v then
                cfg.Color = p.color
                if SkyCfg.Enabled then SkyCC.TintColor = p.color end
                break
            end
        end
    end)
end

-- ══════════════════════════════════════════
--  PAGE FACTORY
-- ══════════════════════════════════════════
local function MakePage(canvasH, visible)
    return N("ScrollingFrame", {
        Size = UDim2.new(1, 0, 1, 0),
        CanvasSize = UDim2.new(0, 0, 0, canvasH),
        BackgroundColor3 = C.Win,
        BorderSizePixel = 0,
        ScrollBarThickness = 3,
        ScrollBarImageColor3 = C.Border,
        ZIndex = 2, Visible = visible or false,
        Parent = ContentArea,
    })
end

-- ══════════════════════════════════════════
--  BUILD: ESP PAGE
-- ══════════════════════════════════════════
local PageESP = MakePage(300, true)
Section(PageESP, 0, "ESP Settings")
Toggle(PageESP, 36, "Box ESP", false, function(v)
    ESPCfg.Enabled = v
    if not v then
        for _, b in pairs(Boxes)  do b.Visible = false end
        for _, l in pairs(Traces) do l.Visible = false end
    end
end)
Divider(PageESP, 82)
Toggle(PageESP, 82, "Traces", false, function(v)
    ESPCfg.Traces = v
    if not v then for _, l in pairs(Traces) do l.Visible = false end end
end)
Divider(PageESP, 128)
Section(PageESP, 128, "Appearance")
ColorRow(PageESP, 164, ESPCfg, "Color", "Rainbow")

-- ══════════════════════════════════════════
--  BUILD: AIMBOT PAGE
-- ══════════════════════════════════════════
local PageAim = MakePage(560)
Section(PageAim, 0, "Aimbot")
Toggle(PageAim, 36, "Enable Aimbot", false, function(v) AimCfg.Enabled = v end)
Section(PageAim, 82, "Settings")
Slider(PageAim,   118, "FOV Radius",    10,  360,  120, "px",  1,  function(v) AimCfg.FOV = v end)
Slider(PageAim,   164, "Smoothness",     1,   20,    8, "x",   1,  function(v) AimCfg.Smoothness = v end)
Slider(PageAim,   210, "Max Distance",  50, 5000, 2000, "st", 50,  function(v) AimCfg.MaxDistance = v end)
Section(PageAim, 256, "Target")
Dropdown(PageAim, 292, "Bone", {"Head", "Chest", "Root"}, "Head", function(v)
    local m = { Head="Head", Chest="UpperTorso", Root="HumanoidRootPart" }
    AimCfg.TargetPart = m[v] or "Head"
end)
Section(PageAim, 376, "Filters")
Toggle(PageAim, 412, "Team Check",       true,  function(v) AimCfg.TeamCheck       = v end)
Toggle(PageAim, 458, "Wall Check",       true,  function(v) AimCfg.WallCheck        = v end)
Toggle(PageAim, 504, "Velocity Predict", false, function(v) AimCfg.PredictVelocity  = v end)
Section(PageAim, 550, "Keybind")
-- note: hold to aim
KeyBind(PageAim, 586, "Hold Key", AimCfg.HoldKey, function(k) AimCfg.HoldKey = k end)

-- ══════════════════════════════════════════
--  BUILD: TRIGGERBOT PAGE
-- ══════════════════════════════════════════
local PageTrigger = MakePage(300)
Section(PageTrigger, 0, "Triggerbot")
Toggle(PageTrigger, 36, "Enable Triggerbot", false, function(v) TriggerCfg.Enabled = v end)
Section(PageTrigger, 82, "Settings")
Slider(PageTrigger, 118, "Trigger FOV",   2,  80,  18, "px",   1, function(v) TriggerCfg.FOV   = v end)
Slider(PageTrigger, 164, "Fire Delay",    0, 500,  50, "ms",  10, function(v) TriggerCfg.Delay  = v/1000 end)
Section(PageTrigger, 210, "Filters")
Toggle(PageTrigger, 246, "Wall Check",    true,  function(v) TriggerCfg.WallCheck = v end)
Toggle(PageTrigger, 292, "Require Key Hold", false, function(v) TriggerCfg.UseKey = v end)

-- ══════════════════════════════════════════
--  BUILD: MOVEMENT PAGE
-- ══════════════════════════════════════════
local PageMov = MakePage(140)
Section(PageMov, 0, "Movement")
Toggle(PageMov, 36, "Auto BHop", false, function(v) MoveCfg.BHop = v end)
Section(PageMov, 82, "Keybind")
KeyBind(PageMov, 118, "BHop Key", MoveCfg.BHopKey, function(k) MoveCfg.BHopKey = k end)

-- ══════════════════════════════════════════
--  BUILD: VISUALS PAGE
-- ══════════════════════════════════════════
local PageVis = MakePage(340)
Section(PageVis, 0, "Lighting")
Toggle(PageVis, 36, "Sky Color Tint", false, function(v)
    SkyCfg.Enabled = v
    SkyCC.TintColor = v and SkyCfg.Color or Color3.new(1,1,1)
end)
SkyRow(PageVis, 82, SkyCfg)
Section(PageVis, 172, "Performance")
Toggle(PageVis, 208, "FPS Boost", false, function(v)
    VisCfg.FPSBoost = v
    if v and VisCfg.RainbowMap then VisCfg.RainbowMap = false; SetupRainbowMap(false) end
    ApplyFPSBoost(v)
end)
Section(PageVis, 254, "Cosmetic")
Toggle(PageVis, 290, "Rainbow Map", false, function(v)
    VisCfg.RainbowMap = v
    if v and VisCfg.FPSBoost then VisCfg.FPSBoost = false; ApplyFPSBoost(false) end
    SetupRainbowMap(v)
end)

-- ══════════════════════════════════════════
--  BUILD: MISC PAGE
-- ══════════════════════════════════════════
local PageMisc = MakePage(300)
Section(PageMisc, 0, "Weapon")
Toggle(PageMisc, 36, "No Recoil", false, function(v) MiscCfg.NoRecoil = v end)
Slider(PageMisc, 82, "Recoil Comp", 1, 6, 2, "x", 1, function(v) MiscCfg.RecoilStr = v end)
Section(PageMisc, 128, "Game")
Toggle(PageMisc, 164, "Anti-Flashbang", false, function(v) MiscCfg.AntiFlash     = v end)
Toggle(PageMisc, 210, "Debris Cleaner", false, function(v) MiscCfg.DebrisCleaner = v end)

-- ══════════════════════════════════════════
--  HORIZONTAL TAB BUTTONS
-- ══════════════════════════════════════════
local TABS = {
    { label = "ESP",     page = PageESP     },
    { label = "Aimbot",  page = PageAim     },
    { label = "Trigger", page = PageTrigger },
    { label = "Move",    page = PageMov     },
    { label = "Visuals", page = PageVis     },
    { label = "Misc",    page = PageMisc    },
}

local AllPages = {}
local TabBtns  = {}
local activeT  = 1

-- Layout: equal-width pills with 8px padding
local TAB_PAD  = 8
local TAB_BTN_W = math.floor((WW - (TAB_PAD * (#TABS + 1))) / #TABS)
local TAB_BTN_H = 28

for i, tab in ipairs(TABS) do
    table.insert(AllPages, tab.page)
    local xp = TAB_PAD + (i-1) * (TAB_BTN_W + TAB_PAD)
    local btn = N("TextButton", {
        Text = tab.label,
        Font = Enum.Font.GothamSemibold, TextSize = 12,
        TextColor3 = i == 1 and C.Text or C.TextMute,
        BackgroundColor3 = i == 1 and C.TabActive or C.TabBar,
        BorderSizePixel = 0,
        Size = UDim2.fromOffset(TAB_BTN_W, TAB_BTN_H),
        Position = UDim2.fromOffset(xp, (TAB_H - TAB_BTN_H) / 2),
        ZIndex = 7, Parent = TabBar,
    })
    Corner(btn, 16)  -- pill shape
    TabBtns[i] = btn

    btn.MouseButton1Click:Connect(function()
        if i == activeT then return end
        -- deactivate old
        Tw(TabBtns[activeT], T1, {
            BackgroundColor3 = C.TabBar,
            TextColor3       = C.TextMute,
        })
        AllPages[activeT].Visible = false
        -- activate new
        activeT = i
        Tw(btn, T1, {
            BackgroundColor3 = C.TabActive,
            TextColor3       = C.Text,
        })
        AllPages[i].Visible = true
    end)
end

-- ── Insert key to toggle UI ───────────────
UserInputService.InputBegan:Connect(function(inp, gpe)
    if gpe then return end
    if inp.KeyCode == Enum.KeyCode.Insert then Win.Visible = not Win.Visible end
end)

getgenv().SkebobHub = { Aim = AimCfg, ESP = ESPCfg, Misc = MiscCfg, Move = MoveCfg }
print("Skebob Hub v5 loaded")
