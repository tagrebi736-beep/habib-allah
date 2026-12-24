import 'dart:convert';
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
  const Ayah(this.n, this.text, this.norm, this.sajda);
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
      ayahs.add(Ayah(n, text, normAr(text), a['sajda'] is Map || a['sajda'] == true));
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
    Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => SurahPage(
            surah: s, target: target, basmala: all.first.ayahs.first.text)));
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
        return Column(children: [
          const BrandedHeader(
            title: 'القرآن الكريم',
            subtitle: 'تلاوة وقراءة وتدبر',
            icon: Icons.menu_book_rounded,
          ),
          if (lastRead != null)
            Card(
              margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
              child: ListTile(
                leading: const Icon(Icons.history),
                title: const Text('متابعة آخر قراءة'),
                subtitle: Text(
                  'سورة ${lastRead.name} · الآية $_lastAyahNumber',
                ),
                trailing: const Icon(Icons.chevron_left),
                onTap: () => _open(
                  all,
                  lastRead,
                  target: _lastAyahNumber,
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: TextField(
              controller: ctrl,
              textInputAction: TextInputAction.search,
              onChanged: (v) => setState(() => q = v),
              decoration: InputDecoration(
                hintText: 'ابحث عن سورة أو آية...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: q.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () => setState(() {
                          ctrl.clear();
                          q = '';
                        }),
                      ),
                isDense: true,
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16)),
              ),
            ),
          ),
          Expanded(child: _results(all)),
        ]);
      },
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
    final colors = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
        leading: CircleAvatar(
          backgroundColor: colors.primaryContainer,
          foregroundColor: colors.primary,
          child: Text(
            '${arDigits(s.number)}',
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
        ),
        title: Text(
          'سورة ${s.name}',
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        subtitle: Text(
          '${s.type == 'Meccan' ? 'مكية' : 'مدنية'} · ${s.ayahs.length} آية',
        ),
        trailing: Icon(Icons.chevron_left, color: colors.secondary),
        onTap: () => _open(all, s),
      ),
    );
  }

  Widget _ayahTile(List<Surah> all, Surah s, Ayah a) => Card(
        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        child: ListTile(
          title: Text('سورة ${s.name} · آية ${a.n}',
              style: const TextStyle(fontSize: 14)),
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

  @override
  Widget build(BuildContext context) {
    final s = widget.surah;
    final cs = Theme.of(context).colorScheme;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: Text('سورة ${widget.surah.name}'),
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
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text('اضغط على أي آية لعرض تفسيرها',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          fontSize: 12,
                          color: cs.onSurface.withOpacity(0.6))),
                ),
                if (s.number != 1 && s.number != 9)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Text(widget.basmala,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            fontFamily: quranFont,
                            fontSize: size + 2,
                            height: 2,
                            color: cs.primary)),
                  ),
                for (final a in s.ayahs)
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => _showTafsir(s, a),
                    child: Container(
                      key: a.n == widget.target ? _targetKey : null,
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color:
                            a.n == widget.target ? cs.primaryContainer : null,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (a.sajda)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 4),
                              child: Text('\u06E9 موضع سجدة',
                                  style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14,
                                      color: cs.primary)),
                            ),
                          Text.rich(
                            TextSpan(children: [
                              TextSpan(text: a.text),
                              TextSpan(
                                text: ' \uFD3F${arDigits(a.n)}\uFD3E ',
                                style: TextStyle(
                                    color: cs.primary, fontSize: size * 0.8),
                              ),
                            ]),
                            style: TextStyle(
                                fontFamily: quranFont,
                                fontSize: size,
                                height: 2.0),
                            textAlign: TextAlign.justify,
                          ),
                        ],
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
