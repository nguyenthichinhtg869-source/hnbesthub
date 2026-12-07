--=====================================================================
--  HN HUB  ·  KAITUN v3
--  Pet Simulator 99  ·  Update 105  (Gumball Rush)
--  Bật lên là tự làm hết: farm + Giant Rainbow + Gumball + Gift
--  + Street Party + Squishy Shop + Egg + Rank + Leaderboard
--  Cách dùng: dán cả file vào Delta / Xeno / Solara / Wave -> Execute
--  RightShift: ẩn / hiện menu
--=====================================================================

local Players = game:GetService("Players")
local RS      = game:GetService("ReplicatedStorage")
local WS      = game:GetService("Workspace")
local RUN     = game:GetService("RunService")
local UIS     = game:GetService("UserInputService")
local TPS     = game:GetService("TeleportService")
local VIM     = game:GetService("VirtualInputManager")
local VU      = game:GetService("VirtualUser")
local LP      = Players.LocalPlayer
local unpack  = table.unpack or unpack

local running = true

--=====================================================================
-- CONFIG
--=====================================================================
local CFG = {
    -- farm
    farm       = true,
    farmDelay  = 0.12,
    farmMode   = "Both",      -- Prompt / Click / Both
    range      = 6000,
    -- chống kick / rs sv
    safeMode   = true,        -- true = nhịp chậm, teleport chia bước, không spam
    tpCooldown = 0.45,        -- giây giữa 2 lần dịch chuyển
    maxStep    = 220,         -- stud mỗi bước nhảy (safe mode)
    -- upd 105
    rainbow    = true,        -- phá 10 chest Giant Rainbow theo thứ tự
    gumball    = true,        -- quay Gumball Machine
    anniv      = true,        -- nhận Anniversary Gift
    party      = true,        -- bán cho collector -> đầy Street Party
    boosts     = true,        -- bật Tier III boost trước party
    -- shop squishy
    store      = true,        -- stock booth + dọn khách
    combine    = true,        -- gộp box lên Celestial
    upgrade    = true,        -- mua upgrade / booth slot
    -- khác
    egg        = false,
    eggName    = "",
    claim      = true,
    rank       = true,
    -- nhân vật
    speedOn    = false,
    speedValue = 50,
    fly        = false,
    noclip     = false,
    antiafk    = true,
    autoRejoin = false,
    -- tối ưu
    noFx       = true,
    lowLight   = true,
    hideOthers = false,
    noRender   = false,
    esp        = false,
    -- leaderboard
    lbTrack    = true,
    lbRate     = 6,
    climb      = true,        -- ưu tiên hành động có điểm LB
}

--=====================================================================
-- UTIL
--=====================================================================
local function lower(s)
    return string.lower(tostring(s or ""))
end

local function notify(text, dur)
    pcall(function()
        game:GetService("StarterGui"):SetCore("SendNotification", {
            Title = "HN Hub",
            Text = tostring(text),
            Duration = dur or 3
        })
    end)
    pcall(function() print("[HN HUB] " .. tostring(text)) end)
end

local function hasAny(str, list)
    for i = 1, #list do
        if string.find(str, list[i], 1, true) then return true end
    end
    return false
end

local function getHRP()
    local c = LP and LP.Character
    if not c then return nil end
    return c:FindFirstChild("HumanoidRootPart")
        or c:FindFirstChild("Torso")
        or c:FindFirstChild("UpperTorso")
        or c:FindFirstChild("Head")
end

local function getHum()
    local c = LP and LP.Character
    if not c then return nil end
    return c:FindFirstChildOfClass("Humanoid")
end

local function myPos()
    local hrp = getHRP()
    if hrp then return hrp.Position end
    return Vector3.new(0, 0, 0)
end

--=====================================================================
-- SAFE ENGINE  (chống kick / về lại server = "rs sv")
--=====================================================================
local Safe = {
    lastTp   = 0,
    tpCount  = 0,
    winStart = os.clock(),
    kicked   = false,
    reason   = "",
    bootAt   = os.clock() + 5,   -- chờ map load xong mới farm, tránh kick ngay lúc vào
}

local function booted()
    return os.clock() >= Safe.bootAt
end

-- bắt lý do bị kick để biết có phải anti-cheat của game không
pcall(function()
    local oldKick = LP.Kick
    LP.Kick = function(self, msg)
        Safe.kicked = true
        Safe.reason = tostring(msg or "")
        notify("BỊ KICK: " .. Safe.reason, 10)
        return oldKick(self, msg)
    end
end)

local function tpWait()
    local base = CFG.safeMode and (tonumber(CFG.tpCooldown) or 0.45) or 0.05
    local now = os.clock()
    if now - Safe.winStart > 5 then
        Safe.winStart = now
        Safe.tpCount = 0
    end
    -- nhảy nhiều trong 5 giây thì tự giãn thêm, tránh anti-cheat gọi tên
    local extra = (CFG.safeMode and Safe.tpCount > 10) and 0.45 or 0
    local gap = base + extra
    local left = gap - (now - Safe.lastTp)
    if left > 0 then task.wait(left) end
    Safe.lastTp = os.clock()
    Safe.tpCount = Safe.tpCount + 1
end

local function blink(pos)
    local hrp = getHRP()
    if not hrp or not pos then return false end
    local dist = (pos - hrp.Position).Magnitude
    if dist < 4 then return true end

    -- safe mode: đi xa thì chia nhiều bước nhỏ thay vì một cú nhảy 5000 stud
    if CFG.safeMode and dist > (tonumber(CFG.maxStep) or 220) then
        local from = hrp.Position
        local steps = math.ceil(dist / (tonumber(CFG.maxStep) or 220))
        if steps > 12 then steps = 12 end
        local dirv = pos - from
        for i = 1, steps do
            local h = getHRP()
            if not h then return false end
            local target = from + dirv * (i / steps)
            tpWait()
            pcall(function()
                h.CFrame = CFrame.new(target + Vector3.new(0, 3.2, 0))
                h.AssemblyLinearVelocity = Vector3.zero
            end)
            task.wait(CFG.safeMode and 0.06 or 0.01)
        end
        return true
    end

    tpWait()
    return pcall(function()
        hrp.CFrame = CFrame.new(pos + Vector3.new(0, 3.2, 0))
        hrp.AssemblyLinearVelocity = Vector3.zero
    end)
end

local function farmSleep()
    local d = tonumber(CFG.farmDelay) or 0.12
    if CFG.safeMode and d < 0.12 then d = 0.12 end
    task.wait(d)
end

local function clickAt(worldPos)
    local cam = WS.CurrentCamera
    if not cam or not worldPos then return false end
    local sp, onScreen = cam:WorldToViewportPoint(worldPos)
    if not onScreen then return false end
    pcall(function()
        VIM:SendMouseButtonEvent(sp.X, sp.Y, 0, true, game, 0)
        task.wait(0.02)
        VIM:SendMouseButtonEvent(sp.X, sp.Y, 0, false, game, 0)
    end)
    return true
end

local function getStat(key)
    local roots = {}
    if LP then
        roots = { LP:FindFirstChild("leaderstats"), LP:FindFirstChild("Currencies"), LP:FindFirstChild("Stats"), LP:FindFirstChild("Data") }
    end
    for i = 1, #roots do
        local r = roots[i]
        if r then
            for _, v in pairs(r:GetChildren()) do
                if string.find(lower(v.Name), key, 1, true) then
                    local ok, val = pcall(function() return v.Value end)
                    if ok then return val end
                end
            end
        end
    end
    return nil
end

local function fmt(n)
    if type(n) ~= "number" then return tostring(n or "?") end
    local s = tostring(math.floor(n))
    local out = ""
    while #s > 3 do
        out = "," .. string.sub(s, -3) .. out
        s = string.sub(s, 1, #s - 3)
    end
    return s .. out
end

--=====================================================================
-- SAVE / LOAD CONFIG (executor nào có writefile thì nhớ setting)
--=====================================================================
local CFG_FILE = "HN_Hub_Config.json"
local function saveCfg()
    pcall(function()
        if type(writefile) ~= "function" then return end
        local parts = {}
        for k, v in pairs(CFG) do
            if type(v) == "boolean" then
                parts[#parts + 1] = string.format('"%s":%s', k, tostring(v))
            elseif type(v) == "number" then
                parts[#parts + 1] = string.format('"%s":%s', k, tostring(v))
            elseif type(v) == "string" then
                parts[#parts + 1] = string.format('"%s":"%s"', k, v)
            end
        end
        writefile(CFG_FILE, "{" .. table.concat(parts, ",") .. "}")
    end)
end

local function loadCfg()
    pcall(function()
        if type(isfile) ~= "function" or type(readfile) ~= "function" then return end
        if not isfile(CFG_FILE) then return end
        local raw = readfile(CFG_FILE)
        if type(raw) ~= "string" or raw == "" then return end
        for k, v in string.gmatch(raw, '"([%w_]+)":([%w%.%-" ]+)') do
            local cur = CFG[k]
            if type(cur) == "boolean" then
                CFG[k] = (v == "true")
            elseif type(cur) == "number" then
                CFG[k] = tonumber(v) or cur
            elseif type(cur) == "string" then
                CFG[k] = string.gsub(v, '"', "")
            end
        end
    end)
end
loadCfg()

--=====================================================================
-- STATS
--=====================================================================
local Stats = {
    fps      = 0,
    actions  = 0,
    aps      = 0,
    breaks   = 0,
    sales    = 0,
    hatches  = 0,
    tokens   = 0,
    last     = "khởi động",
    target   = "-",
    started  = os.clock(),
}
getgenv().HN_Hub = getgenv().HN_Hub or {}
getgenv().HN_Hub.CFG = CFG
getgenv().HN_Hub.Stats = Stats

--=====================================================================
-- KEYWORDS
--=====================================================================
local KW = {
    anniv  = { "anniversary", "anniv", "3year", "birthday", "ky niem", "gift pad" },
    gumball= { "gumball", "gum ball", "crank", "machine", "rainbow", "token" },
    egg    = { "egg" },
    claim  = { "claim", "reward", "mail", "daily", "season", "pass", "quest", "present", "gift" },
    rank   = { "rebirth", "rank up", "ascend", "prestige", "evolve" },
    store  = { "booth", "shelf", "stock", "restock", "register", "upgrade", "combine", "fuse",
               "merge", "customer", "collector", "sell", "serve", "shop", "pedestal" },
    event  = { "event", "party", "confetti", "balloon", "spin", "wheel", "lucky", "candy",
               "ticket", "boss", "chest", "squishy" },
    farm   = { "breakable", "chest", "coin", "diamond", "gem", "orb", "vault", "safe",
               "clutter", "crate", "barrel", "pot", "boulder", "rock", "crystal", "bundle", "zone" },
}

local KIND_ORDER = { "anniv", "gumball", "egg", "claim", "rank", "store", "event", "farm" }

local function pickKind(chain)
    for i = 1, #KIND_ORDER do
        local k = KIND_ORDER[i]
        if hasAny(chain, KW[k]) then return k end
    end
    return nil
end

local function chainOf(inst, depth)
    local s = lower(inst.Name)
    local p = inst
    for i = 1, depth or 3 do
        p = p.Parent
        if not p or p == WS or p == game then break end
        s = s .. "|" .. lower(p.Name)
    end
    return s
end

--=====================================================================
-- WORLD CACHE
--=====================================================================
local Cache = { prompts = {}, touch = {}, count = 0, built = 0, building = false }

local function promptPos(prompt)
    local p = prompt and prompt.Parent
    if not p then return nil end
    if p:IsA("Attachment") then
        local pp = p.Parent
        if pp and pp:IsA("BasePart") then return pp.Position end
        return nil
    end
    local inst = p
    for _ = 1, 4 do
        if inst and inst:IsA("BasePart") then return inst.Position end
        inst = inst and inst.Parent
    end
    return nil
end

local function rebuildCache()
    if Cache.building then return end
    Cache.building = true
    task.spawn(function()
        local ok, list = pcall(function() return WS:GetDescendants() end)
        if not ok or type(list) ~= "table" then list = {} end
        local prompts, touch = {}, {}
        for i = 1, #list do
            local inst = list[i]
            local good = false
            if inst:IsA("ProximityPrompt") then
                local chain = chainOf(inst, 4)
                local kind = pickKind(chain)
                if kind then
                    prompts[#prompts + 1] = { prompt = inst, kind = kind, name = inst.Parent and inst.Parent.Name or inst.Name }
                    good = true
                end
            elseif inst:IsA("BasePart") and not good then
                local nm = lower(inst.Name)
                if string.find(nm, "coin", 1, true) or string.find(nm, "diamond", 1, true)
                    or string.find(nm, "gem", 1, true) or string.find(nm, "orb", 1, true) then
                    touch[#touch + 1] = { part = inst, kind = "farm", name = inst.Name }
                end
            end
            if i % 900 == 0 then task.wait() end
        end
        Cache.prompts = prompts
        Cache.touch = touch
        Cache.count = #prompts
        Cache.built = os.clock()
        Cache.building = false
    end)
end

task.spawn(function()
    rebuildCache()
    while running do
        task.wait(CFG.safeMode and 120 or 45)
        if os.clock() - Cache.built > (CFG.safeMode and 110 or 40) then rebuildCache() end
    end
end)

local function nearest(kinds, maxRange)
    local want = {}
    if type(kinds) == "string" then want[kinds] = true else
        for i = 1, #kinds do want[kinds[i]] = true end
    end
    local origin = myPos()
    local best, bestD = nil, maxRange or CFG.range
    local list = Cache.prompts
    for i = 1, #list do
        local e = list[i]
        if want[e.kind] then
            local p = e.prompt
            if p and p.Parent and p.Enabled ~= false then
                local pos = promptPos(p)
                if pos then
                    local d = (pos - origin).Magnitude
                    if d < bestD then best, bestD, e.lastPos = e, d, pos end
                end
            end
        end
    end
    return best, bestD
end

local function nearestTouch(maxRange)
    local origin = myPos()
    local best, bestD = nil, maxRange or CFG.range
    for i = 1, #Cache.touch do
        local e = Cache.touch[i]
        local p = e.part
        if p and p.Parent then
            local ok, pos = pcall(function() return p.Position end)
            if ok and pos then
                local d = (pos - origin).Magnitude
                if d < bestD then best, bestD, e.lastPos = e, d, pos end
            end
        end
    end
    return best, bestD
end

--=====================================================================
-- PROMPT ENGINE
--=====================================================================
local function fireProximity(prompt)
    if not prompt or not prompt.Parent then return false end
    local genv = (type(getgenv) == "function") and getgenv() or {}
    local fpp = genv.fireproximityprompt or fireproximityprompt
    if type(fpp) == "function" then
        local ok = pcall(fpp, prompt)
        if ok then return true end
    end
    local ok2 = pcall(function()
        prompt:InputHoldBegin()
        task.wait(math.min(tonumber(prompt.HoldDuration) or 0, 0.2))
        prompt:InputHoldEnd()
    end)
    return ok2
end

local function useEntry(e)
    if not e or not e.prompt or not e.prompt.Parent then return false end
    local pos = e.lastPos or promptPos(e.prompt)
    if pos then
        local hrp = getHRP()
        if not hrp or (pos - hrp.Position).Magnitude > 6 then blink(pos) end
    end
    task.wait(CFG.safeMode and 0.12 or 0.02)
    local ok = fireProximity(e.prompt)
    if not ok and pos then clickAt(pos) end
    Stats.actions = Stats.actions + 1
    Stats.target = e.name
    return ok
end

--=====================================================================
-- REMOTES
--=====================================================================
local Remotes = {}
local FireClock = {}

local function indexRemotes()
    local out = {}
    local roots = { RS, WS:FindFirstChild("Remotes"), WS:FindFirstChild("RemoteEvents") }
    for i = 1, #roots do
        local r = roots[i]
        if r then
            local ok, desc = pcall(function() return r:GetDescendants() end)
            if ok and desc then
                for j = 1, #desc do
                    local d = desc[j]
                    if d:IsA("RemoteEvent") or d:IsA("RemoteFunction") then
                        out[#out + 1] = d
                    end
                end
            end
        end
    end
    Remotes = out
end

task.spawn(function()
    indexRemotes()
    while running do
        task.wait(25)
        pcall(indexRemotes)
    end
end)

local function fireMatching(patterns, args, throttle)
    local now = os.clock()
    local fired = 0
    local gap = throttle or 0.6
    if CFG.safeMode then gap = gap * 1.8 end
    for i = 1, #Remotes do
        local r = Remotes[i]
        if r and r.Parent then
            local nm = lower(r.Name)
            for j = 1, #patterns do
                if string.find(nm, patterns[j], 1, true) then
                    local key = nm .. "#" .. tostring(j)
                    if now - (FireClock[key] or 0) >= gap then
                        FireClock[key] = now
                        pcall(function()
                            if r:IsA("RemoteEvent") then
                                r:FireServer(unpack(args or {}))
                            else
                                r:InvokeServer(unpack(args or {}))
                            end
                        end)
                        fired = fired + 1
                    end
                    break
                end
            end
        end
    end
    return fired
end

--=====================================================================
-- TASK: FARM
--=====================================================================
task.spawn(function()
    while running do
        if CFG.farm and booted() then
            local ok = pcall(function()
                local e = nearest({ "farm" }, CFG.range)
                if e then
                    useEntry(e)
                    Stats.breaks = Stats.breaks + 1
                else
                    local t = nearestTouch(CFG.range)
                    if t and t.lastPos then
                        blink(t.lastPos)
                        Stats.actions = Stats.actions + 1
                        Stats.target = t.name
                    end
                end
            end)
            if not ok then Stats.last = "farm: loi nhe" end
        end
        farmSleep()
    end
end)

--=====================================================================
-- TASK: GIANT RAINBOW (10 chest theo thứ tự) + event 105 chung
--=====================================================================
local Rainbow = { chests = 0, lastChest = 0 }

task.spawn(function()
    while running do
        if CFG.rainbow then
            pcall(function()
                -- ưu tiên chest rainbow / event
                local e = nearest({ "gumball", "event" }, 8000)
                if e then
                    useEntry(e)
                    Stats.breaks = Stats.breaks + 1
                    if os.clock() - Rainbow.lastChest > 0.5 then
                        Rainbow.lastChest = os.clock()
                        Rainbow.chests = Rainbow.chests + 1
                    end
                else
                    -- không thấy chest -> nhặt token/event part
                    local t = nearestTouch(8000)
                    if t and t.lastPos then blink(t.lastPos) end
                end
                -- bắn remote event/token (giãn cách)
                fireMatching({ "event", "rainbow", "token", "chest", "spin", "wheel", "party" }, {}, 1.2)
            end)
        end
        task.wait(0.12)
    end
end)

--=====================================================================
-- TASK: GUMBALL MACHINE
--=====================================================================
task.spawn(function()
    while running do
        if CFG.gumball then
            pcall(function()
                local e = nearest({ "gumball" }, 8000)
                if e then
                    -- bỏ qua chest để không tranh việc với farm; chỉ quay máy
                    local nm = lower(e.name)
                    if string.find(nm, "gumball", 1, true) or string.find(nm, "crank", 1, true)
                        or string.find(nm, "machine", 1, true) then
                        useEntry(e)
                        Stats.tokens = Stats.tokens + 1
                    end
                end
                fireMatching({ "gumball", "gum" }, {}, 2)
            end)
        end
        task.wait(0.5)
    end
end)

--=====================================================================
-- TASK: ANNIVERSARY GIFT
--=====================================================================
task.spawn(function()
    while running do
        if CFG.anniv then
            pcall(function()
                local e = nearest({ "anniv" }, 9000)
                if e then
                    useEntry(e)
                    Stats.actions = Stats.actions + 1
                    task.wait(0.3)
                end
                fireMatching({ "anniversary", "anniv", "freegift" }, {}, 3)
            end)
        end
        task.wait(1.2)
    end
end)

--=====================================================================
-- TASK: STREET PARTY / BÁN CHO COLLECTOR
--=====================================================================
task.spawn(function()
    while running do
        if CFG.party then
            pcall(function()
                -- collector đang đứng trong shop / street
                local e = nearest({ "store", "event" }, 9000)
                if e then
                    local nm = lower(e.name)
                    if string.find(nm, "collector", 1, true) or string.find(nm, "customer", 1, true)
                        or string.find(nm, "sell", 1, true) or string.find(nm, "serve", 1, true)
                        or string.find(nm, "trade", 1, true) or string.find(nm, "glow", 1, true) then
                        useEntry(e)
                        Stats.sales = Stats.sales + 1
                    end
                end
                fireMatching({ "sell", "collector", "customer", "trade", "serve", "sold" }, {}, 2)
                fireMatching({ "sellall", "sell", "quick" }, { true }, 4)
            end)
        end
        task.wait(0.8)
    end
end)

--=====================================================================
-- TASK: SQUISHY SHOP (booth / box / upgrade)
--=====================================================================
task.spawn(function()
    local lastUp, lastBox, lastStock = 0, 0, 0
    while running do
        if CFG.store then
            pcall(function()
                local now = os.clock()
                -- 1) stock kệ booth
                if now - lastStock > 3 then
                    lastStock = now
                    local e = nearest({ "store" }, 9000)
                    if e then
                        local nm = lower(e.name)
                        if string.find(nm, "booth", 1, true) or string.find(nm, "shelf", 1, true)
                            or string.find(nm, "stock", 1, true) or string.find(nm, "restock", 1, true) then
                            useEntry(e)
                        end
                    end
                    fireMatching({ "stock", "restock", "shelve", "boothshelf" }, {}, 3)
                    fireMatching({ "stockall", "autostock" }, { true }, 5)
                end
                -- 2) gộp box lên Celestial
                if CFG.combine and now - lastBox > 6 then
                    lastBox = now
                    fireMatching({ "combine", "merge", "fuse", "upgradebox" }, {}, 3)
                    local e = nearest({ "store" }, 9000)
                    if e and string.find(lower(e.name), "combine", 1, true) then useEntry(e) end
                end
                -- 3) mua upgrade / booth slot / register tier
                if CFG.upgrade and now - lastUp > 8 then
                    lastUp = now
                    fireMatching({ "upgrade", "boothslot", "slot", "register", "buyupgrade", "purchase" }, {}, 4)
                    local e = nearest({ "store" }, 9000)
                    if e then
                        local nm = lower(e.name)
                        if string.find(nm, "upgrade", 1, true) or string.find(nm, "register", 1, true)
                            or string.find(nm, "slot", 1, true) then
                            useEntry(e)
                        end
                    end
                end
                -- 4) nhận tiền bán
                fireMatching({ "collect", "claimcash", "cash", "takenote", "served" }, {}, 4)
            end)
        end
        task.wait(0.6)
    end
end)

--=====================================================================
-- TASK: BOOST TRƯỚC PARTY (Tier III)
--=====================================================================
task.spawn(function()
    local lastBoost = 0
    while running do
        if CFG.boosts then
            pcall(function()
                if os.clock() - lastBoost > 45 then
                    lastBoost = os.clock()
                    fireMatching({ "boost", "activateboost", "useboost", "tier" }, {}, 5)
                    local e = nearest({ "event", "store" }, 6000)
                    if e and string.find(lower(e.name), "boost", 1, true) then useEntry(e) end
                end
            end)
        end
        task.wait(2)
    end
end)

--=====================================================================
-- TASK: EGG
--=====================================================================
task.spawn(function()
    while running do
        if CFG.egg and CFG.eggName ~= "" then
            pcall(function()
                local want = lower(CFG.eggName)
                local origin = myPos()
                local best, bestD = nil, 12000
                for i = 1, #Cache.prompts do
                    local e = Cache.prompts[i]
                    if e.kind == "egg" and e.prompt and e.prompt.Parent then
                        local nm = lower(e.name)
                        if string.find(nm, want, 1, true) then
                            local pos = promptPos(e.prompt)
                            if pos then
                                local d = (pos - origin).Magnitude
                                if d < bestD then best, bestD = e, d end
                            end
                        end
                    end
                end
                if best then
                    useEntry(best)
                    Stats.hatches = Stats.hatches + 1
                else
                    fireMatching({ "hatch", "egg" }, {}, 2)
                    fireMatching({ "hatch", "egg" }, { want }, 3)
                end
            end)
        end
        task.wait(0.45)
    end
end)

--=====================================================================
-- TASK: CLAIM / RANK
--=====================================================================
task.spawn(function()
    while running do
        if CFG.claim then
            pcall(function()
                local e = nearest({ "claim" }, 9000)
                if e then useEntry(e) end
                fireMatching({ "claim", "reward", "mail", "seasonpass", "quest", "daily", "techreward" }, {}, 3)
                fireMatching({ "claimall", "claimallrewards" }, { true }, 6)
            end)
        end
        task.wait(1.5)
    end
end)

task.spawn(function()
    while running do
        if CFG.rank then
            pcall(function()
                local e = nearest({ "rank" }, 9000)
                if e then useEntry(e) end
                fireMatching({ "rebirth", "rankup", "ascend", "prestige", "evolve" }, {}, 5)
            end)
        end
        task.wait(3)
    end
end)

--=====================================================================
-- LEADERBOARD TRACKER (cập nhật liên tục)
--=====================================================================
local LB = {
    rows    = {},
    source  = "local",
    last    = 0,
    myRank  = "?",
    myScore = 0,
    hist    = {},
    rate    = 0,
}

local function extractRows(tbl, depth)
    depth = depth or 0
    if depth > 3 or type(tbl) ~= "table" then return nil end
    local rows = {}
    for _, v in pairs(tbl) do
        if type(v) == "table" then
            local nm, sc
            for k, vv in pairs(v) do
                local lk = lower(k)
                if type(vv) == "string" and #vv > 0 and #vv <= 40 and not nm then
                    if string.find(lk, "name", 1, true) or string.find(lk, "user", 1, true)
                        or string.find(lk, "player", 1, true) then
                        nm = vv
                    end
                elseif type(vv) == "number" and not sc then
                    if string.find(lk, "score", 1, true) or string.find(lk, "value", 1, true)
                        or string.find(lk, "point", 1, true) or string.find(lk, "amount", 1, true) then
                        sc = vv
                    end
                end
            end
            if nm and sc then rows[#rows + 1] = { name = nm, score = sc } end
        end
    end
    if #rows >= 3 then
        table.sort(rows, function(a, b) return a.score > b.score end)
        return rows
    end
    for _, v in pairs(tbl) do
        if type(v) == "table" then
            local r = extractRows(v, depth + 1)
            if r then return r end
        end
    end
    return nil
end

local function pollLB()
    local found = nil
    for i = 1, #Remotes do
        local r = Remotes[i]
        if r and r.Parent and r:IsA("RemoteFunction") then
            local nm = lower(r.Name)
            if string.find(nm, "leaderboard", 1, true) or string.find(nm, "ranking", 1, true)
                or string.find(nm, "leader", 1, true) or string.find(nm, "standing", 1, true)
                or string.find(nm, "top", 1, true) then
                local ok, res = pcall(function() return r:InvokeServer() end)
                if ok and type(res) == "table" then
                    local rows = extractRows(res)
                    if rows then found = rows break end
                end
                local ok2, res2 = pcall(function() return r:InvokeServer(LP) end)
                if not found and ok2 and type(res2) == "table" then
                    local rows2 = extractRows(res2)
                    if rows2 then found = rows2 break end
                end
            end
        end
    end
    if found then
        LB.rows = found
        LB.source = "game"
    else
        LB.source = "local"
    end
    -- xếp hạng của mình nếu có trong bảng
    LB.myRank = "?"
    for i = 1, #LB.rows do
        if LP and lower(LB.rows[i].name) == lower(LP.Name) then
            LB.myRank = tostring(i)
            break
        end
    end
end

task.spawn(function()
    pollLB()
    while running do
        if CFG.lbTrack then
            pcall(pollLB)
            LB.last = os.clock()
            -- điểm nội bộ: 1 sale = 1, 1 chest = 1 (proxy để biết mình đang tiến hay đứng)
            LB.myScore = Stats.sales + Stats.breaks + Stats.hatches
            table.insert(LB.hist, { t = os.clock(), v = LB.myScore })
            while #LB.hist > 90 do table.remove(LB.hist, 1) end
            if #LB.hist >= 2 then
                local first, last = LB.hist[1], LB.hist[#LB.hist]
                local dt = (last.t - first.t) / 60
                if dt > 0.05 then LB.rate = (last.v - first.v) / dt end
            end
        end
        task.wait(CFG.lbRate)
    end
end)

--=====================================================================
-- CHARACTER
--=====================================================================
local flyConn, flyBV, flyBG
local function stopFly()
    if flyConn then flyConn:Disconnect() flyConn = nil end
    if flyBV then flyBV:Destroy() flyBV = nil end
    if flyBG then flyBG:Destroy() flyBG = nil end
end

local function startFly()
    stopFly()
    local hrp = getHRP()
    if not hrp then return end
    flyBV = Instance.new("BodyVelocity")
    flyBV.Name = "HN_Fly"
    flyBV.MaxForce = Vector3.new(1e5, 1e5, 1e5)
    flyBV.Velocity = Vector3.zero
    flyBV.Parent = hrp
    flyBG = Instance.new("BodyGyro")
    flyBG.Name = "HN_FlyGyro"
    flyBG.MaxTorque = Vector3.new(1e5, 1e5, 1e5)
    flyBG.P = 9000
    flyBG.D = 500
    flyBG.CFrame = hrp.CFrame
    flyBG.Parent = hrp
    local speed = 90
    flyConn = RUN.RenderStepped:Connect(function()
        local h = getHRP()
        if not h or not CFG.fly then return end
        local cam = WS.CurrentCamera
        local dir = Vector3.zero
        if cam then
            local cf = cam.CFrame
            local f = Vector3.new(cf.LookVector.X, 0, cf.LookVector.Z).Unit
            if UIS:IsKeyDown(Enum.KeyCode.W) then dir = dir + f end
            if UIS:IsKeyDown(Enum.KeyCode.S) then dir = dir - f end
            if UIS:IsKeyDown(Enum.KeyCode.A) then dir = dir - cf.RightVector end
            if UIS:IsKeyDown(Enum.KeyCode.D) then dir = dir + cf.RightVector end
        end
        if UIS:IsKeyDown(Enum.KeyCode.Space) then dir = dir + Vector3.new(0, 1, 0) end
        if UIS:IsKeyDown(Enum.KeyCode.LeftControl) then dir = dir - Vector3.new(0, 1, 0) end
        if flyBV then flyBV.Velocity = dir * speed end
        if flyBG then flyBG.CFrame = CFrame.new(h.Position) end
        local hum = getHum()
        if hum then hum.PlatformStand = true end
    end)
end

task.spawn(function()
    while running do
        pcall(function()
            local hum = getHum()
            if hum then
                local spd = CFG.speedValue or 50
                if CFG.safeMode and spd > 60 then spd = 60 end
                hum.WalkSpeed = CFG.speedOn and spd or 16
                hum.JumpPower = CFG.speedOn and 60 or 50
                if CFG.noclip and not CFG.safeMode then
                    local c = LP.Character
                    if c then
                        for _, p in pairs(c:GetDescendants()) do
                            if p:IsA("BasePart") then p.CanCollide = false end
                        end
                    end
                end
            end
        end)
        task.wait(0.4)
    end
end)

task.spawn(function()
    while running do
        if CFG.fly then
            if not flyConn then pcall(startFly) end
        else
            if flyConn then pcall(stopFly) end
            local hum = getHum()
            if hum and hum.PlatformStand then hum.PlatformStand = false end
        end
        task.wait(0.5)
    end
end)

task.spawn(function()
    while running do
        if CFG.antiafk then
            pcall(function() VU:CaptureController() end)
            pcall(function() VU:ClickButton1(Vector2.new(0, 0)) end)
        end
        task.wait(55)
    end
end)

task.spawn(function()
    local idle = os.clock()
    local lastPlace = Stats.actions
    while running do
        if CFG.autoRejoin and not CFG.safeMode then
            if Stats.actions ~= lastPlace then
                lastPlace = Stats.actions
                idle = os.clock()
            end
            if os.clock() - idle > 90 then
                idle = os.clock()
                pcall(function() TPS:Teleport(game.PlaceId, LP) end)
            end
        end
        task.wait(5)
    end
end)

--=====================================================================
-- TỐI ƯU FPS
--=====================================================================
local Opt = { stored = {}, applied = {} }

local function stripFx(on)
    pcall(function()
        if on then
            for _, d in ipairs(WS:GetDescendants()) do
                if d:IsA("ParticleEmitter") or d:IsA("Trail") or d:IsA("Beam")
                    or d:IsA("Smoke") or d:IsA("Fire") or d:IsA("Sparkles") then
                    if d.Enabled then
                        Opt.stored[d] = true
                        d.Enabled = false
                    end
                elseif d:IsA("Texture") or d:IsA("Decal") then
                    if d.Transparency < 1 then
                        Opt.stored[d] = d.Transparency
                        d.Transparency = 1
                    end
                end
            end
        else
            for obj, val in pairs(Opt.stored) do
                pcall(function()
                    if obj:IsA("Texture") or obj:IsA("Decal") then
                        obj.Transparency = val
                    else
                        obj.Enabled = val
                    end
                end)
            end
            Opt.stored = {}
        end
    end)
end

local function setLight(on)
    pcall(function()
        local L = game:GetService("Lighting")
        if on then
            L.GlobalShadows = false
            L.Brightness = 1
            L.EnvironmentDiffuseScale = 0
            L.EnvironmentSpecularScale = 0
            L.FogEnd = 100000
            L.ClockTime = 14
            pcall(function() L.ShadowSoftness = 0 end)
        else
            L.GlobalShadows = true
            L.Brightness = 2
        end
    end)
end

local function setOthers(on)
    pcall(function()
        for _, p in ipairs(Players:GetPlayers()) do
            if p ~= LP and p.Character then
                for _, d in ipairs(p.Character:GetDescendants()) do
                    if d:IsA("BasePart") then
                        d.LocalTransparencyModifier = on and 1 or 0
                    end
                end
            end
        end
    end)
end

local function setRender(on)
    pcall(function()
        if on then
            RUN:Set3dRenderingEnabled(false)
        else
            RUN:Set3dRenderingEnabled(true)
        end
    end)
    if not on then
        pcall(function()
            settings().Rendering.QualityLevel = Enum.QualityLevel.Level10
        end)
    end
end

local function applyOptimize()
    if CFG.noFx then stripFx(true) elseif Opt.stored then stripFx(false) end
    setLight(CFG.lowLight)
    setOthers(CFG.hideOthers)
end

task.spawn(function()
    while running do
        if CFG.hideOthers then pcall(function() setOthers(true) end) end
        task.wait(5)
    end
end)

--=====================================================================
-- ESP
--=====================================================================
local espFolder
local function clearEsp()
    if espFolder then pcall(function() espFolder:Destroy() end) end
    espFolder = nil
end

local function drawEsp()
    clearEsp()
    if not CFG.esp then return end
    pcall(function()
        espFolder = Instance.new("Folder")
        espFolder.Name = "HN_ESP"
        espFolder.Parent = game:GetService("CoreGui")
    end)
    if not espFolder then return end
    local colors = {
        anniv = Color3.fromRGB(255, 220, 90),
        gumball = Color3.fromRGB(255, 120, 200),
        egg = Color3.fromRGB(120, 220, 255),
        claim = Color3.fromRGB(120, 255, 160),
        rank = Color3.fromRGB(255, 180, 120),
        store = Color3.fromRGB(180, 160, 255),
        event = Color3.fromRGB(255, 140, 120),
        farm = Color3.fromRGB(150, 255, 150),
    }
    local n = 0
    for i = 1, #Cache.prompts do
        local e = Cache.prompts[i]
        local p = e.prompt and e.prompt.Parent
        if p then
            local target = p
            if p:IsA("Attachment") then target = p.Parent end
            if target and target:IsA("BasePart") then
                local h = Instance.new("Highlight")
                h.Adornee = target
                h.FillColor = colors[e.kind] or Color3.new(1, 1, 1)
                h.OutlineColor = colors[e.kind] or Color3.new(1, 1, 1)
                h.FillTransparency = 0.55
                h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
                h.Parent = espFolder
                n = n + 1
                if n >= 180 then break end
            end
        end
    end
end

--=====================================================================
-- GUI
--=====================================================================
local function mk(class, props, parent)
    local o = Instance.new(class)
    for k, v in pairs(props or {}) do
        o[k] = v
    end
    if parent then o.Parent = parent end
    return o
end

pcall(function()
    local old = game:GetService("CoreGui"):FindFirstChild("HN_Hub_GUI")
    if old then old:Destroy() end
end)

local gui = mk("ScreenGui", {
    Name = "HN_Hub_GUI",
    ResetOnSpawn = false,
    ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
    IgnoreGuiInset = true,
})

local parentOk = pcall(function() gui.Parent = game:GetService("CoreGui") end)
if not parentOk then gui.Parent = LP:WaitForChild("PlayerGui") end

local main = mk("Frame", {
    Size = UDim2.new(0, 420, 0, 500),
    Position = UDim2.new(0, 40, 0, 60),
    BackgroundColor3 = Color3.fromRGB(16, 16, 22),
    BorderSizePixel = 0,
    Active = true,
    Draggable = true,
}, gui)
mk("UICorner", { CornerRadius = UDim.new(0, 12) }, main)
mk("UIStroke", { Color = Color3.fromRGB(255, 90, 140), Thickness = 1.6 }, main)

-- header
local head = mk("Frame", {
    Size = UDim2.new(1, 0, 0, 40),
    BackgroundColor3 = Color3.fromRGB(26, 18, 26),
    BorderSizePixel = 0,
}, main)
mk("UICorner", { CornerRadius = UDim.new(0, 12) }, head)
mk("TextLabel", {
    Size = UDim2.new(1, -110, 1, 0),
    Position = UDim2.new(0, 12, 0, 0),
    BackgroundTransparency = 1,
    Text = "HN HUB · KAITUN v3",
    TextColor3 = Color3.fromRGB(255, 110, 170),
    Font = Enum.Font.GothamBlack,
    TextSize = 15,
    TextXAlignment = Enum.TextXAlignment.Left,
}, head)
local dot = mk("TextLabel", {
    Size = UDim2.new(0, 8, 0, 8),
    Position = UDim2.new(1, -96, 0, 16),
    BackgroundColor3 = Color3.fromRGB(80, 240, 140),
    BorderSizePixel = 0,
    Text = "",
}, head)
mk("UICorner", { CornerRadius = UDim.new(1, 0) }, dot)
mk("TextLabel", {
    Size = UDim2.new(0, 60, 0, 20),
    Position = UDim2.new(1, -84, 0, 10),
    BackgroundTransparency = 1,
    Text = "UPD 105",
    TextColor3 = Color3.fromRGB(160, 160, 180),
    Font = Enum.Font.Code,
    TextSize = 11,
}, head)
local closeBtn = mk("TextButton", {
    Size = UDim2.new(0, 28, 0, 26),
    Position = UDim2.new(1, -36, 0, 7),
    BackgroundColor3 = Color3.fromRGB(60, 26, 36),
    Text = "X",
    TextColor3 = Color3.fromRGB(255, 120, 150),
    Font = Enum.Font.GothamBold,
    TextSize = 14,
    BorderSizePixel = 0,
}, head)
mk("UICorner", { CornerRadius = UDim.new(0, 6) }, closeBtn)

-- hud line
local hud = mk("TextLabel", {
    Size = UDim2.new(1, -20, 0, 20),
    Position = UDim2.new(0, 10, 0, 44),
    BackgroundTransparency = 1,
    Text = "...",
    TextColor3 = Color3.fromRGB(150, 150, 170),
    Font = Enum.Font.Code,
    TextSize = 11,
    TextXAlignment = Enum.TextXAlignment.Left,
}, main)

-- tab bar
local tabBar = mk("Frame", {
    Size = UDim2.new(1, -16, 0, 28),
    Position = UDim2.new(0, 8, 0, 68),
    BackgroundTransparency = 1,
}, main)
mk("UIListLayout", {
    FillDirection = Enum.FillDirection.Horizontal,
    Padding = UDim.new(0, 4),
    SortOrder = Enum.SortOrder.LayoutOrder,
}, tabBar)

local pages = {}
local tabBtns = {}
local function showTab(name)
    for k, p in pairs(pages) do p.Visible = (k == name) end
    for k, b in pairs(tabBtns) do
        b.BackgroundColor3 = (k == name) and Color3.fromRGB(70, 26, 46) or Color3.fromRGB(30, 30, 40)
        b.TextColor3 = (k == name) and Color3.fromRGB(255, 140, 180) or Color3.fromRGB(170, 170, 190)
    end
end

local function makeTab(name, label)
    local b = mk("TextButton", {
        Size = UDim2.new(0, 64, 1, 0),
        BackgroundColor3 = Color3.fromRGB(30, 30, 40),
        Text = label,
        TextColor3 = Color3.fromRGB(170, 170, 190),
        Font = Enum.Font.GothamBold,
        TextSize = 11,
        BorderSizePixel = 0,
        AutoButtonColor = true,
    }, tabBar)
    mk("UICorner", { CornerRadius = UDim.new(0, 6) }, b)
    local page = mk("ScrollingFrame", {
        Size = UDim2.new(1, -16, 1, -108),
        Position = UDim2.new(0, 8, 0, 100),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ScrollBarThickness = 4,
        CanvasSize = UDim2.new(0, 0, 0, 1200),
        Visible = false,
    }, main)
    mk("UIListLayout", { Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder }, page)
    mk("UIPadding", { PaddingTop = UDim.new(0, 2), PaddingBottom = UDim.new(0, 8) }, page)
    pages[name] = page
    tabBtns[name] = b
    b.MouseButton1Click:Connect(function() showTab(name) end)
    return page
end

local function section(page, text)
    mk("TextLabel", {
        Size = UDim2.new(1, 0, 0, 22),
        BackgroundTransparency = 1,
        Text = "— " .. text .. " —",
        TextColor3 = Color3.fromRGB(255, 120, 170),
        Font = Enum.Font.GothamBold,
        TextSize = 11,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, page)
end

local function toggle(page, text, default, cb)
    local btn = mk("TextButton", {
        Size = UDim2.new(1, 0, 0, 28),
        BackgroundColor3 = default and Color3.fromRGB(52, 22, 38) or Color3.fromRGB(30, 30, 40),
        Text = "",
        BorderSizePixel = 0,
        AutoButtonColor = true,
    }, page)
    mk("UICorner", { CornerRadius = UDim.new(0, 6) }, btn)
    mk("TextLabel", {
        Size = UDim2.new(1, -70, 1, 0),
        Position = UDim2.new(0, 10, 0, 0),
        BackgroundTransparency = 1,
        Text = text,
        TextColor3 = Color3.fromRGB(225, 225, 235),
        Font = Enum.Font.Gotham,
        TextSize = 12,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, btn)
    local state = default
    local pill = mk("TextLabel", {
        Size = UDim2.new(0, 48, 0, 19),
        Position = UDim2.new(1, -54, 0, 4),
        BackgroundColor3 = default and Color3.fromRGB(255, 90, 150) or Color3.fromRGB(55, 55, 68),
        Text = default and "ON" or "OFF",
        TextColor3 = default and Color3.fromRGB(20, 12, 18) or Color3.fromRGB(160, 160, 175),
        Font = Enum.Font.GothamBold,
        TextSize = 10,
        BorderSizePixel = 0,
    }, btn)
    mk("UICorner", { CornerRadius = UDim.new(0, 4) }, pill)
    btn.MouseButton1Click:Connect(function()
        state = not state
        pill.Text = state and "ON" or "OFF"
        pill.BackgroundColor3 = state and Color3.fromRGB(255, 90, 150) or Color3.fromRGB(55, 55, 68)
        pill.TextColor3 = state and Color3.fromRGB(20, 12, 18) or Color3.fromRGB(160, 160, 175)
        btn.BackgroundColor3 = state and Color3.fromRGB(52, 22, 38) or Color3.fromRGB(30, 30, 40)
        if cb then pcall(cb, state) end
        pcall(saveCfg)
    end)
    return btn
end

local function button(page, text, cb, color)
    local btn = mk("TextButton", {
        Size = UDim2.new(1, 0, 0, 30),
        BackgroundColor3 = color or Color3.fromRGB(38, 38, 50),
        Text = text,
        TextColor3 = Color3.fromRGB(225, 225, 240),
        Font = Enum.Font.GothamBold,
        TextSize = 12,
        BorderSizePixel = 0,
        AutoButtonColor = true,
    }, page)
    mk("UICorner", { CornerRadius = UDim.new(0, 6) }, btn)
    btn.MouseButton1Click:Connect(function() pcall(cb) end)
    return btn
end

local function box(page, placeholder, default, cb)
    local t = mk("TextBox", {
        Size = UDim2.new(1, 0, 0, 28),
        BackgroundColor3 = Color3.fromRGB(26, 26, 34),
        Text = default or "",
        PlaceholderText = placeholder,
        TextColor3 = Color3.fromRGB(230, 230, 240),
        PlaceholderColor3 = Color3.fromRGB(120, 120, 138),
        Font = Enum.Font.Gotham,
        TextSize = 12,
        ClearTextOnFocus = false,
        BorderSizePixel = 0,
    }, page)
    mk("UICorner", { CornerRadius = UDim.new(0, 6) }, t)
    mk("UIPadding", { PaddingLeft = UDim.new(0, 8) }, t)
    t.FocusLost:Connect(function()
        if cb then pcall(cb, t.Text) end
        pcall(saveCfg)
    end)
    return t
end

--=====================================================================
-- TAB: KAITUN
--=====================================================================
local pK = makeTab("kaitun", "KAITUN")
section(pK, "TỔNG")
button(pK, "🔥  BẬT KAITUN FULL (làm hết)", function()
    CFG.farm = true
    CFG.rainbow = true
    CFG.gumball = true
    CFG.anniv = true
    CFG.party = true
    CFG.boosts = true
    CFG.store = true
    CFG.combine = true
    CFG.upgrade = true
    CFG.claim = true
    CFG.rank = true
    CFG.lbTrack = true
    CFG.climb = true
    CFG.noFx = true
    CFG.lowLight = true
    CFG.antiafk = true
    CFG.safeMode = true
    CFG.autoRejoin = false
    CFG.speedOn = false
    CFG.fly = false
    CFG.noclip = false
    rebuildCache()
    notify("KAITUN FULL: đang tự làm hết (safe mode, không kick) — treo máy là được", 5)
end, Color3.fromRGB(90, 24, 48))

section(pK, "FARM")
toggle(pK, "Auto Farm (breakable / chest)", CFG.farm, function(v) CFG.farm = v end)
box(pK, "Tốc độ farm - giây (0.12 mặc định safe, lag thì 0.2)", tostring(CFG.farmDelay), function(txt)
    local n = tonumber(txt)
    if n and n >= 0.01 then CFG.farmDelay = n end
end)

section(pK, "CHỐNG KICK / RS SV")
toggle(pK, "🛡 Safe mode (khuyên bật — tắt là dễ bị kick)", CFG.safeMode, function(v) CFG.safeMode = v end)
box(pK, "Giãn cách teleport - giây (0.45 mặc định, hay kick thì 0.8)", tostring(CFG.tpCooldown), function(txt)
    local n = tonumber(txt)
    if n and n >= 0.1 then CFG.tpCooldown = n end
end)
button(pK, "🩹 Fix ngay (safe + tắt fly/noclip/rejoin)", function()
    CFG.safeMode = true
    CFG.autoRejoin = false
    CFG.speedOn = false
    CFG.fly = false
    CFG.noclip = false
    CFG.farmDelay = math.max(tonumber(CFG.farmDelay) or 0, 0.12)
    CFG.tpCooldown = math.max(tonumber(CFG.tpCooldown) or 0, 0.45)
    pcall(stopFly)
    local hum = getHum()
    if hum then
        hum.WalkSpeed = 16
        hum.PlatformStand = false
    end
    notify("Đã bật safe mode + tắt mấy cái dễ kick. Treo lại thử.", 5)
end, Color3.fromRGB(28, 60, 46))
toggle(pK, "Farm thêm kiểu click chuột (dự phòng)", false, function(v)
    CFG.farmMode = v and "Both" or "Prompt"
end)

section(pK, "NHẬN THƯỞNG")
toggle(pK, "Auto Claim (reward / mail / season)", CFG.claim, function(v) CFG.claim = v end)
toggle(pK, "Auto Rank / Rebirth", CFG.rank, function(v) CFG.rank = v end)
toggle(pK, "Auto Egg", CFG.egg, function(v) CFG.egg = v end)
box(pK, "Tên egg muốn hatch (vd: Gumball Egg)", CFG.eggName, function(txt) CFG.eggName = txt end)

section(pK, "LEADERBOARD (cập nhật liên tục)")
toggle(pK, "Theo dõi LB liên tục", CFG.lbTrack, function(v) CFG.lbTrack = v end)
box(pK, "Chu kỳ cập nhật - giây (mặc định 6)", tostring(CFG.lbRate), function(txt)
    local n = tonumber(txt)
    if n and n >= 1 then CFG.lbRate = n end
end)
toggle(pK, "Auto climb (bám điểm LB)", CFG.climb, function(v) CFG.climb = v end)
button(pK, "Cập nhật LB ngay", function()
    pollLB()
    notify("LB: " .. tostring(LB.source) .. " · " .. tostring(#LB.rows) .. " dòng", 3)
end)

section(pK, "KHÁC")
button(pK, "Quét lại map (reset cache)", function()
    Cache.built = 0
    rebuildCache()
    pcall(indexRemotes)
    notify("Đã quét lại map", 2)
end)
box(pK, "Thêm từ khoá farm (tên object mới của upd)", "", function(txt)
    local t = lower(txt)
    if t ~= "" and not hasAny(t, KW.farm) then
        table.insert(KW.farm, t)
        Cache.built = 0
        notify("Đã thêm: " .. t, 2)
    end
end)
button(pK, "Teleport tới breakable gần nhất", function()
    local e = nearest({ "farm" }, 9000)
    if e and e.lastPos then blink(e.lastPos) else notify("Không thấy breakable", 2) end
end)
button(pK, "Ẩn / hiện menu (RightShift)", function() main.Visible = not main.Visible end)

--=====================================================================
-- TAB: UPD 105
--=====================================================================
local pU = makeTab("upd105", "UPD 105")
section(pU, "GUMBALL RUSH (5/12)")
toggle(pU, "Giant Rainbow — phá 10 chest", CFG.rainbow, function(v) CFG.rainbow = v end)
toggle(pU, "Gumball Machine — quay liên tục", CFG.gumball, function(v) CFG.gumball = v end)
toggle(pU, "Anniversary Gift — nhận hết (tối đa 16)", CFG.anniv, function(v) CFG.anniv = v end)
toggle(pU, "Street Party — tự bán cho collector", CFG.party, function(v) CFG.party = v end)
toggle(pU, "Tier III Boost trước party", CFG.boosts, function(v) CFG.boosts = v end)
button(pU, "Teleport tới Giant Rainbow", function()
    local e = nearest({ "gumball", "event" }, 12000)
    if e and e.lastPos then blink(e.lastPos) else notify("Rainbow chưa mở (2 tiếng/lần, mở 45 phút)", 3) end
end)
button(pU, "Teleport tới Gumball Machine", function()
    local e = nearest({ "gumball" }, 12000)
    if e and e.lastPos then blink(e.lastPos) else notify("Không thấy máy gumball", 2) end
end)
button(pU, "Teleport tới Anniversary Gift", function()
    local e = nearest({ "anniv" }, 12000)
    if e and e.lastPos then blink(e.lastPos) else notify("Không thấy pad gift", 2) end
end)

section(pU, "SQUISHY SHOP")
toggle(pU, "Tự stock kệ booth", CFG.store, function(v) CFG.store = v end)
toggle(pU, "Gộp box lên Celestial", CFG.combine, function(v) CFG.combine = v end)
toggle(pU, "Mua upgrade / booth slot (tới 16)", CFG.upgrade, function(v) CFG.upgrade = v end)
button(pU, "Bán hết cho khách ngay", function()
    fireMatching({ "sell", "sellall", "collector", "customer" }, {}, 0)
    notify("Đã bán", 2)
end)

section(pU, "TRẠNG THÁI EVENT")
local evLabel = mk("TextLabel", {
    Size = UDim2.new(1, 0, 0, 74),
    BackgroundColor3 = Color3.fromRGB(24, 24, 32),
    Text = "",
    TextColor3 = Color3.fromRGB(210, 210, 225),
    Font = Enum.Font.Code,
    TextSize = 11,
    TextXAlignment = Enum.TextXAlignment.Left,
    TextWrapped = true,
}, pU)
mk("UICorner", { CornerRadius = UDim.new(0, 6) }, evLabel)
mk("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingTop = UDim.new(0, 6) }, evLabel)

--=====================================================================
-- TAB: NHÂN VẬT
--=====================================================================
local pC = makeTab("char", "NHÂN VẬT")
section(pC, "DI CHUYỂN")
toggle(pC, "Speed", CFG.speedOn, function(v) CFG.speedOn = v end)
box(pC, "Tốc độ (mặc định 50)", tostring(CFG.speedValue), function(txt)
    local n = tonumber(txt)
    if n then CFG.speedValue = n end
end)
toggle(pC, "Fly (WASD + Space/Ctrl)", CFG.fly, function(v) CFG.fly = v end)
toggle(pC, "Noclip", CFG.noclip, function(v) CFG.noclip = v end)
toggle(pC, "Anti-AFK", CFG.antiafk, function(v) CFG.antiafk = v end)
toggle(pC, "Auto Rejoin khi map trống", CFG.autoRejoin, function(v) CFG.autoRejoin = v end)
button(pC, "Teleport về Spawn", function()
    local sp = WS:FindFirstChildOfClass("SpawnLocation")
    if sp then blink(sp.Position) end
end)

section(pC, "TỐI ƯU FPS")
toggle(pC, "Xoá particle / texture", CFG.noFx, function(v)
    CFG.noFx = v
    applyOptimize()
end)
toggle(pC, "Hạ sáng / tắt bóng", CFG.lowLight, function(v)
    CFG.lowLight = v
    applyOptimize()
end)
toggle(pC, "Ẩn người chơi khác", CFG.hideOthers, function(v)
    CFG.hideOthers = v
    setOthers(v)
end)
toggle(pC, "Tắt render 3D (FPS cao nhất)", CFG.noRender, function(v)
    CFG.noRender = v
    setRender(v)
end)
toggle(pC, "ESP vật phẩm", CFG.esp, function(v)
    CFG.esp = v
    drawEsp()
end)
button(pC, "⚡ FULL COMBO TỐI ƯU", function()
    CFG.noFx = true
    CFG.lowLight = true
    CFG.hideOthers = true
    CFG.antiafk = true
    applyOptimize()
    notify("Full combo tối ưu: FPS lên rõ", 3)
end, Color3.fromRGB(28, 60, 46))

--=====================================================================
-- TAB: LB
--=====================================================================
local pL = makeTab("lb", "LB")
section(pL, "BẢNG XẾP HẠNG — LIVE")
local lbHead = mk("TextLabel", {
    Size = UDim2.new(1, 0, 0, 22),
    BackgroundTransparency = 1,
    Text = "đang tải...",
    TextColor3 = Color3.fromRGB(255, 150, 190),
    Font = Enum.Font.Code,
    TextSize = 11,
    TextXAlignment = Enum.TextXAlignment.Left,
}, pL)
local lbBody = mk("TextLabel", {
    Size = UDim2.new(1, 0, 0, 210),
    BackgroundColor3 = Color3.fromRGB(22, 22, 30),
    Text = "",
    TextColor3 = Color3.fromRGB(215, 215, 230),
    Font = Enum.Font.Code,
    TextSize = 11,
    TextXAlignment = Enum.TextXAlignment.Left,
    TextYAlignment = Enum.TextYAlignment.Top,
    TextWrapped = true,
}, pL)
mk("UICorner", { CornerRadius = UDim.new(0, 6) }, lbBody)
mk("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingTop = UDim.new(0, 6) }, lbBody)

section(pL, "TIẾN ĐỘ CỦA BẠN")
local myLabel = mk("TextLabel", {
    Size = UDim2.new(1, 0, 0, 88),
    BackgroundColor3 = Color3.fromRGB(22, 22, 30),
    Text = "",
    TextColor3 = Color3.fromRGB(190, 235, 210),
    Font = Enum.Font.Code,
    TextSize = 11,
    TextXAlignment = Enum.TextXAlignment.Left,
    TextYAlignment = Enum.TextYAlignment.Top,
    TextWrapped = true,
}, pL)
mk("UICorner", { CornerRadius = UDim.new(0, 6) }, myLabel)
mk("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingTop = UDim.new(0, 6) }, myLabel)

button(pL, "Làm mới bảng ngay", function() pollLB() end)
box(pL, "Chu kỳ cập nhật (giây)", tostring(CFG.lbRate), function(txt)
    local n = tonumber(txt)
    if n and n >= 1 then CFG.lbRate = n end
end)

--=====================================================================
-- TAB: KHÁC
--=====================================================================
local pO = makeTab("other", "KHÁC")
section(pO, "THÔNG TIN")
local infoLabel = mk("TextLabel", {
    Size = UDim2.new(1, 0, 0, 120),
    BackgroundColor3 = Color3.fromRGB(22, 22, 30),
    Text = "",
    TextColor3 = Color3.fromRGB(200, 200, 215),
    Font = Enum.Font.Code,
    TextSize = 11,
    TextXAlignment = Enum.TextXAlignment.Left,
    TextYAlignment = Enum.TextYAlignment.Top,
    TextWrapped = true,
}, pO)
mk("UICorner", { CornerRadius = UDim.new(0, 6) }, infoLabel)
mk("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingTop = UDim.new(0, 6) }, infoLabel)

section(pO, "CÔNG CỤ")
button(pO, "Tắt hết auto (farm/event/shop)", function()
    CFG.farm = false
    CFG.rainbow = false
    CFG.gumball = false
    CFG.anniv = false
    CFG.party = false
    CFG.store = false
    CFG.combine = false
    CFG.upgrade = false
    CFG.claim = false
    CFG.rank = false
    CFG.egg = false
    CFG.boosts = false
    notify("Đã tắt auto. Bật lại bằng nút KAITUN FULL", 3)
end)
button(pO, "Destroy Hub (xoá hết)", function()
    running = false
    pcall(function() gui:Destroy() end)
    clearEsp()
    stopFly()
end, Color3.fromRGB(70, 24, 30))

--=====================================================================
-- HUD LOOP
--=====================================================================
task.spawn(function()
    local frames, last = 0, os.clock()
    local lastActions, lastT = Stats.actions, os.clock()
    while running do
        frames = frames + 1
        local now = os.clock()
        if now - last >= 1 then
            Stats.fps = math.floor(frames / (now - last) + 0.5)
            frames = 0
            last = now
        end
        if now - lastT >= 1 then
            Stats.aps = math.floor((Stats.actions - lastActions) / (now - lastT) + 0.5)
            lastActions, lastT = Stats.actions, now
        end
        pcall(function()
            hud.Text = string.format("FPS %d | act/s %d | break %d | sale %d | token %d",
                Stats.fps, Stats.aps, Stats.breaks, Stats.sales, Stats.tokens)
            evLabel.Text = string.format(
                "Rainbow  : %d chest\nGumball  : %d quay\nSale     : %d\nHatch    : %d\nTarget   : %s",
                Rainbow.chests, Stats.tokens, Stats.sales, Stats.hatches, tostring(Stats.target)
            )
            local lines = {}
            if #LB.rows > 0 then
                lbHead.Text = string.format("nguồn: %s · %s · cập nhật %ds", tostring(LB.source), "live", math.floor(CFG.lbRate))
                for i = 1, math.min(#LB.rows, 10) do
                    lines[#lines + 1] = string.format("%2d. %-16s %s", i, tostring(LB.rows[i].name), fmt(LB.rows[i].score))
                end
            else
                lbHead.Text = "nguồn: local (game chưa trả bảng) · vẫn theo dõi liên tục"
                lines[#lines + 1] = "Chưa lấy được bảng từ game — hiển thị tiến độ của bạn:"
                lines[#lines + 1] = string.format("break %d · sale %d · hatch %d", Stats.breaks, Stats.sales, Stats.hatches)
                lines[#lines + 1] = string.format("điểm nội bộ: %s", fmt(LB.myScore))
            end
            lbBody.Text = table.concat(lines, "\n")
            myLabel.Text = string.format(
                "Hạng của bạn : %s\nĐiểm nội bộ  : %s\nTốc độ       : %s / phút\nSale         : %d\nBreak        : %d\nHatch        : %d",
                tostring(LB.myRank), fmt(LB.myScore), fmt(math.floor(LB.rate)), Stats.sales, Stats.breaks, Stats.hatches
            )
            infoLabel.Text = string.format(
                "Coins    : %s\nDiamonds : %s\nPets     : %s\nCache    : %d prompt\nAct      : %d\nChạy     : %s",
                tostring(getStat("coin") or "?"),
                tostring(getStat("diamond") or "?"),
                tostring(getStat("pet") or "?"),
                Cache.count,
                Stats.actions,
                tostring(running)
            )
        end)
        task.wait(1)
    end
end)

-- ESP refresh
task.spawn(function()
    while running do
        if CFG.esp then pcall(drawEsp) end
        task.wait(4)
    end
end)

--=====================================================================
-- BOOT
--=====================================================================
showTab("kaitun")
closeBtn.MouseButton1Click:Connect(function() main.Visible = false end)
UIS.InputBegan:Connect(function(input, gp)
    if gp then return end
    if input.KeyCode == Enum.KeyCode.RightShift then
        main.Visible = not main.Visible
    end
end)

task.spawn(function()
    pcall(applyOptimize)
    pcall(function() setRender(CFG.noRender) end)
end)

getgenv().HN_Hub.Cache = Cache
getgenv().HN_Hub.LB = LB
getgenv().HN_Hub.notify = notify

notify("HN Hub Kaitun v3.1 (safe mode bật sẵn) — upd 105. RightShift ẩn/hiện", 5)
