-- ═══════════════════════════════════════════════════════════════════
-- CRYPTIX BRM5 ESP v5.0
-- V6 Tactical Interface Design + Working ESP
-- RightShift = toggle · RIGHTCTRL = force rescan
-- ═══════════════════════════════════════════════════════════════════

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local HttpService = game:GetService("HttpService")
local LocalPlayer = Players.LocalPlayer
local Camera = workspace.CurrentCamera

-- ─────────────────────────────────────────────────────────────────
-- ENV GUARD + CAPABILITIES
-- ─────────────────────────────────────────────────────────────────
local _genv = (type(getgenv) == "function") and getgenv() or _G
if _genv.CRYPTIX_BRM5_V5 then
    warn("[CRYPTIX BRM5 v5] already loaded")
    return
end
_genv.CRYPTIX_BRM5_V5 = true

local HAS_DRAWING = false
pcall(function()
    if type(Drawing) == "table" and Drawing.new then HAS_DRAWING = true end
end)

local HAS_FILE = type(writefile) == "function" and type(readfile) == "function"

local playerGui = LocalPlayer:WaitForChild("PlayerGui")
for _, n in ipairs({"CRYPTIX_BRM5_V5"}) do
    local old = playerGui:FindFirstChild(n)
    if old then pcall(function() old:Destroy() end) end
end

-- ─────────────────────────────────────────────────────────────────
-- CONFIG
-- ─────────────────────────────────────────────────────────────────
local Config = {
    ESPEnabled = true,
    ESPShowNPCs = true,
    ESPShowPlayers = true,
    ESPMaxDistance = 1500,

    ESPBox = true,
    ESPBoxStyle = "Corners", -- "Corners" | "Full"
    ESPBoxThickness = 2,
    ESPBoxFill = true,

    ESPSkeleton = true,
    ESPSkeletonThickness = 1.5,

    ESPHealth = true,
    ESPHealthSegments = true,
    ESPHealthWidth = 4,

    ESPName = true,
    ESPNameSize = 13,
    ESPDistance = true,
    ESPDistanceSize = 11,

    ESPTracer = false,
    ESPTracerOrigin = "Bottom",
    ESPTracerThickness = 1.5,

    ESPHighlight = true,
    ESPHighlightOutline = 0.8,
    ESPHideDead = true,

    ESPNPCColor = Color3.fromRGB(255, 170, 0),
    ESPPlayerColor = Color3.fromRGB(255, 50, 50),
    ESPColor = Color3.fromRGB(0, 210, 255),
    ESPHealthColor = Color3.fromRGB(40, 220, 145),
    ESPTracerColor = Color3.fromRGB(0, 210, 255),
}

-- ─────────────────────────────────────────────────────────────────
-- COLOR PALETTE (V6 exact)
-- ─────────────────────────────────────────────────────────────────
local C = {
    bg      = Color3.fromRGB(7, 11, 19),
    panel   = Color3.fromRGB(12, 19, 30),
    panel2  = Color3.fromRGB(16, 25, 39),
    panel3  = Color3.fromRGB(20, 32, 48),
    cyan    = Color3.fromRGB(0, 210, 255),
    cyan2   = Color3.fromRGB(0, 135, 190),
    white   = Color3.fromRGB(235, 244, 250),
    muted   = Color3.fromRGB(115, 137, 155),
    green   = Color3.fromRGB(40, 220, 145),
    red     = Color3.fromRGB(255, 80, 95),
    line    = Color3.fromRGB(34, 55, 75),
}

-- ─────────────────────────────────────────────────────────────────
-- CONFIG MANAGER
-- ─────────────────────────────────────────────────────────────────
local CFG_FOLDER = "CRYPTIX_BRM5_Configs"

local function hasFileApi()
    return type(isfile) == "function" and type(writefile) == "function"
        and type(readfile) == "function" and type(isfolder) == "function"
        and type(makefolder) == "function"
end

local function ensureFolder()
    if not hasFileApi() then return end
    pcall(function()
        if not isfolder(CFG_FOLDER) then makefolder(CFG_FOLDER) end
    end)
end

local function serializeValue(v)
    local t = typeof(v)
    if t == "Color3" then return { __type = "Color3", hex = v:ToHex() } end
    return v
end

local function deserializeValue(v)
    if type(v) ~= "table" then return v end
    if v.__type == "Color3" then
        local ok, c = pcall(function() return Color3.fromHex(v.hex) end)
        return ok and c or Color3.new(1, 1, 1)
    end
    return v
end

local function saveConfig(name)
    if not name or name == "" or not hasFileApi() then return false end
    ensureFolder()
    local data = {}
    for k, v in pairs(Config) do data[k] = serializeValue(v) end
    local ok, json = pcall(function() return HttpService:JSONEncode(data) end)
    if not ok then return false end
    return pcall(function() writefile(CFG_FOLDER .. "/" .. name .. ".json", json) end)
end

local function loadConfig(name)
    if not name or name == "" or not hasFileApi() then return false end
    local path = CFG_FOLDER .. "/" .. name .. ".json"
    if not isfile(path) then return false end
    local ok, data = pcall(function() return HttpService:JSONDecode(readfile(path)) end)
    if not ok or type(data) ~= "table" then return false end
    for k, v in pairs(data) do
        if Config[k] ~= nil then Config[k] = deserializeValue(v) end
    end
    return true
end

local function listConfigs()
    local names = {}
    if not hasFileApi() then return names end
    ensureFolder()
    pcall(function()
        if isfolder(CFG_FOLDER) then
            for _, path in ipairs(listfiles(CFG_FOLDER)) do
                local filename = path:match("([^\\/]+)$")
                if filename and filename:sub(-5) == ".json" then
                    table.insert(names, filename:sub(1, -6))
                end
            end
        end
    end)
    table.sort(names)
    return names
end

-- ─────────────────────────────────────────────────────────────────
-- ESP STORAGE
-- ─────────────────────────────────────────────────────────────────
local ESPObjects = {}
local scanCache = {}
local lastScan = 0

local function makeDrawing(class, props)
    if not HAS_DRAWING then return nil end
    local ok, d = pcall(function() return Drawing.new(class) end)
    if not ok or not d then return nil end
    if props then
        for k, v in pairs(props) do pcall(function() d[k] = v end) end
    end
    return d
end

local function removeDrawing(d)
    if d then pcall(function() d:Remove() end) end
end

local function createESP(model)
    local o = {}

    o.Corners = {}
    for _ = 1, 8 do
        table.insert(o.Corners, makeDrawing("Line", {
            Visible = false, Thickness = Config.ESPBoxThickness + 0.5,
            Color = Config.ESPColor, Transparency = 0,
        }))
    end

    o.BoxFill = makeDrawing("Square", {
        Visible = false, Filled = true, Thickness = 0,
        Color = Config.ESPColor, Transparency = 0.88,
    })
    o.BoxBorder = makeDrawing("Square", {
        Visible = false, Filled = false,
        Thickness = Config.ESPBoxThickness, Color = Config.ESPColor,
    })

    o.Name = makeDrawing("Text", {
        Visible = false, Size = Config.ESPNameSize, Center = true,
        Outline = true, OutlineColor = Color3.new(0, 0, 0),
    })
    o.NameBg = makeDrawing("Square", {
        Visible = false, Filled = true, Thickness = 0,
        Color = Color3.new(0, 0, 0), Transparency = 0.5,
    })

    o.Distance = makeDrawing("Text", {
        Visible = false, Size = Config.ESPDistanceSize, Center = true,
        Outline = true, OutlineColor = Color3.new(0, 0, 0),
    })

    o.HealthBg = makeDrawing("Square", {
        Visible = false, Filled = true, Thickness = 0,
        Color = Color3.new(0, 0, 0), Transparency = 0.35,
    })
    o.HealthFill = makeDrawing("Square", {
        Visible = false, Filled = true, Thickness = 0,
        Color = Config.ESPHealthColor,
    })
    o.HealthSegs = {}
    for _ = 1, 3 do
        table.insert(o.HealthSegs, makeDrawing("Square", {
            Visible = false, Filled = true, Thickness = 0,
            Color = Color3.new(0, 0, 0), Transparency = 0.2,
        }))
    end

    o.Tracer = makeDrawing("Line", {
        Visible = false, Thickness = Config.ESPTracerThickness,
        Color = Config.ESPTracerColor,
    })

    -- Skeleton from joints
    local joints = {}
    for _, d in ipairs(model:GetDescendants()) do
        if d:IsA("Motor6D") or d:IsA("Weld") then
            local p0, p1 = d.Part0, d.Part1
            if p0 and p1 and p0:IsA("BasePart") and p1:IsA("BasePart") then
                table.insert(joints, { p0, p1 })
            end
        end
    end
    o.Skeleton = {}
    for _ = 1, #joints do
        table.insert(o.Skeleton, makeDrawing("Line", {
            Visible = false, Thickness = Config.ESPSkeletonThickness,
            Color = Config.ESPColor,
        }))
    end
    o.Joints = joints

    return o
end

local function hideESP(o)
    if not o then return end
    if o.Corners then for _, l in ipairs(o.Corners) do if l then l.Visible = false end end end
    if o.BoxFill then o.BoxFill.Visible = false end
    if o.BoxBorder then o.BoxBorder.Visible = false end
    if o.Name then o.Name.Visible = false end
    if o.NameBg then o.NameBg.Visible = false end
    if o.Distance then o.Distance.Visible = false end
    if o.HealthBg then o.HealthBg.Visible = false end
    if o.HealthFill then o.HealthFill.Visible = false end
    if o.HealthSegs then for _, s in ipairs(o.HealthSegs) do if s then s.Visible = false end end end
    if o.Tracer then o.Tracer.Visible = false end
    if o.Skeleton then for _, l in ipairs(o.Skeleton) do if l then l.Visible = false end end end
end

local function destroyESP(model)
    local o = ESPObjects[model]
    if not o then return end
    if o.Corners then for _, l in ipairs(o.Corners) do removeDrawing(l) end end
    removeDrawing(o.BoxFill)
    removeDrawing(o.BoxBorder)
    removeDrawing(o.Name)
    removeDrawing(o.NameBg)
    removeDrawing(o.Distance)
    removeDrawing(o.HealthBg)
    removeDrawing(o.HealthFill)
    if o.HealthSegs then for _, s in ipairs(o.HealthSegs) do removeDrawing(s) end end
    removeDrawing(o.Tracer)
    if o.Skeleton then for _, l in ipairs(o.Skeleton) do removeDrawing(l) end end
    if o.Highlight then pcall(function() o.Highlight:Destroy() end) end
    ESPObjects[model] = nil
end

local function destroyAllESP()
    for model in pairs(ESPObjects) do destroyESP(model) end
end

-- ─────────────────────────────────────────────────────────────────
-- ESP UPDATE
-- ─────────────────────────────────────────────────────────────────
local function getColorForModel(model)
    -- Best effort: try to detect if this is another player's character
    local p = Players:GetPlayerFromCharacter(model)
    if p and p ~= LocalPlayer then
        return Config.ESPPlayerColor
    end
    -- fallback: check if model name matches any player name
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LocalPlayer and (plr.Name == model.Name or plr.DisplayName == model.Name) then
            return Config.ESPPlayerColor
        end
    end
    return Config.ESPNPCColor
end

local function updateESPDrawings(desc, o, root, head, color, dist, hum)
    local headPos = head.Position + Vector3.new(0, 1.0, 0)
    local feetPos = root.Position - Vector3.new(0, 2.8, 0)
    local headScreen, headOn = Camera:WorldToViewportPoint(headPos)
    local feetScreen, feetOn = Camera:WorldToViewportPoint(feetPos)

    if not (headOn and feetOn) then hideESP(o); return end

    local height = math.abs(feetScreen.Y - headScreen.Y)
    if height < 6 then hideESP(o); return end

    local width = height * 0.55
    local x = headScreen.X - width / 2
    local y = headScreen.Y

    -- Box corners
    if Config.ESPBox then
        if Config.ESPBoxStyle == "Corners" then
            if o.BoxBorder then o.BoxBorder.Visible = false end
            local segW = math.min(width * 0.30, 16)
            local segH = math.min(height * 0.20, 16)
            local TL, TR = Vector2.new(x, y), Vector2.new(x + width, y)
            local BL, BR = Vector2.new(x, y + height), Vector2.new(x + width, y + height)
            local c = o.Corners
            local function seg(line, from, to)
                if line then
                    line.Visible = true
                    line.From = from
                    line.To = to
                    line.Color = color
                    line.Thickness = Config.ESPBoxThickness + 0.5
                end
            end
            seg(c[1], TL, TL + Vector2.new(segW, 0))
            seg(c[2], TL, TL + Vector2.new(0, segH))
            seg(c[3], TR, TR - Vector2.new(segW, 0))
            seg(c[4], TR, TR + Vector2.new(0, segH))
            seg(c[5], BL, BL + Vector2.new(segW, 0))
            seg(c[6], BL, BL - Vector2.new(0, segH))
            seg(c[7], BR, BR - Vector2.new(segW, 0))
            seg(c[8], BR, BR - Vector2.new(0, segH))
        else
            for _, l in ipairs(o.Corners) do if l then l.Visible = false end end
            if o.BoxBorder then
                o.BoxBorder.Visible = true
                o.BoxBorder.Position = Vector2.new(x, y)
                o.BoxBorder.Size = Vector2.new(width, height)
                o.BoxBorder.Color = color
                o.BoxBorder.Thickness = Config.ESPBoxThickness
            end
        end
    else
        for _, l in ipairs(o.Corners) do if l then l.Visible = false end end
        if o.BoxBorder then o.BoxBorder.Visible = false end
    end

    -- Box fill
    if Config.ESPBoxFill and o.BoxFill then
        o.BoxFill.Visible = true
        o.BoxFill.Position = Vector2.new(x, y)
        o.BoxFill.Size = Vector2.new(width, height)
        o.BoxFill.Color = color
        o.BoxFill.Transparency = 0.88
    elseif o.BoxFill then
        o.BoxFill.Visible = false
    end

    -- Name
    if Config.ESPName and o.Name then
        o.Name.Visible = true
        o.Name.Text = desc.Name
        o.Name.Size = Config.ESPNameSize
        o.Name.Color = color
        o.Name.Position = Vector2.new(x + width / 2, y - Config.ESPNameSize - 8)
        if o.NameBg then
            local tw = math.max(28, #desc.Name * (Config.ESPNameSize * 0.62))
            o.NameBg.Visible = true
            o.NameBg.Size = Vector2.new(tw + 6, Config.ESPNameSize + 4)
            o.NameBg.Position = Vector2.new(
                x + width / 2 - (tw + 6) / 2,
                y - Config.ESPNameSize - 10
            )
        end
    else
        if o.Name then o.Name.Visible = false end
        if o.NameBg then o.NameBg.Visible = false end
    end

    -- Distance
    if Config.ESPDistance and o.Distance then
        o.Distance.Visible = true
        o.Distance.Text = string.format("%dm", math.floor(dist))
        o.Distance.Size = Config.ESPDistanceSize
        o.Distance.Color = color
        o.Distance.Position = Vector2.new(x + width / 2, y + height + 4)
    elseif o.Distance then
        o.Distance.Visible = false
    end

    -- Health
    if Config.ESPHealth and o.HealthBg and o.HealthFill then
        local hp = math.clamp(hum.Health / math.max(hum.MaxHealth, 1), 0, 1)
        local barW = Config.ESPHealthWidth
        local barX = x - barW - 4
        local barY = y
        local barH = height
        o.HealthBg.Visible = true
        o.HealthBg.Position = Vector2.new(barX, barY)
        o.HealthBg.Size = Vector2.new(barW, barH)
        o.HealthFill.Visible = true
        o.HealthFill.Position = Vector2.new(barX, barY + barH * (1 - hp))
        o.HealthFill.Size = Vector2.new(barW, barH * hp)
        o.HealthFill.Color = Config.ESPHealthColor
        if Config.ESPHealthSegments then
            for i, seg in ipairs(o.HealthSegs) do
                if seg then
                    seg.Visible = true
                    seg.Position = Vector2.new(barX, barY + barH * (i / 4))
                    seg.Size = Vector2.new(barW, 1)
                end
            end
        else
            for _, seg in ipairs(o.HealthSegs) do if seg then seg.Visible = false end end
        end
    else
        if o.HealthBg then o.HealthBg.Visible = false end
        if o.HealthFill then o.HealthFill.Visible = false end
        for _, seg in ipairs(o.HealthSegs) do if seg then seg.Visible = false end end
    end

    -- Tracer
    if Config.ESPTracer and o.Tracer then
        local origin
        if Config.ESPTracerOrigin == "Bottom" then
            origin = Vector2.new(Camera.ViewportSize.X / 2, Camera.ViewportSize.Y)
        else
            origin = Vector2.new(Camera.ViewportSize.X / 2, 0)
        end
        o.Tracer.Visible = true
        o.Tracer.From = origin
        o.Tracer.To = Vector2.new(headScreen.X, headScreen.Y)
        o.Tracer.Color = Config.ESPTracerColor
        o.Tracer.Thickness = Config.ESPTracerThickness
    elseif o.Tracer then
        o.Tracer.Visible = false
    end

    -- Skeleton
    if Config.ESPSkeleton and #o.Skeleton > 0 then
        local idx = 1
        for _, joint in ipairs(o.Joints) do
            local p0, p1 = joint[1], joint[2]
            if p0 and p1 and p0.Parent and p1.Parent then
                local s0, on0 = Camera:WorldToViewportPoint(p0.Position)
                local s1, on1 = Camera:WorldToViewportPoint(p1.Position)
                if on0 and on1 and o.Skeleton[idx] then
                    local line = o.Skeleton[idx]
                    line.Visible = true
                    line.From = Vector2.new(s0.X, s0.Y)
                    line.To = Vector2.new(s1.X, s1.Y)
                    line.Color = color
                    line.Thickness = Config.ESPSkeletonThickness
                    idx = idx + 1
                end
            end
        end
        for i = idx, #o.Skeleton do
            if o.Skeleton[i] then o.Skeleton[i].Visible = false end
        end
    else
        for _, l in ipairs(o.Skeleton) do if l then l.Visible = false end end
    end

    -- Highlight fallback
    if Config.ESPHighlight then
        if not o.Highlight or not o.Highlight.Parent then
            local hl = Instance.new("Highlight")
            hl.Parent = desc
            hl.Adornee = desc
            hl.Enabled = true
            hl.OutlineTransparency = Config.ESPHighlightOutline
            hl.FillTransparency = 1
            hl.OutlineColor = color
            o.Highlight = hl
        else
            o.Highlight.OutlineColor = color
            o.Highlight.OutlineTransparency = Config.ESPHighlightOutline
        end
    elseif o.Highlight then
        pcall(function() o.Highlight:Destroy() end)
        o.Highlight = nil
    end
end

local function updateESP(dt)
    if not Config.ESPEnabled then
        destroyAllESP()
        return
    end

    -- Refresh scan cache every 0.8s
    if tick() - lastScan > 0.8 then
        lastScan = tick()
        scanCache = {}
        for _, desc in ipairs(workspace:GetDescendants()) do
            if desc:IsA("Model") and (desc.Name == "Male" or desc.Name == "Female") then
                if desc:FindFirstChild("Humanoid") and desc:FindFirstChild("Head") then
                    table.insert(scanCache, desc)
                end
            end
        end
    end

    local myPos = Camera.CFrame.Position
    local aliveModels = {}

    for _, desc in ipairs(scanCache) do
        if desc.Parent then
            local hum = desc:FindFirstChild("Humanoid")
            if hum then
                local skip = false
                if Config.ESPHideDead and hum.Health <= 0 then skip = true end
                if not skip then
                    local root = desc:FindFirstChild("HumanoidRootPart")
                        or desc:FindFirstChild("Torso")
                        or desc:FindFirstChild("UpperTorso")
                        or desc:FindFirstChild("Head")
                    local head = desc:FindFirstChild("Head")
                    if root and head then
                        local dist = (root.Position - myPos).Magnitude
                        if dist <= Config.ESPMaxDistance then
                            -- Check if this is the local player
                            local isLocal = Players:GetPlayerFromCharacter(desc) == LocalPlayer
                            if not isLocal then
                                -- NPC/player filter
                                local isOtherPlayer = false
                                local p = Players:GetPlayerFromCharacter(desc)
                                if p and p ~= LocalPlayer then
                                    isOtherPlayer = true
                                else
                                    -- fallback check
                                    for _, plr in ipairs(Players:GetPlayers()) do
                                        if plr ~= LocalPlayer and (plr.Name == desc.Name or plr.DisplayName == desc.Name) then
                                            isOtherPlayer = true
                                            break
                                        end
                                    end
                                end

                                local show = (isOtherPlayer and Config.ESPShowPlayers) or (not isOtherPlayer and Config.ESPShowNPCs)
                                if show then
                                    aliveModels[desc] = true
                                    local o = ESPObjects[desc]
                                    if not o then
                                        o = createESP(desc)
                                        ESPObjects[desc] = o
                                    end
                                    local color = isOtherPlayer and Config.ESPPlayerColor or Config.ESPNPCColor
                                    updateESPDrawings(desc, o, root, head, color, dist, hum)
                                end
                            end
                        end
                    end
                end
            end
        end
    end

    -- Cleanup stale
    for model in pairs(ESPObjects) do
        if not aliveModels[model] then
            destroyESP(model)
        end
    end
end

-- ─────────────────────────────────────────────────────────────────
-- GUI HELPERS (V6 style)
-- ─────────────────────────────────────────────────────────────────
local function corner(obj, radius)
    local x = Instance.new("UICorner")
    x.CornerRadius = UDim.new(0, radius or 10)
    x.Parent = obj
    return x
end

local function stroke(obj, color, transparency, thickness)
    local x = Instance.new("UIStroke")
    x.Color = color or C.line
    x.Transparency = transparency or 0
    x.Thickness = thickness or 1
    x.Parent = obj
    return x
end

local function gradient(obj, a, b, rotation)
    local g = Instance.new("UIGradient")
    g.Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, a),
        ColorSequenceKeypoint.new(1, b),
    })
    g.Rotation = rotation or 0
    g.Parent = obj
    return g
end

local function label(parent, text, size, color, font)
    local l = Instance.new("TextLabel")
    l.BackgroundTransparency = 1
    l.Text = text
    l.TextSize = size or 14
    l.TextColor3 = color or C.white
    l.Font = font or Enum.Font.Gotham
    l.TextXAlignment = Enum.TextXAlignment.Left
    l.TextYAlignment = Enum.TextYAlignment.Center
    l.Parent = parent
    return l
end

local function frame(parent, size, pos, color)
    local f = Instance.new("Frame")
    f.Size = size
    f.Position = pos
    f.BackgroundColor3 = color or C.panel
    f.BorderSizePixel = 0
    f.Parent = parent
    return f
end

local function button(parent, text, size, pos)
    local b = Instance.new("TextButton")
    b.Size = size
    b.Position = pos
    b.BackgroundColor3 = C.panel2
    b.BorderSizePixel = 0
    b.Text = text
    b.TextColor3 = C.white
    b.TextSize = 12
    b.Font = Enum.Font.GothamSemibold
    b.AutoButtonColor = false
    b.Parent = parent
    corner(b, 7)
    stroke(b, C.line, 0.2, 1)

    b.MouseEnter:Connect(function()
        TweenService:Create(b, TweenInfo.new(0.15), {
            BackgroundColor3 = C.panel3
        }):Play()
    end)

    b.MouseLeave:Connect(function()
        TweenService:Create(b, TweenInfo.new(0.15), {
            BackgroundColor3 = C.panel2
        }):Play()
    end)

    return b
end

-- ─────────────────────────────────────────────────────────────────
-- BUILD MAIN WINDOW
-- ─────────────────────────────────────────────────────────────────
local gui = Instance.new("ScreenGui")
gui.Name = "CRYPTIX_BRM5_V5"
gui.IgnoreGuiInset = true
gui.ResetOnSpawn = false
gui.DisplayOrder = 50
gui.Parent = playerGui

local main = frame(gui, UDim2.fromOffset(1050, 660), UDim2.new(0.5, -525, 0.5, -330), C.bg)
main.Name = "MainWindow"
corner(main, 15)
stroke(main, C.cyan2, 0.25, 1.5)

-- Header
local header = frame(main, UDim2.new(1, 0, 0, 65), UDim2.fromOffset(0, 0), C.panel)
corner(header, 15)

local logo = frame(header, UDim2.fromOffset(38, 38), UDim2.fromOffset(20, 13), C.cyan)
corner(logo, 10)
gradient(logo, C.cyan, C.cyan2, 45)

local logoText = label(logo, "C", 25, C.bg, Enum.Font.GothamBlack)
logoText.Size = UDim2.fromScale(1, 1)
logoText.TextXAlignment = Enum.TextXAlignment.Center

local title = label(header, "CRYPTIX", 21, C.white, Enum.Font.GothamBlack)
title.Position = UDim2.fromOffset(70, 8)
title.Size = UDim2.fromOffset(150, 25)

local subtitle = label(header, "BRM5 ESP · TACTICAL INTERFACE", 9, C.muted, Enum.Font.GothamBold)
subtitle.Position = UDim2.fromOffset(72, 33)
subtitle.Size = UDim2.fromOffset(280, 16)

local version = label(header, "V5.0", 10, C.cyan, Enum.Font.GothamBold)
version.Position = UDim2.fromOffset(235, 15)
version.Size = UDim2.fromOffset(45, 25)

local onlineDot = frame(header, UDim2.fromOffset(7, 7), UDim2.new(1, -190, 0, 28), C.green)
corner(onlineDot, 10)

local online = label(header, HAS_DRAWING and "ESP READY" or "HIGHLIGHT MODE", 10, C.green, Enum.Font.GothamBold)
online.Position = UDim2.new(1, -175, 0, 18)
online.Size = UDim2.fromOffset(145, 25)

local minimize = button(header, "—", UDim2.fromOffset(30, 30), UDim2.new(1, -78, 0, 17))
local close = button(header, "×", UDim2.fromOffset(30, 30), UDim2.new(1, -40, 0, 17))

-- Sidebar
local sidebar = frame(main, UDim2.fromOffset(205, 595), UDim2.fromOffset(0, 65), C.panel)

local navTitle = label(sidebar, "NAVIGATION", 9, C.muted, Enum.Font.GothamBold)
navTitle.Position = UDim2.fromOffset(20, 22)
navTitle.Size = UDim2.fromOffset(150, 20)

local navHolder = frame(sidebar, UDim2.new(1, -20, 0, 300), UDim2.fromOffset(10, 55), C.panel)
navHolder.BackgroundTransparency = 1

local navLayout = Instance.new("UIListLayout")
navLayout.Padding = UDim.new(0, 7)
navLayout.SortOrder = Enum.SortOrder.LayoutOrder
navLayout.Parent = navHolder

local navItems = {
    {"▦", "Dashboard"},
    {"◈", "Visuals"},
    {"◉", "Colors"},
    {"▤", "Ranges"},
    {"❄", "Config"},
    {"⚙", "Settings"},
}

local pages = {}
local navButtons = {}
local activePage = "Dashboard"

local content = frame(main, UDim2.new(1, -205, 1, -65), UDim2.fromOffset(205, 65), C.bg)

local function createPage(name)
    local p = Instance.new("ScrollingFrame")
    p.Name = name
    p.Size = UDim2.new(1, 0, 1, 0)
    p.BackgroundTransparency = 1
    p.BorderSizePixel = 0
    p.ScrollBarThickness = 3
    p.ScrollBarImageColor3 = C.cyan
    p.CanvasSize = UDim2.new(0, 0, 0, 0)
    p.Visible = false
    p.Parent = content

    local layout = Instance.new("UIListLayout")
    layout.Padding = UDim.new(0, 14)
    layout.SortOrder = Enum.SortOrder.LayoutOrder
    layout.Parent = p

    layout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
        p.CanvasSize = UDim2.new(0, 0, 0, layout.AbsoluteContentSize.Y + 25)
    end)

    local pad = Instance.new("UIPadding")
    pad.PaddingTop = UDim.new(0, 12)
    pad.PaddingLeft = UDim.new(0, 10)
    pad.PaddingRight = UDim.new(0, 10)
    pad.Parent = p

    pages[name] = p
    return p
end

for _, item in ipairs(navItems) do
    local b = button(navHolder, item[1] .. "     " .. item[2],
        UDim2.new(1, 0, 0, 42), UDim2.new())

    b.TextXAlignment = Enum.TextXAlignment.Left
    b.TextSize = 12
    b.LayoutOrder = #navButtons + 1

    local pad = Instance.new("UIPadding")
    pad.PaddingLeft = UDim.new(0, 14)
    pad.Parent = b

    navButtons[item[2]] = b
    createPage(item[2])
end

-- Profile
local profile = frame(sidebar, UDim2.new(1, -20, 0, 65), UDim2.new(0, 10, 1, -80), C.panel2)
corner(profile, 9)
stroke(profile, C.line, 0.3)

local avatar = frame(profile, UDim2.fromOffset(37, 37), UDim2.fromOffset(10, 14), C.panel3)
corner(avatar, 20)
stroke(avatar, C.cyan2, 0.2)

local avatarText = label(avatar, string.sub(LocalPlayer.DisplayName, 1, 1):upper(), 17, C.cyan, Enum.Font.GothamBold)
avatarText.Size = UDim2.fromScale(1, 1)
avatarText.TextXAlignment = Enum.TextXAlignment.Center

local playerName = label(profile, LocalPlayer.DisplayName, 11, C.white, Enum.Font.GothamBold)
playerName.Position = UDim2.fromOffset(55, 12)
playerName.Size = UDim2.fromOffset(120, 20)

local playerRole = label(profile, "LOCAL USER", 8, C.muted, Enum.Font.GothamBold)
playerRole.Position = UDim2.fromOffset(55, 32)
playerRole.Size = UDim2.fromOffset(120, 16)

-- ─────────────────────────────────────────────────────────────────
-- UI BUILDERS
-- ─────────────────────────────────────────────────────────────────
local function section(parent, text)
    local holder = frame(parent, UDim2.new(1, -30, 0, 28), UDim2.new(), C.bg)
    holder.BackgroundTransparency = 1

    local t = label(holder, text, 11, C.cyan, Enum.Font.GothamBold)
    t.Size = UDim2.fromScale(1, 1)

    return holder
end

local function card(parent, height, titleText, description)
    local f = frame(parent, UDim2.new(1, -30, 0, height), UDim2.new(), C.panel)
    corner(f, 11)
    stroke(f, C.line, 0.25)

    local t = label(f, titleText, 14, C.white, Enum.Font.GothamBold)
    t.Position = UDim2.fromOffset(16, 12)
    t.Size = UDim2.new(1, -32, 0, 22)

    if description then
        local d = label(f, description, 10, C.muted)
        d.Position = UDim2.fromOffset(16, 35)
        d.Size = UDim2.new(1, -32, 0, 20)
    end

    return f
end

local function toggle(parent, text, description, configKey, callback)
    local enabled = Config[configKey] and true or false

    local row = frame(parent, UDim2.new(1, -30, 0, 57), UDim2.new(), C.panel2)
    corner(row, 8)
    stroke(row, C.line, 0.5)

    local name = label(row, text, 11, C.white, Enum.Font.GothamSemibold)
    name.Position = UDim2.fromOffset(13, 7)
    name.Size = UDim2.new(1, -85, 0, 20)

    local desc = label(row, description or "", 9, C.muted)
    desc.Position = UDim2.fromOffset(13, 29)
    desc.Size = UDim2.new(1, -85, 0, 17)

    local track = frame(row, UDim2.fromOffset(38, 20), UDim2.new(1, -54, 0.5, -10), C.panel3)
    corner(track, 20)

    local knob = frame(track, UDim2.fromOffset(14, 14), UDim2.fromOffset(3, 3), C.muted)
    corner(knob, 20)

    local hit = button(row, "", UDim2.fromOffset(55, 40), UDim2.new(1, -63, 0.5, -20))
    hit.BackgroundTransparency = 1
    hit.Text = ""

    local function update()
        TweenService:Create(track, TweenInfo.new(0.16), {
            BackgroundColor3 = enabled and C.cyan2 or C.panel3
        }):Play()
        TweenService:Create(knob, TweenInfo.new(0.16), {
            Position = enabled and UDim2.fromOffset(21, 3) or UDim2.fromOffset(3, 3),
            BackgroundColor3 = enabled and C.white or C.muted
        }):Play()
    end

    hit.Activated:Connect(function()
        enabled = not enabled
        Config[configKey] = enabled
        update()
        if callback then callback(enabled) end
    end)

    update()
    return row
end

local function slider(parent, text, minValue, maxValue, configKey, callback)
    local initial = Config[configKey] or minValue
    initial = math.clamp(initial, minValue, maxValue)

    local row = frame(parent, UDim2.new(1, -30, 0, 67), UDim2.new(), C.panel2)
    corner(row, 8)
    stroke(row, C.line, 0.5)

    local name = label(row, text, 11, C.white, Enum.Font.GothamSemibold)
    name.Position = UDim2.fromOffset(13, 7)
    name.Size = UDim2.fromOffset(200, 20)

    local valueText = label(row, tostring(math.floor(initial)), 10, C.cyan, Enum.Font.GothamBold)
    valueText.Position = UDim2.new(1, -65, 0, 7)
    valueText.Size = UDim2.fromOffset(50, 20)
    valueText.TextXAlignment = Enum.TextXAlignment.Right

    local bar = frame(row, UDim2.new(1, -26, 0, 5), UDim2.fromOffset(13, 46), C.panel3)
    corner(bar, 5)

    local ratio = (initial - minValue) / (maxValue - minValue)
    local fill = frame(bar, UDim2.new(ratio, 0, 1, 0), UDim2.new(), C.cyan)
    corner(fill, 5)

    local dot = frame(bar, UDim2.fromOffset(13, 13), UDim2.new(ratio, -6, 0.5, -6), C.white)
    corner(dot, 10)

    local drag = false

    local function setValue(x)
        local amount = math.clamp((x - bar.AbsolutePosition.X) / bar.AbsoluteSize.X, 0, 1)
        local value = math.floor(minValue + (maxValue - minValue) * amount)
        fill.Size = UDim2.new(amount, 0, 1, 0)
        dot.Position = UDim2.new(amount, -6, 0.5, -6)
        valueText.Text = tostring(value)
        Config[configKey] = value
        if callback then callback(value) end
    end

    bar.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch then
            drag = true
            setValue(input.Position.X)
        end
    end)

    UserInputService.InputChanged:Connect(function(input)
        if drag and (input.UserInputType == Enum.UserInputType.MouseMovement
            or input.UserInputType == Enum.UserInputType.Touch) then
            setValue(input.Position.X)
        end
    end)

    UserInputService.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 then
            drag = false
        end
    end)

    return row
end

local function colorRow(parent, text, configKey)
    local row = frame(parent, UDim2.new(1, -30, 0, 57), UDim2.new(), C.panel2)
    corner(row, 8)
    stroke(row, C.line, 0.5)

    local name = label(row, text, 11, C.white, Enum.Font.GothamSemibold)
    name.Position = UDim2.fromOffset(13, 7)
    name.Size = UDim2.new(1, -100, 0, 20)

    local sub = label(row, "Click to cycle presets", 9, C.muted)
    sub.Position = UDim2.fromOffset(13, 29)
    sub.Size = UDim2.new(1, -100, 0, 17)

    local swatch = frame(row, UDim2.fromOffset(50, 26), UDim2.new(1, -64, 0.5, -13), Config[configKey])
    corner(swatch, 6)
    stroke(swatch, C.line, 0.4)

    local hit = button(row, "", UDim2.new(1, 0, 1, 0), UDim2.new())
    hit.BackgroundTransparency = 1
    hit.Text = ""

    local presets = {
        Color3.fromRGB(0, 210, 255),      -- cyan
        Color3.fromRGB(255, 170, 0),      -- orange
        Color3.fromRGB(255, 50, 50),      -- red
        Color3.fromRGB(40, 220, 145),     -- green
        Color3.fromRGB(200, 100, 255),    -- purple
        Color3.fromRGB(255, 100, 200),    -- pink
        Color3.fromRGB(100, 255, 255),    -- aqua
        Color3.fromRGB(255, 255, 255),    -- white
    }
    local idx = 1
    for i, c in ipairs(presets) do
        if math.abs(c.R - Config[configKey].R) < 0.01
            and math.abs(c.G - Config[configKey].G) < 0.01
            and math.abs(c.B - Config[configKey].B) < 0.01 then
            idx = i
            break
        end
    end

    hit.Activated:Connect(function()
        idx = (idx % #presets) + 1
        local newColor = presets[idx]
        Config[configKey] = newColor
        swatch.BackgroundColor3 = newColor
    end)

    return row
end

-- ─────────────────────────────────────────────────────────────────
-- DASHBOARD PAGE
-- ─────────────────────────────────────────────────────────────────
local dash = pages.Dashboard

local welcome = card(dash, 150, "BRM5 ESP", "BLACKHAWK RESCUE MISSION 5  /  TACTICAL ESP SYSTEM")
welcome.BackgroundColor3 = C.panel2
gradient(welcome, Color3.fromRGB(14, 35, 54), Color3.fromRGB(9, 17, 29), 0)

frame(welcome, UDim2.new(1, -32, 0, 1), UDim2.fromOffset(16, 68), C.cyan2)
local heroTitle = label(welcome, "SYSTEM READY", 24, C.white, Enum.Font.GothamBlack)
heroTitle.Position = UDim2.fromOffset(18, 78)
heroTitle.Size = UDim2.new(1, -36, 0, 34)

local heroSub = label(welcome, "Toggle ESP elements on the Visuals page.", 10, C.muted)
heroSub.Position = UDim2.fromOffset(19, 113)
heroSub.Size = UDim2.new(1, -38, 0, 20)

local status = card(dash, 125, "SYSTEM STATUS", "LOCAL INTERFACE INFORMATION")

local statusRow = frame(status, UDim2.new(1, -30, 0, 65), UDim2.fromOffset(15, 53), C.panel2)
corner(statusRow, 8)

local statusLayout = Instance.new("UIListLayout")
statusLayout.FillDirection = Enum.FillDirection.Horizontal
statusLayout.Padding = UDim.new(0, 10)
statusLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
statusLayout.VerticalAlignment = Enum.VerticalAlignment.Center
statusLayout.Parent = statusRow

local function infoTile(titleText, value, accent)
    local f = frame(statusRow, UDim2.new(0.32, -8, 1, -10), UDim2.new(), C.panel3)
    corner(f, 9)
    stroke(f, C.line, 0.4)

    local t = label(f, titleText, 9, C.muted, Enum.Font.GothamBold)
    t.Position = UDim2.fromOffset(12, 10)
    t.Size = UDim2.new(1, -20, 0, 18)

    local v = label(f, value, 17, accent or C.white, Enum.Font.GothamBlack)
    v.Position = UDim2.fromOffset(12, 31)
    v.Size = UDim2.new(1, -20, 0, 27)

    return f, v
end

infoTile("INTERFACE", HAS_DRAWING and "FULL" or "HILITE", HAS_DRAWING and C.green or C.cyan)
infoTile("MODE", Config.ESPEnabled and "ON" or "OFF", Config.ESPEnabled and C.green or C.red)
local _, playersTileValue = infoTile("PLAYERS", #Players:GetPlayers() - 1, C.cyan)

-- Master toggles
section(dash, "MASTER CONTROLS")
toggle(dash, "Enable ESP", "Master switch — turns all ESP rendering on/off", "ESPEnabled", function(v)
    if not v then destroyAllESP() end
end)
toggle(dash, "Show NPCs (Male / Female)", "BRM5 NPCs use these model names", "ESPShowNPCs")
toggle(dash, "Show Players", "Other player characters", "ESPShowPlayers")
toggle(dash, "Hide Dead (HP <= 0)", "Skip models with 0 health", "ESPHideDead")

-- ─────────────────────────────────────────────────────────────────
-- VISUALS PAGE
-- ─────────────────────────────────────────────────────────────────
local visuals = pages.Visuals
section(visuals, "ESP ELEMENTS")
card(visuals, 65, "VISUAL COMPONENTS", "Toggle individual ESP features on/off.")

toggle(visuals, "Box", "Corner brackets or full outline", "ESPBox")
toggle(visuals, "Box Fill", "Semi-transparent fill inside the box", "ESPBoxFill")
toggle(visuals, "Skeleton", "Bone structure from Motor6D/Weld joints", "ESPSkeleton")
toggle(visuals, "Health Bar", "Vertical bar on the left side of the box", "ESPHealth")
toggle(visuals, "Health Segments", "4 segment dividers on health bar", "ESPHealthSegments")
toggle(visuals, "Name", "Model name above the box with backdrop", "ESPName")
toggle(visuals, "Distance", "Meters below the box", "ESPDistance")
toggle(visuals, "Tracer", "Line from screen edge to target", "ESPTracer")
toggle(visuals, "Highlight (Fallback)", "Engine Highlight — works if no Drawing API", "ESPHighlight")

section(visuals, "BOX STYLE")
toggle(visuals, "Corners Mode", "On = corner brackets, Off = full outline", "ESPBoxStyle", function(v)
    -- The toggle stores true/false but we need "Corners"/"Full"
    Config.ESPBoxStyle = v and "Corners" or "Full"
end)

section(visuals, "TRACER ORIGIN")
toggle(visuals, "Tracer from Bottom", "On = bottom center, Off = top center", "ESPTracerOrigin", function(v)
    Config.ESPTracerOrigin = v and "Bottom" or "Top"
end)

-- ─────────────────────────────────────────────────────────────────
-- COLORS PAGE
-- ─────────────────────────────────────────────────────────────────
local colors = pages.Colors
section(colors, "ENTITY COLORS")
card(colors, 65, "COLOR CONFIGURATION", "Click any swatch to cycle through color presets.")

colorRow(colors, "NPC Color", "ESPNPCColor")
colorRow(colors, "Player Color", "ESPPlayerColor")
colorRow(colors, "Health Color", "ESPHealthColor")
colorRow(colors, "Tracer Color", "ESPTracerColor")
colorRow(colors, "Default ESP Color", "ESPColor")

-- ─────────────────────────────────────────────────────────────────
-- RANGES PAGE
-- ─────────────────────────────────────────────────────────────────
local ranges = pages.Ranges
section(ranges, "VISIBILITY RANGE")
card(ranges, 65, "DISTANCE SETTINGS", "How far away ESP still renders.")

slider(ranges, "Max Distance (studs)", 100, 3000, "ESPMaxDistance")

section(ranges, "THICKNESS")
card(ranges, 65, "LINE THICKNESS", "Pixel thickness for ESP elements.")

slider(ranges, "Box Thickness", 1, 5, "ESPBoxThickness")
slider(ranges, "Skeleton Thickness", 1, 4, "ESPSkeletonThickness")
slider(ranges, "Health Width", 2, 8, "ESPHealthWidth")
slider(ranges, "Tracer Thickness", 1, 4, "ESPTracerThickness")
slider(ranges, "Name Size", 8, 20, "ESPNameSize")
slider(ranges, "Distance Size", 8, 16, "ESPDistanceSize")

-- ─────────────────────────────────────────────────────────────────
-- CONFIG PAGE
-- ─────────────────────────────────────────────────────────────────
local config_tab = pages.Config
section(config_tab, "CONFIG MANAGER")
card(config_tab, 65, "LOAD & SAVE PRESETS", "All ESP settings saved to JSON in your executor workspace.")

local cfg_scroll = Instance.new("ScrollingFrame")
cfg_scroll.Size = UDim2.new(1, -30, 0, 150)
cfg_scroll.BackgroundColor3 = C.bg
cfg_scroll.BorderSizePixel = 0
cfg_scroll.ScrollBarThickness = 3
cfg_scroll.ScrollBarImageColor3 = C.cyan
cfg_scroll.CanvasSize = UDim2.new(0, 0, 0, 0)
cfg_scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
cfg_scroll.Parent = config_tab
corner(cfg_scroll, 8)
stroke(cfg_scroll, C.line, 0.4)

local cfg_layout = Instance.new("UIListLayout")
cfg_layout.Padding = UDim.new(0, 6)
cfg_layout.Parent = cfg_scroll

local cfg_pad = Instance.new("UIPadding")
cfg_pad.PaddingTop = UDim.new(0, 6)
cfg_pad.PaddingLeft = UDim.new(0, 6)
cfg_pad.PaddingRight = UDim.new(0, 6)
cfg_pad.Parent = cfg_scroll

local cfg_rows = {}

local function rebuild_config_list()
    for _, r in ipairs(cfg_rows) do pcall(function() r:Destroy() end) end
    cfg_rows = {}
    local names = listConfigs()
    if #names == 0 then
        table.insert(names, "default")
    end
    for _, name in ipairs(names) do
        local row = frame(cfg_scroll, UDim2.new(1, 0, 0, 30), UDim2.new(), C.panel2)
        corner(row, 5)

        local lbl = label(row, name, 11, C.white, Enum.Font.GothamSemibold)
        lbl.Position = UDim2.fromOffset(10, 0)
        lbl.Size = UDim2.new(1, -90, 1, 0)

        local loadBtn = button(row, "LOAD", UDim2.fromOffset(60, 22), UDim2.new(1, -70, 0.5, -11))
        loadBtn.TextSize = 9
        loadBtn.Activated:Connect(function()
            loadConfig(name)
            rebuild_config_list()
        end)

        cfg_rows[#cfg_rows + 1] = row
    end
end

local cfg_input = Instance.new("TextBox")
cfg_input.Size = UDim2.new(1, -30, 0, 32)
cfg_input.Position = UDim2.new(0, 0, 0, 0)
cfg_input.BackgroundColor3 = C.bg
cfg_input.BorderSizePixel = 0
cfg_input.Text = ""
cfg_input.PlaceholderText = "new config name..."
cfg_input.PlaceholderColor3 = C.muted
cfg_input.TextColor3 = C.white
cfg_input.Font = Enum.Font.GothamMedium
cfg_input.TextSize = 11
cfg_input.ClearTextOnFocus = false
cfg_input.Parent = config_tab
corner(cfg_input, 6)
stroke(cfg_input, C.line, 0.4)

local cfg_btn_holder = frame(config_tab, UDim2.new(1, -30, 0, 40), UDim2.new(), C.bg)
cfg_btn_holder.BackgroundTransparency = 1

local saveBtn = button(cfg_btn_holder, "SAVE AS NEW", UDim2.new(0.5, -4, 1, 0), UDim2.new())
saveBtn.Activated:Connect(function()
    local name = (cfg_input.Text or ""):gsub("%s+", "")
    if name == "" then return end
    saveConfig(name)
    rebuild_config_list()
    cfg_input.Text = ""
end)

local overwriteBtn = button(cfg_btn_holder, "OVERWRITE DEFAULT", UDim2.new(0.5, -4, 1, 0), UDim2.new(0.5, 4, 0, 0))
overwriteBtn.Activated:Connect(function()
    saveConfig("default")
    rebuild_config_list()
end)

rebuild_config_list()

-- ─────────────────────────────────────────────────────────────────
-- SETTINGS PAGE
-- ─────────────────────────────────────────────────────────────────
local settings = pages.Settings
section(settings, "INTERFACE INFO")
card(settings, 65, "ABOUT", "CRYPTIX BRM5 ESP · v5.0")

local info_holder = frame(settings, UDim2.new(1, -30, 0, 180), UDim2.new(), C.panel2)
corner(info_holder, 9)
stroke(info_holder, C.line, 0.4)

local info_text = label(info_holder,
    "Drawing API: " .. tostring(HAS_DRAWING) .. "\n" ..
    "File API: " .. tostring(HAS_FILE) .. "\n" ..
    "Place ID: " .. tostring(game.PlaceId) .. "\n" ..
    "Config Folder: " .. CFG_FOLDER .. "\n\n" ..
    "RightShift = toggle panel\n" ..
    "RightCtrl = force rescan targets\n\n" ..
    "If Drawing API = false, ESP uses Highlight fallback:\n" ..
    "only colored outlines, no boxes or skeletons.",
    11, C.muted, Enum.Font.Gotham)
info_text.Position = UDim2.fromOffset(14, 12)
info_text.Size = UDim2.new(1, -28, 1, -24)
info_text.TextYAlignment = Enum.TextYAlignment.Top

local resetCard = card(settings, 95, "RESET INTERFACE", "Close and reopen the panel.")
local resetBtn = button(resetCard, "RESET UI", UDim2.fromOffset(110, 30), UDim2.new(1, -130, 0, 52))
resetBtn.Activated:Connect(function()
    for _, b in pairs(navButtons) do
        b.BackgroundColor3 = C.panel2
        b.TextColor3 = C.white
    end
    activePage = "Dashboard"
    for n, p in pairs(pages) do p.Visible = n == "Dashboard" end
    navButtons.Dashboard.BackgroundColor3 = C.panel3
    navButtons.Dashboard.TextColor3 = C.cyan
end)

local unloadCard = card(settings, 95, "UNLOAD", "Stop ESP and remove all drawings.")
local unloadBtn = button(unloadCard, "UNLOAD", UDim2.fromOffset(110, 30), UDim2.new(1, -130, 0, 52))
unloadBtn.TextColor3 = C.red
unloadBtn.Activated:Connect(function()
    if _genv.CRYPTIX_BRM5_V5_UNLOAD then
        _genv.CRYPTIX_BRM5_V5_UNLOAD()
    end
end)

-- ─────────────────────────────────────────────────────────────────
-- NAVIGATION
-- ─────────────────────────────────────────────────────────────────
local function showPage(name)
    if not pages[name] then return end
    activePage = name
    for pageName, page in pairs(pages) do
        page.Visible = pageName == name
    end
    for buttonName, b in pairs(navButtons) do
        local selected = buttonName == name
        b.BackgroundColor3 = selected and C.panel3 or C.panel2
        b.TextColor3 = selected and C.cyan or C.white
    end
end

for name, b in pairs(navButtons) do
    b.Activated:Connect(function()
        showPage(name)
    end)
end

showPage("Dashboard")

-- ─────────────────────────────────────────────────────────────────
-- WINDOW CONTROLS
-- ─────────────────────────────────────────────────────────────────
local visible = true

local function setVisible(value)
    visible = value
    main.Visible = value
end

minimize.Activated:Connect(function()
    setVisible(false)
end)

close.Activated:Connect(function()
    setVisible(false)
end)

UserInputService.InputBegan:Connect(function(input, processed)
    if processed then return end
    if input.KeyCode == Enum.KeyCode.RightShift then
        setVisible(not visible)
    end
    if input.KeyCode == Enum.KeyCode.RightControl then
        lastScan = 0
    end
end)

-- ─────────────────────────────────────────────────────────────────
-- MAIN LOOP
-- ─────────────────────────────────────────────────────────────────
RunService.RenderStepped:Connect(function(dt)
    if not _genv.CRYPTIX_BRM5_V5 then return end
    pcall(updateESP, dt)
    if playersTileValue then
        playersTileValue.Text = tostring(#Players:GetPlayers() - 1)
    end
end)

-- ─────────────────────────────────────────────────────────────────
-- UNLOAD
-- ─────────────────────────────────────────────────────────────────
_genv.CRYPTIX_BRM5_V5_UNLOAD = function()
    _genv.CRYPTIX_BRM5_V5 = false
    pcall(destroyAllESP)
    pcall(function() gui:Destroy() end)
    print("[CRYPTIX BRM5 v5.0] unloaded")
end

-- ─────────────────────────────────────────────────────────────────
-- OPENING ANIMATION
-- ─────────────────────────────────────────────────────────────────
main.Size = UDim2.fromOffset(1020, 630)
main.Position = UDim2.new(0.5, -510, 0.5, -315)
main.BackgroundTransparency = 0.1

TweenService:Create(main, TweenInfo.new(0.25, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
    Size = UDim2.fromOffset(1050, 660),
    Position = UDim2.new(0.5, -525, 0.5, -330),
    BackgroundTransparency = 0,
}):Play()

print("[CRYPTIX BRM5 v5.0] Tactical ESP Interface loaded — Drawing: " .. tostring(HAS_DRAWING))