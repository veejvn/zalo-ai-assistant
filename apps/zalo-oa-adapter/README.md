# NestJS Zalo OA Adapter (Phase 3)

Thư mục này dành cho ứng dụng **NestJS (TypeScript)** triển khai ở **Phase 3**, đóng vai trò Adapter cho **Zalo Official Account (OA)**.

## Trách nhiệm cốt lõi
1. Tiếp nhận Webhook Zalo OA (`POST /webhooks/zalo-oa`) với `rawBody: true`, xác thực `X-ZEvent-Signature` (`timingSafeEqual`), kiểm tra idempotency trên PostgreSQL (`webhook_events`) và phản hồi `HTTP 200 OK <= 2 giây`.
2. Quản lý vòng đời OAuth v4 (Access Token 25 giờ, Refresh Token 3 tháng dùng 1 lần) với khóa atomic PostgreSQL (`SELECT ... FOR UPDATE`) và mã hóa AES-256-GCM.
3. Chuẩn hóa tin nhắn, kiểm soát cửa sổ CS 48 giờ, xử lý media & chia đoạn `<= 2.000` ký tự, gọi nội bộ OpenClaw (`POST /v1/responses` hoặc `/v1/chat/completions`).

## Verification Gate trước khi viết code Phase 3
- Xác nhận định dạng header `X-ZEvent-Signature` thực tế trên sandbox Zalo Developers.
- Xác nhận khả năng truyền multimodal attachment qua OpenClaw HTTP API tới provider `google`.
- Xác nhận khả năng gửi outbound media qua Zalo OA CS API v3 và gói/hạn mức OA + GMF thực tế.

> Tham khảo chi tiết: [../../docs/design/05-integration-design.md](../../docs/design/05-integration-design.md), [../../docs/design/07-data-design.md](../../docs/design/07-data-design.md)
