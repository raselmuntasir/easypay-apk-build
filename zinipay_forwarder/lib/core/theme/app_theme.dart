import 'package:flutter/material.dart';

/// EasyPay design system v2.
/// Blue primary, clean white cards on a soft grey canvas in light mode,
/// pitch-black AMOLED canvas with near-black cards in dark mode.
/// Matches the EasyPay web dashboard language.
class AppTheme {
  static const Color primary = Color(0xFF1D6FF2);
  static const Color primaryDark = Color(0xFF1559C7);

  static const Color bkashColor = Color(0xFFE2136E);
  static const Color nagadColor = Color(0xFFF26A21);
  static const Color rocketColor = Color(0xFF8C3494);
  static const Color upayColor = Color(0xFF00A651);

  static const Color successColor = Color(0xFF12B76A);
  static const Color warningColor = Color(0xFFF79009);
  static const Color errorColor = Color(0xFFF04438);
  static const Color infoColor = Color(0xFF2E90FA);

  static const Color lightBg = Color(0xFFF5F7FB);
  static const Color lightCard = Colors.white;
  static const Color lightBorder = Color(0xFFE6EBF2);
  static const Color lightText = Color(0xFF101828);
  static const Color lightMuted = Color(0xFF667085);

  static const Color darkBg = Color(0xFF000000);
  static const Color darkSurface = Color(0xFF0B0B0F);
  static const Color darkCard = Color(0xFF121218);
  static const Color darkBorder = Color(0xFF23232B);
  static const Color darkText = Color(0xFFF5F7FA);
  static const Color darkMuted = Color(0xFF98A2B3);

  static Color providerColor(String provider) {
    switch (provider.toLowerCase()) {
      case 'bkash':
        return bkashColor;
      case 'nagad':
        return nagadColor;
      case 'rocket':
        return rocketColor;
      case 'upay':
        return upayColor;
      default:
        return primary;
    }
  }

  static ThemeData get lightTheme => _build(Brightness.light);
  static ThemeData get darkTheme => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final bg = isDark ? darkBg : lightBg;
    final card = isDark ? darkCard : lightCard;
    final border = isDark ? darkBorder : lightBorder;
    final text = isDark ? darkText : lightText;
    final muted = isDark ? darkMuted : lightMuted;

    final scheme = ColorScheme(
      brightness: brightness,
      primary: primary,
      onPrimary: Colors.white,
      secondary: infoColor,
      onSecondary: Colors.white,
      error: errorColor,
      onError: Colors.white,
      surface: card,
      onSurface: text,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      scaffoldBackgroundColor: bg,
      primaryColor: primary,
      cardColor: card,
      colorScheme: scheme,
      dividerColor: border,
      appBarTheme: AppBarTheme(
        backgroundColor: bg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        iconTheme: IconThemeData(color: text),
        titleTextStyle: TextStyle(
          color: text,
          fontSize: 19,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.3,
        ),
      ),
      cardTheme: CardThemeData(
        color: card,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: border),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: isDark ? darkSurface : Colors.white,
        hintStyle: TextStyle(color: muted, fontSize: 14),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: primary, width: 1.6),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: Colors.white,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(999),
          ),
          textStyle:
              const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: primary,
          side: BorderSide(color: border),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(999),
          ),
          textStyle:
              const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.all(Colors.white),
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? primary
              : (isDark ? const Color(0xFF2A2A33) : const Color(0xFFD0D5DD)),
        ),
        trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: card,
        selectedColor: primary,
        side: BorderSide(color: border),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(999),
        ),
        labelStyle: TextStyle(color: text, fontWeight: FontWeight.w600),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: isDark ? darkSurface : Colors.white,
        surfaceTintColor: Colors.transparent,
        indicatorColor: primary.withValues(alpha: isDark ? 0.22 : 0.12),
        elevation: 0,
        height: 68,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 11.5,
            fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
            color: selected ? primary : muted,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(size: 23, color: selected ? primary : muted);
        }),
      ),
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: isDark ? darkSurface : Colors.white,
        selectedItemColor: primary,
        unselectedItemColor: muted,
        type: BottomNavigationBarType.fixed,
        elevation: 0,
      ),
      textTheme: TextTheme(
        headlineSmall: TextStyle(
          color: text,
          fontSize: 24,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.4,
        ),
        titleLarge: TextStyle(
          color: text,
          fontSize: 20,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.3,
        ),
        titleMedium: TextStyle(
          color: text,
          fontSize: 16,
          fontWeight: FontWeight.w700,
        ),
        bodyLarge: TextStyle(color: text, fontSize: 15, height: 1.45),
        bodyMedium: TextStyle(color: text, fontSize: 14, height: 1.45),
        bodySmall: TextStyle(color: muted, fontSize: 12.5, height: 1.4),
        labelSmall: TextStyle(
          color: muted,
          fontSize: 11,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.6,
        ),
      ),
    );
  }
}

extension EasyPayThemeX on BuildContext {
  bool get isDark => Theme.of(this).brightness == Brightness.dark;
  Color get cardColor => isDark ? AppTheme.darkCard : AppTheme.lightCard;
  Color get borderColor =>
      isDark ? AppTheme.darkBorder : AppTheme.lightBorder;
  Color get mutedColor => isDark ? AppTheme.darkMuted : AppTheme.lightMuted;
  Color get textColor => isDark ? AppTheme.darkText : AppTheme.lightText;
}
