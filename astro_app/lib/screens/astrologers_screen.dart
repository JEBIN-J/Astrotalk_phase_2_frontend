import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../models/astrologer.dart';
import '../theme/app_theme.dart';
import '../widgets/home_parts.dart';

enum ContactMode {
  chat('Chat', Icons.chat_rounded),
  call('Call', Icons.call_rounded);

  final String label;
  final IconData icon;
  const ContactMode(this.label, this.icon);
}

/// Starts a chat or call. Live sessions aren't built yet, so this says so.
void contactAstrologer(BuildContext context, Astrologer a, ContactMode mode) => openComingSoon(context, '${mode.label} with ${a.name}');

/// Coloured title bar for pages in the bottom navigation.
class PageHeader extends StatelessWidget {
  final String title;
  final AppColorPalette palette;
  const PageHeader(this.title, {super.key, required this.palette});

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        decoration: BoxDecoration(
          gradient: AppTheme.getHeaderGradient(palette, HomeColors.of(context).isDark),
          borderRadius: BorderRadius.vertical(bottom: Radius.circular(24.r)),
        ),
        child: SafeArea(
          bottom: false,
          child: Padding(padding: EdgeInsets.fromLTRB(18.w, 14.h, 18.w, 20.h), child: Text(title, style: homeText(21, Colors.white, FontWeight.w800))),
        ),
      );
}

/// Shown in place of the list while it loads, when it fails, or when it's empty.
class AstrologersNotice extends StatelessWidget {
  final bool failed;
  final bool loading;
  final VoidCallback onReload;
  const AstrologersNotice({super.key, required this.failed, required this.loading, required this.onReload});

  @override
  Widget build(BuildContext context) {
    if (failed) {
      return HomeNotice(icon: Icons.wifi_off_rounded, title: 'Couldn\'t load astrologers', message: 'Check your internet connection.', button: 'Try again', onPressed: onReload);
    }
    if (loading) return Padding(padding: EdgeInsets.all(36.r), child: const Center(child: CircularProgressIndicator(color: HomeColors.gold)));
    return const HomeNotice(icon: Icons.person_search_rounded, title: 'No astrologers yet', message: 'New astrologers will show here soon.');
  }
}

class AstrologersScreen extends StatelessWidget {
  final ContactMode mode;
  final AppColorPalette currentPalette;
  final List<Astrologer>? astrologers;
  final bool failed;
  final Future<void> Function() onReload;

  const AstrologersScreen({
    super.key,
    required this.mode,
    required this.currentPalette,
    required this.astrologers,
    required this.failed,
    required this.onReload,
  });

  @override
  Widget build(BuildContext context) {
    final c = HomeColors.of(context);
    final list = astrologers ?? const <Astrologer>[];
    return Column(children: [
      PageHeader('${mode.label} with Astrologer', palette: currentPalette),
      Expanded(
        child: RefreshIndicator(
          onRefresh: onReload,
          child: list.isEmpty
              ? ListView(padding: EdgeInsets.only(top: 16.h), children: [AstrologersNotice(failed: failed, loading: astrologers == null, onReload: onReload)])
              : ListView.separated(
                  padding: EdgeInsets.all(16.r),
                  itemCount: list.length,
                  separatorBuilder: (_, __) => SizedBox(height: 12.h),
                  itemBuilder: (_, i) => _card(context, c, list[i]),
                ),
        ),
      ),
    ]);
  }

  Widget _card(BuildContext context, HomeColors c, Astrologer a) => GestureDetector(
        onTap: () => showAstrologer(context, a),
        child: Container(
          padding: EdgeInsets.all(14.r),
          decoration: c.box(),
          child: Row(children: [
            AstrologerPhoto(a),
            SizedBox(width: 14.w),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(a.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: homeText(16, c.text, FontWeight.w700)),
                Text(a.specialties.join(', '), maxLines: 1, overflow: TextOverflow.ellipsis, style: homeText(12.5, c.muted, FontWeight.w400)),
                Text(a.languages.join(', '), maxLines: 1, overflow: TextOverflow.ellipsis, style: homeText(12.5, c.muted, FontWeight.w400)),
                Text('Experience: ${a.experienceText}', style: homeText(12.5, c.muted, FontWeight.w400)),
                Text('₹${a.price}/min', style: homeText(14, c.text, FontWeight.w700)),
              ]),
            ),
            SizedBox(width: 8.w),
            GoldButton(mode.label, onPressed: () => contactAstrologer(context, a, mode)),
          ]),
        ),
      );
}

/// Full profile in a bottom sheet.
void showAstrologer(BuildContext context, Astrologer a) {
  final c = HomeColors.of(context);
  Widget part(String title, String text) => Padding(
        padding: EdgeInsets.only(top: 14.h),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: homeText(12.5, c.muted)),
          Text(text, style: homeText(14.5, c.text)),
        ]),
      );
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: c.isDark ? const Color(0xFF0A034D) : Colors.white,
    builder: (sheet) => SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20.w, 0, 20.w, 20.h),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Row(children: [
            AstrologerPhoto(a, size: 84),
            SizedBox(width: 16.w),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(a.name, style: homeText(20, c.text, FontWeight.w800)),
                Text('${a.experienceText} of experience', style: homeText(13, c.muted)),
                Text('₹${a.price}/min', style: homeText(16, c.text, FontWeight.w700)),
              ]),
            ),
          ]),
          if (a.about.isNotEmpty) part('About', a.about),
          part('Skills', a.specialties.join(', ')),
          part('Languages', a.languages.join(', ')),
          SizedBox(height: 20.h),
          Row(children: [
            for (final mode in ContactMode.values) ...[
              if (mode != ContactMode.values.first) SizedBox(width: 12.w),
              Expanded(
                child: GoldButton(mode.label, icon: mode.icon, onPressed: () {
                  Navigator.pop(sheet);
                  contactAstrologer(context, a, mode);
                }),
              ),
            ],
          ]),
        ]),
      ),
    ),
  );
}
