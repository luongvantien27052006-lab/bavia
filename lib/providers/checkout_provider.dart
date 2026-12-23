// lib/providers/checkout_provider.dart
//
// Trạng thái thanh toán: mã voucher đã áp, phương thức thanh toán, và các
// con số tạm tính/giảm/tổng. Voucher tự huỷ khi giỏ thay đổi (vì
// validationToken được ký theo đúng giỏ tại thời điểm validate).

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/config/loyalty_config.dart';
import '../core/network/api_exception.dart';
import '../models/address_model.dart';
import '../models/order_model.dart';
import '../models/promo_preview.dart';
import '../models/voucher_model.dart';
import 'cart_provider.dart';
import 'repository_providers.dart';

/// Hình thức nhận hàng.
enum FulfillmentType {
  delivery('Giao hàng'),
  pickup('Tự lấy');

  final String label;
  const FulfillmentType(this.label);
}

class CheckoutState {
  final PaymentMethodType paymentMethod;
  final FulfillmentType fulfillment;
  final AddressModel? deliveryAddress; // chỉ dùng khi fulfillment = delivery
  final int pointsToRedeem; // 0 = không dùng điểm
  final VoucherValidation? voucher; // mã giảm giá món (null = chưa áp)
  final String? appliedCode; // mã giảm giá đã nhập
  final VoucherValidation? shippingVoucher; // mã freeship (null = chưa áp)
  final String? shippingCode; // mã freeship đã nhập
  final bool validatingVoucher;
  final String? voucherError;
  final DateTime? scheduledFor; // null = giao ngay

  const CheckoutState({
    this.paymentMethod = PaymentMethodType.cod,
    this.fulfillment = FulfillmentType.delivery,
    this.deliveryAddress,
    this.pointsToRedeem = 0,
    this.voucher,
    this.appliedCode,
    this.shippingVoucher,
    this.shippingCode,
    this.validatingVoucher = false,
    this.voucherError,
    this.scheduledFor,
  });

  bool get hasVoucher => voucher != null && voucher!.valid;
  bool get hasShippingVoucher =>
      shippingVoucher != null && shippingVoucher!.valid;
  bool get isDelivery => fulfillment == FulfillmentType.delivery;

  CheckoutState copyWith({
    PaymentMethodType? paymentMethod,
    FulfillmentType? fulfillment,
    Object? deliveryAddress = _sentinel,
    int? pointsToRedeem,
    Object? voucher = _sentinel,
    Object? appliedCode = _sentinel,
    Object? shippingVoucher = _sentinel,
    Object? shippingCode = _sentinel,
    bool? validatingVoucher,
    Object? voucherError = _sentinel,
    Object? scheduledFor = _sentinel,
  }) {
    return CheckoutState(
      paymentMethod: paymentMethod ?? this.paymentMethod,
      fulfillment: fulfillment ?? this.fulfillment,
      deliveryAddress: identical(deliveryAddress, _sentinel)
          ? this.deliveryAddress
          : deliveryAddress as AddressModel?,
      pointsToRedeem: pointsToRedeem ?? this.pointsToRedeem,
      voucher: identical(voucher, _sentinel)
          ? this.voucher
          : voucher as VoucherValidation?,
      appliedCode: identical(appliedCode, _sentinel)
          ? this.appliedCode
          : appliedCode as String?,
      shippingVoucher: identical(shippingVoucher, _sentinel)
          ? this.shippingVoucher
          : shippingVoucher as VoucherValidation?,
      shippingCode: identical(shippingCode, _sentinel)
          ? this.shippingCode
          : shippingCode as String?,
      validatingVoucher: validatingVoucher ?? this.validatingVoucher,
      voucherError: identical(voucherError, _sentinel)
          ? this.voucherError
          : voucherError as String?,
      scheduledFor: identical(scheduledFor, _sentinel)
          ? this.scheduledFor
          : scheduledFor as DateTime?,
    );
  }

  static const _sentinel = Object();
}

class CheckoutNotifier extends Notifier<CheckoutState> {
  @override
  CheckoutState build() {
    // Khi giỏ thay đổi → huỷ voucher đã áp + reset điểm dùng (token & mức điểm
    // cũ không còn hợp lệ với giỏ mới).
    ref.listen(cartProvider, (prev, next) {
      if (prev == null) return;
      if (state.hasVoucher ||
          state.hasShippingVoucher ||
          state.pointsToRedeem > 0) {
        state = state.copyWith(
            voucher: null,
            appliedCode: null,
            shippingVoucher: null,
            shippingCode: null,
            voucherError: null,
            pointsToRedeem: 0);
      }
    });
    return const CheckoutState();
  }

  void setPaymentMethod(PaymentMethodType method) {
    state = state.copyWith(paymentMethod: method);
  }

  void setFulfillment(FulfillmentType type) {
    // Chuyển sang Tự lấy thì bỏ địa chỉ giao.
    if (type == FulfillmentType.pickup) {
      state = state.copyWith(fulfillment: type, deliveryAddress: null);
    } else {
      state = state.copyWith(fulfillment: type);
    }
  }

  void setDeliveryAddress(AddressModel? address) {
    state = state.copyWith(deliveryAddress: address);
  }

  void setPointsToRedeem(int points) {
    state = state.copyWith(pointsToRedeem: points < 0 ? 0 : points);
  }

  /// Đặt giờ hẹn nhận (null = giao ngay).
  void setScheduledFor(DateTime? when) {
    state = state.copyWith(scheduledFor: when);
  }

  Future<void> applyVoucher(String code) async {
    if (code.trim().isEmpty) return;
    final cart = ref.read(cartProvider);
    if (cart.isEmpty) {
      state = state.copyWith(voucherError: 'Giỏ hàng đang trống');
      return;
    }

    state = state.copyWith(validatingVoucher: true, voucherError: null);
    try {
      final result = await ref.read(voucherRepositoryProvider).validate(
            voucherCode: code,
            cartItems: cart
                .map((i) => (productId: i.product.id, quantity: i.quantity))
                .toList(),
          );
      if (result.valid) {
        if (result.appliesToShipping) {
          state = state.copyWith(
              shippingVoucher: result,
              shippingCode: code.trim().toUpperCase(),
              validatingVoucher: false,
              voucherError: null);
        } else {
          state = state.copyWith(
              voucher: result,
              appliedCode: code.trim().toUpperCase(),
              validatingVoucher: false,
              voucherError: null);
        }
      } else {
        state = state.copyWith(
          voucher: null,
          appliedCode: null,
          validatingVoucher: false,
          voucherError: result.message ?? 'Mã không hợp lệ',
        );
      }
    } on ApiException catch (e) {
      state = state.copyWith(
          voucher: null,
          appliedCode: null,
          validatingVoucher: false,
          voucherError: e.message);
    }
  }

  void removeVoucher() {
    state = state.copyWith(voucher: null, appliedCode: null, voucherError: null);
  }

  void removeShippingVoucher() {
    state = state.copyWith(
        shippingVoucher: null, shippingCode: null, voucherError: null);
  }

  void reset() => state = const CheckoutState();
}

final checkoutProvider =
    NotifierProvider<CheckoutNotifier, CheckoutState>(CheckoutNotifier.new);

/// Khuyến mại cho giỏ hiện tại: mức giảm, hoặc còn thiếu gì để được giảm.
/// Lỗi mạng -> trạng thái lỗi (server vẫn tự trừ khi tạo đơn).
final cartPromoProvider = FutureProvider<PromoInfo?>((ref) async {
  final cart = ref.watch(cartProvider);
  if (cart.isEmpty) return null;
  // Gom các lần bấm +/- liên tiếp thành 1 lần hỏi server.
  var stale = false;
  ref.onDispose(() => stale = true);
  await Future<void>.delayed(const Duration(milliseconds: 250));
  if (stale) return null;
  return ref
      .read(orderRepositoryProvider)
      .fetchPromo([
    for (final i in cart)
      {
        'product_id': i.product.id,
        'quantity': i.quantity,
        if (i.options.isNotEmpty)
          'options': i.options.map((o) => o.toJson()).toList(),
      },
  ]).timeout(const Duration(seconds: 6));
});

/// Chương trình đang chạy (chú thích ở Thực đơn, trang món). Tự hỏi lại mỗi
/// 10 phút để đúng khi chương trình bắt đầu / kết thúc lúc app đang mở.
final promoCampaignProvider = FutureProvider<PromoCampaign?>((ref) async {
  final timer = Timer(const Duration(minutes: 10), ref.invalidateSelf);
  ref.onDispose(timer.cancel);
  try {
    final info = await ref.read(orderRepositoryProvider).fetchPromo(const []);
    return info.campaign;
  } catch (_) {
    return null;
  }
});

/// Khuyến mại THỰC SỰ được dùng cho đơn. Khuyến mại và voucher giảm giá không
/// cộng dồn: cái nào giảm nhiều hơn thì dùng (bằng nhau -> giữ lại voucher).
/// Phải khớp OrdersService.create ở backend.
final appliedPromoProvider = Provider<PromoPreview?>((ref) {
  final async = ref.watch(cartPromoProvider);
  final PromoPreview? promo =
      async.isLoading || async.hasError ? null : async.valueOrNull?.promo;
  if (promo == null) return null;
  final co = ref.watch(checkoutProvider);
  if (co.hasVoucher && co.voucher!.discount > promo.discount) return null;
  return promo;
});

/// Số tiền giảm vào tiền món: khuyến mại hoặc voucher (lấy cái lợi hơn).
final checkoutDiscountProvider = Provider<int>((ref) {
  final promo = ref.watch(appliedPromoProvider);
  if (promo != null) return promo.discount;
  final co = ref.watch(checkoutProvider);
  return co.hasVoucher ? co.voucher!.discount : 0;
});

/// Số tiền giảm từ điểm thưởng (ước tính phía client), không vượt phần tiền
/// món còn lại sau khuyến mại / voucher.
final checkoutPointsDiscountProvider = Provider<int>((ref) {
  final value =
      LoyaltyConfig.pointsToValue(ref.watch(checkoutProvider).pointsToRedeem);
  final int subtotal = ref.watch(cartSubtotalProvider);
  final int discount = ref.watch(checkoutDiscountProvider);
  final int left = subtotal - discount;
  if (left <= 0) return 0;
  if (value <= left) return value;
  return LoyaltyConfig.pointsToValue(left ~/ LoyaltyConfig.pointValue);
});

/// Tổng phải trả (chưa gồm phí ship). Không âm.
final checkoutTotalProvider = Provider<int>((ref) {
  // Khai báo kiểu int rõ ràng: trừ thẳng các ref.watch sẽ bị suy ra kiểu num.
  final int subtotal = ref.watch(cartSubtotalProvider);
  final int discount = ref.watch(checkoutDiscountProvider);
  final int points = ref.watch(checkoutPointsDiscountProvider);
  final int total = subtotal - discount - points;
  return total < 0 ? 0 : total;
});
