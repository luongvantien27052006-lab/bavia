// lib/widgets/store_actions.dart
//
// Hàng nút Chỉ đường · Gọi quán · Zalo ở cuối các bài giới thiệu quán.
// Thông tin lấy từ lib/core/config/store_info.dart.

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/config/store_info.dart';
import 'stage.dart';

class StoreActions extends StatelessWidget {
  const StoreActions({super.key});

  Future<void> _open(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final items = <(IconData, String, Color, String)>[
      (Icons.directions_rounded, 'Chỉ đường', const Color(0xFFE0607A),
          StoreInfo.mapsUrl),
      if (StoreInfo.hotline.isNotEmpty)
        (Icons.call_rounded, 'Gọi quán', const Color(0xFF8DB43A),
            'tel:${StoreInfo.hotline}'),
      if (StoreInfo.zaloUrl.isNotEmpty)
        (Icons.chat_rounded, 'Zalo', const Color(0xFF3B82F6),
            StoreInfo.zaloUrl),
    ];
    return Row(
      children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) const SizedBox(width: 10),
          Expanded(child: _button(items[i])),
        ],
      ],
    );
  }

  Widget _button((IconData, String, Color, String) it) {
    final (icon, label, color, url) = it;
    return Material(
      color: color.withValues(alpha: 0.18),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: () => _open(url),
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(
            children: [
              Icon(icon, size: 22, color: St.tint(color, 0.3)),
              const SizedBox(height: 4),
              Text(label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      color: St.fg(0.9),
                      fontWeight: FontWeight.w700,
                      fontSize: 12.5)),
            ],
          ),
        ),
      ),
    );
  }
}
