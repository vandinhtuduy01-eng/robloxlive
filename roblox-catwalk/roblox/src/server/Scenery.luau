--!strict
-- Scenery.luau — TRÁI = thiên đàng, PHẢI = địa ngục. Chỉ dùng Part/particle/light/tween.
-- CustomMeshIds rỗng -> dựng toàn bộ bằng Part nguyên thủy (không bịa asset id).

local Config = require(script.Parent.Config)
local Util = require(script.Parent.Util)

local C = Config.Colors
local S = Config.Stage
local SC = Config.Scenery

local Scenery = {}
local root: Folder? = nil
local lavaParts: {BasePart} = {}
local gateDoors: {[string]: {Folder}} = { heaven = {}, hell = {} } -- mỗi phần tử là Hinge folder chứa Door
local gateGlows: {[string]: PointLight} = {}
local gatePortals: {[string]: BasePart} = {}

-------------------------------------------------------------------- helpers
local NEON = Enum.Material.Neon
local SPARK_TEX = "rbxasset://textures/particles/sparkles_main.dds"

local function emitter(parent: BasePart, rate: number, lifeMin: number, lifeMax: number, spdMin: number, spdMax: number, szMin: number, szMax: number, color: ColorSequence, accel: Vector3?): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Rate = rate
	e.Lifetime = NumberRange.new(lifeMin, lifeMax)
	e.Speed = NumberRange.new(spdMin, spdMax)
	e.Size = NumberRange.new(szMin, szMax)
	e.Color = color
	e.Texture = SPARK_TEX
	e.LightEmission = 0.9
	e.LightInfluence = 0
	e.Acceleration = accel or Vector3.new(0, -20, 0)
	e.Enabled = true
	e.Parent = parent
	return e
end

local function pointLight(parent: Instance, color: Color3, range: number, brightness: number): PointLight
	local l = Instance.new("PointLight")
	l.Color = color; l.Range = range; l.Brightness = brightness
	l.Parent = parent
	return l
end

-------------------------------------------------------------------- runway + bục trung tâm
local function buildRunway(r: Instance)
	Util.anchorPart({ name = "Runway", size = Vector3.new(S.RunwayWidth, 1, S.RunwayLen),
		cframe = CFrame.new(0, -0.5, (S.RunwayStartZ + S.RunwayEndZ) / 2),
		color = C.Runway, material = Enum.Material.Glass, transparency = 0.15, parent = r })
	for _, x in { -S.RunwayWidth / 2 + 0.4, S.RunwayWidth / 2 - 0.4 } do
		Util.anchorPart({ name = "Edge", size = Vector3.new(0.5, 0.6, S.RunwayLen),
			cframe = CFrame.new(x, 0.05, (S.RunwayStartZ + S.RunwayEndZ) / 2),
			color = C.RunwayEdge, material = NEON, parent = r })
	end
	Util.anchorPart({ name = "Podium", size = Vector3.new(14, 1, 14),
		cframe = CFrame.new(0, S.PodiumY - 0.5, S.RunwayEndZ), color = C.RockDark,
		material = Enum.Material.Slate, parent = r })
	for i = 0, 5 do
		local z = S.RunwayStartZ - i * ((S.RunwayStartZ - S.RunwayEndZ) / 5)
		for _, side in { -1, 1 } do
			Util.anchorPart({ name = "Post", size = Vector3.new(0.6, 4, 0.6),
				cframe = CFrame.new(side * (S.RunwayWidth / 2 + 1.2), 2, z), color = C.RockDark, parent = r })
			local bulb = Util.anchorPart({ name = "Bulb", size = Vector3.new(1, 1, 1), shape = Enum.PartType.Ball,
				cframe = CFrame.new(side * (S.RunwayWidth / 2 + 1.2), 4.4, z),
				color = if (i % 2 == 0) == (side == 1) then C.HeavenGold else C.RunwayEdge, material = NEON, parent = r })
			pointLight(bulb, bulb.Color, 10, 1.4)
		end
	end
	Util.anchorPart({ name = "GroundL", size = Vector3.new(70, 1, 150), cframe = CFrame.new(-45, -1.5, 25), color = Color3.fromRGB(18, 20, 40), material = Enum.Material.Slate, parent = r })
	Util.anchorPart({ name = "GroundR", size = Vector3.new(70, 1, 150), cframe = CFrame.new(45, -1.5, 25), color = Color3.fromRGB(30, 10, 10), material = Enum.Material.Slate, parent = r })
end

-------------------------------------------------------------------- cổng chung: trụ + xà + portal + cánh cửa bản lề
local function buildGate(side: string, pos: Vector3, w: number, h: number, colPillar: Color3, colGlow: Color3)
	local g = Instance.new("Folder"); g.Name = "Gate_" .. side; g.Parent = root
	local halfW = w / 2
	for _, sx in { -1, 1 } do
		Util.anchorPart({ name = "Pillar", size = Vector3.new(3, h, 3),
			cframe = CFrame.new(pos + Vector3.new(sx * (halfW + 1.5), h / 2, 0)),
			color = colPillar, material = Enum.Material.Slate, parent = g })
	end
	Util.anchorPart({ name = "Lintel", size = Vector3.new(w + 6, 2.5, 3),
		cframe = CFrame.new(pos + Vector3.new(0, h + 1.2, 0)), color = colPillar, material = Enum.Material.Slate, parent = g })
	-- mặt cổng neon
	local portal = Util.anchorPart({ name = "Portal", size = Vector3.new(w, h, 0.6),
		cframe = CFrame.new(pos + Vector3.new(0, h / 2, 0)), color = colGlow, material = NEON, transparency = 0.35, parent = g })
	gatePortals[side] = portal
	gateGlows[side] = pointLight(portal, colGlow, 30, 2)
	-- cánh cửa: mỗi bên một Hinge folder nằm ở trụ, Door lệch tâm trong hinge để quay quanh bản lề
	for _, sx in { -1, 1 } do
		local hingePos = pos + Vector3.new(sx * (halfW + 1.5), h / 2, 0)
		local hinge = Instance.new("Folder"); hinge.Name = "Hinge" .. sx
		hinge.CFrame = CFrame.new(hingePos); hinge.Parent = g
		Util.anchorPart({ name = "Door", size = Vector3.new(halfW + 1.5, h, 0.8),
			cframe = CFrame.new(-sx * (halfW + 1.5) / 2, 0, 0), -- vị trí TƯƠNG ĐỐI so với hinge
			color = if side == "heaven" then Color3.fromRGB(235, 235, 245) else Color3.fromRGB(45, 20, 20),
			material = if side == "heaven" then Enum.Material.Marble else Enum.Material.Basalt, parent = hinge })
		hinge:SetAttribute("Side", sx)
		table.insert(gateDoors[side], hinge)
	end
	return g
end

-------------------------------------------------------------------- thiên đàng (trái) — CỔNG LỚN HƠN
local function buildHeaven()
	local pos = S.HeavenGatePos
	local g = buildGate("heaven", pos, 16, 22, C.HeavenWhite, C.HeavenGold)

	-- mây đỉnh cổng
	for k = 1, 3 do
		Util.anchorPart({ name = "CloudTrim" .. k, size = Vector3.new(9 - k * 1.6, 2.2, 4), shape = Enum.PartType.Ball,
			cframe = CFrame.new(pos + Vector3.new(0, 23 + k * 1.4, 0)),
			color = C.HeavenWhite, transparency = 0.15 + k * 0.08, material = Enum.Material.SmoothPlastic, parent = g })
	end

	-- cầu thang mây dốc ra từ cổng
	for i = 1, SC.CloudSteps do
		local f = i / SC.CloudSteps
		Util.anchorPart({ name = "CloudStep" .. i, size = Vector3.new(9 - f * 3.5, 1.6, 5.5), shape = Enum.PartType.Ball,
			cframe = CFrame.new(pos + Vector3.new(-f * 5, 1 + f * 12, 8 + (SC.CloudSteps - i) * 2.2)),
			color = C.HeavenWhite, transparency = 0.08 + f * 0.2, material = Enum.Material.SmoothPlastic, parent = g })
	end

	-- tượng thiên thần
	local meshId = Config.CustomMeshIds.AngelStatue
	local statueCF = CFrame.new(pos + Vector3.new(0, 0, 16))
	if meshId ~= "" then
		local mp = Instance.new("MeshPart"); mp.MeshId = "rbxassetid://" .. meshId
		mp.Anchored = true; mp.CanCollide = false; mp.CastShadow = false
		mp.Color = C.HeavenWhite; mp.Size = Vector3.new(6, 12, 4); mp.CFrame = statueCF * CFrame.new(0, 6, 0); mp.Parent = g
	else
		local st = Instance.new("Folder"); st.Name = "AngelParts"; st.Parent = g
		Util.anchorPart({ name = "Robe", size = Vector3.new(3, 7, 1.8), cframe = statueCF * CFrame.new(0, 4.5, 0), color = C.HeavenWhite, material = Enum.Material.Marble, parent = st })
		Util.anchorPart({ name = "Head", size = Vector3.new(2, 2, 2), shape = Enum.PartType.Ball, cframe = statueCF * CFrame.new(0, 9, 0), color = C.HeavenWhite, material = Enum.Material.Marble, parent = st })
		for _, sx in { -1, 1 } do
			for k = 1, 4 do
				Util.anchorPart({ name = ("Wing%d"):format(k), size = Vector3.new(4.5 - k * 0.7, 1.1, 0.5),
					cframe = statueCF * CFrame.new(sx * (1.6 + k * 0.55), 5.5 + k * 1.15, 1) * CFrame.Angles(0, 0, sx * -0.5),
					color = C.HeavenWhite, transparency = 0.1, material = Enum.Material.SmoothPlastic, parent = st })
			end
		end
		Util.anchorPart({ name = "Halo", size = Vector3.new(0.4, 3, 3), shape = Enum.PartType.Cylinder,
			cframe = statueCF * CFrame.new(0, 10.9, 0), color = C.HeavenGold, material = NEON, parent = st })
	end
	pointLight(g, C.HeavenSky, 40, 1.2)

	-- tia sáng god rays (beam từ trên xuống)
	for i = 1, SC.GodRayCount do
		local off = (i - (SC.GodRayCount + 1) / 2) * 3.2
		local a = Util.anchorPart({ name = ("RT%d"):format(i), size = Vector3.new(0.2, 0.2, 0.2), transparency = 1, cframe = CFrame.new(pos + Vector3.new(off, 46, 8)), color = C.HeavenGold, parent = g })
		local b = Util.anchorPart({ name = ("RB%d"):format(i), size = Vector3.new(0.2, 0.2, 0.2), transparency = 1, cframe = CFrame.new(pos + Vector3.new(off * 0.4, 0, 8)), color = C.HeavenGold, parent = g })
		local att0 = Instance.new("Attachment"); att0.Parent = a
		local att1 = Instance.new("Attachment"); att1.Parent = b
		local beam = Instance.new("Beam")
		beam.Attachment0 = att0; beam.Attachment1 = att1
		beam.Width0 = 2.8; beam.Width1 = 0.7
		beam.LightEmission = 1; beam.LightInfluence = 0
		beam.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.85), NumberSequenceKeypoint.new(1, 0.35) })
		beam.Color = ColorSequence.new(C.HeavenGold)
		beam.FaceCamera = true
		beam.Parent = a
	end

	-- lông vũ rơi
	local zone = Util.anchorPart({ name = "FeatherZone", size = Vector3.new(26, 1, 26), cframe = CFrame.new(pos + Vector3.new(0, 26, 10)), transparency = 1, color = C.HeavenWhite, parent = g })
	local fe = emitter(zone, SC.FeatherRate, 5, 7, 1, 2.5, 0.6, 1, ColorSequence.new(C.HeavenWhite), Vector3.new(0, -6, 0))
	fe.Orientation = Enum.ParticleOrientation.FacingCameraWorldUp
	fe.SpreadAngle = Vector2.new(25, 25)
end

-------------------------------------------------------------------- địa ngục (phải) — CỔNG NHỎ HƠN THIÊN ĐÀNG
local function buildHell()
	local pos = S.HellGatePos
	local g = buildGate("hell", pos, 13, 17, C.RockHell, C.HellRed)

	-- sừng cong trên 2 trụ
	for _, sx in { -1, 1 } do
		for k = 1, 3 do
			Util.anchorPart({ name = ("Horn_%d_%d"):format(sx, k), size = Vector3.new(1.7 - k * 0.4, 1.7 - k * 0.4, 1.7 - k * 0.4), shape = Enum.PartType.Ball,
				cframe = CFrame.new(pos + Vector3.new(sx * (8 + k * 0.15 - k * 0.9 * math.abs(sx) * 0 ), 18 + k * 1.7, 0) + Vector3.new(sx * (k * 0.55), 0, 0)),
				color = Color3.fromRGB(22, 10, 10), material = Enum.Material.Obsidian, parent = g })
		end
	end

	-- đầu lâu trên xà ngang
	local meshSkull = Config.CustomMeshIds.SkullGateTop
	local skullCF = CFrame.new(pos + Vector3.new(0, 20.5, 0))
	if meshSkull ~= "" then
		local mp = Instance.new("MeshPart"); mp.MeshId = "rbxassetid://" .. meshSkull
		mp.Anchored = true; mp.CanCollide = false; mp.CastShadow = false
		mp.Color = Color3.fromRGB(225, 220, 205); mp.Size = Vector3.new(6, 6, 4); mp.CFrame = skullCF; mp.Parent = g
	else
		local sk = Instance.new("Folder"); sk.Name = "Skull"; sk.Parent = g
		Util.anchorPart({ name = "Cranium", size = Vector3.new(6, 5, 4.4), shape = Enum.PartType.Ball, cframe = skullCF, color = Color3.fromRGB(225, 220, 205), material = Enum.Material.Marble, parent = sk })
		Util.anchorPart({ name = "Jaw", size = Vector3.new(3.6, 1.8, 3), cframe = skullCF * CFrame.new(0, -3.1, 0.3), color = Color3.fromRGB(215, 210, 195), parent = sk })
		for _, ex in { -1.4, 1.4 } do
			local eye = Util.anchorPart({ name = "Eye", size = Vector3.new(1.4, 1.4, 0.8), shape = Enum.PartType.Ball, cframe = skullCF * CFrame.new(ex, 0.4, -2.1), color = C.HellRed, material = NEON, parent = sk })
			pointLight(eye, C.HellRed, 8, 2)
		end
	end

	-- hồ dung nham trước cổng, chuyển động (loop ở cuối file đổi màu)
	local lava = Util.anchorPart({ name = "LavaPool", size = Vector3.new(24, 0.6, 16), cframe = CFrame.new(pos + Vector3.new(0, -0.9, 14)), color = C.HellRed, material = NEON, parent = g })
	table.insert(lavaParts, lava)
	pointLight(lava, C.HellEmber, 34, 2.2)
	emitter(lava, SC.LavaSparkRate, 1.2, 2.2, 6, 12, 0.15, 0.4,
		ColorSequence.new({ ColorSequenceKeypoint.new(0, C.HellEmber), ColorSequenceKeypoint.new(1, C.HellRed) }), Vector3.new(0, -25, 0))
	-- kênh dung nham dọc mép phải sàn chạy về phía cổng
	local channel = Util.anchorPart({ name = "LavaChannel", size = Vector3.new(3, 0.4, 40), cframe = CFrame.new(S.RunwayWidth / 2 + 6, -0.6, S.RunwayEndZ + 22), color = C.HellRed, material = NEON, parent = g })
	table.insert(lavaParts, channel)

	-- tượng quỷ
	local meshDemon = Config.CustomMeshIds.DemonStatue
	local statueCF = CFrame.new(pos + Vector3.new(0, 0, 15))
	if meshDemon ~= "" then
		local mp = Instance.new("MeshPart"); mp.MeshId = "rbxassetid://" .. meshDemon
		mp.Anchored = true; mp.CanCollide = false; mp.CastShadow = false
		mp.Color = Color3.fromRGB(90, 20, 20); mp.Size = Vector3.new(6, 11, 4); mp.CFrame = statueCF * CFrame.new(0, 5.5, 0); mp.Parent = g
	else
		local st = Instance.new("Folder"); st.Name = "DemonParts"; st.Parent = g
		Util.anchorPart({ name = "Body", size = Vector3.new(3.4, 6.5, 2), cframe = statueCF * CFrame.new(0, 4, 0), color = Color3.fromRGB(110, 30, 25), material = Enum.Material.Slate, parent = st })
		Util.anchorPart({ name = "Head", size = Vector3.new(2.2, 2.2, 2.2), shape = Enum.PartType.Ball, cframe = statueCF * CFrame.new(0, 8.4, 0), color = Color3.fromRGB(110, 30, 25), parent = st })
		for _, sx in { -1, 1 } do
			for k = 1, 2 do
				Util.anchorPart({ name = ("DHorn%d"):format(k), size = Vector3.new(0.7, 2.2, 0.7), shape = Enum.PartType.Ball,
					cframe = statueCF * CFrame.new(sx * (0.9 + k * 0.35), 9.4 + k * 0.9, 0) * CFrame.Angles(0, 0, sx * 0.45),
					color = Color3.fromRGB(25, 10, 10), parent = st })
			end
			for k = 1, 3 do
				Util.anchorPart({ name = ("BatWing%d"):format(k), size = Vector3.new(4 - k * 0.8, 0.3, 2.4 - k * 0.4),
					cframe = statueCF * CFrame.new(sx * (2 + k * 0.8), 5.5 + k * 0.8, 0.8) * CFrame.Angles(0, sx * 0.4, sx * 0.5),
					color = Color3.fromRGB(60, 15, 15), material = Enum.Material.SmoothPlastic, parent = st })
			end
		end
		for _, ex in { -0.55, 0.55 } do
			local eye = Util.anchorPart({ name = "DEye", size = Vector3.new(0.5, 0.4, 0.3), cframe = statueCF * CFrame.new(ex, 8.6, -1.15), color = C.HellEmber, material = NEON, parent = st })
			pointLight(eye, C.HellEmber, 6, 1.5)
		end
	end

	-- xích treo 2 bên cổng, đung đưa
	for _, sx in { -1, 1 } do
		for c = 1, SC.ChainCount do
			local chain = Instance.new("Folder"); chain.Name = ("Chain_%d_%d"):format(sx, c); chain.Parent = g
			local baseX = pos.X + sx * 8.5
			local baseZ = pos.Z + 2 + c * 1.6
			for link = 1, 4 do
				Util.anchorPart({ name = "Link", size = Vector3.new(0.5, 1.1, 0.5), shape = Enum.PartType.Ball,
					cframe = CFrame.new(baseX, 16 - (link - 1) * 1.15, baseZ),
					color = Color3.fromRGB(70, 65, 60), material = Enum.Material.Metal, parent = chain })
			end
			task.spawn(function()
				while task.wait(1.8 + (c % 3) * 0.4) do
					if not chain.Parent then break end
					for _, p in chain:GetChildren() do
						if p:IsA("BasePart") then
							local cf0 = p.CFrame
							Util.tween(p, TweenInfo.new(0.9, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, 0, true),
								{ CFrame = cf0 * CFrame.new(0, 0, sx * 0.35) })
						end
					end
				end
			end)
		end
	end

	-- đá nhọn quanh hồ dung nham
	for i = 1, 6 do
		local a = (i / 6) * math.pi * 2
		Util.anchorPart({ name = "Spire" .. i, size = Vector3.new(1.5, 6 + (i % 3) * 2, 1.5), shape = Enum.PartType.Wedge,
			cframe = CFrame.new(pos + Vector3.new(math.cos(a) * 14, 2, 14 + math.sin(a) * 8)) * CFrame.Angles(0, -a, 0),
			color = C.HellDark, material = Enum.Material.Basalt, parent = g })
	end
end

-------------------------------------------------------------------- atmosphere
local function buildAtmosphere()
	local bloom = Lighting and game:GetService("Lighting"):FindFirstChildOfClass("BloomEffect") or Instance.new("BloomEffect")
	bloom.Enabled = true; bloom.Intensity = 0.6; bloom.Size = 36; bloom.Threshold = 1.2
	bloom.Parent = game:GetService("Lighting")
	local lighting = game:GetService("Lighting")
	local cc = lighting:FindFirstChildOfClass("ColorCorrectionEffect") or Instance.new("ColorCorrectionEffect")
	cc.Contrast = 0.15; cc.Saturation = 0.12; cc.TintColor = Color3.fromRGB(250, 245, 255); cc.Parent = lighting
	lighting.Ambient = Color3.fromRGB(30, 30, 48)
	lighting.OutdoorAmbient = Color3.fromRGB(40, 40, 60)
	lighting.ClockTime = 22.5
end

-------------------------------------------------------------------- API
function Scenery.build(workspace: Workspace)
	if root then root:Destroy() end
	root = Instance.new("Folder"); root.Name = "CatwalkStage"; root.Parent = workspace
	buildRunway(root)
	buildHeaven()
	buildHell()
	buildAtmosphere()
end

-- Mở/đóng cánh cổng bằng cách xoay Hinge folder (Door là con lệch tâm -> quay quanh bản lề)
function Scenery.setGate(side: string, open: boolean)
	local hinges = gateDoors[side]
	if not hinges then return end
	for _, hinge in hinges do
		local sx = hinge:GetAttribute("Side") :: number?
		sx = sx or 1
		local target = hinge.CFrame
		if open then
			target = CFrame.new(hinge.Position) * CFrame.Angles(0, math.rad(if sx == -1 then -80 else 80), 0)
		else
			target = CFrame.new(hinge.Position)
		end
		Util.tween(hinge, TweenInfo.new(1.6, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { CFrame = target })
	end
	local glow = gateGlows[side]
	if glow then
		Util.tween(glow, TweenInfo.new(1.2), { Brightness = if open then 4 else 2 })
	end
	local portal = gatePortals[side]
	if portal then
		Util.tween(portal, TweenInfo.new(1.2), { Transparency = if open then 0.05 else 0.35 })
	end
end

-- vòng hiệu ứng sống: dung nham đổi tông + glow nhấp nháy
task.spawn(function()
	while task.wait(0.1) do
		if not root then continue end
		local t = os.clock()
		for i, p in lavaParts do
			if p.Parent then
				p.Color = C.HellRed:Lerp(C.HellEmber, (math.sin(t * 2 + i) + 1) / 2 * 0.7)
				p.Transparency = 0.1 + (math.sin(t * 3 + i * 2) + 1) / 2 * 0.15
			end
		end
		local hg = gateGlows.hell
		if hg and hg.Parent then hg.Brightness = 2 + math.sin(t * 5) * 0.5 end
		local tg = gateGlows.heaven
		if tg and tg.Parent then tg.Brightness = 2 + math.sin(t * 1.5) * 0.3 end
	end
end)

return Scenery
