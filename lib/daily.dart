import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'prayer.dart' show iraqNow;

// آية اليوم: تتغير الساعة 12:00 ص بتوقيت العراق، واختيارها عشوائي لكنه ثابت طوال اليوم
class DailyAyah {
  final String text;
  final String surah;
  final int number;
  const DailyAyah(this.text, this.surah, this.number);
}

Future<DailyAyah?> loadDailyAyah(DateTime day) async {
  try {
    final raw = await rootBundle.loadString('assets/quran.json');
    final surahs = (jsonDecode(raw)['data']['surahs'] as List);
    final total = surahs.fold<int>(0, (a, s) => a + (s['ayahs'] as List).length);
    final seed = day.year * 10000 + day.month * 100 + day.day;
    var idx = math.Random(seed).nextInt(total);
    for (final s in surahs) {
      final ays = s['ayahs'] as List;
      if (idx < ays.length) {
        final a = ays[idx];
        var text = (a['text'] as String).trim();
        final n = a['numberInSurah'] as int;
        // الـ API يضيف البسملة لأول آية من كل سورة (عدا الفاتحة)
        if (n == 1 && (s['number'] as int) != 1 && text.startsWith('بِسْمِ')) {
          final parts = text.split(' ');
          if (parts.length > 4) text = parts.sublist(4).join(' ');
        }
        return DailyAyah(text, s['name'] as String, n);
      }
      idx -= ays.length;
    }
  } catch (_) {}
  return null;
}

class DailyAyahCard extends StatefulWidget {
  const DailyAyahCard({super.key});
  @override
  State<DailyAyahCard> createState() => _DailyAyahCardState();
}

class _DailyAyahCardState extends State<DailyAyahCard> {
  Timer? _timer;
  late DateTime _day;
  late Future<DailyAyah?> _f;

  DateTime _today() {
    final n = iraqNow();
    return DateTime.utc(n.year, n.month, n.day);
  }

  @override
  void initState() {
    super.initState();
    _day = _today();
    _f = loadDailyAyah(_day);
    // نفحص كل دقيقة: إذا تغيّر التاريخ (12:00 ص) نبدّل الآية
    _timer = Timer.periodic(const Duration(minutes: 1), (_) {
      final d = _today();
      if (d != _day && mounted) {
        setState(() {
          _day = d;
          _f = loadDailyAyah(d);
        });
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Card(
      color: const Color(0xFF0B4A3A),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: Color(0xFFD4B85A), width: 1.2),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: FutureBuilder<DailyAyah?>(
          future: _f,
          builder: (c, snap) {
            final a = snap.data;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.auto_awesome, color: Color(0xFFE7CE79)),
                    SizedBox(width: 8),
                    Text(
                      'آية اليوم',
                      style: TextStyle(
                        color: Color(0xFFE7CE79),
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (a == null)
                  Text(
                    snap.connectionState == ConnectionState.done
                        ? 'تعذّر تحميل الآية'
                        : '...',
                    style: const TextStyle(color: Colors.white),
                  )
                else ...[
                  Text(
                    a.text,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      height: 1.8,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Center(
                    child: Text(
                      '${a.surah} · الآية ${a.number}',
                      style: TextStyle(color: colors.secondary),
                    ),
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}
