-- Nqdz Boost: menu nhỏ theo dõi boost cho Bee Swarm Simulator.
-- Chỉ đọc các ô buff game đang hiện trên màn hình. Việc duy nhất gửi lên game là dùng Stinger khi bật Auto Stinger.

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local env = (type(getgenv) == "function" and getgenv()) or _G
if env.NqdzBoost and env.NqdzBoost.Stop then pcall(env.NqdzBoost.Stop) end

if not game:IsLoaded() then game.Loaded:Wait() end
local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

------------------------------------------------------------ cài đặt
local FILE = "NqdzBoost.json"
local MODES = { "always", "scorch", "x4" }
local MODE_TEXT = { always = "Luôn dùng", scorch = "Khi có Scorching", x4 = "Khi boost x4" }
local cfg = { x = 20, y = 160, scale = 1, compact = false, stinger = false, mode = "always", every = 10 }

pcall(function()
    if isfile(FILE) then
        for k, v in pairs(HttpService:JSONDecode(readfile(FILE))) do
            if type(cfg[k]) == type(v) then cfg[k] = v end
        end
    end
end)
if not MODE_TEXT[cfg.mode] then cfg.mode = "always" end
local EVERY_MIN, EVERY_MAX = 2, 300 -- giây giữa 2 lần dùng Stinger
cfg.every = math.clamp(math.floor(cfg.every), EVERY_MIN, EVERY_MAX)

local function save()
    pcall(function() writefile(FILE, HttpService:JSONEncode(cfg)) end)
end

------------------------------------------------------------ đọc buff
local DUR = { scorch = 45, precision = 60, boost = 900, smoothie = 1200, stinger = 30 }
local XFLAME_COOLDOWN = 20
local XFLAME_ACTIVE = 5 -- lửa cháy 4s, có Gifted Spicy Bee là 5s
local BOOST_COLOR = Color3.fromRGB(255, 228, 81) -- màu riêng của ô field boost

local BUFF_ID = {
    ["5101329167"] = "scorch",
    ["8172818074"] = "precision",
    ["8173559749"] = "mark",
    ["5144657109"] = "smoothie",
    ["2314214749"] = "stinger",
}
local ICON = {
    scorch = "rbxassetid://5101329167",
    xflame = "rbxassetid://2594637519",
    mark = "rbxassetid://8173559749",
    precision = "rbxassetid://8172818074",
    smoothie = "rbxassetid://5144657109",
    stinger = "rbxassetid://2314214749",
}

local function idOf(image) return string.match(tostring(image), "%d+") end

-- Icon passive và icon cánh đồng lấy thẳng từ game, game đổi hình thì script vẫn nhận ra.
local PASSIVE_ID = { ["2594637519"] = "xflame", ["5101329167"] = "scorch" }
pcall(function()
    local folder = ReplicatedStorage.Gui.TileDisplay.PassiveTile
    for name, key in pairs({ ["X-Flame"] = "xflame", ["Scorching Star"] = "scorch" }) do
        local decal = folder:FindFirstChild(name .. " Icon")
        if decal and idOf(decal.Texture) then
            PASSIVE_ID[idOf(decal.Texture)] = key
            ICON[key] = decal.Texture
        end
    end
end)

local FIELD_ID = {}
pcall(function()
    for _, decal in ipairs(ReplicatedStorage.SmallFieldIcons:GetChildren()) do
        local id = idOf(decal.Texture)
        if id then FIELD_ID[id] = decal.Name end
    end
end)

local function shortField(name)
    name = string.gsub(name, " Field$", "")
    name = string.gsub(name, " Patch$", "")
    name = string.gsub(name, " Tree Forest$", " Tree")
    return name
end

local function stacks(text) return tonumber(string.match(text, "^x(%d+)")) or 1 end

-- "17" là số token đã nhặt, "45s" hoặc "1:00" là thời gian hồi
local function readCooldown(text)
    local m, s = string.match(text, "^(%d+):(%d+)$")
    if m then return tonumber(m) * 60 + tonumber(s) end
    return tonumber(string.match(text, "^(%d+)s$"))
end

local function sameColor(a, b)
    return math.abs(a.R - b.R) < 0.01 and math.abs(a.G - b.G) < 0.01 and math.abs(a.B - b.B) < 0.01
end

local function readTile(tile, out)
    local bg = tile:FindFirstChild("BG")
    local icon = bg and bg:FindFirstChild("Icon")
    local bar = bg and bg:FindFirstChild("Bar")
    local label = bg and bg:FindFirstChild("Text")
    if not (icon and bar and label) then return end
    local id, text = idOf(icon.Image), label.Text
    if not id then return end

    -- ô passive có nền trong suốt hoàn toàn, ô buff thì không
    if bar.BackgroundTransparency > 0.95 then
        local key = PASSIVE_ID[id]
        if key then
            out.passive[key] = { cooldown = readCooldown(text), count = tonumber(text) }
        end
        return
    end

    local scale = math.clamp(bar.Size.Y.Scale, 0, 1)
    local key = BUFF_ID[id]
    if key then
        out[key] = { left = DUR[key] and scale * DUR[key], combo = stacks(text) }
    elseif sameColor(bar.BackgroundColor3, BOOST_COLOR) and (FIELD_ID[id] or next(FIELD_ID) == nil) then
        local b = { left = scale * DUR.boost, combo = stacks(text), image = icon.Image,
            field = shortField(FIELD_ID[id] or "Field") }
        local best = out.boost
        if not best or b.combo > best.combo or (b.combo == best.combo and b.left > best.left) then
            out.boost = b
        end
    end
end

local function readAll()
    local out = { passive = {} }
    local screen = playerGui:FindFirstChild("ScreenGui")
    if screen then
        for _, grid in ipairs(screen:GetChildren()) do
            if grid.Name == "TileGrid" then
                for _, tile in ipairs(grid:GetChildren()) do
                    pcall(readTile, tile, out)
                end
            end
        end
    end
    return out
end

------------------------------------------------------------ chữ hiển thị
local rgb = Color3.fromRGB
local GREEN, LIME, YELLOW = rgb(92, 214, 128), rgb(163, 240, 72), rgb(255, 214, 84)
local RED, GREY, WHITE = rgb(240, 110, 96), rgb(140, 146, 156), rgb(236, 239, 243)

local function clock(sec)
    sec = math.max(0, math.ceil(sec))
    if sec < 60 then return sec .. "s" end
    return string.format("%d:%02d", math.floor(sec / 60), sec % 60)
end

local function passiveText(p, need)
    if not p then return "N/A", GREY end
    if p.cooldown then return "Hồi " .. clock(p.cooldown), RED end
    if p.count then return p.count .. "/" .. need, p.count >= need - 5 and YELLOW or WHITE end
    return "...", GREY
end

local function timed(b, warn) return b.left <= warn and RED or LIME end

local VIEW = {
    scorch = function(s)
        if s.scorch then
            local extra = s.scorch.combo > 1 and (" x" .. s.scorch.combo) or ""
            return "Active: " .. clock(s.scorch.left) .. extra, GREEN
        end
        return passiveText(s.passive.scorch, 30)
    end,
    xflame = function(s)
        local p = s.passive.xflame
        local active = p and p.cooldown and p.cooldown - (XFLAME_COOLDOWN - XFLAME_ACTIVE)
        if active and active > 0 then return "Active: " .. clock(active), GREEN end
        return passiveText(p, 25)
    end,
    mark = function(s)
        local n = s.mark and s.mark.combo or 0
        return n .. "/3", n >= 3 and GREEN or n > 0 and YELLOW or GREY
    end,
    precision = function(s)
        if not s.precision then return "N/A", GREY end
        return "x" .. s.precision.combo .. "  " .. clock(s.precision.left), timed(s.precision, 15)
    end,
    boost = function(s)
        local b = s.boost
        if not b then return "N/A", GREY end
        local color = b.left <= 60 and RED or b.combo >= 4 and GREEN or YELLOW
        return "x" .. b.combo .. "  " .. clock(b.left), color
    end,
    smoothie = function(s)
        if not s.smoothie then return "N/A", GREY end
        return clock(s.smoothie.left), timed(s.smoothie, 60)
    end,
}

local ROWS = {
    { "scorch", "Scorching Star" },
    { "xflame", "X-Flame" },
    { "mark", "Precise Mark" },
    { "precision", "Precision" },
    { "boost", "Field Boost" },
    { "smoothie", "Super Smoothie" },
    { "stinger", "Stinger" },
}

------------------------------------------------------------ giao diện
local alive, conns = true, {}
local function on(signal, fn) table.insert(conns, signal:Connect(fn)) end

local function make(class, props, parent)
    local o = Instance.new(class)
    for k, v in pairs(props) do o[k] = v end
    o.Parent = parent
    return o
end
local function round(o, r) make("UICorner", { CornerRadius = UDim.new(0, r) }, o) end

local PANEL, FIELD, ACCENT = rgb(13, 17, 26), rgb(34, 41, 56), rgb(255, 170, 60)
local HEAD_H = 28
-- kích thước từng hàng ở chế độ đầy đủ và chế độ gọn
local FULL_W, COMPACT_W = 236, 92
local FULL = { row = 24, icon = 20, iconX = 8, text = 13 }
local COMPACT = { row = 16, icon = 14, iconX = 1, text = 12 }
local ROW_H = FULL.row

local gui = make("ScreenGui", { Name = "NqdzBoost", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 50 })
local parented = pcall(function() gui.Parent = gethui() end)
if not parented or not gui.Parent then parented = pcall(function() gui.Parent = game:GetService("CoreGui") end) end
if not parented or not gui.Parent then gui.Parent = playerGui end

local main = make("Frame", { Name = "Main", BackgroundColor3 = PANEL, BackgroundTransparency = 0.18,
    BorderSizePixel = 0, Active = true, Position = UDim2.fromOffset(cfg.x, cfg.y) }, gui)
round(main, 8)
local uiScale = make("UIScale", { Scale = cfg.scale }, main)

local function textLabel(props, parent)
    props.BackgroundTransparency = 1
    props.Font = props.Font or Enum.Font.GothamMedium
    props.TextSize = props.TextSize or 13
    return make("TextLabel", props, parent)
end
local function button(text, x, y, w, h, parent)
    local b = make("TextButton", { Text = text, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h),
        BackgroundColor3 = FIELD, BorderSizePixel = 0, AutoButtonColor = true, TextColor3 = WHITE,
        Font = Enum.Font.GothamMedium, TextSize = 13 }, parent)
    round(b, 5)
    return b
end

local head = make("Frame", { Name = "Head", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, HEAD_H) }, main)
textLabel({ Text = "Nqdz Boost", TextColor3 = ACCENT, Font = Enum.Font.GothamBold, TextSize = 14,
    Position = UDim2.fromOffset(10, 0), Size = UDim2.fromOffset(120, HEAD_H),
    TextXAlignment = Enum.TextXAlignment.Left }, head)
local compactBtn = button("Gọn", FULL_W - 76, 4, 42, 20, head)
local closeBtn = button("X", FULL_W - 30, 4, 22, 20, head)

-- nền và màu icon giống ô buff trong game
local TILE_COLOR = { precision = rgb(143, 78, 180), boost = rgb(200, 170, 60), smoothie = rgb(169, 227, 122),
    stinger = rgb(228, 10, 5) }

local rows = {}
for _, info in ipairs(ROWS) do
    local key = info[1]
    local row = make("Frame", { Name = key, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, ROW_H) }, main)
    local icon = make("ImageLabel", { Name = "Icon", BackgroundTransparency = 1, Image = ICON[key] or "",
        Position = UDim2.fromOffset(8, 2), Size = UDim2.fromOffset(20, 20) }, row)
    if TILE_COLOR[key] then
        icon.BackgroundTransparency, icon.BackgroundColor3 = 0.2, TILE_COLOR[key]
        round(icon, 4)
    end
    if key == "precision" then icon.ImageColor3 = rgb(20, 20, 20) end
    local name = textLabel({ Name = "Title", Text = info[2], TextColor3 = WHITE, Position = UDim2.fromOffset(36, 0),
        Size = UDim2.fromOffset(106, ROW_H), TextXAlignment = Enum.TextXAlignment.Left }, row)
    local value = textLabel({ Name = "Value", Text = "N/A", TextColor3 = GREY, Font = Enum.Font.GothamBold }, row)
    local stroke = make("UIStroke", { Color = rgb(0, 0, 0), Thickness = 1.2, Transparency = 0.25, Enabled = false }, value)
    rows[key] = { stroke = stroke, frame = row, icon = icon, name = name, value = value, title = info[2] }
end

local options = make("Frame", { Name = "Options", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 86) }, main)
textLabel({ Text = "Auto Stinger", TextColor3 = WHITE, Position = UDim2.fromOffset(10, 4),
    Size = UDim2.fromOffset(120, 22), TextXAlignment = Enum.TextXAlignment.Left }, options)
local stingerBtn = button("TẮT", FULL_W - 62, 4, 54, 22, options)
textLabel({ Text = "Mỗi (giây)", TextColor3 = WHITE, Position = UDim2.fromOffset(10, 31),
    Size = UDim2.fromOffset(90, 22), TextXAlignment = Enum.TextXAlignment.Left }, options)
local minusBtn = button("-", FULL_W - 112, 31, 24, 22, options)
local everyBox = make("TextBox", { Name = "Every", Text = "", Position = UDim2.fromOffset(FULL_W - 84, 31),
    Size = UDim2.fromOffset(48, 22), BackgroundColor3 = FIELD, BorderSizePixel = 0, TextColor3 = WHITE,
    Font = Enum.Font.GothamMedium, TextSize = 13, ClearTextOnFocus = true }, options)
round(everyBox, 5)
local plusBtn = button("+", FULL_W - 32, 31, 24, 22, options)
local modeBtn = button("", 8, 58, FULL_W - 36, 22, options)

-- góc phải dưới: kéo để phóng to, thu nhỏ
local grip = make("TextButton", { Name = "Grip", Text = "◢", TextColor3 = GREY, TextSize = 14, AutoButtonColor = false,
    Font = Enum.Font.GothamMedium, BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 1),
    Position = UDim2.fromScale(1, 1), Size = UDim2.fromOffset(20, 20), ZIndex = 5 }, main)
-- nút mở lại menu đầy đủ khi đang ở chế độ gọn
local expandBtn = button("+", COMPACT_W - 16, 0, 16, 16, main)
expandBtn.BackgroundTransparency, expandBtn.TextSize = 1, 15
make("UIStroke", { Color = rgb(0, 0, 0), Thickness = 1.2, Transparency = 0.25 }, expandBtn)
expandBtn.Name, expandBtn.ZIndex = "Expand", 5

local function clampPosition()
    local camera = workspace.CurrentCamera
    local view = camera and camera.ViewportSize or Vector2.new(1280, 720)
    local w, h = main.Size.X.Offset * cfg.scale, main.Size.Y.Offset * cfg.scale
    cfg.x = math.clamp(cfg.x, 0, math.max(0, view.X - w))
    cfg.y = math.clamp(cfg.y, 0, math.max(0, view.Y - h))
    main.Position = UDim2.fromOffset(cfg.x, cfg.y)
end

local function layout()
    local compact = cfg.compact
    local size = compact and COMPACT or FULL
    local y = compact and 0 or HEAD_H
    main.BackgroundTransparency = compact and 1 or 0.18
    grip.Size = compact and UDim2.fromOffset(14, 14) or UDim2.fromOffset(20, 20)
    grip.TextSize = compact and 10 or 14
    head.Visible, options.Visible, expandBtn.Visible = not compact, not compact, compact
    for _, info in ipairs(ROWS) do
        local r = rows[info[1]]
        local show = info[1] ~= "stinger" or cfg.stinger
        r.frame.Visible = show
        r.name.Visible = not compact
        r.frame.Size = UDim2.new(1, 0, 0, size.row)
        r.icon.Position = UDim2.fromOffset(size.iconX, (size.row - size.icon) / 2)
        r.icon.Size = UDim2.fromOffset(size.icon, size.icon)
        r.stroke.Enabled = compact
        r.value.TextSize = size.text
        r.value.Position = UDim2.fromOffset(compact and 19 or 128, 0)
        r.value.Size = UDim2.fromOffset(compact and COMPACT_W - 33 or FULL_W - 138, size.row)
        r.value.TextXAlignment = compact and Enum.TextXAlignment.Left or Enum.TextXAlignment.Right
        if show then
            r.frame.Position = UDim2.fromOffset(0, y)
            y = y + size.row
        end
    end
    options.Position = UDim2.fromOffset(0, y)
    main.Size = UDim2.fromOffset(compact and COMPACT_W or FULL_W, compact and y or y + 88)
    stingerBtn.Text = cfg.stinger and "BẬT" or "TẮT"
    stingerBtn.BackgroundColor3 = cfg.stinger and rgb(38, 128, 74) or FIELD
    everyBox.Text = tostring(cfg.every)
    modeBtn.Text = "Dùng: " .. MODE_TEXT[cfg.mode]
    clampPosition()
end

------------------------------------------------------------ kéo và phóng to
local drag
local function isPress(input)
    return input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
end
on(main.InputBegan, function(input)
    if isPress(input) and not drag then
        drag = { kind = "move", input = input, from = input.Position, x = cfg.x, y = cfg.y }
    end
end)
on(grip.InputBegan, function(input)
    if isPress(input) then
        drag = { kind = "scale", input = input, from = input.Position, scale = cfg.scale }
    end
end)
on(UserInputService.InputChanged, function(input)
    if not drag then return end
    local isMouse = input.UserInputType == Enum.UserInputType.MouseMovement
        and drag.input.UserInputType == Enum.UserInputType.MouseButton1
    if not (isMouse or input == drag.input) then return end
    local dx, dy = input.Position.X - drag.from.X, input.Position.Y - drag.from.Y
    if drag.kind == "move" then
        cfg.x, cfg.y = drag.x + dx, drag.y + dy
    else
        cfg.scale = math.clamp(drag.scale + (dx + dy) / (main.Size.X.Offset + main.Size.Y.Offset), 0.6, 2.5)
        uiScale.Scale = cfg.scale
    end
    clampPosition()
end)
on(UserInputService.InputEnded, function(input)
    if drag and (input == drag.input or (isPress(input) and input.UserInputType == drag.input.UserInputType
        and input.UserInputType == Enum.UserInputType.MouseButton1)) then
        drag = nil
        save()
    end
end)

local function setCompact(value)
    cfg.compact = value
    layout()
    save()
end
on(compactBtn.Activated, function() setCompact(true) end)
on(expandBtn.Activated, function() setCompact(false) end)

------------------------------------------------------------ Auto Stinger
local lastUse, misses, pauseUntil = -math.huge, 0, 0

on(stingerBtn.Activated, function()
    cfg.stinger = not cfg.stinger
    misses, pauseUntil = 0, 0
    layout()
    save()
end)
local function setEvery(value)
    if value then cfg.every = math.clamp(math.floor(value), EVERY_MIN, EVERY_MAX) end
    layout()
    save()
end
on(minusBtn.Activated, function() setEvery(cfg.every - 1) end)
on(plusBtn.Activated, function() setEvery(cfg.every + 1) end)
on(everyBox.FocusLost, function() setEvery(tonumber(string.match(everyBox.Text, "%d+"))) end)
on(modeBtn.Activated, function()
    for i, mode in ipairs(MODES) do
        if mode == cfg.mode then
            cfg.mode = MODES[i % #MODES + 1]
            break
        end
    end
    layout()
    save()
end)

local function inField()
    local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
    local zones = workspace:FindFirstChild("FlowerZones")
    if not root or not zones then return false end
    for _, zone in ipairs(zones:GetChildren()) do
        if zone:IsA("BasePart") then
            local p = zone.CFrame:PointToObjectSpace(root.Position)
            if math.abs(p.X) <= zone.Size.X / 2 and math.abs(p.Z) <= zone.Size.Z / 2
                and math.abs(root.Position.Y - zone.Position.Y) < 40 then
                return true
            end
        end
    end
    return false
end

local function stingerStep(s, now)
    if s.stinger then misses, pauseUntil = 0, 0 end
    if now < pauseUntil then return "Hết Stinger?", RED end
    if cfg.mode == "scorch" and not s.scorch then return "Chờ Scorching", GREY end
    if cfg.mode == "x4" and not (s.boost and s.boost.combo >= 4) then return "Chờ x4", GREY end
    if not inField() then return "Chờ vào field", GREY end
    local wait = cfg.every - (now - lastUse)
    if wait > 0 then return "Sau " .. clock(wait), s.stinger and LIME or YELLOW end
    -- 3 lần dùng liền mà không lên buff thì nghỉ 60 giây, tránh gửi liên tục khi túi hết Stinger
    if misses >= 3 then
        misses, pauseUntil = 0, now + 60
        return "Hết Stinger?", RED
    end
    lastUse, misses = now, misses + 1
    pcall(function()
        ReplicatedStorage.Events.PlayerActivesCommand:FireServer({ Name = "Stinger" })
    end)
    return "Đang dùng", YELLOW
end

------------------------------------------------------------ vòng lặp
-- Chế độ gọn bỏ bớt chữ, màu đã cho biết trạng thái: xanh là đang active, đỏ là đang hồi
local function shorten(text)
    text = string.gsub(text, "^Active: ", "")
    text = string.gsub(text, "^Hồi ", "")
    text = string.gsub(text, "^Sau ", "")
    text = string.gsub(text, "^Chờ .*", "Chờ")
    text = string.gsub(text, "^Hết .*", "Hết")
    text = string.gsub(text, "^Đang dùng", "Dùng")
    text = string.gsub(text, "  ", " ")
    return text
end

local function show(r, text, color)
    r.value.Text = cfg.compact and shorten(text) or text
    r.value.TextColor3 = color
end

local function refresh()
    local s = readAll()
    for key, view in pairs(VIEW) do
        show(rows[key], view(s))
    end
    rows.boost.icon.Image = s.boost and s.boost.image or ICON.boost or ""
    rows.boost.name.Text = s.boost and s.boost.field or rows.boost.title
    if cfg.stinger then
        show(rows.stinger, stingerStep(s, os.clock()))
    end
end

local function stop()
    alive = false
    for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
    pcall(function() gui:Destroy() end)
    env.NqdzBoost = nil
end
on(closeBtn.Activated, stop)
env.NqdzBoost = { Stop = stop }

-- Khi chưa có boost thì hàng Field Boost mượn tạm icon Pepper Patch
pcall(function() ICON.boost = ReplicatedStorage.SmallFieldIcons["Pepper Patch"].Texture end)

layout()
task.spawn(function()
    while alive do
        local ok, err = pcall(refresh)
        if not ok then warn("[Nqdz Boost] " .. tostring(err)) end
        task.wait(0.2)
    end
end)
