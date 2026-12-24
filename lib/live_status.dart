import 'dart:async';

import 'package:battery_plus/battery_plus.dart';
import 'package:flutter/material.dart';

class LiveStatusBar extends StatefulWidget {
  final double height;
  const LiveStatusBar({super.key, this.height = 300});

  @override
  State<LiveStatusBar> createState() => _LiveStatusBarState();
}

class _LiveStatusBarState extends State<LiveStatusBar> {
  final Battery _battery = Battery();
  Timer? _timer;
  StreamSubscription<BatteryState>? _batterySubscription;
  int _level = 100;
  BatteryState _batteryState = BatteryState.unknown;

  @override
  void initState() {
    super.initState();
    _refreshBattery();
    _batterySubscription = _battery.onBatteryStateChanged.listen((state) {
      if (!mounted) return;
      setState(() => _batteryState = state);
      _refreshBattery();
    });
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() {});
      if (DateTime.now().second % 30 == 0) _refreshBattery();
    });
  }

  Future<void> _refreshBattery() async {
    try {
      final results = await Future.wait<dynamic>([
        _battery.batteryLevel,
        _battery.batteryState,
      ]);
      if (!mounted) return;
      setState(() {
        _level = results[0] as int;
        _batteryState = results[1] as BatteryState;
      });
    } catch (_) {}
  }

  @override
  void dispose() {
    _timer?.cancel();
    _batterySubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final time =
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
    final charging = _batteryState == BatteryState.charging ||
        _batteryState == BatteryState.full;

    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      height: 58,
      child: Container(
        padding: const EdgeInsets.fromLTRB(18, 20, 18, 8),
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xD9083F25), Color(0xCC083F25)],
          ),
        ),
        child: Row(
          children: [
            Text(
              time,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 24,
                fontWeight: FontWeight.bold,
              ),
            ),
            const Spacer(),
            Icon(
              charging ? Icons.bolt : Icons.signal_cellular_alt,
              color: Colors.white,
              size: 19,
            ),
            const SizedBox(width: 8),
            Icon(
              _level > 80
                  ? Icons.battery_full
                  : _level > 35
                      ? Icons.battery_5_bar
                      : Icons.battery_2_bar,
              color: Colors.white,
              size: 25,
            ),
            const SizedBox(width: 5),
            Text(
              '$_level',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
