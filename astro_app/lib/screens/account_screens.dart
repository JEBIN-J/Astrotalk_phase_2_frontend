import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../models/astro_models.dart';
import '../theme/app_theme.dart';
import '../widgets/home_parts.dart';
import 'astrologers_screen.dart';
import 'remedies_screen.dart';
import 'settings_screen.dart';
import 'whatsapp_sheet.dart';

/// Orders tab. There is no order history yet, so it explains where orders will appear.
class OrdersScreen extends StatelessWidget {
  final AppColorPalette currentPalette;
  final VoidCallback onConsult;
  const OrdersScreen({super.key, required this.currentPalette, required this.onConsult});

  @override
  Widget build(BuildContext context) => Column(children: [
        PageHeader('My Orders', palette: currentPalette),
        Expanded(
          child: ListView(padding: EdgeInsets.only(top: 16.h), children: [
            HomeNotice(
              icon: Icons.receipt_long_rounded,
              title: 'No orders yet',
              message: 'Your consultations, reports and remedy orders will show here.',
              button: 'Consult an astrologer',
              onPressed: onConsult,
            ),
          ]),
        ),
      ]);
}

/// Profile tab: the saved birth details, plus links to wallet, remedies and settings.
class ProfileScreen extends StatelessWidget {
  final AppColorPalette currentPalette;
  final VoidCallback onToggleTheme;
  final VoidCallback onOpenOrders;
  const ProfileScreen({super.key, required this.currentPalette, required this.onToggleTheme, required this.onOpenOrders});

  @override
  Widget build(BuildContext context) {
    // Rebuilds when another screen closes, so a newly saved profile shows up.
    ModalRoute.of(context);
    final c = HomeColors.of(context);
    final profile = GlobalBirthProfile();
    final named = profile.isProfileSet && profile.personName.trim().isNotEmpty;
    final name = named ? profile.personName.trim() : 'Guest';
    void push(Widget page) => Navigator.push(context, MaterialPageRoute(builder: (_) => page));

    Widget tile(IconData icon, String title, VoidCallback onTap, {Widget? trailing}) => ListTile(
          leading: CircleAvatar(radius: 20.r, backgroundColor: c.tint, child: Icon(icon, color: c.accent, size: 21.r)),
          title: Text(title, style: homeText(15, c.text, FontWeight.w600)),
          trailing: trailing ?? Icon(Icons.chevron_right_rounded, color: c.muted),
          onTap: onTap,
        );

    return Column(children: [
      PageHeader('Profile', palette: currentPalette),
      Expanded(
        child: ListView(padding: EdgeInsets.all(16.r), children: [
          Container(
            padding: EdgeInsets.all(16.r),
            decoration: c.box(),
            child: Row(children: [
              CircleAvatar(
                radius: 30.r,
                backgroundColor: HomeColors.gold,
                child: named
                    ? Text(name.characters.first.toUpperCase(), style: homeText(24, HomeColors.ink, FontWeight.w800))
                    : Icon(Icons.person_rounded, color: HomeColors.ink, size: 32.r),
              ),
              SizedBox(width: 14.w),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: homeText(18, c.text, FontWeight.w800)),
                  SizedBox(height: 2.h),
                  Text(
                    named ? '${profile.dob}, ${profile.tob}\n${profile.pob}' : 'Add your birth details in any chart, such as Kundli, to see them here.',
                    style: homeText(12.5, c.muted, FontWeight.w400),
                  ),
                ]),
              ),
            ]),
          ),
          SizedBox(height: 14.h),
          Container(
            decoration: c.box(),
            clipBehavior: Clip.antiAlias,
            child: Material(
              type: MaterialType.transparency,
              child: Column(children: [
                tile(Icons.receipt_long_rounded, 'My Orders', onOpenOrders),
                tile(Icons.account_balance_wallet_rounded, 'Wallet & Payments', () => openComingSoon(context, 'Wallet')),
                tile(Icons.chat_rounded, 'WhatsApp messages', () => WhatsAppSheet.open(context)),
                tile(Icons.spa_rounded, 'Remedies', () => push(Scaffold(backgroundColor: c.background, body: RemediesScreen(currentPalette: currentPalette)))),
                tile(
                  c.isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
                  'Dark theme',
                  onToggleTheme,
                  trailing: Switch(value: c.isDark, activeThumbColor: HomeColors.gold, onChanged: (_) => onToggleTheme()),
                ),
                tile(Icons.settings_rounded, 'Settings', () => push(SettingsScreen(isDark: c.isDark, onToggleTheme: onToggleTheme))),
              ]),
            ),
          ),
        ]),
      ),
    ]);
  }
}
