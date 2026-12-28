import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../models/astro_item.dart';
import '../theme/app_theme.dart';
import '../widgets/home_parts.dart';
import 'astrologers_screen.dart';
import 'crystal_match_screen.dart';
import 'feature_sheets.dart';
import 'numerology_remedies_screen.dart';

/// Every remedy tool in the app, in one list.
class RemediesScreen extends StatelessWidget {
  final AppColorPalette currentPalette;
  const RemediesScreen({super.key, required this.currentPalette});

  @override
  Widget build(BuildContext context) {
    final c = HomeColors.of(context);
    void push(Widget page) => Navigator.push(context, MaterialPageRoute(builder: (_) => page));
    final all = [
      (Icons.menu_book_rounded, 'Lal Kitab Remedies', 'Simple remedies from your birth chart', () => AstroFeatureDialogs.openFeature(context, AstroItem.items.firstWhere((i) => i.id == 'lal_kitab'))),
      (Icons.spa_rounded, 'Personal Remedies', 'Remedies based on your numbers', () => push(const NumerologyRemediesScreen())),
      (Icons.diamond_rounded, 'Gemstones & Crystals', 'Find the crystals that suit you', () => push(const CrystalMatchScreen())),
      (Icons.blur_circular_rounded, 'Rudraksha', 'Coming soon', () => openComingSoon(context, 'Rudraksha')),
      (Icons.radio_button_unchecked_rounded, 'Bracelets', 'Coming soon', () => openComingSoon(context, 'Bracelets')),
    ];
    return Column(children: [
      PageHeader('Remedies', palette: currentPalette),
      Expanded(
        child: ListView.separated(
          padding: EdgeInsets.all(16.r),
          itemCount: all.length,
          separatorBuilder: (_, __) => SizedBox(height: 12.h),
          itemBuilder: (_, i) {
            final (icon, title, subtitle, onTap) = all[i];
            return Container(
              decoration: c.box(),
              child: Material(
                type: MaterialType.transparency,
                child: ListTile(
                  contentPadding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 6.h),
                  leading: CircleAvatar(radius: 24.r, backgroundColor: c.tint, child: Icon(icon, color: c.accent, size: 24.r)),
                  title: Text(title, style: homeText(15.5, c.text, FontWeight.w700)),
                  subtitle: Text(subtitle, style: homeText(12.5, c.muted, FontWeight.w400)),
                  trailing: Icon(Icons.chevron_right_rounded, color: c.muted),
                  onTap: onTap,
                ),
              ),
            );
          },
        ),
      ),
    ]);
  }
}
