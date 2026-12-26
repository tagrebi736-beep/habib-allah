import 'package:flutter/material.dart';

/// الوقت والبطارية والشبكة يعرضها نظام الهاتف الحقيقي.
class LiveStatusBar extends StatelessWidget {
  final double height;
  const LiveStatusBar({super.key,this.height=0});
  @override Widget build(BuildContext context)=>const SizedBox.shrink();
}
