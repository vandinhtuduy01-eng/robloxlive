--!strict
-- Util.luau — helper dựng Part / BillboardGui / Tween, không phụ thuộc gì khác.

local TweenService = game:GetService("TweenService")
local HttpService = game:GetService("HttpService")

local Util = {}

function Util.anchorPart(opts: {
	name: string?,
	size: Vector3,
	cframe: CFrame,
	color: Color3?,
	transparency: number?,
	material: Enum.Material?,
	parent: Instance?,
	shape: Enum.PartType?,
}): BasePart
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CastShadow = false
	p.Name = opts.name or "P"
	p.Size = opts.size
	p.CFrame = opts.cframe
	p.Color = opts.color or Color3.new(1, 1, 1)
	p.Transparency = opts.transparency or 0
	p.Material = opts.material or Enum.Material.SmoothPlastic
	p.Shape = opts.shape or Enum.PartType.Block
	if opts.parent then p.Parent = opts.parent end
	return p
end

function Util.tween(inst: Instance, info: TweenInfo, goals: {[string]: any}): Tween
	local t = TweenService:Create(inst, info, goals)
	t:Play()
	return t
end

function Util.billboard(parent: BasePart, size: Vector2, opts: {
	text: string?,
	textColor: Color3?,
	textSize: number?,
	backgroundTransparency: number?,
	backgroundColor: Color3?,
	studsOffset: Vector3?,
	facing: Enum.FacingCameraEnum?,
}): BillboardGui
	local bg = Instance.new("BillboardGui")
	bg.Adornee = parent
	bg.Size = UDim2.fromScale(size.X, size.Y)
	bg.StudsOffset = opts.studsOffset or Vector3.new(0, 0, 0)
	bg.AlwaysOnTop = true
	bg.ResetOnSpawn = false
	local frame = Instance.new("Frame")
	frame.Name = "Card"
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundColor3 = opts.backgroundColor or Color3.fromRGB(12, 14, 30)
	frame.BackgroundTransparency = opts.backgroundTransparency or 0.25
	frame.BorderSizePixel = 0
	frame.Parent = bg
	local corner = Instance.new("UICorner"); corner.CornerRadius = UDim.new(0, 14); corner.Parent = frame
	local stroke = Instance.new("UIStroke"); stroke.Thickness = 2; stroke.Color = Color3.fromRGB(255, 255, 255); stroke.Transparency = 0.6; stroke.Parent = frame
	local label = Instance.new("TextLabel")
	label.Name = "Label"
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Position = UDim2.fromScale(0, 0)
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	label.TextColor3 = opts.textColor or Color3.new(1, 1, 1)
	label.Text = opts.text or ""
	label.TextWrapped = true
	label.Parent = frame
	bg.Parent = parent
	return bg
end

function Util.httpGetJson(url: string): any?
	local ok, res = pcall(function()
		return HttpService:RequestAsync({ Url = url, Method = "GET", Headers = { ["User-Agent"] = "RobloxCatwalk/1.0" } })
	end)
	if not ok or not res or res.StatusCode ~= 200 then return nil end
	local decoded, json = pcall(function() return HttpService:JSONDecode(res.Body) end)
	if not decoded then return nil end
	return json
end

-- JSON-safe number
function Util.num(v: any, fallback: number): number
	if typeof(v) == "number" then return v end
	return fallback
end

return Util
