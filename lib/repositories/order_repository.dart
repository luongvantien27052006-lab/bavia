// ==================================================================
//  FLUTTER APP  (package bavia)
//  Dat tai:  lib/repositories/order_repository.dart
//  >> CHEP DE (thay file co san)
// ==================================================================

// lib/repositories/order_repository.dart
//
// Đặt đơn + xem lịch sử + huỷ đơn.
// Routes:
//   POST   /api/orders               → đặt đơn (COD trả order; BANK_QR trả order+payment)
//   GET    /api/orders?limit=&offset= → lịch sử đơn của khách
//   GET    /api/orders/:id           → chi tiết đơn kèm items
//   POST   /api/orders/:id/cancel    → khách tự huỷ (chỉ khi PENDING)

import '../core/network/api_client.dart';
import '../models/order_model.dart';
import '../models/paginated.dart';
import '../models/product.dart';
import '../models/promo_preview.dart';

class OrderRepository {
  final ApiClient _api = ApiClient.I;

  /// Đặt đơn. [validationToken] lấy từ kết quả validate voucher (nếu có mã).
  /// [deliveryAddress] là object tự do (backend lưu JSONB) — KHÔNG phải address_id.
  Future<PlaceOrderResult> placeOrder({
    required List<({String productId, int quantity, List<ProductOption> options})>
        items,
    required PaymentMethodType paymentMethod,
    String? voucherCode,
    String? validationToken,
    String? shippingVoucherCode,
    String? shippingValidationToken,
    int? pointsToRedeem,
    Map<String, dynamic>? deliveryAddress,
    DateTime? scheduledFor,
    String? idempotencyKey,
  }) async {
    final data = await _api.post(
      '/orders',
      headers: idempotencyKey != null && idempotencyKey.isNotEmpty
          ? {'Idempotency-Key': idempotencyKey}
          : null,
      data: {
        'items': items
            .map((i) => {
                  'product_id': i.productId,
                  'quantity': i.quantity,
                  if (i.options.isNotEmpty)
                    'options': i.options.map((o) => o.toJson()).toList(),
                })
            .toList(),
        'paymentMethod': paymentMethod.apiValue,
        if (voucherCode != null && voucherCode.isNotEmpty)
          'voucherCode': voucherCode.trim().toUpperCase(),
        if (validationToken != null) 'validationToken': validationToken,
        if (shippingVoucherCode != null && shippingVoucherCode.isNotEmpty)
          'shippingVoucherCode': shippingVoucherCode.trim().toUpperCase(),
        if (shippingValidationToken != null)
          'shippingValidationToken': shippingValidationToken,
        if (pointsToRedeem != null && pointsToRedeem > 0)
          'pointsToRedeem': pointsToRedeem,
        if (deliveryAddress != null) 'deliveryAddress': deliveryAddress,
        if (scheduledFor != null)
          'scheduledFor': scheduledFor.toUtc().toIso8601String(),
      },
    );
    return PlaceOrderResult.fromJson(Map<String, dynamic>.from(data as Map));
  }

  /// Khuyến mại đang áp cho giỏ (null = không có). Chỉ để hiển thị, server
  /// tính lại khi tạo đơn.
  Future<PromoPreview?> previewPromo(
    List<({String productId, int quantity, List<ProductOption> options})> items,
  ) async {
    final data = await _api.post('/orders/promo-preview', data: {
      'items': items
          .map((i) => {
                'product_id': i.productId,
                'quantity': i.quantity,
                if (i.options.isNotEmpty)
                  'options': i.options.map((o) => o.toJson()).toList(),
              })
          .toList(),
    });
    final promo = data is Map ? data['promo'] : null;
    if (promo is! Map) return null;
    final p = PromoPreview.fromJson(Map<String, dynamic>.from(promo));
    return p.discount > 0 ? p : null;
  }

  Future<Paginated<OrderModel>> fetchOrders({
    int limit = 50,
    int offset = 0,
  }) async {
    final data =
        await _api.get('/orders', query: {'limit': limit, 'offset': offset});
    // Backend có thể trả { items, pagination } hoặc thẳng list.
    if (data is List) {
      return Paginated<OrderModel>(
        items: data
            .whereType<Map>()
            .map((e) => OrderModel.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
        limit: limit,
        offset: offset,
        count: data.length,
      );
    }
    return Paginated<OrderModel>.fromJson(
      Map<String, dynamic>.from(data as Map),
      OrderModel.fromJson,
    );
  }

  Future<OrderModel> fetchOrderById(String id) async {
    final data = await _api.get('/orders/$id');
    final map = Map<String, dynamic>.from(data as Map);
    final inner = map['order'] is Map
        ? Map<String, dynamic>.from(map['order'] as Map)
        : map;
    return OrderModel.fromJson(inner);
  }

  /// Huỷ đơn. Trả về { id, status, refunded }.
  Future<({String id, OrderStatus status, bool refunded})> cancelOrder(
      String id) async {
    final data = await _api.post('/orders/$id/cancel');
    final map = Map<String, dynamic>.from(data as Map);
    return (
      id: map['id']?.toString() ?? id,
      status: OrderStatus.fromApi(map['status']?.toString()),
      refunded: map['refunded'] == true,
    );
  }
}