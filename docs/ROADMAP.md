# Roadmap FinderLab — từ MVP tới bộ công cụ đầy đủ

Nguyên tắc chia giai đoạn: tính năng không cần quyền hệ thống làm trước;
tính năng cần Accessibility / Screen Recording / Finder extension làm sau,
mỗi cái một bản kiểm chứng riêng trên máy thật.

## Giai đoạn 1 — MVP (bản này)

- [x] Menu bar + cửa sổ chính SwiftUI
- [x] Khay tạm kéo thả
- [x] Đổi tên hàng loạt + hoàn tác
- [x] Ảnh: nén / đổi kích thước / JPEG-PNG
- [x] PDF: gộp file
- [x] Tìm file theo tên + nội dung text
- [x] OCR ảnh (Vision, trên máy)
- [x] Chụp vùng màn hình vào clipboard
- [x] Thông tin hệ thống cơ bản

## Giai đoạn 2 — File & media sâu hơn (chưa cần quyền hệ thống)

- [ ] Ảnh: đóng dấu chữ/logo, ghép collage, khung EXIF, đổi HEIC/WebP
- [ ] PDF: tách trang, xóa trang trắng, nén, OCR PDF, đặt mật khẩu, xuất ảnh
- [ ] Video/âm thanh: đổi định dạng, nén, tách tiếng (AVFoundation)
- [ ] Lọc ảnh bằng phím (giữ/loại/chấm sao, so sánh 2 ảnh)
- [ ] Nén/giải nén ZIP, 7z
- [ ] Dung lượng thư mục, tìm file trùng (hash), báo cáo file rác — chỉ báo cáo, xóa phải qua xác nhận
- [ ] Đồng bộ hai thư mục theo lịch
- [ ] Ghi chú ở mép màn hình, phím tắt toàn cục

## Giai đoạn 3 — Tích hợp Finder (cần Finder Sync extension + App Group)

- [ ] Nút trên toolbar Finder, menu chuột phải theo loại file
- [ ] Copy To / Move To thư mục yêu thích
- [ ] Tạo file mới ngay trong thư mục đang mở
- [ ] Quick Look mở rộng: ZIP, Markdown, code có tô màu
- [ ] Cắt/dán ⌘X, hiện/ẩn file ẩn

## Giai đoạn 4 — Cửa sổ & màn hình (cần Accessibility + Screen Recording)

- [ ] Xem trước cửa sổ trên Dock, ⌘Tab theo từng cửa sổ
- [ ] Snap Areas chia màn hình, phím tắt vị trí cửa sổ
- [ ] Chụp màn hình có ghi chú vẽ trực tiếp, chụp cuộn
- [ ] Quay màn hình + trình chỉnh video quay
- [ ] OCR trực tiếp từ vùng màn hình
- [ ] Ẩn/hiện icon menu bar, Keep Awake, theo dõi CPU/GPU/nhiệt độ

## Giai đoạn 5 — Nâng cao

- [ ] Quick Share / Upload To (Drive, OneDrive, SFTP…) — cần tài khoản và khóa riêng của anh
- [ ] Tìm kiếm ngữ nghĩa trên máy (chỉ mục cục bộ)
- [ ] Folder Lock mã hóa — cần thiết kế khóa và khôi phục thật kỹ trước khi làm
- [ ] Đóng gói .app ký tên, cập nhật tự động, giấy phép

## Ranh giới

- Học ý tưởng và luồng tính năng; không sao chép code, logo, hình ảnh,
  văn bản giới thiệu của MFinder.
- Tên sản phẩm riêng (FinderLab là tên tạm cho bản học).
- Mọi tính năng xóa/sửa file phải có xem trước + hoàn tác hoặc thùng rác.
