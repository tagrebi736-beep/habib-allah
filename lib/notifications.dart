import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;
import 'prayer.dart';

// نص الجملة تحت كل صلاة (نفس عبارات التصاميم)
const _tagline = {
  'fajr': 'افتح يومك بنور الصلاة، واجعل أول لقاء لك مع الله.',
  'dhuhr': 'أقم الصلاة.. فهي عماد دينك وسبب لطمأنينتك.',
  'asr': 'أقم الصلاة.. فهي نور قلبك في وسط يومك.',
  'maghrib': 'أقم الصلاة.. فهي راحةُ القلب ونور الحياة.',
  'isha': 'أقم الصلاة.. فهي سكينة لروحك في ليلك.',
};

/// مفتاح التنقل العام (يُربط بـ MaterialApp) لفتح شاشة الصلاة من الإشعار
final navKey = GlobalKey<NavigatorState>();

/// نمط الإشعار: 0 = إشعار صغير، 1 = تنبيه (يطلع فوق الشاشة بالصورة)، 2 = شاشة كاملة
final notifMode = ValueNotifier<int>(1);

const notifModeNames = ['إشعار صغير', 'تنبيه', 'شاشة كاملة'];
const notifModeHints = [
  'إشعار هادئ بنص فقط',
  'يطلع فوق الشاشة مع الصورة الكاملة',
  'يفتح شاشة الصلاة كاملة ويشغّل الأذان',
];

final _plugin = FlutterLocalNotificationsPlugin();
final Map<String, Uint8List> _imgs = {};
Timer? _debounce;
Timer? _tick;
String _lastDay = '';
final Set<String> _played = {};

Future<void> loadNotifMode() async {
  final p = await SharedPreferences.getInstance();
  final m = p.getInt('notif_mode') ?? 1;
  notifMode.value = (m >= 0 && m <= 2) ? m : 1;
}

Future<void> _saveNotifMode(int m) async {
  notifMode.value = m;
  final p = await SharedPreferences.getInstance();
  await p.setInt('notif_mode', m);
}

void chooseNotifMode(BuildContext context) {
  showModalBottomSheet<void>(
    context: context,
    builder: (ctx) => Directionality(
      textDirection: TextDirection.rtl,
      child: SafeArea(
        child: ValueListenableBuilder<int>(
          valueListenable: notifMode,
          builder: (c, cur, _) => Column(mainAxisSize: MainAxisSize.min, children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 16, 16, 4),
              child: Text('نمط إشعار الصلاة',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            ),
            for (var i = 0; i < 3; i++)
              ListTile(
                title: Text(notifModeNames[i]),
                subtitle: Text(notifModeHints[i]),
                trailing: cur == i ? const Icon(Icons.check) : null,
                onTap: () {
                  _saveNotifMode(i);
                  Navigator.pop(ctx);
                },
              ),
          ]),
        ),
      ),
    ),
  );
}

Future<Uint8List?> _img(String key) async {
  if (_imgs.containsKey(key)) return _imgs[key];
  try {
    final d = await rootBundle.load('assets/notif/$key.jpg');
    return _imgs[key] = d.buffer.asUint8List();
  } catch (_) {
    return null;
  }
}

void _openFull(String key) {
  navKey.currentState?.push(MaterialPageRoute(
      builder: (_) => FullPrayerScreen(key), fullscreenDialog: true));
}

Future<void> initNotifications() async {
  tzdata.initializeTimeZones();
  await _plugin.initialize(
    const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher')),
    onDidReceiveNotificationResponse: (r) {
      final p = r.payload;
      if (p != null && p.isNotEmpty) _openFull(p);
    },
  );
  final a = _plugin.resolvePlatformSpecificImplementation<
      AndroidFlutterLocalNotificationsPlugin>();
  await a?.requestNotificationsPermission();
  try {
    await a?.requestExactAlarmsPermission();
  } catch (_) {}
  // إذا انفتح التطبيق من إشعار وهو مغلق
  try {
    final d = await _plugin.getNotificationAppLaunchDetails();
    final p = d?.notificationResponse?.payload;
    if ((d?.didNotificationLaunchApp ?? false) && p != null && p.isNotEmpty) {
      Future.delayed(const Duration(milliseconds: 800), () => _openFull(p));
    }
  } catch (_) {}
}

AndroidNotificationDetails _details(
    int mode, String title, String body, Uint8List? img) {
  if (mode == 0) {
    return const AndroidNotificationDetails(
      'prayer_small',
      'أوقات الصلاة (صغير)',
      channelDescription: 'إشعار هادئ عند دخول وقت الصلاة',
      importance: Importance.defaultImportance,
      priority: Priority.defaultPriority,
    );
  }
  final full = mode == 2;
  return AndroidNotificationDetails(
    full ? 'prayer_full' : 'prayer_alert',
    full ? 'أوقات الصلاة (شاشة كاملة)' : 'أوقات الصلاة (تنبيه)',
    channelDescription: 'تنبيه عند دخول وقت الصلاة',
    importance: Importance.max,
    priority: Priority.high,
    category: AndroidNotificationCategory.alarm,
    fullScreenIntent: full,
    styleInformation: img == null
        ? null
        : BigPictureStyleInformation(ByteArrayAndroidBitmap(img),
            contentTitle: title, summaryText: body, hideExpandedLargeIcon: true),
  );
}

Future<void> _schedule(int id, String title, String body, tz.TZDateTime when,
    NotificationDetails details, String? payload) async {
  Future<void> go(AndroidScheduleMode m) => _plugin.zonedSchedule(
      id, title, body, when, details,
      payload: payload,
      androidScheduleMode: m,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime);
  try {
    await go(AndroidScheduleMode.exactAllowWhileIdle);
  } catch (_) {
    // إذا ما انمنح إذن المنبه الدقيق نرجع للجدولة العادية
    await go(AndroidScheduleMode.inexactAllowWhileIdle);
  }
}

/// يجدول إشعارات الصلوات الخمس لـ 3 أيام قادمة حسب المحافظة والتصحيحات والنمط المختار
Future<void> rescheduleNotifications() async {
  try {
    await _plugin.cancelAll();
    final s = prayerSettings.value;
    final mode = notifMode.value;
    final now = iraqNow();
    final loc = tz.getLocation('Asia/Baghdad');
    final nowTz = tz.TZDateTime.now(loc);
    var id = 0;
    for (var d = 0; d < 3; d++) {
      final day =
          DateTime.utc(now.year, now.month, now.day).add(Duration(days: d));
      for (final e in prayersFor(day, s.gov, s.offsetsFor(s.gov))) {
        if (e.key == 'sunrise') continue;
        final when = tz.TZDateTime(
            loc, e.time.year, e.time.month, e.time.day, e.time.hour, e.time.minute);
        if (!when.isAfter(nowTz)) continue;
        final name = prayerName('ar', e.key);
        final title = 'صلاة $name في الساعة ${fmtTime(e.time, 'ar')}';
        final body = _tagline[e.key] ?? '';
        final img = mode == 0 ? null : await _img(e.key);
        final details =
            NotificationDetails(android: _details(mode, title, body, img));
        await _schedule(
            id++, title, body, when, details, mode == 0 ? null : e.key);
      }
    }
  } catch (_) {}
}

void _later() {
  _debounce?.cancel();
  _debounce = Timer(const Duration(seconds: 2), rescheduleNotifications);
}

Future<void> _onTick() async {
  final now = iraqNow();
  final dk = '${now.year}-${now.month}-${now.day}';
  if (dk != _lastDay) {
    // تحديث يومي: مزامنة + إعادة جدولة
    _lastDay = dk;
    _played.clear();
    await syncOfficialTimes();
    await rescheduleNotifications();
  }
  // والتطبيق مفتوح: يشغّل الأذان المختار عند دخول الوقت
  final s = prayerSettings.value;
  final adhan = s.adhan;
  if (adhan == null) return;
  final day = DateTime.utc(now.year, now.month, now.day);
  for (final e in prayersFor(day, s.gov, s.offsetsFor(s.gov))) {
    if (e.key == 'sunrise') continue;
    final diff = now.difference(e.time).inSeconds;
    if (diff >= 0 && diff < 60 && _played.add('$dk-${e.key}')) {
      // نمط الشاشة الكاملة يشغّل الأذان من شاشته نفسها
      if (notifMode.value == 2) {
        _openFull(e.key);
      } else {
        try {
          await playAdhan(adhan, s.ascending);
        } catch (_) {}
      }
    }
  }
}

Future<void> startPrayerEngine() async {
  await loadNotifMode();
  await initNotifications();
  await syncOfficialTimes();
  await rescheduleNotifications();
  prayerSettings.addListener(_later);
  officialSync.addListener(_later);
  notifMode.addListener(_later);
  final n = iraqNow();
  _lastDay = '${n.year}-${n.month}-${n.day}';
  _tick = Timer.periodic(const Duration(seconds: 20), (_) => _onTick());
}

// ====================== شاشة الصلاة الكاملة ======================
class FullPrayerScreen extends StatefulWidget {
  final String prayerKey;
  const FullPrayerScreen(this.prayerKey, {super.key});
  @override
  State<FullPrayerScreen> createState() => _FullPrayerScreenState();
}

class _FullPrayerScreenState extends State<FullPrayerScreen> {
  bool _playing = false;

  @override
  void initState() {
    super.initState();
    final s = prayerSettings.value;
    if (notifMode.value == 2 && s.adhan != null) {
      _playing = true;
      unawaited(playAdhan(s.adhan!, s.ascending).catchError((_) {
        if (mounted) setState(() => _playing = false);
      }));
    }
  }

  @override
  void dispose() {
    stopAdhan();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(fit: StackFit.expand, children: [
        Image.asset('assets/notif/full_${widget.prayerKey}.jpg',
            fit: BoxFit.contain,
            errorBuilder: (_, __, ___) => const Center(
                child: Text('حان وقت الصلاة',
                    style: TextStyle(color: Colors.white, fontSize: 28)))),
        SafeArea(
          child: Align(
            alignment: Alignment.topLeft,
            child: IconButton(
              icon: const Icon(Icons.close, color: Colors.white, size: 30),
              onPressed: () => Navigator.of(context).maybePop(),
            ),
          ),
        ),
        if (_playing)
          SafeArea(
            child: Align(
              alignment: Alignment.bottomCenter,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 24),
                child: FilledButton.icon(
                  icon: const Icon(Icons.stop),
                  label: const Text('إيقاف الأذان'),
                  onPressed: () {
                    stopAdhan();
                    setState(() => _playing = false);
                  },
                ),
              ),
            ),
          ),
      ]),
    );
  }
}
