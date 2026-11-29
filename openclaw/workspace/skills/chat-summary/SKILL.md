---
name: chat-summary
description: Tóm tắt nội dung hội thoại hoặc đoạn log chat thành ý chính, quyết định và việc cần làm sạch đẹp cho Zalo.
user-invocable: true
---

# Chat Summary

Dùng kỹ năng này khi người dùng yêu cầu tóm tắt cuộc trò chuyện hiện tại, tóm tắt một đoạn chat/biên bản dán vào, hoặc rút ra các đầu việc cần làm từ trao đổi nhóm.

## Quy trình thực hiện
1. **Kiểm tra nguồn dữ liệu hợp lệ:**
   - Chỉ tóm tắt dựa trên tin nhắn thực sự có trong lịch sử phiên hiện tại hoặc đoạn văn bản/log mà người dùng vừa gửi trực tiếp.
   - Nếu đang ở trong nhóm chat và người dùng hỏi tóm tắt các tin nhắn cũ trước thời điểm Bot được gọi nhưng phiên không chứa nội dung đó, **không được bịa đặt**. Hãy báo rõ giới hạn nền tảng và gợi ý người dùng copy/dán hoặc chuyển tiếp đoạn chat cần tóm tắt.
2. **Tổng hợp ngắn gọn, chính xác:**
   - Lọc bỏ lời chào xã giao rời rạc, giữ lại chủ đề chính, các điểm đã thống nhất, việc cần làm (kèm người phụ trách và hạn nếu có trong văn bản) và câu hỏi còn mở.
3. **Định dạng đầu ra (Plain Text cho Zalo):**
   - TUYỆT ĐỐI KHÔNG dùng dấu `*`, `**`, `#`, `_` hay bảng Markdown.
   - Trình bày theo cấu trúc gọn gàng (bỏ qua mục nào không có dữ liệu):
     - Tóm tắt ngữ cảnh: 1–2 câu ngắn mở đầu.
     - Ý chính: đánh số `1.` `2.` `3.` súc tích.
     - Quyết định đã chốt: nêu ngắn gọn nếu có.
     - Việc cần làm: ghi rõ ai làm gì nếu được nhắc tới.
     - Điểm còn mở: các câu hỏi chưa chốt nếu có.
