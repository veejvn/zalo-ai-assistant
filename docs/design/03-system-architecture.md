# 03. Kiến trúc Hệ thống (System Architecture)

> **Trạng thái tài liệu:** Phân tách rõ **Kiến trúc đã xác minh** (`CONFIRMED`) và **Kiến trúc đề xuất** (`Blueprint`). Hiện tại **chưa triển khai code**.  
> **Thời điểm đối chiếu:** `2026-11-28`

---

## 1. Tổng quan Kiến trúc

Hệ thống **Zalo AI Assistant** được thiết kế theo mô hình **Modular Monolith / Hub-and-Spoke gọn nhẹ**, lấy **OpenClaw Gateway** làm hạt nhân xử lý AI Agent duy nhất cho mọi kênh đầu vào:

- **Luồng trực tiếp (Phase 1–2 MVP):** Người dùng Zalo Bot tương tác trực tiếp với **OpenClaw** thông qua kênh tích hợp sẵn `@openclaw/zalo` (`CONFIRMED`). Không cần qua NestJS hay PostgreSQL ở giai đoạn đầu.
- **Luồng qua Adapter (Phase 3):** Người dùng Zalo Official Account (OA) gửi tin nhắn qua **NestJS Zalo OA Adapter**, dịch vụ này lo nghiệp vụ đặc thù của Zalo OA (OAuth v4 token rotation, xác thực chữ ký `X-ZEvent-Signature`, idempotency, cửa sổ CS 48h, nhóm GMF) rồi gọi nội bộ vào **OpenClaw Gateway HTTP API** (`POST /v1/responses` hoặc `POST /v1/chat/completions`) (`CONFIRMED`).
- **Luồng Tự động hóa (Phase 4):** **n8n** kết nối hai chiều với OpenClaw qua HTTP Hooks (`/hooks/agent`, `/hooks/wake`) hoặc Tool/Webhook có xác thực, chỉ xử lý workflow ngoài mà không thay thế Agent Runtime (`CONFIRMED`).

---

## 2. Sơ đồ Kiến trúc Tổng thể (System Architecture Diagram)

```mermaid
flowchart TB
    subgraph External["Nền tảng Bên ngoài (External Platforms)"]
        ZBUser["Người dùng / Nhóm Zalo Bot"]
        ZOAUser["Người dùng / Nhóm GMF Zalo OA"]
        ZBotAPI["Zalo Bot Platform (bot.zaloplatforms.com)"]
        ZOAAPI["Zalo OA OpenAPI (openapi.zalo.me)"]
        Gemini["Google Gemini API (ai.google.dev)"]
    end

    subgraph Edge["Tầng Biên Mạng (Edge / Reverse Proxy)"]
        Caddy["Caddy Reverse Proxy (TLS 443)"]
    end

    subgraph Core["Mạng Nội bộ Docker (Internal Network - Blueprint)"]
        OpenClaw["OpenClaw Gateway (:18789) - Agent Core, Skills, Memory"]
        ZaloPlugin["Channel Plugin (@openclaw/zalo)"]
        NestOA["NestJS Zalo OA Adapter (Phase 3)"]
        N8N["n8n Automation Engine (Phase 4)"]
        PG["PostgreSQL (App State, OA Tokens, Idempotency, n8n DB)"]
        Redis["Redis / BullMQ (Optional - Phase 3/5 khi tải cao)"]
    end

    ZBUser <-->|"DM / Mention Nhóm"| ZBotAPI
    ZOAUser <-->|"Tin nhắn 1-1 / GMF"| ZOAAPI

    ZBotAPI <-->|"Long-polling (MVP) hoặc HTTPS Webhook"| Caddy
    Caddy <-->|"Route /webhook/zalo-bot (nếu dùng Webhook)"| ZaloPlugin
    ZBotAPI <-.->|"Outbound HTTPS getUpdates/send*"| ZaloPlugin

    ZOAAPI -->|"POST Webhook + X-ZEvent-Signature"| Caddy
    Caddy -->|"Forward rawBody"| NestOA
    NestOA -->|"POST /v3.0/oa/message/cs & OAuth v4"| ZOAAPI

    ZaloPlugin <-->|"Internal Channel Bus"| OpenClaw
    NestOA <-->|"HTTP /v1/responses hoặc /v1/chat/completions (Bearer Token)"| OpenClaw

    OpenClaw <-->|"Provider google (HTTPS)"| Gemini
    NestOA <-->|"SQL (Prisma/TypeORM)"| PG
    NestOA <-.->|"Async Queue (Optional)"| Redis

    N8N -->|"POST /hooks/agent (hooks.token)"| OpenClaw
    OpenClaw -.->|"Tool HTTP Call (Header Auth)"| N8N
    N8N <-->|"Workflow DB"| PG
```

> **Ghi chú sơ đồ:** Các đường nét đứt (`-.->`) là thành phần kích hoạt theo cấu hình/giai đoạn (Webhook thay cho Long-polling; Redis/BullMQ tùy chọn; OpenClaw gọi tool ra n8n).

---

## 3. Các Thành phần và Trách nhiệm

| Thành phần | Trạng thái xác minh | Trách nhiệm chính | Không làm gì |
|---|---|---|---|
| **Caddy** | `CONFIRMED` (Caddy v2) | Terminate TLS/HTTPS tự động (Let's Encrypt), reverse proxy tới Zalo OA webhook, Zalo Bot webhook (nếu bật) và n8n webhook. | Không mở public port của OpenClaw `/v1/*`, PostgreSQL hay Redis. |
| **OpenClaw Gateway** | `CONFIRMED` | Trung tâm Agent Runtime (`:18789`), quản lý Single Agent, nạp Skills (`SKILL.md`), thực thi Tools, quản lý Memory file-first (`MEMORY.md`, SQLite hybrid) và Sessions (`dmScope`). | Không gánh nghiệp vụ OAuth v4 hay quản lý quota gói cước của Zalo OA. |
| **`@openclaw/zalo`** | `CONFIRMED` (Experimental) | Kết nối trực tiếp Zalo Bot API (Long-polling `getUpdates` hoặc Webhook `setWebhook`), xử lý `dmPolicy`/`groupPolicy`, mention-gating, chunking 2.000 ký tự, giới hạn `mediaMaxMb`. | Không kết nối Zalo OA, không tự động hóa tài khoản cá nhân (`zalouser`). |
| **NestJS OA Adapter** | `CONFIRMED` (Framework) / `Blueprint` (App) | Nhận Webhook Zalo OA, xác thực `X-ZEvent-Signature` từ `rawBody`, kiểm tra idempotency, trả `200 OK` ≤ 2s, chuẩn hóa message, quản lý OAuth v4 token rotation (25h/3 tháng), gửi tin qua CS API v3 và kiểm soát cửa sổ 48h. | Không tự viết vòng lặp LLM/Agent hay lưu trữ vector memory thay OpenClaw. |
| **Google Gemini API** | `CONFIRMED` | Cung cấp suy luận ngôn ngữ, đa phương thức (ảnh, tài liệu, video/audio), Google Search Grounding, URL Context và Files API. | Không trực tiếp quản lý phiên chat hay dữ liệu người dùng Zalo. |
| **PostgreSQL** | `CONFIRMED` | Lưu trạng thái ứng dụng ngoài phạm vi OpenClaw: `oauth_tokens` (mã hóa), `webhook_events` (idempotency), `users`/`groups`/`conversations`, `messages` (OA/chuẩn hóa), `agent_sessions` mapping, `audit_usage_logs` và database của n8n. | Không lưu trùng bản sao `MEMORY.md` hay transcript nội bộ của OpenClaw. |
| **Redis / BullMQ** | `CONFIRMED` (Optional) | Hàng đợi xử lý bất đồng bộ cho NestJS OA Adapter (và Queue Mode cho n8n) khi lưu lượng webhook tăng cao. Ở Phase 1–2 và tải thấp Phase 3 dùng xử lý in-process/PostgreSQL là đủ. | Không dùng ở Phase 1–2 MVP. |
| **n8n** | `CONFIRMED` | Điều phối workflow tự động hóa theo lịch hoặc sự kiện ngoài (CRM, Sheets, Email, báo cáo định kỳ), gọi OpenClaw qua `/hooks/agent`. | Không thay thế OpenClaw làm bộ não hội thoại trực tiếp. |

---

## 4. Luồng Dữ liệu và Luồng Xử lý Tin nhắn

### 4.1. Luồng Tin nhắn Zalo Bot (Phase 1–2 MVP)

Zalo Bot hỗ trợ hai chế độ nhận tin nhắn **loại trừ lẫn nhau** (`CONFIRMED`):
1. **Long-polling (`getUpdates`):** Mặc định trong `@openclaw/zalo`. Phù hợp Local Dev (WSL2) và MVP vì không cần public HTTPS URL.
2. **Webhook (`setWebhook`):** Bắt buộc dùng HTTPS và `webhookSecret` (`X-Bot-Api-Secret-Token`). Phù hợp Production để giảm độ trễ và tránh polling liên tục.

```mermaid
sequenceDiagram
    autonumber
    participant U as "Người dùng / Nhóm Zalo"
    participant ZB as "Zalo Bot Platform"
    participant CD as "Caddy (HTTPS - Prod Webhook)"
    participant ZP as "OpenClaw (@openclaw/zalo)"
    participant AG as "OpenClaw Agent Core"
    participant GM as "Google Gemini API"

    alt "Chế độ Long-Polling (Local / MVP)"
        ZP->>ZB: "POST /bot<TOKEN>/getUpdates"
        ZB-->>ZP: "Danh sách updates mới"
    else "Chế độ Webhook (Production)"
        U->>ZB: "Gửi tin nhắn DM hoặc @mention trong nhóm"
        ZB->>CD: "POST webhookUrl + X-Bot-Api-Secret-Token"
        CD->>ZP: "Proxy nội bộ tới Gateway"
        ZP-->>CD: "200 OK"
        CD-->>ZB: "200 OK"
    end

    ZP->>ZP: "Kiểm tra dmPolicy / groupPolicy & mention-gated"
    alt "Chưa pairing hoặc không hợp lệ"
        ZP->>ZB: "Trả mã pairing hoặc bỏ qua"
    else "Hợp lệ"
        ZP->>AG: "Chuyển tin nhắn chuẩn hóa + Session Key"
        AG->>AG: "Nạp Skills, Memory & XML-wrap dữ liệu untrusted"
        AG->>GM: "Gọi Gemini API (Text / Multimodal / Tools)"
        GM-->>AG: "Kết quả suy luận"
        AG->>ZP: "Phản hồi văn bản / media"
        ZP->>ZP: "Chunking <= 2000 ký tự/tin nhắn"
        ZP->>ZB: "POST sendMessage / sendPhoto"
        ZB-->>U: "Hiển thị phản hồi trên Zalo"
    end
```

### 4.2. Luồng Tin nhắn Zalo Official Account (Phase 3)

Zalo OA yêu cầu phản hồi HTTP `200 OK` trong vòng **≤ 2 giây** (`CONFIRMED`). Do AI xử lý mất `2–20 giây`, NestJS Adapter bắt buộc tách **tầng tiếp nhận đồng bộ** (xác thực + lưu idempotency + trả `200 OK`) khỏi **tầng xử lý bất đồng bộ** (gọi OpenClaw + gửi lại qua CS API v3).

```mermaid
sequenceDiagram
    autonumber
    participant U as "Người dùng Zalo"
    participant ZOA as "Zalo OA OpenAPI"
    participant CD as "Caddy Reverse Proxy"
    participant API as "NestJS Webhook Controller"
    participant DB as "PostgreSQL"
    participant WK as "NestJS Async Worker (hoặc BullMQ)"
    participant OC as "OpenClaw Gateway HTTP (/v1/responses)"
    participant GM as "Google Gemini API"

    U->>ZOA: "Nhắn tin tới OA (hoặc nhóm GMF)"
    ZOA->>CD: "POST /webhooks/zalo-oa + Header X-ZEvent-Signature"
    CD->>API: "Forward HTTP + Raw Body"
    API->>API: "Verify SHA256(appId + rawBody + timestamp + OAsecretKey)"
    alt "Chữ ký không hợp lệ"
        API-->>ZOA: "401 Unauthorized"
    else "Chữ ký hợp lệ"
        API->>DB: "INSERT webhook_events ON CONFLICT (msg_id) DO NOTHING"
        alt "Sự kiện trùng lặp (Retry từ Zalo)"
            API-->>ZOA: "200 OK (Bỏ qua xử lý lặp)"
        else "Sự kiện mới"
            API->>WK: "Đẩy job xử lý nền (In-process / BullMQ)"
            API-->>ZOA: "200 OK (trong <= 2s)"
        end
    end

    WK->>WK: "Chuẩn hóa payload, tải media tạm nếu có"
    WK->>DB: "Tra cứu / tạo conversation & agent_sessions"
    WK->>OC: "POST /v1/responses (Bearer Token, x-openclaw-session-key)"
    OC->>GM: "Suy luận Gemini + Skills + Memory"
    GM-->>OC: "Câu trả lời"
    OC-->>WK: "JSON Response"
    WK->>DB: "Lấy OA Access Token (Lock & Refresh nếu sắp hết hạn 25h)"
    WK->>ZOA: "POST /v3.0/oa/message/cs (trong cửa sổ 48h, chunk <= 2000 ký tự)"
    ZOA-->>U: "Hiển thị tin nhắn OA"
    WK->>DB: "Ghi log message & audit_usage_logs"
```

---

## 5. Luồng Xử lý Yêu cầu AI (Tóm tắt)

Luồng chi tiết bên trong OpenClaw (Session Resolution, Context Assembly, Tool Sandbox Gate, Memory Provenance) được trình bày đầy đủ kèm Sequence Diagram tại [06-agent-design.md](./06-agent-design.md). Tổng quan gồm 5 bước:
1. **Session & Policy Gate:** Ánh xạ `sessionKey` (`per-account-channel-peer` hoặc `zalo-oa:dm:<userId>`), kiểm tra quyền truy cập.
2. **Context & Untrusted Framing:** Nạp `SOUL.md`, `AGENTS.md`, `USER.md`, kết quả `memory_search`, lịch sử phiên và bọc dữ liệu người dùng/file/web trong ranh giới chống Prompt Injection.
3. **Skill Selection & Model Routing:** Chọn Skill `SKILL.md` phù hợp và gọi Gemini API (Flash mặc định hoặc Gemini 4 cho bài toán phức tạp).
4. **Tool Execution (nếu cần):** Thực thi qua policy whitelist; nếu dùng sandbox hoặc MCP tools phải đi qua lớp kiểm duyệt `tools.sandbox.tools`.
5. **Memory Update & Formatting:** Ghi nhận sự kiện ngắn hạn vào `memory/YYYY-MM-DD.md` (chỉ thông tin sạch, đã kiểm chứng provenance), định dạng câu trả lời phù hợp hiển thị trên Zalo.

---

## 6. Luồng Xử lý Lỗi, Retry và Độ chịu lỗi (Error & Retry Flow)

```mermaid
flowchart LR
    Err["Phát sinh lỗi xử lý"] --> Type{"Phân loại lỗi"}

    Type -->|"Chữ ký Webhook sai / Token giả"| Reject["Từ chối 401/403 & Ghi Audit Log (Không Retry)"]
    Type -->|"Payload trùng msg_id"| Dedup["Trả 200 OK & Bỏ qua (Idempotent)"]
    Type -->|"Gemini 429 hoặc 5xx tạm thời"| Backoff["Exponential Backoff + Jitter (Tối đa 3 lần)"]
    Type -->|"Zalo OA Access Token hết hạn (25h)"| Refresh["Acquire DB Lock -> Refresh OAuth v4 -> Retry 1 lần"]
    Type -->|"Zalo OA Rate Limit (-32) / Timeout"| DelayRetry["Đợi theo header X-RateLimit hoặc Queue Retry"]

    Backoff -->|"Thành công"| Done["Gửi phản hồi tới người dùng"]
    Backoff -->|"Thất bại sau 3 lần"| Fallback["Fallback model dự phòng hoặc Trả thông báo bận thân thiện"]
    Refresh -->|"Refresh thất bại (Refresh Token hết hạn 3 tháng)"| Alert["Ghi lỗi CRITICAL + Cảnh báo Admin re-auth OA"]
    DelayRetry -->|"Vượt max attempts"| DLQ["Lưu trạng thái FAILED / Dead-Letter để kiểm tra thủ công"]
```

### Nguyên tắc xử lý lỗi cốt lõi
- **Không im lặng nuốt lỗi ở luồng người dùng:** Nếu Gemini quá tải hoặc file vượt dung lượng cho phép, trả thông báo ngắn gọn, dễ hiểu bằng tiếng Việt (không lộ stack trace hay API key).
- **Bảo vệ Refresh Token dùng 1 lần của Zalo OA:** Vì Refresh Token OAuth v4 bị vô hiệu hóa ngay sau 1 lần dùng (`CONFIRMED`), mọi yêu cầu refresh đồng thời phải đi qua **khóa phân tán / transaction lock trên PostgreSQL** để tránh race condition làm mất hiệu lực token toàn hệ thống.
- **Fail-safe cho Webhook:** Bất kỳ lỗi nội bộ nào sau khi đã ghi nhận `webhook_events` đều không được làm Zalo retry vô hạn; việc retry nằm dưới quyền kiểm soát của worker nội bộ.

---

## Tài liệu Liên quan
- Tiếp theo: [04-technology-stack.md](./04-technology-stack.md)
- Chi tiết tích hợp: [05-integration-design.md](./05-integration-design.md)
- Chi tiết Agent: [06-agent-design.md](./06-agent-design.md)
