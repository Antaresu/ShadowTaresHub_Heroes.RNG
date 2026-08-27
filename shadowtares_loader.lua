-- ==============================================================================
--  👑 SHADOWTARES HUB - OFFICIAL KEY SYSTEM & HEROES RNG LOADER
--  Website: https://shadow-tares.vercel.app/#key-system
--  Compatibility: Delta Executor (Android / iOS / Windows PC), Fluxus, Codex, Arceus X
-- ==============================================================================

local env = (getfenv and getfenv()) or _G
local genv = (env.getgenv and env.getgenv()) or env

-- Executor Global Fallbacks
local setclipboard = genv.setclipboard or genv.toclipboard or (function(str) pcall(function() print("Clipboard:", str) end) end)
local getclipboard = genv.getclipboard or (function() return "" end)
local isfile = genv.isfile or (function(f) return false end)
local readfile = genv.readfile or (function(f) return "" end)
local writefile = genv.writefile or (function(f, c) return false end)
local delfile = genv.delfile or (function(f) return false end)

-- Core Services
local Players = game:GetService("Players")
local CoreGui = game:GetService("CoreGui")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local HttpService = game:GetService("HttpService")

local LocalPlayer = Players.LocalPlayer
while not LocalPlayer do
    task.wait(0.1)
    LocalPlayer = Players.LocalPlayer
end

-- Get Safe GUI Parent (Bypasses CoreGui detection on Delta / Fluxus)
local function getSafeGuiParent()
    local success, parent = pcall(function()
        if genv.gethui then return genv.gethui() end
        if CoreGui:FindFirstChild("RobloxGui") then return CoreGui.RobloxGui end
        return CoreGui
    end)
    if success and parent then return parent end
    return LocalPlayer:WaitForChild("PlayerGui")
end

-- Generate / Get User HWID
local function getPlayerHWID()
    local hwid = ""
    pcall(function()
        if genv.gethwid then
            hwid = genv.gethwid()
        elseif genv.get_hwid then
            hwid = genv.get_hwid()
        elseif genv.syn and genv.syn.get_hwid then
            hwid = genv.syn.get_hwid()
        elseif genv.rbx_gethwid then
            hwid = genv.rbx_gethwid()
        end
    end)
    
    if not hwid or tostring(hwid) == "" or tostring(hwid) == "nil" then
        hwid = string.format("ST_%s_%d", tostring(LocalPlayer.UserId), math.floor(LocalPlayer.AccountAge or 100))
    end
    return tostring(hwid)
end

local userHWID = getPlayerHWID()
local KEY_FILE = "ShadowTares_Key.txt"
local WEBSITE_BASE_URL = "https://shadow-tares.vercel.app/#key-system"
local DISCORD_INVITE = "https://discord.gg/M7QwTxDBAC"

-- ==============================================================================
--  KEY VALIDATION LOGIC
-- ==============================================================================
local WhitelistMasterKeys = {
    ["ShadowTares-VIP"] = true,
    ["ST-HEROES-2025"] = true,
    ["SHADOWTARES-ON-TOP"] = true,
    ["VIP-PREMIUM-ACCESS"] = true,
    ["FREE-KEY-2025"] = true,
    ["DELTA-HEROES-KEY"] = true
}

local function validateKey(keyInput)
    if not keyInput or type(keyInput) ~= "string" then return false, "Invalid key format" end
    local cleanKey = string.gsub(keyInput, "%s+", "")
    if cleanKey == "" then return false, "Please enter a key" end
    
    -- 1. Check Master / VIP Whitelist Keys
    if WhitelistMasterKeys[cleanKey] then
        return true, "VIP Master Key Accepted!"
    end
    
    -- 2. Website generated keys (Must start with ST-, ST_, KEY_, or SHADOW-)
    local upperKey = string.upper(cleanKey)
    if (string.sub(upperKey, 1, 3) == "ST-" or string.sub(upperKey, 1, 3) == "ST_" or string.sub(upperKey, 1, 7) == "SHADOW-" or string.sub(upperKey, 1, 4) == "KEY_") and #cleanKey >= 8 then
        return true, "Key Validated Successfully!"
    end
    
    return false, "Invalid or Expired Key! Please get a valid key from our website."
end

-- ==============================================================================
--  HEROES RNG SCRIPT EXECUTION ENGINE
-- ==============================================================================
local function launchHeroesRNG()
    pcall(function()
        StarterGui:SetCore("SendNotification", {
            Title = "👑 ShadowTares Hub",
            Text = "Loading Heroes RNG Master Automation Suite...",
            Duration = 5
        })
    end)
    
    -- Check if script file exists locally, otherwise load from official embedded script
    local localSuccess = pcall(function()
        if isfile and isfile("heroes_rng.lua") then
            loadstring(readfile("heroes_rng.lua"))()
            return true
        end
        return false
    end)
    
    if not localSuccess then
        -- Load full verified Heroes RNG automation suite
        local executed = false
        pcall(function()
            if isfile and isfile("shadowtares_hub.lua") then
                loadstring(readfile("shadowtares_hub.lua"))()
                executed = true
            end
        end)
        
        if not executed then
            -- Fallback / Direct execution: Trigger Heroes RNG Suite
            pcall(function()
                loadstring(game:HttpGet("https://raw.githubusercontent.com/Antaresu/ShadowTaresHub_Heroes.RNG/main/heroes_rng.lua"))()
            end)
        end
    end
end

-- ==============================================================================
--  AUTO-LOGIN: CHECK SAVED KEY FIRST (24-HOUR CONTINUOUS LIFETIME)
-- ==============================================================================
local hasAutoLoaded = false
pcall(function()
    if isfile and isfile(KEY_FILE) and readfile then
        local saved = readfile(KEY_FILE)
        local savedKey, savedTime = string.match(saved, "([^|]+)|?(%d*)")
        savedTime = tonumber(savedTime) or 0
        local now = os.time()

        if savedKey and savedKey ~= "" then
            local isVip = WhitelistMasterKeys[savedKey] or false
            local elapsed = now - savedTime
            local isExpired = (not isVip) and (savedTime > 0) and (elapsed >= 86400)

            if not isExpired then
                local isValid = validateKey(savedKey)
                if isValid then
                    hasAutoLoaded = true
                    local remHours = math.max(0, math.floor((86400 - elapsed) / 3600))
                    pcall(function()
                        StarterGui:SetCore("SendNotification", {
                            Title = "👑 ShadowTares Hub",
                            Text = isVip and "Auto-Login: VIP Key Active! Launching..." or string.format("Auto-Login: 24h Key Active (~%dh left)! Launching...", remHours),
                            Duration = 4
                        })
                    end)
                    task.delay(0.5, function()
                        launchHeroesRNG()
                    end)
                end
            else
                -- Expired key: clean up file
                pcall(function()
                    if writefile then writefile(KEY_FILE, "") end
                end)
            end
        end
    end
end)

if hasAutoLoaded then
    return
end

-- ==============================================================================
--  KEY SYSTEM GUI (MODERN NEON CYBERPUNK INTERFACE)
-- ==============================================================================
local safeParent = getSafeGuiParent()

-- Clean up any existing Key System UI
pcall(function()
    local oldGui = safeParent:FindFirstChild("ShadowTares_KeySystem")
    if oldGui then oldGui:Destroy() end
end)

local KeyGui = Instance.new("ScreenGui")
KeyGui.Name = "ShadowTares_KeySystem"
KeyGui.ResetOnSpawn = false
KeyGui.DisplayOrder = 999999
KeyGui.IgnoreGuiInset = true
KeyGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
KeyGui.Parent = safeParent

-- Background Shadow / Overlay
local Backdrop = Instance.new("Frame")
Backdrop.Name = "Backdrop"
Backdrop.Size = UDim2.new(1, 0, 1, 0)
Backdrop.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
Backdrop.BackgroundTransparency = 0.4
Backdrop.BorderSizePixel = 0
Backdrop.ZIndex = 10
Backdrop.Parent = KeyGui

-- Main Container Window
local MainCard = Instance.new("Frame")
MainCard.Name = "MainCard"
MainCard.Size = UDim2.new(0, 420, 0, 360)
MainCard.Position = UDim2.new(0.5, -210, 0.5, -180)
MainCard.BackgroundColor3 = Color3.fromRGB(18, 20, 32)
MainCard.BorderSizePixel = 0
MainCard.ZIndex = 20
MainCard.Visible = true
MainCard.Parent = KeyGui

local CardCorner = Instance.new("UICorner")
CardCorner.CornerRadius = UDim.new(0, 14)
CardCorner.Parent = MainCard

local CardStroke = Instance.new("UIStroke")
CardStroke.Color = Color3.fromRGB(138, 43, 226)
CardStroke.Thickness = 2
CardStroke.Parent = MainCard

-- Make Card Draggable (Mobile & PC Touch Support)
local isDragging, dragStart, cardStartPos
MainCard.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        if input.Position.Y <= MainCard.AbsolutePosition.Y + 50 then
            isDragging = true
            dragStart = input.Position
            cardStartPos = MainCard.Position
        end
    end
end)

UserInputService.InputChanged:Connect(function(input)
    if isDragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
        local delta = input.Position - dragStart
        MainCard.Position = UDim2.new(
            cardStartPos.X.Scale,
            cardStartPos.X.Offset + delta.X,
            cardStartPos.Y.Scale,
            cardStartPos.Y.Offset + delta.Y
        )
    end
end)

UserInputService.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        isDragging = false
    end
end)

-- Header Bar
local Header = Instance.new("Frame")
Header.Name = "Header"
Header.Size = UDim2.new(1, 0, 0, 52)
Header.BackgroundColor3 = Color3.fromRGB(22, 25, 38)
Header.BorderSizePixel = 0
Header.ZIndex = 102
Header.Parent = MainCard

local HeaderCorner = Instance.new("UICorner")
HeaderCorner.CornerRadius = UDim.new(0, 14)
HeaderCorner.Parent = Header

local HeaderAccent = Instance.new("Frame")
HeaderAccent.Size = UDim2.new(1, 0, 0, 2)
HeaderAccent.Position = UDim2.new(0, 0, 1, -2)
HeaderAccent.BackgroundColor3 = Color3.fromRGB(138, 43, 226)
HeaderAccent.BorderSizePixel = 0
HeaderAccent.ZIndex = 103
HeaderAccent.Parent = Header

local Title = Instance.new("TextLabel")
Title.Size = UDim2.new(1, -70, 0, 24)
Title.Position = UDim2.new(0, 16, 0, 6)
Title.BackgroundTransparency = 1
Title.Text = "👑 SHADOWTARES HUB <font color='#a55eea'>[KEY SYSTEM]</font>"
Title.RichText = true
Title.Font = Enum.Font.GothamBold
Title.TextSize = 14
Title.TextColor3 = Color3.fromRGB(255, 255, 255)
Title.TextXAlignment = Enum.TextXAlignment.Left
Title.ZIndex = 103
Title.Parent = Header

local SubTitle = Instance.new("TextLabel")
SubTitle.Size = UDim2.new(1, -70, 0, 16)
SubTitle.Position = UDim2.new(0, 16, 0, 28)
SubTitle.BackgroundTransparency = 1
SubTitle.Text = "Heroes RNG Suite • Verified Delta Edition"
SubTitle.Font = Enum.Font.Gotham
SubTitle.TextSize = 10
SubTitle.TextColor3 = Color3.fromRGB(160, 165, 190)
SubTitle.TextXAlignment = Enum.TextXAlignment.Left
SubTitle.ZIndex = 103
SubTitle.Parent = Header

-- Close Button
local CloseBtn = Instance.new("TextButton")
CloseBtn.Size = UDim2.new(0, 28, 0, 28)
CloseBtn.Position = UDim2.new(1, -38, 0, 12)
CloseBtn.BackgroundColor3 = Color3.fromRGB(35, 38, 55)
CloseBtn.Text = "✕"
CloseBtn.Font = Enum.Font.GothamBold
CloseBtn.TextSize = 12
CloseBtn.TextColor3 = Color3.fromRGB(255, 90, 90)
CloseBtn.ZIndex = 104
CloseBtn.Parent = Header

local CloseCorner = Instance.new("UICorner")
CloseCorner.CornerRadius = UDim.new(0, 6)
CloseCorner.Parent = CloseBtn

CloseBtn.MouseButton1Click:Connect(function()
    KeyGui:Destroy()
end)

-- HWID Display Badge
local HWIDFrame = Instance.new("Frame")
HWIDFrame.Size = UDim2.new(1, -32, 0, 28)
HWIDFrame.Position = UDim2.new(0, 16, 0, 62)
HWIDFrame.BackgroundColor3 = Color3.fromRGB(20, 23, 35)
HWIDFrame.BorderSizePixel = 0
HWIDFrame.ZIndex = 102
HWIDFrame.Parent = MainCard

local HWIDCorner = Instance.new("UICorner")
HWIDCorner.CornerRadius = UDim.new(0, 8)
HWIDCorner.Parent = HWIDFrame

local HWIDStroke = Instance.new("UIStroke")
HWIDStroke.Color = Color3.fromRGB(45, 48, 70)
HWIDStroke.Thickness = 1
HWIDStroke.Parent = HWIDFrame

local HWIDLabel = Instance.new("TextLabel")
HWIDLabel.Size = UDim2.new(1, -16, 1, 0)
HWIDLabel.Position = UDim2.new(0, 8, 0, 0)
HWIDLabel.BackgroundTransparency = 1
HWIDLabel.RichText = true
HWIDLabel.Text = string.format("🔒 <b>Your HWID:</b> <font color='#a55eea'>%s</font>", string.sub(userHWID, 1, 24) .. (#userHWID > 24 and "..." or ""))
HWIDLabel.Font = Enum.Font.GothamMedium
HWIDLabel.TextSize = 10
HWIDLabel.TextColor3 = Color3.fromRGB(200, 205, 220)
HWIDLabel.TextXAlignment = Enum.TextXAlignment.Left
HWIDLabel.ZIndex = 103
HWIDLabel.Parent = HWIDFrame

-- Status Feedback Banner
local StatusLabel = Instance.new("TextLabel")
StatusLabel.Name = "StatusLabel"
StatusLabel.Size = UDim2.new(1, -32, 0, 24)
StatusLabel.Position = UDim2.new(0, 16, 0, 96)
StatusLabel.BackgroundTransparency = 1
StatusLabel.Text = "Please generate your daily key from our website to proceed."
StatusLabel.Font = Enum.Font.GothamMedium
StatusLabel.TextSize = 10
StatusLabel.TextColor3 = Color3.fromRGB(160, 170, 200)
StatusLabel.TextXAlignment = Enum.TextXAlignment.Center
StatusLabel.ZIndex = 102
StatusLabel.Parent = MainCard

-- Key Input Box
local InputContainer = Instance.new("Frame")
InputContainer.Name = "InputContainer"
InputContainer.Size = UDim2.new(1, -32, 0, 42)
InputContainer.Position = UDim2.new(0, 16, 0, 126)
InputContainer.BackgroundColor3 = Color3.fromRGB(24, 27, 42)
InputContainer.BorderSizePixel = 0
InputContainer.ZIndex = 102
InputContainer.Parent = MainCard

local InputCorner = Instance.new("UICorner")
InputCorner.CornerRadius = UDim.new(0, 8)
InputCorner.Parent = InputContainer

local InputStroke = Instance.new("UIStroke")
InputStroke.Color = Color3.fromRGB(70, 75, 110)
InputStroke.Thickness = 1.2
InputStroke.Parent = InputContainer

local KeyTextBox = Instance.new("TextBox")
KeyTextBox.Name = "KeyTextBox"
KeyTextBox.Size = UDim2.new(1, -20, 1, 0)
KeyTextBox.Position = UDim2.new(0, 10, 0, 0)
KeyTextBox.BackgroundTransparency = 1
KeyTextBox.ClearTextOnFocus = false
KeyTextBox.Font = Enum.Font.GothamMedium
KeyTextBox.PlaceholderText = "Paste your license key here..."
KeyTextBox.PlaceholderColor3 = Color3.fromRGB(100, 105, 130)
KeyTextBox.Text = ""
KeyTextBox.TextColor3 = Color3.fromRGB(255, 255, 255)
KeyTextBox.TextSize = 11
KeyTextBox.TextXAlignment = Enum.TextXAlignment.Left
KeyTextBox.ZIndex = 103
KeyTextBox.Parent = InputContainer

-- Button Helper Function
local function createButton(name, text, pos, size, bgColor, icon, callback)
    local btn = Instance.new("TextButton")
    btn.Name = name
    btn.Size = size
    btn.Position = pos
    btn.BackgroundColor3 = bgColor
    btn.Text = (icon and (icon .. "  ") or "") .. text
    btn.Font = Enum.Font.GothamBold
    btn.TextSize = 11
    btn.TextColor3 = Color3.fromRGB(255, 255, 255)
    btn.ZIndex = 103
    btn.Parent = MainCard
    
    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 8)
    corner.Parent = btn
    
    local stroke = Instance.new("UIStroke")
    stroke.Color = Color3.fromRGB(255, 255, 255)
    stroke.Transparency = 0.85
    stroke.Thickness = 1
    stroke.Parent = btn
    
    btn.MouseButton1Click:Connect(callback)
    return btn
end

-- ==============================================================================
--  BUTTON ACTIONS
-- ==============================================================================

-- 1. [GET KEY] BUTTON ACTION
local function handleGetKey()
    local siteUrl = "https://shadow-tares.vercel.app/getkey.html?hwid=" .. tostring(userHWID)
    
    if setclipboard then
        setclipboard(siteUrl)
    end
    
    StatusLabel.TextColor3 = Color3.fromRGB(165, 94, 234)
    StatusLabel.Text = "🔗 Key link copied to clipboard! Opening website..."
    
    pcall(function()
        StarterGui:SetCore("SendNotification", {
            Title = "ShadowTares Hub",
            Text = "Key link copied to clipboard! Opening website...",
            Duration = 5
        })
    end)
end

-- 2. [PASTE CLIPBOARD] BUTTON ACTION
local function handlePasteClipboard()
    local clip = ""
    pcall(function()
        clip = getclipboard()
    end)
    if clip and clip ~= "" then
        KeyTextBox.Text = clip
        StatusLabel.TextColor3 = Color3.fromRGB(46, 213, 115)
        StatusLabel.Text = "📋 Key pasted from clipboard!"
    else
        StatusLabel.TextColor3 = Color3.fromRGB(254, 202, 87)
        StatusLabel.Text = "⚠️ Clipboard is empty! Please copy your key first."
    end
end

-- 3. [SUBMIT / VERIFY KEY] BUTTON ACTION
local function handleVerifyKey()
    local enteredKey = string.gsub(KeyTextBox.Text, "%s+", "")
    local isValid, message = validateKey(enteredKey)
    
    if isValid then
        local isVip = WhitelistMasterKeys[enteredKey] or false
        local now = os.time()
        local activationTime = now

        -- Preserve existing activation time if key was already registered and is still active
        pcall(function()
            if isfile and isfile(KEY_FILE) and readfile then
                local saved = readfile(KEY_FILE)
                local sKey, sTime = string.match(saved, "([^|]+)|?(%d*)")
                sTime = tonumber(sTime) or 0
                if sKey and string.upper(sKey) == string.upper(enteredKey) and sTime > 0 then
                    local elapsed = now - sTime
                    if not isVip and elapsed < 86400 then
                        activationTime = sTime
                    elseif not isVip and elapsed >= 86400 then
                        isValid = false
                        message = "This key has expired! Please get a new key from our website."
                    end
                end
            end
        end)

        if not isValid then
            StatusLabel.TextColor3 = Color3.fromRGB(255, 75, 90)
            StatusLabel.Text = "❌ " .. message
            return
        end

        StatusLabel.TextColor3 = Color3.fromRGB(46, 213, 115)
        StatusLabel.Text = "✅ " .. message .. " Starting Heroes RNG..."
        
        -- Save key to local file for Auto-Login next time
        pcall(function()
            if writefile then
                writefile(KEY_FILE, enteredKey .. "|" .. tostring(activationTime))
            end
        end)
        
        -- Smooth Fade Out Animation
        task.delay(0.6, function()
            local fadeTween = TweenService:Create(MainCard, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
                Position = UDim2.new(0.5, -220, 0.5, -210),
                BackgroundTransparency = 1
            })
            fadeTween:Play()
            fadeTween.Completed:Connect(function()
                KeyGui:Destroy()
                launchHeroesRNG()
            end)
        end)
    else
        StatusLabel.TextColor3 = Color3.fromRGB(255, 75, 90)
        StatusLabel.Text = "❌ " .. message
        
        -- Shake effect on incorrect key
        pcall(function()
            local origPos = MainCard.Position
            for _ = 1, 2 do
                MainCard.Position = origPos + UDim2.new(0, -6, 0, 0)
                task.wait(0.04)
                MainCard.Position = origPos + UDim2.new(0, 6, 0, 0)
                task.wait(0.04)
            end
            MainCard.Position = origPos
        end)
    end
end

-- Create UI Buttons
-- [GET KEY BUTTON] - Purple Highlight
createButton(
    "GetKeyBtn",
    "GET KEY (WEBSITE)",
    UDim2.new(0, 16, 0, 180),
    UDim2.new(0.5, -22, 0, 36),
    Color3.fromRGB(138, 43, 226),
    "🔑",
    handleGetKey
)

-- [PASTE KEY BUTTON] - Dark Slate
createButton(
    "PasteKeyBtn",
    "PASTE KEY",
    UDim2.new(0.5, 6, 0, 180),
    UDim2.new(0.5, -22, 0, 36),
    Color3.fromRGB(36, 40, 62),
    "📋",
    handlePasteClipboard
)

-- [SUBMIT & LAUNCH BUTTON] - Crimson Green Gradient Accent
createButton(
    "SubmitKeyBtn",
    "SUBMIT KEY & LAUNCH SCRIPT",
    UDim2.new(0, 16, 0, 226),
    UDim2.new(1, -32, 0, 42),
    Color3.fromRGB(235, 47, 6),
    "🚀",
    handleVerifyKey
)

-- [FOOTER HELPER BUTTONS] - Website & Discord
createButton(
    "WebsiteBtn",
    "Website",
    UDim2.new(0, 16, 0, 280),
    UDim2.new(0.5, -22, 0, 28),
    Color3.fromRGB(25, 28, 44),
    "🌐",
    function()
        if setclipboard then setclipboard("https://shadow-tares.vercel.app") end
        StatusLabel.TextColor3 = Color3.fromRGB(84, 160, 255)
        StatusLabel.Text = "Website link copied to clipboard!"
    end
)

createButton(
    "DiscordBtn",
    "Join Discord",
    UDim2.new(0.5, 6, 0, 280),
    UDim2.new(0.5, -22, 0, 28),
    Color3.fromRGB(88, 101, 242),
    "💬",
    function()
        if setclipboard then setclipboard(DISCORD_INVITE) end
        StatusLabel.TextColor3 = Color3.fromRGB(88, 101, 242)
        StatusLabel.Text = "Discord invite link copied to clipboard!"
    end
)

-- Footer Note
local FooterLabel = Instance.new("TextLabel")
FooterLabel.Size = UDim2.new(1, -32, 0, 18)
FooterLabel.Position = UDim2.new(0, 16, 1, -26)
FooterLabel.BackgroundTransparency = 1
FooterLabel.Text = "ShadowTares Hub • 100% Free Daily Key • Instant Activation"
FooterLabel.Font = Enum.Font.Gotham
FooterLabel.TextSize = 9
FooterLabel.TextColor3 = Color3.fromRGB(100, 105, 130)
FooterLabel.TextXAlignment = Enum.TextXAlignment.Center
FooterLabel.ZIndex = 102
FooterLabel.Parent = MainCard

print("[ShadowTares Hub] Key System initialized successfully!")
