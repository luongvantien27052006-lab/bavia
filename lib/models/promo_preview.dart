// lib/models/promo_preview.dart
//
// Khuyến mại trà trái cây (Mua 1 tặng 1 / Cốc thứ 2 9K) — do server tính,
// từ POST /api/orders/promo-preview.
import 'json_x.dart';

/// Mức giảm đang được áp cho giỏ.
class PromoPreview {
  final String label;
  final int discount; // số tiền giảm (VND)
  final int cups; // số ly được tặng / đồng giá

  const PromoPreview({
    required this.label,
    required this.discount,
    required this.cups,
  });

  factory PromoPreview.fromJson(Map<String, dynamic> json) => PromoPreview(
        label: JsonX.str(json, ['label'], fallback: 'Khuyến mại'),
        discount: JsonX.intVal(json, ['discount']),
        cups: JsonX.intVal(json, ['cups']),
      );
}

/// Chương trình đang chạy (để chú thích ở Thực đơn, trang món).
class PromoCampaign {
  final String label;
  final String rule; // điều kiện, viết sẵn cho khách đọc
  final String category;
  final int minPrice;
  final DateTime? endsAt;

  const PromoCampaign({
    required this.label,
    required this.rule,
    required this.category,
    required this.minPrice,
    this.endsAt,
  });

  factory PromoCampaign.fromJson(Map<String, dynamic> json) => PromoCampaign(
        label: JsonX.str(json, ['label']),
        rule: JsonX.str(json, ['rule']),
        category: JsonX.str(json, ['category']),
        minPrice: JsonX.intVal(json, ['minPrice']),
        endsAt: JsonX.dateTime(json, ['endsAt']),
      );

  bool get isRunning => endsAt == null || endsAt!.isAfter(DateTime.now());

  bool covers(String productCategory, int price) =>
      productCategory == category && price >= minPrice;
}

/// Trả lời của server cho 1 giỏ hàng.
class PromoInfo {
  final PromoPreview? promo; // null = giỏ chưa được giảm
  final String? hint; // còn thiếu gì để được (thêm) ưu đãi
  final String? addProductId; // món nên thêm 1 ly để đủ cặp
  final PromoCampaign? campaign; // null = không có chương trình

  const PromoInfo({this.promo, this.hint, this.addProductId, this.campaign});

  factory PromoInfo.fromJson(Map<String, dynamic> json) {
    final p = JsonX.map(json, ['promo']);
    final c = JsonX.map(json, ['campaign']);
    final promo = p == null ? null : PromoPreview.fromJson(p);
    return PromoInfo(
      promo: promo != null && promo.discount > 0 ? promo : null,
      hint: JsonX.strOrNull(json, ['hint']),
      addProductId: JsonX.strOrNull(json, ['addProductId']),
      campaign: c == null ? null : PromoCampaign.fromJson(c),
    );
  }
}
