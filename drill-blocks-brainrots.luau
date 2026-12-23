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
    farmRun = false, farmWild = true, farmDelay = 0.28,
    espTracers = false,
}

local spinStatus = nil
local spinLastRequest = 0

local farm = {
    running = false,
    busy = false,
    stolen = 0,
    placed = 0,
    wildPicked = 0,
    fails = 0,
    retryAt = 0,
    skipUntil = {},
}

getgenv().DrillBlocksState = state
getgenv().DrillBlocksFarm = farm

-- Spin wheel status tracker (stops burning requests when out of spins)
pcall(function()
    local ev = RE:WaitForChild("SpinWheelData", 10)
    if ev then
        ev.OnClientEvent:Connect(function(a)
            if type(a) == "table" then spinStatus = a end
        end)
    end
end)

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
local ownedSet = {}
local lastOwnedScan = 0

local function baseOwnedByLocal(b)
    local uidStr = tostring(LocalPlayer.UserId)
    local gui = b:FindFirstChild("BaseLevelGui", true)
    if not gui then
        local lvl = b:FindFirstChild("Level")
        local sg = lvl and lvl:FindFirstChildWhichIsA("SurfaceGui", true)
        gui = sg
    end
    local o = gui and gui:GetAttribute("Owner")
    if o ~= nil then
        local s = tostring(o)
        return s == uidStr or s == LocalPlayer.Name
    end
    local data = b:FindFirstChild("Data")
    local vs = data and data:FindFirstChild("Owner")
    if vs and (vs.Value == uidStr or vs.Value == LocalPlayer.Name) then return true end
    return false
end

local function refreshOwnedBases(force)
    local now = os.clock()
    if not force and now - lastOwnedScan < 4 and #ownedBases > 0 then return end
    lastOwnedScan = now
    local bases = workspace:FindFirstChild("Bases")
    if not bases then return end
    local found, set = {}, {}
    for _, b in ipairs(bases:GetChildren()) do
        if baseOwnedByLocal(b) then
            found[#found + 1] = b
            set[b] = true
        end
    end
    ownedBases = found
    ownedSet = set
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

-- BRUTAL AUTO FARM HELPERS -----------------------------------------------------
local function getBackpack()
    return LocalPlayer:FindFirstChildOfClass("Backpack")
end

local function getCarriedTool()
    local ch = LocalPlayer.Character
    if ch then
        local t = ch:FindFirstChildOfClass("Tool")
        if t then return t, "hand" end
    end
    local bp = getBackpack()
    if bp then
        for _, c in ipairs(bp:GetChildren()) do
            if c:IsA("Tool") then return c, "backpack" end
        end
    end
    return nil, nil
end

local function slotAttachment(slot)
    local sp = slot:FindFirstChild("Spawn")
    return sp, sp and sp:FindFirstChild("Attachment")
end

local function findStealTarget()
    if #ownedBases == 0 or os.clock() - lastOwnedScan > 4 then refreshOwnedBases(true) end
    local bases = workspace:FindFirstChild("Bases")
    if not bases then return nil end
    local fallback
    local now = os.clock()
    for _, b in ipairs(bases:GetChildren()) do
        if not ownedSet[b] then
            local gui = b:FindFirstChild("BaseLevelGui", true)
            local owner = gui and gui:GetAttribute("Owner")
            local occupied = owner ~= nil and tostring(owner) ~= ""
            local slots = b:FindFirstChild("Slots")
            if slots then
                for _, s in ipairs(slots:GetChildren()) do
                    local sp, at = slotAttachment(s)
                    local st = at and at:FindFirstChild("StealProximityPrompt")
                    if sp and st and st.Enabled and (farm.skipUntil[st] or 0) <= now then
                        if occupied then
                            return st, s, b
                        elseif not fallback then
                            fallback = { st, s, b }
                        end
                    end
                end
            end
        end
    end
    if fallback then return fallback[1], fallback[2], fallback[3] end
    return nil
end

local function findPlaceTarget()
    if #ownedBases == 0 or os.clock() - lastOwnedScan > 4 then refreshOwnedBases(true) end
    for _, b in ipairs(ownedBases) do
        local slots = b:FindFirstChild("Slots")
        if slots then
            for _, s in ipairs(slots:GetChildren()) do
                local sp, at = slotAttachment(s)
                local pl = at and at:FindFirstChild("PlaceProximityPrompt")
                local num = tonumber(s.Name)
                if sp and pl and pl.Enabled and (not num or num <= 100) then
                    return pl, s, sp, b
                end
            end
        end
    end
    return nil
end

local function findWildTarget()
    local items = workspace:FindFirstChild("Items")
    if not items then return nil end
    local now = os.clock()
    for _, m in ipairs(items:GetChildren()) do
        if m:IsA("Model") then
            local pr = m:FindFirstChildWhichIsA("ProximityPrompt", true)
            if pr and pr.Enabled and (farm.skipUntil[pr] or 0) <= now then
                local ok, pos = pcall(function() return m:GetPivot().Position end)
                if ok and pos then return pr, m, pos end
            end
        end
    end
    return nil
end

local function triggerPrompt(pr)
    local fn = fireproximityprompt
    if type(fn) ~= "function" or not pr then return false end
    local ok, err = pcall(fn, pr)
    if not ok then farm.lastErr = tostring(err) end
    return ok
end

local function teleportRoot(dest)
    local root = getRoot()
    if not root then return false end
    local ok = pcall(function() root.CFrame = CFrame.new(dest) end)
    return ok
end

local function moveNear(part, extraY)
    return teleportRoot(part.Position + Vector3.new(0, extraY or 4.5, 0))
end

local function equipBackpackTool()
    -- key 1 is the game's own equip path (verified). Only works when Roblox is focused.
    local active = true
    pcall(function() active = (type(isrbxactive) ~= "function") or isrbxactive() end)
    if active and type(keypress) == "function" then
        pcall(function() keypress(49) end)
        task.wait(0.1)
        if type(keyrelease) == "function" then pcall(function() keyrelease(49) end) end
        task.wait(0.3)
    end
end

local function bumpFail()
    farm.fails = farm.fails + 1
    if farm.fails >= 3 then
        farm.retryAt = os.clock() + math.min(30, 2 + farm.fails)
    end
end

function farm.step()
    if farm.busy then return end
    if farm.retryAt and os.clock() < farm.retryAt then return end
    farm.busy = true
    local ok, err = pcall(function()
        local delay = state.farmDelay
        refreshOwnedBases()
        local tool, where = getCarriedTool()
        if tool then
            if where == "backpack" then
                equipBackpackTool()
                tool, where = getCarriedTool()
            end
            local pl, slot, sp = findPlaceTarget()
            if not pl or not sp then
                bumpFail()
                return
            end
            moveNear(sp, 4.5)
            task.wait(delay)
            if not pl.Enabled then
                -- prompt state may have updated; retry once at new position
                local pl2, _, sp2 = findPlaceTarget()
                if pl2 and sp2 then
                    moveNear(sp2, 4.5)
                    task.wait(delay)
                    pl = pl2
                end
            end
            triggerPrompt(pl)
            task.wait(delay + 0.3)
            if not getCarriedTool() then
                farm.placed = farm.placed + 1
                farm.fails = 0
                farm.retryAt = 0
            else
                bumpFail()
            end
            return
        end
        local st, slot, base = findStealTarget()
        if st and slot then
            local sp = slot:FindFirstChild("Spawn")
            if sp then
                moveNear(sp, 4.5)
                task.wait(delay)
                triggerPrompt(st)
                task.wait(delay + 0.28)
                if getCarriedTool() then
                    farm.stolen = farm.stolen + 1
                    farm.fails = 0
                    farm.retryAt = 0
                else
                    farm.skipUntil[st] = os.clock() + 12
                    bumpFail()
                end
            else
                bumpFail()
            end
            return
        end
        if state.farmWild then
            local pr, model, pos = findWildTarget()
            if pr and pos then
                teleportRoot(pos + Vector3.new(0, 4.2, 0))
                task.wait(delay)
                triggerPrompt(pr)
                task.wait(delay + 0.35)
                if getCarriedTool() then
                    farm.wildPicked = farm.wildPicked + 1
                    farm.fails = 0
                    farm.retryAt = 0
                else
                    farm.skipUntil[pr] = os.clock() + 12
                    bumpFail()
                end
            else
                bumpFail()
            end
        else
            bumpFail()
        end
    end)
    if not ok then farm.lastErr = tostring(err) end
    farm.busy = false
end

-- Title -----------------------------------------------------------------------
local farmTab = window:CreateTab({ name = "Money Farm" })
local autoFarmTab = window:CreateTab({ name = "Brutal Auto Farm" })
local playerTab = window:CreateTab({ name = "Player" })
local espTab = window:CreateTab({ name = "Brainrot ESP" })
local toolTab = window:CreateTab({ name = "Remotes & Shovels" })

-- MONEY FARM ------------------------------------------------------------------
farmTab:CreateSection({ name = "Cash Printer (working exploit)" })

farmTab:CreateToggle({
    name = "Spin Wheel Smart Rapid Fire",
    description = "Reads SpinWheelData and fires SpinWheel(true) only while PaidSpins > 0 or a free spin is ready, then idles until the free spin recharges (~22 min). No wasted spam.",
    value = false,
    callback = function(enable)
        state.spin = enable
        if enable then
            spinStatus = nil
            spinLastRequest = os.clock()
            fire("RequestSpinWheelData")
            notify("Spin Wheel", "Smart rapid fire ON - burning available spins", 2)
        else
            notify("Spin Wheel", "Rapid fire OFF", 2)
        end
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

-- BRUTAL AUTO FARM ------------------------------------------------------------
autoFarmTab:CreateSection({ name = "Brainrot Steal & Place Loop (teleport + prompts)" })

autoFarmTab:CreateToggle({
    name = "Auto Steal & Place Brainrots",
    description = "Teleports to other plots' enabled StealProximityPrompts, steals their brainrots with fireproximityprompt, then teleports to your base and triggers PlaceProximityPrompt in an empty slot. Loops forever.",
    value = false,
    callback = function(enable)
        state.farmRun = enable
        farm.nextNotify = farm.stolen + farm.placed + 5
        if enable then
            notify("Brutal Auto Farm", "ON - stealing and placing brainrots", 3)
        else
            notify("Brutal Auto Farm", "OFF", 2)
        end
    end,
})

autoFarmTab:CreateSlider({
    name = "Teleport Settle Delay",
    description = "Wait after teleporting before firing the prompt. 0.25-0.35 is the sweet spot.",
    range = { 0.15, 1.0 },
    increment = 0.05,
    value = state.farmDelay,
    suffix = " s",
    callback = function(value)
        state.farmDelay = value
    end,
})

autoFarmTab:CreateToggle({
    name = "Wild Brainrot Fallback",
    description = "When no foreign plot has stealable brainrots, teleport to wild brainrots in workspace.Items and fire their Carry prompt. May be rejected if your carry slots are full.",
    value = true,
    callback = function(enable)
        state.farmWild = enable
    end,
})

autoFarmTab:CreateButton({
    name = "Run One Farm Cycle",
    description = "Steal/place one brainrot right now (or attempt a wild pickup).",
    callback = function()
        task.spawn(function()
            farm.step()
            notify("Farm Cycle", "stolen=" .. farm.stolen .. " placed=" .. farm.placed .. " wild=" .. farm.wildPicked .. " fails=" .. farm.fails, 3)
        end)
    end,
})

autoFarmTab:CreateButton({
    name = "Place Carried Brainrot Now",
    description = "Teleports to your base and fires the Place prompt.",
    callback = function()
        task.spawn(function()
            local tool, where = getCarriedTool()
            if not tool then notify("Place", "Nothing carried.", 2) return end
            if where == "backpack" then equipBackpackTool() end
            local pl, slot, sp = findPlaceTarget()
            if not pl then notify("Place", "No empty eligible slot with Place prompt enabled.", 3) return end
            moveNear(sp, 4.5)
            task.wait(state.farmDelay)
            triggerPrompt(pl)
            task.wait(state.farmDelay + 0.3)
            local left = getCarriedTool()
            notify("Place", (left and "Still carrying " or "Placed on slot ") .. (left and left.Name or slot.Name), 3)
        end)
    end,
})

autoFarmTab:CreateButton({
    name = "Print Farm Stats",
    description = "Shows stolen, placed, wild picked and failure counts.",
    callback = function()
        notify("Farm Stats", "stolen=" .. farm.stolen .. " · placed=" .. farm.placed .. " · wild=" .. farm.wildPicked .. " · fails=" .. farm.fails, 5)
    end,
})

autoFarmTab:CreateSection({ name = "Auto Equip / Notes" })

autoFarmTab:CreateButton({
    name = "Equip Backpack Brainrot (Key 1)",
    description = "Sends the 1 hotkey so the game equips the brainrot Tool sitting in your Backpack. Requires Roblox window focused.",
    callback = function()
        equipBackpackTool()
        local tool = getCarriedTool()
        notify("Equip", tool and ("Now holding " .. tool.Name) or "No Tool in hand/backpack", 3)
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
local espLines = {}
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
    for _, ln in pairs(espLines) do
        pcall(function() ln.Visible = false; ln:Remove() end)
    end
    espLines = {}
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
                            if state.espTracers then
                                local line = espLines[m]
                                if not line then
                                    local ok3, createdLine = pcall(function() return Drawing.new("Line") end)
                                    if ok3 and createdLine then
                                        createdLine.Thickness = 1.5
                                        createdLine.Transparency = 0.65
                                        espLines[m] = createdLine
                                        line = createdLine
                                    end
                                end
                                if line then
                                    local vp = cam.ViewportSize
                                    line.From = Vector2.new(vp.X * 0.5, vp.Y)
                                    line.To = Vector2.new(screen.X, screen.Y)
                                    line.Color = color
                                    line.Visible = true
                                end
                            end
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
    for m, line in pairs(espLines) do
        if not seen[m] or not state.espTracers then
            pcall(function() line.Visible = false end)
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

espTab:CreateToggle({
    name = "ESP Tracers",
    description = "Draws a line from the bottom-center of your screen to every highlighted brainrot.",
    value = false,
    callback = function(enable)
        state.espTracers = enable
        if not enable then
            for _, line in pairs(espLines) do pcall(function() line.Visible = false end) end
        end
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

toolTab:CreateSection({ name = "Dev Tools" })

toolTab:CreateButton({
    name = "Check Cobalt Spy",
    description = "Cobalt is a remote spy for inspecting FireServer calls. Checks if it is loaded in this executor.",
    callback = function()
        local C = getgenv().Cobalt
        if C then
            notify("Cobalt", "Loaded · version " .. tostring(C.version or "?") .. " · shared logs=" .. tostring(C.shared and C.shared.Logs and "yes" or "no"), 4)
        else
            notify("Cobalt", "Not loaded. Press 'Load Cobalt Spy' to inject it.", 4)
        end
    end,
})

toolTab:CreateButton({
    name = "Load Cobalt Spy",
    description = "Loads KrakenM0dz/Cobalt-Spy-Reimagined from GitHub raw. Dev-only: hooks remotes and may lower FPS; use for finding new exploits.",
    callback = function()
        if getgenv().Cobalt then notify("Cobalt", "Already loaded", 3) return end
        task.spawn(function()
            local ok, err = pcall(function()
                loadstring(game:HttpGet("https://raw.githubusercontent.com/KrakenM0dz/Cobalt-Spy-Reimagined/refs/heads/main/Cobalt", true))()
            end)
            if ok then notify("Cobalt", "Loaded remote spy. Check your screen.", 4) else notify("Cobalt", "Load failed: " .. tostring(err), 5) end
        end)
    end,
})

-- BACKGROUND LOOPS ------------------------------------------------------------
task.spawn(function()
    while true do
        if state.spin then
            local now = os.clock()
            if now - spinLastRequest > 2 then
                fire("RequestSpinWheelData")
                spinLastRequest = now
            end
            local canSpin = false
            if spinStatus then
                local paid = tonumber(spinStatus.PaidSpins) or 0
                if paid > 0 or spinStatus.FreeAvailable == true then canSpin = true end
            else
                canSpin = true
            end
            if canSpin then
                fire("SpinWheel", true)
                if spinStatus and (tonumber(spinStatus.PaidSpins) or 0) > 0 then
                    spinStatus.PaidSpins = (tonumber(spinStatus.PaidSpins) or 0) - 1
                elseif spinStatus and spinStatus.FreeAvailable == true then
                    spinStatus.FreeAvailable = false
                end
            end
        end
        task.wait(state.spin and state.spinInterval or 0.25)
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

task.spawn(function()
    while true do
        if state.farmRun then
            farm.step()
            local total = farm.stolen + farm.placed
            if total >= (farm.nextNotify or 5) then
                farm.nextNotify = total + 5
                notify("Auto Farm", "Stolen " .. farm.stolen .. " · Placed " .. farm.placed .. " · Money " .. fmtMoney(readMoney()), 3)
            end
        end
        task.wait(state.farmRun and 0.05 or 0.3)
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
    farm = farm,
    getCarriedTool = getCarriedTool,
    findStealTarget = findStealTarget,
    findPlaceTarget = findPlaceTarget,
    findWildTarget = findWildTarget,
    refreshSpinStatus = function() fire("RequestSpinWheelData") end,
}

notify("BRUTAL loaded", "Auto Farm: teleport-steal brainrots from enemy plots, place on yours, collect your pads. Smart Spin + ESP tracers + Cobalt loader ready.", 6)
