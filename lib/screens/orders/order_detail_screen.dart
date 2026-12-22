// lib/screens/orders/order_detail_screen.dart
//
// Chi tiết đơn + huỷ đơn (chỉ khi đang PENDING). Huỷ gọi POST /orders/:id/cancel.

import 'package:flutter/material.dart';
import 'order_status_style.dart';
import 'package:flutter/services.dart';
import '../../widgets/star_rating.dart';
import '../../widgets/product_review_tile.dart';
import '../../widgets/drink_tint.dart';
import '../../widgets/menu_image.dart';
import '../../widgets/glass_panel.dart';
import '../../widgets/stage.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_exception.dart';
import '../../core/network/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../models/order_model.dart';
import '../../core/config/vn_banks.dart';
import '../../providers/order_provider.dart';
import '../../providers/repository_providers.dart';
import '../../utils/formatters.dart';

class OrderDetailScreen extends ConsumerStatefulWidget {
  final String orderId;
  const OrderDetailScreen({super.key, required this.orderId});

  @override
  ConsumerState<OrderDetailScreen> createState() => _OrderDetailScreenState();
}

class _OrderDetailScreenState extends ConsumerState<OrderDetailScreen> {
  bool _cancelling = false;

  /// Hỏi TK ngân hàng để hoàn tiền (đơn CK đã trả). null = huỷ thao tác.
  Future<Map<String, dynamic>?> _askRefundBank(
    OrderModel order, {
    String title = 'Huỷ & hoàn tiền',
    String confirmLabel = 'Huỷ đơn & hoàn tiền',
    String intro = 'Nhập tài khoản để quán hoàn tiền cho bạn.',
  }) async {
    // Prefill từ TK gần nhất khách đã dùng.
    Map? last;
    try {
      final raw = await ApiClient.I.get('/orders/refund-bank');
      last = (raw is Map && raw['data'] is Map)
          ? raw['data'] as Map
          : (raw is Map ? raw : null);
    } catch (_) {}

    final accCtl =
        TextEditingController(text: last?['accountNo']?.toString() ?? '');
    final holderCtl =
        TextEditingController(text: last?['holder']?.toString() ?? '');
    String? code = last?['bankCode']?.toString();
    if (code != null && !VnBanks.list.any((b) => b.code == code)) code = null;

    if (!mounted) {
      accCtl.dispose();
      holderCtl.dispose();
      return null;
    }

    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text(title),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${Formatters.money(order.finalAmount)}. $intro',
                  style: TextStyle(color: AppColors.textMuted, fontSize: 13),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: accCtl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Số tài khoản',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  value: code,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Ngân hàng',
                    border: OutlineInputBorder(),
                  ),
                  items: VnBanks.list
                      .map((b) => DropdownMenuItem(
                            value: b.code,
                            child: Text(b.name,
                                overflow: TextOverflow.ellipsis),
                          ))
                      .toList(),
                  onChanged: (v) => setLocal(() => code = v),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: holderCtl,
                  textCapitalization: TextCapitalization.characters,
                  decoration: const InputDecoration(
                    labelText: 'Tên chủ tài khoản',
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Đóng'),
            ),
            TextButton(
              onPressed: () {
                final acc = accCtl.text.trim();
                final holder = holderCtl.text.trim();
                if (acc.isEmpty || code == null || holder.isEmpty) {
                  ScaffoldMessenger.of(ctx).showSnackBar(
                    const SnackBar(
                        content: Text('Vui lòng nhập đủ thông tin')),
                  );
                  return;
                }
                final bank = VnBanks.list.firstWhere((b) => b.code == code);
                Navigator.pop(ctx, {
                  'accountNo': acc,
                  'bankName': bank.name,
                  'bankCode': bank.code,
                  'holder': holder,
                });
              },
              child: Text(confirmLabel,
                  style: const TextStyle(color: AppColors.delivery)),
            ),
          ],
        ),
      ),
    );
    accCtl.dispose();
    holderCtl.dispose();
    return result;
  }

  Future<void> _confirmCancel(OrderModel order) async {
    final isPaidQr = order.paymentMethod == PaymentMethodType.bankQr &&
        order.paymentStatus == PaymentStatus.confirmed;

    Object? body;
    if (isPaidQr) {
      final bank = await _askRefundBank(order);
      if (bank == null) return;
      body = bank;
    } else {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Huỷ đơn hàng?'),
          content: const Text(
              'Đơn sẽ bị huỷ và hoàn lại voucher/điểm (nếu có). Bạn chắc chắn?'),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Không')),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Huỷ đơn',
                  style: TextStyle(color: AppColors.delivery)),
            ),
          ],
        ),
      );
      if (ok != true) return;
    }

    setState(() => _cancelling = true);
    try {
      await ApiClient.I.post('/orders/${order.id}/cancel', data: body);
      ref.invalidate(orderDetailProvider(order.id));
      ref.invalidate(ordersProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(isPaidQr
                ? 'Đã huỷ đơn. Quán sẽ hoàn tiền về tài khoản của bạn trong thời gian sớm nhất.'
                : 'Đã huỷ đơn'),
            backgroundColor: AppColors.success,
          ),
        );
      }
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message), backgroundColor: AppColors.delivery),
        );
      }
    } finally {
      if (mounted) setState(() => _cancelling = false);
    }
  }

  Future<void> _confirmReceived(OrderModel order) async {
    setState(() => _cancelling = true);
    try {
      HapticFeedback.mediumImpact();
      await ApiClient.I.post('/orders/${order.id}/received');
      ref.invalidate(orderDetailProvider(order.id));
      ref.invalidate(ordersProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Đã xác nhận nhận hàng. Cảm ơn bạn! 🎉'),
              backgroundColor: AppColors.success),
        );
      }
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(e.message), backgroundColor: AppColors.delivery),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('Lỗi: $e'), backgroundColor: AppColors.delivery),
        );
      }
    } finally {
      if (mounted) setState(() => _cancelling = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final detail = ref.watch(orderDetailProvider(widget.orderId));

    final loaded = detail.valueOrNull;
    final tint = loaded != null ? loaded.status.color : DrinkTint.fallback;

    return StageScaffold(
      title: 'Chi tiết đơn',
      subtitle: loaded != null
          ? '#${(loaded.id.length > 8 ? loaded.id.substring(0, 8) : loaded.id).toUpperCase()}'
          : null,
      tint: tint,
      body: detail.when(
        loading: () => Center(
            child: CircularProgressIndicator(
                strokeWidth: 2.4, color: St.fg(0.7))),
        error: (e, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text('Không tải được đơn: $e',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.textMuted)),
          ),
        ),
        data: (order) => RefreshIndicator(
          color: St.fg(),
          backgroundColor: St.refreshBg,
          onRefresh: () async =>
              ref.invalidate(orderDetailProvider(widget.orderId)),
          child: _content(order),
        ),
      ),
    );
  }

  Widget _content(OrderModel order) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
      children: [
        _statusHeader(order),
        _scheduledNote(order),
        const SizedBox(height: 16),
        _statusTracker(order),
        const SizedBox(height: 16),
        if (order.items.isNotEmpty) ...[
          const Text('Món đã đặt',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
          const SizedBox(height: 10),
          ...order.items.map(_itemRow),
          const SizedBox(height: 16),
        ],
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: St.fill(0.07),
          border: Border.all(color: St.line(0.10)),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            children: [
              if (order.shippingFee > 0)
                _row('Phí giao hàng', Formatters.money(order.shippingFee)),
              if (order.discountAmount > 0)
                _row('Giảm giá', '−${Formatters.money(order.discountAmount)}'),
              _row('Tổng tiền', Formatters.money(order.finalAmount),
                  bold: true),
              if (order.pointsEarned > 0)
                _row('Điểm tích luỹ', '+${order.pointsEarned}',
                    highlight: true),
              _row('Thanh toán', order.paymentMethod?.label ?? '—'),
              _row('Trạng thái TT', order.paymentStatus.label),
            ],
          ),
        ),
        _refundNote(order),
        const SizedBox(height: 20),
        _ratingSection(order),
        if (order.status == OrderStatus.delivering) ...[
          ElevatedButton.icon(
            onPressed: _cancelling ? null : () => _confirmReceived(order),
            icon: _cancelling
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: Colors.white))
                : const Icon(Icons.check_circle_outline_rounded),
            label: const Text('Đã nhận hàng'),
            style: ElevatedButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
              backgroundColor: AppColors.success,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14)),
            ),
          ),
          const SizedBox(height: 12),
        ],
        if (order.status.isCancellable)
          OutlinedButton.icon(
            onPressed: _cancelling ? null : () => _confirmCancel(order),
            icon: _cancelling
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.cancel_outlined, color: AppColors.delivery),
            label: const Text('Huỷ đơn hàng',
                style: TextStyle(color: AppColors.delivery)),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
              side: const BorderSide(color: AppColors.delivery),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14)),
            ),
          ),
      ],
    );
  }

  /// Khách xác nhận yêu cầu hoàn tiền (đơn do POS huỷ).
  Future<void> _confirmRefundRequest(OrderModel order) async {
    setState(() => _cancelling = true);
    try {
      final raw = await ApiClient.I.post('/orders/refunds/${order.id}/confirm');
      final m = (raw is Map && raw['data'] is Map)
          ? raw['data'] as Map
          : (raw is Map ? raw : const {});
      if (m['needBank'] == true) {
        if (!mounted) return;
        final bank = await _askRefundBank(
          order,
          title: 'Tài khoản nhận hoàn tiền',
          confirmLabel: 'Xác nhận',
          intro: 'Nhập tài khoản để nhận hoàn tiền.',
        );
        if (bank == null) {
          if (mounted) setState(() => _cancelling = false);
          return;
        }
        await ApiClient.I.patch('/orders/refunds/${order.id}', data: bank);
      }
      ref.invalidate(orderDetailProvider(order.id));
      ref.invalidate(ordersProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content:
                Text('Đã xác nhận. Quán sẽ hoàn tiền về tài khoản của bạn.'),
            backgroundColor: AppColors.success,
          ),
        );
      }
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(e.message), backgroundColor: AppColors.delivery),
        );
      }
    } finally {
      if (mounted) setState(() => _cancelling = false);
    }
  }

  /// Ghi chú hoàn tiền: đang xử lý / bị từ chối (kèm lý do).
  Widget _refundNote(OrderModel order) {
    final st = order.refundStatus; // PENDING | COMPLETED | REJECTED | null
    if (st == null) return const SizedBox.shrink();

    if (st == 'REJECTED') {
      return Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.delivery.withOpacity(0.08),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.delivery.withOpacity(0.35)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.cancel_rounded, color: AppColors.delivery),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Yêu cầu hoàn tiền bị từ chối',
                        style: TextStyle(
                            fontWeight: FontWeight.w800,
                            color: AppColors.delivery)),
                    const SizedBox(height: 4),
                    Text(order.refundNote ?? 'Vui lòng liên hệ hỗ trợ.',
                        style: TextStyle(
                            fontSize: 13,
                            height: 1.4,
                            color: AppColors.textDark)),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (st == 'AWAITING_CONFIRM') {
      return Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.coffee.withOpacity(0.08),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.coffee.withOpacity(0.35)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.info_outline_rounded,
                      color: AppColors.coffee),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Đơn đã huỷ. Xác nhận để nhận hoàn '
                      '${Formatters.money(order.finalAmount)}.',
                      style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: AppColors.coffee),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _cancelling
                      ? null
                      : () => _confirmRefundRequest(order),
                  child: const Text('Xác nhận yêu cầu hoàn tiền'),
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (st == 'PENDING') {
      return Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.coffee.withOpacity(0.08),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.coffee.withOpacity(0.35)),
          ),
          child: Row(
            children: [
              const Icon(Icons.autorenew_rounded, color: AppColors.coffee),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Đang xử lý hoàn tiền ${Formatters.money(order.finalAmount)} '
                  'về tài khoản của bạn.',
                  style: const TextStyle(
                      fontWeight: FontWeight.w700, color: AppColors.coffee),
                ),
              ),
            ],
          ),
        ),
      );
    }

    // COMPLETED -> status đơn đã là REFUNDED, header đã hiện "Đã hoàn tiền".
    return const SizedBox.shrink();
  }

  /// #3 Đánh giá món — chỉ hiện khi đơn ĐÃ GIAO.
  Widget _ratingSection(OrderModel order) {
    if (order.status != OrderStatus.delivered || order.items.isEmpty) {
      return const SizedBox.shrink();
    }
    return Container(
      padding: const EdgeInsets.all(16),
      margin: const EdgeInsets.only(bottom: 20),
      decoration: BoxDecoration(
        color: AppColors.dark
            ? Colors.white.withOpacity(0.06)
            : Colors.white.withOpacity(0.55),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.star_rounded, color: Color(0xFFF5A623)),
              const SizedBox(width: 8),
              Text('Đánh giá món',
                  style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                      color: AppColors.textDark)),
            ],
          ),
          const SizedBox(height: 4),
          Text('Cảm ơn bạn! Đánh giá giúp quán phục vụ tốt hơn.',
              style: TextStyle(color: AppColors.textMuted, fontSize: 12)),
          const SizedBox(height: 8),
          for (final it in order.items)
            ProductReviewTile(
              productId: it.productId,
              productName: it.productName,
              orderId: order.id,
            ),
        ],
      ),
    );
  }

  // ─── Thẻ trạng thái kính (Liquid Glass trên iPhone, Soft Glass Android) ──

  Widget _statusHeader(OrderModel order) {
    final c = order.status.color;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        // Hai đốm "cực quang" màu trạng thái nằm SAU tấm kính -> kính có màu
        // để khúc xạ; đổi trạng thái thì đốm đổi màu mượt.
        Positioned(
          left: -18,
          top: -14,
          child: _AuroraBlob(color: c, size: 150),
        ),
        Positioned(
          right: -10,
          bottom: -22,
          child: _AuroraBlob(
              color: Color.lerp(c, const Color(0xFFF7A928), 0.45)!, size: 120),
        ),
        GlassPanel(
          tint: c,
          radius: 28,
          padding: const EdgeInsets.fromLTRB(16, 16, 18, 16),
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 520),
            switchInCurve: Curves.easeOutBack,
            switchOutCurve: Curves.easeIn,
            transitionBuilder: (child, anim) => FadeTransition(
              opacity: anim,
              child: SlideTransition(
                position: Tween<Offset>(
                        begin: const Offset(0, 0.25), end: Offset.zero)
                    .animate(anim),
                child: ScaleTransition(
                    scale: Tween<double>(begin: 0.92, end: 1).animate(anim),
                    child: child),
              ),
            ),
            child: Row(
              key: ValueKey(order.status),
              children: [
                _PulseHalo(
                  color: c,
                  active: _stageOf(order.status) >= 0 &&
                      order.status != OrderStatus.delivered,
                  child: GlassOrb(icon: order.status.icon, color: c, size: 56),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('ĐƠN #${order.id.substring(0, 8).toUpperCase()}',
                          style: TextStyle(
                              color: St.fg(0.6),
                              fontSize: 11.5,
                              letterSpacing: 1.2,
                              fontWeight: FontWeight.w700)),
                      const SizedBox(height: 2),
                      Text(order.status.label,
                          style: TextStyle(
                              color: St.fg(),
                              fontSize: 21,
                              fontWeight: FontWeight.w800)),
                      const SizedBox(height: 2),
                      Text(Formatters.dateTime(order.createdAt),
                          style: TextStyle(color: St.fg(0.6), fontSize: 12.5)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ─── Thanh tiến trình theo dõi đơn ───────────────────────────────────

  /// Quy ước "chặng": pending=0, confirmed=1, in_progress=2, ready=3,
  /// delivering=4, delivered=5; cancelled/refunded/unknown=-1.
  int _stageOf(OrderStatus s) {
    switch (s) {
      case OrderStatus.pending:
        return 0;
      case OrderStatus.confirmed:
        return 1;
      case OrderStatus.inProgress:
        return 2;
      case OrderStatus.ready:
        return 3;
      case OrderStatus.delivering:
        return 4;
      case OrderStatus.delivered:
        return 5;
      default:
        return -1;
    }
  }

  static const _trackSteps = <(OrderStatus, String)>[
    (OrderStatus.confirmed, 'Đã nhận'),
    (OrderStatus.inProgress, 'Đang pha'),
    (OrderStatus.ready, 'Sẵn sàng'),
    (OrderStatus.delivering, 'Đang giao'),
    (OrderStatus.delivered, 'Xong'),
  ];

  Widget _statusTracker(OrderModel order) {
    // Đơn huỷ / hoàn tiền: tấm kính đỏ, không hiện tiến trình.
    if (order.status == OrderStatus.cancelled ||
        order.status == OrderStatus.refunded) {
      final c = order.status.color;
      return GlassPanel(
        tint: c,
        radius: 22,
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            GlassOrb(icon: order.status.icon, color: c, size: 40),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                order.status == OrderStatus.refunded
                    ? 'Đơn đã được hoàn tiền'
                    : 'Đơn đã huỷ — liên hệ quán nếu cần hỗ trợ',
                style: TextStyle(color: St.fg(0.85), fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      );
    }

    final stage = _stageOf(order.status);
    final accent = order.status.color;

    return GlassPanel(
      radius: 24,
      padding: const EdgeInsets.fromLTRB(14, 16, 14, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 300),
            child: stage == 0
                ? Padding(
                    key: const ValueKey('wait'),
                    padding: const EdgeInsets.only(bottom: 14, left: 4),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: accent),
                        ),
                        const SizedBox(width: 10),
                        Text('Đang chờ quán xác nhận…',
                            style: TextStyle(
                                color: St.fg(0.7), fontWeight: FontWeight.w600)),
                      ],
                    ),
                  )
                : const SizedBox.shrink(key: ValueKey('none')),
          ),
          LayoutBuilder(builder: (context, box) {
            const orb = 38.0;
            final n = _trackSteps.length;
            final gap = (box.maxWidth - orb) / (n - 1);
            // Vị trí "giọt chất lỏng" chạy dọc rãnh: tới orb đang ở.
            final fill = stage <= 1 ? 0.0 : ((stage - 1) / (n - 1)).clamp(0.0, 1.0);
            return SizedBox(
              height: orb + 24,
              child: Stack(
                children: [
                  // Rãnh kính
                  Positioned(
                    left: orb / 2,
                    right: orb / 2,
                    top: orb / 2 - 3,
                    child: Container(
                      height: 6,
                      decoration: BoxDecoration(
                        color: St.fill(0.10),
                        borderRadius: BorderRadius.circular(3),
                        border: Border.all(color: St.line(0.10), width: 0.5),
                      ),
                    ),
                  ),
                  // Chất lỏng chảy tới chặng hiện tại
                  Positioned(
                    left: orb / 2,
                    top: orb / 2 - 3,
                    child: TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0, end: fill),
                      duration: const Duration(milliseconds: 900),
                      curve: Curves.easeInOutCubic,
                      builder: (_, v, __) => Container(
                        width: (box.maxWidth - orb) * v,
                        height: 6,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(3),
                          gradient: LinearGradient(colors: [
                            AppColors.success,
                            accent,
                          ]),
                          boxShadow: [
                            BoxShadow(
                                color: accent.withValues(alpha: 0.5),
                                blurRadius: 8),
                          ],
                        ),
                      ),
                    ),
                  ),
                  for (var i = 0; i < n; i++)
                    Positioned(
                      left: gap * i,
                      top: 0,
                      width: orb,
                      child: _trackerNode(i + 1, stage, orb),
                    ),
                  for (var i = 0; i < n; i++)
                    Positioned(
                      left: (gap * i + orb / 2 - 36)
                          .clamp(0.0, box.maxWidth - 72)
                          .toDouble(),
                      width: 72,
                      top: orb + 6,
                      child: Text(
                        _trackSteps[i].$2,
                        textAlign: i == 0
                            ? TextAlign.left
                            : i == n - 1
                                ? TextAlign.right
                                : TextAlign.center,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: stage == i + 1
                              ? FontWeight.w800
                              : FontWeight.w600,
                          color: stage >= i + 1 ? St.fg(0.9) : St.fg(0.4),
                        ),
                      ),
                    ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _trackerNode(int stepStage, int currentStage, double size) {
    final st = _trackSteps[stepStage - 1].$1;
    final isLast = stepStage == _trackSteps.length;
    final done =
        currentStage > stepStage || (isLast && currentStage >= stepStage);
    final current = !done && currentStage == stepStage;
    final reached = currentStage >= stepStage;
    final color = done ? AppColors.success : st.color;
    final orb = GlassOrb(
      icon: done ? Icons.check_rounded : st.icon,
      color: color,
      size: size,
      filled: reached,
    );
    return AnimatedScale(
      scale: current ? 1.08 : 1,
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeOutBack,
      child: current ? _PulseHalo(color: color, active: true, child: orb) : orb,
    );
  }

  /// Thẻ "Đơn hẹn giờ" — cho khách biết quán sẽ làm trước giờ hẹn.
  Widget _scheduledNote(OrderModel order) {
    final t = order.scheduledFor;
    if (t == null || order.status.isTerminal) return const SizedBox.shrink();
    final local = t.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    final label =
        '${two(local.hour)}:${two(local.minute)}, ${two(local.day)}/${two(local.month)}';
    final notStarted = order.status == OrderStatus.pending ||
        order.status == OrderStatus.confirmed;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.coffee.withOpacity(0.08),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.coffee.withOpacity(0.35)),
        ),
        child: Row(
          children: [
            const Icon(Icons.event_rounded, color: AppColors.coffee),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Đơn hẹn nhận lúc $label',
                      style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          color: AppColors.coffee)),
                  if (notStarted) ...[
                    const SizedBox(height: 2),
                    Text('Quán sẽ bắt đầu chuẩn bị trước giờ hẹn.',
                        style: TextStyle(
                            fontSize: 12.5, color: AppColors.textMuted)),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _itemRow(OrderItem item) {
    final name = item.productName.isEmpty ? 'Món đã ngừng bán' : item.productName;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: St.fill(0.07),
          border: Border.all(color: St.line(0.10)),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Ảnh món + số lượng (huy hiệu góc).
          Stack(
            clipBehavior: Clip.none,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: MenuImage(
                  url: item.imageUrl,
                  size: 52,
                  fallback: Container(
                    width: 52,
                    height: 52,
                    color: St.fill(0.08),
                    child: Icon(Icons.local_drink_rounded,
                        color: St.fg(0.6), size: 22),
                  ),
                ),
              ),
              Positioned(
                right: -6,
                top: -6,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: St.solid,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text('×${item.quantity}',
                      style: TextStyle(
                          color: St.onSolid,
                          fontSize: 11,
                          fontWeight: FontWeight.w800)),
                ),
              ),
            ],
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name,
                    style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: AppColors.textDark)),
                for (final op in item.options)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      '+ ${op.name}'
                      '${op.price > 0 ? ' (${Formatters.money(op.price)})' : ''}',
                      style:
                          TextStyle(fontSize: 12.5, color: AppColors.textMuted),
                    ),
                  ),
                const SizedBox(height: 3),
                Text(
                  '${Formatters.money(item.unitPrice)} × ${item.quantity}',
                  style: TextStyle(fontSize: 12, color: AppColors.textMuted),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(Formatters.money(item.lineTotal),
              style: const TextStyle(fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }

  Widget _row(String label, String value,
      {bool bold = false, bool highlight = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label,
              style: TextStyle(
                  color: bold ? AppColors.textDark : AppColors.textMuted,
                  fontWeight: bold ? FontWeight.w700 : FontWeight.w400)),
          Text(value,
              style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: bold ? 16 : 14,
                  color: highlight
                      ? AppColors.success
                      : (bold ? AppColors.coffee : AppColors.textDark))),
        ],
      ),
    );
  }
}

/// Đốm màu mờ phía sau tấm kính, đổi màu mượt khi trạng thái đổi.
class _AuroraBlob extends StatelessWidget {
  final Color color;
  final double size;
  const _AuroraBlob({required this.color, required this.size});

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 700),
        curve: Curves.easeOutCubic,
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(colors: [
            color.withValues(alpha: 0.55),
            color.withValues(alpha: 0),
          ]),
        ),
      ),
    );
  }
}

/// Vòng sáng "thở" quanh chặng đang diễn ra.
class _PulseHalo extends StatefulWidget {
  final Widget child;
  final Color color;
  final bool active;
  const _PulseHalo(
      {required this.child, required this.color, required this.active});

  @override
  State<_PulseHalo> createState() => _PulseHaloState();
}

class _PulseHaloState extends State<_PulseHalo>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1600));

  @override
  void initState() {
    super.initState();
    if (widget.active) _c.repeat();
  }

  @override
  void didUpdateWidget(_PulseHalo old) {
    super.didUpdateWidget(old);
    if (widget.active && !_c.isAnimating) _c.repeat();
    if (!widget.active && _c.isAnimating) _c.stop();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.active) return widget.child;
    return AnimatedBuilder(
      animation: _c,
      child: widget.child,
      builder: (context, child) {
        final t = Curves.easeOut.transform(_c.value);
        return DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: widget.color.withValues(alpha: 0.45 * (1 - t)),
                blurRadius: 4 + 10 * t,
                spreadRadius: 10 * t,
              ),
            ],
          ),
          child: child,
        );
      },
    );
  }
}
