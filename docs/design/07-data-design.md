# 07. Thiết kế Dữ liệu (Data Design)

> **Trạng thái tài liệu:** Kiến trúc đề xuất (`Blueprint`) tuân thủ Nguyên tắc #6, #7, #8 (không thiết kế phức tạp khi chưa cần thiết, chỉ lưu dữ liệu được API và quyền truy cập cho phép).  
> **Lưu ý:** Ở **Phase 1–2 (Zalo Bot MVP)**, hệ thống dùng trực tiếp lưu trữ file-first & SQLite tích hợp của OpenClaw, **chưa cần khởi tạo PostgreSQL**. PostgreSQL được kích hoạt từ **Phase 3** (NestJS Zalo OA Adapter) và **Phase 4** (n8n).

---

## 1. Phân định Ranh giới Dữ liệu: OpenClaw vs PostgreSQL

Nguyên tắc quan trọng nhất trong Data Design là **không nhân bản dữ liệu một cách dư thừa**:

| Nhóm dữ liệu | Nơi lưu trữ chính | Lý do phân định |
|---|---|---|
| **Cấu hình Agent & Skills** (`openclaw.json`, `SOUL.md`, `AGENTS.md`, `SKILL.md`) | Hệ thống tệp của **OpenClaw** (Persistent Volume) | OpenClaw quản lý trực tiếp theo chuẩn file-first (`CONFIRMED`). |
| **Long-term Memory & Nhật ký Agent** (`MEMORY.md`, `USER.md`, `memory/YYYY-MM-DD.md`) | Hệ thống tệp của **OpenClaw** | Tránh đồng bộ hai chiều phức tạp giữa DB quan hệ và Markdown. |
| **Chỉ mục Vector / BM25 & Session Transcripts nội bộ** | **SQLite per-agent** bên trong OpenClaw | OpenClaw đã tích hợp sẵn hybrid search (`CONFIRMED`). |
| **Zalo OA OAuth v4 Tokens** (Access 25h, Refresh 3 tháng) | **PostgreSQL** (`oauth_tokens`, mã hóa AES-256-GCM) | Cần giao dịch ACID và row-level lock cho refresh token dùng 1 lần. |
| **Chống trùng lặp Webhook OA** (`msg_id`, hash payload, trạng thái xử lý) | **PostgreSQL** (`webhook_events`) | Đảm bảo idempotency khi Zalo retry webhook. |
| **Metadata Người dùng, Nhóm, Hội thoại & Cửa sổ 48h OA** | **PostgreSQL** (`channels`, `users`, `groups`, `conversations`) | Cần theo dõi `last_user_interaction_at` cho quy định 48h CS API và kiểm soát allowlist/quota. |
| **Lịch sử tin nhắn chuẩn hóa của kênh OA** (phục vụ audit/tóm tắt OA) | **PostgreSQL** (`messages`) | Chỉ lưu metadata + nội dung tin nhắn mà OA nhận/gửi hợp pháp qua Webhook/CS API, có TTL dọn dẹp. |
| **Ánh xạ phiên OpenClaw & Tham chiếu Memory** | **PostgreSQL** (`agent_sessions`, `memory_references`) | Liên kết `conversation_id` phía Zalo OA với `session_key` bên OpenClaw và ghi nhận nguồn gốc memory. |
| **Theo dõi Token, Chi phí & Audit Bảo mật** | **PostgreSQL** (`audit_usage_logs`) | Kiểm soát token budget, cảnh báo chi phí và truy vết sự kiện bảo mật. |
| **Workflows & Lịch sử chạy tự động hóa** | **PostgreSQL** (schema/DB riêng cho **n8n**) | n8n hỗ trợ sẵn `DB_TYPE=postgresdb` (`CONFIRMED`). |

---

## 2. Sơ đồ Quan hệ Thực thể (Database ERD — Blueprint Phase 3+)

```mermaid
erDiagram
    channels ||--o{ users : "has"
    channels ||--o{ groups : "has"
    channels ||--o| oauth_tokens : "authenticates"
    channels ||--o{ conversations : "contains"
    channels ||--o{ webhook_events : "receives"

    users ||--o{ conversations : "participates_dm"
    groups ||--o{ conversations : "hosts_group"

    conversations ||--o{ messages : "contains"
    conversations ||--o{ agent_sessions : "maps_to"
    conversations ||--o{ memory_references : "tracks"
    conversations ||--o{ audit_usage_logs : "records"

    users ||--o{ messages : "sends"
    users ||--o{ audit_usage_logs : "triggers"

    channels {
        uuid id PK
        varchar platform "zalo_bot | zalo_oa"
        varchar external_account_id UK "bot_id hoặc oa_id"
        varchar display_name
        boolean is_active
        timestamptz created_at
    }

    oauth_tokens {
        uuid id PK
        uuid channel_id FK
        text access_token_enc
        text refresh_token_enc
        timestamptz access_expires_at
        timestamptz refresh_expires_at
        int version
        timestamptz updated_at
    }

    users {
        uuid id PK
        uuid channel_id FK
        varchar external_user_id "sender.id hoặc user_id_by_app"
        varchar display_name
        varchar access_status "pending | allowed | blocked"
        int daily_token_limit
        timestamptz created_at
        timestamptz updated_at
    }

    groups {
        uuid id PK
        uuid channel_id FK
        varchar external_group_id "group_id / GMF id"
        varchar group_type "bot_group | oa_gmf10 | oa_gmf50 | oa_gmf100"
        varchar group_name
        boolean summary_enabled
        varchar access_status "allowed | blocked"
        timestamptz created_at
    }

    conversations {
        uuid id PK
        uuid channel_id FK
        varchar chat_type "dm | group"
        uuid user_id FK "nullable nếu là group"
        uuid group_id FK "nullable nếu là dm"
        varchar external_thread_id UK
        timestamptz last_user_interaction_at "theo dõi cửa sổ 48h OA"
        timestamptz updated_at
    }

    messages {
        uuid id PK
        uuid conversation_id FK
        uuid user_id FK "nullable nếu từ assistant/OA"
        varchar external_msg_id
        varchar direction "inbound | outbound"
        varchar msg_type "text | image | file | link | video | audio"
        text content_text
        jsonb media_metadata
        timestamptz created_at
    }

    agent_sessions {
        uuid id PK
        uuid conversation_id FK
        varchar openclaw_agent_id "mặc định main"
        varchar openclaw_session_key UK "vd: zalo-oa:dm:<userId>"
        varchar status "active | archived"
        timestamptz last_active_at
    }

    memory_references {
        uuid id PK
        uuid conversation_id FK
        varchar scope "user | group | global"
        varchar openclaw_file_path "vd: memory/2026-11-28.md"
        varchar summary_label
        timestamptz created_at
    }

    webhook_events {
        uuid id PK
        uuid channel_id FK
        varchar external_event_id UK "msg_id hoặc event hash"
        varchar event_name
        varchar processing_status "received | processing | done | failed"
        int retry_count
        text error_message
        jsonb raw_payload
        timestamptz received_at
        timestamptz processed_at
    }

    audit_usage_logs {
        uuid id PK
        uuid channel_id FK
        uuid conversation_id FK
        uuid user_id FK
        varchar action_type "llm_call | oa_cs_send | security_reject | n8n_trigger"
        varchar model_id
        int input_tokens
        int output_tokens
        int latency_ms
        varchar status "success | error | blocked"
        timestamptz created_at
    }
```

---

## 3. Thiết kế Chi tiết Các Bảng Đề xuất (PostgreSQL)

### 3.1. Nhóm Bảng Định danh & Phiên (`channels`, `users`, `groups`, `conversations`, `agent_sessions`)
- **`channels`**: Lưu cấu hình kênh thực tế (`zalo_oa`, hoặc tham chiếu tới `zalo_bot` nếu muốn tập trung log chi phí). Khóa duy nhất: `(platform, external_account_id)`.
- **`users`**: Lưu danh sách người dùng đã từng tương tác trong phạm vi được API cung cấp (`sender.id`, `user_id_by_app`). Khóa duy nhất: `(channel_id, external_user_id)`. Có trường `access_status` (`pending | allowed | blocked`) và `daily_token_limit`.
- **`groups`**: Lưu thông tin nhóm Zalo Bot / nhóm OA GMF đã được phép hoạt động. Cột `summary_enabled` mặc định `false` cho đến khi quản trị viên/nhóm bật rõ ràng. Khóa duy nhất: `(channel_id, external_group_id)`.
- **`conversations`**: Đại diện cho một luồng hội thoại (1-1 hoặc nhóm). Cột `last_user_interaction_at` đóng vai trò **bắt buộc** để kiểm tra Zalo OA CS API còn nằm trong cửa sổ miễn phí **48 giờ** hay đã quá hạn.
- **`agent_sessions`**: Ánh xạ 1-1 hoặc N-1 giữa `conversation_id` và `openclaw_session_key` (ví dụ `zalo-oa:dm:<external_user_id>`). Đánh index trên `openclaw_session_key` để tra cứu nhanh.

### 3.2. Nhóm Bảng Tin nhắn & Tham chiếu Trí nhớ (`messages`, `memory_references`)
- **`messages`**:
  - Lưu nội dung văn bản đã chuẩn hóa và metadata của tệp đính kèm (`media_metadata` gồm `fileName`, `mimeType`, `sizeBytes`, *không* lưu binary tệp vào PostgreSQL).
  - Ràng buộc duy nhất có điều kiện trên `(conversation_id, external_msg_id)` khi `external_msg_id IS NOT NULL` để chống ghi trùng.
  - Index `(conversation_id, created_at DESC)` để truy vấn nhanh ngữ cảnh gần nhất khi tóm tắt hội thoại OA.
- **`memory_references`**:
  - **Không** sao chép toàn văn `MEMORY.md` vào PostgreSQL; chỉ lưu con trỏ tham chiếu (`openclaw_file_path`, `scope`, `summary_label`) để quản trị viên biết cuộc hội thoại nào đã sinh ra ghi chú trí nhớ nào tại OpenClaw, phục vụ xóa dữ liệu khi có yêu cầu.

### 3.3. Nhóm Bảng Xác thực, Idempotency & Audit (`oauth_tokens`, `webhook_events`, `audit_usage_logs`)
- **`oauth_tokens`**:
  - Lưu `access_token_enc` và `refresh_token_enc` đã mã hóa bằng khóa đối xứng (`TOKEN_ENCRYPTION_KEY`, AES-256-GCM) trước khi ghi xuống DB.
  - Cột `version` hỗ trợ optimistic check kết hợp `SELECT ... FOR UPDATE` khi thực hiện OAuth v4 rotation.
- **`webhook_events`**:
  - `external_event_id` (lấy từ `message.msg_id`, hoặc với sự kiện không có `msg_id` như `follow`/`unfollow` thì dùng `sha256(event_name + sender.id + timestamp)`) có `UNIQUE` constraint kết hợp `channel_id`.
  - Hỗ trợ phục hồi khi worker chết giữa chừng (`processing_status`, `retry_count`).
- **`audit_usage_logs`**:
  - Ghi nhận mức tiêu thụ token (`input_tokens`, `output_tokens` bao gồm thinking tokens nếu API trả về), model đã dùng, độ trễ và các sự kiện từ chối bảo mật (`security_reject`).

---

## 4. Chính sách Lưu giữ Dữ liệu (Data Retention Policy)

Tuân thủ **Nguyên tắc #8** (*Chỉ lưu trữ và xử lý dữ liệu mà API và quyền truy cập thực sự cho phép*):

| Loại dữ liệu | Nơi lưu | Thời gian lưu giữ đề xuất | Hành động khi hết hạn |
|---|---|---|---|
| **Media tạm trên local/VPS** (ảnh, PDF, audio, video tải từ URL Zalo) | Thư mục temp của container | **Xóa ngay sau khi xử lý xong** (tối đa `1 giờ` nếu dọn bằng cron cleanup) | Xóa vĩnh viễn khỏi đĩa. |
| **Media trên Gemini Files API** | Hạ tầng Google Gemini | Tối đa **`48 giờ`** (tự động bởi Google — `CONFIRMED`) | Chủ động gọi `files.delete()` sớm nếu chỉ dùng 1 lần. |
| **File/Ảnh đã upload lên Zalo OA** | Hạ tầng Zalo OA | Tối đa **`7 ngày`** (`CONFIRMED` từ `developers.zalo.me`) | Zalo tự xóa. |
| **Payload thô Webhook (`webhook_events.raw_payload`)** | PostgreSQL | **`14–30 ngày`** | Xóa hoặc làm rỗng cột `raw_payload`, chỉ giữ `external_event_id` & `status` để debug/idempotency. |
| **Lịch sử tin nhắn (`messages`)** | PostgreSQL | **`90 ngày`** (hoặc cấu hình theo chính sách tổ chức) | Xóa định kỳ bằng job dọn dẹp; giữ tổng hợp thống kê ẩn danh nếu cần. |
| **Session & Memory trên OpenClaw** | OpenClaw Volume | Cho đến khi người dùng/admin yêu cầu xóa hoặc hết hạn phiên nhàn rỗi (`180 ngày`) | Xóa file phiên/bản ghi tương ứng và tái lập chỉ mục SQLite. |
| **Nhật ký kiểm toán & chi phí (`audit_usage_logs`)** | PostgreSQL | **`180–365 ngày`** (không chứa nội dung tin nhắn thô) | Lưu trữ tối thiểu để đối soát chi phí & bảo mật. |

### Quy trình Xử lý Yêu cầu Xóa Dữ liệu (Right to Erasure)
Khi người dùng gửi yêu cầu xóa dữ liệu cá nhân (ví dụ qua kênh hỗ trợ hoặc lệnh được cấp quyền):
1. Xác định `user_id` và toàn bộ `conversation_id` thuộc quyền cá nhân của người dùng đó.
2. Xóa các bản ghi `messages`, `memory_references` và làm ẩn danh `audit_usage_logs` liên quan trong PostgreSQL.
3. Gọi thủ tục dọn dẹp tại OpenClaw để xóa session transcript theo `openclaw_session_key` và gỡ mục thông tin cá nhân khỏi `USER.md` / `MEMORY.md` (nếu có).

---

## Tài liệu Liên quan
- Trước đó: [06-agent-design.md](./06-agent-design.md)
- Tiếp theo: [08-security-and-privacy.md](./08-security-and-privacy.md)
