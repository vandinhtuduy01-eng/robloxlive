--!strict
-- Config.luau — MỌI thông số chỉnh được nằm ở đây.
-- LƯU Ý: setup.mjs ghi đè đúng 2 dòng RelayKey/RelayUrl lúc build — ĐỪNG đổi định dạng 2 dòng này.

local Config = {}

Config.RelayKey = "demo-key"
Config.RelayUrl = "http://127.0.0.1:8788"

-- ===== Nhịp chương trình =====
Config.PollSeconds = 1          -- game poll relay mỗi giây
Config.TurnWalkSec = 5          -- đoạn catwalk (nằm trong 12s của relay)
Config.JudgeSec = 6             -- đoạn phán xét (bar + cổng mở)
Config.ExitSec = 4              -- đoạn rời sàn vào cổng
Config.IdleSpinSec = 20         -- không có ai: camera xoay showcase 2 cổng

-- ===== Phán xét =====
Config.HeavenThresholdR$ = 500  -- >= 500 R$ -> thiên đàng (trái), dưới -> địa ngục (phải)
Config.BarFillTime = 3.2        -- thanh giá chạy tới mốc trong bao lâu
Config.ShakeIntensity = 0.35    -- stud rung camera khi chớp sáng
Config.FlashDuration = 0.35     -- giây

-- ===== Bố cục sân khấu (stud) =====
-- Trục Z: khán giả/camera ở -Z, sâu dần về +Z. Trục X: trái(-) = thiên đàng, phải(+) = địa ngục.
Config.Stage = {
	RunwayLen = 90,           -- chiều dài sàn từ sau ra trước
	RunwayWidth = 10,
	RunwayStartZ = 66,        -- điểm spawn phía sau
	RunwayEndZ = 18,          -- điểm dừng tạo dáng (gần camera)
	HeavenGatePos = Vector3.new(-26, 0, 4),   -- cổng thiên đàng (TRÁI khung hình)
	HellGatePos   = Vector3.new( 26, 0, 4),   -- cổng địa ngục  (PHẢI khung hình)
	PodiumY = 0.5,            -- độ cao bục giữa
}

-- ===== Camera 9:16 =====
-- Khung dọc: FOV hẹp, camera thấp hơn tầm mắt một chút để cả cổng + avatar lọt khung.
Config.Camera = {
	FovWide = 50,             -- góc rộng showcase
	FovWalk = 40,             -- khi avatar đi
	FovJudge = 30,            -- zoom cận khi phán xét
	WidePos = Vector3.new(0, 14, -34),
	WideLookAt = Vector3.new(0, 10, 30),
	WalkDist = 26,            -- khoảng cách camera sau lưng-đối-diện avatar khi đi
	WalkHeight = 9,
	JudgeDist = 16,
	JudgeHeight = 8,
	Smoothing = 0.12,         -- hệ số làm mượt vị trí camera (0..1)
}

-- ===== Màu chủ đạo =====
Config.Colors = {
	HeavenGold = Color3.fromRGB(255, 215, 120),
	HeavenWhite = Color3.fromRGB(245, 245, 255),
	HeavenSky = Color3.fromRGB(150, 200, 255),
	HellRed = Color3.fromRGB(255, 60, 30),
	HellEmber = Color3.fromRGB(255, 140, 40),
	HellDark = Color3.fromRGB(30, 8, 8),
	RockDark = Color3.fromRGB(38, 36, 52),
	RockHell = Color3.fromRGB(58, 26, 26),
	Runway = Color3.fromRGB(28, 30, 54),
	RunwayEdge = Color3.fromRGB(120, 90, 255),
	NameTag = Color3.fromRGB(255, 255, 255),
	PriceOk = Color3.fromRGB(120, 255, 160),
	PriceUnknown = Color3.fromRGB(255, 160, 90),
}

-- ===== Avatar & tên/giá =====
Config.Avatar = {
	Size = Vector3.new(2, 1, 1),      -- kích thước R1.0 mặc định
	Scale = 1.35,                     -- phóng to cho nổi trên khung dọc
	BobAmp = 0.35,                    -- biên độ nhún (mesh tĩnh, trượt+nhún, KHÔNG walk anim)
	BobSpeed = 3.2,
	SpinPoseTurns = 1,                -- số vòng xoay khi tạo dáng
}
Config.NameTag = {
	Offset = Vector3.new(0, 6.2, 0),  -- billboard phía TRÊN đầu, không che model
	TextSize = 30,
	SubTextSize = 22,
}

-- ===== Aura quà (particle emitter gắn theo avatar) =====
-- Ít nhất 4 kiểu: sparkle / ring / star / heart / smoke. Giữ Rate vừa phải cho live mượt.
Config.Aura = {
	sparkle = { Rate = 24, Lifetime = NumberRange.new(1.2, 2.2), Speed = NumberRange.new(4, 8), Size = NumberRange.new(0.2, 0.5), Color = ColorSequence.new(Color3.fromRGB(140, 220, 255)), Texture = "" },
	ring    = { Rate = 30, Lifetime = NumberRange.new(1.5, 2.5), Speed = NumberRange.new(6, 10), Size = NumberRange.new(0.3, 0.6), Color = ColorSequence.new(Color3.fromRGB(255, 215, 90)), Texture = "" },
	star    = { Rate = 40, Lifetime = NumberRange.new(1.8, 3.0), Speed = NumberRange.new(8, 14), Size = NumberRange.new(0.4, 0.8), Color = ColorSequence.new(Color3.fromRGB(190, 120, 255)), Texture = "" },
	heart   = { Rate = 20, Lifetime = NumberRange.new(2.0, 3.0), Speed = NumberRange.new(3, 6), Size = NumberRange.new(0.5, 0.9), Color = ColorSequence.new(Color3.fromRGB(255, 110, 170)), Texture = "" },
	smoke   = { Rate = 16, Lifetime = NumberRange.new(2.5, 4.0), Speed = NumberRange.new(1.5, 3), Size = NumberRange.new(1.2, 2.4), Color = ColorSequence.new(Color3.fromRGB(90, 255, 150)), Texture = "" },
	DurationSec = 6,                  -- mỗi aura tồn tại bao lâu
	BigMultiplier = 1.8,              -- quà lớn: nhân Rate & Size
}
-- Map tier quà từ relay -> kiểu aura
Config.GiftAura = { small = "sparkle", medium = "ring", large = "star" }

-- ===== Scenery mật độ (giữ thấp để không giật) =====
Config.Scenery = {
	FeatherRate = 10,       -- lông vũ / giây
	LavaSparkRate = 14,     -- tàn lửa / giây
	GodRayCount = 5,
	LavaGlowPulse = true,
	ChainCount = 6,
	CloudSteps = 9,
}

-- ===== Mesh / asset ngoài =====
-- MẶC ĐỊNH TRỐNG: khi "" game tự dựng bằng Part nguyên thủy (không bịa asset id).
-- Cách lấy mesh free an toàn:
--   1) Roblox Studio -> View -> Toolbox -> tìm "angel statue free" v.v., chọn model của Roblox/creator uy tín.
--   2) Click vào mesh part -> xem thuộc tính MeshId = "rbxassetid://123456789" -> chỉ lấy phần SỐ.
--   3) Dán số vào ô tương ứng bên dưới, chạy lại `node setup.mjs`.
--   Có thể kiểm tra tồn tại: mở https://www.roblox.com/library/<id> (404 là không có).
Config.CustomMeshIds = {
	AngelStatue = "",       -- tượng thiên thần (thay bộ Part ghép)
	SkullGateTop = "",      -- đầu lâu trên cổng địa ngục
	DemonStatue = "",       -- tượng quỷ
	HaloRing = "",          -- vòng hào quang
}
-- Âm thanh (để trống = im lặng, không bịa id):
Config.SoundIds = {
	Ambient = "",           -- nhạc nền nhẹ
	GavelFlash = "",        -- tiếng "choang" khi phán quyết
	GateOpen = "",          -- cổng mở
}

return Config
