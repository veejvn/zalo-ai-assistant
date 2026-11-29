# 12. Rủi ro và Giới hạn Nền tảng (Risks and Limitations)

> **Trạng thái tài liệu:** Tổng hợp trung thực các giới hạn kỹ thuật đã xác minh (`2026-11-28`) và danh sách các điểm chưa xác minh nhằm tránh kỳ vọng sai lệch khi triển khai.

---

## 1. Ma trận Rủi ro Tổng hợp

| Mã | Danh mục | Mô tả rủi ro | Mức độ tác động | Khả năng xảy ra | Biện pháp giảm thiểu |
|---|---|---|---|---|---|
| **R-01** | Zalo Plugin | `@openclaw/zalo` đang ở trạng thái *Experimental*, thiếu tính năng tương tác nâng cao và có thể thay đổi ở bản OpenClaw mới. | Cao | Trung bình | Khóa version Docker image OpenClaw, tách rõ cấu hình, kiểm thử trước khi nâng cấp. |
| **R-02** | Zalo OA Nhóm | Zalo OA không thể tham gia nhóm cá nhân thường; nhóm GMF đòi hỏi OA xác thực + gói trả phí. | Cao | Cao | Tách Zalo Bot dùng cho nhóm cá nhân/team; chỉ dùng GMF khi tổ chức có OA xác thực và ngân sách gói. |
| **R-03** | Dữ liệu nhóm | Bot có thể không nhận được tin nhắn không `@mention` hoặc không lấy được lịch sử cũ → hạn chế Skill Chat Summary. | Trung bình – Cao | Trung bình | Xác minh sandbox ở Phase 1–2; thiết kế Chat Summary hỗ trợ nhận log/đoạn chat người dùng cung cấp trực tiếp. |
| **R-04** | OAuth v4 OA | Refresh Token dùng 1 lần bị mất đồng bộ nếu nhiều worker refresh cùng lúc → ngưng toàn bộ luồng gửi tin OA. | Nghiêm trọng | Trung bình | Dùng giao dịch DB `SELECT ... FOR UPDATE`, lưu trữ token mã hóa trong PostgreSQL và cảnh báo admin sớm. |
| **R-05** | Gemini Chi phí | *Thinking tokens* trên Gemini 4 hoặc xử lý video/PDF lớn liên tục gây đội chi phí nhanh; giá một số model tăng vào 12/2026 & 01/2027. | Cao | Trung bình | Mặc định dùng `gemini-3.8-flash` / `3.5-flash-lite`, đặt `maxOutputTokens`, quota theo user và Cloud Budget Alerts. |
| **R-06** | Bảo mật Agent | Prompt injection gián tiếp từ PDF/URL làm rò rỉ dữ liệu hoặc kích hoạt tool ngoài ý muốn. | Nghiêm trọng | Trung bình | XML wrapping, Tool allowlist tối thiểu, chặn SSRF, Docker non-root `--cap-drop=ALL`, không expose port `18789`. |
| **R-07** | Bảo mật Dữ liệu | Dùng Gemini Free Tier làm dữ liệu prompt có nguy cơ được dùng để huấn luyện sản phẩm của Google. | Cao | Thấp (nếu tuân thủ) | Bắt buộc sử dụng **Paid Tier (Tier 1+)** cho mọi môi trường xử lý dữ liệu thật. |
| **R-08** | Độ trễ Webhook | Zalo OA retry nếu webhook trả lời `> 2 giây`, gây trùng lặp hoặc quá tải. | Cao | Thấp (nếu đúng thiết kế) | Bắt buộc xử lý bất đồng bộ + idempotency `webhook_events` + trả `200 OK` trong `< 1 giây`. |

---

## 2. Phân tích Chi tiết Giới hạn Kỹ thuật & Rủi ro

### 2.1. Giới hạn API của Zalo (`CONFIRMED` từ `developers.zalo.me` & `bot.zaloplatforms.com`)
- **Độ dài văn bản:** Tối đa `2.000` ký tự/tin nhắn gửi ra. Các câu trả lời dài của AI bắt buộc phải tách thành nhiều tin nhắn liên tiếp.
- **Kích thước Media:**
  - Zalo Bot (`@openclaw/zalo`): mặc định `mediaMaxMb: 5` (5 MB); webhook body thường giới hạn khoảng `1 MB`.
  - Zalo OA Upload API: Ảnh (JPG/PNG) tối đa **`1 MB`**; File (PDF/DOC/DOCX/CSV) tối đa **`5 MB`**; file lưu trên server Zalo chỉ **`7 ngày`** và quota mặc định `5.000 request/tháng`.
- **Cửa sổ 48 giờ của Zalo OA CS API:** Chỉ miễn phí tin nhắn tư vấn trong `48 giờ` kể từ tương tác cuối của người dùng; ngoài khung này bị tính phí hoặc bị chặn tùy loại tin/gói OA.
- **OAuth v4 Zalo OA:** Access Token sống `25 giờ`; Refresh Token sống `3 tháng` và **chỉ dùng được 1 lần**.
- **Webhook Timeout & Rate Limit:** Webhook OA yêu cầu phản hồi `200 OK` trong `<= 2 giây`; API bị giới hạn tốc độ theo gói (trả mã `-32` khi vượt).

### 2.2. Giới hạn Truy cập Dữ liệu Nhóm Chat
- **Zalo OA (`NOT SUPPORTED` cho nhóm thường):** OA không thể được mời vào một nhóm chat cá nhân sẵn có của người dùng. Chỉ có nhóm **GMF** (khởi tạo qua `/v3.0/oa/group/creategroupwithoa` với `asset_id` trả phí, OA xác thực và tối thiểu 1 admin OA).
- **Zalo Bot (`CONFIRMED`):** Hoạt động ở chế độ **mention-gated** (chỉ phản hồi khi được `@mention`). Việc Bot có nhận được tin nhắn *không tag* để tích lũy bộ nhớ tóm tắt hay không là điểm `PARTIALLY CONFIRMED` cần test thực tế.
- **Không tự ý dùng tài khoản cá nhân:** Giải pháp `@openclaw/zalouser` (`zca-js`) bị loại trừ hoàn toàn vì không chính thức và có nguy cơ khóa tài khoản vĩnh viễn (`CONFIRMED`).

### 2.3. Giới hạn của OpenClaw & Plugin `@openclaw/zalo`
- **Trạng thái Experimental (`CONFIRMED`):** Plugin `@openclaw/zalo` có thể có sai khác nhỏ với thay đổi mới nhất của Zalo Bot Platform.
- **Các tính năng `NOT SUPPORTED` trên `@openclaw/zalo`:** Không hỗ trợ Reactions, Threads, Polls, Native slash commands và Reply-to / Quote (`fixed off`).
- **Quyền hạn Gateway Token (`CONFIRMED`):** Bất kỳ dịch vụ nào nắm `OPENCLAW_GATEWAY_TOKEN` đều có quyền operator trên OpenClaw → bắt buộc giữ trong mạng nội bộ Docker.

### 2.4. Giới hạn và Rủi ro Google Gemini API
- **Rate Limits theo Project (`CONFIRMED`):** Giới hạn bởi `RPM`, `TPM`, `RPD` (reset 00:00 Pacific Time) và spend cap 10 phút; vượt ngưỡng sẽ gặp lỗi `429 RESOURCE_EXHAUSTED`.
- **Biến động Bảng giá & Thinking Tokens (`CONFIRMED`):** Theo bảng giá kiểm tra ngày `2026-11-28`, giá `gemini-4-argon`/`carbon` tăng gấp đôi từ `01/12/2026` (`$2/$10` → `$4/$20`) và `gemini-3.8-flash` tăng từ `01/01/2027` (`$0.75/$3.75` → `$1.50/$7.50`). Các model suy luận tính cả *thinking tokens* vào giá output.
- **Quyền riêng tư Free Tier:** Không được dùng Free Tier cho Production.

### 2.5. Rủi ro Phụ thuộc Bên thứ ba & Vận hành
- Zalo thay đổi chính sách thu phí OA/GMF hoặc giới hạn Zalo Bot Platform.
- OpenClaw nâng cấp major version làm thay đổi schema `openclaw.json` hoặc đường dẫn API `/v1/*`.
- Google ngừng hỗ trợ (deprecate/reroute) các dòng model cũ (ví dụ dòng `gemini-2.5-*`).

---

## 3. Bảng Tổng hợp Các Chức năng Chưa thể Xác minh & Không Hỗ trợ

> Danh sách này là **đầu vào bắt buộc** cho các **Verification Gates** trong [10-development-roadmap.md](./10-development-roadmap.md).

| ID | Nội dung cần kiểm chứng | Trạng thái | Tác động nếu giả định sai | Cách xác minh trước khi Coding |
|---|---|---|---|---|
| **V-01** | Hỗ trợ thực tế của `@openclaw/zalo@2026.11.10` & Zalo Bot API cho inbound/outbound PDF, DOCX, audio/voice và video. | `NOT SUPPORTED` *(Đã xác minh thực tế 2026-11-29)* | Kiểm tra mã nguồn `@openclaw/zalo` và test gửi PDF thật xác nhận plugin chỉ có 4 event (`message.text.received`, `message.image.received`, `message.sticker.received`, `message.unsupported.received`). Mọi file PDF/DOCX/audio/video gửi tới Zalo Bot rơi vào `unsupported` và không nhận URL tệp. | Trên Zalo Bot chỉ xử lý **Text**, **Link** và **Hình ảnh (`CONFIRMED`)**; hướng dẫn người dùng chụp ảnh trang tài liệu, gửi URL công khai hoặc dán text. Việc nhận tệp trực tiếp chuyển sang kênh **Zalo OA** (Phase 3). |
| **V-02** | Zalo Bot trong nhóm chat có nhận được tin nhắn không `@mention` qua `getUpdates`/Webhook hay bị server Zalo lọc bỏ. | `PARTIALLY CONFIRMED` | Nếu server Zalo lọc bỏ tin không tag, Skill `Chat Summary` trong nhóm sẽ chỉ tóm tắt được các đoạn user chủ động gửi/dán hoặc tag bot. | Test gửi tin nhắn thường (không tag) trong nhóm có Zalo Bot test và kiểm tra raw event. |
| **V-03** | API đọc lịch sử tin nhắn cũ (history backfill) trên Zalo Bot Platform hoặc Zalo OA GMF. | `UNVERIFIED` | Không thể tóm tắt tin nhắn diễn ra trước thời điểm cài đặt bot/webhook. | Kiểm tra đặc tả API đầy đủ trên `bot.zaloplatforms.com/docs` và `developers.zalo.me`. |
| **V-04** | Khả năng truyền multimodal attachment (ảnh/PDF/video) từ NestJS Adapter qua OpenClaw HTTP `/v1/responses` hoặc `/v1/chat/completions` tới provider `google`. | `PARTIALLY CONFIRMED` | Nếu OpenClaw HTTP endpoint chỉ nhận text chuẩn OpenAI hoặc giới hạn định dạng file, NestJS cần chuyển đổi/trích xuất text hoặc gọi đường khác của OpenClaw. | Chạy bài test tích hợp giữa NestJS mock client và container OpenClaw trước khi code Phase 3. |
| **V-05** | Định dạng chính xác chuỗi trong header `X-ZEvent-Signature` của Zalo OA (có tiền tố `mac=` hay chuỗi hex SHA-256 thuần). | `PARTIALLY CONFIRMED` | Mọi webhook Zalo OA bị từ chối `401` nếu parse sai prefix. | Đăng ký Webhook sandbox trên Zalo Developers Portal và log header thực tế từ sự kiện test. |
| **V-06** | Gửi outbound video/audio qua Zalo OA CS API v3 (`/v3.0/oa/message/cs`) và biểu phí/hạn mức tin miễn phí cụ thể của gói OA + GMF tại thời điểm đăng ký. | `PARTIALLY CONFIRMED` | Trả về lỗi API khi gửi video/audio từ OA hoặc ước tính sai chi phí doanh nghiệp. | Kiểm tra tài khoản OA xác thực trên `oa.zalo.me` và thử nghiệm API sandbox. |
| **V-07** | Hạn mức RPM/TPM/RPD cụ thể trên project Google AI Studio ứng với từng model sau khi bật Billing. | `PARTIALLY CONFIRMED` | Gặp `429` sớm hơn dự kiến nếu tải tăng đột ngột. | Kiểm tra trực tiếp trang Rate Limits trong Google AI Studio ở Phase 0 và trước Phase 5. |
| **V-08** | Zalo Bot hỗ trợ Reactions, Threads, Polls, Native commands, Reply-to/Quote qua `@openclaw/zalo`. | `NOT SUPPORTED` | Không có trong plugin `@openclaw/zalo` (`docs.openclaw.ai`). | Không đưa vào thiết kế; sử dụng tin nhắn văn bản chuẩn thay thế. |
| **V-09** | Đưa Zalo OA vào nhóm chat cá nhân bất kỳ của người dùng. | `NOT SUPPORTED` | Bị nền tảng Zalo chặn về mặt kiến trúc (OA chỉ hỗ trợ nhóm GMF). | Dùng Zalo Bot cho nhóm thường; dùng GMF cho nhóm doanh nghiệp OA. |

---

## Tài liệu Liên quan
- Trước đó: [11-testing-strategy.md](./11-testing-strategy.md)
- Tiếp theo: [13-glossary.md](./13-glossary.md)
- Kế hoạch kiểm chứng theo Phase: [10-development-roadmap.md](./10-development-roadmap.md)
