-- ==========================================================
--  DELTA EXECUTOR - HEROES RNG SCRIPT (RAYFIELD EDITION)
--  Compatibility: Delta Executor (Android / iOS / Windows)
-- ==========================================================

local env = (getfenv and getfenv()) or _G
local genv = (rawget and rawget(env, "getgenv") and env.getgenv()) or env

-- Safe Executor Global Definitions
local gethwid_fn = genv.gethwid or genv.get_hwid or (genv.syn and genv.syn.get_hwid) or genv.rbx_gethwid
local setclipboard_fn = genv.setclipboard or genv.toclipboard or (function(str) pcall(function() print("Clipboard:", str) end) end)

local Players = game:GetService("Players")
local StarterGui = game:GetService("StarterGui")
local LocalPlayer = Players.LocalPlayer

local function getPlayerHWID()
   local id = ""
   pcall(function()
      if gethwid_fn then
         id = tostring(gethwid_fn())
      end
   end)
   if not id or id == "" or id == "nil" then
      id = LocalPlayer and tostring(LocalPlayer.UserId) or "ST_GUEST"
   end
   return id
end

local userHWID = getPlayerHWID()
local siteUrl = "https://shadow-tares.vercel.app/#key-system?hwid=" .. tostring(userHWID)

-- Load Rayfield UI Library
local Rayfield = loadstring(game:HttpGet('https://sirius.menu/rayfield'))()

local Window = Rayfield:CreateWindow({
   Name = "👑 Heroes RNG Hub | Delta Edition",
   LoadingTitle = "Loading Heroes RNG Suite...",
   LoadingSubtitle = "by ShadowTares",
   ConfigurationSaving = {
      Enabled = true,
      FolderName = "HeroesRNGConfig",
      FileName = "MainConfig"
   },
   Discord = {
      Enabled = false,
      Invite = "",
      RememberJoins = true
   },
   KeySystem = true,
   KeySettings = {
      Title = "ShadowTares Hub | Key System",
      Subtitle = "Heroes RNG Suite",
      Note = "Get your free daily key from our website!",
      FileName = "ShadowTares_Key",
      SaveKey = true,
      GrabKeyFromSite = false,
      Key = {"ShadowTares-VIP", "ST-HEROES-2025", "SHADOWTARES-ON-TOP", "VIP-2025", "FREE-KEY", "DELTA-HEROES-KEY"},
      Actions = {
         {
            Text = "Get Key (Website)",
            OnPress = function()
               local currentHWID = getPlayerHWID()
               local link = "https://shadow-tares.vercel.app/#key-system?hwid=" .. tostring(currentHWID)
               if setclipboard_fn then
                  setclipboard_fn(link)
                  pcall(function()
                     StarterGui:SetCore("SendNotification", {
                        Title = "ShadowTares Hub",
                        Text = "Key link copied to clipboard! Opening website...",
                        Duration = 5
                     })
                  end)
               end
            end
         }
      }
   }
})

-- Services
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TeleportService = game:GetService("TeleportService")
local Character = LocalPlayer and LocalPlayer.Character
local Humanoid = Character and Character:FindFirstChildOfClass("Humanoid")
local RootPart = Character and (Character:FindFirstChild("HumanoidRootPart") or Character.PrimaryPart)

LocalPlayer.CharacterAdded:Connect(function(char)
   Character = char
   Humanoid = char:WaitForChild("Humanoid", 3) or char:FindFirstChildOfClass("Humanoid")
   RootPart = char:WaitForChild("HumanoidRootPart", 3) or char.PrimaryPart
end)

-- Executor References
local getconnections = genv.getconnections or (rawget and rawget(genv, "getconnections"))

-- Helpers
local function parseCost(str)
   if not str then return 0 end
   local clean = string.gsub(tostring(str), "[,%s%$]+", "")
   local num, suf = string.match(clean, "^([%d%.]+)([kKmMbBtT]?)$")
   if not num then
      num = string.match(clean, "%d+%.?%d*")
      if not num then return 0 end
      return tonumber(num) or 0
   end
   local val = tonumber(num) or 0
   suf = string.lower(suf or "")
   if suf == "k" then return val * 1000
   elseif suf == "m" then return val * 1000000
   elseif suf == "b" then return val * 1000000000
   end
   return val
end

local function getGold()
   local leaderstats = LocalPlayer:FindFirstChild("leaderstats")
   if leaderstats then
      local g = leaderstats:FindFirstChild("Gold") or leaderstats:FindFirstChild("Coins")
      if g then return parseCost(g.Value) end
   end
   return 999999999
end

local function getLevel()
   local leaderstats = LocalPlayer:FindFirstChild("leaderstats")
   if leaderstats then
      local lvl = leaderstats:FindFirstChild("Level")
      if lvl then return tonumber(lvl.Value) or 1 end
   end
   return 1
end

-- Tabs
local UpgradeTab = Window:CreateTab("Upgrades", 4483362458)
local RollTab = Window:CreateTab("Roll & Heroes", 4483362458)
local FarmTab = Window:CreateTab("Farm & Drops", 4483362458)
local PlayerTab = Window:CreateTab("Player & Movement", 4483362458)
local TeleportTab = Window:CreateTab("Teleports", 4483362458)

-- ==========================================
-- 1. UPGRADES TAB (Cheapest First)
-- ==========================================
UpgradeTab:CreateSection("Auto Upgrades (Lowest to Highest Cost)")

local autoUpgrade = false
UpgradeTab:CreateToggle({
   Name = "Auto Upgrade (Cheapest First)",
   CurrentValue = false,
   Flag = "AutoUpgradeFlag",
   Callback = function(Value)
      autoUpgrade = Value
      task.spawn(function()
         while autoUpgrade do
            pcall(function()
               local playerGui = LocalPlayer:FindFirstChild("PlayerGui")
               local available = {}
               if playerGui then
                  for _, node in ipairs(playerGui:GetDescendants()) do
                     if (node:IsA("GuiButton") or node:IsA("Frame")) and node.Visible then
                        local costLabel = nil
                        local isLocked = false
                        for _, child in ipairs(node:GetDescendants()) do
                           if child:IsA("TextLabel") and child.Visible then
                              if child.Text == "?" then isLocked = true end
                              if string.find(child.Text, "%d") then costLabel = child end
                           end
                        end
                        if not isLocked and costLabel then
                           local cost = parseCost(costLabel.Text)
                           if cost > 0 and cost < 1e12 then
                              table.insert(available, {Cost = cost, Node = node})
                           end
                        end
                     end
                  end
               end
               table.sort(available, function(a, b) return a.Cost < b.Cost end)
               local myGold = getGold()
               for _, upg in ipairs(available) do
                  if myGold >= upg.Cost then
                     local btn = upg.Node:IsA("GuiButton") and upg.Node or upg.Node:FindFirstChildWhichIsA("GuiButton", true)
                     if btn and getconnections then
                        for _, c in pairs(getconnections(btn.MouseButton1Click)) do c:Fire() end
                     end
                     task.wait(0.1)
                  end
               end
            end)
            task.wait(0.4)
         end
      end)
   end,
})

local autoPrestige = false
local prestigeLevel = 20
UpgradeTab:CreateToggle({
   Name = "Auto Prestige",
   CurrentValue = false,
   Flag = "AutoPrestigeFlag",
   Callback = function(Value)
      autoPrestige = Value
      task.spawn(function()
         while autoPrestige do
            if getLevel() >= prestigeLevel then
               local pGui = LocalPlayer:FindFirstChild("PlayerGui")
               if pGui then
                  for _, d in ipairs(pGui:GetDescendants()) do
                     if d:IsA("GuiButton") and string.find(string.lower(d.Text or ""), "prestige") then
                        for _, c in pairs(getconnections(d.MouseButton1Click)) do c:Fire() end
                     end
                  end
               end
            end
            task.wait(2)
         end
      end)
   end,
})

UpgradeTab:CreateSlider({
   Name = "Target Prestige Level",
   Range = {5, 50},
   Increment = 1,
   Suffix = " Level",
   CurrentValue = 20,
   Flag = "PrestigeLevelSlider",
   Callback = function(Value)
      prestigeLevel = Value
   end,
})

-- ==========================================
-- 2. ROLL & HEROES TAB
-- ==========================================
RollTab:CreateSection("Auto Roll")

local autoRoll = false
local skipAnim = true
RollTab:CreateToggle({
   Name = "Ultra Fast Auto Roll",
   CurrentValue = false,
   Flag = "AutoRollFlag",
   Callback = function(Value)
      autoRoll = Value
      task.spawn(function()
         while autoRoll do
            pcall(function()
               local pGui = LocalPlayer:FindFirstChild("PlayerGui")
               if pGui then
                  for _, d in ipairs(pGui:GetDescendants()) do
                     if d:IsA("GuiButton") and (d.Name == "Roll" or string.find(string.lower(d.Name), "roll")) then
                        if getconnections then
                           for _, c in pairs(getconnections(d.MouseButton1Click)) do c:Fire() end
                        end
                     end
                  end
               end
            end)
            task.wait(skipAnim and 0.08 or 0.35)
         end
      end)
   end,
})

RollTab:CreateToggle({
   Name = "Skip Roll Animation",
   CurrentValue = true,
   Flag = "SkipAnimFlag",
   Callback = function(Value)
      skipAnim = Value
   end,
})

local autoEquipBest = false
RollTab:CreateToggle({
   Name = "Auto Equip Best Heroes (All Slots)",
   CurrentValue = false,
   Flag = "AutoEquipBestFlag",
   Callback = function(Value)
      autoEquipBest = Value
      task.spawn(function()
         while autoEquipBest do
            pcall(function()
               local pGui = LocalPlayer:FindFirstChild("PlayerGui")
               if pGui then
                  for _, d in ipairs(pGui:GetDescendants()) do
                     if d:IsA("GuiButton") and string.find(string.lower(d.Text or ""), "equip best") then
                        if getconnections then
                           for _, c in pairs(getconnections(d.MouseButton1Click)) do c:Fire() end
                        end
                     end
                  end
               end
            end)
            task.wait(2.5)
         end
      end)
   end,
})

-- ==========================================
-- 3. FARM & DROPS TAB
-- ==========================================
FarmTab:CreateSection("Magnet Drops (Gold & XP Orbs)")

local autoMagnet = false
local magnetRange = 150
FarmTab:CreateToggle({
   Name = "Vacuum / Magnet Drops",
   CurrentValue = false,
   Flag = "AutoMagnetFlag",
   Callback = function(Value)
      autoMagnet = Value
      task.spawn(function()
         while autoMagnet do
            if RootPart then
               for _, obj in ipairs(Workspace:GetDescendants()) do
                  if obj:IsA("BasePart") and (string.find(string.lower(obj.Name), "gold") or string.find(string.lower(obj.Name), "orb") or string.find(string.lower(obj.Name), "drop")) then
                     if (RootPart.Position - obj.Position).Magnitude <= magnetRange then
                        obj.CFrame = RootPart.CFrame
                     end
                  end
               end
            end
            task.wait(0.2)
         end
      end)
   end,
})

-- ==========================================
-- 4. PLAYER & MOVEMENT TAB
-- ==========================================
PlayerTab:CreateSection("Movement Modifications")

local walkSpeedEnabled = false
local walkSpeedVal = 16
PlayerTab:CreateToggle({
   Name = "WalkSpeed Bypass",
   CurrentValue = false,
   Flag = "WalkSpeedToggle",
   Callback = function(Value)
      walkSpeedEnabled = Value
      if not Value and Humanoid then Humanoid.WalkSpeed = 16 end
   end,
})

PlayerTab:CreateSlider({
   Name = "Speed Value",
   Range = {16, 300},
   Increment = 1,
   Suffix = " Speed",
   CurrentValue = 16,
   Flag = "SpeedSlider",
   Callback = function(Value)
      walkSpeedVal = Value
   end,
})

RunService.Heartbeat:Connect(function()
   if walkSpeedEnabled and Humanoid then
      Humanoid.WalkSpeed = walkSpeedVal
   end
end)

local noclip = false
PlayerTab:CreateToggle({
   Name = "Noclip (Walk Through Walls)",
   CurrentValue = false,
   Flag = "NoclipToggle",
   Callback = function(Value)
      noclip = Value
   end,
})

RunService.Stepped:Connect(function()
   if noclip and Character then
      for _, p in pairs(Character:GetDescendants()) do
         if p:IsA("BasePart") and p.CanCollide then
            p.CanCollide = false
         end
      end
   end
end)

local infJump = false
PlayerTab:CreateToggle({
   Name = "Infinite Jump",
   CurrentValue = false,
   Flag = "InfJumpToggle",
   Callback = function(Value)
      infJump = Value
   end,
})

UserInputService.JumpRequest:Connect(function()
   if infJump and Humanoid then
      Humanoid:ChangeState("Jumping")
   end
end)

-- ==========================================
-- 5. TELEPORTS TAB
-- ==========================================
TeleportTab:CreateSection("Biomes & Zones")

local zones = {
   ["Spawn Area"] = Vector3.new(0, 10, 0),
   ["Forest (Start Zone)"] = Vector3.new(12, 10, 65),
   ["The Beach"] = Vector3.new(45, 12, 240),
   ["Dark Forest"] = Vector3.new(-80, 15, 420),
   ["Boss / Event Arena"] = Vector3.new(150, 20, 600),
}

for name, pos in pairs(zones) do
   TeleportTab:CreateButton({
      Name = "Teleport to " .. name,
      Callback = function()
         if RootPart then
            RootPart.CFrame = CFrame.new(pos + Vector3.new(0, 3, 0))
         end
      end,
   })
end

Rayfield:Notify({
   Title = "Heroes RNG Hub Loaded!",
   Content = "Cheapest-First Upgrades & Auto Roll Ready!",
   Duration = 4,
   Image = 4483362458,
})
