import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'daily.dart';
import 'notifications.dart';
import 'prayer.dart';
import 'quran_page.dart';
import 'more.dart';
import 'live_status.dart';
import 'visual_theme.dart';
import 'package:flutter/services.dart';

const appVersion = '1.16.0';

final themeMode = ValueNotifier<ThemeMode>(ThemeMode.system);
final appLocale = ValueNotifier<Locale>(const Locale('ar'));

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(statusBarColor: kIslamicDeep, statusBarIconBrightness: Brightness.light, systemNavigationBarColor: Colors.black, systemNavigationBarIconBrightness: Brightness.light));
  final p = await SharedPreferences.getInstance();
  themeMode.value = ThemeMode.values[p.getInt('theme') ?? 0];
  appLocale.value = Locale(p.getString('lang') ?? 'ar');
  quranSize.value = p.getDouble('qsize') ?? 28;
  final savedFont = p.getString('font');
  appFont.value = (savedFont == null || savedFont.isEmpty) ? null : savedFont;
  await loadPrayerSettings();
  await loadMuezzins();
  runApp(const App());
  unawaited(startPrayerEngine());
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
  'location': {'ar': 'الموقع (المحافظة)', 'en': 'Location (governorate)', 'ckb': 'شوێن (پارێزگا)'},
  'adjust': {'ar': 'تصحيح وقت الأذان', 'en': 'Adhan time correction', 'ckb': 'ڕاستکردنەوەی کاتی بانگ'},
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
        navigatorKey: navKey,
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
            colorSchemeSeed: kIslamicGreen,
            scaffoldBackgroundColor: const Color(0xFFF5F8F2),
            navigationBarTheme: const NavigationBarThemeData(backgroundColor: Color(0xFFF1F5EF), indicatorColor: Color(0xFFD7F1E7)),
            useMaterial3: true),
        darkTheme: ThemeData(
            fontFamily: font,
            colorSchemeSeed: kIslamicGreen,
            scaffoldBackgroundColor: kIslamicDeep,
            brightness: Brightness.dark,
            navigationBarTheme: const NavigationBarThemeData(backgroundColor: kIslamicDeep, indicatorColor: Color(0xFF087B53)),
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
  // الترتيب من اليمين: أكثر، القرآن، الرئيسية، المواقيت، حسابي
  int index = 2;
  @override
  Widget build(BuildContext context) {
    // الواجهة دائماً من اليمين لليسار حتى لو اللغة English
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        body: SafeArea(
          child: IndexedStack(index: index, children: const [
            MorePage(),
            QuranPage(),
            HomePage(),
            PrayerPage(),
            ProfilePage(),
          ]),
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: index,
          onDestinationSelected: (i) => setState(() => index = i),
          destinations: [
            const NavigationDestination(
                icon: Icon(Icons.grid_view), label: 'أكثر'),
            NavigationDestination(
                icon: const Icon(Icons.menu_book), label: t(context, 'quran')),
            NavigationDestination(
                icon: const Icon(Icons.home), label: t(context, 'home')),
            NavigationDestination(
                icon: const Icon(Icons.access_time),
                label: t(context, 'prayer')),
            NavigationDestination(
                icon: const Icon(Icons.person), label: t(context, 'profile')),
          ],
        ),
      ),
    );
  }
}

class HomePage extends StatelessWidget {
  const HomePage({super.key});
  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
      children: [
        const _HomeHeader(),
        const SizedBox(height: 12),
        const NextPrayerBanner(),
        const SizedBox(height: 12),
        const DailyAyahCard(),
      ],
    );
  }
}

class _HomeHeader extends StatelessWidget {
  const _HomeHeader();
  @override Widget build(BuildContext context) => const IslamicPageHeader(title:'حبيب الله',subtitle:'رفيقك اليومي للعبادة',icon:Icons.mosque_rounded,height:205);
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
          ValueListenableBuilder<PrayerSettings>(
            valueListenable: prayerSettings,
            builder: (context, ps, _) => ListTile(
              leading: const Icon(Icons.location_on),
              title: Text(t(context, 'location')),
              subtitle: Text(governorates[ps.gov].name),
              trailing: const Icon(Icons.chevron_left),
              onTap: () => pickGovernorate(context),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.tune),
            title: Text(t(context, 'adjust')),
            trailing: const Icon(Icons.chevron_left),
            onTap: () => openCorrection(context),
          ),
          ValueListenableBuilder<int>(
            valueListenable: notifMode,
            builder: (context, nm, _) => ListTile(
              leading: const Icon(Icons.notifications_active),
              title: const Text('نمط إشعار الصلاة'),
              subtitle: Text(notifModeNames[nm]),
              trailing: const Icon(Icons.chevron_left),
              onTap: () => chooseNotifMode(context),
            ),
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
