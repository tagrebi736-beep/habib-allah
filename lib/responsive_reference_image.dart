import 'package:flutter/material.dart';

class ResponsiveReferenceImage extends StatelessWidget {
  final String asset;

  const ResponsiveReferenceImage(this.asset, {super.key});

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 852 / 1846,
      child: Image.asset(
        asset,
        fit: BoxFit.contain,
        alignment: Alignment.topCenter,
      ),
    );
  }
}
