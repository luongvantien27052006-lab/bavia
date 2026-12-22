// lib/models/promo_preview.dart
//
// Khuyến mại đang áp cho giỏ (Mua 1 tặng 1 / Cốc thứ 2 9K) — do server tính,
// từ POST /api/orders/promo-preview.
import 'json_x.dart';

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
