import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' show FontFeature;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_compass/flutter_compass.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'brand_widgets.dart';
import 'dua_library.dart';
import 'calendar_page.dart';

class MorePage extends StatelessWidget {
  const MorePage({super.key});

  void _open(BuildContext context, Widget page) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: ListView(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
        children: [
          const BrandedHeader(
            title: 'أكثر',
            subtitle: 'أدوات وعبادات تساعدك في يومك',
            icon: Icons.grid_view_rounded,
            height: 350,
          ),
          const SizedBox(height: 12),
          GridView.extent(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            maxCrossAxisExtent: 220,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 0.82,
            children: [
              _MoreTile(
                icon: Icons.explore_outlined,
                title: 'القبلة',
                subtitle: 'اتجاه الكعبة والمسافة إلى مكة',
                onTap: () => _open(context, const QiblaPage()),
              ),
              _MoreTile(
                icon: Icons.menu_book_outlined,
                title: 'الأدعية والزيارات',
                subtitle: 'مكتبة منظمة مع المصادر والبحث والتصنيف',
                onTap: () => _open(context, const DuaLibraryPage()),
              ),
              _MoreTile(
                icon: Icons.calendar_month_outlined,
                title: 'تقويم المناسبات',
                subtitle: 'المناسبات والأعياد والذكرى بالشهور الهجرية',
                onTap: () => _open(context, const HijriCalendarPage()),
              ),
              _MoreTile(
                icon: Icons.tune,
                title: 'المسبحة الإلكترونية',
                subtitle: 'مسبحة مفتوحة وتسبيح أم البنين والزهراء (ع)',
                onTap: () => _open(context, const TasbeehPage()),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MoreTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _MoreTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      color: const Color(0xFF052C1D),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(30),
        side: const BorderSide(color: Color(0xFFD4B85A), width: 1.8),
      ),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 92,
                height: 92,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: const RadialGradient(
                    colors: [Color(0xFF176B43), Color(0xFF052C1D)],
                  ),
                  border: Border.all(
                    color: const Color(0xFFD4B85A).withOpacity(0.7),
                    width: 1.3,
                  ),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x66000000),
                      blurRadius: 12,
                      offset: Offset(0, 5),
                    ),
                  ],
                ),
                child: Icon(icon, size: 54, color: const Color(0xFFFFD968)),
              ),
              const SizedBox(height: 12),
              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 18,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                subtitle,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: Colors.white.withOpacity(0.78),
                  fontSize: 13,
                ),
              ),
              const Spacer(),
              const Align(
                alignment: AlignmentDirectional.centerEnd,
                child: CircleAvatar(
                  radius: 14,
                  backgroundColor: Color(0xFF052C1D),
                  foregroundColor: Color(0xFFFFD968),
                  child: Icon(Icons.chevron_left,
                      size: 20, color: Color(0xFFFFD968)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class QiblaPage extends StatefulWidget {
  const QiblaPage({super.key});

  @override
  State<QiblaPage> createState() => _QiblaPageState();
}

class _QiblaPageState extends State<QiblaPage> {
  Position? _position;
  bool _loading = true;
  String? _locationError;

  @override
  void initState() {
    super.initState();
    _determineLocation();
  }

  Future<void> _determineLocation() async {
    setState(() {
      _loading = true;
      _locationError = null;
    });

    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        throw const _QiblaLocationException('خدمة الموقع متوقفة؛ فعّلها ثم أعد المحاولة.');
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied) {
        throw const _QiblaLocationException('لم يتم منح إذن الموقع.');
      }
      if (permission == LocationPermission.deniedForever) {
        throw const _QiblaLocationException(
            'إذن الموقع مرفوض نهائياً. فعّله من إعدادات التطبيق.');
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 20),
        ),
      );
      if (!mounted) return;
      setState(() {
        _position = position;
        _loading = false;
      });
    } on _QiblaLocationException catch (error) {
      if (!mounted) return;
      setState(() {
        _locationError = error.message;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _locationError = 'تعذّر تحديد الموقع: $error';
        _loading = false;
      });
    }
  }

  Future<void> _calibrationHelp() async {
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('معايرة البوصلة'),
        content: const Text(
            'أبعد الهاتف عن المغناطيس والمعادن ومكبرات الصوت. حرّك الهاتف على شكل رقم 8 عدة مرات، ثم أعد تحديد الموقع.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('حسناً'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final position = _position;
    final bearing =
        position == null ? null : _bearingToKaaba(position.latitude, position.longitude);
    final distance =
        position == null ? null : _distanceToKaaba(position.latitude, position.longitude);
    final colors = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('القبلة')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        children: [
          if (_loading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 40),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_locationError != null)
            Card(
              color: colors.errorContainer,
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  children: [
                    Icon(Icons.location_off_outlined,
                        size: 40, color: colors.onErrorContainer),
                    const SizedBox(height: 12),
                    Text(
                      _locationError!,
                      textAlign: TextAlign.center,
                      style: TextStyle(color: colors.onErrorContainer),
                    ),
                  ],
                ),
              ),
            )
          else
            StreamBuilder<CompassEvent>(
              stream: FlutterCompass.events,
              builder: (context, snapshot) {
                final heading = snapshot.data?.heading;
                final accuracy = snapshot.data?.accuracy;
                final sensorUnavailable = snapshot.hasError ||
                    heading == null ||
                    (accuracy != null && accuracy <= 0);
                return Column(
                  children: [
                    Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 28, vertical: 10),
                      decoration: BoxDecoration(
                        color: const Color(0xFF063A1D),
                        border: Border.all(
                            color: const Color(0xFFE2B544), width: 1.5),
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: const Text(
                        'اتجاه القبلة',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Color(0xFFFFE7A0),
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    SizedBox(
                      height: 340,
                      child: Center(
                        child: AspectRatio(
                          aspectRatio: 1,
                          child: CustomPaint(
                            painter: _CompassPainter(
                              heading: heading ?? 0,
                              qiblaBearing: bearing!,
                              hasHeading: heading != null,
                            ),
                          ),
                        ),
                      ),
                    ),
                    Text(
                      bearing!.round() == 360
                          ? 'اتجاه القبلة: 0°'
                          : 'اتجاه القبلة: ${bearing.round()}° من الشمال',
                      style: Theme.of(context).textTheme.titleLarge,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'المسافة التقريبية إلى مكة: ${_formatDistance(distance!)}',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyLarge,
                    ),
                    const SizedBox(height: 16),
                    if (sensorUnavailable)
                      const _CompassNotice(
                        text:
                            'مستشعر البوصلة غير متاح أو يحتاج إلى معايرة. حرّك الهاتف على شكل رقم 8.',
                        icon: Icons.warning_amber_rounded,
                      )
                    else
                      const _CompassNotice(
                        text:
                            'إذا كان الاتجاه غير ثابت، أبعد الهاتف عن المعادن والأجهزة المغناطيسية وحرّكه على شكل رقم 8.',
                        icon: Icons.info_outline,
                      ),
                  ],
                );
              },
            ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: _loading ? null : _determineLocation,
            icon: const Icon(Icons.my_location),
            label: const Text('إعادة تحديد الموقع'),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _calibrationHelp,
            icon: const Icon(Icons.explore),
            label: const Text('معايرة البوصلة'),
          ),
        ],
      ),
    );
  }
}

class _QiblaLocationException implements Exception {
  final String message;
  const _QiblaLocationException(this.message);
}

class _CompassNotice extends StatelessWidget {
  final String text;
  final IconData icon;

  const _CompassNotice({required this.text, required this.icon});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Icon(icon, color: Theme.of(context).colorScheme.primary),
            const SizedBox(width: 10),
            Expanded(child: Text(text)),
          ],
        ),
      ),
    );
  }
}

class _CompassPainter extends CustomPainter {
  final double heading;
  final double qiblaBearing;
  final bool hasHeading;

  const _CompassPainter({
    required this.heading,
    required this.qiblaBearing,
    required this.hasHeading,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2 - 8;
    const gold = Color(0xFFE9B83F);
    const paleGold = Color(0xFFFFE7A0);

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0xFF296331), Color(0xFF073C1D), Color(0xFF022B14)],
          stops: [0, 0.68, 1],
        ).createShader(Rect.fromCircle(center: center, radius: radius)),
    );
    for (final ring in [
      (radius, 5.0, gold),
      (radius - 7, 1.5, paleGold),
      (radius - 17, 3.0, gold),
      (radius * 0.57, 1.5, gold),
    ]) {
      canvas.drawCircle(
        center,
        ring.$1,
        Paint()
          ..color = ring.$3
          ..style = PaintingStyle.stroke
          ..strokeWidth = ring.$2,
      );
    }

    for (var degree = 0; degree < 360; degree += 5) {
      final angle = (degree - heading) * math.pi / 180 - math.pi / 2;
      final isMajor = degree % 30 == 0;
      final inner = radius - (isMajor ? 25 : 13);
      final start = Offset(
        center.dx + math.cos(angle) * inner,
        center.dy + math.sin(angle) * inner,
      );
      final end = Offset(
        center.dx + math.cos(angle) * (radius - 5),
        center.dy + math.sin(angle) * (radius - 5),
      );
      canvas.drawLine(
        start,
        end,
        Paint()
          ..color = isMajor ? paleGold : gold.withOpacity(0.62)
          ..strokeWidth = isMajor ? 2.4 : 1.1,
      );

      if (degree % 45 == 0) {
        final label = switch (degree) {
          0 => 'N',
          45 => 'NE',
          90 => 'E',
          135 => 'SE',
          180 => 'S',
          225 => 'SW',
          270 => 'W',
          _ => 'NW',
        };
        final position = Offset(
          center.dx + math.cos(angle) * (radius - 43),
          center.dy + math.sin(angle) * (radius - 43),
        );
        final text = TextPainter(
          text: TextSpan(
            text: label,
            style: TextStyle(
              color: degree % 90 == 0 ? paleGold : gold,
              fontSize: degree % 90 == 0 ? 18 : 12,
              fontWeight: FontWeight.bold,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        text.paint(canvas, position - Offset(text.width / 2, text.height / 2));
      }
    }

    if (hasHeading) {
      final qiblaAngle =
          (qiblaBearing - heading) * math.pi / 180 - math.pi / 2;
      final base = Offset(
        center.dx + math.cos(qiblaAngle) * (radius * 0.47),
        center.dy + math.sin(qiblaAngle) * (radius * 0.47),
      );
      final tip = Offset(
        center.dx + math.cos(qiblaAngle) * (radius * 0.72),
        center.dy + math.sin(qiblaAngle) * (radius * 0.72),
      );
      final side = qiblaAngle + math.pi / 2;
      final width = radius * 0.055;
      final needle = Path()
        ..moveTo(tip.dx, tip.dy)
        ..lineTo(base.dx + math.cos(side) * width,
            base.dy + math.sin(side) * width)
        ..lineTo(base.dx - math.cos(side) * width,
            base.dy - math.sin(side) * width)
        ..close();
      canvas.drawPath(needle, Paint()..color = gold);
      canvas.drawLine(
        tip,
        base,
        Paint()
          ..color = paleGold
          ..strokeWidth = 1.5,
      );
    }

    final kaabaWidth = radius * 0.43;
    final kaabaHeight = radius * 0.26;
    final kaabaTop = center.dy - kaabaHeight * 0.68;
    final kaabaLeft = center.dx - kaabaWidth / 2;
    final kaabaRight = center.dx + kaabaWidth / 2;
    final kaabaBottom = kaabaTop + kaabaHeight;
    final kaaba = Path()
      ..moveTo(kaabaLeft, kaabaTop + kaabaHeight * 0.15)
      ..lineTo(center.dx, kaabaTop)
      ..lineTo(kaabaRight, kaabaTop + kaabaHeight * 0.15)
      ..lineTo(kaabaRight, kaabaBottom)
      ..lineTo(kaabaLeft, kaabaBottom)
      ..close();
    canvas.drawShadow(kaaba, Colors.black.withOpacity(0.45), 5, true);
    canvas.drawPath(kaaba, Paint()..color = const Color(0xFF10130F));
    canvas.drawPath(
      Path()
        ..moveTo(kaabaLeft, kaabaTop + kaabaHeight * 0.15)
        ..lineTo(center.dx, kaabaTop)
        ..lineTo(kaabaRight, kaabaTop + kaabaHeight * 0.15)
        ..lineTo(kaabaRight, kaabaTop + kaabaHeight * 0.3)
        ..lineTo(center.dx, kaabaTop + kaabaHeight * 0.16)
        ..lineTo(kaabaLeft, kaabaTop + kaabaHeight * 0.3)
        ..close(),
      Paint()..color = gold,
    );
    canvas.drawRect(
      Rect.fromLTRB(kaabaLeft, kaabaTop + kaabaHeight * 0.33, kaabaRight,
          kaabaTop + kaabaHeight * 0.42),
      Paint()..color = const Color(0xFFD8A72F),
    );
    canvas.drawRect(
      Rect.fromLTRB(
        center.dx - kaabaWidth * 0.09,
        kaabaTop + kaabaHeight * 0.48,
        center.dx + kaabaWidth * 0.02,
        kaabaBottom,
      ),
      Paint()..color = const Color(0xFF8F6A23),
    );
    canvas.drawLine(
      Offset(center.dx - kaabaWidth * 0.09, kaabaTop + kaabaHeight * 0.48),
      Offset(center.dx - kaabaWidth * 0.09, kaabaBottom),
      Paint()
        ..color = paleGold
        ..strokeWidth = 1,
    );
    canvas.drawCircle(
      center,
      radius * 0.025,
      Paint()..color = paleGold,
    );

    final northTip = Offset(center.dx, center.dy - radius + 7);
    final northPath = Path()
      ..moveTo(northTip.dx, northTip.dy)
      ..lineTo(northTip.dx - 8, northTip.dy + 15)
      ..lineTo(northTip.dx + 8, northTip.dy + 15)
      ..close();
    canvas.drawPath(northPath, Paint()..color = paleGold);
    canvas.drawCircle(center, radius * 0.57, Paint()
      ..color = gold.withOpacity(0.12)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1);
  }

  @override
  bool shouldRepaint(covariant _CompassPainter oldDelegate) =>
      oldDelegate.heading != heading ||
      oldDelegate.qiblaBearing != qiblaBearing ||
      oldDelegate.hasHeading != hasHeading;
}

double _bearingToKaaba(double latitude, double longitude) {
  const kaabaLatitude = 21.4225;
  const kaabaLongitude = 39.8262;
  final lat1 = latitude * math.pi / 180;
  final lat2 = kaabaLatitude * math.pi / 180;
  final deltaLongitude = (kaabaLongitude - longitude) * math.pi / 180;
  final y = math.sin(deltaLongitude) * math.cos(lat2);
  final x = math.cos(lat1) * math.sin(lat2) -
      math.sin(lat1) * math.cos(lat2) * math.cos(deltaLongitude);
  return (math.atan2(y, x) * 180 / math.pi + 360) % 360;
}

double _distanceToKaaba(double latitude, double longitude) {
  const earthRadiusKm = 6371.0;
  const kaabaLatitude = 21.4225;
  const kaabaLongitude = 39.8262;
  final lat1 = latitude * math.pi / 180;
  final lat2 = kaabaLatitude * math.pi / 180;
  final deltaLatitude = lat2 - lat1;
  final deltaLongitude = (kaabaLongitude - longitude) * math.pi / 180;
  final a = math.sin(deltaLatitude / 2) * math.sin(deltaLatitude / 2) +
      math.cos(lat1) *
          math.cos(lat2) *
          math.sin(deltaLongitude / 2) *
          math.sin(deltaLongitude / 2);
  return 2 * earthRadiusKm * math.asin(math.sqrt(a));
}

String _formatDistance(double distanceKm) => distanceKm < 1
    ? '${(distanceKm * 1000).round()} متر'
    : '${distanceKm.round()} كم';

class TasbeehPage extends StatelessWidget {
  const TasbeehPage({super.key});

  Future<void> _openCustom(
    BuildContext context, {
    required String storageKey,
    required String title,
  }) async {
    final preferences = await SharedPreferences.getInstance();
    final previous = _readCounterState(preferences, storageKey);
    final config = await _showTasbeehConfig(
      context,
      title: title,
      initialText: previous['zikr'] as String? ?? '',
      initialTarget: previous['target'] as int? ?? 0,
    );
    if (config == null || !context.mounted) return;

    final sameConfig = previous['zikr'] == config.zikr &&
        previous['target'] == config.target;
    await preferences.setString(
      storageKey,
      jsonEncode({
        'zikr': config.zikr,
        'target': config.target,
        'count': sameConfig ? previous['count'] ?? 0 : 0,
      }),
    );
    if (!context.mounted) return;
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => _TasbeehCounterPage(
          title: title,
          storageKey: storageKey,
          config: config,
        ),
      ),
    );
  }

  void _openZahra(BuildContext context) {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => const _TasbeehCounterPage(
          title: 'تسبيح الزهراء (ع)',
          storageKey: 'tasbeeh_zahra',
          isZahra: true,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('المسبحة الإلكترونية')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _MoreTile(
            icon: Icons.touch_app_outlined,
            title: 'المسبحة المفتوحة',
            subtitle: 'اختر الذكر والعدد بنفسك',
            onTap: () => _openCustom(
              context,
              storageKey: 'tasbeeh_open',
              title: 'المسبحة المفتوحة',
            ),
          ),
          const SizedBox(height: 12),
          _MoreTile(
            icon: Icons.favorite_border,
            title: 'تسبيح أم البنين',
            subtitle: 'ذكر وهدف مخصصان مع حفظ التقدم',
            onTap: () => _openCustom(
              context,
              storageKey: 'tasbeeh_umm_al_banin',
              title: 'تسبيح أم البنين',
            ),
          ),
          const SizedBox(height: 12),
          _MoreTile(
            icon: Icons.auto_awesome_outlined,
            title: 'تسبيح الزهراء (ع)',
            subtitle: '٣٤ تكبيرة، ٣٣ تحميدة، ٣٣ تسبيحة',
            onTap: () => _openZahra(context),
          ),
        ],
      ),
    );
  }
}

class _TasbeehConfig {
  final String zikr;
  final int target;

  const _TasbeehConfig({required this.zikr, required this.target});
}

Future<_TasbeehConfig?> _showTasbeehConfig(
  BuildContext context, {
  required String title,
  required String initialText,
  required int initialTarget,
}) async {
  final zikrController = TextEditingController(text: initialText);
  final targetController = TextEditingController(
    text: initialTarget == 0 ? '' : '$initialTarget',
  );
  final result = await showDialog<_TasbeehConfig>(
    context: context,
    builder: (context) {
      String? error;
      return Directionality(
        textDirection: TextDirection.rtl,
        child: StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
            title: Text(title),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: zikrController,
                  autofocus: true,
                  decoration: const InputDecoration(
                    labelText: 'الذكر',
                    hintText: 'اكتب الذكر الذي تريد تكراره',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: targetController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'العدد المستهدف',
                    hintText: 'اختياري، اتركه فارغاً للعد المفتوح',
                  ),
                ),
                if (error != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    error!,
                    style: TextStyle(color: Theme.of(context).colorScheme.error),
                  ),
                ],
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('إلغاء'),
              ),
              FilledButton(
                onPressed: () {
                  final zikr = zikrController.text.trim();
                  final targetText = targetController.text.trim();
                  final target =
                      targetText.isEmpty ? 0 : int.tryParse(targetText);
                  if (zikr.isEmpty || target == null || target < 0) {
                    setDialogState(() {
                      error = zikr.isEmpty
                          ? 'اكتب الذكر أولاً.'
                          : 'أدخل عدداً صحيحاً غير سالب.';
                    });
                    return;
                  }
                  Navigator.pop(
                    context,
                    _TasbeehConfig(zikr: zikr, target: target),
                  );
                },
                child: const Text('ابدأ'),
              ),
            ],
          ),
        ),
      );
    },
  );
  zikrController.dispose();
  targetController.dispose();
  return result;
}

final ValueNotifier<bool> _tasbeehHaptics = ValueNotifier<bool>(true);

class _TasbeehCounterPage extends StatefulWidget {
  final String title;
  final String storageKey;
  final _TasbeehConfig? config;
  final bool isZahra;

  const _TasbeehCounterPage({
    required this.title,
    required this.storageKey,
    this.config,
    this.isZahra = false,
  });

  @override
  State<_TasbeehCounterPage> createState() => _TasbeehCounterPageState();
}

class _TasbeehCounterPageState extends State<_TasbeehCounterPage> {
  int _count = 0;
  int _stage = 0;
  bool _loaded = false;

  static const _zahraPhrases = [
    'الله أكبر',
    'الحمد لله',
    'سبحان الله',
  ];
  static const _zahraTargets = [34, 33, 33];
  static const _zahraLabels = ['تكبيرة', 'تحميدة', 'تسبيحة'];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final preferences = await SharedPreferences.getInstance();
    final state = _readCounterState(preferences, widget.storageKey);
    _tasbeehHaptics.value = preferences.getBool('tasbeeh_haptics') ?? true;
    if (!mounted) return;
    setState(() {
      _count = state['count'] as int? ?? 0;
      _stage = state['stage'] as int? ?? 0;
      if (_stage < 0 || _stage > 3) _stage = 0;
      _loaded = true;
    });
  }

  Future<void> _save() async {
    final preferences = await SharedPreferences.getInstance();
    final previous = _readCounterState(preferences, widget.storageKey);
    await preferences.setString(
      widget.storageKey,
      jsonEncode({
        ...previous,
        if (widget.isZahra) 'stage': _stage,
        'count': _count,
      }),
    );
  }

  int get _target =>
      widget.isZahra ? (_stage < 3 ? _zahraTargets[_stage] : 33) : widget.config!.target;

  bool get _complete =>
      widget.isZahra ? _stage >= 3 : _target > 0 && _count >= _target;

  String get _phrase => widget.isZahra
      ? (_stage < 3 ? _zahraPhrases[_stage] : _zahraPhrases.last)
      : widget.config!.zikr;

  String get _counterLabel {
    if (widget.isZahra) {
      if (_stage >= 3) return 'اكتمل تسبيح الزهراء (ع)';
      return '${_zahraLabels[_stage]} ${_stage + 1} من 3';
    }
    return _target == 0 ? 'عدد مفتوح' : '$_count من $_target';
  }

  Future<void> _increment() async {
    if (!_loaded || _complete) return;
    if (_tasbeehHaptics.value) {
      await HapticFeedback.lightImpact();
    }
    setState(() {
      if (widget.isZahra) {
        _count++;
        if (_count >= _zahraTargets[_stage]) {
          if (_stage == 2) {
            _stage = 3;
          } else {
            _stage++;
            _count = 0;
          }
        }
      } else {
        _count++;
      }
    });
    await _save();
  }

  Future<void> _reset() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('إعادة التصفير؟'),
        content: const Text('سيتم تصفير العداد الحالي.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('تصفير'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      _count = 0;
      _stage = 0;
    });
    await _save();
  }

  Future<void> _setHaptics(bool enabled) async {
    _tasbeehHaptics.value = enabled;
    final preferences = await SharedPreferences.getInstance();
    await preferences.setBool('tasbeeh_haptics', enabled);
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final displayedCount =
        widget.isZahra && _stage >= 3 ? _zahraTargets.last : _count;
    final target = widget.isZahra
        ? (_stage < 3 ? _zahraTargets[_stage] : _zahraTargets.last)
        : _target;
    final progress = target == 0
        ? null
        : (displayedCount / target).clamp(0.0, 1.0).toDouble();

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        actions: [
          IconButton(
            tooltip: 'إعادة التصفير',
            onPressed: _loaded ? _reset : null,
            icon: const Icon(Icons.restart_alt),
          ),
        ],
      ),
      body: !_loaded
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
              children: [
                if (widget.isZahra && _stage < 3)
                  Text(
                    'المرحلة ${_stage + 1} من 3',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                const SizedBox(height: 12),
                Text(
                  _phrase,
                  textAlign: TextAlign.center,
                  style: Theme.of(context)
                      .textTheme
                      .headlineSmall
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                Text(
                  '$_count',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.displayLarge?.copyWith(
                        color: colors.primary,
                        fontWeight: FontWeight.bold,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                ),
                Text(
                  _counterLabel,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                if (progress != null) ...[
                  const SizedBox(height: 14),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: LinearProgressIndicator(
                      value: progress,
                      minHeight: 8,
                    ),
                  ),
                ],
                const SizedBox(height: 24),
                Center(
                  child: SizedBox(
                    width: 184,
                    height: 184,
                    child: FilledButton(
                      onPressed: _complete ? null : _increment,
                      style: FilledButton.styleFrom(
                        shape: const CircleBorder(),
                        elevation: 3,
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.touch_app, size: 36),
                          const SizedBox(height: 8),
                          Text(
                            _complete ? 'اكتمل' : 'سبّح',
                            style: const TextStyle(fontSize: 24),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                ValueListenableBuilder<bool>(
                  valueListenable: _tasbeehHaptics,
                  builder: (context, enabled, _) => SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('اهتزاز خفيف عند الضغط'),
                    value: enabled,
                    onChanged: _setHaptics,
                  ),
                ),
              ],
            ),
    );
  }
}

Map<String, dynamic> _readCounterState(
    SharedPreferences preferences, String key) {
  final raw = preferences.getString(key);
  if (raw == null || raw.isEmpty) return <String, dynamic>{};
  final decoded = jsonDecode(raw);
  if (decoded is Map<String, dynamic>) return decoded;
  return <String, dynamic>{};
}
