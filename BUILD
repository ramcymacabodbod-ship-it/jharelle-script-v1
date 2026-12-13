--=====================================================================
-- AUTO BUILD HIVE — Standalone Hub v1.0
-- Based strictly on Test Simulator (Build Hive v7.9) source logic
-- Composition: 8 Bubble Bee | 17 Frosty Bee
-- Keep Rules : Mythics, Events, Legendaries (except Lion & Demon), ALL Gifteds
-- Features   : Auto Fill | Auto Build Hive | Royal Jelly (Remote Buy)
-- GUI Size   : 502 x 269 (matches source) + Modern UI + Minimize Button
--=====================================================================

local Players           = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService  = game:GetService("UserInputService")
local TweenService      = game:GetService("TweenService")
local Workspace         = game:GetService("Workspace")
local HttpService       = game:GetService("HttpService")

local LocalPlayer = Players.LocalPlayer
if not LocalPlayer then warn("[Auto Build Hive] no LocalPlayer"); return end

-- Prevent duplicate instances
if _G.__AUTO_BUILD_HIVE_CLEANUP then pcall(_G.__AUTO_BUILD_HIVE_CLEANUP) end
if _G.__AUTO_BUILD_HIVE_GUI then
    pcall(function() _G.__AUTO_BUILD_HIVE_GUI:Destroy() end)
    _G.__AUTO_BUILD_HIVE_GUI = nil
end
local INSTANCE_ID = HttpService:GenerateGUID(false)
_G.__AUTO_BUILD_HIVE_INSTANCE = INSTANCE_ID

--=====================================================================
-- 1. CONFIGURATION (GUI dimensions strictly match source code)
--=====================================================================
local CONFIG = {
    HUB_NAME              = "Auto Build Hive",
    VERSION               = "v1.0",
    REFRESH_INTERVAL      = 1.0,
    REQUEST_COOLDOWN      = 0.75,
    BUILD_TICK_INTERVAL   = 0.30,
    FILL_TICK_INTERVAL    = 0.35,
    MAX_AMOUNT            = 1000000,
    BASIC_EGG_HONEY_COST  = 10000000,
    MAX_HIVE_SLOTS        = 50,
    ROYAL_JELLY_AMOUNTS   = {1, 10, 100, 500, 1000},

    -- Strictly matched to source code dimensions
    WINDOW_SIZE           = UDim2.fromOffset(502, 269),
    WINDOW_POSITION       = UDim2.fromOffset(128, 139),
    CONSOLE_SIZE          = UDim2.fromOffset(250, 269),
    TITLE_HEIGHT          = 32,
    STATUS_HEIGHT         = 20,
    SIDEBAR_WIDTH         = 108,
    CONTENT_GAP           = 8,
    MINI_BTN_SIZE         = 36,
    MINI_BTN_POSITION     = UDim2.fromOffset(84, 139),
}

--=====================================================================
-- 2. SAFE MODULE IMPORTS (from source code)
--=====================================================================
local function tryRequire(name, timeout)
    local ok, mod = pcall(function()
        local m = ReplicatedStorage:WaitForChild(name, timeout or 10)
        if not m then return nil end
        return require(m)
    end)
    if ok then return mod end
    warn("[Auto Build Hive] could not require " .. name)
    return nil
end

local Cache          = tryRequire("ClientStatCache")
local HoneycombTools = tryRequire("HoneycombTools")
local Events         = tryRequire("Events")
local BeeTypes       = tryRequire("BeeTypes")

--=====================================================================
-- 3. ITEM & BEE CONSTANTS (from source code)
--=====================================================================
local ITEM_TYPES = {
    ["Royal Jelly"]      = "RoyalJelly",
    ["Basic Egg"]        = "Basic",
    ["Silver Egg"]       = "Silver",
    ["Gold Egg"]         = "Gold",
    ["Diamond Egg"]      = "Diamond",
    ["Photon Bee Egg"]   = "PhotonBee",
    ["Tabby Bee Egg"]    = "TabbyBee",
    ["Vicious Bee Egg"]  = "ViciousBee",
    ["Festive Bee Egg"]  = "FestiveBee",
    ["Gummy Bee Egg"]    = "GummyBee",
    ["Cobalt Bee Egg"]   = "CobaltBee",
    ["Crimson Bee Egg"]  = "CrimsonBee",
    ["Puppy Bee Egg"]    = "PuppyBee",
    ["Bear Bee Egg"]     = "BearBee",
    ["Windy Bee Egg"]    = "WindyBee",
    ["Digital Bee Egg"]  = "DigitalBee",
}

local EVENT_BEE_EGGS = {
    {itemId = "PhotonBee",  beeType = "Photon",  label = "Photon"},
    {itemId = "TabbyBee",   beeType = "Tabby",   label = "Tabby"},
    {itemId = "ViciousBee", beeType = "Vicious", label = "Vicious"},
    {itemId = "FestiveBee", beeType = "Festive", label = "Festive"},
    {itemId = "GummyBee",   beeType = "Gummy",   label = "Gummy"},
    {itemId = "CobaltBee",  beeType = "Cobalt",  label = "Cobalt"},
    {itemId = "CrimsonBee", beeType = "Crimson", label = "Crimson"},
    {itemId = "PuppyBee",   beeType = "Puppy",   label = "Puppy"},
    {itemId = "BearBee",    beeType = "Bear",    label = "Bear"},
    {itemId = "WindyBee",   beeType = "Windy",   label = "Windy"},
    {itemId = "DigitalBee", beeType = "Digital", label = "Digital"},
}

-- Legendaries explicitly allowed to be rerolled (when NOT Gifted)
local REPLACEABLE_LEGENDARIES = {
    Lion  = true,
    Demon = true,
}

-- Target Build Hive composition
local HIVE_TARGETS = {
    Bubble = 8,
    Frosty = 17,
}
local HIVE_TARGET_ORDER = {"Bubble", "Frosty"}

--=====================================================================
-- 4. UI UTILITIES
--=====================================================================
local function new(class, props, parent)
    local inst = Instance.new(class)
    for k, v in pairs(props or {}) do inst[k] = v end
    if parent then inst.Parent = parent end
    return inst
end

local function corner(guiObj, r)
    return new("UICorner", {CornerRadius = UDim.new(0, r or 6)}, guiObj)
end

local function stroke(guiObj, color, thickness, transparency)
    return new("UIStroke", {
        Color = color,
        Thickness = thickness or 1,
        Transparency = transparency or 0,
        ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
    }, guiObj)
end

local function tween(inst, timeSec, props)
    local t = TweenService:Create(
        inst,
        TweenInfo.new(timeSec or 0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
        props
    )
    t:Play()
    return t
end

local function formatExact(n)
    if type(n) ~= "number" then return "Unavailable" end
    local s = tostring(math.floor(n))
    local k
    repeat s, k = s:gsub("^(-?%d+)(%d%d%d)", "%1,%2") until k == 0
    return s
end

local function formatCompact(n)
    if type(n) ~= "number" then return "—" end
    local abs = math.abs(n)
    if abs >= 1e12 then return string.format("%.2fT", n / 1e12)
    elseif abs >= 1e9 then return string.format("%.2fB", n / 1e9)
    elseif abs >= 1e6 then return string.format("%.2fM", n / 1e6)
    elseif abs >= 1e3 then return string.format("%.1fK", n / 1e3)
    end
    return tostring(math.floor(n))
end

local function clampWindowPosition(x, y)
    local cam = Workspace.CurrentCamera
    local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
    return math.clamp(x, 0, math.max(0, vp.X - CONFIG.WINDOW_SIZE.X.Offset)),
           math.clamp(y, 0, math.max(0, vp.Y - CONFIG.WINDOW_SIZE.Y.Offset))
end

--=====================================================================
-- 5. STATE & CONSOLE LOGGER
--=====================================================================
local State = {
    running        = true,
    autoFill       = false,
    autoBuildHive  = false,
    autoBuyRJ      = false,
    selectedRJ     = 100,
    currentPage    = "Overview",
    pending        = {},
    lastRequest    = {},
    statusText     = "Ready.",
    statusKind     = "info",
    connections    = {},
}

local UI
local C
local JellySettings
local ConsoleLog = {entries = {}, maxEntries = 65, lastMsg = nil, lastMsgAt = 0}

local function logConsole(msg, kind)
    if not msg or msg == "" then return end
    local now = os.clock()
    if msg == ConsoleLog.lastMsg and (now - ConsoleLog.lastMsgAt) < 2.5 then return end
    ConsoleLog.lastMsg = msg
    ConsoleLog.lastMsgAt = now
    local stamp = os.date("%H:%M:%S")
    table.insert(ConsoleLog.entries, {time = stamp, text = tostring(msg), kind = kind or "info"})
    while #ConsoleLog.entries > ConsoleLog.maxEntries do
        table.remove(ConsoleLog.entries, 1)
    end
    if UI and UI.refreshConsole then
        pcall(UI.refreshConsole)
    end
end

local function setStatus(text, kind)
    State.statusText = text
    State.statusKind = kind or "info"
    if UI and UI.statusLabel then
        local map = {
            info  = UI.COLORS.muted,
            good  = UI.COLORS.green,
            warn  = UI.COLORS.gold,
            error = UI.COLORS.red,
        }
        UI.statusLabel.Text = text
        UI.statusLabel.TextColor3 = map[kind or "info"] or UI.COLORS.muted
    end
    if UI and UI.statusDot then
        local map = {
            info  = UI.COLORS.blue,
            good  = UI.COLORS.green,
            warn  = UI.COLORS.gold,
            error = UI.COLORS.red,
        }
        UI.statusDot.BackgroundColor3 = map[kind or "info"] or UI.COLORS.blue
    end
    logConsole(text, kind)
end

local function countOnToggles()
    local n = 0
    if State.autoFill then n = n + 1 end
    if State.autoBuildHive then n = n + 1 end
    if State.autoBuyRJ then n = n + 1 end
    return n
end

--=====================================================================
-- 6. INVENTORY & HONEY (from source code)
--=====================================================================
local Inventory = {}

local function rawEggCount(typeId)
    local s = Cache and Cache:Get()
    if not s or not s.Eggs then return nil end
    return s.Eggs[typeId] or 0
end

function Inventory.get(displayOrId)
    if displayOrId == "Honey" then return nil end
    return rawEggCount(ITEM_TYPES[displayOrId] or displayOrId)
end

local function getCurrentHoney()
    local cs = LocalPlayer:FindFirstChild("CoreStats")
    if not cs then return nil end
    local h = cs:FindFirstChild("Honey")
    if not h then return nil end
    if h:IsA("ValueBase") then return h.Value end
    local ok, a = pcall(function() return h:GetAttribute("Value") end)
    if ok and type(a) == "number" then return a end
    return nil
end

--=====================================================================
-- 7. NETWORK — REMOTE ITEM PURCHASE (from source code)
--=====================================================================
local Network = {}

local function getItemPackageRemote()
    local e = ReplicatedStorage:FindFirstChild("Events")
    if not e then return nil end
    local r = e:FindFirstChild("ItemPackageEvent")
    if r and (r:IsA("RemoteFunction") or r:IsA("RemoteEvent")) then return r end
    return nil
end

local function sendPurchase(typeId, amount, category)
    if not typeId then return false, "item identifier not verified" end
    if type(amount) ~= "number" or amount <= 0 then return false, "invalid amount" end
    amount = math.floor(amount)
    if amount > CONFIG.MAX_AMOUNT then return false, "amount exceeds MAX_AMOUNT" end
    local remote = getItemPackageRemote()
    if not remote then return false, "Events.ItemPackageEvent not found" end
    local payload = {Type = typeId, Category = category or "Eggs", Amount = amount}
    if remote:IsA("RemoteFunction") then
        local ok, ok2, err = pcall(function()
            return remote:InvokeServer("Purchase", payload)
        end)
        if not ok then return false, tostring(ok2) end
        return ok2 == true, ok2 == true and "confirmed" or tostring(err or ok2)
    else
        local ok, err = pcall(function()
            remote:FireServer("Purchase", payload)
        end)
        if not ok then return false, tostring(err) end
        return true, "sent"
    end
end

function Network.purchase(key, typeId, amount, category)
    local t = os.clock()
    local last = State.lastRequest[key] or -math.huge
    if t - last < CONFIG.REQUEST_COOLDOWN then
        return false, string.format("cooldown %.2fs", CONFIG.REQUEST_COOLDOWN - (t - last))
    end
    if State.pending[key] then return false, "request already pending" end
    State.lastRequest[key] = t
    State.pending[key] = {startedAt = t, requested = amount, preCount = Inventory.get(key)}
    local ok, msg = sendPurchase(typeId, amount, category)
    if not ok then State.pending[key] = nil end
    return ok, msg
end

local function resolvePending()
    local t = os.clock()
    for key, info in pairs(State.pending) do
        local cur = Inventory.get(key)
        if cur ~= nil and info.preCount ~= nil and cur > info.preCount then
            State.pending[key] = nil
            setStatus(string.format("%s confirmed (+%d)", key, cur - info.preCount), "good")
        elseif t - info.startedAt > 6 then
            State.pending[key] = nil
            setStatus(string.format("%s unconfirmed", key), "warn")
        end
    end
end

--=====================================================================
-- 8. ROYAL JELLY REMOTE AUTO-BUY LOOP (based on source RJAuto)
--=====================================================================
local RJAuto = {
    status        = "Idle",
    lastAttemptAt = 0,
    lastSeenCount = 0,
    failStreak    = 0,
    pauseUntil    = 0,
}

function RJAuto.tick()
    if not State.autoBuyRJ then
        RJAuto.status = "Off"
        return
    end
    local now = os.clock()
    if now < RJAuto.pauseUntil then
        RJAuto.status = string.format("Paused (%.0fs)", RJAuto.pauseUntil - now)
        return
    end
    if RJAuto.lastAttemptAt > 0 then
        if State.pending["Royal Jelly"] then
            RJAuto.status = "Verifying purchase..."
            return
        end
        local nc = Inventory.get("RoyalJelly") or 0
        if nc > RJAuto.lastSeenCount then
            RJAuto.failStreak = 0
            RJAuto.lastAttemptAt = 0
            RJAuto.status = string.format("Bought RJ ✓ (Have %s)", formatExact(nc))
        else
            RJAuto.failStreak = RJAuto.failStreak + 1
            RJAuto.lastAttemptAt = 0
            if RJAuto.failStreak >= 2 then
                RJAuto.pauseUntil = now + 30
                RJAuto.failStreak = 0
                RJAuto.status = "Paused 30s (not confirming)"
                setStatus("RJ auto-buy paused: not confirming.", "error")
                return
            end
        end
    end

    local cur = Inventory.get("RoyalJelly") or 0
    -- Buy selected amount remotely whenever Royal Jelly hits 0
    if cur >= 1 then
        RJAuto.status = string.format("Standby (Have %s RJ)", formatExact(cur))
        return
    end

    local chunk = math.min(math.max(1, State.selectedRJ), CONFIG.MAX_AMOUNT)
    RJAuto.lastSeenCount = cur
    RJAuto.lastAttemptAt = now
    RJAuto.status = string.format("Requesting %s RJ...", formatExact(chunk))
    local ok, msg = Network.purchase("Royal Jelly", "RoyalJelly", chunk)
    if ok then
        setStatus(string.format("RJ auto-buy: requesting %s", formatExact(chunk)), "info")
    else
        RJAuto.lastAttemptAt = 0
        RJAuto.failStreak = RJAuto.failStreak + 1
        if RJAuto.failStreak >= 3 then
            RJAuto.pauseUntil = now + 30
            RJAuto.failStreak = 0
            RJAuto.status = "Paused 30s (failed)"
        end
        if msg and not msg:find("cooldown") and not msg:find("pending") then
            RJAuto.status = "Failed: " .. tostring(msg)
            setStatus("RJ auto-buy failed: " .. tostring(msg), "error")
        end
    end
end

--=====================================================================
-- 9. AUTO JELLY SETTINGS (from source code)
--=====================================================================
JellySettings = {
    keys           = {"RollToLegendary", "RollToMythic", "RollToGifted"},
    labels         = {
        RollToLegendary = "Until Legendary",
        RollToMythic    = "Until Mythic",
        RollToGifted    = "Require Gifted",
    },
    states         = {},
    lastSentAt     = {},
    pendingVerify  = {},
    SEND_COOLDOWN  = 1,
    VERIFY_TIMEOUT = 4,
}

function JellySettings.readFromCache()
    if not Cache then return end
    local stats = Cache:Get()
    if not stats then return end
    local settings = stats.Settings
    if type(settings) ~= "table" then
        for _, key in ipairs(JellySettings.keys) do
            if not JellySettings.pendingVerify[key] then JellySettings.states[key] = nil end
        end
        return
    end
    local now = os.clock()
    for _, key in ipairs(JellySettings.keys) do
        local raw = settings[key]
        local realValue
        if raw == true then realValue = true
        elseif raw == false or raw == nil then realValue = false end
        local pv = JellySettings.pendingVerify[key]
        if pv then
            if realValue == pv.value then
                JellySettings.states[key] = realValue
                JellySettings.pendingVerify[key] = nil
            elseif (now - pv.startedAt) >= JellySettings.VERIFY_TIMEOUT then
                JellySettings.states[key] = realValue
                JellySettings.pendingVerify[key] = nil
            end
        else
            JellySettings.states[key] = realValue
        end
    end
end

function JellySettings.setValue(key, value)
    if not Events then return false, "Events module not loaded" end
    if JellySettings.lastSentAt[key] and (os.clock() - JellySettings.lastSentAt[key]) < JellySettings.SEND_COOLDOWN then
        return false, "cooldown"
    end
    JellySettings.lastSentAt[key] = os.clock()
    JellySettings.pendingVerify[key] = {value = value, startedAt = os.clock()}
    local ok, err = pcall(function()
        Events.ClientCall("PlayerSettingsEvent", key, value)
    end)
    if not ok then
        JellySettings.pendingVerify[key] = nil
        return false, tostring(err)
    end
    return true, "sent"
end

function JellySettings.getDisplay(key)
    local pv = JellySettings.pendingVerify[key]
    if pv then return (pv.value and "ON" or "OFF"), pv.value, true end
    local v = JellySettings.states[key]
    if v == true then return "ON", true, false
    elseif v == false then return "OFF", false, false
    else return "Unknown", nil, false end
end

local StageControl = {
    currentStage   = nil,
    stageEnteredAt = 0,
    lastRetryAt    = 0,
    RETRY_INTERVAL = 2,
    MAX_WAIT       = 5,
}

-- Bubble (Rare) and Frosty (Epic) require RollToLegendary = OFF
local function alignUntilLegendaryOff()
    local desired = false
    local key = "RollToLegendary"
    local now = os.clock()

    if StageControl.currentStage ~= "bubble_frosty" then
        StageControl.currentStage = "bubble_frosty"
        StageControl.stageEnteredAt = now
        StageControl.lastRetryAt = 0
    end

    local pv = JellySettings.pendingVerify[key]
    if pv and (now - pv.startedAt) >= JellySettings.VERIFY_TIMEOUT + 1 then
        JellySettings.pendingVerify[key] = nil
        pv = nil
    end

    local confirmed = JellySettings.states[key]
    if confirmed == desired and not pv then return true, "aligned" end

    if (now - StageControl.stageEnteredAt) > StageControl.MAX_WAIT then
        return true, "giving up"
    end
    if pv then return false, "verifying" end
    if StageControl.lastRetryAt > 0 and (now - StageControl.lastRetryAt) < StageControl.RETRY_INTERVAL then
        return false, "retry cooldown"
    end

    local ok, msg = JellySettings.setValue(key, desired)
    if ok then
        StageControl.lastRetryAt = now
        return false, "sent"
    end
    if msg == "cooldown" then return false, "send cooldown" end
    StageControl.lastRetryAt = now
    return false, "error"
end

--=====================================================================
-- 10. SHARED HIVE HELPERS & CONSTRUCT REMOTE (from source code)
--=====================================================================
local function getBeeRarity(beeName)
    if not BeeTypes or not beeName then return nil end
    local ok, def = pcall(function() return BeeTypes:Get(beeName) end)
    if ok and type(def) == "table" then return def.Rarity end
    return nil
end

local function getUnlockedHiveSlots()
    local stats = Cache and Cache:Get()
    if stats and type(stats.UnlockedCells) == "number" then
        return stats.UnlockedCells
    end
    if HoneycombTools and type(HoneycombTools.GetUnlockedCellCount) == "function" then
        local ok, cnt = pcall(HoneycombTools.GetUnlockedCellCount)
        if ok and type(cnt) == "number" and cnt > 0 then return cnt end
    end
    return 25
end

local function scanHive()
    local stats = Cache and Cache:Get()
    if not stats or not stats.Honeycomb then return nil end
    local cells = {}
    local maxUnlocked = getUnlockedHiveSlots()
    local hiveModel = HoneycombTools
        and type(HoneycombTools.GetLocalPlayerHoneycomb) == "function"
        and HoneycombTools.GetLocalPlayerHoneycomb()
        or nil
    local cellsFolder = hiveModel and hiveModel:FindFirstChild("Cells")

    for x = 1, 5 do
        local col = stats.Honeycomb["x" .. x]
        for y = 1, 10 do
            local cell = col and col["y" .. y]
            local slotIndex = (y - 1) * 5 + x
            local isUnlocked = (cell ~= nil) or (slotIndex <= maxUnlocked)

            if cellsFolder then
                local cellPart = cellsFolder:FindFirstChild("C" .. x .. "," .. y)
                local cellLocked = cellPart and cellPart:FindFirstChild("CellLocked")
                if cellLocked and cellLocked:IsA("BoolValue") then
                    isUnlocked = not cellLocked.Value
                end
            end

            local bType = (type(cell) == "table" and cell.Type and cell.Type ~= "" and cell.Type ~= "Empty")
                and cell.Type or nil
            cells[x .. "," .. y] = {x = x, y = y, beeType = bType, file = cell, unlocked = isUnlocked}
        end
    end
    return cells
end

local function isGiftedCell(cell)
    local f = cell and cell.file
    if type(f) ~= "table" then return false end
    local traits = f.Traits
    if type(traits) ~= "table" then return false end
    for _, t in ipairs(traits) do
        if t == "Gifted" then return true end
    end
    return false
end

local function sortByXY(a, b)
    if a.cell.y ~= b.cell.y then return a.cell.y < b.cell.y end
    return a.cell.x < b.cell.x
end

local function countEmpty(cells)
    local n = 0
    for _, cell in pairs(cells) do
        if cell.unlocked and not cell.beeType then n = n + 1 end
    end
    return n
end

local function invokeConstructHiveCell(x, y, itemType)
    local evFolder = ReplicatedStorage:FindFirstChild("Events")
    local remote = evFolder and evFolder:FindFirstChild("ConstructHiveCellFromEgg")
    if remote and remote:IsA("RemoteFunction") then
        local pcall_ok, amountLeft, success, newHoneycomb, discoveredBees, eggUses = pcall(function()
            return remote:InvokeServer(x, y, itemType, 1, false)
        end)
        if not pcall_ok then return false, "remote error: " .. tostring(amountLeft), false end
        if success == false then return false, "remote rejected", false end
        local dataComplete = true
        pcall(function()
            if type(amountLeft) == "number" then Cache:Set({"Eggs", itemType}, amountLeft) else dataComplete = false end
            if newHoneycomb then Cache:Set("Honeycomb", newHoneycomb) else dataComplete = false end
            if discoveredBees then Cache:Set("DiscoveredBees", discoveredBees) end
            if eggUses then Cache:Set({"Totals", "EggUses"}, eggUses) end
        end)
        return true, itemType, dataComplete
    elseif Events then
        local pcall_ok, amountLeft, success, newHoneycomb, discoveredBees, eggUses = pcall(function()
            return Events.ClientCall("ConstructHiveCellFromEgg", x, y, itemType, 1, false)
        end)
        if not pcall_ok then return false, "remote error: " .. tostring(amountLeft), false end
        if success == false then return false, "remote rejected", false end
        local dataComplete = true
        pcall(function()
            if type(amountLeft) == "number" then Cache:Set({"Eggs", itemType}, amountLeft) else dataComplete = false end
            if newHoneycomb then Cache:Set("Honeycomb", newHoneycomb) else dataComplete = false end
            if discoveredBees then Cache:Set("DiscoveredBees", discoveredBees) end
            if eggUses then Cache:Set({"Totals", "EggUses"}, eggUses) end
        end)
        return true, itemType, dataComplete
    end
    return false, "ConstructHiveCellFromEgg not found", false
end

--=====================================================================
-- 11. BUILD HIVE ENGINE (8 Bubble | 17 Frosty)
-- Keep: ALL Gifteds, Mythics, Events, Legendaries EXCEPT Lion & Demon
--=====================================================================
local BuildHive = {
    status               = "Idle",
    targets              = HIVE_TARGETS,
    targetOrder          = HIVE_TARGET_ORDER,
    lastAttemptAt        = 0,
    lastConfirmedAt      = 0,
    lastFireAt           = 0,
    pendingSlot          = nil,
    pendingStartedAt     = 0,
    pendingTargetBee     = nil,
    failStreak           = 0,
    pauseUntil           = 0,
    slotCooldowns        = {},
    SCAN_INTERVAL        = 0.28,
    PENDING_INITIAL_WAIT = 0.5,
    PENDING_MAX_WAIT     = 3.0,
    FAIL_THRESHOLD       = 3,
    FAIL_PAUSE           = 30,
    SLOT_COOLDOWN        = 60,
}

local function computeCountsSplit(cells)
    local ungifted, gifted = {}, {}
    for _, name in ipairs(BuildHive.targetOrder) do
        ungifted[name] = 0
        gifted[name] = 0
    end
    for _, cell in pairs(cells) do
        local bt = cell.beeType
        if bt and ungifted[bt] ~= nil then
            if isGiftedCell(cell) then
                gifted[bt] = gifted[bt] + 1
            else
                ungifted[bt] = ungifted[bt] + 1
            end
        end
    end
    return ungifted, gifted
end

local function computeHiveAnalysis(cells)
    local ungifted, gifted = computeCountsSplit(cells)
    local targetState = {}
    local anyMissing, anyRemovableExcess = false, false

    for _, name in ipairs(BuildHive.targetOrder) do
        local ug = ungifted[name] or 0
        local g  = gifted[name] or 0
        local cur = ug + g
        local target = BuildHive.targets[name]
        local category, delta
        if cur == target then
            category, delta = "complete", 0
        elseif cur < target then
            category, delta = "missing", target - cur
            anyMissing = true
        else
            category, delta = "excess", cur - target
        end
        -- Only ungifted excess copies may ever be rerolled (ALL Gifteds kept)
        local requiredUngifted = math.max(0, target - g)
        local removableExcess  = math.max(0, ug - requiredUngifted)
        if removableExcess > 0 then anyRemovableExcess = true end

        targetState[name] = {
            current          = cur,
            target           = target,
            category         = category,
            delta            = delta,
            ungifted         = ug,
            gifted           = g,
            requiredUngifted = requiredUngifted,
            removableExcess  = removableExcess,
        }
    end

    local stage
    if anyMissing then
        stage = "building"
    elseif anyRemovableExcess then
        stage = "cleanup"
    else
        stage = "complete"
    end

    return targetState, stage, ungifted, gifted
end

local function classifyBee(beeName, targetState, cell)
    if not beeName then return "empty" end
    -- Rule 1: ALWAYS keep ALL Gifted bees
    if cell and isGiftedCell(cell) then return "gifted_protected" end
    -- Rule 2: Keep Event & Mythic bees (matches source + user rule)
    local rarity = getBeeRarity(beeName)
    if rarity == "Event" then return "event_protected" end
    if rarity == "Mythic" then return "mythic_protected" end
    -- Rule 3: Target bees (Bubble / Frosty)
    if targetState and targetState[beeName] then
        if targetState[beeName].removableExcess > 0 then
            return "target_excess"
        end
        return "target_at_or_below"
    end
    -- Rule 4: Replaceable Legendaries (Lion & Demon only, non-gifted)
    if REPLACEABLE_LEGENDARIES[beeName] then
        return "replaceable_legendary"
    end
    -- Rule 5: Keep ALL other Legendaries
    if rarity == "Legendary" then
        return "legendary_protected"
    end
    -- Rule 6: Non-gifted Common / Basic / Rare / Epic (non-target)
    if rarity == "Common" or rarity == "Basic" or rarity == "Rare" or rarity == "Epic" then
        return "base"
    end
    return "unknown"
end

local function isEligibleKind(kind)
    return kind == "target_excess"
        or kind == "base"
        or kind == "replaceable_legendary"
end

local function getProtectionBreakdown(cells, targetState)
    local counts = {
        gifted    = 0,
        mythic    = 0,
        event     = 0,
        legendary = 0,
        eligible  = 0,
        lionDemon = 0,
        base      = 0,
        empty     = 0,
    }
    for _, cell in pairs(cells) do
        if not cell.beeType then
            if cell.unlocked then counts.empty = counts.empty + 1 end
        else
            local kind = classifyBee(cell.beeType, targetState, cell)
            if kind == "gifted_protected" then
                counts.gifted = counts.gifted + 1
            elseif kind == "mythic_protected" then
                counts.mythic = counts.mythic + 1
            elseif kind == "event_protected" then
                counts.event = counts.event + 1
            elseif kind == "legendary_protected" then
                counts.legendary = counts.legendary + 1
            elseif kind == "replaceable_legendary" then
                counts.lionDemon = counts.lionDemon + 1
                counts.eligible = counts.eligible + 1
            elseif kind == "base" then
                counts.base = counts.base + 1
                counts.eligible = counts.eligible + 1
            elseif kind == "target_excess" then
                counts.eligible = counts.eligible + 1
            end
        end
    end
    return counts
end

-- Forward reference so BuildHive & AutoFillAndHatch coordinate smoothly
local AutoFillAndHatch

local function planNextAction(cells)
    local targetState, stage = computeHiveAnalysis(cells)
    if stage == "complete" then
        return {action = "done", stage = stage, targetState = targetState}
    end

    local now = os.clock()
    local fillPendingKey = AutoFillAndHatch and AutoFillAndHatch.pendingPlace and AutoFillAndHatch.pendingPlace.key or nil
    local function ready(key)
        if fillPendingKey and key == fillPendingKey then return false end
        local cd = BuildHive.slotCooldowns[key]
        return not cd or now >= cd
    end

    local missingTarget = nil
    for _, n in ipairs(BuildHive.targetOrder) do
        if targetState[n].category == "missing" then missingTarget = n; break end
    end

    -- Priority 1: Excess UNGIFTED target bees (Bubble > 8 or Frosty > 17)
    for _, name in ipairs(BuildHive.targetOrder) do
        local s = targetState[name]
        if s and s.removableExcess > 0 then
            local slots = {}
            for key, cell in pairs(cells) do
                if cell.beeType == name and not isGiftedCell(cell) then
                    slots[#slots + 1] = {key = key, cell = cell}
                end
            end
            table.sort(slots, sortByXY)
            for i = 1, #slots do
                if i > s.removableExcess then break end
                if ready(slots[i].key) then
                    return {
                        action      = "reroll_excess",
                        slot        = slots[i].cell,
                        slotKey     = slots[i].key,
                        sourceBee   = name,
                        targetBee   = missingTarget,
                        stage       = stage,
                        targetState = targetState,
                    }
                end
            end
        end
    end

    if stage == "cleanup" then
        local anyOnCd = false
        for _, name in ipairs(BuildHive.targetOrder) do
            if targetState[name].removableExcess > 0 then
                for key, cell in pairs(cells) do
                    if cell.beeType == name and not isGiftedCell(cell) and not ready(key) then
                        anyOnCd = true
                        break
                    end
                end
            end
            if anyOnCd then break end
        end
        if anyOnCd then
            return {action = "wait", stage = stage, targetState = targetState, reason = "Excess slot cooldowns"}
        end
        return {action = "no_eligible", stage = stage, targetState = targetState, reason = "No ready excess slots"}
    end

    -- Priority 2: Non-gifted non-target Basic / Common / Rare / Epic bees
    local baseSlots = {}
    for key, cell in pairs(cells) do
        if cell.beeType and not isGiftedCell(cell) and ready(key) then
            if classifyBee(cell.beeType, targetState, cell) == "base" then
                baseSlots[#baseSlots + 1] = {key = key, cell = cell}
            end
        end
    end
    table.sort(baseSlots, sortByXY)
    if #baseSlots > 0 then
        local s = baseSlots[1]
        return {
            action      = "reroll_base",
            slot        = s.cell,
            slotKey     = s.key,
            sourceBee   = s.cell.beeType,
            targetBee   = missingTarget,
            stage       = stage,
            targetState = targetState,
        }
    end

    -- Priority 3: Non-gifted Lion Bee & Demon Bee
    local ldSlots = {}
    for key, cell in pairs(cells) do
        if cell.beeType and not isGiftedCell(cell) and ready(key) then
            if classifyBee(cell.beeType, targetState, cell) == "replaceable_legendary" then
                ldSlots[#ldSlots + 1] = {key = key, cell = cell}
            end
        end
    end
    table.sort(ldSlots, sortByXY)
    if #ldSlots > 0 then
        local s = ldSlots[1]
        return {
            action      = "reroll_lion_demon",
            slot        = s.cell,
            slotKey     = s.key,
            sourceBee   = s.cell.beeType,
            targetBee   = missingTarget,
            stage       = stage,
            targetState = targetState,
        }
    end

    -- Check if eligible slots are temporarily on cooldown
    local anyEligibleOnCd = false
    for key, cell in pairs(cells) do
        if cell.beeType and not isGiftedCell(cell) then
            local kind = classifyBee(cell.beeType, targetState, cell)
            if isEligibleKind(kind) and not ready(key) then
                anyEligibleOnCd = true
                break
            end
        end
    end
    if anyEligibleOnCd then
        return {action = "wait", stage = stage, targetState = targetState, reason = "Waiting for slot cooldowns"}
    end

    return {action = "no_eligible", stage = stage, targetState = targetState, reason = "Protected bees fill remaining slots"}
end

function BuildHive.tick()
    if not State.autoBuildHive then
        BuildHive.status = "Off"
        return
    end
    if not State.running or _G.__AUTO_BUILD_HIVE_INSTANCE ~= INSTANCE_ID then return end
    if not Cache then BuildHive.status = "Cache unavailable"; return end
    if AutoFillAndHatch and AutoFillAndHatch.inFlight then return end

    local now = os.clock()
    if now < BuildHive.pauseUntil then
        BuildHive.status = string.format("Paused (%.0fs)", BuildHive.pauseUntil - now)
        return
    end

    if BuildHive.pendingSlot then
        local elapsed = now - BuildHive.pendingStartedAt
        if elapsed < BuildHive.PENDING_INITIAL_WAIT then
            BuildHive.status = "Verifying replacement..."
            return
        end
        local freshCells = scanHive()
        if not freshCells then return end
        local key = BuildHive.pendingSlot.x .. "," .. BuildHive.pendingSlot.y
        local newCell = freshCells[key]
        local changed = newCell and (newCell.beeType ~= BuildHive.pendingSlot.beeType or isGiftedCell(newCell))
        if changed then
            BuildHive.failStreak = 0
            BuildHive.pendingSlot = nil
            BuildHive.pendingTargetBee = nil
            BuildHive.lastConfirmedAt = now
            logConsole(string.format("[BuildHive] (%d,%d) -> %s%s",
                newCell.x, newCell.y,
                isGiftedCell(newCell) and "Gifted " or "",
                tostring(newCell.beeType)), "good")
        elseif elapsed >= BuildHive.PENDING_MAX_WAIT then
            BuildHive.failStreak = BuildHive.failStreak + 1
            BuildHive.slotCooldowns[key] = now + BuildHive.SLOT_COOLDOWN
            BuildHive.pendingSlot = nil
            BuildHive.pendingTargetBee = nil
            if BuildHive.failStreak >= BuildHive.FAIL_THRESHOLD then
                BuildHive.pauseUntil = now + BuildHive.FAIL_PAUSE
                BuildHive.failStreak = 0
                BuildHive.status = "Paused: no hive change"
            else
                BuildHive.status = "Timeout; slot cooled down"
            end
        end
        return
    end

    if now - BuildHive.lastAttemptAt < BuildHive.SCAN_INTERVAL then return end
    BuildHive.lastAttemptAt = now

    BuildHive.status = "Scanning hive..."
    local cells = scanHive()
    if not cells then BuildHive.status = "Cannot read hive"; return end

    -- If Auto Fill is active and there are empty slots, let Auto Fill fill them first
    if State.autoFill and countEmpty(cells) > 0 then
        BuildHive.status = "Waiting for Auto Fill (empty slots)..."
        return
    end

    -- Ensure Until Legendary is OFF so Bubble (Rare) & Frosty (Epic) are not skipped
    local aligned, alignStatus = alignUntilLegendaryOff()
    if not aligned then
        BuildHive.status = string.format("Setting Until Legendary OFF (%s)", alignStatus)
        return
    end

    local plan = planNextAction(cells)
    if plan.action == "done" then
        State.autoBuildHive = false
        BuildHive.status = "Build Complete! (8 Bubble / 17 Frosty)"
        setStatus("Build Hive complete: 8 Bubble & 17 Frosty!", "good")
        if UI and UI.syncCheckboxes then pcall(UI.syncCheckboxes) end
        return
    elseif plan.action == "no_eligible" then
        State.autoBuildHive = false
        BuildHive.status = plan.reason or "No eligible slots remain"
        setStatus("Build Hive stopped: " .. BuildHive.status, "warn")
        if UI and UI.syncCheckboxes then pcall(UI.syncCheckboxes) end
        return
    elseif plan.action == "wait" then
        BuildHive.status = "Waiting: " .. (plan.reason or "cooldowns")
        return
    end

    -- Check Royal Jelly availability
    if (Inventory.get("RoyalJelly") or 0) < 1 then
        if State.autoBuyRJ then
            BuildHive.status = "Waiting for RJ auto-buy..."
            return
        else
            State.autoBuildHive = false
            BuildHive.status = "Out of Royal Jelly"
            setStatus("Build Hive stopped: Out of Royal Jelly", "error")
            if UI and UI.syncCheckboxes then pcall(UI.syncCheckboxes) end
            return
        end
    end

    local actionMsg
    if plan.action == "reroll_excess" then
        actionMsg = string.format("Excess %s -> %s @ (%d,%d)",
            tostring(plan.sourceBee), tostring(plan.targetBee or "target"), plan.slot.x, plan.slot.y)
    elseif plan.action == "reroll_lion_demon" then
        actionMsg = string.format("%s -> %s @ (%d,%d)",
            tostring(plan.sourceBee), tostring(plan.targetBee or "target"), plan.slot.x, plan.slot.y)
    else
        actionMsg = string.format("%s -> %s @ (%d,%d)",
            tostring(plan.sourceBee), tostring(plan.targetBee or "target"), plan.slot.x, plan.slot.y)
    end
    BuildHive.status = actionMsg
    logConsole("[BuildHive] " .. actionMsg, "info")

    local ok, msg, dataComplete = invokeConstructHiveCell(plan.slot.x, plan.slot.y, "RoyalJelly")
    BuildHive.lastFireAt = now
    if not ok then
        BuildHive.failStreak = BuildHive.failStreak + 1
        BuildHive.slotCooldowns[plan.slotKey] = now + BuildHive.SLOT_COOLDOWN
        BuildHive.status = "Remote failed: " .. tostring(msg)
        if BuildHive.failStreak >= BuildHive.FAIL_THRESHOLD then
            BuildHive.pauseUntil = now + BuildHive.FAIL_PAUSE
            BuildHive.failStreak = 0
        end
        return
    end

    if dataComplete then
        BuildHive.lastConfirmedAt = now
        BuildHive.failStreak = 0
        local afterCells = scanHive()
        local landed = afterCells and afterCells[plan.slotKey]
        local landedName = landed and ((isGiftedCell(landed) and "Gifted " or "") .. tostring(landed.beeType)) or "?"
        BuildHive.status = string.format("(%d,%d) -> %s", plan.slot.x, plan.slot.y, landedName)
        logConsole(string.format("[BuildHive] (%d,%d) -> %s", plan.slot.x, plan.slot.y, landedName), "good")
    else
        BuildHive.pendingSlot = plan.slot
        BuildHive.pendingStartedAt = now
        BuildHive.pendingTargetBee = plan.targetBee
        BuildHive.status = "Waiting for server..."
    end
end

--=====================================================================
-- 12. AUTO FILL & HATCH (from source AutoFillAndHatch)
--   0) Auto RJ non-gifted Basic Bee immediately (keeps Gifted Basic!)
--   1) Auto Buy Hive Slot (up to 50)
--   2) Fill missing unlocked slots (Event Eggs > Silver > Gold > Basic)
--      Auto-buys Basic Egg if Honey >= 10,000,000
--   3) Hatch Event > Silver > Gold eggs on eligible non-protected slots
--=====================================================================
AutoFillAndHatch = {
    status                  = "Off",
    mode                    = "Idle",
    inFlight                = false,
    pendingPlace            = nil,
    pendingPurchase         = nil,
    pendingSlotPurchase     = nil,
    lastAttemptAt           = 0,
    slotBuyCooldownUntil    = 0,
    pauseUntil              = 0,
    failStreak              = 0,
    insufficientHoneyLogged = false,
    COOLDOWN                = 0.65,
    VERIFY_TIMEOUT          = 3.5,
}

local function getEmptyHiveCells(cells)
    local empty = {}
    if not cells then return empty end
    for key, cell in pairs(cells) do
        if cell.unlocked and not cell.beeType then
            empty[#empty + 1] = {key = key, cell = cell}
        end
    end
    table.sort(empty, sortByXY)
    return empty
end

local function getBasicBeeCells(cells)
    local basics = {}
    if not cells then return basics end
    local buildKey = BuildHive.pendingSlot and (BuildHive.pendingSlot.x .. "," .. BuildHive.pendingSlot.y) or nil
    for key, cell in pairs(cells) do
        -- Strictly keep Gifted Basic Bees!
        if cell.beeType == "Basic" and not isGiftedCell(cell) and key ~= buildKey then
            basics[#basics + 1] = {key = key, cell = cell}
        end
    end
    table.sort(basics, sortByXY)
    return basics
end

local function getHatchableBeeCells(cells)
    local hatchable = {}
    if not cells then return hatchable end
    local targetState = computeHiveAnalysis(cells)
    local buildKey = BuildHive.pendingSlot and (BuildHive.pendingSlot.x .. "," .. BuildHive.pendingSlot.y) or nil
    for key, cell in pairs(cells) do
        if cell.beeType and not isGiftedCell(cell) and key ~= buildKey then
            local kind = classifyBee(cell.beeType, targetState, cell)
            if isEligibleKind(kind) then
                hatchable[#hatchable + 1] = {key = key, cell = cell}
            end
        end
    end
    table.sort(hatchable, sortByXY)
    return hatchable
end

local function getAvailableEventEgg(cells)
    local ownedBees = {}
    if cells then
        for _, cell in pairs(cells) do
            if cell.beeType then ownedBees[cell.beeType] = true end
        end
    end
    for _, ev in ipairs(EVENT_BEE_EGGS) do
        local qty = Inventory.get(ev.itemId) or 0
        if qty > 0 and not ownedBees[ev.beeType] then
            return ev.itemId, ev.label, qty
        end
    end
    return nil, nil, 0
end

local function getTotalEventEggCount()
    local total = 0
    for _, ev in ipairs(EVENT_BEE_EGGS) do
        total = total + (Inventory.get(ev.itemId) or 0)
    end
    return total
end

function AutoFillAndHatch.tick()
    if not State.autoFill then
        AutoFillAndHatch.status = "Off"
        AutoFillAndHatch.mode = "Idle"
        AutoFillAndHatch.pendingPlace = nil
        AutoFillAndHatch.pendingPurchase = nil
        AutoFillAndHatch.pendingSlotPurchase = nil
        AutoFillAndHatch.inFlight = false
        AutoFillAndHatch.insufficientHoneyLogged = false
        return
    end
    if not State.running or _G.__AUTO_BUILD_HIVE_INSTANCE ~= INSTANCE_ID then return end
    if AutoFillAndHatch.inFlight then return end

    local now = os.clock()
    if now < AutoFillAndHatch.pauseUntil then
        AutoFillAndHatch.status = string.format("Paused (%.0fs)", AutoFillAndHatch.pauseUntil - now)
        return
    end

    local cells = scanHive()
    if not cells then
        AutoFillAndHatch.status = "Waiting for hive data"
        return
    end

    -- Verify pending Hive Slot purchase
    if AutoFillAndHatch.pendingSlotPurchase then
        local sp = AutoFillAndHatch.pendingSlotPurchase
        local curSlots = getUnlockedHiveSlots()
        if curSlots > sp.preSlots then
            AutoFillAndHatch.pendingSlotPurchase = nil
            AutoFillAndHatch.failStreak = 0
            AutoFillAndHatch.status = string.format("Hive Slot bought! (%d/%d)", curSlots, CONFIG.MAX_HIVE_SLOTS)
            logConsole(string.format("[AutoFill] Unlocked Hive Slot %d/%d", curSlots, CONFIG.MAX_HIVE_SLOTS), "good")
        elseif now - sp.startedAt >= AutoFillAndHatch.VERIFY_TIMEOUT then
            AutoFillAndHatch.pendingSlotPurchase = nil
            AutoFillAndHatch.slotBuyCooldownUntil = now + 10
            AutoFillAndHatch.status = "Slot not bought (need Honey or maxed)"
        else
            AutoFillAndHatch.status = "Verifying Hive Slot..."
        end
        return
    end

    -- Verify pending egg/jelly placement
    if AutoFillAndHatch.pendingPlace then
        local p = AutoFillAndHatch.pendingPlace
        local cell = cells[p.key]
        local confirmed = false
        if p.isHatchReplace then
            confirmed = cell and (cell.beeType ~= p.prevBee or isGiftedCell(cell))
        else
            confirmed = cell and cell.beeType ~= nil
        end

        if confirmed then
            AutoFillAndHatch.pendingPlace = nil
            AutoFillAndHatch.failStreak = 0
            local newBee = cell and cell.beeType or "?"
            AutoFillAndHatch.status = string.format("%s %s @ (%d,%d)",
                p.isHatchReplace and "Replaced with" or "Filled", p.eggType, p.x, p.y)
            logConsole(string.format("[AutoFill] (%d,%d) %s -> %s", p.x, p.y, p.eggType, newBee), "good")
        elseif now - p.startedAt >= AutoFillAndHatch.VERIFY_TIMEOUT then
            AutoFillAndHatch.pendingPlace = nil
            AutoFillAndHatch.failStreak = AutoFillAndHatch.failStreak + 1
            if AutoFillAndHatch.failStreak >= 3 then
                AutoFillAndHatch.pauseUntil = now + 15
                AutoFillAndHatch.failStreak = 0
                AutoFillAndHatch.status = "Paused: action unconfirmed"
            else
                AutoFillAndHatch.status = "Unconfirmed; retrying"
            end
        else
            AutoFillAndHatch.status = string.format("Verifying %s @ (%d,%d)...", p.eggType, p.x, p.y)
        end
        return
    end

    -- Verify pending Basic Egg purchase
    if AutoFillAndHatch.pendingPurchase then
        local pur = AutoFillAndHatch.pendingPurchase
        local curBasic = Inventory.get("Basic") or 0
        if curBasic > pur.preCount then
            AutoFillAndHatch.pendingPurchase = nil
            AutoFillAndHatch.failStreak = 0
            AutoFillAndHatch.status = "Basic Egg purchased"
            logConsole("[AutoFill] Purchased 1 Basic Egg", "good")
        elseif now - pur.startedAt >= AutoFillAndHatch.VERIFY_TIMEOUT then
            AutoFillAndHatch.pendingPurchase = nil
            AutoFillAndHatch.failStreak = AutoFillAndHatch.failStreak + 1
            if AutoFillAndHatch.failStreak >= 2 then
                AutoFillAndHatch.pauseUntil = now + 20
                AutoFillAndHatch.failStreak = 0
                AutoFillAndHatch.status = "Paused: purchase unconfirmed"
            else
                AutoFillAndHatch.status = "Purchase unconfirmed; retrying"
            end
        else
            AutoFillAndHatch.status = "Verifying Basic Egg..."
        end
        return
    end

    if now - AutoFillAndHatch.lastAttemptAt < AutoFillAndHatch.COOLDOWN then return end

    -- STEP 0: Auto Royal Jelly any NON-GIFTED Basic Bee
    local basicCells = getBasicBeeCells(cells)
    if #basicCells > 0 then
        local rjQty = Inventory.get("RoyalJelly") or 0
        if rjQty > 0 then
            local bSlot = basicCells[1].cell
            AutoFillAndHatch.mode = "RJ Basic Bee"
            AutoFillAndHatch.lastAttemptAt = now
            AutoFillAndHatch.inFlight = true
            AutoFillAndHatch.status = string.format("[RJ Basic] @ (%d,%d)...", bSlot.x, bSlot.y)
            local ok, msg, dataComplete = invokeConstructHiveCell(bSlot.x, bSlot.y, "RoyalJelly")
            AutoFillAndHatch.inFlight = false
            if not ok then
                AutoFillAndHatch.failStreak = AutoFillAndHatch.failStreak + 1
                AutoFillAndHatch.status = "[RJ Basic] Failed: " .. tostring(msg)
                if AutoFillAndHatch.failStreak >= 3 then
                    AutoFillAndHatch.pauseUntil = now + 15
                    AutoFillAndHatch.failStreak = 0
                end
                return
            end
            if dataComplete then
                AutoFillAndHatch.failStreak = 0
                AutoFillAndHatch.status = string.format("[RJ Basic] Replaced @ (%d,%d)", bSlot.x, bSlot.y)
                logConsole(string.format("[AutoFill] Replaced Basic Bee @ (%d,%d)", bSlot.x, bSlot.y), "good")
            else
                AutoFillAndHatch.pendingPlace = {
                    key = bSlot.x .. "," .. bSlot.y, x = bSlot.x, y = bSlot.y,
                    eggType = "RoyalJelly", prevBee = "Basic", isHatchReplace = true, startedAt = now,
                }
            end
            return
        end
    end

    -- STEP 1: Auto Buy Hive Slot (up to 50)
    local unlockedSlots = getUnlockedHiveSlots()
    if unlockedSlots < CONFIG.MAX_HIVE_SLOTS and now >= AutoFillAndHatch.slotBuyCooldownUntil then
        AutoFillAndHatch.mode = "Buy Hive Slot"
        AutoFillAndHatch.lastAttemptAt = now
        AutoFillAndHatch.inFlight = true
        AutoFillAndHatch.status = string.format("[Slot] Buying %d/%d...", unlockedSlots + 1, CONFIG.MAX_HIVE_SLOTS)
        local ok = sendPurchase("Hive Slot", 1, "HiveSlot")
        AutoFillAndHatch.inFlight = false
        if ok then
            local postSlots = getUnlockedHiveSlots()
            if postSlots > unlockedSlots then
                AutoFillAndHatch.failStreak = 0
                AutoFillAndHatch.status = string.format("[Slot] Unlocked %d/%d", postSlots, CONFIG.MAX_HIVE_SLOTS)
                logConsole(string.format("[AutoFill] Unlocked Hive Slot %d/%d", postSlots, CONFIG.MAX_HIVE_SLOTS), "good")
                return
            else
                AutoFillAndHatch.pendingSlotPurchase = {preSlots = unlockedSlots, startedAt = now}
                AutoFillAndHatch.status = "[Slot] Verifying purchase..."
                return
            end
        else
            AutoFillAndHatch.slotBuyCooldownUntil = now + 10
        end
    end

    local eventEggId = getAvailableEventEgg(cells)
    local silverQty  = Inventory.get("Silver") or 0
    local goldQty    = Inventory.get("Gold") or 0
    local basicQty   = Inventory.get("Basic") or 0

    -- STEP 2: Fill missing unlocked hive slots (Event > Silver > Gold > Basic)
    local emptyList = getEmptyHiveCells(cells)
    if #emptyList > 0 then
        AutoFillAndHatch.mode = "Fill Missing Slot"
        local target = emptyList[1].cell
        local eggToUse = nil
        if eventEggId then eggToUse = eventEggId
        elseif silverQty > 0 then eggToUse = "Silver"
        elseif goldQty > 0 then eggToUse = "Gold"
        elseif basicQty > 0 then eggToUse = "Basic"
        end

        if eggToUse then
            AutoFillAndHatch.insufficientHoneyLogged = false
            AutoFillAndHatch.lastAttemptAt = now
            AutoFillAndHatch.inFlight = true
            AutoFillAndHatch.status = string.format("[Fill] %s @ (%d,%d)...", eggToUse, target.x, target.y)
            logConsole(string.format("[AutoFill] Placing %s @ (%d,%d)", eggToUse, target.x, target.y), "info")
            local ok, msg, dataComplete = invokeConstructHiveCell(target.x, target.y, eggToUse)
            AutoFillAndHatch.inFlight = false
            if not ok then
                AutoFillAndHatch.failStreak = AutoFillAndHatch.failStreak + 1
                AutoFillAndHatch.status = "[Fill] Failed: " .. tostring(msg)
                if AutoFillAndHatch.failStreak >= 3 then
                    AutoFillAndHatch.pauseUntil = now + 15
                    AutoFillAndHatch.failStreak = 0
                end
                return
            end
            if dataComplete then
                AutoFillAndHatch.failStreak = 0
                AutoFillAndHatch.status = string.format("[Fill] Placed %s @ (%d,%d)", eggToUse, target.x, target.y)
                logConsole(string.format("[AutoFill] Filled (%d,%d) with %s", target.x, target.y, eggToUse), "good")
            else
                AutoFillAndHatch.pendingPlace = {
                    key = target.x .. "," .. target.y, x = target.x, y = target.y,
                    eggType = eggToUse, isHatchReplace = false, startedAt = now,
                }
            end
            return
        end

        -- Out of eggs: auto-buy 1 Basic Egg if Honey >= 10,000,000
        local honey = getCurrentHoney() or 0
        if honey < CONFIG.BASIC_EGG_HONEY_COST then
            AutoFillAndHatch.status = string.format("[Fill] Need %s Honey", formatExact(CONFIG.BASIC_EGG_HONEY_COST))
            if not AutoFillAndHatch.insufficientHoneyLogged then
                AutoFillAndHatch.insufficientHoneyLogged = true
                setStatus("Auto Fill: insufficient Honey for Basic Egg (need 10M).", "warn")
            end
            return
        end

        AutoFillAndHatch.insufficientHoneyLogged = false
        AutoFillAndHatch.lastAttemptAt = now
        AutoFillAndHatch.inFlight = true
        AutoFillAndHatch.status = "[Fill] Buying 1 Basic Egg..."
        logConsole("[AutoFill] Buying 1 Basic Egg for empty slot", "info")
        local preBasic = basicQty
        local ok, msg = sendPurchase("Basic", 1, "Eggs")
        AutoFillAndHatch.inFlight = false
        if not ok then
            AutoFillAndHatch.failStreak = AutoFillAndHatch.failStreak + 1
            AutoFillAndHatch.status = "[Fill] Buy failed: " .. tostring(msg)
            if AutoFillAndHatch.failStreak >= 2 then
                AutoFillAndHatch.pauseUntil = now + 20
                AutoFillAndHatch.failStreak = 0
            end
            return
        end
        local postBasic = Inventory.get("Basic") or 0
        if postBasic > preBasic then
            AutoFillAndHatch.failStreak = 0
            AutoFillAndHatch.status = "[Fill] Bought Basic Egg"
            logConsole("[AutoFill] Bought 1 Basic Egg", "good")
        else
            AutoFillAndHatch.pendingPurchase = {preCount = preBasic, startedAt = now}
        end
        return
    end

    -- STEP 3: Hatch Event > Silver > Gold eggs on eligible non-protected slots
    AutoFillAndHatch.mode = "Use Eggs"
    local specialEgg = nil
    if eventEggId then specialEgg = eventEggId
    elseif silverQty > 0 then specialEgg = "Silver"
    elseif goldQty > 0 then specialEgg = "Gold"
    end

    if not specialEgg then
        AutoFillAndHatch.status = "Hive full • No Event/Silver/Gold eggs"
        return
    end

    local hatchTargets = getHatchableBeeCells(cells)
    if #hatchTargets == 0 then
        AutoFillAndHatch.status = string.format("%s ready • No eligible slots", specialEgg)
        return
    end

    local hTarget = hatchTargets[1].cell
    local prevBee = hTarget.beeType
    AutoFillAndHatch.lastAttemptAt = now
    AutoFillAndHatch.inFlight = true
    AutoFillAndHatch.status = string.format("[Hatch] %s on %s @ (%d,%d)", specialEgg, prevBee, hTarget.x, hTarget.y)
    logConsole(string.format("[AutoFill] Using %s on %s @ (%d,%d)", specialEgg, prevBee, hTarget.x, hTarget.y), "info")
    local ok, msg, dataComplete = invokeConstructHiveCell(hTarget.x, hTarget.y, specialEgg)
    AutoFillAndHatch.inFlight = false
    if not ok then
        AutoFillAndHatch.failStreak = AutoFillAndHatch.failStreak + 1
        AutoFillAndHatch.status = "[Hatch] Failed: " .. tostring(msg)
        if AutoFillAndHatch.failStreak >= 3 then
            AutoFillAndHatch.pauseUntil = now + 15
            AutoFillAndHatch.failStreak = 0
        end
        return
    end

    if dataComplete then
        AutoFillAndHatch.failStreak = 0
        AutoFillAndHatch.status = string.format("[Hatch] Used %s @ (%d,%d)", specialEgg, hTarget.x, hTarget.y)
        logConsole(string.format("[AutoFill] Hatched %s @ (%d,%d)", specialEgg, hTarget.x, hTarget.y), "good")
    else
        AutoFillAndHatch.pendingPlace = {
            key = hTarget.x .. "," .. hTarget.y, x = hTarget.x, y = hTarget.y,
            eggType = specialEgg, prevBee = prevBee, isHatchReplace = true, startedAt = now,
        }
    end
end

--=====================================================================
-- 13. MODERN UI INITIALIZATION (Strictly 502x269 + Minimize + Console)
--=====================================================================
C = {
    bg           = Color3.fromRGB(11, 14, 21),
    panel        = Color3.fromRGB(18, 23, 33),
    panelAlt     = Color3.fromRGB(24, 31, 45),
    cardHover    = Color3.fromRGB(30, 39, 56),
    stroke       = Color3.fromRGB(43, 55, 78),
    strokeSoft   = Color3.fromRGB(33, 42, 60),
    text         = Color3.fromRGB(238, 242, 250),
    muted        = Color3.fromRGB(142, 156, 182),
    dim          = Color3.fromRGB(96, 110, 136),
    blue         = Color3.fromRGB(72, 158, 255),
    cyan         = Color3.fromRGB(108, 204, 255),
    green        = Color3.fromRGB(52, 211, 153),
    gold         = Color3.fromRGB(244, 190, 82),
    purple       = Color3.fromRGB(168, 132, 255),
    red          = Color3.fromRGB(244, 96, 108),
}

local FONT, FONT_MED, FONT_BOLD = Enum.Font.Gotham, Enum.Font.GothamMedium, Enum.Font.GothamBold
UI = {COLORS = C}

local playerGui = LocalPlayer:WaitForChild("PlayerGui")
local gui = new("ScreenGui", {
    Name = "AutoBuildHive",
    ResetOnSpawn = false,
    IgnoreGuiInset = true,
    ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
    DisplayOrder = 100,
}, playerGui)
_G.__AUTO_BUILD_HIVE_GUI = gui

-- Floating draggable restore badge (exact source size: 36x36)
local miniSquareBtn = new("TextButton", {
    Name = "AutoBuildHiveSquareToggle",
    Size = UDim2.fromOffset(CONFIG.MINI_BTN_SIZE, CONFIG.MINI_BTN_SIZE),
    Position = CONFIG.MINI_BTN_POSITION,
    BackgroundColor3 = C.panel,
    Text = "ABH",
    TextColor3 = C.cyan,
    Font = FONT_BOLD,
    TextSize = 11,
    AutoButtonColor = false,
    BorderSizePixel = 0,
    ZIndex = 110,
}, gui)
corner(miniSquareBtn, 10)
stroke(miniSquareBtn, C.blue, 1.5)

-- Main window (STRICTLY 502x269)
local root = new("Frame", {
    Name = "AutoBuildHiveRoot",
    Size = CONFIG.WINDOW_SIZE,
    Position = CONFIG.WINDOW_POSITION,
    BackgroundColor3 = C.bg,
    BorderSizePixel = 0,
    ClipsDescendants = true,
}, gui)
corner(root, 12)
stroke(root, C.stroke, 1)
local uiScale = new("UIScale", {Scale = 1}, root)

-- Side-by-side Live Console (STRICTLY 250x269, starts hidden for a clean look)
local consoleRoot = new("Frame", {
    Name = "AutoBuildHiveConsole",
    Size = CONFIG.CONSOLE_SIZE,
    Position = UDim2.fromOffset(
        CONFIG.WINDOW_POSITION.X.Offset + CONFIG.WINDOW_SIZE.X.Offset + 8,
        CONFIG.WINDOW_POSITION.Y.Offset
    ),
    BackgroundColor3 = C.bg,
    BorderSizePixel = 0,
    ClipsDescendants = true,
    Visible = false,
}, gui)
corner(consoleRoot, 12)
stroke(consoleRoot, C.stroke, 1)
local consoleScale = new("UIScale", {Scale = 1}, consoleRoot)

local consoleTitleBar = new("Frame", {
    Size = UDim2.new(1, 0, 0, 28),
    BackgroundColor3 = C.panel,
    BorderSizePixel = 0,
}, consoleRoot)
corner(consoleTitleBar, 12)
new("Frame", {
    Size = UDim2.new(1, 0, 0, 12),
    Position = UDim2.new(0, 0, 1, -12),
    BackgroundColor3 = C.panel,
    BorderSizePixel = 0,
}, consoleTitleBar)
new("Frame", {
    Size = UDim2.new(1, 0, 0, 1),
    Position = UDim2.new(0, 0, 1, -1),
    BackgroundColor3 = C.strokeSoft,
    BorderSizePixel = 0,
}, consoleTitleBar)

local cDot = new("Frame", {
    Size = UDim2.fromOffset(7, 7),
    Position = UDim2.fromOffset(10, 10),
    BackgroundColor3 = C.green,
    BorderSizePixel = 0,
}, consoleTitleBar)
corner(cDot, 4)

new("TextLabel", {
    Size = UDim2.new(1, -96, 1, 0),
    Position = UDim2.fromOffset(22, 0),
    BackgroundTransparency = 1,
    Text = "LIVE CONSOLE",
    TextColor3 = C.text,
    Font = FONT_BOLD,
    TextSize = 10,
    TextXAlignment = Enum.TextXAlignment.Left,
}, consoleTitleBar)

local clearConsoleBtn = new("TextButton", {
    Size = UDim2.fromOffset(40, 18),
    Position = UDim2.new(1, -68, 0, 5),
    BackgroundColor3 = C.panelAlt,
    Text = "Clear",
    TextColor3 = C.muted,
    Font = FONT_MED,
    TextSize = 9,
    AutoButtonColor = false,
    BorderSizePixel = 0,
}, consoleTitleBar)
corner(clearConsoleBtn, 5)
stroke(clearConsoleBtn, C.strokeSoft, 1)

local hideConsoleBtn = new("TextButton", {
    Size = UDim2.fromOffset(20, 18),
    Position = UDim2.new(1, -24, 0, 5),
    BackgroundColor3 = C.panelAlt,
    Text = "×",
    TextColor3 = C.muted,
    Font = FONT_BOLD,
    TextSize = 12,
    AutoButtonColor = false,
    BorderSizePixel = 0,
}, consoleTitleBar)
corner(hideConsoleBtn, 5)

local consoleScroll = new("ScrollingFrame", {
    Size = UDim2.new(1, -12, 1, -38),
    Position = UDim2.fromOffset(6, 33),
    BackgroundColor3 = C.panel,
    BorderSizePixel = 0,
    ScrollBarThickness = 3,
    ScrollBarImageColor3 = C.stroke,
    CanvasSize = UDim2.new(0, 0, 0, 0),
    AutomaticCanvasSize = Enum.AutomaticSize.Y,
}, consoleRoot)
corner(consoleScroll, 8)
stroke(consoleScroll, C.strokeSoft, 1)
new("UIPadding", {
    PaddingTop = UDim.new(0, 5), PaddingBottom = UDim.new(0, 5),
    PaddingLeft = UDim.new(0, 7), PaddingRight = UDim.new(0, 7),
}, consoleScroll)
new("UIListLayout", {Padding = UDim.new(0, 3), SortOrder = Enum.SortOrder.LayoutOrder}, consoleScroll)

UI.refreshConsole = function()
    if not consoleScroll then return end
    for _, ch in ipairs(consoleScroll:GetChildren()) do
        if ch:IsA("TextLabel") then ch:Destroy() end
    end
    local colorMap = {info = C.text, good = C.green, warn = C.gold, error = C.red}
    for i, entry in ipairs(ConsoleLog.entries) do
        new("TextLabel", {
            Size = UDim2.new(1, 0, 0, 0),
            AutomaticSize = Enum.AutomaticSize.Y,
            BackgroundTransparency = 1,
            Text = string.format("[%s] %s", entry.time, entry.text),
            TextColor3 = colorMap[entry.kind] or C.text,
            Font = FONT,
            TextSize = 9,
            TextWrapped = true,
            TextXAlignment = Enum.TextXAlignment.Left,
            LayoutOrder = i,
        }, consoleScroll)
    end
    task.defer(function()
        if consoleScroll then
            consoleScroll.CanvasPosition = Vector2.new(0, math.max(0, consoleScroll.AbsoluteCanvasSize.Y))
        end
    end)
end

clearConsoleBtn.MouseButton1Click:Connect(function()
    ConsoleLog.entries = {}
    ConsoleLog.lastMsg = nil
    UI.refreshConsole()
end)

-- Modern Title Bar (height: 32)
local titleBar = new("Frame", {
    Size = UDim2.new(1, 0, 0, CONFIG.TITLE_HEIGHT),
    BackgroundColor3 = C.panel,
    BorderSizePixel = 0,
}, root)
corner(titleBar, 12)
new("Frame", {
    Size = UDim2.new(1, 0, 0, 12),
    Position = UDim2.new(0, 0, 1, -12),
    BackgroundColor3 = C.panel,
    BorderSizePixel = 0,
}, titleBar)
-- Thin accent top sheen line
local topAccent = new("Frame", {
    Size = UDim2.new(1, -24, 0, 2),
    Position = UDim2.fromOffset(12, 0),
    BackgroundColor3 = C.blue,
    BorderSizePixel = 0,
}, titleBar)
corner(topAccent, 2)
new("UIGradient", {
    Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, C.blue),
        ColorSequenceKeypoint.new(0.5, C.cyan),
        ColorSequenceKeypoint.new(1, C.blue),
    }),
    Transparency = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 0.7),
        NumberSequenceKeypoint.new(0.5, 0.0),
        NumberSequenceKeypoint.new(1, 0.7),
    }),
}, topAccent)
-- Subtle bottom divider
new("Frame", {
    Size = UDim2.new(1, 0, 0, 1),
    Position = UDim2.new(0, 0, 1, -1),
    BackgroundColor3 = C.strokeSoft,
    BorderSizePixel = 0,
}, titleBar)

local titleBadge = new("Frame", {
    Size = UDim2.fromOffset(18, 18),
    Position = UDim2.fromOffset(10, 7),
    BackgroundColor3 = C.blue,
    BorderSizePixel = 0,
}, titleBar)
corner(titleBadge, 5)
new("UIGradient", {
    Rotation = 45,
    Color = ColorSequence.new(C.cyan, C.blue),
}, titleBadge)
new("TextLabel", {
    Size = UDim2.fromScale(1, 1),
    BackgroundTransparency = 1,
    Text = "H",
    TextColor3 = Color3.new(1, 1, 1),
    Font = FONT_BOLD,
    TextSize = 10,
}, titleBadge)

new("TextLabel", {
    Size = UDim2.fromOffset(126, CONFIG.TITLE_HEIGHT),
    Position = UDim2.fromOffset(34, 0),
    BackgroundTransparency = 1,
    Text = CONFIG.HUB_NAME,
    TextColor3 = C.text,
    Font = FONT_BOLD,
    TextSize = 12,
    TextXAlignment = Enum.TextXAlignment.Left,
}, titleBar)

local verPill = new("Frame", {
    Size = UDim2.fromOffset(58, 16),
    Position = UDim2.fromOffset(136, 8),
    BackgroundColor3 = C.panelAlt,
    BorderSizePixel = 0,
}, titleBar)
corner(verPill, 8)
stroke(verPill, C.strokeSoft, 1)
new("TextLabel", {
    Size = UDim2.fromScale(1, 1),
    BackgroundTransparency = 1,
    Text = "8B • 17F",
    TextColor3 = C.cyan,
    Font = FONT_BOLD,
    TextSize = 9,
}, verPill)

-- Log toggle pill
local consoleVisible = false
local toggleConsoleBtn = new("TextButton", {
    Size = UDim2.fromOffset(42, 20),
    Position = UDim2.new(1, -104, 0, 6),
    BackgroundColor3 = C.panelAlt,
    Text = "Log",
    TextColor3 = C.muted,
    Font = FONT_MED,
    TextSize = 9,
    AutoButtonColor = false,
    BorderSizePixel = 0,
}, titleBar)
corner(toggleConsoleBtn, 6)
stroke(toggleConsoleBtn, C.strokeSoft, 1)

local function setConsoleVisible(vis)
    consoleVisible = vis
    consoleRoot.Visible = vis
    toggleConsoleBtn.Text = vis and "Log •" or "Log"
    tween(toggleConsoleBtn, 0.14, {
        BackgroundColor3 = vis and C.blue or C.panelAlt,
        TextColor3 = vis and Color3.new(1, 1, 1) or C.muted,
    })
end

-- Minimize button ("–")
local minBtn = new("TextButton", {
    Size = UDim2.fromOffset(24, 20),
    Position = UDim2.new(1, -58, 0, 6),
    BackgroundColor3 = C.panelAlt,
    Text = "–",
    TextColor3 = C.text,
    Font = FONT_BOLD,
    TextSize = 14,
    AutoButtonColor = false,
    BorderSizePixel = 0,
}, titleBar)
corner(minBtn, 6)
stroke(minBtn, C.strokeSoft, 1)

-- Close button ("×")
local closeBtn = new("TextButton", {
    Size = UDim2.fromOffset(24, 20),
    Position = UDim2.new(1, -30, 0, 6),
    BackgroundColor3 = C.panelAlt,
    Text = "×",
    TextColor3 = C.text,
    Font = FONT_BOLD,
    TextSize = 13,
    AutoButtonColor = false,
    BorderSizePixel = 0,
}, titleBar)
corner(closeBtn, 6)
stroke(closeBtn, C.strokeSoft, 1)

-- Hover effects on title bar controls
minBtn.MouseEnter:Connect(function() tween(minBtn, 0.1, {BackgroundColor3 = C.cardHover}) end)
minBtn.MouseLeave:Connect(function() tween(minBtn, 0.1, {BackgroundColor3 = C.panelAlt}) end)
closeBtn.MouseEnter:Connect(function() tween(closeBtn, 0.1, {BackgroundColor3 = C.red, TextColor3 = Color3.new(1, 1, 1)}) end)
closeBtn.MouseLeave:Connect(function() tween(closeBtn, 0.1, {BackgroundColor3 = C.panelAlt, TextColor3 = C.text}) end)
hideConsoleBtn.MouseEnter:Connect(function() tween(hideConsoleBtn, 0.1, {BackgroundColor3 = C.red, TextColor3 = Color3.new(1, 1, 1)}) end)
hideConsoleBtn.MouseLeave:Connect(function() tween(hideConsoleBtn, 0.1, {BackgroundColor3 = C.panelAlt, TextColor3 = C.muted}) end)

-- Body layout (height = 269 - 32 - 20 = 217)
local bodyHeight = CONFIG.WINDOW_SIZE.Y.Offset - CONFIG.TITLE_HEIGHT - CONFIG.STATUS_HEIGHT
local body = new("Frame", {
    Size = UDim2.new(1, -12, 0, bodyHeight - 8),
    Position = UDim2.fromOffset(6, CONFIG.TITLE_HEIGHT + 4),
    BackgroundTransparency = 1,
}, root)

-- Sidebar (width strictly matches source: 108)
local sidebar = new("Frame", {
    Size = UDim2.new(0, CONFIG.SIDEBAR_WIDTH - 6, 1, 0),
    BackgroundColor3 = C.panel,
    BorderSizePixel = 0,
}, body)
corner(sidebar, 8)
stroke(sidebar, C.strokeSoft, 1)

local navList = new("Frame", {
    Size = UDim2.new(1, -10, 1, -44),
    Position = UDim2.fromOffset(5, 6),
    BackgroundTransparency = 1,
}, sidebar)
new("UIListLayout", {Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder}, navList)

-- Compact footer inside sidebar
local sideFoot = new("Frame", {
    Size = UDim2.new(1, -10, 0, 30),
    Position = UDim2.new(0, 5, 1, -35),
    BackgroundColor3 = C.panelAlt,
    BorderSizePixel = 0,
}, sidebar)
corner(sideFoot, 6)
stroke(sideFoot, C.strokeSoft, 1)
new("TextLabel", {
    Size = UDim2.new(1, -8, 0, 12),
    Position = UDim2.fromOffset(4, 3),
    BackgroundTransparency = 1,
    Text = "BUILD TARGET",
    TextColor3 = C.dim,
    Font = FONT_BOLD,
    TextSize = 7,
    TextXAlignment = Enum.TextXAlignment.Center,
}, sideFoot)
new("TextLabel", {
    Size = UDim2.new(1, -8, 0, 13),
    Position = UDim2.fromOffset(4, 14),
    BackgroundTransparency = 1,
    Text = "8 Bub • 17 Fro",
    TextColor3 = C.cyan,
    Font = FONT_MED,
    TextSize = 9,
    TextXAlignment = Enum.TextXAlignment.Center,
}, sideFoot)

-- Content area
local contentOffset = (CONFIG.SIDEBAR_WIDTH - 6) + CONFIG.CONTENT_GAP
local contentArea = new("Frame", {
    Size = UDim2.new(1, -contentOffset, 1, 0),
    Position = UDim2.fromOffset(contentOffset, 0),
    BackgroundTransparency = 1,
    ClipsDescendants = true,
}, body)

-- Status bar (height strictly matches source: 20)
local statusBar = new("Frame", {
    Size = UDim2.new(1, 0, 0, CONFIG.STATUS_HEIGHT),
    Position = UDim2.new(0, 0, 1, -CONFIG.STATUS_HEIGHT),
    BackgroundColor3 = C.panel,
    BorderSizePixel = 0,
}, root)
new("Frame", {
    Size = UDim2.new(1, 0, 0, 1),
    BackgroundColor3 = C.strokeSoft,
    BorderSizePixel = 0,
}, statusBar)

UI.statusDot = new("Frame", {
    Size = UDim2.fromOffset(6, 6),
    Position = UDim2.fromOffset(10, 7),
    BackgroundColor3 = C.blue,
    BorderSizePixel = 0,
}, statusBar)
corner(UI.statusDot, 3)

UI.statusLabel = new("TextLabel", {
    Size = UDim2.new(1, -84, 1, 0),
    Position = UDim2.fromOffset(22, 0),
    BackgroundTransparency = 1,
    Text = "Initializing...",
    TextColor3 = C.muted,
    Font = FONT,
    TextSize = 9,
    TextXAlignment = Enum.TextXAlignment.Left,
    TextTruncate = Enum.TextTruncate.AtEnd,
}, statusBar)

UI.activeCountLbl = new("TextLabel", {
    Size = UDim2.fromOffset(58, CONFIG.STATUS_HEIGHT),
    Position = UDim2.new(1, -64, 0, 0),
    BackgroundTransparency = 1,
    Text = "0/3 ACTIVE",
    TextColor3 = C.dim,
    Font = FONT_BOLD,
    TextSize = 8,
    TextXAlignment = Enum.TextXAlignment.Right,
}, statusBar)

-- Modern Loading Screen
local loadingScreen = new("Frame", {
    Size = UDim2.new(1, 0, 1, 0),
    BackgroundColor3 = C.bg,
    BorderSizePixel = 0,
    ZIndex = 50,
}, body)
corner(loadingScreen, 8)
new("TextLabel", {
    Size = UDim2.new(1, 0, 0, 22),
    Position = UDim2.fromOffset(0, 68),
    BackgroundTransparency = 1,
    Text = CONFIG.HUB_NAME,
    TextColor3 = C.text,
    Font = FONT_BOLD,
    TextSize = 18,
    ZIndex = 51,
}, loadingScreen)
local loadingStatus = new("TextLabel", {
    Size = UDim2.new(1, 0, 0, 16),
    Position = UDim2.fromOffset(0, 94),
    BackgroundTransparency = 1,
    Text = "Initializing interface...",
    TextColor3 = C.muted,
    Font = FONT,
    TextSize = 11,
    ZIndex = 51,
}, loadingScreen)
local loadingBarBg = new("Frame", {
    Size = UDim2.fromOffset(210, 4),
    Position = UDim2.new(0.5, -105, 0, 120),
    BackgroundColor3 = C.panelAlt,
    BorderSizePixel = 0,
    ZIndex = 51,
}, loadingScreen)
corner(loadingBarBg, 2)
local loadingBarFill = new("Frame", {
    Size = UDim2.new(0, 0, 1, 0),
    BackgroundColor3 = C.blue,
    BorderSizePixel = 0,
    ZIndex = 52,
}, loadingBarBg)
corner(loadingBarFill, 2)
new("UIGradient", {Color = ColorSequence.new(C.blue, C.cyan)}, loadingBarFill)

local function setLoadingProgress(text, progress)
    if loadingStatus then loadingStatus.Text = text end
    if loadingBarFill and progress then
        tween(loadingBarFill, 0.18, {Size = UDim2.new(progress, 0, 1, 0)})
    end
    task.wait(0.05)
end

--=====================================================================
-- 14. SAVE SYSTEM (Separate folder: AutoBuildHive)
--=====================================================================
local SaveSystem = {}
local SAVE_VERSION = 1
local SAVE_FOLDER  = "AutoBuildHive"
local fsWrite, fsRead, fsIsFile, fsMakeFolder, fsIsFolder
pcall(function() fsWrite = writefile end)
pcall(function() fsRead = readfile end)
pcall(function() fsIsFile = isfile end)
pcall(function() fsMakeFolder = makefolder end)
pcall(function() fsIsFolder = isfolder end)

function SaveSystem.isSupported()
    return type(fsWrite) == "function" and type(fsRead) == "function"
end

function SaveSystem.getPath()
    local u = LocalPlayer.Name
    if not u or u == "" then u = "UnknownUser" end
    return SAVE_FOLDER .. "/" .. u:gsub("[^%w_%-]", "_") .. ".json"
end

local function ensureFolder()
    if fsIsFolder then
        local ok, r = pcall(fsIsFolder, SAVE_FOLDER)
        if ok and r then return true end
    end
    if fsMakeFolder then
        pcall(fsMakeFolder, SAVE_FOLDER)
        if fsIsFolder then
            local ok, r = pcall(fsIsFolder, SAVE_FOLDER)
            if ok and r then return true end
        end
    end
    return fsIsFile and true or false
end

local function validateAmount(v, allowed)
    if type(v) ~= "number" then return nil end
    for _, a in ipairs(allowed) do if a == v then return a end end
    return nil
end

function SaveSystem.load()
    if not SaveSystem.isSupported() then return nil end
    ensureFolder()
    local path = SaveSystem.getPath()
    local okF, exists = pcall(fsIsFile or function() return false end, path)
    if not okF or not exists then return nil end
    local okR, content = pcall(fsRead, path)
    if not okR or type(content) ~= "string" or #content == 0 then return nil end
    local okD, data = pcall(function() return HttpService:JSONDecode(content) end)
    if not okD or type(data) ~= "table" or data.version ~= SAVE_VERSION then return nil end
    return data
end

function SaveSystem.save()
    if not SaveSystem.isSupported() then return false end
    ensureFolder()
    local data = {
        version        = SAVE_VERSION,
        savedAt        = os.time(),
        autoFill       = State.autoFill == true,
        autoBuildHive  = State.autoBuildHive == true,
        autoBuyRJ      = State.autoBuyRJ == true,
        selectedRJ     = State.selectedRJ,
        consoleVisible = consoleVisible == true,
        windowPos      = {x = root and root.Position.X.Offset or 128, y = root and root.Position.Y.Offset or 139},
        consolePos     = {x = consoleRoot and consoleRoot.Position.X.Offset or 638, y = consoleRoot and consoleRoot.Position.Y.Offset or 139},
        squarePos      = {x = miniSquareBtn and miniSquareBtn.Position.X.Offset or 84, y = miniSquareBtn and miniSquareBtn.Position.Y.Offset or 139},
    }
    local okE, encoded = pcall(function() return HttpService:JSONEncode(data) end)
    if not okE or type(encoded) ~= "string" then return false end
    return pcall(fsWrite, SaveSystem.getPath(), encoded) == true
end

function SaveSystem.applyToState(data)
    if type(data) ~= "table" then return end
    if type(data.autoFill) == "boolean" then State.autoFill = data.autoFill end
    if type(data.autoBuildHive) == "boolean" then State.autoBuildHive = data.autoBuildHive end
    if type(data.autoBuyRJ) == "boolean" then State.autoBuyRJ = data.autoBuyRJ end
    local rj = validateAmount(data.selectedRJ, CONFIG.ROYAL_JELLY_AMOUNTS)
    if rj then State.selectedRJ = rj end
end

function SaveSystem.applyWindowPos(data)
    if type(data) ~= "table" then return end
    if type(data.windowPos) == "table" and root then
        local x, y = tonumber(data.windowPos.x), tonumber(data.windowPos.y)
        if x and y and x == x and y == y then
            x, y = clampWindowPosition(x, y)
            root.Position = UDim2.fromOffset(math.floor(x), math.floor(y))
            if consoleRoot then
                consoleRoot.Position = UDim2.fromOffset(math.floor(x) + CONFIG.WINDOW_SIZE.X.Offset + 8, math.floor(y))
            end
        end
    end
    if type(data.consolePos) == "table" and consoleRoot then
        local cx, cy = tonumber(data.consolePos.x), tonumber(data.consolePos.y)
        if cx and cy and cx == cx and cy == cy then
            local cam = Workspace.CurrentCamera
            local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
            cx = math.clamp(cx, 0, math.max(0, vp.X - CONFIG.CONSOLE_SIZE.X.Offset))
            cy = math.clamp(cy, 0, math.max(0, vp.Y - CONFIG.CONSOLE_SIZE.Y.Offset))
            consoleRoot.Position = UDim2.fromOffset(math.floor(cx), math.floor(cy))
        end
    end
    if type(data.squarePos) == "table" and miniSquareBtn then
        local sx, sy = tonumber(data.squarePos.x), tonumber(data.squarePos.y)
        if sx and sy and sx == sx and sy == sy then
            local cam = Workspace.CurrentCamera
            local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
            sx = math.clamp(sx, 0, math.max(0, vp.X - CONFIG.MINI_BTN_SIZE))
            sy = math.clamp(sy, 0, math.max(0, vp.Y - CONFIG.MINI_BTN_SIZE))
            miniSquareBtn.Position = UDim2.fromOffset(math.floor(sx), math.floor(sy))
        end
    end
    if type(data.consoleVisible) == "boolean" then
        setConsoleVisible(data.consoleVisible)
    end
end

local saveDebounceToken = 0
local uiReady = false
local function requestSave()
    if not uiReady then return end
    saveDebounceToken = saveDebounceToken + 1
    local token = saveDebounceToken
    task.delay(0.5, function()
        if token == saveDebounceToken then SaveSystem.save() end
    end)
end

local loadedCfg = nil
pcall(function() loadedCfg = SaveSystem.load() end)
if loadedCfg then pcall(function() SaveSystem.applyToState(loadedCfg) end) end

--=====================================================================
-- 15. MODERN WIDGET MAKERS
--=====================================================================
local checkboxRegistry = {}

local function makePage(name)
    local page = new("ScrollingFrame", {
        Name = name,
        Size = UDim2.fromScale(1, 1),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ScrollBarThickness = 3,
        ScrollBarImageColor3 = C.stroke,
        ScrollingDirection = Enum.ScrollingDirection.Y,
        ScrollingEnabled = true,
        ClipsDescendants = true,
        CanvasSize = UDim2.new(0, 0, 0, 0),
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
        Visible = false,
    }, contentArea)
    new("UIPadding", {
        PaddingTop = UDim.new(0, 1),
        PaddingBottom = UDim.new(0, 8),
        PaddingLeft = UDim.new(0, 1),
        PaddingRight = UDim.new(0, 8),
    }, page)
    new("UIListLayout", {Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder}, page)
    return page
end

local function makeSection(parent, title, height, order)
    local f = new("Frame", {
        Size = UDim2.new(1, 0, 0, height or 80),
        BackgroundColor3 = C.panel,
        BorderSizePixel = 0,
        LayoutOrder = order or 0,
    }, parent)
    corner(f, 8)
    stroke(f, C.strokeSoft, 1)
    if title then
        new("TextLabel", {
            Size = UDim2.new(1, -16, 0, 14),
            Position = UDim2.fromOffset(9, 6),
            BackgroundTransparency = 1,
            Text = title,
            TextColor3 = C.dim,
            Font = FONT_BOLD,
            TextSize = 8,
            TextXAlignment = Enum.TextXAlignment.Left,
        }, f)
    end
    return f
end

local function makeButton(parent, text, size, color, textColor)
    local b = new("TextButton", {
        Size = size or UDim2.fromOffset(70, 22),
        BackgroundColor3 = color or C.panelAlt,
        Text = text,
        TextColor3 = textColor or C.text,
        Font = FONT_MED,
        TextSize = 10,
        AutoButtonColor = false,
        BorderSizePixel = 0,
    }, parent)
    corner(b, 6)
    stroke(b, C.stroke, 1)
    return b
end

-- Modern checkbox row (☐ / ☑) with animated emerald check & description
local function makeCheckboxRow(parent, title, subtitle, getFn, onToggleFn, height, order)
    local row = new("TextButton", {
        Size = UDim2.new(1, 0, 0, height or 38),
        BackgroundColor3 = C.panelAlt,
        Text = "",
        AutoButtonColor = false,
        BorderSizePixel = 0,
        LayoutOrder = order or 0,
    }, parent)
    corner(row, 7)
    local rowStroke = stroke(row, C.strokeSoft, 1)

    local box = new("Frame", {
        Size = UDim2.fromOffset(18, 18),
        Position = UDim2.new(0, 9, 0.5, -9),
        BackgroundColor3 = C.bg,
        BorderSizePixel = 0,
    }, row)
    corner(box, 5)
    local boxStroke = stroke(box, C.stroke, 1.2)

    local checkLbl = new("TextLabel", {
        Size = UDim2.fromScale(1, 1),
        BackgroundTransparency = 1,
        Text = "",
        TextColor3 = Color3.new(1, 1, 1),
        Font = FONT_BOLD,
        TextSize = 11,
    }, box)

    new("TextLabel", {
        Size = UDim2.new(1, -92, 0, 14),
        Position = UDim2.fromOffset(34, subtitle and 6 or 12),
        BackgroundTransparency = 1,
        Text = title,
        TextColor3 = C.text,
        Font = FONT_BOLD,
        TextSize = 10,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, row)

    if subtitle then
        new("TextLabel", {
            Size = UDim2.new(1, -92, 0, 12),
            Position = UDim2.fromOffset(34, 20),
            BackgroundTransparency = 1,
            Text = subtitle,
            TextColor3 = C.muted,
            Font = FONT,
            TextSize = 8,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd,
        }, row)
    end

    local statePill = new("TextLabel", {
        Size = UDim2.fromOffset(42, 16),
        Position = UDim2.new(1, -50, 0.5, -8),
        BackgroundColor3 = C.bg,
        Text = "OFF",
        TextColor3 = C.dim,
        Font = FONT_BOLD,
        TextSize = 8,
    }, row)
    corner(statePill, 8)
    local pillStroke = stroke(statePill, C.strokeSoft, 1)

    local function sync()
        local on = getFn() == true
        tween(box, 0.14, {BackgroundColor3 = on and C.green or C.bg})
        tween(boxStroke, 0.14, {Color = on and C.green or C.stroke})
        checkLbl.Text = on and "✓" or ""
        tween(rowStroke, 0.14, {Color = on and C.green or C.strokeSoft, Transparency = on and 0.35 or 0})
        statePill.Text = on and "ON" or "OFF"
        tween(statePill, 0.14, {
            BackgroundColor3 = on and Color3.fromRGB(22, 54, 43) or C.bg,
            TextColor3 = on and C.green or C.dim,
        })
        tween(pillStroke, 0.14, {Color = on and C.green or C.strokeSoft, Transparency = on and 0.4 or 0})
    end

    row.MouseEnter:Connect(function() tween(row, 0.1, {BackgroundColor3 = C.cardHover}) end)
    row.MouseLeave:Connect(function() tween(row, 0.1, {BackgroundColor3 = C.panelAlt}) end)
    row.MouseButton1Click:Connect(function()
        onToggleFn()
        if UI and UI.syncCheckboxes then UI.syncCheckboxes() end
    end)

    checkboxRegistry[#checkboxRegistry + 1] = sync
    sync()
    return row, sync
end

local function makeProgressBar(parent, labelText, accentColor, posY)
    local wrap = new("Frame", {
        Size = UDim2.new(1, -18, 0, 24),
        Position = UDim2.fromOffset(9, posY),
        BackgroundTransparency = 1,
    }, parent)

    new("TextLabel", {
        Size = UDim2.new(0.55, 0, 0, 12),
        BackgroundTransparency = 1,
        Text = labelText,
        TextColor3 = C.text,
        Font = FONT_MED,
        TextSize = 9,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, wrap)

    local countLbl = new("TextLabel", {
        Size = UDim2.new(0.45, 0, 0, 12),
        Position = UDim2.new(0.55, 0, 0, 0),
        BackgroundTransparency = 1,
        Text = "0 / 0",
        TextColor3 = C.muted,
        Font = FONT_BOLD,
        TextSize = 9,
        TextXAlignment = Enum.TextXAlignment.Right,
    }, wrap)

    local bg = new("Frame", {
        Size = UDim2.new(1, 0, 0, 6),
        Position = UDim2.fromOffset(0, 15),
        BackgroundColor3 = C.bg,
        BorderSizePixel = 0,
    }, wrap)
    corner(bg, 3)

    local fill = new("Frame", {
        Size = UDim2.new(0, 0, 1, 0),
        BackgroundColor3 = accentColor,
        BorderSizePixel = 0,
    }, bg)
    corner(fill, 3)

    return function(cur, target, giftedCount)
        local ratio = target > 0 and math.clamp(cur / target, 0, 1) or 0
        tween(fill, 0.2, {Size = UDim2.new(ratio, 0, 1, 0)})
        local tag = (giftedCount and giftedCount > 0) and string.format(" (★%d)", giftedCount) or ""
        if cur == target then
            fill.BackgroundColor3 = C.green
            countLbl.Text = string.format("%d/%d ✓%s", cur, target, tag)
            countLbl.TextColor3 = C.green
        elseif cur < target then
            fill.BackgroundColor3 = accentColor
            countLbl.Text = string.format("%d/%d%s", cur, target, tag)
            countLbl.TextColor3 = C.gold
        else
            fill.BackgroundColor3 = C.red
            countLbl.Text = string.format("%d/%d (+%d)%s", cur, target, cur - target, tag)
            countLbl.TextColor3 = C.red
        end
    end
end

UI.syncCheckboxes = function()
    for _, fn in ipairs(checkboxRegistry) do
        pcall(fn)
    end
    if UI.activeCountLbl then
        local onCount = countOnToggles()
        UI.activeCountLbl.Text = string.format("%d/3 ACTIVE", onCount)
        UI.activeCountLbl.TextColor3 = onCount > 0 and C.green or C.dim
    end
end

-- Toggle helpers
local function toggleAutoFill()
    State.autoFill = not State.autoFill
    AutoFillAndHatch.pendingPlace = nil
    AutoFillAndHatch.pendingPurchase = nil
    AutoFillAndHatch.pendingSlotPurchase = nil
    AutoFillAndHatch.slotBuyCooldownUntil = 0
    AutoFillAndHatch.failStreak = 0
    AutoFillAndHatch.pauseUntil = 0
    AutoFillAndHatch.insufficientHoneyLogged = false
    AutoFillAndHatch.status = State.autoFill and "Scanning hive..." or "Off"
    AutoFillAndHatch.mode = State.autoFill and "Starting..." or "Idle"
    setStatus(State.autoFill and "Auto Fill enabled (Slots + Eggs + Buy Slot)." or "Auto Fill disabled.",
        State.autoFill and "good" or "warn")
    requestSave()
end

local function toggleAutoBuildHive()
    State.autoBuildHive = not State.autoBuildHive
    if State.autoBuildHive then
        BuildHive.status = "Scanning hive..."
        BuildHive.failStreak = 0
        BuildHive.pauseUntil = 0
        BuildHive.pendingSlot = nil
        BuildHive.pendingTargetBee = nil
        BuildHive.slotCooldowns = {}
        StageControl.currentStage = nil
        StageControl.stageEnteredAt = 0
        StageControl.lastRetryAt = 0
        setStatus("Auto Build Hive started (8 Bubble / 17 Frosty).", "good")
    else
        BuildHive.pendingSlot = nil
        BuildHive.pendingTargetBee = nil
        BuildHive.status = "Off"
        setStatus("Auto Build Hive stopped.", "warn")
    end
    requestSave()
end

local function toggleAutoBuyRJ()
    State.autoBuyRJ = not State.autoBuyRJ
    RJAuto.failStreak = 0
    RJAuto.pauseUntil = 0
    RJAuto.lastAttemptAt = 0
    RJAuto.status = State.autoBuyRJ and "Armed (buys when RJ = 0)" or "Off"
    setStatus(State.autoBuyRJ and string.format("Royal Jelly auto-buy enabled (batch %s).", formatExact(State.selectedRJ))
        or "Royal Jelly auto-buy disabled.",
        State.autoBuyRJ and "good" or "warn")
    requestSave()
end

--=====================================================================
-- 16. PAGE BUILDERS
--=====================================================================
local Pages = {}
local NavButtons = {}

-- PAGE 1: OVERVIEW (All 3 requested checkboxes + quick stats + progress)
local function buildOverview()
    local page = makePage("Overview")

    -- Compact 3-stat strip
    local statsRow = new("Frame", {
        Size = UDim2.new(1, 0, 0, 38),
        BackgroundTransparency = 1,
        LayoutOrder = 1,
    }, page)
    new("UIGridLayout", {
        CellSize = UDim2.new(1/3, -4, 1, 0),
        CellPadding = UDim2.fromOffset(6, 0),
        SortOrder = Enum.SortOrder.LayoutOrder,
    }, statsRow)

    local function miniStat(lbl, color, order)
        local card = new("Frame", {
            BackgroundColor3 = C.panel,
            BorderSizePixel = 0,
            LayoutOrder = order,
        }, statsRow)
        corner(card, 7)
        stroke(card, C.strokeSoft, 1)
        new("Frame", {
            Size = UDim2.fromOffset(2, 18),
            Position = UDim2.fromOffset(0, 10),
            BackgroundColor3 = color,
            BorderSizePixel = 0,
        }, card)
        new("TextLabel", {
            Size = UDim2.new(1, -12, 0, 11),
            Position = UDim2.fromOffset(8, 5),
            BackgroundTransparency = 1,
            Text = lbl,
            TextColor3 = C.dim,
            Font = FONT_BOLD,
            TextSize = 7,
            TextXAlignment = Enum.TextXAlignment.Left,
        }, card)
        return new("TextLabel", {
            Size = UDim2.new(1, -12, 0, 16),
            Position = UDim2.fromOffset(8, 17),
            BackgroundTransparency = 1,
            Text = "—",
            TextColor3 = C.text,
            Font = FONT_BOLD,
            TextSize = 11,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd,
        }, card)
    end

    local honeyVal = miniStat("HONEY", C.gold, 1)
    local slotsVal = miniStat("HIVE SLOTS", C.purple, 2)
    local rjVal    = miniStat("ROYAL JELLY", C.cyan, 3)

    -- The 3 Core Features (checkbox list)
    local featSec = makeSection(page, "AUTOMATIONS", 0, 2)
    featSec.AutomaticSize = Enum.AutomaticSize.Y
    local featList = new("Frame", {
        Size = UDim2.new(1, -16, 0, 0),
        Position = UDim2.fromOffset(8, 22),
        BackgroundTransparency = 1,
        AutomaticSize = Enum.AutomaticSize.Y,
    }, featSec)
    new("UIListLayout", {Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder}, featList)
    new("UIPadding", {PaddingBottom = UDim.new(0, 8)}, featSec)

    makeCheckboxRow(
        featList,
        "Auto Fill",
        "Missing slots • Buy hive slot • Use eggs",
        function() return State.autoFill end,
        toggleAutoFill,
        36, 1
    )
    makeCheckboxRow(
        featList,
        "Auto Build Hive",
        "8 Bubble • 17 Frosty • Keep Mythic/Legend*/Gifted",
        function() return State.autoBuildHive end,
        toggleAutoBuildHive,
        36, 2
    )
    makeCheckboxRow(
        featList,
        "Royal Jelly",
        "Remote auto-buy selected batch when RJ = 0",
        function() return State.autoBuyRJ end,
        toggleAutoBuyRJ,
        36, 3
    )

    -- Live target composition bars
    local progSec = makeSection(page, "HIVE COMPOSITION PROGRESS", 78, 3)
    local setBubbleBar = makeProgressBar(progSec, "Bubble Bee (Rare)", C.blue, 22)
    local setFrostyBar = makeProgressBar(progSec, "Frosty Bee (Epic)", C.cyan, 48)

    Pages.Overview = {
        frame = page,
        update = function()
            local h = getCurrentHoney()
            honeyVal.Text = h and formatCompact(h) or "—"
            local rj = Inventory.get("RoyalJelly")
            rjVal.Text = rj and formatExact(rj) or "—"
            rjVal.TextColor3 = (rj and rj > 0) and C.text or C.red
            local unlocked = getUnlockedHiveSlots()
            local cells = scanHive()
            if cells then
                local filled = 0
                for _, cell in pairs(cells) do
                    if cell.unlocked and cell.beeType then filled = filled + 1 end
                end
                slotsVal.Text = string.format("%d / %d", filled, unlocked)
                local targetState = computeHiveAnalysis(cells)
                setBubbleBar(targetState.Bubble.current, targetState.Bubble.target, targetState.Bubble.gifted)
                setFrostyBar(targetState.Frosty.current, targetState.Frosty.target, targetState.Frosty.gifted)
            else
                slotsVal.Text = string.format("— / %d", unlocked)
            end
        end,
    }
end

-- PAGE 2: AUTO FILL
local function buildAutoFillPage()
    local page = makePage("AutoFill")

    local topSec = makeSection(page, "AUTO FILL CONTROLS", 70, 1)
    local wrap = new("Frame", {
        Size = UDim2.new(1, -16, 0, 38),
        Position = UDim2.fromOffset(8, 23),
        BackgroundTransparency = 1,
    }, topSec)
    makeCheckboxRow(
        wrap,
        "Auto Fill",
        "Auto fill missing slot • Buy hive slot • Use eggs",
        function() return State.autoFill end,
        toggleAutoFill,
        36, 1
    )

    local infoSec = makeSection(page, "SLOTS & LIVE STATUS", 68, 2)
    local slotLbl = new("TextLabel", {
        Size = UDim2.new(0.55, -10, 0, 14),
        Position = UDim2.fromOffset(9, 23),
        BackgroundTransparency = 1,
        Text = "Unlocked: — / 50",
        TextColor3 = C.text,
        Font = FONT_MED,
        TextSize = 10,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, infoSec)
    local emptyLbl = new("TextLabel", {
        Size = UDim2.new(0.45, -10, 0, 14),
        Position = UDim2.new(0.55, 0, 0, 23),
        BackgroundTransparency = 1,
        Text = "Empty: —",
        TextColor3 = C.gold,
        Font = FONT_MED,
        TextSize = 10,
        TextXAlignment = Enum.TextXAlignment.Right,
    }, infoSec)
    local modeLbl = new("TextLabel", {
        Size = UDim2.new(1, -18, 0, 12),
        Position = UDim2.fromOffset(9, 39),
        BackgroundTransparency = 1,
        Text = "Mode: Idle",
        TextColor3 = C.cyan,
        Font = FONT,
        TextSize = 9,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, infoSec)
    local statusLbl = new("TextLabel", {
        Size = UDim2.new(1, -18, 0, 12),
        Position = UDim2.fromOffset(9, 52),
        BackgroundTransparency = 1,
        Text = "Status: Off",
        TextColor3 = C.muted,
        Font = FONT,
        TextSize = 9,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
    }, infoSec)

    local eggSec = makeSection(page, "AVAILABLE EGGS", 58, 3)
    local eggGrid = new("Frame", {
        Size = UDim2.new(1, -16, 0, 26),
        Position = UDim2.fromOffset(8, 23),
        BackgroundTransparency = 1,
    }, eggSec)
    new("UIGridLayout", {
        CellSize = UDim2.new(0.25, -4, 1, 0),
        CellPadding = UDim2.fromOffset(5, 0),
    }, eggGrid)

    local function eggPill(label, color)
        local p = new("Frame", {BackgroundColor3 = C.panelAlt, BorderSizePixel = 0}, eggGrid)
        corner(p, 6)
        stroke(p, C.strokeSoft, 1)
        new("TextLabel", {
            Size = UDim2.new(1, -4, 0, 10),
            Position = UDim2.fromOffset(2, 2),
            BackgroundTransparency = 1,
            Text = label,
            TextColor3 = color,
            Font = FONT_BOLD,
            TextSize = 7,
        }, p)
        return new("TextLabel", {
            Size = UDim2.new(1, -4, 0, 12),
            Position = UDim2.fromOffset(2, 12),
            BackgroundTransparency = 1,
            Text = "0",
            TextColor3 = C.text,
            Font = FONT_BOLD,
            TextSize = 10,
        }, p)
    end
    local evEggVal  = eggPill("EVENT", C.purple)
    local silEggVal = eggPill("SILVER", C.muted)
    local gldEggVal = eggPill("GOLD", C.gold)
    local basEggVal = eggPill("BASIC", C.text)

    local noteSec = makeSection(page, "PRIORITY ORDER", 54, 4)
    new("TextLabel", {
        Size = UDim2.new(1, -18, 0, 30),
        Position = UDim2.fromOffset(9, 20),
        BackgroundTransparency = 1,
        Text = "1) RJ non-gifted Basic Bees  •  2) Buy Hive Slot (up to 50)\n3) Fill empty slots (Event > Silver > Gold > Basic; buys Basic @ 10M+)\n4) Hatch Event/Silver/Gold on eligible slots (protects Gifted/Mythic/Event/Legend*).",
        TextColor3 = C.muted,
        Font = FONT,
        TextSize = 8,
        TextWrapped = true,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Top,
    }, noteSec)

    Pages.AutoFill = {
        frame = page,
        update = function()
            local unlocked = getUnlockedHiveSlots()
            local cells = scanHive()
            local emptyCnt = cells and countEmpty(cells) or 0
            slotLbl.Text = string.format("Unlocked: %d / %d", unlocked, CONFIG.MAX_HIVE_SLOTS)
            emptyLbl.Text = string.format("Empty: %d", emptyCnt)
            emptyLbl.TextColor3 = emptyCnt > 0 and C.gold or C.green
            modeLbl.Text = "Mode: " .. tostring(AutoFillAndHatch.mode)
            statusLbl.Text = "Status: " .. tostring(AutoFillAndHatch.status)
            statusLbl.TextColor3 = State.autoFill and C.gold or C.muted
            evEggVal.Text  = formatExact(getTotalEventEggCount())
            silEggVal.Text = formatExact(Inventory.get("Silver") or 0)
            gldEggVal.Text = formatExact(Inventory.get("Gold") or 0)
            basEggVal.Text = formatExact(Inventory.get("Basic") or 0)
        end,
    }
end

-- PAGE 3: BUILD HIVE (8 Bubble | 17 Frosty + Keep Rules + Auto Jelly Settings)
local function buildBuildHivePage()
    local page = makePage("BuildHive")

    local ctrlSec = makeSection(page, "AUTO BUILD HIVE", 68, 1)
    local wrap = new("Frame", {
        Size = UDim2.new(1, -16, 0, 36),
        Position = UDim2.fromOffset(8, 23),
        BackgroundTransparency = 1,
    }, ctrlSec)
    makeCheckboxRow(
        wrap,
        "Auto Build Hive",
        "Targets: 8 Bubble Bee & 17 Frosty Bee",
        function() return State.autoBuildHive end,
        toggleAutoBuildHive,
        36, 1
    )

    local compSec = makeSection(page, "COMPOSITION & STATUS", 104, 2)
    local setBubbleBar = makeProgressBar(compSec, "Bubble Bee (Rare)", C.blue, 22)
    local setFrostyBar = makeProgressBar(compSec, "Frosty Bee (Epic)", C.cyan, 48)
    local ulLbl = new("TextLabel", {
        Size = UDim2.new(1, -18, 0, 12),
        Position = UDim2.fromOffset(9, 75),
        BackgroundTransparency = 1,
        Text = "Until Legendary: — (auto OFF)",
        TextColor3 = C.muted,
        Font = FONT,
        TextSize = 8,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, compSec)
    local bhStatusLbl = new("TextLabel", {
        Size = UDim2.new(1, -18, 0, 14),
        Position = UDim2.fromOffset(9, 87),
        BackgroundTransparency = 1,
        Text = "Status: Off",
        TextColor3 = C.muted,
        Font = FONT_MED,
        TextSize = 9,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
    }, compSec)

    -- Protection & Eligible Breakdown
    local protSec = makeSection(page, "PROTECTED & ELIGIBLE SLOTS", 68, 3)
    local protGrid = new("Frame", {
        Size = UDim2.new(1, -16, 0, 26),
        Position = UDim2.fromOffset(8, 22),
        BackgroundTransparency = 1,
    }, protSec)
    new("UIGridLayout", {
        CellSize = UDim2.new(0.25, -4, 1, 0),
        CellPadding = UDim2.fromOffset(5, 0),
    }, protGrid)
    local function chip(lbl, color)
        local p = new("Frame", {BackgroundColor3 = C.panelAlt, BorderSizePixel = 0}, protGrid)
        corner(p, 5)
        stroke(p, C.strokeSoft, 1)
        new("TextLabel", {
            Size = UDim2.new(1, -2, 0, 10),
            Position = UDim2.fromOffset(1, 2),
            BackgroundTransparency = 1,
            Text = lbl,
            TextColor3 = color,
            Font = FONT_BOLD,
            TextSize = 7,
        }, p)
        return new("TextLabel", {
            Size = UDim2.new(1, -2, 0, 12),
            Position = UDim2.fromOffset(1, 12),
            BackgroundTransparency = 1,
            Text = "0",
            TextColor3 = C.text,
            Font = FONT_BOLD,
            TextSize = 10,
        }, p)
    end
    local giftedVal = chip("GIFTED", C.gold)
    local mythicVal = chip("MYTHIC", C.purple)
    local legVal    = chip("LEGEND*", C.cyan)
    local eligVal   = chip("ELIGIBLE", C.green)

    new("TextLabel", {
        Size = UDim2.new(1, -18, 0, 14),
        Position = UDim2.fromOffset(9, 51),
        BackgroundTransparency = 1,
        Text = "Keeps Events, Mythics, Gifteds & Legendaries except Lion/Demon.",
        TextColor3 = C.dim,
        Font = FONT,
        TextSize = 8,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, protSec)

    -- Auto Jelly Settings (mirrors source BuildHive)
    local jellySec = makeSection(page, "AUTO JELLY SETTINGS (GAME)", 90, 4)
    local jellyButtons, jellyStatusLbls = {}, {}
    local visibleKeys = {"RollToMythic", "RollToGifted"}
    for i, key in ipairs(visibleKeys) do
        local row = new("Frame", {
            Size = UDim2.new(1, -18, 0, 22),
            Position = UDim2.fromOffset(9, 22 + (i - 1) * 25),
            BackgroundTransparency = 1,
        }, jellySec)
        new("TextLabel", {
            Size = UDim2.new(0, 130, 1, 0),
            BackgroundTransparency = 1,
            Text = JellySettings.labels[key],
            TextColor3 = C.text,
            Font = FONT_MED,
            TextSize = 9,
            TextXAlignment = Enum.TextXAlignment.Left,
        }, row)
        local btn = makeButton(row, "OFF", UDim2.fromOffset(56, 20), C.panelAlt)
        btn.Position = UDim2.new(1, -124, 0, 1)
        local st = new("TextLabel", {
            Size = UDim2.fromOffset(60, 20),
            Position = UDim2.new(1, -60, 0, 1),
            BackgroundTransparency = 1,
            Text = "Unknown",
            TextColor3 = C.muted,
            Font = FONT,
            TextSize = 8,
            TextXAlignment = Enum.TextXAlignment.Left,
        }, row)
        jellyButtons[key] = btn
        jellyStatusLbls[key] = st
        btn.MouseButton1Click:Connect(function()
            local _, curVal = JellySettings.getDisplay(key)
            local newVal = (curVal == true) and false or true
            local ok, msg = JellySettings.setValue(key, newVal)
            setStatus(ok and (JellySettings.labels[key] .. " -> " .. (newVal and "ON" or "OFF"))
                or (JellySettings.labels[key] .. " failed: " .. tostring(msg)),
                ok and "info" or "error")
        end)
    end
    new("TextLabel", {
        Size = UDim2.new(1, -18, 0, 14),
        Position = UDim2.fromOffset(9, 72),
        BackgroundTransparency = 1,
        Text = "Note: Keep Mythic/Gifted OFF when rolling Bubble & Frosty bees.",
        TextColor3 = C.dim,
        Font = FONT,
        TextSize = 8,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, jellySec)

    Pages.BuildHive = {
        frame = page,
        update = function()
            local cells = scanHive()
            if cells then
                local targetState, stage = computeHiveAnalysis(cells)
                setBubbleBar(targetState.Bubble.current, targetState.Bubble.target, targetState.Bubble.gifted)
                setFrostyBar(targetState.Frosty.current, targetState.Frosty.target, targetState.Frosty.gifted)
                local b = getProtectionBreakdown(cells, targetState)
                giftedVal.Text = tostring(b.gifted)
                mythicVal.Text = tostring(b.mythic)
                legVal.Text    = tostring(b.legendary + b.event)
                eligVal.Text   = tostring(b.eligible)
                eligVal.TextColor3 = b.eligible > 0 and C.green or C.red

                if State.autoBuildHive then
                    bhStatusLbl.Text = "Status: " .. tostring(BuildHive.status)
                    bhStatusLbl.TextColor3 = C.gold
                elseif stage == "complete" then
                    bhStatusLbl.Text = "Status: Build Complete (8 Bubble / 17 Frosty)"
                    bhStatusLbl.TextColor3 = C.green
                else
                    bhStatusLbl.Text = "Status: " .. tostring(BuildHive.status)
                    bhStatusLbl.TextColor3 = C.muted
                end
            end

            local disp, val, verifying = JellySettings.getDisplay("RollToLegendary")
            if verifying then
                ulLbl.Text = "Until Legendary: " .. disp .. " (verifying...)"
                ulLbl.TextColor3 = C.gold
            elseif val == false then
                ulLbl.Text = "Until Legendary: OFF (auto)"
                ulLbl.TextColor3 = C.green
            elseif val == true then
                ulLbl.Text = "Until Legendary: ON (will switch OFF when running)"
                ulLbl.TextColor3 = C.gold
            else
                ulLbl.Text = "Until Legendary: " .. disp .. " (auto OFF)"
                ulLbl.TextColor3 = C.muted
            end

            for _, key in ipairs(visibleKeys) do
                local d, v, ver = JellySettings.getDisplay(key)
                local btn = jellyButtons[key]
                local st = jellyStatusLbls[key]
                btn.Text = d
                if ver then
                    btn.BackgroundColor3 = C.panelAlt; btn.TextColor3 = C.gold
                    st.Text = "Verifying..."; st.TextColor3 = C.gold
                elseif v == true then
                    btn.BackgroundColor3 = C.gold; btn.TextColor3 = Color3.new(0, 0, 0)
                    st.Text = "ON (warn)"; st.TextColor3 = C.gold
                elseif v == false then
                    btn.BackgroundColor3 = C.panelAlt; btn.TextColor3 = C.text
                    st.Text = "Synced"; st.TextColor3 = C.muted
                else
                    btn.BackgroundColor3 = C.panelAlt; btn.TextColor3 = C.muted
                    st.Text = "Unknown"; st.TextColor3 = C.muted
                end
            end
        end,
    }
end

-- PAGE 4: ROYAL JELLY (Exact remote purchase feature from source + Auto-Buy checkbox)
local function buildRoyalJellyPage()
    local page = makePage("RoyalJelly")

    -- Remote Manual Purchase Section (matches source buildRoyalJelly)
    local buySec = makeSection(page, "ROYAL JELLY (REMOTE PURCHASE)", 114, 1)
    local curLbl = new("TextLabel", {
        Size = UDim2.new(1, -18, 0, 15),
        Position = UDim2.fromOffset(9, 22),
        BackgroundTransparency = 1,
        Text = "In inventory: Unavailable",
        TextColor3 = C.text,
        Font = FONT_MED,
        TextSize = 10,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, buySec)

    local row = new("Frame", {
        Size = UDim2.new(1, -18, 0, 24),
        Position = UDim2.fromOffset(9, 42),
        BackgroundTransparency = 1,
    }, buySec)
    new("UIListLayout", {FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 5)}, row)

    local amountBtns = {}
    for i, amt in ipairs(CONFIG.ROYAL_JELLY_AMOUNTS) do
        local b = makeButton(row, formatExact(amt), UDim2.fromOffset(58, 22), C.panelAlt)
        b.LayoutOrder = i
        amountBtns[amt] = b
        b.MouseButton1Click:Connect(function()
            State.selectedRJ = amt
            for a, bb in pairs(amountBtns) do
                bb.BackgroundColor3 = (a == amt) and C.blue or C.panelAlt
                bb.TextColor3 = (a == amt) and Color3.new(1, 1, 1) or C.text
            end
            requestSave()
        end)
    end

    local buyBtn = makeButton(buySec, "Purchase Royal Jelly", UDim2.fromOffset(154, 26), C.blue, Color3.new(1, 1, 1))
    buyBtn.Position = UDim2.fromOffset(9, 76)
    buyBtn.MouseButton1Click:Connect(function()
        if State.selectedRJ > CONFIG.MAX_AMOUNT then
            setStatus("Amount exceeds MAX_AMOUNT.", "error")
            return
        end
        local ok, msg = Network.purchase("Royal Jelly", "RoyalJelly", State.selectedRJ)
        setStatus(
            ok and string.format("RJ: requesting %s", formatExact(State.selectedRJ))
                or ("RJ failed: " .. tostring(msg)),
            ok and "info" or "error"
        )
    end)

    new("TextLabel", {
        Size = UDim2.new(1, -176, 0, 26),
        Position = UDim2.fromOffset(170, 76),
        BackgroundTransparency = 1,
        Text = "Uses Events.ItemPackageEvent\n(\"Purchase\", RoyalJelly)",
        TextColor3 = C.dim,
        Font = FONT,
        TextSize = 8,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, buySec)

    -- Checkbox toggle for automatic remote purchasing when RJ hits 0
    local autoSec = makeSection(page, "AUTO BUY ROYAL JELLY", 82, 2)
    local wrap = new("Frame", {
        Size = UDim2.new(1, -16, 0, 36),
        Position = UDim2.fromOffset(8, 22),
        BackgroundTransparency = 1,
    }, autoSec)
    makeCheckboxRow(
        wrap,
        "Royal Jelly",
        "Auto-buy selected batch remotely when RJ = 0",
        function() return State.autoBuyRJ end,
        toggleAutoBuyRJ,
        36, 1
    )
    local autoStatusLbl = new("TextLabel", {
        Size = UDim2.new(1, -18, 0, 14),
        Position = UDim2.fromOffset(9, 62),
        BackgroundTransparency = 1,
        Text = "Status: Off",
        TextColor3 = C.muted,
        Font = FONT,
        TextSize = 9,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
    }, autoSec)

    Pages.RoyalJelly = {
        frame = page,
        update = function()
            local qty = Inventory.get("RoyalJelly")
            curLbl.Text = "In inventory: " .. (qty and formatExact(qty) or "Unavailable")
            curLbl.TextColor3 = qty and C.text or C.muted
            for a, bb in pairs(amountBtns) do
                bb.BackgroundColor3 = (a == State.selectedRJ) and C.blue or C.panelAlt
                bb.TextColor3 = (a == State.selectedRJ) and Color3.new(1, 1, 1) or C.text
            end
            autoStatusLbl.Text = "Status: " .. tostring(RJAuto.status)
            autoStatusLbl.TextColor3 = State.autoBuyRJ and C.gold or C.muted
        end,
    }
end

--=====================================================================
-- 17. NAVIGATION
--=====================================================================
local NAV_ORDER = {
    {key = "Overview",   label = "Overview"},
    {key = "AutoFill",   label = "Auto Fill"},
    {key = "BuildHive",  label = "Build Hive"},
    {key = "RoyalJelly", label = "Royal Jelly"},
}

local function showPage(key)
    if not Pages[key] then return end
    State.currentPage = key
    for name, p in pairs(Pages) do
        p.frame.Visible = (name == key)
    end
    for name, b in pairs(NavButtons) do
        local active = (name == key)
        tween(b.btn, 0.12, {
            BackgroundColor3 = active and C.blue or C.panelAlt,
            TextColor3 = active and Color3.new(1, 1, 1) or C.muted,
        })
        b.bar.Visible = active
    end
    local page = Pages[key]
    if page and page.update then
        local ok, err = pcall(page.update)
        if not ok then warn("[Auto Build Hive] page update error: " .. tostring(err)) end
    end
end

for i, entry in ipairs(NAV_ORDER) do
    local btn = new("TextButton", {
        Size = UDim2.new(1, 0, 0, 26),
        BackgroundColor3 = C.panelAlt,
        Text = entry.label,
        TextColor3 = C.muted,
        Font = FONT_MED,
        TextSize = 10,
        TextXAlignment = Enum.TextXAlignment.Left,
        AutoButtonColor = false,
        BorderSizePixel = 0,
        LayoutOrder = i,
    }, navList)
    corner(btn, 6)
    new("UIPadding", {PaddingLeft = UDim.new(0, 10)}, btn)
    local activeBar = new("Frame", {
        Size = UDim2.new(0, 3, 0, 14),
        Position = UDim2.new(0, -10, 0.5, -7),
        BackgroundColor3 = C.cyan,
        BorderSizePixel = 0,
        Visible = false,
    }, btn)
    corner(activeBar, 2)

    NavButtons[entry.key] = {btn = btn, bar = activeBar}
    btn.MouseButton1Click:Connect(function()
        showPage(entry.key)
    end)
end

--=====================================================================
-- 18. WINDOW DRAGGING, MINIMIZE BUTTON & CLEANUP
--=====================================================================
toggleConsoleBtn.MouseButton1Click:Connect(function()
    setConsoleVisible(not consoleVisible)
    requestSave()
end)
hideConsoleBtn.MouseButton1Click:Connect(function()
    setConsoleVisible(false)
    requestSave()
end)

-- Drag main window (+ coupled console)
do
    local dragging, dragStart, startPos, consoleStartPos = false, nil, nil, nil
    titleBar.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            dragStart = input.Position
            startPos = root.Position
            consoleStartPos = consoleRoot.Position
        end
    end)
    titleBar.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = false
            requestSave()
        end
    end)
    State.connections[#State.connections + 1] = UserInputService.InputChanged:Connect(function(input)
        if not dragging then return end
        if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
            local delta = input.Position - dragStart
            local nx, ny = clampWindowPosition(startPos.X.Offset + delta.X, startPos.Y.Offset + delta.Y)
            local dx, dy = nx - startPos.X.Offset, ny - startPos.Y.Offset
            root.Position = UDim2.fromOffset(nx, ny)
            consoleRoot.Position = UDim2.fromOffset(consoleStartPos.X.Offset + dx, consoleStartPos.Y.Offset + dy)
        end
    end)
end

-- Drag console independently
do
    local cDragging, cDragStart, cStartPos = false, nil, nil
    consoleTitleBar.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            cDragging = true
            cDragStart = input.Position
            cStartPos = consoleRoot.Position
        end
    end)
    consoleTitleBar.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            cDragging = false
            requestSave()
        end
    end)
    State.connections[#State.connections + 1] = UserInputService.InputChanged:Connect(function(input)
        if not cDragging then return end
        if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
            local delta = input.Position - cDragStart
            local cam = Workspace.CurrentCamera
            local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
            local nx = math.clamp(cStartPos.X.Offset + delta.X, 0, math.max(0, vp.X - CONFIG.CONSOLE_SIZE.X.Offset))
            local ny = math.clamp(cStartPos.Y.Offset + delta.Y, 0, math.max(0, vp.Y - CONFIG.CONSOLE_SIZE.Y.Offset))
            consoleRoot.Position = UDim2.fromOffset(nx, ny)
        end
    end)
end

-- Minimize / Restore state (strictly keeps source 36x36 floating badge)
local isMinimized = false
local function setMinimizedState(minimized)
    isMinimized = minimized
    if isMinimized then
        root.Visible = false
        body.Visible = false
        statusBar.Visible = false
        consoleRoot.Visible = false
        tween(miniSquareBtn, 0.14, {
            BackgroundColor3 = C.blue,
            TextColor3 = Color3.new(1, 1, 1),
        })
    else
        root.Size = CONFIG.WINDOW_SIZE
        body.Visible = true
        statusBar.Visible = true
        root.Visible = true
        consoleRoot.Visible = consoleVisible
        tween(miniSquareBtn, 0.14, {
            BackgroundColor3 = C.panel,
            TextColor3 = C.cyan,
        })
    end
end

minBtn.MouseButton1Click:Connect(function()
    setMinimizedState(not isMinimized)
end)

-- Draggable floating toggle badge (click to minimize/restore, drag to move)
do
    local sqDragging, sqMoved, sqDragStart, sqStartPos = false, false, nil, nil
    miniSquareBtn.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            sqDragging = true
            sqMoved = false
            sqDragStart = input.Position
            sqStartPos = miniSquareBtn.Position
        end
    end)
    miniSquareBtn.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            sqDragging = false
            if sqMoved then
                requestSave()
            else
                setMinimizedState(not isMinimized)
            end
        end
    end)
    State.connections[#State.connections + 1] = UserInputService.InputChanged:Connect(function(input)
        if not sqDragging then return end
        if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
            local delta = input.Position - sqDragStart
            if delta.Magnitude > 4 then sqMoved = true end
            if sqMoved then
                local cam = Workspace.CurrentCamera
                local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
                local nx = math.clamp(sqStartPos.X.Offset + delta.X, 0, math.max(0, vp.X - CONFIG.MINI_BTN_SIZE))
                local ny = math.clamp(sqStartPos.Y.Offset + delta.Y, 0, math.max(0, vp.Y - CONFIG.MINI_BTN_SIZE))
                miniSquareBtn.Position = UDim2.fromOffset(nx, ny)
            end
        end
    end)
end

-- Shutdown / Cleanup
local function shutdown()
    if not State.running then return end
    State.running = false
    if _G.__AUTO_BUILD_HIVE_INSTANCE == INSTANCE_ID then _G.__AUTO_BUILD_HIVE_INSTANCE = nil end
    if _G.__AUTO_BUILD_HIVE_CLEANUP == shutdown then _G.__AUTO_BUILD_HIVE_CLEANUP = nil end
    SaveSystem.save()
    for _, c in ipairs(State.connections) do pcall(function() c:Disconnect() end) end
    State.connections = {}
    if _G.__AUTO_BUILD_HIVE_GUI then
        pcall(function() _G.__AUTO_BUILD_HIVE_GUI:Destroy() end)
        _G.__AUTO_BUILD_HIVE_GUI = nil
    end
end
_G.__AUTO_BUILD_HIVE_CLEANUP = shutdown
closeBtn.MouseButton1Click:Connect(shutdown)

-- Viewport scaling (identical logic to source)
local function applyScale()
    local cam = Workspace.CurrentCamera
    local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
    local neededW = CONFIG.WINDOW_POSITION.X.Offset + CONFIG.WINDOW_SIZE.X.Offset
    local neededH = CONFIG.WINDOW_POSITION.Y.Offset + CONFIG.WINDOW_SIZE.Y.Offset
    local s = math.max(0.6, math.min(1, math.min(vp.X / neededW, vp.Y / neededH)))
    uiScale.Scale = s
    consoleScale.Scale = s
end
applyScale()
if Workspace.CurrentCamera then
    State.connections[#State.connections + 1] =
        Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(applyScale)
end

--=====================================================================
-- 19. INITIALIZATION & BACKGROUND LOOPS
--=====================================================================
local function syncAllPages()
    for _, p in pairs(Pages) do
        if p.update then pcall(p.update) end
    end
    if UI.syncCheckboxes then pcall(UI.syncCheckboxes) end
end

local function refreshAll()
    resolvePending()
    if Cache and Cache.Get then pcall(function() Cache:Update() end) end
    JellySettings.readFromCache()
    local page = Pages[State.currentPage]
    if page and page.update then
        local ok, err = pcall(page.update)
        if not ok then warn("[Auto Build Hive] refresh error: " .. tostring(err)) end
    end
    if UI.syncCheckboxes then pcall(UI.syncCheckboxes) end
end

task.spawn(function()
    setLoadingProgress("Loading player data...", 0.25)
    if Cache then pcall(function() Cache:Update() end) end

    local builders = {
        {name = "Overview",    fn = buildOverview},
        {name = "Auto Fill",   fn = buildAutoFillPage},
        {name = "Build Hive",  fn = buildBuildHivePage},
        {name = "Royal Jelly", fn = buildRoyalJellyPage},
    }
    local builtCount = 0
    for i, b in ipairs(builders) do
        local ok, err = pcall(b.fn)
        if ok then builtCount = builtCount + 1
        else warn("[Auto Build Hive] failed building " .. b.name .. ": " .. tostring(err)) end
        setLoadingProgress("Building " .. b.name .. "...", 0.25 + (i / #builders) * 0.55)
    end

    setLoadingProgress("Restoring settings...", 0.9)
    if loadedCfg then pcall(function() SaveSystem.applyWindowPos(loadedCfg) end) end
    syncAllPages()
    setLoadingProgress("Ready!", 1.0)
    task.wait(0.18)
    loadingScreen.Visible = false
    showPage("Overview")
    uiReady = true

    if builtCount < #builders then
        setStatus("Ready (some pages failed to load).", "warn")
    elseif loadedCfg then
        setStatus("Ready. Settings loaded.", "info")
    elseif SaveSystem.isSupported() then
        setStatus("Ready. Will auto-save on change.", "info")
    else
        setStatus("Ready (persistence unavailable).", "warn")
    end

    -- Auto Build Hive loop
    task.spawn(function()
        while State.running and _G.__AUTO_BUILD_HIVE_INSTANCE == INSTANCE_ID do
            local ok, err = pcall(BuildHive.tick)
            if not ok then
                warn("[Auto Build Hive] tick error: " .. tostring(err))
                BuildHive.status = "Error: " .. tostring(err)
            end
            task.wait(CONFIG.BUILD_TICK_INTERVAL)
        end
    end)

    -- Auto Fill & Hatch loop
    task.spawn(function()
        while State.running and _G.__AUTO_BUILD_HIVE_INSTANCE == INSTANCE_ID do
            local ok, err = pcall(AutoFillAndHatch.tick)
            if not ok then
                warn("[Auto Fill] tick error: " .. tostring(err))
                AutoFillAndHatch.status = "Error: " .. tostring(err)
            end
            task.wait(CONFIG.FILL_TICK_INTERVAL)
        end
    end)

    -- Refresh & Remote Royal Jelly auto-buy loop
    while State.running and _G.__AUTO_BUILD_HIVE_INSTANCE == INSTANCE_ID do
        pcall(refreshAll)
        pcall(RJAuto.tick)
        task.wait(CONFIG.REFRESH_INTERVAL)
    end
end)
