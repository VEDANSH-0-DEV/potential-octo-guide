import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

// Paddy-field palette: standing crop green, turmeric, wet soil, pale morning light.
const paddy = Color(0xFF24543F);
const turmeric = Color(0xFFD99A1E);
const soil = Color(0xFF1E2622);
const morning = Color(0xFFF1F3EC);
const brick = Color(0xFFA63D2A);

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(seedColor: paddy, surface: morning)
      .copyWith(primary: paddy, error: brick);
  final base = ThemeData(colorScheme: scheme, scaffoldBackgroundColor: morning, useMaterial3: true);
  // Hind covers Devanagari too, so names written in Hindi display properly.
  final text = GoogleFonts.hindTextTheme(base.textTheme).apply(bodyColor: soil, displayColor: soil);
  return base.copyWith(
    textTheme: text.copyWith(
      headlineMedium: GoogleFonts.youngSerif(fontSize: 28, color: soil),
      titleLarge: GoogleFonts.youngSerif(fontSize: 20, color: soil),
    ),
    appBarTheme: const AppBarTheme(backgroundColor: morning, elevation: 0, scrolledUnderElevation: 0),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: soil.withValues(alpha: .14))),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: soil.withValues(alpha: .14))),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: paddy, width: 1.6)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: paddy,
        minimumSize: const Size(0, 50),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Colors.white,
      indicatorColor: paddy.withValues(alpha: .14),
    ),
  );
}

/// Round photo, falling back to initials.
class Avatar extends StatelessWidget {
  const Avatar({super.key, this.url, required this.name, this.radius = 24});
  final String? url;
  final String name;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final initials = name.trim().isEmpty
        ? '?'
        : name.trim().split(RegExp(r'\s+')).take(2).map((w) => w[0].toUpperCase()).join();
    return CircleAvatar(
      radius: radius,
      backgroundColor: turmeric.withValues(alpha: .22),
      foregroundImage: (url != null && url!.isNotEmpty) ? NetworkImage(url!) : null,
      child: Text(initials, style: GoogleFonts.youngSerif(fontSize: radius * .7, color: paddy)),
    );
  }
}

int? ageOf(String? dob) {
  final d = dob == null ? null : DateTime.tryParse(dob);
  if (d == null) return null;
  final n = DateTime.now();
  var a = n.year - d.year;
  if (n.month < d.month || (n.month == d.month && n.day < d.day)) a--;
  return a;
}

String fullName(Map<String, dynamic> p) => [p['title'], p['first_name'], p['second_name'], p['surname']]
    .where((e) => e != null && e.toString().trim().isNotEmpty)
    .join(' ');

// Brand colours for the family logo.
const logoRed = Color(0xFFD62828);
const logoOrange = Color(0xFFF77F00);
const logoMid = Color(0xFFE85D04);

/// App logo: two adults and a child, in red and orange.
class AppLogo extends StatelessWidget {
  const AppLogo({super.key, this.size = 56});
  final double size;
  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: const Color(0xFFFFF8F0),
          borderRadius: BorderRadius.circular(size * .24),
          border: Border.all(color: logoRed.withValues(alpha: .14)),
        ),
        child: CustomPaint(size: Size(size * .82, size * .82), painter: _FamilyPainter()),
      );
}

class _FamilyPainter extends CustomPainter {
  @override
  void paint(Canvas c, Size size) {
    final s = size.width / 100;
    void body(double l, double t, double r, double b, double rad, Color col) =>
        c.drawRRect(RRect.fromLTRBR(l * s, t * s, r * s, b * s, Radius.circular(rad * s)), Paint()..color = col);
    void head(double x, double y, double r, Color col) => c.drawCircle(Offset(x * s, y * s), r * s, Paint()..color = col);
    const cream = Color(0xFFFFF8F0);
    body(23, 43, 45, 77, 11, logoRed);
    head(34, 31, 9, logoRed);
    body(55, 43, 77, 77, 11, logoOrange);
    head(66, 31, 9, logoOrange);
    body(40.5, 57.5, 59.5, 81.5, 9.5, cream); // halo so the child stands out
    head(50, 50.5, 8, cream);
    body(42, 59, 58, 80, 8, logoMid);
    head(50, 50.5, 6.5, logoMid);
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}
