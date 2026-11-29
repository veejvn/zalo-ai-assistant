# 09. Triển khai và DevOps (Deployment and DevOps)

> **Trạng thái tài liệu:** Bản thiết kế hạ tầng đề xuất (`Blueprint`). **Chưa tạo các file `Dockerfile`, `docker-compose.yml`, `Caddyfile` hay GitHub Actions `.yml` thực thi ở giai đoạn này.**  
> **Thời điểm đối chiếu:** `2026-11-28`

---

## 1. Kiến trúc Phát triển Cục bộ (Local Development trên Windows)

Theo định hướng đã chọn, môi trường phát triển cục bộ chạy trên **Windows + WSL2 (Ubuntu) + Docker Desktop** (`CONFIRMED` best practices từ `docs.docker.com`):

### 1.1. Quy tắc Bắt buộc trên Windows WSL2
1. **Đặt mã nguồn bên trong Linux filesystem của WSL2** (ví dụ `~/code/zalo-ai-assistant`), **KHÔNG** đặt trong `/mnt/c/...` (Windows NTFS) để tránh suy giảm hiệu năng I/O và lỗi `inotify` hot-reload khi chạy Node.js/NestJS và SQLite của OpenClaw (`CONFIRMED`).
2. **Làm việc qua IDE:** Mở dự án từ Windows bằng VS Code / Antigravity kết nối vào WSL2 (`Remote - WSL`).
3. **Giới hạn tài nguyên WSL2 (`.wslconfig`):** Tạo file `C:\Users\<Username>\.wslconfig` để giới hạn RAM/CPU cho máy ảo `vmmem` (ví dụ `memory=6GB`, `processors=4`), tránh Docker ngốn hết RAM Windows.
4. **Cập nhật WSL2 & Bật Integration:** Bật WSL Integration cho distro Ubuntu trong Docker Desktop (`CONFIRMED`).

### 1.2. Cách Chạy Local Theo Từng Phase
- **Phase 1–2 (Zalo Bot MVP):** Chỉ chạy OpenClaw Gateway trong Docker với chế độ **Long-polling (`getUpdates`)**. Không cần domain, không cần Caddy, không cần mở port modem.
- **Phase 3 (Zalo OA Webhook Local Debug):** Khi cần test Webhook thật từ Zalo Developers gửi về máy local, sử dụng **Cloudflare Tunnel** (hoặc ngrok HTTPS) trỏ tạm tới NestJS (`localhost:3000`), tuyệt đối không dùng tunnel cho môi trường Production.

---

## 2. Kiến trúc Production trên Single VPS

### 2.1. Cấu hình VPS Đề xuất
| Giai đoạn | CPU / RAM | Ổ cứng | Hệ điều hành | Dịch vụ chạy cùng lúc |
|---|---|---|---|---|
| **MVP (Phase 1–2)** | `2 vCPU / 4 GB RAM` | `40 GB SSD NVMe` | Ubuntu 24.04 LTS | OpenClaw Gateway + Caddy (nếu dùng Webhook) |
| **Mở rộng (Phase 3–5)** | `4 vCPU / 8 GB RAM` | `80 GB SSD NVMe` | Ubuntu 24.04 LTS | Caddy + OpenClaw + NestJS OA Adapter + PostgreSQL + n8n (+ Redis nếu bật) |

### 2.2. Sơ đồ Kiến trúc Triển khai (Deployment Architecture Diagram)

```mermaid
flowchart TB
    subgraph Internet["Internet & Dịch vụ Bên ngoài"]
        Zalo["Zalo Bot / Zalo OA Webhooks"]
        Gemini["Google Gemini API"]
        GH["GitHub Actions CI/CD & GHCR"]
        Admin["Quản trị viên (SSH / Tailscale)"]
    end

    subgraph VPS["Production Linux VPS (UFW: Chỉ mở 22, 80, 443)"]
        subgraph EdgeNet["Docker Network: edge_net"]
            Caddy["Caddy v2 (:80, :443 HTTPS Auto-TLS)"]
        end

        subgraph InternalNet["Docker Network: internal_net (internal: true)"]
            OpenClaw["OpenClaw Gateway (:18789)"]
            NestOA["NestJS OA Adapter (:3000) [Phase 3]"]
            N8N["n8n (:5678) [Phase 4]"]
            PG["PostgreSQL 16 (:5432) [Phase 3+]"]
            Redis["Redis 7 (:6379) [Optional]"]
        end

        subgraph Volumes["Persistent Volumes (Host / Docker Volumes)"]
            V_OC["openclaw_state & workspace"]
            V_PG["pg_data"]
            V_N8N["n8n_data"]
            V_CD["caddy_data & caddy_config"]
        end
    end

    subgraph BackupTarget["Offsite Backup Storage"]
        S3["Object Storage / S3 / Backup Server (Encrypted)"]
    end

    Zalo -->|"HTTPS POST"| Caddy
    Caddy -->|"/webhook/zalo-bot"| OpenClaw
    Caddy -->|"/webhooks/zalo-oa"| NestOA
    Caddy -->|"/webhook/n8n/*"| N8N

    NestOA <-->|"HTTP /v1/responses"| OpenClaw
    N8N -->|"HTTP /hooks/agent"| OpenClaw
    NestOA -->|"SQL"| PG
    N8N -->|"SQL"| PG
    NestOA -.->|"BullMQ (Optional)"| Redis
    OpenClaw -->|"HTTPS"| Gemini

    OpenClaw --- V_OC
    PG --- V_PG
    N8N --- V_N8N
    Caddy --- V_CD

    GH -.->|"SSH Deploy / Pull Images"| VPS
    Admin -.->|"SSH Key + Tunnel tới UI nội bộ"| VPS
    Volumes -.->|"Cron Backup (pg_dump + tar encrypted)"| S3
```

---

## 3. Thiết kế Docker Compose, Networking & Volumes (Blueprint)

### 3.1. Phân chia theo Docker Compose Profiles
Để giai đoạn đầu không phải chạy dư thừa container:
- **Profile `core` (Phase 1+):** `openclaw`, `caddy` (tùy chọn bật `caddy` khi chuyển từ Long-polling sang Webhook).
- **Profile `oa` (Phase 3+):** `nestjs-oa-adapter`, `postgres`.
- **Profile `automation` (Phase 4+):** `n8n`.
- **Profile `queue` (Optional khi tải cao):** `redis`.

### 3.2. Container Networking (`edge_net` vs `internal_net`)
- **`edge_net` (bridge):** Chứa `caddy` và chỉ những container cần nhận traffic HTTP từ Caddy (`openclaw`, `nestjs-oa-adapter`, `n8n`).
- **`internal_net` (bridge với `internal: true` hoặc không map `ports:` ra host):** Chứa `postgres`, `redis`, và kết nối nội bộ giữa `nestjs-oa-adapter`, `n8n`, `openclaw`. Đảm bảo không một container cơ sở dữ liệu hay Gateway port `18789` nào bị lộ trực tiếp ra IP công cộng của VPS (`CONFIRMED` khuyến cáo bảo mật từ `docs.openclaw.ai`).

### 3.3. Persistent Volumes
| Volume | Đường dẫn trong Container | Dữ liệu lưu trữ | Lưu ý vận hành |
|---|---|---|---|
| `openclaw_state` | `/home/node/.openclaw` (hoặc state dir cấu hình) | `openclaw.json`, SQLite memory index, sessions, `MEMORY.md`, `skills/` | Sao lưu thường xuyên; không mount toàn bộ `$HOME` host (`CONFIRMED`). |
| `pg_data` | `/var/lib/postgresql/data` | Toàn bộ database ứng dụng OA & n8n | Dùng named volume trên Linux filesystem (`CONFIRMED`). |
| `n8n_data` | `/home/node/.n8n` | Dữ liệu bổ sung của n8n | Phải đi kèm `N8N_ENCRYPTION_KEY` khi khôi phục. |
| `caddy_data` | `/data` | Chứng chỉ TLS Let's Encrypt | **Bắt buộc** mount để tránh chạm rate limit của Let's Encrypt khi recreate container (`CONFIRMED`). |
| `caddy_config` | `/config` | Trạng thái cấu hình runtime của Caddy | Named volume chuẩn của Caddy. |

---

## 4. Danh mục Biến Môi trường (Environment Variables Catalog)

*(Không ghi giá trị thật trong tài liệu hoặc Git. Dùng `.env.example` làm mẫu khi sang Phase 0).*

| Service | Tên biến | Bắt buộc từ | Mức độ nhạy cảm | Mô tả |
|---|---|---|---|---|
| **OpenClaw** | `GEMINI_API_KEY` | Phase 1 | Secret | API Key Google AI Studio (Paid Tier cho Prod). |
| **OpenClaw** | `ZALO_BOT_TOKEN` | Phase 1 | Secret | Token bot từ `bot.zaloplatforms.com` (`numeric_id:secret`). |
| **OpenClaw** | `ZALO_BOT_WEBHOOK_SECRET` | Phase 1 (Prod) | Secret | Chuỗi 8–256 ký tự xác thực `X-Bot-Api-Secret-Token`. |
| **OpenClaw** | `OPENCLAW_GATEWAY_TOKEN` | Phase 3 | Secret | Token xác thực Bearer cho `/v1/responses` nội bộ. |
| **OpenClaw** | `OPENCLAW_HOOKS_TOKEN` | Phase 4 | Secret | Token riêng cho `/hooks/agent` từ n8n (khác Gateway Token). |
| **NestJS OA** | `ZALO_OA_APP_ID`, `ZALO_OA_APP_SECRET` | Phase 3 | Config / Secret | Thông tin ứng dụng Zalo Developers dùng cho OAuth v4 & MAC webhook. |
| **NestJS OA** | `TOKEN_ENCRYPTION_KEY` | Phase 3 | Secret | Khóa 32-byte AES-256-GCM mã hóa OA tokens trong PostgreSQL. |
| **NestJS OA** | `OPENCLAW_BASE_URL` | Phase 3 | Config | `http://openclaw:18789` (mạng nội bộ Docker). |
| **NestJS OA** | `DATABASE_URL` | Phase 3 | Secret | Chuỗi kết nối PostgreSQL (`postgres:5432`). |
| **PostgreSQL** | `POSTGRES_USER`, `POSTGRES_PASSWORD`, `POSTGRES_DB` | Phase 3 | Secret | Tài khoản DB chính (tạo riêng database cho `oa_adapter` và `n8n`). |
| **n8n** | `N8N_ENCRYPTION_KEY` | Phase 4 | Secret | Khóa mã hóa credentials của n8n (`CONFIRMED`). |
| **n8n** | `WEBHOOK_URL` | Phase 4 | Config | Public URL gốc của n8n để tạo webhook chính xác (`CONFIRMED`). |
| **Redis** | `REDIS_HOST`, `REDIS_PORT`, `REDIS_PASSWORD` | Optional | Secret | Chỉ cấu hình khi bật profile `queue`. |

---

## 5. Reverse Proxy với Caddy (Blueprint)

Caddy tự động cấp và gia hạn chứng chỉ TLS qua Let's Encrypt/ZeroSSL và chuyển hướng HTTP → HTTPS (`CONFIRMED` từ `caddyserver.com`).

**Thiết kế route đề xuất trong `Caddyfile` (sẽ tạo ở Phase 3/5):**
- `bot.yourdomain.com`: Chỉ proxy `/webhook/zalo*` tới `openclaw:18789` (nếu chạy Zalo Bot ở chế độ Webhook). Mọi path khác trả `404` để không lộ `/v1/*` hay Control UI ra internet.
- `oa.yourdomain.com`: Proxy `/webhooks/zalo-oa` và `/health` tới `nestjs-oa-adapter:3000`, truyền đủ `header_up X-Real-IP`, `X-Forwarded-For`, `X-Forwarded-Proto`, `X-Forwarded-Host` (`CONFIRMED`).
- `n8n.yourdomain.com`: Chỉ expose đường dẫn `/webhook/*` cho tích hợp ngoài (đã có Header Auth); giao diện Editor UI (`/`) khuyến nghị **chặn public và chỉ truy cập qua SSH Tunnel hoặc IP allowlist**.

---

## 6. VPS Hardening & GitHub Actions CI/CD (Blueprint Phase 5)

### 6.1. Hardening VPS trước khi Deploy
- Tạo user deploy riêng (không dùng `root` đăng nhập trực tiếp), tắt Password Authentication trên SSH (chỉ dùng SSH Key).
- Bật tường lửa `ufw`: chỉ cho phép `22/tcp` (hoặc cổng SSH tùy chỉnh / Tailscale), `80/tcp`, `443/tcp`, `443/udp` (HTTP/3 của Caddy).
- Cài `fail2ban` bảo vệ SSH và cấu hình Docker log rotation (`max-size: "10m"`, `max-file: "5"`) để tránh đầy ổ đĩa VPS.

### 6.2. Quy trình GitHub Actions CI/CD Đề xuất
1. **CI (trên mọi Pull Request & Push `main`):**
   - Kiểm tra format, lint, typecheck (NestJS TypeScript), chạy Unit Tests & Integration Tests (mock/Testcontainers).
   - Quét lỗ hổng dependency (`npm audit`) và kiểm tra tính hợp lệ của file cấu hình Docker Compose.
2. **CD (khi Push tag hoặc Merge vào `main` đã qua kiểm thử):**
   - Build Docker image (NestJS OA Adapter) và đẩy lên GitHub Container Registry (`GHCR`).
   - Kết nối SSH tới VPS (qua GitHub Secrets), sao lưu nhanh DB trước migration, thực hiện `docker compose pull && docker compose up -d --remove-orphans`, chạy database migration và kiểm tra `/health` + `/healthz`.
   - Nếu healthcheck thất bại → tự động rollback về image tag trước đó.

---

## 7. Backup, Restore & Monitoring

### 7.1. Chiến lược Backup 3-2-1 Gọn nhẹ
- **Hàng ngày (03:00 sáng giờ VN):**
  1. Dump PostgreSQL (`pg_dump` cho cả DB ứng dụng và n8n).
  2. Nén thư mục `openclaw_state` (`MEMORY.md`, `memory/`, `skills/`, `openclaw.json` — chú ý bảo mật file sao lưu vì chứa config/SQLite).
  3. Mã hóa bản sao lưu (GPG/age) và đồng bộ lên Object Storage ngoài VPS (S3 / Cloudflare R2 / Backblaze B2). Giữ bản sao lưu 14 ngày gần nhất.
- **Kiểm thử Restore (bắt buộc mỗi tháng 1 lần):** Khôi phục thử bản backup lên môi trường Local WSL2 hoặc VPS staging để chắc chắn bản backup dùng được và `N8N_ENCRYPTION_KEY` + `TOKEN_ENCRYPTION_KEY` giải mã chính xác.

### 7.2. Monitoring & Health Checks
- **Docker Healthchecks (`CONFIRMED`):**
  - OpenClaw: `GET http://localhost:18789/healthz` và `/readyz` (`CONFIRMED` từ `docs.openclaw.ai`).
  - PostgreSQL: `pg_isready -U <user> -d <db>`.
  - NestJS OA Adapter: `GET /health` (kiểm tra kết nối DB và tình trạng hạn OA Token).
- **Cảnh báo ngoài VPS:** Dùng dịch vụ uptime miễn phí/nhẹ (ví dụ Uptime Kuma hoặc Better Stack) ping định kỳ qua HTTPS `/health` để báo về Telegram/Email nếu toàn bộ VPS bị sập.

---

## 8. Chiến lược Tối ưu Chi phí Hạ tầng

1. **Khởi đầu Local = `$0` hạ tầng:** Chạy toàn bộ Phase 1–2 trên Windows WSL2 Long-polling trước khi thuê VPS.
2. **Dồn tải hợp lý trên Single VPS:** Chạy OpenClaw + NestJS + PostgreSQL + Caddy chung 1 VPS `4 vCPU / 8 GB RAM` thay vì thuê Managed DB rời ($15+/tháng) hay tách nhiều VPS.
3. **Chỉ bật Redis & n8n khi đúng Phase:** Tiết kiệm ~1 GB RAM và giảm điểm lỗi trong giai đoạn đầu.

---

## Tài liệu Liên quan
- Trước đó: [08-security-and-privacy.md](./08-security-and-privacy.md)
- Tiếp theo: [10-development-roadmap.md](./10-development-roadmap.md)
- Quyết định triển khai: [ADR-004-deployment-architecture.md](../adr/ADR-004-deployment-architecture.md)
