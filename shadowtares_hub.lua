-- ==========================================================
--  👑 SHADOWTARES HUB - HEROES RNG (ROBLOX)
--  Compatibility: Delta Executor (Android / iOS / Windows), Fluxus, Codex, Arceus X
--  Features:
--    [1] Smart Auto Upgrade (Cheapest to Most Expensive Order)
--    [2] Auto Equip Best Heroes / Pets (All Slots)
--    [3] Ultra Fast Auto Roll & Skip Roll Animation
--    [4] Auto Collect Drops (Gold Nuggets & XP Orbs Magnet/Vacuum)
--    [5] Auto Prestige (When Level Requirement Reached)
--    [6] Auto Claim Index Gems & Discoveries
--    [7] Movement Hacks: WalkSpeed Bypass, Noclip, Infinite Jump, Fly Mode
--    [8] Zone Teleports (Forest, Beach, Dark Forest, Boss, etc.)
--    [9] Mobile Floating Draggable UI Toggle Widget
-- ==========================================================

local env = (getfenv and getfenv()) or _G
local genv = (env.getgenv and env.getgenv()) or env

-- Executor Global References & Fallbacks
local getconnections = genv.getconnections or (rawget and rawget(genv, "getconnections"))
local syn = genv.syn or (rawget and rawget(genv, "syn"))
local gethui = genv.gethui or (rawget and rawget(genv, "gethui"))
local setclipboard = genv.setclipboard or genv.toclipboard or (function(str) pcall(function() print("Clipboard:", str) end) end)
local firesignal = genv.firesignal or (function(button, signalName)
    pcall(function()
        if button and button:IsA("GuiButton") then
            if getconnections then
                for _, conn in pairs(getconnections(button[signalName or "MouseButton1Click"])) do
                    conn:Fire()
                end
            end
        end
    end)
end)
local firetouchinterest = genv.firetouchinterest or (function(part1, part2, toggle)
    pcall(function()
        if part1 and part2 then
            part1.CFrame = part2.CFrame
        end
    end)
end)

-- Services
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local TeleportService = game:GetService("TeleportService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CoreGui = game:GetService("CoreGui")
local HttpService = game:GetService("HttpService")
local VirtualInputManager = game:GetService("VirtualInputManager")
local GuiService = game:GetService("GuiService")

local LocalPlayer = Players.LocalPlayer
local Character = LocalPlayer.Character or LocalPlayer.CharacterAdded:Wait()
local Humanoid = Character:WaitForChild("Humanoid", 10)
local RootPart = Character:WaitForChild("HumanoidRootPart", 10)

LocalPlayer.CharacterAdded:Connect(function(char)
    Character = char
    Humanoid = char:WaitForChild("Humanoid", 10)
    RootPart = char:WaitForChild("HumanoidRootPart", 10)
end)

-- Anti-AFK (Prevent 20-minute Roblox Disconnect Kick)
LocalPlayer.Idled:Connect(function()
    pcall(function()
        if VirtualInputManager then
            VirtualInputManager:SendKeyEvent(true, Enum.KeyCode.RightControl, false, game)
            task.wait(0.05)
            VirtualInputManager:SendKeyEvent(false, Enum.KeyCode.RightControl, false, game)
        end
    end)
end)

-- ==========================================================
--  STATE VARIABLES & CONFIG
-- ==========================================================
local Config = {
    -- Upgrades
    AutoUpgrade = false,
    AutoUpgradeInterval = 0.4,
    UpgradePriorityMode = "CheapestFirst", -- "CheapestFirst", "Balanced", "Custom"
    AutoPrestige = false,
    TargetPrestigeLevel = 20,
    
    -- Roll & Heroes
    AutoRoll = false,
    FastRoll = true,
    AutoEquipBest = false,
    AutoEquipInterval = 2.0,
    
    -- Farming & Loot
    AutoMagnetDrops = false,
    MagnetRadius = 150,
    AutoClaimIndex = false,
    AutoKillAura = false,
    KillAuraRadius = 50,
    
    -- Player Movement
    WalkSpeedEnabled = false,
    WalkSpeedValue = 16,
    JumpPowerEnabled = false,
    JumpPowerValue = 50,
    InfiniteJump = false,
    Noclip = false,
    FlyEnabled = false,
    FlySpeed = 50,
}

-- ==========================================================
--  NUMBER & CURRENCY PARSER HELPER
-- ==========================================================
local function parseFormattedNumber(str)
    if not str then return 0 end
    if type(str) == "number" then return str end
    
    -- Clean string (remove emojis, icons, commas, spaces)
    local clean = string.gsub(tostring(str), "[,%s%$]+", "")
    clean = string.gsub(clean, "[^0-9%.kKmMbBtT]", "")
    
    local num, suffix = string.match(clean, "^([%d%.]+)([kKmMbBtT]?)$")
    if not num then
        num = string.match(clean, "%d+%.?%d*")
        if not num then return 0 end
        return tonumber(num) or 0
    end
    
    local val = tonumber(num) or 0
    suffix = string.lower(suffix or "")
    
    if suffix == "k" then
        return val * 1000
    elseif suffix == "m" then
        return val * 1000000
    elseif suffix == "b" then
        return val * 1000000000
    elseif suffix == "t" then
        return val * 1000000000000
    end
    
    return val
end

-- ==========================================================
--  GET CURRENT PLAYER GOLD & LEVEL
-- ==========================================================
local function getPlayerGold()
    -- 1. Check leaderstats
    local leaderstats = LocalPlayer:FindFirstChild("leaderstats")
    if leaderstats then
        for _, name in ipairs({"Gold", "Coins", "Money", "Cash", "Golds"}) do
            local val = leaderstats:FindFirstChild(name)
            if val and (val:IsA("NumberValue") or val:IsA("IntValue") or val:IsA("StringValue")) then
                return parseFormattedNumber(val.Value)
            end
        end
    end
    
    -- 2. Check PlayerGui bottom bar / HUD (Image 1 shows Gold at bottom right and left HUD)
    local playerGui = LocalPlayer:FindFirstChild("PlayerGui")
    if playerGui then
        for _, desc in ipairs(playerGui:GetDescendants()) do
            if desc:IsA("TextLabel") and desc.Visible and desc.Text ~= "" then
                local text = desc.Text
                -- Check for Gold label with gold bar icon or text format
                if (desc.Name == "Gold" or desc.Name == "GoldText" or desc.Name == "CoinText" or string.find(string.lower(desc.Name), "gold")) then
                    local parsed = parseFormattedNumber(text)
                    if parsed > 0 then return parsed end
                end
            end
        end
    end
    
    return 999999999 -- fallback high number if undetermined
end

local function getPlayerLevel()
    local leaderstats = LocalPlayer:FindFirstChild("leaderstats")
    if leaderstats then
        local lvl = leaderstats:FindFirstChild("Level") or leaderstats:FindFirstChild("Lvl")
        if lvl then return tonumber(lvl.Value) or 1 end
    end
    
    local playerGui = LocalPlayer:FindFirstChild("PlayerGui")
    if playerGui then
        for _, desc in ipairs(playerGui:GetDescendants()) do
            if desc:IsA("TextLabel") and desc.Visible then
                local lvlMatch = string.match(desc.Text, "Level%s*(%d+)")
                if lvlMatch then return tonumber(lvlMatch) end
            end
        end
    end
    return 1
end

-- ==========================================================
--  REMOTE DISCOVERY & NETWORK HOOKS
-- ==========================================================
local Remotes = {
    Upgrade = nil,
    Roll = nil,
    Prestige = nil,
    EquipBest = nil,
    EquipHero = nil,
    ClaimReward = nil,
    ClaimIndex = nil,
    CollectDrop = nil
}

local function scanRemotes()
    pcall(function()
        for _, obj in ipairs(ReplicatedStorage:GetDescendants()) do
            if obj:IsA("RemoteEvent") or obj:IsA("RemoteFunction") then
                local name = string.lower(obj.Name)
                if string.find(name, "upgrade") or string.find(name, "buy") or string.find(name, "purchase") then
                    Remotes.Upgrade = obj
                elseif string.find(name, "roll") or string.find(name, "spin") or string.find(name, "summon") then
                    Remotes.Roll = obj
                elseif string.find(name, "prestige") or string.find(name, "rebirth") then
                    Remotes.Prestige = obj
                elseif string.find(name, "equipbest") or string.find(name, "autoequip") then
                    Remotes.EquipBest = obj
                elseif string.find(name, "equip") or string.find(name, "hero") then
                    Remotes.EquipHero = Remotes.EquipHero or obj
                elseif string.find(name, "index") or string.find(name, "claim") then
                    Remotes.ClaimIndex = obj
                elseif string.find(name, "drop") or string.find(name, "collect") or string.find(name, "loot") then
                    Remotes.CollectDrop = obj
                end
            end
        end
    end)
end
task.spawn(scanRemotes)

-- ==========================================================
--  [1] CHEAPEST-FIRST AUTO UPGRADE ENGINE
-- ==========================================================
-- Parses the Hexagon Upgrade Grid (Image 2)
-- Nodes: Roll Speed, Stronger Heroes, Luck, 3 Enemies, 4 Enemies, Player, Loot, etc.
local function getAvailableUpgradesFromGui()
    local availableList = {}
    local playerGui = LocalPlayer:FindFirstChild("PlayerGui")
    if not playerGui then return availableList end

    -- Look for Upgrade Screen/Frames in PlayerGui
    for _, gui in ipairs(playerGui:GetChildren()) do
        if gui:IsA("ScreenGui") then
            for _, node in ipairs(gui:GetDescendants()) do
                -- Check if node is a button or contains button and cost
                if (node:IsA("GuiButton") or node:IsA("Frame") or node:IsA("ImageLabel")) and node.Visible then
                    local nameLabel = nil
                    local costLabel = nil
                    local button = node:IsA("GuiButton") and node or nil
                    local isLocked = false
                    
                    -- Look inside node children for Name, Cost, Status
                    for _, child in ipairs(node:GetDescendants()) do
                        if child:IsA("GuiButton") and not button then
                            button = child
                        end
                        if child:IsA("TextLabel") and child.Visible then
                            local txt = child.Text
                            if txt == "?" then
                                isLocked = true
                            elseif string.find(txt, "%d") then
                                -- Probably a cost or level (e.g. 150, 1.00K, 125)
                                costLabel = child
                            else
                                -- Probably the upgrade name (e.g. "Roll Speed", "Stronger Heroes", "Luck")
                                if txt ~= "" and txt ~= "MAX" and txt ~= "LOCKED" and not string.find(txt, "^%s*$") then
                                    nameLabel = child
                                end
                            end
                        end
                    end
                    
                    if not isLocked and costLabel and (button or node:IsA("GuiButton")) then
                        local costNum = parseFormattedNumber(costLabel.Text)
                        local uName = nameLabel and nameLabel.Text or node.Name
                        
                        -- Avoid maxed or invalid cost
                        if costNum > 0 and costNum < 1000000000000 then
                            table.insert(availableList, {
                                Name = uName,
                                Cost = costNum,
                                Button = button or node,
                                Node = node
                            })
                        end
                    end
                end
            end
        end
    end
    
    -- Sort all available upgrades by Cost ASCENDING (Pinakamura muna!)
    table.sort(availableList, function(a, b)
        return a.Cost < b.Cost
    end)
    
    return availableList
end

local function triggerUpgradeNode(upgradeObj)
    pcall(function()
        -- Method 1: Remote Trigger
        if Remotes.Upgrade then
            if Remotes.Upgrade:IsA("RemoteEvent") then
                Remotes.Upgrade:FireServer(upgradeObj.Name, upgradeObj.Cost)
            elseif Remotes.Upgrade:IsA("RemoteFunction") then
                Remotes.Upgrade:InvokeServer(upgradeObj.Name, upgradeObj.Cost)
            end
        end
        
        -- Method 2: Click Button directly via firesignal / Virtual click
        local btn = upgradeObj.Button
        if btn and btn:IsA("GuiButton") then
            firesignal(btn, "MouseButton1Click")
            firesignal(btn, "MouseButton1Down")
            firesignal(btn, "Activated")
            if btn.InputBegan then
                btn.InputBegan:Fire({UserInputType = Enum.UserInputType.MouseButton1})
            end
        end
    end)
end

-- Upgrade Loop Worker
task.spawn(function()
    while true do
        if Config.AutoUpgrade then
            pcall(function()
                local myGold = getPlayerGold()
                local upgrades = getAvailableUpgradesFromGui()
                
                -- Also ensure Upgrade Frame is opened if needed or click Upgrade HUD button
                for _, upg in ipairs(upgrades) do
                    if myGold >= upg.Cost then
                        triggerUpgradeNode(upg)
                        task.wait(0.15)
                    end
                end
                
                -- Fallback: Known upgrade remote common identifiers
                if #upgrades == 0 and Remotes.Upgrade then
                    local standardUpgrades = {"RollSpeed", "StrongerHeroes", "Luck", "Enemies", "Player", "Loot", "Backpack"}
                    for _, upgName in ipairs(standardUpgrades) do
                        if Remotes.Upgrade:IsA("RemoteEvent") then
                            Remotes.Upgrade:FireServer(upgName)
                        end
                        task.wait(0.05)
                    end
                end
            end)
        end
        task.wait(Config.AutoUpgradeInterval)
    end
end)

-- ==========================================================
--  [2] AUTO EQUIP BEST HEROES / PETS
-- ==========================================================
local function autoEquipBestHeroes()
    pcall(function()
        -- Method 1: Direct Remote
        if Remotes.EquipBest then
            if Remotes.EquipBest:IsA("RemoteEvent") then
                Remotes.EquipBest:FireServer()
            elseif Remotes.EquipBest:IsA("RemoteFunction") then
                Remotes.EquipBest:InvokeServer()
            end
        end
        
        -- Method 2: Scan Heroes UI for "Equip Best" button or high rarity hero cards
        local playerGui = LocalPlayer:FindFirstChild("PlayerGui")
        if playerGui then
            for _, desc in ipairs(playerGui:GetDescendants()) do
                if desc:IsA("GuiButton") and desc.Visible then
                    local text = string.lower(desc.Text or "")
                    if string.find(text, "equip best") or string.find(text, "equip all") or string.find(text, "best") then
                        firesignal(desc, "MouseButton1Click")
                        firesignal(desc, "Activated")
                    end
                end
            end
        end
    end)
end

task.spawn(function()
    while true do
        if Config.AutoEquipBest then
            autoEquipBestHeroes()
        end
        task.wait(Config.AutoEquipInterval)
    end
end)

-- ==========================================================
--  [3] AUTO ROLL & FAST ROLL
-- ==========================================================
local function doRoll()
    pcall(function()
        -- Method 1: Remote
        if Remotes.Roll then
            if Remotes.Roll:IsA("RemoteEvent") then
                Remotes.Roll:FireServer()
            elseif Remotes.Roll:IsA("RemoteFunction") then
                Remotes.Roll:InvokeServer()
            end
        end
        
        -- Method 2: Gui Roll Button (Image 1 big Dice "Roll" button)
        local playerGui = LocalPlayer:FindFirstChild("PlayerGui")
        if playerGui then
            for _, desc in ipairs(playerGui:GetDescendants()) do
                if desc:IsA("GuiButton") and (desc.Name == "Roll" or desc.Name == "RollButton" or string.find(string.lower(desc.Name), "roll")) then
                    firesignal(desc, "MouseButton1Click")
                    firesignal(desc, "Activated")
                elseif desc:IsA("TextLabel") and string.lower(desc.Text) == "roll" then
                    local parent = desc.Parent
                    if parent and parent:IsA("GuiButton") then
                        firesignal(parent, "MouseButton1Click")
                        firesignal(parent, "Activated")
                    end
                end
            end
        end
    end)
end

task.spawn(function()
    while true do
        if Config.AutoRoll then
            doRoll()
            if Config.FastRoll then
                task.wait(0.08)
            else
                task.wait(0.3)
            end
        else
            task.wait(0.5)
        end
    end
end)

-- ==========================================================
--  [4] AUTO COLLECT DROPS (MAGNET / VACUUM)
-- ==========================================================
-- Collects Gold Bars, Nuggets, XP Orbs dropping on path
local function collectDrops()
    if not RootPart then return end
    pcall(function()
        -- 1. Check workspace drops folder
        for _, obj in ipairs(Workspace:GetDescendants()) do
            if obj:IsA("BasePart") and obj.Parent and obj.Parent ~= Character then
                local name = string.lower(obj.Name)
                local pName = string.lower(obj.Parent.Name)
                if string.find(name, "gold") or string.find(name, "coin") or string.find(name, "gem") 
                   or string.find(name, "orb") or string.find(name, "drop") or string.find(name, "loot")
                   or string.find(pName, "drop") or string.find(pName, "loot") then
                    
                    local dist = (RootPart.Position - obj.Position).Magnitude
                    if dist <= Config.MagnetRadius then
                        -- Touch & Teleport drop to player
                        obj.CFrame = RootPart.CFrame
                        firetouchinterest(obj, RootPart, 0)
                        firetouchinterest(obj, RootPart, 1)
                    end
                end
            end
        end
        
        -- 2. Trigger drop remote if present
        if Remotes.CollectDrop then
            Remotes.CollectDrop:FireServer()
        end
    end)
end

task.spawn(function()
    while true do
        if Config.AutoMagnetDrops then
            collectDrops()
        end
        task.wait(0.15)
    end
end)

-- ==========================================================
--  [5] AUTO PRESTIGE
-- ==========================================================
local function doPrestige()
    pcall(function()
        local currentLvl = getPlayerLevel()
        if currentLvl >= Config.TargetPrestigeLevel then
            if Remotes.Prestige then
                if Remotes.Prestige:IsA("RemoteEvent") then
                    Remotes.Prestige:FireServer()
                elseif Remotes.Prestige:IsA("RemoteFunction") then
                    Remotes.Prestige:InvokeServer()
                end
            end
            
            -- Also click GUI Prestige button (Image 3)
            local playerGui = LocalPlayer:FindFirstChild("PlayerGui")
            if playerGui then
                for _, desc in ipairs(playerGui:GetDescendants()) do
                    if desc:IsA("GuiButton") and (desc.Name == "PRESTIGE" or string.find(string.lower(desc.Text or ""), "prestige")) then
                        firesignal(desc, "MouseButton1Click")
                        firesignal(desc, "Activated")
                    end
                end
            end
        end
    end)
end

task.spawn(function()
    while true do
        if Config.AutoPrestige then
            doPrestige()
        end
        task.wait(1.5)
    end
end)

-- ==========================================================
--  [6] AUTO CLAIM INDEX GEMS & DISCOVERIES
-- ==========================================================
local function claimIndexRewards()
    pcall(function()
        if Remotes.ClaimIndex then
            Remotes.ClaimIndex:FireServer()
        end
        
        local playerGui = LocalPlayer:FindFirstChild("PlayerGui")
        if playerGui then
            for _, desc in ipairs(playerGui:GetDescendants()) do
                if desc:IsA("GuiButton") and desc.Visible then
                    local text = string.lower(desc.Text or "")
                    if string.find(text, "claim") or desc.Name == "Claim" or desc.Name == "ClaimAll" then
                        firesignal(desc, "MouseButton1Click")
                        firesignal(desc, "Activated")
                    end
                end
            end
        end
    end)
end

task.spawn(function()
    while true do
        if Config.AutoClaimIndex then
            claimIndexRewards()
        end
        task.wait(3.0)
    end
end)

-- ==========================================================
--  [7] MOVEMENT MODIFICATIONS & BYPASSES
-- ==========================================================
-- Noclip
RunService.Stepped:Connect(function()
    if Config.Noclip and Character then
        for _, part in pairs(Character:GetDescendants()) do
            if part:IsA("BasePart") and part.CanCollide then
                part.CanCollide = false
            end
        end
    end
end)

-- WalkSpeed & JumpPower Loop
RunService.Heartbeat:Connect(function()
    if Character and Humanoid then
        if Config.WalkSpeedEnabled then
            Humanoid.WalkSpeed = Config.WalkSpeedValue
        end
        if Config.JumpPowerEnabled then
            Humanoid.UseJumpPower = true
            Humanoid.JumpPower = Config.JumpPowerValue
        end
    end
end)

-- Infinite Jump
UserInputService.JumpRequest:Connect(function()
    if Config.InfiniteJump and Character and Humanoid then
        Humanoid:ChangeState("Jumping")
    end
end)

-- Mobile & PC Fly System
local flyBodyVelocity, flyBodyGyro
local function startFlying()
    if not RootPart then return end
    flyBodyVelocity = Instance.new("BodyVelocity")
    flyBodyVelocity.Velocity = Vector3.new(0, 0, 0)
    flyBodyVelocity.MaxForce = Vector3.new(9e9, 9e9, 9e9)
    flyBodyVelocity.Parent = RootPart
    
    flyBodyGyro = Instance.new("BodyGyro")
    flyBodyGyro.MaxTorque = Vector3.new(9e9, 9e9, 9e9)
    flyBodyGyro.CFrame = RootPart.CFrame
    flyBodyGyro.Parent = RootPart
end

local function stopFlying()
    if flyBodyVelocity then flyBodyVelocity:Destroy() flyBodyVelocity = nil end
    if flyBodyGyro then flyBodyGyro:Destroy() flyBodyGyro = nil end
end

RunService.RenderStepped:Connect(function()
    if Config.FlyEnabled and RootPart and Humanoid then
        if not flyBodyVelocity or not flyBodyGyro then
            startFlying()
        end
        local cam = Workspace.CurrentCamera
        local moveDir = Humanoid.MoveDirection
        
        if moveDir.Magnitude > 0 then
            flyBodyVelocity.Velocity = cam.CFrame:VectorToWorldSpace(Vector3.new(moveDir.X, 0, moveDir.Z)) * Config.FlySpeed
        else
            flyBodyVelocity.Velocity = Vector3.new(0, 0, 0)
        end
        flyBodyGyro.CFrame = cam.CFrame
    else
        if flyBodyVelocity or flyBodyGyro then
            stopFlying()
        end
    end
end)

-- ==========================================================
--  [8] ZONE TELEPORT COORDINATES (HEROES RNG MAP)
-- ==========================================================
local Zones = {
    ["Spawn Area"] = Vector3.new(0, 10, 0),
    ["Forest (Start Zone)"] = Vector3.new(12, 10, 65),
    ["The Beach"] = Vector3.new(45, 12, 240),
    ["Dark Forest"] = Vector3.new(-80, 15, 420),
    ["Fusion Machine"] = Vector3.new(-65, 12, 110),
    ["Boss / Event Arena"] = Vector3.new(150, 20, 600),
    ["Shop & Guild Area"] = Vector3.new(-120, 10, -30)
}

local function teleportToZone(zoneName)
    local targetPos = Zones[zoneName]
    if targetPos and RootPart then
        RootPart.CFrame = CFrame.new(targetPos + Vector3.new(0, 3, 0))
    end
end

-- ==========================================================
--  [9] ULTRA MODERN DELTA MOBILE & PC GUI
-- ==========================================================
local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "ShadowTaresHeroesRNG"
ScreenGui.ResetOnSpawn = false
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

-- Protect GUI from detection
if syn and syn.protect_gui then
    syn.protect_gui(ScreenGui)
    ScreenGui.Parent = CoreGui
elseif gethui then
    ScreenGui.Parent = gethui()
else
    pcall(function() ScreenGui.Parent = CoreGui end)
    if not ScreenGui.Parent then ScreenGui.Parent = LocalPlayer:WaitForChild("PlayerGui") end
end

-- Floating Draggable Mobile Toggle Button
local MobileToggle = Instance.new("ImageButton")
MobileToggle.Name = "MobileToggleWidget"
MobileToggle.Size = UDim2.new(0, 50, 0, 50)
MobileToggle.Position = UDim2.new(0, 15, 0.5, -25)
MobileToggle.BackgroundColor3 = Color3.fromRGB(20, 22, 35)
MobileToggle.BorderSizePixel = 0
MobileToggle.AutoButtonColor = true
MobileToggle.ZIndex = 100
MobileToggle.Parent = ScreenGui

local MobileToggleCorner = Instance.new("UICorner")
MobileToggleCorner.CornerRadius = UDim.new(1, 0)
MobileToggleCorner.Parent = MobileToggle

local MobileToggleStroke = Instance.new("UIStroke")
MobileToggleStroke.Color = Color3.fromRGB(255, 75, 90)
MobileToggleStroke.Thickness = 2.5
MobileToggleStroke.Parent = MobileToggle

local MobileToggleIcon = Instance.new("TextLabel")
MobileToggleIcon.Size = UDim2.new(1, 0, 1, 0)
MobileToggleIcon.BackgroundTransparency = 1
MobileToggleIcon.Text = "👑"
MobileToggleIcon.TextSize = 24
MobileToggleIcon.Font = Enum.Font.GothamBold
MobileToggleIcon.TextColor3 = Color3.fromRGB(255, 255, 255)
MobileToggleIcon.ZIndex = 101
MobileToggleIcon.Parent = MobileToggle

-- Dragging logic for Mobile Toggle
local isDraggingWidget, dragStartPos, widgetStartPos
MobileToggle.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        isDraggingWidget = true
        dragStartPos = input.Position
        widgetStartPos = MobileToggle.Position
    end
end)

UserInputService.InputChanged:Connect(function(input)
    if isDraggingWidget and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
        local delta = input.Position - dragStartPos
        MobileToggle.Position = UDim2.new(
            widgetStartPos.X.Scale,
            widgetStartPos.X.Offset + delta.X,
            widgetStartPos.Y.Scale,
            widgetStartPos.Y.Offset + delta.Y
        )
    end
end)

UserInputService.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        isDraggingWidget = false
    end
end)

-- Main Hub Window
local MainWindow = Instance.new("Frame")
MainWindow.Name = "MainWindow"
MainWindow.Size = UDim2.new(0, 580, 0, 380)
MainWindow.Position = UDim2.new(0.5, -290, 0.5, -190)
MainWindow.BackgroundColor3 = Color3.fromRGB(15, 17, 26)
MainWindow.BorderSizePixel = 0
MainWindow.ClipsDescendants = true
MainWindow.Parent = ScreenGui

local MainCorner = Instance.new("UICorner")
MainCorner.CornerRadius = UDim.new(0, 12)
MainCorner.Parent = MainWindow

local MainStroke = Instance.new("UIStroke")
MainStroke.Color = Color3.fromRGB(255, 75, 90)
MainStroke.Thickness = 1.5
MainStroke.Parent = MainWindow

-- Window Dragging
local isDraggingWindow, dragWindowStart, windowStartPos
MainWindow.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        if input.Position.Y <= MainWindow.AbsolutePosition.Y + 45 then
            isDraggingWindow = true
            dragWindowStart = input.Position
            windowStartPos = MainWindow.Position
        end
    end
end)

UserInputService.InputChanged:Connect(function(input)
    if isDraggingWindow and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
        local delta = input.Position - dragWindowStart
        MainWindow.Position = UDim2.new(
            windowStartPos.X.Scale,
            windowStartPos.X.Offset + delta.X,
            windowStartPos.Y.Scale,
            windowStartPos.Y.Offset + delta.Y
        )
    end
end)

UserInputService.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        isDraggingWindow = false
    end
end)

-- Toggle Visibility Click
MobileToggle.MouseButton1Click:Connect(function()
    MainWindow.Visible = not MainWindow.Visible
end)

-- Top Header Bar
local Header = Instance.new("Frame")
Header.Name = "Header"
Header.Size = UDim2.new(1, 0, 0, 42)
Header.BackgroundColor3 = Color3.fromRGB(22, 25, 38)
Header.BorderSizePixel = 0
Header.Parent = MainWindow

local HeaderCorner = Instance.new("UICorner")
HeaderCorner.CornerRadius = UDim.new(0, 12)
HeaderCorner.Parent = Header

local TitleLabel = Instance.new("TextLabel")
TitleLabel.Size = UDim2.new(0, 300, 1, 0)
TitleLabel.Position = UDim2.new(0, 14, 0, 0)
TitleLabel.BackgroundTransparency = 1
TitleLabel.Text = "👑 SHADOWTARES HUB  <font color='#ff4b5a'>[HEROES RNG]</font>"
TitleLabel.RichText = true
TitleLabel.Font = Enum.Font.GothamBold
TitleLabel.TextSize = 15
TitleLabel.TextColor3 = Color3.fromRGB(240, 240, 245)
TitleLabel.TextXAlignment = Enum.TextXAlignment.Left
TitleLabel.Parent = Header

local CloseBtn = Instance.new("TextButton")
CloseBtn.Size = UDim2.new(0, 32, 0, 32)
CloseBtn.Position = UDim2.new(1, -38, 0, 5)
CloseBtn.BackgroundColor3 = Color3.fromRGB(35, 38, 55)
CloseBtn.Text = "✕"
CloseBtn.Font = Enum.Font.GothamBold
CloseBtn.TextSize = 14
CloseBtn.TextColor3 = Color3.fromRGB(255, 100, 100)
CloseBtn.Parent = Header

local CloseCorner = Instance.new("UICorner")
CloseCorner.CornerRadius = UDim.new(0, 8)
CloseCorner.Parent = CloseBtn

CloseBtn.MouseButton1Click:Connect(function()
    MainWindow.Visible = false
end)

-- Sidebar Tabs Container
local Sidebar = Instance.new("Frame")
Sidebar.Name = "Sidebar"
Sidebar.Size = UDim2.new(0, 140, 1, -50)
Sidebar.Position = UDim2.new(0, 8, 0, 46)
Sidebar.BackgroundColor3 = Color3.fromRGB(20, 22, 34)
Sidebar.BorderSizePixel = 0
Sidebar.Parent = MainWindow

local SidebarCorner = Instance.new("UICorner")
SidebarCorner.CornerRadius = UDim.new(0, 8)
SidebarCorner.Parent = Sidebar

local SidebarList = Instance.new("UIListLayout")
SidebarList.Padding = UDim.new(0, 4)
SidebarList.SortOrder = Enum.SortOrder.LayoutOrder
SidebarList.Parent = Sidebar

local SidebarPad = Instance.new("UIPadding")
SidebarPad.PaddingTop = UDim.new(0, 6)
SidebarPad.PaddingLeft = UDim.new(0, 6)
SidebarPad.PaddingRight = UDim.new(0, 6)
SidebarPad.Parent = Sidebar

-- Content Container
local ContentContainer = Instance.new("Frame")
ContentContainer.Name = "ContentContainer"
ContentContainer.Size = UDim2.new(1, -164, 1, -50)
ContentContainer.Position = UDim2.new(0, 154, 0, 46)
ContentContainer.BackgroundTransparency = 1
ContentContainer.Parent = MainWindow

local Tabs = {}
local TabButtons = {}

local function createTab(tabName, icon, layoutOrder)
    local tabFrame = Instance.new("ScrollingFrame")
    tabFrame.Name = tabName .. "Page"
    tabFrame.Size = UDim2.new(1, 0, 1, 0)
    tabFrame.BackgroundTransparency = 1
    tabFrame.ScrollBarThickness = 3
    tabFrame.ScrollBarImageColor3 = Color3.fromRGB(255, 75, 90)
    tabFrame.Visible = (layoutOrder == 1)
    tabFrame.CanvasSize = UDim2.new(0, 0, 0, 0)
    tabFrame.AutomaticCanvasSize = Enum.AutomaticSize.Y
    tabFrame.Parent = ContentContainer
    
    local layout = Instance.new("UIListLayout")
    layout.Padding = UDim.new(0, 8)
    layout.SortOrder = Enum.SortOrder.LayoutOrder
    layout.Parent = tabFrame
    
    local pad = Instance.new("UIPadding")
    pad.PaddingRight = UDim.new(0, 6)
    pad.PaddingBottom = UDim.new(0, 10)
    pad.Parent = tabFrame
    
    local tabBtn = Instance.new("TextButton")
    tabBtn.Name = tabName .. "Btn"
    tabBtn.Size = UDim2.new(1, 0, 0, 34)
    tabBtn.BackgroundColor3 = (layoutOrder == 1) and Color3.fromRGB(255, 75, 90) or Color3.fromRGB(26, 29, 44)
    tabBtn.Text = icon .. "  " .. tabName
    tabBtn.Font = Enum.Font.GothamMedium
    tabBtn.TextSize = 12
    tabBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
    tabBtn.LayoutOrder = layoutOrder
    tabBtn.Parent = Sidebar
    
    local btnCorner = Instance.new("UICorner")
    btnCorner.CornerRadius = UDim.new(0, 6)
    btnCorner.Parent = tabBtn
    
    tabBtn.MouseButton1Click:Connect(function()
        for _, t in pairs(Tabs) do t.Visible = false end
        for _, b in pairs(TabButtons) do b.BackgroundColor3 = Color3.fromRGB(26, 29, 44) end
        tabFrame.Visible = true
        tabBtn.BackgroundColor3 = Color3.fromRGB(255, 75, 90)
    end)
    
    Tabs[tabName] = tabFrame
    TabButtons[tabName] = tabBtn
    return tabFrame
end

-- UI Element Helpers
local function createSection(parent, title)
    local sec = Instance.new("Frame")
    sec.Size = UDim2.new(1, 0, 0, 24)
    sec.BackgroundTransparency = 1
    sec.Parent = parent
    
    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.new(1, 0, 1, 0)
    lbl.BackgroundTransparency = 1
    lbl.Text = string.upper(title)
    lbl.Font = Enum.Font.GothamBold
    lbl.TextSize = 11
    lbl.TextColor3 = Color3.fromRGB(255, 120, 130)
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.Parent = sec
    return sec
end

local function createToggle(parent, title, defaultVal, callback)
    local frame = Instance.new("Frame")
    frame.Size = UDim2.new(1, 0, 0, 36)
    frame.BackgroundColor3 = Color3.fromRGB(22, 25, 38)
    frame.Parent = parent
    
    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 6)
    corner.Parent = frame
    
    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.new(1, -55, 1, 0)
    lbl.Position = UDim2.new(0, 10, 0, 0)
    lbl.BackgroundTransparency = 1
    lbl.Text = title
    lbl.Font = Enum.Font.Gotham
    lbl.TextSize = 12
    lbl.TextColor3 = Color3.fromRGB(230, 230, 235)
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.Parent = frame
    
    local toggleBtn = Instance.new("TextButton")
    toggleBtn.Size = UDim2.new(0, 38, 0, 22)
    toggleBtn.Position = UDim2.new(1, -46, 0.5, -11)
    toggleBtn.BackgroundColor3 = defaultVal and Color3.fromRGB(46, 213, 115) or Color3.fromRGB(45, 48, 65)
    toggleBtn.Text = ""
    toggleBtn.Parent = frame
    
    local btnCorner = Instance.new("UICorner")
    btnCorner.CornerRadius = UDim.new(1, 0)
    btnCorner.Parent = toggleBtn
    
    local indicator = Instance.new("Frame")
    indicator.Size = UDim2.new(0, 16, 0, 16)
    indicator.Position = defaultVal and UDim2.new(1, -19, 0.5, -8) or UDim2.new(0, 3, 0.5, -8)
    indicator.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
    indicator.Parent = toggleBtn
    
    local indCorner = Instance.new("UICorner")
    indCorner.CornerRadius = UDim.new(1, 0)
    indCorner.Parent = indicator
    
    local state = defaultVal
    toggleBtn.MouseButton1Click:Connect(function()
        state = not state
        toggleBtn.BackgroundColor3 = state and Color3.fromRGB(46, 213, 115) or Color3.fromRGB(45, 48, 65)
        indicator.Position = state and UDim2.new(1, -19, 0.5, -8) or UDim2.new(0, 3, 0.5, -8)
        callback(state)
    end)
    return frame
end

local function createSlider(parent, title, min, max, defaultVal, suffix, callback)
    local frame = Instance.new("Frame")
    frame.Size = UDim2.new(1, 0, 0, 48)
    frame.BackgroundColor3 = Color3.fromRGB(22, 25, 38)
    frame.Parent = parent
    
    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 6)
    corner.Parent = frame
    
    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.new(1, -60, 0, 20)
    lbl.Position = UDim2.new(0, 10, 0, 4)
    lbl.BackgroundTransparency = 1
    lbl.Text = title
    lbl.Font = Enum.Font.Gotham
    lbl.TextSize = 12
    lbl.TextColor3 = Color3.fromRGB(230, 230, 235)
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.Parent = frame
    
    local valLbl = Instance.new("TextLabel")
    valLbl.Size = UDim2.new(0, 50, 0, 20)
    valLbl.Position = UDim2.new(1, -58, 0, 4)
    valLbl.BackgroundTransparency = 1
    valLbl.Text = tostring(defaultVal) .. (suffix or "")
    valLbl.Font = Enum.Font.GothamBold
    valLbl.TextSize = 11
    valLbl.TextColor3 = Color3.fromRGB(255, 75, 90)
    valLbl.TextXAlignment = Enum.TextXAlignment.Right
    valLbl.Parent = frame
    
    local sliderBar = Instance.new("Frame")
    sliderBar.Size = UDim2.new(1, -20, 0, 8)
    sliderBar.Position = UDim2.new(0, 10, 0, 30)
    sliderBar.BackgroundColor3 = Color3.fromRGB(40, 43, 60)
    sliderBar.Parent = frame
    
    local barCorner = Instance.new("UICorner")
    barCorner.CornerRadius = UDim.new(1, 0)
    barCorner.Parent = sliderBar
    
    local fill = Instance.new("Frame")
    local initRatio = math.clamp((defaultVal - min) / (max - min), 0, 1)
    fill.Size = UDim2.new(initRatio, 0, 1, 0)
    fill.BackgroundColor3 = Color3.fromRGB(255, 75, 90)
    fill.Parent = sliderBar
    
    local fillCorner = Instance.new("UICorner")
    fillCorner.CornerRadius = UDim.new(1, 0)
    fillCorner.Parent = fill
    
    local isSliding = false
    local function updateSlider(input)
        local posX = math.clamp((input.Position.X - sliderBar.AbsolutePosition.X) / sliderBar.AbsoluteSize.X, 0, 1)
        fill.Size = UDim2.new(posX, 0, 1, 0)
        local computedVal = math.floor(min + ((max - min) * posX))
        valLbl.Text = tostring(computedVal) .. (suffix or "")
        callback(computedVal)
    end
    
    sliderBar.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            isSliding = true
            updateSlider(input)
        end
    end)
    
    UserInputService.InputChanged:Connect(function(input)
        if isSliding and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
            updateSlider(input)
        end
    end)
    
    UserInputService.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            isSliding = false
        end
    end)
    
    return frame
end

local function createButton(parent, title, callback)
    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(1, 0, 0, 36)
    btn.BackgroundColor3 = Color3.fromRGB(28, 31, 48)
    btn.Text = title
    btn.Font = Enum.Font.GothamMedium
    btn.TextSize = 12
    btn.TextColor3 = Color3.fromRGB(255, 255, 255)
    btn.Parent = parent
    
    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 6)
    corner.Parent = btn
    
    local stroke = Instance.new("UIStroke")
    stroke.Color = Color3.fromRGB(50, 54, 80)
    stroke.Thickness = 1
    stroke.Parent = btn
    
    btn.MouseButton1Click:Connect(callback)
    return btn
end

-- ==========================================================
--  PAGES DEFINITIONS
-- ==========================================================

-- TAB 1: ⬆️ UPGRADES (Cheapest First Priority)
local UpgradePage = createTab("Upgrades", "⬆️", 1)
createSection(UpgradePage, "Smart Hexagon Upgrades")

createToggle(UpgradePage, "⚡ Auto Upgrade (Cheapest First)", Config.AutoUpgrade, function(v)
    Config.AutoUpgrade = v
end)

createSlider(UpgradePage, "Upgrade Speed Delay", 1, 10, math.floor(Config.AutoUpgradeInterval * 10), "s/10", function(v)
    Config.AutoUpgradeInterval = v / 10
end)

createSection(UpgradePage, "Prestige Automation")

createToggle(UpgradePage, "👑 Auto Prestige", Config.AutoPrestige, function(v)
    Config.AutoPrestige = v
end)

createSlider(UpgradePage, "Target Level for Prestige", 5, 50, Config.TargetPrestigeLevel, " Lvl", function(v)
    Config.TargetPrestigeLevel = v
end)

createButton(UpgradePage, "Force Buy Cheapest Upgrade Now", function()
    local myGold = getPlayerGold()
    local list = getAvailableUpgradesFromGui()
    if #list > 0 then
        triggerUpgradeNode(list[1])
    end
end)

-- TAB 2: 🎲 ROLL & HEROES
local RollPage = createTab("Roll & Heroes", "🎲", 2)
createSection(RollPage, "Rolling System")

createToggle(RollPage, "🎲 Ultra Fast Auto Roll", Config.AutoRoll, function(v)
    Config.AutoRoll = v
end)

createToggle(RollPage, "⚡ Skip Roll Animation", Config.FastRoll, function(v)
    Config.FastRoll = v
end)

createSection(RollPage, "Pet & Hero Team Management")

createToggle(RollPage, "⭐ Auto Equip Best Heroes (All Slots)", Config.AutoEquipBest, function(v)
    Config.AutoEquipBest = v
end)

createButton(RollPage, "Equip Best Heroes Now", function()
    autoEquipBestHeroes()
end)

-- TAB 3: ⚔️ FARM & DROPS
local FarmPage = createTab("Farm & Drops", "⚔️", 3)
createSection(FarmPage, "Drop Collection")

createToggle(FarmPage, "🧲 Auto Vacuum / Magnet Drops (Gold & XP)", Config.AutoMagnetDrops, function(v)
    Config.AutoMagnetDrops = v
end)

createSlider(FarmPage, "Magnet Range", 50, 400, Config.MagnetRadius, " studs", function(v)
    Config.MagnetRadius = v
end)

createSection(FarmPage, "Index & Rewards")

createToggle(FarmPage, "💎 Auto Claim Index Discovery Gems", Config.AutoClaimIndex, function(v)
    Config.AutoClaimIndex = v
end)

createButton(FarmPage, "Claim All Rewards & Offline Earnings", function()
    claimIndexRewards()
end)

-- TAB 4: 🏃 MOVEMENT & PLAYER
local PlayerPage = createTab("Movement", "🏃", 4)
createSection(PlayerPage, "WalkSpeed & Jump")

createToggle(PlayerPage, "⚡ Enable WalkSpeed", Config.WalkSpeedEnabled, function(v)
    Config.WalkSpeedEnabled = v
    if not v and Humanoid then Humanoid.WalkSpeed = 16 end
end)

createSlider(PlayerPage, "Speed Value", 16, 300, Config.WalkSpeedValue, " speed", function(v)
    Config.WalkSpeedValue = v
end)

createToggle(PlayerPage, "🦘 Enable JumpPower", Config.JumpPowerEnabled, function(v)
    Config.JumpPowerEnabled = v
    if not v and Humanoid then Humanoid.JumpPower = 50 end
end)

createSlider(PlayerPage, "JumpPower Value", 50, 400, Config.JumpPowerValue, " power", function(v)
    Config.JumpPowerValue = v
end)

createToggle(PlayerPage, "🚀 Infinite Jump", Config.InfiniteJump, function(v)
    Config.InfiniteJump = v
end)

createSection(PlayerPage, "Bypasses & Flight")

createToggle(PlayerPage, "👻 Noclip (Walk Through Walls)", Config.Noclip, function(v)
    Config.Noclip = v
end)

createToggle(PlayerPage, "🦅 Fly Mode (Mobile & PC Joystick)", Config.FlyEnabled, function(v)
    Config.FlyEnabled = v
end)

createSlider(PlayerPage, "Fly Speed", 20, 200, Config.FlySpeed, " spd", function(v)
    Config.FlySpeed = v
end)

-- TAB 5: 📍 TELEPORTS
local TeleportPage = createTab("Teleports", "📍", 5)
createSection(TeleportPage, "Map Biomes & Zones")

for zoneTitle, _ in pairs(Zones) do
    createButton(TeleportPage, "Teleport to: " .. zoneTitle, function()
        teleportToZone(zoneTitle)
    end)
end

-- TAB 6: ⚙️ SETTINGS
local SettingsPage = createTab("Settings", "⚙️", 6)
createSection(SettingsPage, "Utilities & Server")

createButton(SettingsPage, "Rejoin Server", function()
    TeleportService:Teleport(game.PlaceId, LocalPlayer)
end)

createButton(SettingsPage, "Copy Discord Link", function()
    setclipboard("https://discord.gg/M7QwTxDBAC")
end)

createButton(SettingsPage, "Destroy UI Hub", function()
    ScreenGui:Destroy()
end)

print("[ShadowTares Hub] Heroes RNG Script successfully initialized for Delta Executor!")
