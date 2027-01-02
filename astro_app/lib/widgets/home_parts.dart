import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:google_fonts/google_fonts.dart';

import '../models/astro_item.dart';
import '../models/astrologer.dart';
import '../screens/coming_soon_screen.dart';
import 'celestial_animations.dart';

/// Colours for the home, astrologer and remedies screens, taken from the app's theme.
class HomeColors {
  final bool isDark;
  const HomeColors(this.isDark);
  factory HomeColors.of(BuildContext context) => HomeColors(Theme.of(context).brightness == Brightness.dark);

  static const gold = Color(0xFFF59E0B);
  static const ink = Color(0xFF0F172A);

  /// Deep blue of the header, banners and bottom bar, the same in both themes.
  static const navy = Color(0xFF0B1546);

  Color get background => isDark ? const Color(0xFF040133) : const Color(0xFFF8FAFC);
  Color get card => isDark ? const Color(0xFF103578) : Colors.white;
  Color get border => isDark ? const Color(0xFF1D54B2) : const Color(0xFFE2E8F0);
  Color get text => isDark ? Colors.white : ink;
  Color get muted => isDark ? Colors.white70 : const Color(0xFF64748B);
  Color get accent => isDark ? const Color(0xFFFFD54F) : const Color(0xFF1E40AF);
  Color get tint => isDark ? const Color(0xFF1E2E56) : const Color(0xFFEEF2FF);

  BoxDecoration box({double radius = 18}) => BoxDecoration(
        color: card,
        borderRadius: BorderRadius.circular(radius.r),
        border: Border.all(color: border),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.05), blurRadius: 10, offset: const Offset(0, 4))],
      );
}

TextStyle homeText(double size, Color color, [FontWeight weight = FontWeight.w500]) =>
    GoogleFonts.outfit(fontSize: size.sp, color: color, fontWeight: weight);

/// Section title with an optional link on the right.
class SectionTitle extends StatelessWidget {
  final String title;
  final String? action;
  final VoidCallback? onAction;
  const SectionTitle(this.title, {super.key, this.action, this.onAction});

  @override
  Widget build(BuildContext context) {
    final c = HomeColors.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(16.w, 22.h, 8.w, 4.h),
      child: Row(children: [
        Expanded(child: Text(title, style: homeText(17, c.text, FontWeight.w700))),
        if (action != null) TextButton(onPressed: onAction, child: Text(action!, style: homeText(13, c.accent, FontWeight.w600))),
      ]),
    );
  }
}

/// Side-scrolling row of cards. With [stretch], all take the height of the tallest one.
class CardRow extends StatelessWidget {
  final List<Widget> children;
  final bool stretch;
  const CardRow({super.key, required this.children, this.stretch = true});

  @override
  Widget build(BuildContext context) {
    final row = Row(crossAxisAlignment: stretch ? CrossAxisAlignment.stretch : CrossAxisAlignment.start, spacing: 12.w, children: children);
    return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        padding: EdgeInsets.fromLTRB(16.w, 4.h, 16.w, 10.h),
        child: stretch ? IntrinsicHeight(child: row) : row,
      );
  }
}

/// Round astrologer photo, or their initial when there is no photo.
class AstrologerPhoto extends StatelessWidget {
  final Astrologer astrologer;
  final double size;
  const AstrologerPhoto(this.astrologer, {super.key, this.size = 72});

  @override
  Widget build(BuildContext context) {
    final photo = astrologer.photo;
    final initial = Center(child: Text(astrologer.name.characters.first.toUpperCase(), style: homeText(size * 0.4, Colors.white, FontWeight.w700)));
    return Container(
      width: size.r,
      height: size.r,
      padding: const EdgeInsets.all(2.5),
      decoration: const BoxDecoration(shape: BoxShape.circle, color: HomeColors.gold),
      child: ClipOval(
        child: ColoredBox(
          color: const Color(0xFF4338CA),
          child: photo == null
              ? initial
              : Image.memory(photo, fit: BoxFit.cover, gaplessPlayback: true, errorBuilder: (_, __, ___) => initial),
        ),
      ),
    );
  }
}

/// Message with a button, used when a list is empty or didn't load.
class HomeNotice extends StatelessWidget {
  final IconData icon;
  final String title;
  final String message;
  final String? button;
  final VoidCallback? onPressed;
  const HomeNotice({super.key, required this.icon, required this.title, required this.message, this.button, this.onPressed});

  @override
  Widget build(BuildContext context) {
    final c = HomeColors.of(context);
    return Container(
      margin: EdgeInsets.fromLTRB(16.w, 4.h, 16.w, 10.h),
      padding: EdgeInsets.all(16.r),
      decoration: c.box(),
      child: Row(children: [
        CircleAvatar(radius: 26.r, backgroundColor: c.tint, child: Icon(icon, color: c.accent, size: 26.r)),
        SizedBox(width: 14.w),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: homeText(15, c.text, FontWeight.w700)),
            SizedBox(height: 2.h),
            Text(message, style: homeText(12.5, c.muted, FontWeight.w400)),
            if (button != null) ...[SizedBox(height: 10.h), GoldButton(button!, onPressed: onPressed)],
          ]),
        ),
      ]),
    );
  }
}

class GoldButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  const GoldButton(this.label, {super.key, this.icon, this.onPressed});

  @override
  Widget build(BuildContext context) => FilledButton(
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: HomeColors.gold,
          foregroundColor: HomeColors.ink,
          padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.h),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.r)),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
          if (icon != null) ...[Icon(icon, size: 18.r), SizedBox(width: 7.w)],
          Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: Text(label, maxLines: 1, style: homeText(13.5, HomeColors.ink, FontWeight.w700)))),
        ]),
      );
}

/// Tile with an icon and a name; [soon] marks things that aren't available yet.
class IconTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool soon;
  const IconTile({super.key, required this.icon, required this.label, required this.onTap, this.soon = false});

  @override
  Widget build(BuildContext context) {
    final c = HomeColors.of(context);
    return BouncyTouchCard(
      onTap: onTap,
      child: Container(
        width: 104.w,
        padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 14.h),
        decoration: c.box(),
        child: Column(children: [
          CircleAvatar(radius: 25.r, backgroundColor: HomeColors.gold.withValues(alpha: 0.18), child: Icon(icon, color: c.isDark ? HomeColors.gold : const Color(0xFFB45309), size: 25.r)),
          SizedBox(height: 9.h),
          Text(label, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: homeText(12, c.text, FontWeight.w600)),
          if (soon) Text('Coming soon', style: homeText(10.5, c.muted)),
        ]),
      ),
    );
  }
}

/// Opens the app's "Coming soon" page for something that isn't built yet.
void openComingSoon(BuildContext context, String title) {
  final item = AstroItem(
    id: 'coming_soon',
    title: title,
    subtitle: '',
    iconKey: 'horoscope',
    category: AstroCategory.utilities,
    primaryColor: const Color(0xFFD97706),
    secondaryColor: HomeColors.gold,
  );
  Navigator.push(context, MaterialPageRoute(builder: (_) => ComingSoonScreen(item: item)));
}
