// ==================================================================
//  FLUTTER APP  (package bavia)
//  Dat tai:  lib/widgets/product_card.dart
//  >> CHEP DE (thay file co san)
// ==================================================================

// lib/widgets/product_card.dart
//
// Thẻ sản phẩm trong lưới Menu: ảnh, tên, giá, nút thêm nhanh vào giỏ.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/theme/app_theme.dart';
import '../models/product.dart';
import '../providers/cart_provider.dart';
import '../providers/group_order_provider.dart';
import '../utils/formatters.dart';
import 'product_image.dart';
import 'favorite_button.dart';

class ProductCard extends ConsumerWidget {
  final Product product;
  final String? heroTag;
  final VoidCallback onTap;

  const ProductCard({super.key, required this.product, required this.onTap,
    this.heroTag,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final groupId = ref.watch(activeGroupProvider);
    final int qty = groupId != null
        ? ref.watch(groupRoomProvider(groupId)).maybeWhen(
            data: (room) => room.participants
                .expand((pp) => pp.items)
                .where((it) => it.productId == product.id)
                .fold<int>(0, (a, it) => a + it.quantity),
            orElse: () => 0,
          )
        : ref.watch(cartProvider.select(
            (items) => items
                .where((i) => i.product.id == product.id)
                .fold<int>(0, (a, i) => a + i.quantity),
          ));

    final dark = AppColors.dark;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: dark
              ? Colors.white.withOpacity(0.06)
              : Colors.white.withOpacity(0.60),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
              color: dark
                  ? Colors.white.withOpacity(0.12)
                  : Colors.white.withOpacity(0.70)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(dark ? 0.22 : 0.05),
              blurRadius: 12,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                AspectRatio(
                  aspectRatio: 1.2,
                  child: ProductImage(heroTag: heroTag, product: product),
                ),
                Positioned(
                  top: 8,
                  right: 8,
                  child: FavoriteButton(productId: product.id, size: 18),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    product.sizeLabel == null
                        ? product.name
                        : '${product.name} · ${product.sizeLabel}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                        color: AppColors.textDark),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    product.description,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        color: AppColors.textMuted, fontSize: 12),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Text(
                          Formatters.money(product.price),
                          style: const TextStyle(
                            color: AppColors.coffee,
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                          ),
                        ),
                      ),
                      _addButton(ref, qty),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _addButton(WidgetRef ref, int qty) {
    return InkWell(
      onTap: () async {
        if (product.hasOptions) {
          onTap();
          return;
        }
        final groupId = ref.read(activeGroupProvider);
        if (groupId != null) {
          try {
            await ref.read(groupOrderRepositoryProvider).addItem(
                  groupId,
                  productId: product.id,
                  quantity: 1,
                  options: const [],
                  unitPrice: product.price,
                  productName: product.name,
                );
            ref.invalidate(groupRoomProvider(groupId));
            ref.invalidate(activeGroupRoomProvider);
          } catch (_) {}
        } else {
          ref.read(cartProvider.notifier).add(product);
        }
      },
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: AppColors.coffee,
          borderRadius: BorderRadius.circular(10),
        ),
        child: qty > 0
            ? Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Text('$qty',
                    style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 14)),
              )
            : const Icon(Icons.add_rounded, color: Colors.white, size: 20),
      ),
    );
  }
}