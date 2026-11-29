# 13. Thuật ngữ (Glossary)

> Bảng giải thích các thuật ngữ kỹ thuật cốt lõi được sử dụng xuyên suốt bộ tài liệu **Zalo AI Assistant**.

---

| Thuật ngữ | Giải thích | Ngữ cảnh áp dụng trong dự án |
|---|---|---|
| **Agent Runtime** | Môi trường thực thi chịu trách nhiệm nhận yêu cầu, quản lý ngữ cảnh/trạng thái, điều phối lời gọi LLM, thực thi Tools/Skills và duy trì bộ nhớ. | **OpenClaw** là Agent Runtime trung tâm của dự án; không tự viết lại runtime mới. |
| **Adapter** | Thành phần trung gian chuyển đổi giao thức, định dạng dữ liệu và cơ chế xác thực giữa một hệ thống bên ngoài với hệ thống lõi nội bộ. | **NestJS Zalo OA Adapter** chuyển đổi Webhook/OAuth v4/CS API của Zalo OA sang chuẩn HTTP nội bộ của OpenClaw. |
| **Context Window** | Tổng lượng token tối đa (gồm prompt hệ thống, lịch sử chat, tài liệu đính kèm và kết quả trả về) mà mô hình LLM có thể xử lý trong một lượt gọi. | Gemini hỗ trợ tới **1 triệu tokens**, nhưng hệ thống chỉ nạp vừa đủ để tối ưu tốc độ và chi phí. |
| **Circuit Breaker** | Cơ chế ngắt mạch tự động tạm dừng gọi một dịch vụ bên ngoài khi dịch vụ đó liên tục lỗi hoặc vượt ngưỡng chi phí, nhằm bảo vệ toàn hệ thống. | Ngắt gọi model đắt tiền hoặc tạm dừng xử lý khi chạm trần Token Budget hoặc Gemini lỗi liên tiếp. |
| **Dead-Letter Queue (DLQ)** | Hàng đợi hoặc bảng lưu riêng các thông điệp/tác vụ đã thử lại (retry) tối đa số lần cho phép nhưng vẫn thất bại để kỹ sư kiểm tra sau. | Lưu các sự kiện Webhook Zalo OA bị lỗi sau `3` lần retry vào trạng thái `failed` trong `webhook_events` / DLQ. |
| **DM Policy & `dmScope`** | Chính sách kiểm soát ai được nhắn tin trực tiếp với Bot (`pairing`, `allowlist`, `open`) và phạm vi cô lập lịch sử phiên (`per-account-channel-peer`). | Bảo vệ Zalo Bot khỏi người lạ tốn token và ngăn rò rỉ ngữ cảnh giữa các người dùng. |
| **GMF (Group Management Function)** | Tính năng nhóm chat chính thức thuộc quyền sở hữu và quản lý của Zalo Official Account đã xác thực và có gói dịch vụ trả phí. | Kênh duy nhất để Zalo OA tương tác trong nhóm (`gmf10`, `gmf50`, `gmf100`, `gmf1000`). |
| **Grounding (Google Search Grounding)** | Kỹ thuật gắn kết câu trả lời của LLM với dữ liệu tìm kiếm thời gian thực từ Google Search để giảm bịa đặt (hallucination) và kèm trích dẫn nguồn. | Năng lực cốt lõi cho Skill **Web Research** trên Gemini API. |
| **Hybrid Search (BM25 + Vector)** | Phương pháp tìm kiếm kết hợp đối khớp từ khóa chính xác (BM25) và tìm kiếm theo ngữ nghĩa (Vector Embedding). | OpenClaw dùng SQLite per-agent chạy Hybrid Search trên các tệp `MEMORY.md` và `memory/*.md`. |
| **Idempotency** | Tính chất đảm bảo một thao tác dù được thực hiện lặp lại nhiều lần với cùng đầu vào (ví dụ khi mạng retry) cũng chỉ tạo ra đúng một kết quả duy nhất, không xử lý trùng. | Chống trả lời lặp tin nhắn Zalo OA khi Zalo retry webhook dựa trên khóa duy nhất `msg_id` ở bảng `webhook_events`. |
| **Long-polling** | Cơ chế client chủ động mở kết nối giữ liên tục tới server (`getUpdates`) để kéo tin nhắn mới về mà không cần server công khai URL Webhook. | Chế độ mặc định của `@openclaw/zalo` cho Local Dev trên Windows WSL2 và MVP. |
| **Memory** | Cơ chế lưu giữ tri thức bền vững qua nhiều phiên hội thoại khác nhau (khác với lịch sử ngắn hạn của một phiên chat). | Hệ thống file-first của OpenClaw: `USER.md`, `MEMORY.md`, `memory/YYYY-MM-DD.md`. |
| **Mention-gating** | Cơ chế giới hạn Bot trong nhóm chat chỉ kích hoạt và phản hồi khi có người dùng nhắc tên (`@mention`) Bot trong tin nhắn. | Bắt buộc bật cho Zalo Bot trong nhóm để tránh spam và tiết kiệm chi phí LLM. |
| **Message Normalization** | Quá trình chuyển đổi payload tin nhắn thô khác nhau giữa các nền tảng/loại sự kiện về một cấu trúc dữ liệu chuẩn thống nhất bên trong hệ thống. | NestJS Adapter chuẩn hóa `user_send_text`, `user_send_image`, `user_send_group_*` thành `NormalizedInboundMessage`. |
| **OAuth Token Rotation** | Quy trình tự động đổi Refresh Token để lấy Access Token mới và cặp Refresh Token mới thay thế token cũ sắp hết hạn. | Zalo OA Access Token sống `25 giờ`; Refresh Token sống `3 tháng` và **chỉ dùng 1 lần** nên cần khóa atomic DB. |
| **Prompt Injection** | Kỹ thuật tấn công chèn chỉ thị độc hại vào tin nhắn, tệp PDF hoặc trang web nhằm đánh lừa AI Agent bỏ qua quy tắc hệ thống, lộ bí mật hoặc gọi công cụ trái phép. | Phòng thủ bằng XML wrapping của OpenClaw, chặn SSRF, Tool Allowlist và Docker Sandbox. |
| **RAG (Retrieval-Augmented Generation)** | Kỹ thuật truy xuất các đoạn tài liệu/tri thức liên quan trước khi đưa vào prompt cho LLM sinh câu trả lời chính xác hơn. | Thực hiện gọn nhẹ thông qua `memory_search` trên SQLite của OpenClaw hoặc đính kèm tài liệu vào Gemini. |
| **Reverse Proxy** | Máy chủ đứng ở tầng biên nhận yêu cầu từ Internet (HTTPS), giải mã TLS, kiểm tra định tuyến và chuyển tiếp an toàn tới các dịch vụ nội bộ phía sau. | **Caddy v2** đảm nhiệm Automatic HTTPS và phân luồng webhook tới NestJS / OpenClaw / n8n. |
| **Session** | Một phiên hội thoại độc lập lưu giữ chuỗi trao đổi gần nhất giữa một người dùng (hoặc một nhóm) với Agent để duy trì ngữ cảnh liên tục. | Được quản lý bằng `dmScope` (Zalo Bot) và header `x-openclaw-session-key` (Zalo OA). |
| **Skill** | Bộ hướng dẫn chuyên biệt (dạng `SKILL.md` trong OpenClaw) dạy cho Agent *cách thức* và *quy trình* giải quyết một nhóm nhiệm vụ cụ thể. | 6 Skills ban đầu: Chat Summary, Technical Assistant, Web Research, Document Assistant, Media Assistant, Translation. |
| **Thinking Tokens** | Các token suy luận nội bộ mà các mô hình lý luận (như Gemini 4 / Flash thế hệ mới) tạo ra trước khi xuất câu trả lời cuối; được tính vào chi phí output tokens. | Cần đặt `maxOutputTokens` và chọn model Flash cho tác vụ đơn giản để kiểm soát chi phí. |
| **Tool** | Hàm hoặc hành động cụ thể có kiểu dữ liệu rõ ràng mà Agent có thể gọi để tương tác với thế giới bên ngoài (tìm kiếm, đọc file, gọi webhook n8n). | Được kiểm soát chặt qua Tool Policy và Sandbox Gate (`tools.sandbox.tools`) của OpenClaw. |
| **Webhook** | Cơ chế giao tiếp bất đồng bộ theo sự kiện: nền tảng bên ngoài (Zalo) chủ động gửi HTTP `POST` tới URL máy chủ của bạn ngay khi có tin nhắn mới. | Bắt buộc dùng cho Zalo OA (cần trả `200 OK <= 2s`) và tùy chọn cho Zalo Bot ở Production. |

---

## Tài liệu Liên quan
- Trước đó: [12-risks-and-limitations.md](./12-risks-and-limitations.md)
- Tổng mục lục: [README.md](../README.md)
