import 'package:flutter/material.dart';

class QuranTheme {
  static const Color lightBackground = Color(0xFFFAF7F2);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color primaryEmerald = Color(0xFF1B5E20);
  static const Color secondaryGold = Color(0xFFC5A059);
  static const Color textDark = Color(0xFF1E2421);
  static const Color textMuted = Color(0xFF6B7B8C);
  static const Color borderLight = Color(0xFFE0E0E0);

  static const Color darkBackground = Color(0xFF121614);
  static const Color darkSurface = Color(0xFF1A222A);
  static const Color softEmerald = Color(0xFF2E7D32);
  static const Color warmGold = Color(0xFFD4AF37);
  static const Color textLight = Color(0xFFF5F0E8);
  static const Color borderDark = Color(0xFF2C3840);

  static const Color sepiaBackground = Color(0xFFF4ECD8);
  static const Color sepiaSurface = Color(0xFFFBF6EA);
  static const Color sepiaText = Color(0xFF3B2F23);
  static const Color sepiaBorder = Color(0xFFD8C8A8);

  // Traditional printed Mushaf reading palette
  static const Color mushafPaperBackground = Color(0xFFFAF6EE);
  static const Color mushafPaperCream = Color(0xFFFBF8F1);
  static const Color mushafInk = Color(0xFF111111);
  static const Color mushafCrimson = Color(0xFFB71C1C);
  static const Color mushafGoldFrame = Color(0xFFC5A059);
  static const Color mushafDarkPaper = Color(0xFF141714);
  static const Color mushafDarkInk = Color(0xFFECE7DC);

  static ThemeData lightTheme = ThemeData(
    useMaterial3: true,
    brightness: Brightness.light,
    primaryColor: primaryEmerald,
    scaffoldBackgroundColor: lightBackground,
    colorScheme: const ColorScheme.light(
      primary: primaryEmerald,
      secondary: secondaryGold,
      surface: lightSurface,
      onPrimary: Colors.white,
      onSecondary: Colors.white,
      onSurface: textDark,
      outline: borderLight,
    ),
    fontFamily: 'Tajawal',
    appBarTheme: const AppBarTheme(
      backgroundColor: lightBackground,
      foregroundColor: textDark,
      elevation: 0,
    ),
  );

  static ThemeData sepiaTheme = ThemeData(
    useMaterial3: true,
    brightness: Brightness.light,
    primaryColor: primaryEmerald,
    scaffoldBackgroundColor: sepiaBackground,
    colorScheme: const ColorScheme.light(
      primary: primaryEmerald,
      secondary: secondaryGold,
      surface: sepiaSurface,
      onPrimary: Colors.white,
      onSecondary: Colors.white,
      onSurface: sepiaText,
      outline: sepiaBorder,
    ),
    fontFamily: 'Tajawal',
    appBarTheme: const AppBarTheme(
      backgroundColor: sepiaBackground,
      foregroundColor: sepiaText,
      elevation: 0,
    ),
  );

  static ThemeData darkTheme = ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    primaryColor: softEmerald,
    scaffoldBackgroundColor: darkBackground,
    colorScheme: const ColorScheme.dark(
      primary: softEmerald,
      secondary: warmGold,
      surface: darkSurface,
      onPrimary: Colors.white,
      onSecondary: Colors.white,
      onSurface: textLight,
      outline: borderDark,
    ),
    fontFamily: 'Tajawal',
    appBarTheme: const AppBarTheme(
      backgroundColor: darkBackground,
      foregroundColor: textLight,
      elevation: 0,
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: darkSurface,
      modalBackgroundColor: darkSurface,
    ),
  );
}
