import 'package:flutter/material.dart';
import '../theme/quran_theme.dart';

/// Displays the Islamic Rub-el-Hizb & Mushaf application logo from assets
/// with a lightweight vector fallback if the image fails to decode.
class AppLogo extends StatelessWidget {
  final double size;

  const AppLogo({
    super.key,
    this.size = 120,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: QuranTheme.primaryEmerald.withValues(alpha: 0.16),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Image.asset(
        'assets/images/app_logo.png',
        width: size,
        height: size,
        fit: BoxFit.contain,
        errorBuilder: (context, _, __) => Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: QuranTheme.primaryEmerald,
            border: Border.all(
              color: QuranTheme.secondaryGold,
              width: 3,
            ),
          ),
          alignment: Alignment.center,
          child: Text(
            '﴿ق﴾',
            style: TextStyle(
              fontFamily: 'Amiri',
              fontSize: size * 0.36,
              fontWeight: FontWeight.bold,
              color: QuranTheme.mushafPaperBackground,
            ),
          ),
        ),
      ),
    );
  }
}
