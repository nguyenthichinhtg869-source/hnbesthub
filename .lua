--=====================================================================
--  HN HUB  ·  KAITUN v4  "NO-KICK"
--  Pet Simulator 99  ·  Update 105 (Gumball Rush)
-----------------------------------------------------------------------
--  Bản này dựng lại phần lõi vì v3 bị đá về server (rs sv):
--   1. BỎ HOÀN TOÀN spam RemoteEvent (v3 bắn remote rỗng mỗi 1.2s
--      -> anti-cheat của game coi là exploit -> kick)
--   2. Chỉ còn 1 luồng hành động duy nhất (v3 có 5 luồng cùng
--      teleport + bắn prompt một lúc -> 20-30 cú dịch chuyển/giây)
--   3. Mặc định KHÔNG dịch chuyển: đi bộ tới mục tiêu bằng
--      Humanoid:MoveTo (như người chơi thật). Muốn nhanh thì bật
--      "Dịch chuyển" trong tab AN TOÀN, tự chịu rủi ro.
--   4. Có đồng hồ ping/FPS: ping cao hoặc vừa chết là tự nghỉ,
--      tránh rớt mạng -> Roblox đá sang server mới.
--   5. Menu làm lại cho điện thoại: có thanh cuộn, chữ không đè
--      nhau, đóng ra vẫn mở lại được bằng nút tròn nhỏ.
-----------------------------------------------------------------------
--  Dùng: dán cả file vào Delta / Xeno / Solara / Wave -> Execute
--  Nút tròn 🤖 (góc trái) để ẩn/hiện menu trên điện thoại.
--=====================================================================

local Players = game:GetService("Players")
local RS      = game:GetService("ReplicatedStorage")
local WS      = game:GetService("Workspace")
local RUN     = game:GetService("RunService")
local UIS     = game:GetService("UserInputService")
local VIM     = game:GetService("VirtualInputManager")
local VU      = game:GetService("VirtualUser")
local Stats_s = game:GetService("Stats")
local LP      = Players.LocalPlayer

local running = true

--=====================================================================
-- CONFIG
--=====================================================================
local CFG = {
    kaitun     = false,      -- bật là tự làm hết
    farm       = true,       -- phá breakable / chest
    event      = true,       -- event 105: rainbow, gumball, gift, party, squishy
    claim      = true,       -- nhận thưởng
    rank       = true,       -- rebirth / rank up
    egg        = false,      -- hatch egg (điền tên bên dưới nếu muốn)
    eggName    = "",
    store      = true,       -- booth / stock / collector
    -- an toàn
    safeLevel  = 2,          -- 1 = chậm nhất, 2 = vừa, 3 = nhanh
    useTP      = false,      -- DỊCH CHUYỂN: tắt = đi bộ (an toàn nhất)
    range      = 300,        -- bán kính tìm mục tiêu (stud)
    -- nhân vật
    antiafk    = true,
    speedOn    = false,
    speedValue = 24,
    -- hiệu năng
    noFx       = true,
    lowLight   = false,
    hideOthers = false,
    -- nội bộ
    bootDelay  = 6,          -- chờ map load xong mới làm
    pingLimit  = 420,        -- ping vượt ngưỡng này thì tự nghỉ 8s
}

local SAFE_PRESET = {
    [1] = { gap = 1.30, range = 180 },
    [2] = { gap = 0.85, range = 300 },
    [3] = { gap = 0.50, range = 460 },
}

--=====================================================================
-- STATE
--=====================================================================
local Stats = {
    fps = 0, ping = 0, actions = 0, aps = 0, breaks = 0,
    target = "-", last = "khởi động", paused = false,
    started = os.clock(),
}

local Safe = {
    lastAction = 0,
    pausedUntil = 0,
    bootUntil = os.clock() + (CFG.bootDelay or 6),
    tpCount = 0,
    winStart = os.clock(),
    logs = {},
}

local function log(msg)
    local line = os.date("%H:%M:%S") .. "  " .. tostring(msg)
    table.insert(Safe.logs, 1, line)
    while #Safe.logs > 8 do table.remove(Safe.logs) end
    pcall(function() print("[HN HUB] " .. line) end)
end

local function notify(text, dur)
    pcall(function()
        game:GetService("StarterGui"):SetCore("SendNotification", {
            Title = "HN Hub",
            Text = tostring(text),
            Duration = dur or 3,
        })
    end)
end

--=====================================================================
-- UTIL
--=====================================================================
local function lower(s)
    return string.lower(tostring(s or ""))
end

local function clamp(v, lo, hi)
    if v < lo then return lo end
    if v > hi then return hi end
    return v
end

local function getChar()
    return LP and LP.Character
end

local function getHum()
    local c = getChar()
    if not c then return nil end
    return c:FindFirstChildOfClass("Humanoid")
end

local function getHRP()
    local c = getChar()
    if not c then return nil end
    return c:FindFirstChild("HumanoidRootPart")
end

local function myPos()
    local h = getHRP()
    if h then return h.Position end
    return Vector3.new(0, 0, 0)
end

local function hasAny(str, list)
    for i = 1, #list do
        if string.find(str, list[i], 1, true) then return true end
    end
    return false
end

local function fmt(n)
    n = tonumber(n) or 0
    local s = tostring(math.floor(n))
    local out = ""
    while #s > 3 do
        out = "," .. string.sub(s, -3) .. out
        s = string.sub(s, 1, #s - 3)
    end
    return s .. out
end

-- lấy vị trí world của một instance (đi ngược parent tìm BasePart)
local function posOf(inst)
    if not inst then return nil end
    local p = inst
    for _ = 1, 6 do
        if p:IsA("BasePart") then
            local ok, pos = pcall(function() return p.Position end)
            if ok then return pos end
            return nil
        end
        p = p.Parent
        if not p or p == WS or p == game then return nil end
    end
    return nil
end

--=====================================================================
-- TỪ KHOÁ NHẬN DIỆN OBJECT
--=====================================================================
local KW = {
    event = { "rainbow", "gumball", "gum ball", "crank", "machine", "spin", "wheel",
              "lucky", "candy", "ticket", "confetti", "balloon", "party", "event",
              "anniversary", "anniv", "birthday", "gift", "present", "squishy",
              "collector", "booth", "boss" },
    claim = { "claim", "reward", "daily", "mail", "quest", "pass", "season",
              "present", "gift box", "free" },
    rank  = { "rebirth", "rank up", "ascend", "prestige", "evolve" },
    egg   = { "egg" },
    store = { "stock", "restock", "shelf", "register", "upgrade", "combine",
              "fuse", "merge", "customer", "serve", "pedestal" },
    farm  = { "breakable", "chest", "coin", "diamond", "gem", "orb", "vault",
              "safe", "clutter", "crate", "barrel", "pot", "boulder", "rock",
              "crystal", "bundle" },
}

local ORDER = { "event", "claim", "rank", "egg", "store", "farm" }

local function kindOf(name)
    local n = lower(name)
    for i = 1, #ORDER do
        local k = ORDER[i]
        if hasAny(n, KW[k]) then return k end
    end
    return nil
end

local function enabledKind(k)
    if k == "event" then return CFG.event end
    if k == "claim" then return CFG.claim end
    if k == "rank"  then return CFG.rank end
    if k == "egg"   then return CFG.egg end
    if k == "store" then return CFG.store end
    if k == "farm"  then return CFG.farm end
    return false
end

--=====================================================================
-- CACHE OBJECT (quét có giới hạn, không quét lại mỗi vòng lặp)
--=====================================================================
local Cache = { prompts = {}, builtAt = 0, count = 0 }

local function rebuildCache()
    local list = {}
    local ok = pcall(function()
        local desc = WS:GetDescendants()
        -- lượt 1: ProximityPrompt (thứ dùng được thật)
        for i = 1, #desc do
            local d = desc[i]
            if d:IsA("ProximityPrompt") and d.Enabled ~= false then
                local nm = tostring(d.Parent and d.Parent.Name or "prompt")
                local k = kindOf(nm)
                if k then
                    list[#list + 1] = { ref = d, name = nm, kind = k, lastUse = 0 }
                end
            end
        end
        -- lượt 2: part có từ khoá (chỉ thêm khi còn chỗ)
        for i = 1, #desc do
            if #list > 3000 then break end
            local d = desc[i]
            if d:IsA("BasePart") and d.Parent and not d:IsA("Terrain") then
                local nm = d.Name
                local k = kindOf(nm)
                if k then
                    list[#list + 1] = { ref = d, name = nm, kind = k, lastUse = 0, isPart = true }
                end
            end
        end
    end)
    if ok then
        Cache.prompts = list
        Cache.builtAt = os.clock()
        local changed = (#list ~= Cache.count)
        Cache.count = #list
        if changed then
            log("quét map: " .. tostring(#list) .. " object")
        end
    end
end

task.spawn(function()
    task.wait(2)
    pcall(rebuildCache)
    while running do
        task.wait(20)
        pcall(rebuildCache)
    end
end)

--=====================================================================
-- CHỌN MỤC TIÊU
--=====================================================================
local PRIO = {}
for i = 1, #ORDER do PRIO[ORDER[i]] = i end

local function pickTarget()
    local origin = myPos()
    local range = tonumber(CFG.range) or 300
    local now = os.clock()
    local best, bestKind, bestDist, bestScore = nil, nil, math.huge, math.huge

    for i = 1, #Cache.prompts do
        local e = Cache.prompts[i]
        local ref = e.ref
        local okKind = enabledKind(e.kind)
        if okKind and e.kind == "egg" and tostring(CFG.eggName or "") ~= "" then
            if not string.find(lower(e.name), lower(CFG.eggName), 1, true) then okKind = false end
        end
        if ref and ref.Parent and okKind and (e.blockUntil or 0) < now then
            -- làm mới vị trí mỗi 3 giây (breakable có thể đã bị phá / di chuyển)
            if (not e.pos) or (now - (e.posAt or 0) > 3) then
                e.pos = posOf(ref)
                e.posAt = now
            end
            local pos = e.pos
            if pos then
                local d = (pos - origin).Magnitude
                if d <= range then
                    -- ưu tiên theo loại trước, gần sau
                    local score = (PRIO[e.kind] or 99) * 10000 + d
                    if score < bestScore then
                        best, bestKind, bestDist, bestScore = e, e.kind, d, score
                    end
                end
            end
        end
    end
    return best, bestDist, bestKind
end

--=====================================================================
-- AN TOÀN: nhịp hành động + ping + nhân vật
--=====================================================================
local function curGap()
    local p = SAFE_PRESET[CFG.safeLevel] or SAFE_PRESET[2]
    return p.gap
end

local function applyPreset()
    local p = SAFE_PRESET[CFG.safeLevel] or SAFE_PRESET[2]
    CFG.range = p.range
end

local function actionGate()
    local now = os.clock()
    if now < Safe.pausedUntil then return false end
    local gap = curGap()
    local left = gap - (now - Safe.lastAction)
    if left > 0 then task.wait(left) end
    Safe.lastAction = os.clock()
    return true
end

local function pause(sec, why)
    Safe.pausedUntil = os.clock() + (sec or 5)
    Stats.paused = true
    if why then log("tạm nghỉ: " .. tostring(why)) end
end

-- ping / fps / chết -> nghỉ
task.spawn(function()
    local frames, t0 = 0, os.clock()
    RUN.RenderStepped:Connect(function()
        frames = frames + 1
    end)
    while running do
        pcall(function()
            local now = os.clock()
            if now - t0 >= 1 then
                Stats.fps = math.floor(frames / (now - t0) + 0.5)
                frames, t0 = 0, now
            end
            local ping = 0
            pcall(function()
                ping = Stats_s.Network.ServerStatsItem["Data Ping"]:GetValue()
            end)
            Stats.ping = math.floor(ping or 0)
            if Stats.ping >= (CFG.pingLimit or 420) then
                pause(8, "ping " .. tostring(Stats.ping) .. "ms")
            end
            local hum = getHum()
            if not hum or hum.Health <= 0 then
                pause(4, "nhân vật chết / đang hồi sinh")
            end
        end)
        task.wait(2)
    end
end)

--=====================================================================
-- DI CHUYỂN (mặc định đi bộ như người chơi thật)
--=====================================================================
local function walkTo(pos, timeout)
    local hum = getHum()
    if not hum then return false end
    local t0 = os.clock()
    local limit = timeout or 6
    while running and os.clock() - t0 < limit do
        local me = myPos()
        if (me - pos).Magnitude <= 14 then return true end
        pcall(function()
            hum:MoveTo(Vector3.new(pos.X, pos.Y, pos.Z))
        end)
        task.wait(0.18)
        if os.clock() < Safe.pausedUntil then return false end
        local h = getHum()
        if not h or h.Health <= 0 then return false end
    end
    return false
end

local function stepTo(pos)
    local hrp = getHRP()
    if not hrp then return false end
    local from = hrp.Position
    local dist = (pos - from).Magnitude
    if dist <= 16 then return true end
    local now = os.clock()
    if now - Safe.winStart > 5 then
        Safe.winStart = now
        Safe.tpCount = 0
    end
    Safe.tpCount = Safe.tpCount + 1
    if Safe.tpCount > 6 then
        pause(3, "dịch chuyển quá nhiều, giãn nhịp")
        Safe.tpCount = 0
        return false
    end
    local hops = 1
    if dist > 600 then hops = 3 end
    local cur = from
    for i = 1, hops do
        local target = from + (pos - from) * (i / hops)
        pcall(function()
            hrp.CFrame = CFrame.new(target + Vector3.new(0, 3, 0))
            hrp.AssemblyLinearVelocity = Vector3.new(0, 0, 0)
        end)
        cur = target
        task.wait(0.45)
    end
    return (pos - myPos()).Magnitude <= 40
end

local function goTo(pos, timeout)
    if CFG.useTP then
        return stepTo(pos)
    end
    return walkTo(pos, timeout)
end

--=====================================================================
-- TƯƠNG TÁC
--=====================================================================
local function firePrompt(prompt)
    if not prompt or not prompt.Parent then return false end
    local genv = (type(getgenv) == "function") and getgenv() or {}
    local fpp = genv.fireproximityprompt
    if type(fpp) == "function" then
        local ok = pcall(fpp, prompt)
        if ok then return true end
    end
    local ok2 = pcall(function()
        local hold = tonumber(prompt.HoldDuration) or 0
        local waitTime = clamp(hold, 0, 1.2)
        prompt:InputHoldBegin()
        if waitTime > 0 then task.wait(waitTime) end
        prompt:InputHoldEnd()
    end)
    return ok2
end

local function clickAt(worldPos)
    local cam = WS.CurrentCamera
    if not cam or not worldPos then return false end
    local sp, onScreen = cam:WorldToViewportPoint(worldPos)
    if not onScreen then return false end
    pcall(function()
        if type(mouseclick) == "function" then
            mouseclick(sp.X, sp.Y)
            return
        end
        VIM:SendMouseButtonEvent(sp.X, sp.Y, 0, true, game, 0)
        task.wait(0.03)
        VIM:SendMouseButtonEvent(sp.X, sp.Y, 0, false, game, 0)
    end)
    return true
end

local function useEntry(e)
    local ref = e.ref
    if not ref or not ref.Parent then return false end
    local pos = e.pos or posOf(ref)
    e.pos = pos
    if not pos then return false end

    if (pos - myPos()).Magnitude > 16 then
        local ok = goTo(pos, CFG.useTP and nil or 6)
        if not ok then
            e.failCount = (e.failCount or 0) + 1
            e.blockUntil = os.clock() + (e.failCount > 2 and 15 or 4)
            Stats.last = "không tới được: " .. tostring(e.name)
            log("bỏ qua tạm: " .. tostring(e.name) .. " (không tới được)")
            return false
        end
    end

    local ok = false
    if ref:IsA("ProximityPrompt") then
        ok = firePrompt(ref)
        if not ok then ok = clickAt(pos) end
    else
        ok = clickAt(pos)
    end

    e.lastUse = os.clock()
    Stats.actions = Stats.actions + 1
    Stats.target = tostring(e.name)
    if e.kind == "farm" then Stats.breaks = Stats.breaks + 1 end
    return ok
end

--=====================================================================
-- VÒNG LẶP CHÍNH (DUY NHẤT - mọi chức năng đi qua đây)
--=====================================================================
task.spawn(function()
    local lastSec, lastCount = os.clock(), 0
    while running do
        local ok = pcall(function()
            local now = os.clock()
            if now - lastSec >= 1 then
                Stats.aps = Stats.actions - lastCount
                lastCount = Stats.actions
                lastSec = now
            end

            if not CFG.kaitun then
                Stats.paused = false
                task.wait(0.25)
                return
            end

            if now < Safe.bootUntil then
                Stats.last = "chờ map ổn định"
                task.wait(0.3)
                return
            end
            if now < Safe.pausedUntil then
                Stats.paused = true
                task.wait(0.3)
                return
            end
            Stats.paused = false

            local hum = getHum()
            if not hum or hum.Health <= 0 then
                task.wait(0.5)
                return
            end

            if #Cache.prompts == 0 then
                Stats.target = "chưa thấy object, đang quét lại"
                if (not Cache.lastEmpty) or (os.clock() - Cache.lastEmpty > 10) then
                    Cache.lastEmpty = os.clock()
                    pcall(rebuildCache)
                end
                task.wait(0.5)
                return
            end

            local e, dist, kind = pickTarget()
            if not e then
                Stats.target = "không có gì trong " .. tostring(CFG.range) .. " stud"
                -- không thấy gì gần: đứng yên chờ, KHÔNG tự chạy lung tung
                task.wait(0.8)
                return
            end

            if actionGate() then
                useEntry(e)
            end
        end)
        if not ok then
            Stats.last = "lỗi nhẹ, chạy tiếp"
        end
        task.wait(0.05)
    end
end)

--=====================================================================
-- ANTI-AFK (nhẹ)
--=====================================================================
task.spawn(function()
    while running do
        if CFG.antiafk then
            pcall(function() VU:CaptureController() end)
        end
        task.wait(60)
    end
end)

--=====================================================================
-- TỐC ĐỘ CHẠY / ẨN NGƯỜI CHƠI
--=====================================================================
local function setSpeed(on, value)
    local hum = getHum()
    if not hum then return end
    pcall(function()
        hum.WalkSpeed = on and (tonumber(value) or 24) or 16
        hum.JumpPower = 50
    end)
end

task.spawn(function()
    while running do
        pcall(function() setSpeed(CFG.speedOn, CFG.speedValue) end)
        task.wait(1)
    end
end)

local function hideOthers(on)
    pcall(function()
        for _, p in ipairs(Players:GetPlayers()) do
            if p ~= LP then
                local c = p.Character
                if c then
                    for _, part in ipairs(c:GetDescendants()) do
                        if part:IsA("BasePart") then
                            part.LocalTransparencyModifier = on and 1 or 0
                        end
                    end
                end
            end
        end
    end)
end

--=====================================================================
-- TỐI ƯU FPS
--=====================================================================
local FxStore = {}

local function stripFx(on)
    pcall(function()
        if on then
            local desc = WS:GetDescendants()
            for i = 1, #desc do
                local d = desc[i]
                if d:IsA("ParticleEmitter") or d:IsA("Trail") or d:IsA("Beam")
                    or d:IsA("Smoke") or d:IsA("Fire") or d:IsA("Sparkles") then
                    if d.Enabled then
                        FxStore[d] = true
                        d.Enabled = false
                    end
                end
            end
        else
            for obj, val in pairs(FxStore) do
                pcall(function() obj.Enabled = val end)
            end
            FxStore = {}
        end
    end)
end

local function lowLight(on)
    pcall(function()
        local lt = game:GetService("Lighting")
        if on then
            lt.GlobalShadows = false
            lt.FogEnd = 400
        else
            lt.GlobalShadows = true
            lt.FogEnd = 100000
        end
    end)
end

--=====================================================================
-- HOOK KICK -> hiện lý do (để biết có phải anti-cheat không)
--=====================================================================
pcall(function()
    local oldKick = LP.Kick
    LP.Kick = function(self, msg)
        log("BỊ KICK: " .. tostring(msg or "?"))
        notify("BỊ KICK: " .. tostring(msg or "?"), 10)
        return oldKick(self, msg)
    end
end)

pcall(function()
    LP.CharacterAdded:Connect(function()
        Safe.bootUntil = os.clock() + 4
        pause(4, "nhân vật mới, chờ 4s")
    end)
end)

--=====================================================================
-- GIAO DIỆN (làm lại cho điện thoại: cuộn được, không đè chữ)
--=====================================================================
local function mk(class, props, parent)
    local o = Instance.new(class)
    for k, v in pairs(props or {}) do
        pcall(function() o[k] = v end)
    end
    if parent then o.Parent = parent end
    return o
end

pcall(function()
    local old = game:GetService("CoreGui"):FindFirstChild("HN_Hub_GUI")
    if old then old:Destroy() end
end)

local screen = WS.CurrentCamera and WS.CurrentCamera.ViewportSize or Vector2.new(800, 600)

local gui = mk("ScreenGui", {
    Name = "HN_Hub_GUI",
    ResetOnSpawn = false,
    ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
    IgnoreGuiInset = false,
})

local okParent = pcall(function() gui.Parent = game:GetService("CoreGui") end)
if not okParent then gui.Parent = LP:WaitForChild("PlayerGui") end

local W = math.floor(clamp(screen.X * 0.92, 280, 380))
local H = math.floor(clamp(screen.Y * 0.62, 300, 440))

local main = mk("Frame", {
    Size = UDim2.new(0, W, 0, H),
    Position = UDim2.new(0.5, -math.floor(W / 2), 0, 30),
    BackgroundColor3 = Color3.fromRGB(17, 17, 23),
    BorderSizePixel = 0,
    Active = true,
}, gui)
mk("UICorner", { CornerRadius = UDim.new(0, 10) }, main)
mk("UIStroke", { Color = Color3.fromRGB(255, 92, 140), Thickness = 1.4 }, main)

-- thanh tiêu đề
local head = mk("Frame", {
    Size = UDim2.new(1, 0, 0, 34),
    BackgroundColor3 = Color3.fromRGB(30, 18, 28),
    BorderSizePixel = 0,
}, main)
mk("UICorner", { CornerRadius = UDim.new(0, 10) }, head)
mk("TextLabel", {
    Size = UDim2.new(1, -70, 1, 0),
    Position = UDim2.new(0, 10, 0, 0),
    BackgroundTransparency = 1,
    Text = "HN HUB · KAITUN v4",
    TextColor3 = Color3.fromRGB(255, 116, 172),
    Font = Enum.Font.GothamBold,
    TextSize = 14,
    TextXAlignment = Enum.TextXAlignment.Left,
}, head)

do
    local dragging, dragStart, startPos = false, nil, nil
    head.InputBegan:Connect(function(input)
        local t = input.UserInputType
        if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch then
            dragging = true
            dragStart = input.Position
            startPos = main.Position
        end
    end)
    UIS.InputChanged:Connect(function(input)
        local t = input.UserInputType
        if dragging and (t == Enum.UserInputType.MouseMovement or t == Enum.UserInputType.Touch) then
            local d = input.Position - dragStart
            main.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
        end
    end)
    UIS.InputEnded:Connect(function(input)
        local t = input.UserInputType
        if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch then
            dragging = false
        end
    end)
end

local closeBtn = mk("TextButton", {
    Size = UDim2.new(0, 30, 0, 24),
    Position = UDim2.new(1, -36, 0, 5),
    BackgroundColor3 = Color3.fromRGB(58, 26, 38),
    Text = "X",
    TextColor3 = Color3.fromRGB(255, 130, 160),
    Font = Enum.Font.GothamBold,
    TextSize = 13,
    BorderSizePixel = 0,
}, head)
mk("UICorner", { CornerRadius = UDim.new(0, 6) }, closeBtn)

-- nút mở lại (điện thoại không có RightShift)
local reopen = mk("TextButton", {
    Size = UDim2.new(0, 44, 0, 44),
    Position = UDim2.new(0, 10, 0, 120),
    BackgroundColor3 = Color3.fromRGB(38, 22, 34),
    Text = "🤖",
    TextSize = 20,
    Visible = false,
    BorderSizePixel = 0,
}, gui)
mk("UICorner", { CornerRadius = UDim.new(1, 0) }, reopen)
mk("UIStroke", { Color = Color3.fromRGB(255, 92, 140), Thickness = 1.2 }, reopen)

closeBtn.MouseButton1Click:Connect(function()
    main.Visible = false
    reopen.Visible = true
end)
reopen.MouseButton1Click:Connect(function()
    main.Visible = true
    reopen.Visible = false
end)

-- dòng HUD
local hud = mk("TextLabel", {
    Size = UDim2.new(1, -16, 0, 18),
    Position = UDim2.new(0, 8, 0, 38),
    BackgroundTransparency = 1,
    Text = "...",
    TextColor3 = Color3.fromRGB(150, 150, 172),
    Font = Enum.Font.Code,
    TextSize = 10,
    TextXAlignment = Enum.TextXAlignment.Left,
}, main)

-- tab
local tabBar = mk("Frame", {
    Size = UDim2.new(1, -12, 0, 26),
    Position = UDim2.new(0, 6, 0, 60),
    BackgroundTransparency = 1,
}, main)
mk("UIListLayout", {
    FillDirection = Enum.FillDirection.Horizontal,
    Padding = UDim.new(0, 4),
    SortOrder = Enum.SortOrder.LayoutOrder,
}, tabBar)

local pages, tabBtns = {}, {}

local function showTab(name)
    for k, p in pairs(pages) do p.Visible = (k == name) end
    for k, b in pairs(tabBtns) do
        if k == name then
            b.BackgroundColor3 = Color3.fromRGB(72, 26, 48)
            b.TextColor3 = Color3.fromRGB(255, 150, 190)
        else
            b.BackgroundColor3 = Color3.fromRGB(28, 28, 38)
            b.TextColor3 = Color3.fromRGB(165, 165, 185)
        end
    end
end

local function makeTab(name, label)
    local b = mk("TextButton", {
        Size = UDim2.new(0, 0, 1, 0),
        AutomaticSize = Enum.AutomaticSize.X,
        BackgroundColor3 = Color3.fromRGB(28, 28, 38),
        Text = label,
        TextColor3 = Color3.fromRGB(165, 165, 185),
        Font = Enum.Font.GothamBold,
        TextSize = 10,
        BorderSizePixel = 0,
        AutoButtonColor = true,
    }, tabBar)
    mk("UICorner", { CornerRadius = UDim.new(0, 5) }, b)
    local pad = mk("UIPadding", {}, b)
    pad.PaddingLeft = UDim.new(0, 8)
    pad.PaddingRight = UDim.new(0, 8)

    local page = mk("ScrollingFrame", {
        Size = UDim2.new(1, -12, 1, -96),
        Position = UDim2.new(0, 6, 0, 90),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ScrollBarThickness = 4,
        ScrollBarImageColor3 = Color3.fromRGB(255, 92, 140),
        CanvasSize = UDim2.new(0, 0, 0, 0),
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
        Visible = false,
    }, main)
    mk("UIListLayout", {
        Padding = UDim.new(0, 5),
        SortOrder = Enum.SortOrder.LayoutOrder,
    }, page)

    pages[name] = page
    tabBtns[name] = b
    b.MouseButton1Click:Connect(function() showTab(name) end)
    return page
end

local order = 0
local function nextOrder()
    order = order + 1
    return order
end

local function rowCard(page, h)
    local f = mk("Frame", {
        Size = UDim2.new(1, -6, 0, h or 32),
        BackgroundColor3 = Color3.fromRGB(26, 26, 34),
        BorderSizePixel = 0,
        LayoutOrder = nextOrder(),
    }, page)
    mk("UICorner", { CornerRadius = UDim.new(0, 6) }, f)
    return f
end

local function addToggle(page, label, key, onChange)
    local f = rowCard(page, 32)
    mk("TextLabel", {
        Size = UDim2.new(1, -86, 1, 0),
        Position = UDim2.new(0, 8, 0, 0),
        BackgroundTransparency = 1,
        Text = label,
        TextColor3 = Color3.fromRGB(210, 210, 225),
        Font = Enum.Font.Gotham,
        TextSize = 11,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
    }, f)

    local btn = mk("TextButton", {
        Size = UDim2.new(0, 68, 0, 22),
        Position = UDim2.new(1, -74, 0.5, -11),
        BackgroundColor3 = Color3.fromRGB(40, 40, 52),
        Text = "TẮT",
        TextColor3 = Color3.fromRGB(200, 200, 215),
        Font = Enum.Font.GothamBold,
        TextSize = 10,
        BorderSizePixel = 0,
    }, f)
    mk("UICorner", { CornerRadius = UDim.new(0, 5) }, btn)

    local function refresh()
        if CFG[key] then
            btn.BackgroundColor3 = Color3.fromRGB(30, 130, 80)
            btn.Text = "BẬT"
            btn.TextColor3 = Color3.fromRGB(225, 255, 235)
        else
            btn.BackgroundColor3 = Color3.fromRGB(46, 46, 58)
            btn.Text = "TẮT"
            btn.TextColor3 = Color3.fromRGB(185, 185, 200)
        end
    end
    refresh()

    btn.MouseButton1Click:Connect(function()
        CFG[key] = not CFG[key]
        refresh()
        if onChange then onChange(CFG[key]) end
    end)
    return btn
end

local function addButton(page, label, color, cb, h)
    local b = mk("TextButton", {
        Size = UDim2.new(1, -6, 0, h or 34),
        BackgroundColor3 = color or Color3.fromRGB(48, 32, 52),
        Text = label,
        TextColor3 = Color3.fromRGB(255, 226, 236),
        Font = Enum.Font.GothamBold,
        TextSize = 11,
        BorderSizePixel = 0,
        LayoutOrder = nextOrder(),
        AutoButtonColor = true,
    }, page)
    mk("UICorner", { CornerRadius = UDim.new(0, 6) }, b)
    b.MouseButton1Click:Connect(function()
        local ok, err = pcall(cb)
        if not ok then log("lỗi nút: " .. tostring(err)) end
    end)
    return b
end

local function addNote(page, text)
    local l = mk("TextLabel", {
        Size = UDim2.new(1, -6, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
        Text = text,
        TextWrapped = true,
        TextColor3 = Color3.fromRGB(135, 135, 155),
        Font = Enum.Font.Gotham,
        TextSize = 10,
        TextXAlignment = Enum.TextXAlignment.Left,
        LayoutOrder = nextOrder(),
    }, page)
    return l
end

local function addInput(page, label, key)
    local f = rowCard(page, 46)
    mk("TextLabel", {
        Size = UDim2.new(1, -12, 0, 16),
        Position = UDim2.new(0, 8, 0, 4),
        BackgroundTransparency = 1,
        Text = label,
        TextColor3 = Color3.fromRGB(185, 185, 205),
        Font = Enum.Font.Gotham,
        TextSize = 10,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, f)
    local box = mk("TextBox", {
        Size = UDim2.new(1, -16, 0, 20),
        Position = UDim2.new(0, 8, 0, 21),
        BackgroundColor3 = Color3.fromRGB(16, 16, 22),
        Text = tostring(CFG[key] or ""),
        PlaceholderText = "gõ tên egg (vd: Rainbow Egg)",
        PlaceholderColor3 = Color3.fromRGB(110, 110, 130),
        TextColor3 = Color3.fromRGB(230, 230, 240),
        Font = Enum.Font.Code,
        TextSize = 10,
        TextXAlignment = Enum.TextXAlignment.Left,
        ClearTextOnFocus = false,
        BorderSizePixel = 0,
    }, f)
    box.FocusLost:Connect(function()
        CFG[key] = tostring(box.Text or "")
        log(key .. " = " .. tostring(CFG[key]))
    end)
    return box
end

--=====================================================================
-- PAGE: KAITUN
--=====================================================================
local pMain = makeTab("kaitun", "KAITUN")

addButton(pMain, "🔥  BẬT KAITUN (tự làm hết)", Color3.fromRGB(120, 26, 58), function()
    CFG.kaitun = true
    CFG.bootDelay = 4
    Safe.bootUntil = os.clock() + 4
    applyPreset()
    notify("KAITUN bật — đi bộ tới mục tiêu, không spam remote", 5)
    log("bật kaitun")
end, 40)

addButton(pMain, "⏸  DỪNG", Color3.fromRGB(40, 40, 52), function()
    CFG.kaitun = false
    notify("Đã dừng", 3)
    log("dừng")
end, 30)

addButton(pMain, "🩹  FIX NGAY (về mức an toàn, tắt dịch chuyển)", Color3.fromRGB(38, 70, 90), function()
    CFG.safeLevel = 1
    CFG.useTP = false
    CFG.speedOn = false
    applyPreset()
    pause(3, "đang reset an toàn")
    notify("Đã về mức an toàn nhất", 4)
    log("fix ngay: mức 1, đi bộ")
end, 32)

addToggle(pMain, "Auto Farm (breakable / chest)", "farm")
addToggle(pMain, "Auto Event 105 (rainbow / gumball / gift / party)", "event")
addToggle(pMain, "Auto nhận thưởng (claim)", "claim")
addToggle(pMain, "Auto Rank / Rebirth", "rank")
addToggle(pMain, "Auto Shop (booth / stock / collector)", "store")
addToggle(pMain, "Anti-AFK", "antiafk")

local statusLabel = addNote(pMain, "...")

--=====================================================================
-- PAGE: AN TOÀN (chống kick)
--=====================================================================
local pSafe = makeTab("safe", "SAFE")

addNote(pSafe, "Mức càng thấp càng khó bị đá. Mức 3 chỉ nên dùng khi đã chạy ổn định.")

addButton(pSafe, "MỨC 1 · chậm nhất (khuyên dùng khi hay bị đá)", Color3.fromRGB(30, 90, 60), function()
    CFG.safeLevel = 1
    applyPreset()
    log("mức an toàn 1")
end, 30)

addButton(pSafe, "MỨC 2 · vừa", Color3.fromRGB(45, 60, 80), function()
    CFG.safeLevel = 2
    applyPreset()
    log("mức an toàn 2")
end, 28)

addButton(pSafe, "MỨC 3 · nhanh (dễ bị đá hơn)", Color3.fromRGB(80, 46, 46), function()
    CFG.safeLevel = 3
    applyPreset()
    log("mức an toàn 3")
end, 28)

addToggle(pSafe, "Dịch chuyển (teleport) — TẮT là an toàn nhất", "useTP", function(v)
    if v then
        notify("Bật dịch chuyển = dễ bị anti-cheat đá hơn nhiều", 5)
        log("bật teleport (rủi ro cao)")
    else
        log("tắt teleport, quay về đi bộ")
    end
end)

addToggle(pSafe, "Tăng tốc chạy (cap 24)", "speedOn")

addButton(pSafe, "Quét lại map (tìm object mới)", Color3.fromRGB(44, 44, 60), function()
    rebuildCache()
    notify("Đã quét lại map", 3)
end, 30)

addNote(pSafe, "Nếu bị đá, xem dòng cuối ở tab NHẬT KÝ: có chữ 'BỊ KICK: ...' là do anti-cheat của game, không phải do mạng.")

--=====================================================================
-- PAGE: NHẬT KÝ
--=====================================================================
local pLog = makeTab("log", "LOG")
local logBox = mk("TextLabel", {
    Size = UDim2.new(1, -6, 0, 0),
    AutomaticSize = Enum.AutomaticSize.Y,
    BackgroundTransparency = 1,
    Text = "...",
    TextWrapped = true,
    TextColor3 = Color3.fromRGB(175, 185, 200),
    Font = Enum.Font.Code,
    TextSize = 10,
    TextXAlignment = Enum.TextXAlignment.Left,
    TextYAlignment = Enum.TextYAlignment.Top,
    LayoutOrder = nextOrder(),
}, pLog)

addButton(pLog, "Xoá nhật ký", Color3.fromRGB(44, 44, 60), function()
    Safe.logs = {}
end, 28)

addNote(pLog, "Hub v4: không bắn remote rỗng, không chạy 5 luồng teleport song song như v3.")

--=====================================================================
-- PAGE: HIỆU NĂNG
--=====================================================================
local pOpt = makeTab("opt", "FPS")

addToggle(pOpt, "Tắt hiệu ứng (particle / trail / beam)", "noFx", function(v)
    stripFx(v)
end)
addToggle(pOpt, "Hạ ánh sáng + sương", "lowLight", function(v)
    lowLight(v)
end)
addToggle(pOpt, "Ẩn người chơi khác", "hideOthers", function(v)
    hideOthers(v)
end)

addButton(pOpt, "⚡ Tối ưu nhanh (1 bấm)", Color3.fromRGB(40, 70, 90), function()
    CFG.noFx = true
    CFG.lowLight = true
    stripFx(true)
    lowLight(true)
    notify("Đã tối ưu", 3)
end, 32)

--=====================================================================
-- PAGE: KHÁC
--=====================================================================
local pMisc = makeTab("misc", "KHÁC")

addInput(pMisc, "Tên egg muốn hatch", "eggName")

addToggle(pMisc, "Auto hatch egg (bật sau khi điền tên)", "egg")

addButton(pMisc, "Ẩn / hiện menu", Color3.fromRGB(44, 44, 60), function()
    main.Visible = not main.Visible
    reopen.Visible = not main.Visible
end, 30)

addNote(pMisc, "v4 · lõi viết lại: 1 luồng hành động, không remote, mặc định đi bộ. Đổi mức an toàn ở tab AN TOÀN.")

--=====================================================================
-- HUD UPDATE
--=====================================================================
task.spawn(function()
    while running do
        pcall(function()
            local st = "OFF"
            if CFG.kaitun then
                st = Stats.paused and "NGHỈ" or "CHẠY"
            end
            hud.Text = string.format("FPS %d · PING %dms · %s · %d/s · %s",
                Stats.fps, Stats.ping, st, Stats.aps, tostring(Stats.target))

            logBox.Text = (#Safe.logs > 0) and table.concat(Safe.logs, "\n") or "chưa có gì"

            if statusLabel then
                statusLabel.Text = "Mục tiêu: " .. tostring(Stats.target) ..
                    "\nHành động: " .. tostring(Stats.actions) .. "  ·  " .. tostring(Stats.aps) .. "/s" ..
                    "\nNhịp: " .. string.format("%.2fs", curGap()) .. "  ·  Tầm: " .. tostring(CFG.range) .. " stud" ..
                    "\nChế độ: " .. (CFG.useTP and "dịch chuyển (rủi ro)" or "đi bộ (an toàn)")
            end
        end)
        task.wait(1)
    end
end)

showTab("kaitun")
applyPreset()

log("v4 sẵn sàng — mặc định đi bộ, không spam remote")
notify("HN Hub v4 (no-kick) đã load. Bấm 🔥 BẬT KAITUN", 5)
