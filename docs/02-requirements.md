# 02. Yêu cầu Hệ thống (Requirements)

> **Trạng thái tài liệu:** Kiến trúc đề xuất dựa trên năng lực đã xác minh (`2026-11-28`).  
> Mọi yêu cầu đều gắn rõ mức độ khả thi trên nền tảng Zalo (`CONFIRMED` / `PARTIALLY CONFIRMED` / `UNVERIFIED` / `NOT SUPPORTED`).

---

## 1. Functional Requirements (Yêu cầu Chức năng)

| Mã | Tên yêu cầu | Mô tả chi tiết | Kênh áp dụng | Trạng thái nền tảng | Giai đoạn |
|---|---|---|---|---|---|
| **FR-01** | Tiếp nhận tin nhắn Zalo Bot | Nhận tin nhắn DM và nhóm chat từ Zalo Bot Platform qua `@openclaw/zalo` (Long-polling ở local/MVP, Webhook HTTPS ở Production). | Zalo Bot | `CONFIRMED` | Phase 1 (MVP) |
| **FR-02** | Tiếp nhận tin nhắn Zalo OA | Nhận sự kiện webhook từ Zalo OA (`user_send_text`, `user_send_image`, `user_send_file`, `user_send_link`, `user_send_video`, `user_send_audio`, `follow`, `unfollow`, và `user_send_group_*` cho GMF), xác thực `X-ZEvent-Signature` và trả `200 OK` ≤ 2s. | Zalo OA | `CONFIRMED` | Phase 3 |
| **FR-03** | Kích hoạt theo ngữ cảnh & Mention | Trả lời trực tiếp trong chat 1-1; trong nhóm Zalo Bot chỉ phản hồi khi được `@mention` (`mention-gated`). Hỗ trợ cấu hình `dmPolicy` và `groupPolicy`. | Zalo Bot / OA GMF | `CONFIRMED` (Zalo Bot) / `PARTIALLY CONFIRMED` (OA GMF mention) | Phase 1 / Phase 3 |
| **FR-04** | Tóm tắt nội dung hội thoại | Tóm tắt chuỗi tin nhắn trong cuộc trò chuyện hoặc đoạn văn bản/lịch sử chat được cung cấp hoặc đã thu thập hợp lệ trong phiên. | Zalo Bot / OA | `PARTIALLY CONFIRMED` (phụ thuộc tin nhắn Bot thực sự nhận được trong nhóm; `UNVERIFIED` backfill lịch sử cũ) | Phase 2 |
| **FR-05** | Hỏi đáp kiến thức, lập trình & nghiên cứu | Trả lời câu hỏi kỹ thuật, giải thích/debug code, tra cứu thông tin web thời gian thực qua Gemini Search Grounding có trích dẫn nguồn. | Zalo Bot / OA | `CONFIRMED` | Phase 1–2 |
| **FR-06** | Đọc và xử lý tài liệu | Đọc, tóm tắt, trích xuất dữ liệu từ tài liệu người dùng gửi (PDF, DOCX, CSV, TXT/MD) trong giới hạn dung lượng nền tảng (Zalo Bot `mediaMaxMb: 5`; Zalo OA upload max `5 MB`). | Zalo Bot / OA | `CONFIRMED` (OA `user_send_file`) / `PARTIALLY CONFIRMED` (Zalo Bot inbound PDF/DOCX qua `@openclaw/zalo`) | Phase 2–3 |
| **FR-07** | Xử lý hình ảnh, liên kết và video | Hiểu nội dung hình ảnh (`sendPhoto` / `user_send_image`), đọc nội dung trang web từ URL (Gemini URL Context), và phân tích video/audio nếu API kênh cho phép tải về trong giới hạn dung lượng. | Zalo Bot / OA | `CONFIRMED` (Ảnh & Link; OA có `user_send_video`/`user_send_audio`) / `PARTIALLY CONFIRMED` (Video/Audio qua `@openclaw/zalo` & CS outbound video) | Phase 2–3 |
| **FR-08** | Ghi nhớ ngữ cảnh hội thoại | Duy trì lịch sử hội thoại theo từng phiên cô lập (`dmScope`) và lưu/truy xuất trí nhớ dài hạn (`MEMORY.md`, `memory/YYYY-MM-DD.md`, SQLite hybrid search). | Zalo Bot / OA | `CONFIRMED` | Phase 1–2 |
| **FR-09** | Hệ thống Skills mở rộng | Hỗ trợ kiến trúc Skills dạng `SKILL.md` của OpenClaw để nạp các năng lực chuyên biệt (6 Skills khởi đầu). | OpenClaw Core | `CONFIRMED` | Phase 2 |
| **FR-10** | Tự động hóa Workflow (n8n) | Cho phép kích hoạt workflow ngoài qua n8n (ví dụ: lưu báo cáo, gửi thông báo lịch hẹn, đồng bộ dữ liệu) và nhận trigger từ n8n gọi lại OpenClaw `/hooks/*`. | n8n + OpenClaw | `CONFIRMED` | Phase 4 |
| **FR-11** | Chia nhỏ tin nhắn & Định dạng đầu ra | Tự động chia nhỏ câu trả lời dài vượt quá giới hạn **2.000 ký tự** của Zalo và loại bỏ cú pháp Markdown phức tạp gây vỡ hiển thị trên Zalo. | Zalo Bot / OA | `CONFIRMED` (OpenClaw `@openclaw/zalo` hỗ trợ sẵn 2000 chars; NestJS tự implement cho OA) | Phase 1 / Phase 3 |
| **FR-12** | Quản trị truy cập, Quota & Audit | Kiểm soát danh sách người dùng/nhóm được phép dùng bot, giới hạn tần suất (rate limit), theo dõi token usage và xóa dữ liệu theo yêu cầu. | Toàn hệ thống | `CONFIRMED` (OpenClaw policy + Thiết kế đề xuất ở NestJS/PostgreSQL) | Phase 1–5 |

---

## 2. Non-Functional Requirements (Yêu cầu Phi chức năng)

| Mã | Nhóm | Yêu cầu cụ thể | Chỉ tiêu đo lường (Target) |
|---|---|---|---|
| **NFR-01** | Hiệu năng & Độ trễ | Webhook Zalo OA phải xác thực, kiểm tra trùng lặp và phản hồi HTTP `200 OK` trước ngưỡng timeout của Zalo. | `p99 <= 1.000 ms` (giới hạn cứng Zalo OA: `<= 2.000 ms`). |
| **NFR-02** | Thời gian phản hồi AI | Thời gian từ lúc nhận tin nhắn đến lúc trả phản hồi đầu tiên cho các câu hỏi thông thường (dùng Gemini Flash). | Trung bình `2–6 giây` cho text; `5–20 giây` cho tài liệu/tác vụ phức tạp. |
| **NFR-03** | Độ tin cậy & Idempotency | Không xử lý trùng lặp tin nhắn khi Zalo retry webhook; không mất OAuth Refresh Token khi refresh đồng thời. | `0` tin nhắn trùng lặp theo `msg_id`; khóa atomic cho OA token rotation (`100%` an toàn). |
| **NFR-04** | Bảo mật & Cô lập | Không rò rỉ ngữ cảnh DM của người dùng A sang người dùng B hoặc sang nhóm chat; không lộ API keys/Gateway Token. | Cô lập phiên `per-account-channel-peer`; Gateway port `18789` không mở public. |
| **NFR-05** | Kiểm soát chi phí | Ngăn chặn bùng nổ chi phí Gemini API do spam hoặc prompt quá dài; ưu tiên model chi phí thấp làm mặc định. | Đặt `maxOutputTokens`, budget alert trên Google Cloud, rate limit theo user/group. |
| **NFR-06** | Khả năng bảo trì | Tài liệu và cấu trúc dự án rõ ràng để kỹ sư và AI Coding Agent dễ tiếp nhận, kiểm thử và nâng cấp từng Phase. | Tách biệt rõ Adapter, Agent Core, Automation; Docker Compose chuẩn hóa. |
| **NFR-07** | Khả năng quan sát | Ghi log có cấu trúc (masking secrets/PII), healthcheck tự động cho mọi container và cảnh báo khi service gián đoạn. | Endpoint `/healthz`, `/readyz` (OpenClaw) và `/health` (NestJS) phản hồi `< 500 ms`. |

---

## 3. User Stories

- **US-01 (Cá nhân / Zalo Bot):** *Là một người dùng cá nhân,* tôi muốn nhắn tin hỏi đáp kỹ thuật hoặc lập trình trực tiếp với Bot trên Zalo và nhận câu trả lời rõ ràng, có thể chia nhiều đoạn gọn gàng, *để tôi không phải chuyển qua lại nhiều ứng dụng khi làm việc.*
- **US-02 (Thành viên nhóm / Zalo Bot):** *Là thành viên trong nhóm dự án,* tôi muốn `@mention` Bot trong nhóm để nhờ giải đáp nhanh hoặc dịch một đoạn tài liệu, *để cả nhóm cùng nắm thông tin mà Bot không tự ý chen ngang vào các tin nhắn trò chuyện bình thường.*
- **US-03 (Quản lý / Tóm tắt):** *Là một người dùng bận rộn,* tôi muốn yêu cầu Bot tóm tắt nội dung một cuộc trao đổi dài hoặc một đoạn log hội thoại tôi gửi vào, *để nắm bắt nhanh các đầu việc và quyết định chính.*
- **US-04 (Nghiên cứu / Đọc tài liệu):** *Là một kỹ sư/nhân viên văn phòng,* tôi muốn gửi file PDF/DOCX hoặc đường link bài viết cho Bot và đặt câu hỏi, *để AI đọc, trích xuất ý chính và giải thích nhanh cho tôi.*
- **US-05 (Xử lý hình ảnh):** *Là người dùng,* tôi muốn gửi ảnh chụp màn hình lỗi code hoặc ảnh tài liệu cho Bot, *để AI nhận diện nội dung trong ảnh và gợi ý hướng xử lý.*
- **US-06 (Khách hàng / Zalo OA):** *Là khách hàng nhắn tin tới Zalo Official Account,* tôi muốn được AI Assistant hỗ trợ giải đáp thắc mắc chính xác trong khung thời gian phản hồi nhanh, *để nhận hỗ trợ kịp thời 24/7.*
- **US-07 (Vận hành / Tự động hóa):** *Là người quản trị hệ thống,* tôi muốn khi người dùng yêu cầu xuất ghi chú hoặc chạy tác vụ định kỳ, hệ thống gọi sang n8n workflow một cách an toàn, *để kết nối AI với các công cụ lưu trữ/báo cáo hiện có.*
- **US-08 (Quản trị viên / Bảo mật & Chi phí):** *Là quản trị viên,* tôi muốn chỉ các tài khoản/nhóm được phê duyệt (`pairing` / `allowlist`) mới dùng được Bot, và xem được lượng token tiêu thụ, *để tránh lạm dụng và kiểm soát ngân sách.*

---

## 4. Use Cases Chính

### UC-01: Hỏi đáp Kỹ thuật & Tra cứu Web qua Zalo Bot (DM)
- **Actor:** Người dùng đã được ghép nối (`pairing` approved).
- **Tiền điều kiện:** OpenClaw Gateway đang chạy, `@openclaw/zalo` kết nối thành công, Gemini API key hợp lệ.
- **Luồng chính:**
  1. Người dùng gửi câu hỏi qua DM Zalo Bot.
  2. `@openclaw/zalo` nhận tin nhắn, kiểm tra `dmPolicy`, ánh xạ `sessionKey` riêng của người dùng.
  3. OpenClaw Agent nạp ngữ cảnh + Skill `Technical Assistant` hoặc `Web Research`.
  4. Gemini xử lý (có thể dùng Google Search Grounding để lấy thông tin mới kèm nguồn).
  5. OpenClaw trả lời về Zalo Bot, tự động tách tin nhắn nếu dài hơn `2.000` ký tự.
- **Luồng thay thế:** Nếu người dùng chưa được duyệt pairing, hệ thống trả mã pairing và không gọi Gemini LLM.

### UC-02: Tương tác Nhóm Chat qua `@mention` trên Zalo Bot
- **Actor:** Thành viên trong nhóm chat nằm trong `groupAllowFrom`.
- **Luồng chính:**
  1. Thành viên gửi tin nhắn kèm `@TênBot <yêu cầu>` trong nhóm.
  2. `@openclaw/zalo` kiểm tra `groupPolicy` và điều kiện mention-gating.
  3. OpenClaw xử lý yêu cầu trong session riêng của nhóm (tuyệt đối không đọc `MEMORY.md` riêng tư của từng thành viên DM).
  4. Gửi phản hồi lại nhóm.
- **Ngoại lệ:** Tin nhắn không `@mention` bị bỏ qua ở tầng điều phối Agent (hoặc bị nền tảng lọc — cần xác minh ở Verification Gate).

### UC-03: Phân tích Tài liệu / Hình ảnh / Liên kết
- **Actor:** Người dùng được cấp quyền.
- **Luồng chính:**
  1. Người dùng gửi ảnh/file (≤ 5 MB) hoặc URL kèm câu hỏi.
  2. Kênh tiếp nhận tải media tạm thời (kiểm tra kích thước và định dạng hợp lệ) hoặc truyền URL cho Skill `Web Research` / `Document Assistant` / `Media Assistant`.
  3. OpenClaw chuyển dữ liệu sang Gemini API (inline hoặc Files API cho file phù hợp).
  4. Trả kết quả phân tích cho người dùng và dọn dẹp file tạm sau khi xử lý.
- **Ngoại lệ:** File vượt giới hạn `mediaMaxMb` (5 MB) hoặc định dạng không hỗ trợ → thông báo rõ giới hạn cho người dùng, không đẩy lên LLM.

### UC-04: Tóm tắt Hội thoại (`Chat Summary`)
- **Actor:** Người dùng cá nhân hoặc thành viên nhóm.
- **Kịch bản A (Chắc chắn khả thi - `CONFIRMED`):** Người dùng chuyển tiếp/dán đoạn hội thoại hoặc chuỗi tin nhắn trong chính phiên chat trực tiếp với Bot và yêu cầu tóm tắt theo định dạng (Ý chính, Quyết định, Action Items).
- **Kịch bản B (Phụ thuộc xác minh - `PARTIALLY CONFIRMED`):** Tóm tắt các tin nhắn trong nhóm chat. Chỉ khả thi cho các tin nhắn mà Bot thực sự nhận được kể từ thời điểm tham gia và nếu Zalo Bot API gửi tin nhắn không mention về webhook/polling; **không hỗ trợ** đọc lùi lịch sử trước khi Bot vào nhóm (`UNVERIFIED`).

### UC-05: Chăm sóc & Trả lời Người dùng qua Zalo OA (Phase 3)
- **Actor:** Người dùng Zalo nhắn tin cho Official Account.
- **Luồng chính:**
  1. Zalo OA bắn `POST` webhook tới Caddy → NestJS OA Adapter.
  2. NestJS xác thực `X-ZEvent-Signature` trên `rawBody`, kiểm tra `msg_id` chưa tồn tại trong bảng `webhook_events`, lưu trạng thái tiếp nhận và trả ngay `HTTP 200 OK` trong `< 2 giây`.
  3. Worker nội bộ của NestJS chuẩn hóa sự kiện, tra cứu `agent_sessions`, gọi OpenClaw HTTP API (`/v1/responses` hoặc `/v1/chat/completions`) kèm header `x-openclaw-session-key`.
  4. Nhận câu trả lời từ OpenClaw, NestJS kiểm tra OA Access Token (tự refresh có khóa atomic nếu sắp hết hạn 25h) và gọi `POST https://openapi.zalo.me/v3.0/oa/message/cs` (trong cửa sổ 48h).

### UC-06: Kích hoạt Workflow Tự động hóa qua n8n (Phase 4)
- **Actor:** Người dùng hoặc Lịch trình định kỳ (Cron trên n8n).
- **Luồng chính:**
  - *Chiều chủ động (n8n → OpenClaw):* n8n chạy theo lịch, gọi `POST /hooks/agent` (với `OPENCLAW_HOOKS_TOKEN`) nhờ AI tổng hợp báo cáo và gửi kết quả qua kênh Zalo được phép.
  - *Chiều phản hồi (OpenClaw → n8n):* Trong lúc xử lý yêu cầu người dùng (có xác nhận), Agent gọi Tool HTTP trỏ tới Webhook n8n (Header Auth) để ghi dữ liệu vào hệ thống ngoài.

---

## 5. Acceptance Criteria Tổng thể (Tiêu chí Chấp nhận)

1. **Đúng phạm vi nền tảng:** Không có tính năng nào trong MVP phụ thuộc vào API `UNVERIFIED` hoặc `NOT SUPPORTED`.
2. **Bảo mật Webhook & Token:**
   - Mọi request webhook giả mạo chữ ký (Zalo OA) hoặc sai secret token (Zalo Bot / OpenClaw Hooks) bị từ chối với HTTP `401`/`403`.
   - Webhook trùng `msg_id` không tạo phản hồi lặp lại cho người dùng.
3. **Cách ly ngữ cảnh:** Kiểm thử chéo hai tài khoản Zalo khác nhau và giữa DM với Group chứng minh không có rò rỉ lịch sử hay bộ nhớ cá nhân.
4. **Tính bền vững đầu ra:** Phản hồi dài > 2.000 ký tự trên Zalo được tách mạch lạc, không bị cắt cụt lỗi API.

---

## 6. Phân loại MVP và Future Features

| Hạng mục | MVP (Phase 1–2) | Phase 3–4 (OA & Automation) | Future Features (Phase 6+) |
|---|---|---|---|
| **Kênh Zalo Bot (`@openclaw/zalo`)** | Có (DM + Nhóm mention-gated) | Duy trì & tối ưu Webhook | Multi-bot routing nâng cao |
| **Kênh Zalo OA (NestJS Adapter)** | Không | Có (1-1 CS API + GMF nếu OA đủ gói) | ZNS / Template nâng cao |
| **LLM & Multimodal** | Gemini Flash + Grounding + Ảnh/Tài liệu cơ bản | Model Tiering (Flash + Gemini 4) + Files API | Context Caching chuyên sâu / Live API |
| **Skills** | 6 Skills ban đầu (Chat Summary, Tech, Research, Doc, Media, Translation) | Bổ sung Skill tích hợp n8n | Skills theo nghiệp vụ đặc thù doanh nghiệp |
| **Tự động hóa (n8n)** | Không | Có (Webhook 2 chiều có xác thực) | Nhiều workflow đa hệ thống (CRM, Jira, Drive) |
| **Hạ tầng Queue (Redis/BullMQ)** | Không | Tùy chọn kích hoạt khi cần | Bật Queue Mode cho NestJS & n8n khi tải cao |
| **Web Admin Dashboard** | Không (dùng CLI/Logs OpenClaw) | API health & audit log cơ bản | Giao diện quản trị trực quan (nếu cần) |

---

## Tài liệu Liên quan
- Trước đó: [01-project-overview.md](./01-project-overview.md)
- Tiếp theo: [03-system-architecture.md](./03-system-architecture.md)
