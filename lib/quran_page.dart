import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle, Clipboard, ClipboardData;
import 'package:just_audio/just_audio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'brand_widgets.dart';

// خط المصحف (ينزل أثناء البناء، وإذا ما نزل يستخدم خط الجهاز)
const kQuranFont = 'AmiriQuran';
// اسم التفسير المعروض (لازم يطابق الـ edition المنزل بملف البناء)
const kTafsirName = 'التفسير الميسر';

final quranSize = ValueNotifier<double>(28);

// خط التطبيق المختار (null = العادي)
final appFont = ValueNotifier<String?>(null);
// خط الآيات: الخط المختار، وإذا العادي نستخدم خط المصحف
String get quranFont => appFont.value ?? kQuranFont;

class FontOption {
  final String? family;
  final String label;
  const FontOption(this.family, this.label);
}

class FontData {
  static Future<List<FontOption>>? _f;
  static Future<List<FontOption>> load() => _f ??= _load();
  static Future<List<FontOption>> _load() async {
    try {
      final raw = await rootBundle.loadString('assets/fonts.json');
      final list = jsonDecode(raw) as List;
      return [
        for (final r in list)
          FontOption(r['family'] as String, r['label'] as String)
      ];
    } catch (_) {
      return [];
    }
  }
}
Future<void> saveQuranSize() async {
  final p = await SharedPreferences.getInstance();
  await p.setDouble('qsize', quranSize.value);
}

// ---------- تطبيع النص العربي للبحث (يحذف التشكيل ويوحد الحروف) ----------
String normAr(String s) {
  final b = StringBuffer();
  for (final r in s.runes) {
    if ((r >= 0x064B && r <= 0x065F) ||
        r == 0x0670 ||
        (r >= 0x06D6 && r <= 0x06ED) ||
        r == 0x0640 ||
        (r >= 0x08D3 && r <= 0x08FF) ||
        (r >= 0x200B && r <= 0x200F) ||
        r == 0xFEFF ||
        r == 0x0621) {
      continue;
    }
    switch (r) {
      case 0x0671:
      case 0x0622:
      case 0x0623:
      case 0x0625:
        b.writeCharCode(0x0627);
        break;
      case 0x0649:
      case 0x06CC:
      case 0x0626:
        b.writeCharCode(0x064A);
        break;
      case 0x0624:
        b.writeCharCode(0x0648);
        break;
      case 0x0629:
        b.writeCharCode(0x0647);
        break;
      default:
        b.writeCharCode(r);
    }
  }
  return b.toString().trim();
}

String asciiDigits(String s) {
  final b = StringBuffer();
  for (final r in s.runes) {
    if (r >= 0x0660 && r <= 0x0669) {
      b.writeCharCode(r - 0x0660 + 0x30);
    } else if (r >= 0x06F0 && r <= 0x06F9) {
      b.writeCharCode(r - 0x06F0 + 0x30);
    } else {
      b.writeCharCode(r);
    }
  }
  return b.toString();
}

String arDigits(int n) => n
    .toString()
    .split('')
    .map((c) => String.fromCharCode(0x0660 + int.parse(c)))
    .join();

// ---------- النماذج ----------
class Ayah {
  final int n;
  final String text;
  final String norm;
  final bool sajda;
  final int juz;
  final int page;
  const Ayah(this.n, this.text, this.norm, this.sajda, this.juz, this.page);
}

class Surah {
  final int number;
  final String name;
  final String nameNorm;
  final String english;
  final String type;
  final List<Ayah> ayahs;
  const Surah(this.number, this.name, this.nameNorm, this.english, this.type,
      this.ayahs);
}

List<Surah> parseQuran(String raw) {
  final list = jsonDecode(raw)['data']['surahs'] as List;
  final out = <Surah>[];
  for (final s in list) {
    final sn = s['number'] as int;
    final ayahs = <Ayah>[];
    for (final a in (s['ayahs'] as List)) {
      var text = (a['text'] as String).replaceAll('\uFEFF', '').trim();
      final n = a['numberInSurah'] as int;
      // النص المصدر يضيف البسملة قبل أول آية، نشيلها ونعرضها كعنوان
      if (n == 1 && sn != 1 && sn != 9) {
        final w = text.split(RegExp(r'\s+'));
        if (w.length > 4 && normAr(w.first) == 'بسم') {
          text = w.sublist(4).join(' ');
        }
      }
      ayahs.add(Ayah(
        n,
        text,
        normAr(text),
        a['sajda'] is Map || a['sajda'] == true,
        a['juz'] as int? ?? 1,
        a['page'] as int? ?? 1,
      ));
    }
    var name = (s['name'] as String).trim();
    final w = name.split(RegExp(r'\s+'));
    if (w.length > 1 && normAr(w.first) == 'سوره') {
      name = w.sublist(1).join(' ');
    }
    out.add(Surah(sn, name, normAr(name), (s['englishName'] ?? '') as String,
        (s['revelationType'] ?? '') as String, ayahs));
  }
  return out;
}

class QuranData {
  static Future<List<Surah>>? _future;
  static Future<List<Surah>> load() => _future ??= _load();
  static void reset() => _future = null;
  static Future<List<Surah>> _load() async {
    final raw = await rootBundle.loadString('assets/quran.json');
    return compute(parseQuran, raw);
  }
}

List<List<String>> parseTafsir(String raw) {
  final surahs = jsonDecode(raw)['data']['surahs'] as List;
  return [
    for (final s in surahs)
      [for (final a in (s['ayahs'] as List)) (a['text'] as String).trim()]
  ];
}

class TafsirData {
  static Future<List<List<String>>>? _future;
  static Future<List<List<String>>> load() => _future ??= _load();
  static Future<List<List<String>>> _load() async {
    final raw = await rootBundle.loadString('assets/tafsir.json');
    return compute(parseTafsir, raw);
  }
}

// ---------- صفحة القرآن: قائمة السور + البحث ----------
class QuranPage extends StatefulWidget {
  const QuranPage({super.key});
  @override
  State<QuranPage> createState() => _QuranPageState();
}

class _QuranPageState extends State<QuranPage> {
  final ctrl = TextEditingController();
  String q = '';
  int _browseMode = 0;
  int? _lastSurahNumber;
  int _lastAyahNumber = 1;
  late Future<List<Surah>> future = QuranData.load();

  @override
  void initState() {
    super.initState();
    _loadLastRead();
  }

  Future<void> _loadLastRead() async {
    final preferences = await SharedPreferences.getInstance();
    final surah = preferences.getInt('last_read_surah');
    final ayah = preferences.getInt('last_read_ayah');
    if (!mounted) return;
    setState(() {
      _lastSurahNumber = surah;
      _lastAyahNumber = ayah ?? 1;
    });
  }

  @override
  void dispose() {
    ctrl.dispose();
    super.dispose();
  }

  Future<void> _open(List<Surah> all, Surah s, {int? target}) async {
    FocusScope.of(context).unfocus();
    final preferences = await SharedPreferences.getInstance();
    await preferences.setInt('last_read_surah', s.number);
    await preferences.setInt('last_read_ayah', target ?? 1);
    if (!mounted) return;
    setState(() {
      _lastSurahNumber = s.number;
      _lastAyahNumber = target ?? 1;
    });
    await Navigator.of(context).push<void>(MaterialPageRoute<void>(
        builder: (_) => SurahPage(
            surah: s, target: target, basmala: all.first.ayahs.first.text)));
    await _loadLastRead();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Surah>>(
      future: future,
      builder: (context, snap) {
        if (snap.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const Text('تعذر تحميل نص القرآن',
                    style: TextStyle(fontSize: 18)),
                const SizedBox(height: 8),
                Text('${snap.error}',
                    textDirection: TextDirection.ltr,
                    style: const TextStyle(fontSize: 12)),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: () => setState(() {
                    QuranData.reset();
                    future = QuranData.load();
                  }),
                  child: const Text('إعادة المحاولة'),
                ),
              ]),
            ),
          );
        }
        if (!snap.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final all = snap.data!;
        final lastRead = _lastSurahNumber != null &&
                _lastSurahNumber! > 0 &&
                _lastSurahNumber! <= all.length
            ? all[_lastSurahNumber! - 1]
            : null;
        return Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF062C1F), Color(0xFF031C14)],
            ),
          ),
          child: Column(
            children: [
              const BrandedHeader(
                title: 'القرآن الكريم',
                subtitle: 'رفيقك في طريق الإيمان',
                icon: Icons.menu_book_rounded,
                height: 190,
              ),
              if (lastRead != null)
                Card(
                  margin: const EdgeInsets.fromLTRB(16, 6, 16, 0),
                  color: const Color(0xFF073923),
                  child: ListTile(
                    minVerticalPadding: 12,
                    leading: Icon(Icons.history,
                        color: Theme.of(context).colorScheme.secondary,
                        size: 28),
                    title: const Text(
                      'متابعة آخر قراءة',
                      style: TextStyle(
                        color: Color(0xFFFFE9A6),
                        fontWeight: FontWeight.bold,
                        fontSize: 17,
                      ),
                    ),
                    subtitle: Text(
                      'سورة ${lastRead.name} · الآية ${arDigits(_lastAyahNumber)}',
                      style: const TextStyle(color: Color(0xFFE6D9B6)),
                    ),
                    trailing: const Icon(Icons.chevron_left,
                        color: Color(0xFFFFE9A6)),
                    onTap: () => _open(
                      all,
                      lastRead,
                      target: _lastAyahNumber,
                    ),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                child: TextField(
                  controller: ctrl,
                  textInputAction: TextInputAction.search,
                  onChanged: (v) => setState(() => q = v),
                  style: const TextStyle(color: Color(0xFFFFF1CA)),
                  decoration: InputDecoration(
                    hintText: 'ابحث عن سورة أو آية...',
                    hintStyle: const TextStyle(color: Color(0xFFB7C7B5)),
                    prefixIcon: const Icon(Icons.search,
                        color: Color(0xFFFFE9A6)),
                    suffixIcon: q.isEmpty
                        ? null
                        : IconButton(
                            icon: const Icon(Icons.clear,
                                color: Color(0xFFFFE9A6)),
                            onPressed: () => setState(() {
                              ctrl.clear();
                              q = '';
                            }),
                          ),
                    filled: true,
                    fillColor: const Color(0xFF0A3828),
                    isDense: true,
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(24),
                      borderSide: BorderSide(
                          color: const Color(0xFFD4B85A).withOpacity(0.65)),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(24),
                      borderSide: const BorderSide(
                          color: Color(0xFFFFD968), width: 1.6),
                    ),
                  ),
                ),
              ),
              if (q.isEmpty) _browseTabs(),
              Expanded(child: _results(all)),
            ],
          ),
        );
      },
    );
  }

  Widget _browseTabs() {
    const labels = ['السور', 'الأجزاء', 'الصفحات'];
    const icons = [Icons.menu_book, Icons.extension, Icons.article_outlined];
    return Container(
      height: 52,
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      decoration: BoxDecoration(
        color: const Color(0xFF0A3828),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: const Color(0xFF9C9C61), width: 1.2),
      ),
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(3),
                child: InkWell(
                  borderRadius: BorderRadius.circular(24),
                  onTap: () => setState(() => _browseMode = i),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    decoration: BoxDecoration(
                      color: _browseMode == i
                          ? const Color(0xFF087A4C)
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(24),
                      border: _browseMode == i
                          ? Border.all(color: const Color(0xFFB6E65B))
                          : null,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(icons[i],
                            size: 19, color: const Color(0xFFFFE9A6)),
                        const SizedBox(width: 6),
                        Text(
                          labels[i],
                          style: const TextStyle(
                            color: Color(0xFFFFE9A6),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _header(String text) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
        child: Text(text,
            style: TextStyle(
                fontWeight: FontWeight.bold,
                color: Theme.of(context).colorScheme.primary)),
      );

  Widget _surahTile(List<Surah> all, Surah s) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
      clipBehavior: Clip.antiAlias,
      color: const Color(0xFF073923),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(
          color: s.number == _lastSurahNumber
              ? const Color(0xFFFFD968)
              : const Color(0xFFB59A38).withOpacity(0.45),
          width: s.number == _lastSurahNumber ? 1.8 : 1,
        ),
      ),
      child: ListTile(
        minVerticalPadding: 13,
        contentPadding: const EdgeInsets.symmetric(horizontal: 18),
        leading: _SurahBadge(number: s.number),
        title: Text(
          'سورة ${s.name}',
          style: const TextStyle(
            color: Color(0xFFFFE9A6),
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
        subtitle: Text(
          '${s.type == 'Meccan' ? 'مكية' : 'مدنية'} · ${arDigits(s.ayahs.length)} آية',
          style: const TextStyle(color: Color(0xFFD7CBA8), fontSize: 15),
        ),
        trailing: const Icon(Icons.chevron_left,
            color: Color(0xFFFFE9A6), size: 28),
        onTap: () => _open(all, s),
      ),
    );
  }

  Widget _groupTile(
    List<Surah> all, {
    required int number,
    required String label,
    required Surah surah,
    required Ayah ayah,
  }) =>
      Card(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
        color: const Color(0xFF073923),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: BorderSide(color: const Color(0xFFB59A38).withOpacity(0.5)),
        ),
        child: ListTile(
          minVerticalPadding: 12,
          leading: _SurahBadge(number: number),
          title: Text(label,
              style: const TextStyle(
                  color: Color(0xFFFFE9A6),
                  fontSize: 19,
                  fontWeight: FontWeight.bold)),
          subtitle: Text('سورة ${surah.name} · الآية ${arDigits(ayah.n)}',
              style: const TextStyle(color: Color(0xFFD7CBA8))),
          trailing:
              const Icon(Icons.chevron_left, color: Color(0xFFFFE9A6)),
          onTap: () => _open(all, surah, target: ayah.n),
        ),
      );

  Widget _ayahTile(List<Surah> all, Surah s, Ayah a) => Card(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
        color: const Color(0xFF073923),
        child: ListTile(
          title: Text('سورة ${s.name} · آية ${a.n}',
              style: const TextStyle(
                  color: Color(0xFFFFE9A6), fontSize: 14)),
          subtitle: Text(a.text,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  fontFamily: quranFont, fontSize: 20, height: 1.9)),
          onTap: () => _open(all, s, target: a.n),
        ),
      );

  Widget _results(List<Surah> all) {
    final query = asciiDigits(q.trim());
    const dismiss = ScrollViewKeyboardDismissBehavior.onDrag;

    if (query.isEmpty) {
      if (_browseMode == 1 || _browseMode == 2) {
        final groups = <int, MapEntry<Surah, Ayah>>{};
        for (final surah in all) {
          for (final ayah in surah.ayahs) {
            final number = _browseMode == 1 ? ayah.juz : ayah.page;
            groups.putIfAbsent(number, () => MapEntry(surah, ayah));
          }
        }
        final numbers = groups.keys.toList()..sort();
        final noun = _browseMode == 1 ? 'الجزء' : 'الصفحة';
        return ListView.builder(
          keyboardDismissBehavior: dismiss,
          itemCount: numbers.length,
          itemBuilder: (_, i) {
            final number = numbers[i];
            final first = groups[number]!;
            return _groupTile(
              all,
              number: number,
              label: '$noun ${arDigits(number)}',
              surah: first.key,
              ayah: first.value,
            );
          },
        );
      }
      return ListView.builder(
        keyboardDismissBehavior: dismiss,
        itemCount: all.length,
        itemBuilder: (_, i) => _surahTile(all, all[i]),
      );
    }

    // رقم سورة:رقم آية (مثل 2:255)
    final m = RegExp(r'^(\d{1,3})\s*[:\-/\s]\s*(\d{1,3})$').firstMatch(query);
    if (m != null) {
      final si = int.parse(m.group(1)!);
      final ai = int.parse(m.group(2)!);
      if (si >= 1 && si <= all.length) {
        final s = all[si - 1];
        if (ai >= 1 && ai <= s.ayahs.length) {
          return ListView(
              children: [_ayahTile(all, s, s.ayahs[ai - 1])]);
        }
      }
    }
    // رقم سورة فقط
    if (RegExp(r'^\d{1,3}$').hasMatch(query)) {
      final si = int.parse(query);
      if (si >= 1 && si <= all.length) {
        return ListView(children: [_surahTile(all, all[si - 1])]);
      }
    }

    final nq = normAr(query);
    final lq = query.toLowerCase();
    final sHits = all
        .where((s) =>
            (nq.isNotEmpty && s.nameNorm.contains(nq)) ||
            s.english.toLowerCase().contains(lq))
        .toList();

    final words = nq.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    final aHits = <MapEntry<Surah, Ayah>>[];
    if (nq.length >= 2) {
      outer:
      for (final s in all) {
        for (final a in s.ayahs) {
          if (words.every((w) => a.norm.contains(w))) {
            aHits.add(MapEntry(s, a));
            if (aHits.length >= 100) break outer;
          }
        }
      }
    }

    if (sHits.isEmpty && aHits.isEmpty) {
      return const Center(child: Text('ما لكيت نتيجة'));
    }

    return ListView(
      keyboardDismissBehavior: dismiss,
      children: [
        if (sHits.isNotEmpty) _header('السور (${sHits.length})'),
        for (final s in sHits) _surahTile(all, s),
        if (aHits.isNotEmpty)
          _header(aHits.length >= 100
              ? 'الآيات (أول 100 نتيجة)'
              : 'الآيات (${aHits.length})'),
        for (final e in aHits) _ayahTile(all, e.key, e.value),
      ],
    );
  }
}

class _SurahBadge extends StatelessWidget {
  final int number;
  const _SurahBadge({required this.number});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 58,
      height: 58,
      child: CustomPaint(
        painter: _SurahBadgePainter(),
        child: Center(
          child: Text(
            arDigits(number),
            style: const TextStyle(
              color: Color(0xFFFFE9A6),
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ),
    );
  }
}

class _SurahBadgePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.shortestSide * 0.43;
    final gold = Paint()
      ..color = const Color(0xFFD4B85A)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.15;
    final dark = Paint()
      ..color = const Color(0xFF062C1F)
      ..style = PaintingStyle.fill;
    final points = <Offset>[];
    for (var i = 0; i < 32; i++) {
      final angle = -math.pi / 2 + i * math.pi / 16;
      final r = radius * (i.isEven ? 1 : 0.9);
      points.add(Offset(
        center.dx + math.cos(angle) * r,
        center.dy + math.sin(angle) * r,
      ));
    }
    final medallion = Path()..addPolygon(points, true);
    canvas.drawPath(medallion, dark);
    canvas.drawPath(medallion, gold);
    canvas.drawCircle(center, radius * 0.72, gold);
    canvas.drawCircle(center, radius * 0.64, gold);
    for (var i = 0; i < 8; i++) {
      final angle = i * math.pi / 4;
      final petalCenter = Offset(
        center.dx + math.cos(angle) * radius * 0.83,
        center.dy + math.sin(angle) * radius * 0.83,
      );
      canvas.drawCircle(petalCenter, radius * 0.09, gold);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// ---------- صفحة قراءة السورة ----------
class SurahPage extends StatefulWidget {
  final Surah surah;
  final int? target;
  final String basmala;
  const SurahPage(
      {super.key, required this.surah, this.target, required this.basmala});
  @override
  State<SurahPage> createState() => _SurahPageState();
}

class _SurahPageState extends State<SurahPage> {
  final _targetKey = GlobalKey();

  Future<void> _openSurahPicker() async {
    final all = await QuranData.load();
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (context) => Directionality(
        textDirection: TextDirection.rtl,
        child: SafeArea(
          child: SizedBox(
            height: MediaQuery.of(context).size.height * 0.75,
            child: ListView.builder(
              itemCount: all.length,
              itemBuilder: (context, index) {
                final surah = all[index];
                return ListTile(
                  leading: _SurahBadge(number: surah.number),
                  title: Text('سورة ${surah.name}'),
                  trailing: surah.number == widget.surah.number
                      ? const Icon(Icons.check)
                      : null,
                  onTap: () {
                    Navigator.pop(context);
                    unawaited(_openSurah(all, surah));
                  },
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _moveSurah(int delta) async {
    final number = widget.surah.number + delta;
    if (number < 1 || number > 114) return;
    final all = await QuranData.load();
    if (!mounted) return;
    await _openSurah(all, all[number - 1]);
  }

  Future<void> _openSurah(List<Surah> all, Surah surah) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setInt('last_read_surah', surah.number);
    await preferences.setInt('last_read_ayah', 1);
    if (!mounted) return;
    await Navigator.of(context).pushReplacement<void, void>(
      MaterialPageRoute<void>(
        builder: (_) => SurahPage(
          surah: surah,
          basmala: all.first.ayahs.first.text,
        ),
      ),
    );
  }

  void _setSize(double v) {
    quranSize.value = v.clamp(18.0, 48.0).toDouble();
    saveQuranSize();
  }

  @override
  void initState() {
    super.initState();
    if (widget.target != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final c = _targetKey.currentContext;
        if (c != null) {
          Scrollable.ensureVisible(c,
              alignment: 0.1, duration: const Duration(milliseconds: 300));
        }
      });
    }
  }

  void _showTafsir(Surah s, Ayah a) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.7,
          minChildSize: 0.4,
          maxChildSize: 0.95,
          builder: (c, scroll) => FutureBuilder<List<List<String>>>(
            future: TafsirData.load(),
            builder: (c, snap) {
              var tafsir = '';
              if (snap.hasData) {
                final d = snap.data!;
                if (s.number - 1 < d.length && a.n - 1 < d[s.number - 1].length) {
                  tafsir = d[s.number - 1][a.n - 1];
                }
              }
              final loading = !snap.hasData && !snap.hasError;
              final primary = Theme.of(c).colorScheme.primary;
              return ListView(
                controller: scroll,
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
                children: [
                  Text('سورة ${s.name} · آية ${a.n}',
                      style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                          color: primary)),
                  const SizedBox(height: 12),
                  Text(a.text,
                      style: TextStyle(
                          fontFamily: quranFont, fontSize: 24, height: 2)),
                  const Divider(height: 32),
                  Text('التفسير ($kTafsirName)',
                      style: TextStyle(
                          fontWeight: FontWeight.bold, color: primary)),
                  const SizedBox(height: 8),
                  if (loading)
                    const Center(child: CircularProgressIndicator())
                  else
                    SelectableText(
                      tafsir.isEmpty
                          ? 'التفسير غير متوفر لهذه الآية حالياً'
                          : tafsir,
                      style: const TextStyle(fontSize: 18, height: 1.9),
                    ),
                  if (tafsir.isNotEmpty)
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: TextButton.icon(
                        icon: const Icon(Icons.copy, size: 18),
                        label: const Text('نسخ'),
                        onPressed: () {
                          Clipboard.setData(
                              ClipboardData(text: '${a.text}\n\n$tafsir'));
                          Navigator.pop(ctx);
                          ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('تم النسخ')));
                        },
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Future<void> _saveReadingPosition(int ayah) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setInt('last_read_surah', widget.surah.number);
    await preferences.setInt('last_read_ayah', ayah);
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.surah;
    final cs = Theme.of(context).colorScheme;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: const Color(0xFF031F17),
        appBar: AppBar(
          title: Text('القرآن الكريم'),
          actions: [
            IconButton(
              tooltip: 'تصغير الخط',
              onPressed: () => _setSize(quranSize.value - 2),
              icon: const Icon(Icons.text_decrease),
            ),
            IconButton(
              tooltip: 'تكبير الخط',
              onPressed: () => _setSize(quranSize.value + 2),
              icon: const Icon(Icons.text_increase),
            ),
          ],
        ),
        bottomNavigationBar: PlayerBar(surahNumber: s.number),
        body: ValueListenableBuilder<double>(
          valueListenable: quranSize,
          builder: (context, size, _) => SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const BrandedHeader(
                  title: 'القرآن الكريم',
                  subtitle: 'تلاوة وتدبر',
                  icon: Icons.menu_book_rounded,
                  height: 142,
                ),
                Card(
                  color: const Color(0xFF073923),
                  child: Row(
                    children: [
                      IconButton(
                        tooltip: 'السورة السابقة',
                        onPressed: s.number > 1 ? () => _moveSurah(-1) : null,
                        icon: const Icon(Icons.chevron_right,
                            color: Color(0xFFFFE9A6), size: 30),
                      ),
                      Expanded(
                        child: InkWell(
                          onTap: _openSurahPicker,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            child: Column(
                              children: [
                                Text(
                                  'سورة ${s.name}  ⌄',
                                  style: const TextStyle(
                                    color: Color(0xFFFFE9A6),
                                    fontSize: 20,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '${s.type == 'Meccan' ? 'مكية' : 'مدنية'} · ${arDigits(s.ayahs.length)} آيات',
                                  style: const TextStyle(
                                      color: Color(0xFFD7CBA8)),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'السورة التالية',
                        onPressed:
                            s.number < 114 ? () => _moveSurah(1) : null,
                        icon: const Icon(Icons.chevron_left,
                            color: Color(0xFFFFE9A6), size: 30),
                      ),
                    ],
                  ),
                ),
                Container(
                  margin: const EdgeInsets.only(top: 10),
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 18),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF7F0D8),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                        color: const Color(0xFFD4B85A), width: 2),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x66000000),
                        blurRadius: 12,
                        offset: Offset(0, 5),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (s.number != 1 && s.number != 9)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          child: Text(
                            widget.basmala,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontFamily: quranFont,
                              fontSize: size + 2,
                              height: 2,
                              color: const Color(0xFF123D29),
                            ),
                          ),
                        ),
                      for (final (index, a) in s.ayahs.indexed)
                        GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () {
                            unawaited(_saveReadingPosition(a.n));
                            _showTafsir(s, a);
                          },
                          child: Container(
                            key: a.n == widget.target ? _targetKey : null,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            decoration: BoxDecoration(
                              color: a.n == widget.target
                                  ? const Color(0xFFE9DBAA)
                                  : Colors.transparent,
                              border: index == 0
                                  ? null
                                  : const Border(
                                      top: BorderSide(
                                          color: Color(0x66B79A55)),
                                    ),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      if (a.sajda)
                                        const Padding(
                                          padding:
                                              EdgeInsets.only(bottom: 6),
                                          child: Text(
                                            '۩ موضع سجدة',
                                            style: TextStyle(
                                              color: Color(0xFF245A38),
                                              fontWeight: FontWeight.bold,
                                              fontSize: 14,
                                            ),
                                          ),
                                        ),
                                      Text(
                                        a.text,
                                        textAlign: TextAlign.justify,
                                        style: TextStyle(
                                          fontFamily: quranFont,
                                          fontSize: size,
                                          height: 2,
                                          color: const Color(0xFF17170F),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 10),
                                SizedBox(
                                  width: 42,
                                  height: 42,
                                  child: CustomPaint(
                                    painter: _AyahBadgePainter(),
                                    child: Center(
                                      child: Text(
                                        arDigits(a.n),
                                        style: const TextStyle(
                                          color: Color(0xFF123D29),
                                          fontWeight: FontWeight.bold,
                                          fontSize: 14,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    'اضغط على الآية لعرض تفسيرها',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12,
                      color: cs.onSurface.withOpacity(0.7),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AyahBadgePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final paint = Paint()
      ..color = const Color(0xFF245A38)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect.deflate(3), const Radius.circular(12)),
      paint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect.deflate(7), const Radius.circular(9)),
      paint..strokeWidth = 0.8,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}


// ---------- القراء والصوت ----------
class Reciter {
  final String name;
  final String flag;
  final String server;
  const Reciter(this.name, this.flag, this.server);
  String url(int surah) => '$server${surah.toString().padLeft(3, '0')}.mp3';
}

class ReciterData {
  static Future<List<Reciter>>? _f;
  static Future<List<Reciter>> load() => _f ??= _load();
  static Future<List<Reciter>> _load() async {
    final raw = await rootBundle.loadString('assets/reciters.json');
    final list = jsonDecode(raw) as List;
    return [
      for (final r in list)
        Reciter(r['name'] as String, (r['flag'] ?? '') as String,
            r['server'] as String)
    ];
  }
}

final audioPlayer = AudioPlayer();

String _fmt(Duration d) {
  String two(int n) => n.toString().padLeft(2, '0');
  final h = d.inHours;
  final m = two(d.inMinutes % 60);
  final s = two(d.inSeconds % 60);
  return h > 0 ? '$h:$m:$s' : '$m:$s';
}

class PlayerBar extends StatefulWidget {
  final int surahNumber;
  const PlayerBar({super.key, required this.surahNumber});
  @override
  State<PlayerBar> createState() => _PlayerBarState();
}

class _PlayerBarState extends State<PlayerBar> {
  List<Reciter> reciters = [];
  int sel = 0;
  bool loading = true;
  String? _loadedUrl;
  double? _drag;

  @override
  void initState() {
    super.initState();
    _init();
  }

  @override
  void dispose() {
    audioPlayer.stop();
    super.dispose();
  }

  Future<void> _init() async {
    try {
      reciters = await ReciterData.load();
    } catch (_) {
      reciters = [];
    }
    final p = await SharedPreferences.getInstance();
    final saved = p.getString('reciter');
    final i = reciters.indexWhere((r) => r.name == saved);
    sel = i >= 0 ? i : 0;
    if (mounted) setState(() => loading = false);
  }

  String get _url => reciters[sel].url(widget.surahNumber);

  Future<void> _play() async {
    try {
      final url = _url;
      if (_loadedUrl != url) {
        setState(() => _loadedUrl = url);
        await audioPlayer.setUrl(url);
      }
      await audioPlayer.play();
    } catch (_) {
      if (mounted) {
        setState(() => _loadedUrl = null);
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('تعذر تشغيل الصوت، تأكد من الإنترنت')));
      }
    }
  }

  Future<void> _choose(int i) async {
    final wasPlaying = audioPlayer.playing;
    setState(() => sel = i);
    final p = await SharedPreferences.getInstance();
    await p.setString('reciter', reciters[i].name);
    if (wasPlaying) {
      await audioPlayer.stop();
      _loadedUrl = null;
      await _play();
    }
  }

  void _pickReciter() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(
                maxHeight: MediaQuery.of(ctx).size.height * 0.7),
            child: ListView.builder(
              shrinkWrap: true,
              itemCount: reciters.length,
              itemBuilder: (_, i) => ListTile(
                leading: Text(reciters[i].flag,
                    style: const TextStyle(fontSize: 22)),
                title: Text(reciters[i].name),
                trailing: i == sel ? const Icon(Icons.check) : null,
                onTap: () {
                  Navigator.pop(ctx);
                  _choose(i);
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    Widget content;
    if (loading) {
      content = const SizedBox(
          height: 56, child: Center(child: CircularProgressIndicator()));
    } else if (reciters.isEmpty) {
      content = const SizedBox(
          height: 56, child: Center(child: Text('أصوات القراء غير متوفرة حالياً')));
    } else {
      content = Column(mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: _pickReciter,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
                child: Row(children: [
                  Text(reciters[sel].flag, style: const TextStyle(fontSize: 20)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(reciters[sel].name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                  ),
                  const Icon(Icons.arrow_drop_up),
                ]),
              ),
            ),
          ),
          StreamBuilder<PlayerState>(
            stream: audioPlayer.playerStateStream,
            builder: (context, snap) {
              final st = snap.data;
              final isThis = _loadedUrl == _url;
              final proc = st?.processingState;
              final busy = isThis &&
                  (proc == ProcessingState.loading ||
                      proc == ProcessingState.buffering);
              final playing = isThis && (st?.playing ?? false);
              final done = isThis && proc == ProcessingState.completed;
              if (busy) {
                return const SizedBox(
                    width: 48,
                    height: 48,
                    child: Padding(
                        padding: EdgeInsets.all(12),
                        child: CircularProgressIndicator(strokeWidth: 3)));
              }
              return IconButton.filled(
                iconSize: 28,
                icon: Icon(playing
                    ? Icons.pause
                    : (done ? Icons.replay : Icons.play_arrow)),
                onPressed: () async {
                  if (playing) {
                    await audioPlayer.pause();
                  } else if (done) {
                    await audioPlayer.seek(Duration.zero);
                    await audioPlayer.play();
                  } else {
                    await _play();
                  }
                },
              );
            },
          ),
        ]),
        StreamBuilder<Duration?>(
          stream: audioPlayer.durationStream,
          builder: (context, ds) {
            final isThis = _loadedUrl == _url;
            final dur = isThis ? (ds.data ?? Duration.zero) : Duration.zero;
            return StreamBuilder<Duration>(
              stream: audioPlayer.positionStream,
              builder: (context, ps) {
                final pos = isThis ? (ps.data ?? Duration.zero) : Duration.zero;
                final maxMs = dur.inMilliseconds > 0
                    ? dur.inMilliseconds.toDouble()
                    : 1.0;
                final cur = (_drag ?? pos.inMilliseconds.toDouble())
                    .clamp(0.0, maxMs)
                    .toDouble();
                return Row(children: [
                  Text(_fmt(pos), style: const TextStyle(fontSize: 12)),
                  Expanded(
                    child: Slider(
                      value: cur,
                      min: 0,
                      max: maxMs,
                      onChanged: dur.inMilliseconds > 0
                          ? (x) => setState(() => _drag = x)
                          : null,
                      onChangeEnd: (x) async {
                        await audioPlayer.seek(Duration(milliseconds: x.round()));
                        if (mounted) setState(() => _drag = null);
                      },
                    ),
                  ),
                  Text(_fmt(dur), style: const TextStyle(fontSize: 12)),
                ]);
              },
            );
          },
        ),
      ]);
    }
    return Material(
      elevation: 8,
      color: cs.surfaceContainer,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
          child: content,
        ),
      ),
    );
  }
}
