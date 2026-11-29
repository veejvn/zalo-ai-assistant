# Infrastructure Blueprint (Phase 1–5)

Thư mục này lưu trữ cấu hình hạ tầng theo từng giai đoạn triển khai:

- `wsl/wslconfig.example` *(Phase 0)*: Cấu hình mẫu `.wslconfig` giới hạn tài nguyên cho WSL2 trên Windows.
- `n8n/` *(Phase 4)*: Lưu các file JSON workflow export mẫu của n8n (không chứa credentials).
- `docker-compose.yml` *(Phase 1+)*: Sẽ được tạo ở Phase 1 với Docker Compose profiles (`core`, `oa`, `automation`, `queue`).
- `Caddyfile` *(Phase 3/5)*: Cấu hình Reverse Proxy & Automatic HTTPS cho Production VPS.

> Tham khảo chi tiết: [../docs/design/09-deployment-and-devops.md](../docs/design/09-deployment-and-devops.md)
