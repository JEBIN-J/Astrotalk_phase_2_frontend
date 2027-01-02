import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../models/astrologer.dart';
import '../services/astro_api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/home_parts.dart';
import 'account_screens.dart';
import 'astrologers_screen.dart';
import 'dashboard_screen.dart';
import 'home_screen.dart';
import 'whatsapp_sheet.dart';

enum HomeTab { home, consult, services, orders, profile }

/// The app's main frame: bottom navigation around the home, consult,
/// services, orders and profile pages. "Services" is the full [DashboardScreen].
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

  /// Shared by the home and consult pages. Null while loading.
  List<Astrologer>? _astrologers;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _loadAstrologers();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) WhatsAppSheet.askOnce(context);
    });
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
      AstrologersScreen(
        currentPalette: widget.currentPalette,
        astrologers: _astrologers,
        failed: _failed,
        onReload: _loadAstrologers,
      ),
      DashboardScreen(
        isDark: widget.isDark,
        onToggleTheme: widget.onToggleTheme,
        currentPalette: widget.currentPalette,
        onSelectPalette: widget.onSelectPalette,
      ),
      OrdersScreen(currentPalette: widget.currentPalette, onConsult: () => _open(HomeTab.consult)),
      ProfileScreen(currentPalette: widget.currentPalette, onToggleTheme: widget.onToggleTheme, onOpenOrders: () => _open(HomeTab.orders)),
    ];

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
            backgroundColor: HomeColors.navy,
            indicatorColor: HomeColors.gold.withValues(alpha: 0.22),
            indicatorShape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.r), side: BorderSide(color: HomeColors.gold.withValues(alpha: 0.6))),
            iconTheme: WidgetStateProperty.resolveWith((s) => IconThemeData(size: 23.r, color: s.contains(WidgetState.selected) ? HomeColors.gold : Colors.white70)),
            labelTextStyle: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? homeText(11.5, HomeColors.gold, FontWeight.w700) : homeText(11.5, Colors.white70)),
          ),
          child: NavigationBar(
            height: 66.h,
            selectedIndex: _tab.index,
            onDestinationSelected: (i) => _open(HomeTab.values[i]),
            destinations: const [
              NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home_rounded), label: 'Home'),
              NavigationDestination(icon: Icon(Icons.headset_mic_outlined), selectedIcon: Icon(Icons.headset_mic_rounded), label: 'Consult'),
              NavigationDestination(icon: Icon(Icons.grid_view_outlined), selectedIcon: Icon(Icons.grid_view_rounded), label: 'Services'),
              NavigationDestination(icon: Icon(Icons.receipt_long_outlined), selectedIcon: Icon(Icons.receipt_long_rounded), label: 'Orders'),
              NavigationDestination(icon: Icon(Icons.person_outline_rounded), selectedIcon: Icon(Icons.person_rounded), label: 'Profile'),
            ],
          ),
        ),
      ),
    );
  }
}
