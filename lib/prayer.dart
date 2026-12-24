import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'brand_widgets.dart';
import 'calendar_page.dart';

// ====================== المحافظات ======================
class Governorate {
  final String name;
  final double lat;
  final double lng;
  const Governorate(this.name, this.lat, this.lng);
}

// إحداثيات مركز مدينة كل محافظة (تقريبية)
const governorates = [
  Governorate('بغداد', 33.3152, 44.3661),
  Governorate('البصرة', 30.5085, 47.7804),
  Governorate('نينوى (الموصل)', 36.3350, 43.1189),
  Governorate('أربيل', 36.1911, 44.0092),
  Governorate('السليمانية', 35.5558, 45.4351),
  Governorate('دهوك', 36.8679, 42.9885),
  Governorate('كركوك', 35.4681, 44.3922),
  Governorate('الأنبار (الرمادي)', 33.4258, 43.2993),
  Governorate('بابل (الحلة)', 32.4637, 44.4196),
  Governorate('كربلاء', 32.6160, 44.0249),
  Governorate('النجف', 32.0000, 44.3362),
  Governorate('ديالى (بعقوبة)', 33.7466, 44.6436),
  Governorate('صلاح الدين (تكريت)', 34.6071, 43.6782),
  Governorate('واسط (الكوت)', 32.5128, 45.8182),
  Governorate('ميسان (العمارة)', 31.8369, 47.1458),
  Governorate('ذي قار (الناصرية)', 31.0586, 46.2573),
  Governorate('المثنى (السماوة)', 31.3319, 45.2941),
  Governorate('القادسية (الديوانية)', 31.9889, 44.9250),
  Governorate('حلبجة', 35.1778, 45.9861),
];

// ====================== حساب المواقيت (الطريقة الجعفرية، مضبوطة على العتبة الحسينية) ======================
// الفجر 18°، المغرب 4°، العشاء 14°، العصر بظل المثل، التوقيت UTC+3 (العراق = مكة)
class _Calc {
  final double lat;
  final double lng;
  double jd = 0;
  _Calc(this.lat, this.lng);

  static double _rad(double d) => d * math.pi / 180;
  static double _deg(double r) => r * 180 / math.pi;
  static double _sin(double d) => math.sin(_rad(d));
  static double _cos(double d) => math.cos(_rad(d));
  static double _tan(double d) => math.tan(_rad(d));
  static double _asin(double x) => _deg(math.asin(x));
  static double _acos(double x) => _deg(math.acos(x));
  static double _atan2(double y, double x) => _deg(math.atan2(y, x));
  static double _arccot(double x) => _deg(math.atan(1 / x));

  static double _fixAngle(double a) {
    a = a - 360 * (a / 360).floor();
    return a < 0 ? a + 360 : a;
  }

  static double _fixHour(double a) {
    a = a - 24 * (a / 24).floor();
    return a < 0 ? a + 24 : a;
  }

  static double _julian(int year, int month, int day) {
    if (month <= 2) {
      year -= 1;
      month += 12;
    }
    final a = (year / 100).floor();
    final b = 2 - a + (a / 4).floor();
    return (365.25 * (year + 4716)).floor() +
        (30.6001 * (month + 1)).floor() +
        day +
        b -
        1524.5;
  }

  List<double> _sunPos(double jdate) {
    final dd = jdate - 2451545.0;
    final g = _fixAngle(357.529 + 0.98560028 * dd);
    final q = _fixAngle(280.459 + 0.98564736 * dd);
    final l = _fixAngle(q + 1.915 * _sin(g) + 0.020 * _sin(2 * g));
    final e = 23.439 - 0.00000036 * dd;
    final ra = _atan2(_cos(e) * _sin(l), _cos(l)) / 15;
    final eqt = q / 15 - _fixHour(ra);
    final decl = _asin(_sin(e) * _sin(l));
    return [decl, eqt];
  }

  double _midDay(double t) => _fixHour(12 - _sunPos(jd + t)[1]);

  double _sunAngleTime(double angle, double t, {bool ccw = false}) {
    final decl = _sunPos(jd + t)[0];
    final noon = _midDay(t);
    final x = (-_sin(angle) - _sin(decl) * _sin(lat)) /
        (_cos(decl) * _cos(lat));
    final tt = 1 / 15 * _acos(x.clamp(-1.0, 1.0).toDouble());
    return noon + (ccw ? -tt : tt);
  }

  double _asr(double factor, double t) {
    final decl = _sunPos(jd + t)[0];
    final angle = -_arccot(factor + _tan((lat - decl).abs()));
    return _sunAngleTime(angle, t);
  }

  // [فجر، شروق، ظهر، عصر، غروب، مغرب، عشاء] بالساعات (توقيت UTC+3)
  List<double> compute(int y, int m, int d) {
    jd = _julian(y, m, d) - lng / (15 * 24);
    final fajr = _sunAngleTime(18, 5 / 24, ccw: true);
    final sunrise = _sunAngleTime(0.833, 6 / 24, ccw: true);
    final dhuhr = _midDay(12 / 24);
    final asr = _asr(1, 13 / 24);
    final sunset = _sunAngleTime(0.833, 18 / 24);
    final maghrib = _sunAngleTime(4, 18 / 24);
    final isha = _sunAngleTime(14, 18 / 24);
    final adj = 3 - lng / 15;
    return [fajr, sunrise, dhuhr, asr, sunset, maghrib, isha]
        .map((h) => h + adj)
        .toList();
  }
}

class PrayerEntry {
  final String key;
  final DateTime time; // وقت الجدار بتوقيت العراق (محفوظ كـ UTC)
  const PrayerEntry(this.key, this.time);
}

// ====================== مزامنة الأوقات مع العتبة الحسينية المقدسة ======================
// الموقع الرسمي ينشر أوقات كربلاء فقط، فنقارنها بالحساب المحلي لكربلاء ونطبق الفرق
// (بالدقائق) على كل المحافظات، لأن الفرق بين الطريقتين ثابت تقريباً.
// غيّر الرابط هنا إذا كان لصفحة المواقيت في موقع العتبة الحسينية رابط ثاني
const _officialUrl = 'https://imamhussain.org/';

class OfficialSync {
  final int fajr; // فرق الفجر بالدقائق
  final int dhuhr; // فرق الظهر (ويُطبق على العصر)
  final int maghrib; // فرق المغرب (ويُطبق على العشاء)
  final String date; // تاريخ العراق: yyyy-m-d
  final bool today; // true = جاءت من الموقع اليوم، false = محفوظة من يوم سابق
  const OfficialSync(this.fajr, this.dhuhr, this.maghrib, this.date, this.today);
}

final officialSync = ValueNotifier<OfficialSync?>(null);

List<double> _rawHours(DateTime day, int gov) {
  final g = governorates[gov];
  return _Calc(g.lat, g.lng).compute(day.year, day.month, day.day);
}

String _dateKey(DateTime d) => '${d.year}-${d.month}-${d.day}';

void _notifyTimesChanged() {
  // لإعادة بناء الواجهات التي تسمع للإعدادات
  prayerSettings.value = prayerSettings.value.copy();
}

Future<void> syncOfficialTimes() async {
  final now = iraqNow();
  final key = _dateKey(now);
  final p = await SharedPreferences.getInstance();

  // 1) المحفوظ من آخر مرة
  final cached = p.getString('hussaini_sync');
  if (cached != null) {
    try {
      final j = jsonDecode(cached) as Map<String, dynamic>;
      final d = j['date'] as String;
      officialSync.value = OfficialSync(
          j['fajr'] as int, j['dhuhr'] as int, j['maghrib'] as int, d, d == key);
      _notifyTimesChanged();
      if (d == key) return;
    } catch (_) {}
  }

  // 2) الجلب من موقع العتبة الحسينية
  HttpClient? client;
  try {
    client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
    final req = await client.getUrl(Uri.parse(_officialUrl));
    final res = await req.close().timeout(const Duration(seconds: 10));
    if (res.statusCode != 200) return;
    var body = await res.transform(utf8.decoder).join();
    body = body.replaceAll(RegExp(r'<script[\s\S]*?</script>'), ' ');
    body = body.replaceAll(RegExp(r'<style[\s\S]*?</style>'), ' ');
    body = body.replaceAll(RegExp(r'<[^>]*>'), ' ');
    int? byLabel(List<String> labels, {bool pm = false}) {
      for (final l in labels) {
        final i = body.indexOf(l);
        if (i < 0) continue;
        final mm = RegExp(r'(\d{1,2}):(\d{2})')
            .firstMatch(body.substring(i, math.min(body.length, i + 60)));
        if (mm == null) continue;
        var h = int.parse(mm.group(1)!);
        if (pm && h < 12) h += 12;
        return h * 60 + int.parse(mm.group(2)!);
      }
      return null;
    }

    final aFajr = byLabel(['الفجر', 'الصبح']);
    final aDhuhr = byLabel(['الظهر']);
    final aMaghrib = byLabel(['المغرب'], pm: true);
    if (aFajr == null || aDhuhr == null || aMaghrib == null) return;
    // فحص منطقي للقيم قبل الاعتماد عليها
    if (aFajr < 3 * 60 || aFajr > 7 * 60) return;
    if (aDhuhr < 10 * 60 || aDhuhr > 14 * 60) return;
    if (aMaghrib < 15 * 60 || aMaghrib > 21 * 60) return;

    final k = governorates.indexWhere((g) => g.name == 'كربلاء');
    if (k < 0) return;
    final h = _rawHours(DateTime.utc(now.year, now.month, now.day), k);
    final dF = aFajr - (h[0] * 60).round();
    final dD = aDhuhr - (h[2] * 60).round();
    final dM = aMaghrib - (h[5] * 60).round();
    if (dF.abs() > 15 || dD.abs() > 15 || dM.abs() > 15) return;

    officialSync.value = OfficialSync(dF, dD, dM, key, true);
    await p.setString('hussaini_sync',
        jsonEncode({'fajr': dF, 'dhuhr': dD, 'maghrib': dM, 'date': key}));
    _notifyTimesChanged();
  } catch (_) {
    // بدون إنترنت: نبقى على الحساب المحلي أو آخر قيم محفوظة
  } finally {
    client?.close();
  }
}

/// day = DateTime.utc(سنة، شهر، يوم) بتاريخ العراق
/// off = تصحيح بالدقائق: [فجر، ظهر، عصر، مغرب، عشاء]
List<PrayerEntry> prayersFor(DateTime day, int gov, List<int> off) {
  final h = _rawHours(day, gov);
  final sy = officialSync.value;
  final sf = sy?.fajr ?? 0;
  final sd = sy?.dhuhr ?? 0;
  final sm = sy?.maghrib ?? 0;
  final base = DateTime.utc(day.year, day.month, day.day);
  DateTime at(double hours, int extra) =>
      base.add(Duration(minutes: (hours * 60).round() + extra));
  return [
    PrayerEntry('fajr', at(h[0], off[0] + sf)),
    PrayerEntry('sunrise', at(h[1], 0)),
    PrayerEntry('dhuhr', at(h[2], off[1] + sd)),
    PrayerEntry('asr', at(h[3], off[2] + sd)),
    PrayerEntry('maghrib', at(h[5], off[3] + sm)),
    PrayerEntry('isha', at(h[6], off[4] + sm)),
  ];
}

DateTime iraqNow() => DateTime.now().toUtc().add(const Duration(hours: 3));

class NextPrayer {
  final PrayerEntry entry;
  final Duration left;
  const NextPrayer(this.entry, this.left);
}

NextPrayer nextPrayer(PrayerSettings s) {
  final now = iraqNow();
  final today = DateTime.utc(now.year, now.month, now.day);
  final off = s.offsetsFor(s.gov);
  for (final e in prayersFor(today, s.gov, off)) {
    if (e.key == 'sunrise') continue;
    if (e.time.isAfter(now)) return NextPrayer(e, e.time.difference(now));
  }
  final tomorrow = today.add(const Duration(days: 1));
  final e = prayersFor(tomorrow, s.gov, off).first;
  return NextPrayer(e, e.time.difference(now));
}

// ====================== الإعدادات ======================
class PrayerSettings {
  final int gov;
  final Map<int, List<int>> offsets;
  final String? adhan;
  final bool ascending; // رفع صوت الأذان تدريجياً
  const PrayerSettings(this.gov, this.offsets, this.adhan,
      [this.ascending = true]);

  List<int> offsetsFor(int g) => offsets[g] ?? const [0, 0, 0, 0, 0];

  PrayerSettings copy(
          {int? gov,
          Map<int, List<int>>? offsets,
          String? adhan,
          bool? ascending}) =>
      PrayerSettings(gov ?? this.gov, offsets ?? this.offsets,
          adhan ?? this.adhan, ascending ?? this.ascending);

  Map<String, dynamic> toJson() => {
        'gov': gov,
        'adhan': adhan,
        'ascending': ascending,
        'offsets': offsets.map((k, v) => MapEntry('$k', v)),
      };
}

final prayerSettings =
    ValueNotifier<PrayerSettings>(const PrayerSettings(0, {}, null));

Future<void> loadPrayerSettings() async {
  final p = await SharedPreferences.getInstance();
  final raw = p.getString('prayer');
  if (raw == null) return;
  try {
    final j = jsonDecode(raw) as Map<String, dynamic>;
    final off = <int, List<int>>{};
    final src = (j['offsets'] as Map<String, dynamic>?) ?? {};
    src.forEach((k, v) {
      off[int.parse(k)] = [for (final x in (v as List)) x as int];
    });
    final g = (j['gov'] as int?) ?? 0;
    prayerSettings.value = PrayerSettings(
        (g >= 0 && g < governorates.length) ? g : 0, off, j['adhan'] as String?,
        (j['ascending'] as bool?) ?? true);
  } catch (_) {}
}

Future<void> _savePrayer() async {
  final p = await SharedPreferences.getInstance();
  await p.setString('prayer', jsonEncode(prayerSettings.value.toJson()));
}

void updatePrayer(
    {int? gov, Map<int, List<int>>? offsets, String? adhan, bool? ascending}) {
  prayerSettings.value = prayerSettings.value
      .copy(gov: gov, offsets: offsets, adhan: adhan, ascending: ascending);
  _savePrayer();
}

void changeOffset(int i, int delta) {
  final s = prayerSettings.value;
  final cur = List<int>.from(s.offsetsFor(s.gov));
  cur[i] = (cur[i] + delta).clamp(-30, 30).toInt();
  final map = Map<int, List<int>>.from(s.offsets);
  map[s.gov] = cur;
  updatePrayer(offsets: map);
}

void resetOffsets() {
  final s = prayerSettings.value;
  final map = Map<int, List<int>>.from(s.offsets);
  map[s.gov] = [0, 0, 0, 0, 0];
  updatePrayer(offsets: map);
}

// ====================== الأسماء والتنسيق ======================
const _names = {
  'fajr': {'ar': 'الفجر', 'en': 'Fajr', 'ckb': 'بەیانی'},
  'sunrise': {'ar': 'الشروق', 'en': 'Sunrise', 'ckb': 'خۆرهەڵاتن'},
  'dhuhr': {'ar': 'الظهر', 'en': 'Dhuhr', 'ckb': 'نیوەڕۆ'},
  'asr': {'ar': 'العصر', 'en': 'Asr', 'ckb': 'عەسر'},
  'maghrib': {'ar': 'المغرب', 'en': 'Maghrib', 'ckb': 'مەغریب'},
  'isha': {'ar': 'العشاء', 'en': 'Isha', 'ckb': 'عیشا'},
};

String prayerName(String lang, String key) =>
    _names[key]?[lang] ?? _names[key]!['ar']!;

String fmtTime(DateTime t, String lang) {
  var h = t.hour % 12;
  if (h == 0) h = 12;
  final m = t.minute.toString().padLeft(2, '0');
  final pm = t.hour >= 12;
  final suffix = lang == 'en' ? (pm ? 'PM' : 'AM') : (pm ? 'م' : 'ص');
  return '$h:$m $suffix';
}

String _fmtLeft(Duration d) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${d.inHours}:${two(d.inMinutes % 60)}:${two(d.inSeconds % 60)}';
}

// ====================== شريط العد التنازلي (الرئيسية + المواقيت) ======================
class NextPrayerBanner extends StatefulWidget {
  const NextPrayerBanner({super.key});
  @override
  State<NextPrayerBanner> createState() => _NextPrayerBannerState();
}

class _NextPrayerBannerState extends State<NextPrayerBanner> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final lang = Localizations.localeOf(context).languageCode;
    final cs = Theme.of(context).colorScheme;
    return ValueListenableBuilder<PrayerSettings>(
      valueListenable: prayerSettings,
      builder: (context, s, _) {
        final n = nextPrayer(s);
        final name = prayerName(lang, n.entry.key);
        final left = _fmtLeft(n.left);
        final text = lang == 'en'
            ? '$name in: $left'
            : (lang == 'ckb' ? '$name ماوە: $left' : 'صلاة $name باقي: $left');
        return Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF126146), Color(0xFF063B2B)],
            ),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFFD4B85A), width: 1.2),
          ),
          child: Row(
            children: [
              const Icon(Icons.notifications_active_outlined,
                  color: Color(0xFFE7CE79), size: 30),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      text,
                      textAlign: TextAlign.start,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${fmtTime(n.entry.time, lang)} · ${governorates[s.gov].name}',
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.82),
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

// ====================== اختيار المحافظة ======================
void pickGovernorate(BuildContext context) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => Directionality(
      textDirection: TextDirection.rtl,
      child: SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
              maxHeight: MediaQuery.of(ctx).size.height * 0.75),
          child: ValueListenableBuilder<PrayerSettings>(
            valueListenable: prayerSettings,
            builder: (c, s, _) => ListView.builder(
              shrinkWrap: true,
              itemCount: governorates.length,
              itemBuilder: (_, i) => ListTile(
                leading: const Icon(Icons.location_on_outlined),
                title: Text(governorates[i].name),
                trailing: s.gov == i ? const Icon(Icons.check) : null,
                onTap: () {
                  updatePrayer(gov: i);
                  Navigator.pop(ctx);
                },
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

// ====================== صفحة تصحيح المواقيت ======================
const _keys5 = ['fajr', 'dhuhr', 'asr', 'maghrib', 'isha'];

void openCorrection(BuildContext context) {
  Navigator.of(context)
      .push(MaterialPageRoute(builder: (_) => const CorrectionPage()));
}

class CorrectionPage extends StatelessWidget {
  const CorrectionPage({super.key});
  @override
  Widget build(BuildContext context) {
    final lang = Localizations.localeOf(context).languageCode;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(title: const Text('تصحيح وقت الأذان')),
        body: ValueListenableBuilder<PrayerSettings>(
          valueListenable: prayerSettings,
          builder: (context, s, _) {
            final off = s.offsetsFor(s.gov);
            final now = iraqNow();
            final today = DateTime.utc(now.year, now.month, now.day);
            final entries = prayersFor(today, s.gov, off);
            DateTime timeOf(String k) =>
                entries.firstWhere((e) => e.key == k).time;
            return ListView(children: [
              ListTile(
                leading: const Icon(Icons.location_on),
                title: Text(governorates[s.gov].name),
                subtitle: const Text(
                    'التصحيح بالدقائق، ويُطبَّق على هذه المحافظة فقط'),
                onTap: () => pickGovernorate(context),
              ),
              const Divider(),
              for (var i = 0; i < 5; i++)
                ListTile(
                  title: Text(prayerName(lang, _keys5[i]),
                      style: const TextStyle(fontSize: 18)),
                  subtitle: Text(fmtTime(timeOf(_keys5[i]), lang)),
                  trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                    IconButton(
                        icon: const Icon(Icons.remove_circle_outline),
                        onPressed: () => changeOffset(i, -1)),
                    SizedBox(
                      width: 44,
                      child: Text('${off[i] > 0 ? '+' : ''}${off[i]}',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                              fontSize: 16, fontWeight: FontWeight.bold)),
                    ),
                    IconButton(
                        icon: const Icon(Icons.add_circle_outline),
                        onPressed: () => changeOffset(i, 1)),
                  ]),
                ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.restart_alt),
                  label: const Text('إعادة الضبط'),
                  onPressed: resetOffsets,
                ),
              ),
            ]);
          },
        ),
      ),
    );
  }
}

// ====================== المؤذنون وصوت الأذان ======================
// القائمة تُقرأ من assets/adhan/adhan.json (id = اسم ملف mp3).
class Muezzin {
  final String id;
  final String name;
  const Muezzin(this.id, this.name);
}

final muezzinList = ValueNotifier<List<Muezzin>>([]);
final adhanPlayer = AudioPlayer();
Timer? _rampTimer;

Future<void> loadMuezzins() async {
  var base = <Muezzin>[];
  try {
    final raw = await rootBundle.loadString('assets/adhan/adhan.json');
    base = [
      for (final e in (jsonDecode(raw) as List))
        Muezzin(e['id'] as String, e['name'] as String)
    ];
  } catch (_) {}
  Map<String, dynamic> edits = {};
  try {
    final p = await SharedPreferences.getInstance();
    edits = jsonDecode(p.getString('muezzin_edits') ?? '{}')
        as Map<String, dynamic>;
  } catch (_) {}
  muezzinList.value = [
    for (final m in base)
      if (edits[m.id] is Map)
        Muezzin(
            m.id,
            ((edits[m.id] as Map)['name'] as String?) ?? m.name)
      else
        m
  ];
}

Future<void> editMuezzin(String id, String name) async {
  muezzinList.value = [
    for (final m in muezzinList.value)
      if (m.id == id) Muezzin(id, name) else m
  ];
  final p = await SharedPreferences.getInstance();
  await p.setString(
      'muezzin_edits',
      jsonEncode({
        for (final m in muezzinList.value)
          m.id: {'name': m.name}
      }));
}

Future<void> playAdhan(String id, bool ascending) async {
  _rampTimer?.cancel();
  await adhanPlayer.setAsset('assets/adhan/$id.mp3');
  await adhanPlayer.setVolume(ascending ? 0.05 : 1.0);
  unawaited(adhanPlayer.play());
  if (ascending) {
    var v = 0.05;
    // يرتفع الصوت من خفيف إلى كامل خلال حوالي 15 ثانية
    _rampTimer = Timer.periodic(const Duration(milliseconds: 500), (t) {
      v += 0.95 / 30;
      if (v >= 1) {
        v = 1;
        t.cancel();
      }
      adhanPlayer.setVolume(v);
    });
  }
}

Future<void> stopAdhan() async {
  _rampTimer?.cancel();
  await adhanPlayer.stop();
}

void showAdhanSheet(BuildContext context) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) => const AdhanSheet(),
  );
}

class AdhanSheet extends StatefulWidget {
  const AdhanSheet({super.key});
  @override
  State<AdhanSheet> createState() => _AdhanSheetState();
}

class _AdhanSheetState extends State<AdhanSheet> {
  String? playingId;
  StreamSubscription<PlayerState>? _sub;

  @override
  void initState() {
    super.initState();
    _sub = adhanPlayer.playerStateStream.listen((st) {
      if (st.processingState == ProcessingState.completed && mounted) {
        setState(() => playingId = null);
      }
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    stopAdhan();
    super.dispose();
  }

  Future<void> _toggle(String id) async {
    if (playingId == id) {
      await stopAdhan();
      if (mounted) setState(() => playingId = null);
      return;
    }
    try {
      if (mounted) setState(() => playingId = id);
      await playAdhan(id, prayerSettings.value.ascending);
    } catch (_) {
      if (mounted) setState(() => playingId = null);
    }
  }

  void _edit(Muezzin m) {
    final ctrl = TextEditingController(text: m.name);
    showDialog<void>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: const Text('تعديل المؤذن'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(
                controller: ctrl,
                decoration: const InputDecoration(labelText: 'الاسم')),
          ]),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('إلغاء')),
            FilledButton(
                onPressed: () {
                  final n = ctrl.text.trim();
                  editMuezzin(m.id, n.isEmpty ? m.name : n);
                  Navigator.pop(ctx);
                },
                child: const Text('حفظ')),
          ],
        ),
      ),
    );
  }

  Widget _section(List<Muezzin> all, PrayerSettings s) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      for (final m in all)
        ListTile(
          title: Text(m.name),
          onTap: () => updatePrayer(adhan: m.id),
          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
            if (s.adhan == m.id) const Icon(Icons.check),
            IconButton(
              tooltip: 'تجربة الصوت',
              icon: Icon(playingId == m.id
                  ? Icons.stop_circle_outlined
                  : Icons.play_circle_outline),
              onPressed: () => _toggle(m.id),
            ),
            IconButton(
              tooltip: 'تعديل الاسم',
              icon: const Icon(Icons.edit_outlined),
              onPressed: () => _edit(m),
            ),
          ]),
        ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.85),
          child: ValueListenableBuilder<PrayerSettings>(
            valueListenable: prayerSettings,
            builder: (context, s, _) =>
                ValueListenableBuilder<List<Muezzin>>(
              valueListenable: muezzinList,
              builder: (context, all, _) => ListView(
                shrinkWrap: true,
                children: [
                  const Padding(
                    padding: EdgeInsets.fromLTRB(16, 16, 16, 4),
                    child: Text('صوت الأذان',
                        style: TextStyle(
                            fontSize: 18, fontWeight: FontWeight.bold)),
                  ),
                  SwitchListTile(
                    title: const Text('أذان تصاعدي'),
                    subtitle: const Text('يبدأ الصوت خفيفاً ويرتفع تدريجياً'),
                    value: s.ascending,
                    onChanged: (v) => updatePrayer(ascending: v),
                  ),
                  const Divider(height: 1),
                  _section(all, s),
                  const SizedBox(height: 12),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ====================== صفحة المواقيت ======================
class PrayerPage extends StatefulWidget {
  const PrayerPage({super.key});
  @override
  State<PrayerPage> createState() => _PrayerPageState();
}

class _PrayerPageState extends State<PrayerPage> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final lang = Localizations.localeOf(context).languageCode;
    final cs = Theme.of(context).colorScheme;
    return ValueListenableBuilder<PrayerSettings>(
      valueListenable: prayerSettings,
      builder: (context, s, _) {
        final now = iraqNow();
        final today = DateTime.utc(now.year, now.month, now.day);
        final entries = prayersFor(today, s.gov, s.offsetsFor(s.gov));
        final next = nextPrayer(s);
        final hijri = HijriDate.fromGregorian(now);
        const hijriMonths = [
          'محرم',
          'صفر',
          'ربيع الأول',
          'ربيع الآخر',
          'جمادى الأولى',
          'جمادى الآخرة',
          'رجب',
          'شعبان',
          'رمضان',
          'شوّال',
          'ذو القعدة',
          'ذو الحجة',
        ];
        final date =
            '${today.day}/${today.month}/${today.year}  هـ  ${hijri.day} ${hijriMonths[hijri.month - 1]}';
        return ListView(padding: const EdgeInsets.fromLTRB(12, 0, 12, 16), children: [
          const BrandedHeader(
            title: 'مواقيت الصلاة',
            subtitle: 'أوقات الصلاة حسب موقعك وإعداداتك',
            icon: Icons.access_time_rounded,
            height: 290,
          ),
          const SizedBox(height: 12),
          Card(
            color: const Color(0xFF073923),
            child: ListTile(
              leading: const Icon(Icons.location_on,
                  color: Color(0xFFFFE9A6), size: 28),
              title: Text(
                governorates[s.gov].name,
                style: const TextStyle(
                  color: Color(0xFFFFE9A6),
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
              subtitle: Text(date,
                  style: const TextStyle(color: Color(0xFFD7CBA8))),
              trailing: const Icon(Icons.expand_more,
                  color: Color(0xFFFFE9A6)),
              onTap: () => pickGovernorate(context),
            ),
          ),
          const SizedBox(height: 8),
          const NextPrayerBanner(),
          const SizedBox(height: 8),
          for (final e in entries)
            Container(
              margin: const EdgeInsets.symmetric(vertical: 5),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: e.key == next.entry.key
                      ? const [Color(0xFF146B38), Color(0xFF073923)]
                      : const [Color(0xFF0A442D), Color(0xFF052C1D)],
                ),
                border: Border.all(
                  color: e.key == next.entry.key
                      ? const Color(0xFFFFD968)
                      : const Color(0xFF92A548),
                  width: e.key == next.entry.key ? 1.8 : 1,
                ),
                borderRadius: BorderRadius.circular(22),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x55000000),
                    blurRadius: 7,
                    offset: Offset(0, 3),
                  ),
                ],
              ),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        fmtTime(e.time, lang),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Color(0xFFFFE9A6),
                          fontSize: 23,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    Container(
                      width: 1.5,
                      height: 44,
                      color: const Color(0xFFD4B85A),
                    ),
                    Expanded(
                      child: Text(
                        prayerName(lang, e.key),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 23,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    Icon(
                      _prayerIcon(e.key),
                      color: const Color(0xFFFFD968),
                      size: 32,
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: FilledButton.tonalIcon(
                icon: const Icon(Icons.record_voice_over),
                label: const Text('صوت الأذان'),
                onPressed: () => showAdhanSheet(context),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                icon: const Icon(Icons.tune),
                label: const Text('تصحيح المواقيت'),
                onPressed: () => openCorrection(context),
              ),
            ),
          ]),
          const SizedBox(height: 12),
          ValueListenableBuilder<OfficialSync?>(
            valueListenable: officialSync,
            builder: (context, sy, _) {
              final status = sy == null
                  ? 'غير متصل بموقع العتبة الحسينية حالياً، والأوقات محسوبة محلياً.'
                  : (sy.today
                      ? 'متزامنة اليوم مع أوقات العتبة الحسينية المقدسة (كربلاء).'
                      : 'مضبوطة على آخر مزامنة مع العتبة الحسينية المقدسة (${sy.date}).');
              return Text(
                '$status\nالمواقيت بالطريقة الجعفرية (الفجر 18°، المغرب 4°، العشاء 14°) بتوقيت العراق (UTC+3)، وتُحسب لباقي المحافظات حسب موقع كل محافظة. تقدر تصحح الدقائق من "تصحيح المواقيت".',
                style:
                    TextStyle(fontSize: 12, color: cs.onSurface.withOpacity(0.6)),
              );
            },
          ),
        ]);
      },
    );
  }
}

IconData _prayerIcon(String key) => switch (key) {
      'fajr' => Icons.wb_twilight,
      'sunrise' => Icons.wb_sunny_outlined,
      'dhuhr' => Icons.wb_sunny,
      'asr' => Icons.cloud_outlined,
      'maghrib' => Icons.wb_twilight,
      _ => Icons.nights_stay_outlined,
    };
