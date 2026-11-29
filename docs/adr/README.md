# Architecture Decision Records (ADR)

Thư mục này lưu trữ các **Quyết định Kiến trúc Quan trọng (Architecture Decision Records)** cho dự án **Zalo AI Assistant**. Mỗi ADR ghi lại bối cảnh, quyết định đã chọn, các phương án thay thế đã cân nhắc, hệ quả và trạng thái xác minh hiện tại.

---

## Quy ước Trạng thái ADR

| Trạng thái | Ý nghĩa |
|---|---|
| `Proposed` | Đề xuất kiến trúc mục tiêu ở giai đoạn thiết kế; chưa triển khai hoặc chưa khóa cứng. |
| `Accepted` | Quyết định đã được chốt cho giai đoạn tương ứng (có thể kèm điều kiện benchmark/verify). |
| `Partially Accepted` | Phần lõi đã chốt từ tài liệu xác minh; một số điểm tích hợp vẫn chờ kiểm chứng sandbox trước khi coding. |
| `Superseded` | Đã bị thay thế bởi một ADR mới hơn. |
| `Deprecated` | Không còn áp dụng. |

---

## Danh sách ADR Hiện tại

| Mã | Tiêu đề | Trạng thái | Ngày | Liên kết |
|---|---|---|---|---|
| **ADR-001** | Chọn OpenClaw làm Agent Runtime trung tâm (Single Agent + Skills/Tools) | `Accepted (Phase 1 MVP)` | `2026-11-28` | [ADR-001-agent-runtime.md](./ADR-001-agent-runtime.md) |
| **ADR-002** | Chọn Google Gemini API làm LLM Provider & Chiến lược Model Tiering | `Accepted (Benchmark Pending)` | `2026-11-28` | [ADR-002-llm-provider.md](./ADR-002-llm-provider.md) |
| **ADR-003** | Chiến lược Tích hợp Kênh Zalo Bot (`@openclaw/zalo`) và Zalo OA (NestJS Adapter - Optional) | `Accepted (Bot Active / OA Deferred)` | `2026-11-29` | [ADR-003-zalo-integration.md](./ADR-003-zalo-integration.md) |
| **ADR-004** | Kiến trúc Triển khai Single VPS + Docker Compose + Caddy + WSL2 Local Dev | `Proposed` | `2026-11-28` | [ADR-004-deployment-architecture.md](./ADR-004-deployment-architecture.md) |

---

## Tài liệu Liên quan
- Tổng mục lục bộ tài liệu: [../README.md](../README.md)
- Kiến trúc hệ thống: [../design/03-system-architecture.md](../design/03-system-architecture.md)
