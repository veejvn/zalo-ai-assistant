# OpenClaw Workspace & Config (Phase 1–2)

Thư mục này dành cho cấu hình và mở rộng **OpenClaw** từ Phase 1 trở đi:

- `config/` *(Phase 1)*: Chứa template cấu hình OpenClaw (file runtime `openclaw/config/openclaw.json` chứa token/secret đã được chặn trong `.gitignore`).
- `workspace/` *(Phase 1–2)*: Chứa `AGENTS.md`, `SOUL.md` và thư mục `skills/` cho 6 Skills chuẩn `SKILL.md`.
- `state/` *(Runtime)*: Dữ liệu SQLite, session transcripts và `MEMORY.md` / `memory/*.md` cá nhân được mount qua Docker volume và **đã bị `.gitignore` chặn tuyệt đối**.

> Tham khảo chi tiết: [../docs/design/06-agent-design.md](../docs/design/06-agent-design.md)
