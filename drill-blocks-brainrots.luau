-- Drill Blocks for Brainrots — BRUTAL (Rayfield Gen2)
-- Target: Drill Blocks for Brainrots (placeId 78177131121429, universeId 10156435104)
-- Executor: Real. Live-verified exploits: SpinWheel(true) cash print, RequestCollectCash own pads,
-- IncrementStrength(amount), plus ESP for workspace.Items brainrots and client movement cheats.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local LocalPlayer = Players.LocalPlayer

local okLoad, Rayfield = pcall(function()
    return loadstring(game:HttpGet("https://sirius.menu/gen2"))()
end)
if not okLoad or not Rayfield then
    error("Rayfield Gen2 failed to load: " .. tostring(Rayfield))
end

local WINDOW_NAME = "Drill Blocks — BRUTAL"
pcall(function()
    local old = getgenv().DrillBlocksBrutalWindow
    if old then
        pcall(function() old:Unload() end)
    end
end)

local window = Rayfield:CreateWindow({
    name = WINDOW_NAME,
    subtitle = "Drill Blocks for Brainrots · infinite cash + farm suite",
    sidebarLayout = true,
})
getgenv().DrillBlocksBrutalWindow = window

local function notify(title, content, duration)
    pcall(function()
        window:Notify({ title = title, content = content, duration = duration or 4 })
    end)
end

-- Remotes ---------------------------------------------------------------------
local RE = ReplicatedStorage:WaitForChild("Network"):WaitForChild("RemoteEvents")

local function fire(name, ...)
    local ev = RE:FindFirstChild(name)
    if not ev then return false end
    local args = { ... }
    local n = select("#", ...)
    local ok = pcall(function() ev:FireServer(table.unpack(args, 1, n)) end)
    return ok
end

-- State -----------------------------------------------------------------------
local state = {
    spin = false, spinInterval = 0.25,
    collect = false, collectInterval = 0.4,
    autoStrength = false, strengthInterval = 0.5, strengthAmount = 1, reserve = 0,
    autoClaim = false,
    esp = false, espMax = 800,
    speedOn = false, speedVal = 90,
    jumpOn = false, jumpVal = 110,
    infJump = false,
}

getgenv().DrillBlocksState = state

local function getRoot()
    local ch = LocalPlayer.Character
    return ch and ch:FindFirstChild("HumanoidRootPart"), ch
end

local function getHumanoid()
    local ch = LocalPlayer.Character
    return ch and ch:FindFirstChildOfClass("Humanoid"), ch
end

-- Money parsing ---------------------------------------------------------------
local SUFFIX = { K = 1e3, M = 1e6, B = 1e9, T = 1e12, QA = 1e15, QI = 1e18, SX = 1e21, SP = 1e24, O = 1e27, N = 1e30 }
local function readMoney()
    local ls = LocalPlayer:FindFirstChild("leaderstats")
    local m = ls and ls:FindFirstChild("Money")
    if not m then return 0 end
    if type(m.Value) == "number" then return m.Value end
    local s = tostring(m.Value):gsub(",", ""):gsub("%s", "")
    local num, suf = s:match("^([%d%.]+)(%a*)$")
    if not num then return 0 end
    local n = tonumber(num) or 0
    if suf and suf ~= "" then
        local mult = SUFFIX[string.upper(suf)]
        if not mult then
            local c = string.upper(string.sub(suf, 1, 1))
            mult = SUFFIX[c] or 1
        end
        n = n * mult
    end
    return n
end

local function fmtMoney(n)
    if n >= 1e12 then return string.format("%.2fT", n / 1e12) end
    if n >= 1e9 then return string.format("%.2fB", n / 1e9) end
    if n >= 1e6 then return string.format("%.2fM", n / 1e6) end
    if n >= 1e3 then return string.format("%.1fK", n / 1e3) end
    return tostring(math.floor(n))
end

-- Owned base detection --------------------------------------------------------
local ownedBases = {}
local lastOwnedScan = 0

local function refreshOwnedBases()
    local now = os.clock()
    if now - lastOwnedScan < 3 and #ownedBases > 0 then return end
    lastOwnedScan = now
    local bases = workspace:FindFirstChild("Bases")
    if not bases then return end
    local uidStr = tostring(LocalPlayer.UserId)
    local found = {}
    for _, b in ipairs(bases:GetChildren()) do
        local mine = false
        local ok, desc = pcall(function() return b:GetDescendants() end)
        if ok then
            for _, d in ipairs(desc) do
                local o = d:GetAttribute("Owner")
                if o == LocalPlayer.UserId or o == uidStr or o == LocalPlayer.Name then
                    mine = true
                    break
                end
                if d:IsA("StringValue") and d.Name == "Owner" and (d.Value == LocalPlayer.Name or d.Value == uidStr) then
                    mine = true
                    break
                end
            end
        end
        if mine then found[#found + 1] = b end
    end
    ownedBases = found
end

local function collectOwnedCash()
    refreshOwnedBases()
    local fired = 0
    for _, b in ipairs(ownedBases) do
        local slots = b:FindFirstChild("Slots")
        if slots then
            for _, s in ipairs(slots:GetChildren()) do
                local m = s:FindFirstChild("Money")
                local g = m and m:FindFirstChild("MoneyGui")
                if m and g then
                    local amt = g:GetAttribute("Amount")
                    if type(amt) == "number" and amt > 0 then
                        fire("RequestCollectCash", m)
                        fired = fired + 1
                    end
                end
            end
        end
    end
    return fired
end

-- Title -----------------------------------------------------------------------
local farmTab = window:CreateTab({ name = "Money Farm" })
local playerTab = window:CreateTab({ name = "Player" })
local espTab = window:CreateTab({ name = "Brainrot ESP" })
local toolTab = window:CreateTab({ name = "Remotes & Shovels" })

-- MONEY FARM ------------------------------------------------------------------
farmTab:CreateSection({ name = "Cash Printer (working exploit)" })

farmTab:CreateToggle({
    name = "Spin Wheel Rapid Fire",
    description = "Fires SpinWheel:FireServer(true) every interval. Instantly cashes out all PaidSpins + free spins (verified: ~5 spins paid 10M+). Free spin regenerates on a ~22 min cooldown, so this is not infinite by itself.",
    value = false,
    callback = function(enable)
        state.spin = enable
        if enable then notify("Spin Wheel", "Rapid fire ON - burning available spins", 2) else notify("Spin Wheel", "Rapid fire OFF", 2) end
    end,
})

local spinSpeed
spinSpeed = farmTab:CreateSlider({
    name = "Spin Interval",
    description = "Delay between SpinWheel fires. Lower = more cash. Too low just gets throttled.",
    range = { 0.1, 2.0 },
    increment = 0.05,
    value = state.spinInterval,
    suffix = " s",
    callback = function(value)
        state.spinInterval = value
    end,
})

farmTab:CreateButton({
    name = "Spin Once",
    description = "Fire one paid-luck spin right now.",
    callback = function()
        fire("SpinWheel", true)
        notify("Spin Wheel", "Fired SpinWheel(true)", 2)
    end,
})

farmTab:CreateButton({
    name = "Read Spin Wheel Status",
    description = "Reads PaidSpins, FreeAvailable and CooldownRemaining from the server.",
    callback = function()
        local conn = RE.SpinWheelData.OnClientEvent:Connect(function(a)
            if type(a) ~= "table" then return end
            notify("Spin Wheel Status", "PaidSpins=" .. tostring(a.PaidSpins) .. " Free=" .. tostring(a.FreeAvailable) .. " Cooldown=" .. tostring(math.floor(tonumber(a.CooldownRemaining) or 0)) .. "s", 5)
        end)
        fire("RequestSpinWheelData")
        task.delay(1, function() pcall(function() conn:Disconnect() end) end)
    end,
})

farmTab:CreateButton({
    name = "Spin x25 Burst",
    description = "Fire 25 spins back-to-back with a tiny delay.",
    callback = function()
        task.spawn(function()
            for _ = 1, 25 do
                fire("SpinWheel", true)
                task.wait(0.12)
            end
            notify("Spin Wheel", "25 spins fired. Money: " .. fmtMoney(readMoney()), 3)
        end)
    end,
})

farmTab:CreateSection({ name = "Auto Collect Cash Pads" })

farmTab:CreateToggle({
    name = "Auto Collect Own Pads",
    description = "Fires RequestCollectCash on every funded Money part in your own base. Verified working.",
    value = false,
    callback = function(enable)
        state.collect = enable
    end,
})

farmTab:CreateSlider({
    name = "Collect Interval",
    description = "How often to sweep your base cash pads.",
    range = { 0.2, 5.0 },
    increment = 0.1,
    value = state.collectInterval,
    suffix = " s",
    callback = function(value)
        state.collectInterval = value
    end,
})

farmTab:CreateButton({
    name = "Collect Now",
    description = "Sweep your own base once.",
    callback = function()
        local n = collectOwnedCash()
        notify("Collect Cash", "Fired on " .. tostring(n) .. " funded pad(s). Money: " .. fmtMoney(readMoney()), 3)
    end,
})

farmTab:CreateSection({ name = "Auto Buy Strength" })

local strengthAmountDD
strengthAmountDD = farmTab:CreateDropdown({
    name = "Strength Amount",
    description = "Argument to IncrementStrength:FireServer(amount). 1 is cheapest and safest.",
    options = { "1", "10" },
    value = "1",
    callback = function(value)
        if type(value) == "table" then value = value[1] end
        state.strengthAmount = tonumber(value) or 1
    end,
})

farmTab:CreateToggle({
    name = "Auto Buy Strength",
    description = "Fires IncrementStrength while your money is above the reserve.",
    value = false,
    callback = function(enable)
        state.autoStrength = enable
    end,
})

farmTab:CreateSlider({
    name = "Money Reserve",
    description = "Never auto-buy while money is below this amount.",
    range = { 0, 5000000 },
    increment = 50000,
    value = state.reserve,
    callback = function(value)
        state.reserve = value
    end,
})

farmTab:CreateButton({
    name = "Buy Strength Once",
    description = "Fire one IncrementStrength with the selected amount.",
    callback = function()
        fire("IncrementStrength", state.strengthAmount)
        task.wait(0.25)
        fire("Strength")
        notify("Strength", "Bought +" .. tostring(state.strengthAmount) .. ". Money: " .. fmtMoney(readMoney()), 2)
    end,
})

farmTab:CreateSection({ name = "Free Claims" })

farmTab:CreateToggle({
    name = "Auto Claim Rewards",
    description = "Periodically fires OfflineEarnings('claim') and DailyRewards('claim'). Harmless if nothing is claimable.",
    value = false,
    callback = function(enable)
        state.autoClaim = enable
    end,
})

farmTab:CreateButton({
    name = "Claim Offline + Daily + Season",
    description = "Fire claim remotes right now.",
    callback = function()
        fire("OfflineEarnings", "claim")
        fire("DailyRewards", "claim")
        fire("SeasonPass", "claim")
        notify("Claims", "Fired OfflineEarnings, DailyRewards, SeasonPass claims", 3)
    end,
})

-- PLAYER ----------------------------------------------------------------------
playerTab:CreateSection({ name = "Movement" })

local savedSpeed, savedJump
local function applySpeed()
    local hum = getHumanoid()
    if not hum then return end
    if state.speedOn then
        if not savedSpeed then savedSpeed = hum.WalkSpeed end
        hum.WalkSpeed = state.speedVal
    else
        if savedSpeed then hum.WalkSpeed = savedSpeed; savedSpeed = nil end
    end
end

playerTab:CreateToggle({
    name = "Speed Hack",
    description = "Client-side WalkSpeed override. Reapplies after respawn.",
    value = false,
    callback = function(enable)
        state.speedOn = enable
        if not enable then
            local hum = getHumanoid()
            if hum and savedSpeed then hum.WalkSpeed = savedSpeed; savedSpeed = nil end
        end
    end,
})

playerTab:CreateSlider({
    name = "WalkSpeed",
    description = "Target walk speed.",
    range = { 20, 500 },
    increment = 5,
    value = state.speedVal,
    callback = function(value)
        state.speedVal = value
        if state.speedOn then applySpeed() end
    end,
})

playerTab:CreateToggle({
    name = "Jump Power Hack",
    description = "Client-side JumpPower override.",
    value = false,
    callback = function(enable)
        state.jumpOn = enable
        if not enable then
            local hum = getHumanoid()
            if hum and savedJump then hum.UseJumpPower = true; hum.JumpPower = savedJump; savedJump = nil end
        end
    end,
})

playerTab:CreateSlider({
    name = "Jump Power Amount",
    description = "Target jump power.",
    range = { 50, 600 },
    increment = 10,
    value = state.jumpVal,
    callback = function(value)
        state.jumpVal = value
        if state.jumpOn then
            local hum = getHumanoid()
            if hum then
                if not savedJump then savedJump = hum.JumpPower end
                hum.UseJumpPower = true
                hum.JumpPower = state.jumpVal
            end
        end
    end,
})

playerTab:CreateToggle({
    name = "Infinite Jump",
    description = "Jump again in mid-air.",
    value = false,
    callback = function(enable)
        state.infJump = enable
    end,
})

playerTab:CreateSection({ name = "Teleport" })

playerTab:CreateButton({
    name = "Teleport to My Base",
    description = "Move your character to your base spawn.",
    callback = function()
        refreshOwnedBases()
        local b = ownedBases[1]
        local root = getRoot()
        if not b then notify("Teleport", "Could not find your base (Owner attribute).", 3) return end
        local spawnPart = b:FindFirstChild("Spawn") or b:FindFirstChild("Board")
        if not spawnPart or not root then notify("Teleport", "Missing spawn or character.", 3) return end
        local dest = spawnPart.Position + Vector3.new(0, 8, 0)
        root.CFrame = CFrame.new(dest)
        notify("Teleport", "Moved to base " .. b.Name, 3)
    end,
})

playerTab:CreateButton({
    name = "Teleport to Nearest Brainrot",
    description = "Moves you next to the closest model in workspace.Items.",
    callback = function()
        local root = getRoot()
        local items = workspace:FindFirstChild("Items")
        if not root or not items then notify("Teleport", "No character or Items folder.", 3) return end
        local best, bestD = nil, math.huge
        for _, m in ipairs(items:GetChildren()) do
            local ok, pos = pcall(function() return m:GetPivot().Position end)
            if ok and pos then
                local d = (pos - root.Position).Magnitude
                if d < bestD then bestD = d; best = pos end
            end
        end
        if not best then notify("Teleport", "No brainrot models found.", 3) return end
        root.CFrame = CFrame.new(best + Vector3.new(0, 6, 0))
        notify("Teleport", "Jumped to nearest brainrot (" .. math.floor(bestD) .. "m away)", 3)
    end,
})

-- ESP -------------------------------------------------------------------------
local espLabels = {}
local espRenderConn = nil

local function mutationColor(mut)
    local m = string.lower(tostring(mut or "Normal"))
    if m == "normal" then return Color3.fromRGB(255, 255, 255) end
    if m:find("galaxy") or m:find("void") or m:find("cosmic") then return Color3.fromRGB(190, 90, 255) end
    if m:find("gold") then return Color3.fromRGB(255, 205, 40) end
    if m:find("diamond") or m:find("crystal") then return Color3.fromRGB(80, 230, 255) end
    if m:find("rainbow") then return Color3.fromRGB(255, 120, 220) end
    if m:find("admin") or m:find("blood") or m:find("demon") then return Color3.fromRGB(255, 70, 70) end
    return Color3.fromRGB(255, 140, 40)
end

local function clearEsp()
    for _, lbl in pairs(espLabels) do
        pcall(function() lbl.Visible = false; lbl:Remove() end)
    end
    espLabels = {}
end

local function updateEsp()
    if not state.esp then return end
    local items = workspace:FindFirstChild("Items")
    local root = getRoot()
    local cam = workspace.CurrentCamera
    if not items or not root or not cam then return end
    local seen = {}
    local origin = root.Position
    for _, m in ipairs(items:GetChildren()) do
        if m:IsA("Model") then
            local ok, pos = pcall(function() return m:GetPivot().Position end)
            if ok and pos then
                local d = (pos - origin).Magnitude
                if d <= state.espMax then
                    local screen, onScreen = cam:WorldToViewportPoint(pos + Vector3.new(0, 3, 0))
                    if onScreen and screen.Z > 0 then
                        local lbl = espLabels[m]
                        if not lbl then
                            local ok2, created = pcall(function() return Drawing.new("Text") end)
                            if ok2 and created then
                                created.Size = 15
                                created.Center = true
                                created.Outline = true
                                created.OutlineColor = Color3.new(0, 0, 0)
                                created.Font = 2
                                espLabels[m] = created
                                lbl = created
                            end
                        end
                        if lbl then
                            seen[m] = true
                            local mut = m:GetAttribute("Mutation") or "Normal"
                            local traits = m:GetAttribute("Traits")
                            local tStr = ""
                            if type(traits) == "string" and traits ~= "" then
                                tStr = " {" .. string.sub(traits, 1, 26) .. "}"
                            end
                            local color = mutationColor(mut)
                            lbl.Text = m.Name .. " [" .. tostring(mut) .. "]" .. tStr .. " " .. math.floor(d) .. "m"
                            lbl.Color = color
                            lbl.Position = Vector2.new(screen.X, screen.Y)
                            lbl.Visible = true
                        end
                    end
                end
            end
        end
    end
    for m, lbl in pairs(espLabels) do
        if not seen[m] then
            pcall(function() lbl.Visible = false end)
        end
    end
end

espTab:CreateSection({ name = "Brainrot ESP (workspace.Items)" })

espTab:CreateToggle({
    name = "Brainrot ESP",
    description = "Labels every brainrot in the world with name, mutation, traits and distance.",
    value = false,
    callback = function(enable)
        state.esp = enable
        if not enable then clearEsp() end
    end,
})

espTab:CreateSlider({
    name = "ESP Max Distance",
    description = "Hide labels farther than this.",
    range = { 50, 3000 },
    increment = 50,
    value = state.espMax,
    suffix = " studs",
    callback = function(value)
        state.espMax = value
    end,
})

-- REMOTES & SHOVELS -----------------------------------------------------------

toolTab:CreateSection({ name = "Brainrot Actions" })

toolTab:CreateButton({
    name = "Sell All Brainrots",
    description = "Fires SellAll:FireServer().",
    callback = function()
        fire("SellAll")
        notify("Sell All", "Fired SellAll", 2)
    end,
})

toolTab:CreateButton({
    name = "Request Inventory",
    description = "Fires Inventory:FireServer() to refresh inventory data.",
    callback = function()
        fire("Inventory")
        notify("Inventory", "Fired Inventory", 2)
    end,
})

toolTab:CreateButton({
    name = "Refresh Strength",
    description = "Fires Strength:FireServer() to pull current strength values.",
    callback = function()
        fire("Strength")
        notify("Strength", "Requested Strength state", 2)
    end,
})

toolTab:CreateButton({
    name = "Rebirth (uses your rebirths)",
    description = "Fires Rebirth:FireServer(). Only use when you actually want to rebirth.",
    callback = function()
        fire("Rebirth")
        notify("Rebirth", "Fired Rebirth:FireServer()", 2)
    end,
})

toolTab:CreateSection({ name = "Shovels / Drills" })

local shovelNames = {}
pcall(function()
    local cfg = require(ReplicatedStorage:WaitForChild("Configurations"):WaitForChild("Modules"):WaitForChild("ShovelsConfigurations"))
    for name in pairs(cfg) do
        shovelNames[#shovelNames + 1] = tostring(name)
    end
    table.sort(shovelNames)
end)
if #shovelNames == 0 then
    shovelNames = { "Wooden Drill", "Power Drill", "Steel Drill" }
end

local selectedShovel = shovelNames[1]
toolTab:CreateDropdown({
    name = "Drill",
    description = "Choose a drill/shovel from the game's ShovelsConfigurations.",
    options = shovelNames,
    value = selectedShovel,
    callback = function(value)
        if type(value) == "table" then value = value[1] end
        if value then selectedShovel = tostring(value) end
    end,
})

toolTab:CreateButton({
    name = "Equip Drill",
    description = "Fires EquipShovel(name). Server only accepts drills you own.",
    callback = function()
        fire("EquipShovel", selectedShovel)
        task.wait(0.2)
        fire("RequestShovelData")
        notify("Equip Shovel", "Fired EquipShovel('" .. selectedShovel .. "')", 2)
    end,
})

toolTab:CreateButton({
    name = "Buy Drill",
    description = "Fires BuyShovel(name). Server checks price and funds.",
    callback = function()
        fire("BuyShovel", selectedShovel)
        task.wait(0.2)
        fire("RequestShovelData")
        notify("Buy Shovel", "Fired BuyShovel('" .. selectedShovel .. "')", 2)
    end,
})

toolTab:CreateButton({
    name = "Read Shovel Data",
    description = "Fires RequestShovelData:FireServer() and prints the reply in the console.",
    callback = function()
        local conn = RE.ShovelData.OnClientEvent:Connect(function(a, b)
            local count = type(a) == "table" and #a or 0
            notify("ShovelData", "Owned count=" .. tostring(count) .. " Equipped=" .. tostring(b), 3)
        end)
        fire("RequestShovelData")
        task.delay(1, function() pcall(function() conn:Disconnect() end) end)
    end,
})

-- BACKGROUND LOOPS ------------------------------------------------------------
task.spawn(function()
    while true do
        if state.spin then
            fire("SpinWheel", true)
        end
        task.wait(state.spin and state.spinInterval or 0.2)
    end
end)

task.spawn(function()
    while true do
        if state.collect then
            pcall(collectOwnedCash)
        end
        task.wait(state.collect and state.collectInterval or 0.3)
    end
end)

task.spawn(function()
    while true do
        if state.autoStrength and RE:FindFirstChild("IncrementStrength") then
            if readMoney() >= state.reserve then
                fire("IncrementStrength", state.strengthAmount)
            end
        end
        task.wait(state.autoStrength and state.strengthInterval or 0.4)
    end
end)

task.spawn(function()
    while true do
        if state.autoClaim then
            fire("OfflineEarnings", "claim")
            fire("DailyRewards", "claim")
            task.wait(15)
        else
            task.wait(1)
        end
    end
end)

task.spawn(function()
    while true do
        local hum = getHumanoid()
        if hum then
            if state.speedOn then
                if not savedSpeed then savedSpeed = hum.WalkSpeed end
                if hum.WalkSpeed ~= state.speedVal then hum.WalkSpeed = state.speedVal end
            end
            if state.jumpOn then
                if not savedJump then savedJump = hum.JumpPower end
                if hum.JumpPower ~= state.jumpVal then hum.UseJumpPower = true; hum.JumpPower = state.jumpVal end
            end
        end
        task.wait(0.3)
    end
end)

task.spawn(function()
    while true do
        if state.esp then
            pcall(updateEsp)
        end
        task.wait(0.12)
    end
end)

UserInputService.JumpRequest:Connect(function()
    if state.infJump then
        local hum, ch = getHumanoid()
        if hum and ch and hum.FloorMaterial == Enum.Material.Air then
            hum:ChangeState(Enum.HumanoidStateType.Jumping)
        end
    end
end)

getgenv().DrillBlocksDebug = {
    collectOwnedCash = collectOwnedCash,
    refreshOwnedBases = refreshOwnedBases,
    readMoney = readMoney,
    updateEsp = updateEsp,
    clearEsp = clearEsp,
}

notify("BRUTAL loaded", "Money Farm: rapid-fire Spin Wheel, Auto Collect Own Pads, Auto Buy Strength. Brainrot ESP + teleport + movement cheats ready.", 6)
