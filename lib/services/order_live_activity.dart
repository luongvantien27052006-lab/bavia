// lib/services/order_live_activity.dart
//
// Timeline đơn hàng trên Dynamic Island / màn khoá (iOS Live Activity) và
// Live Update (Android): Android 16+ hiện chip thanh trạng thái / màn khoá /
// Hyper Island (Xiaomi HyperOS 3.1+); Android cũ là thông báo cố định có tiến trình.
//
// - syncOrders(): gọi mỗi khi danh sách đơn tải lại -> tự bật / cập nhật / kết
//   thúc activity cho khớp trạng thái đơn đang xử lý.
// - iOS: khi app đã đóng, SERVER cập nhật qua APNs bằng layout app gửi sẵn.
// - Android: khi app đã đóng, server gửi FCM data -> handleRemote() vẽ lại.
// - Máy không hỗ trợ / lỗi plugin -> im lặng, thông báo thường vẫn chạy.

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:live_activity_kit/live_activity_kit.dart';
import 'package:mong_live_update/mong_live_update.dart';

import '../core/network/api_client.dart';
import '../models/order_model.dart';

class _Step {
  final double progress;
  final String label; // tiêu đề lớn
  final String short; // chữ ngắn cạnh Dynamic Island
  final String sub; // dòng phụ màn khoá
  final String icon; // tên icon trong bộ Mọng (assets/live/<icon>.png, ic_live_<icon>)
  const _Step(this.progress, this.label, this.short, this.sub, this.icon);

  String get asset => _iconAsset(icon);
}

/// Bộ icon timeline tự vẽ (huy hiệu màu) — dùng cho Dynamic Island / màn khoá.
String _iconAsset(String icon) => 'assets/live/$icon.png';
const _allIcons = [
  'pending', 'confirmed', 'preparing', 'ready', 'delivering', 'delivered',
  'cancelled',
];

const _steps = <String, _Step>{
  // Bật ngay khi vừa đặt (lúc app còn mở) -> đăng ký với server sớm, nên khi
  // khách thoát app, các trạng thái sau vẫn tự cập nhật.
  'PENDING': _Step(0.08, 'Chờ quán xác nhận', 'Chờ quán',
      'Quán sẽ xác nhận đơn trong giây lát', 'pending'),
  'CONFIRMED': _Step(0.2, 'Đã xác nhận', 'Đã nhận', 'Quán đã nhận đơn của bạn',
      'confirmed'),
  'IN_PROGRESS': _Step(0.45, 'Đang pha chế', 'Đang pha',
      'Đồ uống của bạn đang được chuẩn bị', 'preparing'),
  'READY': _Step(0.7, 'Đã sẵn sàng', 'Sẵn sàng', 'Đơn đã pha xong', 'ready'),
  'DELIVERING': _Step(0.88, 'Đang giao', 'Đang giao',
      'Shipper đang trên đường tới bạn', 'delivering'),
  'DELIVERED': _Step(1.0, 'Hoàn thành', 'Xong',
      'Cảm ơn bạn đã chọn Mọng Fruits!', 'delivered'),
  'CANCELLED': _Step(0, 'Đơn đã huỷ', 'Đã huỷ',
      'Liên hệ quán nếu cần hỗ trợ', 'cancelled'),
};

const _active = {'PENDING', 'CONFIRMED', 'IN_PROGRESS', 'READY', 'DELIVERING'};
const _terminal = {'DELIVERED', 'CANCELLED'};

const _brand = Color(0xFFE0607A);
const _ok = Color(0xFF2E9E5B);
const _bad = Color(0xFFD64545);

// Bảng màu "Liquid Glass" — khớp bộ icon kính assets/live/*.png.
const _tone = <String, Color>{
  'PENDING': Color(0xFFF7A928),
  'CONFIRMED': Color(0xFF5B9BFF),
  'IN_PROGRESS': Color(0xFFFF7A95),
  'READY': Color(0xFF9BD14A),
  'DELIVERING': Color(0xFFFF8A57),
  'DELIVERED': Color(0xFF3FCB7E),
  'CANCELLED': Color(0xFFFF6B6B),
};
const _glassTint = Color(0x8C3A1424); // tím mận trong suốt ~55% -> lộ kính hệ thống
const _glassFill = Color(0x1FFFFFFF); // lòng viên kính
const _glassLine = Color(0x40FFFFFF); // viền / rãnh kính
const _glassText = Color(0x73FFFFFF); // chữ chặng chưa tới

const _stageNames = ['Nhận', 'Pha', 'Sẵn sàng', 'Giao', 'Xong'];
const _stageIndex = <String, int>{
  'PENDING': -1,
  'CONFIRMED': 0,
  'IN_PROGRESS': 1,
  'READY': 2,
  'DELIVERING': 3,
  'DELIVERED': 4,
};

class OrderLiveActivity {
  OrderLiveActivity._();
  static final OrderLiveActivity instance = OrderLiveActivity._();

  /// activityId -> trạng thái đang hiển thị (trong phiên hiện tại).
  final Map<String, String> _shown = {};
  bool? _supported;
  StreamSubscription<dynamic>? _tokenSub;
  Future<void> _queue = Future.value();

  static String _laId(String orderId) => 'order-$orderId';
  static String _code(String orderId) {
    final hex = orderId.replaceAll('-', '');
    return hex.substring(0, hex.length < 8 ? hex.length : 8).toUpperCase();
  }

  /// OrderStatus.inProgress -> 'IN_PROGRESS'
  static String _api(OrderStatus s) => s.name
      .replaceAllMapped(RegExp(r'[A-Z]'), (m) => '_${m[0]}')
      .toUpperCase();

  bool get _isIOS => defaultTargetPlatform == TargetPlatform.iOS;

  Future<bool> _isSupported() async {
    if (kIsWeb) return false;
    if (_supported != null) return _supported!;
    try {
      if (_isIOS) {
        final s = await LiveActivity.support();
        _supported = s.canStart;
      } else {
        // Android: tự vẽ thông báo chuẩn Live Update (plugin mong_live_update).
        final st = await MongLiveUpdate.status();
        _supported = st['notificationsEnabled'] == true;
        // Chưa bật thông báo thì lần sau kiểm tra lại (khách có thể bật sau).
        if (_supported == false) {
          _supported = null;
          return false;
        }
      }
    } catch (_) {
      _supported = false;
    }
    return _supported!;
  }

  // ─────────────────────────── Layout ───────────────────────────

  /// [preload] = kèm (vô hình) mọi icon trạng thái để app chép sẵn vào App
  /// Group ngay lần đầu -> các trạng thái server đẩy về sau (lúc app đã đóng)
  /// vẫn có icon. Chỉ dùng cho show/update từ app, không gửi lên server.
  ///
  /// Giao diện "Liquid Glass": nền màn khoá là lớp tím mận TRONG SUỐT nên iOS
  /// giữ vật liệu kính của hệ thống (iOS 26 = Liquid Glass) và làm mờ hình nền
  /// phía sau; chữ trắng, các mảng thông tin là "viên kính" viền sáng.
  LiveActivityLayout _layout(String orderId, String status,
      {bool preload = false, bool compact = false}) {
    final s = _steps[status]!;
    final color = _tone[status] ?? _brand;
    final showProgress = status != 'CANCELLED';
    final code = _code(orderId);
    final pct = (s.progress * 100).round();
    final stage = _stageIndex[status] ?? -1;

    LANode ring(double size, double line, double font) => LA.circularProgress(
          showProgress ? s.progress : 1,
          size: size,
          lineWidth: line,
          tint: color,
          trackColor: _glassLine,
          center: LA.text(showProgress ? '$pct%' : '×',
              size: font, weight: FontWeight.bold),
        );

    // Dải 5 chặng: đã qua = màu trạng thái, đang ở = trắng, chưa tới = kính mờ.
    LANode steps() => LA.row([
          for (var i = 0; i < _stageNames.length; i++)
            LA.text(_stageNames[i],
                size: 11,
                weight: i == stage ? FontWeight.bold : FontWeight.w500,
                color: i < stage
                    ? color
                    : i == stage
                        ? null
                        : _glassText),
        ], distribution: LADistribution.spaceBetween);

    return LiveActivityLayout(
      theme: const LATheme(
          background: _glassTint, tint: _brand, foreground: Colors.white),
      // Dynamic Island (nền đen): huy hiệu kính + chữ màu trạng thái.
      compactLeading: LA.asset(s.asset, width: 24, height: 24, cornerRadius: 7),
      compactTrailing:
          LA.text(s.short, size: 13, weight: FontWeight.w700, color: color),
      minimal: LA.asset(s.asset, width: 22, height: 22, cornerRadius: 7),
      expandedLeading: LA.padding(
          LA.asset(s.asset, width: 52, height: 52, cornerRadius: 15),
          top: 4,
          left: 4),
      expandedTrailing: LA.padding(ring(44, 4, 11), top: 4, right: 4),
      expandedCenter:
          LA.text('Mọng · #$code', size: 13, weight: FontWeight.w600, opacity: 0.75),
      expandedBottom: LA.column([
        LA.text(s.label, size: 18, weight: FontWeight.bold),
        if (showProgress)
          LA.progress(s.progress,
              tint: color, trackColor: _glassLine, height: 6, cornerRadius: 3),
      ], spacing: 6),
      // Màn khoá: huy hiệu kính + chữ trắng + vòng tiến trình, dưới là viên
      // kính chứa dải chặng.
      lockScreen: LA.column([
        LA.row([
          LA.asset(s.asset, width: 50, height: 50, cornerRadius: 15),
          LA.column([
            LA.text('MỌNG FRUITS · #$code',
                size: 11, weight: FontWeight.w700, opacity: 0.65),
            LA.text(s.label, size: 20, weight: FontWeight.bold, maxLines: 1),
            LA.text(s.sub, size: 12.5, opacity: 0.8, maxLines: 1),
          ], spacing: 1),
          LA.spacer(),
          ring(46, 5, 12),
          if (preload)
            LA.row([
              for (final i in _allIcons)
                LA.asset(_iconAsset(i), width: 0.5, height: 0.5),
            ], spacing: 0),
        ], spacing: 12),
        if (showProgress)
          LA.container(
            background: _glassFill,
            borderColor: _glassLine,
            borderWidth: 1,
            cornerRadius: 14,
            padding: const LAInsets.symmetric(horizontal: 12, vertical: 8),
            child: LA.column([
              LA.progress(s.progress,
                  tint: color, trackColor: _glassLine, height: 6,
                  cornerRadius: 3),
              if (!compact) steps(),
            ], spacing: 6),
          ),
      ], spacing: 10),
    );
  }

  /// Layout sẵn cho mọi trạng thái (server dùng để cập nhật khi app đã đóng).
  /// ActivityKit giới hạn 4 KB / content-state (server nhận tối đa 3800 byte):
  /// layout nào quá cỡ thì bỏ dải chặng cho gọn.
  Map<String, String> _allPayloads(String orderId) {
    String enc(String st, {bool compact = false}) =>
        jsonEncode(_layout(orderId, st, compact: compact).toJson());
    return {
      for (final st in _steps.keys)
        st: () {
          final full = enc(st);
          return utf8.encode(full).length <= 3600 ? full : enc(st, compact: true);
        }(),
    };
  }

  // ─────────────────────────── Đồng bộ ───────────────────────────

  /// Gọi mỗi khi danh sách đơn tải lại.
  Future<void> syncOrders(List<OrderModel> orders) =>
      _enqueue(() => _sync(orders));

  Future<void> _sync(List<OrderModel> orders) async {
    if (!await _isSupported()) return;
    _listenTokens();

    final activeIds = <String>{};
    for (final o in orders) {
      final st = _api(o.status);
      if (!_active.contains(st)) continue;
      // Đơn hẹn giờ còn xa: chưa bật (Live Activity tối đa ~8 giờ).
      final sf = o.scheduledFor;
      if (sf != null &&
          sf.toLocal().isAfter(DateTime.now().add(const Duration(hours: 1)))) {
        continue;
      }
      activeIds.add(o.id);
      await _apply(o.id, st);
    }

    // Đơn đang hiển thị nhưng không còn xử lý -> khung kết thúc / tắt.
    for (final laId in _shown.keys.toList()) {
      final orderId = laId.substring('order-'.length);
      if (activeIds.contains(orderId)) continue;
      OrderModel? o;
      for (final x in orders) {
        if (x.id == orderId) {
          o = x;
          break;
        }
      }
      final st = o == null ? null : _api(o.status);
      await _apply(orderId,
          (st == 'DELIVERED') ? 'DELIVERED' : 'CANCELLED',
          silentEnd: st != 'DELIVERED' && st != 'CANCELLED' && st != 'REFUNDED');
    }
  }

  /// Android: FCM data khi app ở nền/đã đóng.
  Future<void> handleRemote(Map<String, dynamic> data) async {
    final orderId = data['orderId']?.toString();
    var status = data['status']?.toString();
    if (orderId == null || status == null) return;
    if (status == 'REFUNDED') status = 'CANCELLED';
    if (!_steps.containsKey(status)) return;
    final st = status;
    await _enqueue(() async {
      if (!await _isSupported()) return;
      await _apply(orderId, st, fromRemote: true);
    });
  }

  /// Đăng xuất: tắt hết.
  Future<void> endAll() async {
    _shown.clear();
    try {
      if (_isIOS) {
        await LiveActivity.endAll(immediate: true);
      } else {
        await MongLiveUpdate.cancelAll();
      }
    } catch (_) {}
  }

  // ─────────────────────────── Lõi ───────────────────────────

  Future<void> _enqueue(Future<void> Function() job) {
    // Chạy tuần tự, tránh 2 lần show() cùng lúc cho 1 đơn.
    final next = _queue.then((_) => job()).catchError((Object e) {
      debugPrint('LiveActivity lỗi: $e');
    });
    _queue = next;
    return next;
  }

  Future<void> _apply(String orderId, String status,
      {bool silentEnd = false, bool fromRemote = false}) async {
    final id = _laId(orderId);
    if (_shown[id] == status) return;
    if (!_isIOS) {
      return _applyAndroid(orderId, status,
          silentEnd: silentEnd, fromRemote: fromRemote);
    }
    final l = _layout(orderId, status, preload: true);

    bool running = _shown.containsKey(id);
    if (!running) {
      try {
        running = await LiveActivity.isRunning(id);
      } catch (_) {}
    }

    if (_terminal.contains(status)) {
      _shown.remove(id);
      if (silentEnd) {
        if (running) {
          await LiveActivity.end(
              id: id, policy: const LiveActivityEndPolicy.immediate());
        }
        return;
      }
      // Android sau khi app bị đóng: plugin mất trạng thái -> vẽ lại rồi kết thúc
      // để không còn sót thông báo ongoing cũ.
      if (!running && !_isIOS) {
        await _show(id, l, push: false);
      } else if (!running) {
        return;
      }
      await LiveActivity.end(
        id: id,
        lockScreen: l.lockScreen,
        policy: LiveActivityEndPolicy.after(
            DateTime.now().add(const Duration(minutes: 30))),
      );
      return;
    }

    if (running) {
      await LiveActivity.update(
        id: id,
        lockScreen: l.lockScreen,
        compactLeading: l.compactLeading,
        compactTrailing: l.compactTrailing,
        minimal: l.minimal,
        expandedLeading: l.expandedLeading,
        expandedTrailing: l.expandedTrailing,
        expandedCenter: l.expandedCenter,
        expandedBottom: l.expandedBottom,
      );
    } else {
      await _show(id, l, push: _isIOS);
      // Android: đăng ký ngay (không có push token). iOS: đăng ký khi có token.
      if (!_isIOS) unawaited(_register(orderId));
    }
    _shown[id] = status;
  }

  /// Android: thông báo chuẩn (không giao diện tự chế, không tô nền) để
  /// Android 16 nâng thành Live Update -> hiện trên Hyper Island / chip.
  Future<void> _applyAndroid(String orderId, String status,
      {bool silentEnd = false, bool fromRemote = false}) async {
    final id = _laId(orderId);
    final s = _steps[status]!;
    final code = _code(orderId);
    final firstTime = !_shown.containsKey(id);

    if (_terminal.contains(status)) {
      _shown.remove(id);
      if (silentEnd) {
        await MongLiveUpdate.cancel(id);
        return;
      }
      await MongLiveUpdate.show(
        id: id,
        title: s.label,
        text: s.sub,
        subText: 'Mọng Fruits · Đơn #$code',
        progress: status == 'DELIVERED' ? 100 : -1,
        icon: s.icon,
        ongoing: false,
        // Tin FCM đã được receiver native vẽ + rung/chuông ngay -> ở đây im lặng.
        alert: false,
        color: (status == 'DELIVERED' ? _ok : _bad).toARGB32(),
        timeoutMs: const Duration(minutes: 30).inMilliseconds,
      );
      return;
    }

    await MongLiveUpdate.show(
      id: id,
      title: s.label,
      text: s.sub,
      subText: 'Mọng Fruits · Đơn #$code',
      shortText: s.short,
      progress: (s.progress * 100).round(),
      points: const [20, 45, 70, 88],
      icon: s.icon,
      ongoing: true,
      // Tin FCM (fromRemote) đã được receiver native vẽ + rung/chuông ngay lúc
      // nhận; phía Dart chỉ vẽ lại cho chắc, không kêu lần 2.
      alert: false,
      color: _brand.toARGB32(),
    );
    _shown[id] = status;
    // Báo server: đơn này có Live Update -> lần sau gửi dữ liệu để tự cập nhật.
    if (firstTime && !fromRemote) unawaited(_register(orderId));
  }

  Future<void> _show(String id, LiveActivityLayout l, {required bool push}) async {
    await LiveActivity.show(
      id: id,
      theme: l.theme,
      lockScreen: l.lockScreen,
      compactLeading: l.compactLeading,
      compactTrailing: l.compactTrailing,
      minimal: l.minimal,
      expandedLeading: l.expandedLeading,
      expandedTrailing: l.expandedTrailing,
      expandedCenter: l.expandedCenter,
      expandedBottom: l.expandedBottom,
      enablePush: push,
      relevanceScore: 80,
    );
  }

  void _listenTokens() {
    if (!_isIOS || _tokenSub != null) return;
    try {
      _tokenSub = LiveActivity.pushTokens.listen((t) {
        final id = t.id;
        if (!id.startsWith('order-')) return;
        // Token có thể đổi -> luôn gửi bản mới nhất.
        _register(id.substring('order-'.length), pushToken: t.token);
      });
    } catch (e) {
      debugPrint('LiveActivity pushTokens lỗi: $e');
    }
  }

  Future<void> _register(String orderId, {String? pushToken}) async {
    try {
      await ApiClient.I.post('/push/live-activity/$orderId', data: {
        'platform': _isIOS ? 'ios' : 'android',
        if (pushToken != null) 'pushToken': pushToken,
        if (_isIOS) 'layouts': _allPayloads(orderId),
      });
    } catch (e) {
      debugPrint('Đăng ký Live Activity lỗi: $e');
    }
  }
}
