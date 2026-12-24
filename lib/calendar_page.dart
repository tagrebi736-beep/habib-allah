import 'package:flutter/material.dart';

class HijriCalendarPage extends StatefulWidget {
  const HijriCalendarPage({super.key});

  @override
  State<HijriCalendarPage> createState() => _HijriCalendarPageState();
}

class _HijriCalendarPageState extends State<HijriCalendarPage> {
  late int _year;
  late int _month;
  int _selectedDay = 1;
  bool _loading = false;
  String? _error;
  List<CalendarEvent> _events = const [];

  static const _monthNames = [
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

  @override
  void initState() {
    super.initState();
    final today = DateTime.now();
    final hijri = HijriDate.fromGregorian(today);
    _year = hijri.year;
    _month = hijri.month;
    _selectedDay = hijri.day;
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    final events = CalendarEvent.defaultsFor(_year, _month);
    events.sort((a, b) => a.day.compareTo(b.day));

    if (!mounted) return;
    setState(() {
      _events = events;
      _loading = false;
      _error = null;
    });
  }

  void _moveMonth(int delta) {
    var month = _month + delta;
    var year = _year;
    if (month > 12) {
      month = 1;
      year++;
    } else if (month < 1) {
      month = 12;
      year--;
    }
    setState(() {
      _month = month;
      _year = year;
      _selectedDay = 1;
    });
    _load();
  }

  void _goToday() {
    final hijri = HijriDate.fromGregorian(DateTime.now());
    setState(() {
      _year = hijri.year;
      _month = hijri.month;
      _selectedDay = hijri.day;
    });
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final hijriFirst = HijriDate(_year, _month, 1);
    final gregorianFirst = hijriFirst.toGregorian();
    final firstWeekday = (gregorianFirst.weekday + 1) % 7;
    final daysInMonth = HijriDate.daysInMonth(_year, _month);

    final selectedEvents =
        _events.where((event) => event.day == _selectedDay).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('تقويم المناسبات'),
        actions: [
          TextButton(
            onPressed: _goToday,
            child: const Text('اليوم'),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(
                children: [
                  Row(
                    children: [
                      IconButton(
                        onPressed: () => _moveMonth(-1),
                        tooltip: 'الشهر السابق',
                        icon: const Icon(Icons.chevron_right),
                      ),
                      Expanded(
                        child: Text(
                          '${_monthNames[_month - 1]} $_year هـ',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                              fontSize: 20, fontWeight: FontWeight.bold),
                        ),
                      ),
                      IconButton(
                        onPressed: () => _moveMonth(1),
                        tooltip: 'الشهر التالي',
                        icon: const Icon(Icons.chevron_left),
                      ),
                    ],
                  ),
                  if (_year == 1448)
                    const Padding(
                      padding: EdgeInsets.only(bottom: 6),
                      child: Text(
                        'تواريخ مكتب السيد السيستاني لسنة 1448 هـ',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 11),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            clipBehavior: Clip.antiAlias,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                children: [
                  const Row(
                    children: [
                      Expanded(child: Center(child: Text('س'))),
                      Expanded(child: Center(child: Text('أ'))),
                      Expanded(child: Center(child: Text('ح'))),
                      Expanded(child: Center(child: Text('ن'))),
                      Expanded(child: Center(child: Text('ث'))),
                      Expanded(child: Center(child: Text('ر'))),
                      Expanded(child: Center(child: Text('خ'))),
                    ],
                  ),
                  const SizedBox(height: 8),
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: 42,
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 7,
                      mainAxisSpacing: 4,
                      crossAxisSpacing: 4,
                    ),
                    itemBuilder: (context, index) {
                      final day = index - firstWeekday + 1;
                      if (day < 1 || day > daysInMonth) {
                        return const SizedBox();
                      }
                      final gregorian =
                          HijriDate(_year, _month, day).toGregorian();
                      final events =
                          _events.where((event) => event.day == day).toList();
                      final selected = day == _selectedDay;
                      final hasEvents = events.isNotEmpty;

                      return InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => setState(() => _selectedDay = day),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          decoration: BoxDecoration(
                            color: selected
                                ? cs.primaryContainer
                                : hasEvents
                                    ? cs.secondaryContainer
                                    : null,
                            borderRadius: BorderRadius.circular(12),
                            border: selected
                                ? Border.all(color: cs.primary, width: 1.5)
                                : null,
                          ),
                          alignment: Alignment.center,
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                '$day',
                                style: TextStyle(
                                  fontWeight: selected
                                      ? FontWeight.bold
                                      : FontWeight.w600,
                                  color: selected ? cs.onPrimaryContainer : null,
                                ),
                              ),
                              Text(
                                '${gregorian.day}/${gregorian.month}',
                                style: TextStyle(
                                  fontSize: 9,
                                  color: selected
                                      ? cs.onPrimaryContainer
                                      : cs.outline,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'مناسبات اليوم $_selectedDay',
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          if (_loading)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(20),
                child: Center(child: CircularProgressIndicator()),
              ),
            )
          else if (selectedEvents.isEmpty)
            const Card(
              child: ListTile(
                leading: Icon(Icons.event_available),
                title: Text('لا توجد مناسبة مسجلة لهذا اليوم'),
              ),
            )
          else
            ...selectedEvents.map((event) => Card(
                  child: ListTile(
                    leading: const CircleAvatar(
                      child: Icon(Icons.star_outline),
                    ),
                    title: Text(event.title,
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: event.description.isEmpty
                        ? Text(
                            '${_monthNames[_month - 1]} $_selectedDay هـ')
                        : Text(event.description),
                  ),
                )),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                _error!,
                textAlign: TextAlign.center,
                style: TextStyle(color: cs.outline, fontSize: 12),
              ),
            ),
        ],
      ),
    );
  }
}

class CalendarEvent {
  final int day;
  final String title;
  final String description;

  const CalendarEvent(this.day, this.title, [this.description = '']);

  static CalendarEvent? fromMap(Map map) {
    int? day;
    String title = '';
    String description = '';

    int? findInt(List<String> keys) {
      for (final key in keys) {
        for (final entry in map.entries) {
          final k = entry.key.toString().toLowerCase();
          if (k == key ||
              k.contains(key) ||
              k.endsWith('_$key') ||
              k.endsWith('$key')) {
            final value = entry.value;
            final parsed = int.tryParse(value?.toString() ?? '');
            if (parsed != null) return parsed;
            if (value is String) {
              final match = RegExp(r'([0-9]{1,2})').firstMatch(value);
              if (match != null) {
                return int.tryParse(match.group(1)!);
              }
            }
          }
        }
      }
      return null;
    }

    day = findInt(['hijri_day', 'day', 'occasion_day', 'event_day']);

    String? findText(List<String> preferredKeys) {
      for (final preferred in preferredKeys) {
        for (final entry in map.entries) {
          final k = entry.key.toString().toLowerCase();
          if (k == preferred || k.contains(preferred)) {
            final value = entry.value;
            if (value is String && value.trim().isNotEmpty) {
              return value.trim();
            }
          }
        }
      }
      return null;
    }

    title = findText([
          'title_ar',
          'name_ar',
          'event_name_ar',
          'occasion_name_ar',
          'title',
          'name',
          'event_name',
          'occasion_name',
        ]) ??
        '';
    description = findText([
          'description_ar',
          'details_ar',
          'subtitle_ar',
          'description',
          'details',
          'subtitle',
        ]) ??
        '';

    if (day == null || title.isEmpty) return null;
    if (day < 1 || day > 30) return null;
    return CalendarEvent(day, title, description);
  }

  static List<CalendarEvent> defaultsFor(int year, int month) {
    const all = <int, List<CalendarEvent>>{
      1: [
        CalendarEvent(1, 'رأس السنة الهجرية'),
        CalendarEvent(9, 'يوم التاسوعاء'),
        CalendarEvent(10, 'ذكرى عاشوراء - استشهاد الإمام الحسين (ع)'),
        CalendarEvent(25, 'استشهاد الإمام زين العابدين (ع)'),
      ],
      2: [
        CalendarEvent(7, 'استشهاد الإمام الحسن المجتبى (ع)'),
        CalendarEvent(20, 'ذكرى أربعين الإمام الحسين (ع)'),
        CalendarEvent(28, 'استشهاد رسول الله صلى الله عليه وآله'),
      ],
      3: [
        CalendarEvent(1, 'هجرة النبي محمد صلى الله عليه وآله'),
        CalendarEvent(7, 'وفاة زينب بنت فاطمة سلام الله عليها'),
        CalendarEvent(8, 'استشهاد الإمام الحسن العسكري (ع)'),
        CalendarEvent(17, 'مولد النبي محمد صلى الله عليه وآله والإمام الصادق (ع)'),
        CalendarEvent(26, 'وفاة الإمام محمد الباقر (ع)'),
        CalendarEvent(27, 'وفاة خديجة الكبرى سلام الله عليها'),
        CalendarEvent(30, 'وفاة السيدة فاطمة بنت الحسين سلام الله عليها'),
      ],
      4: [
        CalendarEvent(8, 'مولد الإمام الحسن العسكري (ع)'),
        CalendarEvent(10, 'وفاة السيدة أم فروة سلام الله عليها'),
        CalendarEvent(26, 'وفاة الإمام الحسن البصري'),
      ],
      5: [
        CalendarEvent(3, 'استشهاد الإمام زين العابدين (ع)'),
        CalendarEvent(5, 'مولد السيدة زينب سلام الله عليها'),
        CalendarEvent(13, 'وفاة السيدة فاطمة بنت الحسن (ع)'),
        CalendarEvent(20, 'مولد فاطمة بنت موسى سلام الله عليها'),
        CalendarEvent(22, 'وفاة السيدة أم كلثوم بنت علي'),
      ],
      6: [
        CalendarEvent(3, 'وفاة السيدة فاطمة بنت موسى سلام الله عليها'),
        CalendarEvent(10, 'وفاة السيدة أم البنين'),
        CalendarEvent(20, 'مولد السيدة فاطمة الزهراء (ع)'),
        CalendarEvent(22, 'وفاة السيدة فاطمة الزهراء (ع)'),
        CalendarEvent(23, 'وفاة السيدة فاطمة الزهراء (ع)'),
        CalendarEvent(30, 'وفاة السيدة فاطمة الزهراء (ع)'),
      ],
      7: [
        CalendarEvent(1, 'مولد الإمام محمد الباقر (ع)'),
        CalendarEvent(3, 'استشهاد الإمام علي بن الحسين زين العابدين (ع)'),
        CalendarEvent(13, 'مولد أمير المؤمنين علي بن أبي طالب (ع)'),
        CalendarEvent(15, 'استشهاد زيد بن علي (ع)'),
        CalendarEvent(25, 'استشهاد الإمام موسى الكاظم (ع)'),
        CalendarEvent(27, 'ذكرى حادثة المباهلة'),
        CalendarEvent(28, 'وفاة الإمام محمد الباقر (ع)'),
      ],
      8: [
        CalendarEvent(1, 'وفاة الإمام محمد الباقر (ع)'),
        CalendarEvent(3, 'مولد الإمام الحسين (ع)'),
        CalendarEvent(5, 'مولد الإمام زين العابدين (ع)'),
        CalendarEvent(15, 'مولد الإمام المهدي (عج)'),
        CalendarEvent(20, 'وفاة السيدة سكينة بنت الحسين'),
        CalendarEvent(22, 'وفاة الإمام الحسن العسكري (ع)'),
      ],
      9: [
        CalendarEvent(1, 'بداية شهر رمضان'),
        CalendarEvent(4, 'مولد السيدة فاطمة بنت الحسين'),
        CalendarEvent(5, 'مولد السيدة فاطمة الزهراء (ع)'),
        CalendarEvent(10, 'وفاة السيدة خديجة الكبرى (ع)'),
        CalendarEvent(15, 'مولد الإمام الحسن المجتبى (ع)'),
        CalendarEvent(17, 'وفاة أروى بنت هلال'),
        CalendarEvent(19, 'ضربة الإمام علي (ع)'),
        CalendarEvent(21, 'استشهاد أمير المؤمنين علي بن أبي طالب (ع)'),
        CalendarEvent(23, 'ليلة القدر'),
        CalendarEvent(27, 'ليلة القدر المباركة'),
        CalendarEvent(29, 'ليلة القدر المباركة'),
      ],
      10: [
        CalendarEvent(1, 'عيد الفطر المبارك'),
        CalendarEvent(3, 'وفاة السيدة زينب سلام الله عليها'),
        CalendarEvent(8, 'استشهاد الإمام السجاد (ع)'),
        CalendarEvent(16, 'وفاة الإمام جعفر الصادق (ع)'),
        CalendarEvent(25, 'استشهاد الإمام جعفر الصادق (ع)'),
        CalendarEvent(27, 'وفاة الإمام محمد الجواد (ع)'),
      ],
      11: [
        CalendarEvent(1, 'مولد الإمام محمد الجواد (ع)'),
        CalendarEvent(11, 'مولد الإمام علي بن موسى الرضا (ع)'),
        CalendarEvent(13, 'وفاة أم كلثوم بنت علي'),
        CalendarEvent(23, 'وفاة الإمام موسى الكاظم (ع)'),
        CalendarEvent(29, 'استشهاد الإمام محمد الجواد (ع)'),
      ],
      12: [
        CalendarEvent(7, 'استشهاد الإمام محمد الباقر (ع)'),
        CalendarEvent(9, 'يوم عرفات'),
        CalendarEvent(10, 'عيد الأضحى المبارك'),
        CalendarEvent(18, 'عيد الغدير'),
        CalendarEvent(19, 'وفاة الإمام علي بن أبي طالب (ع)'),
        CalendarEvent(20, 'مولد الإمام علي بن أبي طالب (ع)'),
        CalendarEvent(24, 'عيد المباهلة'),
        CalendarEvent(25, 'ذو الحجة - ميلاد الإمام الحسن العسكري (ع)'),
        CalendarEvent(26, 'وفاة الإمام جعفر الصادق (ع)'),
        CalendarEvent(30, 'وفاة الإمام محمد الباقر (ع)'),
      ],
    };
    return all[month] ?? const [];
  }
}

class HijriDate {
  final int year;
  final int month;
  final int day;

  const HijriDate(this.year, this.month, this.day);

  static const _official1448Starts = [
    '2026-06-17',
    '2026-07-16',
    '2026-08-15',
    '2026-09-13',
    '2026-10-13',
    '2026-11-12',
    '2026-12-11',
    '2027-01-10',
    '2027-02-09',
    '2027-03-10',
    '2027-04-09',
    '2027-05-08',
  ];

  static const _official1448Lengths = [
    29,
    30,
    29,
    30,
    30,
    29,
    30,
    30,
    29,
    30,
    29,
    29,
  ];

  static int daysInMonth(int year, int month) {
    if (year == 1448) return _official1448Lengths[month - 1];
    return month.isOdd ? 30 : 29;
  }

  static HijriDate fromGregorian(DateTime date) {
    final day = DateTime(date.year, date.month, date.day);

    for (var month = 0; month < 12; month++) {
      final start = DateTime.parse(_official1448Starts[month]);
      final length = _official1448Lengths[month];
      final end = start.add(Duration(days: length));
      if (!day.isBefore(start) && day.isBefore(end)) {
        return HijriDate(
          1448,
          month + 1,
          day.difference(start).inDays + 1,
        );
      }
    }

    for (var year = 1400; year <= 1500; year++) {
      if (year == 1448) continue;
      var start = _tabularYearStart(year);
      for (var month = 1; month <= 12; month++) {
        final length = daysInMonth(year, month);
        final end = start.add(Duration(days: length));
        if (!day.isBefore(start) && day.isBefore(end)) {
          return HijriDate(year, month, day.difference(start).inDays + 1);
        }
        start = end;
      }
    }
    return const HijriDate(1448, 1, 1);
  }

  DateTime toGregorian() {
    if (year == 1448) {
      final start = DateTime.parse(_official1448Starts[month - 1]);
      return start.add(Duration(days: day - 1));
    }

    var start = _tabularYearStart(year);
    for (var m = 1; m < month; m++) {
      start = start.add(Duration(days: daysInMonth(year, m)));
    }
    return start.add(Duration(days: day - 1));
  }

  static DateTime _tabularYearStart(int year) {
    var start = DateTime.parse(_official1448Starts.first);
    if (year >= 1448) {
      for (var y = 1448; y < year; y++) {
        start = start.add(Duration(days: _yearLength(y)));
      }
    } else {
      for (var y = year; y < 1448; y++) {
        start = start.subtract(Duration(days: _yearLength(y)));
      }
    }
    return start;
  }

  static int _yearLength(int year) {
    const leapYears = {2, 5, 7, 10, 13, 16, 18, 21, 24, 26, 29};
    return leapYears.contains(year % 30) ? 355 : 354;
  }
}
