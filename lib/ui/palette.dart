import 'package:material_ui/material_ui.dart';

/// The colors of the whole app. Contrast is checked in palette_test.dart.
class Palette extends ThemeExtension<Palette> {
  const Palette(
    this.id,
    this.name, {
    required this.background,
    required this.surface,
    required this.ink,
    required this.muted,
    required this.soft,
    required this.main,
    required this.deep,
    required this.period,
    required this.onMain,
    this.dark = false,
  });

  final String id;
  final String name;
  final Color background;
  final Color surface;
  final Color ink;
  final Color muted;

  /// The sea, and quiet borders.
  final Color soft;

  /// Buttons and selected things, with [onMain] on top.
  final Color main;
  final Color onMain;
  final Color deep;
  final Color period;
  final bool dark;

  /// Text over [period], in every palette.
  static const onPeriod = Color(0xFF3A1515);

  static const all = [
    Palette(
      'cielo',
      'Cielo',
      background: Color(0xFFF0F7FD),
      surface: Color(0xFFFFFFFF),
      ink: Color(0xFF1D3247),
      muted: Color(0xFF4E647A),
      soft: Color(0xFFD8E9F8),
      main: Color(0xFFA6CDF0),
      deep: Color(0xFF2C6596),
      period: Color(0xFFF3A9A6),
      onMain: Color(0xFF14283B),
    ),
    Palette(
      'lavanda',
      'Lavanda',
      background: Color(0xFFF6F3FD),
      surface: Color(0xFFFFFFFF),
      ink: Color(0xFF2E2747),
      muted: Color(0xFF635B7E),
      soft: Color(0xFFE5DEF8),
      main: Color(0xFFC6B8F0),
      deep: Color(0xFF654FA6),
      period: Color(0xFFF2A5BC),
      onMain: Color(0xFF251D40),
    ),
    Palette(
      'durazno',
      'Durazno',
      background: Color(0xFFFFF6F0),
      surface: Color(0xFFFFFFFF),
      ink: Color(0xFF432C22),
      muted: Color(0xFF7A5C4F),
      soft: Color(0xFFFCE2D3),
      main: Color(0xFFF8C2A4),
      deep: Color(0xFFA34F27),
      period: Color(0xFFEE9A9A),
      onMain: Color(0xFF3A2218),
    ),
    Palette(
      'menta',
      'Menta',
      background: Color(0xFFF0FAF6),
      surface: Color(0xFFFFFFFF),
      ink: Color(0xFF1C3A31),
      muted: Color(0xFF4C6A60),
      soft: Color(0xFFD3EFE4),
      main: Color(0xFFA3DBC6),
      deep: Color(0xFF226E56),
      period: Color(0xFFF2ABA0),
      onMain: Color(0xFF132E26),
    ),
    Palette(
      'rosa',
      'Rosa',
      background: Color(0xFFFEF4F7),
      surface: Color(0xFFFFFFFF),
      ink: Color(0xFF452431),
      muted: Color(0xFF7B5665),
      soft: Color(0xFFFADDE6),
      main: Color(0xFFF4B6C9),
      deep: Color(0xFFA3416A),
      period: Color(0xFFE98A9C),
      onMain: Color(0xFF3B1B28),
    ),
    Palette(
      'noche',
      'Noche',
      background: Color(0xFF121C28),
      surface: Color(0xFF1C2938),
      ink: Color(0xFFEAF2FA),
      muted: Color(0xFFA9BBCD),
      soft: Color(0xFF28405A),
      main: Color(0xFF8FBCE6),
      deep: Color(0xFFA9D0F3),
      period: Color(0xFFF0A09D),
      onMain: Color(0xFF0E1C2A),
      dark: true,
    ),
  ];

  static Palette byId(String id) =>
      all.firstWhere((p) => p.id == id, orElse: () => all.first);

  ThemeData get theme {
    final brightness = dark ? Brightness.dark : Brightness.light;
    final base = ThemeData(
      brightness: brightness,
      scaffoldBackgroundColor: background,
      colorScheme: ColorScheme.fromSeed(
        seedColor: main,
        brightness: brightness,
        primary: deep,
        onPrimary: dark ? background : surface,
        surface: background,
        onSurface: ink,
        onSurfaceVariant: muted,
        outline: muted,
        outlineVariant: soft,
      ),
      extensions: [this],
    );
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(20),
    );
    return base.copyWith(
      textTheme: base.textTheme.apply(bodyColor: ink, displayColor: ink),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: main,
          foregroundColor: onMain,
          minimumSize: const Size.fromHeight(60),
          shape: shape,
          textStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: ink,
          minimumSize: const Size.fromHeight(52),
          side: BorderSide(color: main, width: 1.5),
          shape: shape,
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: deep,
          minimumSize: const Size(48, 48),
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: ink,
        contentTextStyle: TextStyle(color: background, fontSize: 16),
        actionTextColor: dark ? const Color(0xFF2C6596) : main,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: surface,
        showDragHandle: true,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
      switchTheme: SwitchThemeData(
        trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? deep : soft,
        ),
        thumbColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? surface : muted,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surface,
        hintStyle: TextStyle(color: muted),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(18)),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(color: main, width: 1.5),
        ),
      ),
    );
  }

  @override
  Palette copyWith() => this;

  @override
  Palette lerp(Palette? other, double t) =>
      other == null || t < 0.5 ? this : other;
}

extension PaletteContext on BuildContext {
  Palette get colors => Theme.of(this).extension<Palette>()!;
}
