import 'package:flutter/material.dart';
import '../models/astro_item.dart';
import '../models/astro_models.dart';
import '../services/astro_api_service.dart';
import 'horoscope_screen.dart';
import 'prashna_screen.dart';
import 'horary_screen.dart';
import 'coming_soon_screen.dart';
import 'muhurat_screen.dart';
import 'daily_horoscope_screen.dart';
import 'tarot_animation_screen.dart';
import 'numerology_dashboard_screen.dart';
import 'kundli_match_making_screen.dart';
import 'varshaphal_screen.dart';
import '../theme/app_theme.dart';

class AstroFeatureDialogs {
  /// Navigates to the dedicated full-screen Page with specialized functionality
  static void openFeature(
    BuildContext context,
    AstroItem item, {
    KundliChartStyle defaultChartStyle = KundliChartStyle.northIndian,
    VoidCallback? onToggleTheme,
    bool isDark = false,
    AppColorPalette currentPalette = AppColorPalette.midnightCosmic,
  }) {
    Widget targetScreen;
    AstroApiService.trackSectionOpened(item.title);

    switch (item.id) {
      case 'horoscope':
        targetScreen = HoroscopeScreen(initialChartStyle: defaultChartStyle, initialTabIndex: 0);
        break;
      case 'varshaphal':
        targetScreen = VarshaphalScreen(
          isDark: isDark,
          currentPalette: currentPalette,
        );
        break;
      case 'match_making':
        targetScreen = const KundliMatchMakingScreen();
        break;
      case 'kp_system':
        targetScreen = HoroscopeScreen(initialChartStyle: defaultChartStyle, initialTabIndex: 2, isSingleTabMode: true, appBarTitle: 'KP System');
        break;
      case 'lal_kitab':
        targetScreen = HoroscopeScreen(initialChartStyle: defaultChartStyle, initialTabIndex: 3, isSingleTabMode: true, appBarTitle: 'Lal Kitab');
        break;
      case 'bnn_nadi':
        targetScreen = HoroscopeScreen(initialChartStyle: defaultChartStyle, initialTabIndex: 4, isSingleTabMode: true, appBarTitle: 'BNN System');
        break;
      case 'jaimini':
        targetScreen = HoroscopeScreen(initialChartStyle: defaultChartStyle, initialTabIndex: 5, isSingleTabMode: true, appBarTitle: 'Jaimini System');
        break;
      case 'muhurat':
        targetScreen = const MuhuratScreen();
        break;
      case 'daily_horoscope':
        targetScreen = const DailyHoroscopeScreen();
        break;
      case 'ai_calling':
      case 'chat_bot':
      case 'face_reading':
      case 'palm_reading':
      case 'notifications':
      case 'subscribe':
        targetScreen = ComingSoonScreen(item: item);
        break;
      case 'daily_quotes':
        // Show as a snackbar or popup for now since it's simple
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Loading daily quotes...')),
        );
        return;
      case 'prashna':
        targetScreen = const PrashnaScreen();
        break;
      case 'horary':
        targetScreen = const HoraryScreen();
        break;
      case 'tarot':
        targetScreen = TarotAnimationScreen(
          currentPalette: currentPalette,
          isDark: isDark,
        );
        break;
      case 'numerology':
        targetScreen = const NumerologyDashboardScreen();
        break;
      default:
        targetScreen = HoroscopeScreen(initialChartStyle: defaultChartStyle);
    }

    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => targetScreen),
    );
  }
}
