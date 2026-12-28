import 'package:flutter/material.dart';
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

/// First page of the app: shortcuts, astrologers, remedies, guides and feedback.
class HomeScreen extends StatefulWidget {
  final VoidCallback onToggleTheme;
  final AppColorPalette currentPalette;
  final List<Astrologer>? astrologers;
  final bool failed;
  final Future<void> Function() onReload;
  final void Function(HomeTab) onOpenTab;

  const HomeScreen({
    super.key,
    required this.onToggleTheme,
    required this.currentPalette,
    required this.astrologers,
    required this.failed,
    required this.onReload,
    required this.onOpenTab,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _search = TextEditingController();
  final _feedback = TextEditingController();
  Map<String, dynamic>? _today;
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
      final today = await AstroApiService.getMuhurat(
        lat: saved?.latitude ?? profile.latitude,
        lon: saved?.longitude ?? profile.longitude,
        tz: saved?.timezone ?? profile.timezone,
      );
      if (mounted) setState(() => _today = today);
    } catch (e) {
      debugPrint('Could not load today\'s panchang: $e');
    }
  }

  void _openItem(String id) => AstroFeatureDialogs.openFeature(
        context,
        AstroItem.items.firstWhere((i) => i.id == id),
        onToggleTheme: widget.onToggleTheme,
        isDark: c.isDark,
        currentPalette: widget.currentPalette,
      );

  void _push(Widget page) => Navigator.push(context, MaterialPageRoute(builder: (_) => page));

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
        SnackBar(content: Text(text, style: homeText(13.5, Colors.white)), backgroundColor: const Color(0xFF4338CA), behavior: SnackBarBehavior.floating),
      );

  @override
  Widget build(BuildContext context) {
    // Rebuilds when another screen closes, so a newly entered name shows up.
    ModalRoute.of(context);
    final query = _search.text.trim().toLowerCase();
    return Scaffold(
      backgroundColor: c.background,
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: MediaQuery.viewInsetsOf(context).bottom > 0
          ? null
          : Padding(
              padding: EdgeInsets.symmetric(horizontal: 12.w),
              child: Row(children: [
                Expanded(child: GoldButton('Chat with Astrologer', icon: Icons.chat_rounded, onPressed: () => widget.onOpenTab(HomeTab.chat))),
                SizedBox(width: 10.w),
                Expanded(child: GoldButton('Call with Astrologer', icon: Icons.call_rounded, onPressed: () => widget.onOpenTab(HomeTab.call))),
              ]),
            ),
      body: Column(children: [
        _header(),
        Expanded(
          child: RefreshIndicator(
            onRefresh: () => Future.wait([widget.onReload(), _loadToday()]),
            child: ListView(
              // Room for the floating buttons.
              padding: EdgeInsets.only(bottom: 84.h),
              children: query.isNotEmpty ? _results(query) : _sections(),
            ),
          ),
        ),
      ]),
    );
  }

  // --- Header: greeting, wallet, theme and search ---
  Widget _header() {
    final profile = GlobalBirthProfile();
    final name = profile.isProfileSet && profile.personName.trim().isNotEmpty ? profile.personName.trim() : 'there';
    return Container(
      decoration: BoxDecoration(
        gradient: AppTheme.getHeaderGradient(widget.currentPalette, c.isDark),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(24.r)),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(16.w, 10.h, 16.w, 16.h),
          child: Column(children: [
            Row(children: [
              CircleAvatar(
                radius: 20.r,
                backgroundColor: HomeColors.gold,
                child: name == 'there'
                    ? Icon(Icons.person_rounded, color: HomeColors.ink, size: 22.r)
                    : Text(name.characters.first.toUpperCase(), style: homeText(18, HomeColors.ink, FontWeight.w700)),
              ),
              SizedBox(width: 10.w),
              Expanded(child: Text('Hi $name', maxLines: 1, overflow: TextOverflow.ellipsis, style: homeText(18, Colors.white, FontWeight.w700))),
              Tooltip(
                message: 'Wallet',
                child: InkWell(
                  borderRadius: BorderRadius.circular(20.r),
                  onTap: () => openComingSoon(context, 'Wallet'),
                  child: Container(
                    padding: EdgeInsets.symmetric(horizontal: 11.w, vertical: 7.h),
                    decoration: BoxDecoration(border: Border.all(color: Colors.white54), borderRadius: BorderRadius.circular(20.r)),
                    child: Row(children: [
                      Icon(Icons.account_balance_wallet_outlined, color: Colors.white, size: 17.r),
                      SizedBox(width: 6.w),
                      Text('₹ 0', style: homeText(13, Colors.white, FontWeight.w700)),
                      SizedBox(width: 5.w),
                      Icon(Icons.add_circle_rounded, color: HomeColors.gold, size: 17.r),
                    ]),
                  ),
                ),
              ),
              IconButton(
                tooltip: c.isDark ? 'Light theme' : 'Dark theme',
                onPressed: widget.onToggleTheme,
                icon: Icon(c.isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded, color: Colors.white, size: 21.r),
              ),
            ]),
            SizedBox(height: 10.h),
            TextField(
              controller: _search,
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
                contentPadding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 13.h),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14.r), borderSide: BorderSide.none),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14.r), borderSide: BorderSide.none),
                focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14.r), borderSide: const BorderSide(color: HomeColors.gold, width: 2)),
                suffixIcon: _search.text.isEmpty
                    ? const Icon(Icons.search_rounded, color: Color(0xFF64748B))
                    : IconButton(tooltip: 'Clear search', icon: const Icon(Icons.close_rounded, color: Color(0xFF64748B)), onPressed: () => setState(_search.clear)),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  List<Widget> _results(String query) {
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
      for (final i in items) row(CircleAvatar(backgroundColor: c.tint, child: Icon(i.category.icon, color: c.accent, size: 20.r)), i.title, i.subtitle, () => _openItem(i.id)),
      for (final a in people) row(AstrologerPhoto(a, size: 40), a.name, a.specialties.join(', '), () => showAstrologer(context, a)),
      if (items.isEmpty && people.isEmpty) const HomeNotice(icon: Icons.search_off_rounded, title: 'Nothing found', message: 'Try a different word, such as Kundli or Tarot.'),
    ];
  }

  List<Widget> _sections() => [
        _shortcuts(),
        SizedBox(height: 12.h),
        _banners(),
        const SectionTitle('My Sessions'),
        HomeNotice(
          icon: Icons.forum_rounded,
          title: 'No sessions yet',
          message: 'Your chats and calls with astrologers will show here.',
          button: 'Find an astrologer',
          onPressed: () => widget.onOpenTab(HomeTab.chat),
        ),
        SectionTitle('Astrologers', action: 'View All', onAction: () => widget.onOpenTab(HomeTab.chat)),
        _astrologers(),
        SectionTitle('Remedies Store', action: 'View All', onAction: () => widget.onOpenTab(HomeTab.remedies)),
        CardRow(children: [
          IconTile(icon: Icons.diamond_rounded, label: 'Gemstones & Crystals', onTap: () => _push(const CrystalMatchScreen())),
          IconTile(icon: Icons.spa_rounded, label: 'Personal Remedies', onTap: () => _push(const NumerologyRemediesScreen())),
          IconTile(icon: Icons.blur_circular_rounded, label: 'Rudraksha', soon: true, onTap: () => openComingSoon(context, 'Rudraksha')),
          IconTile(icon: Icons.radio_button_unchecked_rounded, label: 'Bracelets', soon: true, onTap: () => openComingSoon(context, 'Bracelets')),
        ]),
        const SectionTitle('From our blog'),
        CardRow(children: [for (final a in Article.all) _articleCard(a)]),
        if (_today != null) ..._todayCards(_today!),
        _feedbackCard(),
        _promises(),
      ];

  // --- Round shortcuts ---
  Widget _shortcuts() {
    final all = [
      (Icons.grid_view_rounded, 'All\nServices', () => widget.onOpenTab(HomeTab.services)),
      (Icons.wb_twilight_rounded, 'Daily\nHoroscope', () => _openItem('daily_horoscope')),
      (Icons.grid_on_rounded, 'Free\nKundli', () => _openItem('horoscope')),
      (Icons.diamond_rounded, 'Gemstones', () => _push(const CrystalMatchScreen())),
      (Icons.favorite_rounded, 'Kundli\nMatching', () => _openItem('match_making')),
      (Icons.style_rounded, 'Tarot', () => _openItem('tarot')),
    ];
    return Padding(
      padding: EdgeInsets.fromLTRB(8.w, 18.h, 8.w, 4.h),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (final (icon, label, onTap) in all)
          Expanded(
            child: BouncyTouchCard(
              onTap: onTap,
              child: Column(children: [
                Container(
                  width: 50.r,
                  height: 50.r,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(colors: [Color(0xFFFBBF24), HomeColors.gold], begin: Alignment.topLeft, end: Alignment.bottomRight),
                  ),
                  child: Icon(icon, color: HomeColors.ink, size: 24.r),
                ),
                SizedBox(height: 6.h),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: 3.w),
                  child: FittedBox(fit: BoxFit.scaleDown, child: Text(label, textAlign: TextAlign.center, style: homeText(11.5, c.text))),
                ),
              ]),
            ),
          ),
      ]),
    );
  }

  // --- Banners ---
  Widget _banners() {
    Widget banner(String title, String subtitle, String button, String image, String id) => BouncyTouchCard(
          scaleDown: 0.98,
          onTap: () => _openItem(id),
          child: Container(
            width: 312.w,
            padding: EdgeInsets.all(18.r),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18.r),
              image: DecorationImage(
                image: ResizeImage(AssetImage(image), width: 900),
                fit: BoxFit.cover,
                colorFilter: ColorFilter.mode(const Color(0xFF040133).withValues(alpha: 0.72), BlendMode.srcATop),
              ),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
              Text(title, style: homeText(19, const Color(0xFFFFD54F), FontWeight.w800)),
              Text(subtitle, style: homeText(13, Colors.white)),
              SizedBox(height: 12.h),
              Container(
                padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 7.h),
                decoration: BoxDecoration(border: Border.all(color: const Color(0xFFFFD54F)), borderRadius: BorderRadius.circular(20.r)),
                child: Text(button, style: homeText(12, Colors.white, FontWeight.w700)),
              ),
            ]),
          ),
        );
    return CardRow(children: [
      banner('Lal Kitab Kundli', 'Your personalised report', 'Get my report', 'assets/images/tarot/tarot_cosmic_bg.jpg', 'lal_kitab'),
      banner('Varshaphal', 'See what your year ahead holds', 'See my year', 'assets/images/tarot/tarot_horoscope_2026.jpg', 'varshaphal'),
      banner('Tarot Reading', 'Pick your cards and ask a question', 'Start reading', 'assets/images/tarot/tarot_bg.jpg', 'tarot'),
    ]);
  }

  // --- Astrologers added in the admin panel ---
  Widget _astrologers() {
    final list = widget.astrologers;
    if (list == null || list.isEmpty) return AstrologersNotice(failed: widget.failed, loading: list == null, onReload: widget.onReload);
    return CardRow(stretch: false, children: [
      for (final a in list.take(10))
        BouncyTouchCard(
          onTap: () => showAstrologer(context, a),
          child: Container(
            width: 142.w,
            padding: EdgeInsets.all(12.r),
            decoration: c.box(),
            child: Column(children: [
              AstrologerPhoto(a, size: 76),
              SizedBox(height: 8.h),
              Text(a.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: homeText(14.5, c.text, FontWeight.w700)),
              Text(a.specialties.first, maxLines: 1, overflow: TextOverflow.ellipsis, style: homeText(11.5, c.muted)),
              Text('₹${a.price}/min', style: homeText(13, c.text, FontWeight.w600)),
              SizedBox(height: 8.h),
              OutlinedButton(
                onPressed: () => contactAstrologer(context, a, ContactMode.chat),
                style: OutlinedButton.styleFrom(
                  minimumSize: Size(double.infinity, 38.h),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  side: BorderSide(color: c.accent),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.r)),
                ),
                child: Text('Chat', style: homeText(13, c.accent, FontWeight.w700)),
              ),
            ]),
          ),
        ),
    ]);
  }

  // --- Blog ---
  Widget _articleCard(Article a) => BouncyTouchCard(
        scaleDown: 0.98,
        onTap: () => _push(ArticleScreen(a)),
        child: Container(
          width: 220.w,
          clipBehavior: Clip.antiAlias,
          decoration: c.box(),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Image.asset(a.image, height: 112.h, width: double.infinity, fit: BoxFit.cover, cacheWidth: 660),
            Padding(
              padding: EdgeInsets.all(12.r),
              child: Text(a.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: homeText(14, c.text, FontWeight.w600)),
            ),
          ]),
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
      SectionTitle('Today\'s Panchang', action: 'View All', onAction: () => _openItem('muhurat')),
      CardRow(children: [
        for (final (icon, label, value) in cards)
          BouncyTouchCard(
            onTap: () => _openItem('muhurat'),
            child: Container(
              width: 168.w,
              padding: EdgeInsets.all(14.r),
              decoration: c.box(),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(icon, color: c.accent, size: 22.r),
                SizedBox(height: 8.h),
                Text(label, style: homeText(12.5, c.muted)),
                Text(value!, style: homeText(14.5, c.text, FontWeight.w700)),
              ]),
            ),
          ),
      ]),
    ];
  }

  // --- Feedback, sent to the admin panel ---
  Widget _feedbackCard() => Container(
        margin: EdgeInsets.fromLTRB(16.w, 24.h, 16.w, 8.h),
        padding: EdgeInsets.all(16.r),
        decoration: BoxDecoration(color: c.tint, borderRadius: BorderRadius.circular(18.r)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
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
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12.r), borderSide: BorderSide(color: c.border)),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12.r), borderSide: BorderSide(color: c.border)),
            ),
          ),
          SizedBox(height: 6.h),
          Center(child: GoldButton(_sending ? 'Sending...' : 'Send Feedback', onPressed: _sending ? null : _sendFeedback)),
        ]),
      );

  Widget _promises() => Padding(
        padding: EdgeInsets.fromLTRB(8.w, 18.h, 8.w, 12.h),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          for (final (icon, label) in const [
            (Icons.lock_rounded, 'Private &\nConfidential'),
            (Icons.verified_user_rounded, 'Verified\nAstrologers'),
            (Icons.payments_rounded, 'Secure\nPayments'),
          ])
            Expanded(
              child: Column(children: [
                CircleAvatar(radius: 30.r, backgroundColor: c.tint, child: Icon(icon, color: c.accent, size: 28.r)),
                SizedBox(height: 8.h),
                Text(label, textAlign: TextAlign.center, style: homeText(12.5, c.text)),
              ]),
            ),
        ]),
      );
}
