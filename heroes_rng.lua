-- ==========================================================
--  👑 HEROES RNG: MASTER AUTOMATION SUITE (SMART LOOT & MAP PROGRESSION)
--  Game: Heroes RNG (Roblox) - Heroplay Studios
--  Architecture: Exact Server Remotes + Zone-Bound Smart Drop Collector & Elevated Auto-Teleport
--  Compatibility: Delta Executor (Android / iOS / Windows PC), Codex, Fluxus
-- ==========================================================

local env = (getfenv and getfenv()) or _G
local genv = (env.getgenv and env.getgenv()) or env

-- Executor Globals
local getconnections = genv.getconnections or (rawget and rawget(genv, "getconnections"))
local firesignal = genv.firesignal or (rawget and rawget(genv, "firesignal"))
local fireproximityprompt = genv.fireproximityprompt or (rawget and rawget(genv, "fireproximityprompt"))
local fireclickdetector = genv.fireclickdetector or (rawget and rawget(genv, "fireclickdetector"))
local gethui = genv.gethui or (rawget and rawget(genv, "gethui"))
local setclipboard = genv.setclipboard or genv.toclipboard or (function(s) pcall(function() print("Clipboard:", s) end) end)
local getclipboard = genv.getclipboard or (function() return "" end)
local isfile_fn = genv.isfile or (function() return false end)
local readfile_fn = genv.readfile or (function() return "" end)
local writefile_fn = genv.writefile or (function() return false end)
local delfile_fn = genv.delfile or (function() return false end)
local fGetClipboard = getclipboard
local fSetClipboard = setclipboard

local KEY_STORAGE = "ShadowTares_Key.txt"

-- Core Services
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local TeleportService = game:GetService("TeleportService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local CoreGui = game:GetService("CoreGui")

local LocalPlayer = Players.LocalPlayer
while not LocalPlayer do
    task.wait(0.1)
    LocalPlayer = Players.LocalPlayer
end

-- Get Safe GUI Parent (Works on Delta / Fluxus / PC / Mobile)
local function getSafeParent()
    local p = nil
    pcall(function() if gethui then p = gethui() end end)
    if not p then pcall(function() p = LocalPlayer:FindFirstChildOfClass("PlayerGui") or LocalPlayer:WaitForChild("PlayerGui", 3) end) end
    if not p then pcall(function() p = CoreGui end) end
    return p or LocalPlayer:WaitForChild("PlayerGui")
end

-- Verified Game Remotes Folder
local Remotes = ReplicatedStorage:WaitForChild("Remotes", 5) or ReplicatedStorage

-- Global Key & HWID Configuration
local EXPIRY_SECONDS = 24 * 60 * 60 -- 24 Hours

local function getPlatoboostHWID()
    local hwid = ""
    pcall(function()
        if genv and genv.gethwid then hwid = genv.gethwid()
        elseif genv and genv.get_hwid then hwid = genv.get_hwid()
        elseif genv and genv.syn and genv.syn.get_hwid then hwid = genv.syn.get_hwid()
        elseif genv and genv.rbx_gethwid then hwid = genv.rbx_gethwid()
        end
    end)
    if not hwid or tostring(hwid) == "" or tostring(hwid) == "nil" then
        hwid = string.format("ST_%s_%d", tostring(LocalPlayer.UserId), math.floor(LocalPlayer.AccountAge or 100))
    end
    return tostring(hwid)
end

local userHWID = getPlatoboostHWID()
local KeySession = { Key = "ACTIVE", SavedTime = os.time(), IsVIP = false }

-- ==========================================================
--  GLOBAL CONFIG & STATE
-- ==========================================================
local Config = {
    -- Auto Upgrades
    AutoUpgrade = false,
    UpgradeDelay = 0.5,
    AutoPrestige = false,
    AutoClaimRewards = true,
    
    -- Index Upgrades & Milestone Gems
    AutoIndexUpgrades = false,
    AutoClaimIndex = true,
    
    -- Heroes & Roll & Items
    AutoEquipBest = false,
    AutoUseItems = false,        -- Auto consume Potions and Batteries when expired or low
    SpeedRoll = false,
    SpeedRollDelay = 0.08,
    
    -- Maps, World Boss & Smart Zone-Bound Loot Farming
    AutoUnlockMaps = false,
    AutoProgressZone = false,    -- Automatically TP into newly unlocked highest zone (OFF by default)
    AutoBoss = false,            -- Auto TP to World Boss when spawned, fight, and resume to highest zone
    AutoCollectLoot = false,     -- Auto TP / Collect floating Gold, XP, Beans
    CollectMethod = "Teleport",  -- "Teleport" or "Magnet"
    MaxLootRadius = 140,         -- Maximum studs radius from active zone anchor (Prevents wandering to old zones)
    CurrentFarmZone = "Meadows", -- Current active farming zone
    
    -- Movement & Bypasses
    WalkSpeed = false,
    WalkSpeedVal = 16,
    JumpPower = false,
    JumpPowerVal = 50,
    InfJump = false,
    Noclip = false,
    Fly = false,
    FlySpeed = 55
}

-- Forward declarations
local ScreenGui = nil
local LogConsoleScroll = nil
local StatusText = nil
local FarmZoneAnchor = nil
local getProgressionState = nil
local getLiveZoneCost = nil
local getExactGems = nil
local isZoneTeleporting = false
local isFightingBoss = false
local lootPauseUntil = 0
local startHeroesRNGMain = nil
local showKeySystemUI = nil

-- Character Manager
local Character = LocalPlayer.Character
local Humanoid = Character and Character:FindFirstChildOfClass("Humanoid")
local RootPart = Character and (Character:FindFirstChild("HumanoidRootPart") or Character.PrimaryPart)

local function updateChar(char)
    Character = char
    if char then
        Humanoid = char:WaitForChild("Humanoid", 3) or char:FindFirstChildOfClass("Humanoid")
        RootPart = char:WaitForChild("HumanoidRootPart", 3) or char.PrimaryPart
    end
end
LocalPlayer.CharacterAdded:Connect(updateChar)
if Character then updateChar(Character) end

-- Anti-AFK (Zero-Cursor Safe)
LocalPlayer.Idled:Connect(function()
    pcall(function()
        local bb = game:GetService("VirtualUser")
        if bb then
            bb:CaptureController()
            bb:ClickButton2(Vector2.new(0,0))
        end
    end)
end)

-- ==========================================================
--  IN-GAME DIAGNOSTIC LOGGER
-- ==========================================================
local LogsHistory = {}
local function addLog(level, message)
    local timeStr = os.date("%X")
    local formatted = string.format("[%s] [%s] %s", timeStr, string.upper(level), tostring(message))
    table.insert(LogsHistory, formatted)
    if #LogsHistory > 180 then table.remove(LogsHistory, 1) end
    
    print(formatted)
    
    if LogConsoleScroll then
        pcall(function()
            local line = Instance.new("TextLabel")
            line.Size = UDim2.new(1, -6, 0, 16)
            line.BackgroundTransparency = 1
            line.Font = Enum.Font.Code
            line.TextSize = 9
            line.TextXAlignment = Enum.TextXAlignment.Left
            line.TextWrapped = true
            line.ZIndex = 60
            line.Text = formatted
            
            if level == "error" then
                line.TextColor3 = Color3.fromRGB(255, 90, 90)
            elseif level == "detect" or level == "success" or level == "loot" then
                line.TextColor3 = Color3.fromRGB(46, 213, 115)
            elseif level == "warn" then
                line.TextColor3 = Color3.fromRGB(254, 202, 87)
            elseif level == "click" or level == "remote" or level == "zone" then
                line.TextColor3 = Color3.fromRGB(84, 160, 255)
            else
                line.TextColor3 = Color3.fromRGB(200, 205, 220)
            end
            line.Parent = LogConsoleScroll
            LogConsoleScroll.CanvasPosition = Vector2.new(0, 999999)
        end)
    end
end

addLog("success", "👑 Heroes RNG Master Suite Loaded with Smart Zone-Bound Loot & Auto-Progress!")

-- ==========================================================
--  100% SILENT BACKGROUND CLICKER (ZERO CURSORS ON SCREEN)
-- ==========================================================
local function silentClick(btn, btnName)
    if not btn then return false end
    btnName = btnName or btn.Name or "Object"
    
    pcall(function()
        if firesignal then
            for _, evt in ipairs({"MouseButton1Down", "MouseButton1Click", "MouseButton1Up", "Activated", "TouchTap"}) do
                pcall(function() firesignal(btn, evt) end)
            end
        end
        if getconnections then
            for _, evt in ipairs({"MouseButton1Click", "Activated", "MouseButton1Down", "MouseButton1Up", "TouchTap", "InputBegan"}) do
                pcall(function()
                    local conns = getconnections(btn[evt]) or {}
                    for _, c in pairs(conns) do
                        if c.Fire then c:Fire() end
                        if c.fire then c:fire() end
                    end
                end)
            end
        end
        if btn:IsA("GuiButton") and btn.Activated then
            pcall(function() btn.Activated:Fire() end)
        end
    end)
    return true
end

-- ==========================================================
--  NUMBER & CURRENCY PARSER
-- ==========================================================
local function parseNumber(str)
    if not str then return 0 end
    if type(str) == "number" then return str end
    
    local clean = string.gsub(tostring(str), "[,%s%$]+", "")
    clean = string.gsub(clean, "[^0-9%.kKmMbBtTqQqQsSpP]", "")
    
    local num, suffix = string.match(clean, "^([%d%.]+)([a-zA-Z]?)$")
    if not num then
        num = string.match(clean, "%d+%.?%d*")
        if not num then return 0 end
        return tonumber(num) or 0
    end
    
    local val = tonumber(num) or 0
    suffix = string.lower(suffix or "")
    
    if suffix == "k" then return val * 1e3
    elseif suffix == "m" then return val * 1e6
    elseif suffix == "b" then return val * 1e9
    elseif suffix == "t" then return val * 1e12
    elseif suffix == "q" then return val * 1e15
    elseif suffix == "qi" then return val * 1e18
    elseif suffix == "sx" then return val * 1e21
    elseif suffix == "sp" then return val * 1e24
    end
    return val
end

local function formatNumberShort(num)
    if not num or num == 0 then return "0" end
    if num >= 1e15 then return string.format("%.2fQ", num / 1e15)
    elseif num >= 1e12 then return string.format("%.2fT", num / 1e12)
    elseif num >= 1e9 then return string.format("%.2fB", num / 1e9)
    elseif num >= 1e6 then return string.format("%.2fM", num / 1e6)
    elseif num >= 1e3 then return string.format("%.2fK", num / 1e3)
    end
    return tostring(math.floor(num))
end

-- Read Player's Exact Gold
local function getExactGold()
    local pGui = LocalPlayer:FindFirstChild("PlayerGui")
    if pGui then
        local main = pGui:FindFirstChild("Main")
        if main then
            local left = main:FindFirstChild("Left")
            local cur = left and left:FindFirstChild("Currencies")
            local goldNode = cur and cur:FindFirstChild("Gold")
            local qty = goldNode and goldNode:FindFirstChild("Quantity")
            if qty and qty:IsA("TextLabel") and qty.Text ~= "" then
                return parseNumber(qty.Text)
            end
        end
    end
    
    local leaderstats = LocalPlayer:FindFirstChild("leaderstats")
    if leaderstats then
        local g = leaderstats:FindFirstChild("Gold")
        if g then return parseNumber(g.Value) end
    end
    return 0
end

-- Read Player's Exact Gems (for Index Upgrades)
getExactGems = function()
    local pGui = LocalPlayer:FindFirstChild("PlayerGui")
    if pGui then
        local main = pGui:FindFirstChild("Main")
        if main then
            local left = main:FindFirstChild("Left")
            local cur = left and left:FindFirstChild("Currencies")
            local gemNode = cur and (cur:FindFirstChild("Gems") or cur:FindFirstChild("Gem") or cur:FindFirstChild("IndexGems"))
            local qty = gemNode and gemNode:FindFirstChild("Quantity")
            if qty and qty:IsA("TextLabel") and qty.Text ~= "" then
                return parseNumber(qty.Text)
            end
            
            local center = main:FindFirstChild("Center")
            local indexFrame = center and center:FindFirstChild("Index")
            if indexFrame then
                local gemLbl = indexFrame:FindFirstChild("Gems", true) or indexFrame:FindFirstChild("GemText", true) or indexFrame:FindFirstChild("GemCount", true)
                if gemLbl and gemLbl:IsA("TextLabel") and gemLbl.Text ~= "" then
                    local p = parseNumber(gemLbl.Text)
                    if p and p > 0 then return p end
                end
            end
        end
    end
    
    local leaderstats = LocalPlayer:FindFirstChild("leaderstats")
    if leaderstats then
        local g = leaderstats:FindFirstChild("Gems") or leaderstats:FindFirstChild("Gem") or leaderstats:FindFirstChild("IndexGems")
        if g then return parseNumber(g.Value) end
    end
    return 0
end

-- Read Player Level & Prestige Requirement
local function getLevelInfo()
    local curLvl = 1
    local reqLvl = 30
    
    local leaderstats = LocalPlayer:FindFirstChild("leaderstats")
    if leaderstats then
        local lvl = leaderstats:FindFirstChild("Level")
        if lvl then curLvl = tonumber(lvl.Value) or 1 end
    end
    
    local pGui = LocalPlayer:FindFirstChild("PlayerGui")
    if pGui then
        local prestigeFrame = pGui:FindFirstChild("Main") and pGui.Main:FindFirstChild("Center") and pGui.Main.Center:FindFirstChild("Prestige")
        if prestigeFrame then
            local lvlBar = prestigeFrame:FindFirstChild("LevelBar")
            for _, d in ipairs(lvlBar and lvlBar:GetDescendants() or prestigeFrame:GetDescendants()) do
                if d:IsA("TextLabel") and string.find(d.Text, "Level") then
                    local c, r = string.match(d.Text, "Level%s*(%d+)%s*/%s*(%d+)")
                    if c and r then
                        return tonumber(c) or curLvl, tonumber(r) or reqLvl
                    end
                end
            end
        end
    end
    
    return curLvl, reqLvl
end

-- ==========================================================
--  [1] ELEVATED ZONE & SPAWN FINDER (+8 Y Offset Fix)
--  Automatically finds the exact spawn part of each zone and teleports safely above ground!
-- ==========================================================
local VerifiedZoneFallbacks = {
    Starter = Vector3.new(0, 38, 0),
    Meadows = Vector3.new(12, 38, 65),
    Forest = Vector3.new(-80, 38, 200),
    DarkForest = Vector3.new(-80, 38, 420),
    Beach = Vector3.new(45, 38, 240),
    Sea = Vector3.new(290, 38, -480),
    IceCave = Vector3.new(-800, 55, 1800),
    Arctic = Vector3.new(520, 48, -480),
    Jungle = Vector3.new(300, 45, 750),
    Badlands = Vector3.new(-350, 45, 900),
    Volcano = Vector3.new(400, 50, 1200),
    Shadowgrove = Vector3.new(500, 50, 1100),
    SerpentSands = Vector3.new(-600, 50, 1300),
    Void = Vector3.new(800, 60, 1600),
    Next = Vector3.new(1000, 65, 2000)
}

local function getElevatedZoneCFrame(zoneKey)
    local zonesFolder = Workspace:FindFirstChild("Zones")
    if zonesFolder then
        for _, z in ipairs(zonesFolder:GetChildren()) do
            local zName = string.lower(z.Name)
            local targetKey = string.lower(zoneKey)
            if zName == targetKey or string.find(zName, targetKey) or string.find(targetKey, zName) then
                local spawnPart = z:FindFirstChild("Spawn", true) or z:FindFirstChild("SpawnLocation", true) or z:FindFirstChild("Teleport", true) or z:FindFirstChild("Part", true) or z.PrimaryPart
                if spawnPart and spawnPart:IsA("BasePart") then
                    return spawnPart.CFrame + Vector3.new(0, 8, 0)
                end
            end
        end
    end
    
    local vec = VerifiedZoneFallbacks[zoneKey] or Vector3.new(0, 40, 0)
    return CFrame.new(vec + Vector3.new(0, 6, 0))
end

local originalTeleportPos = nil

local function ensureTeleportUIAliveOffscreen()
    local pGui = LocalPlayer:FindFirstChild("PlayerGui")
    local main = pGui and pGui:FindFirstChild("Main")
    local center = main and main:FindFirstChild("Center")
    local teleport = center and center:FindFirstChild("Teleport") or (main and main:FindFirstChild("Teleport", true))
    
    if teleport then
        if not originalTeleportPos and teleport.Position.X.Scale < 5 then
            originalTeleportPos = teleport.Position
        end
        teleport.Visible = true
        teleport.Position = UDim2.new(999, 0, 999, 0)
    end
end

local function teleportToZoneSafely(zoneKey, displayName)
    displayName = displayName or zoneKey
    
    -- Teleportation Lock: Pause loot farm for 2 seconds to allow clean teleport & map loading
    isZoneTeleporting = true
    lootPauseUntil = tick() + 2.0
    
    pcall(ensureTeleportUIAliveOffscreen)
    
    -- Method 1: Click the Teleport button directly in the Teleport UI tile
    local pGui = LocalPlayer:FindFirstChild("PlayerGui")
    local main = pGui and pGui:FindFirstChild("Main")
    local tpFrame = main and (main:FindFirstChild("Center") and main.Center:FindFirstChild("Teleport")) or (main and main:FindFirstChild("Teleport", true))
    
    if tpFrame then
        for _, desc in ipairs(tpFrame:GetDescendants()) do
            if desc:IsA("GuiObject") and (string.lower(desc.Name) == string.lower(zoneKey) 
               or string.find(string.lower(desc.Name), string.lower(zoneKey)) 
               or string.find(string.lower(desc.Name), string.lower(displayName))) then
                for _, b in ipairs(desc:GetDescendants()) do
                    if b:IsA("GuiButton") then
                        silentClick(b, "TeleportTileBtn_" .. zoneKey)
                    end
                end
                if desc:IsA("GuiButton") then
                    silentClick(desc, "TeleportTileFrame_" .. zoneKey)
                end
            end
        end
    end
    
    -- Method 2: Remote Invoke / Fire
    local remNames = {"RequestZoneTeleport", "TeleportZone", "Teleport", "TeleportToZone", "ZoneTeleport"}
    for _, rName in ipairs(remNames) do
        local r = Remotes:FindFirstChild(rName)
        if r then
            pcall(function()
                if r:IsA("RemoteFunction") then
                    task.spawn(function() r:InvokeServer(zoneKey) end)
                    task.spawn(function() r:InvokeServer(displayName) end)
                else
                    r:FireServer(zoneKey)
                    r:FireServer(displayName)
                end
            end)
        end
    end
    
    -- Method 3: Direct Elevated CFrame (+8 studs safe landing)
    local targetCFrame = getElevatedZoneCFrame(zoneKey)
    if RootPart then
        RootPart.CFrame = targetCFrame
        FarmZoneAnchor = targetCFrame
        Config.CurrentFarmZone = zoneKey
        addLog("zone", string.format("🚀 Teleported safely to: %s (Height: %.1f)", displayName, targetCFrame.Y))
    end
    
    -- Release teleport lock and refresh farm anchor after zone loads
    task.spawn(function()
        task.wait(1.8)
        if RootPart then
            FarmZoneAnchor = RootPart.CFrame
        end
        isZoneTeleporting = false
    end)
end

local function teleportToHighestUnlockedZone()
    local highestUnlocked, nextLocked, myGold, currentStanding = getProgressionState()
    if highestUnlocked then
        addLog("zone", string.format("🚀 Teleporting to Highest Unlocked Map: [%s] (#%02d)...", highestUnlocked.Name, highestUnlocked.Order))
        teleportToZoneSafely(highestUnlocked.Key, highestUnlocked.Name)
    end
end

-- ==========================================================
--  [2] 🎯 SMART ZONE-BOUND FLOATING DROP COLLECTOR
--  Collects floating Gold, EXP, and Beans ONLY within the current active zone!
-- ==========================================================
local function executeSmartLootCollection()
    if not RootPart or not Config.AutoCollectLoot then return end
    
    -- Teleport Lock Guard: Do NOT collect drops while player is teleporting to a new zone!
    if isZoneTeleporting or tick() < lootPauseUntil then return end
    
    -- Set default anchor to current position if not set
    if not FarmZoneAnchor then
        FarmZoneAnchor = RootPart.CFrame
    end
    
    local anchorPos = FarmZoneAnchor.Position
    local candidateDrops = {}
    
    -- Helper to inspect and filter drop objects
    local function evaluateDrop(obj)
        if not obj or not obj.Parent then return end
        if Character and obj:IsDescendantOf(Character) then return end
        
        local part = nil
        if obj:IsA("BasePart") then
            part = obj
        elseif obj:IsA("Model") and obj.PrimaryPart then
            part = obj.PrimaryPart
        elseif obj:IsA("Model") then
            part = obj:FindFirstChildWhichIsA("BasePart")
        end
        
        if not part then return end
        
        local pName = string.lower(obj.Name)
        local parentName = string.lower(obj.Parent.Name)
        
        local isGold = string.find(pName, "gold") or string.find(parentName, "gold")
        local isXP = string.find(pName, "xp") or string.find(parentName, "xp")
        local isBeans = string.find(pName, "bean") or string.find(parentName, "bean") or string.find(pName, "cube")
        local isGeneralLoot = string.find(parentName, "loot") or string.find(pName, "loot")
        
        if isGold or isXP or isBeans or isGeneralLoot then
            local distFromAnchor = (part.Position - anchorPos).Magnitude
            -- Strict Range Check: Do NOT leave current zone!
            if distFromAnchor <= Config.MaxLootRadius then
                local distFromPlayer = (RootPart.Position - part.Position).Magnitude
                table.insert(candidateDrops, {
                    Part = part,
                    Model = obj,
                    Position = part.Position,
                    DistAnchor = distFromAnchor,
                    DistPlayer = distFromPlayer,
                    IsBeans = isBeans,
                    IsGold = isGold
                })
            end
        end
    end
    
    -- Scan Workspace.Loot and Workspace
    local lootFolder = Workspace:FindFirstChild("Loot")
    if lootFolder then
        for _, drop in ipairs(lootFolder:GetChildren()) do
            evaluateDrop(drop)
        end
    else
        for _, desc in ipairs(Workspace:GetChildren()) do
            if desc.Name == "LootRender_Gold" or desc.Name == "LootRender_XP" or desc.Name == "LootRender_Beans" then
                evaluateDrop(desc)
            end
        end
    end
    
    if #candidateDrops == 0 then return end
    
    -- Sort by Beans priority first, then closest to player
    table.sort(candidateDrops, function(a, b)
        if a.IsBeans ~= b.IsBeans then return a.IsBeans end
        return a.DistPlayer < b.DistPlayer
    end)
    
    -- Collect up to top 5 closest drops in batch
    for i = 1, math.min(#candidateDrops, 5) do
        local target = candidateDrops[i]
        if target.Part and target.Part.Parent then
            if Config.CollectMethod == "Teleport" then
                -- Teleport directly onto the drop to absorb it instantly
                RootPart.CFrame = CFrame.new(target.Position + Vector3.new(0, 1.0, 0))
                pcall(function()
                    if firesignal and target.Part.Touched then
                        firesignal(target.Part.Touched, RootPart)
                    end
                end)
                task.wait(0.06)
            elseif Config.CollectMethod == "Magnet" then
                -- Vacuum pull drop to player
                target.Part.CFrame = RootPart.CFrame
            end
        end
    end
end

-- ==========================================================
--  [3] 🗺️ STRICT SEQUENTIAL MAP UNLOCK & PROGRESSION ENGINE
-- ==========================================================
local OrderedZoneProgression = {
    { Key = "Meadows", Name = "Starter / Meadows", Cost = 0, Order = 1 },
    { Key = "Forest", Name = "Forest", Cost = 6000, Order = 2 },
    { Key = "DarkForest", Name = "Dark Forest [Fusion]", Cost = 6000, Order = 3 },
    { Key = "Beach", Name = "The Beach [Runes]", Cost = 100000, Order = 4 },
    { Key = "Sea", Name = "The Sea", Cost = 250000, Order = 5 },
    { Key = "IceCave", Name = "Ice Cave", Cost = 500000, Order = 6 },
    { Key = "Arctic", Name = "The Arctic", Cost = 15000000, Order = 7 },
    { Key = "Jungle", Name = "Jungle", Cost = 20000000, Order = 8 },
    { Key = "Badlands", Name = "Badlands [Tower]", Cost = 1750000000, Order = 9 },
    { Key = "Volcano", Name = "Volcano", Cost = 10000000, Order = 10 },
    { Key = "Shadowgrove", Name = "Shadowgrove", Cost = 20000000000, Order = 11 },
    { Key = "SerpentSands", Name = "Serpent Sands", Cost = 180000000000, Order = 12 },
    { Key = "Void", Name = "The Void", Cost = 1200000000000, Order = 13 },
    { Key = "Next", Name = "Final Zone", Cost = 6000000000000, Order = 14 }
}

-- Persistent Memory: Dynamically updated from live game checks
local SavedHighestUnlockedOrder = 1 -- Initialized to 1 (Meadows/Starter) and dynamically scanned

local function getActiveZoneFromHUD()
    local pGui = LocalPlayer:FindFirstChild("PlayerGui")
    local main = pGui and pGui:FindFirstChild("Main")
    local top = main and main:FindFirstChild("Top")
    local zTxt = top and (top:FindFirstChild("ZoneText") or top:FindFirstChild("Zone", true))
    if zTxt and zTxt:IsA("TextLabel") and zTxt.Text ~= "" then
        return zTxt.Text
    end
    return nil
end

local function detectHighestUnlockedZone()
    local pGui = LocalPlayer:FindFirstChild("PlayerGui")
    local main = pGui and pGui:FindFirstChild("Main")
    
    -- 1. Check Standing Zone in HUD (Player is physically standing in this zone)
    local standingOrder = 1
    local activeZoneText = getActiveZoneFromHUD()
    if activeZoneText then
        for _, z in ipairs(OrderedZoneProgression) do
            if string.lower(activeZoneText) == string.lower(z.Name)
               or string.lower(activeZoneText) == string.lower(z.Key)
               or string.find(string.lower(activeZoneText), string.lower(z.Key))
               or string.find(string.lower(z.Name), string.lower(activeZoneText)) then
                standingOrder = z.Order
                break
            end
        end
    end
    
    -- 2. Check Teleport Menu Tiles (Find highest zone tile with active TELEPORT button and no visible lock)
    local tpOrder = 1
    local tpFrame = (main and main:FindFirstChild("Center") and main.Center:FindFirstChild("Teleport")) 
                 or (main and main:FindFirstChild("Teleport", true))
                 or (pGui and pGui:FindFirstChild("Teleport", true))
                 
    if tpFrame then
        for _, z in ipairs(OrderedZoneProgression) do
            for _, desc in ipairs(tpFrame:GetDescendants()) do
                if desc:IsA("GuiObject") and (string.lower(desc.Name) == string.lower(z.Key) 
                   or string.find(string.lower(desc.Name), string.lower(z.Key)) 
                   or string.find(string.lower(desc.Name), string.lower(z.Name))) then
                    local hasTeleportBtn = false
                    local isLockVisible = false
                    
                    for _, child in ipairs(desc:GetDescendants()) do
                        if (child:IsA("TextLabel") or child:IsA("TextButton")) and child.Visible then
                            local up = string.upper(child.Text)
                            if string.find(up, "TELEPORT") then hasTeleportBtn = true end
                        elseif (child:IsA("ImageLabel") or child:IsA("ImageButton") or child:IsA("GuiObject")) and child.Visible then
                            local cName = string.lower(child.Name)
                            if string.find(cName, "lock") or string.find(cName, "padlock") then
                                isLockVisible = true
                            end
                        end
                    end
                    
                    if hasTeleportBtn and not isLockVisible then
                        if z.Order > tpOrder then tpOrder = z.Order end
                    end
                end
            end
        end
    end
    
    -- 3. Check PurchaseWalls: The lowest visible wall is the next locked map, so highest unlocked is (lowestVisible - 1)
    local wallHighest = nil
    local purchaseWalls = pGui and pGui:FindFirstChild("PurchaseWalls")
    if purchaseWalls then
        local lowestWallOrder = nil
        for _, w in ipairs(purchaseWalls:GetChildren()) do
            local isWallVis = false
            if w:IsA("BillboardGui") or w:IsA("ScreenGui") or w:IsA("GuiObject") then
                isWallVis = (w.Enabled == true or w.Visible == true)
            else
                local m = w:FindFirstChildWhichIsA("GuiObject", true)
                if m and m.Visible then isWallVis = true end
            end
            
            if isWallVis then
                local raw = string.gsub(w.Name, "PurchaseWall_", "")
                for _, z in ipairs(OrderedZoneProgression) do
                    if z.Order > 1 and (string.lower(raw) == string.lower(z.Key) or string.find(string.lower(raw), string.lower(z.Key))) then
                        if not lowestWallOrder or z.Order < lowestWallOrder then
                            lowestWallOrder = z.Order
                        end
                        break
                    end
                end
            end
        end
        if lowestWallOrder then
            wallHighest = math.max(1, lowestWallOrder - 1)
        end
    end
    
    local determined = math.max(standingOrder, tpOrder, (wallHighest or 1))
    if determined > SavedHighestUnlockedOrder then
        SavedHighestUnlockedOrder = determined
    end
    return SavedHighestUnlockedOrder
end

getProgressionState = function()
    local myGold = getExactGold()
    local pGui = LocalPlayer:FindFirstChild("PlayerGui")
    local main = pGui and pGui:FindFirstChild("Main")
    
    -- Dynamically calculate the highest unlocked zone for this specific account
    local highestOrder = detectHighestUnlockedZone()
    
    -- 1. Real-time standing zone detection from HUD
    local activeZoneText = getActiveZoneFromHUD()
    local currentStandingZone = nil
    
    if activeZoneText then
        for _, z in ipairs(OrderedZoneProgression) do
            if string.lower(activeZoneText) == string.lower(z.Name)
               or string.lower(activeZoneText) == string.lower(z.Key)
               or string.find(string.lower(activeZoneText), string.lower(z.Key))
               or string.find(string.lower(z.Name), string.lower(activeZoneText)) then
                currentStandingZone = z
                break
            end
        end
    end
    
    -- 2. Direct PurchaseWall Visibility Radar for Next Locked Zone
    local purchaseWalls = pGui and pGui:FindFirstChild("PurchaseWalls")
    local lowestVisibleWallOrder = nil
    local lowestVisibleWallZone = nil
    
    if purchaseWalls then
        for _, w in ipairs(purchaseWalls:GetChildren()) do
            local isWallVisible = false
            if w:IsA("BillboardGui") or w:IsA("ScreenGui") or w:IsA("GuiObject") then
                isWallVisible = (w.Enabled == true or w.Visible == true)
            else
                local m = w:FindFirstChildWhichIsA("GuiObject", true)
                if m and m.Visible then isWallVisible = true end
            end
            
            if isWallVisible then
                local raw = string.gsub(w.Name, "PurchaseWall_", "")
                for _, z in ipairs(OrderedZoneProgression) do
                    if z.Order > highestOrder and z.Order > 1 then
                        if string.lower(raw) == string.lower(z.Key) or string.find(string.lower(raw), string.lower(z.Key)) then
                            if not lowestVisibleWallOrder or z.Order < lowestVisibleWallOrder then
                                lowestVisibleWallOrder = z.Order
                                lowestVisibleWallZone = z
                            end
                            break
                        end
                    end
                end
            end
        end
    end
    
    -- 3. Teleport menu tiles fallback check (look for tiles with "UNLOCK" text for higher zones)
    local tpFrame = (main and main:FindFirstChild("Center") and main.Center:FindFirstChild("Teleport")) 
                 or (main and main:FindFirstChild("Teleport", true))
                 or (pGui and pGui:FindFirstChild("Teleport", true))
                 
    if tpFrame and not lowestVisibleWallZone then
        for _, desc in ipairs(tpFrame:GetDescendants()) do
            if desc:IsA("GuiObject") then
                for _, z in ipairs(OrderedZoneProgression) do
                    if z.Order > highestOrder and z.Order > 1 then
                        if string.lower(desc.Name) == string.lower(z.Key) or string.find(string.lower(desc.Name), string.lower(z.Key)) then
                            local hasUnlock = false
                            for _, child in ipairs(desc:GetDescendants()) do
                                if (child:IsA("TextButton") or child:IsA("TextLabel")) and child.Visible then
                                    local up = string.upper(child.Text)
                                    if string.find(up, "UNLOCK") or string.find(up, "BUY") then
                                        hasUnlock = true
                                    end
                                end
                            end
                            if hasUnlock then
                                if not lowestVisibleWallOrder or z.Order < lowestVisibleWallOrder then
                                    lowestVisibleWallOrder = z.Order
                                    lowestVisibleWallZone = z
                                end
                            end
                        end
                    end
                end
            end
        end
    end
    
    local highestUnlocked = OrderedZoneProgression[highestOrder] or OrderedZoneProgression[1]
    local nextLockedZone = lowestVisibleWallZone or OrderedZoneProgression[highestOrder + 1]
    
    return highestUnlocked, nextLockedZone, myGold, (currentStandingZone or highestUnlocked)
end

getLiveZoneCost = function(zone)
    if not zone or zone.Cost == 0 then return 0 end
    
    local pGui = LocalPlayer:FindFirstChild("PlayerGui")
    if pGui then
        -- 1. Check in PurchaseWalls Billboard/ScreenGui
        local purchaseWalls = pGui:FindFirstChild("PurchaseWalls")
        if purchaseWalls then
            for _, w in ipairs(purchaseWalls:GetChildren()) do
                local raw = string.gsub(w.Name, "PurchaseWall_", "")
                if string.lower(raw) == string.lower(zone.Key) or string.find(string.lower(raw), string.lower(zone.Key)) then
                    local costAttr = w:GetAttribute("Cost") or w:GetAttribute("Price")
                    if costAttr and tonumber(costAttr) then return tonumber(costAttr) end
                    
                    for _, txtObj in ipairs(w:GetDescendants()) do
                        if (txtObj:IsA("TextLabel") or txtObj:IsA("TextButton")) and txtObj.Text ~= "" and not string.find(string.lower(txtObj.Text), "teleport") and not string.find(string.lower(txtObj.Text), "zone") then
                            local parsed = parseNumber(txtObj.Text)
                            if parsed and parsed > 0 and parsed > 10 then return parsed end
                        end
                    end
                end
            end
        end
        
        -- 2. Check in Teleport Menu Frame
        local main = pGui:FindFirstChild("Main")
        local tpFrame = (main and main:FindFirstChild("Center") and main.Center:FindFirstChild("Teleport")) or (main and main:FindFirstChild("Teleport", true))
        if tpFrame then
            for _, desc in ipairs(tpFrame:GetDescendants()) do
                if desc:IsA("GuiObject") and (string.lower(desc.Name) == string.lower(zone.Key) or string.find(string.lower(desc.Name), string.lower(zone.Key)) or string.find(string.lower(desc.Name), string.lower(zone.Name))) then
                    for _, txtObj in ipairs(desc:GetDescendants()) do
                        if (txtObj:IsA("TextLabel") or txtObj:IsA("TextButton")) and txtObj.Text ~= "" and not string.find(string.lower(txtObj.Text), "teleport") and not string.find(string.lower(txtObj.Text), "zone") then
                            local parsed = parseNumber(txtObj.Text)
                            if parsed and parsed > 0 and parsed > 10 then return parsed end
                        end
                    end
                end
            end
        end
    end
    
    return zone.Cost
end

local isPurchasingMap = false
local lastZonePurchaseAttemptTime = 0

local function executeZoneUnlocks()
    if isPurchasingMap then return end
    
    local now = tick()
    if (now - lastZonePurchaseAttemptTime) < 3.5 then return end
    
    pcall(ensureTeleportUIAliveOffscreen)
    
    local highestUnlocked, nextLocked, myGold, currentStanding = getProgressionState()
    
    -- If all zones are unlocked, nothing left to buy
    if not nextLocked then return end
    
    -- 1. Inspect live in-game cost
    local actualCost = getLiveZoneCost(nextLocked)
    local isVisuallyUnlockedToBuy = false
    
    local pGui = LocalPlayer:FindFirstChild("PlayerGui")
    local main = pGui and pGui:FindFirstChild("Main")
    
    -- Check if UNLOCK button is active or lock icon is gone on Teleport tile
    local tpFrame = main and (main:FindFirstChild("Center") and main.Center:FindFirstChild("Teleport")) or (main and main:FindFirstChild("Teleport", true))
    if tpFrame then
        for _, desc in ipairs(tpFrame:GetDescendants()) do
            if desc:IsA("GuiObject") and (string.find(string.lower(desc.Name), string.lower(nextLocked.Key)) or string.find(string.lower(desc.Name), string.lower(nextLocked.Name))) then
                for _, child in ipairs(desc:GetDescendants()) do
                    if (child:IsA("TextButton") or child:IsA("TextLabel")) and child.Visible then
                        local up = string.upper(child.Text)
                        if string.find(up, "UNLOCK") or string.find(up, "BUY") then
                            isVisuallyUnlockedToBuy = true
                        end
                    end
                end
                local lockObj = desc:FindFirstChild("Lock", true) or desc:FindFirstChild("Padlock", true) or desc:FindFirstChild("Locked", true)
                if lockObj and lockObj:IsA("GuiObject") and not lockObj.Visible then
                    isVisuallyUnlockedToBuy = true
                end
            end
        end
    end
    
    -- Check PurchaseWalls in PlayerGui
    local purchaseWalls = pGui and pGui:FindFirstChild("PurchaseWalls")
    if purchaseWalls then
        for _, w in ipairs(purchaseWalls:GetChildren()) do
            local raw = string.gsub(w.Name, "PurchaseWall_", "")
            if string.lower(raw) == string.lower(nextLocked.Key) or string.find(string.lower(raw), string.lower(nextLocked.Key)) then
                local lockObj = w:FindFirstChild("Lock", true) or w:FindFirstChild("Padlock", true) or w:FindFirstChild("Locked", true)
                local unlockBtn = w:FindFirstChild("UnlockButton", true) or w:FindFirstChild("Unlock", true) or w:FindFirstChild("Buy", true)
                if unlockBtn and unlockBtn.Visible and (not lockObj or not lockObj.Visible) then
                    isVisuallyUnlockedToBuy = true
                end
            end
        end
    end
    
    -- 2. Hybrid Affordability & Visual State Guard
    if myGold < actualCost and not isVisuallyUnlockedToBuy then
        -- Gold is insufficient and lock has not opened yet: Wait
        return
    end
    
    -- 3. Execute ONE-BY-ONE Non-Spam Purchase Attempt
    isPurchasingMap = true
    lastZonePurchaseAttemptTime = now
    
    addLog("zone", string.format("🛒 Auto-Buying Map: [%s] (Cost: %s | Gold: %s | Standing at: [%s])...", nextLocked.Name, formatNumberShort(actualCost), formatNumberShort(myGold), currentStanding.Name))
    
    -- Action A: Click the Unlock/Buy button in Teleport Menu Tile
    local tpFrame = main and (main:FindFirstChild("Center") and main.Center:FindFirstChild("Teleport")) or (main and main:FindFirstChild("Teleport", true))
    if tpFrame then
        for _, desc in ipairs(tpFrame:GetDescendants()) do
            if desc:IsA("GuiObject") and (string.find(string.lower(desc.Name), string.lower(nextLocked.Key)) or string.find(string.lower(desc.Name), string.lower(nextLocked.Name))) then
                for _, b in ipairs(desc:GetDescendants()) do
                    if b:IsA("GuiButton") then
                        silentClick(b, "TeleportBuy_" .. nextLocked.Key)
                    end
                end
                if desc:IsA("GuiButton") then
                    silentClick(desc, "TeleportBuyTile_" .. nextLocked.Key)
                end
            end
        end
    end
    
    -- Action B: Click the Unlock Button in PurchaseWalls
    local purchaseWalls = pGui and pGui:FindFirstChild("PurchaseWalls")
    if purchaseWalls then
        for _, w in ipairs(purchaseWalls:GetChildren()) do
            local raw = string.gsub(w.Name, "PurchaseWall_", "")
            if string.lower(raw) == string.lower(nextLocked.Key) or string.find(string.lower(raw), string.lower(nextLocked.Key)) then
                local unlockBtn = w:FindFirstChild("UnlockButton", true) 
                    or w:FindFirstChild("Unlock", true) 
                    or w:FindFirstChild("Buy", true) 
                    or w:FindFirstChildWhichIsA("GuiButton", true)
                    
                if unlockBtn then
                    silentClick(unlockBtn, "BuyWall_" .. nextLocked.Key)
                elseif w:IsA("GuiButton") then
                    silentClick(w, "BuyWallFrame_" .. nextLocked.Key)
                end
            end
        end
    end
    
    -- Action C: 3D ProximityPrompt / ClickDetector trigger
    pcall(function()
        local zonesFolder = Workspace:FindFirstChild("Zones")
        local zModel = zonesFolder and (zonesFolder:FindFirstChild(nextLocked.Key) or zonesFolder:FindFirstChild("The " .. nextLocked.Key) or zonesFolder:FindFirstChild(nextLocked.Name))
        if zModel then
            for _, p in ipairs(zModel:GetDescendants()) do
                if p:IsA("ProximityPrompt") and fireproximityprompt then fireproximityprompt(p) end
                if p:IsA("ClickDetector") and fireclickdetector then fireclickdetector(p) end
            end
        end
    end)
    
    -- Action D: Server Remote fallback (clean single invocation)
    local remNames = {"PurchaseZoneUnlock", "RequestZoneUnlock", "BuyZone", "PurchaseWall", "UnlockZone", "BuyMap"}
    for _, rName in ipairs(remNames) do
        local r = Remotes:FindFirstChild(rName)
        if r then
            pcall(function()
                if r:IsA("RemoteFunction") then
                    task.spawn(function() r:InvokeServer(nextLocked.Key) end)
                    task.spawn(function() r:InvokeServer(nextLocked.Name) end)
                else
                    r:FireServer(nextLocked.Key)
                    r:FireServer(nextLocked.Name)
                end
            end)
        end
    end
    
    -- 4. Wait for server confirmation
    task.wait(1.5)
    
    -- 5. Verification & Auto-Teleport
    local newUnlocked, newNext = getProgressionState()
    if newUnlocked and newUnlocked.Order >= nextLocked.Order then
        addLog("success", string.format("🎉 Map Zone [%s] Successfully Purchased & Unlocked!", nextLocked.Name))
        
        -- Auto-Teleport to newly unlocked zone to farm immediately
        if Config.AutoProgressZone then
            teleportToZoneSafely(nextLocked.Key, nextLocked.Name)
            Config.CurrentFarmZone = nextLocked.Key
            addLog("zone", string.format("🚀 Teleported to new zone: [%s] to farm!", nextLocked.Name))
        end
    end
    
    isPurchasingMap = false
end

-- ==========================================================
--  [4] SMART MULTI-BRANCH AUTO UPGRADE ENGINE
-- ==========================================================
local branchCycleIndex = 1
local lastBranchSwitch = 0

local function executeSmartUpgrades()
    local myGold = getExactGold()
    local pGui = LocalPlayer:FindFirstChild("PlayerGui")
    if not pGui then return end
    
    local main = pGui:FindFirstChild("Main")
    if not main then return end
    
    local upgradesFrame = main:FindFirstChild("Upgrades")
    local canvas = upgradesFrame and upgradesFrame:FindFirstChild("Canvas")
    local content = canvas and canvas:FindFirstChild("Content")
    local backBtn = upgradesFrame and (upgradesFrame:FindFirstChild("Back") or upgradesFrame:FindFirstChild("BackBtn", true))
    
    if not content then return end
    
    local availableTiles = {}
    local branchTiles = {}
    
    for _, tile in ipairs(content:GetChildren()) do
        if string.find(tile.Name, "Tile_") then
            local rawName = string.gsub(tile.Name, "Tile_", "")
            
            local openLbl = tile:FindFirstChild("OpenText") or tile:FindFirstChild("BranchProgress")
            if openLbl or string.find(rawName, "Combat") or string.find(rawName, "Loot") or string.find(rawName, "Player") then
                local clickBtn = tile:IsA("GuiButton") and tile or tile:FindFirstChildWhichIsA("GuiButton", true) or tile
                table.insert(branchTiles, {
                    Name = rawName,
                    Button = clickBtn,
                    Tile = tile
                })
            end
            
            local costLabel = tile:FindFirstChild("CostText")
            if costLabel and costLabel:IsA("TextLabel") and costLabel.Text ~= "" and costLabel.Text ~= "?" and costLabel.Text ~= "MAX" then
                local costVal = parseNumber(costLabel.Text)
                if costVal > 0 and costVal <= myGold then
                    local clickBtn = tile:IsA("GuiButton") and tile or tile:FindFirstChildWhichIsA("GuiButton", true) or tile
                    table.insert(availableTiles, {
                        Id = rawName,
                        Name = rawName,
                        Cost = costVal,
                        Button = clickBtn,
                        Tile = tile
                    })
                end
            end
        end
    end
    
    -- Buy cheapest first
    if #availableTiles > 0 then
        table.sort(availableTiles, function(a, b) return a.Cost < b.Cost end)
        local target = availableTiles[1]
        
        addLog("remote", string.format("Buying Upgrade: [%s] Cost: %s", target.Name, formatNumberShort(target.Cost)))
        
        if Remotes:FindFirstChild("PurchaseUpgrade") then
            Remotes.PurchaseUpgrade:FireServer(target.Id)
            Remotes.PurchaseUpgrade:FireServer(target.Name)
        end
        if target.Button then silentClick(target.Button, target.Name) end
        return
    end
    
    -- Branch cycler
    local now = tick()
    if myGold >= 5000 and (now - lastBranchSwitch) >= 3.0 then
        lastBranchSwitch = now
        if backBtn and backBtn.Visible then
            silentClick(backBtn, "UpgradesBack")
            return
        end
        if #branchTiles > 0 then
            local targetBranch = branchTiles[branchCycleIndex]
            if targetBranch and targetBranch.Button then
                silentClick(targetBranch.Button, targetBranch.Name)
                branchCycleIndex = (branchCycleIndex % #branchTiles) + 1
            end
        end
    end
end

-- ==========================================================
--  [4] SILENT OFFSCREEN INDEX & GEMS CLAIMER / UPGRADES
-- ==========================================================
local lastIndexCheckTime = 0
local originalIndexPos = nil

local function ensureIndexUIAliveOffscreen()
    local pGui = LocalPlayer:FindFirstChild("PlayerGui")
    local main = pGui and pGui:FindFirstChild("Main")
    if not main then return nil end
    
    local center = main:FindFirstChild("Center")
    local index = (center and center:FindFirstChild("Index")) or main:FindFirstChild("Index", true)
    
    if index and index:IsA("GuiObject") then
        if not originalIndexPos and index.Position.X.Scale < 5 then
            originalIndexPos = index.Position
        end
        index.Visible = true
        index.Position = UDim2.new(999, 0, 999, 0)
        
        -- Lock Position to offscreen permanently so game animations cannot pop it up
        if not index:GetAttribute("OffscreenLocked") then
            index:SetAttribute("OffscreenLocked", true)
            index:GetPropertyChangedSignal("Position"):Connect(function()
                if (Config.AutoIndexUpgrades or Config.AutoClaimIndex) and index.Position.X.Scale < 5 then
                    index.Position = UDim2.new(999, 0, 999, 0)
                end
            end)
        end
        
        -- Find and click the 'Upgrades' sub-tab button silently
        local upgTabBtn = nil
        for _, desc in ipairs(index:GetDescendants()) do
            if desc:IsA("GuiButton") and (string.lower(desc.Name) == "upgrades" or string.lower(desc.Name) == "upgradetab" or string.find(string.lower(desc.Name), "upgrade")) then
                if not desc.Parent or (desc.Parent.Name ~= "Luck" and desc.Parent.Name ~= "RollSpeed" and desc.Parent.Name ~= "Gold" and desc.Parent.Name ~= "Damage") then
                    upgTabBtn = desc
                    break
                end
            elseif desc:IsA("TextLabel") and string.lower(desc.Text) == "upgrades" and desc.Parent and desc.Parent:IsA("GuiButton") then
                upgTabBtn = desc.Parent
                break
            end
        end
        
        if upgTabBtn then
            silentClick(upgTabBtn, "IndexUpgradesSubTab")
            pcall(function()
                if firesignal then
                    firesignal(upgTabBtn.MouseButton1Click)
                    firesignal(upgTabBtn.Activated)
                end
                if upgTabBtn.Activated then upgTabBtn.Activated:Fire() end
            end)
        end
        
        return index
    end
    return nil
end

local function executeIndexUpgrades()
    local now = tick()
    if (now - lastIndexCheckTime) < 1.5 then return end
    lastIndexCheckTime = now
    
    local indexFrame = nil
    pcall(function()
        indexFrame = ensureIndexUIAliveOffscreen()
    end)
    
    local pGui = LocalPlayer:FindFirstChild("PlayerGui")
    local main = pGui and pGui:FindFirstChild("Main")
    if not main then return end
    
    if not indexFrame then
        local center = main:FindFirstChild("Center")
        indexFrame = (center and center:FindFirstChild("Index")) or main:FindFirstChild("Index", true)
    end
    if not indexFrame then return end
    
    -- Keep strictly offscreen
    indexFrame.Visible = true
    indexFrame.Position = UDim2.new(999, 0, 999, 0)
    
    -- Step 1: Claim Index Milestone Rewards (Free Index Gems)
    if Config.AutoClaimIndex then
        local infoHolder = indexFrame:FindFirstChild("InfoHolder")
        local rewards = infoHolder and infoHolder:FindFirstChild("Rewards")
        if rewards then
            for _, btn in ipairs(rewards:GetDescendants()) do
                if btn:IsA("GuiButton") and not string.find(string.lower(btn.Name), "upgrade") then
                    pcall(function()
                        silentClick(btn, "ClaimIndexMilestone")
                    end)
                end
            end
        end
        
        if Remotes:FindFirstChild("ClaimIndexReward") then
            pcall(function() Remotes.ClaimIndexReward:FireServer() end)
        end
    end
    
    -- Step 2: Ensure we switch to the Upgrades tab
    for _, desc in ipairs(indexFrame:GetDescendants()) do
        if desc:IsA("GuiButton") and (desc.Name == "Upgrades" or desc.Name == "UpgradeTab" or desc.Name == "UpgradesTab") then
            silentClick(desc, "IndexUpgradesTab")
            pcall(function()
                if firesignal then
                    firesignal(desc.MouseButton1Click)
                    firesignal(desc.Activated)
                end
                if desc.Activated then desc.Activated:Fire() end
            end)
        end
    end
    
    -- Step 3: Click ALL 4 Upgrade Branches (Luck, RollSpeed, Gold, Damage) & any dynamic branches
    if Config.AutoIndexUpgrades then
        local myGems = getExactGems()
        local listHolder = indexFrame:FindFirstChild("ListHolder")
        local upgradesHolder = (listHolder and listHolder:FindFirstChild("Upgrades")) or indexFrame:FindFirstChild("Upgrades", true)
        
        local branches = {"Luck", "RollSpeed", "Gold", "Damage"}
        
        if upgradesHolder then
            for _, ch in ipairs(upgradesHolder:GetChildren()) do
                if ch:IsA("GuiObject") and not table.find(branches, ch.Name) then
                    table.insert(branches, ch.Name)
                end
            end
        end
        
        -- Iterate through each branch
        for _, branchKey in ipairs(branches) do
            local branchObj = (upgradesHolder and upgradesHolder:FindFirstChild(branchKey)) or indexFrame:FindFirstChild(branchKey, true)
            
            if branchObj then
                -- Find ALL buttons inside this branch container
                local buttonsToClick = {}
                if branchObj:IsA("GuiButton") then table.insert(buttonsToClick, branchObj) end
                for _, desc in ipairs(branchObj:GetDescendants()) do
                    if desc:IsA("GuiButton") then
                        table.insert(buttonsToClick, desc)
                    end
                end
                
                -- Check cost label if present
                local costLabel = branchObj:FindFirstChild("Cost", true) or branchObj:FindFirstChild("CostText", true)
                local costText = costLabel and costLabel:IsA("TextLabel") and costLabel.Text or ""
                local costVal = 0
                if costText ~= "" and string.upper(costText) ~= "MAX" then
                    costVal = parseNumber(costText)
                end
                
                local isMax = string.upper(costText) == "MAX"
                
                if not isMax then
                    -- Click all buttons in the branch
                    for _, btn in ipairs(buttonsToClick) do
                        silentClick(btn, "IndexUpgrade_" .. branchKey)
                        pcall(function()
                            if firesignal then
                                firesignal(btn.MouseButton1Click)
                                firesignal(btn.MouseButton1Down)
                                firesignal(btn.MouseButton1Up)
                                firesignal(btn.Activated)
                            end
                            if btn.Activated then btn.Activated:Fire() end
                        end)
                    end
                    
                    -- Also fire all possible RemoteEvents / RemoteFunctions
                    pcall(function()
                        if Remotes:FindFirstChild("BuyIndexUpgrade") then Remotes.BuyIndexUpgrade:FireServer(branchKey) end
                        if Remotes:FindFirstChild("UpgradeIndex") then Remotes.UpgradeIndex:FireServer(branchKey) end
                        if Remotes:FindFirstChild("IndexUpgrade") then Remotes.IndexUpgrade:FireServer(branchKey) end
                        if Remotes:FindFirstChild("BuyUpgrade") then Remotes.BuyUpgrade:FireServer("Index", branchKey) end
                    end)
                    
                    addLog("upgrade", string.format("💎 Auto-Upgraded Index: [%s] (Cost: %s Gems | Have: %s)", branchKey, costText ~= "" and costText or "Auto", formatNumberShort(myGems)))
                    task.wait(0.1)
                end
            end
        end
    end
end

-- ==========================================================
--  [5] OFFSCREEN HEROES SYNC & AUTO EQUIP BEST
-- ==========================================================
local lastEquipScanTime = 0
local originalBackpackPos = nil

local function ensureHeroesUIAliveOffscreen()
    local pGui = LocalPlayer:FindFirstChild("PlayerGui")
    local main = pGui and pGui:FindFirstChild("Main")
    if not main then return end
    
    local backpack = main:FindFirstChild("Center") and main.Center:FindFirstChild("Backpack")
    if backpack then
        if not originalBackpackPos and backpack.Position.X.Scale < 5 then
            originalBackpackPos = backpack.Position
        end
        backpack.Visible = true
        backpack.Position = UDim2.new(999, 0, 999, 0)
        
        if not backpack:GetAttribute("OffscreenLocked") then
            backpack:SetAttribute("OffscreenLocked", true)
            backpack:GetPropertyChangedSignal("Position"):Connect(function()
                if Config.AutoEquipBest and backpack.Position.X.Scale < 5 then
                    backpack.Position = UDim2.new(999, 0, 999, 0)
                end
            end)
        end
    end
    
    local overlay = main:FindFirstChild("ItemUseOverlay")
    if overlay then
        overlay.Position = UDim2.new(999, 0, 999, 0)
        overlay.Visible = false
        if not overlay:GetAttribute("OffscreenLocked") then
            overlay:SetAttribute("OffscreenLocked", true)
            overlay:GetPropertyChangedSignal("Position"):Connect(function()
                if Config.AutoUseItems and overlay.Position.X.Scale < 5 then
                    overlay.Position = UDim2.new(999, 0, 999, 0)
                end
            end)
        end
    end
end

local NamedRarityWeights = {
    common = 10,
    uncommon = 50,
    rare = 250,
    epic = 1000,
    legendary = 5000,
    mythic = 25000,
    secret = 100000,
    exotic = 250000,
    celestial = 500000,
    godly = 1000000,
    cosmic = 5000000,
    divine = 10000000,
    infinity = 50000000,
    transcendent = 100000000,
    ancient = 500000000,
    exclusive = 1000000000
}

local function extractCardRarityAndInfo(card)
    local info = {
        Card = card,
        CardName = card.Name,
        DisplayName = nil,
        RarityText = nil,
        RarityVal = 0,
        QuantityText = "x1",
        QuantityVal = 1,
        IsEquipped = false,
        Button = card:IsA("GuiButton") and card or card:FindFirstChildWhichIsA("GuiButton", true) or card
    }
    
    -- Attributes check
    for k, v in pairs(card:GetAttributes()) do
        local lk = string.lower(tostring(k))
        if string.find(lk, "rarity") or string.find(lk, "chance") or string.find(lk, "power") then
            if type(v) == "number" and v > info.RarityVal then
                info.RarityVal = v
                info.RarityText = tostring(v)
            elseif type(v) == "string" and not info.RarityText then
                info.RarityText = v
            end
        end
    end
    
    -- Descendants check
    for _, desc in ipairs(card:GetDescendants()) do
        if (desc:IsA("TextLabel") or desc:IsA("TextButton")) and desc.Text ~= "" then
            local cleanText = string.gsub(desc.Text, "<[^>]+>", "")
            cleanText = string.gsub(cleanText, "^%s+", "")
            cleanText = string.gsub(cleanText, "%s+$", "")
            
            if cleanText ~= "" then
                local lowName = string.lower(desc.Name)
                local lowText = string.lower(cleanText)
                
                if (lowName == "heroname" or lowName == "title" or lowName == "name" or lowName == "itemname" or lowName == "petname") and not info.DisplayName then
                    info.DisplayName = cleanText
                end
                
                local denom = string.match(cleanText, "1%s*/%s*([%d%.]+%s*[a-zA-Z]*)") 
                           or string.match(cleanText, "1%s*in%s*([%d%.]+%s*[a-zA-Z]*)")
                           or string.match(cleanText, "1%s*:%s*([%d%.]+%s*[a-zA-Z]*)")
                           or string.match(cleanText, "([%d%.]+%s*[a-zA-Z]*)%s*/%s*1")
                           
                if denom then
                    local num = parseNumber(denom)
                    if num and num > info.RarityVal then
                        info.RarityVal = num
                        info.RarityText = cleanText
                    end
                elseif (lowName == "itemrarity" or lowName == "rarity" or lowName == "chance" or lowName == "itemchance" or lowName == "droprate" or string.find(lowName, "rarity")) then
                    local num = parseNumber(cleanText)
                    if num and num > 0 and num > info.RarityVal then
                        info.RarityVal = num
                        info.RarityText = cleanText
                    end
                end
                
                for nameKey, weight in pairs(NamedRarityWeights) do
                    if string.find(lowText, nameKey) or string.find(lowName, nameKey) then
                        if not info.RarityText or info.RarityVal < weight then
                            info.RarityText = cleanText
                            info.RarityVal = math.max(info.RarityVal, weight)
                        end
                    end
                end
            end
        end
    end
    
    if not info.DisplayName or info.DisplayName == "" then
        info.DisplayName = card.Name
    end
    if not info.RarityText then
        info.RarityText = "1/1"
        info.RarityVal = 1
    end
    
    return info
end

local function isContainerFrame(obj)
    local name = obj.Name
    return name == "Heroes" or name == "Pets" or name == "Equipped" or name == "Tabs" or name == "Grid" 
        or name == "List" or name == "TeamsView" or name == "Backpack" or name == "Content" or name == "Canvas"
        or string.find(name, "Section_") or name == "ScrollingFrame"
end

local function detectMaxEquippedSlots(backpack)
    local maxSlots = 6
    if not backpack then return maxSlots end
    
    for _, desc in ipairs(backpack:GetDescendants()) do
        if desc:IsA("TextLabel") and desc.Text ~= "" then
            local curStr, maxStr = string.match(desc.Text, "(%d+)%s*/%s*(%d+)")
            if curStr and maxStr then
                local m = tonumber(maxStr)
                if m and m >= 1 and m <= 20 then
                    return m
                end
            end
        end
    end
    
    local equippedFolder = backpack:FindFirstChild("Equipped", true)
    if equippedFolder then
        local count = 0
        for _, ch in ipairs(equippedFolder:GetChildren()) do
            if ch:IsA("GuiObject") and not isContainerFrame(ch) then
                count = count + 1
            end
        end
        if count > maxSlots then maxSlots = count end
    end
    
    return maxSlots
end

local function executeSmartEquip()
    local now = tick()
    if (now - lastEquipScanTime) < 2.5 then return end
    lastEquipScanTime = now
    
    pcall(ensureHeroesUIAliveOffscreen)
    
    local pGui = LocalPlayer:FindFirstChild("PlayerGui")
    local main = pGui and pGui:FindFirstChild("Main")
    local backpack = main and main:FindFirstChild("Center") and main.Center:FindFirstChild("Backpack")
    
    if not backpack then return end
    
    local tabs = backpack:FindFirstChild("Tabs")
    local heroesTab = tabs and tabs:FindFirstChild("Heroes")
    local heroesTabBtn = heroesTab and (heroesTab:FindFirstChild("TabButton") or heroesTab:FindFirstChildWhichIsA("GuiButton")) or (backpack:FindFirstChild("HeroesButton"))
    if heroesTabBtn and heroesTabBtn:IsA("GuiButton") then
        silentClick(heroesTabBtn, "OpenHeroesTab")
    end
    
    local maxSlots = detectMaxEquippedSlots(backpack)
    
    -- 1. Scan Equipped Frame
    local equippedCards = {}
    local equippedFolder = backpack:FindFirstChild("Equipped", true)
    if equippedFolder then
        for _, child in ipairs(equippedFolder:GetChildren()) do
            if child:IsA("GuiObject") and not isContainerFrame(child) and (string.find(child.Name, "Hero") or string.find(child.Name, "Template") or child:FindFirstChildWhichIsA("TextLabel", true)) then
                local cInfo = extractCardRarityAndInfo(child)
                cInfo.IsEquipped = true
                table.insert(equippedCards, cInfo)
            end
        end
    end
    
    -- 2. Scan Inventory Frame
    local inventoryCards = {}
    local seenCards = {}
    local heroesGrid = backpack:FindFirstChild("Heroes", true) or (tabs and tabs.Heroes and tabs.Heroes:FindFirstChild("Heroes"))
    local holders = { heroesGrid }
    
    for _, desc in ipairs(backpack:GetDescendants()) do
        if (desc.Name == "Heroes" or desc.Name == "Pets" or desc.Name == "Grid") and (desc:IsA("ScrollingFrame") or desc:IsA("Frame")) and desc ~= equippedFolder then
            if not table.find(holders, desc) then table.insert(holders, desc) end
        end
    end
    
    for _, holder in ipairs(holders) do
        if holder and holder ~= equippedFolder then
            for _, child in ipairs(holder:GetChildren()) do
                if child:IsA("GuiObject") and not isContainerFrame(child) and not seenCards[child] and (string.find(child.Name, "Hero") or string.find(child.Name, "Template") or child:FindFirstChildWhichIsA("TextLabel", true)) then
                    seenCards[child] = true
                    local cInfo = extractCardRarityAndInfo(child)
                    cInfo.IsEquipped = false
                    table.insert(inventoryCards, cInfo)
                end
            end
        end
    end
    
    -- Sort inventory descending (best first)
    table.sort(inventoryCards, function(a, b) return a.RarityVal > b.RarityVal end)
    -- Sort equipped ascending (weakest first)
    table.sort(equippedCards, function(a, b) return a.RarityVal < b.RarityVal end)
    
    -- 3. Check for Swaps: Replace weaker equipped hero with stronger inventory hero
    local swapped = false
    if #equippedCards > 0 and #inventoryCards > 0 then
        for _, strongHero in ipairs(inventoryCards) do
            local weakEquipped = equippedCards[1]
            if weakEquipped and strongHero.RarityVal > weakEquipped.RarityVal then
                addLog("detect", string.format("🔄 Swapping: Unequip [%s] ➔ Equip [%s]...", weakEquipped.RarityText, strongHero.RarityText))
                
                -- Unequip weak card
                if weakEquipped.Button then
                    silentClick(weakEquipped.Button, "UnequipWeakHero")
                    task.wait(0.08)
                end
                
                -- Equip strong card
                if strongHero.Button then
                    silentClick(strongHero.Button, "EquipStrongHero")
                    task.wait(0.08)
                end
                
                if Remotes:FindFirstChild("EquipHero") then
                    Remotes.EquipHero:FireServer(strongHero.Card.Name)
                    Remotes.EquipHero:FireServer(strongHero.Card)
                end
                
                table.remove(equippedCards, 1)
                table.insert(equippedCards, strongHero)
                table.sort(equippedCards, function(a, b) return a.RarityVal < b.RarityVal end)
                swapped = true
            end
        end
    end
    
    -- If equipped has fewer cards than maxSlots, equip top candidates
    if #equippedCards < maxSlots and #inventoryCards > 0 then
        local targetCount = math.min(#inventoryCards, maxSlots)
        addLog("detect", string.format("Equipping top %d best heroes (Slots: %d)...", targetCount, maxSlots))
        for i = 1, targetCount do
            local hero = inventoryCards[i]
            if hero.Button then
                silentClick(hero.Button, "HeroCard_" .. tostring(i))
                task.wait(0.06)
            end
            if Remotes:FindFirstChild("EquipHero") then
                Remotes.EquipHero:FireServer(hero.Card.Name)
                Remotes.EquipHero:FireServer(hero.Card)
                Remotes.EquipHero:FireServer(i, hero.Card.Name)
            end
            if Remotes:FindFirstChild("EquipPet") then
                Remotes.EquipPet:FireServer(hero.Card.Name)
                Remotes.EquipPet:FireServer(hero.Card)
            end
        end
    end
    
    if swapped then
        addLog("success", "Team updated with top heroes!")
    end
end

-- ==========================================================
--  [5b] AUTO USE POTIONS, BATTERIES & CONSUMABLES (NO POPUPS)
-- ==========================================================
local lastItemUseScan = 0
local function executeAutoUseItems()
    local now = tick()
    if (now - lastItemUseScan) < 4.0 then return end
    lastItemUseScan = now
    
    local pGui = LocalPlayer:FindFirstChild("PlayerGui")
    local main = pGui and pGui:FindFirstChild("Main")
    if not main then return end
    
    -- Check if active potion / boost timers in Top HUD are STILL RUNNING
    local topFrame = main:FindFirstChild("Top")
    local hasRunningPotionBoost = false
    local hasRunningBatteryBoost = false
    
    if topFrame then
        for _, desc in ipairs(topFrame:GetDescendants()) do
            if desc:IsA("TextLabel") and desc.Visible and desc.Text ~= "" then
                local text = desc.Text
                local hasTime = string.find(text, "%d+m") or string.find(text, "%d+s")
                if hasTime and text ~= "0s" and text ~= "0m" then
                    hasRunningPotionBoost = true
                    hasRunningBatteryBoost = true
                end
            end
        end
    end
    
    -- ONLY use potions if current boost has completely expired / ran out!
    if hasRunningPotionBoost and hasRunningBatteryBoost then
        return
    end
    
    local backpack = main:FindFirstChild("Center") and main.Center:FindFirstChild("Backpack")
    if backpack then
        pcall(ensureHeroesUIAliveOffscreen)
        
        local tabs = backpack:FindFirstChild("Tabs")
        local itemsTab = tabs and tabs:FindFirstChild("Items")
        local itemsBtn = backpack:FindFirstChild("ItemsButton") or (tabs and tabs:FindFirstChild("ItemsButton")) or (backpack:FindFirstChild("Items", true))
        if itemsBtn and itemsBtn:IsA("GuiButton") then
            silentClick(itemsBtn, "OpenItemsTab")
            task.wait(0.12)
        end
        
        local list = itemsTab and itemsTab:FindFirstChild("List")
        if list then
            local sectionsToUse = {}
            if not hasRunningPotionBoost then table.insert(sectionsToUse, "Section_Potions") end
            if not hasRunningBatteryBoost then table.insert(sectionsToUse, "Section_Batteries") end
            
            for _, secName in ipairs(sectionsToUse) do
                local sec = list:FindFirstChild(secName)
                local grid = sec and sec:FindFirstChild("Grid")
                if grid then
                    for _, itemCard in ipairs(grid:GetChildren()) do
                        if itemCard:IsA("GuiObject") and not isContainerFrame(itemCard) then
                            local clickTarget = itemCard:IsA("GuiButton") and itemCard or itemCard:FindFirstChildWhichIsA("GuiButton", true) or itemCard
                            if clickTarget then
                                -- Keep overlay offscreen BEFORE clicking to prevent popups
                                local overlay = main:FindFirstChild("ItemUseOverlay")
                                if overlay then
                                    overlay.Position = UDim2.new(999, 0, 999, 0)
                                    overlay.Visible = false
                                end
                                
                                silentClick(clickTarget, "OpenItemUseOverlay")
                                task.wait(0.12)
                                
                                if overlay then
                                    overlay.Position = UDim2.new(999, 0, 999, 0)
                                    local panel = overlay:FindFirstChild("Panel")
                                    local buttons = panel and panel:FindFirstChild("Buttons")
                                    if buttons then
                                        local useBtn = buttons:FindFirstChild("Use3") or buttons:FindFirstChild("Use1") or buttons:FindFirstChild("UseMax") or buttons:FindFirstChildWhichIsA("GuiButton", true)
                                        if useBtn then
                                            silentClick(useBtn, "UseItemBtn")
                                            addLog("loot", string.format("⚡ Auto-Used Expired Boost: [%s] (%s)!", secName:gsub("Section_", ""), useBtn.Name))
                                            task.wait(0.1)
                                        end
                                    end
                                    overlay.Visible = false
                                    overlay.Position = UDim2.new(999, 0, 999, 0)
                                end
                            end
                        end
                    end
                end
            end
        end
    end
end

-- ==========================================================
--  [5c] AUTO WORLD BOSS COMBAT & RESUME
-- ==========================================================
local lastBossAttackTime = 0

local function isLiveBossMonster(mob)
    if not mob or not mob:IsA("Model") or not mob:IsDescendantOf(Workspace) then
        return false, nil
    end
    
    local root = mob:FindFirstChild("HumanoidRootPart") or mob.PrimaryPart or mob:FindFirstChildWhichIsA("BasePart")
    if not root then return false, nil end
    
    local hum = mob:FindFirstChildOfClass("Humanoid")
    local hpAttr = mob:GetAttribute("Health") or mob:GetAttribute("HP")
    local isBossAttr = mob:GetAttribute("IsBoss") == true or mob:GetAttribute("Boss") == true
    
    local hasHealth = false
    if hum and hum.Health > 0 then
        hasHealth = true
    elseif hpAttr and tonumber(hpAttr) and tonumber(hpAttr) > 0 then
        hasHealth = true
    end
    
    -- Check for BillboardGui showing HP or Boss
    local bg = mob:FindFirstChildWhichIsA("BillboardGui", true)
    if bg and bg.Enabled ~= false then
        for _, lbl in ipairs(bg:GetDescendants()) do
            if lbl:IsA("TextLabel") and lbl.Visible and lbl.Text ~= "" then
                local lowT = string.lower(lbl.Text)
                if string.find(lowT, "hp") or string.find(lowT, "/") or string.find(lowT, "%d+") then
                    hasHealth = true
                end
                if string.find(lowT, "boss") then
                    isBossAttr = true
                end
            end
        end
    end
    
    -- If there's absolutely no humanoid and no health, it's just static map arena geometry!
    if not hasHealth and not isBossAttr then
        return false, nil
    end
    
    local nameLow = string.lower(mob.Name)
    local parentNameLow = mob.Parent and string.lower(mob.Parent.Name) or ""
    
    local isBossCandidate = isBossAttr or (hum and hum.MaxHealth >= 25000)
    
    local bossKeywords = {
        "boss", "worldboss", "cerberus", "golem", "reaper", "dragon", "demon", 
        "titan", "king", "lord", "champion", "overlord", "behemoth", 
        "void", "guardian", "super", "megalodon", "hydra", "serpent"
    }
    
    for _, kw in ipairs(bossKeywords) do
        if string.find(nameLow, kw) or string.find(parentNameLow, kw) then
            isBossCandidate = true
            break
        end
    end
    
    if isBossCandidate and hasHealth then
        return true, root
    end
    
    return false, nil
end

local function findActiveWorldBoss()
    local wbFolder = Workspace:FindFirstChild("Worldboss") or Workspace:FindFirstChild("WorldBoss") or Workspace:FindFirstChild("Boss") or Workspace:FindFirstChild("Bosses")
    if wbFolder then
        for _, child in ipairs(wbFolder:GetChildren()) do
            if child:IsA("Model") then
                local isBoss, bRoot = isLiveBossMonster(child)
                if isBoss and bRoot then
                    return child, bRoot, "Worldboss"
                end
            end
        end
    end
    
    local enemyFolder = Workspace:FindFirstChild("EnemyRender") or Workspace:FindFirstChild("Enemies")
    if enemyFolder then
        for _, child in ipairs(enemyFolder:GetChildren()) do
            if child:IsA("Model") then
                local isBoss, bRoot = isLiveBossMonster(child)
                if isBoss and bRoot then
                    return child, bRoot, "EnemyRender"
                end
            end
        end
    end
    
    return nil, nil, nil
end

local function executeAutoBoss()
    local boss, bRoot, bType = findActiveWorldBoss()
    
    -- If a LIVE boss actually exists:
    if boss and bRoot and bRoot:IsDescendantOf(Workspace) and not isZoneTeleporting then
        if not isFightingBoss then
            isFightingBoss = true
            lootPauseUntil = tick() + 99999
            addLog("zone", string.format("👹 World Boss [%s] Spawned! Teleporting to Boss...", boss.Name))
            
            -- Teleport ONCE to boss position when it spawns
            if RootPart then
                local targetCFrame = CFrame.new(bRoot.Position + Vector3.new(0, 10, 6), bRoot.Position)
                RootPart.CFrame = targetCFrame
                RootPart.AssemblyLinearVelocity = Vector3.zero
            end
        end
        
        -- Attack while boss is alive
        if RootPart and Humanoid and Humanoid.Health > 0 then
            local now = tick()
            if (now - lastBossAttackTime) >= 0.2 then
                lastBossAttackTime = now
                pcall(function()
                    if Remotes:FindFirstChild("DamageEnemy") then Remotes.DamageEnemy:FireServer(boss) end
                    if Remotes:FindFirstChild("Attack") then Remotes.Attack:FireServer(boss) end
                    if Remotes:FindFirstChild("Hit") then Remotes.Hit:FireServer(boss) end
                    if Remotes:FindFirstChild("Combat") then Remotes.Combat:FireServer(boss) end
                    if Remotes:FindFirstChild("AttackBoss") then Remotes.AttackBoss:FireServer(boss) end
                    if Remotes:FindFirstChild("WorldBossDamage") then Remotes.WorldBossDamage:FireServer(boss) end
                end)
            end
        end
    elseif isFightingBoss and (boss == nil or not boss:IsDescendantOf(Workspace)) then
        -- Boss defeated or despawned: Return ONCE to farm zone
        isFightingBoss = false
        lootPauseUntil = tick() + 2.0
        addLog("success", "👑 World Boss Defeated! Teleporting back to farm...")
        
        if Config.AutoProgressZone then
            teleportToHighestUnlockedZone()
        else
            teleportToZoneSafely(Config.CurrentFarmZone)
        end
    end
end

-- ==========================================================
--  [6] SMART AUTO PRESTIGE
-- ==========================================================
local lastPrestigeAttempt = 0
local function executeSmartPrestige()
    local curLvl, reqLvl = getLevelInfo()
    local now = tick()
    
    if curLvl >= reqLvl and reqLvl > 0 and (now - lastPrestigeAttempt) >= 10 then
        lastPrestigeAttempt = now
        addLog("success", string.format("Level %d reached! Triggering Prestige...", curLvl))
        
        if Remotes:FindFirstChild("PrestigeRequested") then
            Remotes.PrestigeRequested:FireServer()
        end
        
        local pGui = LocalPlayer:FindFirstChild("PlayerGui")
        local prestigeBtn = pGui and pGui:FindFirstChild("Main") and pGui.Main:FindFirstChild("Center") and pGui.Main.Center:FindFirstChild("Prestige") and pGui.Main.Center.Prestige:FindFirstChild("Prestige")
        if prestigeBtn then silentClick(prestigeBtn, "PrestigeButton") end
    end
    
    pcall(function()
        local prestigeUpgradesList = {
            "Prestige Roll Speed I", "Prestige Gold I", "Prestige Gold II",
            "Prestige XP I", "Hero Atk Speed I", "Hero Atk Speed II",
            "Prestige Luck I", "Prestige Luck II", "Prestige Luck III",
            "Prestige Damage I", "Prestige Damage II", "Prestige Damage III"
        }
        for _, uName in ipairs(prestigeUpgradesList) do
            if Remotes:FindFirstChild("PurchasePrestigeUpgrade") then
                Remotes.PurchasePrestigeUpgrade:FireServer(uName)
                Remotes.PurchasePrestigeUpgrade:FireServer(uName:gsub("%s+", ""))
            end
        end
    end)
end

-- ==========================================================
--  [7] SPEED ROLL & REWARDS CLAIMER
-- ==========================================================
local function executeSpeedRoll()
    if Remotes:FindFirstChild("Roll") then
        if Remotes.Roll:IsA("RemoteFunction") then
            task.spawn(function() pcall(function() Remotes.Roll:InvokeServer() end) end)
        elseif Remotes.Roll:IsA("RemoteEvent") then
            Remotes.Roll:FireServer()
        end
    end
    if Remotes:FindFirstChild("SetAutoRoll") then
        Remotes.SetAutoRoll:FireServer(true)
    end
end

local function executeClaimAllRewards()
    pcall(function()
        local pGui = LocalPlayer:FindFirstChild("PlayerGui")
        local main = pGui and pGui:FindFirstChild("Main")
        local center = main and main:FindFirstChild("Center")
        
        local offlineFrame = center and center:FindFirstChild("Offline")
        if offlineFrame then
            local claimBtn = offlineFrame:FindFirstChild("Claim", true) or (offlineFrame:IsA("GuiButton") and offlineFrame)
            if claimBtn and claimBtn:IsA("GuiButton") then
                silentClick(claimBtn, "OfflineClaim")
            end
        end
        
        local dailyFrame = center and center:FindFirstChild("Daily")
        if dailyFrame then
            local dailyClaim = dailyFrame:FindFirstChild("Claim", true) or dailyFrame:FindFirstChildWhichIsA("GuiButton", true)
            if dailyClaim then silentClick(dailyClaim, "DailyClaim") end
        end
        
        if Remotes:FindFirstChild("ClaimOfflineRewards") then Remotes.ClaimOfflineRewards:InvokeServer() end
        if Remotes:FindFirstChild("ClaimDailyReward") then Remotes.ClaimDailyReward:InvokeServer() end
    end)
end

-- ==========================================================
--  HEROES RNG MAIN EXECUTION (GUARDED BY KEY SYSTEM)
-- ==========================================================
local isHeroesRNGStarted = false
local function startHeroesRNGMain()
    if isHeroesRNGStarted then return end
    isHeroesRNGStarted = true
    
    -- ==========================================================
    --  BACKGROUND WORKER LOOPS
    -- ==========================================================
task.spawn(function()
    while true do
        if Config.AutoCollectLoot then
            pcall(executeSmartLootCollection)
        end
        task.wait(0.12)
    end
end)

task.spawn(function()
    while true do
        if Config.AutoUpgrade then pcall(executeSmartUpgrades) end
        task.wait(Config.UpgradeDelay)
    end
end)

task.spawn(function()
    while true do
        if Config.AutoUnlockMaps then pcall(executeZoneUnlocks) end
        task.wait(3.0)
    end
end)

task.spawn(function()
    while true do
        if Config.AutoProgressZone then
            pcall(function()
                local highestUnlocked, nextLocked, myGold, currentStanding = getProgressionState()
                if highestUnlocked and currentStanding and currentStanding.Order < highestUnlocked.Order then
                    addLog("zone", string.format("🚀 Auto-Progressing: Player in [%s] -> Teleporting to Highest [%s] (#%02d)!", currentStanding.Name, highestUnlocked.Name, highestUnlocked.Order))
                    teleportToZoneSafely(highestUnlocked.Key, highestUnlocked.Name)
                end
            end)
        end
        task.wait(4.0)
    end
end)

task.spawn(function()
    while true do
        if Config.AutoIndexUpgrades or Config.AutoClaimIndex then pcall(executeIndexUpgrades) end
        task.wait(2.5)
    end
end)

task.spawn(function()
    while true do
        if Config.AutoPrestige then pcall(executeSmartPrestige) end
        task.wait(3.0)
    end
end)

task.spawn(function()
    while true do
        if Config.AutoEquipBest then pcall(executeSmartEquip) end
        task.wait(3.0)
    end
end)

task.spawn(function()
    while true do
        if Config.AutoUseItems then pcall(executeAutoUseItems) end
        task.wait(4.0)
    end
end)

task.spawn(function()
    while true do
        if Config.AutoBoss then pcall(executeAutoBoss) end
        task.wait(0.25)
    end
end)

task.spawn(function()
    while true do
        if Config.SpeedRoll then
            pcall(executeSpeedRoll)
            task.wait(Config.SpeedRollDelay)
        else
            task.wait(0.5)
        end
    end
end)

task.spawn(function()
    while true do
        if Config.AutoClaimRewards then pcall(executeClaimAllRewards) end
        task.wait(1.5)
    end
end)

-- Movement Handlers
RunService.Stepped:Connect(function()
    if Config.Noclip and Character then
        for _, part in pairs(Character:GetDescendants()) do
            if part:IsA("BasePart") and part.CanCollide then
                part.CanCollide = false
            end
        end
    end
end)

RunService.Heartbeat:Connect(function()
    if Character and Humanoid then
        if Config.WalkSpeed then Humanoid.WalkSpeed = Config.WalkSpeedVal end
        if Config.JumpPower then Humanoid.UseJumpPower = true Humanoid.JumpPower = Config.JumpPowerVal end
    end
end)

UserInputService.JumpRequest:Connect(function()
    if Config.InfJump and Character and Humanoid then
        Humanoid:ChangeState("Jumping")
    end
end)

-- Fly System
local flyBV, flyBG
RunService.RenderStepped:Connect(function()
    if Config.Fly and RootPart and Humanoid then
        if not flyBV or not flyBG then
            flyBV = Instance.new("BodyVelocity")
            flyBV.Velocity = Vector3.new(0, 0, 0)
            flyBV.MaxForce = Vector3.new(9e9, 9e9, 9e9)
            flyBV.Parent = RootPart
            
            flyBG = Instance.new("BodyGyro")
            flyBG.MaxTorque = Vector3.new(9e9, 9e9, 9e9)
            flyBG.CFrame = RootPart.CFrame
            flyBG.Parent = RootPart
        end
        local cam = Workspace.CurrentCamera
        local moveDir = Humanoid.MoveDirection
        if moveDir.Magnitude > 0 then
            flyBV.Velocity = cam.CFrame:VectorToWorldSpace(Vector3.new(moveDir.X, 0, moveDir.Z)) * Config.FlySpeed
        else
            flyBV.Velocity = Vector3.new(0, 0, 0)
        end
        flyBG.CFrame = cam.CFrame
    else
        if flyBV then flyBV:Destroy() flyBV = nil end
        if flyBG then flyBG:Destroy() flyBG = nil end
    end
end)

-- ==========================================================
--  NATIVE ZERO-LAG DELTA MOBILE & PC GUI
-- ==========================================================

pcall(function()
    local old = getSafeParent():FindFirstChild("HeroesRNG_MasterSuite")
    if old then old:Destroy() end
end)

ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "HeroesRNG_MasterSuite"
ScreenGui.ResetOnSpawn = false
ScreenGui.DisplayOrder = 999999
ScreenGui.IgnoreGuiInset = true
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
ScreenGui.Parent = getSafeParent()

-- Floating Mobile 👑 Widget
local MobileToggle = Instance.new("ImageButton")
MobileToggle.Name = "MobileToggleWidget"
MobileToggle.Size = UDim2.new(0, 50, 0, 50)
MobileToggle.Position = UDim2.new(0, 16, 0.45, 0)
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
MobileToggleIcon.TextSize = 25
MobileToggleIcon.Font = Enum.Font.GothamBold
MobileToggleIcon.TextColor3 = Color3.fromRGB(255, 255, 255)
MobileToggleIcon.ZIndex = 101
MobileToggleIcon.Parent = MobileToggle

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
MainWindow.Size = UDim2.new(0, 520, 0, 310)
MainWindow.Position = UDim2.new(0.5, -260, 0.5, -155)
MainWindow.BackgroundColor3 = Color3.fromRGB(15, 17, 26)
MainWindow.BorderSizePixel = 0
MainWindow.ClipsDescendants = true
MainWindow.Visible = true
MainWindow.ZIndex = 50
MainWindow.Parent = ScreenGui

local MainCorner = Instance.new("UICorner")
MainCorner.CornerRadius = UDim.new(0, 12)
MainCorner.Parent = MainWindow

local MainStroke = Instance.new("UIStroke")
MainStroke.Color = Color3.fromRGB(255, 75, 90)
MainStroke.Thickness = 1.5
MainStroke.Parent = MainWindow

local isDraggingWindow, dragWindowStart, windowStartPos
MainWindow.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        if input.Position.Y <= MainWindow.AbsolutePosition.Y + 40 then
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

MobileToggle.MouseButton1Click:Connect(function()
    MainWindow.Visible = not MainWindow.Visible
end)

-- Top Header Bar
local Header = Instance.new("Frame")
Header.Name = "Header"
Header.Size = UDim2.new(1, 0, 0, 38)
Header.BackgroundColor3 = Color3.fromRGB(22, 25, 38)
Header.BorderSizePixel = 0
Header.ZIndex = 51
Header.Parent = MainWindow

local HeaderCorner = Instance.new("UICorner")
HeaderCorner.CornerRadius = UDim.new(0, 12)
HeaderCorner.Parent = Header

local TitleLabel = Instance.new("TextLabel")
TitleLabel.Size = UDim2.new(0, 350, 1, 0)
TitleLabel.Position = UDim2.new(0, 12, 0, 0)
TitleLabel.BackgroundTransparency = 1
TitleLabel.Text = "👑 HEROES RNG  <font color='#ff4b5a'>[SMART LOOT & MAPS]</font>"
TitleLabel.RichText = true
TitleLabel.Font = Enum.Font.GothamBold
TitleLabel.TextSize = 13
TitleLabel.TextColor3 = Color3.fromRGB(240, 240, 245)
TitleLabel.TextXAlignment = Enum.TextXAlignment.Left
TitleLabel.ZIndex = 52
TitleLabel.Parent = Header

local CloseBtn = Instance.new("TextButton")
CloseBtn.Size = UDim2.new(0, 28, 0, 28)
CloseBtn.Position = UDim2.new(1, -34, 0, 5)
CloseBtn.BackgroundColor3 = Color3.fromRGB(35, 38, 55)
CloseBtn.Text = "✕"
CloseBtn.Font = Enum.Font.GothamBold
CloseBtn.TextSize = 13
CloseBtn.TextColor3 = Color3.fromRGB(255, 100, 100)
CloseBtn.ZIndex = 52
CloseBtn.Parent = Header

local CloseCorner = Instance.new("UICorner")
CloseCorner.CornerRadius = UDim.new(0, 6)
CloseCorner.Parent = CloseBtn

CloseBtn.MouseButton1Click:Connect(function()
    MainWindow.Visible = false
end)

-- Live Status Bar
local StatusBar = Instance.new("Frame")
StatusBar.Name = "StatusBar"
StatusBar.Size = UDim2.new(1, -16, 0, 20)
StatusBar.Position = UDim2.new(0, 8, 0, 40)
StatusBar.BackgroundColor3 = Color3.fromRGB(18, 20, 30)
StatusBar.BorderSizePixel = 0
StatusBar.ZIndex = 51
StatusBar.Parent = MainWindow

local StatusCorner = Instance.new("UICorner")
StatusCorner.CornerRadius = UDim.new(0, 6)
StatusCorner.Parent = StatusBar

StatusText = Instance.new("TextLabel")
StatusText.Size = UDim2.new(1, -10, 1, 0)
StatusText.Position = UDim2.new(0, 5, 0, 0)
StatusText.BackgroundTransparency = 1
StatusText.RichText = true
StatusText.Text = "🟡 <b>Gold:</b> 0  |  📍 <b>Zone:</b> Loading...  |  🗺️ <b>Next:</b> ..."
StatusText.Font = Enum.Font.GothamMedium
StatusText.TextSize = 10
StatusText.TextColor3 = Color3.fromRGB(240, 240, 245)
StatusText.TextXAlignment = Enum.TextXAlignment.Left
StatusText.ZIndex = 52
StatusText.Parent = StatusBar

-- Sidebar
local Sidebar = Instance.new("Frame")
Sidebar.Name = "Sidebar"
Sidebar.Size = UDim2.new(0, 125, 1, -66)
Sidebar.Position = UDim2.new(0, 8, 0, 62)
Sidebar.BackgroundColor3 = Color3.fromRGB(20, 22, 34)
Sidebar.BorderSizePixel = 0
Sidebar.ZIndex = 51
Sidebar.Parent = MainWindow

local SidebarCorner = Instance.new("UICorner")
SidebarCorner.CornerRadius = UDim.new(0, 8)
SidebarCorner.Parent = Sidebar

local SidebarList = Instance.new("UIListLayout")
SidebarList.Padding = UDim.new(0, 3)
SidebarList.SortOrder = Enum.SortOrder.LayoutOrder
SidebarList.Parent = Sidebar

local SidebarPad = Instance.new("UIPadding")
SidebarPad.PaddingTop = UDim.new(0, 4)
SidebarPad.PaddingLeft = UDim.new(0, 4)
SidebarPad.PaddingRight = UDim.new(0, 4)
SidebarPad.Parent = Sidebar

-- Content Container
local ContentContainer = Instance.new("Frame")
ContentContainer.Name = "ContentContainer"
ContentContainer.Size = UDim2.new(1, -145, 1, -66)
ContentContainer.Position = UDim2.new(0, 137, 0, 62)
ContentContainer.BackgroundTransparency = 1
ContentContainer.ZIndex = 51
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
    tabFrame.ZIndex = 52
    tabFrame.Parent = ContentContainer
    
    local layout = Instance.new("UIListLayout")
    layout.Padding = UDim.new(0, 5)
    layout.SortOrder = Enum.SortOrder.LayoutOrder
    layout.Parent = tabFrame
    
    local pad = Instance.new("UIPadding")
    pad.PaddingRight = UDim.new(0, 5)
    pad.PaddingBottom = UDim.new(0, 8)
    pad.Parent = tabFrame
    
    local tabBtn = Instance.new("TextButton")
    tabBtn.Name = tabName .. "Btn"
    tabBtn.Size = UDim2.new(1, 0, 0, 28)
    tabBtn.BackgroundColor3 = (layoutOrder == 1) and Color3.fromRGB(255, 75, 90) or Color3.fromRGB(26, 29, 44)
    tabBtn.Text = icon .. "  " .. tabName
    tabBtn.Font = Enum.Font.GothamMedium
    tabBtn.TextSize = 10
    tabBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
    tabBtn.LayoutOrder = layoutOrder
    tabBtn.ZIndex = 52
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

-- UI Helpers
local function createSection(parent, title)
    local sec = Instance.new("Frame")
    sec.Size = UDim2.new(1, 0, 0, 18)
    sec.BackgroundTransparency = 1
    sec.ZIndex = 53
    sec.Parent = parent
    
    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.new(1, 0, 1, 0)
    lbl.BackgroundTransparency = 1
    lbl.Text = string.upper(title)
    lbl.Font = Enum.Font.GothamBold
    lbl.TextSize = 9
    lbl.TextColor3 = Color3.fromRGB(255, 120, 130)
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.ZIndex = 53
    lbl.Parent = sec
    return sec
end

local function createLabel(parent, text)
    local frame = Instance.new("Frame")
    frame.Size = UDim2.new(1, 0, 0, 48)
    frame.BackgroundColor3 = Color3.fromRGB(22, 25, 38)
    frame.ZIndex = 53
    frame.Parent = parent
    
    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 6)
    corner.Parent = frame

    local stroke = Instance.new("UIStroke")
    stroke.Color = Color3.fromRGB(45, 48, 70)
    stroke.Thickness = 1
    stroke.Parent = frame
    
    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.new(1, -16, 1, -8)
    lbl.Position = UDim2.new(0, 8, 0, 4)
    lbl.BackgroundTransparency = 1
    lbl.RichText = true
    lbl.Text = text or ""
    lbl.Font = Enum.Font.GothamMedium
    lbl.TextSize = 10
    lbl.TextColor3 = Color3.fromRGB(220, 225, 240)
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.TextYAlignment = Enum.TextYAlignment.Center
    lbl.ZIndex = 54
    lbl.Parent = frame
    return lbl
end

local function createToggle(parent, title, defaultVal, callback)
    local frame = Instance.new("Frame")
    frame.Size = UDim2.new(1, 0, 0, 30)
    frame.BackgroundColor3 = Color3.fromRGB(22, 25, 38)
    frame.ZIndex = 53
    frame.Parent = parent
    
    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 6)
    corner.Parent = frame
    
    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.new(1, -50, 1, 0)
    lbl.Position = UDim2.new(0, 8, 0, 0)
    lbl.BackgroundTransparency = 1
    lbl.Text = title
    lbl.Font = Enum.Font.Gotham
    lbl.TextSize = 10
    lbl.TextColor3 = Color3.fromRGB(230, 230, 235)
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.ZIndex = 54
    lbl.Parent = frame
    
    local toggleBtn = Instance.new("TextButton")
    toggleBtn.Size = UDim2.new(0, 34, 0, 18)
    toggleBtn.Position = UDim2.new(1, -40, 0.5, -9)
    toggleBtn.BackgroundColor3 = defaultVal and Color3.fromRGB(46, 213, 115) or Color3.fromRGB(45, 48, 65)
    toggleBtn.Text = ""
    toggleBtn.ZIndex = 54
    toggleBtn.Parent = frame
    
    local btnCorner = Instance.new("UICorner")
    btnCorner.CornerRadius = UDim.new(1, 0)
    btnCorner.Parent = toggleBtn
    
    local indicator = Instance.new("Frame")
    indicator.Size = UDim2.new(0, 12, 0, 12)
    indicator.Position = defaultVal and UDim2.new(1, -15, 0.5, -6) or UDim2.new(0, 3, 0.5, -6)
    indicator.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
    indicator.ZIndex = 55
    indicator.Parent = toggleBtn
    
    local indCorner = Instance.new("UICorner")
    indCorner.CornerRadius = UDim.new(1, 0)
    indCorner.Parent = indicator
    
    local state = defaultVal
    toggleBtn.MouseButton1Click:Connect(function()
        state = not state
        toggleBtn.BackgroundColor3 = state and Color3.fromRGB(46, 213, 115) or Color3.fromRGB(45, 48, 65)
        indicator.Position = state and UDim2.new(1, -15, 0.5, -6) or UDim2.new(0, 3, 0.5, -6)
        addLog("info", string.format("Toggle [%s] = %s", title, tostring(state)))
        callback(state)
    end)
    return frame
end

local function createSlider(parent, title, min, max, defaultVal, suffix, callback)
    local frame = Instance.new("Frame")
    frame.Size = UDim2.new(1, 0, 0, 38)
    frame.BackgroundColor3 = Color3.fromRGB(22, 25, 38)
    frame.ZIndex = 53
    frame.Parent = parent
    
    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 6)
    corner.Parent = frame
    
    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.new(1, -60, 0, 16)
    lbl.Position = UDim2.new(0, 8, 0, 2)
    lbl.BackgroundTransparency = 1
    lbl.Text = title
    lbl.Font = Enum.Font.Gotham
    lbl.TextSize = 10
    lbl.TextColor3 = Color3.fromRGB(230, 230, 235)
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.ZIndex = 54
    lbl.Parent = frame
    
    local valLbl = Instance.new("TextLabel")
    valLbl.Size = UDim2.new(0, 50, 0, 16)
    valLbl.Position = UDim2.new(1, -55, 0, 2)
    valLbl.BackgroundTransparency = 1
    valLbl.Text = tostring(defaultVal) .. (suffix or "")
    valLbl.Font = Enum.Font.GothamBold
    valLbl.TextSize = 10
    valLbl.TextColor3 = Color3.fromRGB(255, 75, 90)
    valLbl.TextXAlignment = Enum.TextXAlignment.Right
    valLbl.ZIndex = 54
    valLbl.Parent = frame
    
    local sliderBar = Instance.new("Frame")
    sliderBar.Size = UDim2.new(1, -16, 0, 5)
    sliderBar.Position = UDim2.new(0, 8, 0, 24)
    sliderBar.BackgroundColor3 = Color3.fromRGB(40, 43, 60)
    sliderBar.ZIndex = 54
    sliderBar.Parent = frame
    
    local barCorner = Instance.new("UICorner")
    barCorner.CornerRadius = UDim.new(1, 0)
    barCorner.Parent = sliderBar
    
    local fill = Instance.new("Frame")
    local initRatio = math.clamp((defaultVal - min) / (max - min), 0, 1)
    fill.Size = UDim2.new(initRatio, 0, 1, 0)
    fill.BackgroundColor3 = Color3.fromRGB(255, 75, 90)
    fill.ZIndex = 55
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
    btn.Size = UDim2.new(1, 0, 0, 28)
    btn.BackgroundColor3 = Color3.fromRGB(28, 31, 48)
    btn.Text = title
    btn.Font = Enum.Font.GothamMedium
    btn.TextSize = 10
    btn.TextColor3 = Color3.fromRGB(255, 255, 255)
    btn.ZIndex = 53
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
--  PAGES SETUP
-- ==========================================================

-- TAB 1: ⬆️ AUTO UPGRADES
local UpgradePage = createTab("Auto Upgrades", "⬆️", 1)
createSection(UpgradePage, "Branch-Aware Upgrades (Combat, Loot, Player)")

createToggle(UpgradePage, "⚡ Auto Upgrade (Mura Muna Pataas)", Config.AutoUpgrade, function(v)
    Config.AutoUpgrade = v
end)

createSlider(UpgradePage, "Upgrade Speed Delay", 2, 20, math.floor(Config.UpgradeDelay * 10), "s/10", function(v)
    Config.UpgradeDelay = v / 10
end)

createSection(UpgradePage, "Prestige & Prestige Tree Upgrades")

createToggle(UpgradePage, "👑 Auto Prestige & Spend Tokens", Config.AutoPrestige, function(v)
    Config.AutoPrestige = v
end)

createToggle(UpgradePage, "🎁 Auto Claim Offline & Index Rewards", Config.AutoClaimRewards, function(v)
    Config.AutoClaimRewards = v
end)

createButton(UpgradePage, "⚡ Force Buy Cheapest Upgrade Now", function()
    executeSmartUpgrades()
end)

createSection(UpgradePage, "💎 Index Upgrades & Milestone Gems")

createToggle(UpgradePage, "💎 Auto Buy Index Upgrades (Luck > Speed > Gold > Dmg)", Config.AutoIndexUpgrades, function(v)
    Config.AutoIndexUpgrades = v
    if v then executeIndexUpgrades() end
end)

createToggle(UpgradePage, "🎁 Auto Claim Discovered Index Gems", Config.AutoClaimIndex, function(v)
    Config.AutoClaimIndex = v
    if v then executeIndexUpgrades() end
end)

createButton(UpgradePage, "💎 Force Buy Index Upgrades & Claim Gems Now", function()
    lastIndexCheckTime = 0
    executeIndexUpgrades()
end)

createButton(UpgradePage, "🎁 Force Claim Offline / AFK Reward Now", function()
    executeClaimAllRewards()
end)

-- TAB 2: ⭐ HEROES & ROLL
local HeroesPage = createTab("Heroes & Roll", "⭐", 2)
createSection(HeroesPage, "Hero Direct Card Click Equipper")

createToggle(HeroesPage, "⭐ Smart Auto Equip Best (Auto Swap Weaker)", Config.AutoEquipBest, function(v)
    Config.AutoEquipBest = v
    if v then executeSmartEquip() end
end)

createButton(HeroesPage, "⭐ Force Tap & Equip Top Heroes Now", function()
    lastEquipScanTime = 0
    executeSmartEquip()
end)

createSection(HeroesPage, "🧪 Auto Boosts & Consumables (Potions / Batteries)")

createToggle(HeroesPage, "🧪 Auto Use Potions & Batteries (Top Boosts Sync)", Config.AutoUseItems, function(v)
    Config.AutoUseItems = v
    if v then executeAutoUseItems() end
end)

createButton(HeroesPage, "🧪 Force Use Potions & Batteries Now", function()
    lastItemUseScan = 0
    executeAutoUseItems()
end)

createSection(HeroesPage, "Speed Rolling Engine")

createToggle(HeroesPage, "🎲 Ultra Fast Speed Roll (Bypass Animation)", Config.SpeedRoll, function(v)
    Config.SpeedRoll = v
end)

createSlider(HeroesPage, "Roll Delay", 5, 50, math.floor(Config.SpeedRollDelay * 100), "ms * 10", function(v)
    Config.SpeedRollDelay = v / 100
end)

-- TAB 3: 🗺️ MAPS & DROPS (ENHANCED LOOT COLLECTOR & PROGRESSION)
local FarmPage = createTab("Maps & Drops", "🗺️", 3)
createSection(FarmPage, "Zone-Bound Floating Loot Farm (Gold, EXP, Beans)")

createToggle(FarmPage, "⚡ Auto Farm Floating Drops (Zone-Bound)", Config.AutoCollectLoot, function(v)
    Config.AutoCollectLoot = v
    if v and RootPart then
        FarmZoneAnchor = RootPart.CFrame
        addLog("loot", "🎯 Auto Loot Farm Started! Anchor set to current position.")
    end
end)

local collectModeBtn = nil
collectModeBtn = createButton(FarmPage, "🔄 Mode: [TELEPORT TO DROPS]", function()
    if Config.CollectMethod == "Teleport" then
        Config.CollectMethod = "Magnet"
        collectModeBtn.Text = "🔄 Mode: [MAGNET / VACUUM]"
    else
        Config.CollectMethod = "Teleport"
        collectModeBtn.Text = "🔄 Mode: [TELEPORT TO DROPS]"
    end
    addLog("loot", "Collection Mode switched to: " .. Config.CollectMethod)
end)

createSlider(FarmPage, "Loot Zone Radius (Strict Lock)", 50, 300, Config.MaxLootRadius, " studs", function(v)
    Config.MaxLootRadius = v
end)

createButton(FarmPage, "📍 Set Current Position as Farm Center", function()
    if RootPart then
        FarmZoneAnchor = RootPart.CFrame
        addLog("zone", string.format("📍 Farm Center locked at: (%.1f, %.1f, %.1f)", RootPart.Position.X, RootPart.Position.Y, RootPart.Position.Z))
    end
end)

createSection(FarmPage, "👹 World Boss Combat & Auto-Return")

createToggle(FarmPage, "👹 Auto Fight World Boss (TP -> Attack -> Resume)", Config.AutoBoss, function(v)
    Config.AutoBoss = v
    if v then executeAutoBoss() end
end)

createButton(FarmPage, "👹 Force Check & TP to World Boss Now", function()
    executeAutoBoss()
end)

createSection(FarmPage, "Smart Map Unlock & Auto Progression")

createToggle(FarmPage, "🗺️ Auto Buy Next Map (When Affordable)", Config.AutoUnlockMaps, function(v)
    Config.AutoUnlockMaps = v
end)

createToggle(FarmPage, "🚀 Auto Progress / TP to Highest Unlocked Map", Config.AutoProgressZone, function(v)
    Config.AutoProgressZone = v
    if v then
        teleportToHighestUnlockedZone()
    end
end)

createButton(FarmPage, "🚀 TP to Highest Unlocked Map Now", function()
    teleportToHighestUnlockedZone()
end)

createButton(FarmPage, "🗺️ Force Unlock All Affordable Zones & Go There", function()
    lastZonePurchaseAttemptTime = 0
    isPurchasingMap = false
    executeZoneUnlocks()
end)

-- TAB 4: 📜 LIVE LOGS & CONSOLE
local LogsPage = createTab("Logs & Console", "📜", 4)
createSection(LogsPage, "Live Real-Time Execution Logs")

createButton(LogsPage, "📋 Copy All Logs to Clipboard", function()
    local allLogs = table.concat(LogsHistory, "\n")
    setclipboard(allLogs)
    addLog("success", "Logs successfully copied to clipboard!")
end)

createButton(LogsPage, "🧹 Clear Console Logs", function()
    LogsHistory = {}
    if LogConsoleScroll then
        for _, child in ipairs(LogConsoleScroll:GetChildren()) do
            if child:IsA("TextLabel") then child:Destroy() end
        end
    end
    addLog("info", "Logs cleared.")
end)

local LogConsoleFrame = Instance.new("Frame")
LogConsoleFrame.Size = UDim2.new(1, 0, 0, 130)
LogConsoleFrame.BackgroundColor3 = Color3.fromRGB(10, 12, 18)
LogConsoleFrame.BorderSizePixel = 0
LogConsoleFrame.ZIndex = 53
LogConsoleFrame.Parent = LogsPage

local LogFrameCorner = Instance.new("UICorner")
LogFrameCorner.CornerRadius = UDim.new(0, 6)
LogFrameCorner.Parent = LogConsoleFrame

local LogFrameStroke = Instance.new("UIStroke")
LogFrameStroke.Color = Color3.fromRGB(40, 44, 65)
LogFrameStroke.Thickness = 1
LogFrameStroke.Parent = LogConsoleFrame

LogConsoleScroll = Instance.new("ScrollingFrame")
LogConsoleScroll.Size = UDim2.new(1, -8, 1, -8)
LogConsoleScroll.Position = UDim2.new(0, 4, 0, 4)
LogConsoleScroll.BackgroundTransparency = 1
LogConsoleScroll.ScrollBarThickness = 3
LogConsoleScroll.ScrollBarImageColor3 = Color3.fromRGB(255, 75, 90)
LogConsoleScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
LogConsoleScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
LogConsoleScroll.ZIndex = 54
LogConsoleScroll.Parent = LogConsoleFrame

local LogConsoleList = Instance.new("UIListLayout")
LogConsoleList.Padding = UDim.new(0, 2)
LogConsoleList.SortOrder = Enum.SortOrder.LayoutOrder
LogConsoleList.Parent = LogConsoleScroll

-- TAB 5: 🏃 MOVEMENT & BYPASSES
local PlayerPage = createTab("Movement", "🏃", 5)
createSection(PlayerPage, "Speed & Jump")

createToggle(PlayerPage, "⚡ Enable WalkSpeed Bypass", Config.WalkSpeed, function(v)
    Config.WalkSpeed = v
    if not v and Humanoid then Humanoid.WalkSpeed = 16 end
end)

createSlider(PlayerPage, "Speed Value", 16, 300, Config.WalkSpeedVal, " speed", function(v)
    Config.WalkSpeedVal = v
end)

createToggle(PlayerPage, "🦘 Enable JumpPower", Config.JumpPower, function(v)
    Config.JumpPower = v
    if not v and Humanoid then Humanoid.JumpPower = 50 end
end)

createSlider(PlayerPage, "JumpPower Value", 50, 400, Config.JumpPowerVal, " power", function(v)
    Config.JumpPowerVal = v
end)

createToggle(PlayerPage, "🚀 Infinite Jump", Config.InfJump, function(v)
    Config.InfJump = v
end)

createSection(PlayerPage, "Bypasses & Flight")

createToggle(PlayerPage, "👻 Noclip (Walk Through Walls)", Config.Noclip, function(v)
    Config.Noclip = v
end)

createToggle(PlayerPage, "🦅 Fly Mode (Mobile Joystick & WASD)", Config.Fly, function(v)
    Config.Fly = v
end)

createSlider(PlayerPage, "Fly Speed", 20, 200, Config.FlySpeed, " spd", function(v)
    Config.FlySpeed = v
end)

-- TAB 6: 📍 TELEPORTS (ALL 14 VERIFIED IN-GAME ZONES WITH ELEVATED HEIGHT)
local TeleportPage = createTab("Teleports", "📍", 6)
createSection(TeleportPage, "Map Biomes & Zones (+8 Elevated Landing)")

local VerifiedZonesList = {
    { Display = "1. Starter / Meadows", Key = "Meadows" },
    { Display = "2. Forest", Key = "Forest" },
    { Display = "3. Dark Forest [Fusion]", Key = "DarkForest" },
    { Display = "4. The Beach [Runes]", Key = "Beach" },
    { Display = "5. The Sea", Key = "Sea" },
    { Display = "6. Ice Cave", Key = "IceCave" },
    { Display = "7. The Arctic", Key = "Arctic" },
    { Display = "8. Jungle", Key = "Jungle" },
    { Display = "9. Badlands [Tower]", Key = "Badlands" },
    { Display = "10. Volcano", Key = "Volcano" },
    { Display = "11. Shadowgrove", Key = "Shadowgrove" },
    { Display = "12. Serpent Sands", Key = "SerpentSands" },
    { Display = "13. The Void", Key = "Void" },
    { Display = "14. Final Zone", Key = "Next" }
}

for _, zone in ipairs(VerifiedZonesList) do
    createButton(TeleportPage, "Teleport: " .. zone.Display, function()
        teleportToZoneSafely(zone.Key, zone.Display)
    end)
end

-- TAB 7: ⚙️ SETTINGS
local SettingsPage = createTab("Settings", "⚙️", 7)
createSection(SettingsPage, "License & Key Cooldown")

local function getKeyRemainingTimeStr()
    if KeySession.IsVIP then
        return "<font color='#ff4757'><b>VIP Lifetime</b></font>"
    end
    local now = os.time()
    local elapsed = now - (KeySession.SavedTime or now)
    local remaining = math.max(0, EXPIRY_SECONDS - elapsed)
    
    if remaining <= 0 then
        return "<font color='#ff4757'><b>EXPIRED</b></font>"
    end
    
    local hours = math.floor(remaining / 3600)
    local mins = math.floor((remaining % 3600) / 60)
    local secs = remaining % 60
    
    local color = "#2ed573"
    if remaining < 3600 then
        color = "#ff4757"
    elseif remaining < 10800 then
        color = "#ffa502"
    end
    
    return string.format("<font color='%s'><b>%02dh %02dm %02ds</b></font>", color, hours, mins, secs)
end

local LicenseInfoLabel = createLabel(SettingsPage, "⏳ Calculating remaining key time...")
task.spawn(function()
    while true do
        pcall(function()
            if LicenseInfoLabel then
                local keyStr = KeySession.Key or "Active"
                if #keyStr > 18 then keyStr = string.sub(keyStr, 1, 16) .. "..." end
                LicenseInfoLabel.Text = string.format(
                    "🔑 <b>Key:</b> <font color='#c084fc'>%s</font>\n⏳ <b>Cooldown:</b> %s\n🔒 <b>HWID:</b> <font color='#8b92a5'>%s</font>",
                    keyStr,
                    getKeyRemainingTimeStr(),
                    string.sub(userHWID or "", 1, 18) .. "..."
                )
            end
        end)
        task.wait(1)
    end
end)

createSection(SettingsPage, "Utilities & Server")

createButton(SettingsPage, "🎁 Auto Redeem All Codes", function()
    local codes = {"MYSERVERLUCK", "LUCK4ALL", "VOODOO", "Icecave", "GUILDSUPDATE", "CERBERUS"}
    for _, c in ipairs(codes) do
        if Remotes:FindFirstChild("RedeemCode") then
            pcall(function() Remotes.RedeemCode:InvokeServer(c) end)
        end
        task.wait(0.2)
    end
    addLog("success", "Redeemed all promo codes!")
end)

createButton(SettingsPage, "Rejoin Server", function()
    TeleportService:Teleport(game.PlaceId, LocalPlayer)
end)

createButton(SettingsPage, "Destroy UI Hub", function()
    ScreenGui:Destroy()
end)

-- Live Status Sub-Header Bar & Key Cooldown Loop
task.spawn(function()
    while true do
        local isHubAlive = pcall(function()
            if not ScreenGui or not ScreenGui.Parent then return false end
            local highestUnlocked, nextLocked, myGold, currentStanding = getProgressionState()
            local activeZoneName = (currentStanding and currentStanding.Name) or (highestUnlocked and highestUnlocked.Name) or getActiveZoneFromHUD() or "Starter / Meadows"
            
            Config.CurrentFarmZone = (currentStanding and currentStanding.Key) or (highestUnlocked and highestUnlocked.Key) or "Meadows"
            
            local nextMapStr = ""
            if nextLocked then
                local realCost = getLiveZoneCost(nextLocked)
                if myGold >= realCost then
                    nextMapStr = string.format("🗺️ <b>Next:</b> <font color='#ff9f1a'>%s</font> (%s) <font color='#2ed573'><b>[AFFORDABLE!]</b></font>", nextLocked.Name, formatNumberShort(realCost))
                else
                    local kulang = realCost - myGold
                    nextMapStr = string.format("🗺️ <b>Next:</b> <font color='#ff9f1a'>%s</font> (%s) <font color='#ff4757'>[Need %s]</font>", nextLocked.Name, formatNumberShort(realCost), formatNumberShort(kulang))
                end
            else
                nextMapStr = "🗺️ <b>Next:</b> <font color='#2ed573'><b>ALL MAPS UNLOCKED</b></font>"
            end
            
            local now = os.time()
            local elapsed = now - (KeySession.SavedTime or now)
            
            -- If 24h key expires during active gameplay: Destroy Hub and open Key System UI
            if not KeySession.IsVIP and KeySession.SavedTime > 0 and elapsed >= EXPIRY_SECONDS then
                pcall(function()
                    if writefile_fn then writefile_fn(KEY_STORAGE, "") end
                    if ScreenGui then ScreenGui:Destroy() end
                    StarterGui:SetCore("SendNotification", {
                        Title = "👑 ShadowTares Hub",
                        Text = "⚠️ 24-Hour Key Expired! Returning to Key System...",
                        Duration = 5
                    })
                end)
                task.delay(0.4, function()
                    if showKeySystemUI then showKeySystemUI() end
                end)
                return false
            end
            
            local keyTimerStr = getKeyRemainingTimeStr()
            
            if StatusText then
                StatusText.Text = string.format(
                    "🟡 <b>Gold:</b> <font color='#feca57'>%s</font>  |  📍 <b>Zone:</b> <font color='#54a0ff'>%s</font>  |  ⏳ <b>Key:</b> %s  |  %s",
                    formatNumberShort(myGold),
                    activeZoneName,
                    keyTimerStr,
                    nextMapStr
                )
            end
            return true
        end)
        if not isHubAlive then break end
        task.wait(0.5)
    end
end)

-- Instant startup notification
pcall(function()
    StarterGui:SetCore("SendNotification", {
        Title = "👑 Heroes RNG Master Suite",
        Text = "Smart Zone-Bound Loot & Auto-Progress Ready!",
        Duration = 5
    })
end)

    addLog("success", "Suite loaded! 100% Background Execution.")
end

-- ==========================================================
--  👑 SHADOWTARES HUB - OFFICIAL PLATOBOOST KEY SYSTEM ENGINE
-- ==========================================================

-------------------------------------------------------------------------------
--! [1] JSON & CRYPTOGRAPHY (SHA-256) ENGINE
-------------------------------------------------------------------------------
local lshift;
local a=2^32;local b=a-1;local function c(d,e)local f,g=0,1;while d~=0 or e~=0 do local h,i=d%2,e%2;local j=(h+i)%2;f=f+j*g;d=math.floor(d/2)e=math.floor(e/2)g=g*2 end;return f%a end;local function k(d,e,l,...)local m;if e then d=d%a;e=e%a;m=c(d,e)if l then m=k(m,l,...)end;return m elseif d then return d%a else return 0 end end;local function n(d,e,l,...)local m;if e then d=d%a;e=e%a;m=(d+e-c(d,e))/2;if l then m=n(m,l,...)end;return m elseif d then return d%a else return b end end;local function o(p)return b-p end;local function q(d,r)if r<0 then return lshift(d,-r)end;return math.floor(d%2^32/2^r)end;local function s(p,r)if r>31 or r<-31 then return 0 end;return q(p%a,r)end;lshift = function(d,r)if r<0 then return s(d,-r)end;return d*2^r%2^32 end;local function t(p,r)p=p%a;r=r%32;local u=n(p,2^r-1)return s(p,r)+lshift(u,32-r)end;local v={0x428a2f98,0x71374491,0xb5c0fbcf,0xe9b5dba5,0x3956c25b,0x59f111f1,0x923f82a4,0xab1c5ed5,0xd807aa98,0x12835b01,0x243185be,0x550c7dc3,0x72be5d74,0x80deb1fe,0x9bdc06a7,0xc19bf174,0xe49b69c1,0xefbe4786,0x0fc19dc6,0x240ca1cc,0x2de92c6f,0x4a7484aa,0x5cb0a9dc,0x76f988da,0x983e5152,0xa831c66d,0xb00327c8,0xbf597fc7,0xc6e00bf3,0xd5a79147,0x06ca6351,0x14292967,0x27b70a85,0x2e1b2138,0x4d2c6dfc,0x53380d13,0x650a7354,0x766a0abb,0x81c2c92e,0x92722c85,0xa2bfe8a1,0xa81a664b,0xc24b8b70,0xc76c51a3,0xd192e819,0xd6990624,0xf40e3585,0x106aa070,0x19a4c116,0x1e376c08,0x2748774c,0x34b0bcb5,0x391c0cb3,0x4ed8aa4a,0x5b9cca4f,0x682e6ff3,0x748f82ee,0x78a5636f,0x84c87814,0x8cc70208,0x90befffa,0xa4506ceb,0xbef9a3f7,0xc67178f2}local function w(x)return string.gsub(x,".",function(l)return string.format("%02x",string.byte(l))end)end;local function y(z,A)local x=""for B=1,A do local C=z%256;x=string.char(C)..x;z=(z-C)/256 end;return x end;local function D(x,B)local A=0;for B=B,B+3 do A=A*256+string.byte(x,B)end;return A end;local function E(F,G)local H=64-(G+9)%64;G=y(8*G,8)F=F.."\128"..string.rep("\0",H)..G;assert(#F%64==0)return F end;local function I(J)J[1]=0x6a09e667;J[2]=0xbb67ae85;J[3]=0x3c6ef372;J[4]=0xa54ff53a;J[5]=0x510e527f;J[6]=0x9b05688c;J[7]=0x1f83d9ab;J[8]=0x5be0cd19;return J end;local function K(F,B,J)local L={}for M=1,16 do L[M]=D(F,B+(M-1)*4)end;for M=17,64 do local N=L[M-15]local O=k(t(N,7),t(N,18),s(N,3))N=L[M-2]L[M]=(L[M-16]+O+L[M-7]+k(t(N,17),t(N,19),s(N,10)))%a end;local d,e,l,P,Q,R,S,T=J[1],J[2],J[3],J[4],J[5],J[6],J[7],J[8]for B=1,64 do local O=k(t(d,2),t(d,13),t(d,22))local U=k(n(d,e),n(d,l),n(e,l))local V=(O+U)%a;local W=k(t(Q,6),t(Q,11),t(Q,25))local X=k(n(Q,R),n(o(Q),S))local Y=(T+W+X+v[B]+L[B])%a;T=S;S=R;R=Q;Q=(P+Y)%a;P=l;l=e;e=d;d=(Y+V)%a end;J[1]=(J[1]+d)%a;J[2]=(J[2]+e)%a;J[3]=(J[3]+l)%a;J[4]=(J[4]+P)%a;J[5]=(J[5]+Q)%a;J[6]=(J[6]+R)%a;J[7]=(J[7]+S)%a;J[8]=(J[8]+T)%a end;local function Z(F)F=E(F,#F)local J=I({})for B=1,#F,64 do K(F,B,J)end;return w(y(J[1],4)..y(J[2],4)..y(J[3],4)..y(J[4],4)..y(J[5],4)..y(J[6],4)..y(J[7],4)..y(J[8],4))end;local e;local l={["\\"]="\\",["\""]="\"",["\b"]="b",["\f"]="f",["\n"]="n",["\r"]="r",["\t"]="t"}local P={["/"]="/"}for Q,R in pairs(l)do P[R]=Q end;local S=function(T)return"\\"..(l[T]or string.format("u%04x",T:byte()))end;local B=function(M)return"null"end;local v=function(M,z)local _={}z=z or{}if z[M]then error("circular reference")end;z[M]=true;if rawget(M,1)~=nil or next(M)==nil then local A=0;for Q in pairs(M)do if type(Q)~="number"then error("invalid table: mixed or invalid key types")end;A=A+1 end;if A~=#M then error("invalid table: sparse array")end;for a0,R in ipairs(M)do table.insert(_,e(R,z))end;z[M]=nil;return"["..table.concat(_,",").."]"else for Q,R in pairs(M)do if type(Q)~="string"then error("invalid table: mixed or invalid key types")end;table.insert(_,e(Q,z)..":"..e(R,z))end;z[M]=nil;return"{"..table.concat(_,",").."}"end end;local g=function(M)return'"'..M:gsub('[%z\1-\31\\"]',S)..'"'end;local a1=function(M)if M~=M or M<=-math.huge or M>=math.huge then error("unexpected number value '"..tostring(M).."'")end;return string.format("%.14g",M)end;local j={["nil"]=B,["table"]=v,["string"]=g,["number"]=a1,["boolean"]=tostring}e=function(M,z)local x=type(M)local a2=j[x]if a2 then return a2(M,z)end;error("unexpected type '"..x.."'")end;local a3=function(M)return e(M)end;local a4;local N=function(...)local _={}for a0=1,select("#",...)do _[select(a0,...)]=true end;return _ end;local L=N(" ","\t","\r","\n")local p=N(" ","\t","\r","\n","]","}",",")local a5=N("\\","/",'"',"b","f","n","r","t","u")local m=N("true","false","null")local a6={["true"]=true,["false"]=false,["null"]=nil}local a7=function(a8,a9,aa,ab)for a0=a9,#a8 do if aa[a8:sub(a0,a0)]~=ab then return a0 end end;return#a8+1 end;local ac=function(a8,a9,J)local ad=1;local ae=1;for a0=1,a9-1 do ae=ae+1;if a8:sub(a0,a0)=="\n"then ad=ad+1;ae=1 end end;error(string.format("%s at line %d col %d",J,ad,ae))end;local af=function(A)local a2=math.floor;if A<=0x7f then return string.char(A)elseif A<=0x7ff then return string.char(a2(A/64)+192,A%64+128)elseif A<=0xffff then return string.char(a2(A/4096)+224,a2(A%4096/64)+128,A%64+128)elseif A<=0x10ffff then return string.char(a2(A/262144)+240,a2(A%262144/4096)+128,a2(A%4096/64)+128,A%64+128)end;error(string.format("invalid unicode codepoint '%x'",A))end;local ag=function(ah)local ai=tonumber(ah:sub(1,4),16)local aj=tonumber(ah:sub(7,10),16)if aj then return af((ai-0xd800)*0x400+aj-0xdc00+0x10000)else return af(ai)end end;local ak=function(a8,a0)local _=""local al=a0+1;local Q=al;while al<=#a8 do local am=a8:byte(al)if am<32 then ac(a8,al,"control character in string")elseif am==92 then _=_..a8:sub(Q,al-1)al=al+1;local T=a8:sub(al,al)if T=="u"then local an=a8:match("^[dD][89aAbB]%x%x\\u%x%x%x%x",al+1)or a8:match("^%x%x%x%x",al+1)or ac(a8,al-1,"invalid unicode escape in string")_=_..ag(an)al=al+#an else if not a5[T]then ac(a8,al-1,"invalid escape char '"..T.."' in string")end;_=_..P[T]end;Q=al+1 elseif am==34 then _=_..a8:sub(Q,al-1)return _,al+1 end;al=al+1 end;ac(a8,a0,"expected closing quote for string")end;local ao=function(a8,a0)local am=a7(a8,a0,p)local ah=a8:sub(a0,am-1)local A=tonumber(ah)if not A then ac(a8,a0,"invalid number '"..ah.."'")end;return A,am end;local ap=function(a8,a0)local am=a7(a8,a0,p)local aq=a8:sub(a0,am-1)if not m[aq]then ac(a8,a0,"invalid literal '"..aq.."'")end;return a6[aq],am end;local ar=function(a8,a0)local _={}local A=1;a0=a0+1;while 1 do local am;a0=a7(a8,a0,L,true)if a8:sub(a0,a0)=="]"then a0=a0+1;break end;am,a0=a4(a8,a0)_[A]=am;A=A+1;a0=a7(a8,a0,L,true)local as=a8:sub(a0,a0)a0=a0+1;if as=="]"then break end;if as~=","then ac(a8,a0,"expected ']' or ','")end end;return _,a0 end;local at=function(a8,a0)local _={}a0=a0+1;while 1 do local au,M;a0=a7(a8,a0,L,true)if a8:sub(a0,a0)=="}"then a0=a0+1;break end;if a8:sub(a0,a0)~='"'then ac(a8,a0,"expected string for key")end;au,a0=a4(a8,a0)a0=a7(a8,a0,L,true)if a8:sub(a0,a0)~=":"then ac(a8,a0,"expected ':' after key")end;a0=a7(a8,a0+1,L,true)M,a0=a4(a8,a0)_[au]=M;a0=a7(a8,a0,L,true)local as=a8:sub(a0,a0)a0=a0+1;if as=="}"then break end;if as~=","then ac(a8,a0,"expected '}' or ','")end end;return _,a0 end;local av={['"']=ak,["0"]=ao,["1"]=ao,["2"]=ao,["3"]=ao,["4"]=ao,["5"]=ao,["6"]=ao,["7"]=ao,["8"]=ao,["9"]=ao,["-"]=ao,["t"]=ap,["f"]=ap,["n"]=ap,["["]=ar,["{"]=at}a4=function(a8,a9)local as=a8:sub(a9,a9)local a2=av[as]if a2 then return a2(a8,a9)end;ac(a8,a9,"unexpected character '"..as.."'")end;local aw=function(a8)if type(a8)~="string"then error("expected argument of type string, got "..type(a8))end;local _,a9=a4(a8,a7(a8,1,L,true))a9=a7(a8,a9,L,true)if a9<=#a8 then ac(a8,a9,"trailing garbage")end;return _ end;
local lEncode, lDecode, lDigest = a3, aw, Z;

-------------------------------------------------------------------------------
--! [2] PLATOBOOST CORE CONFIGURATION & CLIENT API
-------------------------------------------------------------------------------
local service = 29937;
local secret = "d5151653-14a0-4e5e-959f-668af1450da7";
local useNonce = true;

local fRequest = env.request or env.http_request or env.syn_request

local fStringChar, fToString, fStringSub, fOsTime, fMathRandom, fMathFloor = string.char, tostring, string.sub, os.time, math.random, math.floor

-- ==========================================================
--  👑 SHADOWTARES HUB - HWID-LOCKED 24-HOUR KEY SYSTEM
-- ==========================================================

-- 1. Whitelist Master VIP Keys
local MasterKeys = {
    ["SHADOWTARES-VIP"] = true,
    ["ST-HEROES-2025"] = true,
    ["SHADOWTARES-ON-TOP"] = true,
    ["VIP-PREMIUM-ACCESS"] = true,
    ["FREE-KEY-2025"] = true,
    ["DELTA-HEROES-KEY"] = true
}

-- 2. Verify Key Function (Strict Device HWID + Daily SHA-256 Match)
local function verifyKey(key)
    if not key or type(key) ~= "string" then return false, "Please enter a key" end
    local cleanKey = string.upper(string.gsub(key, "%s+", ""))
    if cleanKey == "" then return false, "Please enter a key" end

    -- Master VIP Key
    if MasterKeys[cleanKey] then
        return true, "VIP Master Key Accepted!"
    end

    -- Exact Device HWID Calculation (Synchronized with Website getkey.html)
    local dayIndex = math.floor(os.time() / 86400)
    
    -- Today's exact valid key for THIS specific device:
    local todaySecret = "SHADOWTARES_" .. tostring(userHWID) .. "_DAY_" .. tostring(dayIndex) .. "_2026"
    local todayValidKey = "KEY_" .. string.upper(string.sub(lDigest(todaySecret), 1, 10))

    -- Yesterday's key for THIS specific device (24h grace period):
    local yesterdaySecret = "SHADOWTARES_" .. tostring(userHWID) .. "_DAY_" .. tostring(dayIndex - 1) .. "_2026"
    local yesterdayValidKey = "KEY_" .. string.upper(string.sub(lDigest(yesterdaySecret), 1, 10))

    -- Strict Match: Must match this specific device's key
    if cleanKey == todayValidKey or cleanKey == yesterdayValidKey then
        return true, "24-Hour Key Validated Successfully!"
    end

    return false, "Invalid Key for this Device! Complete LootLabs on your device."
end

-- 3. Auto-Login Check (Within 24 Hours)
local hasAutoLogged = false
pcall(function()
    if isfile_fn and isfile_fn(KEY_STORAGE) then
        local content = readfile_fn(KEY_STORAGE)
        local savedKey, savedTime = string.match(content, "([^|]+)|?(%d*)")
        savedTime = tonumber(savedTime) or 0
        local now = os.time()

        if savedKey and savedKey ~= "" then
            local isVip = MasterKeys[string.upper(savedKey)] or false
            local elapsed = now - savedTime
            local isExpired = (not isVip) and (savedTime > 0) and (elapsed >= EXPIRY_SECONDS)

            if not isExpired then
                local valid = verifyKey(savedKey)
                if valid then
                    hasAutoLogged = true
                    KeySession.Key = savedKey
                    KeySession.SavedTime = (savedTime > 0 and savedTime) or os.time()
                    KeySession.IsVIP = isVip
                    local remHours = math.max(0, math.floor((EXPIRY_SECONDS - elapsed) / 3600))
                    pcall(function()
                        StarterGui:SetCore("SendNotification", {
                            Title = "👑 ShadowTares Hub",
                            Text = isVip and "Auto-Login: VIP Key Active! Loading..." or string.format("Auto-Login: 24h Key Active (~%dh left)! Loading...", remHours),
                            Duration = 4
                        })
                    end)
                    task.delay(0.3, function()
                        startHeroesRNGMain()
                    end)
                end
            else
                -- Key expired: clean up file
                pcall(function()
                    if writefile_fn then writefile_fn(KEY_STORAGE, "") end
                end)
            end
        end
    end
end)

if hasAutoLogged then return end

-------------------------------------------------------------------------------
--! [4] OFFICIAL KEY SYSTEM GUI (DARK CYBERPUNK)
-------------------------------------------------------------------------------
showKeySystemUI = function()
local keyParent = getSafeParent()
pcall(function()
    local oldK = keyParent:FindFirstChild("ShadowTares_KeySystem")
    if oldK then oldK:Destroy() end
    local oldPlayerGui = LocalPlayer:FindFirstChild("PlayerGui") and LocalPlayer.PlayerGui:FindFirstChild("ShadowTares_KeySystem")
    if oldPlayerGui then oldPlayerGui:Destroy() end
end)

local KeyGui = Instance.new("ScreenGui")
KeyGui.Name = "ShadowTares_KeySystem"
KeyGui.ResetOnSpawn = false
KeyGui.DisplayOrder = 999999
KeyGui.IgnoreGuiInset = true
KeyGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
KeyGui.Parent = keyParent

-- Dark Backdrop Overlay
local KeyBackdrop = Instance.new("Frame")
KeyBackdrop.Name = "KeyBackdrop"
KeyBackdrop.Size = UDim2.new(1, 0, 1, 0)
KeyBackdrop.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
KeyBackdrop.BackgroundTransparency = 0.4
KeyBackdrop.BorderSizePixel = 0
KeyBackdrop.ZIndex = 10
KeyBackdrop.Parent = KeyGui

-- Main KeyCard Container
local KeyCard = Instance.new("Frame")
KeyCard.Name = "KeyCard"
KeyCard.Size = UDim2.new(0, 420, 0, 360)
KeyCard.Position = UDim2.new(0.5, -210, 0.5, -180)
KeyCard.BackgroundColor3 = Color3.fromRGB(18, 20, 32)
KeyCard.BorderSizePixel = 0
KeyCard.ZIndex = 20
KeyCard.Visible = true
KeyCard.Parent = KeyGui

local KCorner = Instance.new("UICorner")
KCorner.CornerRadius = UDim.new(0, 12)
KCorner.Parent = KeyCard

local KStroke = Instance.new("UIStroke")
KStroke.Color = Color3.fromRGB(255, 23, 61)
KStroke.Thickness = 2
KStroke.Parent = KeyCard

-- Draggable Functionality
local isKDrag, dragStartPos, cardStartPos
KeyCard.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        if input.Position.Y <= KeyCard.AbsolutePosition.Y + 50 then
            isKDrag = true
            dragStartPos = input.Position
            cardStartPos = KeyCard.Position
        end
    end
end)

UserInputService.InputChanged:Connect(function(input)
    if isKDrag and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
        local delta = input.Position - dragStartPos
        KeyCard.Position = UDim2.new(cardStartPos.X.Scale, cardStartPos.X.Offset + delta.X, cardStartPos.Y.Scale, cardStartPos.Y.Offset + delta.Y)
    end
end)

UserInputService.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        isKDrag = false
    end
end)

-- Header Bar
local KHeader = Instance.new("Frame")
KHeader.Name = "Header"
KHeader.Size = UDim2.new(1, 0, 0, 50)
KHeader.BackgroundColor3 = Color3.fromRGB(26, 29, 46)
KHeader.BorderSizePixel = 0
KHeader.ZIndex = 21
KHeader.Parent = KeyCard

local KHeaderCorner = Instance.new("UICorner")
KHeaderCorner.CornerRadius = UDim.new(0, 12)
KHeaderCorner.Parent = KHeader

local KTitle = Instance.new("TextLabel")
KTitle.Size = UDim2.new(1, -60, 0, 22)
KTitle.Position = UDim2.new(0, 14, 0, 6)
KTitle.BackgroundTransparency = 1
KTitle.Text = "👑 SHADOWTARES HUB  <font color='#ff173d'>[KEY SYSTEM]</font>"
KTitle.RichText = true
KTitle.Font = Enum.Font.GothamBold
KTitle.TextSize = 13
KTitle.TextColor3 = Color3.fromRGB(255, 255, 255)
KTitle.TextXAlignment = Enum.TextXAlignment.Left
KTitle.ZIndex = 22
KTitle.Parent = KHeader

local KSubTitle = Instance.new("TextLabel")
KSubTitle.Size = UDim2.new(1, -60, 0, 16)
KSubTitle.Position = UDim2.new(0, 14, 0, 26)
KSubTitle.BackgroundTransparency = 1
KSubTitle.Text = "Heroes RNG Suite • HWID-Locked Protection"
KSubTitle.Font = Enum.Font.Gotham
KSubTitle.TextSize = 10
KSubTitle.TextColor3 = Color3.fromRGB(160, 165, 190)
KSubTitle.TextXAlignment = Enum.TextXAlignment.Left
KSubTitle.ZIndex = 22
KSubTitle.Parent = KHeader

local KCloseBtn = Instance.new("TextButton")
KCloseBtn.Size = UDim2.new(0, 28, 0, 28)
KCloseBtn.Position = UDim2.new(1, -36, 0, 11)
KCloseBtn.BackgroundColor3 = Color3.fromRGB(40, 44, 66)
KCloseBtn.Text = "✕"
KCloseBtn.Font = Enum.Font.GothamBold
KCloseBtn.TextSize = 12
KCloseBtn.TextColor3 = Color3.fromRGB(255, 90, 90)
KCloseBtn.ZIndex = 23
KCloseBtn.Parent = KHeader

local KCloseCorner = Instance.new("UICorner")
KCloseCorner.CornerRadius = UDim.new(0, 6)
KCloseCorner.Parent = KCloseBtn
KCloseBtn.MouseButton1Click:Connect(function() KeyGui:Destroy() end)

-- HWID Frame Badge
local KHWIDFrame = Instance.new("Frame")
KHWIDFrame.Size = UDim2.new(1, -28, 0, 28)
KHWIDFrame.Position = UDim2.new(0, 14, 0, 60)
KHWIDFrame.BackgroundColor3 = Color3.fromRGB(24, 27, 42)
KHWIDFrame.BorderSizePixel = 0
KHWIDFrame.ZIndex = 21
KHWIDFrame.Parent = KeyCard

local KHWIDCorner = Instance.new("UICorner")
KHWIDCorner.CornerRadius = UDim.new(0, 6)
KHWIDCorner.Parent = KHWIDFrame

local KHWIDLabel = Instance.new("TextLabel")
KHWIDLabel.Size = UDim2.new(1, -12, 1, 0)
KHWIDLabel.Position = UDim2.new(0, 8, 0, 0)
KHWIDLabel.BackgroundTransparency = 1
KHWIDLabel.RichText = true
KHWIDLabel.Text = string.format("🔒 <b>HWID:</b> <font color='#ff173d'>%s</font>", string.sub(userHWID, 1, 24) .. (#userHWID > 24 and "..." or ""))
KHWIDLabel.Font = Enum.Font.GothamMedium
KHWIDLabel.TextSize = 10
KHWIDLabel.TextColor3 = Color3.fromRGB(220, 225, 240)
KHWIDLabel.TextXAlignment = Enum.TextXAlignment.Left
KHWIDLabel.ZIndex = 22
KHWIDLabel.Parent = KHWIDFrame

-- Status Label
local KStatusLabel = Instance.new("TextLabel")
KStatusLabel.Name = "StatusLabel"
KStatusLabel.Size = UDim2.new(1, -28, 0, 24)
KStatusLabel.Position = UDim2.new(0, 14, 0, 94)
KStatusLabel.BackgroundTransparency = 1
KStatusLabel.Text = "Click 'GET KEY (WEBSITE)' to get your 24-hour access key"
KStatusLabel.Font = Enum.Font.GothamMedium
KStatusLabel.TextSize = 10
KStatusLabel.TextColor3 = Color3.fromRGB(180, 185, 210)
KStatusLabel.TextXAlignment = Enum.TextXAlignment.Center
KStatusLabel.ZIndex = 21
KStatusLabel.Parent = KeyCard

-- Input Container & Key TextBox
local KInputContainer = Instance.new("Frame")
KInputContainer.Size = UDim2.new(1, -28, 0, 40)
KInputContainer.Position = UDim2.new(0, 14, 0, 124)
KInputContainer.BackgroundColor3 = Color3.fromRGB(26, 30, 48)
KInputContainer.BorderSizePixel = 0
KInputContainer.ZIndex = 21
KInputContainer.Parent = KeyCard

local KInputCorner = Instance.new("UICorner")
KInputCorner.CornerRadius = UDim.new(0, 8)
KInputCorner.Parent = KInputContainer

local KInputStroke = Instance.new("UIStroke")
KInputStroke.Color = Color3.fromRGB(60, 65, 95)
KInputStroke.Thickness = 1.2
KInputStroke.Parent = KInputContainer

local KKeyBox = Instance.new("TextBox")
KKeyBox.Size = UDim2.new(1, -16, 1, 0)
KKeyBox.Position = UDim2.new(0, 8, 0, 0)
KKeyBox.BackgroundTransparency = 1
KKeyBox.ClearTextOnFocus = false
KKeyBox.Font = Enum.Font.GothamMedium
KKeyBox.PlaceholderText = "Paste your 24-hour key (KEY_xxxx)..."
KKeyBox.PlaceholderColor3 = Color3.fromRGB(120, 125, 150)
KKeyBox.Text = ""
KKeyBox.TextColor3 = Color3.fromRGB(255, 255, 255)
KKeyBox.TextSize = 11
KKeyBox.TextXAlignment = Enum.TextXAlignment.Left
KKeyBox.ZIndex = 22
KKeyBox.Parent = KInputContainer

-- Button Factory Helper
local function createKBtn(name, text, pos, size, bgColor, icon, callback)
    local btn = Instance.new("TextButton")
    btn.Name = name
    btn.Size = size
    btn.Position = pos
    btn.BackgroundColor3 = bgColor
    btn.Text = (icon and (icon .. "  ") or "") .. text
    btn.Font = Enum.Font.GothamBold
    btn.TextSize = 11
    btn.TextColor3 = Color3.fromRGB(255, 255, 255)
    btn.ZIndex = 22
    btn.Parent = KeyCard

    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, 8)
    c.Parent = btn

    local s = Instance.new("UIStroke")
    s.Color = Color3.fromRGB(255, 255, 255)
    s.Transparency = 0.85
    s.Thickness = 1
    s.Parent = btn

    btn.MouseButton1Click:Connect(callback)
    return btn
end

-- 1. [GET KEY (WEBSITE)] Button Action
local function handleGetKeyAction()
    local gatewayLink = "https://shadow-tares.vercel.app/getkey.html?hwid=" .. tostring(userHWID)
    fSetClipboard(gatewayLink)
    KStatusLabel.TextColor3 = Color3.fromRGB(168, 85, 247)
    KStatusLabel.Text = "🔗 Gateway link copied! Complete checkpoint in browser..."
    StarterGui:SetCore("SendNotification", {
        Title = "ShadowTares Hub",
        Text = "Link copied! Complete checkpoint to generate your device key.",
        Duration = 5
    })
end

-- 2. [PASTE KEY] Button Action
local function handlePasteKeyAction()
    local clip = ""
    pcall(function() clip = fGetClipboard() end)
    if clip and clip ~= "" then
        KKeyBox.Text = clip
        KStatusLabel.TextColor3 = Color3.fromRGB(46, 213, 115)
        KStatusLabel.Text = "📋 Key pasted from clipboard!"
    else
        KStatusLabel.TextColor3 = Color3.fromRGB(254, 202, 87)
        KStatusLabel.Text = "⚠️ Clipboard is empty! Copy your key first."
    end
end

-- 3. [SUBMIT KEY & LAUNCH SCRIPT] Button Action
local function handleVerifyKeyAction()
    local enteredKey = KKeyBox.Text:gsub("%s+", "")
    KStatusLabel.TextColor3 = Color3.fromRGB(254, 202, 87)
    KStatusLabel.Text = "⏳ Verifying your device key..."

    task.spawn(function()
        task.wait(0.2)
        local isValid, message = verifyKey(enteredKey)

        if isValid then
            local isVip = MasterKeys[string.upper(enteredKey)] or false
            local now = os.time()
            local activationTime = now

            -- Check if this key was previously activated to continue the remaining 24h countdown
            pcall(function()
                if isfile_fn and isfile_fn(KEY_STORAGE) then
                    local content = readfile_fn(KEY_STORAGE)
                    local savedKey, savedTime = string.match(content, "([^|]+)|?(%d*)")
                    savedTime = tonumber(savedTime) or 0
                    if savedKey and string.upper(savedKey) == string.upper(enteredKey) and savedTime > 0 then
                        local elapsed = now - savedTime
                        if not isVip and elapsed < EXPIRY_SECONDS then
                            -- Continue original timer (e.g. 22 hours left)
                            activationTime = savedTime
                        elseif not isVip and elapsed >= EXPIRY_SECONDS then
                            isValid = false
                            message = "This key has expired (24h passed)! Please get a fresh key from the website."
                        end
                    end
                end
            end)

            if not isValid then
                KStatusLabel.TextColor3 = Color3.fromRGB(255, 75, 90)
                KStatusLabel.Text = "❌ " .. tostring(message)
                return
            end

            KStatusLabel.TextColor3 = Color3.fromRGB(46, 213, 115)
            KStatusLabel.Text = "✅ Key Verified! Opening Heroes RNG Suite..."

            KeySession.Key = enteredKey
            KeySession.SavedTime = activationTime
            KeySession.IsVIP = isVip

            pcall(function()
                if writefile_fn then
                    writefile_fn(KEY_STORAGE, enteredKey .. "|" .. tostring(activationTime))
                end
            end)

            task.delay(0.35, function()
                local fadeTween = TweenService:Create(KeyCard, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
                    Position = UDim2.new(0.5, -210, 0.5, -205),
                    BackgroundTransparency = 1
                })
                fadeTween:Play()
                fadeTween.Completed:Connect(function()
                    KeyGui:Destroy()
                    startHeroesRNGMain()
                end)
            end)
        else
            KStatusLabel.TextColor3 = Color3.fromRGB(255, 75, 90)
            KStatusLabel.Text = "❌ " .. tostring(message)
        end
    end)
end

-- Action Buttons
createKBtn("GetKeyBtn", "GET KEY (WEBSITE)", UDim2.new(0, 14, 0, 176), UDim2.new(0.5, -19, 0, 36), Color3.fromRGB(147, 51, 234), "🔑", handleGetKeyAction)
createKBtn("PasteKeyBtn", "PASTE KEY", UDim2.new(0.5, 5, 0, 176), UDim2.new(0.5, -19, 0, 36), Color3.fromRGB(45, 50, 75), "📋", handlePasteKeyAction)
createKBtn("SubmitKeyBtn", "SUBMIT KEY & LAUNCH SCRIPT", UDim2.new(0, 14, 0, 222), UDim2.new(1, -28, 0, 42), Color3.fromRGB(255, 23, 61), "🚀", handleVerifyKeyAction)
createKBtn("WebsiteBtn", "Website", UDim2.new(0, 14, 0, 274), UDim2.new(0.5, -19, 0, 28), Color3.fromRGB(30, 34, 52), "🌐", function() if fSetClipboard then fSetClipboard("https://shadow-tares.vercel.app") end end)
createKBtn("DiscordBtn", "Join Discord", UDim2.new(0.5, 5, 0, 274), UDim2.new(0.5, -19, 0, 28), Color3.fromRGB(88, 101, 242), "💬", function()
    if fSetClipboard then fSetClipboard("https://discord.gg/M7QwTxDBAC") end
    KStatusLabel.TextColor3 = Color3.fromRGB(88, 101, 242)
    KStatusLabel.Text = "💬 Discord invite link copied to clipboard!"
end)

-- Footer Info
local KFooter = Instance.new("TextLabel")
KFooter.Size = UDim2.new(1, -28, 0, 18)
KFooter.Position = UDim2.new(0, 14, 1, -24)
KFooter.BackgroundTransparency = 1
KFooter.Text = "ShadowTares Hub • 100% Free Daily 24-Hour Key System"
KFooter.Font = Enum.Font.Gotham
KFooter.TextSize = 9
KFooter.TextColor3 = Color3.fromRGB(120, 125, 150)
KFooter.TextXAlignment = Enum.TextXAlignment.Center
KFooter.ZIndex = 21
KFooter.Parent = KeyCard
end -- end of showKeySystemUI

if not hasAutoLogged then
    showKeySystemUI()
end

