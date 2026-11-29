# 05. Thiết kế Tích hợp (Integration Design)

> **Trạng thái tài liệu:** Tổng hợp giao thức đã xác minh (`2026-11-28`) và bản thiết kế Adapter đề xuất (`Blueprint`).  
> Mọi endpoint, header, giới hạn chưa được tài liệu chính thức khẳng định 100% đều được đánh dấu rõ để kiểm chứng trước khi lập trình.

---

## 1. Phân biệt Các Kênh Zalo & Quyết định Tích hợp

| Tiêu chí | Zalo Bot (`@openclaw/zalo`) | Zalo Official Account (OA) | Zalo Cá nhân (`@openclaw/zalouser`) |
|---|---|---|---|
| **Cổng quản lý / API** | Zalo Bot Platforms (`bot.zaloplatforms.com`) `CONFIRMED` | Zalo Developers (`developers.zalo.me`) & OA Manager (`oa.zalo.me`) `CONFIRMED` | Thư viện `zca-js` không chính thức `CONFIRMED` |
| **Tính chính thức** | Chính thức (dạng Bot Creator, plugin OpenClaw ở trạng thái *Experimental*) `CONFIRMED` | Chính thức (doanh nghiệp/tổ chức, cần OA xác thực cho API nâng cao) `CONFIRMED` | **Không chính thức** — rủi ro khóa tài khoản Zalo `CONFIRMED` |
| **Thành phần xử lý** | OpenClaw Zalo Channel Plugin (`@openclaw/zalo`) | NestJS OA Adapter → OpenClaw HTTP API | **Loại trừ (Out-of-Scope)** |
| **Cơ chế nhận tin** | Long-polling (`getUpdates`) HOẶC Webhook (`setWebhook`) — loại trừ lẫn nhau `CONFIRMED` | Bắt buộc HTTPS Webhook (`POST`), header `X-ZEvent-Signature` `CONFIRMED` | Event listener mô phỏng client `CONFIRMED` |
| **Xác thực** | `botToken` (`numeric_id:secret`) + `webhookSecret` (`X-Bot-Api-Secret-Token`) `CONFIRMED` | OAuth v4 (Access 25h, Refresh 3 tháng dùng 1 lần) + SHA-256 Webhook MAC `CONFIRMED` | Đăng nhập QR cá nhân |
| **Tương tác nhóm chat** | Hỗ trợ (mention-gated, `groupPolicy`) `CONFIRMED` | Chỉ hỗ trợ nhóm **GMF** do OA xác thực tạo/quản lý (`gmf10/50/100/1000`); **không** vào nhóm cá nhân thường `CONFIRMED` | Không áp dụng (loại trừ) |
| **Giới hạn độ dài text** | Tự động chunk tối đa `2.000` ký tự `CONFIRMED` | Giới hạn client Zalo tương tự; Adapter tự chunk `<= 2.000` ký tự `Blueprint` | Không áp dụng |
| **Giới hạn Media** | `mediaMaxMb: 5` (5 MB mặc định trong OpenClaw) `CONFIRMED` | Upload API: Ảnh JPG/PNG max `1 MB`; File PDF/DOC/DOCX/CSV max `5 MB` (lưu 7 ngày, 5.000 req/tháng) `CONFIRMED` | Không áp dụng |
| **Ràng buộc phản hồi** | Không có cửa sổ phí 48h như OA (kiểm tra chính sách rate limit `120 req/60s` tùy endpoint) `CONFIRMED` | CS API miễn phí trong **48 giờ** kể từ tương tác cuối của user; ngoài 48h tính phí theo gói `CONFIRMED` | Không áp dụng |

---

## 2. Zalo Bot Integration (`@openclaw/zalo`)

### 2.1. Chi tiết Kỹ thuật Đã xác minh (`docs.openclaw.ai`, `bot.zaloplatforms.com`)
- **Cài đặt:** `@openclaw/zalo` được đóng gói sẵn trong các bản OpenClaw mới hoặc cài thủ công qua `openclaw plugins install @openclaw/zalo` (`CONFIRMED`).
- **Base API nền tảng:** `https://bot.zaloplatforms.com/bot<TOKEN>` / `https://bot-api.zaloplatforms.com/bot<TOKEN>/...` với các phương thức cốt lõi đã xác nhận: `getUpdates`, `setWebhook`, `sendMessage`, `sendPhoto`, `sendSticker`, `sendChatAction` (`CONFIRMED`).
- **Hai chế độ nhận sự kiện (loại trừ lẫn nhau):**
  1. **Long-polling (`getUpdates`):** Mặc định khi không cấu hình `webhookUrl`. Dùng cho Local Development trên Windows WSL2 và MVP.
  2. **Webhook (`setWebhook`):** Kích hoạt khi đặt `webhookUrl` (bắt buộc HTTPS) và `webhookSecret` (`8–256` ký tự). Zalo Bot gửi header `X-Bot-Api-Secret-Token` để đối chiếu (`CONFIRMED`).
- **Chính sách truy cập (`CONFIRMED`):**
  - `dmPolicy`: `"pairing"` (mặc định — yêu cầu duyệt mã pairing qua CLI), `"allowlist"`, `"open"`, `"disabled"`.
  - `groupPolicy`: `"open"`, `"allowlist"`, `"disabled"`, kết hợp `groupAllowFrom` và **mention-gating** (chỉ trả lời khi bị `@tag`).
- **Tính năng `NOT SUPPORTED` trên `@openclaw/zalo`:** Reactions, Threads, Polls, Native commands, Reply-to / Quote (`fixed off`).

### 2.2. Blueprint Cấu hình Tham chiếu (`openclaw.json` — Chưa triển khai)
```json5
// BLUEPRINT ĐỀ XUẤT — KHÔNG PHẢI FILE CẤU HÌNH ĐÃ TRIỂN KHAI
{
  channels: {
    zalo: {
      enabled: true,
      accounts: {
        default: {
          botToken: "${ZALO_BOT_TOKEN}",
          dmPolicy: "pairing",
          groupPolicy: "allowlist",
          groupAllowFrom: ["<GROUP_ID_1>"],
          mediaMaxMb: 5,
          // Chỉ bật 2 dòng dưới ở Production HTTPS (tắt khi dùng Long-polling ở Local):
          // webhookUrl: "https://bot.yourdomain.com/webhook/zalo",
          // webhookSecret: "${ZALO_BOT_WEBHOOK_SECRET}",
        },
      },
    },
  },
}
```

### 2.3. Điểm Đã xác minh & Điểm Cần xác minh cho Zalo Bot
- `CONFIRMED` *(Đã xác minh thực tế 2026-11-29 trên `@openclaw/zalo@2026.11.10`)*: Kênh Zalo Bot hỗ trợ nhận **Văn bản** (`message.text.received`) và **Hình ảnh** (`message.image.received`).
- `NOT SUPPORTED` *(Đã xác minh thực tế 2026-11-29)*: Gửi/nhận file tài liệu (`PDF`/`DOCX`/`CSV`), `audio/voice` và `video` qua Zalo Bot Platform & `@openclaw/zalo` (rơi vào `message.unsupported.received`, không có URL tệp đính kèm). Nhận tệp trực tiếp chỉ khả dụng ở kênh **Zalo OA** (Phase 3).
- `PARTIALLY CONFIRMED`: Bot trong nhóm có nhận được sự kiện các tin nhắn *không tag* từ server Zalo hay bị server Zalo lọc trước (ảnh hưởng trực tiếp thiết kế Skill Chat Summary).
- `UNVERIFIED`: Có tồn tại endpoint đọc lại lịch sử tin nhắn cũ trước khi Bot vào nhóm hay không.

---

## 3. Zalo OA Integration (NestJS Adapter — Phase 3)

### 3.1. Xác thực OAuth v4 & Token Rotation (`CONFIRMED` từ `developers.zalo.me`)
- **Authorization Code:** Dùng 1 lần, hiệu lực `10 phút`.
- **OA Access Token:** Hiệu lực **`25 giờ`**, truyền qua header `access_token` khi gọi `https://openapi.zalo.me/...`.
- **OA Refresh Token:** Hiệu lực **`3 tháng`**, **CHỈ DÙNG ĐƯỢC 1 LẦN** (`single-use`). Ngay khi đổi thành công, cặp token mới được cấp và refresh token cũ bị vô hiệu hóa lập tức (`CONFIRMED`).

#### Luồng Bảo vệ Token Rotation (Blueprint)
```mermaid
sequenceDiagram
    autonumber
    participant WK as "NestJS Worker A / Worker B"
    participant TM as "TokenManagerService"
    participant PG as "PostgreSQL (oauth_tokens)"
    participant ZOA as "Zalo OAuth v4 Server"

    WK->>TM: "getValidAccessToken(oaId)"
    TM->>PG: "SELECT token WHERE expires_at > now() + 30m"
    alt "Access Token còn hạn"
        PG-->>TM: "Trả token đã giải mã"
        TM-->>WK: "access_token"
    else "Sắp hết hạn hoặc nhận lỗi token expired"
        TM->>PG: "BEGIN; SELECT ... FOR UPDATE (Advisory/Row Lock)"
        PG-->>TM: "Đọc bản ghi mới nhất (Double-check expires_at)"
        alt "Worker khác vừa refresh xong"
            PG-->>TM: "Trả token mới đã cập nhật"
        else "Chưa ai refresh"
            TM->>ZOA: "POST oauth.zaloapp.com/v4/oa/access_token (refresh_token)"
            ZOA-->>TM: "access_token mới (25h) + refresh_token mới (3 tháng)"
            TM->>PG: "Mã hóa AES-256-GCM & UPDATE oauth_tokens"
        end
        TM->>PG: "COMMIT (Giải phóng Lock)"
        TM-->>WK: "access_token mới"
    end
```

### 3.2. Webhook Verification & Danh sách Sự kiện
- **Endpoint đề xuất trên NestJS:** `POST /webhooks/zalo-oa`.
- **Cấu hình bắt buộc trên NestJS (`CONFIRMED` từ `docs.nestjs.com`):** Khởi tạo app với `{ rawBody: true }` và đọc `req.rawBody` (`RawBodyRequest<Request>`) để giữ nguyên chuỗi JSON gốc trước khi parse.
- **Công thức xác thực `X-ZEvent-Signature` (`CONFIRMED`):**
  - `mac = sha256(appId + data + timeStamp + OAsecretKey)`, trong đó `data` là chuỗi JSON thô của body.
  - Dùng so sánh thời gian hằng số (`crypto.timingSafeEqual`) để chống timing attack.
  - **Điểm `PARTIALLY CONFIRMED`:** Cần kiểm tra thực tế trên Webhook sandbox xem header `X-ZEvent-Signature` có tiền tố `mac=` hay chỉ chuỗi hex thuần để strip chính xác trước khi so sánh.
- **Yêu cầu thời gian phản hồi:** Trả `HTTP 200 OK` trong vòng **`<= 2 giây`** (`CONFIRMED`).
- **Các sự kiện đã xác nhận (`CONFIRMED`):**
  - Chat 1-1: `user_send_text`, `user_send_image`, `user_send_file`, `user_send_link`, `user_send_video`, `user_send_audio`, `user_send_sticker`, `user_send_gif`, `user_send_location`, `user_send_business_card`, `follow`, `unfollow`.
  - Nhóm GMF (chỉ khi OA xác thực + gói trả phí): `user_send_group_text`, `user_send_group_image`, `user_send_group_link`, `user_send_group_audio`, `user_send_group_video`, `user_send_group_file`, `user_send_group_sticker`, `user_send_group_gif`, `user_send_group_business_card`, cùng nhóm sự kiện `oa_send_group_*`.

### 3.3. Gửi Tin nhắn Phản hồi & Hạn mức Zalo OA
- **CS API (1-1) (`CONFIRMED`):** `POST https://openapi.zalo.me/v3.0/oa/message/cs`, header `access_token`, `Content-Type: application/json`.
- **Cửa sổ 48 giờ (`CONFIRMED`):** Miễn phí cho tin nhắn tư vấn gửi trong vòng **48 giờ** tính từ lần tương tác cuối cùng hợp lệ của người dùng. NestJS Adapter cần lưu `last_user_interaction_at` để kiểm tra trước khi gửi, tránh phát sinh cước ngoài ý muốn khi gửi tin chủ động ngoài 48 giờ (trừ khi quản trị viên bật cờ cho phép).
- **Nhóm GMF (`CONFIRMED`):** Khởi tạo qua `/v3.0/oa/group/creategroupwithoa` (cần `asset_id` từ `/v3.0/oa/quota/group`, tối đa 99 thành viên lúc tạo, bắt buộc có ít nhất 1 admin OA; các gói `gmf10`, `gmf50`, `gmf100`, `gmf1000`).
- **Rate Limit OA (`CONFIRMED`):** Khi vượt ngưỡng theo gói, OpenAPI trả mã lỗi **`-32`** và các header `X-RateLimit-Limit`, `X-RateLimit-Remain`. NestJS HTTP client phải đọc các header này để điều tiết tốc độ gọi API.

---

## 4. OpenClaw Integration (NestJS ↔ OpenClaw Gateway)

### 4.1. Giao tiếp Nội bộ (`CONFIRMED` từ `docs.openclaw.ai`)
OpenClaw Gateway mặc định lắng nghe trên cổng `18789`. Hai endpoint HTTP OpenAI-compatible tắt mặc định và cần opt-in trong `openclaw.json`:
- `gateway.http.endpoints.responses.enabled: true` → `POST /v1/responses`
- `gateway.http.endpoints.chatCompletions.enabled: true` → `POST /v1/chat/completions`

**Quy ước gọi từ NestJS tới OpenClaw (chỉ qua mạng nội bộ Docker `http://openclaw:18789`):**
- **Authentication:** `Authorization: Bearer ${OPENCLAW_GATEWAY_TOKEN}` *(Lưu ý bảo mật `CONFIRMED`: token này có quyền operator đầy đủ, tuyệt đối không expose cổng `18789` ra internet).*
- **Chọn Agent:** Header `x-openclaw-agent-id: main` (hoặc truyền `model: "openclaw:main"`).
- **Quản lý Session (`CONFIRMED`):** Header `x-openclaw-session-key`:
  - Cho 1-1 OA: `zalo-oa:dm:<user_id_by_app_or_sender_id>`
  - Cho nhóm GMF OA: `zalo-oa:group:<group_id>`
  - **Ràng buộc bảo mật:** Cấm tuyệt đối dùng các prefix dành riêng của OpenClaw (`subagent:`, `cron:`, `acp:` — gây lỗi `400 invalid_request_error`), và NestJS phải tự sinh `sessionKey` phía server, không nhận trực tiếp từ input người dùng.
- **Điểm cần xác minh (`PARTIALLY CONFIRMED`):** Khả năng chuyển tiếp payload đa phương thức (ảnh base64/URL, file PDF, video) qua `/v1/responses` hoặc `/v1/chat/completions` của OpenClaw tới provider `google` cần test thực nghiệm trước khi code Phase 3.

---

## 5. Gemini API Integration (`CONFIRMED` từ `ai.google.dev`)

- **Cấu hình tại OpenClaw:** Provider `google`, sử dụng `GEMINI_API_KEY` (hoặc `GOOGLE_API_KEY`). Kiểm tra danh sách model đồng bộ qua `openclaw models list --provider google`.
- **Chiến lược Model Tiering (Blueprint):**
  - *Mặc định (chat thường, dịch thuật, tóm tắt ngắn):* `google/gemini-3.8-flash` hoặc `google/gemini-3.5-flash-lite`.
  - *Nâng cao (coding phức tạp, tài liệu dày, suy luận nhiều bước):* `google/gemini-4-hydrogen` hoặc `google/gemini-4-argon` (kiểm soát `maxOutputTokens` vì giá output tính cả *thinking tokens*).
- **Năng lực gốc sử dụng:**
  - **Google Search Grounding & URL Context:** Phục vụ Skill Web Research và đọc liên kết mà không cần duy trì search API ngoài.
  - **Files API:** Dành cho file/video lớn (tối đa `2 GB/file`, TTL tự xóa sau `48 giờ`, tổng dung lượng `20 GB` trên Paid Tier).
- **Rate Limits & Xử lý lỗi:** Giới hạn theo Google Cloud Project (`RPM`, `TPM`, `RPD`, reset `00:00 Pacific Time`). Khi gặp `HTTP 429 RESOURCE_EXHAUSTED`, áp dụng Exponential Backoff + Jitter, hoặc chuyển dự phòng sang model Flash nhẹ hơn.

---

## 6. n8n Integration (Phase 4)

Nguyên tắc #5: **n8n xử lý workflow tự động hóa, không thay thế OpenClaw Agent Runtime.**

### 6.1. Hai chiều Tích hợp Đã xác minh (`docs.openclaw.ai` & `docs.n8n.io`)
1. **Chiều 1: n8n → OpenClaw (Tác vụ chủ động theo lịch / sự kiện ngoài)**
   - n8n dùng node **HTTP Request** gọi `POST http://openclaw:18789/hooks/agent` (hoặc `/hooks/wake`).
   - **Xác thực bắt buộc (`CONFIRMED`):** Dùng `OPENCLAW_HOOKS_TOKEN` cấu hình riêng trong `hooks.token` (KHÔNG tái sử dụng `OPENCLAW_GATEWAY_TOKEN`). Truyền qua header `Authorization: Bearer <token>` hoặc `x-openclaw-token` (OpenClaw từ chối query string với HTTP `400`).
   - Cấu hình `hooks.allowedAgentIds: ["main"]` và `hooks.allowRequestSessionKey: false` để giới hạn bề mặt tấn công.
2. **Chiều 2: OpenClaw → n8n (Agent kích hoạt workflow ngoài)**
   - Đóng gói thành Tool hoặc MCP tool chỉ cho phép gọi danh sách webhook n8n được whitelist (`N8N_WEBHOOK_BASE_URL/webhook/<workflow-slug>`).
   - **Xác thực bắt buộc:** Webhook Trigger bên n8n bật **Header Auth** (ví dụ header `X-N8N-Webhook-Secret`), không để webhook n8n công khai không xác thực.
   - Bắt buộc qua bước xác nhận (human-in-the-loop) đối với các workflow có tác động thay đổi dữ liệu bên ngoài (gửi email, ghi CRM, xóa bản ghi).

---

## 7. Webhook Architecture & Message Normalization (Blueprint)

### 7.1. Chuẩn hóa Tin nhắn tại NestJS Adapter (`NormalizedInboundMessage`)
Để OpenClaw và tầng nghiệp vụ xử lý đồng nhất tin nhắn từ nhiều sự kiện khác nhau của Zalo OA (`user_send_text`, `user_send_image`, `user_send_file`, `user_send_group_*`), NestJS chuẩn hóa payload thô về một cấu trúc nội bộ trước khi gọi OpenClaw:

```json
// BLUEPRINT CẤU TRÚC CHUẨN HÓA NỘI BỘ (ĐỀ XUẤT)
{
  "channel": "zalo-oa",
  "eventId": "msg_abc123",
  "eventName": "user_send_text",
  "chatType": "dm",
  "senderId": "8756287263669629130",
  "userIdByApp": "8109713063707884003",
  "conversationId": "zalo-oa:dm:8756287263669629130",
  "oaId": "607812198688816074",
  "timestampMs": 1696908900672,
  "text": "Tóm tắt giúp tôi file đính kèm này",
  "attachments": [
    {
      "type": "file",
      "url": "https://...",
      "mimeType": "application/pdf",
      "fileName": "report.pdf",
      "sizeBytes": 1048576
    }
  ]
}
```

### 7.2. Media Handling (Xử lý Đa phương tiện theo Giới hạn Thực tế)
| Loại Media | Kênh Zalo Bot (`@openclaw/zalo`) | Kênh Zalo OA (NestJS Adapter) | Hướng xử lý tới Gemini |
|---|---|---|---|
| **Hình ảnh** | Hỗ trợ inbound & outbound (`sendPhoto`), giới hạn `mediaMaxMb: 5`. `CONFIRMED` | Inbound `user_send_image` (`CONFIRMED`); Outbound upload `/v2.0/oa/upload/image` (JPG/PNG, max **1 MB**). `CONFIRMED` | Tải tạm về memory/tmp, kiểm tra MIME/size, truyền sang Gemini Vision, xóa file tạm sau xử lý. |
| **Tài liệu (PDF/DOCX/CSV)** | **`NOT SUPPORTED`** qua `@openclaw/zalo@2026.11.10` (rơi vào `message.unsupported.received`, không kèm file URL; đã test PDF thật `2026-11-29`). | Inbound `user_send_file` (`CONFIRMED`); Outbound upload `/v2.0/oa/upload/file` (PDF/DOC/DOCX/CSV, max **5 MB**, lưu 7 ngày). `CONFIRMED` | Trên Zalo Bot: yêu cầu người dùng chụp ảnh trang tài liệu, dán text hoặc gửi URL. Trên Zalo OA (Phase 3): PDF đưa thẳng qua Gemini native PDF/Files API; DOCX/CSV trích xuất text sạch. |
| **Liên kết (URL)** | Nhận dạng dưới dạng text/link, xử lý qua Gemini URL Context & Grounding. `CONFIRMED` | Sự kiện `user_send_link` (`CONFIRMED`). | Validate URL (chặn private IP / SSRF — xem `08-security`), dùng URL Context/Grounding. |
| **Video & Audio** | **`NOT SUPPORTED`** qua `@openclaw/zalo@2026.11.10` (đã xác minh từ schema event của plugin `2026-11-29`). | Inbound `user_send_video`, `user_send_audio` (`CONFIRMED`); Outbound qua CS API v3 cần test sandbox. `PARTIALLY CONFIRMED` | Trên Zalo OA (Phase 3): nếu tải được hợp lệ và `<= mediaMaxMb`, upload qua Gemini Files API (TTL 48h), xóa ngay sau khi phân tích nếu không dùng lại. |

---

## 8. Retry, Idempotency và Error Handling

1. **Idempotency cho Webhook OA:**
   - Dùng `msg_id` (kết hợp `channel` + `oa_id`) làm khóa duy nhất trong bảng `webhook_events`.
   - Khi nhận `POST /webhooks/zalo-oa`, thực hiện `INSERT ... ON CONFLICT DO NOTHING`. Nếu đã tồn tại, trả `200 OK` ngay và không đẩy job mới.
2. **Chiến lược Retry có kiểm soát:**
   - Gọi Gemini API hoặc OpenClaw HTTP bị lỗi mạng/`429`/`5xx`: thử lại tối đa `3` lần với Exponential Backoff (`2s → 4s → 8s` + jitter).
   - Gọi Zalo OA API bị lỗi `-32` (Rate limit): tạm dừng theo header `X-RateLimit-*` hoặc đưa lại vào queue delay.
   - Gọi Zalo OA API báo Access Token hết hạn ngoài dự kiến: ép refresh có lock `1` lần duy nhất và retry request đó `1` lần.
3. **Timeout & Ngắt mạch:**
   - HTTP timeout chuẩn: OpenClaw `/v1/responses` (`60s–90s` tùy tác vụ), Zalo OA CS API (`10s`), n8n webhook (`15s`).
   - Giới hạn kích thước đầu vào để tránh OOM khi tải media (stream download có kiểm tra `Content-Length` và byte counter trước khi ghi ra đĩa).

---

## Tài liệu Liên quan
- Trước đó: [04-technology-stack.md](./04-technology-stack.md)
- Tiếp theo: [06-agent-design.md](./06-agent-design.md)
- Quyết định tích hợp: [ADR-003-zalo-integration.md](../adr/ADR-003-zalo-integration.md)
