--[[
    CRYPTIX v1.0.0 - universal Roblox script (executor environment)
    Toggle menu: RightShift   |   Aim: hold right mouse button
    Optional executor APIs: Drawing, mousemoverel, gethui (every one has a fallback or a clear gate)
]]

if getgenv and getgenv().CRYPTIX_UNLOAD then
    pcall(getgenv().CRYPTIX_UNLOAD)
end

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local Lighting = game:GetService("Lighting")
local CoreGui = game:GetService("CoreGui")
local VirtualUser = game:GetService("VirtualUser")
local Workspace = game:GetService("Workspace")

local LP = Players.LocalPlayer
local HAS_DRAWING = typeof(Drawing) == "table" or typeof(Drawing) == "userdata"
local HAS_MOUSEMOVE = typeof(mousemoverel) == "function"

local S = {
    Aim = { Enabled = false, Part = "Head", FOV = 150, Smooth = 4, TeamCheck = true, WallCheck = true, ShowFOV = true, IgnoreFF = true, NPC = false },
    ESP = { Enabled = false, Box = true, Name = true, Info = true, Tracer = false, Health = true, TeamCheck = true, MaxDist = 1500, NPC = false, Chams = false, ChamsAlpha = 80, NPCMaleOnly = false,
        Skeleton = false, BoxStyle = 1, FillBox = false, HeadDot = false, Tool = false, TracerFrom = 1, PlayerColor = 1, NPCColor = 5 },
    Move = { Speed = false, SpeedValue = 40, Jump = false, JumpValue = 80, InfJump = false, Noclip = false, Fly = false, FlySpeed = 60 },
    Misc = { Fullbright = false, FOVChange = false, FOVValue = 90, AntiAFK = true },
}

-- Settings persistence: matchmaking teleports to a new place and kills the script, so settings are saved to disk.
local HttpService = game:GetService("HttpService")
local CONFIG_FILE = "CRYPTIX_config.json"
local SCRIPT_URL = nil -- set to a raw URL that hosts this file to re-run automatically after every teleport

local function saveConfig()
    if typeof(writefile) == "function" then
        pcall(function() writefile(CONFIG_FILE, HttpService:JSONEncode(S)) end)
    end
end

do
    if typeof(readfile) == "function" and typeof(isfile) == "function" and isfile(CONFIG_FILE) then
        local ok, saved = pcall(function() return HttpService:JSONDecode(readfile(CONFIG_FILE)) end)
        if ok and type(saved) == "table" then
            for group, values in pairs(saved) do
                if type(S[group]) == "table" and type(values) == "table" then
                    for k, v in pairs(values) do
                        if S[group][k] ~= nil and type(S[group][k]) == type(v) then S[group][k] = v end
                    end
                end
            end
        end
    end
end

local Conns, Cleanup = {}, {}
local function connect(sig, fn)
    local c = sig:Connect(fn)
    Conns[#Conns + 1] = c
    return c
end

local function getChar(plr)
    local ch = plr and plr.Character
    local hum = ch and ch:FindFirstChildOfClass("Humanoid")
    local hrp = ch and ch:FindFirstChild("HumanoidRootPart")
    if hum and hrp and hum.Health > 0 then return ch, hum, hrp end
end

-- Matchmaking games assign teams late or with custom systems, so check Team, then common attributes.
-- Anything unknown counts as enemy, which also covers free-for-all modes and the lobby phase.
local function teamOf(plr)
    if plr.Team then return plr.Team end
    local a = plr:GetAttribute("Team") or plr:GetAttribute("TeamName")
    if a ~= nil then return a end
    local ch = plr.Character
    return ch and ch:GetAttribute("Team") or nil
end

local function isEnemy(plr)
    if plr == LP then return false end
    local mine, theirs = teamOf(LP), teamOf(plr)
    if mine == nil or theirs == nil then return true end
    return mine ~= theirs
end

--------------------------------------------------------------------------- GUI
local THEME = {
    BG = Color3.fromRGB(14, 14, 22), Panel = Color3.fromRGB(22, 22, 34), Item = Color3.fromRGB(30, 30, 46),
    Accent = Color3.fromRGB(150, 90, 255), Accent2 = Color3.fromRGB(70, 200, 255), Text = Color3.fromRGB(235, 235, 245),
    Dim = Color3.fromRGB(150, 150, 170),
}

local function new(class, props, parent)
    local o = Instance.new(class)
    for k, v in pairs(props) do o[k] = v end
    if parent then o.Parent = parent end
    return o
end

local function corner(o, r) new("UICorner", { CornerRadius = UDim.new(0, r or 6) }, o) end

local gui = new("ScreenGui", { Name = "CRYPTIX", ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 999 })
do
    local ok = false
    if typeof(gethui) == "function" then ok = pcall(function() gui.Parent = gethui() end) end
    if not ok then ok = pcall(function() gui.Parent = CoreGui end) end
    if not ok then gui.Parent = LP:WaitForChild("PlayerGui") end
end
Cleanup[#Cleanup + 1] = function() gui:Destroy() end

local main = new("Frame", { Size = UDim2.fromOffset(540, 390), Position = UDim2.new(0.5, -270, 0.5, -195), BackgroundColor3 = THEME.BG, BorderSizePixel = 0 }, gui)
corner(main, 10)
new("UIStroke", { Color = THEME.Accent, Thickness = 1.2, Transparency = 0.3 }, main)

local title = new("Frame", { Size = UDim2.new(1, 0, 0, 38), BackgroundColor3 = THEME.Panel, BorderSizePixel = 0 }, main)
corner(title, 10)
new("Frame", { Size = UDim2.new(1, 0, 0, 10), Position = UDim2.new(0, 0, 1, -10), BackgroundColor3 = THEME.Panel, BorderSizePixel = 0 }, title)
local logo = new("TextLabel", { Size = UDim2.new(0, 200, 1, 0), Position = UDim2.fromOffset(14, 0), BackgroundTransparency = 1, Text = "CRYPTIX", Font = Enum.Font.GothamBlack, TextSize = 20, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = THEME.Accent }, title)
new("UIGradient", { Color = ColorSequence.new(THEME.Accent, THEME.Accent2) }, logo)
new("TextLabel", { Size = UDim2.new(0, 200, 1, 0), Position = UDim2.new(1, -214, 0, 0), BackgroundTransparency = 1, Text = "v1.0.0  |  RShift: hide", Font = Enum.Font.Gotham, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = THEME.Dim }, title)

do -- dragging
    local dragging, startPos, startInput
    connect(title.InputBegan, function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
            dragging, startPos, startInput = true, main.Position, i.Position
        end
    end)
    connect(UIS.InputChanged, function(i)
        if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
            local d = i.Position - startInput
            main.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
        end
    end)
    connect(UIS.InputEnded, function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then dragging = false end
    end)
end

local tabBar = new("Frame", { Size = UDim2.new(0, 110, 1, -48), Position = UDim2.fromOffset(8, 44), BackgroundTransparency = 1 }, main)
new("UIListLayout", { Padding = UDim.new(0, 6) }, tabBar)
local content = new("Frame", { Size = UDim2.new(1, -134, 1, -52), Position = UDim2.fromOffset(124, 46), BackgroundTransparency = 1 }, main)

local pages, tabButtons = {}, {}
local function selectTab(name)
    for n, p in pairs(pages) do p.Visible = (n == name) end
    for n, b in pairs(tabButtons) do
        b.BackgroundColor3 = (n == name) and THEME.Accent or THEME.Item
        b.TextColor3 = (n == name) and Color3.new(1, 1, 1) or THEME.Dim
    end
end

local function addTab(name)
    local b = new("TextButton", { Size = UDim2.new(1, 0, 0, 32), BackgroundColor3 = THEME.Item, Text = name, Font = Enum.Font.GothamBold, TextSize = 13, TextColor3 = THEME.Dim, AutoButtonColor = false, BorderSizePixel = 0 }, tabBar)
    corner(b, 6)
    local p = new("ScrollingFrame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 3, ScrollBarImageColor3 = THEME.Accent, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), Visible = false }, content)
    new("UIListLayout", { Padding = UDim.new(0, 6) }, p)
    new("UIPadding", { PaddingRight = UDim.new(0, 6) }, p)
    pages[name], tabButtons[name] = p, b
    connect(b.MouseButton1Click, function() selectTab(name) end)
    return p
end

local function section(page, text)
    new("TextLabel", { Size = UDim2.new(1, 0, 0, 20), BackgroundTransparency = 1, Text = text:upper(), Font = Enum.Font.GothamBold, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = THEME.Accent2 }, page)
end

local function toggle(page, text, tbl, key, onChange)
    local f = new("Frame", { Size = UDim2.new(1, 0, 0, 30), BackgroundColor3 = THEME.Item, BorderSizePixel = 0 }, page)
    corner(f)
    new("TextLabel", { Size = UDim2.new(1, -60, 1, 0), Position = UDim2.fromOffset(10, 0), BackgroundTransparency = 1, Text = text, Font = Enum.Font.Gotham, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = THEME.Text }, f)
    local box = new("TextButton", { Size = UDim2.fromOffset(38, 18), Position = UDim2.new(1, -48, 0.5, -9), Text = "", AutoButtonColor = false, BorderSizePixel = 0 }, f)
    corner(box, 9)
    local knob = new("Frame", { Size = UDim2.fromOffset(14, 14), BorderSizePixel = 0, BackgroundColor3 = Color3.new(1, 1, 1) }, box)
    corner(knob, 7)
    local function paint()
        local on = tbl[key]
        box.BackgroundColor3 = on and THEME.Accent or Color3.fromRGB(60, 60, 80)
        knob.Position = on and UDim2.fromOffset(22, 2) or UDim2.fromOffset(2, 2)
    end
    paint()
    connect(box.MouseButton1Click, function()
        tbl[key] = not tbl[key]
        paint()
        if onChange then onChange(tbl[key]) end
    end)
end

local function slider(page, text, tbl, key, min, max, step)
    step = step or 1
    local f = new("Frame", { Size = UDim2.new(1, 0, 0, 44), BackgroundColor3 = THEME.Item, BorderSizePixel = 0 }, page)
    corner(f)
    local lbl = new("TextLabel", { Size = UDim2.new(1, -20, 0, 20), Position = UDim2.fromOffset(10, 3), BackgroundTransparency = 1, Font = Enum.Font.Gotham, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = THEME.Text }, f)
    local track = new("Frame", { Size = UDim2.new(1, -20, 0, 6), Position = UDim2.fromOffset(10, 29), BackgroundColor3 = Color3.fromRGB(55, 55, 75), BorderSizePixel = 0 }, f)
    corner(track, 3)
    local fill = new("Frame", { BackgroundColor3 = THEME.Accent, BorderSizePixel = 0, Size = UDim2.fromScale(0, 1) }, track)
    corner(fill, 3)
    local function set(v)
        v = math.clamp(math.floor(v / step + 0.5) * step, min, max)
        tbl[key] = v
        fill.Size = UDim2.fromScale((v - min) / (max - min), 1)
        lbl.Text = text .. ": " .. tostring(v)
    end
    set(tbl[key])
    local dragging = false
    local function fromInput(x) set(min + (max - min) * math.clamp((x - track.AbsolutePosition.X) / track.AbsoluteSize.X, 0, 1)) end
    connect(track.InputBegan, function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then dragging = true; fromInput(i.Position.X) end
    end)
    connect(UIS.InputChanged, function(i)
        if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then fromInput(i.Position.X) end
    end)
    connect(UIS.InputEnded, function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then dragging = false end
    end)
end

local function button(page, text, fn)
    local b = new("TextButton", { Size = UDim2.new(1, 0, 0, 30), BackgroundColor3 = THEME.Accent, Text = text, Font = Enum.Font.GothamBold, TextSize = 13, TextColor3 = Color3.new(1, 1, 1), AutoButtonColor = true, BorderSizePixel = 0 }, page)
    corner(b)
    connect(b.MouseButton1Click, fn)
end

local function cycle(page, text, tbl, key, names)
    local b = new("TextButton", { Size = UDim2.new(1, 0, 0, 30), BackgroundColor3 = THEME.Item, Font = Enum.Font.Gotham, TextSize = 13, TextColor3 = THEME.Text, AutoButtonColor = true, BorderSizePixel = 0 }, page)
    corner(b)
    local function paint()
        tbl[key] = math.clamp(tbl[key], 1, #names)
        b.Text = text .. ": " .. names[tbl[key]]
    end
    paint()
    connect(b.MouseButton1Click, function()
        tbl[key] = tbl[key] % #names + 1
        paint()
    end)
end

local function note(page, text)
    new("TextLabel", { Size = UDim2.new(1, 0, 0, 30), BackgroundTransparency = 1, Text = text, Font = Enum.Font.Gotham, TextSize = 11, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = THEME.Dim }, page)
end

--------------------------------------------------------------------------- Drawing helpers
local drawings = {}
local function draw(kind, props)
    local d = Drawing.new(kind)
    for k, v in pairs(props) do d[k] = v end
    drawings[#drawings + 1] = d
    return d
end
Cleanup[#Cleanup + 1] = function()
    for _, d in ipairs(drawings) do pcall(function() d:Remove() end) end
    table.clear(drawings)
end

--------------------------------------------------------------------------- ESP
local PALETTE = {
    { "Red", Color3.fromRGB(255, 70, 90) }, { "Cyan", Color3.fromRGB(70, 200, 255) }, { "Green", Color3.fromRGB(80, 255, 120) },
    { "Purple", Color3.fromRGB(170, 110, 255) }, { "Orange", Color3.fromRGB(255, 160, 60) }, { "White", Color3.fromRGB(240, 240, 245) },
}
local PALETTE_NAMES = {}
for i, c in ipairs(PALETTE) do PALETTE_NAMES[i] = c[1] end

-- Flat drawings plus two pooled line arrays (corner box, skeleton) that are created only when used.
local FLAT = { "box", "fill", "name", "info", "tool", "tracer", "hpBg", "hp", "head" }
local function newObjs()
    return {
        box = draw("Square", { Thickness = 1.5, Filled = false, Visible = false }),
        fill = draw("Square", { Filled = true, Transparency = 0.15, Visible = false }),
        name = draw("Text", { Size = 14, Center = true, Outline = true, Visible = false, Color = Color3.new(1, 1, 1) }),
        info = draw("Text", { Size = 12, Center = true, Outline = true, Visible = false, Color = Color3.fromRGB(200, 200, 215) }),
        tool = draw("Text", { Size = 12, Center = true, Outline = true, Visible = false, Color = THEME.Accent2 }),
        tracer = draw("Line", { Thickness = 1, Visible = false }),
        hpBg = draw("Line", { Thickness = 4, Visible = false, Color = Color3.new(0, 0, 0) }),
        hp = draw("Line", { Thickness = 2, Visible = false, Color = Color3.fromRGB(60, 255, 90) }),
        head = draw("Circle", { Thickness = 1.5, NumSides = 20, Filled = false, Visible = false }),
    }
end
local function eachDrawing(o, fn)
    for _, k in ipairs(FLAT) do if o[k] then fn(o[k]) end end
    for _, k in ipairs({ "bones", "corners" }) do
        local arr = o[k]
        if arr then for i = 1, #arr do fn(arr[i]) end end
    end
end
local function hideESP(o) eachDrawing(o, function(d) d.Visible = false end) end
local function freeObjs(o) eachDrawing(o, function(d) pcall(function() d:Remove() end) end) end
local function ensure(o, key, n)
    local arr = o[key]
    if not arr then arr = {}; o[key] = arr end
    while #arr < n do arr[#arr + 1] = draw("Line", { Thickness = 1.2, Visible = false }) end
    return arr
end
local function hideArr(arr) if arr then for i = 1, #arr do arr[i].Visible = false end end end

local esp = {}      -- [Player] = drawing set
local npcEsp = {}   -- [Model] = drawing set, created lazily while NPC ESP is on
local npcs, npcCount = {}, 0
local MAX_NPC = 150 -- my cap, not a game value

-- BRM5 clue from the user's script: enemy models are named "Male" and contain a Humanoid.
local function npcAllowed(m)
    return not S.ESP.NPCMaleOnly or m.Name == "Male"
end

-- Chams via Highlight. The Highlight lives under CRYPTIX's own gui and uses Adornee, so game models stay untouched.
local hlStore = {}
local function setHighlight(key, model, on, color)
    local h = hlStore[key]
    if on and model then
        if not h or not h.Parent then
            h = Instance.new("Highlight")
            h.FillTransparency = 1
            h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
            h.Parent = gui
            hlStore[key] = h
        end
        h.OutlineTransparency = S.ESP.ChamsAlpha / 100
        if color then h.OutlineColor = color end
        h.Adornee = model
        h.Enabled = true
    elseif h then
        h.Enabled = false
        h.Adornee = nil
    end
end
local function dropHighlight(key)
    local h = hlStore[key]
    if h then h:Destroy(); hlStore[key] = nil end
end
Cleanup[#Cleanup + 1] = function() for k in pairs(hlStore) do dropHighlight(k) end end

local function makeESP(plr)
    if esp[plr] then return end
    esp[plr] = HAS_DRAWING and newObjs() or {}
end
local function removeESP(plr)
    local o = esp[plr]
    if o then freeObjs(o); esp[plr] = nil end
    dropHighlight(plr)
end

-- Non-player humanoid models (NPC enemies, bots).
local function untrackNPC(m)
    if not npcs[m] then return end
    npcs[m] = nil
    npcCount -= 1
    dropHighlight(m)
    local o = npcEsp[m]
    if o then freeObjs(o); npcEsp[m] = nil end
end
local function trackNPC(m)
    if not m or not m:IsA("Model") or npcs[m] or npcCount >= MAX_NPC then return end
    if Players:GetPlayerFromCharacter(m) then return end
    npcs[m] = true
    npcCount += 1
    m.AncestryChanged:Connect(function()
        if not m:IsDescendantOf(Workspace) then untrackNPC(m) end
    end)
end
local function modelParts(m)
    local hum = m:FindFirstChildOfClass("Humanoid")
    local hrp = m:FindFirstChild("HumanoidRootPart") or m.PrimaryPart or m:FindFirstChild("Head")
    if hum and hrp and hum.Health > 0 then return m, hum, hrp end
end

for _, p in ipairs(Players:GetPlayers()) do if p ~= LP then makeESP(p) end end
connect(Players.PlayerAdded, function(p) if p ~= LP then makeESP(p) end end)
connect(Players.PlayerRemoving, removeESP)
connect(Workspace.DescendantAdded, function(d)
    if d:IsA("Humanoid") then trackNPC(d.Parent) end
end)
task.spawn(function()
    local n = 0
    for _, d in ipairs(Workspace:GetDescendants()) do
        if d:IsA("Humanoid") then trackNPC(d.Parent) end
        n += 1
        if n % 2000 == 0 then task.wait() end
    end
end)

-- Rig bone pairs. A bone is drawn only when both parts exist, so unusual rigs degrade to fewer lines.
local R15 = {
    { "Head", "UpperTorso" }, { "UpperTorso", "LowerTorso" },
    { "UpperTorso", "LeftUpperArm" }, { "LeftUpperArm", "LeftLowerArm" }, { "LeftLowerArm", "LeftHand" },
    { "UpperTorso", "RightUpperArm" }, { "RightUpperArm", "RightLowerArm" }, { "RightLowerArm", "RightHand" },
    { "LowerTorso", "LeftUpperLeg" }, { "LeftUpperLeg", "LeftLowerLeg" }, { "LeftLowerLeg", "LeftFoot" },
    { "LowerTorso", "RightUpperLeg" }, { "RightUpperLeg", "RightLowerLeg" }, { "RightLowerLeg", "RightFoot" },
}
local R6 = { { "Head", "Torso" }, { "Torso", "Left Arm" }, { "Torso", "Right Arm" }, { "Torso", "Left Leg" }, { "Torso", "Right Leg" } }

-- Screen rectangle from the model's real bounding box; fixed 4x6x2 box around the root part if that fails.
-- The 60 stud limit is my sanity bound, not a game value.
local function screenBox(ch, cam, hrp)
    local ok, cf, size = pcall(ch.GetBoundingBox, ch)
    if not ok or size.Magnitude > 60 then cf, size = hrp.CFrame, Vector3.new(4, 6, 2) end
    local minX, minY, maxX, maxY = math.huge, math.huge, -math.huge, -math.huge
    for ix = -1, 1, 2 do
        for iy = -1, 1, 2 do
            for iz = -1, 1, 2 do
                local pt = cam:WorldToViewportPoint((cf * CFrame.new(size.X / 2 * ix, size.Y / 2 * iy, size.Z / 2 * iz)).Position)
                if pt.Z <= 0 then return nil end -- any corner behind the camera: skip this frame
                if pt.X < minX then minX = pt.X end
                if pt.X > maxX then maxX = pt.X end
                if pt.Y < minY then minY = pt.Y end
                if pt.Y > maxY then maxY = pt.Y end
            end
        end
    end
    return minX, minY, maxX, maxY
end

local function renderEntity(o, label, ch, hum, hrp, cam, vp, color)
    local dist = (cam.CFrame.Position - hrp.Position).Magnitude
    local x0, y0, x1, y1
    if dist <= S.ESP.MaxDist then x0, y0, x1, y1 = screenBox(ch, cam, hrp) end
    if not x0 or not (y1 - y0 > 2) then hideESP(o); return end
    local w, h = x1 - x0, y1 - y0
    local cx = (x0 + x1) / 2
    local full = S.ESP.BoxStyle == 1

    -- box (full or corners) and fill
    o.box.Visible = S.ESP.Box and full
    o.box.Position, o.box.Size, o.box.Color = Vector2.new(x0, y0), Vector2.new(w, h), color
    o.fill.Visible = S.ESP.FillBox
    o.fill.Position, o.fill.Size, o.fill.Color = Vector2.new(x0, y0), Vector2.new(w, h), color
    if S.ESP.Box and not full then
        local c = ensure(o, "corners", 8)
        local cl = math.max(4, math.min(w, h) * 0.28)
        local segs = {
            { x0, y0, x0 + cl, y0 }, { x0, y0, x0, y0 + cl }, { x1, y0, x1 - cl, y0 }, { x1, y0, x1, y0 + cl },
            { x0, y1, x0 + cl, y1 }, { x0, y1, x0, y1 - cl }, { x1, y1, x1 - cl, y1 }, { x1, y1, x1, y1 - cl },
        }
        for i = 1, 8 do
            local sg = segs[i]
            c[i].From, c[i].To, c[i].Color, c[i].Visible = Vector2.new(sg[1], sg[2]), Vector2.new(sg[3], sg[4]), color, true
        end
    else
        hideArr(o.corners)
    end

    -- skeleton
    if S.ESP.Skeleton then
        local bones = ensure(o, "bones", #R15)
        local rig = (ch:FindFirstChild("UpperTorso") and R15) or (ch:FindFirstChild("Torso") and R6) or nil
        local used = 0
        if rig then
            for _, pair in ipairs(rig) do
                local pa, pb = ch:FindFirstChild(pair[1]), ch:FindFirstChild(pair[2])
                if pa and pb and pa:IsA("BasePart") and pb:IsA("BasePart") then
                    local a = cam:WorldToViewportPoint(pa.Position)
                    local b = cam:WorldToViewportPoint(pb.Position)
                    if a.Z > 0 and b.Z > 0 then
                        used += 1
                        local l = bones[used]
                        l.From, l.To, l.Color, l.Visible = Vector2.new(a.X, a.Y), Vector2.new(b.X, b.Y), color, true
                    end
                end
            end
        end
        for i = used + 1, #bones do bones[i].Visible = false end
    else
        hideArr(o.bones)
    end

    -- head dot
    local head = S.ESP.HeadDot and ch:FindFirstChild("Head")
    if head and head:IsA("BasePart") then
        local hp3 = cam:WorldToViewportPoint(head.Position)
        o.head.Visible = hp3.Z > 0
        o.head.Position, o.head.Radius, o.head.Color = Vector2.new(hp3.X, hp3.Y), math.clamp(h / 14, 2, 10), color
    else
        o.head.Visible = false
    end

    -- text
    o.name.Visible = S.ESP.Name
    o.name.Text = label
    o.name.Position = Vector2.new(cx, y0 - 16)
    o.info.Visible = S.ESP.Info
    o.info.Text = string.format("%dm  |  %d HP", math.floor(dist), math.floor(hum.Health))
    o.info.Position = Vector2.new(cx, y1 + 2)
    local tool = S.ESP.Tool and ch:FindFirstChildOfClass("Tool")
    o.tool.Visible = tool and true or false
    if tool then
        o.tool.Text = tool.Name
        o.tool.Position = Vector2.new(cx, y1 + 15)
    end

    -- tracer
    o.tracer.Visible = S.ESP.Tracer
    o.tracer.Color = color
    local fy = (S.ESP.TracerFrom == 1 and vp.Y) or (S.ESP.TracerFrom == 2 and vp.Y / 2) or 0
    o.tracer.From, o.tracer.To = Vector2.new(vp.X / 2, fy), Vector2.new(cx, y1)

    -- health bar
    local frac = math.clamp(hum.Health / math.max(hum.MaxHealth, 1), 0, 1)
    o.hpBg.Visible, o.hp.Visible = S.ESP.Health, S.ESP.Health
    o.hpBg.From, o.hpBg.To = Vector2.new(x0 - 5, y1), Vector2.new(x0 - 5, y0)
    o.hp.From, o.hp.To = Vector2.new(x0 - 5, y1), Vector2.new(x0 - 5, y1 - h * frac)
    o.hp.Color = Color3.fromRGB(255 * (1 - frac), 255 * frac, 60)
end

local function updateESP(cam)
    local vp = cam.ViewportSize
    local camPos = cam.CFrame.Position
    local plrColor = PALETTE[S.ESP.PlayerColor] and PALETTE[S.ESP.PlayerColor][2] or PALETTE[1][2]
    local npcColor = PALETTE[S.ESP.NPCColor] and PALETTE[S.ESP.NPCColor][2] or PALETTE[5][2]
    local hlUsed = 0 -- Roblox renders at most 31 Highlights at once, so stay under that
    local function cham(key, model, on, color)
        if on and hlUsed < 30 then
            hlUsed += 1
            setHighlight(key, model, true, color)
        else
            setHighlight(key, model, false)
        end
    end

    for plr, o in pairs(esp) do
        local ch, hum, hrp = getChar(plr)
        local show = S.ESP.Enabled and ch and (not S.ESP.TeamCheck or isEnemy(plr))
        if HAS_DRAWING then
            if show then renderEntity(o, plr.DisplayName, ch, hum, hrp, cam, vp, plrColor) else hideESP(o) end
        end
        cham(plr, ch, show and S.ESP.Chams and (camPos - hrp.Position).Magnitude <= S.ESP.MaxDist, plrColor)
    end

    for m in pairs(npcs) do
        local o = npcEsp[m]
        local ch, hum, hrp
        if S.ESP.Enabled and S.ESP.NPC and npcAllowed(m) then
            ch, hum, hrp = modelParts(m)
            if HAS_DRAWING and not o then o = newObjs(); npcEsp[m] = o end
        end
        if o then
            if ch then renderEntity(o, m.Name, ch, hum, hrp, cam, vp, npcColor) else hideESP(o) end
        end
        cham(m, ch, ch and S.ESP.Chams and (camPos - hrp.Position).Magnitude <= S.ESP.MaxDist, npcColor)
    end
end

--------------------------------------------------------------------------- Aimbot
local fovCircle = HAS_DRAWING and draw("Circle", { Thickness = 1.5, NumSides = 64, Filled = false, Visible = false, Color = THEME.Accent }) or nil
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude

local function visible(cam, part, ch)
    rayParams.FilterDescendantsInstances = { LP.Character, cam }
    local origin = cam.CFrame.Position
    local hit = Workspace:Raycast(origin, part.Position - origin, rayParams)
    return hit == nil or hit.Instance:IsDescendantOf(ch)
end

local function getTarget(cam)
    local mouse = UIS:GetMouseLocation()
    local best, bestDist = nil, S.Aim.FOV
    local function consider(ch)
        if S.Aim.IgnoreFF and ch:FindFirstChildOfClass("ForceField") then return end
        local part = ch:FindFirstChild(S.Aim.Part) or ch:FindFirstChild("HumanoidRootPart") or ch.PrimaryPart
        if not part then return end
        local sp, on = cam:WorldToViewportPoint(part.Position)
        if not on then return end
        local d = (Vector2.new(sp.X, sp.Y) - mouse).Magnitude
        if d < bestDist and (not S.Aim.WallCheck or visible(cam, part, ch)) then
            best, bestDist = part, d
        end
    end
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LP and (not S.Aim.TeamCheck or isEnemy(plr)) then
            local ch = getChar(plr)
            if ch then consider(ch) end
        end
    end
    if S.Aim.NPC then
        for m in pairs(npcs) do
            local ch = npcAllowed(m) and modelParts(m)
            if ch then consider(ch) end
        end
    end
    return best
end

local function updateAim(cam)
    if fovCircle then
        fovCircle.Visible = S.Aim.Enabled and S.Aim.ShowFOV
        fovCircle.Radius = S.Aim.FOV
        fovCircle.Position = UIS:GetMouseLocation()
    end
    if not (S.Aim.Enabled and UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)) then return end
    local part = getTarget(cam)
    if not part then return end
    local alpha = 1 / math.max(S.Aim.Smooth, 1)
    if HAS_MOUSEMOVE then
        local sp = cam:WorldToViewportPoint(part.Position)
        local m = UIS:GetMouseLocation()
        mousemoverel((sp.X - m.X) * alpha, (sp.Y - m.Y) * alpha)
    else
        cam.CFrame = cam.CFrame:Lerp(CFrame.lookAt(cam.CFrame.Position, part.Position), alpha)
    end
end

--------------------------------------------------------------------------- Movement
local origin = { WalkSpeed = nil, JumpPower = nil, UseJumpPower = nil }
local function updateMove(cam)
    local ch, hum, hrp = getChar(LP)
    if not ch then return end

    if S.Move.Speed then
        origin.WalkSpeed = origin.WalkSpeed or hum.WalkSpeed
        hum.WalkSpeed = S.Move.SpeedValue
    elseif origin.WalkSpeed then
        hum.WalkSpeed, origin.WalkSpeed = origin.WalkSpeed, nil
    end

    if S.Move.Jump then
        if origin.JumpPower == nil then origin.JumpPower, origin.UseJumpPower = hum.JumpPower, hum.UseJumpPower end
        hum.UseJumpPower = true
        hum.JumpPower = S.Move.JumpValue
    elseif origin.JumpPower ~= nil then
        hum.UseJumpPower, hum.JumpPower = origin.UseJumpPower, origin.JumpPower
        origin.JumpPower, origin.UseJumpPower = nil, nil
    end

    if S.Move.Fly then
        local dir = Vector3.zero
        local cf = cam.CFrame
        if UIS:IsKeyDown(Enum.KeyCode.W) then dir += cf.LookVector end
        if UIS:IsKeyDown(Enum.KeyCode.S) then dir -= cf.LookVector end
        if UIS:IsKeyDown(Enum.KeyCode.D) then dir += cf.RightVector end
        if UIS:IsKeyDown(Enum.KeyCode.A) then dir -= cf.RightVector end
        if UIS:IsKeyDown(Enum.KeyCode.Space) then dir += Vector3.yAxis end
        if UIS:IsKeyDown(Enum.KeyCode.LeftShift) then dir -= Vector3.yAxis end
        hrp.AssemblyLinearVelocity = dir.Magnitude > 0 and dir.Unit * S.Move.FlySpeed or Vector3.zero
    end
end

connect(RunService.Stepped, function()
    if not S.Move.Noclip then return end
    local ch = LP.Character
    if not ch then return end
    for _, p in ipairs(ch:GetDescendants()) do
        if p:IsA("BasePart") and p.CanCollide then p.CanCollide = false end
    end
end)

connect(UIS.JumpRequest, function()
    if not S.Move.InfJump then return end
    local _, hum = getChar(LP)
    if hum then hum:ChangeState(Enum.HumanoidStateType.Jumping) end
end)

--------------------------------------------------------------------------- Misc
local lightOrig
local function setFullbright(on)
    if on then
        lightOrig = lightOrig or { Lighting.Brightness, Lighting.ClockTime, Lighting.FogEnd, Lighting.GlobalShadows, Lighting.Ambient }
        Lighting.Brightness, Lighting.ClockTime, Lighting.FogEnd, Lighting.GlobalShadows = 2, 14, 1e6, false
        Lighting.Ambient = Color3.fromRGB(190, 190, 190)
    elseif lightOrig then
        Lighting.Brightness, Lighting.ClockTime, Lighting.FogEnd, Lighting.GlobalShadows, Lighting.Ambient = table.unpack(lightOrig)
        lightOrig = nil
    end
end
Cleanup[#Cleanup + 1] = function() setFullbright(false) end

local origFOV
local function updateFOV(cam)
    if S.Misc.FOVChange then
        origFOV = origFOV or cam.FieldOfView
        cam.FieldOfView = S.Misc.FOVValue
    elseif origFOV then
        cam.FieldOfView, origFOV = origFOV, nil
    end
end

connect(LP.Idled, function()
    if not S.Misc.AntiAFK then return end
    VirtualUser:CaptureController()
    VirtualUser:ClickButton2(Vector2.new())
end)

--------------------------------------------------------------------------- Main loop
connect(RunService.RenderStepped, function()
    local cam = Workspace.CurrentCamera
    if not cam then return end
    pcall(updateESP, cam)
    pcall(updateAim, cam)
    pcall(updateFOV, cam)
end)
connect(RunService.Heartbeat, function()
    local cam = Workspace.CurrentCamera
    if cam then pcall(updateMove, cam) end
end)

--------------------------------------------------------------------------- Menu content
local combat = addTab("Combat")
section(combat, "Aimbot (hold right mouse)")
toggle(combat, "Enabled", S.Aim, "Enabled")
toggle(combat, "Team check", S.Aim, "TeamCheck")
toggle(combat, "Wall check", S.Aim, "WallCheck")
toggle(combat, "Ignore spawn protection", S.Aim, "IgnoreFF")
toggle(combat, "Target NPCs (bots)", S.Aim, "NPC")
toggle(combat, "Show FOV circle", S.Aim, "ShowFOV")
slider(combat, "FOV radius", S.Aim, "FOV", 30, 600, 5)
slider(combat, "Smoothness", S.Aim, "Smooth", 1, 20, 1)
button(combat, "Target part: Head (click to cycle)", function() end)
do
    local parts = { "Head", "HumanoidRootPart", "UpperTorso", "Torso" }
    local idx = table.find(parts, S.Aim.Part) or 1
    S.Aim.Part = parts[idx]
    local b = combat:GetChildren()[#combat:GetChildren()]
    b.Text = "Target part: " .. S.Aim.Part .. " (click to cycle)"
    for _, c in ipairs(Conns) do end
    connect(b.MouseButton1Click, function()
        idx = idx % #parts + 1
        S.Aim.Part = parts[idx]
        b.Text = "Target part: " .. S.Aim.Part .. " (click to cycle)"
    end)
end
note(combat, HAS_MOUSEMOVE and "Input: mousemoverel detected." or "Input: mousemoverel missing, using camera lerp fallback.")

local visuals = addTab("Visuals")
section(visuals, "Player ESP")
if not HAS_DRAWING then note(visuals, "Drawing API not found: boxes, text, tracers and FOV circle are off. Chams still work.") end
toggle(visuals, "Enabled", S.ESP, "Enabled")
toggle(visuals, "Team check", S.ESP, "TeamCheck")
toggle(visuals, "Show NPCs (bots)", S.ESP, "NPC")
toggle(visuals, "BRM5 filter: only models named Male", S.ESP, "NPCMaleOnly")
toggle(visuals, "Chams (Highlight outline)", S.ESP, "Chams")
slider(visuals, "Chams outline transparency %", S.ESP, "ChamsAlpha", 0, 100, 5)
toggle(visuals, "Boxes", S.ESP, "Box")
cycle(visuals, "Box style", S.ESP, "BoxStyle", { "Full", "Corners" })
toggle(visuals, "Fill box", S.ESP, "FillBox")
toggle(visuals, "Skeleton", S.ESP, "Skeleton")
toggle(visuals, "Head dot", S.ESP, "HeadDot")
toggle(visuals, "Held tool name", S.ESP, "Tool")
toggle(visuals, "Names", S.ESP, "Name")
toggle(visuals, "Distance + health text", S.ESP, "Info")
toggle(visuals, "Health bar", S.ESP, "Health")
toggle(visuals, "Tracers", S.ESP, "Tracer")
cycle(visuals, "Tracer origin", S.ESP, "TracerFrom", { "Bottom", "Center", "Top" })
cycle(visuals, "Player color", S.ESP, "PlayerColor", PALETTE_NAMES)
cycle(visuals, "NPC color", S.ESP, "NPCColor", PALETTE_NAMES)
slider(visuals, "Max distance", S.ESP, "MaxDist", 100, 5000, 50)

local movement = addTab("Movement")
section(movement, "Character")
toggle(movement, "Speed", S.Move, "Speed")
slider(movement, "Walk speed", S.Move, "SpeedValue", 16, 200, 1)
toggle(movement, "Jump power", S.Move, "Jump")
slider(movement, "Jump value", S.Move, "JumpValue", 50, 300, 5)
toggle(movement, "Infinite jump", S.Move, "InfJump")
toggle(movement, "Noclip", S.Move, "Noclip")
toggle(movement, "Fly (WASD, Space, Shift)", S.Move, "Fly")
slider(movement, "Fly speed", S.Move, "FlySpeed", 10, 250, 5)

local misc = addTab("Misc")
section(misc, "World")
toggle(misc, "Fullbright", S.Misc, "Fullbright", setFullbright)
toggle(misc, "Custom FOV", S.Misc, "FOVChange")
slider(misc, "FOV", S.Misc, "FOVValue", 40, 120, 1)
toggle(misc, "Anti-AFK", S.Misc, "AntiAFK")
section(misc, "Executor")
do
    local lines = {
        "Drawing: " .. (HAS_DRAWING and "yes" or "NO"),
        "mousemoverel: " .. (HAS_MOUSEMOVE and "yes" or "NO"),
        "gethui: " .. (typeof(gethui) == "function" and "yes" or "NO"),
        "writefile/readfile: " .. ((typeof(writefile) == "function" and typeof(readfile) == "function") and "yes" or "NO"),
        "queue_on_teleport: " .. (typeof(queue_on_teleport) == "function" and "yes" or "NO"),
    }
    note(misc, table.concat(lines, "   |   "))
end
section(misc, "Script")
note(misc, (typeof(writefile) == "function" and "Settings autosave to " .. CONFIG_FILE .. "." or "writefile missing: settings will not persist.")
    .. (SCRIPT_URL and " Auto re-run on teleport: on." or " Auto re-run on teleport: off (SCRIPT_URL unset)."))

local alive = true
task.spawn(function()
    while alive do
        task.wait(10)
        if alive then saveConfig() end
    end
end)

connect(LP.OnTeleport, function()
    saveConfig()
    if SCRIPT_URL and typeof(queue_on_teleport) == "function" then
        queue_on_teleport(string.format('loadstring(game:HttpGet("%s"))()', SCRIPT_URL))
    end
end)

local function unload()
    alive = false
    saveConfig()
    for _, c in ipairs(Conns) do pcall(function() c:Disconnect() end) end
    table.clear(Conns)
    for plr in pairs(esp) do removeESP(plr) end
    -- restore character values
    local _, hum = getChar(LP)
    if hum then
        if origin.WalkSpeed then hum.WalkSpeed = origin.WalkSpeed end
        if origin.JumpPower ~= nil then hum.UseJumpPower, hum.JumpPower = origin.UseJumpPower, origin.JumpPower end
    end
    local cam = Workspace.CurrentCamera
    if cam and origFOV then cam.FieldOfView = origFOV end
    for _, fn in ipairs(Cleanup) do pcall(fn) end
    if getgenv then getgenv().CRYPTIX_UNLOAD = nil end
end
button(misc, "Unload CRYPTIX", unload)
if getgenv then getgenv().CRYPTIX_UNLOAD = unload end

connect(UIS.InputBegan, function(i, gp)
    if not gp and i.KeyCode == Enum.KeyCode.RightShift then main.Visible = not main.Visible end
end)

selectTab("Combat")
