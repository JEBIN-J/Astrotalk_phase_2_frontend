import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../models/astrologer.dart';
import '../services/astro_api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/home_parts.dart';
import 'astrologers_screen.dart';
import 'dashboard_screen.dart';
import 'home_screen.dart';
import 'remedies_screen.dart';

enum HomeTab { home, chat, services, call, remedies }

/// The app's main frame: bottom navigation around the home, astrologer,
/// services and remedies pages. "Services" is the full [DashboardScreen].
class HomeShell extends StatefulWidget {
  final VoidCallback onToggleTheme;
  final bool isDark;
  final AppColorPalette currentPalette;
  final Function(AppColorPalette) onSelectPalette;

  const HomeShell({
    super.key,
    required this.onToggleTheme,
    required this.isDark,
    required this.currentPalette,
    required this.onSelectPalette,
  });

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  HomeTab _tab = HomeTab.home;

  /// Shared by the home, chat and call pages. Null while loading.
  List<Astrologer>? _astrologers;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _loadAstrologers();
  }

  Future<void> _loadAstrologers() async {
    if (_failed) setState(() => _failed = false);
    try {
      final list = await AstroApiService.getAstrologers();
      if (mounted) setState(() => _astrologers = list);
    } catch (e) {
      debugPrint('Could not load astrologers: $e');
      if (mounted) setState(() => _failed = _astrologers == null);
    }
  }

  void _open(HomeTab tab) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _tab = tab);
  }

  @override
  Widget build(BuildContext context) {
    final c = HomeColors(widget.isDark);
    final pages = [
      HomeScreen(
        onToggleTheme: widget.onToggleTheme,
        currentPalette: widget.currentPalette,
        astrologers: _astrologers,
        failed: _failed,
        onReload: _loadAstrologers,
        onOpenTab: _open,
      ),
      for (final mode in [ContactMode.chat, ContactMode.call])
        AstrologersScreen(
          mode: mode,
          currentPalette: widget.currentPalette,
          astrologers: _astrologers,
          failed: _failed,
          onReload: _loadAstrologers,
        ),
      RemediesScreen(currentPalette: widget.currentPalette),
    ];
    pages.insert(
      HomeTab.services.index,
      DashboardScreen(
        isDark: widget.isDark,
        onToggleTheme: widget.onToggleTheme,
        currentPalette: widget.currentPalette,
        onSelectPalette: widget.onSelectPalette,
      ),
    );

    return PopScope(
      canPop: _tab == HomeTab.home,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _open(HomeTab.home);
      },
      child: Scaffold(
        backgroundColor: c.background,
        body: IndexedStack(
          index: _tab.index,
          // Hidden pages keep their state, but their animations stop.
          children: [for (final (i, page) in pages.indexed) TickerMode(enabled: i == _tab.index, child: page)],
        ),
        bottomNavigationBar: NavigationBarTheme(
          data: NavigationBarThemeData(
            backgroundColor: c.isDark ? const Color(0xFF0A034D) : Colors.white,
            indicatorColor: HomeColors.gold.withValues(alpha: c.isDark ? 0.3 : 0.25),
            iconTheme: WidgetStateProperty.resolveWith((s) => IconThemeData(size: 23.r, color: s.contains(WidgetState.selected) ? c.accent : c.muted)),
            labelTextStyle: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? homeText(11.5, c.accent, FontWeight.w700) : homeText(11.5, c.muted)),
          ),
          child: NavigationBar(
            height: 66.h,
            selectedIndex: _tab.index,
            onDestinationSelected: (i) => _open(HomeTab.values[i]),
            destinations: const [
              NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home_rounded), label: 'Home'),
              NavigationDestination(icon: Icon(Icons.chat_bubble_outline_rounded), selectedIcon: Icon(Icons.chat_bubble_rounded), label: 'Chat'),
              NavigationDestination(icon: Icon(Icons.grid_view_outlined), selectedIcon: Icon(Icons.grid_view_rounded), label: 'Services'),
              NavigationDestination(icon: Icon(Icons.call_outlined), selectedIcon: Icon(Icons.call_rounded), label: 'Call'),
              NavigationDestination(icon: Icon(Icons.spa_outlined), selectedIcon: Icon(Icons.spa_rounded), label: 'Remedies'),
            ],
          ),
        ),
      ),
    );
  }
}
