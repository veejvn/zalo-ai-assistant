# ADR-001: Chọn OpenClaw làm Agent Runtime trung tâm (Single Agent + Skills/Tools)

- **Status:** `Accepted — Phase 1 MVP` (`2026-11-28`)
- **Tham chiếu xác minh:** `https://docs.openclaw.ai/` (`CONFIRMED`)

---

## 1. Context
Dự án Zalo AI Assistant cần một lõi xử lý AI Agent có khả năng:
- Quản lý phiên hội thoại cô lập theo từng người dùng/nhóm chat.
- Lưu trữ và truy xuất trí nhớ dài hạn (Memory) gọn nhẹ không cần hạ tầng Vector DB cồng kềnh.
- Mở rộng năng lực linh hoạt qua các Skills/Tools (tóm tắt, tra cứu web, đọc tài liệu, hỏi đáp lập trình, gọi workflow ngoài).
- Có sẵn cơ chế bảo mật chống Prompt Injection, kiểm soát quyền truy cập (`dmPolicy`, `groupPolicy`) và tích hợp được với Zalo Bot cũng như các dịch vụ ngoài (NestJS, n8n).

Theo nguyên tắc kiến trúc #1 và #3, dự án ưu tiên không tự xây dựng lại Agent Runtime nếu giải pháp sẵn có đã đáp ứng.

## 2. Decision
1. Sử dụng **OpenClaw** làm **Agent Runtime trung tâm duy nhất** của toàn hệ thống (Gateway chạy trên cổng mặc định `18789`).
2. Áp dụng mô hình **Single Agent (`main`) + Multiple Skills (`SKILL.md`) + Tools**, thay vì triển khai kiến trúc multi-agent swarm phức tạp ngay từ đầu.
3. Sử dụng hệ thống Memory file-first tích hợp sẵn của OpenClaw (`SOUL.md`, `AGENTS.md`, `USER.md`, `MEMORY.md`, `memory/YYYY-MM-DD.md` + SQLite hybrid search BM25/vector) và cô lập phiên qua `dmScope: "per-account-channel-peer"` (cho kênh trực tiếp) hoặc `x-openclaw-session-key` (cho kênh đi qua NestJS Adapter).

## 3. Alternatives Considered
| Phương án thay thế | Lý do không chọn |
|---|---|
| **Tự xây Agent Runtime bằng LangGraph / Vercel AI SDK** | Tốn thời gian tự phát triển lại Channel adapter, Session isolation, Memory hybrid search, Prompt Injection wrapping và Tool policy; vi phạm Nguyên tắc #3. |
| **Dùng n8n AI Agent node làm lõi chính** | n8n mạnh về workflow tự động hóa theo trigger, nhưng không tối ưu cho hội thoại liên tục, `SKILL.md` module hóa, session isolation theo peer và Zalo Bot channel plugin; vi phạm Nguyên tắc #5. |
| **Multi-Agent Swarm ngay từ MVP** | Tăng độ trễ phản hồi trên chat Zalo, nhân đôi/ba chi phí token và phức tạp hóa debug trong khi Single Agent + 6 Skills đã đáp ứng đầy đủ nhu cầu MVP. |

## 4. Consequences
### Tích cực
- Rút ngắn đáng kể thời gian ra mắt **Zalo Bot MVP** (Phase 1–2) vì không phải viết code Agent loop hay Zalo Bot client.
- Kiến trúc file-first minh bạch, dễ kiểm soát version, dễ sao lưu và dễ cho AI Coding Agent đọc/chỉnh sửa `SKILL.md`.
- Hỗ trợ sẵn OpenAI-compatible HTTP endpoints (`/v1/responses`, `/v1/chat/completions`) và `/hooks/agent` để ghép nối sạch sẽ với NestJS và n8n ở Phase 3–4.

### Tiêu cực & Biện pháp giảm thiểu
- Phụ thuộc vào vòng đời phát triển và thay đổi cấu hình của upstream OpenClaw → **Giảm thiểu:** Khóa phiên bản Docker image cụ thể (pin tag) và test kỹ trước khi nâng cấp.
- Token của OpenClaw Gateway (`OPENCLAW_GATEWAY_TOKEN`) có quyền operator đầy đủ → **Giảm thiểu:** Chỉ giao tiếp qua mạng Docker nội bộ, không bao giờ mở port `18789` ra internet công cộng.
