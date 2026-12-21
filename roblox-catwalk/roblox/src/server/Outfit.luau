--!strict
-- Outfit.luau — avatar trình diễn + bảng giá. Mesh tĩnh: trượt + nhún + xoay (KHÔNG walk anim).
-- Đồ OFFSALE/LIMITED/NO_PRICE KHÔNG tính 0, hiển thị trạng thái thật.

local Config = require(script.Parent.Config)
local Util = require(script.Parent.Util)

local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")

local C = Config.Colors
local S = Config.Stage
local A = Config.Avatar

local Outfit = {}
local root: Folder? = nil
local model: Model? = nil
local hum: Humanoid? = nil
local primary: BasePart? = nil
local nameTag: BillboardGui? = nil
local priceBoard: SurfaceGui? = nil
local priceLabels: {TextLabel} = {}
local totalLabel: TextLabel? = nil

local STATUS_LABEL: {[string]: string} = {
OFFSALE = "Off-sale", LIMITED = "Limited (r)", LIMITED_NO_PRICE = "Limited",
NO_PRICE = "khong gia", API_BLOCKED = "can cookie", API_ERROR = "loi API",
}

local function ensureRoot(ws: Workspace)
if root and root.Parent then return end
root = Instance.new("Folder"); root.Name = "CatwalkPerformer"; root.Parent = ws
end

-- tạo dummy humanoid với màu da/tóc theo bodyColors từ relay ([[r,g,b],...])
local function buildDummy(colors: {any}?): (Model, Humanoid, BasePart)
local m = Instance.new("Model"); m.Name = "Star"
local r1 = Instance.new("Part"); r1.Name = "HumanoidRootPart"; r1.Size = Vector3.new(2, 2, 1); r1.Transparency = 1; r1.Anchored = false; r1.CanCollide = false
r1.CFrame = CFrame.new(0, 3, S.RunwayStartZ); r1.Parent = m
local head = Instance.new("Part"); head.Name = "Head"; head.Size = Vector3.new(2, 1, 1); head.Shape = Enum.PartType.Ball
head.CFrame = CFrame.new(0, 6.5, S.RunwayStartZ); head.Parent = m
local torso = Instance.new("Part"); torso.Name = "Torso"; torso.Size = Vector3.new(2, 2, 1)
torso.CFrame = CFrame.new(0, 4.5, S.RunwayStartZ); torso.Parent = m
for _, nm in { "Left Arm", "Right Arm", "Left Leg", "Right Leg" } do
local l = Instance.new("Part"); l.Name = nm; l.Size = Vector3.new(1, 2, 1); l.Transparency = 0.35
l.CFrame = CFrame.new(0, 3, S.RunwayStartZ) * CFrame.new(if nm:find("Arm") then 1.5 else 0.5, if nm:find("Arm") then 0.5 else -2, 0)
l.Parent = m
end
for _, pair in { {"HumanoidRootPart", "Torso"}, {"Torso", "Head"} } do
local w = Instance.new("WeldConstraint"); w.Part0 = m:FindFirstChild(pair[1]) :: BasePart; w.Part1 = m:FindFirstChild(pair[2]) :: BasePart; w.Parent = w.Part1
end
local h = Instance.new("Humanoid"); h.Health = 100; h.DisplayNameType = Enum.DisplayNameType.Custom; h.BreakJointsOnDeath = false; h.Parent = m
-- áp bodyColors (Head, Torso, Left/Right Arm, Left/Right Leg)
local skin = Color3.fromRGB(255, 204, 153)
if colors then
local c0 = colors[1]
if typeof(c0) == "table" and #c0 >= 3 then skin = Color3.fromRGB(math.floor(c0[1]), math.floor(c0[2]), math.floor(c0[3])) end
end
for _, nm in { "Head", "Torso", "Left Arm", "Right Arm", "Left Leg", "Right Leg" } do
local p = m:FindFirstChild(nm) :: BasePart?
if p then p.Color = skin; p.Material = Enum.Material.SmoothPlastic end
end
if colors and colors[2] and typeof(colors[2]) == "table" and #colors[2] >= 3 then
(m:FindFirstChild("Head") :: BasePart).Color = Color3.fromRGB(math.floor(colors[2][1]), math.floor(colors[2][2]), math.floor(colors[2][3]))
end
m.PrimaryPart = r1
m:PivotTo(CFrame.new(0, 3, S.RunwayStartZ) * CFrame.Angles(0, math.pi, 0))
m.Parent = root
return m, h, r1
end

-- biển tên nổi trên đầu (không che model)
local function makeNameTag(part: BasePart)
local bg = Instance.new("BillboardGui")
bg.Adornee = part; bg.StudsOffset = Config.NameTag.Offset
bg.Size = UDim2.fromScale(9, 2.2); bg.AlwaysOnTop = true
local f = Instance.new("Frame"); f.Size = UDim2.fromScale(1, 1); f.BackgroundColor3 = Color3.fromRGB(10, 12, 28); f.BackgroundTransparency = 0.25; f.BorderSizePixel = 0; f.Parent = bg
Instance.new("UICorner", f).CornerRadius = UDim.new(0, 12)
local st = Instance.new("UIStroke", f); st.Color = C.HeavenGold; st.Transparency = 0.4; st.Thickness = 2
local lay = Instance.new("UIListLayout", f); lay.HorizontalAlignment = Enum.HorizontalAlignment.Center; lay.SortOrder = Enum.SortOrder.LayoutOrder
local name = Instance.new("TextLabel"); name.Name = "Name"; name.BackgroundTransparency = 1; name.Size = UDim2.new(1, -16, 0, 46); name.Font = Enum.Font.GothamBlack; name.TextSize = Config.NameTag.TextSize; name.TextColor3 = C.NameTag; name.Text = ""; name.Parent = f
local sub = Instance.new("TextLabel"); sub.Name = "Sub"; sub.BackgroundTransparency = 1; sub.Size = UDim2.new(1, -16, 0, 34); sub.Font = Enum.Font.GothamBold; sub.TextSize = Config.NameTag.SubTextSize; sub.TextColor3 = C.HeavenGold; sub.Text = ""; sub.Parent = f
bg.Parent = part
return bg
end

-- bảng giá đứng bên phải avatar (nằm trong khung dọc, không đè model)
local function makePriceBoard(): SurfaceGui
local boardPart = Util.anchorPart({ name = "BoardAnchor", size = Vector3.new(0.4, 7, 4),
cframe = CFrame.new(S.RunwayWidth / 2 + 3.2, 4.5, S.RunwayEndZ), color = C.RockDark, transparency = 1, parent = root })
local sg = Instance.new("SurfaceGui"); sg.Face = Enum.NormalId.Right; sg.AlwaysOnTop = true
sg.CanvasSize = Vector2.new(360, 640); sg.AbsoluteSize = Vector2.new(240, 430)
sg.Parent = boardPart
local bgf = Instance.new("Frame", sg :: any); bgf.Name = "BG"
bgf.Size = UDim2.fromScale(1, 1); bgf.BackgroundColor3 = Color3.fromRGB(10, 12, 28); bgf.BackgroundTransparency = 0.15; bgf.BorderSizePixel = 0
Instance.new("UICorner", bgf).CornerRadius = UDim.new(0, 16)
local stroke = Instance.new("UIStroke", bgf); stroke.Color = C.RunwayEdge; stroke.Transparency = 0.5
local title = Instance.new("TextLabel", bgf :: any); title.Name = "Title"
title.Size = UDim2.new(1, -16, 0, 40); title.Position = UDim2.new(0, 8, 0, 6); title.BackgroundTransparency = 1
title.Font = Enum.Font.GothamBlack; title.TextSize = 26; title.TextXAlignment = Enum.TextXAlignment.Left; title.TextColor3 = C.NameTag; title.Text = "OUTFIT"
priceLabels = {}
for i = 1, 8 do
local row = Instance.new("TextLabel", bgf :: any); row.Name = "Row" .. i
row.Size = UDim2.new(1, -16, 0, 44); row.Position = UDim2.new(0, 8, 0, 50 + (i - 1) * 46)
row.BackgroundTransparency = 1; row.Font = Enum.Font.GothamMedium; row.TextSize = 19
row.TextXAlignment = Enum.TextXAlignment.Left; row.TextColor3 = Color3.fromRGB(220, 225, 245); row.Text = ""
table.insert(priceLabels, row)
end
totalLabel = Instance.new("TextLabel", bgf :: any); totalLabel.Name = "Total"
totalLabel.Size = UDim2.new(1, -16, 0, 56); totalLabel.Position = UDim2.new(0, 8, 1, -64)
totalLabel.BackgroundTransparency = 1; totalLabel.Font = Enum.Font.GothamBlack; totalLabel.TextSize = 30
totalLabel.TextColor3 = C.PriceOk; totalLabel.Text = ""
return sg
end

-------------------------------------------------------------------- API
function Outfit.setup(workspace: Workspace)
ensureRoot(workspace)
local m, h, p = buildDummy(nil)
model, hum, primary = m, h, p
nameTag = makeNameTag(primary)
makePriceBoard()
model:SetAttribute("Visible", false)
for _, d in model:GetDescendants() do
if d:IsA("BasePart") and d.Name ~= "HumanoidRootPart" then d.Transparency = 1 end
end
end

function Outfit.show(turn: any)
ensureRoot(game:GetService("Workspace"))
if not model or not model.Parent then
local m, h, p = buildDummy(turn.colors)
model, hum, primary = m, h, p
nameTag = makeNameTag(p)
end
-- hiện thân
for _, d in model:GetDescendants() do
if d:IsA("BasePart") then
if d.Name == "HumanoidRootPart" then d.Transparency = 1
else d.Transparency = if d.Name:find("Arm") or d.Name:find("Leg") then 0.35 else 0 end
end
end
primary = model.PrimaryPart or primary
hum = hum or model:FindFirstChildOfClass("Humanoid")
-- tên + số món
(nameTag:WaitForChild("Card") or nameTag:FindFirstChildWhichIsA("Frame")) -- frame nằm trực tiếp dưới bg
local f = nameTag:FindFirstChildOfClass("Frame")
f.Children[1].Text = string.sub(turn.name or "?", 1, 20)
f.Children[2].Text = ("%d mon do"):format(#(turn.assets or {}))
-- nếu có ảnh avatar thumbnail thì ghim thêm vào phía sau đầu (Sprite trong Billboard)
local existing = nameTag:FindFirstChild("AvatarPic")
if existing then existing:Destroy() end
if turn.image and turn.image ~= "" then
local sp = Instance.new("ImageLabel"); sp.Name = "AvatarPic"
sp.Size = UDim2.fromScale(0.34, 0.34); sp.Position = UDim2.new(0.5, 0, 0, -70) -- trên đầu, không che model
sp.AnchorPoint = Vector2.new(0.5, 0); sp.BackgroundTransparency = 1
sp.Image = turn.image; sp.ScaleType = Enum.ScaleType.Fit
local ic = Instance.new("UICorner", sp); ic.CornerRadius = UDim.new(1, 0)
sp.Parent = nameTag
end
-- bảng giá từng vật phẩm
for i, lbl in priceLabels do
local a = (turn.assets or {})[i]
if a then
local right
if typeof(a.price) == "number" then
right = ("%d R$"):format(a.price)
lbl.TextColor3 = C.PriceOk
else
right = STATUS_LABEL[a.status or "?"] or (a.status or "?")
lbl.TextColor3 = C.PriceUnknown
end
lbl.Text = ("%s\n%s · %s"):format(string.sub(a.name or "?", 1, 24), a.type or "?", right)
else
lbl.Text = ""
end
end
Outfit.setTotal(0, turn.total or 0, turn.hasUnknownPrice == true)
end

-- tổng đếm tăng dần tới target (gọi mỗi frame từ Main)
function Outfit.setTotal(current: number, target: number, partial: boolean)
if not totalLabel then return end
local shown = math.floor(current)
totalLabel.Text = ("TONG: %s%d R$%s"):format(if partial then ">=" else "", shown, if current >= target and target > 0 then " ✦" else "")
totalLabel.TextColor3 = if target >= Config.HeavenThresholdR$ then C.HeavenGold else C.PriceOk
end

function Outfit.hide()
if model then
for _, d in model:GetDescendants() do
if d:IsA("BasePart") and d.Name ~= "HumanoidRootPart" then d.Transparency = 1 end
end
if nameTag then local sp = nameTag:FindFirstChild("AvatarPic"); if sp then sp:Destroy() end end
end
end

-- di chuyển theo phase — model là mesh tĩnh nên dùng trượt + nhún + xoay
function Outfit.move(cf: CFrame, bobPhase: number?, spinY: number?)
if not model or not primary then return end
local bob = (bobPhase or 0) * A.BobAmp
model:PivotTo(cf * CFrame.new(0, bob, 0) * CFrame.Angles(0, math.rad(spinY or 0), 0))
end

function Outfit.getNameTagCFrame(): CFrame?
return primary and primary.CFrame
end

return Outfit
