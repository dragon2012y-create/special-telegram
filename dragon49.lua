--// UI สไตล์ Linoria ภาษาไทย (ทำตามรูป)
--// ฟังก์ชันที่ใช้งานได้: Crosshair, Color Correction, Bloom, Gun/Hand Chams, Visualize LocalPlayer
--// (ทั้งหมดเป็นเอฟเฟกต์บนจอของตัวเองเท่านั้น)

local repo = "https://raw.githubusercontent.com/violin-suzutsuki/LinoriaLib/main/"

--// แก้ปัญหา "กดอะไรไม่ได้" บนมือถือ:
--// Linoria ดั้งเดิมรับแค่ MouseButton1 แต่การแตะจอเป็น Touch จึงกดไม่ติด
--// เลยแพตช์ซอร์สให้นับ Touch เป็นการคลิกด้วย (ก่อน loadstring)
local UIS = game:GetService("UserInputService")
local env = (getgenv and getgenv()) or _G
env.__DragonTouchDown = false
UIS.InputBegan:Connect(function(i)
    if i.UserInputType == Enum.UserInputType.Touch then env.__DragonTouchDown = true end
end)
UIS.InputEnded:Connect(function(i)
    if i.UserInputType == Enum.UserInputType.Touch then env.__DragonTouchDown = false end
end)

-- รันซ้ำ: ปิดตัวเก่าก่อน ไม่ให้ลูปซ้อนกันจนแลค
if env.__DragonLibrary then pcall(function() env.__DragonLibrary:Unload() end) end

local function loadLinoria()
    local src = game:HttpGet(repo .. "Library.lua")
    local patched = src
    -- X.UserInputType == MouseButton1  ->  (… หรือ Touch)
    patched = patched:gsub("([%w_%.]+)%.UserInputType == Enum%.UserInputType%.MouseButton1", function(v)
        return "(" .. v .. ".UserInputType == Enum.UserInputType.MouseButton1 or "
            .. v .. ".UserInputType == Enum.UserInputType.Touch)"
    end)
    -- สไลเดอร์/ลากที่ใช้ IsMouseButtonPressed
    patched = patched:gsub("([%w_]+):IsMouseButtonPressed%(Enum%.UserInputType%.MouseButton1%)", function(v)
        return "(" .. v .. ":IsMouseButtonPressed(Enum.UserInputType.MouseButton1) or getgenv().__DragonTouchDown)"
    end)
    -- เคอร์เซอร์เมาส์ของ Linoria เป็นสีขาวเสมอ
    patched = patched:gsub("Cursor%.Color%s*=%s*Library%.AccentColor", "Cursor.Color = Color3.new(1, 1, 1)")
    local fn = loadstring(patched)
    if not fn then fn = loadstring(src) end   -- ถ้าแพตช์พัง ใช้ของเดิม
    return fn()
end

local Library = loadLinoria()
env.__DragonLibrary = Library

local Toggles = getgenv().Toggles or Library.Toggles
local Options = getgenv().Options or Library.Options

local Players          = game:GetService("Players")
local Lighting         = game:GetService("Lighting")
local RunService       = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local LocalPlayer = Players.LocalPlayer
local Camera      = workspace.CurrentCamera

-- ฟอนต์ที่แสดงภาษาไทยได้
Library.Font = Enum.Font.SourceSans

--------------------------------------------------
-- หน้าต่างหลัก
--------------------------------------------------
-- ปิดระบบลากของ Linoria ชั่วคราวตอนสร้างหน้าต่าง
-- (ไม่งั้นจะมี 2 ระบบลากแย่งกันตั้งตำแหน่ง -> UI เด้งไปมา)
local _origMakeDraggable = Library.MakeDraggable
Library.MakeDraggable = function() end

local Window = Library:CreateWindow({
    Title = "DRAGON HUB",
    Center = true,
    AutoShow = false,   -- ไม่โชว์ UI ตอนรัน ต้องเรียกเอง (แตะ 3 นิ้ว 2 ครั้ง)
    TabPadding = 8,
    MenuFadeTime = 0,
})

Library.MakeDraggable = _origMakeDraggable

--------------------------------------------------
-- ขยายขนาด UI (ปรับตัวเลขได้ที่ UI_SCALE: 1 = ขนาดเดิม, 1.25 = ใหญ่ขึ้น)
--------------------------------------------------
local UI_SCALE = 1.25
local uiScale = 1
local scaleObj
do
    local holder = Window.Holder
    if holder then
        local vpY = workspace.CurrentCamera.ViewportSize.Y
        -- กันไม่ให้สูงเกินจอ (หน้าต่างเดิมสูงประมาณ 600)
        uiScale = math.clamp(math.min(UI_SCALE, (vpY - 40) / 600), 0.6, 2)
        local s = Instance.new("UIScale")
        s.Name = "DRAGON_Scale"
        s.Scale = uiScale
        s.Parent = holder
        scaleObj = s
        -- ให้ขยาย/ย่อจากกึ่งกลางจอ (ไม่งั้นหน้าต่างจะเลื่อนไปมุมขวาล่าง)
        holder.AnchorPoint = Vector2.new(0.5, 0.5)
        holder.Position = UDim2.fromScale(0.5, 0.5)
    end
end

--------------------------------------------------
-- ลากย้ายหน้าต่าง (เมาส์ + นิ้ว) : ลากที่แถบชื่อด้านบน
--------------------------------------------------
do
    local holder = Window.Holder
    if not holder then return end
    local TITLE_H = 30
    local dragging, startInput, startPos, startMouse

    local function isPress(i)
        return i.UserInputType == Enum.UserInputType.MouseButton1
            or i.UserInputType == Enum.UserInputType.Touch
    end

    -- กันหน้าต่างหลุดขอบจอ
    local function clampPos(x, y)
        local par = holder.Parent
        local vp = (par and par:IsA("GuiBase2d")) and par.AbsoluteSize or workspace.CurrentCamera.ViewportSize
        local sz = holder.AbsoluteSize
        local ax, ay = holder.AnchorPoint.X, holder.AnchorPoint.Y
        x = math.clamp(x, sz.X * ax, math.max(sz.X * ax, vp.X - sz.X * (1 - ax)))
        y = math.clamp(y, sz.Y * ay, math.max(sz.Y * ay, vp.Y - sz.Y * (1 - ay)))
        return x, y
    end

    holder.InputBegan:Connect(function(i)
        if not isPress(i) or dragging then return end
        if Toggles.LockUI and Toggles.LockUI.Value then return end
        local rel = i.Position.Y - holder.AbsolutePosition.Y
        if rel > TITLE_H * uiScale then return end
        dragging, startInput = true, i
        -- เก็บตำแหน่งเป็นพิกเซลล้วน (ไม่ผสม Scale) จะได้ไม่กระโดดตอนเริ่มลาก
        local par = holder.Parent
        local origin = (par and par:IsA("GuiBase2d")) and par.AbsolutePosition or Vector2.zero
        local abs = holder.AbsolutePosition - origin + holder.AbsoluteSize * holder.AnchorPoint
        startPos = Vector2.new(abs.X, abs.Y)
        startMouse = Vector2.new(i.Position.X, i.Position.Y)
    end)

    UserInputService.InputChanged:Connect(function(i)
        if not dragging then return end
        if Toggles.LockUI and Toggles.LockUI.Value then dragging = false return end
        -- รับเฉพาะนิ้ว/เมาส์ตัวเดียวกับที่เริ่มลาก (กันนิ้วอื่นหรือเมาส์จำลองมาแทรก)
        if startInput.UserInputType == Enum.UserInputType.Touch then
            if i ~= startInput then return end
        elseif i.UserInputType ~= Enum.UserInputType.MouseMovement then
            return
        end
        local d = Vector2.new(i.Position.X, i.Position.Y) - startMouse
        local x, y = clampPos(startPos.X + d.X, startPos.Y + d.Y)
        holder.Position = UDim2.fromOffset(x, y)
    end)

    UserInputService.InputEnded:Connect(function(i)
        if not dragging then return end
        if i == startInput or i.UserInputType == Enum.UserInputType.MouseButton1 then
            dragging = false
        end
    end)
end

local Tabs = {
    Legit    = Window:AddTab("หน้าหลัก"),
    Visuals  = Window:AddTab("ภาพ"),
    Rage     = Window:AddTab("ความโกรธ"),
    Misc     = Window:AddTab("เบ็ดเตล็ด"),
    Settings = Window:AddTab("การตั้งค่า"),
}

--------------------------------------------------
-- ซ้ายบน : [อีเอสพีศัตรู | การตั้งค่าอีเอสพี]  (หน้าตา UI เท่านั้น)
--------------------------------------------------
local EspBox      = Tabs.Visuals:AddLeftTabbox()
local EnemyESP    = EspBox:AddTab("อีเอสพีศัตรู")
local ESPSettings = EspBox:AddTab("การตั้งค่าอีเอสพี")

EnemyESP:AddToggle("Nametags", { Text = "ป้ายชื่อ", Default = false })
    :AddColorPicker("NametagsColor", { Default = Color3.fromRGB(255, 255, 255), Title = "ป้ายชื่อ" })

EnemyESP:AddToggle("DisplayDistance", { Text = "แสดงระยะทาง", Default = false })

EnemyESP:AddToggle("Boxes", { Text = "กล่อง", Default = false })
    :AddColorPicker("BoxesColor", { Default = Color3.fromRGB(255, 255, 255), Title = "กล่อง" })
    :AddColorPicker("BoxesOutline", { Default = Color3.fromRGB(255, 255, 255), Title = "ขอบกล่อง" })

EnemyESP:AddToggle("Healthbars", { Text = "แถบสุขภาพ", Default = false })
    :AddColorPicker("HealthbarsColor", { Default = Color3.fromRGB(140, 170, 255), Title = "แถบสุขภาพ" })

EnemyESP:AddToggle("OffscreenArrows", { Text = "ลูกศรนอกจอ", Default = false })
    :AddColorPicker("OffscreenArrowsColor", { Default = Color3.fromRGB(255, 0, 255), Title = "ลูกศรนอกจอ" })

--------------------------------------------------
-- ซ้ายล่าง : [ท้องถิ่น | ศัตรู]
--------------------------------------------------
local ChamsBox = Tabs.Visuals:AddLeftTabbox()
local LocalTab = ChamsBox:AddTab("ท้องถิ่น")
local EnemyTab = ChamsBox:AddTab("ศัตรู")

LocalTab:AddToggle("GunChams", { Text = "กัน ชัมส์", Default = false })
    :AddColorPicker("GunChamsColor", { Default = Color3.fromRGB(110, 40, 255), Title = "กัน ชัมส์" })
LocalTab:AddSlider("GunChamsTransparency", {
    Text = "ความโปร่งใสของ Gun Chams", Default = 33, Min = 0, Max = 100, Rounding = 0, Suffix = "%",
})

LocalTab:AddToggle("HandChams", { Text = "จามมือ", Default = false })
    :AddColorPicker("HandChamsColor", { Default = Color3.fromRGB(80, 30, 255), Title = "จามมือ" })
LocalTab:AddSlider("HandChamsTransparency", {
    Text = "ความโปร่งใสของ Hand Chams", Default = 33, Min = 0, Max = 100, Rounding = 0, Suffix = "%",
})

LocalTab:AddToggle("VisualizeLocalPlayer", { Text = "เห็นภาพ LocalPlayer", Default = false })
    :AddColorPicker("VisualizeLocalPlayerColor", { Default = Color3.fromRGB(80, 30, 255), Title = "LocalPlayer" })
LocalTab:AddSlider("LocalPlayerTransparency", {
    Text = "ความโปร่งใสของ LocalPlayer", Default = 78, Min = 0, Max = 100, Rounding = 0, Suffix = "%",
})

LocalTab:AddToggle("UseCustomCharacterModel", { Text = "ใช้โมเดลตัวละครแบบกำหนดเอง", Default = false })
LocalTab:AddDropdown("SelectedCharacterModel", {
    Text = "โมเดลตัวละครที่เลือก",
    Values = { "เสื้อคลุม (กำหนดเอง)" },
    Default = 1,
    Multi = false,
})
LocalTab:AddSlider("CharacterModelTransparency", {
    Text = "ความโปร่งใสของโมเดลตัวละคร", Default = 0, Min = 0, Max = 100, Rounding = 0, Suffix = "%",
})

--------------------------------------------------
-- ขวาบน : ครอสแฮร์
--------------------------------------------------
local Crosshair = Tabs.Visuals:AddRightGroupbox("ครอสแฮร์")

Crosshair:AddToggle("EnableCrosshair", { Text = "เปิดใช้งาน Crosshair", Default = false })
    :AddColorPicker("CrosshairColor", { Default = Color3.fromRGB(140, 0, 255), Title = "Crosshair" })
Crosshair:AddToggle("AttachToMouse", { Text = "แนบไปกับเมาส์", Default = false })
Crosshair:AddToggle("ShowCrosshairDot", { Text = "แสดงจุดเล็ง", Default = false })
Crosshair:AddSlider("CrosshairSize", {
    Text = "ขนาดเป้าเล็ง", Default = 7, Min = 0, Max = 100, Rounding = 0, Suffix = "px",
})
Crosshair:AddSlider("CrosshairSpacing", {
    Text = "ระยะห่างของ Crosshair", Default = 2, Min = 0, Max = 20, Rounding = 0, Suffix = "px",
})

--------------------------------------------------
-- ขวาล่าง : [เรนเดอร์ | โลก]
--------------------------------------------------
local WorldBox  = Tabs.Visuals:AddRightTabbox()
local RenderTab = WorldBox:AddTab("เรนเดอร์")
local WorldTab  = WorldBox:AddTab("โลก")

RenderTab:AddToggle("ColorCorrection", { Text = "การแก้ไขสี", Default = false })
    :AddColorPicker("ColorCorrectionColor", { Default = Color3.fromRGB(170, 150, 220), Title = "การแก้ไขสี" })
RenderTab:AddSlider("Brightness", {
    Text = "ความสว่าง", Default = 0, Min = 0, Max = 100, Rounding = 0, Suffix = "%",
})
RenderTab:AddSlider("Contrast", {
    Text = "ตัดกัน", Default = 0, Min = 0, Max = 100, Rounding = 0, Suffix = "%",
})
RenderTab:AddSlider("Saturation", {
    Text = "ความอิ่มตัว", Default = 65, Min = 0, Max = 100, Rounding = 0, Suffix = "%",
})

RenderTab:AddToggle("Bloom", { Text = "บลูม", Default = false })
RenderTab:AddSlider("BloomIntensity", { Text = "ความเข้ม", Default = 12, Min = 0, Max = 40, Rounding = 0 })
RenderTab:AddSlider("BloomSize",      { Text = "ขนาด",     Default = 24, Min = 0, Max = 56, Rounding = 0 })
RenderTab:AddSlider("BloomThreshold", { Text = "เกณฑ์",    Default = 8,  Min = 0, Max = 40, Rounding = 0 })

--------------------------------------------------
-- แท็บ การตั้งค่า : ล็อก UI + ปรับขนาด UI
--------------------------------------------------
local UIGroup = Tabs.Settings:AddLeftGroupbox("ตั้งค่า UI")

-- แผ่นโปร่งใสคลุมแถบชื่อ เพื่อกันการลากย้ายของ Linoria ตอนล็อก
local lockOverlay = Instance.new("TextButton")
lockOverlay.Name = "DRAGON_LockOverlay"
lockOverlay.Size = UDim2.new(1, 0, 0, 26)
lockOverlay.BackgroundTransparency = 1
lockOverlay.Text = ""
lockOverlay.AutoButtonColor = false
lockOverlay.Active = true
lockOverlay.ZIndex = 1000
lockOverlay.Visible = false
if Window.Holder then lockOverlay.Parent = Window.Holder end

UIGroup:AddToggle("LockUI", { Text = "ล็อก UI (กันเผลอลากย้าย)", Default = false })
Toggles.LockUI:OnChanged(function()
    lockOverlay.Visible = Toggles.LockUI.Value
end)

UIGroup:AddSlider("UISize", {
    Text = "ขนาด UI", Default = uiScale, Min = 0.5, Max = 2, Rounding = 2, Suffix = "x",
})
Options.UISize:OnChanged(function()
    uiScale = Options.UISize.Value
    if scaleObj then scaleObj.Scale = uiScale end
end)

UIGroup:AddButton({
    Text = "รีเซ็ตขนาด / ตำแหน่ง",
    Func = function()
        Options.UISize:SetValue(1.25)
        if Window.Holder then Window.Holder.Position = UDim2.fromScale(0.5, 0.5) end
    end,
})

--==================================================
-- ฟังก์ชันการทำงาน
--==================================================
local connections, cleanups = {}, {}
local function connect(signal, fn)
    local c = signal:Connect(fn)
    table.insert(connections, c)
    return c
end

--------------------------------------------------
-- Crosshair (ใช้ Drawing API)
--------------------------------------------------
local lines = {}
for i = 1, 4 do
    local l = Drawing.new("Line")
    l.Thickness = 1.5
    l.Visible = false
    lines[i] = l
end
local dot = Drawing.new("Circle")
dot.Radius = 2
dot.Filled = true
dot.NumSides = 16
dot.Visible = false

connect(RunService.RenderStepped, function()
    if not Toggles.EnableCrosshair.Value then
        for _, l in ipairs(lines) do l.Visible = false end
        dot.Visible = false
        return
    end

    local center = Toggles.AttachToMouse.Value
        and UserInputService:GetMouseLocation()
        or (Camera.ViewportSize / 2)

    local size  = Options.CrosshairSize.Value
    local gap   = Options.CrosshairSpacing.Value
    local color = Options.CrosshairColor.Value

    local dirs = { Vector2.new(0, -1), Vector2.new(0, 1), Vector2.new(-1, 0), Vector2.new(1, 0) }
    for i, d in ipairs(dirs) do
        local l = lines[i]
        l.From = center + d * gap
        l.To   = center + d * (gap + size)
        l.Color = color
        l.Visible = size > 0
    end

    dot.Position = center
    dot.Color = color
    dot.Visible = Toggles.ShowCrosshairDot.Value
end)

table.insert(cleanups, function()
    for _, l in ipairs(lines) do l:Remove() end
    dot:Remove()
end)

--------------------------------------------------
-- Color Correction + Bloom (Lighting)
--------------------------------------------------
local cc = Instance.new("ColorCorrectionEffect")
cc.Name = "UI_ColorCorrection"
cc.Parent = Lighting

local bloom = Instance.new("BloomEffect")
bloom.Name = "UI_Bloom"
bloom.Parent = Lighting

local function updateRender()
    cc.Enabled = Toggles.ColorCorrection.Value
    cc.Brightness = Options.Brightness.Value / 100
    cc.Contrast   = Options.Contrast.Value / 100
    cc.Saturation = Options.Saturation.Value / 100
    cc.TintColor  = Options.ColorCorrectionColor.Value

    bloom.Enabled   = Toggles.Bloom.Value
    bloom.Intensity = Options.BloomIntensity.Value / 10
    bloom.Size      = Options.BloomSize.Value
    bloom.Threshold = Options.BloomThreshold.Value / 10
end

for _, id in ipairs({ "ColorCorrection", "Bloom" }) do
    Toggles[id]:OnChanged(updateRender)
end
for _, id in ipairs({ "Brightness", "Contrast", "Saturation", "ColorCorrectionColor",
                      "BloomIntensity", "BloomSize", "BloomThreshold" }) do
    Options[id]:OnChanged(updateRender)
end
updateRender()

table.insert(cleanups, function()
    cc:Destroy()
    bloom:Destroy()
end)

--------------------------------------------------
-- Gun Chams / Hand Chams (viewmodel ของตัวเองบน Camera)
--------------------------------------------------
local original = setmetatable({}, { __mode = "k" })

local function isHandPart(part)
    local m = part:FindFirstAncestorWhichIsA("Model")
    while m do
        if m.Name:lower():find("arm") or m.Name:lower():find("hand") then return true end
        m = m:FindFirstAncestorWhichIsA("Model")
    end
    return false
end

local function paint(part, enabled, color, transparency)
    if enabled then
        if not original[part] then
            original[part] = { part.Material, part.Color, part.Transparency }
        end
        part.Material = Enum.Material.ForceField
        part.Color = color
        part.Transparency = transparency
    elseif original[part] then
        local o = original[part]
        part.Material, part.Color, part.Transparency = o[1], o[2], o[3]
        original[part] = nil
    end
end

local nextChams = 0
connect(RunService.Heartbeat, function()
    -- ไม่ได้เปิด Chams และไม่มีอะไรต้องคืนค่า = ไม่ต้องสแกน
    if not (Toggles.GunChams.Value or Toggles.HandChams.Value or next(original)) then return end
    -- สแกนทุก 0.2 วินาทีพอ ไม่ต้องทุกเฟรม
    local now = os.clock()
    if now < nextChams then return end
    nextChams = now + 0.2
    for _, obj in ipairs(Camera:GetDescendants()) do
        if obj:IsA("BasePart") and obj.Name ~= "HumanoidRootPart" then
            if isHandPart(obj) then
                paint(obj, Toggles.HandChams.Value,
                    Options.HandChamsColor.Value, Options.HandChamsTransparency.Value / 100)
            else
                paint(obj, Toggles.GunChams.Value,
                    Options.GunChamsColor.Value, Options.GunChamsTransparency.Value / 100)
            end
        end
    end
end)

table.insert(cleanups, function()
    for part, o in pairs(original) do
        if part and part.Parent then
            part.Material, part.Color, part.Transparency = o[1], o[2], o[3]
        end
    end
end)

--------------------------------------------------
-- Visualize LocalPlayer (Highlight บนตัวละครตัวเอง)
--------------------------------------------------
local hl = Instance.new("Highlight")
hl.Name = "UI_LocalHighlight"
hl.DepthMode = Enum.HighlightDepthMode.Occluded
hl.OutlineTransparency = 1

connect(RunService.RenderStepped, function()
    local char = LocalPlayer.Character
    if Toggles.VisualizeLocalPlayer.Value and char then
        hl.Adornee = char
        hl.Parent = char
        hl.FillColor = Options.VisualizeLocalPlayerColor.Value
        hl.FillTransparency = Options.LocalPlayerTransparency.Value / 100
        hl.Enabled = true
    else
        hl.Enabled = false
    end
end)
table.insert(cleanups, function() hl:Destroy() end)

--------------------------------------------------
-- แท็บ หน้าหลัก : วิ่งเร็ว (ปรับความเร็วได้ไม่จำกัด พิมพ์เป็นตัวเลข)
--------------------------------------------------
local RunGroup = Tabs.Legit:AddLeftGroupbox("วิ่งเร็ว⚡")

RunGroup:AddToggle("RunFast", { Text = "วิ่งเร็ว⚡", Default = false })
RunGroup:AddInput("RunSpeed", {
    Default = "50",
    Numeric = true,          -- พิมพ์ได้เฉพาะตัวเลข
    Finished = true,         -- ค่าใหม่มีผลเมื่อกด Enter / แตะนอกช่อง
    Text = "ความเร็ว (พิมพ์ตัวเลขได้ไม่จำกัด)",
    Placeholder = "พิมพ์ตัวเลข",
})

do
    local original = nil

    local function getHum()
        local ch = LocalPlayer.Character
        return ch and ch:FindFirstChildOfClass("Humanoid")
    end

    -- ย้ำค่าความเร็วทุกเฟรม กันเกมรีเซ็ตกลับ ปิดสวิตช์แล้วคืนค่าเดิม
    connect(RunService.Heartbeat, function()
        local hum = getHum()
        if not hum then return end
        if Toggles.RunFast.Value then
            local n = tonumber(Options.RunSpeed.Value)
            if n and n == n and n ~= math.huge and n >= 0 then
                if not original then original = hum.WalkSpeed end
                if hum.WalkSpeed ~= n then hum.WalkSpeed = n end
            end
        elseif original then
            hum.WalkSpeed = original
            original = nil
        end
    end)

    connect(LocalPlayer.CharacterAdded, function() original = nil end)

    table.insert(cleanups, function()
        local hum = getHum()
        if hum and original then hum.WalkSpeed = original end
        original = nil
    end)
end

--------------------------------------------------
-- แท็บ หน้าหลัก : เดินทะลุ🧱
--------------------------------------------------
local ClipGroup = Tabs.Legit:AddLeftGroupbox("เดินทะลุ🧱")
ClipGroup:AddToggle("Noclip", { Text = "เดินทะลุ🧱", Default = false })

do
    local changed = {}   -- ชิ้นส่วนที่เราปิดการชนไว้ (ใช้คืนค่าตอนปิด)

    local function restore()
        for part in pairs(changed) do
            if part.Parent then part.CanCollide = true end
        end
        table.clear(changed)
    end

    -- ต้องย้ำทุกเฟรมก่อนคำนวณฟิสิกส์ เพราะ Humanoid เปิดการชนกลับเอง
    connect(RunService.Stepped, function()
        if not Toggles.Noclip.Value then
            if next(changed) then restore() end
            return
        end
        local char = LocalPlayer.Character
        if not char then return end
        for _, part in ipairs(char:GetDescendants()) do
            if part:IsA("BasePart") and part.CanCollide then
                changed[part] = true
                part.CanCollide = false
            end
        end
    end)

    connect(LocalPlayer.CharacterAdded, function() table.clear(changed) end)
    table.insert(cleanups, restore)
end

--------------------------------------------------
-- แท็บ หน้าหลัก : กระโดดไม่จำกัด⚡
--------------------------------------------------
local JumpGroup = Tabs.Legit:AddLeftGroupbox("กระโดดไม่จำกัด⚡")
JumpGroup:AddToggle("InfiniteJump", { Text = "กระโดดไม่จำกัด⚡", Default = false })

do
    local lastJump = 0

    -- กดปุ่มกระโดดกลางอากาศก็กระโดดต่อได้
    connect(UserInputService.JumpRequest, function()
        if not Toggles.InfiniteJump.Value then return end
        local now = os.clock()
        if now - lastJump < 0.2 then return end   -- กันยิงรัวตอนกดปุ่มค้าง
        local char = LocalPlayer.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if not hum or hum.Health <= 0 then return end
        lastJump = now
        hum:ChangeState(Enum.HumanoidStateType.Jumping)
    end)
end

--------------------------------------------------
-- แท็บ หน้าหลัก : บิน🦸🏻 (ปรับความเร็วได้ไม่จำกัด พิมพ์เป็นตัวเลข)
--   ดันจอยไปข้างหน้า = บินไปทางที่กล้องมอง (เงยกล้องขึ้นก็บินขึ้น ก้มก็บินลง)
--   ปุ่มกระโดด/Space = ลอยขึ้น   LeftControl = ลดลง (คีย์บอร์ด)
--------------------------------------------------
local FlyGroup = Tabs.Legit:AddLeftGroupbox("บิน🦸🏻")

FlyGroup:AddToggle("Fly", { Text = "บิน🦸🏻", Default = false })
FlyGroup:AddInput("FlySpeed", {
    Default = "50",
    Numeric = true,          -- พิมพ์ได้เฉพาะตัวเลข
    Finished = true,         -- ค่าใหม่มีผลเมื่อกด Enter / แตะนอกช่อง
    Text = "ความเร็วบิน (พิมพ์ตัวเลขได้ไม่จำกัด)",
    Placeholder = "พิมพ์ตัวเลข",
})

do
    local bv, bg, flying = nil, nil, false
    local MAX_SPEED = 1e7    -- กันฟิสิกส์พังถ้าพิมพ์เลขใหญ่เกินจริง (ปกติไม่มีทางถึง)

    local function getParts()
        local ch = LocalPlayer.Character
        local hum = ch and ch:FindFirstChildOfClass("Humanoid")
        local hrp = ch and ch:FindFirstChild("HumanoidRootPart")
        if hum and hrp and hum.Health > 0 then return hum, hrp end
        return nil, nil
    end

    local function stopFly()
        flying = false
        if bv then bv:Destroy() bv = nil end
        if bg then bg:Destroy() bg = nil end
        local hum = getParts()
        if hum then hum.PlatformStand = false end
    end

    local function startFly(hum, hrp)
        flying = true
        bv = Instance.new("BodyVelocity")
        bv.MaxForce = Vector3.new(1e9, 1e9, 1e9)
        bv.Velocity = Vector3.zero
        bv.Parent = hrp
        bg = Instance.new("BodyGyro")
        bg.MaxTorque = Vector3.new(1e9, 1e9, 1e9)
        bg.P = 9e4
        bg.CFrame = hrp.CFrame
        bg.Parent = hrp
        hum.PlatformStand = true      -- ปิดท่าเดิน ลอยตัวนิ่ง ๆ
    end

    connect(RunService.RenderStepped, function()
        local hum, hrp = getParts()
        if not Toggles.Fly.Value or not hum then
            if flying then stopFly() end
            return
        end
        -- เริ่มบิน (หรือเริ่มใหม่หลังเกิดใหม่ที่ตัวเก่าหาย)
        if not flying or not bv or bv.Parent ~= hrp then
            stopFly()
            startFly(hum, hrp)
        end

        local n = tonumber(Options.FlySpeed.Value)
        if not n or n ~= n or n < 0 then n = 0 end
        if n > MAX_SPEED then n = MAX_SPEED end

        local cam = workspace.CurrentCamera
        local look = cam.CFrame.LookVector
        local flat = Vector3.new(look.X, 0, look.Z)
        flat = (flat.Magnitude > 0.001) and flat.Unit or Vector3.zero

        local vel = Vector3.zero
        local move = hum.MoveDirection              -- ทิศที่ดันจอยสติ๊ก/WASD
        if move.Magnitude > 0.01 then
            local fwd = move:Dot(flat)              -- + ไปข้างหน้า, - ถอยหลัง
            vel = (move - flat * fwd) + look * fwd  -- ข้าง = ตามที่ดัน, หน้า/หลัง = ตามที่กล้องมอง
        end
        local up = 0
        if UserInputService:IsKeyDown(Enum.KeyCode.Space) or hum.Jump then up += 1 end
        if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then up -= 1 end
        vel = vel + Vector3.new(0, up, 0)
        if vel.Magnitude > 1 then vel = vel.Unit end

        bv.Velocity = vel * n
        if flat.Magnitude > 0 then
            bg.CFrame = CFrame.new(hrp.Position, hrp.Position + flat)   -- หันหน้าไปทางกล้อง
        end
    end)

    connect(LocalPlayer.CharacterAdded, function() bv, bg, flying = nil, nil, false end)
    table.insert(cleanups, stopFly)
end

--------------------------------------------------
-- แท็บ หน้าหลัก : กระโดดสูง⚡ (ปรับความสูงได้ไม่จำกัด พิมพ์เป็นตัวเลข)
--   ตัวเลข = ความสูงกระโดดเป็นสตั๊ด (ปกติของเกมอยู่ราว 7)
--------------------------------------------------
local HighJumpGroup = Tabs.Legit:AddLeftGroupbox("กระโดดสูง⚡")

HighJumpGroup:AddToggle("HighJump", { Text = "กระโดดสูง⚡", Default = false })
HighJumpGroup:AddInput("JumpHeight", {
    Default = "50",
    Numeric = true,          -- พิมพ์ได้เฉพาะตัวเลข
    Finished = true,         -- ค่าใหม่มีผลเมื่อกด Enter / แตะนอกช่อง
    Text = "ความสูง (พิมพ์ตัวเลขได้ไม่จำกัด)",
    Placeholder = "พิมพ์ตัวเลข",
})

do
    local orig = nil          -- ค่าเดิมของตัวละคร ไว้คืนตอนปิด
    local MAX_HEIGHT = 1e6    -- กันฟิสิกส์พังถ้าพิมพ์เลขใหญ่เกินจริง

    local function getHum()
        local ch = LocalPlayer.Character
        return ch and ch:FindFirstChildOfClass("Humanoid")
    end

    local function restore(hum)
        if hum and orig then
            hum.UseJumpPower = orig.use
            hum.JumpHeight = orig.height
            hum.JumpPower = orig.power
        end
        orig = nil
    end

    -- ย้ำค่าทุกเฟรม กันเกมรีเซ็ตกลับ ปิดสวิตช์แล้วคืนค่าเดิม
    connect(RunService.Heartbeat, function()
        local hum = getHum()
        if not hum then return end
        if Toggles.HighJump.Value then
            local n = tonumber(Options.JumpHeight.Value)
            if n and n == n and n >= 0 then
                if n > MAX_HEIGHT then n = MAX_HEIGHT end
                if not orig then
                    orig = { use = hum.UseJumpPower, height = hum.JumpHeight, power = hum.JumpPower }
                end
                if hum.UseJumpPower then hum.UseJumpPower = false end
                if hum.JumpHeight ~= n then hum.JumpHeight = n end
            end
        elseif orig then
            restore(hum)
        end
    end)

    connect(LocalPlayer.CharacterAdded, function() orig = nil end)
    table.insert(cleanups, function() restore(getHum()) end)
end

--------------------------------------------------
-- แตะ 3 นิ้ว 2 ครั้ง เพื่อเปิด/ปิดเมนู (มือถือ)
--   ต้องวาง 3 นิ้ว "พร้อมกัน" แล้วยกออกเร็ว ๆ ถึงจะนับ 1 ครั้ง
--   ใช้ได้ขณะเดิน: นิ้วที่ค้างจอยสติ๊กไม่นับ (แตะ 3 นิ้วใหม่ หรือ 2 นิ้วใหม่ + นิ้วเดิน)
--------------------------------------------------
local REQUIRED_FINGERS = 3
local REQUIRED_TAPS    = 2
local SIMUL_WINDOW     = 0.2   -- 3 นิ้วต้องลงจอห่างกันไม่เกินกี่วินาที
local MAX_HOLD         = 0.5   -- แตะค้างได้นานสุดกี่วินาที (นานกว่านี้ไม่นับ)
local TAP_GAP          = 1.0   -- แตะครั้งที่ 2 ต้องตามมาภายในกี่วินาที

local live = {}      -- นิ้วที่แตะจออยู่ตอนนี้ (รวมนิ้วที่ค้างจอยสติ๊ก)
local owner = {}     -- นิ้ว -> กลุ่มแตะที่นิ้วนั้นอยู่
local burst = nil    -- กลุ่มนิ้วที่ลงพร้อมกัน (ไม่นับนิ้วที่ค้างอยู่ก่อน เช่นนิ้วเดิน)
local tapCount, lastTap = 0, 0

local function liveCount()
    local n = 0
    for input in pairs(live) do
        if input.UserInputState == Enum.UserInputState.End
            or input.UserInputState == Enum.UserInputState.Cancel then
            live[input] = nil
        else
            n += 1
        end
    end
    return n
end

-- ครบเงื่อนไข: นิ้วใหม่ 3 นิ้ว หรือ นิ้วค้างอยู่ 1 (เช่นจอยสติ๊ก) + นิ้วใหม่ 2 นิ้ว
local function qualified(b)
    return b.new == REQUIRED_FINGERS or (b.held >= 1 and b.new == REQUIRED_FINGERS - 1)
end

connect(UserInputService.InputBegan, function(input)
    if input.UserInputType ~= Enum.UserInputType.Touch then return end
    local now = os.clock()
    local held = liveCount()          -- นิ้วที่ลงจออยู่ก่อนหน้านิ้วนี้
    live[input] = true

    if not burst or now - burst.start > SIMUL_WINDOW then
        burst = { start = now, held = held, new = 0, set = {}, left = 0 }
    end
    burst.new += 1
    burst.set[input] = true
    burst.left += 1
    owner[input] = burst

    -- แตะครั้งที่ 2: สั่งเปิด/ปิดเมนูทันทีที่นิ้วลงครบ ไม่รอยกนิ้ว
    if tapCount == 1 and not burst.fired and qualified(burst)
        and now - lastTap <= TAP_GAP then
        burst.fired = true
        tapCount = 0
        Library:Toggle()
    end
end)

connect(UserInputService.InputEnded, function(input)
    if input.UserInputType ~= Enum.UserInputType.Touch then return end
    live[input] = nil
    local b = owner[input]
    owner[input] = nil
    if not b then return end          -- นิ้วค้างจอยสติ๊กยกขึ้น ไม่เกี่ยว
    b.left -= 1
    if b.left > 0 then return end     -- รอให้นิ้วในกลุ่มยกครบก่อน

    local now = os.clock()
    if burst == b then burst = nil end
    if b.fired then return end

    if not (qualified(b) and (now - b.start) <= MAX_HOLD) then
        tapCount = 0
        return
    end

    if now - lastTap > TAP_GAP then tapCount = 0 end
    lastTap = now
    tapCount += 1

    if tapCount >= REQUIRED_TAPS then
        tapCount = 0
        Library:Toggle()
    end
end)

--------------------------------------------------
-- เก็บกวาดตอนปิดสคริปต์
--------------------------------------------------
Library:OnUnload(function()
    for _, c in ipairs(connections) do c:Disconnect() end
    for _, f in ipairs(cleanups) do pcall(f) end
end)
