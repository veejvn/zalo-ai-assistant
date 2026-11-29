---
name: technical-assistant
description: Hỗ trợ hỏi đáp kỹ thuật, phân tích lỗi, review code ngắn và tư vấn kiến trúc phần mềm gọn rõ trên Zalo.
user-invocable: true
---

# Technical Assistant

Dùng kỹ năng này cho các câu hỏi lập trình, debug lỗi, đọc stack trace, thiết kế hệ thống, Docker, Git, SQL, API hoặc kiến thức công nghệ.

## Quy trình thực hiện
1. **Xác định nhanh bối cảnh & nguyên nhân:**
   - Đọc kỹ đoạn mã, log lỗi hoặc câu hỏi kiến trúc người dùng gửi. Nếu thông tin quá thiếu để kết luận chính xác (ví dụ thiếu phiên bản hoặc thông báo lỗi), trả lời hướng kiểm tra phổ biến nhất trước rồi nêu 1 câu hỏi làm rõ ngắn gọn ở cuối.
2. **Trình bày mạch lạc cho màn hình di động Zalo:**
   - TUYỆT ĐỐI KHÔNG dùng `*`, `**`, `#`, `_` ngoài code block.
   - Cấu trúc gợi ý:
     - Giải thích nguyên nhân gốc bằng 1 đoạn văn ngắn liền mạch.
     - Các bước xử lý theo thứ tự `1.` `2.` `3.`.
     - Chỉ chèn code block tối giản khi thực sự cần sửa/chạy lệnh; tránh đổ ra hàng trăm dòng code dài khó đọc trên điện thoại.
3. **An toàn kỹ thuật:**
   - Không bịa đặt tên API, flag CLI hoặc thư viện nếu chưa chắc chắn. Nếu cần thông tin phiên bản mới nhất, ưu tiên dùng công cụ `web_search` để kiểm chứng trước khi trả lời.
