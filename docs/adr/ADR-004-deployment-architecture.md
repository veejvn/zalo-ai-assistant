# ADR-004: Kiến trúc Triển khai Single VPS + Docker Compose + Caddy + WSL2 Local Dev

- **Status:** `Proposed — Target Production Blueprint` (`2026-11-28`)
- **Tham chiếu xác minh:** `https://docs.docker.com/`, `https://caddyserver.com/docs/`, `https://docs.n8n.io/`, `https://docs.openclaw.ai/` (`CONFIRMED`)

---

## 1. Context
Dự án hướng tới một nhóm nhỏ / tổ chức vừa phải, yêu cầu chi phí hạ tầng thấp, dễ phát triển trên máy Windows cá nhân, dễ sao lưu và bảo mật nghiêm ngặt các cổng nội bộ (đặc biệt là OpenClaw Gateway `:18789`, PostgreSQL `:5432`, Redis `:6379`).

## 2. Decision
1. **Local Development (Windows):** Sử dụng **Windows + WSL2 (Ubuntu) + Docker Desktop**. Mã nguồn bắt buộc đặt trong **Linux filesystem của WSL2** (không đặt ở `/mnt/c/...`) để đảm bảo hiệu năng I/O và `inotify`; dùng Long-polling cho Zalo Bot ở local để không cần public domain.
2. **Production Infrastructure:** Triển khai trên **Single Linux VPS** sử dụng **Docker Compose** (phân tách profiles theo Phase: `core`, `oa`, `automation`, `queue`).
3. **Reverse Proxy & TLS:** Sử dụng **Caddy v2** (`caddy:2-alpine`) làm điểm vào công cộng duy nhất (cổng `80`/`443`), tận dụng Automatic HTTPS (Let's Encrypt) kèm volume `caddy_data:/data`, chỉ expose các đường dẫn Webhook hợp lệ và chặn tuyệt đối các đường dẫn quản trị/API nội bộ của OpenClaw (`/v1/*`, `/tools/invoke`).
4. **Hàng đợi Phân tán (Redis / BullMQ):** Không kích hoạt ở Phase 1–2 và tải thấp Phase 3; chỉ bật qua Docker profile `queue` khi lưu lượng webhook OA hoặc n8n thực sự đòi hỏi xử lý hàng đợi tách biệt.
5. **CI/CD:** Dùng **GitHub Actions** để kiểm thử, build image đẩy lên GHCR và deploy qua SSH có kiểm tra healthcheck & rollback.

## 3. Alternatives Considered
| Phương án thay thế | Lý do không chọn |
|---|---|
| **Kubernetes (K8s / EKS / GKE)** | Chi phí và độ phức tạp vận hành quá cao cho giai đoạn MVP đến mở rộng vừa; vi phạm Nguyên tắc #6, #7. |
| **Nginx + Certbot** | Cần cấu hình script gia hạn chứng chỉ SSL thủ công/cron phức tạp hơn so với Automatic HTTPS mặc định của Caddy v2. |
| **PaaS rời (Vercel / Render / Managed DB)** | OpenClaw Gateway là tiến trình chạy dài (long-running WebSocket + Gateway + local file-first SQLite memory) không phù hợp mô hình serverless function; thuê Managed DB + multi-service PaaS làm tăng chi phí cố định hàng tháng. |

## 4. Consequences
### Tích cực
- Chi phí hạ tầng cực thấp (`$0` ở local WSL2; `~$5–$24/tháng` cho Single VPS tùy Phase).
- Môi trường đồng nhất giữa WSL2 Docker và Production Linux VPS.
- Dễ kiểm soát bảo mật mạng qua 2 Docker networks (`edge_net` và `internal_net`) + UFW firewall trên 1 máy chủ duy nhất.

### Tiêu cực & Biện pháp giảm thiểu
- Single VPS là điểm lỗi đơn (Single Point of Failure) nếu nhà cung cấp VPS gặp sự cố → **Giảm thiểu:** Thiết lập sao lưu tự động hằng ngày (`pg_dump` + `openclaw_state` mã hóa đẩy lên Object Storage ngoài VPS) và diễn tập restore định kỳ để đảm bảo RTO nhanh khi cần dựng lại trên VPS mới.
- Cần tự quản lý bảo mật hệ điều hành VPS → **Giảm thiểu:** Áp dụng checklist hardening (`ufw`, `fail2ban`, SSH key-only, non-root containers, log rotation).
