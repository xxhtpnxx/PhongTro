# Phòng Trọ — quản lý nhà trọ cho iOS jailbreak (rootless / Dopamine)

App Objective-C + UIKit, build bằng Theos. iOS 14 trở lên, arm64/arm64e. Đã nhắm tới iPhone 14 Pro Max + Dopamine.

## Tính năng
- **Tổng quan**: đã thu tháng này (so với tháng trước), còn nợ, tỉ lệ lấp đầy, số phòng đã tính tiền; biểu đồ thu/nợ 6 tháng; tiền phòng theo nhà.
- **Ghi điện nước cả nhà một lượt**: một màn cho mọi phòng, nút Tiếp trên bàn phím, tạm tính, lưu nháp, tạo hoá đơn hàng loạt.
- **Ảnh hoá đơn + mã QR VietQR**: ảnh gọn để gửi Zalo, mã QR tự điền số tiền và nội dung chuyển khoản (cài tài khoản trong Cài đặt).
- **Nhiều nhà**: bảng tổng hợp tất cả các nhà (phòng đang thuê, tiền thu/tháng, công nợ), thêm/sửa/xoá nhà, chuyển nhanh giữa các nhà.
- **Phòng** (bảng kẻ ô): Phòng / Người thuê / Giá / Còn nợ, lọc Tất cả / Đang thuê / Trống / Còn nợ.
- **Người thuê**: họ tên, SĐT (gọi / sao chép), ngày vào ở, trả phòng.
- **Dịch vụ tự thêm** cho từng nhà, 3 cách tính:
  - *Theo chỉ số*: số mới − số cũ (điện, nước)
  - *Cố định*: mỗi phòng một khoản hằng tháng (thang máy, vệ sinh chung, rác, wifi…)
  - *Theo số lượng*: nhân với số người, số xe… (xe điện, gửi xe, nước theo người…)
  Mỗi phòng bật/tắt và sửa số lượng riêng.
- **Hoá đơn**: bảng Khoản / SL / Đơn giá / Thành tiền, tự cộng tổng, sao chép gửi khách, đánh dấu đã thu.
- **Công nợ**: gộp nợ của tất cả các nhà, tin nhắn nhắc nợ, số đã thu trong tháng, badge trên tab.
- **Giao diện** Tự động / Sáng / Tối; sao lưu & khôi phục JSON qua bộ nhớ tạm.

Dữ liệu: `/var/mobile/Library/Application Support/PhongTro/data-v2.json`. Lần đầu mở có 3 nhà mẫu.

## Build
- GitHub: tab **Actions → Build .deb** (tự chạy khi push), tải file `.deb` trong mục Artifacts / Releases.
- Máy có Theos: `make package FINALPACKAGE=1`

Cài `.deb` bằng Sileo / Zebra / Filza. Nếu không thấy icon: `uicache -a`.

## Cấu trúc
| File | Vai trò |
|---|---|
| `PTStore.m` | Dữ liệu nhà/phòng/dịch vụ/hoá đơn, tính tiền, lưu JSON, dữ liệu mẫu |
| `PTGrid.m` | Bộ vẽ bảng kẻ ô dùng chung cho mọi màn hình |
| `PTUtil.m` | Định dạng tiền/ngày, màu sáng/tối, hộp thoại |
| `HousesVC.m` | Danh sách nhà |
| `HouseVC.m` | Phòng của một nhà |
| `RoomVC.m` | Chi tiết phòng, người thuê, dịch vụ, tính tiền |
| `BillVC.m` | Hoá đơn |
| `ServicesVC.m`, `ServiceEditVC.m` | Dịch vụ & thêm/sửa dịch vụ |
| `DebtVC.m` | Công nợ |
| `SettingsVC.m` | Giao diện, tài khoản ngân hàng, sao lưu |
| `StatsVC.m` | Tab Tổng quan, biểu đồ |
| `MeterVC.m` | Ghi điện nước cả nhà |
| `PTInvoice.m`, `InvoiceVC.m` | Vẽ ảnh hoá đơn, mã VietQR |
