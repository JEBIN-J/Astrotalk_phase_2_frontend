import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../models/astrologer.dart';
import '../theme/app_theme.dart';
import '../widgets/home_parts.dart';

enum ContactMode {
  chat('Chat', Icons.chat_rounded),
  call('Call', Icons.call_rounded),
  video('Video', Icons.videocam_rounded);

  final String label;
  final IconData icon;
  const ContactMode(this.label, this.icon);
}

/// Starts a chat or call. Live sessions aren't built yet, so this says so.
void contactAstrologer(BuildContext context, Astrologer a, ContactMode mode) => openComingSoon(context, '${mode.label} with ${a.name}');

/// Small Chat, Call and Video buttons side by side.
class ContactButtons extends StatelessWidget {
  final Astrologer astrologer;
  const ContactButtons(this.astrologer, {super.key});

  static const _colors = {
    ContactMode.chat: Color(0xFF2563EB),
    ContactMode.call: Color(0xFF16A34A),
    ContactMode.video: Color(0xFF9333EA),
  };

  @override
  Widget build(BuildContext context) {
    final c = HomeColors.of(context);
    return Row(spacing: 5.w, children: [
      for (final mode in ContactMode.values)
        Expanded(
          child: Material(
            color: _colors[mode]!.withValues(alpha: c.isDark ? 0.22 : 0.1),
            borderRadius: BorderRadius.circular(10.r),
            child: InkWell(
              borderRadius: BorderRadius.circular(10.r),
              onTap: () => contactAstrologer(context, astrologer, mode),
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: 6.h),
                child: Column(children: [
                  Icon(mode.icon, size: 17.r, color: c.isDark ? Colors.white : _colors[mode]),
                  SizedBox(height: 2.h),
                  Text(mode.label, style: homeText(10.5, c.text, FontWeight.w600)),
                ]),
              ),
            ),
          ),
        ),
    ]);
  }
}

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
          child: Padding(
            padding: EdgeInsets.fromLTRB(18.w, 14.h, 18.w, 20.h),
            child: Row(children: [
              // Pages opened on top of the tabs get a way back.
              if (ModalRoute.of(context)?.canPop ?? false) ...[
                InkResponse(onTap: () => Navigator.maybePop(context), child: Icon(Icons.arrow_back_rounded, color: Colors.white, size: 24.r)),
                SizedBox(width: 12.w),
              ],
              Expanded(child: Text(title, style: homeText(21, Colors.white, FontWeight.w800))),
            ]),
          ),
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
  final AppColorPalette currentPalette;
  final List<Astrologer>? astrologers;
  final bool failed;
  final Future<void> Function() onReload;

  const AstrologersScreen({
    super.key,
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
      PageHeader('Consult an Astrologer', palette: currentPalette),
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
                SizedBox(height: 8.h),
                ContactButtons(a),
              ]),
            ),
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
              if (mode != ContactMode.values.first) SizedBox(width: 8.w),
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
