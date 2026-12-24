import 'package:flutter/material.dart';

class BrandedHeader extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final double height;

  const BrandedHeader({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    this.height = 156,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 12, 12, 4),
      height: height,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
          colors: [Color(0xFF063B2B), Color(0xFF0B4A35), Color(0xFF03271D)],
        ),
        borderRadius: BorderRadius.circular(height > 200 ? 34 : 24),
        border: Border.all(
          color: const Color(0xFFD4B85A),
          width: height > 200 ? 1.8 : 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF063B2B).withOpacity(0.18),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Stack(
        children: [
          PositionedDirectional(
            start: 0,
            bottom: -height * 0.32,
            child: Icon(
              Icons.account_balance,
              size: height * 0.88,
              color: const Color(0xFFD4B85A).withOpacity(0.07),
            ),
          ),
          PositionedDirectional(
            start: 16,
            top: height * 0.28,
            child: Icon(
              Icons.auto_awesome,
              color: const Color(0xFFD4B85A).withOpacity(0.8),
              size: 25,
            ),
          ),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        title,
                        textAlign: TextAlign.end,
                        style: TextStyle(
                          color: const Color(0xFFFFE9A6),
                          fontSize: height > 200 ? 30 : 21,
                          fontWeight: FontWeight.bold,
                          shadows: const [
                            Shadow(color: Color(0xAA000000), blurRadius: 8),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        subtitle,
                        textAlign: TextAlign.end,
                        style: TextStyle(
                          color: Colors.white.withOpacity(0.82),
                          fontSize: height > 200 ? 16 : 13,
                        ),
                      ),
                      if (height > 200) ...[
                        const SizedBox(height: 12),
                        Container(
                          width: 130,
                          height: 1.5,
                          color: const Color(0xFFD4B85A).withOpacity(0.8),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 18),
                Container(
                  width: height > 200 ? 84 : 54,
                  height: height > 200 ? 84 : 54,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: const Color(0xFFD4B85A),
                      width: height > 200 ? 2 : 1.4,
                    ),
                    color: Colors.white.withOpacity(0.05),
                  ),
                  child: Icon(
                    icon,
                    color: const Color(0xFFE7CE79),
                    size: height > 200 ? 44 : 30,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
