import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'theme/app_theme.dart';
import 'screens/admin_login_screen.dart';
import 'screens/home_shell.dart';
import 'models/astro_models.dart';
import 'services/astro_api_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await ScreenUtil.ensureScreenSize();
  await GlobalBirthProfile().loadSavedAyanamsa();
  await GlobalBirthProfile().loadSavedProfile();
  await AstroApiService.initDeviceId();
  SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);
  runApp(const AbcApp());
}

class AbcApp extends StatefulWidget {
  const AbcApp({super.key});

  @override
  State<AbcApp> createState() => _AbcAppState();
}

class _AbcAppState extends State<AbcApp> {
  ThemeMode _themeMode = ThemeMode.light;
  AppColorPalette _palette = AppColorPalette.midnightCosmic;

  void _toggleTheme() {
    setState(() {
      _themeMode = _themeMode == ThemeMode.light ? ThemeMode.dark : ThemeMode.light;
    });
  }

  void _selectPalette(AppColorPalette palette) {
    setState(() {
      _palette = palette;
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = _themeMode == ThemeMode.dark;

    return ScreenUtilInit(
      designSize: const Size(375, 812),
      minTextAdapt: true,
      splitScreenMode: true,
      // The website uses real pixel sizes; phone-based scaling would blow it up.
      enableScaleWH: () => !kIsWeb,
      enableScaleText: () => !kIsWeb,
      builder: (context, child) {
        return MaterialApp(
          title: kIsWeb ? 'ABC Admin' : 'ABC App',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.getTheme(isDark: false, palette: _palette),
          darkTheme: AppTheme.getTheme(isDark: true, palette: _palette),
          themeMode: _themeMode,
          builder: (context, widget) {
            final mediaQuery = MediaQuery.of(context);
            return MediaQuery(
              data: mediaQuery.copyWith(
                textScaler: mediaQuery.textScaler.clamp(
                  minScaleFactor: 0.85,
                  maxScaleFactor: 1.25,
                ),
              ),
              child: widget ?? const SizedBox.shrink(),
            );
          },
          home: child,
        );
      },
      // Website opens the admin panel; mobile opens the user app.
      child: kIsWeb
          ? const AdminLoginScreen()
          : HomeShell(
              isDark: isDark,
              onToggleTheme: _toggleTheme,
              currentPalette: _palette,
              onSelectPalette: _selectPalette,
            ),
    );
  }
}

