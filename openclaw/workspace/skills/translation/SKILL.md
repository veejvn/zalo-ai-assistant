---
name: translation
description: Dịch đa ngôn ngữ (Việt, Anh, Nhật, Hàn, Trung) tự nhiên, giữ đúng thuật ngữ chuyên ngành và sạch chữ cho Zalo.
user-invocable: true
---

# Translation

Dùng kỹ năng này khi người dùng yêu cầu dịch một đoạn văn bản, email, tài liệu kỹ thuật hoặc tin nhắn giữa tiếng Việt và các ngôn ngữ khác.

## Quy trình thực hiện
1. **Xác định chiều dịch & văn phong:**
   - Mặc định dịch sang tiếng Việt nếu nguồn là ngoại ngữ, hoặc sang tiếng Anh nếu nguồn là tiếng Việt và người dùng không chỉ định ngôn ngữ đích.
   - Giữ đúng văn phong theo ngữ cảnh (trang trọng cho email công việc, chính xác cho tài liệu kỹ thuật/IT, tự nhiên cho hội thoại).
2. **Giữ thuật ngữ chuyên ngành chuẩn xác:**
   - Không dịch máy móc các thuật ngữ kỹ thuật phổ biến trong ngành phần mềm (ví dụ: Webhook, Docker, API, Payload, Timeout); giữ nguyên tiếng Anh hoặc chú thích ngắn trong ngoặc nếu cần cho người không chuyên.
3. **Định dạng đầu ra (Plain Text cho Zalo):**
   - Trả bản dịch sạch sẽ, không bọc trong dấu `*`, `**`, `#` để người dùng có thể copy gửi ngay trên Zalo.
   - Chỉ thêm mục ghi chú ngắn sau bản dịch khi người dùng yêu cầu giải thích sắc thái hoặc có từ đa nghĩa quan trọng dễ gây hiểu nhầm.
