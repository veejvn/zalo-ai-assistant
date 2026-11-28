# MEMORY_BANK — Zalo AI Assistant

> File lưu trữ trạng thái hiện tại, quyết định kiến trúc, nhật ký thực thi và kế hoạch cho phiên làm việc tiếp theo.  
> **Cập nhật lần cuối:** `2026-11-28`

---

## 1. Tình trạng Hiện tại của Dự án

- **Giai đoạn hiện tại:** Hoàn tất **Documentation-First** (`docs/`) và đang hoàn thành **Phase 0: Project Foundation**.
- **Source code runtime:** Chưa triển khai (theo đúng lộ trình Phase 0 → Phase 1).
- **Git status:** Repository đã khởi tạo nhánh `main`, chưa có commit đầu tiên và chưa cấu hình remote.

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

---

## 5. Việc Cần Hoàn thiện Thủ công Trước Phase 1

1. Khởi động **Docker Desktop** trên Windows.
2. (Khuyến nghị) Cài Ubuntu WSL2 (`wsl --install -d Ubuntu`), bật WSL Integration trong Docker Desktop và sao chép `infra/wsl/wslconfig.example` → `$env:USERPROFILE\.wslconfig`.
3. Tạo `.env` từ `.env.example` và điền `GEMINI_API_KEY` (Google AI Studio) + `ZALO_BOT_TOKEN` (`bot.zaloplatforms.com`).
4. Chạy `powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\verify-phase0.ps1` để xác nhận toàn bộ kiểm tra đều xanh.
5. (Tùy chọn) Thực hiện `git add` và `git commit` mốc tài liệu + Phase 0 Foundation.

---

## 6. Kế hoạch Phiên Làm việc Tiếp theo (Phase 1 + Verification Gate 1)

1. **Dựng OpenClaw + Gemini + `@openclaw/zalo` (Long-polling):**
   - Viết `infra/docker-compose.yml` (profile `core`), cấu hình `openclaw/config/openclaw.json` (`dmPolicy: "pairing"`, `groupPolicy: "allowlist"`, `dmScope: "per-account-channel-peer"`, `mediaMaxMb: 5`).
   - Tạo `openclaw/workspace/AGENTS.md` và `SOUL.md` tiếng Việt chuẩn mực.
2. **Thực hiện Verification Gate 1 (bắt buộc trước Phase 2):**
   - Kiểm tra `openclaw models list --provider google` và `openclaw channels status --probe`.
   - Test gửi thật qua Zalo Bot: tin nhắn text DM, ảnh, file PDF/DOCX, audio/video để xác nhận thực tế mức độ hỗ trợ của `@openclaw/zalo`.
   - Test trong nhóm chat: gửi tin nhắn **không `@mention`** và kiểm tra log xem server Zalo có chuyển về cho Bot hay lọc bỏ (cơ sở thiết kế Skill `Chat Summary` ở Phase 2).
