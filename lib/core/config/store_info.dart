// ============================================================
//  FLUTTER — lib/core/config/store_info.dart
//  Nguồn thông tin quán DUY NHẤT (địa chỉ, hotline, Zalo, Facebook, email).
//  Sửa ở ĐÂY là mọi màn (Liên hệ, Thanh toán, ...) tự cập nhật theo.
//  Để trống ('') dòng nào thì nơi dùng sẽ tự ẩn dòng đó.
// ============================================================

class StoreInfo {
  StoreInfo._();

  /// Hotline hỗ trợ. Để '' nếu chưa có.
  static const String hotline = '0398853776';

  /// Link Zalo. Để '' nếu chưa có.
  static const String zaloUrl = 'https://zalo.me/0398853776';

  /// Link Facebook fanpage. Để '' nếu chưa có.
  static const String facebookUrl =
      'https://www.facebook.com/profile.php?id=100089184953568';

  /// Email hỗ trợ.
  static const String email = 'mongfruits089@gmail.com';

  /// Địa chỉ quán — hiển thị ở màn Liên hệ và mục "Chuyển khoản QR" khi thanh toán.
  static const String address =
      '06 Grand Marina, Thủy Nguyên, khu đô thị Ecopark, '
      'Văn Giang, Hưng Yên';

  /// Toạ độ quán (Goong: 6 Grand Marina, Ecopark) — dùng cho bản đồ/chỉ đường.
  /// Phí ship tính trên server theo STORE_LAT/STORE_LNG trong mong-vps/env/app.env.
  static const double lat = 20.951290;
  static const double lng = 105.940275;

  /// Giờ mở cửa, vd '7:00 – 22:30 hằng ngày'. Để '' thì màn Giới thiệu tự ẩn dòng này.
  static const String openingHours = '';

  /// Link mở bản đồ chỉ đường tới quán (theo toạ độ, chính xác hơn tìm theo chữ).
  static String get mapsUrl =>
      'https://www.google.com/maps/search/?api=1&query=$lat,$lng';
}
