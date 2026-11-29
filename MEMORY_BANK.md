# MEMORY_BANK — Zalo AI Assistant

> File lưu trữ trạng thái hiện tại, quyết định kiến trúc, nhật ký thực thi và kế hoạch cho phiên làm việc tiếp theo.  
> **Cập nhật lần cuối:** `2026-11-29`

---

## 1. Tình trạng Hiện tại của Dự án

- **Giai đoạn hiện tại:** Đã hoàn tất cập nhật lộ trình (`2026-11-29`, hoãn NestJS Zalo OA Adapter sang **Optional / Deferred Enterprise Module** và đẩy **n8n Workflow Automation & PostgreSQL** lên **Phase 3**) và **triển khai kỹ thuật Phase 3 thành công**.
- **Stack Docker đang chạy (`Up (healthy)`):**
  - `zalo-ai-openclaw` (`ghcr.io/openclaw/openclaw:latest`, v`2026.11.10`, bind `127.0.0.1:18789`): `@openclaw/zalo@2026.11.10` (`mode: polling`, `dm: pairing`, `groupPolicy: allowlist`, `mediaMaxMb: 5`), 7 workspace skills ready, `/hooks/agent` đã bật với `OPENCLAW_HOOKS_TOKEN` riêng.
  - `zalo-ai-postgres` (`postgres:16-alpine`, `internal_net` only — không mở port ra host): DB `zalo_ai_assistant`, schema `n8n`.
  - `zalo-ai-n8n` (`docker.n8n.io/n8nio/n8n:latest`, bind `127.0.0.1:5678`): kết nối PostgreSQL schema `n8n` và gọi nội bộ tới `http://openclaw-gateway:18789/hooks/agent`.
- **Model Gemini:** `google/gemini-3.5-flash-lite` (default, ~1.3s), `google/gemini-flash-lite-latest` (fallback#1, ~1.0s), `google/gemini-3.1-flash-lite` (fallback#2, ~1.8s).
- **Lưu trữ Bền vững (External Volumes + Workspace Bind Mount):**
  - `openclaw/workspace/` bind mount trực tiếp ra host `D:\` (`AGENTS.md`, `SOUL.md`, `IDENTITY.md`, `skills/`, `MEMORY.md`, `USER.md`, `memory/*.md`).
  - `/home/node/.openclaw`, PostgreSQL data và n8n data dùng **External Docker Volumes** trên WSL2 ext4 (`zalo-ai-assistant_openclaw_state`, `zalo-ai-assistant_pg_data`, `zalo-ai-assistant_n8n_data` — `external: true` nên không bị xóa bởi `docker compose down -v`), kèm `.\scripts\openclaw.ps1 backup-all`.
- **Git status:** Có thay đổi Phase 2–3 trên working tree (`.env`, `infra/backups/`, `openclaw/workspace/media/` được `.gitignore` chặn; kết quả quét rò rỉ = `0` leaks). Chưa commit tự động.

---

## 2. Tóm tắt Định hướng & Quyết định Kiến trúc (ADR)

| Thành phần | Lựa chọn | Trạng thái ADR |
|---|---|---|
| **Agent Runtime** | OpenClaw (Single Agent `main` + Skills `SKILL.md` + File-first Memory + SQLite Hybrid Search) | `ADR-001` — Accepted (Phase 1 MVP) |
| **LLM Provider** | Google Gemini API (`google/gemini-3.8-flash` mặc định, `3.5-flash-lite` nhẹ, `gemini-4-*` suy luận sâu; Paid Tier cho Prod) | `ADR-002` — Accepted (Benchmark Pending) |
| **Zalo Bot** | OpenClaw Channel Plugin `@openclaw/zalo` (Long-polling ở Local/MVP, Webhook HTTPS ở Prod; loại trừ `@openclaw/zalouser`) | `ADR-003` — Accepted (Bot Active) |
| **Zalo OA** | *[Deferred / Optional Enterprise]* NestJS Adapter (chỉ kích hoạt khi có OA doanh nghiệp) | `ADR-003` — Deferred / Optional |
| **Automation & Data** | n8n + PostgreSQL 16 (Phase 3, schema `n8n` + OpenClaw `/hooks/agent` + MCP Server Trigger), Redis/BullMQ (Optional khi tải cao) | `ADR-004` — Accepted for Phase 3 |
| **Deployment** | Local Dev: Windows WSL2 + Docker Desktop; Production (Phase 4): Single Linux VPS + Docker Compose + Caddy + GitHub Actions | `ADR-004` — Proposed |

---

## 3. Hiện trạng Môi trường Local (Cập nhật `2026-11-29`)

- **Docker Desktop & WSL2:** Đang chạy ổn định (`zalo-ai-openclaw`, `zalo-ai-postgres`, `zalo-ai-n8n` đều `Up (healthy)`).
- **Secrets (`.env`):** Đã cấu hình đầy đủ key/token cho Phase 1–3 (`GEMINI_API_KEY`, `ZALO_BOT_TOKEN`, `ZALO_GROUP_ALLOW_FROM`, `OPENCLAW_GATEWAY_TOKEN`, `OPENCLAW_HOOKS_TOKEN` tách biệt, `POSTGRES_PASSWORD`, `N8N_ENCRYPTION_KEY`, `N8N_WEBHOOK_SECRET`, `WEBHOOK_URL=http://localhost:5678/`). Không commit lên Git.

---

## 4. Nhật ký Thực thi (Execution Log)

### `2026-11-28` — Documentation-First & Phase 0 Foundation
1. **Nghiên cứu & đối chiếu tài liệu chính thức** OpenClaw, Zalo Bot (`bot.zaloplatforms.com`), Zalo OA (`developers.zalo.me`, `oa.zalo.me`), Google Gemini API (`ai.google.dev`), n8n, NestJS, Docker và Caddy.
2. **Tạo trọn bộ 19 file tài liệu** trong `docs/` (gồm `README.md`, `01`–`13`, và `adr/README.md` + `ADR-001`–`ADR-004`), có `9` sơ đồ Mermaid và `0` broken internal links.
3. **Thực hiện Phase 0 (Project Foundation):**
   - Tạo `.gitignore`, `.gitattributes`, `.env.example`, `README.md`, `MEMORY_BANK.md`.
   - Tạo khung thư mục chuẩn `openclaw/workspace/skills/`, `apps/zalo-oa-adapter/`, `infra/wsl/wslconfig.example`, `infra/n8n/`.
   - Tạo script kiểm tra PowerShell `scripts/verify-phase0.ps1` (hỗ trợ kiểm tra môi trường, `.gitignore`, và test kết nối Gemini API an toàn không lộ key).

### `2026-11-28` — Phase 1: OpenClaw + Gemini + Zalo Bot MVP
1. Tạo `openclaw/config/openclaw.base.json5`, `openclaw/workspace/SOUL.md`, `openclaw/workspace/AGENTS.md`, `infra/docker-compose.yml` (profile `core`, bind `127.0.0.1:18789`, `cap_drop: ALL`, `no-new-privileges`), `scripts/openclaw.ps1`.
2. Khắc phục 2 điểm tương thích runtime của `OpenClaw 2026.11.10`: cấp quyền ghi cho `openclaw.json` trong volume `openclaw_state` và bổ sung `gateway.mode: "local"`.
3. Cài đặt plugin `npm:@openclaw/zalo@2026.11.10` vào volume bền vững.
4. Xác minh tự động:
   - `GET http://127.0.0.1:18789/healthz` → `HTTP 200 {"ok":true,"status":"live"}`
   - `models list --provider google` → `google/gemini-3.8-flash`, `google/gemini-3.5-flash-lite`, `google/gemini-2.5-flash` (`Auth: yes`)
   - `channels status --probe` → `Zalo default: enabled, configured, running, mode:polling, dm:pairing, works`
5. Chuyển kiến trúc lưu trữ sang **Hybrid Persistent Storage**: bind mount `openclaw/workspace/` trực tiếp ra máy thật `D:\`, giữ SQLite/plugin state trên external volume `zalo-ai-assistant_openclaw_state` (ext4 WSL2, `external: true`) và bổ sung `backup` / `restore` trong `scripts/openclaw.ps1` xuất ra `infra/backups/*.tar.gz`.
6. Duyệt pairing thành công cho tài khoản Zalo chủ sở hữu (cấu hình `groupAllowFrom` qua `ZALO_GROUP_ALLOW_FROM` trong `.env`), benchmark độ trễ model thực tế và tối ưu model mặc định sang `google/gemini-3.5-flash-lite` (fallback `gemini-flash-lite-latest`, `gemini-3.1-flash-lite`).

### `2026-11-29` — Phase 2: Agent Skills + Memory & Security Hardening
1. Hoàn thiện `openclaw/workspace/IDENTITY.md` và nâng cấp `openclaw/workspace/AGENTS.md` (Memory & Provenance, cô lập tuyệt đối DM vs Nhóm Chat, chống Prompt Injection & SSRF, chuẩn hóa Plain Text Zalo).
2. Tạo đủ 6 Skills chuẩn `SKILL.md` trong `openclaw/workspace/skills/`: `chat-summary`, `technical-assistant`, `web-research`, `document-assistant`, `media-assistant`, `translation`.
3. Siết Tool Policy (`tools.deny`: `group:runtime`, `browser`, `nodes`, `canvas`, `gateway`, `cron`) và bật Gemini Web Search Grounding (`tools.web.search.provider: "gemini"`, `model: "gemini-3.5-flash-lite"`), đồng bộ vào `openclaw/config/openclaw.base.json5`.
4. Thêm action `skills` vào `scripts/openclaw.ps1`, tạo bộ test [docs/testing/phase2-test-suite.md](./docs/testing/phase2-test-suite.md) và chặn `openclaw/workspace/media/` trong `.gitignore`.
5. Xác minh tự động: `config validate` hợp lệ, cả 6 workspace skills đều `✓ ready`, `models` và `channels status --probe` xanh, container `zalo-ai-openclaw` ở trạng thái `healthy`.
6. **Xác minh thực tế kênh Zalo Bot (`@openclaw/zalo@2026.11.10`, `2026-11-29`):**
   - Test ảnh trên Zalo thành công (`CONFIRMED`).
   - Test gửi PDF thật & kiểm tra mã nguồn plugin xác nhận `@openclaw/zalo` chỉ hỗ trợ `message.text.received`, `message.image.received`, `message.sticker.received`, `message.unsupported.received` → **File PDF/DOCX/CSV, Audio, Video là `NOT SUPPORTED` trên Zalo Bot** (chỉ khả dụng trên kênh **Zalo OA** ở Phase 3). Đã cập nhật đồng bộ tài liệu & Skills.

### `2026-11-29` — Cập nhật Lộ trình & Triển khai Phase 3 (n8n Automation + PostgreSQL)
1. **Cập nhật lộ trình & ADR (`ADR-003`):** Hoãn module **NestJS Zalo OA Adapter** sang `Deferred / Optional Enterprise Module` (do dự án phục vụ cá nhân qua Zalo Bot); đưa **n8n Automation & PostgreSQL** lên **Phase 3** (đồng bộ 6 file tài liệu: `10-development-roadmap.md`, `ADR-003`, `docs/adr/README.md`, `docs/README.md`, `README.md`, `apps/zalo-oa-adapter/README.md`).
2. **Hạ tầng PostgreSQL + n8n & Biến môi trường:**
   - Tạo [infra/postgres/init-n8n.sql](./infra/postgres/init-n8n.sql) tạo schema `n8n` riêng.
   - Mở rộng [infra/docker-compose.yml](./infra/docker-compose.yml) (profile `automation`) chạy `postgres:16-alpine` (`internal_net` only) + `docker.n8n.io/n8nio/n8n:latest` (`127.0.0.1:5678`) với external volumes `zalo-ai-assistant_pg_data` & `zalo-ai-assistant_n8n_data`.
   - Cập nhật [.env.example](./.env.example) và sinh token ngẫu nhiên trong `.env` (`OPENCLAW_HOOKS_TOKEN` tách biệt khỏi `OPENCLAW_GATEWAY_TOKEN`, `N8N_ENCRYPTION_KEY`, `N8N_WEBHOOK_SECRET`).
3. **OpenClaw Hooks & Skill `n8n-automation`:**
   - Bật `hooks` (`/hooks`, `allowedAgentIds: ["main"]`, `allowRequestSessionKey: false`) trong [openclaw/config/openclaw.base.json5](./openclaw/config/openclaw.base.json5) và runtime `openclaw.json` (`config validate` hợp lệ).
   - Tạo Skill thứ 7 [openclaw/workspace/skills/n8n-automation/SKILL.md](./openclaw/workspace/skills/n8n-automation/SKILL.md) (có bước xác nhận người dùng trước tác vụ ghi/gửi ngoài & chống Prompt Injection `<untrusted_document>`), bổ sung gợi ý n8n vào [document-assistant/SKILL.md](./openclaw/workspace/skills/document-assistant/SKILL.md).
4. **3 Template Workflow n8n sạch & Script vận hành:**
   - Tạo `01-daily-briefing-to-zalo.json`, `02-document-ingest-to-zalo.json` (bù giới hạn PDF của Zalo Bot), `03-openclaw-mcp-tools.json` (`MCP Server Trigger`) trong `infra/n8n/workflows/` kèm hướng dẫn [infra/n8n/README.md](./infra/n8n/README.md).
   - Mở rộng [scripts/openclaw.ps1](./scripts/openclaw.ps1) thêm `automation-up`, `automation-down`, `automation-status`, `automation-logs`, `backup-all`, `test-hooks`.
5. **Xác minh thực tế:**
   - Cả 3 container `zalo-ai-openclaw`, `zalo-ai-postgres`, `zalo-ai-n8n` đều `Up (healthy)`; `postgres` không expose port; `/healthz` cả OpenClaw & n8n trả `200`; `n8n -> openclaw-gateway:18789/healthz` trả `HTTP 200`; `\dt n8n.*` xác nhận bảng n8n đã khởi tạo.
   - `.\scripts\openclaw.ps1 test-hooks` PASS 4/4 (401/401/400/200); `skills` xác nhận đủ 7 workspace skills `ready`; `probe` xác nhận Zalo Bot `running, mode:polling, works`; quét bảo mật `53` files → `0` leaks.

---

## 5. Việc Cần Người dùng Thực hiện trên UI n8n & Zalo

1. Mở trình duyệt truy cập `http://localhost:5678` để tạo tài khoản Owner n8n đầu tiên.
2. Làm theo hướng dẫn [infra/n8n/README.md](./infra/n8n/README.md):
   - Tạo 3 Credentials từ giá trị trong `.env` (`OpenClaw Hooks Bearer`, `n8n Inbound Webhook Secret`, `n8n MCP Bearer Token`).
   - Import 3 workflow từ `infra/n8n/workflows/`, thay `<YOUR_ZALO_USER_ID>` bằng Zalo ID trong `ZALO_GROUP_ALLOW_FROM` của `.env`, rồi test bấm *Execute Workflow* ở `01-daily-briefing-to-zalo` để nhận tin nhắn chủ động từ n8n về Zalo DM.
   - (Tùy chọn) Publish workflow `03-openclaw-mcp-tools` và chạy `openclaw mcp set n8n ...` + `openclaw mcp probe` để bật chiều ngược `OpenClaw -> n8n`.

---

## 6. Kế hoạch Phiên Làm việc Tiếp theo (Phase 4: Production Deployment)

1. Chuẩn bị VPS Ubuntu + tên miền (trỏ DNS về VPS), hardening OS (`ufw` chỉ mở `22/80/443`, `fail2ban`, SSH key-only).
2. Triển khai Caddy Reverse Proxy với Automatic HTTPS cho Webhook Zalo Bot & n8n (`N8N_SECURE_COOKIE=true`, `WEBHOOK_URL=https://n8n.yourdomain.com/`), chặn toàn bộ endpoint nội bộ (`/hooks/*`, PostgreSQL) khỏi internet.
3. Chuyển Zalo Bot sang HTTPS Webhook (`webhookUrl` + `webhookSecret`), thiết lập `backup-all` tự động + diễn tập Restore 1 lần + cảnh báo chi phí Gemini.
