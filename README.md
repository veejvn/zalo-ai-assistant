# Zalo AI Assistant

Trợ lý AI đa năng hoạt động trực tiếp trên **Zalo Bot**, sử dụng **OpenClaw** làm Agent Runtime trung tâm, **Google Gemini API** làm mô hình ngôn ngữ/đa phương thức và **n8n + PostgreSQL** cho tự động hóa workflow (kèm module tùy chọn **NestJS Zalo OA Adapter** nếu mở rộng cho doanh nghiệp sau này).

> **Trạng thái hiện tại (`2026-11-29`):** Đã hoàn tất **Phase 0**, **Phase 1 (Zalo Bot MVP)**, **Phase 2 (7 Skills & Hardening)** và đang triển khai **Phase 3 (n8n Automation & PostgreSQL)**. Module Zalo OA (`apps/zalo-oa-adapter/`) được đánh dấu **Deferred / Optional**.

---

## Cấu trúc Thư mục Dự án

```text
zalo-ai-assistant/
├── docs/                       # Bộ tài liệu kỹ thuật
│   ├── design/                 # Kiến trúc & thiết kế cốt lõi (01–13)
│   ├── adr/                    # Architecture Decision Records
│   └── testing/                # Bộ kiểm thử & verification gates theo Phase
├── openclaw/                   # Cấu hình & Skills cho OpenClaw (Phase 1–2)
│   └── workspace/skills/       # Nơi đặt Skills chuẩn SKILL.md (Phase 2–3)
├── apps/
│   └── zalo-oa-adapter/        # [Optional / Deferred] NestJS Adapter cho Zalo OA doanh nghiệp
├── infra/                      # Docker Compose, Caddy, cấu hình mẫu WSL2 & n8n (Phase 1–4)
│   ├── wsl/                    # Mẫu .wslconfig cho Windows WSL2
│   ├── postgres/               # Script khởi tạo schema PostgreSQL cho n8n (Phase 3)
│   └── n8n/                    # Workflows mẫu & hướng dẫn kết nối OpenClaw <-> n8n (Phase 3)
├── scripts/                    # Scripts PowerShell hỗ trợ kiểm tra & vận hành
├── .env.example                # Mẫu biến môi trường theo từng Phase
├── .gitignore                  # Chặn commit secrets, runtime state, build artifacts
├── .gitattributes              # Chuẩn hóa line endings Windows <-> WSL2/Linux
└── MEMORY_BANK.md              # Bộ nhớ ngữ cảnh & nhật ký tiến độ dự án
```

---

## Hướng dẫn Thiết lập Môi trường Local (Windows PowerShell — Phase 0)

### 1. Bật Docker Desktop & Cài đặt Ubuntu trên WSL2
1. Mở ứng dụng **Docker Desktop** trên Windows và chờ trạng thái *Engine running*.
2. Nếu chưa có bản phân phối Ubuntu trên WSL2, mở PowerShell (Admin) và cài đặt:
   ```powershell
   wsl --install -d Ubuntu
   ```
3. Trong **Docker Desktop → Settings → Resources → WSL Integration**, bật tích hợp cho `Ubuntu`.

### 2. Giới hạn RAM/CPU cho WSL2 (Khuyến nghị)
Sao chép cấu hình mẫu từ repository vào thư mục người dùng Windows:
```powershell
Copy-Item .\infra\wsl\wslconfig.example "$env:USERPROFILE\.wslconfig"
wsl --shutdown
```

> **Lưu ý hiệu năng I/O (Phase 1+):** Theo khuyến cáo của Docker (`docs.docker.com`), khi bắt đầu chạy Docker Compose với OpenClaw/NestJS/PostgreSQL ở Phase 1–3, nên đặt hoặc clone repository bên trong **Linux filesystem của WSL2** (ví dụ `~/code/zalo-ai-assistant`) thay vì chạy trực tiếp trên `/mnt/d/...` để tránh chậm I/O và lỗi `inotify`.

### 3. Tạo `.env` và Lấy API Keys Sandbox
1. Sao chép `.env.example` thành `.env`:
   ```powershell
   Copy-Item .env.example .env
   ```
2. Điền 2 khóa tối thiểu cho Phase 1 vào `.env`:
   - `GEMINI_API_KEY`: Tạo tại [Google AI Studio](https://aistudio.google.com/) *(bắt buộc bật Paid Tier khi xử lý dữ liệu thật)*.
   - `ZALO_BOT_TOKEN`: Tạo bot thử nghiệm tại [Zalo Bot Platforms](https://bot.zaloplatforms.com/) (`numeric_id:secret`).

### 4. Kiểm tra Điều kiện Sẵn sàng Phase 0
Chạy script kiểm tra PowerShell:
```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\verify-phase0.ps1
```
*(Nếu chưa cấu hình mạng/key và chỉ muốn kiểm tra cấu trúc repo + công cụ local, thêm cờ `-SkipNetwork`).*

---

## Tài liệu Kỹ thuật

- Tổng mục lục & Checklist xác minh trước khi coding: [docs/README.md](./docs/README.md)
- Lộ trình 7 Phase: [docs/design/10-development-roadmap.md](./docs/design/10-development-roadmap.md)
- Các quyết định kiến trúc (ADR): [docs/adr/README.md](./docs/adr/README.md)
- Bộ kiểm thử theo Phase: [docs/testing/README.md](./docs/testing/README.md)
