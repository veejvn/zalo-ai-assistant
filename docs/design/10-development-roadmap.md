# 10. Lộ trình Phát triển (Development Roadmap)

> **Trạng thái tài liệu:** Kế hoạch triển khai đề xuất (`Documentation-First`). **Chưa bắt đầu coding.**  
> **Nguyên tắc thực thi:** Ưu tiên hoàn thiện **Zalo Bot MVP (Phase 1–2)** trước khi xây dựng **NestJS Zalo OA Adapter (Phase 3)** và **n8n Automation (Phase 4)**.

---

## 1. Sơ đồ Phụ thuộc Giữa Các Phase

```mermaid
flowchart LR
    P0["Phase 0: Project Foundation"] --> P1["Phase 1: OpenClaw + Gemini + Zalo Bot MVP"]
    P1 --> P2["Phase 2: Agent Skills + Memory"]
    P2 --> P3["Phase 3: NestJS + Zalo OA Integration"]
    P2 --> P4["Phase 4: n8n Automation"]
    P3 --> P4
    P3 --> P5["Phase 5: Production Deployment"]
    P4 --> P5
    P5 --> P6["Phase 6: Optimization & Expansion"]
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

### Phase 3: NestJS + Zalo OA Integration
> **Verification Gate trước Phase 3 (Bắt buộc):**
> 1. Kiểm tra định dạng chính xác header `X-ZEvent-Signature` trên Webhook sandbox Zalo Developers (có `mac=` prefix hay không).
> 2. Thử nghiệm truyền multimodal attachment từ NestJS qua OpenClaw `/v1/responses` hoặc `/v1/chat/completions` tới Gemini.
> 3. Xác minh khả năng gửi outbound video/audio/file qua `/v3.0/oa/message/cs` và gói/hạn mức Zalo OA + GMF thực tế.

- **Mục tiêu:** Xây dựng NestJS Adapter kết nối Zalo Official Account (1-1 và GMF nếu đủ điều kiện gói OA) vào OpenClaw Gateway.
- **Công việc cụ thể:**
  - Khởi tạo dự án NestJS (TypeScript) và PostgreSQL trong Docker Compose (profile `oa`).
  - Triển khai schema PostgreSQL và migrations theo [07-data-design.md](./07-data-design.md).
  - Xây dựng `WebhookController` với `rawBody: true`, xác thực `X-ZEvent-Signature` (`timingSafeEqual`), kiểm tra idempotency `webhook_events` và trả `200 OK` trong `< 1s` (`<= 2s`).
  - Xây dựng `TokenManagerService` quản lý Zalo OA OAuth v4 (Access 25h, Refresh 3 tháng dùng 1 lần) với khóa giao dịch DB `SELECT ... FOR UPDATE` và mã hóa AES-256-GCM.
  - Xây dựng `OpenClawClientService` gọi nội bộ `POST /v1/responses` kèm `x-openclaw-session-key`, chuẩn hóa inbound/outbound message, chia đoạn `<= 2.000` ký tự, theo dõi cửa sổ CS `48 giờ` và xử lý media/rate limit `-32`.
  - Dùng Cloudflare Tunnel trên local để test end-to-end với Zalo OA Sandbox / OA Test.
- **Deliverables:** Mã nguồn NestJS OA Adapter có Unit & Integration Tests; migration PostgreSQL; tài liệu cấu hình OA Webhook & OAuth v4.
- **Dependencies:** Phase 2 hoàn tất; có tài khoản Zalo App + Zalo OA (đã xác thực nếu dùng GMF).
- **Acceptance Criteria:**
  - Webhook trả `200 OK` dưới `1.000 ms` ở `p99`; request sai chữ ký bị trả `401`.
  - Gửi trùng `msg_id` 3 lần chỉ xử lý và phản hồi đúng 1 lần.
  - Refresh token đồng thời từ nhiều request không gây mất Refresh Token.
  - Tin nhắn gửi tới Zalo OA nhận được phản hồi thông minh từ OpenClaw + Skills.
- **Definition of Done:** Đạt coverage test chuẩn cho các module bảo mật/token/webhook, pass full E2E trên OA sandbox.

---

### Phase 4: n8n Automation
- **Mục tiêu:** Bổ sung khả năng tự động hóa workflow ngoài qua n8n mà không làm thay đổi vai trò trung tâm của OpenClaw.
- **Công việc cụ thể:**
  - Bật dịch vụ `n8n` trong Docker Compose (profile `automation`) kết nối vào PostgreSQL chung (database/schema riêng), cấu hình `N8N_ENCRYPTION_KEY` và `WEBHOOK_URL`.
  - Bật OpenClaw Hooks (`/hooks/agent`, `/hooks/wake`) với token riêng `OPENCLAW_HOOKS_TOKEN` (`allowedAgentIds: ["main"]`).
  - Xây dựng 2–3 workflow mẫu thiết thực: (a) Báo cáo/tóm tắt định kỳ theo lịch cron gửi qua OpenClaw; (b) Webhook n8n có Header Auth nhận dữ liệu từ Agent Tool để lưu Google Sheets / Notion / gửi thông báo.
  - Bổ sung cơ chế xác nhận người dùng trước khi Agent gọi workflow có tác động thay đổi dữ liệu ngoài.
- **Deliverables:** Docker profile `automation`; file export JSON các workflow n8n mẫu (không chứa credentials); Skill/Tool tích hợp n8n trên OpenClaw.
- **Dependencies:** Phase 2 (cho chiều Zalo Bot) và Phase 3 (nếu cần gửi ra Zalo OA).
- **Acceptance Criteria:**
  - n8n gọi `/hooks/agent` thành công bằng header token, bị từ chối nếu truyền token sai hoặc qua query string.
  - Agent gọi webhook n8n thành công với Header Auth, từ chối khi không có xác thực.
- **Definition of Done:** Các workflow mẫu chạy ổn định, có cơ chế xử lý lỗi khi n8n tạm gián đoạn.

---

### Phase 5: Production Deployment
- **Mục tiêu:** Đưa toàn bộ hệ thống lên VPS Production an toàn với Caddy HTTPS, GitHub Actions CI/CD, Backup/Restore và Monitoring.
- **Công việc cụ thể:**
  - Cấp phát VPS Ubuntu, hardening OS (`ufw` chỉ mở 22/80/443, `fail2ban`, SSH key-only, non-root deploy user).
  - Cấu hình Caddy Reverse Proxy với Automatic HTTPS (`caddy_data` volume), chặn toàn bộ endpoint nội bộ (`/v1/*`, PostgreSQL, Redis) khỏi internet.
  - Chuyển Zalo Bot từ Long-polling sang Webhook HTTPS (`webhookUrl` + `webhookSecret`), cập nhật Webhook URL chính thức trên Zalo OA Developers.
  - Thiết lập GitHub Actions CI/CD (test, build image đẩy lên GHCR, deploy SSH có rollback).
  - Cài đặt script backup tự động hằng ngày (`pg_dump` + `openclaw_state` mã hóa đẩy offsite) và thiết lập Uptime Monitoring + Google Cloud Budget Alerts.
- **Deliverables:** VPS Production chạy ổn định; pipeline GitHub Actions xanh; tài liệu Runbook vận hành & xử lý sự cố; kết quả kiểm thử Restore thành công 1 lần.
- **Dependencies:** Phase 3 và Phase 4 hoàn tất.
- **Acceptance Criteria:**
  - Toàn bộ giao tiếp ngoài đi qua HTTPS TLS hợp lệ trên Caddy.
  - Quét port từ bên ngoài chỉ thấy `22`, `80`, `443` mở.
  - Diễn tập restore backup PostgreSQL + `openclaw_state` thành công trên môi trường thử nghiệm.
- **Definition of Done:** Hệ thống phục vụ ổn định trên Production, có giám sát uptime và cảnh báo chi phí hoạt động.

---

### Phase 6: Optimization and Expansion
- **Mục tiêu:** Tối ưu chi phí, hiệu năng, mở rộng quy mô xử lý khi lượng người dùng thực tế tăng lên.
- **Công việc cụ thể:**
  - Phân tích `audit_usage_logs` để tối ưu Model Tiering, bật Gemini Context Caching cho tài liệu/system prompt lặp lại lớn, tinh chỉnh `media_resolution` cho ảnh/video.
  - Bật Redis + BullMQ (`profile: queue`) cho NestJS Adapter và Queue Mode cho n8n nếu tải webhook tăng cao hoặc cần đa worker.
  - Mở rộng thêm Skills nghiệp vụ mới (tra cứu nội bộ RAG nâng cao, hỗ trợ đa OA/đa Bot theo tenant).
- **Deliverables:** Báo cáo tối ưu chi phí token; cấu hình Redis/BullMQ (nếu ngưỡng tải đạt điều kiện kích hoạt); bộ Skills mở rộng.
- **Dependencies:** Hệ thống đã chạy Production (Phase 5) ít nhất 2–4 tuần có số liệu đo đạc thực tế.
- **Acceptance Criteria:** Giảm chi phí token trung bình trên mỗi phiên mà không giảm chất lượng đánh giá Golden Prompts; độ trễ ổn định khi kiểm thử tải tăng gấp 3x.
- **Definition of Done:** Các cải tiến được đo lường trước/sau bằng số liệu thực tế và cập nhật lại tài liệu kiến trúc.

---

## Tài liệu Liên quan
- Trước đó: [09-deployment-and-devops.md](./09-deployment-and-devops.md)
- Tiếp theo: [11-testing-strategy.md](./11-testing-strategy.md)
- Rủi ro & điểm cần xác minh: [12-risks-and-limitations.md](./12-risks-and-limitations.md)
