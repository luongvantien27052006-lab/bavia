// ============================================================
//  FLUTTER
//  lib/models/voucher_wallet.dart
//  >> FILE MOI
// ============================================================

// lib/models/voucher_wallet.dart
// Item từ GET /api/vouchers/available (ví voucher của khách).
import 'json_x.dart';

class VoucherWallet {
  final String id;
  final String code;
  final String name;
  final String type; // PERCENTAGE / FIXED_AMOUNT
  final int discountValue;
  final int maxDiscountAmount; // 0 = không giới hạn
  final int minOrderValue;
  final int perUserLimit;
  final int usedByMe;
  final int remainingForMe;
  final DateTime? endDate;

  /// Nơi dùng: BOTH (app + quầy) / APP / POS (chỉ tại quầy).
  final String channel;

  const VoucherWallet({
    required this.id,
    required this.code,
    required this.name,
    required this.type,
    required this.discountValue,
    required this.minOrderValue,
    required this.perUserLimit,
    required this.usedByMe,
    required this.remainingForMe,
    required this.endDate,
    this.maxDiscountAmount = 0,
    this.channel = 'BOTH',
  });

  factory VoucherWallet.fromJson(Map<String, dynamic> json) {
    return VoucherWallet(
      id: JsonX.str(json, ['id']),
      code: JsonX.str(json, ['code']),
      name: JsonX.str(json, ['name']),
      type: JsonX.str(json, ['type']),
      discountValue: JsonX.intVal(json, ['discountValue', 'discount_value']),
      minOrderValue: JsonX.intVal(json, ['minOrderValue', 'min_order_value']),
      perUserLimit: JsonX.intVal(json, ['perUserLimit', 'per_user_limit']),
      usedByMe: JsonX.intVal(json, ['usedByMe', 'used_by_me']),
      remainingForMe: JsonX.intVal(json, ['remainingForMe', 'remaining_for_me']),
      endDate: JsonX.dateTime(json, ['endDate', 'end_date']),
      maxDiscountAmount: JsonX.intVal(
          json, ['maxDiscountAmount', 'max_discount_amount']),
      channel: JsonX.str(json, ['channel'], fallback: 'BOTH'),
    );
  }

  /// Dùng được khi đặt trên app.
  bool get usableInApp => channel != 'POS';

  /// Dùng được khi mua tại quầy (mã giảm phí ship thì không).
  bool get usableAtStore => channel != 'APP' && type != 'SHIPPING';

  String get channelLabel => !usableAtStore
      ? 'Chỉ dùng trên app'
      : usableInApp
          ? 'Dùng trên app và tại quầy'
          : 'Chỉ dùng tại quầy';

  /// Mức giảm ước tính cho đơn (để sắp xếp / gợi ý mã tốt nhất).
  int estimate(int subtotal) {
    if (!isPercent) return discountValue;
    final d = (subtotal * discountValue / 100).floor();
    return maxDiscountAmount > 0 && d > maxDiscountAmount
        ? maxDiscountAmount
        : d;
  }

  bool get isPercent => type == 'PERCENTAGE';
  bool get isExpired => endDate != null && endDate!.isBefore(DateTime.now());
  bool get isUsable => remainingForMe > 0 && !isExpired;
  String get discountLabel =>
      isPercent ? 'Giảm theo %: $discountValue%' : 'Giảm ${discountValue}đ';
}