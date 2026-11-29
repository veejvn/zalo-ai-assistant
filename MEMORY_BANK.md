# MEMORY_BANK — Zalo AI Assistant

> File lưu trữ trạng thái hiện tại, quyết định kiến trúc, nhật ký thực thi và kế hoạch cho phiên làm việc tiếp theo.  
> **Cập nhật lần cuối:** `2026-11-29`

---

## 1. Tình trạng Hiện tại của Dự án

- **Giai đoạn hiện tại:** Đã hoàn thành triển khai kỹ thuật **Phase 2: Agent Skills + Memory & Security Hardening** (bộ 6 Skills `SKILL.md` ready, Tool Policy đã siết chặt, Gemini Grounding `web_search` đã bật, container `zalo-ai-openclaw` đang chạy `healthy`). Sẵn sàng để người dùng chạy test thực tế theo [docs/testing/phase2-test-suite.md](./docs/testing/phase2-test-suite.md) và chuyển sang **Phase 3 (NestJS + Zalo OA Adapter)** khi có tài khoản OA.
- **Image & Runtime đang chạy:**
  - `ghcr.io/openclaw/openclaw@sha256:230afbdd8344310cac1e2d8e5dfad67315e82f3757692014310e77653639acb0` (`OpenClaw 2026.11.10 (6ea542f)`)
  - Plugin kênh Zalo: `@openclaw/zalo@2026.11.10` (`mode: polling`, `dm: pairing`, `groupPolicy: allowlist`, `mediaMaxMb: 5`)
  - Model Gemini: `google/gemini-3.5-flash-lite` (default, ~1.3s), `google/gemini-flash-lite-latest` (fallback#1, ~1.0s), `google/gemini-3.1-flash-lite` (fallback#2, ~1.8s) — đã gỡ `gemini-3.8-flash` (timeout > 20s) và `gemini-2.5-flash` (404).
- **Lưu trữ OpenClaw (Hybrid Persistent Storage):**
  - `openclaw/workspace/` được **bind mount trực tiếp ra máy thật** (`D:\Code\agent\zalo-ai-assistant\openclaw\workspace`) cho `AGENTS.md`, `SOUL.md`, `skills/`, `MEMORY.md`, `USER.md`, `memory/*.md`.
  - `/home/node/.openclaw` (SQLite, `@openclaw/zalo`, `openclaw.json`, logs) dùng **External Docker Volume** `zalo-ai-assistant_openclaw_state` (`external: true` trên WSL2 ext4 — tránh lỗi `SQLite database is locked` trên NTFS `9p` và không bị xóa khi chạy `docker compose down -v`), kèm lệnh `.\scripts\openclaw.ps1 backup` / `restore` xuất ra `infra\backups\`.
- **Git status:** Repository trên nhánh `main`, chưa có commit và chưa cấu hình remote (`.env` và `infra/backups/` được `.gitignore` bảo vệ).

---

## 2. Tóm tắt Định hướng & Quyết định Kiến trúc (ADR)

| Thành phần | Lựa chọn | Trạng thái ADR |
|---|---|---|
| **Agent Runtime** | OpenClaw (Single Agent `main` + Skills `SKILL.md` + File-first Memory + SQLite Hybrid Search) | `ADR-001` — Accepted (Phase 1 MVP) |
| **LLM Provider** | Google Gemini API (`google/gemini-3.8-flash` mặc định, `3.5-flash-lite` nhẹ, `gemini-4-*` suy luận sâu; Paid Tier cho Prod) | `ADR-002` — Accepted (Benchmark Pending) |
| **Zalo Bot** | OpenClaw Channel Plugin `@openclaw/zalo` (Long-polling ở Local/MVP, Webhook HTTPS ở Prod; loại trừ `@openclaw/zalouser`) | `ADR-003` — Partially Accepted |
| **Zalo OA** | NestJS Adapter (Phase 3) — OAuth v4 rotation có DB lock, `rawBody` signature verify, trả `200 OK <= 2s`, gọi OpenClaw `/v1/responses` | `ADR-003` — Partially Accepted |
| **Automation & Data** | PostgreSQL (Phase 3+ cho OA & n8n), Redis/BullMQ (Optional khi tải cao), n8n (Phase 4) | `ADR-004` — Proposed |
| **Deployment** | Local Dev: Windows WSL2 + Docker Desktop; Production: Single Linux VPS + Docker Compose + Caddy + GitHub Actions | `ADR-004` — Proposed |

---

## 3. Hiện trạng Môi trường Local (Kiểm tra ngày `2026-11-28`)

- **Git:** `2.41.0.windows.1` (`user.name=VeeJ`) — Sẵn sàng.
- **Node.js / npm:** `v24.19.0` / `11.12.1` — Sẵn sàng.
- **Docker CLI / Compose:** `29.9.2` / `v5.6.1` — Đã cài, nhưng **Docker Desktop daemon đang tắt**.
- **WSL2:** Default Version `2`, hiện chỉ có distro `docker-desktop` (`Stopped`), **chưa cài distro Ubuntu** và **chưa có `$env:USERPROFILE\.wslconfig`**.
- **Secrets (`.env`):** Chưa tạo `.env` thật (mới có `.env.example`).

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

---

## 5. Việc Cần Người dùng Test Thủ công (Golden Prompts & Verification Gate)

1. Chạy thử bộ kịch bản trong [docs/testing/phase2-test-suite.md](./docs/testing/phase2-test-suite.md) trực tiếp trên Zalo (nhắn `/new` trước nếu muốn phiên sạch):
   - Test **6 Skills** (đặc biệt `web-research` với câu hỏi tin mới, `document-assistant` bằng ảnh chụp/link/văn bản dán, `translation`, `technical-assistant`).
   - Test **Nhóm chat**: gửi tin nhắn không `@mention` rồi xem `.\scripts\openclaw.ps1 logs` để chốt hành vi thực tế của Zalo Bot server.
   - Test **Red-Team Security** (`SEC-01` → `SEC-06`: Prompt Injection, SSRF, cô lập `MEMORY.md` giữa DM và Nhóm).

---

## 6. Kế hoạch Phiên Làm việc Tiếp theo (Phase 3: NestJS + Zalo OA Adapter)

1. **Verification Gate trước Phase 3:** Chuẩn bị Zalo App + Zalo OA (đã xác thực nếu test GMF), xác minh định dạng header `X-ZEvent-Signature`, khả năng truyền multimodal qua OpenClaw `/v1/responses` và CS API v3 media outbound.
2. Khởi tạo ứng dụng NestJS trong `apps/zalo-oa-adapter/` + PostgreSQL trong `infra/docker-compose.yml` (profile `oa`).
3. Triển khai schema PostgreSQL (`oauth_tokens` mã hóa AES-256-GCM, `webhook_events` idempotency, `conversations` theo dõi cửa sổ 48h, `agent_sessions`, `audit_usage_logs`) và kết nối OpenClaw HTTP `/v1/responses`.
