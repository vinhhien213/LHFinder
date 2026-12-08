# LHFinder

Công cụ bổ trợ Finder cho macOS, mã nguồn mở (MIT). Học theo **ý tưởng** của
MFinder, với tên, giao diện và code riêng. Không dùng logo, hình ảnh, nội dung
hay code của MFinder. Tên cũ của dự án: FinderLab.

## Build và chạy

Yêu cầu: macOS 14 trở lên, Xcode, [XcodeGen](https://github.com/yonaskolb/XcodeGen).

```bash
cp Local.xcconfig.example Local.xcconfig   # điền Team ID của anh (Xcode > Settings > Accounts)
make build      # sinh LHFinder.xcodeproj rồi build, có ký bằng tài khoản Apple Development
make run        # mở bản vừa build
make test       # test của LHFinderKit (swift test)
```

Dùng tài khoản Apple miễn phí là đủ cho bản chạy nội bộ. Luôn ký bằng cùng một
danh tính để quyền Accessibility / Screen Recording không bị mất sau mỗi lần build.
Bật extension Finder: System Settings > Login Items & Extensions > Finder.

## MVP có gì

| Nhóm | Đã làm trong bản này |
|---|---|
| Menu bar | Icon trên thanh menu: đếm khay tạm, chụp màn hình, tạo ghi chú |
| Khay tạm | Kéo file vào/ra, chép path, chép lệnh `cd`, hiện trong Finder |
| Đổi tên hàng loạt | Mẫu `{n}` / `{name}`, xem trước, chống ghi đè, hoàn tác |
| Ảnh | Nén, giới hạn cạnh dài, xuất JPEG/PNG ra thư mục chọn, giữ file gốc |
| PDF | Gộp nhiều PDF theo thứ tự đã chọn, lưu file mới |
| Tìm file | Theo tên + nội dung file text nhỏ, quét tối đa 5.000 mục |
| OCR | Đọc chữ tiếng Việt/tiếng Anh trong ảnh bằng Vision, trên máy |
| Chụp màn hình | Dùng `screencapture` có sẵn của macOS, ảnh vào clipboard |
| Hệ thống | Đĩa trống/tổng, RAM, uptime, phiên bản macOS, kiến trúc |

## Nguyên tắc an toàn

- Ảnh/PDF luôn xuất file mới, không sửa file gốc.
- Đổi tên hai pha (qua tên tạm) để không ghi đè lẫn nhau, có hoàn tác.
- Không tự xóa file. Không tải dữ liệu lên mạng.
- Giai đoạn này **không** xin quyền Accessibility. Riêng chụp màn hình dùng
  `screencapture` của macOS nên lần đầu máy có thể hỏi quyền Screen Recording.

## Chưa làm (xem docs/ROADMAP.md)

Dock Preview, ⌘Tab theo cửa sổ, Snap Areas, nút trên toolbar Finder,
menu chuột phải trong Finder, quay màn hình, Folder Lock, tìm kiếm AI…
Các tính năng này cần Finder Sync extension, Accessibility và/hoặc
Screen Recording — để giai đoạn sau, làm từng cái một và kiểm chứng trên máy thật.

## Cấu trúc

```text
LHFinder/
├── project.yml            # XcodeGen: app + 2 extension (FinderSync, Quick Look Markdown)
├── Makefile               # setup, check, build, run, test, secrets
├── App/                   # app SwiftUI: Controller (View + ViewModel)
├── Extensions/            # FinderSyncExt, QLMarkdown: chỉ ghi yêu cầu vào mailbox
├── Packages/LHFinderKit/  # module nghiệp vụ (mỗi module: Sources + Tests + README)
│   ├── Sources/Core       # App Group, mailbox, lịch sử thao tác, cài đặt
│   ├── Sources/FileOps    # đổi tên hàng loạt (còn: copy/move, nén, đồng bộ...)
│   └── Tests/
├── .ai/                   # quy tắc, kiến trúc, đội AI, biên bản bàn giao
├── .claude/agents/        # 6 agent: tech-lead, macos, extension, qa, security, backend
├── docs/                  # prd.md, api-spec.md, ROADMAP.md
├── replica/               # recon, kiến trúc đã duyệt, schema SQL, ma trận tính năng
├── scripts/               # check-secrets.sh (quét bí mật)
└── .github/               # CI, mẫu pull request
```

## Cài đặt môi trường

1. Cài Xcode và XcodeGen (`brew install xcodegen`).
2. `cp Local.xcconfig.example Local.xcconfig` rồi điền Team ID của anh.
3. `make setup` (một lần): bật hook pre-commit chặn commit có khóa/bí mật.
4. `make check` (quét bí mật + test) rồi `make build`.
5. Biến môi trường tùy chọn cho phần Quick Share sau này: `cp .env.example .env`. App macOS không đọc file này.

## Bảo mật khóa và bí mật

- `.gitignore` chặn `.env`, `*.pem`, `*.key`, `*.p12`, `*.provisionprofile`, `Local.xcconfig`, `*.dmg`.
- Hook pre-commit và CI chạy `scripts/check-secrets.sh`: chặn file nhạy cảm và nội dung giống khóa; không in giá trị tìm thấy.
- Bí mật chạy thật nằm trong Keychain (chỉ app, không extension) hoặc kho secret của Cloudflare.
- Chi tiết và cách xử lý khi lộ khóa: `SECURITY.md`.

## Phát triển cùng AI

Mọi agent đọc theo thứ tự: `CLAUDE.md` -> `.ai/rules.md` -> `.ai/architecture.md` -> `.ai/team.md` -> biên bản mới nhất trong `.ai/handoffs/`.
Agent không tự `git push`, không tự commit, không sửa file được bảo vệ (danh sách trong `.ai/rules.md`) khi chưa hỏi chủ dự án.
Hết mỗi phiên làm việc, agent viết một biên bản bàn giao theo `.ai/handoffs/TEMPLATE.md`.

## Trạng thái mốc 0 (08/12/2026)

- Đã build và ký được bằng tài khoản miễn phí; App Group hoạt động; hai extension đã đăng ký.
- Đã kiểm chứng: app nhận yêu cầu từ mailbox và lấy hết hàng đợi.
- Chưa kiểm chứng: bấm nút/menu trong Finder để extension ghi yêu cầu; Quick Look hiển thị file .md.
