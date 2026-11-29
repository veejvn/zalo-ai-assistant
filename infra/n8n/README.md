# n8n Workflow Automation (Phase 3)

Thư mục này chứa hướng dẫn cấu hình và các file JSON workflow mẫu sạch (không chứa credentials/token/Zalo ID thật) để tích hợp hai chiều giữa **n8n**, **PostgreSQL**, **OpenClaw Gateway** và **Zalo Bot**.

---

## 1. Kiến trúc Kết nối Hai Chiều

1. **Chiều `n8n -> OpenClaw -> Zalo DM` (Chủ động / Lịch trình / Xử lý PDF):**
   - n8n gọi nội bộ qua mạng Docker `internal_net`: `POST http://openclaw-gateway:18789/hooks/agent`.
   - Xác thực bằng header `Authorization: Bearer <OPENCLAW_HOOKS_TOKEN>` (tuyệt đối không dùng chung `OPENCLAW_GATEWAY_TOKEN` và không truyền token qua query string).
   - Payload mẫu giao tin trực tiếp về Zalo DM của bạn:
     ```json
     {
       "message": "Nội dung yêu cầu OpenClaw xử lý",
       "name": "n8n-workflow",
       "agentId": "main",
       "deliver": true,
       "channel": "zalo",
       "to": "<YOUR_ZALO_USER_ID>",
       "accountId": "default"
     }
     ```
2. **Chiều `OpenClaw -> n8n` (Agent chủ động gọi tool tự động hóa qua MCP):**
   - Dùng **MCP Server Trigger** của n8n (`03-openclaw-mcp-tools.json`, bật Bearer Auth) kết hợp với **OpenClaw Native MCP Client** (`mcp.servers`), giúp OpenClaw gọi các workflow n8n an toàn mà **không** cần mở quyền shell (`group:runtime`).

---

## 2. Khởi chạy & Thiết lập Ban đầu (Windows PowerShell)

1. Khởi chạy cả `openclaw-gateway`, `postgres` và `n8n`:
   ```powershell
   .\scripts\openclaw.ps1 automation-up
   .\scripts\openclaw.ps1 automation-status
   ```
2. Kiểm tra bảo mật endpoint `/hooks/agent` của OpenClaw:
   ```powershell
   .\scripts\openclaw.ps1 test-hooks
   ```
3. Mở trình duyệt tại `http://localhost:5678` và tạo tài khoản Owner nội bộ đầu tiên trên n8n.

---

## 3. Tạo Credentials trong n8n (Không hardcode vào JSON)

Trước khi kích hoạt workflow, vào **n8n → Credentials → Add Credential** và tạo 3 credential tương ứng từ giá trị trong file `.env` cục bộ của bạn:

1. **`OpenClaw Hooks Bearer`** (Loại: _Header Auth_):
   - **Name:** `Authorization`
   - **Value:** `Bearer <giá trị OPENCLAW_HOOKS_TOKEN trong .env>`
2. **`n8n Inbound Webhook Secret`** (Loại: _Header Auth_ — dùng cho workflow `02`):
   - **Name:** `X-N8N-Webhook-Secret`
   - **Value:** `<giá trị N8N_WEBHOOK_SECRET trong .env>`
3. **`n8n MCP Bearer Token`** (Loại: _Bearer Auth_ — dùng cho workflow `03`):
   - **Token:** `<giá trị N8N_WEBHOOK_SECRET trong .env>` _(hoặc tạo riêng token mới cho MCP)_

---

## 4. Danh sách Workflow Mẫu (`infra/n8n/workflows/`)

| File                                                                           | Mục đích                                                                                                                                       | Lưu ý sau khi Import                                                                                                                                                                                                                |
| ------------------------------------------------------------------------------ | ---------------------------------------------------------------------------------------------------------------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| [01-daily-briefing-to-zalo.json](./workflows/01-daily-briefing-to-zalo.json)   | Nhắc việc / Bản tin sáng `08:00` hằng ngày gửi về Zalo DM                                                                                      | Thay `<YOUR_ZALO_USER_ID>` bằng Zalo User ID của bạn (xem trong `ZALO_GROUP_ALLOW_FROM` của `.env`), gắn credential `OpenClaw Hooks Bearer`, bấm _Execute Workflow_ để test.                                                        |
| [02-document-ingest-to-zalo.json](./workflows/02-document-ingest-to-zalo.json) | Tạo trang web **n8n Form** (`http://localhost:5678/form/zalo-doc-summary`) cho phép upload PDF + ghi chú yêu cầu, trích xuất text, bọc `<untrusted_document>` và nhờ OpenClaw tóm tắt gửi về Zalo DM | Giải quyết giới hạn `@openclaw/zalo` không nhận PDF trực tiếp. Thay `<YOUR_ZALO_USER_ID>` trong node Code, gắn credential `OpenClaw Hooks Bearer`, bật **Active/Publish** rồi mở Form URL trên trình duyệt *(khi public lên VPS ở Phase 4 nhớ bật Basic Auth cho Form)*. |
| [03-openclaw-mcp-tools.json](./workflows/03-openclaw-mcp-tools.json)           | Cổng **MCP Server Trigger** mẫu cho phép OpenClaw gọi sang n8n                                                                                 | Gắn credential `n8n MCP Bearer Token`, **Publish** workflow, lấy Production URL nội bộ (thay `http://localhost:5678` thành `http://n8n:5678`) rồi khai báo vào OpenClaw theo Mục 5.                                                 |

---

## 5. Kết nối Chiều Ngược `OpenClaw -> n8n` qua MCP (Tùy chọn sau khi Publish Workflow 03)

Sau khi bạn **Publish** workflow `03-openclaw-mcp-tools.json` trên n8n UI (Production URL nội bộ giữa các container là `http://n8n:5678/mcp/zalo-assistant-tools`, không dùng `localhost`), chạy lệnh 1 dòng dưới đây trên Windows PowerShell (lệnh tự truyền JSON an toàn qua pipe không bị lỗi dấu ngoặc của PowerShell 5.1 và không hardcode token):

```powershell
.\scripts\openclaw.ps1 mcp-connect-n8n
```

Nếu bạn đổi `path` của node _MCP Server Trigger_ trên n8n sang tên khác, truyền thêm tham số `-McpUrl`:

```powershell
.\scripts\openclaw.ps1 mcp-connect-n8n -McpUrl "http://n8n:5678/mcp/<path-cua-ban>"
```

> Lưu ý: [../docker-compose.yml](../docker-compose.yml) đã truyền sẵn biến `N8N_WEBHOOK_SECRET` vào container `openclaw-gateway` nên OpenClaw tự động giải mã `${N8N_WEBHOOK_SECRET}` khi gọi sang n8n.

---

## 6. Sao lưu Toàn bộ Dữ liệu (OpenClaw + PostgreSQL + n8n)

```powershell
.\scripts\openclaw.ps1 backup-all
```

Các file sao lưu được tạo trong `infra/backups/` (đã được `.gitignore` chặn commit). Nhớ giữ bản sao của `N8N_ENCRYPTION_KEY` trong `.env` ở nơi an toàn, nếu mất key này sẽ không giải mã được credentials đã lưu trong PostgreSQL khi restore.
