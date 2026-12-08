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
├── Local.xcconfig         # Team ID, không commit
├── App/                   # app SwiftUI (cửa sổ + menu bar)
├── Extensions/            # FinderSyncExt, QLMarkdown
├── Packages/LHFinderKit/  # Core (App Group, mailbox, lịch sử, cài đặt) + FileOps (đổi tên)
├── replica/               # recon, kiến trúc, schema
└── docs/ROADMAP.md
```

## Trạng thái mốc 0 (08/12/2026)

- Đã build và ký được bằng tài khoản miễn phí; App Group hoạt động; hai extension đã đăng ký.
- Đã kiểm chứng: app nhận yêu cầu từ mailbox và lấy hết hàng đợi.
- Chưa kiểm chứng: bấm nút/menu trong Finder để extension ghi yêu cầu; Quick Look hiển thị file .md.
