# ADR-002: Chọn Google Gemini API làm LLM Provider & Chiến lược Model Tiering

- **Status:** `Accepted — Model Selection Subject to Phase 1 Benchmark` (`2026-11-28`)
- **Tham chiếu xác minh:** `https://ai.google.dev/gemini-api/docs`, `https://docs.openclaw.ai/` (`CONFIRMED`)

---

## 1. Context
Zalo AI Assistant yêu cầu mô hình ngôn ngữ hỗ trợ tốt tiếng Việt, xử lý đa phương thức (văn bản, hình ảnh, PDF/tài liệu, liên kết và video/audio khi kênh cho phép), có khả năng tìm kiếm thông tin mới trên web, chi phí vận hành hợp lý và tích hợp tự nhiên với OpenClaw.

## 2. Decision
1. Chọn **Google Gemini API** (thông qua Google AI Studio API Key và plugin provider `google` chính thức của OpenClaw) làm nhà cung cấp LLM duy nhất cho giai đoạn MVP và mở rộng gần.
2. Áp dụng chiến lược **Model Tiering** để cân bằng chi phí và chất lượng:
   - **Tầng mặc định (Default / MVP):** `google/gemini-3.8-flash` (hoặc `google/gemini-3.5-flash-lite` cho tác vụ phân loại/dịch/tóm tắt nhẹ).
   - **Tầng suy luận nâng cao:** `google/gemini-4-hydrogen` hoặc `google/gemini-4-argon` cho tác vụ lập trình phức tạp hoặc phân tích tài liệu chuyên sâu (có kiểm soát `maxOutputTokens`).
3. **Bắt buộc sử dụng Paid Tier (Tier 1+)** trên Google Cloud Billing cho mọi môi trường xử lý dữ liệu thật / Production (không dùng Free Tier để tránh rủi ro dữ liệu được sử dụng cải thiện sản phẩm của Google và tránh hạn mức RPM/RPD quá thấp).
4. Tận dụng **Gemini Search Grounding**, **URL Context** và **Files API** (tối đa 2 GB/file, TTL 48h) làm năng lực gốc cho Web Research & Multimodal thay vì thuê thêm dịch vụ tìm kiếm hay OCR rời.

## 3. Alternatives Considered
| Phương án thay thế | Lý do không chọn |
|---|---|
| **OpenAI API (GPT series)** | Thiếu search grounding tích hợp chi phí thấp tương đương và giá xử lý multimodal/context lớn thường cao hơn dòng Gemini Flash. |
| **Anthropic Claude API** | Chất lượng coding tốt nhưng chi phí cao hơn đáng kể cho lưu lượng chat thường xuyên và không có native video/audio pipeline như Gemini. |
| **Self-hosted Open-weight LLM (Ollama / vLLM)** | Đòi hỏi VPS có GPU đắt đỏ (tăng chi phí hạ tầng gấp nhiều lần so với Single VPS CPU), không phù hợp Nguyên tắc #6. |

## 4. Consequences
### Tích cực
- Hỗ trợ native multimodal trên context window 1M tokens chỉ với một API key (`GEMINI_API_KEY`).
- Chi phí dòng Flash rất cạnh tranh, giúp duy trì MVP với ngân sách thấp.
- OpenClaw tự động đồng bộ danh sách model qua `models.list` (`openclaw models list --provider google`).

### Tiêu cực & Biện pháp giảm thiểu
- Một số model suy luận tính cả **thinking tokens** vào giá output và có lịch tăng giá vào `01/12/2026` (`gemini-4-argon`/`carbon`) và `01/01/2027` (`gemini-3.8-flash`) → **Giảm thiểu:** Đặt `maxOutputTokens`, ưu tiên Flash mặc định, bật Google Cloud Budget Alerts và kiểm tra benchmark chi phí thực tế tại Phase 1–2.
- Phụ thuộc hạn mức RPM/TPM/RPD theo Google Cloud Project (`429 RESOURCE_EXHAUSTED`) → **Giảm thiểu:** Triển khai Exponential Backoff + fallback giữa các tier Flash.
