# 10. Lộ trình Phát triển (Development Roadmap)

> **Trạng thái tài liệu:** Lộ trình đã cập nhật ngày `2026-11-29` (Phase 0–2 đã hoàn tất trên Zalo Bot; Phase 3 hiện tại là **n8n Automation & PostgreSQL**).  
> **Nguyên tắc thực thi:** Hoàn thiện **Zalo Bot (Phase 1–2)** → triển khai **n8n Automation & PostgreSQL (Phase 3)** → **Production Deployment (Phase 4)** → **Optimization & Expansion (Phase 5)**. Module **NestJS Zalo OA Adapter** được tạm hoãn (**Deferred / Optional Enterprise Module**) do dự án tập trung phục vụ cá nhân/Zalo Bot và không đăng ký Zalo OA doanh nghiệp.

---

## 1. Sơ đồ Phụ thuộc Giữa Các Phase

```mermaid
flowchart LR
    P0["Phase 0: Project Foundation"] --> P1["Phase 1: OpenClaw + Gemini + Zalo Bot MVP"]
    P1 --> P2["Phase 2: Agent Skills + Memory"]
    P2 --> P3["Phase 3: n8n Automation & PostgreSQL"]
    P3 --> P4["Phase 4: Production Deployment"]
    P4 --> P5["Phase 5: Optimization & Expansion"]
    P2 -. "Tùy chọn (Khi có OA doanh nghiệp)" .-> OPT["Optional Module: NestJS + Zalo OA Adapter"]
    P5 -.-> OPT
```

---

## 2. Chi tiết Từng Giai đoạn Triển khai

### Phase 0: Project Foundation
- **Mục tiêu:** Chuẩn bị cấu trúc repository, môi trường phát triển cục bộ trên Windows WSL2 + Docker Desktop và chốt các tài khoản/sandbox nền tảng.
- **Công việc cụ thể:**
  - Khởi tạo Git repository, cấu trúc thư mục chuẩn (`openclaw/`, `apps/zalo-oa-adapter/`, `infra/`, `docs/`), `.gitignore`, `.env.example`, `MEMORY_BANK.md`.
  - Thiết lập môi trường WSL2 (Ubuntu) + Docker Desktop + `.wslconfig` (lưu repo trong Linux filesystem).
  - Tạo Google AI Studio Project, bật Billing (Paid Tier cho môi trường dùng dữ liệu thật) và kiểm tra Rate Limits thực tế.
  - Tạo Zalo Bot thử nghiệm trên `bot.zaloplatforms.com` để lấy `ZALO_BOT_TOKEN`.
- **Deliverables:** Repository chuẩn hóa; tài liệu vận hành local đã kiểm tra; `.env.example` (không chứa secret thật); tài khoản sandbox Google Gemini & Zalo Bot sẵn sàng.
- **Dependencies:** Bộ tài liệu `docs/` đã hoàn tất và được duyệt.
- **Acceptance Criteria:**
  - Repo đặt trong WSL2 Linux filesystem, Docker Desktop chạy ổn định lệnh kiểm tra cơ bản.
  - Có thể kiểm tra kết nối tới Google Gemini API (qua `models.list`) không lỗi xác thực.
- **Definition of Done:** Toàn bộ checklist Phase 0 hoàn thành, không có secret bị commit lên Git, đội ngũ/AI Agent sẵn sàng bước vào Phase 1.

---

### Phase 1: OpenClaw + Gemini + Zalo Bot MVP
> **Verification Gate trước Phase 1:** Xác minh hỗ trợ media (`PDF`/`audio`/`video`) thực tế của `@openclaw/zalo` và kiểm tra danh sách model Gemini khả dụng qua `openclaw models list --provider google`.

- **Mục tiêu:** Đưa trợ lý AI hoạt động được end-to-end trên Zalo Bot (DM & nhóm mention-gated) qua OpenClaw + Gemini API ở chế độ Long-polling.
- **Công việc cụ thể:**
  - Dựng container OpenClaw Gateway trong Docker Compose (profile `core`), gắn persistent volume cho `openclaw_state`.
  - Cấu hình provider `google` (mặc định `google/gemini-3.8-flash`), thiết lập `AGENTS.md` và `SOUL.md` ban đầu.
  - Kích hoạt plugin `@openclaw/zalo`, cấu hình Long-polling (`getUpdates`), `dmPolicy: "pairing"`, `groupPolicy: "allowlist"`, `dmScope: "per-account-channel-peer"`, `mediaMaxMb: 5`.
  - Kiểm thử kết nối qua `openclaw channels status --probe`, duyệt pairing tài khoản test và kiểm tra chunking tin nhắn `<= 2.000` ký tự.
- **Deliverables:** Docker Compose cấu hình chạy OpenClaw + `@openclaw/zalo` trên local WSL2; bộ file cấu hình `openclaw.json`, `SOUL.md`, `AGENTS.md`; báo cáo kết quả kiểm thử sandbox media/nhóm.
- **Dependencies:** Phase 0 hoàn tất.
- **Acceptance Criteria:**
  - Người dùng được duyệt pairing nhắn DM trên Zalo Bot nhận phản hồi từ Gemini trong `< 6s` trung bình.
  - Người lạ chưa duyệt không gọi được LLM (chỉ nhận thông báo pairing).
  - Trong nhóm allowlist, Bot chỉ trả lời khi được `@mention`.
  - Tin nhắn trả về `> 2.000` ký tự được tách đoạn tự động không lỗi.
- **Definition of Done:** Luồng DM, Group mention, pairing và healthcheck `/healthz` chạy ổn định liên tục; đã xác minh thực tế giới hạn media của `@openclaw/zalo`.

---

### Phase 2: Agent Skills + Memory
> **Verification Gate trước Phase 2:** Xác minh Bot có nhận được tin nhắn *không mention* trong nhóm Zalo để phục vụ `Chat Summary` hay chỉ nhận tin khi `@mention`.

- **Mục tiêu:** Nâng cấp năng lực trợ lý với bộ 6 Skills chuyên biệt, bộ nhớ dài hạn có kiểm soát và phòng thủ Prompt Injection.
- **Công việc cụ thể:**
  - Viết và kiểm thử 6 Skills chuẩn `SKILL.md` đặt trong `<workspace>/skills/`: `chat-summary`, `technical-assistant`, `web-research`, `document-assistant`, `media-assistant`, `translation`.
  - Kích hoạt và tinh chỉnh bộ nhớ OpenClaw (`MEMORY.md`, `USER.md`, `memory/YYYY-MM-DD.md`, SQLite hybrid search), cấu hình cô lập tuyệt đối không nạp memory DM vào phiên nhóm chat.
  - Thiết lập Model Tiering (chuyển sang `gemini-4-hydrogen`/`argon` cho tác vụ coding/tài liệu phức tạp khi cần) và kiểm soát `maxOutputTokens`.
  - Xây dựng bộ test Golden Prompts + Red-teaming Prompt Injection (kiểm tra XML wrapping, SSRF URL block, không lộ env/secret).
- **Deliverables:** 6 thư mục Skill `SKILL.md` hoàn chỉnh; quy tắc vận hành Memory & Prompt Injection Defense; báo cáo Golden Prompts & Cost Benchmark.
- **Dependencies:** Phase 1 hoàn tất.
- **Acceptance Criteria:**
  - Cả 6 Skills hoạt động đúng theo giới hạn đã xác minh (ví dụ `web-research` có trích dẫn nguồn, `document-assistant` xử lý được file hợp lệ `<= 5 MB`).
  - Không xảy ra rò rỉ memory giữa 2 tài khoản DM khác nhau hoặc từ DM sang nhóm chat.
  - Đạt tỷ lệ vượt qua `100%` các test case Prompt Injection cơ bản trong bộ kiểm thử.
- **Definition of Done:** Toàn bộ 6 Skills được kiểm chứng thực tế trên Zalo Bot, có số liệu đo token/chi phí trung bình mỗi Skill.

---

### Phase 3: n8n Automation & PostgreSQL
- **Mục tiêu:** Bổ sung khả năng tự động hóa workflow ngoài, lịch trình chủ động đẩy về Zalo DM và xử lý tệp/tài liệu gián tiếp qua **n8n + PostgreSQL** mà không làm thay đổi vai trò trung tâm của OpenClaw.
- **Công việc cụ thể:**
  - Bật dịch vụ `postgres` (`postgres:16-alpine`, `internal_net` only) và `n8n` (`docker.n8n.io/n8nio/n8n:latest`) trong Docker Compose (profile `automation`), dùng schema `n8n` riêng, external volumes (`zalo-ai-assistant_pg_data`, `zalo-ai-assistant_n8n_data`), cấu hình `N8N_ENCRYPTION_KEY` và `WEBHOOK_URL`.
  - Bật OpenClaw Hooks (`/hooks/agent`) với token riêng `OPENCLAW_HOOKS_TOKEN` (`allowedAgentIds: ["main"]`, `allowRequestSessionKey: false`).
  - Xây dựng 3 workflow mẫu export JSON (không chứa secret):
    1. `01-daily-briefing-to-zalo.json`: Lịch trình (Schedule/Manual) gọi `/hooks/agent` đẩy bản tin sáng/nhắc việc trực tiếp ra Zalo DM (`deliver: true, channel: "zalo"`).
    2. `02-document-ingest-to-zalo.json`: Webhook (Header Auth) nhận PDF -> `Extract from File` trích xuất text -> bọc `<untrusted_document>` -> gọi `/hooks/agent` tóm tắt và đẩy về Zalo DM (bù cho giới hạn `@openclaw/zalo` không nhận trực tiếp file PDF/DOCX).
    3. `03-openclaw-mcp-tools.json`: Cổng **MCP Server Trigger** (Bearer Auth) cho chiều ngược `OpenClaw -> n8n` mà không cần bật quyền `group:runtime` (shell/curl).
  - Bổ sung Skill `n8n-automation` yêu cầu Agent xác nhận người dùng trước khi kích hoạt tác vụ ghi/gửi dữ liệu ra hệ thống ngoài.
- **Deliverables:** Docker profile `automation`; script `infra/postgres/init-n8n.sql`; 3 file JSON workflow mẫu trong `infra/n8n/workflows/`; hướng dẫn `infra/n8n/README.md`; Skill `n8n-automation`.
- **Dependencies:** Phase 2 hoàn tất (`zalo-ai-openclaw` khỏe mạnh).
- **Acceptance Criteria:**
  - `postgres` và `n8n` đạt trạng thái `healthy`; `postgres` không expose port ra host; `n8n` chỉ bind `127.0.0.1:5678`.
  - `n8n` kết nối nội bộ được tới `http://openclaw-gateway:18789/healthz`.
  - `/hooks/agent` trả `401` khi thiếu/sai token, `400/401` khi truyền `?token=` qua query string, và `200/202` khi truyền `Authorization: Bearer` hợp lệ.
- **Definition of Done:** Cả 3 container `openclaw-gateway`, `postgres`, `n8n` vận hành ổn định, pass toàn bộ kiểm tra hooks auth và sẵn sàng import workflow.

---

### Phase 4: Production Deployment
- **Mục tiêu:** Đưa toàn bộ hệ thống (OpenClaw + Zalo Bot + PostgreSQL + n8n) lên VPS Production an toàn với Caddy HTTPS, GitHub Actions CI/CD, Backup/Restore và Monitoring.
- **Công việc cụ thể:**
  - Cấp phát VPS Ubuntu, hardening OS (`ufw` chỉ mở 22/80/443, `fail2ban`, SSH key-only, non-root deploy user).
  - Cấu hình Caddy Reverse Proxy với Automatic HTTPS (`caddy_data` volume), chặn toàn bộ endpoint nội bộ (`/v1/*`, `/hooks/*`, PostgreSQL, Redis) khỏi internet; chỉ public HTTPS cho Zalo Bot webhook và n8n webhook khi cần.
  - Chuyển Zalo Bot từ Long-polling sang Webhook HTTPS (`webhookUrl` + `webhookSecret`); bật `N8N_SECURE_COOKIE=true` và `WEBHOOK_URL=https://n8n.yourdomain.com/`.
  - Thiết lập GitHub Actions CI/CD (test/lint, deploy SSH có rollback).
  - Cài đặt script backup tự động hằng ngày (`pg_dump` + `openclaw_state` + `n8n_data` mã hóa đẩy offsite) và thiết lập Uptime Monitoring + Google Cloud Budget Alerts.
- **Deliverables:** VPS Production chạy ổn định; pipeline GitHub Actions xanh; tài liệu Runbook vận hành & xử lý sự cố; kết quả kiểm thử Restore thành công 1 lần.
- **Dependencies:** Phase 3 hoàn tất.
- **Acceptance Criteria:**
  - Toàn bộ giao tiếp ngoài đi qua HTTPS TLS hợp lệ trên Caddy.
  - Quét port từ bên ngoài chỉ thấy `22`, `80`, `443` mở.
  - Diễn tập restore backup PostgreSQL + `openclaw_state` + `n8n_data` thành công trên môi trường thử nghiệm.
- **Definition of Done:** Hệ thống phục vụ ổn định trên Production, có giám sát uptime và cảnh báo chi phí hoạt động.

---

### Phase 5: Optimization and Expansion
- **Mục tiêu:** Tối ưu chi phí, hiệu năng, mở rộng quy mô xử lý và bổ sung các tích hợp nâng cao khi có nhu cầu.
- **Công việc cụ thể:**
  - Phân tích log sử dụng token để tối ưu Model Tiering, bật Gemini Context Caching cho tài liệu/system prompt lặp lại lớn, tinh chỉnh `media_resolution` cho ảnh.
  - Bật Redis + Queue Mode (`profile: queue`) cho n8n (hoặc Adapter nếu kích hoạt) khi tải webhook tăng cao.
  - Mở rộng thêm Skills nghiệp vụ mới (Google Calendar, Gmail, Notion, Drive qua n8n MCP hoặc RAG nâng cao).
- **Deliverables:** Báo cáo tối ưu chi phí token; cấu hình Redis/Queue (nếu ngưỡng tải đạt điều kiện kích hoạt); bộ Skills & Workflows mở rộng.
- **Dependencies:** Hệ thống đã chạy Production (Phase 4) ít nhất 2–4 tuần có số liệu đo đạc thực tế.
- **Acceptance Criteria:** Giảm chi phí token trung bình trên mỗi phiên mà không giảm chất lượng đánh giá Golden Prompts; độ trễ ổn định khi kiểm thử tải tăng gấp 3x.
- **Definition of Done:** Các cải tiến được đo lường trước/sau bằng số liệu thực tế và cập nhật lại tài liệu kiến trúc.

---

### Module Tùy chọn (Deferred / Optional Enterprise): NestJS + Zalo OA Integration
> **Trạng thái:** Tạm hoãn (`Deferred`). Chỉ triển khai khi mở rộng sang **Zalo Official Account (OA) doanh nghiệp** xác thực.
>
> **Verification Gate bắt buộc trước khi kích hoạt:**
> 1. Kiểm tra định dạng chính xác header `X-ZEvent-Signature` trên Webhook sandbox Zalo Developers (có `mac=` prefix hay không).
> 2. Thử nghiệm truyền multimodal attachment từ NestJS qua OpenClaw `/v1/responses` hoặc `/v1/chat/completions` tới Gemini.
> 3. Xác minh khả năng gửi outbound video/audio/file qua `/v3.0/oa/message/cs` và gói/hạn mức Zalo OA + GMF thực tế.

- **Mục tiêu:** Xây dựng NestJS Adapter kết nối Zalo Official Account (1-1 và GMF nếu đủ điều kiện gói OA) vào OpenClaw Gateway.
- **Phạm vi kỹ thuật bảo lưu:** Khởi tạo `apps/zalo-oa-adapter` (NestJS, profile `oa`), migration bảng PostgreSQL từ [07-data-design.md](./07-data-design.md), `WebhookController` (`rawBody: true`, `X-ZEvent-Signature` `timingSafeEqual`, idempotency `webhook_events`, `200 OK <= 2s`), `TokenManagerService` (OAuth v4 `SELECT ... FOR UPDATE`, AES-256-GCM), `OpenClawClientService` (gọi `/v1/responses`, chunking `<= 2.000` ký tự, CS window `48 giờ`).

---

## Tài liệu Liên quan
- Trước đó: [09-deployment-and-devops.md](./09-deployment-and-devops.md)
- Tiếp theo: [11-testing-strategy.md](./11-testing-strategy.md)
- Rủi ro & điểm cần xác minh: [12-risks-and-limitations.md](./12-risks-and-limitations.md)
