-- ANTI-SKID UTILITY HOOK RECYCLING LAYER
-- ==========================================================================
local oldUi = game.CoreGui:FindFirstChild("ZentryxPremiumUI") or game.CoreGui:FindFirstChild("VoxelHubPremiumUI") or game.CoreGui:FindFirstChild("ArchangelOverlaySystem")
if oldUi then oldUi:Destroy() end

local activeConns = {}
if getgenv() and getgenv().VoxelHubConns then
    for _, c in ipairs(getgenv().VoxelHubConns) do
        if c then pcall(function() c:Disconnect() end) end
    end
end
getgenv().VoxelHubConns = activeConns

local function safeConnect(signal, func)
    if not signal then return nil end
    local conn = signal:Connect(func)
    table.insert(activeConns, conn)
    return conn
end

-- ==========================================================================
-- 1. CONFIGURATION & RICH MODERN DESIGN TOKENS
-- ==========================================================================
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local CoreGui = game:GetService("CoreGui")
local TweenService = game:GetService("TweenService")

local LocalPlayer = Players.LocalPlayer

local Config = {
    MaxAttackDistance = 85,
    BurstStrikesPerFrame = 15,
    ScannerPulseInterval = 0.3,
    TurboHealthThreshold = 0.80,
    OverdriveMulti = 8,
    SlotBlacklist = {false, false, false, false, false, false, false, false, false}
}

-- Rich & Attractive Modern Palette (Glassmorphism inspired with deep subtle glows)
local THEME = {
    BgMain = Color3.fromRGB(8, 8, 10),              -- Deep Void Obsidian
    BgSurface = Color3.fromRGB(18, 18, 22),         -- Frosted Glass Block
    BorderNoir = Color3.fromRGB(55, 55, 65),        -- Polished Titanium Edge
    AccentGlow = Color3.fromRGB(150, 150, 160),     -- Metallic Slate Highlight
    AccentOff = Color3.fromRGB(24, 24, 28),         -- Dark Onyx Base
    AccentOn = Color3.fromRGB(255, 255, 255),       -- Stark Crisp White Active
    TextPrimary = Color3.fromRGB(255, 255, 255),
    TextSecondary = Color3.fromRGB(150, 150, 155),
    TextMuted = Color3.fromRGB(100, 100, 105),       -- For functionality description labels
    FontDisplay = Font.fromEnum(Enum.Font.RobotoMono),
    RadiusPanel = UDim.new(0, 10),
    RadiusComponent = UDim.new(0, 5),
    TransitionSpeed = 0.25
}

local toggles = {
    aura = false, 
    autoEat = false, 
    infJump = false, 
    noFall = false, 
    speed = false, 
    god = true
}

local customMods = {
    oneShot = false,        
    walkSpeedValue = 75,    
    jumpPowerValue = 50     
}

local CombatAttackRemote = nil
local FoodConsumeRemote = nil
local cachedPlayersList = Players:GetPlayers()
local cachedEntityModels = {}
local originalWalkSpeed = 16
local activeTarget = nil
local isMinimized = false

-- Modern Visual Target ESP Structure
local targetEspTag = Instance.new("BillboardGui")
targetEspTag.Name = "ZentryxTargetESP"
targetEspTag.Size = UDim2.new(0, 120, 0, 30)
targetEspTag.AlwaysOnTop = true
targetEspTag.ExtentsOffset = Vector3.new(0, 3, 0)
targetEspTag.ResetOnSpawn = false

local targetEspLabel = Instance.new("TextLabel")
targetEspLabel.Size = UDim2.new(1, 0, 1, 0)
targetEspLabel.BackgroundTransparency = 1
targetEspLabel.Text = "TARGET LOCKED"
targetEspLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
targetEspLabel.Font = Enum.Font.RobotoMono
targetEspLabel.TextSize = 11
targetEspLabel.Parent = targetEspTag

-- ==========================================================================
-- 2. EXPLOITATION SUB-SYSTEM LOOPS
-- ==========================================================================
local function enableGodMode()
    local function nullify(name)
        local r = ReplicatedStorage:FindFirstChild(name, true)
        if r and (r:IsA("RemoteEvent") or r:IsA("RemoteFunction")) then
            local dummy = Instance.new("RemoteEvent")
            dummy.Name = name
            dummy.Parent = r.Parent
            r:Destroy()
        end
    end
    nullify("FallDamage")
    nullify("DrownDamage")
    nullify("EnteredLava")
end

local function setupGodModeLoop()
    safeConnect(RunService.Heartbeat, function()
        if not toggles.god then return end
        local char = LocalPlayer.Character
        if char then
            local hum = char:FindFirstChildOfClass("Humanoid")
            if hum then
                if hum.MaxHealth ~= 100 then hum.MaxHealth = 100 end
                if hum.Health < 100 then hum.Health = 100 end
            end
        end
    end)
end

local function mapGameNetwork()
    for _, obj in ipairs(ReplicatedStorage:GetDescendants()) do
        if obj:IsA("RemoteEvent") or obj:IsA("RemoteFunction") then
            local n = obj.Name:lower()
            if n:find("attack") or n:find("hit") or n:find("damage") then
                CombatAttackRemote = obj
            elseif n:find("eat") or n:find("consume") or n:find("useitem") or n:find("food") then
                FoodConsumeRemote = obj
            end
        end
    end
end

-- ==========================================================================
-- 3. TARGET ACQUISITION PIPELINE
-- ==========================================================================
local function compileSurroundingObjects()
    local mobs = {}
    for _, obj in ipairs(workspace:GetChildren()) do
        if obj:IsA("Model") and obj ~= LocalPlayer.Character and not Players:GetPlayerFromCharacter(obj) then
            local hum = obj:FindFirstChildOfClass("Humanoid")
            local root = obj:FindFirstChild("HumanoidRootPart") or obj:FindFirstChild("UpperTorso") or obj:FindFirstChild("Head") or obj:FindFirstChild("Torso")
            if hum and root and hum.Health > 0 then
                table.insert(mobs, obj)
            end
        end
    end
    cachedEntityModels = mobs
    cachedPlayersList = Players:GetPlayers()
end

task.spawn(function()
    while true do
        pcall(compileSurroundingObjects)
        task.wait(Config.ScannerPulseInterval)
    end
end)

local function pinpointNearestTarget(origin)
    local best, bestDist = nil, Config.MaxAttackDistance
    local myPos = origin

    for _, plr in ipairs(cachedPlayersList) do
        if plr ~= LocalPlayer and plr.Character then
            local hrp = plr.Character:FindFirstChild("HumanoidRootPart") or plr.Character:FindFirstChild("UpperTorso")
            local hum = plr.Character:FindFirstChildOfClass("Humanoid")
            if hrp and hum and hum.Health > 0 then
                local dist = (hrp.Position - myPos).Magnitude
                if dist < bestDist then bestDist, best = dist, plr.Character end
            end
        end
    end

    for _, mob in ipairs(cachedEntityModels) do
        if mob and mob.Parent then
            local hrp = mob:FindFirstChild("HumanoidRootPart") or mob:FindFirstChild("UpperTorso") or mob:FindFirstChild("Head") or mob:FindFirstChild("Torso")
            local hum = mob:FindFirstChildOfClass("Humanoid")
            if hrp and hum and hum.Health > 0 then
                local dist = (hrp.Position - myPos).Magnitude
                if dist < bestDist then bestDist, best = dist, mob end
            end
        end
    end
    return best
end

-- ==========================================================================
-- 4. HARDENED INTERNALS TRANSMISSION CORE
-- ==========================================================================
safeConnect(RunService.RenderStepped, function()
    if not toggles.aura then 
        if targetEspTag.Parent then targetEspTag.Parent = nil end
        activeTarget = nil
        return 
    end
    
    local char = LocalPlayer.Character
    local root = char and (char:FindFirstChild("HumanoidRootPart") or char:FindFirstChild("UpperTorso"))
    if not root then 
        if targetEspTag.Parent then targetEspTag.Parent = nil end
        activeTarget = nil
        return 
    end
    
    local target = pinpointNearestTarget(root.Position)
    activeTarget = target
    
    if target and target:FindFirstChild("Head") then
        targetEspTag.Parent = target.Head
    else
        targetEspTag.Parent = nil
    end
    
    if not target then return end

    if CombatAttackRemote then
        local loops = customMods.oneShot and 150 or Config.BurstStrikesPerFrame
        for _ = 1, loops do
            pcall(function()
                if CombatAttackRemote:IsA("RemoteFunction") then
                    CombatAttackRemote:InvokeServer(target, 1)
                else
                    CombatAttackRemote:FireServer(target, 1)
                end
            end)
        end
    end
end)

for slot = 1, 9 do
    if not Config.SlotBlacklist[slot] then
        task.spawn(function()
            local slotStr = tostring(slot)
            while true do
                if toggles.autoEat and FoodConsumeRemote then
                    local hum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
                    if hum and hum.Health < (hum.MaxHealth * Config.TurboHealthThreshold) then
                        for _ = 1, Config.OverdriveMulti do
                            pcall(function()
                                if FoodConsumeRemote:IsA("RemoteFunction") then
                                    FoodConsumeRemote:InvokeServer(slotStr)
                                else
                                    FoodConsumeRemote:FireServer(slotStr)
                                end
                            end)
                        end
                        task.wait(0.03)
                    else
                        task.wait(0.08)
                    end
                else
                    task.wait(0.25)
                end
            end
        end)
    end
end

safeConnect(UserInputService.JumpRequest, function()
    if not toggles.infJump then return end
    local char = LocalPlayer.Character
    if not char then return end
    
    local hum = char:FindFirstChildOfClass("Humanoid")
    if hum then
        hum:ChangeState(Enum.HumanoidStateType.Jumping)
        local rootPart = char:FindFirstChild("HumanoidRootPart") or char:FindFirstChild("UpperTorso")
        if rootPart and customMods.jumpPowerValue ~= 50 then
            rootPart.AssemblyLinearVelocity = Vector3.new(rootPart.AssemblyLinearVelocity.X, customMods.jumpPowerValue, rootPart.AssemblyLinearVelocity.Z)
        end
    end
end)

safeConnect(RunService.PostSimulation, function()
    if not toggles.noFall then return end
    local char = LocalPlayer.Character
    local hrp = char and (char:FindFirstChild("HumanoidRootPart") or char:FindFirstChild("UpperTorso"))
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if hrp and hum and hum:GetState() == Enum.HumanoidStateType.Freefall then
        local vel = hrp.AssemblyLinearVelocity
        if vel.Y < -5 then
            hrp.AssemblyLinearVelocity = Vector3.new(vel.X, -2, vel.Z)
        end
    end
end)

safeConnect(RunService.Heartbeat, function()
    if toggles.speed then
        local char = LocalPlayer.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if hum and hum.WalkSpeed ~= customMods.walkSpeedValue then
            hum.WalkSpeed = customMods.walkSpeedValue
        end
    end
end)

-- ==========================================================================
-- 5. ATTRACTIVE, RICH & COMPACT ZENTRYX 0.1 HUD WINDOW
-- ==========================================================================
local function deployInterfacePanel()
    local PremiumUI = Instance.new("ScreenGui")
    PremiumUI.Name = "ZentryxPremiumUI"
    PremiumUI.ResetOnSpawn = false
    PremiumUI.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    PremiumUI.DisplayOrder = 9999
    
    local success, targetCore = pcall(function() return CoreGui end)
    if not success or not targetCore then
        targetCore = LocalPlayer:WaitForChild("PlayerGui")
    end
    PremiumUI.Parent = targetCore
    
    -- Premium Balanced Compact Aspect Profile
    local MainPanel = Instance.new("Frame")
    MainPanel.Name = "MainPanel"
    MainPanel.Size = UDim2.new(0, 320, 0, 430)
    MainPanel.Position = UDim2.new(0.5, -160, 0.5, -215)
    MainPanel.BackgroundColor3 = THEME.BgMain
    MainPanel.BorderSizePixel = 0
    MainPanel.Active = true
    MainPanel.Parent = PremiumUI
    
    local PanelCorner = Instance.new("UICorner")
    PanelCorner.CornerRadius = THEME.RadiusPanel
    PanelCorner.Parent = MainPanel
    
    -- Clean Modern Border Glow Stroke
    local PanelStroke = Instance.new("UIStroke")
    PanelStroke.Color = THEME.BorderNoir
    PanelStroke.Thickness = 1.5
    PanelStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    PanelStroke.Parent = MainPanel
    
    -- Modern Title Header Block
    local TitleBar = Instance.new("Frame")
    TitleBar.Name = "TitleBar"
    TitleBar.Size = UDim2.new(1, 0, 0, 42)
    TitleBar.BackgroundColor3 = THEME.BgMain
    TitleBar.BorderSizePixel = 0
    TitleBar.Parent = MainPanel
    
    local TitleBarStroke = Instance.new("UIStroke")
    TitleBarStroke.Color = THEME.BorderNoir
    TitleBarStroke.Thickness = 1
    TitleBarStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    TitleBarStroke.Parent = TitleBar
    
    local TitleBarPadding = Instance.new("UIPadding")
    TitleBarPadding.PaddingLeft = UDim.new(0, 14)
    TitleBarPadding.PaddingRight = UDim.new(0, 14)
    TitleBarPadding.Parent = TitleBar
    
    local AppName = Instance.new("TextLabel")
    AppName.Name = "AppName"
    AppName.Size = UDim2.new(0, 200, 1, 0)
    AppName.BackgroundTransparency = 1
    AppName.Text = "ZENTRYX // 0.1"
    AppName.TextColor3 = THEME.TextPrimary
    AppName.TextSize = 11
    AppName.TextXAlignment = Enum.TextXAlignment.Left
    AppName.FontFace = THEME.FontDisplay
    AppName.Parent = TitleBar
    
    local ControlsGroup = Instance.new("Frame")
    ControlsGroup.Name = "ControlsGroup"
    ControlsGroup.Size = UDim2.new(0, 50, 1, 0)
    ControlsGroup.Position = UDim2.new(1, -50, 0, 0)
    ControlsGroup.BackgroundTransparency = 1
    ControlsGroup.Parent = TitleBar
    
    local ControlsLayout = Instance.new("UIListLayout")
    ControlsLayout.FillDirection = Enum.FillDirection.Horizontal
    ControlsLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
    ControlsLayout.VerticalAlignment = Enum.VerticalAlignment.Center
    ControlsLayout.Padding = UDim.new(0, 12)
    ControlsLayout.Parent = ControlsGroup
    
    local MinimizeBtn = Instance.new("TextButton")
    MinimizeBtn.Name = "MinimizeButton"
    MinimizeBtn.Size = UDim2.new(0, 18, 0, 18)
    MinimizeBtn.BackgroundTransparency = 1
    MinimizeBtn.Text = "-"
    MinimizeBtn.TextColor3 = THEME.TextSecondary
    MinimizeBtn.TextSize = 14
    MinimizeBtn.FontFace = THEME.FontDisplay
    MinimizeBtn.Parent = ControlsGroup
    
    local CloseBtn = Instance.new("TextButton")
    CloseBtn.Name = "CloseButton"
    CloseBtn.Size = UDim2.new(0, 18, 0, 18)
    CloseBtn.BackgroundTransparency = 1
    CloseBtn.Text = "X"
    CloseBtn.TextColor3 = THEME.TextSecondary
    CloseBtn.TextSize = 11
    CloseBtn.FontFace = THEME.FontDisplay
    CloseBtn.Parent = ControlsGroup
    
    -- Clean Inner Feature View List Layout
    local ListSection = Instance.new("ScrollingFrame")
    ListSection.Name = "ListSection"
    ListSection.Size = UDim2.new(1, 0, 1, -42)
    ListSection.Position = UDim2.new(0, 0, 0, 42)
    ListSection.BackgroundTransparency = 1
    ListSection.BorderSizePixel = 0
    ListSection.ScrollBarThickness = 2
    ListSection.ScrollBarImageColor3 = THEME.BorderNoir
    ListSection.Parent = MainPanel
    
    local ListPadding = Instance.new("UIPadding")
    ListPadding.PaddingTop = UDim.new(0, 14)
    ListPadding.PaddingBottom = UDim.new(0, 14)
    ListPadding.PaddingLeft = UDim.new(0, 14)
    ListPadding.PaddingRight = UDim.new(0, 14)
    ListPadding.Parent = ListSection
    
    local ListLayout = Instance.new("UIListLayout")
    ListLayout.FillDirection = Enum.FillDirection.Vertical
    ListLayout.SortOrder = Enum.SortOrder.LayoutOrder
    ListLayout.Padding = UDim.new(0, 10)
    ListLayout.Parent = ListSection
    
    -- Drag functionality
    local dragging = false
    local dragInput, dragStart, startPos
    
    TitleBar.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            dragStart = input.Position
            startPos = MainPanel.Position
        end
    end)
    
    TitleBar.InputChanged:Connect(function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
            local delta = input.Position - dragStart
            MainPanel.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
        end
    end)
    
    TitleBar.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = false
        end
    end)
    
    -- Minimize functionality
    MinimizeBtn.MouseButton1Click:Connect(function()
        isMinimized = not isMinimized
        if isMinimized then
            ListSection.Visible = false
            MainPanel.Size = UDim2.new(0, 320, 0, 42)
            MinimizeBtn.Text = "+"
        else
            ListSection.Visible = true
            MainPanel.Size = UDim2.new(0, 320, 0, 430)
            MinimizeBtn.Text = "-"
        end
    end)
    
    -- Close functionality
    CloseBtn.MouseButton1Click:Connect(function()
        PremiumUI:Destroy()
        for _, conn in ipairs(activeConns) do
            pcall(function() conn:Disconnect() end)
        end
    end)
    
    -- Modern Rich Interface Dynamic Module Block Card Builder
    local function createFeatureCard(displayName, explanation, toggleKey, buildCustomModsFunction)
        local container = Instance.new("Frame")
        container.Name = toggleKey .. "Card"
        container.Size = UDim2.new(1, 0, 0, 42)
        container.BackgroundColor3 = THEME.BgSurface
        container.BorderSizePixel = 0
        container.ClipsDescendants = true
        container.Parent = ListSection
        
        local cardCorner = Instance.new("UICorner")
        cardCorner.CornerRadius = THEME.RadiusComponent
        cardCorner.Parent = container
        
        local cardStroke = Instance.new("UIStroke")
        cardStroke.Color = THEME.BorderNoir
        cardStroke.Thickness = 1
        cardStroke.Parent = container
        
        local triggerButton = Instance.new("TextButton")
        triggerButton.Name = "Trigger"
        triggerButton.Size = UDim2.new(1, 0, 0, 42)
        triggerButton.BackgroundColor3 = toggles[toggleKey] and THEME.AccentOn or THEME.AccentOff
        triggerButton.Text = displayName .. " // " .. (toggles[toggleKey] and "ENABLED" or "MUTED")
        triggerButton.TextColor3 = toggles[toggleKey] and Color3.fromRGB(0, 0, 0) or THEME.TextSecondary
        triggerButton.FontFace = THEME.FontDisplay
        triggerButton.TextSize = 10
        triggerButton.AutoButtonColor = false
        triggerButton.BorderSizePixel = 0
        triggerButton.Parent = container
        
        local triggerCorner = Instance.new("UICorner")
        triggerCorner.CornerRadius = THEME.RadiusComponent
        triggerCorner.Parent = triggerButton
        
        -- Setup Frosted Inner Modifier Drawer Space With Detailed Purpose Explanations
        local innerDrawer = Instance.new("Frame")
        innerDrawer.Name = "ModDrawer"
        innerDrawer.Size = UDim2.new(1, 0, 0, 50)
        innerDrawer.Position = UDim2.new(0, 0, 0, 42)
        innerDrawer.BackgroundTransparency = 1
        innerDrawer.Parent = contain
