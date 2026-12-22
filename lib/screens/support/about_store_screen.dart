// lib/screens/support/about_store_screen.dart
//
// Màn "Về Mọng Fruits": câu chuyện quán, cam kết, món nên thử, địa chỉ + chỉ đường.
// Thông tin liên hệ/địa chỉ/toạ độ lấy từ lib/core/config/store_info.dart.

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/config/store_info.dart';
import '../../widgets/stage.dart';

class AboutStoreScreen extends StatelessWidget {
  const AboutStoreScreen({super.key});

  static const _berry = Color(0xFFE0607A);
  static const _plum = Color(0xFF8E2A30);
  static const _mango = Color(0xFFF7A928);
  static const _lime = Color(0xFF8DB43A);

  static const _img = 'https://posapi-157-10-200-185.sslip.io/uploads/menu';
  static const _picks = [
    ('Mọng', 'Smoothie kem Thái signature', '$_img/mong-p1.jpg', _berry),
    ('Trà trái cây nhiệt đới', 'Xoài, kiwi, dưa hấu, chanh dây',
        '$_img/tra-trai-cay-nhiet-doi-p1.jpg', _mango),
    ('Trà đào cam sả', 'Đào giòn, cam vàng, sả thơm',
        '$_img/tra-dao-cam-sa-p1.jpg', Color(0xFFF26B3A)),
    ('Nước ép lựu', 'Lựu đỏ ép tươi 100%', '$_img/nuoc-ep-luu-p1.jpg', _plum),
  ];

  Future<void> _open(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return StageScaffold(
      title: 'Về Mọng Fruits',
      tint: _berry,
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          _hero(),
          const SizedBox(height: 18),
          _section('Câu chuyện của Mọng'),
          StageGlass(
            child: Text(
              'Mọng Fruits ra đời từ một ý nghĩ rất giản dị: ly trà trái cây ngon '
              'phải bắt đầu từ trái cây thật. Mỗi sáng, Mọng chọn trái cây tươi, '
              'gọt và cắt ngay tại quầy, rồi pha từng ly khi bạn gọi — để vị chua '
              'ngọt, mùi thơm và màu sắc đến tay bạn đúng như tự nhiên.\n\n'
              'Bên cạnh trà trái cây, Mọng còn có smoothie, nước ép, trà sữa, cà phê, '
              'trái cây gọt sẵn và đồ ăn vặt cho những buổi tụ tập ở Ecopark.',
              style: TextStyle(color: St.fg(0.86), fontSize: 14.5, height: 1.55),
            ),
          ),
          const SizedBox(height: 18),
          _section('Mọng cam kết'),
          Row(
            children: [
              Expanded(
                  child: _promise(Icons.eco_rounded, _lime, 'Trái cây\ntươi mỗi ngày')),
              const SizedBox(width: 10),
              Expanded(
                  child: _promise(Icons.local_drink_rounded, _mango, 'Pha ngay\nkhi bạn gọi')),
              const SizedBox(width: 10),
              Expanded(
                  child: _promise(Icons.loyalty_rounded, _berry, 'Tích điểm\nApp & tại quầy')),
            ],
          ),
          const SizedBox(height: 18),
          _section('Món nên thử'),
          SizedBox(
            height: 214,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _picks.length,
              separatorBuilder: (_, __) => const SizedBox(width: 12),
              itemBuilder: (_, i) => _pick(_picks[i]),
            ),
          ),
          const SizedBox(height: 18),
          _section('Ghé quán'),
          StageGlass(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _info(Icons.location_on_rounded, _berry, StoreInfo.address),
                if (StoreInfo.openingHours.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  _info(Icons.schedule_rounded, _mango, StoreInfo.openingHours),
                ],
                if (StoreInfo.hotline.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  _info(Icons.phone_rounded, _lime, StoreInfo.hotline),
                ],
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: _button(Icons.directions_rounded, 'Chỉ đường', _berry,
                          () => _open(StoreInfo.mapsUrl), filled: true),
                    ),
                    if (StoreInfo.hotline.isNotEmpty) ...[
                      const SizedBox(width: 10),
                      Expanded(
                        child: _button(Icons.call_rounded, 'Gọi quán', _lime,
                            () => _open('tel:${StoreInfo.hotline}')),
                      ),
                    ],
                    if (StoreInfo.zaloUrl.isNotEmpty) ...[
                      const SizedBox(width: 10),
                      Expanded(
                        child: _button(Icons.chat_rounded, 'Zalo',
                            const Color(0xFF0068FF), () => _open(StoreInfo.zaloUrl)),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
          if (StoreInfo.facebookUrl.isNotEmpty) ...[
            const SizedBox(height: 12),
            StageGlass(
              onTap: () => _open(StoreInfo.facebookUrl),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                children: [
                  const Icon(Icons.facebook_rounded, color: Color(0xFF1877F2)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text('Theo dõi fanpage để không lỡ sự kiện mới',
                        style: TextStyle(
                            color: St.fg(0.9), fontWeight: FontWeight.w600)),
                  ),
                  Icon(Icons.chevron_right_rounded, color: St.fg(0.5)),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _hero() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFE2485B), _plum, Color(0xFF5A1A2E)],
        ),
        boxShadow: [
          BoxShadow(
              color: _plum.withValues(alpha: 0.35),
              blurRadius: 24,
              offset: const Offset(0, 10)),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 76,
            height: 76,
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(22),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Image.asset('assets/icon/app_icon.png', fit: BoxFit.cover),
            ),
          ),
          const SizedBox(width: 16),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Mọng Fruits',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 26,
                        fontWeight: FontWeight.w800)),
                SizedBox(height: 2),
                Text('FRUIT & JUICE',
                    style: TextStyle(
                        color: Color(0xFFF6C9B8),
                        fontSize: 12,
                        letterSpacing: 3,
                        fontWeight: FontWeight.w700)),
                SizedBox(height: 8),
                Text('Trái cây tươi mỗi ngày,\npha ngay tại chỗ',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 14.5,
                        height: 1.35,
                        fontStyle: FontStyle.italic)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _section(String t) => Padding(
        padding: const EdgeInsets.only(left: 4, bottom: 10),
        child: Text(t,
            style: TextStyle(
                color: St.fg(), fontSize: 17, fontWeight: FontWeight.w800)),
      );

  Widget _promise(IconData icon, Color c, String text) {
    return StageGlass(
      radius: 20,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
      child: Column(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: c.withValues(alpha: 0.2),
            ),
            child: Icon(icon, color: St.tint(c, 0.3)),
          ),
          const SizedBox(height: 8),
          Text(text,
              textAlign: TextAlign.center,
              style: TextStyle(
                  color: St.fg(0.88),
                  fontSize: 12.5,
                  height: 1.3,
                  fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }

  Widget _pick((String, String, String, Color) p) {
    final (name, desc, url, color) = p;
    return Container(
      width: 150,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        color: color.withValues(alpha: 0.16),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      padding: const EdgeInsets.all(8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: CachedNetworkImage(
              imageUrl: url,
              width: 134,
              height: 120,
              fit: BoxFit.cover,
              errorWidget: (_, __, ___) => Container(
                  width: 134, height: 120, color: color.withValues(alpha: 0.2)),
            ),
          ),
          const SizedBox(height: 8),
          Text(name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  color: St.fg(), fontSize: 13.5, fontWeight: FontWeight.w800)),
          const SizedBox(height: 2),
          Text(desc,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: St.fg(0.65), fontSize: 11.5, height: 1.3)),
        ],
      ),
    );
  }

  Widget _info(IconData icon, Color c, String text) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: St.tint(c, 0.3)),
          const SizedBox(width: 10),
          Expanded(
            child: Text(text,
                style: TextStyle(color: St.fg(0.9), fontSize: 14, height: 1.4)),
          ),
        ],
      );

  Widget _button(IconData icon, String label, Color c, VoidCallback onTap,
      {bool filled = false}) {
    return Material(
      color: filled ? c : c.withValues(alpha: 0.16),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 11),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 18, color: filled ? Colors.white : St.tint(c, 0.3)),
              const SizedBox(width: 6),
              Flexible(
                child: Text(label,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        color: filled ? Colors.white : St.fg(0.9),
                        fontWeight: FontWeight.w700,
                        fontSize: 13)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
