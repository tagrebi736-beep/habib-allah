import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

enum DevotionKind { ziyara, dua, sahifa }

enum _SourceBook { mafatih, sahifa }

class _EntrySpec {
  final String title;
  final DevotionKind kind;
  final List<String> tags;
  final _SourceBook source;
  final int? chapterIndex;
  final int? startBlock;
  final int? endBlock;

  const _EntrySpec(
    this.title,
    this.kind,
    this.tags,
    this.source, {
    this.chapterIndex,
    this.startBlock,
    this.endBlock,
  });
}

class _DevotionBlock {
  final String type;
  final String text;

  const _DevotionBlock(this.type, this.text);
}

class _DevotionSection {
  final String title;
  final String sourceReference;
  final List<_DevotionBlock> blocks;

  const _DevotionSection(this.title, this.sourceReference, this.blocks);
}

class _DevotionEntry {
  final String title;
  final DevotionKind kind;
  final List<String> tags;
  final _SourceBook source;
  final List<_DevotionSection> sections;

  const _DevotionEntry({
    required this.title,
    required this.kind,
    required this.tags,
    required this.source,
    required this.sections,
  });

  String get searchText => _normalizeArabic([
        title,
        ...tags,
        for (final section in sections) ...[
          section.title,
          for (final block in section.blocks) block.text,
        ],
      ].join(' '));
}

const _entrySpecs = <_EntrySpec>[
  _EntrySpec('زيارة النبي محمد (ص)', DevotionKind.ziyara,
      ['أهل البيت', 'المدينة', 'يوم السبت'], _SourceBook.mafatih,
      chapterIndex: 15, startBlock: 10, endBlock: 16),
  _EntrySpec('زيارة السيدة فاطمة الزهراء (ع)', DevotionKind.ziyara,
      ['أهل البيت', 'المدينة', 'يوم الأحد'], _SourceBook.mafatih,
      chapterIndex: 15, startBlock: 22, endBlock: 26),
  _EntrySpec('زيارة الإمام علي (ع)', DevotionKind.ziyara,
      ['أهل البيت', 'النجف', 'يوم الأحد'], _SourceBook.mafatih,
      chapterIndex: 15, startBlock: 17, endBlock: 22),
  _EntrySpec('زيارة الإمام الحسن (ع)', DevotionKind.ziyara,
      ['أهل البيت', 'البقيع', 'يوم الاثنين'], _SourceBook.mafatih,
      chapterIndex: 15, startBlock: 28, endBlock: 32),
  _EntrySpec('زيارة الإمام الحسين (ع)', DevotionKind.ziyara,
      ['أهل البيت', 'كربلاء', 'يوم الاثنين'], _SourceBook.mafatih,
      chapterIndex: 15, startBlock: 32, endBlock: 34),
  _EntrySpec('زيارة أئمة البقيع: السجاد والباقر والصادق (ع)', DevotionKind.ziyara,
      ['أهل البيت', 'البقيع', 'يوم الثلاثاء'], _SourceBook.mafatih,
      chapterIndex: 15, startBlock: 34, endBlock: 39),
  _EntrySpec(
      'زيارة أئمة الكاظمية ومشهد وسامراء: الكاظم والرضا والجواد والهادي (ع)',
      DevotionKind.ziyara,
      ['أهل البيت', 'يوم الأربعاء'],
      _SourceBook.mafatih,
      chapterIndex: 15,
      startBlock: 39,
      endBlock: 42),
  _EntrySpec('زيارة الإمام الحسن العسكري (ع)', DevotionKind.ziyara,
      ['أهل البيت', 'سامراء', 'يوم الخميس'], _SourceBook.mafatih,
      chapterIndex: 15, startBlock: 42, endBlock: 45),
  _EntrySpec('زيارة الإمام المهدي (عج)', DevotionKind.ziyara,
      ['أهل البيت', 'الإمام المهدي', 'يوم الجمعة'], _SourceBook.mafatih,
      chapterIndex: 15, startBlock: 45, endBlock: 49),
  _EntrySpec('زيارة عاشوراء', DevotionKind.ziyara,
      ['كربلاء', 'محرم', 'المناسبات'], _SourceBook.mafatih,
      chapterIndex: 36, startBlock: 302, endBlock: 319),
  _EntrySpec('زيارة الأربعين', DevotionKind.ziyara,
      ['كربلاء', 'صفر', 'المناسبات'], _SourceBook.mafatih,
      chapterIndex: 36, startBlock: 353, endBlock: 359),
  _EntrySpec('زيارة أمين الله', DevotionKind.ziyara,
      ['النجف', 'أمير المؤمنين', 'المناسبات'], _SourceBook.mafatih,
      chapterIndex: 33, startBlock: 118, endBlock: 128),
  _EntrySpec('الزيارة الجامعة الكبيرة', DevotionKind.ziyara,
      ['أهل البيت', 'الزيارات الجامعة'], _SourceBook.mafatih,
      chapterIndex: 40, startBlock: 11, endBlock: 29),
  _EntrySpec('زيارة آل ياسين', DevotionKind.ziyara,
      ['الإمام المهدي', 'المناسبات'], _SourceBook.mafatih,
      chapterIndex: 39, startBlock: 77, endBlock: 80),
  _EntrySpec('زيارة الغدير', DevotionKind.ziyara,
      ['النجف', 'عيد الغدير', 'المناسبات'], _SourceBook.mafatih,
      chapterIndex: 33, startBlock: 187, endBlock: 212),
  _EntrySpec('زيارة وارث', DevotionKind.ziyara,
      ['كربلاء', 'الإمام الحسين', 'المناسبات'], _SourceBook.mafatih,
      chapterIndex: 36, startBlock: 121, endBlock: 148),
  _EntrySpec('دعاء كميل', DevotionKind.dua,
      ['ليلة الجمعة', 'المغفرة'], _SourceBook.mafatih,
      chapterIndex: 16, startBlock: 15, endBlock: 28),
  _EntrySpec('دعاء الندبة', DevotionKind.dua,
      ['صباح الجمعة', 'الإمام المهدي'], _SourceBook.mafatih,
      chapterIndex: 39, startBlock: 117, endBlock: 131),
  _EntrySpec('دعاء التوسل', DevotionKind.dua,
      ['الحوائج', 'المناسبات'], _SourceBook.mafatih,
      chapterIndex: 17, startBlock: 6, endBlock: 17),
  _EntrySpec('دعاء الصباح', DevotionKind.dua,
      ['الصباح', 'كل يوم'], _SourceBook.mafatih,
      chapterIndex: 16, startBlock: 6, endBlock: 15),
  _EntrySpec('دعاء العهد', DevotionKind.dua,
      ['الصباح', 'الإمام المهدي'], _SourceBook.mafatih,
      chapterIndex: 39, startBlock: 138, endBlock: 143),
  _EntrySpec('دعاء الجوشن الكبير', DevotionKind.dua,
      ['رمضان', 'أسماء الله'], _SourceBook.mafatih,
      chapterIndex: 16, startBlock: 107, endBlock: 152),
  _EntrySpec('دعاء أبي حمزة الثمالي', DevotionKind.dua,
      ['السحر', 'شهر رمضان'], _SourceBook.mafatih,
      chapterIndex: 20, startBlock: 87, endBlock: 117),
  _EntrySpec(
      'الصحيفة السجادية الكاملة',
      DevotionKind.sahifa,
      ['أدعية الإمام السجاد', 'الأيام', 'المناجاة'],
      _SourceBook.sahifa),
];

final _tagFilters = _entrySpecs
    .expand((spec) => spec.tags)
    .toSet()
    .toList(growable: false);

Future<List<_DevotionEntry>> _loadEntries() async {
  final mafatih = jsonDecode(
    await rootBundle.loadString('assets/dua_sources/mafatih_ar.json'),
  ) as Map<String, dynamic>;
  final sahifa = jsonDecode(
    await rootBundle.loadString('assets/dua_sources/sahifa_ar.json'),
  ) as Map<String, dynamic>;
  final mafatihChapters = mafatih['chapters'] as List<dynamic>;
  final sahifaChapters = sahifa['chapters'] as List<dynamic>;

  return _entrySpecs.map((spec) {
    if (spec.source == _SourceBook.sahifa) {
      return _DevotionEntry(
        title: spec.title,
        kind: spec.kind,
        tags: spec.tags,
        source: spec.source,
        sections: [
          for (final rawChapter in sahifaChapters)
            _readWholeChapter(rawChapter as Map<String, dynamic>),
        ],
      );
    }

    final chapterIndex = spec.chapterIndex!;
    if (chapterIndex >= mafatihChapters.length) {
      throw FormatException('Source chapter $chapterIndex is missing.');
    }
    final chapter = mafatihChapters[chapterIndex] as Map<String, dynamic>;
    return _DevotionEntry(
      title: spec.title,
      kind: spec.kind,
      tags: spec.tags,
      source: spec.source,
      sections: [
        _readChapterRange(
          chapter,
          spec.startBlock!,
          spec.endBlock!,
        ),
      ],
    );
  }).toList(growable: false);
}

_DevotionSection _readWholeChapter(Map<String, dynamic> chapter) {
  final rawBlocks = chapter['blocks'] as List<dynamic>;
  return _DevotionSection(
    chapter['title'] as String,
    chapter['source_ref'] as String,
    _readBlocks(rawBlocks),
  );
}

_DevotionSection _readChapterRange(
  Map<String, dynamic> chapter,
  int start,
  int end,
) {
  final rawBlocks = chapter['blocks'] as List<dynamic>;
  if (start < 0 || end > rawBlocks.length || start >= end) {
    throw RangeError(
      'Invalid source range $start..$end for ${chapter['title']}.',
    );
  }
  return _DevotionSection(
    chapter['title'] as String,
    chapter['source_ref'] as String,
    _readBlocks(rawBlocks.sublist(start, end)),
  );
}

List<_DevotionBlock> _readBlocks(List<dynamic> rawBlocks) => [
      for (final rawBlock in rawBlocks)
        if ((rawBlock as Map<String, dynamic>)['type'] != 'page' &&
            rawBlock['text'] is String &&
            (rawBlock['text'] as String).isNotEmpty)
          _DevotionBlock(
            rawBlock['type'] as String,
            rawBlock['text'] as String,
          ),
    ];

String _normalizeArabic(String value) => value
    .replaceAll(RegExp(r'[\u064B-\u065F\u0670\u0640]'), '')
    .replaceAll(RegExp('[أإآٱ]'), 'ا')
    .replaceAll('ى', 'ي')
    .replaceAll('ک', 'ك')
    .replaceAll('ی', 'ي')
    .toLowerCase();

String _withoutTashkeel(String value) =>
    value.replaceAll(RegExp(r'[\u064B-\u065F\u0670]'), '');

class DuaLibraryPage extends StatefulWidget {
  const DuaLibraryPage({super.key});

  @override
  State<DuaLibraryPage> createState() => _DuaLibraryPageState();
}

class _DuaLibraryPageState extends State<DuaLibraryPage> {
  final _search = TextEditingController();
  DevotionKind? _kind;
  String? _tag;
  late Future<List<_DevotionEntry>> _entriesFuture;

  @override
  void initState() {
    super.initState();
    _entriesFuture = _loadEntries();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final query = _normalizeArabic(_search.text.trim());
    return Scaffold(
      appBar: AppBar(title: const Text('الأدعية والزيارات')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: TextField(
              controller: _search,
              onChanged: (_) => setState(() {}),
              textDirection: TextDirection.rtl,
              decoration: InputDecoration(
                hintText: 'ابحث في الأسماء والنصوص والمناسبات',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: query.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'مسح البحث',
                        onPressed: () {
                          _search.clear();
                          setState(() {});
                        },
                        icon: const Icon(Icons.close),
                      ),
                border: const OutlineInputBorder(),
              ),
            ),
          ),
          SizedBox(
            height: 56,
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              scrollDirection: Axis.horizontal,
              children: [
                _filterChip('الكل', null),
                _filterChip('الزيارات', DevotionKind.ziyara),
                _filterChip('الأدعية', DevotionKind.dua),
                _filterChip('الصحيفة السجادية', DevotionKind.sahifa),
              ],
            ),
          ),
          SizedBox(
            height: 52,
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              scrollDirection: Axis.horizontal,
              children: [
                _tagFilterChip('كل التصنيفات', null),
                for (final tag in _tagFilters) _tagFilterChip(tag, tag),
              ],
            ),
          ),
          Expanded(
            child: FutureBuilder<List<_DevotionEntry>>(
              future: _entriesFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.error_outline, size: 40),
                          const SizedBox(height: 12),
                          const Text(
                            'تعذّر تحميل ملفات النصوص المحلية.',
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 12),
                          FilledButton(
                            onPressed: () => setState(
                              () => _entriesFuture = _loadEntries(),
                            ),
                            child: const Text('إعادة المحاولة'),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                final entries = snapshot.data!.where((entry) {
                  final matchesKind = _kind == null || entry.kind == _kind;
                  final matchesTag = _tag == null || entry.tags.contains(_tag);
                  final matchesQuery =
                      query.isEmpty || entry.searchText.contains(query);
                  return matchesKind && matchesTag && matchesQuery;
                }).toList(growable: false);

                if (entries.isEmpty) {
                  return const Center(child: Text('لا توجد نتائج مطابقة.'));
                }
                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                  itemCount: entries.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final entry = entries[index];
                    return Card(
                      clipBehavior: Clip.antiAlias,
                      child: ListTile(
                        leading: CircleAvatar(
                          child: Icon(_iconFor(entry.kind)),
                        ),
                        title: Text(
                          entry.title,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text(entry.tags.join(' · ')),
                        trailing: const Icon(Icons.chevron_left),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => _DevotionDetailsPage(entry: entry),
                          ),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _filterChip(String label, DevotionKind? kind) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
        child: FilterChip(
          label: Text(label),
          selected: _kind == kind,
          onSelected: (_) => setState(() => _kind = kind),
        ),
      );

  Widget _tagFilterChip(String label, String? tag) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
        child: FilterChip(
          label: Text(label),
          selected: _tag == tag,
          onSelected: (_) => setState(() => _tag = tag),
        ),
      );
}

class _DevotionDetailsPage extends StatefulWidget {
  final _DevotionEntry entry;

  const _DevotionDetailsPage({super.key, required this.entry});

  @override
  State<_DevotionDetailsPage> createState() => _DevotionDetailsPageState();
}

class _DevotionDetailsPageState extends State<_DevotionDetailsPage> {
  double _fontSize = 24;
  bool _showTashkeel = true;

  @override
  Widget build(BuildContext context) {
    final entry = widget.entry;
    return Scaffold(
      appBar: AppBar(
        title: Text(entry.title),
        actions: [
          IconButton(
            tooltip: 'إعدادات القراءة',
            onPressed: _showReadingSettings,
            icon: const Icon(Icons.text_fields),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          Icon(
            _iconFor(entry.kind),
            size: 48,
            color: Theme.of(context).colorScheme.primary,
          ),
          const SizedBox(height: 16),
          Text(
            entry.title,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 16),
          Card(
            child: ListTile(
              leading: const Icon(Icons.offline_pin_outlined),
              title: const Text('متاح دون إنترنت'),
              subtitle: const Text('النصوص محفوظة ضمن ملفات التطبيق المحلية.'),
            ),
          ),
          const SizedBox(height: 8),
          Card(
            child: ListTile(
              leading: const Icon(Icons.headphones_outlined),
              title: const Text('لا يتوفر تسجيل صوتي موثوق لهذا النص'),
              subtitle: const Text('لم نضف مشغلاً أو تسجيلاً غير موثّق.'),
            ),
          ),
          const SizedBox(height: 12),
          if (entry.kind == DevotionKind.sahifa)
            ...entry.sections.map(_buildSahifaChapter)
          else
            ...entry.sections.map(_buildSection),
        ],
      ),
    );
  }

  Widget _buildSahifaChapter(_DevotionSection section) => Card(
        clipBehavior: Clip.antiAlias,
        child: ExpansionTile(
          title: Text(section.title),
          subtitle: Text(section.sourceReference),
          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          children: _buildBlocks(section.blocks),
        ),
      );

  Widget _buildSection(_DevotionSection section) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: _buildBlocks(section.blocks),
      );

  List<Widget> _buildBlocks(List<_DevotionBlock> blocks) => [
        for (final block in blocks)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: block.type == 'h'
                ? Text(
                    _displayText(block.text),
                    textDirection: TextDirection.rtl,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                  )
                : SelectableText(
                    _displayText(block.text),
                    textDirection: TextDirection.rtl,
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      fontSize: _fontSize,
                      height: 1.9,
                    ),
                  ),
          ),
      ];

  String _displayText(String text) =>
      _showTashkeel ? text : _withoutTashkeel(text);

  Future<void> _showReadingSettings() async {
    await showModalBottomSheet<void>(
      context: context,
      builder: (context) => StatefulBuilder(
          builder: (context, setSheetState) => SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('حجم الخط: ${_fontSize.round()}'),
                  Slider(
                    value: _fontSize,
                    min: 18,
                    max: 36,
                    divisions: 9,
                    label: _fontSize.round().toString(),
                    onChanged: (value) {
                      setState(() => _fontSize = value);
                      setSheetState(() {});
                    },
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('إظهار التشكيل'),
                    value: _showTashkeel,
                    onChanged: (value) {
                      setState(() => _showTashkeel = value);
                      setSheetState(() {});
                    },
                  ),
                ],
              ),
            ),
          ),
      ),
    );
  }
}

IconData _iconFor(DevotionKind kind) => switch (kind) {
      DevotionKind.ziyara => Icons.account_balance_outlined,
      DevotionKind.dua => Icons.volunteer_activism_outlined,
      DevotionKind.sahifa => Icons.menu_book_outlined,
    };
