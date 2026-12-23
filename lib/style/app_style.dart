import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Central design system for Aura Fit Closet.
/// All colours, text styles, and common decorations live here.
class AppStyle {
  // ─── Colours ────────────────────────────────────────────────────────────────
  static const Color warmCream = Color(0xFF0B0B0A);
  static const Color dustyPink = Color(0xFFD4AF37);
  static const Color darkBrown = Color(0xFFF4F0E6);
  static const Color sageGreen = Color(0xFF1A1915);
  static const Color white = Color(0xFF151512);
  static const Color mutedGrey = Color(0xFFAAA596);
  static const Color lightBorder = Color(0xFF393528);
  static const Color errorRed = Color(0xFFEF7777);
  static const Color successGreen = Color(0xFF9BCB9A);
  static const Color lightPink = Color(0xFF242116);
  static const Color deepRose = Color(0xFFA87C14);
  static const Color onGold = Color(0xFF17130A);

  // ─── Typography ─────────────────────────────────────────────────────────────
  static TextStyle heading1(BuildContext context) =>
      GoogleFonts.playfairDisplay(
        fontSize: 28,
        fontWeight: FontWeight.w700,
        color: darkBrown,
      );
  static TextStyle heading2(BuildContext context) =>
      GoogleFonts.playfairDisplay(
        fontSize: 22,
        fontWeight: FontWeight.w600,
        color: darkBrown,
      );
  static TextStyle heading3(BuildContext context) =>
      GoogleFonts.playfairDisplay(
        fontSize: 18,
        fontWeight: FontWeight.w600,
        color: darkBrown,
      );
  static TextStyle body(BuildContext context) => GoogleFonts.lato(
        fontSize: 14,
        fontWeight: FontWeight.w400,
        color: darkBrown,
      );
  static TextStyle bodyBold(BuildContext context) => GoogleFonts.lato(
        fontSize: 14,
        fontWeight: FontWeight.w700,
        color: darkBrown,
      );
  static TextStyle caption(BuildContext context) => GoogleFonts.lato(
        fontSize: 12,
        fontWeight: FontWeight.w400,
        color: mutedGrey,
      );
  static TextStyle buttonText(BuildContext context) => GoogleFonts.lato(
        fontSize: 15,
        fontWeight: FontWeight.w700,
        color: onGold,
        letterSpacing: 0.5,
      );
  static TextStyle label(BuildContext context) => GoogleFonts.lato(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: mutedGrey,
        letterSpacing: 0.3,
      );

  // ─── Standalone text styles (no context needed) ─────────────────────────────
  static final TextStyle heading1Static = GoogleFonts.playfairDisplay(
    fontSize: 28,
    fontWeight: FontWeight.w700,
    color: darkBrown,
  );
  static final TextStyle heading2Static = GoogleFonts.playfairDisplay(
    fontSize: 22,
    fontWeight: FontWeight.w600,
    color: darkBrown,
  );
  static final TextStyle heading3Static = GoogleFonts.playfairDisplay(
    fontSize: 18,
    fontWeight: FontWeight.w600,
    color: darkBrown,
  );
  static final TextStyle bodyStatic = GoogleFonts.lato(
    fontSize: 14,
    color: darkBrown,
  );
  static final TextStyle captionStatic = GoogleFonts.lato(
    fontSize: 12,
    color: mutedGrey,
  );
  static final TextStyle buttonTextStatic = GoogleFonts.lato(
    fontSize: 15,
    fontWeight: FontWeight.w700,
    color: onGold,
    letterSpacing: 0.5,
  );

  // ─── Shadows ────────────────────────────────────────────────────────────────
  static List<BoxShadow> cardShadow = [
    BoxShadow(
      color: Colors.black.withValues(alpha: 0.32),
      blurRadius: 12,
      offset: const Offset(0, 4),
    ),
  ];

  static List<BoxShadow> lightShadow = [
    BoxShadow(
      color: Colors.black.withValues(alpha: 0.24),
      blurRadius: 8,
      offset: const Offset(0, 2),
    ),
  ];

  // ─── Decorations ─────────────────────────────────────────────────────────────
  static BoxDecoration cardDecoration = BoxDecoration(
    color: white,
    borderRadius: BorderRadius.circular(16),
    boxShadow: cardShadow,
  );

  static BoxDecoration sageCardDecoration = BoxDecoration(
    color: sageGreen,
    borderRadius: BorderRadius.circular(16),
    boxShadow: cardShadow,
  );

  static BoxDecoration pinkCardDecoration = BoxDecoration(
    color: lightPink,
    borderRadius: BorderRadius.circular(16),
    boxShadow: cardShadow,
  );

  static InputDecoration inputDecoration({
    required String label,
    String? hint,
    IconData? prefixIcon,
    Widget? suffix,
  }) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      prefixIcon: prefixIcon != null
          ? Icon(prefixIcon, color: mutedGrey, size: 20)
          : null,
      suffix: suffix,
      labelStyle: GoogleFonts.lato(fontSize: 14, color: mutedGrey),
      hintStyle: GoogleFonts.lato(fontSize: 13, color: lightBorder),
      filled: true,
      fillColor: white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: lightBorder, width: 1),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: lightBorder, width: 1),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: dustyPink, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: errorRed, width: 1),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: errorRed, width: 1.5),
      ),
    );
  }

  // ─── Button Styles ───────────────────────────────────────────────────────────
  static ButtonStyle primaryButton = ElevatedButton.styleFrom(
    backgroundColor: dustyPink,
    foregroundColor: const Color(0xFF10201F),
    elevation: 0,
    padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 15),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    textStyle: GoogleFonts.lato(
        fontSize: 15, fontWeight: FontWeight.w700, letterSpacing: 0.5),
  );

  static ButtonStyle outlineButton = OutlinedButton.styleFrom(
    foregroundColor: dustyPink,
    side: const BorderSide(color: dustyPink, width: 1.5),
    padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 15),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    textStyle: GoogleFonts.lato(
        fontSize: 15, fontWeight: FontWeight.w700, letterSpacing: 0.5),
  );

  static ButtonStyle textButtonStyle = TextButton.styleFrom(
    foregroundColor: dustyPink,
    textStyle: GoogleFonts.lato(fontSize: 14, fontWeight: FontWeight.w600),
  );

  // ─── App-level MaterialApp Theme ─────────────────────────────────────────────
  static ThemeData appTheme = ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(
      seedColor: dustyPink,
      brightness: Brightness.dark,
      primary: dustyPink,
      secondary: deepRose,
      surface: white,
      onSurface: darkBrown,
      onPrimary: onGold,
      error: errorRed,
    ),
    scaffoldBackgroundColor: warmCream,
    appBarTheme: AppBarTheme(
      backgroundColor: warmCream,
      elevation: 0,
      centerTitle: true,
      iconTheme: const IconThemeData(color: darkBrown),
      titleTextStyle: GoogleFonts.playfairDisplay(
        fontSize: 20,
        fontWeight: FontWeight.w600,
        color: darkBrown,
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(style: primaryButton),
    outlinedButtonTheme: OutlinedButtonThemeData(style: outlineButton),
    textButtonTheme: TextButtonThemeData(style: textButtonStyle),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: white,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: lightBorder,
      selectedColor: dustyPink,
      labelStyle: GoogleFonts.lato(fontSize: 13, color: darkBrown),
      secondaryLabelStyle: GoogleFonts.lato(fontSize: 13, color: onGold),
      side: BorderSide.none,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
    bottomNavigationBarTheme: const BottomNavigationBarThemeData(
      backgroundColor: white,
      selectedItemColor: dustyPink,
      unselectedItemColor: mutedGrey,
      showUnselectedLabels: true,
      type: BottomNavigationBarType.fixed,
      elevation: 8,
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: dustyPink,
      foregroundColor: onGold,
    ),
    textTheme: GoogleFonts.latoTextTheme(
      ThemeData.dark().textTheme.apply(
            bodyColor: darkBrown,
            displayColor: darkBrown,
          ),
    ),
    dividerColor: lightBorder,
    cardColor: white,
  );

  // ─── Gradient ───────────────────────────────────────────────────────────────
  static const LinearGradient goldGradient = LinearGradient(
    colors: [Color(0xFFF0D77A), Color(0xFFB3871B)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient creamGradient = LinearGradient(
    colors: [Color(0xFF090909), Color(0xFF1A1812)],
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
  );
}
