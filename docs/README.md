# Bộ Tài liệu Kỹ thuật – Zalo AI Assistant (Documentation-First)

> **Trạng thái dự án:** Đã hoàn tất Phase 0–2 trên Zalo Bot (`@openclaw/zalo`); đang triển khai **Phase 3 (n8n Automation & PostgreSQL)**. Module **NestJS Zalo OA Adapter** được hoãn sang trạng thái **Tùy chọn (Deferred / Optional)** cho nhu cầu doanh nghiệp.  
> **Thời điểm rà soát gần nhất:** `2026-11-29`  
> **Đối tượng sử dụng tài liệu:** Kiến trúc sư phần mềm, Kỹ sư phát triển, DevOps và **AI Coding Agents** trong các Phase triển khai tiếp theo.

---

## 1. Quy ước Trạng thái Kiến trúc & Kiểm chứng

Để đảm bảo AI Coding Agent và đội ngũ kỹ thuật **không suy diễn API, endpoint, payload hoặc quyền truy cập chưa được xác nhận**, toàn bộ bộ tài liệu tuân thủ hai hệ thống nhãn sau:

### 1.1. Phân loại Trạng thái Kiến trúc
| Lớp trạng thái | Ý nghĩa | Phạm vi trong bộ tài liệu |
|---|---|---|
| **Kiến trúc đã xác minh** | Các thành phần, giao thức, giới hạn và cơ chế đã đối chiếu trực tiếp từ tài liệu chính thức bên thứ ba (`2026-11-28`). | Đánh dấu `CONFIRMED` kèm đường dẫn nguồn chính thức. |
| **Kiến trúc đề xuất (Blueprint)** | Thiết kế mục tiêu cho hệ thống Zalo AI Assistant (schema PostgreSQL, NestJS Adapter, luồng n8n, Docker Compose, Caddyfile, CI/CD). | Mô tả trong tài liệu là bản thiết kế tham chiếu; **chưa tạo file cấu hình thực thi**. |
| **Kiến trúc đã triển khai** | Hệ thống đang chạy thực tế trên môi trường Local/VPS. | **Chưa có** (sẽ cập nhật khi bắt đầu Phase 1). |

### 1.2. Nhãn Mức độ Xác minh (`Verification Labels`)
- `CONFIRMED`: Đã xác minh trực tiếp từ tài liệu chính thức tại thời điểm `2026-11-28`.
- `PARTIALLY CONFIRMED`: Mới xác minh được một phần qua tài liệu công khai; còn chi tiết runtime/payload/hạn mức cần kiểm chứng trên sandbox thực tế trước khi code.
- `UNVERIFIED`: Chưa tìm thấy đủ bằng chứng chính thức từ tài liệu đã kiểm tra.
- `NOT SUPPORTED`: Nền tảng hoặc plugin chính thức không hỗ trợ theo tài liệu đã kiểm tra.

---

## 2. Mục lục Bộ Tài liệu

### 2.1. Tài liệu Kiến trúc & Thiết kế (`docs/design/`)
| STT | Tài liệu | Nội dung chính |
|---|---|---|
| 01 | [01-project-overview.md](./design/01-project-overview.md) | Mục tiêu, tầm nhìn, bài toán, đối tượng sử dụng, phạm vi (In-Scope / Out-of-Scope) và 8 nguyên tắc kiến trúc. |
| 02 | [02-requirements.md](./design/02-requirements.md) | Functional & Non-Functional Requirements, User Stories, Use Cases, Acceptance Criteria và phân ranh giới MVP vs Future. |
| 03 | [03-system-architecture.md](./design/03-system-architecture.md) | Tổng quan kiến trúc phân lớp, trách nhiệm thành phần, luồng dữ liệu, luồng lỗi/retry và 4 sơ đồ Mermaid kiến trúc/luồng xử lý. |
| 04 | [04-technology-stack.md](./design/04-technology-stack.md) | Phân tích stack công nghệ, ưu/nhược điểm, giải pháp thay thế, ước tính chi phí 3 kịch bản và danh mục công nghệ chưa cần ở MVP. |
| 05 | [05-integration-design.md](./design/05-integration-design.md) | Thiết kế tích hợp Zalo Bot (`@openclaw/zalo`), Zalo OA (NestJS Adapter), OpenClaw HTTP/Hooks, Gemini API, n8n, Normalization & Media Handling. |
| 06 | [06-agent-design.md](./design/06-agent-design.md) | Kiến trúc Single Agent + Skills/Tools, Memory Strategy, Session Isolation, Context Management, Prompt Injection Defense và thiết kế 6 Skills ban đầu. |
| 07 | [07-data-design.md](./design/07-data-design.md) | Ranh giới dữ liệu OpenClaw vs PostgreSQL, Database ERD (Mermaid), thiết kế bảng chi tiết và Data Retention Policy. |
| 08 | [08-security-and-privacy.md](./design/08-security-and-privacy.md) | Threat Model, quản lý Secrets, xác thực Webhook, cô lập User/Group, Sandbox Docker, bảo vệ Prompt Injection, Privacy & Cost Control. |
| 09 | [09-deployment-and-devops.md](./design/09-deployment-and-devops.md) | Local Dev (Windows WSL2 + Docker), Production Single VPS, Docker Compose blueprint, Caddy, GitHub Actions, Backup/Restore & Monitoring. |
| 10 | [10-development-roadmap.md](./design/10-development-roadmap.md) | Lộ trình triển khai mới (Phase 0–5: ưu tiên Zalo Bot + n8n Automation, Zalo OA Adapter đặt ở trạng thái Optional/Deferred), Deliverables & Verification Gates. |
| 11 | [11-testing-strategy.md](./design/11-testing-strategy.md) | Chiến lược kiểm thử Unit, Integration, E2E, Webhook, Agent Behavior, Security, Performance và Cost Testing. |
| 12 | [12-risks-and-limitations.md](./design/12-risks-and-limitations.md) | Ma trận rủi ro, giới hạn API Zalo/OpenClaw/Gemini, rủi ro bảo mật/chi phí và bảng tổng hợp các điểm chưa xác minh. |
| 13 | [13-glossary.md](./design/13-glossary.md) | Bảng giải thích thuật ngữ kỹ thuật (Agent Runtime, Skill, Tool, Session, Memory, Webhook, GMF, Idempotency, Grounding, v.v.). |

### 2.2. Architecture Decision Records (`docs/adr/`)
| Mã ADR | Tài liệu | Trạng thái | Tóm tắt quyết định |
|---|---|---|---|
| Index | [adr/README.md](./adr/README.md) | Active | Quy ước viết và vòng đời ADR. |
| ADR-001 | [ADR-001-agent-runtime.md](./adr/ADR-001-agent-runtime.md) | `Accepted (Phase 1 MVP)` | Chọn OpenClaw làm Agent Runtime trung tâm (Single Agent + Skills/Tools). |
| ADR-002 | [ADR-002-llm-provider.md](./adr/ADR-002-llm-provider.md) | `Accepted (Benchmark Pending)` | Chọn Google Gemini API (Paid Tier cho Prod) với chiến lược Model Tiering. |
| ADR-003 | [ADR-003-zalo-integration.md](./adr/ADR-003-zalo-integration.md) | `Accepted (Bot Active / OA Deferred)` | Kênh chính `@openclaw/zalo` (Zalo Bot); hoãn NestJS Zalo OA Adapter sang Optional Enterprise; loại trừ `@openclaw/zalouser`. |
| ADR-004 | [ADR-004-deployment-architecture.md](./adr/ADR-004-deployment-architecture.md) | `Proposed` | Single VPS + Docker Compose + Caddy + GitHub Actions; Local dev trên Windows WSL2. |

### 2.3. Kiểm thử Thực thi Theo Phase (`docs/testing/`)
| Giai đoạn | Tài liệu | Nội dung chính |
|---|---|---|
| Index | [testing/README.md](./testing/README.md) | Mục lục bộ kiểm thử thực thi và liên kết tới chiến lược kiểm thử tổng thể. |
| Phase 2 | [phase2-test-suite.md](./testing/phase2-test-suite.md) | 18 Golden Prompts cho 6 Skills, kiểm tra nhóm chat Zalo Bot và 6 kịch bản Red-Teaming (`SEC-01` → `SEC-06`). |

---

## 3. Hướng dẫn Đọc cho AI Coding Agent & Kỹ sư

1. **Khi bắt đầu Phase 0–1 (Zalo Bot MVP):** Đọc tuần tự `01` → `03` → `05` (mục Zalo Bot & Gemini) → `06` → `09` (mục Local WSL2) → `10` (Phase 0–1) → `ADR-001`, `ADR-002`, `ADR-003`.
2. **Khi triển khai Phase 2 (Skills & Memory):** Đọc `06`, `08` (Prompt Injection & Isolation), `11` (Agent Behavior & Cost Testing).
3. **Khi triển khai Phase 3 (n8n Automation & PostgreSQL):** Đọc `05` (mục n8n & OpenClaw Hooks), `08`, `10` (Phase 3), `infra/n8n/README.md`.
4. **Khi triển khai Phase 4 (Production VPS):** Đọc `08`, `09`, `10` (Phase 4), `ADR-004`.
5. **Khi kích hoạt Module Tùy chọn (Optional NestJS + Zalo OA Adapter):** Bắt buộc kiểm tra các mục 4–6 trong bảng **Pre-Coding Verification Checklist** ở Mục 5 bên dưới trước khi viết code; đọc kỹ `05`, `07`, `08`, `11` (Webhook & Idempotency).

---

## 4. Phạm vi MVP Khả thi (Đã đối chiếu nền tảng)

Dựa trên các tính năng `CONFIRMED`, phạm vi **MVP khả thi nhất ở Phase 1–2** sử dụng **OpenClaw + `@openclaw/zalo` + Gemini API**:
- Nhận và trả lời tin nhắn trực tiếp (DM) trên Zalo Bot với cơ chế bảo mật `dmPolicy: "pairing"` hoặc `"allowlist"`.
- Nhận và trả lời trong nhóm chat Zalo Bot khi được `@mention` (`groupPolicy: "allowlist"` + mention-gated), tự động chia đoạn phản hồi dài tối đa `2.000` ký tự/tin nhắn.
- Ghi nhớ ngữ cảnh phiên hội thoại riêng biệt theo từng người dùng/kênh (`dmScope: "per-account-channel-peer"`) và lưu trí nhớ dài hạn dạng Markdown (`MEMORY.md`, `memory/YYYY-MM-DD.md`) kết hợp tìm kiếm hybrid SQLite.
- Thực thi các Skills cốt lõi: Hỏi đáp kiến thức & lập trình, Tra cứu web (Gemini Google Search Grounding / URL Context), Dịch thuật, Đọc/phân tích hình ảnh và tài liệu trong giới hạn `mediaMaxMb: 5`.
- Chạy ổn định ở chế độ **Long-polling** trên Local Windows (WSL2 + Docker) mà chưa cần mở port hay domain công khai.

---

## 5. Danh sách Các Vấn đề Cần Xác minh Trước khi Coding (`Pre-Coding Verification Checklist`)

| STT | Hạng mục cần xác minh | Trạng thái hiện tại | Thời điểm kiểm tra bắt buộc | Cách thức kiểm chứng |
|---|---|---|---|---|
| 1 | Hỗ trợ thực tế của Zalo Bot API cho file PDF/DOCX, audio/voice và video (cả inbound & outbound) thông qua `@openclaw/zalo`. | **`NOT SUPPORTED`** *(Đã xác minh thực tế 2026-11-29)* | Đã kiểm tra Phase 1–2 | Đã kiểm tra mã nguồn `@openclaw/zalo@2026.11.10` và test gửi PDF thật: Zalo Bot chỉ hỗ trợ text & ảnh (`CONFIRMED`); PDF/DOCX/audio/video rơi vào `message.unsupported.received` (chỉ hỗ trợ trực tiếp ở Zalo OA Phase 3). |
| 2 | Bot trong nhóm chat Zalo có nhận được tin nhắn *không tag/mention* từ server Zalo để tích lũy log phục vụ Skill Chat Summary hay server Zalo chặn ngay trước khi gửi tới Bot. | `PARTIALLY CONFIRMED` | Trước Phase 2 | Kiểm tra sự kiện `getUpdates` / Webhook của Zalo Bot trong nhóm test khi thành viên nhắn tin không `@mention`. |
| 3 | Có tồn tại API lấy lại lịch sử tin nhắn cũ (history backfill) của nhóm trên Zalo Bot Platform hay Zalo OA GMF không. | `UNVERIFIED` | Trước Phase 2 & Phase 3 | Rà soát trực tiếp tài liệu đặc tả endpoint mới nhất tại `bot.zaloplatforms.com/docs` và `developers.zalo.me` trong phiên sandbox. |
| 4 | Khả năng truyền multimodal attachments (ảnh, PDF, video) từ NestJS Adapter qua OpenClaw HTTP `/v1/responses` hoặc `/v1/chat/completions` tới Gemini. | `PARTIALLY CONFIRMED` | Chỉ áp dụng nếu kích hoạt Module Zalo OA (Optional) | Thử nghiệm trực tiếp với container OpenClaw bật `chatCompletions` / `responses` xem định dạng `image_url` / `input_file` nào được forward đúng tới provider `google`. |
| 5 | Định dạng chính xác giá trị header `X-ZEvent-Signature` của Zalo OA (có tiền tố `mac=` hay chỉ chuỗi hex SHA-256 thuần) trên phiên bản app đăng ký thực tế. | `PARTIALLY CONFIRMED` | Chỉ áp dụng nếu kích hoạt Module Zalo OA (Optional) | Đăng ký Webhook test trên Zalo Developers Portal, log header thực tế từ request ping của Zalo và đối chiếu hàm tính MAC. |
| 6 | Gửi outbound video/audio/file qua Zalo OA CS API v3 (`/v3.0/oa/message/cs`) và hạn mức miễn phí/biểu phí cụ thể của gói OA + GMF tại thời điểm triển khai. | `PARTIALLY CONFIRMED` | Chỉ áp dụng nếu kích hoạt Module Zalo OA (Optional) | Kiểm tra tài khoản OA xác thực trên `oa.zalo.me` và bảng giá ZBS hiện hành; test gửi attachment qua API sandbox. |
| 7 | Hạn mức RPM, TPM, RPD thực tế của dự án Google AI Studio cho các model `gemini-3.5-flash-lite`, `gemini-3.8-flash`, `gemini-4-hydrogen`, `gemini-4-argon`. | `PARTIALLY CONFIRMED` | Trước Phase 1 & Phase 5 | Kiểm tra trực tiếp trang **Rate Limits** trong Google AI Studio sau khi gắn Billing Tier 1. |

---

## 6. Nguồn Tài liệu Chính thức Tham khảo (Kiểm tra ngày `2026-11-28`)

- **OpenClaw Documentation:** [https://docs.openclaw.ai/](https://docs.openclaw.ai/)
- **Zalo Bot Platforms:** [https://bot.zaloplatforms.com/](https://bot.zaloplatforms.com/)
- **Zalo Developers Portal:** [https://developers.zalo.me/](https://developers.zalo.me/)
- **Zalo Official Account Manager:** [https://oa.zalo.me/](https://oa.zalo.me/)
- **Google Gemini API Docs:** [https://ai.google.dev/gemini-api/docs](https://ai.google.dev/gemini-api/docs)
- **n8n Documentation:** [https://docs.n8n.io/](https://docs.n8n.io/)
- **NestJS Documentation:** [https://docs.nestjs.com/](https://docs.nestjs.com/)
- **Docker Documentation:** [https://docs.docker.com/](https://docs.docker.com/)
- **Caddy Documentation:** [https://caddyserver.com/docs/](https://caddyserver.com/docs/)
