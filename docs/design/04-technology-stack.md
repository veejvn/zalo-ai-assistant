# 04. Stack Công nghệ & Chi phí (Technology Stack)

> **Trạng thái tài liệu:** Phân tích lựa chọn công nghệ và ước tính chi phí tham chiếu (`2026-11-28`).  
> Mọi quyết định trọng yếu được ghi nhận chính thức tại thư mục [docs/adr/](../adr/README.md).

---

## 1. Bảng Tổng hợp Công nghệ Đề xuất

| Lớp hệ thống | Công nghệ lựa chọn | Vai trò | Trạng thái xác minh | Phase kích hoạt |
|---|---|---|---|---|
| **Agent Runtime** | **OpenClaw** | Gateway, Single Agent, Skills, Tools, Memory, Sessions | `CONFIRMED` | Phase 1 (MVP) |
| **LLM Provider** | **Google Gemini API** | Suy luận, đa phương thức, Google Search Grounding, URL Context | `CONFIRMED` | Phase 1 (MVP) |
| **Zalo Bot Channel** | **OpenClaw `@openclaw/zalo`** | Kết nối Zalo Bot API (Long-polling & Webhook) | `CONFIRMED` (Experimental) | Phase 1 (MVP) |
| **Zalo OA Adapter** | **NestJS (Node.js / TypeScript)** | Webhook OA, OAuth v4 rotation, Chuẩn hóa tin nhắn, CS API/GMF | `CONFIRMED` | Phase 3 |
| **Workflow Automation** | **n8n** | Workflow tự động hóa theo lịch/sự kiện ngoài | `CONFIRMED` | Phase 4 |
| **Database** | **PostgreSQL** | Dữ liệu ứng dụng OA, Idempotency, OAuth tokens, Audit & DB cho n8n | `CONFIRMED` | Phase 3 |
| **Cache / Queue** | **Redis + BullMQ** | Hàng đợi bất đồng bộ & rate-limit phân tán *(Chỉ bật khi cần)* | `CONFIRMED` | Phase 3/5 (Optional) |
| **Containerization** | **Docker & Docker Compose** | Đóng gói môi trường đồng nhất Local WSL2 và Production VPS | `CONFIRMED` | Phase 0–1 |
| **Reverse Proxy** | **Caddy v2** | Automatic HTTPS (Let's Encrypt), TLS termination, Routing | `CONFIRMED` | Phase 3 / Phase 5 |
| **CI/CD** | **GitHub Actions** | Lint, Test, Build Docker image và Deploy VPS tự động | `CONFIRMED` | Phase 5 |
| **Local Dev** | **Windows + WSL2 + Docker Desktop** | Môi trường phát triển cục bộ trên Windows | `CONFIRMED` | Phase 0 |

---

## 2. Phân tích Chi tiết Từng Công nghệ

### 2.1. Agent Runtime: OpenClaw
- **Lý do lựa chọn:** Đáp ứng sẵn toàn bộ lõi của một AI Assistant (Gateway, Channel Plugin cho Zalo Bot, hệ thống `SKILL.md`, file-first memory `MEMORY.md` + SQLite hybrid search BM25/vector, Session isolation `dmScope`, và bảo mật chống prompt injection). Xem [ADR-001](../adr/ADR-001-agent-runtime.md).
- **Ưu điểm:** Giảm mạnh thời gian ra MVP; kiến trúc file-first dễ kiểm soát và backup; hỗ trợ sẵn `/v1/responses`, `/v1/chat/completions` và `/hooks/*` để nối với NestJS/n8n.
- **Nhược điểm:** Plugin `@openclaw/zalo` đang ở trạng thái *Experimental*; phụ thuộc tốc độ phát triển và thay đổi cấu hình của upstream OpenClaw.
- **Giải pháp thay thế:** Tự xây bằng LangChain/LangGraph/Vercel AI SDK (tốn nhiều công sức làm memory, session, channel adapter); Dify/Coze (kém linh hoạt khi tùy biến code và tích hợp sâu Zalo OA).

### 2.2. LLM Provider: Google Gemini API
- **Lý do lựa chọn:** Hỗ trợ native multimodal (ảnh, PDF, audio, video) trên context window **1M tokens**, tích hợp sẵn **Google Search Grounding** và **URL Context** không cần mua search API rời, chi phí dòng Flash rất cạnh tranh và OpenClaw có plugin `google` chính thức. Xem [ADR-002](../adr/ADR-002-llm-provider.md).
- **Ưu điểm:** Xử lý tiếng Việt tốt; Files API hỗ trợ tối đa 2 GB/file (TTL 48h); có Paid Tier đảm bảo không dùng dữ liệu prompt để huấn luyện mô hình chung.
- **Nhược điểm:** Giá output token của các model suy luận Gemini 4 bao gồm *thinking tokens* có thể làm chi phí tăng nếu không cấu hình giới hạn hoặc định tuyến theo tầng model; Free Tier giới hạn thấp và có điều khoản sử dụng dữ liệu.
- **Giải pháp thay thế:** OpenAI API (GPT-4o / GPT-5 series), Anthropic Claude API (giá cao hơn và thiếu Search Grounding tích hợp chi phí thấp tương đương ở thời điểm thiết kế).

### 2.3. Zalo Integration: `@openclaw/zalo` (Bot) + NestJS (OA)
- **Lý do lựa chọn:** OpenClaw đã có sẵn `@openclaw/zalo` cho Zalo Bot (`CONFIRMED`), giúp triển khai Phase 1 ngay không cần viết code tích hợp kênh. Ngược lại, Zalo OA có OAuth v4 (25h access / single-use 3-month refresh), xác thực `X-ZEvent-Signature` từ `rawBody`, giới hạn 2s phản hồi webhook, cửa sổ CS 48h và nhóm GMF — cần một backend có kiểm soát chặt chẽ là **NestJS** đóng vai trò Adapter. Xem [ADR-003](../adr/ADR-003-zalo-integration.md).
- **Ưu điểm:** Tách bạch rõ phần chuẩn của OpenClaw và phần nghiệp vụ đặc thù của Zalo OA; NestJS hỗ trợ sẵn `rawBody: true`, `@nestjs/throttler`, `@nestjs/axios`, `@nestjs/bullmq`.
- **Nhược điểm:** Phải duy trì thêm 1 service TypeScript ở Phase 3.

### 2.4. Workflow Automation: n8n
- **Lý do lựa chọn:** Tự host bằng Docker, giao diện trực quan để kết nối hàng trăm dịch vụ ngoài (Google Workspace, Notion, Webhook, Cron, Email) mà không làm phình to mã nguồn NestJS hay OpenClaw.
- **Ưu điểm:** Hỗ trợ PostgreSQL backend, Webhook Trigger có Header Auth, dễ nối với OpenClaw `/hooks/agent`.
- **Nhược điểm:** Tiêu tốn thêm RAM trên VPS (~300–600 MB); cần quản lý chặt `N8N_ENCRYPTION_KEY`.

### 2.5. Data & Queue: PostgreSQL + Redis/BullMQ (Conditional)
- **PostgreSQL:** Bền vững, ACID đảm bảo khóa atomic cho OAuth v4 token rotation, unique constraint cho idempotency webhook, đồng thời phục vụ làm database cho n8n.
- **Redis + BullMQ:** **Không dùng ở MVP.** Chỉ kích hoạt khi Phase 3/5 xuất hiện lưu lượng webhook đồng thời cao cần hàng đợi tách riêng khỏi tiến trình NestJS hoặc cần chạy n8n Queue Mode.

### 2.6. Hạ tầng: Docker Compose + Caddy + GitHub Actions trên Single VPS
- **Lý do lựa chọn:** Gọn nhẹ, chi phí thấp, dễ sao lưu và phục hồi nhanh trên 1 VPS. Caddy tự động cấp/gia hạn chứng chỉ SSL không cần cấu hình Certbot phức tạp như Nginx. Xem [ADR-004](../adr/ADR-004-deployment-architecture.md).

---

## 3. Bảng Giá Tham chiếu Gemini API & Ước tính Chi phí Vận hành

### 3.1. Giá Gemini API Tham chiếu (`ai.google.dev` — Kiểm tra ngày `2026-11-28`)
> **Lưu ý (`CONFIRMED`):** Đơn giá tính theo **USD / 1 Million tokens** trên Paid Tier. Giá output bao gồm *thinking tokens* đối với các model có suy luận. Một số model có lộ trình điều chỉnh giá cuối năm 2026 / đầu 2027.

| Model ID | Vai trò đề xuất | Input ($ / 1M) | Output ($ / 1M) | Context Caching | Ghi chú |
|---|---|---|---|---|---|
| `gemini-3.5-flash-lite` | Phân loại, tóm tắt nhanh, tác vụ nhẹ | `$0.30` | `$2.50` | `$0.03` | Rất tiết kiệm cho tin nhắn ngắn. |
| `gemini-3.8-flash` | **Mặc định MVP** (Chat, Research, Doc, Dịch) | `$0.75` *(từ 01/01/2027: `$1.50`)* | `$3.75` *(từ 01/01/2027: `$7.50`)* | `$0.075` → `$0.15` (+ lưu trữ/giờ) | Cân bằng tốt nhất tốc độ/chất lượng/giá. |
| `gemini-4-hydrogen` | Coding, phân tích tài liệu phức tạp | `$1.50` | `$7.50` | — | Giá cố định, hiệu năng suy luận tốt. |
| `gemini-4-argon` | Default ref của OpenClaw (`google/gemini-4-argon`) | `$2.00` *(từ 01/12/2026: `$4.00`)* | `$10.00` *(từ 01/12/2026: `$20.00`)* | `$0.10` → `$0.20` (implicit) | Chỉ dùng cho tác vụ khó nếu ngân sách cho phép. |
| `gemini-4-neon` | Suy luận chuyên sâu cao cấp | `$3.00` | `$15.00` | `$0.15` (cached) | Dùng có chọn lọc / theo yêu cầu. |

### 3.2. Ước tính Chi phí Vận hành Hàng tháng (Tham khảo)

| Hạng mục chi phí | Kịch bản 1: MVP Cá nhân / Nhóm nhỏ (Phase 1–2) | Kịch bản 2: Team / Doanh nghiệp vừa có OA (Phase 3–5) | Kịch bản 3: Production Mở rộng |
|---|---|---|---|
| **VPS (Linux)** | `$5 – $12 / tháng` (2 vCPU, 4 GB RAM — hoặc chạy Local WSL2 = `$0`) | `$12 – $24 / tháng` (4 vCPU, 8 GB RAM) | `$24 – $48 / tháng` (4–8 vCPU, 16 GB RAM) |
| **Domain (.vn / .com)** | `$0` (nếu dùng Long-polling) hoặc `~$1 / tháng` (quy đổi năm) | `~$1 – $3 / tháng` | `~$1 – $3 / tháng` |
| **Gemini API (Paid Tier)** | `~$3 – $15 / tháng` (chủ yếu `gemini-3.8-flash` / `3.5-flash-lite`) | `~$15 – $60 / tháng` (Model tiering + Grounding) | `~$60 – $200+ / tháng` (tùy lưu lượng & file/video) |
| **Zalo Bot Platform** | Miễn phí tạo bot cơ bản (kiểm tra giới hạn chính sách hiện hành) | Miễn phí / theo chính sách Zalo Bot | Theo chính sách Zalo Bot |
| **Zalo OA & Nhóm GMF** | `$0` (chưa dùng OA) | **Phụ thuộc biểu phí Zalo OA / ZBS** (Gói OA xác thực + tin nhắn ngoài 48h + gói GMF `gmf10/50/100`) | **Phụ thuộc biểu phí Zalo OA / ZBS** |
| **Tổng ước tính (chưa gồm phí gói Zalo OA)** | **`$8 – $28 / tháng`** | **`$28 – $87 / tháng`** | **`$85 – $250+ / tháng`** |

---

## 4. Những Công nghệ CHƯA Cần Thiết ở Giai đoạn MVP

Để tránh over-engineering (`Nguyên tắc #6, #7`), các công nghệ sau **không đưa vào MVP (Phase 1–2)**:
1. **Redis & BullMQ:** Chỉ xem xét từ Phase 3/5 khi webhook Zalo OA có tải đồng thời lớn vượt khả năng xử lý nền an toàn trong tiến trình.
2. **NestJS Adapter:** Chưa cần khi mới chạy Zalo Bot qua `@openclaw/zalo`.
3. **n8n:** Chưa cần cho đến Phase 4 khi phần lõi AI Assistant trên Zalo đã ổn định.
4. **Vector Database rời (Qdrant, Pinecone, Milvus, pgvector phức tạp):** OpenClaw đã tích hợp sẵn SQLite hybrid search (BM25 + vector) cho `MEMORY.md` (`CONFIRMED`).
5. **Kubernetes (K8s), Terraform, Service Mesh, Kafka/RabbitMQ:** Dư thừa hoàn toàn cho quy mô Single VPS + Docker Compose.
6. **Hệ thống Observability nặng (ELK Stack / Prometheus + Grafana full stack):** Ở giai đoạn đầu chỉ cần Docker structured logs + healthchecks + cảnh báo uptime đơn giản.

---

## Tài liệu Liên quan
- Trước đó: [03-system-architecture.md](./03-system-architecture.md)
- Tiếp theo: [05-integration-design.md](./05-integration-design.md)
- Quyết định kiến trúc: [ADR-001](../adr/ADR-001-agent-runtime.md), [ADR-002](../adr/ADR-002-llm-provider.md), [ADR-003](../adr/ADR-003-zalo-integration.md), [ADR-004](../adr/ADR-004-deployment-architecture.md)
