# ADR-003: Chiến lược Tích hợp Hai kênh Zalo Bot và Zalo OA

- **Status:** `Accepted (Zalo Bot Active; Zalo OA Deferred as Optional Enterprise Module)` *(Cập nhật `2026-11-29`)*
- **Tham chiếu xác minh:** `https://docs.openclaw.ai/`, `https://bot.zaloplatforms.com/`, `https://developers.zalo.me/`, `https://oa.zalo.me/`, `https://docs.nestjs.com/`

> **Lưu ý về Trạng thái (`2026-11-29`):**
> - **Zalo Bot (`@openclaw/zalo@2026.11.10`)**: Đã kiểm chứng thực tế và chọn làm kênh giao tiếp chính. Chỉ hỗ trợ `text`, `image` (`<= 5 MB`), `sticker`; `PDF`/`DOCX`/`audio`/`video` trả `message.unsupported.received` (`NOT SUPPORTED` trực tiếp qua Zalo Bot).
> - **Zalo OA (`NestJS Adapter`)**: **Tạm hoãn (`Deferred / Optional`)** vì dự án cá nhân không sở hữu Zalo Official Account doanh nghiệp. Nhu cầu xử lý tài liệu PDF/DOCX và tác vụ tự động theo lịch sẽ được bù đắp qua **Phase 3 (n8n Automation + OpenClaw `/hooks/agent`)**.
> - Loại trừ `@openclaw/zalouser`: `Accepted` (không tự động hóa tài khoản Zalo cá nhân).

---

## 1. Context
Hệ thống cần hỗ trợ cả **Zalo Bot** (dùng cho cá nhân, nhóm kỹ thuật nội bộ, ra mắt nhanh MVP) và **Zalo Official Account — OA** (kênh chính thức dành cho khách hàng/tổ chức). Qua nghiên cứu tài liệu chính thức, hai nền tảng này có cơ chế API, xác thực, giới hạn nhóm và ràng buộc vận hành khác nhau hoàn toàn:
- Zalo Bot hoạt động tương tự Bot API (token `numeric_id:secret`, `getUpdates` long-polling hoặc `setWebhook`, hỗ trợ nhóm mention-gated) và đã có plugin `@openclaw/zalo` trong OpenClaw.
- Zalo OA sử dụng OAuth v4 (Access Token `25 giờ`, Refresh Token `3 tháng` **dùng 1 lần**), Webhook ký SHA-256 `X-ZEvent-Signature` đòi hỏi phản hồi `200 OK <= 2 giây`, cửa sổ CS `48 giờ`, giới hạn upload riêng (`1 MB` ảnh / `5 MB` file), và nhóm chat chỉ tồn tại qua **GMF** (yêu cầu OA xác thực + gói trả phí).

## 2. Decision
1. **Tách biệt hai kênh tích hợp theo đúng bản chất nền tảng:**
   - **Kênh Zalo Bot (Phase 1–2 MVP):** Dùng trực tiếp plugin chính thức **`@openclaw/zalo`** của OpenClaw. Dùng Long-polling ở Local/MVP và chuyển sang HTTPS Webhook ở Production.
   - **Kênh Zalo OA (Phase 3):** Xây dựng **`NestJS Zalo OA Adapter`** độc lập đóng vai trò gateway nghiệp vụ cho OA (OAuth v4 atomic rotation với PostgreSQL lock, `rawBody` signature verify, idempotency `msg_id`, queue/async worker, kiểm tra cửa sổ 48h, chuẩn hóa tin nhắn) rồi gọi nội bộ sang OpenClaw `/v1/responses` (hoặc `/v1/chat/completions`).
2. **Loại trừ hoàn toàn `@openclaw/zalouser` (`zca-js`):** Không tự động hóa tài khoản Zalo cá nhân dưới mọi hình thức để đảm bảo tuân thủ chính sách nền tảng và tránh rủi ro khóa tài khoản (`CONFIRMED`).
3. **Không đánh đồng nhóm Zalo Bot với nhóm Zalo OA:** Tài liệu thiết kế ghi nhận rõ Zalo OA không vào được nhóm chat cá nhân bất kỳ (`NOT SUPPORTED`), chỉ hỗ trợ nhóm GMF do OA khởi tạo.

## 3. Alternatives Considered
| Phương án thay thế | Lý do không chọn |
|---|---|
| **Viết kênh Zalo OA thành một plugin trực tiếp bên trong mã nguồn OpenClaw** | Trộn lẫn nghiệp vụ nặng trạng thái của Zalo OA (OAuth v4 single-use refresh token, bảng PostgreSQL khóa atomic, theo dõi 48h CS, quota GMF) vào core OpenClaw làm khó bảo trì và dễ xung đột khi nâng cấp OpenClaw; trái Nguyên tắc #4. |
| **Chỉ dùng Zalo OA, bỏ qua Zalo Bot** | Không thể tương tác trong nhóm chat thông thường (chỉ có GMF trả phí + OA xác thực), làm chậm quá trình ra MVP thử nghiệm nhanh. |
| **Dùng `@openclaw/zalouser` (tài khoản cá nhân)** | Tích hợp không chính thức, vi phạm điều khoản sử dụng, rủi ro mất/khóa tài khoản. |

## 4. Consequences
### Tích cực
- Ra mắt được **Zalo Bot MVP ở Phase 1–2** cực nhanh mà chưa cần viết code NestJS hay cấu hình PostgreSQL.
- Toàn bộ logic nhạy cảm của Zalo OA (OAuth v4 single-use token, rawBody verification, 2s SLA) được kiểm soát chặt chẽ bằng TypeScript + PostgreSQL ACID trong NestJS.

### Tiêu cực & Điều kiện cần xác minh trước khi chốt hoàn toàn
- Có hai điểm tiếp nhận tin nhắn khác nhau để vận hành khi bước sang Phase 3.
- **Điều kiện mở khóa (Verification Gates):**
  - Trước Phase 1–2: Test `@openclaw/zalo` với PDF/audio/video và tin nhắn không `@mention` trong nhóm.
  - Trước Phase 3: Test header `X-ZEvent-Signature` thực tế, test CS API v3 media outbound và test truyền multimodal từ NestJS qua OpenClaw HTTP `/v1/responses`.
