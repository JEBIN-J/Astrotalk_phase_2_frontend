import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../models/article.dart';
import '../models/astro_item.dart';
import '../models/astro_models.dart';
import '../models/astrologer.dart';
import '../services/astro_api_service.dart';
import '../services/astrologer_location_service.dart';
import '../theme/app_theme.dart';
import '../widgets/celestial_animations.dart';
import '../widgets/home_parts.dart';
import 'article_screen.dart';
import 'astrologers_screen.dart';
import 'crystal_match_screen.dart';
import 'feature_sheets.dart';
import 'home_shell.dart';
import 'numerology_remedies_screen.dart';
import 'remedies_screen.dart';

/// Name shown next to the logo in the top bar.
const kBrandName = 'AstroTalk';
const kBrandTagline = 'Astrology • Guidance • Remedies';

/// First page of the app: guide banner, shortcuts, services, astrologers, remedies, guides and feedback.
class HomeScreen extends StatefulWidget {
  final VoidCallback onToggleTheme;
  final AppColorPalette currentPalette;
  final List<Astrologer>? astrologers;
  final bool failed;
  final Future<void> Function() onReload;
  final void Function(HomeTab) onOpenTab;

  const HomeScreen({super.key, required this.onToggleTheme, required this.currentPalette, required this.astrologers, required this.failed, required this.onReload, required this.onOpenTab});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _scaffold = GlobalKey<ScaffoldState>();
  final _search = TextEditingController();
  final _feedback = TextEditingController();
  Map<String, dynamic>? _today;
  bool _searching = false;
  bool _sending = false;

  HomeColors get c => HomeColors.of(context);

  @override
  void initState() {
    super.initState();
    _loadToday();
  }

  @override
  void dispose() {
    _search.dispose();
    _feedback.dispose();
    super.dispose();
  }

  /// Today's panchang for the user's place. The section stays hidden if it can't load.
  Future<void> _loadToday() async {
    try {
      final saved = await AstrologerLocationService.getSavedLocation();
      final profile = GlobalBirthProfile();
      final today = await AstroApiService.getMuhurat(lat: saved?.latitude ?? profile.latitude, lon: saved?.longitude ?? profile.longitude, tz: saved?.timezone ?? profile.timezone);
      if (mounted) setState(() => _today = today);
    } catch (e) {
      debugPrint('Could not load today\'s panchang: $e');
    }
  }

  void _openItem(String id) =>
      AstroFeatureDialogs.openFeature(context, AstroItem.items.firstWhere((i) => i.id == id), onToggleTheme: widget.onToggleTheme, isDark: c.isDark, currentPalette: widget.currentPalette);

  void _push(Widget page) => Navigator.push(context, MaterialPageRoute(builder: (_) => page));

  void _openRemedies() => _push(
    Scaffold(
      backgroundColor: c.background,
      body: RemediesScreen(currentPalette: widget.currentPalette),
    ),
  );

  void _stopSearch() => setState(() {
    _searching = false;
    _search.clear();
    FocusManager.instance.primaryFocus?.unfocus();
  });

  Future<void> _sendFeedback() async {
    final message = _feedback.text.trim();
    if (message.length < 3) return _say('Please write your feedback first.');
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _sending = true);
    final error = await AstroApiService.sendFeedback(message);
    if (!mounted) return;
    setState(() => _sending = false);
    if (error == null) _feedback.clear();
    _say(error ?? 'Thank you! Your feedback was sent.');
  }

  void _say(String text) => ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(text, style: homeText(13.5, Colors.white)),
      backgroundColor: const Color(0xFF4338CA),
      behavior: SnackBarBehavior.floating,
    ),
  );

  @override
  Widget build(BuildContext context) {
    // Rebuilds when another screen closes, so a newly entered name shows up.
    ModalRoute.of(context);
    final query = _search.text.trim().toLowerCase();
    return PopScope(
      canPop: !_searching,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _stopSearch();
      },
      child: Scaffold(
        key: _scaffold,
        backgroundColor: c.background,
        drawer: _drawer(),
        body: Column(
          children: [
            _topBar(),
            Expanded(
              child: RefreshIndicator(
                onRefresh: () => Future.wait([widget.onReload(), _loadToday()]),
                child: ListView(
                  padding: EdgeInsets.only(bottom: 24.h),
                  children: _searching ? _results(query) : _sections(),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // --- Top bar: menu, brand, search, wallet and notifications ---
  Widget _topBar() {
    Widget iconButton(IconData icon, String tip, VoidCallback onTap) => IconButton(
      tooltip: tip,
      onPressed: onTap,
      visualDensity: VisualDensity.compact,
      icon: Icon(icon, color: Colors.white, size: 23.r),
    );
    return AnnotatedRegion<SystemUiOverlayStyle>(
      // Light status bar icons on the dark bar.
      value: SystemUiOverlayStyle.light,
      child: ColoredBox(
        color: HomeColors.navy,
        child: SafeArea(
          bottom: false,
          child: Padding(
            padding: EdgeInsets.fromLTRB(4.w, 6.h, 6.w, 6.h),
            child: _searching
                ? Row(
                    children: [
                      iconButton(Icons.arrow_back_rounded, 'Close search', _stopSearch),
                      Expanded(
                        child: TextField(
                          controller: _search,
                          autofocus: true,
                          onChanged: (_) => setState(() {}),
                          textInputAction: TextInputAction.search,
                          style: homeText(14, HomeColors.ink),
                          cursorColor: const Color(0xFF1E40AF),
                          decoration: InputDecoration(
                            hintText: 'Search services and astrologers',
                            hintStyle: homeText(13.5, const Color(0xFF64748B), FontWeight.w400),
                            filled: true,
                            fillColor: Colors.white,
                            isDense: true,
                            contentPadding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 11.h),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12.r), borderSide: BorderSide.none),
                            suffixIcon: _search.text.isEmpty
                                ? null
                                : IconButton(
                                    tooltip: 'Clear search',
                                    icon: const Icon(Icons.close_rounded, color: Color(0xFF64748B)),
                                    onPressed: () => setState(_search.clear),
                                  ),
                          ),
                        ),
                      ),
                    ],
                  )
                : Row(
                    children: [
                      iconButton(Icons.menu_rounded, 'Menu', () => _scaffold.currentState?.openDrawer()),
                      Container(
                        width: 34.r,
                        height: 34.r,
                        padding: const EdgeInsets.all(1.5),
                        decoration: const BoxDecoration(shape: BoxShape.circle, color: HomeColors.gold),
                        child: ClipOval(child: Image.asset('assets/images/iiaras_icon.jpg', fit: BoxFit.cover, cacheWidth: 120)),
                      ),
                      SizedBox(width: 7.w),
                      Expanded(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(kBrandName, style: homeText(19, Colors.white, FontWeight.w800)),
                              Text(kBrandTagline, style: homeText(9, Colors.white70)),
                            ],
                          ),
                        ),
                      ),
                      iconButton(Icons.search_rounded, 'Search', () => setState(() => _searching = true)),
                      Tooltip(
                        message: 'Wallet',
                        child: InkWell(
                          borderRadius: BorderRadius.circular(20.r),
                          onTap: () => openComingSoon(context, 'Wallet'),
                          child: Container(
                            padding: EdgeInsets.symmetric(horizontal: 9.w, vertical: 6.h),
                            decoration: BoxDecoration(
                              border: Border.all(color: Colors.white38),
                              borderRadius: BorderRadius.circular(20.r),
                            ),
                            child: Row(
                              children: [
                                Icon(Icons.account_balance_wallet_outlined, color: Colors.white, size: 16.r),
                                SizedBox(width: 5.w),
                                Text('₹ 0', style: homeText(12.5, Colors.white, FontWeight.w700)),
                                SizedBox(width: 4.w),
                                Icon(Icons.add_circle_rounded, color: HomeColors.gold, size: 16.r),
                              ],
                            ),
                          ),
                        ),
                      ),
                      iconButton(Icons.notifications_none_rounded, 'Notifications', () => _openItem('notifications')),
                    ],
                  ),
          ),
        ),
      ),
    );
  }

  // --- Side menu ---
  Widget _drawer() {
    final profile = GlobalBirthProfile();
    final named = profile.isProfileSet && profile.personName.trim().isNotEmpty;
    void go(VoidCallback action) {
      _scaffold.currentState?.closeDrawer();
      action();
    }

    Widget item(IconData icon, String label, VoidCallback onTap) => ListTile(
      leading: Icon(icon, color: c.accent),
      title: Text(label, style: homeText(15, c.text, FontWeight.w600)),
      onTap: () => go(onTap),
    );
    return Drawer(
      backgroundColor: c.isDark ? const Color(0xFF0A034D) : Colors.white,
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          Container(
            color: HomeColors.navy,
            padding: EdgeInsets.fromLTRB(20.w, MediaQuery.paddingOf(context).top + 20.h, 20.w, 20.h),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 26.r,
                  backgroundColor: HomeColors.gold,
                  child: named
                      ? Text(profile.personName.trim().characters.first.toUpperCase(), style: homeText(20, HomeColors.ink, FontWeight.w800))
                      : Icon(Icons.person_rounded, color: HomeColors.ink, size: 28.r),
                ),
                SizedBox(width: 12.w),
                Expanded(
                  child: Text(named ? 'Hi ${profile.personName.trim()}' : 'Welcome', maxLines: 1, overflow: TextOverflow.ellipsis, style: homeText(18, Colors.white, FontWeight.w700)),
                ),
              ],
            ),
          ),
          item(Icons.headset_mic_rounded, 'Consult an Astrologer', () => widget.onOpenTab(HomeTab.consult)),
          item(Icons.grid_view_rounded, 'All Services', () => widget.onOpenTab(HomeTab.services)),
          item(Icons.spa_rounded, 'Remedies', _openRemedies),
          item(Icons.receipt_long_rounded, 'My Orders', () => widget.onOpenTab(HomeTab.orders)),
          item(Icons.person_rounded, 'Profile', () => widget.onOpenTab(HomeTab.profile)),
          SwitchListTile(
            secondary: Icon(c.isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded, color: c.accent),
            title: Text('Dark theme', style: homeText(15, c.text, FontWeight.w600)),
            value: c.isDark,
            activeThumbColor: HomeColors.gold,
            onChanged: (_) => widget.onToggleTheme(),
          ),
        ],
      ),
    );
  }

  List<Widget> _results(String query) {
    if (query.isEmpty) {
      return const [HomeNotice(icon: Icons.search_rounded, title: 'Search', message: 'Type a service, such as Kundli or Tarot, or an astrologer\'s name.')];
    }
    final items = AstroItem.items.where((i) => '${i.title} ${i.subtitle}'.toLowerCase().contains(query));
    final people = (widget.astrologers ?? []).where((a) => [a.name, ...a.specialties, ...a.languages].join(' ').toLowerCase().contains(query));
    Widget row(Widget leading, String title, String subtitle, VoidCallback onTap) => ListTile(
      leading: leading,
      title: Text(title, style: homeText(15, c.text, FontWeight.w600)),
      subtitle: Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: homeText(12.5, c.muted, FontWeight.w400)),
      trailing: Icon(Icons.chevron_right_rounded, color: c.muted),
      onTap: onTap,
    );
    return [
      for (final i in items)
        row(
          CircleAvatar(
            backgroundColor: c.tint,
            child: Icon(i.category.icon, color: c.accent, size: 20.r),
          ),
          i.title,
          i.subtitle,
          () => _openItem(i.id),
        ),
      for (final a in people) row(AstrologerPhoto(a, size: 40), a.name, a.specialties.join(', '), () => showAstrologer(context, a)),
      if (items.isEmpty && people.isEmpty) const HomeNotice(icon: Icons.search_off_rounded, title: 'Nothing found', message: 'Try a different word, such as Kundli or Tarot.'),
    ];
  }

  List<Widget> _sections() => [
    _heroAndShortcuts(),
    _heading('Explore Astrology Services', onViewAll: () => widget.onOpenTab(HomeTab.services)),
    _services(),
    _consultBanner(),
    _heading('Top Astrologers', onViewAll: () => widget.onOpenTab(HomeTab.consult)),
    _astrologers(),
    _heading('My Sessions'),
    HomeNotice(
      icon: Icons.forum_rounded,
      title: 'No sessions yet',
      message: 'Your chats and calls with astrologers will show here.',
      button: 'Find an astrologer',
      onPressed: () => widget.onOpenTab(HomeTab.consult),
    ),
    _heading('Remedies Store', onViewAll: _openRemedies),
    CardRow(
      children: [
        IconTile(icon: Icons.diamond_rounded, label: 'Gemstones & Crystals', onTap: () => _push(const CrystalMatchScreen())),
        IconTile(icon: Icons.spa_rounded, label: 'Personal Remedies', onTap: () => _push(const NumerologyRemediesScreen())),
        IconTile(icon: Icons.blur_circular_rounded, label: 'Rudraksha', soon: true, onTap: () => openComingSoon(context, 'Rudraksha')),
        IconTile(icon: Icons.radio_button_unchecked_rounded, label: 'Bracelets', soon: true, onTap: () => openComingSoon(context, 'Bracelets')),
      ],
    ),
    _heading('From our blog'),
    CardRow(children: [for (final a in Article.all) _articleCard(a)]),
    if (_today != null) ..._todayCards(_today!),
    _feedbackCard(),
  ];

  /// Section title with a gold mark on the left and an optional "View All".
  Widget _heading(String title, {VoidCallback? onViewAll}) => Padding(
    padding: EdgeInsets.fromLTRB(16.w, 20.h, 6.w, 4.h),
    child: Row(
      children: [
        Container(
          width: 4.w,
          height: 18.h,
          decoration: BoxDecoration(color: HomeColors.gold, borderRadius: BorderRadius.circular(2.r)),
        ),
        SizedBox(width: 8.w),
        Expanded(child: Text(title, style: homeText(17, c.text, FontWeight.w700))),
        if (onViewAll != null)
          TextButton(
            onPressed: onViewAll,
            style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('View All', style: homeText(13, c.accent, FontWeight.w700)),
                Icon(Icons.chevron_right_rounded, color: c.accent, size: 18.r),
              ],
            ),
          ),
      ],
    ),
  );

  // --- Guide banner, with the shortcut card overlapping its lower edge ---
  Widget _heroAndShortcuts() => Stack(
    children: [
      Positioned.fill(
        bottom: 40.h,
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: const LinearGradient(colors: [HomeColors.navy, Color(0xFF1E2A78)], begin: Alignment.topCenter, end: Alignment.bottomCenter),
            borderRadius: BorderRadius.vertical(bottom: Radius.circular(24.r)),
          ),
        ),
      ),
      Column(
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(18.w, 10.h, 8.w, 18.h),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Your Personal\nAstrology Guide', style: homeText(23, Colors.white, FontWeight.w800).copyWith(height: 1.15)),
                      SizedBox(height: 8.h),
                      Text('Get accurate predictions, practical remedies and life solutions.', style: homeText(12, Colors.white70, FontWeight.w400)),
                      SizedBox(height: 14.h),
                      FilledButton(
                        onPressed: () => widget.onOpenTab(HomeTab.consult),
                        style: FilledButton.styleFrom(
                          backgroundColor: HomeColors.gold,
                          foregroundColor: HomeColors.ink,
                          padding: EdgeInsets.symmetric(horizontal: 18.w, vertical: 10.h),
                          shape: const StadiumBorder(),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text('Consult Now', style: homeText(13.5, HomeColors.ink, FontWeight.w800)),
                            SizedBox(width: 6.w),
                            Icon(Icons.arrow_forward_rounded, size: 17.r),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(width: 136.r, height: 136.r, child: const _ZodiacMoon()),
              ],
            ),
          ),
          _shortcuts(),
        ],
      ),
    ],
  );

  Widget _shortcuts() {
    final all = [
      (Icons.calendar_month_rounded, 'Book\nConsultation', const Color(0xFF7C3AED), () => widget.onOpenTab(HomeTab.consult)),
      (Icons.description_rounded, 'My\nReports', const Color(0xFF2563EB), () => openComingSoon(context, 'My Reports')),
      (Icons.account_balance_wallet_rounded, 'Wallet &\nPayments', const Color(0xFF16A34A), () => openComingSoon(context, 'Wallet')),
      (Icons.card_giftcard_rounded, 'Offers &\nSubscriptions', const Color(0xFFDB2777), () => _openItem('subscribe')),
    ];
    return Container(
      margin: EdgeInsets.symmetric(horizontal: 14.w),
      padding: EdgeInsets.symmetric(vertical: 12.h),
      decoration: c.box(radius: 16),
      child: IntrinsicHeight(
        child: Row(
          children: [
            for (final (i, (icon, label, color, onTap)) in all.indexed) ...[
              if (i > 0) VerticalDivider(width: 1, thickness: 1, color: c.border),
              Expanded(
                child: BouncyTouchCard(
                  onTap: onTap,
                  child: Column(
                    children: [
                      Container(
                        padding: EdgeInsets.all(8.r),
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: c.isDark ? 0.25 : 0.1),
                          borderRadius: BorderRadius.circular(10.r),
                        ),
                        child: Icon(icon, color: c.isDark ? Color.lerp(color, Colors.white, 0.4) : color, size: 22.r),
                      ),
                      SizedBox(height: 6.h),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(label, textAlign: TextAlign.center, style: homeText(11, c.text, FontWeight.w600)),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  // --- Colourful grid of the main services ---
  Widget _services() {
    final all = [
      (Icons.grid_on_rounded, 'Kundli\n(Horoscope)', const Color(0xFFEA580C), () => _openItem('horoscope')),
      (Icons.favorite_border_rounded, 'Kundli\nMatching', const Color(0xFFDB2777), () => _openItem('match_making')),
      (Icons.onetwothree_rounded, 'Numerology', const Color(0xFF7C3AED), () => _openItem('numerology')),
      (Icons.diamond_outlined, 'Gemstone\nSuggestion', const Color(0xFF0284C7), () => _push(const CrystalMatchScreen())),
      (Icons.style_rounded, 'Tarot\nReading', const Color(0xFF9333EA), () => _openItem('tarot')),
      (Icons.wb_sunny_outlined, 'Daily\nHoroscope', const Color(0xFFD97706), () => _openItem('daily_horoscope')),
      (Icons.calendar_month_outlined, 'Panchang', const Color(0xFF2563EB), () => _openItem('muhurat')),
      (Icons.local_florist_outlined, 'Muhurat', const Color(0xFFE11D48), () => _openItem('muhurat')),
      (Icons.spa_outlined, 'Remedies', const Color(0xFF16A34A), _openRemedies),
      (Icons.apps_rounded, 'All\nServices', const Color(0xFF4F46E5), () => widget.onOpenTab(HomeTab.services)),
    ];
    Widget tile((IconData, String, Color, VoidCallback) s) {
      final (icon, label, color, onTap) = s;
      return BouncyTouchCard(
        onTap: onTap,
        child: AspectRatio(
          aspectRatio: 0.8,
          child: Container(
            padding: EdgeInsets.symmetric(horizontal: 3.w, vertical: 6.h),
            decoration: BoxDecoration(
              color: color.withValues(alpha: c.isDark ? 0.2 : 0.08),
              borderRadius: BorderRadius.circular(14.r),
              border: Border.all(color: color.withValues(alpha: c.isDark ? 0.45 : 0.2)),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, color: c.isDark ? Color.lerp(color, Colors.white, 0.4) : color, size: 27.r),
                SizedBox(height: 5.h),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(label, textAlign: TextAlign.center, style: homeText(10.5, c.text, FontWeight.w600).copyWith(height: 1.15)),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 4.h),
      child: Column(
        spacing: 8.h,
        children: [
          for (var row = 0; row < all.length; row += 5)
            Row(
              spacing: 8.w,
              children: [for (final s in all.skip(row).take(5)) Expanded(child: tile(s))],
            ),
        ],
      ),
    );
  }

  // --- Banner leading to the consult tab ---
  Widget _consultBanner() {
    Widget feature(IconData icon, String label) => Expanded(
      child: Row(
        children: [
          Icon(icon, color: HomeColors.gold, size: 17.r),
          SizedBox(width: 5.w),
          Flexible(child: Text(label, style: homeText(10, Colors.white, FontWeight.w500).copyWith(height: 1.15))),
        ],
      ),
    );
    return BouncyTouchCard(
      scaleDown: 0.98,
      onTap: () => widget.onOpenTab(HomeTab.consult),
      child: Container(
        margin: EdgeInsets.fromLTRB(14.w, 18.h, 14.w, 0),
        padding: EdgeInsets.fromLTRB(16.w, 14.h, 12.w, 14.h),
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [HomeColors.navy, Color(0xFF312E81)], begin: Alignment.centerLeft, end: Alignment.centerRight),
          borderRadius: BorderRadius.circular(18.r),
          boxShadow: [BoxShadow(color: HomeColors.navy.withValues(alpha: 0.3), blurRadius: 12, offset: const Offset(0, 5))],
        ),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Consult with', style: homeText(15, Colors.white, FontWeight.w600)),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text('Expert Astrologers', style: homeText(23, HomeColors.gold, FontWeight.w800)),
                      ),
                    ],
                  ),
                ),
                Container(
                  width: 62.r,
                  height: 62.r,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(colors: [HomeColors.gold.withValues(alpha: 0.55), HomeColors.gold.withValues(alpha: 0)]),
                  ),
                  child: Icon(Icons.self_improvement_rounded, color: Colors.white, size: 42.r),
                ),
              ],
            ),
            SizedBox(height: 10.h),
            Row(
              spacing: 6.w,
              children: [feature(Icons.verified_user_outlined, 'Verified\nExperts'), feature(Icons.bolt_rounded, 'Instant\nConsultation'), feature(Icons.headset_mic_outlined, 'Chat | Call\n| Video')],
            ),
          ],
        ),
      ),
    );
  }

  // --- Astrologers added in the admin panel ---
  Widget _astrologers() {
    final list = widget.astrologers;
    if (list == null || list.isEmpty) return AstrologersNotice(failed: widget.failed, loading: list == null, onReload: widget.onReload);
    return CardRow(
      stretch: false,
      children: [
        for (final a in list.take(10))
          BouncyTouchCard(
            onTap: () => showAstrologer(context, a),
            child: Container(
              width: 150.w,
              padding: EdgeInsets.all(10.r),
              decoration: c.box(radius: 16),
              child: Column(
                children: [
                  AstrologerPhoto(a, size: 64),
                  SizedBox(height: 8.h),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Flexible(
                        child: Text(a.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: homeText(13.5, c.text, FontWeight.w700)),
                      ),
                      SizedBox(width: 3.w),
                      Icon(Icons.verified_rounded, color: const Color(0xFF2563EB), size: 14.r),
                    ],
                  ),
                  Text(a.specialties.isEmpty ? 'Astrologer' : a.specialties.take(2).join(' & '), maxLines: 1, overflow: TextOverflow.ellipsis, style: homeText(11, c.muted)),
                  SizedBox(height: 3.h),
                  Text('${a.experienceText} • ₹${a.price}/min', maxLines: 1, overflow: TextOverflow.ellipsis, style: homeText(11.5, c.text, FontWeight.w600)),
                  SizedBox(height: 8.h),
                  ContactButtons(a),
                ],
              ),
            ),
          ),
      ],
    );
  }

  // --- Blog ---
  Widget _articleCard(Article a) => BouncyTouchCard(
    scaleDown: 0.98,
    onTap: () => _push(ArticleScreen(a)),
    child: Container(
      width: 220.w,
      clipBehavior: Clip.antiAlias,
      decoration: c.box(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Image.asset(a.image, height: 112.h, width: double.infinity, fit: BoxFit.cover, cacheWidth: 660),
          Padding(
            padding: EdgeInsets.all(12.r),
            child: Text(a.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: homeText(14, c.text, FontWeight.w600)),
          ),
        ],
      ),
    ),
  );

  // --- Today's panchang ---
  List<Widget> _todayCards(Map<String, dynamic> today) {
    final limbs = today['panchanga'] as Map<String, dynamic>? ?? const {};
    final times = today['general_timings'] as Map<String, dynamic>? ?? const {};
    String? span(String key) {
      final t = times[key];
      return t is Map && t['start'] != null && t['end'] != null ? '${t['start']} - ${t['end']}' : null;
    }

    final cards = [
      (Icons.nightlight_round, 'Tithi', limbs['tithi']?.toString()),
      (Icons.auto_awesome_rounded, 'Nakshatra', limbs['nakshatra']?.toString()),
      (Icons.check_circle_rounded, 'Abhijit Muhurta', span('abhijit')),
      (Icons.warning_amber_rounded, 'Rahu Kaal', span('rahu') ?? span('rahu_kaal')),
    ].where((card) => card.$3 != null).toList();
    if (cards.isEmpty) return const [];
    return [
      _heading('Today\'s Panchang', onViewAll: () => _openItem('muhurat')),
      CardRow(
        children: [
          for (final (icon, label, value) in cards)
            BouncyTouchCard(
              onTap: () => _openItem('muhurat'),
              child: Container(
                width: 168.w,
                padding: EdgeInsets.all(14.r),
                decoration: c.box(),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(icon, color: c.accent, size: 22.r),
                    SizedBox(height: 8.h),
                    Text(label, style: homeText(12.5, c.muted)),
                    Text(value!, style: homeText(14.5, c.text, FontWeight.w700)),
                  ],
                ),
              ),
            ),
        ],
      ),
    ];
  }

  // --- Feedback, sent to the admin panel ---
  Widget _feedbackCard() => Container(
    margin: EdgeInsets.fromLTRB(16.w, 24.h, 16.w, 8.h),
    padding: EdgeInsets.all(16.r),
    decoration: BoxDecoration(color: c.tint, borderRadius: BorderRadius.circular(18.r)),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Send us your feedback', style: homeText(16.5, c.text, FontWeight.w700)),
        Text('Tell us how we can improve the app', style: homeText(12.5, c.muted, FontWeight.w400)),
        SizedBox(height: 12.h),
        TextField(
          controller: _feedback,
          minLines: 5,
          maxLines: 8,
          maxLength: 1000,
          style: homeText(14, c.text),
          decoration: InputDecoration(
            hintText: 'Start typing here...',
            hintStyle: homeText(14, c.muted, FontWeight.w400),
            filled: true,
            fillColor: c.card,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12.r),
              borderSide: BorderSide(color: c.border),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12.r),
              borderSide: BorderSide(color: c.border),
            ),
          ),
        ),
        SizedBox(height: 6.h),
        Center(child: GoldButton(_sending ? 'Sending...' : 'Send Feedback', onPressed: _sending ? null : _sendFeedback)),
      ],
    ),
  );
}

/// Slowly turning zodiac wheel with a glowing moon in the middle.
class _ZodiacMoon extends StatelessWidget {
  const _ZodiacMoon();

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final size = box.biggest.shortestSide;
      return Stack(
        alignment: Alignment.center,
        children: [
          SmoothRotatingWidget(
            duration: const Duration(seconds: 90),
            child: CustomPaint(size: Size.square(size), painter: _ZodiacPainter()),
          ),
          Container(
            width: size * 0.42,
            height: size * 0.42,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const RadialGradient(colors: [Color(0xFFFFF7D6), Color(0xFFFCD34D), Color(0xFFF59E0B)], stops: [0.0, 0.6, 1.0], center: Alignment(-0.3, -0.3)),
              boxShadow: [BoxShadow(color: const Color(0xFFFCD34D).withValues(alpha: 0.6), blurRadius: size * 0.18, spreadRadius: size * 0.02)],
            ),
          ),
        ],
      );
    },
  );
}

class _ZodiacPainter extends CustomPainter {
  // U+FE0E asks for the plain text glyph; Android's font only has the colour emoji, which is shown instead.
  static const _signs = ['♈', '♉', '♊', '♋', '♌', '♍', '♎', '♏', '♐', '♑', '♒', '♓'];

  @override
  void paint(Canvas canvas, Size size) {
    final centre = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..color = const Color(0xFFFCD34D).withValues(alpha: 0.55)
      ..strokeWidth = 1;
    canvas.drawCircle(centre, r - 1, line);
    canvas.drawCircle(centre, r * 0.7, line);
    canvas.drawCircle(centre, r * 0.48, line..color = const Color(0xFFFCD34D).withValues(alpha: 0.3));
    line.color = const Color(0xFFFCD34D).withValues(alpha: 0.4);
    for (var i = 0; i < 12; i++) {
      final angle = i * math.pi / 6 - math.pi / 2;
      final dir = Offset(math.cos(angle), math.sin(angle));
      canvas.drawLine(centre + dir * r * 0.7, centre + dir * (r - 1), line);
      final mid = angle + math.pi / 12;
      final text = TextPainter(
        text: TextSpan(
          text: '${_signs[i]}\uFE0E',
          style: TextStyle(fontSize: r * 0.17, color: const Color(0xFFFDE68A)),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final at = centre + Offset(math.cos(mid), math.sin(mid)) * r * 0.85;
      text.paint(canvas, at - Offset(text.width / 2, text.height / 2));
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
