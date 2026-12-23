// ============================================================
//  FLUTTER — lib/widgets/promo_strip.dart
//  Chú thích khuyến mại trà trái cây (Mua 1 tặng 1 / Cốc thứ 2 9K):
//   - PromoCampaignStrip: chương trình đang chạy (Thực đơn, trang món).
//   - CartPromoStrip: giỏ đang được giảm bao nhiêu / còn thiếu mấy ly.
// ============================================================

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/product.dart';
import '../providers/cart_provider.dart';
import '../providers/checkout_provider.dart';
import '../utils/formatters.dart';
import 'stage.dart';

const Color _promoColor = Color(0xFFFF8A1F);

class PromoStrip extends StatelessWidget {
  final String title;
  final String text;
  final String? trailing;
  final String? actionLabel;
  final VoidCallback? onAction;

  const PromoStrip({
    super.key,
    required this.title,
    required this.text,
    this.trailing,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return StageGlass(
      highlight: _promoColor,
      radius: 16,
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.redeem_rounded, color: St.fg(), size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: TextStyle(
                        color: St.fg(), fontWeight: FontWeight.w800)),
                const SizedBox(height: 3),
                Text(text,
                    style: TextStyle(
                        color: St.fg(0.75), fontSize: 12.5, height: 1.4)),
                if (actionLabel != null && onAction != null) ...[
                  const SizedBox(height: 10),
                  StageButton(
                    label: actionLabel!,
                    icon: Icons.add_rounded,
                    expand: false,
                    white: true,
                    onTap: onAction,
                  ),
                ],
              ],
            ),
          ),
          if (trailing != null) ...[
            const SizedBox(width: 10),
            Text(trailing!,
                style: const TextStyle(
                    color: Color(0xFF4ADE80), fontWeight: FontWeight.w800)),
          ],
        ],
      ),
    );
  }
}

/// Chương trình đang chạy. [product]: chỉ hiện nếu món được áp dụng.
/// [category]: chỉ hiện ở danh mục được áp dụng (null = luôn hiện).
class PromoCampaignStrip extends ConsumerWidget {
  final Product? product;
  final String? category;
  final EdgeInsets margin;

  const PromoCampaignStrip({
    super.key,
    this.product,
    this.category,
    this.margin = EdgeInsets.zero,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.watch(promoCampaignProvider).valueOrNull;
    final p = product;
    if (c == null ||
        !c.isRunning ||
        (category != null && category != c.category) ||
        (p != null && !c.covers(p.category, p.price))) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: margin,
      child: PromoStrip(title: c.label, text: c.rule),
    );
  }
}

/// Khuyến mại của giỏ: đang được giảm, hoặc còn thiếu mấy ly (kèm nút thêm).
class CartPromoStrip extends ConsumerWidget {
  final EdgeInsets margin;
  const CartPromoStrip({super.key, this.margin = EdgeInsets.zero});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(cartPromoProvider);
    if (async.hasError && !async.isLoading) {
      final c = ref.watch(promoCampaignProvider).valueOrNull;
      if (c == null || !c.isRunning) return const SizedBox.shrink();
      return Padding(
        padding: margin,
        child: PromoStrip(
          title: c.label,
          text: 'Chưa tải được mức giảm. Nếu đơn đủ điều kiện, số tiền vẫn '
              'được trừ khi đặt hàng.',
          actionLabel: 'Tải lại',
          onAction: () => ref.invalidate(cartPromoProvider),
        ),
      );
    }
    final info = async.valueOrNull;
    if (info == null) return const SizedBox.shrink();

    // Đang tính lại: giữ dòng cũ để màn hình không nhấp nháy.
    final applied = ref.watch(appliedPromoProvider) ??
        (async.isLoading ? info.promo : null);
    final checkout = ref.watch(checkoutProvider);
    final hint = info.hint;
    final cart = ref.watch(cartProvider);
    final match = cart.where((i) => i.product.id == info.addProductId);
    final Product? addProduct = match.isEmpty ? null : match.first.product;

    final String text;
    if (applied != null) {
      final voucherNote = checkout.hasVoucher
          ? 'Lợi hơn mã ${checkout.appliedCode} nên đơn dùng khuyến mại này, '
              'mã được giữ lại cho lần sau.'
          : 'Đã trừ vào tổng tiền. Không cộng dồn với mã giảm giá.';
      text = hint == null ? voucherNote : '$voucherNote $hint';
    } else if (info.promo != null) {
      // Mã giảm giá đang dùng lợi hơn khuyến mại.
      return const SizedBox.shrink();
    } else if (hint != null) {
      text = hint;
    } else {
      return const SizedBox.shrink();
    }

    return Padding(
      padding: margin,
      child: PromoStrip(
        title: applied != null
            ? '${applied.label} (${applied.cups} ly)'
            : (info.campaign?.label ?? 'Khuyến mại'),
        text: text,
        trailing:
            applied == null ? null : '−${Formatters.money(applied.discount)}',
        actionLabel: addProduct == null || hint == null
            ? null
            : 'Thêm 1 ${addProduct.name}',
        onAction: addProduct == null
            ? null
            : () => ref.read(cartProvider.notifier).add(addProduct),
      ),
    );
  }
}
