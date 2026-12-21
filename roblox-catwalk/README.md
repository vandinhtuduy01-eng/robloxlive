# Roblox Catwalk LIVE (TikTok LIVE)

Kiến trúc:
- `relay/`  : Node server. Nhận TikTok chat + quà qua `tiktok-live-connector@2.6.0`, gọi Roblox API, giữ hàng chờ, phát state qua HTTP cho game poll.
- `setup.mjs`: build `TikTokCatwalk.rbxlx` — mọi file `.luau` trong `roblox/src/server` được đóng gói làm ModuleScript dưới ServerScriptService.
- `roblox/src/server/*.luau`: logic game + sân khấu (scenery, phán xét, aura).

## Cài đặt & chạy relay

```bash
cd roblox-catwalk
npm install
# tùy chọn nhưng KHUYẾN NGHỊ để lấy giá R$ thật và ảnh 3D:
export ROBLOX_COOKIE="__RequestVerificationToken=...; .ROBLOXSECURITY=..."   # xem mục "Lấy cookie" cuối README
node relay/index.js            # http://localhost:8788 , admin: http://localhost:8788/admin
```

Biến môi trường: `PORT` (8788), `RELAY_KEY` (demo-key), `ROBLOX_COOKIE`.

## Build place

```bash
node setup.mjs        # -> roblox/TikTokCatwalk.rbxlx
```

Mở file bằng Roblox Studio → Publish → vào game. Kiểm tra module `Config` trong
ServerScriptService có đúng `RelayUrl` (URL relay công khai của bạn) và `RelayKey`.

## Luồng

1. Người xem gõ `!rb ten` (hoặc chỉ tên hợp lệ) trên TikTok chat.
2. Relay resolve userId, lấy avatar assets + giá, xếp hàng (max 50, cooldown, mỗi lượt 12s+phán xét).
3. Game poll `/api/state?k=KEY&c=cursor` mỗi giây → khi có turn mới: catwalk → **phán xét**
   (`>= Config.HeavenThresholdR$` → cổng THIÊN ĐÀNG bên trái, dưới → ĐỊA NGỤC bên phải).
4. Quà TikTok: small→aura sparkle, medium→aura lớn, large→đầu hàng + aura sao. Combo/streak chỉ tính khi kết thúc.

## Trạng thái API Roblox (đã kiểm tra thực tế 21/12/2026, từ IP datacenter)

| Endpoint | Kết quả |
|---|---|
| POST users.roblox.com/v1/usernames/users | ✅ chạy guest |
| GET avatar.roblox.com/v1/users/{id}/avatar | ✅ chạy guest |
| GET thumbnails .../users/avatar (headless) | ✅ chạy guest |
| GET economy.roblox.com/v2/assets/{id}/detail | ❌ 404 guest → CẦN `ROBLOX_COOKIE` |
| POST catalog.roblox.com/v1/catalog/items/details | ❌ 403 XSRF guest → CẦN `ROBLOX_COOKIE` |
| GET thumbnails .../avatar-3d | ❌ 403 guest → CẦN `ROBLOX_COOKIE` |

Không cookie: mọi món hiện trạng thái thật (`OFFSALE / LIMITED / NO_PRICE / API_BLOCKED`),
**không tính 0, không bịa giá**; tổng chỉ cộng các món xác định được giá (ghi chú "≥").

## Lấy cookie Roblox cho relay

1. Đăng nhập roblox.com bằng Chrome → F12 → tab Application → Cookies → `.roblox.com`.
2. Copy giá trị `__RequestVerificationToken` và `.ROBLOXSECURITY` (nếu có thêm `_csrf`/`RBXHead` cũng ok).
3. `export ROBLOX_COOKIE="__RequestVerificationToken=ABC; .ROBLOXSECURITY=XYZ"` rồi chạy lại relay.

## Admin (chỉ localhost)

`http://localhost:8788/admin`: lookup thử, giả lập chat/quà, skip, xóa hàng, tạm dừng, connect TikTok room.

## Mesh/âm thanh ngoài (KHÔNG tự bịa asset id)

Một số chi tiết đẹp cần mesh free do cộng đồng làm (thiên thần, đầu lâu, vòng tròn...).
Trong `Config.luau` có bảng `CustomMeshIds` — mặc định toàn chuỗi rỗng `""`; khi rỗng, game
tự dựng bằng Part nguyên thủy. Muốn dùng mesh thật: tìm mesh miễn phí trên Toolbox/Creator Store,
lấy AssetId và dán vào — hướng dẫn chi tiết ở comment đầu `Config.luau`.

## Ghi chú trung thực

- Code Luau và relay đã viết đầy đủ, nhưng **CHƯA chạy thử trong Roblox Studio** (môi trường này không có Studio) và relay chưa test với phòng TikTok đang live thật.
- Stage dựng theo khung dọc: camera FOV hẹp + position tính sẵn cho 9:16; nên bật Aspect Ratio 9:16 trong Studio khi preview.
