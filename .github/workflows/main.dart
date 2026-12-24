import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'prayer.dart';
import 'quran_page.dart';

const appVersion = '1.12.0';

final themeMode = ValueNotifier<ThemeMode>(ThemeMode.system);
final appLocale = ValueNotifier<Locale>(const Locale('ar'));

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final p = await SharedPreferences.getInstance();
  themeMode.value = ThemeMode.values[p.getInt('theme') ?? 0];
  appLocale.value = Locale(p.getString('lang') ?? 'ar');
  prayerCity.value = cityByName(p.getString('city'));
  quranSize.value = p.getDouble('qsize') ?? 28;
  final savedFont = p.getString('font');
  appFont.value = (savedFont == null || savedFont.isEmpty) ? null : savedFont;
  runApp(const App());
}

const _strings = {
  'quran': {'ar': 'القرآن', 'en': 'Quran', 'ckb': 'قورئان'},
  'prayer': {'ar': 'المواقيت', 'en': 'Prayer', 'ckb': 'کاتەکان'},
  'home': {'ar': 'الرئيسية', 'en': 'Home', 'ckb': 'سەرەکی'},
  'profile': {'ar': 'حسابي', 'en': 'Profile', 'ckb': 'پرۆفایل'},
  'language': {'ar': 'اللغة', 'en': 'Language', 'ckb': 'زمان'},
  'theme': {'ar': 'المظهر', 'en': 'Theme', 'ckb': 'ڕووکار'},
  'dark': {'ar': 'داكن', 'en': 'Dark', 'ckb': 'تاریک'},
  'light': {'ar': 'فاتح', 'en': 'Light', 'ckb': 'ڕووناک'},
  'system': {'ar': 'حسب الجهاز', 'en': 'System', 'ckb': 'سیستەم'},
  'font': {'ar': 'الخط', 'en': 'Font', 'ckb': 'فۆنت'},
  'version': {'ar': 'رقم الإصدار', 'en': 'Version', 'ckb': 'وەشان'},
};

String t(BuildContext c, String k) {
  final code = Localizations.localeOf(c).languageCode;
  return _strings[k]?[code] ?? _strings[k]!['ar']!;
}

class App extends StatelessWidget {
  const App({super.key});
  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String?>(
      valueListenable: appFont,
      builder: (context, font, _) => ValueListenableBuilder2(
      a: themeMode,
      b: appLocale,
      builder: (context, mode, loc) => MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'حبيب الله',
        locale: loc,
        supportedLocales: const [Locale('ar'), Locale('en'), Locale('ckb')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
        ],
        themeMode: mode,
        theme: ThemeData(
            fontFamily: font,
            colorSchemeSeed: const Color(0xFF1B6B5A),
            useMaterial3: true),
        darkTheme: ThemeData(
            fontFamily: font,
            colorSchemeSeed: const Color(0xFF1B6B5A),
            brightness: Brightness.dark,
            useMaterial3: true),
        home: const Shell(),
      ),
    ));
  }
}

class ValueListenableBuilder2<A, B> extends StatelessWidget {
  final ValueNotifier<A> a;
  final ValueNotifier<B> b;
  final Widget Function(BuildContext, A, B) builder;
  const ValueListenableBuilder2(
      {super.key, required this.a, required this.b, required this.builder});
  @override
  Widget build(BuildContext context) => ValueListenableBuilder<A>(
      valueListenable: a,
      builder: (c, av, _) => ValueListenableBuilder<B>(
          valueListenable: b, builder: (c, bv, _) => builder(c, av, bv)));
}

class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  // الترتيب من اليمين: القرآن، المواقيت، الرئيسية، الحساب
  int index = 2;
  @override
  Widget build(BuildContext context) {
    // الواجهة دائماً من اليمين لليسار حتى لو اللغة English
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        body: SafeArea(
          child: IndexedStack(index: index, children: const [
            QuranPage(),
            PrayerPage(),
            HomePage(),
            ProfilePage(),
          ]),
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: index,
          onDestinationSelected: (i) => setState(() => index = i),
          destinations: [
            NavigationDestination(
                icon: const Icon(Icons.menu_book), label: t(context, 'quran')),
            NavigationDestination(
                icon: const Icon(Icons.access_time),
                label: t(context, 'prayer')),
            NavigationDestination(
                icon: const Icon(Icons.home), label: t(context, 'home')),
            NavigationDestination(
                icon: const Icon(Icons.person), label: t(context, 'profile')),
          ],
        ),
      ),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  late Timer timer;
  NextPrayer? _next;
  City? _nextCity;

  // الصلاة القادمة (الفجر/الظهر/المغرب) حسب المدينة المختارة، نعيد الحساب بس إذا فاتت أو تغيرت المدينة
  NextPrayer _getNext() {
    final c = prayerCity.value;
    final now = DateTime.now();
    if (_next == null || _nextCity != c || !_next!.at.isAfter(now)) {
      _next = nextPrayer(c, now);
      _nextCity = c;
    }
    return _next!;
  }

  @override
  void initState() {
    super.initState();
    timer = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
  }

  @override
  void dispose() {
    timer.cancel();
    super.dispose();
  }

  String fmt(Duration d) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${d.inHours}:${two(d.inMinutes % 60)}:${two(d.inSeconds % 60)}';
  }

  @override
  Widget build(BuildContext context) {
    final next = _getNext();
    final left = next.at.difference(DateTime.now());
    final cs = Theme.of(context).colorScheme;
    return ListView(padding: const EdgeInsets.all(16), children: [
      Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
            color: cs.primaryContainer, borderRadius: BorderRadius.circular(16)),
        child: Column(children: [
          Text('صلاة ${next.name} باقي: ${fmt(left.isNegative ? Duration.zero : left)}',
              textAlign: TextAlign.center,
              style:
                  const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          const SizedBox(height: 4),
          Text('${_nextCity!.name} · ${fmtClock(_nextCity!, next.at)}',
              textAlign: TextAlign.center),
        ]),
      ),
      const SizedBox(height: 16),
      const Card(
          child: ListTile(
              title: Text('حديث اليوم'), subtitle: Text('سيُضاف لاحقاً'))),
      const Card(
          child: ListTile(
              title: Text('آية اليوم'), subtitle: Text('سيُضاف لاحقاً'))),
    ]);
  }
}

class ComingSoon extends StatelessWidget {
  final IconData icon;
  final String label;
  const ComingSoon({super.key, required this.icon, required this.label});
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Center(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 64, color: cs.primary),
        const SizedBox(height: 12),
        Text(label, style: const TextStyle(fontSize: 22)),
        const SizedBox(height: 4),
        const Text('قريباً'),
      ]),
    );
  }
}

class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});

  static const langs = {'ar': 'عربي', 'en': 'English', 'ckb': 'كوردى'};

  Future<void> _save() async {
    final p = await SharedPreferences.getInstance();
    await p.setInt('theme', themeMode.value.index);
    await p.setString('lang', appLocale.value.languageCode);
  }

  String _themeName(BuildContext c, ThemeMode m) =>
      t(c, m == ThemeMode.dark ? 'dark' : (m == ThemeMode.light ? 'light' : 'system'));

  void _chooseLang(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: SafeArea(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            for (final e in langs.entries)
              ListTile(
                title: Text(e.value),
                trailing: appLocale.value.languageCode == e.key
                    ? const Icon(Icons.check)
                    : null,
                onTap: () {
                  appLocale.value = Locale(e.key);
                  _save();
                  Navigator.pop(ctx);
                },
              ),
          ]),
        ),
      ),
    );
  }

  String _fontLabel(String? f, List<FontOption> list) {
    if (f == null) return 'العادي';
    for (final o in list) {
      if (o.family == f) return o.label;
    }
    return f;
  }

  Future<void> _saveFont() async {
    final p = await SharedPreferences.getInstance();
    await p.setString('font', appFont.value ?? '');
  }

  void _chooseFont(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: SafeArea(
          child: FutureBuilder<List<FontOption>>(
            future: FontData.load(),
            builder: (c, snap) {
              final opts = <FontOption>[
                const FontOption(null, 'العادي'),
                ...(snap.data ?? const <FontOption>[]),
              ];
              return ConstrainedBox(
                constraints: BoxConstraints(
                    maxHeight: MediaQuery.of(ctx).size.height * 0.75),
                child: ListView(shrinkWrap: true, children: [
                  for (final o in opts)
                    ListTile(
                      title: Text(o.label,
                          style: TextStyle(fontFamily: o.family, fontSize: 20)),
                      subtitle: Text('حبيب الله · القرآن الكريم',
                          style: TextStyle(fontFamily: o.family)),
                      trailing:
                          appFont.value == o.family ? const Icon(Icons.check) : null,
                      onTap: () {
                        appFont.value = o.family;
                        _saveFont();
                        Navigator.pop(ctx);
                      },
                    ),
                ]),
              );
            },
          ),
        ),
      ),
    );
  }

  void _chooseTheme(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: SafeArea(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            for (final m in ThemeMode.values)
              ListTile(
                title: Text(_themeName(context, m)),
                trailing: themeMode.value == m ? const Icon(Icons.check) : null,
                onTap: () {
                  themeMode.value = m;
                  _save();
                  Navigator.pop(ctx);
                },
              ),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder2<ThemeMode, Locale>(
      a: themeMode,
      b: appLocale,
      builder: (context, mode, loc) => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Center(
              child: CircleAvatar(radius: 44, child: Icon(Icons.person, size: 44))),
          const SizedBox(height: 8),
          const Center(child: Text('الاسم', style: TextStyle(fontSize: 18))),
          const Divider(height: 32),
          ListTile(
            leading: const Icon(Icons.language),
            title: Text(t(context, 'language')),
            subtitle: Text(langs[loc.languageCode] ?? 'عربي'),
            trailing: const Icon(Icons.chevron_left),
            onTap: () => _chooseLang(context),
          ),
          ListTile(
            leading: const Icon(Icons.brightness_6),
            title: Text(t(context, 'theme')),
            subtitle: Text(_themeName(context, mode)),
            trailing: const Icon(Icons.chevron_left),
            onTap: () => _chooseTheme(context),
          ),
          ValueListenableBuilder<String?>(
            valueListenable: appFont,
            builder: (context, f, _) => ListTile(
              leading: const Icon(Icons.font_download),
              title: Text(t(context, 'font')),
              subtitle: FutureBuilder<List<FontOption>>(
                future: FontData.load(),
                builder: (c, s) => Text(_fontLabel(f, s.data ?? const [])),
              ),
              trailing: const Icon(Icons.chevron_left),
              onTap: () => _chooseFont(context),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.info_outline),
            title: Text(t(context, 'version')),
            subtitle: const Text(appVersion),
          ),
        ],
      ),
    );
  }
}
