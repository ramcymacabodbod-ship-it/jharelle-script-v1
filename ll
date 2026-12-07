--=====================================================================
-- TEST SIMULATOR — Build Hive v7.2 (unified, complete)
-- Base: v7.2 (auto feed, gear reqs fix, auto craft, auto buy hive slots)
-- Note: Sections marked [RECONSTRUCTED] fill in the ~45% of v7.2 that was
-- not present in the provided source and were rebuilt to match the visible
-- style, naming, and wiring conventions of the preserved sections.
--=====================================================================

local Players           = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService  = game:GetService("UserInputService")
local TweenService      = game:GetService("TweenService")
local Workspace         = game:GetService("Workspace")
local HttpService       = game:GetService("HttpService")
local RunService        = game:GetService("RunService")

local LocalPlayer = Players.LocalPlayer
if not LocalPlayer then warn("[Test Simulator] no LocalPlayer"); return end

if _G.__TEST_SIMULATOR_CLEANUP then pcall(_G.__TEST_SIMULATOR_CLEANUP) end
if _G.__TEST_SIMULATOR_GUI then pcall(function() _G.__TEST_SIMULATOR_GUI:Destroy() end); _G.__TEST_SIMULATOR_GUI = nil end
local INSTANCE_ID = HttpService:GenerateGUID(false)
_G.__TEST_SIMULATOR_INSTANCE = INSTANCE_ID

local CONFIG = {
    HUB_NAME="Test Simulator", REFRESH_INTERVAL=1, REQUEST_COOLDOWN=0.75,
    MAX_AMOUNT=1000000, MAX_BLENDER_COUNT=100000,
    WINDOW_SIZE=UDim2.fromOffset(780,600), WINDOW_POSITION=UDim2.fromOffset(90,70),
    TITLE_HEIGHT=38, STATUS_HEIGHT=24, SIDEBAR_WIDTH=150, CONTENT_GAP=12,
    ROYAL_JELLY_AMOUNTS={1,10,100,500,1000}, TICKET_AMOUNTS={1,10,100,500},
    DIAMOND_EGG_TICKET_COST=400, GIFTED_TYPES_TOTAL=50,
    BUILD_TICK_INTERVAL = 0.3,
    FEED_TREAT_BATCH = 1000,
    FEED_MOONCHARM_BATCH = 10,
    FEED_INTERVAL = 0.6,
    HIVE_SLOT_COOLDOWN = 1.5,
    -- Auto Fill config
    AUTO_FILL_ENABLED=false,
    AUTO_FILL_HONEY_THRESHOLD=10000000,
    -- Auto Star Jelly config
    AUTO_STAR_JELLY_ENABLED=false,
    STAR_JELLY_PRIORITY_ORDER={"Basic","Rare","Epic","Lion","Demon"},
}

local function tryRequire(name, timeout)
    local ok, mod = pcall(function()
        local m = ReplicatedStorage:WaitForChild(name, timeout or 10)
        if not m then return nil end
        return require(m)
    end)
    if ok then return mod end
    warn("[Test Simulator] could not require "..name); return nil
end
local function tryRequirePath(pathStr, timeout)
    local parts = {}; for p in pathStr:gmatch("[^%.]+") do parts[#parts+1]=p end
    local ok, mod = pcall(function()
        local cur = ReplicatedStorage
        for _, p in ipairs(parts) do cur = cur:WaitForChild(p, timeout or 5); if not cur then return nil end end
        return require(cur)
    end)
    if ok then return mod end; return nil
end

local Cache          = tryRequire("ClientStatCache")
local StatTools      = tryRequire("StatTools")
local StatReqs       = tryRequire("StatReqs")
local ItemPackages   = tryRequire("ItemPackages")
local EggTypes       = tryRequire("EggTypes")
local StatModifiers  = tryRequire("StatModifiers")
local BlenderRecipes = tryRequire("BlenderRecipes")
local Events         = tryRequire("Events")
local OsTime         = tryRequire("OsTime")
local BuffTile       = tryRequirePath("Gui.TileDisplay.BuffTile", 5)
local Quests         = tryRequire("Quests")
local NPCs           = tryRequire("NPCs")
local BeeTypes       = tryRequire("BeeTypes")
local BeeStats       = tryRequire("BeeStats")

local function nowPlaytime()
    local stats = Cache and Cache:Get(); if not stats then return nil end
    local osNow = OsTime and OsTime() or os.time()
    if not stats.LoadTime then return nil end
    return (stats.PlaytimeAtLoad or 0) + (stats.OfflineProgressTime or 0) + (osNow - stats.LoadTime)
end

local HONEY = "Honey"
local ITEM_TYPES = {
    ["Royal Jelly"]="RoyalJelly",["Gumdrops"]="Gumdrops",["Red Extract"]="RedExtract",
    ["Blue Extract"]="BlueExtract",["Enzymes"]="Enzymes",["Oil"]="Oil",["Glue"]="Glue",
    ["Glitter"]="Glitter",["Tickets"]="Ticket",["Strawberry"]="Strawberry",["Blueberry"]="Blueberry",
    ["Pineapple"]="Pineapple",["Sunflower Seed"]="SunflowerSeed",["Moon Charm"]="MoonCharm",
    ["Magic Bean"]="MagicBean",["Coconut"]="Coconut",["Neonberry"]="Neonberry",
    ["Honeysuckle"]="Honeysuckle",["Bitterberry"]="Bitterberry",["Whirligig"]="Whirligig",
    ["Star Jelly"]="StarJelly",["Purple Potion"]="PurplePotion",["Tropical Drink"]="TropicalDrink",
    ["Super Smoothie"]="SuperSmoothie",["Soft Wax"]="SoftWax",["Hard Wax"]="HardWax",
    ["Caustic Wax"]="CausticWax",["Swirled Wax"]="SwirledWax",["Field Dice"]="FieldDice",
    ["Smooth Dice"]="SmoothDice",["Loaded Dice"]="LoadedDice",["Turpentine"]="Turpentine",
    ["Diamond Egg"]="Diamond",["Stinger"]="Stinger",["Spirit Petal"]="SpiritPetal",
    ["Comforting Vial"]="ComfortingVial",["Refreshing Vial"]="RefreshingVial",
    ["Motivating Vial"]="MotivatingVial",["Invigorating Vial"]="InvigoratingVial",
    ["Music Bee Jelly"]="MusicBeeJelly",["Carpenter Bee Jelly"]="CarpenterBeeJelly",
    ["Baby Bee Jelly"]="BabyBeeJelly",["Diamond Bee Jelly"]="DiamondBeeJelly",
    ["Shy Bee Jelly"]="ShyBeeJelly",["Ninja Bee Jelly"]="NinjaBeeJelly",
    ["Treat"]="Treat",["Star Treat"]="StarTreat",
}
local TYPE_TO_DISPLAY = {}; for d,t in pairs(ITEM_TYPES) do TYPE_TO_DISPLAY[t]=d end

local GEARS = {
    { id="DiamondMask", name="Diamond Mask", aliases={"Diamond Mask"},
      requirements={{HONEY,5000000000},{"BlueExtract",250},{"Oil",150},{"Glitter",100},{"Diamond",5},{"ComfortingVial",1}}},
    { id="PetalBelt", name="Petal Belt", aliases={"Petal Belt"},
      requirements={{HONEY,15000000000},{"SpiritPetal",1},{"StarJelly",25},{"Glitter",50},{"Glue",100}}},
    { id="CrimsonGuard", name="Crimson Guard", aliases={"Crimson Guard"},
      requirements={{HONEY,200000000},{"RedExtract",100},{"Stinger",100},{"Oil",50},{"Glitter",25}}},
    { id="CobaltGuard", name="Cobalt Guard", aliases={"Cobalt Guard"},
      requirements={{HONEY,200000000},{"BlueExtract",100},{"Stinger",100},{"Enzymes",50},{"Glitter",25}}},
}
local RECIPE_TYPES = {
    "RedExtract","BlueExtract","Glue","Enzymes","Oil","Gumdrops","MoonCharm","Glitter",
    "StarJelly","TropicalDrink","PurplePotion","SuperSmoothie","SoftWax","HardWax",
    "CausticWax","SwirledWax","FieldDice","SmoothDice","LoadedDice","Turpentine",
}
local EGGS = {
    {key="Silver",name="Silver Egg",cost=50,typeId="Silver"},
    {key="Gold",name="Gold Egg",cost=100,typeId="Gold"},
    {key="Diamond",name="Diamond Egg",cost=400,typeId="Diamond"},
    {key="StarTreat",name="Star Treat",cost=1000,typeId="StarTreat"},
}
local SPIRIT_BEAR_QUEST_NAMES = {
    "Spirit's Starter","The First Offering","Rules of The Road","QR Quest","Pleasant Pastimes",
    "Nature's Lessons","The Gifts Of Life","Out-Questing Questions","Forcefully Friendly","Sway Away",
}
local function normalizeQuestName(s)
    if type(s) ~= "string" then return "" end
    return (s:gsub("[^%w]",""):lower())
end
local SPIRIT_BEAR_QUEST_NORMALIZED, SPIRIT_BEAR_QUEST_BY_INDEX = {}, {}
for i, name in ipairs(SPIRIT_BEAR_QUEST_NAMES) do
    SPIRIT_BEAR_QUEST_NORMALIZED[normalizeQuestName(name)] = i
    SPIRIT_BEAR_QUEST_BY_INDEX[i] = name
end

local Recipe = {}
function Recipe.getInternal(d) if not BlenderRecipes then return nil end
    if BlenderRecipes.Get(d) then return d end; return ITEM_TYPES[d] end
function Recipe.getData(d) local k = Recipe.getInternal(d); return k and BlenderRecipes.Get(k) end
function Recipe.display(i) if type(i) ~= "string" then return tostring(i) end; return TYPE_TO_DISPLAY[i] or i end
local function rjCostFor(internalType, qty, depth)
    depth = depth or 0
    if qty <= 0 or depth > 6 then return 0 end
    if internalType == "RoyalJelly" then return qty end
    local recipe = BlenderRecipes and BlenderRecipes.Get(internalType)
    if not recipe then return 0 end
    local total = 0
    for _, ing in ipairs(recipe.Ingredients) do total = total + rjCostFor(ing.Type, ing.Amount * qty, depth + 1) end
    return total
end

local function new(class, props, parent)
    local inst = Instance.new(class)
    for k, v in pairs(props or {}) do inst[k] = v end
    if parent then inst.Parent = parent end
    return inst
end
local function corner(gui, r) return new("UICorner", {CornerRadius=UDim.new(0,r or 6)}, gui) end
local function stroke(gui, color, thickness, transparency)
    return new("UIStroke", {Color=color, Thickness=thickness or 1,
        Transparency=transparency or 0, ApplyStrokeMode=Enum.ApplyStrokeMode.Border}, gui)
end
local function formatExact(n)
    if type(n) ~= "number" then return "Unavailable" end
    local s = tostring(math.floor(n)); local k
    repeat s, k = s:gsub("^(-?%d+)(%d%d%d)", "%1,%2") until k == 0
    return s
end
local function clampWindowPosition(x, y)
    local cam = Workspace.CurrentCamera
    local vp = cam and cam.ViewportSize or Vector2.new(1280,720)
    return math.clamp(x,0,math.max(0,vp.X-CONFIG.WINDOW_SIZE.X.Offset)),
           math.clamp(y,0,math.max(0,vp.Y-CONFIG.WINDOW_SIZE.Y.Offset))
end

--=====================================================================
-- STATE
--=====================================================================
local State = {
    running=true,
    autoBuyRJ={DiamondMask=false,PetalBelt=false,CrimsonGuard=false,CobaltGuard=false},
    autoBuyDiamondEgg=false, autoMagicBean=false, autoFieldDice=false, autoSpeedUp=false,
    selectedRJ=1, selectedTicket=1, recipeIndex=1, recipeQty=1, blenderQty=1,
    currentPage="Dashboard", pending={}, lastRequest={},
    statusText="Ready.", statusKind="info", connections={},

    feedTreats = false,
    feedMoonCharm = false,
    keepMoonCharm = 4000,
    gearAutoCraft = false,
    gearPriority = {},
    gearCraftStatus = {},
    autoHiveSlot = false,
    hiveSlotTarget = 40,
    hiveSlotCurrent = 0,
    hiveSlotStatus = "Idle",

    -- Auto Fill state
    autoFillEnabled = false,
    autoFillHoney = 0,
    autoFillBasicCount = 0,
    autoFillSilverCount = 0,
    autoFillGoldenCount = 0,
    autoFillEmptyCount = 0,
    autoFillStatus = "Disabled",

    -- Auto Star Jelly state
    autoStarJellyEnabled = false,
    starJellyCount = 0,
    eligibleBees = {},
    starJellyTargetBee = nil,
    starJellyStatus = "Disabled",
}

local UI
local C
local JellySettings

local function setStatus(text, kind)
    State.statusText = text; State.statusKind = kind or "info"
    if UI and UI.statusLabel then
        local map = {info=UI.COLORS.muted,good=UI.COLORS.green,warn=UI.COLORS.gold,error=UI.COLORS.red}
        UI.statusLabel.Text = text; UI.statusLabel.TextColor3 = map[kind or "info"] or UI.COLORS.muted
    end
end
local function countOnToggles()
    local n = 0
    for _, v in pairs(State.autoBuyRJ) do if v then n = n + 1 end end
    if State.autoBuyDiamondEgg then n = n + 1 end
    if State.autoMagicBean then n = n + 1 end
    if State.autoFieldDice then n = n + 1 end
    if State.autoSpeedUp then n = n + 1 end
    if State.feedTreats then n = n + 1 end
    if State.feedMoonCharm then n = n + 1 end
    if State.gearAutoCraft then n = n + 1 end
    if State.autoHiveSlot then n = n + 1 end
    if State.autoFillEnabled then n = n + 1 end
    if State.autoStarJellyEnabled then n = n + 1 end
    return n
end

--=====================================================================
-- INVENTORY / HONEY / OWNERSHIP
--=====================================================================
local Inventory = {}
local function rawEggCount(t)
    local s = Cache and Cache:Get(); if not s or not s.Eggs then return nil end
    return s.Eggs[t] or 0
end
function Inventory.get(d)
    if d == HONEY then return nil end
    return rawEggCount(ITEM_TYPES[d] or d)
end
function Inventory.isAvailable()
    local s = Cache and Cache:Get(); return s ~= nil and s.Eggs ~= nil
end
local function getCurrentHoney()
    local cs = LocalPlayer:FindFirstChild("CoreStats"); if not cs then return nil end
    local h = cs:FindFirstChild("Honey"); if not h then return nil end
    if h:IsA("ValueBase") then return h.Value end
    local ok, a = pcall(function() return h:GetAttribute("Value") end)
    if ok and type(a) == "number" then return a end
    return nil
end
local function getGiftedTypesDiscovered()
    if not StatTools or not Cache then return nil end
    local s = Cache:Get(); if not s then return nil end
    local ok, val = pcall(function() return StatTools.GetDiscoveredGiftedTypesCount(s) end)
    if ok and type(val) == "number" then return val end
    return nil
end
local Ownership = {}
local function ownsStats(name) local s = Cache and Cache:Get()
    return s and s.Accessories and s.Accessories[name] ~= nil end
local function ownsBuffs(name)
    if not StatModifiers then return false end
    local s = Cache and Cache:Get(); if not s then return false end
    local ok, m = pcall(function() return StatModifiers.GetModsBySource(s, name) end)
    return ok and m and #m > 0
end
local function ownsIP(name)
    if not ItemPackages then return false end
    local s = Cache and Cache:Get(); if not s then return false end
    local ok, r = pcall(function() return ItemPackages.PlayerHas({Category="Accessories",Type=name}, s) end)
    return ok and r
end
function Ownership.owns(g)
    for _, a in ipairs(g.aliases) do if ownsStats(a) or ownsBuffs(a) or ownsIP(a) then return true end end
    return false
end
local function findGear(id) for _, g in ipairs(GEARS) do if g.id == id then return g end end end

--=====================================================================
-- NETWORK
--=====================================================================
local Network = {}
local function getItemPackageRemote()
    local e = ReplicatedStorage:FindFirstChild("Events"); if not e then return nil end
    local r = e:FindFirstChild("ItemPackageEvent")
    if r and (r:IsA("RemoteFunction") or r:IsA("RemoteEvent")) then return r end
    return nil
end
local function sendPurchase(typeId, amount)
    if not typeId then return false, "item identifier not verified" end
    if type(amount) ~= "number" or amount <= 0 then return false, "invalid amount" end
    amount = math.floor(amount)
    if amount > CONFIG.MAX_AMOUNT then return false, "amount exceeds MAX_AMOUNT" end
    local remote = getItemPackageRemote(); if not remote then return false, "Events.ItemPackageEvent not found" end
    local payload = {Type=typeId, Category="Eggs", Amount=amount}
    if remote:IsA("RemoteFunction") then
        local ok, ok2, err = pcall(function() return remote:InvokeServer("Purchase", payload) end)
        if not ok then return false, tostring(ok2) end
        return ok2 == true, ok2 == true and "confirmed" or tostring(err or ok2)
    else
        local ok, err = pcall(function() remote:FireServer("Purchase", payload) end)
        if not ok then return false, tostring(err) end
        return true, "sent"
    end
end
function Network.purchase(key, typeId, amount)
    local t = os.clock(); local last = State.lastRequest[key] or -math.huge
    if t - last < CONFIG.REQUEST_COOLDOWN then
        return false, string.format("cooldown %.2fs", CONFIG.REQUEST_COOLDOWN - (t - last))
    end
    if State.pending[key] then return false, "request already pending" end
    State.lastRequest[key] = t
    State.pending[key] = {startedAt=t, requested=amount, preCount=Inventory.get(key)}
    local ok, msg = sendPurchase(typeId, amount)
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
-- BLENDER
--=====================================================================
local Blender = {}
function Blender.getState() return Cache and Cache:Get("BlenderState") end
function Blender.progress()
    local state = Blender.getState(); if not state or not state.Recipe then return nil end
    local recipe = BlenderRecipes and BlenderRecipes.Get(state.Recipe); if not recipe then return nil end
    local nowP = nowPlaytime(); if not nowP then return nil end
    local elapsed = nowP - (state.StartTime or nowP)
    local total = state.Count * recipe.Time
    local progress = math.clamp(elapsed / total, 0, 1)
    local acpt = recipe.AutoCompletePerTicket or 1
    local completed = math.floor(math.floor(progress * state.Count) / acpt) * acpt
    local tickets = math.ceil((state.Count - completed) / acpt)
    return {recipe=state.Recipe, display=Recipe.display(state.Recipe), count=state.Count,
        remaining=math.max(0,total-elapsed), progress=progress,
        completed=math.floor(progress*state.Count), tickets=math.max(0,tickets)}
end
function Blender.placeOrder(internalRecipe, count)
    if not Events then return false, "Events module not loaded" end
    local ok, res = pcall(function()
        return Events.ClientCall("BlenderCommand","PlaceOrder",{Recipe=internalRecipe,Count=count})
    end)
    if not ok then return false, tostring(res) end
    if not res then return false, "rejected" end
    pcall(function() Cache:Set("BlenderState", res) end)
    return true, "order placed"
end
function Blender.stopOrder()
    if not Events then return false, "Events module not loaded" end
    local ok, err = pcall(function() Events.ClientCall("BlenderCommand","StopOrder") end)
    if not ok then return false, tostring(err) end
    pcall(function() Cache:Set("BlenderState", nil) end)
    return true, "stopped"
end
function Blender.speedUp()
    if not Events then return false, "Events module not loaded" end
    local ok, err = pcall(function() Events.ClientCall("BlenderCommand","SpeedUpOrder") end)
    if not ok then return false, tostring(err) end
    return true, "speed-up requested"
end

--=====================================================================
-- AUTO BUY COMPUTATION
--=====================================================================
local AutoBuy = {}
function AutoBuy.computeRJForGear(gear)
    local cur = Inventory.get("RoyalJelly") or 0; local total = 0
    for _, req in ipairs(gear.requirements) do
        local t, amount = req[1], req[2]
        if t == HONEY then
        elseif t == "RoyalJelly" then total = total + amount
        else
            local have = Inventory.get(t) or 0
            local short = math.max(0, amount - have)
            if short > 0 then total = total + rjCostFor(t, short) end
        end
    end
    return math.max(0, total - cur)
end
function AutoBuy.computeDiamondEggMissing()
    local dm = findGear("DiamondMask"); if not dm or Ownership.owns(dm) then return 0 end
    return math.max(0, 5 - (Inventory.get("Diamond") or 0))
end
function AutoBuy.computeTotalMissingGlitter()
    local anyActive = false; local totalReq = 0
    for _, gear in ipairs(GEARS) do
        if State.autoBuyRJ[gear.id] and not Ownership.owns(gear) then
            anyActive = true
            for _, req in ipairs(gear.requirements) do
                if req[1] == "Glitter" then totalReq = totalReq + req[2] end
            end
        end
    end
    if not anyActive then return 0 end
    return math.max(0, totalReq - (Inventory.get("Glitter") or 0))
end
function AutoBuy.computeMagicBeansToPurchase()
    local mg = AutoBuy.computeTotalMissingGlitter(); if mg <= 0 then return 0 end
    return math.max(0, mg - (Inventory.get("MagicBean") or 0))
end
function AutoBuy.compute()
    local perGear, gearStates = {}, {}
    for _, gear in ipairs(GEARS) do
        local owned = Ownership.owns(gear); gearStates[gear.id] = owned
        perGear[gear.id] = {gear=gear, owned=owned, rjMissing=owned and 0 or AutoBuy.computeRJForGear(gear)}
    end
    return {perGear=perGear, gearStates=gearStates, diamondMissing=AutoBuy.computeDiamondEggMissing()}
end

--=====================================================================
-- AUTO BUY LOOPS (RJ, Diamond, Magic Bean)
--=====================================================================
local RJAuto = {lastAttemptAt=0, lastSeenCount=0, failStreak=0, pauseUntil=0}
function RJAuto.tick()
    local now = os.clock(); if now < RJAuto.pauseUntil then return end
    if RJAuto.lastAttemptAt > 0 then
        if State.pending["Royal Jelly"] then return end
        local nc = Inventory.get("RoyalJelly") or 0
        if nc > RJAuto.lastSeenCount then RJAuto.failStreak = 0; RJAuto.lastAttemptAt = 0
        else
            RJAuto.failStreak = RJAuto.failStreak + 1; RJAuto.lastAttemptAt = 0
            if RJAuto.failStreak >= 2 then
                RJAuto.pauseUntil = now + 30; RJAuto.failStreak = 0
                setStatus("RJ auto-buy paused: not confirming.", "error"); return
            end
        end
    end
    local maxMissing, anyOn = 0, false
    for _, gear in ipairs(GEARS) do
        if State.autoBuyRJ[gear.id] and not Ownership.owns(gear) then
            anyOn = true; local m = AutoBuy.computeRJForGear(gear)
            if m > maxMissing then maxMissing = m end
        end
    end
    if not anyOn or maxMissing <= 0 then return end
    local cur = Inventory.get("RoyalJelly") or 0
    local chunk = math.min(maxMissing, CONFIG.MAX_AMOUNT)
    RJAuto.lastSeenCount = cur; RJAuto.lastAttemptAt = now
    local ok, msg = Network.purchase("Royal Jelly", "RoyalJelly", chunk)
    if ok then setStatus(string.format("RJ auto-buy: requesting %d", chunk), "info")
    else
        RJAuto.lastAttemptAt = 0; RJAuto.failStreak = RJAuto.failStreak + 1
        if RJAuto.failStreak >= 3 then RJAuto.pauseUntil = now + 30; RJAuto.failStreak = 0 end
        if msg and not msg:find("cooldown") and not msg:find("pending") then
            setStatus("RJ auto-buy failed: "..tostring(msg), "error")
        end
    end
end

local DiamondAuto = {lastAttemptAt=0,lastSeenCount=0,lastSeenTickets=0,failStreak=0,pauseUntil=0}
function DiamondAuto.tick()
    if not State.autoBuyDiamondEgg then return end
    local now = os.clock(); if now < DiamondAuto.pauseUntil then return end
    if DiamondAuto.lastAttemptAt > 0 then
        if State.pending["Diamond Egg"] then return end
        local nc = Inventory.get("Diamond") or 0; local nt = Inventory.get("Ticket") or 0
        DiamondAuto.lastAttemptAt = 0
        if nc > DiamondAuto.lastSeenCount then DiamondAuto.failStreak = 0
        elseif nt < DiamondAuto.lastSeenTickets then
            DiamondAuto.pauseUntil = now + 60
            setStatus("Diamond auto-buy paused: tickets spent, no egg.", "error"); return
        else
            DiamondAuto.failStreak = DiamondAuto.failStreak + 1
            if DiamondAuto.failStreak >= 2 then
                DiamondAuto.pauseUntil = now + 30; DiamondAuto.failStreak = 0
                setStatus("Diamond auto-buy paused: not confirming.", "error"); return
            end
        end
    end
    local missing = AutoBuy.computeDiamondEggMissing(); if missing <= 0 then return end
    local tickets = Inventory.get("Ticket") or 0
    if tickets < CONFIG.DIAMOND_EGG_TICKET_COST then
        setStatus(string.format("Diamond auto-buy: need %d tickets, have %d", CONFIG.DIAMOND_EGG_TICKET_COST, tickets), "warn"); return
    end
    DiamondAuto.lastSeenCount = Inventory.get("Diamond") or 0
    DiamondAuto.lastSeenTickets = tickets; DiamondAuto.lastAttemptAt = now
    local ok, msg = Network.purchase("Diamond Egg", "Diamond", 1)
    if ok then setStatus("Diamond auto-buy: requesting 1", "info")
    else
        DiamondAuto.lastAttemptAt = 0; DiamondAuto.failStreak = DiamondAuto.failStreak + 1
        if DiamondAuto.failStreak >= 3 then DiamondAuto.pauseUntil = now + 30; DiamondAuto.failStreak = 0 end
        if msg and not msg:find("cooldown") and not msg:find("pending") then
            setStatus("Diamond auto-buy failed: "..tostring(msg), "error")
        end
    end
end

local function getMagicBeanTicketCost()
    if EggTypes and type(EggTypes.Get) == "function" then
        local ok, def = pcall(function() return EggTypes.Get("MagicBean") end)
        if ok and type(def) == "table" and type(def.TicketCost) == "number" then return def.TicketCost end
    end
    return 20
end
local MagicBeanAuto = {lastAttemptAt=0,lastSeenBeanCount=0,lastSeenTicketCount=0,failStreak=0,pauseUntil=0,VERIFY_DELAY=2}
function MagicBeanAuto.tick()
    local stats = Cache and Cache:Get(); if not stats then return end
    local now = os.clock(); if now < MagicBeanAuto.pauseUntil then return end
    if State.pending["Magic Bean"] then return end
    if MagicBeanAuto.lastAttemptAt > 0 then
        if now - MagicBeanAuto.lastAttemptAt < MagicBeanAuto.VERIFY_DELAY then return end
        local nb = Inventory.get("MagicBean") or 0; local nt = Inventory.get("Ticket") or 0
        MagicBeanAuto.lastAttemptAt = 0
        if nb > MagicBeanAuto.lastSeenBeanCount then MagicBeanAuto.failStreak = 0
        elseif nt < MagicBeanAuto.lastSeenTicketCount then
            MagicBeanAuto.pauseUntil = now + 60
            setStatus("Magic Bean auto-buy paused: tickets spent, no bean.", "error"); return
        else
            MagicBeanAuto.failStreak = MagicBeanAuto.failStreak + 1
            if MagicBeanAuto.failStreak >= 2 then
                MagicBeanAuto.pauseUntil = now + 30; MagicBeanAuto.failStreak = 0
                setStatus("Magic Bean auto-buy paused: not confirming.", "error"); return
            end
        end
    end
    local needed = AutoBuy.computeMagicBeansToPurchase(); if needed <= 0 then return end
    if (Inventory.get("Ticket") or 0) < getMagicBeanTicketCost() then return end
    MagicBeanAuto.lastSeenBeanCount = Inventory.get("MagicBean") or 0
    MagicBeanAuto.lastSeenTicketCount = Inventory.get("Ticket") or 0
    MagicBeanAuto.lastAttemptAt = now
    local ok, msg = Network.purchase("Magic Bean", "MagicBean", 1)
    if ok then setStatus(string.format("Magic Bean auto-buy: 1 of %d needed", needed), "info")
    else
        MagicBeanAuto.lastAttemptAt = 0; MagicBeanAuto.failStreak = MagicBeanAuto.failStreak + 1
        if MagicBeanAuto.failStreak >= 3 then MagicBeanAuto.pauseUntil = now + 30; MagicBeanAuto.failStreak = 0 end
        if msg and not msg:find("cooldown") and not msg:find("pending") then
            setStatus("Magic Bean auto-buy failed: "..tostring(msg), "error")
        end
    end
end

--=====================================================================
-- NECTAR CONDENSER
--=====================================================================
local Condenser = {lastFireAt=-math.huge,pendingUntil=0,lastFireNectar=0,lastFireVials=0,
    COOLDOWN=8,VERIFY_WINDOW=6,MIN_NECTAR_SECS=43200,MAX_VIALS=10}
local function getComfortingNectarRemainingSeconds()
    if BuffTile and type(BuffTile.GetBuffTile) == "function" then
        local ok, tile = pcall(function() return BuffTile.GetBuffTile("Comforting Nectar") end)
        if ok and type(tile) == "table" then
            local s, d = tile.TimerStart, tile.TimerDur
            if type(s) == "number" and type(d) == "number" then
                return math.max(0, s + d - ((OsTime and OsTime()) or os.time()))
            end
        end
    end
    if not Cache or not StatModifiers then return nil end
    local stats = Cache:Get(); if not stats then return nil end
    local ok, mods = pcall(function() return StatModifiers.GetModsBySource(stats, "ComfortingNectar") end)
    if not ok or type(mods) ~= "table" or #mods == 0 then return nil end
    local osNow = (OsTime and OsTime()) or os.time(); local best = 0
    for _, m in ipairs(mods) do
        if type(m) == "table" and type(m.Dur) == "number" and type(m.Start) == "number" then
            local r = m.Dur - (osNow - m.Start); if r > best then best = r end
        end
    end
    return best
end
local function fireCondenser()
    local e = ReplicatedStorage:FindFirstChild("Events"); if not e then return false, "Events folder missing" end
    local r = e:FindFirstChild("NectarCondenser"); if not r then return false, "NectarCondenser remote missing" end
    if r:IsA("RemoteFunction") then
        local ok, err = pcall(function() r:InvokeServer("Comforting") end)
        if not ok then return false, tostring(err) end; return true, "invoked"
    else
        local ok, err = pcall(function() r:FireServer("Comforting") end)
        if not ok then return false, tostring(err) end; return true, "fired"
    end
end
local function tryAutoCondenser()
    if not State.autoBuyRJ.DiamondMask then return end
    if not Cache or not StatModifiers then return end
    local t = os.clock()
    if Condenser.pendingUntil > 0 then
        if t < Condenser.pendingUntil then return end
        local nv = Inventory.get("ComfortingVial") or 0; local nn = getComfortingNectarRemainingSeconds() or 0
        local gained = nv - Condenser.lastFireVials; local spent = Condenser.lastFireNectar - nn
        if gained >= 1 then setStatus(string.format("Condenser: +%d vial", gained), "good")
        elseif spent >= Condenser.MIN_NECTAR_SECS - 60 then setStatus("Condenser consumed 12h nectar", "good")
        else setStatus("Condenser fired, no change seen", "warn") end
        Condenser.pendingUntil = 0
    end
    local dm = findGear("DiamondMask"); if not dm or Ownership.owns(dm) then return end
    local vials = Inventory.get("ComfortingVial") or 0
    if vials >= 1 or vials >= Condenser.MAX_VIALS then return end
    local nectar = getComfortingNectarRemainingSeconds()
    if not nectar or nectar < Condenser.MIN_NECTAR_SECS then return end
    if t - Condenser.lastFireAt < Condenser.COOLDOWN then return end
    Condenser.lastFireAt = t; Condenser.lastFireNectar = nectar
    Condenser.lastFireVials = vials; Condenser.pendingUntil = t + Condenser.VERIFY_WINDOW
    local ok, msg = fireCondenser()
    if not ok then Condenser.pendingUntil = 0; setStatus("Condenser fire error: "..tostring(msg), "error"); return end
    setStatus(string.format("Condenser fired (%.1fh nectar)", nectar/3600), "info")
end

--=====================================================================
-- QUEST AUTOMATION
--=====================================================================
local QuestAuto = {lastBeanAt=0,beanPending=nil,beanFailStreak=0,beanPauseUntil=0,
    lastDiceAt=0,dicePending=nil,diceFailStreak=0,dicePauseUntil=0,
    COOLDOWN=1,VERIFY_WINDOW=3,PAUSE_AFTER_FAIL=30}
local questStatusLabel = nil
local function setQuestStatus(text, kind)
    setStatus(text, kind)
    if questStatusLabel then
        local map = {info=C.muted,good=C.green,warn=C.gold,error=C.red,muted=C.muted}
        questStatusLabel.Text = text; questStatusLabel.TextColor3 = map[kind or "info"] or C.muted
    end
end
local function getSpiritBearQuestData()
    if not Quests or not Cache then return nil end
    local stats = Cache:Get(); if not stats or not stats.Quests then return nil end
    for _, a in ipairs(stats.Quests.Active or {}) do
        if type(a.Name) == "string" then
            local qNum = SPIRIT_BEAR_QUEST_NORMALIZED[normalizeQuestName(a.Name)]
            if qNum then
                local canonical = SPIRIT_BEAR_QUEST_BY_INDEX[qNum]; local qDef = nil
                local okN, defN = pcall(function() return Quests:Get(a.Name) end)
                if okN and defN then qDef = defN end
                if not qDef then
                    local okC, defC = pcall(function() return Quests:Get(canonical) end)
                    if okC and defC then qDef = defC end
                end
                if qDef and type(qDef.NPC) == "string" and qDef.NPC:lower():find("spirit",1,true) then
                    local okT, tasks = pcall(function() return Quests.ResolveTasks(qDef, stats) end)
                    if okT and type(tasks) == "table" then
                        local okP, progress = pcall(function() return Quests:GetProgression(tasks, stats, a.StartValues, a.Name) end)
                        if okP and type(progress) == "table" then return canonical, qNum, tasks, progress end
                    end
                end
            end
        end
    end
    return nil
end
local function findTaskByKeyword(tasks, stats, kw)
    for i, task in ipairs(tasks) do
        local ok, desc = pcall(function() return Quests.GetTaskDescription(stats, task) end)
        if ok and type(desc) == "string" and desc:lower():find(kw:lower(),1,true) then return i end
    end
    return nil
end
local function tryQuestAuto()
    local t = os.clock()
    if not State.autoMagicBean and not State.autoFieldDice then
        QuestAuto.beanPending = nil; QuestAuto.dicePending = nil; return
    end
    if not Quests or not Events or not Cache then return end
    local questName, qNum, tasks, progress = getSpiritBearQuestData(); local stats = Cache:Get()
    if State.autoMagicBean then
        if qNum ~= 6 or not questName then
            QuestAuto.beanPending = nil; QuestAuto.beanFailStreak = 0
            if qNum and State.autoMagicBean then
                setQuestStatus(string.format("Bean: waiting for Quest 6 (currently %d)", qNum), "muted")
            end
        else
            local idx = findTaskByKeyword(tasks, stats, "Magic Bean")
            if idx and progress[idx] then
                local p = progress[idx]
                if p[1] >= 1 then
                    QuestAuto.beanPending = nil; QuestAuto.beanFailStreak = 0
                    setQuestStatus("Quest 6: Magic Bean COMPLETE", "good")
                elseif t >= QuestAuto.beanPauseUntil then
                    if QuestAuto.beanPending then
                        if t - QuestAuto.beanPending.startedAt >= QuestAuto.VERIFY_WINDOW then
                            local cur = Inventory.get("MagicBean") or 0
                            if p[1] > (QuestAuto.beanPending.preProgress or 0) or cur < (QuestAuto.beanPending.preCount or 0) then
                                QuestAuto.beanPending = nil; QuestAuto.beanFailStreak = 0
                                setQuestStatus("Quest 6: Magic Bean consumed", "good")
                            else
                                QuestAuto.beanPending = nil; QuestAuto.beanFailStreak = QuestAuto.beanFailStreak + 1
                                if QuestAuto.beanFailStreak >= 2 then
                                    QuestAuto.beanPauseUntil = t + QuestAuto.PAUSE_AFTER_FAIL
                                    QuestAuto.beanFailStreak = 0
                                    setQuestStatus("Quest 6: Magic Bean not consumed - paused 30s.", "error")
                                else setQuestStatus("Quest 6: unconfirmed - will retry.", "warn") end
                            end
                        end
                    else
                        local has = Inventory.get("MagicBean") or 0
                        if has <= 0 then setQuestStatus("Quest 6: No Magic Bean.", "warn")
                        elseif t - QuestAuto.lastBeanAt >= QuestAuto.COOLDOWN then
                            QuestAuto.lastBeanAt = t
                            QuestAuto.beanPending = {startedAt=t, preCount=has, preProgress=p[1]}
                            local ok, err = pcall(function()
                                Events.ClientCall("PlayerActivesCommand", {Name="Magic Bean"}) end)
                            if ok then setQuestStatus("Quest 6: Using Magic Bean...", "info")
                            else
                                QuestAuto.beanPending = nil
                                QuestAuto.beanFailStreak = QuestAuto.beanFailStreak + 1
                                setQuestStatus("Quest 6: FireServer failed: "..tostring(err), "error")
                            end
                        else setQuestStatus("Quest 6: cooldown...", "info") end
                    end
                end
            else setQuestStatus("Quest 6: requirement not found.", "warn") end
        end
    end
    if State.autoFieldDice then
        if qNum ~= 9 or not questName then
            QuestAuto.dicePending = nil; QuestAuto.diceFailStreak = 0
            if qNum and State.autoFieldDice then
                setQuestStatus(string.format("Dice: waiting for Quest 9 (currently %d)", qNum), "muted")
            end
        else
            local idx = findTaskByKeyword(tasks, stats, "Field Dice")
            if idx and progress[idx] then
                local p = progress[idx]
                if p[1] >= 1 then
                    QuestAuto.dicePending = nil; QuestAuto.diceFailStreak = 0
                    setQuestStatus(string.format("Quest 9: Field Dice COMPLETE (%d/%d)", math.floor(p[2]), math.floor(p[3])), "good")
                elseif t >= QuestAuto.dicePauseUntil then
                    if QuestAuto.dicePending then
                        if t - QuestAuto.dicePending.startedAt >= QuestAuto.VERIFY_WINDOW then
                            local cur = Inventory.get("FieldDice") or 0
                            if p[1] > (QuestAuto.dicePending.preProgress or 0) or cur < (QuestAuto.dicePending.preCount or 0) then
                                QuestAuto.dicePending = nil; QuestAuto.diceFailStreak = 0
                                setQuestStatus(string.format("Quest 9: Field Dice %d/%d used", math.floor(p[2]), math.floor(p[3])), "info")
                            else
                                QuestAuto.dicePending = nil; QuestAuto.diceFailStreak = QuestAuto.diceFailStreak + 1
                                if QuestAuto.diceFailStreak >= 2 then
                                    QuestAuto.dicePauseUntil = t + QuestAuto.PAUSE_AFTER_FAIL
                                    QuestAuto.diceFailStreak = 0
                                    setQuestStatus("Quest 9: Field Dice not consumed - paused 30s.", "error")
                                else setQuestStatus("Quest 9: unconfirmed - will retry.", "warn") end
                            end
                        end
                    else
                        local has = Inventory.get("FieldDice") or 0
                        if has <= 0 then setQuestStatus("Quest 9: No Field Dice.", "warn")
                        elseif t - QuestAuto.lastDiceAt >= QuestAuto.COOLDOWN then
                            QuestAuto.lastDiceAt = t
                            QuestAuto.dicePending = {startedAt=t, preCount=has, preProgress=p[1]}
                            local ok, err = pcall(function()
                                Events.ClientCall("PlayerActivesCommand", {Name="Field Dice"}) end)
                            if ok then setQuestStatus(string.format("Quest 9: Using Field Dice (%d/%d)...",
                                math.floor(p[2]), math.floor(p[3])), "info")
                            else
                                QuestAuto.dicePending = nil; QuestAuto.diceFailStreak = QuestAuto.diceFailStreak + 1
                                setQuestStatus("Quest 9: FireServer failed: "..tostring(err), "error")
                            end
                        else setQuestStatus("Quest 9: cooldown...", "info") end
                    end
                end
            else setQuestStatus("Quest 9: requirement not found.", "warn") end
        end
    end
end

local BlenderAuto = {lastAttemptAt=0, COOLDOWN=2, failStreak=0, pauseUntil=0}
function BlenderAuto.tick()
    if not State.autoSpeedUp then return end
    if _G.__TEST_SIMULATOR_INSTANCE ~= INSTANCE_ID then return end
    local t = os.clock(); if t < BlenderAuto.pauseUntil then return end
    if t - BlenderAuto.lastAttemptAt < BlenderAuto.COOLDOWN then return end
    local p = Blender.progress(); if not p or p.tickets <= 0 then return end
    if (Inventory.get("Ticket") or 0) < p.tickets then return end
    BlenderAuto.lastAttemptAt = t
    local ok = Blender.speedUp()
    if not ok then
        BlenderAuto.failStreak = BlenderAuto.failStreak + 1
        if BlenderAuto.failStreak >= 3 then
            BlenderAuto.pauseUntil = t + 30; BlenderAuto.failStreak = 0
            setStatus("Auto Speed Up failed: paused", "error")
        end
    end
end

--=====================================================================
-- BUILD HIVE
--=====================================================================
local BuildHive = {
    running = false, status = "Idle",
    targets = {Music=4, Carpenter=7, Baby=5, Diamond=6, Shy=3, Ninja=5},
    targetOrder = {"Music","Carpenter","Baby","Diamond","Shy","Ninja"},
    priority = {Stubborn=1, Bubble=1, Bucko=1, Frosty=1, Bomber=1, Bumble=1},
    priorityOrder = {"Stubborn","Bubble","Bucko","Frosty","Bomber","Bumble"},
    lastAttemptAt=0, lastConfirmedAt=0, lastFireAt=0,
    pendingSlot=nil, pendingStartedAt=0, pendingTargetBee=nil,
    failStreak=0, pauseUntil=0, slotCooldowns={},
    SCAN_INTERVAL=0.28, PENDING_INITIAL_WAIT=0.5, PENDING_MAX_WAIT=3.0,
    FAIL_THRESHOLD=3, FAIL_PAUSE=30, SLOT_COOLDOWN=60,
}

local StageControl = { currentStage = nil, stageEnteredAt = 0, lastRetryAt = 0,
    RETRY_INTERVAL = 2, MAX_WAIT = 5 }

local function alignSettingForStage(stage)
    local desired = (stage == "building")
    local key = "RollToLegendary"
    local now = os.clock()
    if StageControl.currentStage ~= stage then
        StageControl.currentStage = stage; StageControl.stageEnteredAt = now; StageControl.lastRetryAt = 0
    end
    local pv = JellySettings.pendingVerify[key]
    if pv and (now - pv.startedAt) >= JellySettings.VERIFY_TIMEOUT + 1 then
        JellySettings.pendingVerify[key] = nil; pv = nil
    end
    local confirmed = JellySettings.states[key]
    if confirmed == desired and not pv then return true, "aligned" end
    local waited = now - StageControl.stageEnteredAt
    if waited > StageControl.MAX_WAIT then return true, "giving up" end
    if pv then return false, "verifying" end
    if StageControl.lastRetryAt > 0 and (now - StageControl.lastRetryAt) < StageControl.RETRY_INTERVAL then
        return false, "retry cooldown"
    end
    local ok, msg = JellySettings.setValue(key, desired)
    if ok then StageControl.lastRetryAt = now; return false, "sent" end
    if msg == "cooldown" then return false, "send cooldown" end
    StageControl.lastRetryAt = now; return false, "error"
end

local function getBeeRarity(beeName)
    if not BeeTypes or not beeName then return nil end
    local ok, def = pcall(function() return BeeTypes:Get(beeName) end)
    if ok and type(def) == "table" then return def.Rarity end
    return nil
end

local function scanHive()
    local stats = Cache and Cache:Get(); if not stats or not stats.Honeycomb then return nil end
    local cells = {}
    for x = 1, 5 do
        local col = stats.Honeycomb["x"..x]
        for y = 1, 10 do
            local cell = col and col["y"..y]
            local hasSlotData = type(cell) == "table"
            cells[x..","..y] = {x=x, y=y, beeType=cell and cell.Type or nil,
                file=cell, unlocked=hasSlotData}
        end
    end
    return cells
end

local function isGiftedCell(cell)
    local f = cell and cell.file
    if type(f) ~= "table" then return false end
    local traits = f.Traits
    if type(traits) ~= "table" then return false end
    for _, t in ipairs(traits) do if t == "Gifted" then return true end end
    return false
end

local function computeCountsSplit(cells)
    local ungifted, gifted = {}, {}
    for _, name in ipairs(BuildHive.targetOrder) do ungifted[name]=0; gifted[name]=0 end
    for _, name in ipairs(BuildHive.priorityOrder) do ungifted[name]=0; gifted[name]=0 end
    for _, cell in pairs(cells) do
        local bt = cell.beeType
        if bt and ungifted[bt] ~= nil then
            if isGiftedCell(cell) then gifted[bt] = gifted[bt] + 1
            else ungifted[bt] = ungifted[bt] + 1 end
        end
    end
    return ungifted, gifted
end

local function computeTargetState(cells, ungifted, gifted)
    local counts = {}
    for _, name in ipairs(BuildHive.targetOrder) do counts[name] = 0 end
    for _, cell in pairs(cells) do
        if cell.beeType and counts[cell.beeType] ~= nil then
            counts[cell.beeType] = counts[cell.beeType] + 1
        end
    end
    local state = {}
    for _, name in ipairs(BuildHive.targetOrder) do
        local ug = (ungifted and ungifted[name]) or 0
        local g = (gifted and gifted[name]) or 0
        local cur, target = counts[name] or 0, BuildHive.targets[name]
        local category, delta
        if cur == target then category, delta = "complete", 0
        elseif cur < target then category, delta = "missing", target - cur
        else category, delta = "excess", cur - target end
        local requiredUngifted = math.max(0, target - g)
        local giftedUpgradeExcess = math.max(0, ug - requiredUngifted)
        state[name] = {current=cur, target=target, category=category, delta=delta,
            ungifted=ug, gifted=g, requiredUngifted=requiredUngifted,
            giftedUpgradeExcess=giftedUpgradeExcess}
    end
    return state
end

local function computePriorityCounts(cells, ungifted, gifted)
    local counts = {}
    for _, name in ipairs(BuildHive.priorityOrder) do counts[name] = 0 end
    for _, cell in pairs(cells) do
        if cell.beeType and counts[cell.beeType] ~= nil then
            counts[cell.beeType] = counts[cell.beeType] + 1
        end
    end
    local giftSplit = {}
    for _, name in ipairs(BuildHive.priorityOrder) do
        giftSplit[name] = {
            ungifted = (ungifted and ungifted[name]) or 0,
            gifted = (gifted and gifted[name]) or 0,
        }
    end
    return counts, giftSplit
end

local function computeAll(cells)
    local ungifted, gifted = computeCountsSplit(cells)
    local priorityCounts, priorityGiftSplit = computePriorityCounts(cells, ungifted, gifted)
    local state = computeTargetState(cells, ungifted, gifted)
    local prioritiesMet = true
    for _, name in ipairs(BuildHive.priorityOrder) do
        if (priorityCounts[name] or 0) < BuildHive.priority[name] then
            prioritiesMet = false; break
        end
    end
    local stage
    if not prioritiesMet then stage = "priority"
    else
        local anyMissing, anyExcess = false, false
        for _, name in ipairs(BuildHive.targetOrder) do
            if state[name].category == "missing" then anyMissing = true end
            if state[name].category == "excess" then anyExcess = true end
            if (state[name].giftedUpgradeExcess or 0) > 0 then anyExcess = true end
        end
        if anyMissing then stage = "building"
        elseif anyExcess then stage = "cleanup"
        else stage = "complete" end
    end
    return state, priorityCounts, stage, ungifted, gifted, priorityGiftSplit
end

-- Auto Fill Empty Hive Slots
local function detectEmptyCells(cells)
    local empty = {}
    for key, cell in pairs(cells or {}) do
        -- A table-backed Honeycomb entry represents an unlocked cell.
        -- Missing entries are not treated as empty, since they may be locked.
        if cell.unlocked == true and cell.beeType == nil then
            empty[#empty+1] = {key=key, cell=cell}
        end
    end
    table.sort(empty, function(a, b)
        if a.cell.x ~= b.cell.x then return a.cell.x < b.cell.x end
        return a.cell.y < b.cell.y
    end)
    return empty
end

local function getHiveCellCoords(cell)
    if not cell then return nil end
    local key = cell.key or ""
    local parts = {}
    for p in key:gmatch("([^,]+)") do table.insert(parts, p) end
    if #parts >= 2 then
        return tonumber(parts[1]), tonumber(parts[2])
    end
    return nil
end

local HiveMutationLock = {busy=false, owner=nil}

local function getConstructHiveCellRemote()
    local eventsFolder = ReplicatedStorage:FindFirstChild("Events")
    if not eventsFolder then return nil end
    local remote = eventsFolder:FindFirstChild("ConstructHiveCellFromEgg")
    if remote and remote:IsA("RemoteFunction") then return remote end
    return nil
end

-- Directly invokes the confirmed RemoteFunction signature:
-- x, y, eggType, amount, false
-- The returned amount and Honeycomb data are written to the existing cache,
-- then the target slot and inventory are checked again before success is reported.
local function invokeHiveEggRemote(cell, eggType, amount, expectedBee)
    if type(cell) ~= "table" or type(cell.x) ~= "number" or type(cell.y) ~= "number" then
        return false, "invalid hive cell coordinates"
    end
    if cell.x < 1 or cell.x > 5 or cell.y < 1 or cell.y > 10 then
        return false, string.format("invalid hive coordinates (%s, %s)", tostring(cell.x), tostring(cell.y))
    end

    local key = tostring(cell.x)..","..tostring(cell.y)
    local freshBefore = scanHive()
    local beforeCell = freshBefore and freshBefore[key]
    if not beforeCell or beforeCell.unlocked ~= true then
        return false, "target hive cell is not confirmed as unlocked"
    end
    if eggType == "StarJelly" then
        if not beforeCell.beeType then return false, "target bee cell is empty" end
        if expectedBee and beforeCell.beeType ~= expectedBee then
            return false, "target bee changed; hive was rescanned"
        end
    elseif beforeCell.beeType ~= nil then
        return false, "target cell is already occupied"
    end

    local beforeCount = Inventory.get(eggType)
    if type(beforeCount) ~= "number" or beforeCount < (amount or 1) then
        return false, "required egg quantity is unavailable"
    end

    local remote = getConstructHiveCellRemote()
    if not remote then
        return false, "Events.ConstructHiveCellFromEgg RemoteFunction not found"
    end

    if HiveMutationLock.busy then
        return false, "another hive operation is in progress"
    end
    HiveMutationLock.busy = true
    HiveMutationLock.owner = eggType
    local callOk, result1, result2, result3, result4, result5 = pcall(function()
        return remote:InvokeServer(cell.x, cell.y, eggType, amount or 1, false)
    end)
    HiveMutationLock.busy = false
    HiveMutationLock.owner = nil
    if not callOk then
        return false, "remote error: "..tostring(result1)
    end

    -- The existing source uses this response tuple through Events.ClientCall.
    -- Also accept a direct boolean return, but require cache verification below.
    local amountLeft, success, newHoneycomb, discoveredBees, eggUses
    if type(result2) == "boolean" then
        amountLeft, success, newHoneycomb, discoveredBees, eggUses =
            result1, result2, result3, result4, result5
    elseif type(result1) == "boolean" then
        success = result1
    end
    if success == false then
        return false, "server rejected "..tostring(eggType).." request"
    end

    local cacheOk, cacheErr = pcall(function()
        if type(amountLeft) == "number" then
            Cache:Set({"Eggs", eggType}, amountLeft)
        end
        if type(newHoneycomb) == "table" then
            Cache:Set("Honeycomb", newHoneycomb)
        end
        if discoveredBees ~= nil then
            Cache:Set("DiscoveredBees", discoveredBees)
        end
        if eggUses ~= nil then
            Cache:Set({"Totals", "EggUses"}, eggUses)
        end
    end)
    if not cacheOk then
        return false, "could not update local cache: "..tostring(cacheErr)
    end

    local freshAfter = scanHive()
    local afterCell = freshAfter and freshAfter[key]
    local afterCount = Inventory.get(eggType)
    if type(afterCount) ~= "number" or afterCount > beforeCount - (amount or 1) then
        return false, "server response received but egg consumption is not confirmed"
    end
    if not afterCell or not afterCell.beeType then
        return false, "egg was consumed but hive cell update is not confirmed"
    end

    return true, "confirmed", afterCell.beeType
end

local function placeBasicEgg(cell)
    return invokeHiveEggRemote(cell, "Basic", 1)
end

local function placeSilverEgg(cell)
    return invokeHiveEggRemote(cell, "Silver", 1)
end

local function placeGoldenEgg(cell)
    return invokeHiveEggRemote(cell, "Gold", 1)
end

local function rerollLegendaryReplace(cell)
    if not Events then return false, "Events not loaded" end
    if HiveMutationLock.busy then return false, "another hive operation is in progress" end
    HiveMutationLock.busy = true; HiveMutationLock.owner = "Lion"
    local ok, err = pcall(function()
        Events.ClientCall("ConstructHiveCellFromEgg", cell.x, cell.y, "Lion", 1, false)
    end)
    HiveMutationLock.busy = false; HiveMutationLock.owner = nil
    if not ok then return false, tostring(err) end
    return true, "placed"
end

local function rerollDemonReplace(cell)
    if not Events then return false, "Events not loaded" end
    if HiveMutationLock.busy then return false, "another hive operation is in progress" end
    HiveMutationLock.busy = true; HiveMutationLock.owner = "Demon"
    local ok, err = pcall(function()
        Events.ClientCall("ConstructHiveCellFromEgg", cell.x, cell.y, "Demon", 1, false)
    end)
    HiveMutationLock.busy = false; HiveMutationLock.owner = nil
    if not ok then return false, tostring(err) end
    return true, "placed"
end

local function countGiftedBees(cells, beeType)
    local count = 0
    for _, cell in pairs(cells or {}) do
        if cell.beeType == beeType and isGiftedCell(cell) then
            count = count + 1
        end
    end
    return count
end

local function countUngiftedBees(cells, beeType)
    local count = 0
    for _, cell in pairs(cells or {}) do
        if cell.beeType == beeType and not isGiftedCell(cell) then
            count = count + 1
        end
    end
    return count
end

local AutoFillControl = {
    busy=false,
    lastScanAt=0,
    scanInterval=0.75,
    lastActionAt=0,
    actionCooldown=0.8,
    purchasePending=nil,
    pauseUntil=0,
}

local StarJellyControl = {
    busy=false,
    lastScanAt=0,
    scanInterval=0.75,
    lastAttemptAt=0,
    actionCooldown=1.25,
    pauseUntil=0,
    protectedDuplicateTypes={},
    skipCells={},
}

local function scanEligibleBeesForStarJelly(cells)
    local eligible = {}
    if not cells then return eligible end

    local counts = {}
    for _, cell in pairs(cells) do
        if cell.beeType then
            counts[cell.beeType] = (counts[cell.beeType] or 0) + 1
        end
    end

    for beeType in pairs(StarJellyControl.protectedDuplicateTypes) do
        if not counts[beeType] or counts[beeType] == 0 then
            StarJellyControl.protectedDuplicateTypes[beeType] = nil
        end
    end
    for beeType, count in pairs(counts) do
        if count > 1 then
            -- Once a duplicate type is identified, preserve its final copy
            -- for the rest of this automation session.
            StarJellyControl.protectedDuplicateTypes[beeType] = true
        end
    end

    for key, cell in pairs(cells) do
        local beeType = cell.beeType
        if not beeType or isGiftedCell(cell) then continue end

        local rarity = getBeeRarity(beeType)
        if rarity == "Event" or rarity == "Mythic" then continue end

        local isLionOrDemon = beeType == "Lion" or beeType == "Demon"
        local allowedRarity = rarity == "Common" or rarity == "Basic"
            or rarity == "Rare" or rarity == "Epic"
            or (isLionOrDemon and rarity == "Legendary")
        if not allowedRarity then continue end
        if rarity == "Legendary" and not isLionOrDemon then continue end

        local skipBeeType = StarJellyControl.skipCells[key]
        if skipBeeType then
            if skipBeeType == beeType then
                continue
            end
            StarJellyControl.skipCells[key] = nil
        end

        local totalCopies = counts[beeType] or 0
        if totalCopies > 1 then
            table.insert(eligible, {cell=cell, beeType=beeType, rarity=rarity, type="duplicate", key=key})
        elseif not StarJellyControl.protectedDuplicateTypes[beeType] then
            table.insert(eligible, {cell=cell, beeType=beeType, rarity=rarity, type="single", key=key})
        end
    end

    local rarityOrder = {Basic=1, Common=1, Rare=2, Epic=3, Legendary=4}
    table.sort(eligible, function(a, b)
        if a.type ~= b.type then return a.type == "duplicate" end
        local aRank = rarityOrder[a.rarity] or 99
        local bRank = rarityOrder[b.rarity] or 99
        if aRank ~= bRank then return aRank < bRank end
        if a.cell.x ~= b.cell.x then return a.cell.x < b.cell.x end
        return a.cell.y < b.cell.y
    end)
    return eligible
end

local function useStarJellyOnBee(cell, expectedBee)
    return invokeHiveEggRemote(cell, "StarJelly", 1, expectedBee)
end

local function requestBasicEggPurchase()
    local remote = getItemPackageRemote()
    if not remote then return false, "Events.ItemPackageEvent not found" end
    if not remote:IsA("RemoteFunction") then
        return false, "Events.ItemPackageEvent is not a RemoteFunction"
    end
    local beforeCount = Inventory.get("Basic")
    if type(beforeCount) ~= "number" then
        return false, "Basic Egg inventory is unavailable"
    end

    local callOk, result = pcall(function()
        return remote:InvokeServer("Purchase", {
            Type="Basic",
            Category="Eggs",
            Amount=1,
        })
    end)
    if not callOk then return false, "purchase remote error: "..tostring(result) end
    if result == false then return false, "server rejected Basic Egg purchase" end
    return true, "request sent", beforeCount
end

local function refreshAutoFillMetrics(cells)
    local honey = getCurrentHoney()
    State.autoFillHoney = type(honey) == "number" and honey or 0
    local basic = Inventory.get("Basic")
    local silver = Inventory.get("Silver")
    local gold = Inventory.get("Gold")
    State.autoFillBasicCount = type(basic) == "number" and basic or 0
    State.autoFillSilverCount = type(silver) == "number" and silver or 0
    State.autoFillGoldenCount = type(gold) == "number" and gold or 0
    local empty = detectEmptyCells(cells)
    State.autoFillEmptyCount = #empty
    return empty, Inventory.isAvailable()
end

local function autoFillTick()
    if AutoFillControl.busy or HiveMutationLock.busy then return end
    local now = os.clock()
    if now - AutoFillControl.lastScanAt < AutoFillControl.scanInterval then return end
    AutoFillControl.lastScanAt = now

    local stats = Cache and Cache:Get()
    if not stats then
        State.autoFillStatus = "Stat cache unavailable"
        return
    end
    local cells = scanHive()
    if not cells then
        State.autoFillStatus = "Hive data unavailable"
        return
    end

    local emptyCells, inventoryReady = refreshAutoFillMetrics(cells)
    if not State.autoFillEnabled then
        State.autoFillStatus = "Disabled"
        return
    end
    if not inventoryReady then
        State.autoFillStatus = "Waiting for inventory data"
        return
    end
    if now < AutoFillControl.pauseUntil then
        State.autoFillStatus = string.format("Paused %.0fs", AutoFillControl.pauseUntil - now)
        return
    end

    if AutoFillControl.purchasePending then
        local pending = AutoFillControl.purchasePending
        if State.autoFillBasicCount > pending.beforeCount then
            AutoFillControl.purchasePending = nil
            State.autoFillStatus = "Basic Egg purchase confirmed"
            return
        end
        if now - pending.startedAt >= 10 then
            AutoFillControl.purchasePending = nil
            AutoFillControl.pauseUntil = now + 25
            State.autoFillStatus = "Basic Egg purchase not confirmed, paused"
            return
        end
        State.autoFillStatus = "Waiting for Basic Egg purchase confirmation"
        return
    end

    if #emptyCells == 0 then
        State.autoFillStatus = "No empty unlocked hive cells"
        return
    end
    if now - AutoFillControl.lastActionAt < AutoFillControl.actionCooldown then
        return
    end

    local targetCell = emptyCells[1].cell
    local eggType, placeFunction
    if State.autoFillSilverCount > 0 then
        eggType, placeFunction = "Silver", placeSilverEgg
    elseif State.autoFillGoldenCount > 0 then
        eggType, placeFunction = "Gold", placeGoldenEgg
    elseif State.autoFillBasicCount > 0 then
        eggType, placeFunction = "Basic", placeBasicEgg
    end

    if not eggType then
        local currentHoney = getCurrentHoney()
        State.autoFillHoney = type(currentHoney) == "number" and currentHoney or 0
        if State.autoFillHoney < CONFIG.AUTO_FILL_HONEY_THRESHOLD then
            State.autoFillStatus = "Need 10,000,000 Honey for a Basic Egg"
            return
        end
        AutoFillControl.busy = true
        local purchaseCallOk, purchaseOk, purchaseMessage, beforeCount = pcall(requestBasicEggPurchase)
        AutoFillControl.busy = false
        AutoFillControl.lastActionAt = now
        if not purchaseCallOk then
            purchaseMessage = purchaseOk
            purchaseOk = false
        end
        if purchaseOk then
            AutoFillControl.purchasePending = {
                beforeCount=beforeCount or State.autoFillBasicCount,
                startedAt=now,
            }
            State.autoFillStatus = "Purchasing 1 Basic Egg"
        else
            State.autoFillStatus = "Basic Egg purchase failed: "..tostring(purchaseMessage)
            if purchaseMessage and not tostring(purchaseMessage):find("cooldown")
                and not tostring(purchaseMessage):find("pending") then
                AutoFillControl.pauseUntil = now + 10
            end
        end
        return
    end

    AutoFillControl.busy = true
    local callOk, placed, message = pcall(function()
        return placeFunction(targetCell)
    end)
    AutoFillControl.busy = false
    AutoFillControl.lastActionAt = os.clock()

    if not callOk then
        AutoFillControl.pauseUntil = os.clock() + 8
        State.autoFillStatus = "Placement error: "..tostring(placed)
        return
    end
    if placed then
        local updatedCells = scanHive()
        if updatedCells then
            local updatedEmpty, updatedInventoryReady = refreshAutoFillMetrics(updatedCells)
            State.autoFillStatus = string.format("Placed %s at (%d, %d), %d empty remain",
                eggType, targetCell.x, targetCell.y, #updatedEmpty)
        else
            State.autoFillStatus = "Placed egg, waiting for hive refresh"
        end
    else
        AutoFillControl.pauseUntil = os.clock() + 8
        State.autoFillStatus = "Placement failed: "..tostring(message)
    end
end

local function starJellyTick()
    if StarJellyControl.busy or HiveMutationLock.busy then return end
    local now = os.clock()
    if now - StarJellyControl.lastScanAt < StarJellyControl.scanInterval then return end
    StarJellyControl.lastScanAt = now

    if not Inventory.isAvailable() then
        State.starJellyStatus = State.autoStarJellyEnabled and "Waiting for inventory data" or "Disabled"
        return
    end
    State.starJellyCount = Inventory.get("StarJelly") or 0
    if not State.autoStarJellyEnabled then
        State.eligibleBees = {}
        State.starJellyTargetBee = nil
        State.starJellyStatus = "Disabled"
        return
    end
    if not Cache or not BeeTypes then
        State.eligibleBees = {}
        State.starJellyTargetBee = nil
        State.starJellyStatus = "Bee data dependencies unavailable"
        return
    end
    if now < StarJellyControl.pauseUntil then
        State.starJellyStatus = string.format("Paused %.0fs", StarJellyControl.pauseUntil - now)
        return
    end

    local cells = scanHive()
    if not cells then
        State.starJellyStatus = "Hive data unavailable"
        return
    end
    State.eligibleBees = scanEligibleBeesForStarJelly(cells)

    if State.starJellyCount <= 0 then
        State.starJellyTargetBee = nil
        State.starJellyStatus = "No Star Jelly available"
        return
    end
    if #State.eligibleBees == 0 then
        State.starJellyTargetBee = nil
        State.starJellyStatus = "No eligible bees"
        return
    end
    if now - StarJellyControl.lastAttemptAt < StarJellyControl.actionCooldown then
        State.starJellyStatus = "Ready, waiting for cooldown"
        return
    end

    local target = State.eligibleBees[1]
    State.starJellyTargetBee = target.beeType
    State.starJellyStatus = "Using Star Jelly on "..target.beeType

    StarJellyControl.busy = true
    local callOk, used, message = pcall(function()
        return useStarJellyOnBee(target.cell, target.beeType)
    end)
    StarJellyControl.busy = false
    StarJellyControl.lastAttemptAt = os.clock()

    if not callOk then
        StarJellyControl.pauseUntil = os.clock() + 8
        State.starJellyStatus = "Star Jelly error: "..tostring(used)
        return
    end
    if not used then
        StarJellyControl.pauseUntil = os.clock() + 8
        State.starJellyStatus = "Star Jelly failed: "..tostring(message)
        return
    end

    StarJellyControl.skipCells[target.key] = target.beeType
    local updatedCells = scanHive()
    if updatedCells then
        State.eligibleBees = scanEligibleBeesForStarJelly(updatedCells)
    else
        State.eligibleBees = {}
    end
    local nextTarget = State.eligibleBees[1]
    State.starJellyTargetBee = nextTarget and nextTarget.beeType or nil
    State.starJellyCount = Inventory.get("StarJelly") or 0
    State.starJellyStatus = string.format("Used 1 on %s at (%d, %d)",
        target.beeType, target.cell.x, target.cell.y)
end

local function classifyBee(beeName, state, priorityCounts)
    if not beeName then return "empty" end
    local rarity = getBeeRarity(beeName)
    if rarity == "Event" then return "event_protected" end
    if rarity == "Mythic" then return "mythic_protected" end
    if BuildHive.priority[beeName] then
        local have = (priorityCounts and priorityCounts[beeName]) or 0
        local need = BuildHive.priority[beeName]
        if have <= need then return "priority_protected" end
        return "priority_excess"
    end
    if state and state[beeName] then
        local s = state[beeName]
        if s.category == "excess" then return "target_excess" end
        return "target_at_or_below"
    end
    if rarity == "Legendary" then return "other_legendary" end
    if rarity == "Common" or rarity == "Rare" or rarity == "Epic" then return "base" end
    return "unknown"
end

local function sortByXY(a, b)
    if a.cell.x ~= b.cell.x then return a.cell.x < b.cell.x end
    return a.cell.y < b.cell.y
end
local function isEligibleKind(kind)
    return kind == "target_excess" or kind == "other_legendary" or kind == "base" or kind == "priority_excess"
end

local function planGiftedUpgrade(cells, state, readyFn)
    for _, name in ipairs(BuildHive.targetOrder) do
        local s = state[name]
        if s and (s.giftedUpgradeExcess or 0) > 0 then
            local slots = {}
            for key, cell in pairs(cells) do
                if cell.beeType == name and not isGiftedCell(cell) then
                    slots[#slots+1] = {key=key, cell=cell}
                end
            end
            table.sort(slots, sortByXY)
            for i = 1, #slots do
                if i > s.giftedUpgradeExcess then break end
                if readyFn(slots[i].key) then
                    local targetBee = nil
                    for _, n in ipairs(BuildHive.targetOrder) do
                        if state[n].category == "missing" then targetBee = n; break end
                    end
                    return {action="reroll_gifted_excess", slot=slots[i].cell,
                        slotKey=slots[i].key, sourceBee=name, targetBee=targetBee}
                end
            end
        end
    end
    return nil
end

local function planNextAction(cells)
    local state, priorityCounts, stage = computeAll(cells)
    if stage == "complete" then return {action="done", stage=stage, state=state, priorityCounts=priorityCounts} end
    local now = os.clock()
    local function ready(key)
        local cd = BuildHive.slotCooldowns[key]; return not cd or now >= cd
    end
    for _, name in ipairs(BuildHive.priorityOrder) do
        local have = priorityCounts[name] or 0
        local need = BuildHive.priority[name]
        if have > need then
            local slots = {}
            for key, cell in pairs(cells) do
                if cell.beeType == name then slots[#slots+1] = {key=key, cell=cell} end
            end
            table.sort(slots, sortByXY)
            for i = need + 1, #slots do
                if ready(slots[i].key) then
                    return {action="reroll_priority_excess", slot=slots[i].cell,
                        slotKey=slots[i].key, sourceBee=name, stage=stage,
                        state=state, priorityCounts=priorityCounts}
                end
            end
        end
    end
    local giftedPlan = planGiftedUpgrade(cells, state, ready)
    if giftedPlan then
        giftedPlan.stage = stage; giftedPlan.state = state; giftedPlan.priorityCounts = priorityCounts
        return giftedPlan
    end
    for _, name in ipairs(BuildHive.targetOrder) do
        if state[name].category == "excess" then
            local slots = {}
            for key, cell in pairs(cells) do
                if cell.beeType == name then slots[#slots+1] = {key=key, cell=cell} end
            end
            table.sort(slots, sortByXY)
            for i = BuildHive.targets[name] + 1, #slots do
                if ready(slots[i].key) then
                    local underTarget = nil
                    for _, n in ipairs(BuildHive.targetOrder) do
                        if state[n].category == "missing" then underTarget = n; break end
                    end
                    return {action="reroll_excess", slot=slots[i].cell, slotKey=slots[i].key,
                        sourceBee=name, targetBee=underTarget, stage=stage,
                        state=state, priorityCounts=priorityCounts}
                end
            end
        end
    end
    if stage == "cleanup" then
        local anyExcessOnCooldown = false
        for _, name in ipairs(BuildHive.targetOrder) do
            if state[name].category == "excess" or (state[name].giftedUpgradeExcess or 0) > 0 then
                for key, cell in pairs(cells) do
                    if cell.beeType == name then
                        local consider = (state[name].category == "excess") or (not isGiftedCell(cell))
                        if consider and not ready(key) then anyExcessOnCooldown = true; break end
                    end
                end
                if anyExcessOnCooldown then break end
            end
        end
        if anyExcessOnCooldown then
            return {action="wait", stage=stage, state=state, priorityCounts=priorityCounts,
                reason="Waiting for excess slot cooldowns"}
        end
        return {action="no_eligible", stage=stage, state=state, priorityCounts=priorityCounts,
            reason="Cleanup: no ready excess slots"}
    end
    local otherLegendary = {}
    for key, cell in pairs(cells) do
        if cell.beeType and ready(key) then
            if classifyBee(cell.beeType, state, priorityCounts) == "other_legendary" then
                otherLegendary[#otherLegendary+1] = {key=key, cell=cell}
            end
        end
    end
    table.sort(otherLegendary, sortByXY)
    if #otherLegendary > 0 then
        local targetBee = nil
        for _, n in ipairs(BuildHive.targetOrder) do
            if state[n].category == "missing" then targetBee = n; break end
        end
        local s = otherLegendary[1]
        return {action="reroll_legendary", slot=s.cell, slotKey=s.key,
            sourceBee=s.cell.beeType, targetBee=targetBee, stage=stage,
            state=state, priorityCounts=priorityCounts}
    end
    local baseSlots = {}
    for key, cell in pairs(cells) do
        if cell.beeType and ready(key) then
            if classifyBee(cell.beeType, state, priorityCounts) == "base" then
                baseSlots[#baseSlots+1] = {key=key, cell=cell}
            end
        end
    end
    table.sort(baseSlots, sortByXY)
    if #baseSlots > 0 then
        local targetBee = nil
        for _, n in ipairs(BuildHive.targetOrder) do
            if state[n].category == "missing" then targetBee = n; break end
        end
        local s = baseSlots[1]
        return {action="reroll_base", slot=s.cell, slotKey=s.key,
            targetBee=targetBee, stage=stage, state=state, priorityCounts=priorityCounts}
    end
    local anyEligibleOnCooldown = false
    for key, cell in pairs(cells) do
        if cell.beeType then
            local kind = classifyBee(cell.beeType, state, priorityCounts)
            if isEligibleKind(kind) and not ready(key) then
                anyEligibleOnCooldown = true; break
            end
        end
    end
    if anyEligibleOnCooldown then
        return {action="wait", stage=stage, state=state, priorityCounts=priorityCounts,
            reason="Waiting for slot cooldowns"}
    end
    return {action="no_eligible", stage=stage, state=state, priorityCounts=priorityCounts,
        reason="No eligible slots remain"}
end

local function placeJelly(cell, jellyType)
    if not Events then return false, "Events module not loaded", false end
    if HiveMutationLock.busy then return false, "another hive operation is in progress", false end
    HiveMutationLock.busy = true; HiveMutationLock.owner = jellyType
    local pcall_ok, amountLeft, success, newHoneycomb, discoveredBees, eggUses = pcall(function()
        return Events.ClientCall("ConstructHiveCellFromEgg", cell.x, cell.y, jellyType, 1, false)
    end)
    HiveMutationLock.busy = false; HiveMutationLock.owner = nil
    if not pcall_ok then return false, "remote error: "..tostring(amountLeft), false end
    if not success then return false, "remote rejected (success="..tostring(success)..")", false end
    local dataComplete = true
    pcall(function()
        if type(amountLeft) == "number" then Cache:Set({"Eggs", jellyType}, amountLeft) else dataComplete = false end
        if newHoneycomb then Cache:Set("Honeycomb", newHoneycomb) else dataComplete = false end
        if discoveredBees then Cache:Set("DiscoveredBees", discoveredBees) end
        if eggUses then Cache:Set({"Totals", "EggUses"}, eggUses) end
    end)
    return true, jellyType, dataComplete
end

function BuildHive.tick()
    if not BuildHive.running then return end
    if HiveMutationLock.busy then BuildHive.status = "Waiting for another hive operation"; return end
    if not Cache then BuildHive.status = "Cache unavailable"; return end
    if _G.__TEST_SIMULATOR_INSTANCE ~= INSTANCE_ID then return end
    local now = os.clock()
    if now < BuildHive.pauseUntil then
        BuildHive.status = string.format("Paused (%.0fs)", BuildHive.pauseUntil - now); return
    end
    if BuildHive.pendingSlot then
        local elapsed = now - BuildHive.pendingStartedAt
        if elapsed < BuildHive.PENDING_INITIAL_WAIT then BuildHive.status = "Verifying Replacement"; return end
        local freshCells = scanHive(); if not freshCells then return end
        local key = BuildHive.pendingSlot.x..","..BuildHive.pendingSlot.y
        local newCell = freshCells[key]
        local changed = newCell and newCell.beeType ~= BuildHive.pendingSlot.beeType
        if changed then
            BuildHive.failStreak = 0; BuildHive.pendingSlot = nil; BuildHive.pendingTargetBee = nil
            BuildHive.lastConfirmedAt = now
        elseif elapsed >= BuildHive.PENDING_MAX_WAIT then
            BuildHive.failStreak = BuildHive.failStreak + 1
            BuildHive.slotCooldowns[key] = now + BuildHive.SLOT_COOLDOWN
            BuildHive.pendingSlot = nil; BuildHive.pendingTargetBee = nil
            if BuildHive.failStreak >= BuildHive.FAIL_THRESHOLD then
                BuildHive.pauseUntil = now + BuildHive.FAIL_PAUSE; BuildHive.failStreak = 0
                BuildHive.status = "Paused: no hive change detected"
            else BuildHive.status = "Timeout; slot cooled down" end
        end
        return
    end
    if now - BuildHive.lastAttemptAt < BuildHive.SCAN_INTERVAL then return end
    BuildHive.lastAttemptAt = now
    BuildHive.status = "Scanning Hive"
    local cells = scanHive()
    if not cells then BuildHive.status = "Cannot read hive"; return end
    BuildHive.status = "Calculating Requirements"
    local state, priorityCounts, stage = computeAll(cells)
    local aligned, alignStatus = alignSettingForStage(stage)
    if not aligned then
        BuildHive.status = string.format("Aligning Until Legendary - %s (%.1fs)",
            alignStatus, now - StageControl.stageEnteredAt)
        return
    end
    BuildHive.status = "Finding Eligible Slot"
    local plan = planNextAction(cells)
    if plan.action == "done" then
        BuildHive.running = false; BuildHive.status = "Build Complete"; return
    elseif plan.action == "no_eligible" then
        BuildHive.running = false; BuildHive.status = "No Eligible Slots"; return
    elseif plan.action == "wait" then
        BuildHive.status = "Waiting: " .. (plan.reason or "cooldowns"); return
    end
    if (Inventory.get("RoyalJelly") or 0) < 1 then
        BuildHive.running = false; BuildHive.status = "Out of Royal Jelly"; return
    end
    local actionMsg, targetLabel
    if plan.action == "reroll_excess" then
        targetLabel = plan.targetBee or plan.sourceBee
        actionMsg = string.format("Replacing: %s @ (%d,%d)", targetLabel, plan.slot.x, plan.slot.y)
    elseif plan.action == "reroll_gifted_excess" then
        targetLabel = plan.sourceBee
        actionMsg = string.format("Gifted upgrade: replacing ungifted %s @ (%d,%d)", targetLabel, plan.slot.x, plan.slot.y)
    elseif plan.action == "reroll_priority_excess" then
        targetLabel = plan.sourceBee
        actionMsg = string.format("Replacing: excess %s @ (%d,%d)", targetLabel, plan.slot.x, plan.slot.y)
    elseif plan.action == "reroll_legendary" then
        targetLabel = plan.targetBee or plan.sourceBee
        actionMsg = string.format("Replacing: %s @ (%d,%d)", targetLabel, plan.slot.x, plan.slot.y)
    else
        targetLabel = plan.targetBee or "priority bee"
        actionMsg = string.format("Replacing: %s @ (%d,%d)", targetLabel, plan.slot.x, plan.slot.y)
    end
    BuildHive.status = actionMsg
    local ok, msg, dataComplete = placeJelly(plan.slot, "RoyalJelly")
    BuildHive.lastFireAt = now
    if not ok then
        BuildHive.failStreak = BuildHive.failStreak + 1
        BuildHive.slotCooldowns[plan.slotKey] = now + BuildHive.SLOT_COOLDOWN
        BuildHive.status = "Remote Failed: " .. tostring(msg)
        if BuildHive.failStreak >= BuildHive.FAIL_THRESHOLD then
            BuildHive.pauseUntil = now + BuildHive.FAIL_PAUSE; BuildHive.failStreak = 0
        end
        return
    end
    if dataComplete then
        BuildHive.lastConfirmedAt = now; BuildHive.failStreak = 0
        BuildHive.status = "Replacing: confirmed, continuing"
    else
        BuildHive.pendingSlot = plan.slot
        BuildHive.pendingStartedAt = now
        BuildHive.pendingTargetBee = plan.targetBee
        BuildHive.status = "Waiting for Server"
    end
end

--=====================================================================
-- AUTO JELLY SETTINGS
--=====================================================================
JellySettings = {
    keys = {"RollToLegendary","RollToMythic","RollToGifted"},
    labels = {RollToLegendary="Until Legendary", RollToMythic="Until Mythic", RollToGifted="Required Gifted"},
    states = {}, lastSentAt = {}, pendingVerify = {},
    SEND_COOLDOWN = 1, VERIFY_TIMEOUT = 4,
}
function JellySettings.readFromCache()
    if not Cache then return end
    local stats = Cache:Get(); if not stats then return end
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
                JellySettings.states[key] = realValue; JellySettings.pendingVerify[key] = nil
            elseif (now - pv.startedAt) >= JellySettings.VERIFY_TIMEOUT then
                JellySettings.states[key] = realValue; JellySettings.pendingVerify[key] = nil
            end
        else JellySettings.states[key] = realValue end
    end
end
function JellySettings.setValue(key, value)
    if not Events then return false, "Events module not loaded" end
    if JellySettings.lastSentAt[key] and (os.clock() - JellySettings.lastSentAt[key]) < JellySettings.SEND_COOLDOWN then
        return false, "cooldown"
    end
    JellySettings.lastSentAt[key] = os.clock()
    JellySettings.pendingVerify[key] = {value=value, startedAt=os.clock()}
    local ok, err = pcall(function() Events.ClientCall("PlayerSettingsEvent", key, value) end)
    if not ok then JellySettings.pendingVerify[key] = nil; return false, tostring(err) end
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

--=====================================================================
-- TOY AUTOMATION
--=====================================================================
local Toys = {
    ["Glue Dispenser"]={name="Glue Dispenser",lastAttemptAt=0,lastFiredAt=0,pauseUntil=0,failStreak=0,
        lastState="unknown",lastDetail="Initializing",preFireTimes=nil,preFirePlaytimes=nil,SETTLE_SECS=10,MIN_RECHECK_SECS=3},
    ["Wealth Clock"]={name="Wealth Clock",lastAttemptAt=0,lastFiredAt=0,pauseUntil=0,failStreak=0,
        lastState="unknown",lastDetail="Initializing",preFireTimes=nil,preFirePlaytimes=nil,SETTLE_SECS=10,MIN_RECHECK_SECS=3},
}
local toyModelCache = {}; local TOY_MODEL_TTL = 30
local function findToyModel(name)
    local toys = Workspace:FindFirstChild("Toys"); if not toys then return nil end
    local found = nil
    local function search(node)
        if found then return end
        if node:IsA("Model") and node.Name == name then found = node; return end
        if node:IsA("Folder") or node:IsA("Model") then
            for _, ch in ipairs(node:GetChildren()) do search(ch) end
        end
    end
    search(toys); return found
end
local function resolveToy(name)
    local now = os.clock(); local cached = toyModelCache[name]
    if cached and now - cached.resolvedAt < TOY_MODEL_TTL then return cached end
    local model = findToyModel(name); local entry = {model=model, resolvedAt=now}
    if model then
        entry.reqs = model:FindFirstChild("Requirements")
        entry.cooldown = model:FindFirstChild("Cooldown")
        entry.playtimeCooldown = model:FindFirstChild("PlaytimeCooldown")
    end
    toyModelCache[name] = entry; return entry
end
local function toyAvailability(name, stats)
    local info = resolveToy(name); if not info.model then return "unable", "Toy model not in Workspace.Toys" end
    if info.reqs then
        if not StatReqs then return "unable", "StatReqs module missing" end
        local okR, reqs = pcall(function() return require(info.reqs) end)
        if not okR then return "unable", "Requirements module error" end
        local okC, met = pcall(function() return StatReqs.Check(stats, reqs) end)
        if not okC then return "unable", "StatReqs.Check failed" end
        if not met then return "requirements", "Not eligible" end
    end
    if info.cooldown then
        local dur; pcall(function() dur = info.cooldown.Value end)
        if type(dur) == "number" and dur > 0 then
            local lastUse = (stats.ToyTimes and stats.ToyTimes[name]) or 0
            local osNow = math.floor((OsTime and OsTime() or os.time()))
            local elapsed = osNow - lastUse
            if elapsed < dur then return "cooldown", dur - elapsed end
        end
    end
    if info.playtimeCooldown then
        local dur; pcall(function() dur = info.playtimeCooldown.Value end)
        if type(dur) == "number" and dur > 0 then
            local lastPT = (stats.ToyPlaytimes and stats.ToyPlaytimes[name]) or 0
            if StatTools then
                local okP, curPT = pcall(function() return StatTools.GetTotalPlaytime(stats, true) end)
                if okP and type(curPT) == "number" then
                    local elapsed = curPT - lastPT
                    if elapsed < dur then return "playtime_cooldown", dur - elapsed end
                end
            end
        end
    end
    return "available", 0
end
local function fireToyRemote(name)
    local e = ReplicatedStorage:FindFirstChild("Events"); if not e then return false, "Events folder missing" end
    local r = e:FindFirstChild("ToyEvent"); if not r then return false, "ToyEvent remote missing" end
    if r:IsA("RemoteEvent") then
        local ok, err = pcall(function() r:FireServer(name) end)
        if not ok then return false, tostring(err) end; return true, "sent"
    else
        local ok, err = pcall(function() r:InvokeServer(name) end)
        if not ok then return false, tostring(err) end; return true, "invoked"
    end
end
local function formatRemaining(secs)
    if secs >= 3600 then return string.format("%.1fh remaining", secs/3600)
    elseif secs >= 60 then return string.format("%dm remaining", math.floor(secs/60))
    else return string.format("%ds remaining", math.floor(secs)) end
end
local function tickToys()
    local stats = Cache and Cache:Get(); if not stats then return end
    local t = os.clock()
    for name, st in pairs(Toys) do
        if not State.running then return end
        if _G.__TEST_SIMULATOR_INSTANCE ~= INSTANCE_ID then return end
        if st.lastFiredAt > 0 and (t - st.lastFiredAt) < st.SETTLE_SECS then
            st.lastState = "firing"; st.lastDetail = string.format("Confirming... %.0fs", st.SETTLE_SECS - (t - st.lastFiredAt))
        else
            if st.lastFiredAt > 0 then
                local nowT = (stats.ToyTimes and stats.ToyTimes[name]) or 0
                local nowP = (stats.ToyPlaytimes and stats.ToyPlaytimes[name]) or 0
                if (nowT ~= st.preFireTimes) or (nowP ~= st.preFirePlaytimes) then st.failStreak = 0
                else
                    st.failStreak = (st.failStreak or 0) + 1
                    if st.failStreak >= 1 then
                        st.pauseUntil = t + 300; st.failStreak = 0
                        setStatus(name..": fire not confirmed - pausing 5m.", "error")
                    end
                end
                st.lastFiredAt = 0
            end
            if st.pauseUntil > 0 and t < st.pauseUntil then
                st.lastDetail = string.format("Paused (%.0fs)", st.pauseUntil - t)
            elseif t - st.lastAttemptAt < st.MIN_RECHECK_SECS then
                -- wait
            else
                st.lastAttemptAt = t
                local kind, extra = toyAvailability(name, stats)
                if kind == "unable" then st.lastState="unable"; st.lastDetail=tostring(extra)
                elseif kind == "requirements" then st.lastState="requirements"; st.lastDetail="Badge/discovery requirement not met"
                elseif kind == "cooldown" or kind == "playtime_cooldown" then
                    st.lastState = "cooldown"; st.lastDetail = formatRemaining(extra)
                elseif kind == "available" then
                    st.lastState = "available"; st.lastDetail = "Ready"
                    if toyAvailability(name, stats) == "available" then
                        st.preFireTimes = (stats.ToyTimes and stats.ToyTimes[name]) or 0
                        st.preFirePlaytimes = (stats.ToyPlaytimes and stats.ToyPlaytimes[name]) or 0
                        local ok, msg = fireToyRemote(name); st.lastFiredAt = t
                        if ok then st.lastState="firing"; st.lastDetail="Sent, awaiting confirmation"
                        else st.lastState="error"; st.lastDetail=tostring(msg) end
                    end
                end
            end
        end
    end
end

--=====================================================================
-- HIVE FEEDING (Treats / MoonCharm)
--=====================================================================
local Feed = {
    pendingCell = nil, pendingStartedAt = 0, lastAttemptAt = 0,
    failStreak = 0, pauseUntil = 0, slotCooldowns = {},
    VERIFY_WINDOW = 3, FAIL_PAUSE = 20,
}
local function listHiveBeesWithStats()
    local stats = Cache and Cache:Get(); if not stats or not stats.Honeycomb then return nil end
    local out = {}
    for x = 1, 5 do
        local col = stats.Honeycomb["x"..x]
        for y = 1, 10 do
            local cell = col and col["y"..y]
            if cell and cell.Type then
                local lvl = cell.Lvl or 1
                local bond = cell.Bond or 0
                local gifted = false
                if type(cell.Traits) == "table" then
                    for _, tr in ipairs(cell.Traits) do
                        if tr == "Gifted" then gifted = true; break end
                    end
                end
                local isEvent = getBeeRarity(cell.Type) == "Event"
                out[#out+1] = {x=x, y=y, cell=cell, beeType=cell.Type, lvl=lvl,
                    bond=bond, gifted=gifted, isEvent=isEvent}
            end
        end
    end
    return out
end
local function chooseFeedTarget(bees)
    if not bees or #bees == 0 then return nil end
    table.sort(bees, function(a, b)
        if a.lvl ~= b.lvl then return a.lvl < b.lvl end
        if a.isEvent ~= b.isEvent then return a.isEvent end
        return a.bond < b.bond
    end)
    return bees[1]
end
local function feedCell(cell, itemType, amount)
    if not Events then return false, "Events module not loaded" end
    if HiveMutationLock.busy then return false, "another hive operation is in progress" end
    HiveMutationLock.busy = true; HiveMutationLock.owner = itemType
    local ok, a, b, c = pcall(function()
        return Events.ClientCall("ConstructHiveCellFromEgg", cell.x, cell.y, itemType, amount, false)
    end)
    HiveMutationLock.busy = false; HiveMutationLock.owner = nil
    if not ok then return false, tostring(a) end
    return true, "sent"
end
local function refreshEggsCount(internalType) return Inventory.get(internalType) or 0 end

function Feed.tick()
    if not State.feedTreats and not State.feedMoonCharm then return end
    if HiveMutationLock.busy then return end
    if not Cache or not Events then return end
    if _G.__TEST_SIMULATOR_INSTANCE ~= INSTANCE_ID then return end
    local t = os.clock()
    if t < Feed.pauseUntil then return end
    if Feed.pendingCell then
        local elapsed = t - Feed.pendingStartedAt
        if elapsed < Feed.VERIFY_WINDOW then return end
        local fresh = listHiveBeesWithStats()
        if fresh then
            local nowCell = nil
            for _, b in ipairs(fresh) do
                if b.x == Feed.pendingCell.x and b.y == Feed.pendingCell.y then nowCell = b; break end
            end
            if nowCell and nowCell.bond > (Feed.pendingCell.startingBond or 0) then
                Feed.failStreak = 0; Feed.pendingCell = nil
            else
                Feed.failStreak = Feed.failStreak + 1; Feed.pendingCell = nil
                if Feed.failStreak >= 2 then
                    Feed.pauseUntil = t + Feed.FAIL_PAUSE; Feed.failStreak = 0
                    setStatus("Auto Feed paused: bond not updating.", "error")
                end
            end
        else Feed.pendingCell = nil end
        return
    end
    if t - Feed.lastAttemptAt < CONFIG.FEED_INTERVAL then return end
    local bees = listHiveBeesWithStats()
    if not bees or #bees == 0 then return end
    local treats = refreshEggsCount("Treat")
    local moonCharms = refreshEggsCount("MoonCharm")
    local availableMoon = math.max(0, moonCharms - (State.keepMoonCharm or 0))
    local useTreats = State.feedTreats and treats >= CONFIG.FEED_TREAT_BATCH
    local useMoon = State.feedMoonCharm and availableMoon >= CONFIG.FEED_MOONCHARM_BATCH
    if not useTreats and not useMoon then return end
    local target = chooseFeedTarget(bees); if not target then return end
    local targetLvl = target.lvl
    local candidates = {}
    for _, b in ipairs(bees) do
        if b.lvl == targetLvl then candidates[#candidates+1] = b end
    end
    table.sort(candidates, function(a, b)
        if a.isEvent ~= b.isEvent then return a.isEvent end
        return a.bond < b.bond
    end)
    local chosen = candidates[1]; if not chosen then return end
    local key = chosen.x..","..chosen.y
    local cooldown = Feed.slotCooldowns[key]
    if cooldown and t < cooldown then return end
    Feed.lastAttemptAt = t
    Feed.pendingCell = {x=chosen.x, y=chosen.y, startingBond=chosen.bond}
    Feed.pendingStartedAt = t
    if useTreats then
        local ok, msg = feedCell(chosen, "Treat", CONFIG.FEED_TREAT_BATCH)
        if ok then setStatus(string.format("Feeding Treats x%d to %s Lv%d", CONFIG.FEED_TREAT_BATCH, chosen.beeType, chosen.lvl), "info")
        else
            Feed.pendingCell = nil; Feed.slotCooldowns[key] = t + 5
            Feed.failStreak = Feed.failStreak + 1
            setStatus("Feed failed: "..tostring(msg), "error")
        end
    elseif useMoon then
        local ok, msg = feedCell(chosen, "MoonCharm", CONFIG.FEED_MOONCHARM_BATCH)
        if ok then setStatus(string.format("Feeding Moon Charms x%d to %s Lv%d", CONFIG.FEED_MOONCHARM_BATCH, chosen.beeType, chosen.lvl), "info")
        else
            Feed.pendingCell = nil; Feed.slotCooldowns[key] = t + 5
            Feed.failStreak = Feed.failStreak + 1
            setStatus("Feed failed: "..tostring(msg), "error")
        end
    end
end

--=====================================================================
-- GEAR REQS CALCULATOR (blender-aware)
--=====================================================================
local GearReqs = {}
function GearReqs.activeCraftStatus()
    local state = Blender.getState()
    if not state or not state.Recipe then return nil end
    return {recipe=state.Recipe, count=state.Count or 0}
end
function GearReqs.craftReserve(itemInternalType)
    local act = GearReqs.activeCraftStatus()
    if not act then return 0 end
    if act.recipe == itemInternalType then return act.count end
    local rec = BlenderRecipes and BlenderRecipes.Get(act.recipe)
    if not rec then return 0 end
    for _, ing in ipairs(rec.Ingredients) do
        if ing.Type == itemInternalType then return ing.Amount * act.count end
    end
    return 0
end
function GearReqs.computeForGear(gear)
    local result = {}
    local act = GearReqs.activeCraftStatus()
    for _, req in ipairs(gear.requirements) do
        local t, amount = req[1], req[2]
        if t ~= HONEY then
            local internal = ITEM_TYPES[t] or t
            local cur = Inventory.get(internal) or 0
            local bucket = result[internal] or {have=0, need=0, missing=0, crafting=0}
            if act and act.recipe == internal then
                bucket.crafting = bucket.crafting + act.count
                bucket.have = bucket.have + cur
                bucket.need = bucket.need + amount
                bucket.missing = bucket.missing + math.max(0, amount - cur - bucket.crafting)
            else
                local reserved = 0
                if act then
                    local rec = BlenderRecipes and BlenderRecipes.Get(act.recipe)
                    if rec then
                        for _, ing in ipairs(rec.Ingredients) do
                            if ing.Type == internal then reserved = ing.Amount * act.count; break end
                        end
                    end
                end
                local available = math.max(0, cur - reserved)
                bucket.have = bucket.have + cur
                bucket.need = bucket.need + amount
                bucket.missing = bucket.missing + math.max(0, amount - available)
            end
            result[internal] = bucket
        end
    end
    return result
end
function GearReqs.computeAll()
    local perGear = {}
    local combinedNeed, combinedHave = {}, {}
    for _, gear in ipairs(GEARS) do
        local owned = Ownership.owns(gear)
        if not owned then
            local tbl = GearReqs.computeForGear(gear)
            perGear[gear.id] = tbl
            for internal, bucket in pairs(tbl) do
                combinedNeed[internal] = (combinedNeed[internal] or 0) + bucket.need
                combinedHave[internal] = math.max(combinedHave[internal] or 0, bucket.have)
            end
        else perGear[gear.id] = {} end
    end
    local combinedMissing = {}
    for internal, need in pairs(combinedNeed) do
        local have = combinedHave[internal] or 0
        local act = GearReqs.activeCraftStatus()
        local crafting = 0
        if act then
            if act.recipe == internal then crafting = act.count
            else
                local rec = BlenderRecipes and BlenderRecipes.Get(act.recipe)
                if rec then
                    for _, ing in ipairs(rec.Ingredients) do
                        if ing.Type == internal then crafting = ing.Amount * act.count; break end
                    end
                end
            end
        end
        combinedMissing[internal] = math.max(0, need - have - crafting)
    end
    return perGear, combinedMissing
end

--=====================================================================
-- AUTO CRAFT (gear priorities)
--=====================================================================
local GearCraft = {
    lastAttemptAt = 0, pendingRecipe = nil, pendingStartedAt = 0,
    failStreak = 0, pauseUntil = 0, COOLDOWN = 2, VERIFY_WINDOW = 4,
}
function GearCraft.findMissingForPriority()
    for _, gearId in ipairs(State.gearPriority) do
        local gear = findGear(gearId)
        if gear and not Ownership.owns(gear) then
            local result = GearReqs.computeForGear(gear)
            for internal, bucket in pairs(result) do
                if bucket.missing > 0 then
                    local rec = BlenderRecipes and BlenderRecipes.Get(internal)
                    if rec then
                        return {gearId=gearId, internal=internal, need=bucket.missing, have=bucket.have,
                            recipe=rec, crafting=bucket.crafting or 0}
                    end
                end
            end
        end
    end
    return nil
end
function GearCraft.canCraft(internal, count)
    local rec = BlenderRecipes and BlenderRecipes.Get(internal); if not rec then return false, "no recipe" end
    local act = GearReqs.activeCraftStatus()
    if act then return false, "active craft" end
    for _, ing in ipairs(rec.Ingredients) do
        local have = Inventory.get(ing.Type) or 0
        local need = ing.Amount * count
        if have < need then return false, "missing "..ing.Type end
    end
    return true
end
function GearCraft.tick()
    if not State.gearAutoCraft then return end
    if not Events or not BlenderRecipes then return end
    if _G.__TEST_SIMULATOR_INSTANCE ~= INSTANCE_ID then return end
    local t = os.clock()
    if t < GearCraft.pauseUntil then return end
    if GearCraft.pendingRecipe then
        if t - GearCraft.pendingStartedAt < GearCraft.VERIFY_WINDOW then return end
        local act = GearReqs.activeCraftStatus()
        if act and act.recipe == GearCraft.pendingRecipe then
            GearCraft.pendingStartedAt = t; return
        else GearCraft.pendingRecipe = nil end
    end
    local act = GearReqs.activeCraftStatus()
    if act then return end
    if t - GearCraft.lastAttemptAt < GearCraft.COOLDOWN then return end
    local plan = GearCraft.findMissingForPriority(); if not plan then return end
    if plan.crafting > 0 then return end
    local count = math.min(plan.need, CONFIG.MAX_BLENDER_COUNT)
    local ok, why = GearCraft.canCraft(plan.internal, count)
    if not ok then
        GearCraft.lastAttemptAt = t
        State.gearCraftStatus[plan.gearId] = "Cannot craft "..Recipe.display(plan.internal)..": "..why
        return
    end
    GearCraft.lastAttemptAt = t
    GearCraft.pendingRecipe = plan.internal
    GearCraft.pendingStartedAt = t
    local placed, msg = Blender.placeOrder(plan.internal, count)
    if not placed then
        GearCraft.pendingRecipe = nil
        GearCraft.failStreak = GearCraft.failStreak + 1
        if GearCraft.failStreak >= 3 then GearCraft.pauseUntil = t + 30; GearCraft.failStreak = 0 end
        setStatus("Auto Craft failed: "..tostring(msg), "error")
        return
    end
    State.gearCraftStatus[plan.gearId] = string.format("Crafting %d %s for %s",
        count, Recipe.display(plan.internal), plan.gearId)
    setStatus(string.format("Auto Craft: %d %s for %s", count, Recipe.display(plan.internal), plan.gearId), "info")
    GearCraft.failStreak = 0
end

--=====================================================================
-- AUTO BUY HIVE SLOTS
--=====================================================================
local HiveSlots = { lastAttemptAt = 0, lastSeenCount = nil, failStreak = 0, pauseUntil = 0, COOLDOWN = 1.5 }
local function readHiveSlotCount()
    local stats = Cache and Cache:Get(); if not stats then return nil end
    if type(stats.UnlockedCells) == "number" then return stats.UnlockedCells end
    if stats.Honeycomb then
        local n = 0
        for x = 1, 5 do
            local col = stats.Honeycomb["x"..x]
            if col then
                for y = 1, 10 do if col["y"..y] then n = n + 1 end end
            end
        end
        if n > 0 then return n end
    end
    return nil
end
local function fireHiveSlotPurchase()
    local e = ReplicatedStorage:FindFirstChild("Events"); if not e then return false, "Events folder missing" end
    local r = e:FindFirstChild("ItemPackageEvent"); if not r then return false, "ItemPackageEvent missing" end
    local payload = {Type="Hive Slot", Category="HiveSlot", Amount=1}
    if r:IsA("RemoteFunction") then
        local ok, res = pcall(function() return r:InvokeServer("Purchase", payload) end)
        if not ok then return false, tostring(res) end
        return true, "invoked"
    else
        local ok, err = pcall(function() r:FireServer("Purchase", payload) end)
        if not ok then return false, tostring(err) end
        return true, "fired"
    end
end
function HiveSlots.tick()
    if not State.autoHiveSlot then return end
    if not Cache then return end
    if _G.__TEST_SIMULATOR_INSTANCE ~= INSTANCE_ID then return end
    local t = os.clock()
    if t < HiveSlots.pauseUntil then return end
    local cur = readHiveSlotCount()
    if cur == nil then State.hiveSlotStatus = "Cannot read slot count"; return end
    State.hiveSlotCurrent = cur
    local target = tonumber(State.hiveSlotTarget) or 40
    if cur >= target then State.hiveSlotStatus = string.format("Reached %d/%d", cur, target); return end
    if t - HiveSlots.lastAttemptAt < HiveSlots.COOLDOWN then return end
    if HiveSlots.lastSeenCount ~= nil then
        if cur > HiveSlots.lastSeenCount then HiveSlots.failStreak = 0
        else
            HiveSlots.failStreak = HiveSlots.failStreak + 1
            if HiveSlots.failStreak >= 2 then
                HiveSlots.pauseUntil = t + 15; HiveSlots.failStreak = 0
                State.hiveSlotStatus = "Purchase not confirming - paused"; return
            end
        end
    end
    HiveSlots.lastSeenCount = cur
    HiveSlots.lastAttemptAt = t
    local ok, msg = fireHiveSlotPurchase()
    if ok then State.hiveSlotStatus = string.format("Buying slot (%d -> %d)", cur, target)
    else
        HiveSlots.failStreak = HiveSlots.failStreak + 1
        State.hiveSlotStatus = "Buy failed: "..tostring(msg)
        if HiveSlots.failStreak >= 3 then HiveSlots.pauseUntil = t + 30; HiveSlots.failStreak = 0 end
    end
end

--=====================================================================
-- UI INITIALIZATION
--=====================================================================
C = {
    bg=Color3.fromRGB(13,16,24), panel=Color3.fromRGB(22,27,38), panelAlt=Color3.fromRGB(30,37,51),
    stroke=Color3.fromRGB(48,59,79), text=Color3.fromRGB(237,241,249), muted=Color3.fromRGB(151,163,184),
    blue=Color3.fromRGB(83,145,255), green=Color3.fromRGB(62,190,126), gold=Color3.fromRGB(230,177,82),
    purple=Color3.fromRGB(157,122,235), red=Color3.fromRGB(220,86,96),
}
local FONT, FONT_MED, FONT_BOLD = Enum.Font.Gotham, Enum.Font.GothamMedium, Enum.Font.GothamBold
UI = {COLORS=C}

local playerGui = LocalPlayer:WaitForChild("PlayerGui")
local gui = new("ScreenGui", {Name="TestSimulator", ResetOnSpawn=false, IgnoreGuiInset=true,
    ZIndexBehavior=Enum.ZIndexBehavior.Sibling, DisplayOrder=100}, playerGui)
_G.__TEST_SIMULATOR_GUI = gui
local root = new("Frame", {Size=CONFIG.WINDOW_SIZE, Position=CONFIG.WINDOW_POSITION,
    BackgroundColor3=C.bg, BorderSizePixel=0, ClipsDescendants=true}, gui)
corner(root, 12); stroke(root, C.stroke, 1)
local uiScale = new("UIScale", {Scale=1}, root)
local titleBar = new("Frame", {Size=UDim2.new(1,0,0,CONFIG.TITLE_HEIGHT), BackgroundColor3=C.panel, BorderSizePixel=0}, root)
corner(titleBar, 12)
new("Frame", {Size=UDim2.new(1,0,0,12), Position=UDim2.new(0,0,1,-12),
    BackgroundColor3=C.panel, BorderSizePixel=0}, titleBar)
local titleDot = new("Frame", {Size=UDim2.fromOffset(9,9), Position=UDim2.fromOffset(15,14),
    BackgroundColor3=C.blue, BorderSizePixel=0}, titleBar)
corner(titleDot, 5)
new("TextLabel", {Size=UDim2.new(0,230,0,20), Position=UDim2.fromOffset(32,5), BackgroundTransparency=1,
    Text=CONFIG.HUB_NAME, TextColor3=C.text, Font=FONT_BOLD, TextSize=14,
    TextXAlignment=Enum.TextXAlignment.Left}, titleBar)
new("TextLabel", {Size=UDim2.new(0,280,0,14), Position=UDim2.fromOffset(32,22), BackgroundTransparency=1,
    Text="AUTOMATION CONTROL CENTER", TextColor3=C.muted, Font=FONT_MED, TextSize=8,
    TextXAlignment=Enum.TextXAlignment.Left}, titleBar)
local closeBtn = new("TextButton", {Size=UDim2.fromOffset(30,24), Position=UDim2.new(1,-38,0,7),
    BackgroundColor3=C.panelAlt, Text="×", TextColor3=C.text, Font=FONT_BOLD, TextSize=16,
    AutoButtonColor=false, BorderSizePixel=0}, titleBar)
corner(closeBtn, 6)
local minBtn = new("TextButton", {Size=UDim2.fromOffset(30,24), Position=UDim2.new(1,-74,0,7),
    BackgroundColor3=C.panelAlt, Text="−", TextColor3=C.text, Font=FONT_BOLD, TextSize=16,
    AutoButtonColor=false, BorderSizePixel=0}, titleBar)
corner(minBtn, 6)

local bodyHeight = CONFIG.WINDOW_SIZE.Y.Offset - CONFIG.TITLE_HEIGHT - CONFIG.STATUS_HEIGHT
local body = new("Frame", {Size=UDim2.new(1,0,0,bodyHeight), Position=UDim2.fromOffset(0,CONFIG.TITLE_HEIGHT),
    BackgroundTransparency=1}, root)
local sidebar = new("Frame", {Size=UDim2.new(0,CONFIG.SIDEBAR_WIDTH,1,0),
    BackgroundColor3=C.panel, BorderSizePixel=0}, body)
corner(sidebar, 10)
new("TextLabel", {Size=UDim2.new(1,-24,0,18), Position=UDim2.fromOffset(12,10),
    BackgroundTransparency=1, Text="FEATURES", TextColor3=C.muted, Font=FONT_BOLD, TextSize=9,
    TextXAlignment=Enum.TextXAlignment.Left}, sidebar)
local navList = new("ScrollingFrame", {Size=UDim2.new(1,-12,1,-40), Position=UDim2.fromOffset(6,34),
    BackgroundTransparency=1, BorderSizePixel=0, ScrollBarThickness=4, ScrollBarImageColor3=C.stroke,
    CanvasSize=UDim2.new(0,0,0,0), AutomaticCanvasSize=Enum.AutomaticSize.Y,
    ScrollingDirection=Enum.ScrollingDirection.Y, ScrollBarImageTransparency=0.15}, sidebar)
new("UIPadding", {PaddingTop=UDim.new(0,3), PaddingBottom=UDim.new(0,8),
    PaddingLeft=UDim.new(0,2), PaddingRight=UDim.new(0,5)}, navList)
new("UIListLayout", {Padding=UDim.new(0,5), SortOrder=Enum.SortOrder.LayoutOrder}, navList)

local contentWidth = CONFIG.WINDOW_SIZE.X.Offset - CONFIG.SIDEBAR_WIDTH - CONFIG.CONTENT_GAP - 12
local contentArea = new("Frame", {Size=UDim2.new(0,contentWidth,1,0),
    Position=UDim2.fromOffset(CONFIG.SIDEBAR_WIDTH+CONFIG.CONTENT_GAP,0),
    BackgroundTransparency=1, ClipsDescendants=true}, body)
local contentHeader = new("Frame", {Size=UDim2.new(1,0,0,42),
    BackgroundTransparency=1}, contentArea)
UI.pageTitleLabel = new("TextLabel", {Size=UDim2.new(1,0,0,22), Position=UDim2.fromOffset(2,0),
    BackgroundTransparency=1, Text="Dashboard", TextColor3=C.text, Font=FONT_BOLD, TextSize=17,
    TextXAlignment=Enum.TextXAlignment.Left}, contentHeader)
UI.pageHintLabel = new("TextLabel", {Size=UDim2.new(1,0,0,14), Position=UDim2.fromOffset(3,23),
    BackgroundTransparency=1, Text="Live overview and feature status", TextColor3=C.muted,
    Font=FONT, TextSize=9, TextXAlignment=Enum.TextXAlignment.Left}, contentHeader)
local contentViewport = new("Frame", {Size=UDim2.new(1,0,1,-46), Position=UDim2.fromOffset(0,46),
    BackgroundTransparency=1, ClipsDescendants=true}, contentArea)

local statusBar = new("Frame", {Size=UDim2.new(1,0,0,CONFIG.STATUS_HEIGHT),
    Position=UDim2.new(0,0,1,-CONFIG.STATUS_HEIGHT), BackgroundColor3=C.panel, BorderSizePixel=0}, root)
corner(statusBar, 10)
new("Frame", {Size=UDim2.new(1,0,0,1), BackgroundColor3=C.stroke, BorderSizePixel=0}, statusBar)
UI.statusLabel = new("TextLabel", {Size=UDim2.new(1,-24,1,-1), Position=UDim2.fromOffset(12,1),
    BackgroundTransparency=1, Text="Initializing...", TextColor3=C.muted, Font=FONT_MED, TextSize=10,
    TextXAlignment=Enum.TextXAlignment.Left, TextTruncate=Enum.TextTruncate.AtEnd}, statusBar)

local loadingScreen = new("Frame", {Size=UDim2.new(1,0,1,0), BackgroundColor3=C.bg,
    BorderSizePixel=0, ZIndex=50}, body)
corner(loadingScreen, 10)
new("TextLabel", {Size=UDim2.new(1,0,0,24), Position=UDim2.fromOffset(0,180), BackgroundTransparency=1,
    Text="Test Simulator", TextColor3=C.text, Font=FONT_BOLD, TextSize=20, ZIndex=51}, loadingScreen)
local loadingStatus = new("TextLabel", {Size=UDim2.new(1,0,0,18), Position=UDim2.fromOffset(0,210),
    BackgroundTransparency=1, Text="Initializing interface...", TextColor3=C.muted,
    Font=FONT, TextSize=11, ZIndex=51}, loadingScreen)
local loadingBarBg = new("Frame", {Size=UDim2.fromOffset(240,5), Position=UDim2.new(0.5,-120,0,242),
    BackgroundColor3=C.panelAlt, BorderSizePixel=0, ZIndex=51}, loadingScreen)
corner(loadingBarBg, 3)
local loadingBarFill = new("Frame", {Size=UDim2.new(0,0,1,0), BackgroundColor3=C.blue,
    BorderSizePixel=0, ZIndex=52}, loadingBarBg)
corner(loadingBarFill, 3)
local function setLoadingProgress(text, progress)
    if loadingStatus then loadingStatus.Text = text end
    if loadingBarFill and progress then
        TweenService:Create(loadingBarFill, TweenInfo.new(0.2, Enum.EasingStyle.Quad),
            {Size=UDim2.new(progress,0,1,0)}):Play()
    end
end

--=====================================================================
-- SAVE SYSTEM
--=====================================================================
local SaveSystem = {}
local SAVE_VERSION = 1
local SAVE_FOLDER = "TestSimulator"
local fsWrite, fsRead, fsIsFile, fsMakeFolder, fsIsFolder
pcall(function() fsWrite = writefile end)
pcall(function() fsRead = readfile end)
pcall(function() fsIsFile = isfile end)
pcall(function() fsMakeFolder = makefolder end)
pcall(function() fsIsFolder = isfolder end)
function SaveSystem.isSupported() return type(fsWrite) == "function" and type(fsRead) == "function" end
function SaveSystem.getPath()
    local u = LocalPlayer.Name; if not u or u == "" then u = "UnknownUser" end
    return SAVE_FOLDER.."/"..u:gsub("[^%w_%-]","_")..".json"
end
local function ensureFolder()
    if fsIsFolder then local ok, r = pcall(fsIsFolder, SAVE_FOLDER); if ok and r then return true end end
    if fsMakeFolder then
        pcall(fsMakeFolder, SAVE_FOLDER)
        if fsIsFolder then local ok, r = pcall(fsIsFolder, SAVE_FOLDER); if ok and r then return true end end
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
    ensureFolder(); local path = SaveSystem.getPath()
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
    local data = {version=SAVE_VERSION, savedAt=os.time(),
        autoBuyRJ={DiamondMask=State.autoBuyRJ.DiamondMask==true, PetalBelt=State.autoBuyRJ.PetalBelt==true,
            CrimsonGuard=State.autoBuyRJ.CrimsonGuard==true, CobaltGuard=State.autoBuyRJ.CobaltGuard==true},
        autoBuyDiamondEgg=State.autoBuyDiamondEgg==true, autoMagicBean=State.autoMagicBean==true,
        autoFieldDice=State.autoFieldDice==true, autoSpeedUp=State.autoSpeedUp==true,
        feedTreats=State.feedTreats==true, feedMoonCharm=State.feedMoonCharm==true,
        keepMoonCharm=State.keepMoonCharm, gearAutoCraft=State.gearAutoCraft==true,
        gearPriority=State.gearPriority, autoHiveSlot=State.autoHiveSlot==true,
        hiveSlotTarget=State.hiveSlotTarget,
        selectedRJ=State.selectedRJ, selectedTicket=State.selectedTicket,
        recipeIndex=State.recipeIndex, recipeQty=State.recipeQty, blenderQty=State.blenderQty,
        windowPos={x=root and root.Position.X.Offset or 128, y=root and root.Position.Y.Offset or 139}}
    local okE, encoded = pcall(function() return HttpService:JSONEncode(data) end)
    if not okE or type(encoded) ~= "string" then return false end
    return pcall(fsWrite, SaveSystem.getPath(), encoded) == true
end
function SaveSystem.applyToState(data)
    if type(data) ~= "table" then return end
    if type(data.autoBuyRJ) == "table" then
        for id in pairs(State.autoBuyRJ) do
            if type(data.autoBuyRJ[id]) == "boolean" then State.autoBuyRJ[id] = data.autoBuyRJ[id] end
        end
    end
    if type(data.autoBuyDiamondEgg) == "boolean" then State.autoBuyDiamondEgg = data.autoBuyDiamondEgg end
    if type(data.autoMagicBean) == "boolean" then State.autoMagicBean = data.autoMagicBean end
    if type(data.autoFieldDice) == "boolean" then State.autoFieldDice = data.autoFieldDice end
    if type(data.autoSpeedUp) == "boolean" then State.autoSpeedUp = data.autoSpeedUp end
    if type(data.feedTreats) == "boolean" then State.feedTreats = data.feedTreats end
    if type(data.feedMoonCharm) == "boolean" then State.feedMoonCharm = data.feedMoonCharm end
    if type(data.keepMoonCharm) == "number" and data.keepMoonCharm >= 0 then State.keepMoonCharm = math.floor(data.keepMoonCharm) end
    if type(data.gearAutoCraft) == "boolean" then State.gearAutoCraft = data.gearAutoCraft end
    if type(data.gearPriority) == "table" then
        local seen, arr = {}, {}
        for _, id in ipairs(data.gearPriority) do
            if findGear(id) and not seen[id] then seen[id] = true; arr[#arr+1] = id end
        end
        for _, g in ipairs(GEARS) do if not seen[g.id] then arr[#arr+1] = g.id end end
        State.gearPriority = arr
    end
    if type(data.autoHiveSlot) == "boolean" then State.autoHiveSlot = data.autoHiveSlot end
    if type(data.hiveSlotTarget) == "number" and data.hiveSlotTarget >= 1 and data.hiveSlotTarget <= 50 then
        State.hiveSlotTarget = math.floor(data.hiveSlotTarget)
    end
    local rj = validateAmount(data.selectedRJ, CONFIG.ROYAL_JELLY_AMOUNTS); if rj then State.selectedRJ = rj end
    local tk = validateAmount(data.selectedTicket, CONFIG.TICKET_AMOUNTS); if tk then State.selectedTicket = tk end
    if type(data.recipeIndex) == "number" and data.recipeIndex >= 1 and data.recipeIndex <= #RECIPE_TYPES then
        State.recipeIndex = data.recipeIndex
    end
    if type(data.recipeQty) == "number" and data.recipeQty >= 1 then State.recipeQty = data.recipeQty end
    if type(data.blenderQty) == "number" and data.blenderQty >= 1 then State.blenderQty = data.blenderQty end
end
function SaveSystem.applyWindowPos(data)
    if type(data) ~= "table" or type(data.windowPos) ~= "table" or not root then return end
    local x, y = tonumber(data.windowPos.x), tonumber(data.windowPos.y)
    if x and y and x == x and y == y then
        x, y = clampWindowPosition(x, y); root.Position = UDim2.fromOffset(math.floor(x), math.floor(y))
    end
end
local saveDebounceToken = 0; local uiReady = false
local function requestSave()
    if not uiReady then return end
    saveDebounceToken = saveDebounceToken + 1; local token = saveDebounceToken
    task.delay(0.5, function() if token == saveDebounceToken then SaveSystem.save() end end)
end

if #State.gearPriority == 0 then
    for _, g in ipairs(GEARS) do State.gearPriority[#State.gearPriority+1] = g.id end
end

local loadedCfg = nil
pcall(function() loadedCfg = SaveSystem.load() end)
if loadedCfg then pcall(function() SaveSystem.applyToState(loadedCfg) end) end

--=====================================================================
-- WIDGET MAKERS
--=====================================================================
local function makePage(name)
    local page = new("ScrollingFrame", {Name=name, Size=UDim2.fromScale(1,1),
        BackgroundTransparency=1, BorderSizePixel=0, ScrollBarThickness=5,
        ScrollBarImageColor3=C.stroke, ScrollingDirection=Enum.ScrollingDirection.Y,
        ScrollingEnabled=true, ClipsDescendants=true, CanvasSize=UDim2.new(0,0,0,0),
        AutomaticCanvasSize=Enum.AutomaticSize.Y, Visible=false}, contentViewport)
    new("UIPadding", {PaddingTop=UDim.new(0,4), PaddingBottom=UDim.new(0,12),
        PaddingLeft=UDim.new(0,2), PaddingRight=UDim.new(0,10)}, page)
    new("UIListLayout", {Padding=UDim.new(0,9), SortOrder=Enum.SortOrder.LayoutOrder}, page)
    return page
end
local function makeSection(parent, title, height, order)
    local f = new("Frame", {Size=UDim2.new(1,0,0,height or 90), BackgroundColor3=C.panel,
        BorderSizePixel=0, LayoutOrder=order or 0}, parent)
    corner(f, 10); stroke(f, C.stroke, 1)
    new("Frame", {Size=UDim2.new(0,3,1,-18), Position=UDim2.fromOffset(0,9),
        BackgroundColor3=C.blue, BorderSizePixel=0}, f)
    if title then
        new("TextLabel", {Size=UDim2.new(1,-22,0,16), Position=UDim2.fromOffset(12,6),
            BackgroundTransparency=1, Text=title, TextColor3=C.text, Font=FONT_BOLD, TextSize=10,
            TextXAlignment=Enum.TextXAlignment.Left}, f)
    end
    return f
end
local function makeButton(parent, text, size, color, textColor)
    local b = new("TextButton", {Size=size or UDim2.fromOffset(72,26),
        BackgroundColor3=color or C.panelAlt, Text=text, TextColor3=textColor or C.text,
        Font=FONT_MED, TextSize=11, AutoButtonColor=false, BorderSizePixel=0}, parent)
    corner(b, 7); stroke(b, C.stroke, 1); return b
end
local function makeToggle(parent, label, initial, onChange, order)
    local row = new("Frame", {Size=UDim2.new(1,-16,0,28), BackgroundTransparency=1, LayoutOrder=order or 0}, parent)
    local state = initial == true
    local btn = makeButton(row, state and "ON" or "OFF", UDim2.fromOffset(52,23), state and C.green or C.panelAlt)
    btn.Position = UDim2.fromOffset(0,2)
    local lbl = new("TextLabel", {Size=UDim2.new(1,-64,1,0), Position=UDim2.fromOffset(60,0),
        BackgroundTransparency=1, Text=label, TextColor3=C.text, Font=FONT, TextSize=11,
        TextXAlignment=Enum.TextXAlignment.Left, TextTruncate=Enum.TextTruncate.AtEnd}, row)
    btn.MouseButton1Click:Connect(function()
        state = not state
        btn.Text = state and "ON" or "OFF"
        btn.BackgroundColor3 = state and C.green or C.panelAlt
        if onChange then onChange(state) end
        requestSave()
    end)
    return row, function(v)
        state = v == true; btn.Text = state and "ON" or "OFF"
        btn.BackgroundColor3 = state and C.green or C.panelAlt
    end
end
local function statCard(parent, label, accent, order)
    local card = new("Frame", {Size=UDim2.new(1,-4,0,58), BackgroundColor3=C.panelAlt,
        BorderSizePixel=0, LayoutOrder=order or 0}, parent)
    corner(card, 8); stroke(card, C.stroke, 1)
    new("Frame", {Size=UDim2.new(0,3,0,26), Position=UDim2.fromOffset(0,12),
        BackgroundColor3=accent, BorderSizePixel=0}, card)
    new("TextLabel", {Size=UDim2.new(1,-16,0,12), Position=UDim2.fromOffset(10,6),
        BackgroundTransparency=1, Text=label, TextColor3=C.muted, Font=FONT, TextSize=9,
        TextXAlignment=Enum.TextXAlignment.Left}, card)
    return new("TextLabel", {Size=UDim2.new(1,-16,0,20), Position=UDim2.fromOffset(10,20),
        BackgroundTransparency=1, Text="Unavailable", TextColor3=C.text, Font=FONT_BOLD,
        TextSize=14, TextXAlignment=Enum.TextXAlignment.Left, TextTruncate=Enum.TextTruncate.AtEnd}, card)
end
local function toyCard(parent, label, accent, order)
    local card = new("Frame", {Size=UDim2.new(1,-4,0,58), BackgroundColor3=C.panelAlt,
        BorderSizePixel=0, LayoutOrder=order or 0}, parent)
    corner(card, 8); stroke(card, C.stroke, 1)
    new("Frame", {Size=UDim2.new(0,3,0,26), Position=UDim2.fromOffset(0,12),
        BackgroundColor3=accent, BorderSizePixel=0}, card)
    new("TextLabel", {Size=UDim2.new(1,-16,0,12), Position=UDim2.fromOffset(10,5),
        BackgroundTransparency=1, Text=label, TextColor3=C.muted, Font=FONT, TextSize=9,
        TextXAlignment=Enum.TextXAlignment.Left}, card)
    local s = new("TextLabel", {Size=UDim2.new(1,-16,0,16), Position=UDim2.fromOffset(10,17),
        BackgroundTransparency=1, Text="Checking...", TextColor3=C.text, Font=FONT_BOLD,
        TextSize=11, TextXAlignment=Enum.TextXAlignment.Left, TextTruncate=Enum.TextTruncate.AtEnd}, card)
    local d = new("TextLabel", {Size=UDim2.new(1,-16,0,12), Position=UDim2.fromOffset(10,32),
        BackgroundTransparency=1, Text="-", TextColor3=C.muted, Font=FONT, TextSize=8,
        TextXAlignment=Enum.TextXAlignment.Left, TextTruncate=Enum.TextTruncate.AtEnd}, card)
    return s, d
end

--=====================================================================
-- PAGE BUILDERS
--=====================================================================
local Pages = {}
local NavButtons = {}

local function buildDashboard()
    local page = makePage("Dashboard")
    local grid = new("Frame", {Size=UDim2.new(1,0,0,0), AutomaticSize=Enum.AutomaticSize.Y,
        BackgroundTransparency=1, LayoutOrder=1}, page)
    new("UIGridLayout", {CellSize=UDim2.new(1/3,-7,0,58), CellPadding=UDim2.fromOffset(8,8),
        SortOrder=Enum.SortOrder.LayoutOrder}, grid)
    local honeyVal = statCard(grid, "CURRENT HONEY", C.gold, 1)
    local ticketVal = statCard(grid, "TICKETS", C.blue, 2)
    local beeVal = statCard(grid, "BEE COUNT", C.green, 3)
    local hiveVal = statCard(grid, "HIVE", C.purple, 4)
    local giftedVal = statCard(grid, "GIFTED TYPES", C.gold, 5)
    local glueStateLbl, glueDetailLbl = toyCard(grid, "GLUE DISPENSER", C.purple, 6)
    local wealthStateLbl, wealthDetailLbl = toyCard(grid, "WEALTH CLOCK", C.gold, 7)
    local function applyToyLabels(st, sLbl, dLbl)
        local kind = st.lastState or "unknown"
        local tMap = {available="Available",cooldown="On Cooldown",requirements="Not Available",
            unable="Unable to Verify",firing="Confirming...",error="Error",unknown="Checking..."}
        local cMap = {available=C.green,cooldown=C.gold,requirements=C.muted,
            unable=C.red,firing=C.blue,error=C.red,unknown=C.muted}
        sLbl.Text = tMap[kind] or "Checking..."
        sLbl.TextColor3 = cMap[kind] or C.muted
        dLbl.Text = st.lastDetail or "-"
    end
    local sys = makeSection(page, "SYSTEM STATUS", 158, 2)
    local invLbl = new("TextLabel", {Size=UDim2.new(1,-16,0,14), Position=UDim2.fromOffset(8,24),
        BackgroundTransparency=1, Text="Inventory: loading...", TextColor3=C.muted, Font=FONT,
        TextSize=10, TextXAlignment=Enum.TextXAlignment.Left, TextTruncate=Enum.TextTruncate.AtEnd}, sys)
    local autoLbl = new("TextLabel", {Size=UDim2.new(1,-16,0,14), Position=UDim2.fromOffset(8,40),
        BackgroundTransparency=1, Text="Auto Buy: 0/9 ON", TextColor3=C.muted, Font=FONT,
        TextSize=10, TextXAlignment=Enum.TextXAlignment.Left}, sys)
    local condLbl = new("TextLabel", {Size=UDim2.new(1,-16,0,14), Position=UDim2.fromOffset(8,56),
        BackgroundTransparency=1, Text="Condenser: idle", TextColor3=C.muted, Font=FONT,
        TextSize=10, TextXAlignment=Enum.TextXAlignment.Left, TextTruncate=Enum.TextTruncate.AtEnd}, sys)
    -- Auto Fill status labels
    local autoFillLbl = new("TextLabel", {Size=UDim2.new(1,-16,0,14), Position=UDim2.fromOffset(8,72),
        BackgroundTransparency=1, Text="Auto Fill: OFF", TextColor3=C.muted, Font=FONT,
        TextSize=10, TextXAlignment=Enum.TextXAlignment.Left}, sys)
    local honeyLbl = new("TextLabel", {Size=UDim2.new(1,-16,0,14), Position=UDim2.fromOffset(8,88),
        BackgroundTransparency=1, Text="Honey: -", TextColor3=C.muted, Font=FONT,
        TextSize=10, TextXAlignment=Enum.TextXAlignment.Left}, sys)
    local basicLbl = new("TextLabel", {Size=UDim2.new(1,-16,0,14), Position=UDim2.fromOffset(8,104),
        BackgroundTransparency=1, Text="Basic Eggs: -", TextColor3=C.muted, Font=FONT,
        TextSize=10, TextXAlignment=Enum.TextXAlignment.Left}, sys)
    local silverLbl = new("TextLabel", {Size=UDim2.new(1,-16,0,14), Position=UDim2.fromOffset(8,120),
        BackgroundTransparency=1, Text="Silver Eggs: -", TextColor3=C.muted, Font=FONT,
        TextSize=10, TextXAlignment=Enum.TextXAlignment.Left}, sys)
    local goldenLbl = new("TextLabel", {Size=UDim2.new(1,-16,0,14), Position=UDim2.fromOffset(8,136),
        BackgroundTransparency=1, Text="Golden Eggs: -", TextColor3=C.muted, Font=FONT,
        TextSize=10, TextXAlignment=Enum.TextXAlignment.Left}, sys)
    Pages.Dashboard = {frame=page, update=function()
        local h = getCurrentHoney()
        honeyVal.Text = h and formatExact(h) or "Unavailable"
        honeyVal.TextColor3 = h and C.text or C.muted
        local tickets = Inventory.get("Ticket")
        ticketVal.Text = tickets and formatExact(tickets) or "Unavailable"
        ticketVal.TextColor3 = tickets and C.text or C.muted
        local beeCount
        if StatTools and Cache and Cache:Get() then pcall(function() beeCount = StatTools.CountBees(Cache:Get()) end) end
        beeVal.Text = beeCount and formatExact(beeCount) or "Unavailable"
        hiveVal.Text = beeCount and (formatExact(beeCount).." / 50") or "5 x 10"
        local gifted = getGiftedTypesDiscovered()
        if gifted then
            giftedVal.Text = string.format("%s / %d", formatExact(gifted), CONFIG.GIFTED_TYPES_TOTAL)
            giftedVal.TextColor3 = (gifted >= CONFIG.GIFTED_TYPES_TOTAL) and C.green or C.text
        else giftedVal.Text = "Unavailable"; giftedVal.TextColor3 = C.muted end
        -- Auto Fill status
        autoFillLbl.Text = State.autoFillEnabled and "Auto Fill: ON" or "Auto Fill: OFF"
        autoFillLbl.TextColor3 = State.autoFillEnabled and C.green or C.muted
        honeyLbl.Text = "Honey: "..formatExact(State.autoFillHoney)
        honeyLbl.TextColor3 = State.autoFillHoney >= CONFIG.AUTO_FILL_HONEY_THRESHOLD and C.green or C.text
        basicLbl.Text = "Basic Eggs: "..formatExact(State.autoFillBasicCount)
        basicLbl.TextColor3 = C.text
        silverLbl.Text = "Silver Eggs: "..formatExact(State.autoFillSilverCount)
        silverLbl.TextColor3 = C.text
        goldenLbl.Text = "Golden Eggs: "..formatExact(State.autoFillGoldenCount)
        goldenLbl.TextColor3 = C.text
        applyToyLabels(Toys["Glue Dispenser"], glueStateLbl, glueDetailLbl)
        applyToyLabels(Toys["Wealth Clock"], wealthStateLbl, wealthDetailLbl)
        invLbl.Text = Inventory.isAvailable() and "Inventory: connected" or "Inventory: unavailable"
        invLbl.TextColor3 = Inventory.isAvailable() and C.green or C.gold
        local n = countOnToggles()
        autoLbl.Text = string.format("Automations enabled: %d", n)
        autoLbl.TextColor3 = n > 0 and C.green or C.muted
        local dm = findGear("DiamondMask"); local dmOwned = dm and Ownership.owns(dm) or false
        local nectar = getComfortingNectarRemainingSeconds()
        if State.autoBuyRJ.DiamondMask and not dmOwned
            and (Inventory.get("ComfortingVial") or 0) < 1
            and nectar and nectar >= Condenser.MIN_NECTAR_SECS then
            condLbl.Text = string.format("Condenser armed: %.1fh nectar", nectar/3600); condLbl.TextColor3 = C.gold
        else condLbl.Text = "Condenser: idle"; condLbl.TextColor3 = C.muted end
    end}
end

local function buildRoyalJelly()
    local page = makePage("RoyalJelly")
    local sec = makeSection(page, "ROYAL JELLY", 158, 1)
    local curLbl = new("TextLabel", {Size=UDim2.new(1,-16,0,16), Position=UDim2.fromOffset(8,26),
        BackgroundTransparency=1, Text="In inventory: Unavailable", TextColor3=C.text, Font=FONT,
        TextSize=11, TextXAlignment=Enum.TextXAlignment.Left}, sec)
    local row = new("Frame", {Size=UDim2.new(1,-16,0,24), Position=UDim2.fromOffset(8,46), BackgroundTransparency=1}, sec)
    new("UIListLayout", {FillDirection=Enum.FillDirection.Horizontal, Padding=UDim.new(0,4)}, row)
    local amountBtns = {}
    for i, amt in ipairs(CONFIG.ROYAL_JELLY_AMOUNTS) do
        local b = makeButton(row, formatExact(amt), UDim2.fromOffset(50,22), C.panelAlt)
        b.LayoutOrder = i; amountBtns[amt] = b
        b.MouseButton1Click:Connect(function()
            State.selectedRJ = amt
            for a, bb in pairs(amountBtns) do bb.BackgroundColor3 = (a==amt) and C.blue or C.panelAlt end
            requestSave()
        end)
    end
    local buy = makeButton(sec, "Purchase Royal Jelly", UDim2.fromOffset(140,24), C.blue, Color3.new(1,1,1))
    buy.Position = UDim2.fromOffset(8,78)
    buy.MouseButton1Click:Connect(function()
        if State.selectedRJ > CONFIG.MAX_AMOUNT then setStatus("Amount exceeds MAX_AMOUNT.", "error"); return end
        local ok, msg = Network.purchase("Royal Jelly", "RoyalJelly", State.selectedRJ)
        setStatus(ok and string.format("RJ: requesting %d", State.selectedRJ) or ("RJ failed: "..tostring(msg)),
            ok and "info" or "error")
    end)
    Pages.RoyalJelly = {frame=page, update=function()
        local qty = Inventory.get("RoyalJelly")
        curLbl.Text = "In inventory: "..(qty and formatExact(qty) or "Unavailable")
        curLbl.TextColor3 = qty and C.text or C.muted
        for a, bb in pairs(amountBtns) do bb.BackgroundColor3 = (a==State.selectedRJ) and C.blue or C.panelAlt end
    end}
end

local function buildEggs()
    local page = makePage("Eggs")
    local sec = makeSection(page, "EGGS (TICKETS)", 40 + #EGGS*30, 1)
    local rows = {}
    for i, egg in ipairs(EGGS) do
        local y = 24 + (i-1)*30
        local rf = new("Frame", {Size=UDim2.new(1,-16,0,26), Position=UDim2.fromOffset(8,y),
            BackgroundColor3=C.panelAlt, BorderSizePixel=0}, sec)
        corner(rf, 6)
        new("TextLabel", {Size=UDim2.fromOffset(110,26), Position=UDim2.fromOffset(8,0),
            BackgroundTransparency=1, Text=egg.name, TextColor3=C.text, Font=FONT_MED,
            TextSize=10, TextXAlignment=Enum.TextXAlignment.Left}, rf)
        new("TextLabel", {Size=UDim2.fromOffset(90,26), Position=UDim2.fromOffset(120,0),
            BackgroundTransparency=1, Text=formatExact(egg.cost).." tkts", TextColor3=C.muted, Font=FONT,
            TextSize=9, TextXAlignment=Enum.TextXAlignment.Left}, rf)
        local qtyLbl = new("TextLabel", {Size=UDim2.fromOffset(80,26), Position=UDim2.fromOffset(210,0),
            BackgroundTransparency=1, Text="-", TextColor3=C.muted, Font=FONT, TextSize=9,
            TextXAlignment=Enum.TextXAlignment.Left}, rf)
        local b = makeButton(rf, "Buy", UDim2.new(0,50,0,20), C.blue, Color3.new(1,1,1))
        b.Position = UDim2.new(1,-58,0,3)
        b.MouseButton1Click:Connect(function()
            local ok, msg = Network.purchase(egg.name, egg.typeId, 1)
            setStatus(ok and (egg.name..": requesting 1") or (egg.name.." failed: "..tostring(msg)),
                ok and "info" or "error")
        end)
        rows[egg.key] = {qty=qtyLbl}
    end
    Pages.Eggs = {frame=page, update=function()
        for _, egg in ipairs(EGGS) do
            local e = rows[egg.key]; local qty = Inventory.get(egg.typeId)
            e.qty.Text = qty and ("x"..formatExact(qty)) or "Unavailable"
            e.qty.TextColor3 = qty and C.text or C.muted
        end
    end}
end

local function buildBlender()
    local page = makePage("Blender")
    local sel = makeSection(page, "RECIPE SELECTION", 78, 1)
    local nameLbl = new("TextLabel", {Size=UDim2.new(0,180,0,22), Position=UDim2.fromOffset(8,26),
        BackgroundColor3=C.panelAlt, Text="-", TextColor3=C.text, Font=FONT_MED, TextSize=11, BorderSizePixel=0}, sel)
    corner(nameLbl, 5)
    local prev = makeButton(sel, "<", UDim2.fromOffset(28,22), C.panelAlt); prev.Position = UDim2.fromOffset(194,26)
    local nextB = makeButton(sel, ">", UDim2.fromOffset(28,22), C.panelAlt); nextB.Position = UDim2.fromOffset(226,26)
    local qsec = makeSection(page, "QUANTITY & ORDER", 70, 2)
    local qtyBox = new("TextBox", {Size=UDim2.fromOffset(80,22), Position=UDim2.fromOffset(8,26),
        BackgroundColor3=C.panelAlt, Text=tostring(State.blenderQty), TextColor3=C.text, Font=FONT_MED,
        TextSize=11, BorderSizePixel=0, ClearTextOnFocus=false, TextXAlignment=Enum.TextXAlignment.Center}, qsec)
    corner(qtyBox, 5); stroke(qtyBox, C.stroke, 1)
    local minus = makeButton(qsec, "-", UDim2.fromOffset(24,22), C.panelAlt); minus.Position = UDim2.fromOffset(94,26)
    local plus = makeButton(qsec, "+", UDim2.fromOffset(24,22), C.panelAlt); plus.Position = UDim2.fromOffset(122,26)
    local place = makeButton(qsec, "Place Order", UDim2.fromOffset(110,22), C.blue, Color3.new(1,1,1))
    place.Position = UDim2.fromOffset(160,26)
    local reqSec = makeSection(page, "INGREDIENTS", 0, 3)
    reqSec.AutomaticSize = Enum.AutomaticSize.Y
    new("UIPadding", {PaddingBottom=UDim.new(0,6)}, reqSec)
    local reqList = new("Frame", {Size=UDim2.new(1,-16,0,0), Position=UDim2.fromOffset(8,24),
        BackgroundTransparency=1, AutomaticSize=Enum.AutomaticSize.Y}, reqSec)
    new("UIListLayout", {Padding=UDim.new(0,2)}, reqList)
    local stSec = makeSection(page, "STATUS", 130, 4)
    local stLbl = new("TextLabel", {Size=UDim2.new(1,-16,0,16), Position=UDim2.fromOffset(8,24),
        BackgroundTransparency=1, Text="No active crafting.", TextColor3=C.muted, Font=FONT,
        TextSize=10, TextXAlignment=Enum.TextXAlignment.Left}, stSec)
    local costLbl = new("TextLabel", {Size=UDim2.new(1,-16,0,16), Position=UDim2.fromOffset(8,42),
        BackgroundTransparency=1, Text="Speed-up: -", TextColor3=C.muted, Font=FONT,
        TextSize=10, TextXAlignment=Enum.TextXAlignment.Left}, stSec)
    local endBtn = makeButton(stSec, "End Crafting", UDim2.fromOffset(90,22), C.panelAlt); endBtn.Position = UDim2.fromOffset(8,68)
    local speedBtn = makeButton(stSec, "Speed Up", UDim2.fromOffset(80,22), C.panelAlt); speedBtn.Position = UDim2.fromOffset(104,68)
    local speedAutoBtn = makeButton(stSec, "Auto Speed Up: OFF", UDim2.fromOffset(110,22), C.panelAlt)
    speedAutoBtn.Position = UDim2.fromOffset(190,68)
    local function refreshRecipe()
        local internal = RECIPE_TYPES[State.recipeIndex]
        nameLbl.Text = Recipe.display(internal)
        for _, ch in ipairs(reqList:GetChildren()) do
            if ch:IsA("TextLabel") then ch:Destroy() end
        end
        local rec = BlenderRecipes and BlenderRecipes.Get(internal)
        if rec and type(rec.Ingredients) == "table" then
            for i, ing in ipairs(rec.Ingredients) do
                local have = Inventory.get(ing.Type) or 0
                local need = ing.Amount * State.blenderQty
                local ok = have >= need
                new("TextLabel", {Size=UDim2.new(1,0,0,12), BackgroundTransparency=1,
                    Text=string.format("%s: %d / %d", Recipe.display(ing.Type), have, need),
                    TextColor3 = ok and C.green or C.red, Font=FONT, TextSize=9,
                    TextXAlignment=Enum.TextXAlignment.Left, LayoutOrder=i}, reqList)
            end
        end
    end
    prev.MouseButton1Click:Connect(function()
        State.recipeIndex = math.max(1, State.recipeIndex - 1); refreshRecipe(); requestSave()
    end)
    nextB.MouseButton1Click:Connect(function()
        State.recipeIndex = math.min(#RECIPE_TYPES, State.recipeIndex + 1); refreshRecipe(); requestSave()
    end)
    minus.MouseButton1Click:Connect(function()
        State.blenderQty = math.max(1, (tonumber(State.blenderQty) or 1) - 1)
        qtyBox.Text = tostring(State.blenderQty); refreshRecipe(); requestSave()
    end)
    plus.MouseButton1Click:Connect(function()
        State.blenderQty = math.min(CONFIG.MAX_BLENDER_COUNT, (tonumber(State.blenderQty) or 1) + 1)
        qtyBox.Text = tostring(State.blenderQty); refreshRecipe(); requestSave()
    end)
    qtyBox.FocusLost:Connect(function()
        local n = tonumber(qtyBox.Text) or 1
        State.blenderQty = math.clamp(math.floor(n), 1, CONFIG.MAX_BLENDER_COUNT)
        qtyBox.Text = tostring(State.blenderQty); refreshRecipe(); requestSave()
    end)
    place.MouseButton1Click:Connect(function()
        local internal = RECIPE_TYPES[State.recipeIndex]
        if not internal then setStatus("No recipe selected", "error"); return end
        local ok, msg = Blender.placeOrder(internal, State.blenderQty)
        setStatus(ok and ("Blender: "..msg) or ("Blender failed: "..tostring(msg)), ok and "info" or "error")
        refreshRecipe()
    end)
    endBtn.MouseButton1Click:Connect(function()
        local ok, msg = Blender.stopOrder()
        setStatus(ok and ("Blender: "..msg) or ("Stop failed: "..tostring(msg)), ok and "info" or "error")
    end)
    speedBtn.MouseButton1Click:Connect(function()
        local ok, msg = Blender.speedUp()
        setStatus(ok and ("Blender: "..msg) or ("Speed-up failed: "..tostring(msg)), ok and "info" or "error")
    end)
    local function applySpeedAuto()
        speedAutoBtn.Text = State.autoSpeedUp and "Auto Speed Up: ON" or "Auto Speed Up: OFF"
        speedAutoBtn.BackgroundColor3 = State.autoSpeedUp and C.green or C.panelAlt
    end
    speedAutoBtn.MouseButton1Click:Connect(function()
        State.autoSpeedUp = not State.autoSpeedUp; applySpeedAuto(); requestSave()
    end)
    applySpeedAuto(); refreshRecipe()
    Pages.Blender = {frame=page, update=function()
        local p = Blender.progress()
        if p then
            stLbl.Text = string.format("%s x%d (%.0f%%)", p.display, p.count, p.progress*100)
            stLbl.TextColor3 = C.text
            costLbl.Text = string.format("Speed-up cost: %d tickets | remaining: %ds", p.tickets, math.floor(p.remaining))
        else
            stLbl.Text = "No active crafting."; stLbl.TextColor3 = C.muted
            costLbl.Text = "Speed-up: -"
        end
        applySpeedAuto()
    end}
end

-- [RECONSTRUCTED] AutoBuy page
local function buildAutoBuy()
    local page = makePage("AutoBuy")
    local gearSec = makeSection(page, "GEAR AUTO-BUY", 32 + #GEARS * 26, 1)
    local gearRows = {}
    for i, gear in ipairs(GEARS) do
        local y = 22 + (i-1)*26
        local rf = new("Frame", {Size=UDim2.new(1,-16,0,24), Position=UDim2.fromOffset(8,y),
            BackgroundTransparency=1}, gearSec)
        local b = makeButton(rf, "OFF", UDim2.fromOffset(46,20), C.panelAlt)
        b.Position = UDim2.fromOffset(0,2)
        local lbl = new("TextLabel", {Size=UDim2.new(1,-140,1,0), Position=UDim2.fromOffset(52,0),
            BackgroundTransparency=1, Text=gear.name, TextColor3=C.text, Font=FONT, TextSize=10,
            TextXAlignment=Enum.TextXAlignment.Left}, rf)
        local statusLbl = new("TextLabel", {Size=UDim2.fromOffset(88,24), Position=UDim2.new(1,-90,0,0),
            BackgroundTransparency=1, Text="-", TextColor3=C.muted, Font=FONT, TextSize=9,
            TextXAlignment=Enum.TextXAlignment.Right, TextTruncate=Enum.TextTruncate.AtEnd}, rf)
        b.MouseButton1Click:Connect(function()
            State.autoBuyRJ[gear.id] = not State.autoBuyRJ[gear.id]
            b.Text = State.autoBuyRJ[gear.id] and "ON" or "OFF"
            b.BackgroundColor3 = State.autoBuyRJ[gear.id] and C.green or C.panelAlt
            requestSave()
        end)
        gearRows[gear.id] = {btn=b, status=statusLbl, gear=gear}
    end
    local otherSec = makeSection(page, "OTHER AUTO-BUY", 110, 2)
    local diamondRow = makeToggle(otherSec, "Auto Buy Diamond Egg (5 for Diamond Mask)", State.autoBuyDiamondEgg,
        function(v) State.autoBuyDiamondEgg = v end, 1)
    diamondRow.Position = UDim2.fromOffset(8, 22)
    local beanRow = makeToggle(otherSec, "Auto Buy Magic Bean (for Glitter)", State.autoMagicBean,
        function(v) State.autoMagicBean = v end, 2)
    beanRow.Position = UDim2.fromOffset(8, 48)
    local diceRow = makeToggle(otherSec, "Auto Field Dice (Quest 9)", State.autoFieldDice,
        function(v) State.autoFieldDice = v end, 3)
    diceRow.Position = UDim2.fromOffset(8, 74)
    Pages.AutoBuy = {frame=page, update=function()
        for id, row in pairs(gearRows) do
            local on = State.autoBuyRJ[id] == true
            row.btn.Text = on and "ON" or "OFF"
            row.btn.BackgroundColor3 = on and C.green or C.panelAlt
            if Ownership.owns(row.gear) then
                row.status.Text = "Owned"; row.status.TextColor3 = C.green
            else
                local missing = AutoBuy.computeRJForGear(row.gear)
                row.status.Text = string.format("%d RJ", missing)
                row.status.TextColor3 = missing > 0 and C.gold or C.muted
            end
        end
    end}
end

-- [RECONSTRUCTED] Quests page
local function buildQuests()
    local page = makePage("Quests")
    local beanSec = makeSection(page, "QUEST 6: MAGIC BEAN", 90, 1)
    local beanToggle = makeToggle(beanSec, "Auto use Magic Bean (Quest 6)", State.autoMagicBean,
        function(v) State.autoMagicBean = v end, 1)
    beanToggle.Position = UDim2.fromOffset(8, 22)
    local beanStat = new("TextLabel", {Size=UDim2.new(1,-16,0,14), Position=UDim2.fromOffset(8,54),
        BackgroundTransparency=1, Text="Waiting...", TextColor3=C.muted, Font=FONT, TextSize=10,
        TextXAlignment=Enum.TextXAlignment.Left, TextTruncate=Enum.TextTruncate.AtEnd}, beanSec)
    local beanHave = new("TextLabel", {Size=UDim2.new(1,-16,0,14), Position=UDim2.fromOffset(8,68),
        BackgroundTransparency=1, Text="Magic Beans: -", TextColor3=C.muted, Font=FONT, TextSize=10,
        TextXAlignment=Enum.TextXAlignment.Left}, beanSec)
    local diceSec = makeSection(page, "QUEST 9: FIELD DICE", 90, 2)
    local diceToggle = makeToggle(diceSec, "Auto use Field Dice (Quest 9)", State.autoFieldDice,
        function(v) State.autoFieldDice = v end, 1)
    diceToggle.Position = UDim2.fromOffset(8, 22)
    local diceStat = new("TextLabel", {Size=UDim2.new(1,-16,0,14), Position=UDim2.fromOffset(8,54),
        BackgroundTransparency=1, Text="Waiting...", TextColor3=C.muted, Font=FONT, TextSize=10,
        TextXAlignment=Enum.TextXAlignment.Left, TextTruncate=Enum.TextTruncate.AtEnd}, diceSec)
    local diceHave = new("TextLabel", {Size=UDim2.new(1,-16,0,14), Position=UDim2.fromOffset(8,68),
        BackgroundTransparency=1, Text="Field Dice: -", TextColor3=C.muted, Font=FONT, TextSize=10,
        TextXAlignment=Enum.TextXAlignment.Left}, diceSec)
    Pages.Quests = {frame=page, update=function()
        local _, qNum = getSpiritBearQuestData()
        if qNum == 6 then
            beanStat.Text = "On Quest 6 - active"; beanStat.TextColor3 = C.green
        elseif qNum then
            beanStat.Text = string.format("Waiting for Quest 6 (currently %d)", qNum); beanStat.TextColor3 = C.muted
        else beanStat.Text = "No Spirit Bear quest active"; beanStat.TextColor3 = C.muted end
        beanHave.Text = "Magic Beans: "..formatExact(Inventory.get("MagicBean") or 0)
        if qNum == 9 then
            diceStat.Text = "On Quest 9 - active"; diceStat.TextColor3 = C.green
        elseif qNum then
            diceStat.Text = string.format("Waiting for Quest 9 (currently %d)", qNum); diceStat.TextColor3 = C.muted
        else diceStat.Text = "No Spirit Bear quest active"; diceStat.TextColor3 = C.muted end
        diceHave.Text = "Field Dice: "..formatExact(Inventory.get("FieldDice") or 0)
    end}
end

-- [RECONSTRUCTED] Toys page
local function buildToys()
    local page = makePage("Toys")
    local toyCount = 0
    for _ in pairs(Toys) do toyCount = toyCount + 1 end
    local sec = makeSection(page, "TOY AUTOMATION", 28 + 60*toyCount, 1)
    local toyRows = {}
    local idx = 0
    for name, st in pairs(Toys) do
        idx = idx + 1
        local y = 22 + (idx-1)*60
        local rf = new("Frame", {Size=UDim2.new(1,-16,0,54), Position=UDim2.fromOffset(8,y),
            BackgroundTransparency=1}, sec)
        new("TextLabel", {Size=UDim2.new(1,0,0,14), BackgroundTransparency=1,
            Text=name, TextColor3=C.text, Font=FONT_MED, TextSize=11,
            TextXAlignment=Enum.TextXAlignment.Left}, rf)
        local stateLbl = new("TextLabel", {Size=UDim2.new(1,0,0,14), Position=UDim2.fromOffset(0,18),
            BackgroundTransparency=1, Text="Checking...", TextColor3=C.muted, Font=FONT, TextSize=9,
            TextXAlignment=Enum.TextXAlignment.Left, TextTruncate=Enum.TextTruncate.AtEnd}, rf)
        local detailLbl = new("TextLabel", {Size=UDim2.new(1,0,0,14), Position=UDim2.fromOffset(0,34),
            BackgroundTransparency=1, Text="-", TextColor3=C.muted, Font=FONT, TextSize=9,
            TextXAlignment=Enum.TextXAlignment.Left, TextTruncate=Enum.TextTruncate.AtEnd}, rf)
        toyRows[name] = {state=stateLbl, detail=detailLbl}
    end
    -- Auto Star Jelly toggle and status
    local jellySec = makeSection(page, "AUTO STAR JELLY", 126, 2)
    local starJellyToggle = makeToggle(jellySec, "Auto Star Jelly", State.autoStarJellyEnabled,
        function(v) State.autoStarJellyEnabled = v end, 1)
    starJellyToggle.Position = UDim2.fromOffset(8, 22)
    local starJellyHave = new("TextLabel", {Size=UDim2.new(1,-16,0,14), Position=UDim2.fromOffset(8,54),
        BackgroundTransparency=1, Text="Star Jelly: -", TextColor3=C.muted, Font=FONT, TextSize=10,
        TextXAlignment=Enum.TextXAlignment.Left}, jellySec)
    local starJellyEligible = new("TextLabel", {Size=UDim2.new(1,-16,0,14), Position=UDim2.fromOffset(8,70),
        BackgroundTransparency=1, Text="Eligible bees: -", TextColor3=C.muted, Font=FONT, TextSize=10,
        TextXAlignment=Enum.TextXAlignment.Left}, jellySec)
    local starJellyTarget = new("TextLabel", {Size=UDim2.new(1,-16,0,14), Position=UDim2.fromOffset(8,86),
        BackgroundTransparency=1, Text="Target bee: -", TextColor3=C.muted, Font=FONT, TextSize=10,
        TextXAlignment=Enum.TextXAlignment.Left}, jellySec)
    local starJellyStatus = new("TextLabel", {Size=UDim2.new(1,-16,0,14), Position=UDim2.fromOffset(8,102),
        BackgroundTransparency=1, Text="Status: Disabled", TextColor3=C.muted, Font=FONT, TextSize=10,
        TextXAlignment=Enum.TextXAlignment.Left, TextTruncate=Enum.TextTruncate.AtEnd}, jellySec)
    Pages.Toys = {frame=page, update=function()
        for name, row in pairs(toyRows) do
            local st = Toys[name]
            local kind = st.lastState or "unknown"
            local tMap = {available="Available",cooldown="On Cooldown",requirements="Not Available",
                unable="Unable to Verify",firing="Confirming...",error="Error",unknown="Checking..."}
            local cMap = {available=C.green,cooldown=C.gold,requirements=C.muted,
                unable=C.red,firing=C.blue,error=C.red,unknown=C.muted}
            row.state.Text = tMap[kind] or "Checking..."
            row.state.TextColor3 = cMap[kind] or C.muted
            row.detail.Text = st.lastDetail or "-"
        end
        -- Auto Star Jelly status
        starJellyHave.Text = "Star Jelly: "..formatExact(State.starJellyCount or 0)
        starJellyHave.TextColor3 = (State.starJellyCount or 0) > 0 and C.text or C.muted
        starJellyEligible.Text = "Eligible bees: "..tostring(#(State.eligibleBees or {}))
        starJellyEligible.TextColor3 = C.muted
        starJellyTarget.Text = "Target bee: "..tostring(State.starJellyTargetBee or "-")
        starJellyStatus.Text = "Status: "..tostring(State.starJellyStatus or "Disabled")
        starJellyStatus.TextColor3 = State.autoStarJellyEnabled and C.green or C.muted
    end}
end

-- [RECONSTRUCTED] Feed page
local function buildFeed()
    local page = makePage("Feed")
    local sec = makeSection(page, "HIVE FEEDING", 200, 1)
    local treatRow = makeToggle(sec, "Auto Feed Treats (x1000/batch)", State.feedTreats,
        function(v) State.feedTreats = v end, 1)
    treatRow.Position = UDim2.fromOffset(8, 22)
    local moonRow = makeToggle(sec, "Auto Feed Moon Charms (x10/batch)", State.feedMoonCharm,
        function(v) State.feedMoonCharm = v end, 2)
    moonRow.Position = UDim2.fromOffset(8, 48)
    new("TextLabel", {Size=UDim2.new(1,-16,0,14), Position=UDim2.fromOffset(8,80),
        BackgroundTransparency=1, Text="Keep Moon Charms (reserve):", TextColor3=C.muted, Font=FONT,
        TextSize=10, TextXAlignment=Enum.TextXAlignment.Left}, sec)
    local keepBox = new("TextBox", {Size=UDim2.fromOffset(90,22), Position=UDim2.fromOffset(8,96),
        BackgroundColor3=C.panelAlt, Text=tostring(State.keepMoonCharm), TextColor3=C.text, Font=FONT_MED,
        TextSize=11, BorderSizePixel=0, ClearTextOnFocus=false, TextXAlignment=Enum.TextXAlignment.Center}, sec)
    corner(keepBox, 5); stroke(keepBox, C.stroke, 1)
    keepBox.FocusLost:Connect(function()
        local n = tonumber(keepBox.Text) or 4000
        State.keepMoonCharm = math.max(0, math.floor(n))
        keepBox.Text = tostring(State.keepMoonCharm); requestSave()
    end)
    local treatsHave = new("TextLabel", {Size=UDim2.new(1,-16,0,14), Position=UDim2.fromOffset(8,126),
        BackgroundTransparency=1, Text="Treats: -", TextColor3=C.muted, Font=FONT, TextSize=10,
        TextXAlignment=Enum.TextXAlignment.Left}, sec)
    local moonHave = new("TextLabel", {Size=UDim2.new(1,-16,0,14), Position=UDim2.fromOffset(8,142),
        BackgroundTransparency=1, Text="Moon Charms: -", TextColor3=C.muted, Font=FONT, TextSize=10,
        TextXAlignment=Enum.TextXAlignment.Left}, sec)
    local targetInfo = new("TextLabel", {Size=UDim2.new(1,-16,0,14), Position=UDim2.fromOffset(8,158),
        BackgroundTransparency=1, Text="Target: -", TextColor3=C.muted, Font=FONT, TextSize=10,
        TextXAlignment=Enum.TextXAlignment.Left, TextTruncate=Enum.TextTruncate.AtEnd}, sec)
    Pages.Feed = {frame=page, update=function()
        treatsHave.Text = "Treats: "..formatExact(Inventory.get("Treat") or 0)
        moonHave.Text = "Moon Charms: "..formatExact(Inventory.get("MoonCharm") or 0)
        local bees = listHiveBeesWithStats()
        if bees and #bees > 0 then
            local t = chooseFeedTarget(bees)
            if t then targetInfo.Text = string.format("Target: %s Lv%d (Bond %d)", t.beeType, t.lvl, t.bond)
            else targetInfo.Text = "Target: -" end
        else targetInfo.Text = "Target: no bees" end
    end}
end

-- Auto Fill page.
local function buildAutoFill()
    local page = makePage("AutoFill")
    local sec = makeSection(page, "AUTO FILL EMPTY HIVE SLOTS", 222, 1)
    local autoRow = makeToggle(sec, "Enable automatic hive filling", State.autoFillEnabled,
        function(v)
            State.autoFillEnabled = v
            State.autoFillStatus = v and "Starting" or "Disabled"
        end, 1)
    autoRow.Position = UDim2.fromOffset(12, 26)

    new("TextLabel", {Size=UDim2.new(1,-24,0,14), Position=UDim2.fromOffset(12,60),
        BackgroundTransparency=1, Text="Egg priority: Silver, Gold, then Basic", TextColor3=C.muted,
        Font=FONT, TextSize=10, TextXAlignment=Enum.TextXAlignment.Left}, sec)
    local thresholdLbl = new("TextLabel", {Size=UDim2.new(1,-24,0,16), Position=UDim2.fromOffset(12,78),
        BackgroundTransparency=1, Text="Basic Egg purchase threshold: "..formatExact(CONFIG.AUTO_FILL_HONEY_THRESHOLD),
        TextColor3=C.gold, Font=FONT_BOLD, TextSize=11, TextXAlignment=Enum.TextXAlignment.Left}, sec)
    local emptyLbl = new("TextLabel", {Size=UDim2.new(1,-24,0,14), Position=UDim2.fromOffset(12,100),
        BackgroundTransparency=1, Text="Empty unlocked cells: -", TextColor3=C.text,
        Font=FONT_MED, TextSize=10, TextXAlignment=Enum.TextXAlignment.Left}, sec)
    local basicLbl = new("TextLabel", {Size=UDim2.new(1,-24,0,14), Position=UDim2.fromOffset(12,118),
        BackgroundTransparency=1, Text="Basic Eggs: -", TextColor3=C.muted,
        Font=FONT, TextSize=10, TextXAlignment=Enum.TextXAlignment.Left}, sec)
    local silverLbl = new("TextLabel", {Size=UDim2.new(1,-24,0,14), Position=UDim2.fromOffset(12,136),
        BackgroundTransparency=1, Text="Silver Eggs: -", TextColor3=C.muted,
        Font=FONT, TextSize=10, TextXAlignment=Enum.TextXAlignment.Left}, sec)
    local goldLbl = new("TextLabel", {Size=UDim2.new(1,-24,0,14), Position=UDim2.fromOffset(12,154),
        BackgroundTransparency=1, Text="Golden Eggs: -", TextColor3=C.muted,
        Font=FONT, TextSize=10, TextXAlignment=Enum.TextXAlignment.Left}, sec)
    local honeyLbl = new("TextLabel", {Size=UDim2.new(1,-24,0,14), Position=UDim2.fromOffset(12,172),
        BackgroundTransparency=1, Text="Current Honey: -", TextColor3=C.muted,
        Font=FONT, TextSize=10, TextXAlignment=Enum.TextXAlignment.Left}, sec)
    local statusLbl = new("TextLabel", {Size=UDim2.new(1,-24,0,28), Position=UDim2.fromOffset(12,190),
        BackgroundTransparency=1, Text="Status: Disabled", TextColor3=C.muted,
        Font=FONT_MED, TextSize=10, TextXAlignment=Enum.TextXAlignment.Left,
        TextYAlignment=Enum.TextYAlignment.Top, TextWrapped=true}, sec)

    Pages.AutoFill = {frame=page, update=function()
        thresholdLbl.Text = "Basic Egg purchase threshold: "..formatExact(CONFIG.AUTO_FILL_HONEY_THRESHOLD)
        emptyLbl.Text = "Empty unlocked cells: "..tostring(State.autoFillEmptyCount or 0)
        basicLbl.Text = "Basic Eggs: "..formatExact(State.autoFillBasicCount or 0)
        silverLbl.Text = "Silver Eggs: "..formatExact(State.autoFillSilverCount or 0)
        goldLbl.Text = "Golden Eggs: "..formatExact(State.autoFillGoldenCount or 0)
        honeyLbl.Text = "Current Honey: "..formatExact(State.autoFillHoney or 0)
        honeyLbl.TextColor3 = (State.autoFillHoney or 0) >= CONFIG.AUTO_FILL_HONEY_THRESHOLD and C.green or C.muted
        statusLbl.Text = "Status: "..tostring(State.autoFillStatus or "Disabled")
        statusLbl.TextColor3 = State.autoFillEnabled and C.green or C.muted
    end}
end

-- [RECONSTRUCTED] Gear Reqs page
local function buildGearReqs()
    local page = makePage("GearReqs")
    local sec = makeSection(page, "GEAR REQUIREMENTS (blender-aware)", 0, 1)
    sec.AutomaticSize = Enum.AutomaticSize.Y
    new("UIPadding", {PaddingBottom=UDim.new(0,6)}, sec)
    local list = new("Frame", {Size=UDim2.new(1,-16,0,0), Position=UDim2.fromOffset(8,24),
        BackgroundTransparency=1, AutomaticSize=Enum.AutomaticSize.Y}, sec)
    new("UIListLayout", {Padding=UDim.new(0,4)}, list)
    local gearLabels = {}
    for i, gear in ipairs(GEARS) do
        local card = new("Frame", {Size=UDim2.new(1,0,0,0), BackgroundColor3=C.panelAlt,
            BorderSizePixel=0, AutomaticSize=Enum.AutomaticSize.Y, LayoutOrder=i}, list)
        corner(card, 5); stroke(card, C.stroke, 1)
        new("UIPadding", {PaddingTop=UDim.new(0,4), PaddingBottom=UDim.new(0,4),
            PaddingLeft=UDim.new(0,6), PaddingRight=UDim.new(0,6)}, card)
        new("TextLabel", {Size=UDim2.new(1,0,0,14), BackgroundTransparency=1,
            Text=gear.name, TextColor3=C.text, Font=FONT_BOLD, TextSize=10,
            TextXAlignment=Enum.TextXAlignment.Left, LayoutOrder=0}, card)
        local body = new("Frame", {Size=UDim2.new(1,0,0,0), BackgroundTransparency=1,
            AutomaticSize=Enum.AutomaticSize.Y, LayoutOrder=1}, card)
        new("UIListLayout", {Padding=UDim.new(0,1)}, body)
        gearLabels[gear.id] = body
    end
    local function populate(gearId)
        local body = gearLabels[gearId]
        for _, ch in ipairs(body:GetChildren()) do
            if ch:IsA("TextLabel") then ch:Destroy() end
        end
        local gear = findGear(gearId); if not gear then return end
        local bucket = GearReqs.computeForGear(gear)
        local idx = 0
        for internal, b in pairs(bucket) do
            idx = idx + 1
            local color = C.red
            if b.missing <= 0 then color = C.green
            elseif b.crafting > 0 then color = C.blue end
            new("TextLabel", {Size=UDim2.new(1,0,0,12), BackgroundTransparency=1,
                Text=string.format("%s: %d / %d%s", Recipe.display(internal), b.have, b.need,
                    b.missing > 0 and (" (need "..b.missing..")") or ""),
                TextColor3=color, Font=FONT, TextSize=9,
                TextXAlignment=Enum.TextXAlignment.Left, LayoutOrder=idx}, body)
        end
    end
    Pages.GearReqs = {frame=page, update=function()
        for _, gear in ipairs(GEARS) do populate(gear.id) end
    end}
end

-- [RECONSTRUCTED] Gear Craft page
local function buildGearCraft()
    local page = makePage("GearCraft")
    local sec = makeSection(page, "AUTO CRAFT", 60, 1)
    local autoRow = makeToggle(sec, "Auto Craft Missing Gear Ingredients", State.gearAutoCraft,
        function(v) State.gearAutoCraft = v end, 1)
    autoRow.Position = UDim2.fromOffset(8, 22)
    local prioSec = makeSection(page, "PRIORITY ORDER", 32 + #GEARS * 26, 2)
    local prioRows = {}
    local function refreshPrioRows()
        for _, rf in pairs(prioRows) do rf:Destroy() end
        prioRows = {}
        for i, id in ipairs(State.gearPriority) do
            local gear = findGear(id); if not gear then continue end
            local rf = new("Frame", {Size=UDim2.new(1,-16,0,24), Position=UDim2.fromOffset(8, 22 + (i-1)*26),
                BackgroundTransparency=1, LayoutOrder=i}, prioSec)
            new("TextLabel", {Size=UDim2.new(1,-100,1,0), BackgroundTransparency=1,
                Text=string.format("%d. %s", i, gear.name), TextColor3=C.text, Font=FONT, TextSize=10,
                TextXAlignment=Enum.TextXAlignment.Left}, rf)
            local statusLbl = new("TextLabel", {Size=UDim2.fromOffset(90,24), Position=UDim2.new(1,-90,0,0),
                BackgroundTransparency=1, Text=State.gearCraftStatus[id] or "-", TextColor3=C.muted,
                Font=FONT, TextSize=9, TextXAlignment=Enum.TextXAlignment.Right,
                TextTruncate=Enum.TextTruncate.AtEnd}, rf)
            prioRows[id] = rf
        end
    end
    refreshPrioRows()
    local stSec = makeSection(page, "CRAFT STATUS", 50, 3)
    local statusLbl = new("TextLabel", {Size=UDim2.new(1,-16,0,14), Position=UDim2.fromOffset(8,24),
        BackgroundTransparency=1, Text="Idle", TextColor3=C.muted, Font=FONT, TextSize=10,
        TextXAlignment=Enum.TextXAlignment.Left, TextTruncate=Enum.TextTruncate.AtEnd}, stSec)
    Pages.GearCraft = {frame=page, update=function()
        local act = GearReqs.activeCraftStatus()
        if act then statusLbl.Text = string.format("Crafting: %s x%d", Recipe.display(act.recipe), act.count)
        else statusLbl.Text = "Idle" end
        for id, rf in pairs(prioRows) do
            for _, ch in ipairs(rf:GetChildren()) do
                if ch:IsA("TextLabel") and ch.Position.X.Offset > 0 then
                    ch.Text = State.gearCraftStatus[id] or "-"
                end
            end
        end
    end}
end

-- [RECONSTRUCTED] Hive Slots page
local function buildHiveSlots()
    local page = makePage("HiveSlots")
    local sec = makeSection(page, "AUTO BUY HIVE SLOTS", 140, 1)
    local autoRow = makeToggle(sec, "Auto Buy Hive Slots", State.autoHiveSlot,
        function(v) State.autoHiveSlot = v end, 1)
    autoRow.Position = UDim2.fromOffset(8, 22)
    new("TextLabel", {Size=UDim2.new(1,-16,0,14), Position=UDim2.fromOffset(8,54),
        BackgroundTransparency=1, Text="Target slot count (1-50):", TextColor3=C.muted, Font=FONT,
        TextSize=10, TextXAlignment=Enum.TextXAlignment.Left}, sec)
    local targetBox = new("TextBox", {Size=UDim2.fromOffset(70,22), Position=UDim2.fromOffset(8,70),
        BackgroundColor3=C.panelAlt, Text=tostring(State.hiveSlotTarget), TextColor3=C.text, Font=FONT_MED,
        TextSize=11, BorderSizePixel=0, ClearTextOnFocus=false, TextXAlignment=Enum.TextXAlignment.Center}, sec)
    corner(targetBox, 5); stroke(targetBox, C.stroke, 1)
    targetBox.FocusLost:Connect(function()
        local n = tonumber(targetBox.Text) or 40
        State.hiveSlotTarget = math.clamp(math.floor(n), 1, 50)
        targetBox.Text = tostring(State.hiveSlotTarget); requestSave()
    end)
    local curLbl = new("TextLabel", {Size=UDim2.new(1,-16,0,14), Position=UDim2.fromOffset(8,100),
        BackgroundTransparency=1, Text="Current: -", TextColor3=C.muted, Font=FONT, TextSize=10,
        TextXAlignment=Enum.TextXAlignment.Left}, sec)
    local stLbl = new("TextLabel", {Size=UDim2.new(1,-16,0,14), Position=UDim2.fromOffset(8,116),
        BackgroundTransparency=1, Text="Status: Idle", TextColor3=C.muted, Font=FONT, TextSize=10,
        TextXAlignment=Enum.TextXAlignment.Left, TextTruncate=Enum.TextTruncate.AtEnd}, sec)
    Pages.HiveSlots = {frame=page, update=function()
        curLbl.Text = string.format("Current: %d / target %d", State.hiveSlotCurrent, State.hiveSlotTarget)
        stLbl.Text = "Status: "..tostring(State.hiveSlotStatus)
        targetBox.Text = tostring(State.hiveSlotTarget)
    end}
end

-- [RECONSTRUCTED] Build Hive page
local function buildBuildHive()
    local page = makePage("BuildHive")
    local sec = makeSection(page, "BUILD HIVE AUTOMATION", 90, 1)
    local startBtn = makeButton(sec, "START BUILD", UDim2.fromOffset(120,24), C.green, Color3.new(1,1,1))
    startBtn.Position = UDim2.fromOffset(8,24)
    local stopBtn = makeButton(sec, "STOP", UDim2.fromOffset(80,24), C.red, Color3.new(1,1,1))
    stopBtn.Position = UDim2.fromOffset(136,24)
    local statusLbl = new("TextLabel", {Size=UDim2.new(1,-16,0,16), Position=UDim2.fromOffset(8,56),
        BackgroundTransparency=1, Text="Status: Idle", TextColor3=C.muted, Font=FONT, TextSize=10,
        TextXAlignment=Enum.TextXAlignment.Left, TextTruncate=Enum.TextTruncate.AtEnd}, sec)
    startBtn.MouseButton1Click:Connect(function()
        BuildHive.running = true
        BuildHive.status = "Starting..."
        setStatus("Build Hive started", "good")
    end)
    stopBtn.MouseButton1Click:Connect(function()
        BuildHive.running = false
        BuildHive.status = "Stopped"
        setStatus("Build Hive stopped", "warn")
    end)
    local targetsSec = makeSection(page, "TARGETS", 32 + #BuildHive.targetOrder * 16, 2)
    local targetLabels = {}
    for i, name in ipairs(BuildHive.targetOrder) do
        local lbl = new("TextLabel", {Size=UDim2.new(1,-16,0,14), Position=UDim2.fromOffset(8,22 + (i-1)*16),
            BackgroundTransparency=1, Text=name..": -/"..(BuildHive.targets[name] or 0),
            TextColor3=C.text, Font=FONT, TextSize=10, TextXAlignment=Enum.TextXAlignment.Left}, targetsSec)
        targetLabels[name] = lbl
    end
    local prioSec = makeSection(page, "PRIORITIES", 32 + #BuildHive.priorityOrder * 14, 3)
    local prioLabels = {}
    for i, name in ipairs(BuildHive.priorityOrder) do
        local lbl = new("TextLabel", {Size=UDim2.new(1,-16,0,12), Position=UDim2.fromOffset(8,22 + (i-1)*14),
            BackgroundTransparency=1, Text=name..": -/"..(BuildHive.priority[name] or 0),
            TextColor3=C.text, Font=FONT, TextSize=9, TextXAlignment=Enum.TextXAlignment.Left}, prioSec)
        prioLabels[name] = lbl
    end
    Pages.BuildHive = {frame=page, update=function()
        statusLbl.Text = "Status: "..tostring(BuildHive.status)
        statusLbl.TextColor3 = BuildHive.running and C.green or C.muted
        local cells = scanHive()
        if cells then
            local state = computeTargetState(cells, computeCountsSplit(cells))
            for name, lbl in pairs(targetLabels) do
                local s = state[name]
                if s then
                    lbl.Text = string.format("%s: %d/%d%s", name, s.current, s.target,
                        s.gifted > 0 and (" ("..s.gifted.." gifted)") or "")
                    lbl.TextColor3 = s.category == "complete" and C.green
                        or (s.category == "missing" and C.gold or C.red)
                end
            end
            local _, priorityCounts = computePriorityCounts(cells, computeCountsSplit(cells))
            for name, lbl in pairs(prioLabels) do
                local have = priorityCounts[name] or 0
                local need = BuildHive.priority[name] or 0
                lbl.Text = string.format("%s: %d/%d", name, have, need)
                lbl.TextColor3 = have >= need and C.green or C.gold
            end
        end
    end}
end

-- [RECONSTRUCTED] Jelly Settings page
local function buildJellySettings()
    local page = makePage("JellySettings")
    local sec = makeSection(page, "AUTO JELLY SETTINGS", 3*40 + 24, 1)
    local rows = {}
    for i, key in ipairs(JellySettings.keys) do
        local y = 22 + (i-1)*40
        local rf = new("Frame", {Size=UDim2.new(1,-16,0,36), Position=UDim2.fromOffset(8,y),
            BackgroundTransparency=1}, sec)
        new("TextLabel", {Size=UDim2.new(1,0,0,14), BackgroundTransparency=1,
            Text=JellySettings.labels[key] or key, TextColor3=C.text, Font=FONT_MED,
            TextSize=10, TextXAlignment=Enum.TextXAlignment.Left}, rf)
        local btn = makeButton(rf, "OFF", UDim2.fromOffset(70,20), C.panelAlt)
        btn.Position = UDim2.fromOffset(0,16)
        btn.MouseButton1Click:Connect(function()
            local cur = JellySettings.states[key]
            local newVal = not (cur == true)
            JellySettings.setValue(key, newVal)
            setStatus(string.format("%s: %s", JellySettings.labels[key] or key, newVal and "ON" or "OFF"), "info")
        end)
        rows[key] = btn
    end
    Pages.JellySettings = {frame=page, update=function()
        for key, btn in pairs(rows) do
            local text, val, pending = JellySettings.getDisplay(key)
            btn.Text = pending and (text.."...") or text
            btn.BackgroundColor3 = (val == true) and C.green or C.panelAlt
        end
    end}
end

-- [RECONSTRUCTED] Settings page
local function buildSettings()
    local page = makePage("Settings")
    local sec = makeSection(page, "SETTINGS", 100, 1)
    local info = new("TextLabel", {Size=UDim2.new(1,-16,0,14), Position=UDim2.fromOffset(8,24),
        BackgroundTransparency=1, Text="Save is automatic. Path: TestSimulator/<user>.json",
        TextColor3=C.muted, Font=FONT, TextSize=10, TextXAlignment=Enum.TextXAlignment.Left}, sec)
    local resetBtn = makeButton(sec, "Reset All Settings", UDim2.fromOffset(140,24), C.red, Color3.new(1,1,1))
    resetBtn.Position = UDim2.fromOffset(8,54)
    resetBtn.MouseButton1Click:Connect(function()
        State.autoBuyRJ = {DiamondMask=false,PetalBelt=false,CrimsonGuard=false,CobaltGuard=false}
        State.autoBuyDiamondEgg=false; State.autoMagicBean=false; State.autoFieldDice=false; State.autoSpeedUp=false
        State.feedTreats=false; State.feedMoonCharm=false; State.keepMoonCharm=4000
        State.gearAutoCraft=false; State.autoHiveSlot=false; State.hiveSlotTarget=40
        for _, g in ipairs(GEARS) do State.gearPriority[#State.gearPriority+1] = g.id end
        SaveSystem.save()
        setStatus("Settings reset", "warn")
    end)
    Pages.Settings = {frame=page, update=function() end}
end

-- Build all pages
buildDashboard()
buildRoyalJelly()
buildEggs()
buildBlender()
buildAutoBuy()
buildQuests()
buildToys()
buildFeed()
buildAutoFill()
buildGearReqs()
buildGearCraft()
buildHiveSlots()
buildBuildHive()
buildJellySettings()
buildSettings()

-- [RECONSTRUCTED] Sidebar navigation
local pageOrder = {"Dashboard","RoyalJelly","Eggs","Blender","AutoBuy","Quests","Toys",
    "Feed","AutoFill","GearReqs","GearCraft","HiveSlots","BuildHive","JellySettings","Settings"}
local pageTitles = {Dashboard="Dashboard",RoyalJelly="Royal Jelly",Eggs="Eggs",Blender="Blender",
    AutoBuy="Auto Buy",Quests="Quests",Toys="Toys",Feed="Auto Feed",AutoFill="Auto Fill",GearReqs="Gear Reqs",
    GearCraft="Gear Craft",HiveSlots="Hive Slots",BuildHive="Build Hive",
    JellySettings="Jelly Settings",Settings="Settings"}

local pageHints = {
    Dashboard="Live overview and feature status",
    RoyalJelly="Select an amount and purchase Royal Jelly",
    Eggs="Purchase eggs with tickets",
    Blender="Manage recipes, orders, and speed-ups",
    AutoBuy="Choose gear and item auto-buy targets",
    Quests="Quest-specific item automation",
    Toys="Toy status and Star Jelly automation",
    Feed="Configure automatic hive feeding",
    AutoFill="Fill empty hive cells with available eggs",
    GearReqs="Track the ingredients required for gear",
    GearCraft="Configure automatic ingredient crafting",
    HiveSlots="Set a target hive slot count",
    BuildHive="Track targets and run hive building",
    JellySettings="View and change jelly roll settings",
    Settings="Save and reset interface settings",
}

local function switchPage(name)
    if not Pages[name] then return end
    for pName, p in pairs(Pages) do p.frame.Visible = (pName == name) end
    State.currentPage = name
    if UI.pageTitleLabel then UI.pageTitleLabel.Text = pageTitles[name] or name end
    if UI.pageHintLabel then UI.pageHintLabel.Text = pageHints[name] or "Feature controls" end
    for pName, btn in pairs(NavButtons) do
        local selected = pName == name
        btn.BackgroundColor3 = selected and C.blue or C.panelAlt
        btn.TextColor3 = selected and Color3.new(1,1,1) or C.text
    end
    if Pages[name].update then pcall(function() Pages[name].update() end) end
end

for i, pName in ipairs(pageOrder) do
    local btn = new("TextButton", {Size=UDim2.new(1,0,0,30),
        BackgroundColor3=C.panelAlt, Text="  "..(pageTitles[pName] or pName),
        TextColor3=C.text, Font=FONT_MED, TextSize=10, TextXAlignment=Enum.TextXAlignment.Left,
        AutoButtonColor=false, BorderSizePixel=0, LayoutOrder=i}, navList)
    corner(btn, 7); stroke(btn, C.stroke, 1)
    btn.MouseButton1Click:Connect(function() switchPage(pName) end)
    NavButtons[pName] = btn
end

switchPage("Dashboard")

--=====================================================================
-- WINDOW DRAG + MINIMIZE + CLOSE
--=====================================================================
-- [RECONSTRUCTED]
local dragging, dragStart, dragStartPos = false, nil, nil
local minimized = false

local floatingToggle = new("TextButton", {
    Name="TestSimulatorFloatingToggle",
    Size=UDim2.fromOffset(46,46),
    Position=UDim2.new(0,18,0.52,-23),
    BackgroundColor3=C.blue,
    Text="−",
    TextColor3=Color3.new(1,1,1),
    Font=FONT_BOLD,
    TextSize=20,
    AutoButtonColor=false,
    BorderSizePixel=0,
    ZIndex=200,
}, gui)
corner(floatingToggle, 10)
stroke(floatingToggle, C.stroke, 1)

local function setMinimized(value)
    minimized = value == true
    dragging = false
    root.Visible = not minimized
    floatingToggle.Text = minimized and "TS" or "−"
    floatingToggle.BackgroundColor3 = minimized and C.green or C.blue
end

local function pointInside(guiObject, point)
    local p, size = guiObject.AbsolutePosition, guiObject.AbsoluteSize
    return point.X >= p.X and point.X <= p.X + size.X
        and point.Y >= p.Y and point.Y <= p.Y + size.Y
end

local titleInputBeganConn = titleBar.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        if pointInside(minBtn, input.Position) or pointInside(closeBtn, input.Position) then return end
        dragging = true
        dragStart = input.Position
        dragStartPos = root.Position
    end
end)
local inputChangedConn = UserInputService.InputChanged:Connect(function(input)
    if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
        local delta = input.Position - dragStart
        local newX = dragStartPos.X.Offset + delta.X
        local newY = dragStartPos.Y.Offset + delta.Y
        newX, newY = clampWindowPosition(newX, newY)
        root.Position = UDim2.fromOffset(math.floor(newX), math.floor(newY))
    end
end)
local inputEndedConn = UserInputService.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        if dragging then requestSave() end
        dragging = false
    end
end)
State.connections[#State.connections+1] = titleInputBeganConn
State.connections[#State.connections+1] = inputChangedConn
State.connections[#State.connections+1] = inputEndedConn

minBtn.MouseButton1Click:Connect(function()
    setMinimized(true)
end)
floatingToggle.MouseButton1Click:Connect(function()
    setMinimized(not minimized)
end)

closeBtn.MouseButton1Click:Connect(function()
    if _G.__TEST_SIMULATOR_CLEANUP then pcall(_G.__TEST_SIMULATOR_CLEANUP) end
    gui:Destroy()
end)

--=====================================================================
-- MAIN LOOP
--=====================================================================
-- [RECONSTRUCTED]
local lastUpdate = 0
local lastBlenderTick = 0
local lastBuildTick = 0

local function mainLoop(dt)
    if not uiReady then return end
    if State.running == false then return end
    if _G.__TEST_SIMULATOR_INSTANCE ~= INSTANCE_ID then return end

    local now = os.clock()

    -- Fast ticks (each has its own internal cooldown)
    pcall(RJAuto.tick)
    pcall(DiamondAuto.tick)
    pcall(MagicBeanAuto.tick)
    pcall(tryAutoCondenser)
    pcall(tryQuestAuto)
    pcall(BlenderAuto.tick)
    pcall(HiveSlots.tick)
    pcall(GearCraft.tick)
    pcall(Feed.tick)
    pcall(tickToys)
    pcall(JellySettings.readFromCache)
    pcall(resolvePending)
    pcall(autoFillTick)
    pcall(starJellyTick)

    -- BuildHive performs its own internal scan and cooldown checks.
    if BuildHive.running then pcall(BuildHive.tick) end

    -- Refresh UI at REFRESH_INTERVAL
    if now - lastUpdate >= CONFIG.REFRESH_INTERVAL then
        lastUpdate = now
        local curPage = Pages[State.currentPage]
        if curPage and curPage.update then pcall(curPage.update) end
    end
end

--=====================================================================
-- CLEANUP + INIT
--=====================================================================
-- [RECONSTRUCTED]
local heartbeatConn
_G.__TEST_SIMULATOR_CLEANUP = function()
    State.running = false
    if heartbeatConn then pcall(function() heartbeatConn:Disconnect() end); heartbeatConn = nil end
    for _, connection in ipairs(State.connections) do
        pcall(function() connection:Disconnect() end)
    end
    table.clear(State.connections)
    if gui then pcall(function() gui:Destroy() end) end
    _G.__TEST_SIMULATOR_GUI = nil
    _G.__TEST_SIMULATOR_INSTANCE = nil
end

task.spawn(function()
    setLoadingProgress("Loading modules...", 0.15)
    task.wait(0.05)
    setLoadingProgress("Loading save...", 0.35)
    task.wait(0.05)
    if loadedCfg then pcall(function() SaveSystem.applyWindowPos(loadedCfg) end) end
    setLoadingProgress("Building interface...", 0.6)
    task.wait(0.05)
    setLoadingProgress("Wiring events...", 0.85)
    task.wait(0.05)
    setLoadingProgress("Ready!", 1.0)
    task.wait(0.2)
    uiReady = true
    if loadingScreen then loadingScreen.Visible = false; loadingScreen:Destroy() end
    setStatus("Ready.", "info")
    heartbeatConn = RunService.Heartbeat:Connect(mainLoop)
end)

--=====================================================================
-- MISSING REMOTES / DEPENDENCIES
--=====================================================================
-- If the following remotes are not found in your game, the corresponding features will not work:
--
-- 1. ReplicatedStorage.Events.ConstructHiveCellFromEgg (RemoteFunction)
--    Auto Fill and Auto Star Jelly invoke this directly as:
--    InvokeServer(x, y, eggType, 1, false)
--    A shared lock also serializes these with Build Hive and hive feeding calls.
--    x/y are taken from the current Honeycomb x1..x5 / y1..y10 scan.
--    Empty-slot detection requires an explicit table entry for that unlocked
--    cell in ClientStatCache.Honeycomb. Missing xN/yN entries are skipped because
--    this source does not contain the game's unlocked-slot coordinate ordering.
--    When the response uses the existing placeJelly tuple, it is read as:
--    amountLeft, success, updatedHoneycomb, discoveredBees, eggUses.
--    A direct boolean response is also accepted only when the local cache confirms
--    both egg consumption and a refreshed occupied hive cell.
--
-- 2. ReplicatedStorage.Events.ItemPackageEvent
--    Used for: purchasing Royal Jelly, Diamond Egg (via tickets), Basic Eggs, and other items
--    Auto Fill invokes the supplied Basic Egg Purchase payload directly:
--    {Type="Basic", Category="Eggs", Amount=1}
--    Auto Fill waits for the Basic Egg inventory count to increase before placement.
--
-- 3. ReplicatedStorage.ClientStatCache
--    Required for: inventory detection, hive scanning, bee statistics
--
-- 4. ReplicatedStorage.StatTools
--    Required for: bee stat calculations, gifted type counting
--
-- 5. ReplicatedStorage.BeeTypes
--    Required for: bee rarity detection, bee type lookups
--
-- 6. ReplicatedStorage.BeeStats
--    Required for: bee bonus calculations
--
-- 7. game:GetService("Players").LocalPlayer
--    Required for: accessing player stats and hive data
--
-- 8. RunService.Heartbeat
--    Required for: the main automation loop
--
-- If any of these are missing, the script will gracefully disable the affected features
-- and display "Unavailable" in the corresponding GUI sections.
