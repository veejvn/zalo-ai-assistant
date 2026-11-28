# 08. Bảo mật và Quyền riêng tư (Security and Privacy)

> **Trạng thái tài liệu:** Tổng hợp cơ chế bảo mật đã xác minh của OpenClaw / Zalo / NestJS (`2026-11-28`) và các lớp phòng thủ đề xuất (`Blueprint`).

---

## 1. Mô hình Mối đe dọa (Threat Model)

Vì AI Agent có khả năng gọi công cụ (Tools), truy cập internet/Grounding và giữ trí nhớ dài hạn, hệ thống đối mặt với 5 nhóm rủi ro bảo mật chính:

| Mã mối đe dọa | Mối đe dọa | Kịch bản tấn công | Mức độ |
|---|---|---|---|
| **T-01** | **Prompt Injection (Trực tiếp & Gián tiếp)** | Người dùng gửi prompt lừa Agent hoặc nhúng chỉ thị ẩn trong file PDF/trang web để đánh cắp `GEMINI_API_KEY`, `OPENCLAW_GATEWAY_TOKEN` hoặc ép gọi webhook n8n. | **Nghiêm trọng** |
| **T-02** | **Lộ Gateway / Internal Services** | Mở nhầm port `18789` (OpenClaw), `5432` (PostgreSQL) hoặc `5678` (n8n) ra internet; kẻ tấn công khai thác quyền operator của Gateway Token (`CONFIRMED` trong docs OpenClaw). | **Nghiêm trọng** |
| **T-03** | **Rò rỉ ngữ cảnh chéo (Cross-User / Cross-Group Leak)** | Người dùng B hoặc thành viên nhóm chat hỏi khéo để trích xuất nội dung DM/memory riêng tư của người dùng A hoặc chủ sở hữu bot. | **Cao** |
| **T-04** | **Giả mạo Webhook & Replay Attack** | Kẻ tấn công gửi request giả tới `/webhooks/zalo-oa` hoặc `/hooks/agent` nhằm kích hoạt AI trái phép và đốt hạn mức token. | **Cao** |
| **T-05** | **Abuse & Tấn công đốt chi phí (Cost Exhaustion)** | Spam tin nhắn hàng loạt, gửi file/video lớn liên tục để làm cạn quota Gemini API hoặc phát sinh hóa đơn ngoài kiểm soát. | **Trung bình – Cao** |

---

## 2. Quản lý API Keys và Secrets

| Secret / Key | Phạm vi sử dụng | Quy tắc lưu trữ & bảo vệ |
|---|---|---|
| `GEMINI_API_KEY` | OpenClaw container | Chỉ nạp qua env runtime (`.env` quyền `600` trên VPS hoặc Docker secrets). Không commit vào Git, không đưa vào prompt hoặc log. |
| `ZALO_BOT_TOKEN` & `ZALO_BOT_WEBHOOK_SECRET` | OpenClaw container | Không ghi vào repository; `webhookSecret` dài `8–256` ký tự ngẫu nhiên (`CONFIRMED`). |
| `OPENCLAW_GATEWAY_TOKEN` | OpenClaw ↔ NestJS (mạng nội bộ) | Tạo bằng CSRNG ≥ 32 bytes. **Tuyệt đối không dùng chung** với `OPENCLAW_HOOKS_TOKEN` (`CONFIRMED` từ khuyến cáo OpenClaw). |
| `OPENCLAW_HOOKS_TOKEN` | n8n → OpenClaw `/hooks/*` | Token riêng chỉ có quyền trigger hook vào `allowedAgentIds: ["main"]`. |
| `ZALO_OA_APP_SECRET` & `OA_ACCESS/REFRESH_TOKEN` | NestJS OA Adapter & PostgreSQL | `OA_ACCESS_TOKEN` và `OA_REFRESH_TOKEN` phải **mã hóa AES-256-GCM** bằng `TOKEN_ENCRYPTION_KEY` trước khi lưu vào bảng `oauth_tokens`. |
| `N8N_ENCRYPTION_KEY` | n8n container | Khóa bắt buộc để n8n mã hóa credentials bên trong DB; phải sao lưu an toàn (mất key sẽ mất toàn bộ credentials đã cấu hình trong n8n). |

**Xoay vòng (Rotation):** Thiết lập lịch xoay vòng định kỳ mỗi `90 ngày` cho `OPENCLAW_GATEWAY_TOKEN`, `OPENCLAW_HOOKS_TOKEN`, `ZALO_BOT_WEBHOOK_SECRET` và `N8N_WEBHOOK_SECRET`.

---

## 3. Xác thực Webhook (Webhook Verification)

1. **Zalo Bot Webhook (`@openclaw/zalo` — `CONFIRMED`):**
   - Bắt buộc HTTPS qua Caddy.
   - OpenClaw kiểm tra header `X-Bot-Api-Secret-Token` khớp với `webhookSecret` đã đăng ký qua `setWebhook`.
2. **Zalo OA Webhook (NestJS Adapter — `CONFIRMED`):**
   - NestJS bật `rawBody: true` để lấy chính xác buffer thân request chưa qua parse/format lại JSON.
   - Tính `sha256(appId + rawBodyString + timestamp + OAsecretKey)` và so sánh với header `X-ZEvent-Signature` bằng `crypto.timingSafeEqual`.
   - Kiểm tra độ lệch thời gian (`timestamp`) trong cửa sổ hợp lý (ví dụ `±5 phút` nếu timestamp đồng bộ) để hạn chế replay attack; kết hợp `webhook_events.external_event_id` chống xử lý lại.
3. **OpenClaw `/hooks/*` (`CONFIRMED`):**
   - Chỉ nhận token qua header `Authorization: Bearer <token>` hoặc `x-openclaw-token`. Mọi request truyền token qua query string (`?token=...`) đều bị OpenClaw từ chối với `400`.
4. **n8n Webhook Trigger (`CONFIRMED`):**
   - Bắt buộc bật **Header Auth** trên mọi Webhook Trigger node; không sử dụng endpoint mở không xác thực.

---

## 4. Network Isolation, Authentication & Authorization

- **Zero Public Exposure cho Dịch vụ Nội bộ:**
  - Chỉ **Caddy** mở cổng `80` và `443` ra internet.
  - OpenClaw Gateway (`18789`), NestJS Adapter (`3000`), n8n (`5678`), PostgreSQL (`5432`) và Redis (`6379`) chỉ giao tiếp trong mạng Docker nội bộ (`internal_net`).
  - Tại Local Dev hoặc khi admin cần truy cập UI quản trị n8n/OpenClaw trên VPS, chỉ bind về `127.0.0.1` và truy cập qua **SSH Tunnel** hoặc **Tailscale**, không mở port public trên firewall UFW.
- **Tách biệt Đường dẫn trên Caddy:**
  - Chỉ forward các đường dẫn webhook được phép (ví dụ `/webhooks/zalo-oa`, `/webhook/zalo-bot`, `/webhook/*` của n8n khi cần public). Chặn mọi truy cập từ bên ngoài vào `/v1/chat/completions`, `/v1/responses`, `/tools/invoke`, `/api/v1/admin/*` của OpenClaw.

---

## 5. Access Control, User Isolation và Group Access Control

### 5.1. Kiểm soát Người dùng (User Isolation)
- **Zalo Bot (`CONFIRMED`):** Mặc định `dmPolicy: "pairing"`. Người lạ nhắn tin cho bot không thể kích hoạt Gemini API cho tới khi Admin duyệt mã ghép nối qua CLI (`openclaw` pairing approve). Trong môi trường nhóm người dùng cố định, chuyển sang `dmPolicy: "allowlist"`.
- **Cô lập Phiên (`CONFIRMED`):** Cấu hình `dmScope: "per-account-channel-peer"` ở Zalo Bot và `x-openclaw-session-key: zalo-oa:dm:<userId>` (do server NestJS sinh) ở Zalo OA. Ngăn chặn hoàn toàn việc rò rỉ lịch sử hội thoại giữa các người dùng.

### 5.2. Kiểm soát Nhóm Chat (Group Access Control)
- **Whitelist nhóm:** Bật `groupPolicy: "allowlist"` và liệt kê cụ thể các `groupAllowFrom` được phê duyệt.
- **Mention-gating (`CONFIRMED`):** Trong nhóm Zalo Bot, bot chỉ xử lý khi được `@mention`, tránh phản hồi nhầm vào cuộc trò chuyện riêng của thành viên.
- **Cô lập Trí nhớ Nhóm vs Cá nhân:** Nhóm chat sử dụng session key riêng (`group:<groupId>`), **tuyệt đối không nạp `MEMORY.md` hoặc `USER.md` cá nhân** vào context của nhóm.

---

## 6. Phòng thủ Prompt Injection & Sandbox Hardening

### 6.1. Bảo vệ Tầng Prompt & Agent (`CONFIRMED` từ `docs.openclaw.ai`)
- OpenClaw bọc dữ liệu từ bên ngoài (tin nhắn chat, nội dung file, nội dung web, output từ MCP) trong các thẻ XML đánh dấu **untrusted data**.
- Các trang web/URL người dùng gửi vào phải đi qua kiểm tra **chống SSRF**: từ chối các scheme không phải `http/https`, từ chối địa chỉ IP private (`127.0.0.0/8`, `10.0.0.0/8`, `172.16.0.0/12`, `192.168.0.0/16`, `169.254.0.0/16`) và metadata cloud.

### 6.2. Bảo vệ Tầng Container & Tools (`CONFIRMED`)
- **Docker Hardening cho OpenClaw & Sandbox:**
  - Chạy container với user không phải root (`non-root user`).
  - Áp dụng `--cap-drop=ALL` và `no-new-privileges:true`.
  - **Tuyệt đối không mount `/var/run/docker.sock`** hay toàn bộ thư mục `$HOME` vào container mà Agent có quyền đọc/ghi.
- **Kiểm soát Tool & MCP:**
  - Không bật shell execution hoặc filesystem write tùy ý cho người dùng công cộng trên Zalo OA; nếu có sandboxed tools hoặc `bundle-mcp`, áp dụng whitelist chặt chẽ qua `tools.sandbox.tools`.
  - Mọi hành động nhạy cảm (gửi email hàng loạt, ghi dữ liệu qua n8n) phải yêu cầu bước xác nhận hoặc chỉ giới hạn cho Admin allowlist.

---

## 7. Data Privacy & Tuân thủ Quyền riêng tư

1. **Chính sách Dữ liệu LLM (`CONFIRMED` từ `ai.google.dev`):**
   - **Free Tier** của Gemini API có thể sử dụng prompt/dữ liệu để cải thiện sản phẩm của Google (trừ một số khu vực như EEA/UK).
   - Do đó, mọi môi trường xử lý dữ liệu thật hoặc Production **bắt buộc dùng Gemini Paid Tier (Tier 1+)** để đảm bảo dữ liệu người dùng không bị dùng huấn luyện mô hình chung.
2. **Tối thiểu hóa Dữ liệu (Data Minimization — Nguyên tắc #8):**
   - Chỉ thu thập tin nhắn mà API Zalo cấp phép gửi tới Bot/OA.
   - Không lưu binary file ảnh/tài liệu lâu dài trên server; xóa file tạm ngay sau khi phân tích xong.
3. **Định hướng Tuân thủ Nghị định 13/2023/NĐ-CP (Việt Nam):**
   - Thông báo rõ trong tin nhắn chào mừng (Zalo OA / Pairing) rằng nội dung trao đổi được xử lý bởi hệ thống AI (Google Gemini) và người dùng không nên gửi dữ liệu nhạy cảm cao (mật khẩu, số thẻ tín dụng, CCCD, hồ sơ bệnh án).
   - Hỗ trợ cơ chế xóa lịch sử phiên và dữ liệu cá nhân theo yêu cầu (xem [07-data-design.md](./07-data-design.md)).

---

## 8. Logging, Audit, Rate Limiting & Kiểm soát Chi phí

### 8.1. Logging và Audit
- Ghi log dạng JSON có cấu trúc (`timestamp`, `level`, `service`, `correlationId`, `channel`, `action`, `latencyMs`).
- **Bắt buộc Redaction/Masking:** Bộ lọc log tự động che các chuỗi khớp mẫu `AIza...` (Gemini key), `botToken` (`digits:secret`), `Bearer ...`, `access_token`, và nội dung tin nhắn nhạy cảm ở mức log `INFO` trong Production.
- Lưu bảng `audit_usage_logs` cho các hành động: gọi LLM, gửi tin OA CS API, từ chối xác thực webhook và kích hoạt n8n.

### 8.2. Rate Limiting (Đa tầng)
1. **Tầng Edge (Caddy):** Giới hạn kết nối đồng thời và tốc độ request theo IP cho các route không phải IP whitelist hoặc đường dẫn webhook công cộng.
2. **Tầng Adapter (NestJS `@nestjs/throttler` — `CONFIRMED`):**
   - Áp dụng `@SkipThrottle()` cho endpoint webhook Zalo OA (đã bảo vệ bằng chữ ký `X-ZEvent-Signature`) để tránh chặn nhầm khi Zalo gửi dồn nhiều tin nhắn hợp lệ cùng lúc (`CONFIRMED` lưu ý từ `docs.nestjs.com`).
   - Giới hạn tốc độ **theo từng `user_id` / `group_id`** trong logic nghiệp vụ (ví dụ tối đa `15 tin nhắn / phút` và `100 tin nhắn / ngày` cho người dùng thường).

### 8.3. Token Budget & Cost Control
- **Model Tiering:** Mặc định dùng `gemini-3.8-flash` hoặc `gemini-3.5-flash-lite`; chỉ cho phép chuyển sang `gemini-4-*` đối với Admin hoặc nhóm tác vụ coding/tài liệu phức tạp có quota riêng.
- **Giới hạn tham số gọi model:** Đặt `maxOutputTokens` rõ ràng để kiểm soát *thinking tokens* trên các model suy luận; giới hạn độ dài văn bản đầu vào mỗi tin nhắn và kích thước media tối đa `5 MB`.
- **Ngân sách Google Cloud Billing:** Cấu hình Budget Alerts ở các mốc `50%`, `80%`, `100%` ngân sách tháng và tự động kích hoạt chế độ hạ cấp (chỉ dùng Flash-Lite hoặc tạm ngưng nhận yêu cầu mới với thông báo bảo trì) khi chạm trần chi phí nội bộ.

---

## Tài liệu Liên quan
- Trước đó: [07-data-design.md](./07-data-design.md)
- Tiếp theo: [09-deployment-and-devops.md](./09-deployment-and-devops.md)
- Kiểm thử bảo mật & chi phí: [11-testing-strategy.md](./11-testing-strategy.md)
