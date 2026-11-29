# 01. Tổng quan Dự án (Project Overview)

> **Trạng thái tài liệu:** Kiến trúc đề xuất (Documentation-First) | **Cập nhật:** `2026-11-28`

---

## 1. Mục tiêu và Tầm nhìn

### 1.1. Tầm nhìn
Xây dựng **Zalo AI Assistant** trở thành một trợ lý AI cá nhân và tổ chức đáng tin cậy, vận hành trực tiếp trên hệ sinh thái nhắn tin phổ biến nhất tại Việt Nam (Zalo), kết hợp sức mạnh điều phối **Agent Runtime (OpenClaw)**, năng lực suy luận đa phương thức của **Google Gemini API**, kênh giao tiếp chính thức (**Zalo Bot** và **Zalo Official Account**) cùng khả năng mở rộng tự động hóa qua **n8n**.

### 1.2. Mục tiêu cụ thể
1. **Tiếp cận tự nhiên ngay trên Zalo:** Cho phép người dùng tương tác với AI Assistant thông qua chat 1-1 (Direct Message) hoặc `@mention` trong nhóm chat được cấp phép mà không cần cài đặt ứng dụng mới.
2. **Hỗ trợ tri thức & năng suất đa phương thức:** Cung cấp khả năng hỏi đáp kỹ thuật, lập trình, tra cứu web có dẫn nguồn, dịch thuật, đọc hiểu tài liệu, hình ảnh và tóm tắt nội dung hội thoại trong phạm vi dữ liệu nền tảng cho phép.
3. **Kiến trúc thực dụng, chi phí tối ưu:** Tận dụng tối đa OpenClaw thay vì tự phát triển Agent Runtime; ưu tiên triển khai nhanh Zalo Bot MVP trước khi mở rộng sang Zalo OA (qua NestJS Adapter) và tự động hóa n8n.
4. **An toàn, minh bạch và dễ bảo trì:** Cô lập phiên giữa người dùng và nhóm chat, kiểm soát chặt chẽ chi phí token và tuân thủ nghiêm ngặt chính sách API chính thức của Zalo.

---

## 2. Vấn đề Cần Giải quyết

| Vấn đề thực tế | Tác động hiện tại | Cách Zalo AI Assistant giải quyết |
|---|---|---|
| **Chuyển ngữ cảnh liên tục (Context Switching)** | Người dùng phải thoát Zalo, mở trình duyệt/IDE để hỏi AI, dịch thuật hoặc tóm tắt tài liệu rồi copy lại vào Zalo. | Đưa AI Assistant trực tiếp vào luồng chat Zalo DM và nhóm làm việc hợp lệ. |
| **Quá tải thông tin trong hội thoại dài** | Khó nắm bắt các ý chính khi trao đổi công việc dài hoặc có nhiều tài liệu/liên kết gửi vào đoạn chat. | Cung cấp Skill tóm tắt hội thoại (`Chat Summary`) và trích xuất thông tin từ tài liệu/URL. |
| **Phân mảnh kênh giao tiếp cá nhân & khách hàng** | Bot cá nhân/nhóm nội bộ và kênh chăm sóc khách hàng OA thường tách rời, không dùng chung bộ tri thức và Skills. | Dùng chung một **OpenClaw Agent Core + Skills** cho cả kênh Zalo Bot (trực tiếp) và kênh Zalo OA (qua NestJS Adapter). |
| **Thiếu kết nối từ hội thoại tới hành động tự động** | Sau khi AI trả lời, người dùng vẫn phải nhập liệu thủ công sang Google Sheets, Notion, Email, hoặc hệ thống CRM. | Tích hợp **n8n** ở Phase 4 để thực thi các workflow tự động hóa theo sự kiện hoặc lệnh có kiểm soát. |

---

## 3. Đối tượng Sử dụng (Target Users)

1. **Người dùng Cá nhân / Nhóm Kỹ thuật (Power Users — Kênh Zalo Bot):**
   - Lập trình viên, kỹ sư, quản lý dự án cần tra cứu nhanh kiến thức, debug code, đọc tài liệu PDF/ảnh, dịch thuật và tóm tắt nội dung trao đổi ngay trên Zalo.
2. **Người dùng Cuối / Khách hàng Doanh nghiệp (End Users — Kênh Zalo OA):**
   - Khách hàng hoặc thành viên nhóm cộng đồng GMF tương tác với Official Account của tổ chức để được giải đáp, tra cứu tài liệu và hỗ trợ tự động.
3. **Quản trị viên Hệ thống (System Operator / Developer):**
   - Người cấu hình OpenClaw, phê duyệt pairing người dùng/nhóm, quản lý API keys, theo dõi token budget, kiểm tra logs và vận hành VPS/Docker.

---

## 4. Phạm vi Dự án (Project Scope)

### 4.1. Trong phạm vi (In-Scope)

#### Giai đoạn MVP (Phase 1–2 — Ưu tiên trước)
- Tích hợp **Zalo Bot** qua plugin chính thức `@openclaw/zalo` trên **OpenClaw** (`CONFIRMED`).
- Kết nối **Google Gemini API** làm LLM provider chính cho OpenClaw (`CONFIRMED`).
- Tương tác DM 1-1 và nhóm chat Zalo Bot ở chế độ **mention-gated** (`@bot`) với kiểm soát truy cập `dmPolicy` / `groupPolicy` (`CONFIRMED`).
- Bộ nhớ ngữ cảnh hội thoại theo phiên (`dmScope`) và trí nhớ dài hạn file-first của OpenClaw (`MEMORY.md`, `memory/YYYY-MM-DD.md`).
- 6 Skills ban đầu: Chat Summary (trong phạm vi tin nhắn Bot nhận được), Technical Assistant, Web Research, Document Assistant, Media Assistant, Translation.

#### Giai đoạn Mở rộng Có kế hoạch (Phase 3–5)
- Xây dựng **NestJS Zalo OA Adapter** tiếp nhận Webhook Zalo OA (1-1 và nhóm GMF nếu OA đủ điều kiện), xác thực chữ ký `X-ZEvent-Signature`, quản lý OAuth v4 token rotation, chuẩn hóa tin nhắn và chuyển tiếp tới OpenClaw qua HTTP API nội bộ.
- Lưu trữ dữ liệu ứng dụng thiết yếu trên **PostgreSQL** (idempotency webhook, tokens mã hóa, ánh xạ session, metadata hội thoại, audit/token usage).
- Tích hợp **n8n** cho các workflow tự động hóa có kiểm soát.
- Đóng gói **Docker Compose + Caddy** triển khai trên VPS với CI/CD qua **GitHub Actions**.

### 4.2. Ngoài phạm vi (Out-of-Scope)
- **KHÔNG sử dụng tích hợp tài khoản Zalo cá nhân không chính thức** (`@openclaw/zalouser` / `zca-js` hoặc tự động hóa trình duyệt giả lập người dùng) vì vi phạm điều khoản sử dụng và có nguy cơ khóa tài khoản (`CONFIRMED`).
- **KHÔNG tự xây dựng Agent Runtime mới** (loop gọi tool, quản lý memory vector tự chế) khi OpenClaw đã đáp ứng (`Nguyên tắc #3`).
- **KHÔNG ép buộc Zalo OA tham gia nhóm chat cá nhân bất kỳ:** Nền tảng Zalo OA chỉ hỗ trợ nhóm **GMF** do OA xác thực tạo và quản lý (`NOT SUPPORTED` cho nhóm cá nhân thông thường).
- **KHÔNG đọc trộm hoặc thu thập lịch sử tin nhắn ngoài quyền API:** Chỉ xử lý tin nhắn được gửi trực tiếp tới Bot/OA hoặc trong phạm vi webhook nền tảng cung cấp (`Nguyên tắc #8`).
- **KHÔNG triển khai Microservices, Kubernetes, Message Broker nặng (Kafka) hoặc Vector DB rời** trong giai đoạn hiện tại (`Nguyên tắc #6, #7`).
- **KHÔNG tự huấn luyện/fine-tune mô hình ngôn ngữ (LLM)** và không xử lý giao dịch thanh toán/tài chính nhạy cảm trực tiếp qua chat bot.

---

## 5. Định hướng và 8 Nguyên tắc Kiến trúc Cốt lõi

| # | Nguyên tắc | Áp dụng vào thiết kế |
|---|---|---|
| 1 | **OpenClaw là trung tâm xử lý AI Agent** | Mọi suy luận, Skills, Tools, Session và Memory đều tập trung tại OpenClaw Gateway. |
| 2 | **Gemini API là nhà cung cấp LLM** | Sử dụng provider `google` qua AI Studio API Key (Paid Tier cho Production), tận dụng multimodal & Grounding. |
| 3 | **Không tự xây Agent Runtime** | Tái sử dụng hoàn toàn hệ thống Skills (`SKILL.md`), Memory (`MEMORY.md`), Sandbox và Session của OpenClaw. |
| 4 | **NestJS chỉ làm Adapter cho Zalo OA** | NestJS không chứa logic AI Agent; chỉ lo OAuth v4, verify webhook, chuẩn hóa payload, idempotency và gọi OpenClaw API. |
| 5 | **n8n xử lý workflow, không thay thế Agent** | n8n chỉ đảm nhiệm tác vụ định kỳ, tích hợp SaaS/CRM bên ngoài và gửi/nhận webhook có xác thực. |
| 6 | **Đơn giản, chi phí thấp, dễ mở rộng** | Single VPS + Docker Compose + Caddy; chọn Gemini Flash làm model mặc định để tối ưu chi phí. |
| 7 | **Không microservices khi chưa có nhu cầu** | Chỉ bật Redis/BullMQ khi tải webhook thực tế đòi hỏi queue tách rời; không tách nhỏ dịch vụ dư thừa. |
| 8 | **Chỉ lưu dữ liệu API & quyền cho phép** | Tối thiểu hóa dữ liệu, tách bạch dữ liệu ứng dụng (PostgreSQL) và dữ liệu Agent (OpenClaw), hỗ trợ xóa dữ liệu. |

---

## Tài liệu Liên quan
- Tiếp theo: [02-requirements.md](./02-requirements.md) — Yêu cầu chức năng, phi chức năng và phạm vi MVP.
- Kiến trúc hệ thống: [03-system-architecture.md](./03-system-architecture.md).
