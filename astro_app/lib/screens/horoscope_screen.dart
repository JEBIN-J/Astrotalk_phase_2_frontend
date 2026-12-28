import 'dart:async';
import 'package:flutter/material.dart';
import 'dart:ui' as ui;
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../models/astro_models.dart';
import '../services/astro_api_service.dart';
import '../widgets/celestial_animations.dart';
import '../widgets/kundli_chart_painter.dart';
import 'api_settings_screen.dart';
import 'kp_system_view.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

enum StepperInterval {
  oneSecond,
  oneMinute,
  fiveMinutes,
  fifteenMinutes,
  oneHour,
  oneDay,
  oneMonth,
  oneYear,
}

extension StepperIntervalExt on StepperInterval {
  String get displayName {
    switch (this) {
      case StepperInterval.oneSecond:
        return '1s';
      case StepperInterval.oneMinute:
        return '1m';
      case StepperInterval.fiveMinutes:
        return '5m';
      case StepperInterval.fifteenMinutes:
        return '15m';
      case StepperInterval.oneHour:
        return '1h';
      case StepperInterval.oneDay:
        return '1d';
      case StepperInterval.oneMonth:
        return '1M';
      case StepperInterval.oneYear:
        return '1Y';
    }
  }

  Duration get duration {
    switch (this) {
      case StepperInterval.oneSecond:
        return const Duration(seconds: 1);
      case StepperInterval.oneMinute:
        return const Duration(minutes: 1);
      case StepperInterval.fiveMinutes:
        return const Duration(minutes: 5);
      case StepperInterval.fifteenMinutes:
        return const Duration(minutes: 15);
      case StepperInterval.oneHour:
        return const Duration(hours: 1);
      case StepperInterval.oneDay:
        return const Duration(days: 1);
      case StepperInterval.oneMonth:
        return const Duration(days: 30);
      case StepperInterval.oneYear:
        return const Duration(days: 365);
    }
  }
}

class HoroscopeScreen extends StatefulWidget {
  final KundliChartStyle initialChartStyle;
  final int initialTabIndex;
  final bool isSingleTabMode;
  final String? appBarTitle;

  const HoroscopeScreen({
    super.key,
    this.initialChartStyle = KundliChartStyle.southIndian, // Default South Indian Chart
    this.initialTabIndex = 0,
    this.isSingleTabMode = false,
    this.appBarTitle,
  });

  @override
  State<HoroscopeScreen> createState() => _HoroscopeScreenState();
}

class _HoroscopeScreenState extends State<HoroscopeScreen>
    with TickerProviderStateMixin {
  late KundliChartStyle _currentChartStyle;
  late TabController _tabController;
  late TabController _bottomSubTabController;

  String _personName = 'User';
  late String _dob;
  late String _tob;
  String _pob = 'New Delhi, Delhi, India';

  late DateTime _currentDateTime;
  double _latitude = 28.6139;
  double _longitude = 77.2090;
  double _timezone = 5.5;
  
  bool _isProfileSet = false;

  String _activeChartKey = 'D-1';
  StepperInterval _stepperInterval = StepperInterval.oneMinute;
  bool _showUpagrahasOnChart = true;
  bool _showDegreesOnChart = true;
  bool _isCardViewMode = false;
  bool _isKpTableViewMode = true;
  bool _isLalKitabTableViewMode = true;
  bool _isBnnEventTableViewMode = true;
  int _lalKitabSubTabIndex = 0; // 0: Teva (Natal), 1: Varshphal (Yearly), 2: 35-Year Dasha
  int? _selectedVarshphalYear;
  int _selectedDashaCycleIndex = 0;
  bool _isVarshphalTableViewMode = true;

  // Jaimini 5-Level Chara Dasha state variables
  Map<String, dynamic>? _jaiminiSelectedMahadasha;
  Map<String, dynamic>? _jaiminiSelectedAntardasha;
  Map<String, dynamic>? _jaiminiSelectedPratyantardasha;
  Map<String, dynamic>? _jaiminiSelectedSukshmaDasha;
  bool _isLoadingJaiminiSubDasha = false;
  int _jaiminiSubTabIndex = 0;

  int _bnnTargetYear = DateTime.now().year;
  bool _isScrubbingBnn = false;
  int _bnnSubTabIndex = 0;
  int _bnnProgressionLevel = 0; // 0: Major, 1: Minor, 2: Micro
  Map<String, dynamic>? _bnnSelectedPeriod;
  String _bnnSelectedPlanet = 'Jupiter';
  int? _bnnExpandedMajorStep;
  int? _bnnExpandedMinorStep;

  bool _isLoadingKundli = false;
  Map<String, dynamic>? _kundliData;
  Map<String, dynamic>? _lalKitabData;
  Map<String, dynamic>? _bnnData;
  Map<String, dynamic>? _jaiminiData;
  Map<String, dynamic>? _kotaChakraData;
  String _transitDate = DateFormat('yyyy-MM-dd').format(DateTime.now());
  String _transitTime = DateFormat('HH:mm').format(DateTime.now());

  String _selectedDashaType = 'Vimshottari Dasha';
  String _daysInYearType = 'Mean Sidereal Year (365.256364 days)';
  String _customDaysInYear = '';
  Map<String, dynamic>? _selectedMahadasha;
  Map<String, dynamic>? _selectedAntardasha;
  String _selectedBhavaSystem = 'Porphyry (Sripathi)';
  String _selectedVimsopakaRelation = 'As per respective Varga Chart';
  String _selectedAshtakavargaChartType = 'D-1';
  String _selectedAshtakavargaType = 'Sarva-Ashtakavarga';
  int _strengthSubTabIndex = 0;
  Timer? _stepperDebounce;
  
  bool _isLoadingDasha = false;
  List<dynamic>? _dynamicDashaTimeline;
  Map<String, dynamic>? _dynamicRunningDasha;
  bool _isDashaCardView = false; // false = table (default), true = cards
  bool _isJaiminiCardView = false; // false = table (default), true = cards
  bool _dashaInitialFetchDone = false; // tracks if first-load fetch has run
  String _bhavaReferenceChart = 'D-1'; // 'Bhava', 'D-1', 'D-9', etc.


  String _selectedAyanamsa = 'LAHIRI';
  double? _customAyanamsa;

  // Ayanamsa degree values fetched live from the backend (not hardcoded)
  Map<String, double> _ayanamsaDegrees = {};

  static const Map<String, String> _divisionalChartsInfo = {
    'D-1': 'Rashi (Natal Physical Plane)',
    'D-2': 'Hora (Wealth & Liquid Assets)',
    'D-3': 'Drekkana (Siblings & Courage)',
    'D-4': 'Chaturthamsha (Property & Fortune)',
    'D-5': 'Panchamsha (Spiritual Merit)',
    'D-6': 'Shashtamsha (Physical Health)',
    'D-7': 'Saptamsha (Children & Progeny)',
    'D-8': 'Ashtamsha (Longevity & Sudden Events)',
    'D-9': 'Navamsha (Dharma, Soul & Marriage)',
    'D-10': 'Dasamsha (Career & Profession)',
    'D-11': 'Ekadashamsha (Gains & Finances)',
    'D-12': 'Dwadasamsha (Parents & Lineage)',
    'D-16': 'Shodashamsha (Vehicles & Pleasures)',
    'D-20': 'Vimsamsha (Spiritual Progress)',
    'D-24': 'Chaturvimshamsha (Higher Knowledge)',
    'D-27': 'Saptavimsamsha (Strengths)',
    'D-30': 'Trimshamsha (Misfortunes & Arishta)',
    'D-40': 'Khavedamsha (Ancestral Legacy)',
    'D-45': 'Akshavedamsha (General Character)',
    'D-60': 'Shashtiamsha (Past Karmic Destiny)',
    'Bhava': 'Bhava Chalit (Cuspal Houses)',
  };

  late List<int> _activeTabIndices;

  String _getAyanamsaDisplayName(String key) {
    switch (key) {
      case 'LAHIRI': return 'Lahiri (Chitrapaksha)';
      case 'BV_RAMAN': return 'B.V. Raman';
      case 'KP_OLD': return 'Krishnamurti (KP Old)';
      case 'SRI_YUKTESWAR': return 'Sri Yukteswar';
      case 'DE_LUCE': return 'De Luce';
      case 'USHA_SHASHI': return 'Usha-Shashi (Revati)';
      case 'DJWHAL_KHOOL': return 'Djwhal Khool';
      case 'JN_BHASIN': return 'J.N. Bhasin';
      case 'FAGAN_BRADLEY': return 'Fagan-Bradley';
      case 'TROPICAL': return 'Tropical (Sayana)';
      case 'CUSTOM': return 'Custom';
      case 'KP_NEW': return 'Krishnamurti (KP New)';
      case 'KP_STRAIGHT_LINE': return 'KP Straight Line';
      case 'KHULLAR': return 'Khullar';
      case 'CHANDRA_HARI': return 'Chandra Hari';
      default: return key;
    }
  }

  String _formatAyanamsaDMS(double decimalDegrees) {
    if (decimalDegrees == 0.0) return '';
    int d = decimalDegrees.floor();
    double minDouble = (decimalDegrees - d) * 60;
    int m = minDouble.floor();
    double s = (minDouble - m) * 60;
    return '$d°$m\'${s.toStringAsFixed(2)}"';
  }

  @override
  void initState() {
    super.initState();
    _currentChartStyle = widget.initialChartStyle;
    
    if (widget.isSingleTabMode) {
      _activeTabIndices = [widget.initialTabIndex];
      _tabController = TabController(length: 1, vsync: this, initialIndex: 0);
    } else {
      _activeTabIndices = [0, 1, 6, 7, 8];
      int mappedIndex = _activeTabIndices.indexOf(widget.initialTabIndex);
      if (mappedIndex == -1) mappedIndex = 0;
      _tabController = TabController(length: _activeTabIndices.length, vsync: this, initialIndex: mappedIndex);
    }
    
    _bottomSubTabController = TabController(length: 4, vsync: this);
    
    final now = DateTime.now();
    _currentDateTime = now;
    _dob = DateFormat('dd MMM yyyy').format(now);
    _tob = DateFormat('hh:mm a').format(now);

    // Initialize from GlobalBirthProfile
    final profile = GlobalBirthProfile();
    final isKpSystem = widget.appBarTitle == 'KP System' || (widget.isSingleTabMode && widget.initialTabIndex == 2);
    _selectedAyanamsa = isKpSystem ? 'KP_NEW' : profile.selectedAyanamsa;
    _customAyanamsa = profile.customAyanamsa;
    final isStaleHajipur = profile.pob.toLowerCase().contains('hajipur');

    if (profile.isProfileSet && !isStaleHajipur) {
      // User has already entered and saved their birth profile - use it!
      _personName = profile.personName;
      _dob = profile.dob;
      _tob = profile.tob;
      _pob = profile.pob;
      _latitude = profile.latitude;
      _longitude = profile.longitude;
      _timezone = profile.timezone;
      _currentDateTime = profile.currentDateTime;
      _isProfileSet = true;
    } else {
      // New user opening for the first time - default to current date & time and prompt for input
      final liveNow = DateTime.now();
      _currentDateTime = liveNow;
      _dob = DateFormat('dd MMM yyyy').format(liveNow);
      _tob = DateFormat('hh:mm a').format(liveNow);
      _personName = (profile.personName.isNotEmpty && !isStaleHajipur) ? profile.personName : 'User';
      _pob = (profile.pob.isNotEmpty && !isStaleHajipur) ? profile.pob : 'New Delhi, Delhi, India';
      _latitude = (!isStaleHajipur && profile.latitude != 0.0) ? profile.latitude : 28.6139;
      _longitude = (!isStaleHajipur && profile.longitude != 0.0) ? profile.longitude : 77.2090;
      _timezone = profile.timezone != 0.0 ? profile.timezone : 5.5;
      _isProfileSet = false;

      if (isKpSystem) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && !_isProfileSet) {
            _showEditProfileDialog();
          }
        });
      }
    }
    _fetchKundliData();
    // Auto-fetch fresh Dasha when the Dasha tab (index 1) becomes active
    _tabController.addListener(() {
      if (_tabController.index >= 0 && _tabController.index < _activeTabIndices.length) {
        if (_activeTabIndices[_tabController.index] == 1 && !_dashaInitialFetchDone && !_isLoadingDasha) {
          _fetchDynamicDasha(_selectedDashaType);
        }
        if (_activeTabIndices[_tabController.index] == 2 && !_isProfileSet) {
          _showEditProfileDialog();
        }
      }
    });
    // If app opens directly on Dasha tab, fetch immediately after frame
    if (_activeTabIndices[_tabController.index] == 1) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_dashaInitialFetchDone && !_isLoadingDasha) {
          _fetchDynamicDasha(_selectedDashaType);
        }
      });
    }
  }

  @override
  void dispose() {
    _stepperDebounce?.cancel();
    _tabController.dispose();
    _bottomSubTabController.dispose();
    super.dispose();
  }

  String _getNakshatraLordFromNakshatra(String nakshatra) {
    final nak = nakshatra.toLowerCase();
    if (nak.contains('ashwini') || nak.contains('magha') || nak.contains('mula')) return 'Ketu';
    if (nak.contains('bharani') || nak.contains('purva phalguni') || nak.contains('purva ashadha')) return 'Venus';
    if (nak.contains('krittika') || nak.contains('uttara phalguni') || nak.contains('uttara ashadha')) return 'Sun';
    if (nak.contains('rohini') || nak.contains('hasta') || nak.contains('shravana')) return 'Moon';
    if (nak.contains('mrigashira') || nak.contains('chitra') || nak.contains('dhanishta')) return 'Mars';
    if (nak.contains('ardra') || nak.contains('swati') || nak.contains('shatabhisha')) return 'Rahu';
    if (nak.contains('punarvasu') || nak.contains('vishakha') || nak.contains('purva bhadrapada')) return 'Jupiter';
    if (nak.contains('pushya') || nak.contains('anuradha') || nak.contains('uttara bhadrapada')) return 'Saturn';
    if (nak.contains('ashlesha') || nak.contains('jyeshtha') || nak.contains('revati')) return 'Mercury';
    return '-';
  }


  String get _dobFormattedForApi =>
      DateFormat('yyyy-MM-dd').format(_currentDateTime);
  String get _tobFormattedForApi =>
      DateFormat('HH:mm:ss').format(_currentDateTime);

  String get _headerDisplayDateTime =>
      DateFormat('dd-MMM-yyyy hh:mm:ss a').format(_currentDateTime);

  String get _formattedLatLong {
    final latDeg = _latitude.abs().floor();
    final latMin = ((_latitude.abs() - latDeg) * 60).round();
    final latDir = _latitude >= 0 ? 'N' : 'S';

    final lonDeg = _longitude.abs().floor();
    final lonMin = ((_longitude.abs() - lonDeg) * 60).round();
    final lonDir = _longitude >= 0 ? 'E' : 'W';

    final latStr = '${latDeg.toString().padLeft(2, '0')}° $latMin\' $latDir';
    final lonStr = '${lonDeg.toString().padLeft(2, '0')}° $lonMin\' $lonDir';

    return '$lonStr, $latStr';
  }

  String get _formattedTzPlace {
    final tzSign = _timezone >= 0 ? '+' : '-';
    final tzHours = _timezone.abs().floor().toString().padLeft(2, '0');
    final tzMins = ((_timezone.abs() % 1) * 60).round().toString().padLeft(2, '0');
    return 'GMT$tzSign$tzHours:$tzMins';
  }

  Future<void> _fetchKundliData() async {
    setState(() {
      if (_kundliData == null) _isLoadingKundli = true;
      _isScrubbingBnn = true;
    });
    // Fetch live ayanamsa degree values from backend based on the current birth date/time
    final degrees = await AstroApiService.getAyanamsaDegrees(
      dateOfBirth: _dobFormattedForApi,
      timeOfBirth: _tobFormattedForApi,
      latitude: _latitude,
      longitude: _longitude,
      timezone: _timezone,
    );
    if (mounted && degrees.isNotEmpty) {
      setState(() => _ayanamsaDegrees = degrees);
    }
    try {
      final futures = await Future.wait([
        AstroApiService.getKundli(
          name: _personName,
          dateOfBirth: _dobFormattedForApi,
          timeOfBirth: _tobFormattedForApi,
          placeOfBirth: _pob,
          latitude: _latitude,
          longitude: _longitude,
          timezone: _timezone,
          ayanamsa: _selectedAyanamsa,
          customAyanamsa: _customAyanamsa,
          daysInYear: _currentDaysInYear,
          bhavaSystem: _selectedBhavaSystem,
        ).catchError((e) => <String, dynamic>{}),
        AstroApiService.getLalKitab(
          name: _personName,
          dateOfBirth: _dobFormattedForApi,
          timeOfBirth: _tobFormattedForApi,
          placeOfBirth: _pob,
          latitude: _latitude,
          longitude: _longitude,
          timezone: _timezone,
          ayanamsa: _selectedAyanamsa,
          customAyanamsa: _customAyanamsa,
        ).catchError((e) => <String, dynamic>{}),
        AstroApiService.getBnn(
          name: _personName,
          dateOfBirth: _dobFormattedForApi,
          timeOfBirth: _tobFormattedForApi,
          placeOfBirth: _pob,
          latitude: _latitude,
          longitude: _longitude,
          timezone: _timezone,
          ayanamsa: _selectedAyanamsa,
          customAyanamsa: _customAyanamsa,
          targetDateStr: '$_bnnTargetYear-01-01',
        ).catchError((e) => <String, dynamic>{}),
        AstroApiService.getJaimini(
          name: _personName,
          dateOfBirth: _dobFormattedForApi,
          timeOfBirth: _tobFormattedForApi,
          placeOfBirth: _pob,
          latitude: _latitude,
          longitude: _longitude,
          timezone: _timezone,
          ayanamsa: _selectedAyanamsa,
          customAyanamsa: _customAyanamsa,
        ).catchError((e) => <String, dynamic>{}),
        AstroApiService.getKotaChakra(
          name: _personName,
          dateOfBirth: _dobFormattedForApi,
          timeOfBirth: _tobFormattedForApi,
          placeOfBirth: _pob,
          latitude: _latitude,
          longitude: _longitude,
          timezone: _timezone,
          ayanamsa: _selectedAyanamsa,
          customAyanamsa: _customAyanamsa,
          transitDate: _transitDate,
          transitTime: _transitTime,
        ).catchError((e) => <String, dynamic>{}),
      ]);
      
      if (mounted) {
        setState(() {
          if (futures[0].isNotEmpty) _kundliData = futures[0];
          if (futures[1].isNotEmpty) _lalKitabData = futures[1];
          if (futures[2].isNotEmpty) _bnnData = futures[2];
          if (futures[3].isNotEmpty) _jaiminiData = futures[3];
          if (futures[4].isNotEmpty) _kotaChakraData = futures[4];
          _isLoadingKundli = false;
          _isScrubbingBnn = false;
          // Reset dasha so it re-fetches fresh data for the new birth details
          _dynamicDashaTimeline = null;
          _dynamicRunningDasha = null;
          _dashaInitialFetchDone = false;
        });

        // Show error if all API responses came back empty (timeout or backend offline)
        if (futures[0].isEmpty && futures[1].isEmpty && futures[2].isEmpty) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('⚠️ Backend not responding. Check ngrok URL or increase timeout.'),
              backgroundColor: Colors.red,
              duration: Duration(seconds: 5),
            ),
          );
        }

        // If Dasha tab is currently visible, re-fetch immediately
        if (_tabController.index >= 0 && _tabController.index < _activeTabIndices.length && _activeTabIndices[_tabController.index] == 1) {
          _fetchDynamicDasha(_selectedDashaType);
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoadingKundli = false;
          _isScrubbingBnn = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('❌ API Error: ${e.toString()}'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 5),
          ),
        );
      }
    }
  }


  void _stepTime(bool forward) {
    setState(() {
      if (forward) {
        _currentDateTime = _currentDateTime.add(_stepperInterval.duration);
      } else {
        _currentDateTime = _currentDateTime.subtract(_stepperInterval.duration);
      }
      _dob = DateFormat('dd MMM yyyy').format(_currentDateTime);
      _tob = DateFormat('hh:mm a').format(_currentDateTime);
    });
    _stepperDebounce?.cancel();
    _stepperDebounce = Timer(const Duration(milliseconds: 300), () {
      if (mounted) _fetchKundliData();
    });
  }

  void _showSettingsModal() {
    bool isKpSystemFocused = false;
    if (widget.isSingleTabMode) {
      isKpSystemFocused = widget.appBarTitle == 'KP System';
    } else {
      if (_activeTabIndices.isNotEmpty && _tabController.index >= 0 && _tabController.index < _activeTabIndices.length) {
        isKpSystemFocused = _activeTabIndices[_tabController.index] == 2;
      }
    }

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) {
        final isDark = Theme.of(ctx).brightness == Brightness.dark;
        return StatefulBuilder(
          builder: (context, setModalState) {
        
    return Container(
              padding: EdgeInsets.fromLTRB(24.w, 20.h, 24.w, 36.h),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.vertical(top: Radius.circular(36.r)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.15),
                    blurRadius: 40,
                    offset: const Offset(0, -10),
                  ),
                ],
              ),
              child: SafeArea(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 50.w,
                        height: 6.h,
                        decoration: BoxDecoration(
                          color: isDark ? Colors.white24 : const Color(0xFFCBD5E1),
                          borderRadius: BorderRadius.circular(10.r),
                        ),
                      ),
                    ),
                    SizedBox(height: 24.h),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: EdgeInsets.all(10.w),
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  colors: [Color(0xFF818CF8), Color(0xFF4F46E5)],
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                ),
                                borderRadius: BorderRadius.circular(12.r),
                                boxShadow: [
                                  BoxShadow(
                                    color: const Color(0xFF4F46E5).withValues(alpha: 0.3),
                                    blurRadius: 8,
                                    offset: const Offset(0, 3),
                                  ),
                                ],
                              ),
                              child: Icon(Icons.tune_rounded, color: Colors.white, size: 20.sp),
                            ),
                            SizedBox(width: 14.w),
                            Text(
                              'Display Settings',
                              style: GoogleFonts.outfit(
                                fontSize: 20.sp,
                                fontWeight: FontWeight.bold,
                                color: isDark ? Colors.white : const Color(0xFF1E293B),
                                letterSpacing: 0.2,
                              ),
                            ),
                          ],
                        ),
                        InkWell(
                          onTap: () => Navigator.pop(ctx),
                          borderRadius: BorderRadius.circular(20.r),
                          child: Container(
                            padding: EdgeInsets.all(8.w),
                            decoration: BoxDecoration(
                              color: isDark ? const Color(0xFF1E293B) : Colors.white,
                              shape: BoxShape.circle,
                              boxShadow: isDark ? [] : [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.05),
                                  blurRadius: 10,
                                  offset: const Offset(0, 2),
                                )
                              ],
                            ),
                            child: Icon(Icons.close_rounded, size: 18.sp, color: isDark ? Colors.white70 : const Color(0xFF64748B)),
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 32.h),
                    Text(
                      'Time Stepping Interval',
                      style: GoogleFonts.outfit(
                        fontWeight: FontWeight.w700,
                        fontSize: 14.sp,
                        color: isDark ? Colors.white70 : const Color(0xFF64748B),
                        letterSpacing: 0.5,
                      ),
                    ),
                    SizedBox(height: 14.h),
                    Wrap(
                      spacing: 12.w,
                      runSpacing: 12.h,
                      children: StepperInterval.values.map((interval) {
                        final isSel = interval == _stepperInterval;
                        return InkWell(
                          onTap: () {
                            setModalState(() => _stepperInterval = interval);
                            setState(() => _stepperInterval = interval);
                          },
                          borderRadius: BorderRadius.circular(14.r),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 250),
                            curve: Curves.easeInOut,
                            padding: EdgeInsets.symmetric(horizontal: 18.w, vertical: 12.h),
                            decoration: BoxDecoration(
                              gradient: isSel 
                                ? const LinearGradient(
                                    colors: [Color(0xFF818CF8), Color(0xFF4F46E5)],
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                  )
                                : null,
                              color: isSel ? null : (isDark ? const Color(0xFF1E293B) : Colors.white),
                              borderRadius: BorderRadius.circular(14.r),
                              border: Border.all(
                                color: isSel ? Colors.transparent : (isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
                                width: 1.5,
                              ),
                              boxShadow: isSel ? [
                                BoxShadow(
                                  color: const Color(0xFF4F46E5).withValues(alpha: 0.4),
                                  blurRadius: 12,
                                  offset: const Offset(0, 4),
                                )
                              ] : (isDark ? [] : [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.02),
                                  blurRadius: 4,
                                  offset: const Offset(0, 2),
                                )
                              ]),
                            ),
                            child: Text(
                              interval.displayName,
                              style: GoogleFonts.outfit(
                                color: isSel ? Colors.white : (isDark ? Colors.white70 : const Color(0xFF475569)),
                                fontWeight: isSel ? FontWeight.bold : FontWeight.w600,
                                fontSize: 14.sp,
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                    SizedBox(height: 32.h),
                    Text(
                      'Chart System Model',
                      style: GoogleFonts.outfit(
                        fontWeight: FontWeight.w700,
                        fontSize: 14.sp,
                        color: isDark ? Colors.white70 : const Color(0xFF64748B),
                        letterSpacing: 0.5,
                      ),
                    ),
                    SizedBox(height: 14.h),
                    Container(
                      padding: EdgeInsets.all(6.w),
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xFF1E293B) : Colors.white,
                        borderRadius: BorderRadius.circular(18.r),
                        border: Border.all(color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0), width: 1.5),
                        boxShadow: isDark ? [] : [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.03),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          )
                        ],
                      ),
                      child: Row(
                        children: KundliChartStyle.values.map((style) {
                          final isSel = style == _currentChartStyle;
                          String label = style == KundliChartStyle.southIndian
                              ? 'South'
                              : style == KundliChartStyle.northIndian
                                  ? 'North'
                                  : 'East';
                          
                          IconData? icon;
                          if (style == KundliChartStyle.southIndian) icon = Icons.crop_square_rounded;
                          if (style == KundliChartStyle.northIndian) icon = Icons.change_history_rounded;
                          if (style == KundliChartStyle.eastIndian) icon = Icons.wb_sunny_rounded;

                          return Expanded(
                            child: GestureDetector(
                              onTap: () {
                                setModalState(() => _currentChartStyle = style);
                                setState(() => _currentChartStyle = style);
                              },
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 250),
                                curve: Curves.easeInOut,
                                padding: EdgeInsets.symmetric(vertical: 12.h),
                                decoration: BoxDecoration(
                                  color: isSel ? (isDark ? const Color(0xFF334155) : const Color(0xFFEEF2FF)) : Colors.transparent,
                                  borderRadius: BorderRadius.circular(14.r),
                                ),
                                alignment: Alignment.center,
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    if (icon != null) ...[
                                      Icon(
                                        icon, 
                                        size: 16.sp, 
                                        color: isSel ? const Color(0xFF4F46E5) : (isDark ? Colors.white54 : const Color(0xFF94A3B8))
                                      ),
                                      SizedBox(width: 6.w),
                                    ],
                                    Text(
                                      label,
                                      style: GoogleFonts.outfit(
                                        fontSize: 14.sp, 
                                        fontWeight: isSel ? FontWeight.bold : FontWeight.w600,
                                        color: isSel ? const Color(0xFF4F46E5) : (isDark ? Colors.white60 : const Color(0xFF64748B)),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                      SizedBox(height: 32.h),
                      Text(
                        'Ayanamsa',
                        style: GoogleFonts.outfit(
                        fontWeight: FontWeight.w700,
                        fontSize: 14.sp,
                        color: isDark ? Colors.white70 : const Color(0xFF64748B),
                        letterSpacing: 0.5,
                      ),
                    ),
                    SizedBox(height: 14.h),
                    Container(
                      padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 4.h),
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xFF1E293B) : Colors.white,
                        borderRadius: BorderRadius.circular(16.r),
                        border: Border.all(color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0), width: 1.5),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          value: const [
                            'LAHIRI', 'BV_RAMAN', 'KP_OLD', 'SRI_YUKTESWAR', 'DE_LUCE', 
                            'USHA_SHASHI', 'DJWHAL_KHOOL', 'JN_BHASIN', 'FAGAN_BRADLEY', 
                            'TROPICAL', 'CUSTOM', 'KP_NEW', 'KP_STRAIGHT_LINE', 'KHULLAR', 'CHANDRA_HARI'
                          ].contains(_selectedAyanamsa) ? _selectedAyanamsa : 'LAHIRI',
                          isExpanded: true,
                          dropdownColor: isDark ? const Color(0xFF1E293B) : Colors.white,
                          icon: Icon(Icons.arrow_drop_down_rounded, color: isDark ? Colors.white54 : const Color(0xFF64748B)),
                          items: const [
                            'LAHIRI', 'BV_RAMAN', 'KP_OLD', 'SRI_YUKTESWAR', 'DE_LUCE', 
                            'USHA_SHASHI', 'DJWHAL_KHOOL', 'JN_BHASIN', 'FAGAN_BRADLEY', 
                            'TROPICAL', 'CUSTOM', 'KP_NEW', 'KP_STRAIGHT_LINE', 'KHULLAR', 'CHANDRA_HARI'
                          ].map((String val) {
                            final String label = _getAyanamsaDisplayName(val);
                            final double? deg = _ayanamsaDegrees[val];
                            final String degStr = (val == 'CUSTOM')
                                ? ''
                                : (deg != null && deg != 0.0 ? '  ${_formatAyanamsaDMS(deg)}' : '');

                            return DropdownMenuItem(
                              value: val,
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Text(
                                      label,
                                      style: GoogleFonts.outfit(
                                        fontSize: 14.sp,
                                        fontWeight: FontWeight.w500,
                                        color: isDark ? Colors.white : const Color(0xFF1E293B),
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  if (degStr.isNotEmpty)
                                    Text(
                                      degStr,
                                      style: GoogleFonts.outfit(
                                        fontSize: 12.sp,
                                        fontWeight: FontWeight.w600,
                                        color: isDark ? const Color(0xFF818CF8) : const Color(0xFF4338CA),
                                      ),
                                    ),
                                ],
                              ),
                            );
                          }).toList(),
                          onChanged: (val) {
                            if (val != null) {
                              setModalState(() => _selectedAyanamsa = val);
                              setState(() {
                                _selectedAyanamsa = val;
                                _bnnSelectedPeriod = null;
                                _bnnExpandedMajorStep = null;
                                _bnnExpandedMinorStep = null;
                                _isScrubbingBnn = true;
                              });
                              GlobalBirthProfile().updateAyanamsa(val, _customAyanamsa);
                              if (val != 'CUSTOM') {
                                if (widget.isSingleTabMode && widget.initialTabIndex == 4) {
                                  _fetchBnnDataOnly();
                                }
                                _fetchKundliData();
                              }
                            }
                          },
                        ),
                      ),
                    ),
                    if (_selectedAyanamsa == 'CUSTOM') ...[
                      SizedBox(height: 14.h),
                      TextField(
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        style: GoogleFonts.outfit(color: isDark ? Colors.white : Colors.black),
                        decoration: InputDecoration(
                          labelText: 'Custom Ayanamsa Degrees (e.g. 24.123)',
                          labelStyle: GoogleFonts.outfit(color: isDark ? Colors.white54 : Colors.black54),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12.r)),
                        ),
                        onChanged: (val) {
                          final parsed = double.tryParse(val);
                          if (parsed != null) {
                            setState(() => _customAyanamsa = parsed);
                            GlobalBirthProfile().updateAyanamsa(_selectedAyanamsa, parsed);
                          }
                        },
                        onSubmitted: (_) {
                          setState(() {
                            _bnnSelectedPeriod = null;
                            _bnnExpandedMajorStep = null;
                            _bnnExpandedMinorStep = null;
                            _isScrubbingBnn = true;
                          });
                          if (widget.isSingleTabMode && widget.initialTabIndex == 4) {
                            _fetchBnnDataOnly();
                          }
                          _fetchKundliData();
                        },
                      ),
                    ],
                    if (!isKpSystemFocused) ...[
                      SizedBox(height: 32.h),
                      Container(
                      padding: EdgeInsets.symmetric(vertical: 8.h),
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xFF1E293B) : Colors.white,
                        borderRadius: BorderRadius.circular(20.r),
                        border: Border.all(color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0), width: 1.5),
                        boxShadow: isDark ? [] : [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.03),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          )
                        ],
                      ),
                      child: Column(
                        children: [
                          _buildPremiumToggle(
                            title: 'Show Upagrahas (Md, Gk)',
                            icon: Icons.stars_rounded,
                            iconBg: const Color(0xFFFEF3C7),
                            iconColor: const Color(0xFFD97706),
                            value: _showUpagrahasOnChart,
                            isDark: isDark,
                            onChanged: (val) {
                              setModalState(() => _showUpagrahasOnChart = val);
                              setState(() => _showUpagrahasOnChart = val);
                            },
                          ),
                          Padding(
                            padding: EdgeInsets.symmetric(horizontal: 20.w),
                            child: Divider(height: 1, color: isDark ? const Color(0xFF334155) : const Color(0xFFF1F5F9)),
                          ),
                          _buildPremiumToggle(
                            title: 'Show Planetary Degrees',
                            icon: Icons.straighten_rounded,
                            iconBg: const Color(0xFFE0E7FF),
                            iconColor: const Color(0xFF4F46E5),
                            value: _showDegreesOnChart,
                            isDark: isDark,
                            onChanged: (val) {
                              setModalState(() => _showDegreesOnChart = val);
                              setState(() => _showDegreesOnChart = val);
                            },
                          ),
                        ],
                      ),
                    ),
                    ],
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildPremiumToggle({
    required String title,
    required IconData icon,
    required Color iconBg,
    required Color iconColor,
    required bool value,
    required bool isDark,
    required ValueChanged<bool> onChanged,
  }) {
    return InkWell(
      onTap: () => onChanged(!value),
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
        child: Row(
          children: [
            Container(
              padding: EdgeInsets.all(10.w),
              decoration: BoxDecoration(
                color: iconBg,
                borderRadius: BorderRadius.circular(12.r),
              ),
              child: Icon(icon, color: iconColor, size: 20.sp),
            ),
            SizedBox(width: 14.w),
            Expanded(
              child: Text(
                title,
                style: GoogleFonts.outfit(
                  fontSize: 15.sp,
                  fontWeight: FontWeight.w600,
                  color: isDark ? Colors.white : const Color(0xFF1E293B),
                ),
              ),
            ),
            Switch.adaptive(
              value: value,
              activeColor: Colors.white,
              activeTrackColor: const Color(0xFF4F46E5),
              inactiveThumbColor: isDark ? Colors.white70 : Colors.white,
              inactiveTrackColor: isDark ? const Color(0xFF475569) : const Color(0xFFCBD5E1),
              onChanged: onChanged,
            ),
          ],
        ),
      ),
    );
  }

  void _showOthersDivisionalPicker() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) {
        final isDark = Theme.of(ctx).brightness == Brightness.dark;
        return Container(
          height: MediaQuery.of(ctx).size.height * 0.65,
          padding: EdgeInsets.all(20.w),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1E293B) : Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 44.w,
                  height: 5.h,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade400,
                    borderRadius: BorderRadius.circular(3.r),
                  ),
                ),
              ),
              SizedBox(height: 16.h),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Icon(Icons.auto_awesome_rounded, color: Color(0xFF4338CA), size: 22),
                      SizedBox(width: 8.w),
                      Text(
                        'Divisional Charts (Vargas)',
                        style: GoogleFonts.outfit(fontSize: 17.sp, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                  IconButton(
                    icon: Icon(Icons.close_rounded),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
              Divider(height: 16.h),
              Expanded(
                child: ListView(
                  physics: const BouncingScrollPhysics(),
                  children: _divisionalChartsInfo.entries.map((entry) {
                    final key = entry.key;
                    final desc = entry.value;
                    final isSel = key == _activeChartKey;

                    return Container(
                      margin: EdgeInsets.only(bottom: 6.h),
                      decoration: BoxDecoration(
                        color: isSel
                            ? (isDark ? const Color(0xFF4338CA).withValues(alpha: 0.25) : const Color(0xFFEEF2FF))
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(12.r),
                        border: Border.all(
                          color: isSel ? const Color(0xFF4338CA) : Colors.transparent,
                        ),
                      ),
                      child: ListTile(
                        dense: true,
                        leading: Container(
                          padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 5.h),
                          decoration: BoxDecoration(
                            color: isSel ? const Color(0xFF4338CA) : (isDark ? const Color(0xFF334155) : const Color(0xFFF1F5F9)),
                            borderRadius: BorderRadius.circular(8.r),
                          ),
                          child: Text(
                            key,
                            style: GoogleFonts.outfit(
                              fontWeight: FontWeight.bold,
                              fontSize: 12.sp,
                              color: isSel ? Colors.white : (isDark ? Colors.white70 : Colors.black87),
                            ),
                          ),
                        ),
                        title: Text(
                          desc,
                          style: GoogleFonts.outfit(
                            fontSize: 13.sp,
                            fontWeight: isSel ? FontWeight.bold : FontWeight.w500,
                            color: isSel ? const Color(0xFF4338CA) : (isDark ? Colors.white : Colors.black87),
                          ),
                        ),
                        trailing: isSel ? Icon(Icons.check_circle_rounded, color: Color(0xFF4338CA), size: 20) : null,
                        onTap: () {
                          setState(() {
                            _activeChartKey = key;
                          });
                          Navigator.pop(ctx);
                        },
                      ),
                    );
                  }).toList(),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _showEditProfileDialog() {
    final now = DateTime.now();
    final bool isStaleHajipur = _pob.toLowerCase().contains('hajipur');
    final activeDob = (!_isProfileSet || isStaleHajipur) ? DateFormat('dd MMM yyyy').format(now) : _dob;
    final activeTob = (!_isProfileSet || isStaleHajipur) ? DateFormat('hh:mm a').format(now) : _tob;
    final activeDt = (!_isProfileSet || isStaleHajipur) ? now : _currentDateTime;
    final activePob = isStaleHajipur ? '' : _pob;
    final activeLat = isStaleHajipur ? 0.0 : _latitude;
    final activeLon = isStaleHajipur ? 0.0 : _longitude;

    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => _EditBirthDetailsDialog(
        initialName: _personName,
        initialDateTime: activeDt,
        initialDob: activeDob,
        initialTob: activeTob,
        initialPob: activePob,
        initialLat: activeLat,
        initialLon: activeLon,
        initialTz: _timezone,
        isKpMode: false,
        isProfileAlreadySet: _isProfileSet && !isStaleHajipur,
        onSave: (name, birthDateTime, pob, lat, lon, tz) {
          setState(() {
            _personName = name;
            _currentDateTime = birthDateTime;
            _dob = DateFormat('dd MMM yyyy').format(birthDateTime);
            _tob = DateFormat('hh:mm a').format(birthDateTime);
            _pob = pob;
            _latitude = lat;
            _longitude = lon;
            _timezone = tz;
            _isProfileSet = true;
          });
          
          // Save to GlobalBirthProfile
          GlobalBirthProfile().updateProfile(
            name: name,
            dateOfBirth: _dob,
            timeOfBirth: _tob,
            placeOfBirth: pob,
            lat: lat,
            lon: lon,
            tz: tz,
            dateTime: birthDateTime,
          );

          _fetchKundliData();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Calculated high-precision Kundli for $name ($pob)', style: GoogleFonts.outfit()),
              backgroundColor: const Color(0xFF059669),
              behavior: SnackBarBehavior.floating,
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF0A0F1D) : const Color(0xFFF4F6F9),
      appBar: AppBar(
        elevation: 0,
        backgroundColor: isDark ? const Color(0xFF0F172A) : Colors.white,
        foregroundColor: isDark ? Colors.white : const Color(0xFF0F172A),
        centerTitle: false,
        title: Text(
          widget.appBarTitle ?? 'Horoscope',
          style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 20.sp),
        ),
        actions: [
          IconButton(
            icon: Icon(Icons.edit_note_rounded, size: 24),
            tooltip: 'Edit Birth Profile',
            onPressed: _showEditProfileDialog,
          ),

          IconButton(
            icon: Icon(Icons.settings_outlined, size: 21),
            tooltip: 'Display Settings & Stepper',
            onPressed: _showSettingsModal,
          ),
        ],
        bottom: widget.isSingleTabMode ? null : PreferredSize(
          preferredSize: const Size.fromHeight(58),
          child: Container(
            height: 46.h,
            margin: EdgeInsets.symmetric(horizontal: 14.w, vertical: 6.h),
            padding: EdgeInsets.all(4.w),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF1E293B) : const Color(0xFFE2E8F0),
              borderRadius: BorderRadius.circular(12.r),
            ),
            child: TabBar(
              controller: _tabController,
              isScrollable: true,
              tabAlignment: TabAlignment.start,
              dividerColor: Colors.transparent,
              labelColor: Colors.white,
              unselectedLabelColor: isDark ? Colors.white54 : const Color(0xFF64748B),
              indicatorSize: TabBarIndicatorSize.tab,
              indicator: BoxDecoration(
                color: const Color(0xFF4F46E5),
                borderRadius: BorderRadius.circular(10.r),
              ),
              labelPadding: EdgeInsets.symmetric(horizontal: 16.w),
              labelStyle: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 13.5.sp),
              unselectedLabelStyle: GoogleFonts.outfit(fontWeight: FontWeight.w600, fontSize: 13.5.sp),
              tabs: _activeTabIndices.map((idx) {
                switch (idx) {
                  case 0: return Tab(child: Padding(padding: EdgeInsets.symmetric(horizontal: 8.w), child: Text('Vedic (D1)')));
                  case 1: return Tab(child: Padding(padding: EdgeInsets.symmetric(horizontal: 8.w), child: Text('Dasha')));
                  case 2: return Tab(child: Padding(padding: EdgeInsets.symmetric(horizontal: 8.w), child: Text('KP System')));
                  case 3: return Tab(child: Padding(padding: EdgeInsets.symmetric(horizontal: 8.w), child: Text('Lal Kitab')));
                  case 4: return Tab(child: Padding(padding: EdgeInsets.symmetric(horizontal: 8.w), child: Text('BNN')));
                  case 5: return Tab(child: Padding(padding: EdgeInsets.symmetric(horizontal: 8.w), child: Text('Jamini')));
                  case 6: return Tab(child: Padding(padding: EdgeInsets.symmetric(horizontal: 8.w), child: Text('Ashtakavarga')));
                  case 7: return Tab(child: Padding(padding: EdgeInsets.symmetric(horizontal: 8.w), child: Text('Strength')));
                  case 8: return Tab(child: Padding(padding: EdgeInsets.symmetric(horizontal: 8.w), child: Text('Kot Chakra')));
                  default: return Tab(child: Text(''));
                }
              }).toList(),
            ),
          ),
        ),
      ),
      body: !_isProfileSet
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.person_add_alt_1_rounded, size: 60, color: const Color(0xFF4338CA).withValues(alpha: 0.5)),
                  SizedBox(height: 16.h),
                  Text(
                    'No Birth Profile Set',
                    style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 18.sp, color: isDark ? Colors.white : const Color(0xFF1E293B)),
                  ),
                  SizedBox(height: 8.h),
                  Text(
                    'Please enter your birth details\nto calculate the horoscope.',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.outfit(color: isDark ? Colors.white60 : Colors.black54, fontSize: 14.sp),
                  ),
                  SizedBox(height: 24.h),
                  ElevatedButton.icon(
                    onPressed: _showEditProfileDialog,
                    icon: const Icon(Icons.edit_note_rounded, color: Colors.white),
                    label: Text('Create Profile', style: GoogleFonts.outfit(color: Colors.white, fontWeight: FontWeight.bold)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF4338CA),
                      padding: EdgeInsets.symmetric(horizontal: 24.w, vertical: 12.h),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.r)),
                    ),
                  ),
                ],
              ),
            )
          : _isLoadingKundli
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const CircularProgressIndicator(color: Color(0xFF4338CA)),
                      SizedBox(height: 14.h),
                      Text(
                        'Calculating Planetary Placements...',
                        style: GoogleFonts.outfit(fontWeight: FontWeight.w600, fontSize: 13.5.sp),
                      ),
                    ],
                  ),
                )
          : TabBarView(
              controller: _tabController,
              physics: widget.isSingleTabMode ? const NeverScrollableScrollPhysics() : null,
              children: _activeTabIndices.map((idx) {
                switch (idx) {
                  case 0: return _buildLagnaAndDivisionalChartTab(context, isDark);
                  case 1: return _buildDashaTab(context, isDark);
                  case 2: return _buildPlanetsTab(context, isDark);
                  case 3: return _buildLalKitabTab(context, isDark);
                  case 4: return _buildBnnTab(context, isDark);
                  case 5: return _buildJaiminiTab(context, isDark);
                  case 6: return _buildAshtakvargaTab(context, isDark);
                  case 7: return _buildStrengthTab(context, isDark);
                  case 8: return _buildKotChakraTab(context, isDark);
                  default: return const SizedBox();
                }
              }).toList(),
            ),

    );
  }

  Widget _buildPlaceholderTab(String message, bool isDark) {
    return Center(
      child: Text(
        message,
        style: GoogleFonts.outfit(
          fontSize: 16.sp,
          fontWeight: FontWeight.w500,
          color: isDark ? Colors.white70 : Colors.black54,
        ),
      ),
    );
  }

  // =========================================================================
  // TAB 1: CHART TAB (Live Stepper + Sub-Vargas + Interactive Chart + 4 Tables)
  // =========================================================================
  Widget _buildLagnaAndDivisionalChartTab(BuildContext context, bool isDark) {
    final String effectiveKey = _activeChartKey == 'Bhava' ? _bhavaReferenceChart : _activeChartKey;
    
    String ascLagna = _kundliData?['ascendant_lagna']?.toString() ?? _kundliData?['ascendant_sign']?.toString() ?? 'Gemini';
    String ascDeg = _kundliData?['ascendant_degree_formatted']?.toString() ?? _kundliData?['ascendant_degree']?.toString() ?? '';
    String moonSign = _kundliData?['moon_sign_rashi']?.toString() ?? _kundliData?['moon_sign']?.toString() ?? 'Virgo';
    String nakshatra = _kundliData?['nakshatra']?.toString() ?? 'Chitra';
    String nakPada = _kundliData?['nakshatra_pada']?.toString() ?? '2';
    
    if (effectiveKey != 'D-1' && _kundliData?['divisional_charts'] != null) {
      final divChart = _kundliData!['divisional_charts'][effectiveKey];
      if (divChart != null && divChart['planets'] != null) {
        final List<dynamic> pList = divChart['planets'];
        
        final ascPlanet = pList.firstWhere((p) => p['name'] == 'Ascendant' || p['planet'] == 'Ascendant', orElse: () => null);
        if (ascPlanet != null) {
          ascLagna = ascPlanet['sign']?.toString() ?? ascLagna;
          ascDeg = ascPlanet['degree_formatted']?.toString() ?? ascDeg;
        }
        
        final moonPlanet = pList.firstWhere((p) => p['name'] == 'Moon' || p['planet'] == 'Moon', orElse: () => null);
        if (moonPlanet != null) {
          moonSign = moonPlanet['sign']?.toString() ?? moonSign;
          nakshatra = moonPlanet['nakshatra']?.toString() ?? nakshatra;
          nakPada = moonPlanet['pada']?.toString() ?? nakPada;
        }
      }
    }

    final ascDisplay = ascDeg.isNotEmpty ? '$ascLagna ($ascDeg)' : ascLagna;
    final ayanamsa = _kundliData?['ayanamsa_formatted']?.toString() ?? _selectedAyanamsa;

    return ListView(
      padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 12.h),
      physics: const BouncingScrollPhysics(),
      children: [
        // 1. Profile Signature Gradient Card
        Container(
          padding: EdgeInsets.all(16.w),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF1E1B4B), Color(0xFF312E81), Color(0xFF4338CA)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(22.r),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF312E81).withValues(alpha: 0.35),
                blurRadius: 14,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: EdgeInsets.all(7.w),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(10.r),
                        ),
                        child: Icon(Icons.person_outline_rounded, color: Colors.white, size: 18),
                      ),
                      SizedBox(width: 10.w),
                      Text(
                        _personName,
                        style: GoogleFonts.outfit(color: Colors.white, fontSize: 17.5.sp, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                  InkWell(
                    onTap: _showEditProfileDialog,
                    borderRadius: BorderRadius.circular(8.r),
                    child: Container(
                      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 5.h),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(8.r),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.edit_rounded, color: Colors.white, size: 13),
                          SizedBox(width: 4.w),
                          Text('Edit', style: GoogleFonts.outfit(color: Colors.white, fontSize: 11.5.sp, fontWeight: FontWeight.w600)),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              SizedBox(height: 10.h),
              Wrap(
                spacing: 12,
                runSpacing: 6,
                children: [
                  _buildProfileChip(Icons.calendar_today_rounded, _dob),
                  _buildProfileChip(Icons.access_time_rounded, _tob),
                  _buildProfileChip(Icons.location_on_rounded, _pob),
                ],
              ),
              Divider(color: Colors.white24, height: 20.h),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _buildAscendantBadge('Ascendant', ascDisplay),
                  _buildAscendantBadge('Moon Sign', moonSign),
                  _buildAscendantBadge('Nakshatra', '$nakshatra\nPada $nakPada'),
                  _buildAscendantBadge('Ayanamsa', ayanamsa),
                ],
              ),
            ],
          ),
        ),
        SizedBox(height: 12.h),

        // 2. Live Time Stepper Responsive Card (Zero-Overflow Layout)
        Container(
          padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.h),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1E293B) : Colors.white,
            borderRadius: BorderRadius.circular(18.r),
            border: Border.all(color: const Color(0xFF4338CA).withValues(alpha: 0.18)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.05),
                blurRadius: 8,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // Responsive Left Side Date-Time
                  Expanded(
                    child: Row(
                      children: [
                        Container(
                          padding: EdgeInsets.all(5.w),
                          decoration: BoxDecoration(
                            color: const Color(0xFF4338CA).withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(8.r),
                          ),
                          child: Icon(Icons.schedule_rounded, size: 15, color: Color(0xFF4338CA)),
                        ),
                        SizedBox(width: 6.w),
                        Flexible(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              _headerDisplayDateTime,
                              style: GoogleFonts.outfit(
                                fontWeight: FontWeight.bold,
                                fontSize: 13.5.sp,
                                color: isDark ? Colors.white : const Color(0xFF0F172A),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(width: 6.w),
                  // Compact Right Side Stepper Buttons
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Interval Settings
                      InkWell(
                        onTap: _showSettingsModal,
                        borderRadius: BorderRadius.circular(8.r),
                        child: Container(
                          padding: EdgeInsets.symmetric(horizontal: 7.w, vertical: 5.h),
                          decoration: BoxDecoration(
                            color: isDark ? const Color(0xFF334155) : const Color(0xFFEEF2FF),
                            borderRadius: BorderRadius.circular(8.r),
                            border: Border.all(color: const Color(0xFF4338CA).withValues(alpha: 0.2)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.tune_rounded, size: 13, color: Color(0xFF4338CA)),
                              SizedBox(width: 3.w),
                              Text(
                                _stepperInterval.displayName,
                                style: GoogleFonts.outfit(fontSize: 10.5.sp, fontWeight: FontWeight.bold, color: const Color(0xFF4338CA)),
                              ),
                            ],
                          ),
                        ),
                      ),
                      SizedBox(width: 4.w),
                      // Step Backward
                      InkWell(
                        onTap: () => _stepTime(false),
                        borderRadius: BorderRadius.circular(8.r),
                        child: Container(
                          padding: EdgeInsets.all(5.w),
                          decoration: BoxDecoration(
                            color: isDark ? const Color(0xFF334155) : const Color(0xFFEEF2FF),
                            borderRadius: BorderRadius.circular(8.r),
                            border: Border.all(color: const Color(0xFF4338CA).withValues(alpha: 0.2)),
                          ),
                          child: Icon(Icons.arrow_back_rounded, size: 15, color: Color(0xFF4338CA)),
                        ),
                      ),
                      SizedBox(width: 4.w),
                      // Step Forward
                      InkWell(
                        onTap: () => _stepTime(true),
                        borderRadius: BorderRadius.circular(8.r),
                        child: Container(
                          padding: EdgeInsets.all(5.w),
                          decoration: BoxDecoration(
                            color: isDark ? const Color(0xFF334155) : const Color(0xFFEEF2FF),
                            borderRadius: BorderRadius.circular(8.r),
                            border: Border.all(color: const Color(0xFF4338CA).withValues(alpha: 0.2)),
                          ),
                          child: Icon(Icons.arrow_forward_rounded, size: 15, color: Color(0xFF4338CA)),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              SizedBox(height: 6.h),
              Row(
                children: [
                  Icon(Icons.location_pin, size: 13, color: Color(0xFF64748B)),
                  SizedBox(width: 4.w),
                  Expanded(
                    child: Text(
                      '$_pob ($_formattedTzPlace)',
                      style: GoogleFonts.outfit(fontSize: 11.5.sp, color: isDark ? Colors.white70 : const Color(0xFF475569)),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              SizedBox(height: 2.h),
              Row(
                children: [
                  Icon(Icons.explore_outlined, size: 13, color: Color(0xFF64748B)),
                  SizedBox(width: 4.w),
                  Text(
                    _formattedLatLong,
                    style: GoogleFonts.outfit(fontSize: 11.sp, color: isDark ? Colors.white54 : const Color(0xFF64748B)),
                  ),
                ],
              ),
            ],
          ),
        ),
        SizedBox(height: 12.h),

        // 3. Sub-Vargas Segmented Control (Rashi, Navamsha, Bhava, Others)
        Container(
          height: 44.h,
          padding: EdgeInsets.all(3.w),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1E293B) : const Color(0xFFE2E8F0),
            borderRadius: BorderRadius.circular(12.r),
          ),
          child: Row(
            children: [
              _buildVargaTabItem('Rashi', _activeChartKey == 'D-1', () => setState(() => _activeChartKey = 'D-1'), isDark),
              _buildVargaTabItem('Navamsa', _activeChartKey == 'D-9', () => setState(() => _activeChartKey = 'D-9'), isDark),
              _buildVargaTabItem('Bhava', _activeChartKey == 'Bhava', () => setState(() => _activeChartKey = 'Bhava'), isDark),
              _buildVargaTabItem(
                _activeChartKey.startsWith('D-') && _activeChartKey != 'D-1' && _activeChartKey != 'D-9' ? _activeChartKey : 'Others',
                _activeChartKey != 'D-1' && _activeChartKey != 'D-9' && _activeChartKey != 'Bhava',
                _showOthersDivisionalPicker,
                isDark,
              ),
            ],
          ),
        ),
        SizedBox(height: 10.h),

        // 4. Active Chart Title Banner
        Center(
          child: Text(
            _activeChartKey == 'Bhava'
              ? (_bhavaReferenceChart == 'D-1' 
                  ? 'Bhava [$_selectedBhavaSystem] details for ${_divisionalChartsInfo[_bhavaReferenceChart] ?? _bhavaReferenceChart}'
                  : '${_divisionalChartsInfo[_bhavaReferenceChart] ?? _bhavaReferenceChart}')
              : 'Chart Type: ${_divisionalChartsInfo[_activeChartKey] ?? _activeChartKey}',
            style: GoogleFonts.outfit(
              fontWeight: FontWeight.bold,
              fontSize: 13.5.sp,
              color: const Color(0xFF4338CA),
            ),
          ),
        ),
        SizedBox(height: 10.h),
        
        if (_activeChartKey == 'Bhava') ...[
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 16.w),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                // Left Dropdown (House System)
                Expanded(
                  flex: 11,
                  child: Row(
                      children: [
                      Text('Bhava', style: GoogleFonts.outfit(color: isDark ? Colors.white : Colors.black87, fontSize: 15.sp, fontWeight: FontWeight.bold)),
                      SizedBox(width: 8.w),
                      Expanded(
                        child: Container(
                          padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
                          decoration: BoxDecoration(
                            color: isDark ? const Color(0xFF1E293B) : Colors.white,
                            borderRadius: BorderRadius.circular(6.r),
                            border: Border.all(color: Colors.grey.withValues(alpha: 0.3)),
                          ),
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<String>(
                              isExpanded: true,
                              isDense: true,
                              value: _selectedBhavaSystem,
                              icon: const Icon(Icons.arrow_drop_down, size: 20),
                              dropdownColor: isDark ? const Color(0xFF1E293B) : Colors.white,
                              style: GoogleFonts.outfit(color: isDark ? Colors.white : Colors.black87, fontSize: 13.sp),
                              onChanged: (String? newValue) {
                                if (newValue != null) {
                                  setState(() {
                                    _selectedBhavaSystem = newValue;
                                  });
                                  _fetchKundliData();
                                }
                              },
                              items: ['Porphyry (Sripathi)', 'Equal Houses', 'Placidus (KP)'].map((String sys) {
                                return DropdownMenuItem<String>(
                                  value: sys,
                                  child: Text(sys, overflow: TextOverflow.ellipsis),
                                );
                              }).toList(),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(width: 8.w),
                // Right Dropdown (Reference Chart)
                Expanded(
                  flex: 9,
                  child: Container(
                    padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF1E293B) : Colors.white,
                      borderRadius: BorderRadius.circular(6.r),
                      border: Border.all(color: Colors.grey.withValues(alpha: 0.3)),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        isExpanded: true,
                        isDense: true,
                        value: _bhavaReferenceChart,
                        icon: const Icon(Icons.arrow_drop_down, size: 20),
                        dropdownColor: isDark ? const Color(0xFF1E293B) : Colors.white,
                        style: GoogleFonts.outfit(color: isDark ? Colors.white : Colors.black87, fontSize: 13.sp),
                        onChanged: (String? newValue) {
                          if (newValue != null) {
                            setState(() {
                              _bhavaReferenceChart = newValue;
                            });
                          }
                        },
                        items: const [
                          DropdownMenuItem<String>(value: 'D-1',  child: Text('Rashi (D-1)', overflow: TextOverflow.ellipsis)),
                          DropdownMenuItem<String>(value: 'D-9',  child: Text('Navamsha (D-9)', overflow: TextOverflow.ellipsis)),
                          DropdownMenuItem<String>(value: 'D-2',  child: Text('Hora (D-2)', overflow: TextOverflow.ellipsis)),
                          DropdownMenuItem<String>(value: 'D-3',  child: Text('Drekkana (D-3)', overflow: TextOverflow.ellipsis)),
                          DropdownMenuItem<String>(value: 'D-4',  child: Text('Chaturthamsha (D-4)', overflow: TextOverflow.ellipsis)),
                          DropdownMenuItem<String>(value: 'D-5',  child: Text('Panchamsha (D-5)', overflow: TextOverflow.ellipsis)),
                          DropdownMenuItem<String>(value: 'D-6',  child: Text('Shashtamsha (D-6)', overflow: TextOverflow.ellipsis)),
                          DropdownMenuItem<String>(value: 'D-7',  child: Text('Saptamsha (D-7)', overflow: TextOverflow.ellipsis)),
                          DropdownMenuItem<String>(value: 'D-8',  child: Text('Ashtamsha (D-8)', overflow: TextOverflow.ellipsis)),
                          DropdownMenuItem<String>(value: 'D-10', child: Text('Dashamsha (D-10)', overflow: TextOverflow.ellipsis)),
                          DropdownMenuItem<String>(value: 'D-11', child: Text('Ekadashamsha (D-11)', overflow: TextOverflow.ellipsis)),
                          DropdownMenuItem<String>(value: 'D-12', child: Text('Dwadashamsha (D-12)', overflow: TextOverflow.ellipsis)),
                          DropdownMenuItem<String>(value: 'D-16', child: Text('Shodashamsha (D-16)', overflow: TextOverflow.ellipsis)),
                          DropdownMenuItem<String>(value: 'D-20', child: Text('Vimshamsha (D-20)', overflow: TextOverflow.ellipsis)),
                          DropdownMenuItem<String>(value: 'D-24', child: Text('Chaturvimshamsha (D-24)', overflow: TextOverflow.ellipsis)),
                          DropdownMenuItem<String>(value: 'D-27', child: Text('Saptavimshamsha (D-27)', overflow: TextOverflow.ellipsis)),
                          DropdownMenuItem<String>(value: 'D-30', child: Text('Trimshamsha (D-30)', overflow: TextOverflow.ellipsis)),
                          DropdownMenuItem<String>(value: 'D-40', child: Text('Khavedamsha (D-40)', overflow: TextOverflow.ellipsis)),
                          DropdownMenuItem<String>(value: 'D-45', child: Text('Akshavedamsha (D-45)', overflow: TextOverflow.ellipsis)),
                          DropdownMenuItem<String>(value: 'D-60', child: Text('Shashtyamsha (D-60)', overflow: TextOverflow.ellipsis)),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: 10.h),
        ],

        // 5. Chart Model Quick 1-Tap Toggle (Square vs Diamond vs Sun)
        Container(
          height: 38.h,
          padding: EdgeInsets.all(3.w),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1E293B) : const Color(0xFFE2E8F0),
            borderRadius: BorderRadius.circular(10.r),
          ),
          child: Row(
            children: [
              _buildChartStyleToggleItem(
                '🔲 South Indian',
                _currentChartStyle == KundliChartStyle.southIndian,
                () => setState(() => _currentChartStyle = KundliChartStyle.southIndian),
                isDark,
              ),
              _buildChartStyleToggleItem(
                '🔷 Diamond (North)',
                _currentChartStyle == KundliChartStyle.northIndian,
                () => setState(() => _currentChartStyle = KundliChartStyle.northIndian),
                isDark,
              ),
              _buildChartStyleToggleItem(
                '☀️ Sun (East)',
                _currentChartStyle == KundliChartStyle.eastIndian,
                () => setState(() => _currentChartStyle = KundliChartStyle.eastIndian),
                isDark,
              ),
            ],
          ),
        ),
        SizedBox(height: 10.h),

        // 6. Kundli Interactive Chart Card (Square / Diamond)
        Container(
          padding: EdgeInsets.all(14.w),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF0F172A) : Colors.white,
            borderRadius: BorderRadius.circular(20.r),
            border: Border.all(color: const Color(0xFF38BDF8).withValues(alpha: 0.35)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.08),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            children: [
              KundliInteractiveChart(
                chartStyle: _currentChartStyle,
                isDark: isDark,
                // Rashi (D-1) in Bhava tab: show plain D-1 chart (planets in physical signs,
                // NO cusp overlays). This matches reference app behavior.
                // Bhava house numbers (from backend bhava_chalit) appear only in the table below.
                // For any other right-dropdown selection (D-9, D-2...), show that chart directly.
                // When on the Bhava tab:
                // - If Rashi (D-1) is selected, show the Bhava Chalit chart (planets shifted to Bhava houses).
                // - If any other chart (e.g. D-9) is selected, show that specific divisional chart for reference.
                chartTypeKey: _activeChartKey == 'Bhava'
                    ? (_bhavaReferenceChart == 'D-1' ? 'Bhava' : _bhavaReferenceChart)
                    : _activeChartKey,
                showUpagrahas: _showUpagrahasOnChart,
                showDegrees: _showDegreesOnChart,
                kundliData: _kundliData,
              ),
              SizedBox(height: 10.h),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: EdgeInsets.symmetric(horizontal: 7.w, vertical: 3.h),
                        decoration: BoxDecoration(
                          color: const Color(0xFF4338CA).withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(6.r),
                        ),
                        child: Text(
                          _currentChartStyle.title,
                          style: GoogleFonts.outfit(fontSize: 10.5.sp, fontWeight: FontWeight.bold, color: const Color(0xFF4338CA)),
                        ),
                      ),
                    ],
                  ),
                  Text(
                    'High Precision Calculation',
                    style: GoogleFonts.outfit(fontSize: 10.5.sp, color: isDark ? Colors.white54 : Colors.black45, fontWeight: FontWeight.w500),
                  ),
                ],
              ),
            ],
          ),
        ),
        SizedBox(height: 16.h),

        // 7. Bottom Sub-Tabs Bar (Planets, [Upagraha], Arudha, Others)
        Builder(
          builder: (context) {
            if (_activeChartKey == 'Bhava') {
              return Column(
                children: [
                  if (_selectedBhavaSystem == 'Placidus (KP)')
                    _buildKpCuspsTable(isDark)
                  else
                    _buildBhavaCuspsTable(isDark),
                  SizedBox(height: 16.h),
                ],
              );
            }

            final String effectiveKey = _activeChartKey == 'Bhava' ? _bhavaReferenceChart : _activeChartKey;
            final bool showUpagraha = effectiveKey != 'D-9';
            final int tabCount = showUpagraha ? 4 : 3;
            
            return DefaultTabController(
              length: tabCount,
              child: Column(
                children: [
                  Container(
                    height: 44.h,
                    padding: EdgeInsets.all(3.w),
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF1E293B) : const Color(0xFFE2E8F0),
                      borderRadius: BorderRadius.circular(12.r),
                    ),
                    child: TabBar(
                      labelColor: Colors.white,
                      unselectedLabelColor: isDark ? Colors.white70 : const Color(0xFF475569),
                      indicatorSize: TabBarIndicatorSize.tab,
                      indicator: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF312E81), Color(0xFF4338CA), Color(0xFF6366F1)],
                        ),
                        borderRadius: BorderRadius.circular(9.r),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF4338CA).withValues(alpha: 0.3),
                            blurRadius: 4,
                            offset: const Offset(0, 1),
                          ),
                        ],
                      ),
                      labelStyle: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 12.5.sp),
                      unselectedLabelStyle: GoogleFonts.outfit(fontWeight: FontWeight.w600, fontSize: 12.5.sp),
                      tabs: [
                        const Tab(text: 'Planets'),
                        if (showUpagraha) const Tab(text: 'Upagraha'),
                        const Tab(text: 'Arudha'),
                        const Tab(text: 'Others'),
                      ],
                    ),
                  ),
                  SizedBox(height: 12.h),
                  SizedBox(
                    height: 380.h,
                    child: TabBarView(
                      children: [
                        _buildBottomPlanetsTable(isDark),
                        if (showUpagraha) _buildBottomUpagrahaTable(isDark),
                        _buildBottomArudhaTable(isDark),
                        _buildBottomOthersTable(isDark),
                      ],
                    ),
                  ),
                  SizedBox(height: 16.h),
                ],
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _buildChartStyleToggleItem(String title, bool isSelected, VoidCallback onTap, bool isDark) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            gradient: isSelected
                ? const LinearGradient(
                    colors: [Color(0xFF312E81), Color(0xFF4338CA)],
                  )
                : null,
            color: isSelected ? null : Colors.transparent,
            borderRadius: BorderRadius.circular(8.r),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: const Color(0xFF4338CA).withValues(alpha: 0.3),
                      blurRadius: 3,
                      offset: const Offset(0, 1),
                    ),
                  ]
                : null,
          ),
          child: Text(
            title,
            textAlign: TextAlign.center,
            style: GoogleFonts.outfit(
              fontSize: 11.sp,
              fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
              color: isSelected ? Colors.white : (isDark ? Colors.white70 : const Color(0xFF475569)),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildVargaTabItem(String title, bool isSelected, VoidCallback onTap, bool isDark) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            gradient: isSelected
                ? const LinearGradient(
                    colors: [Color(0xFF312E81), Color(0xFF4338CA), Color(0xFF6366F1)],
                  )
                : null,
            color: isSelected ? null : Colors.transparent,
            borderRadius: BorderRadius.circular(9.r),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: const Color(0xFF4338CA).withValues(alpha: 0.3),
                      blurRadius: 4,
                      offset: const Offset(0, 1),
                    ),
                  ]
                : null,
          ),
          child: Text(
            title,
            textAlign: TextAlign.center,
            style: GoogleFonts.outfit(
              fontSize: 12.sp,
              fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
              color: isSelected
                  ? Colors.white
                  : (isDark ? Colors.white70 : const Color(0xFF475569)),
            ),
          ),
        ),
      ),
    );
  }

  // --- HELPER: KP LORD SHORT CODE ---
  Map<String, String> _getKpLordsFromDegree(double absDegree) {
    const dashaYears = [
      {'lord': 'Ke', 'years': 7},
      {'lord': 'Ve', 'years': 20},
      {'lord': 'Su', 'years': 6},
      {'lord': 'Mo', 'years': 10},
      {'lord': 'Ma', 'years': 7},
      {'lord': 'Ra', 'years': 18},
      {'lord': 'Ju', 'years': 16},
      {'lord': 'Sa', 'years': 19},
      {'lord': 'Me', 'years': 17},
    ];
    
    final nakIndex = (absDegree / (13.0 + 20.0/60.0)).floor();
    final startLordIdx = nakIndex % 9;
    final nakStartDegree = nakIndex * (13.0 + 20.0/60.0);
    double remainingDeg = absDegree - nakStartDegree;
    
    int subLordIdx = startLordIdx;
    double currentSubLength = 0;
    for (int i = 0; i < 9; i++) {
      int idx = (startLordIdx + i) % 9;
      currentSubLength = (dashaYears[idx]['years'] as int) / 120.0 * (13.0 + 20.0/60.0);
      if (remainingDeg < currentSubLength) {
        subLordIdx = idx;
        break;
      }
      remainingDeg -= currentSubLength;
    }
    
    int subSubLordIdx = subLordIdx;
    for (int i = 0; i < 9; i++) {
      int idx = (subLordIdx + i) % 9;
      double subSubLength = (dashaYears[idx]['years'] as int) / 120.0 * currentSubLength;
      if (remainingDeg < subSubLength) {
        subSubLordIdx = idx;
        break;
      }
      remainingDeg -= subSubLength;
    }

    return {
      'nl': dashaYears[startLordIdx]['lord'] as String,
      'sl': dashaYears[subLordIdx]['lord'] as String,
      'ssl': dashaYears[subSubLordIdx]['lord'] as String,
    };
  }

  String _getLordShortCode(String? lord) {
    if (lord == null || lord.isEmpty) return '-';
    final lower = lord.toLowerCase().trim();
    if (lower.startsWith('su')) return 'Su';
    if (lower.startsWith('mo') || lower.startsWith('ch')) return 'Mo';
    if (lower.startsWith('ma') || lower.startsWith('ku')) return 'Ma';
    if (lower.startsWith('me') || lower.startsWith('bu')) return 'Me';
    if (lower.startsWith('ju') || lower.startsWith('gu') || lower.startsWith('br')) return 'Ju';
    if (lower.startsWith('ve') || lower.startsWith('shuk')) return 'Ve';
    if (lower.startsWith('sa') || lower.startsWith('shan')) return 'Sa';
    if (lower.startsWith('ra')) return 'Ra';
    if (lower.startsWith('ke')) return 'Ke';
    if (lower.startsWith('ur')) return 'Ur';
    if (lower.startsWith('ne')) return 'Ne';
    if (lower.startsWith('pl')) return 'Pl';
    return lord.length >= 2 ? lord.substring(0, 2) : lord;
  }

  Widget _buildKpTableHeader(bool isDark) {
    return Container(
      color: isDark ? const Color(0xFF334155).withValues(alpha: 0.5) : const Color(0xFFF1F5F9),
      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 8.h),
      child: Row(
        children: [
          Expanded(flex: 4, child: Text('Planet', style: GoogleFonts.outfit(fontSize: 12.5.sp, fontWeight: FontWeight.bold, color: isDark ? Colors.white70 : const Color(0xFF334155)), overflow: TextOverflow.ellipsis)),
          Expanded(flex: 2, child: Text('House', style: GoogleFonts.outfit(fontSize: 12.5.sp, fontWeight: FontWeight.bold, color: isDark ? Colors.white70 : const Color(0xFF334155)), overflow: TextOverflow.ellipsis)),
          Expanded(flex: 3, child: Text('Degree', style: GoogleFonts.outfit(fontSize: 12.5.sp, fontWeight: FontWeight.bold, color: isDark ? Colors.white70 : const Color(0xFF334155)), overflow: TextOverflow.ellipsis)),
          Expanded(flex: 3, child: Text('Rashi', style: GoogleFonts.outfit(fontSize: 12.5.sp, fontWeight: FontWeight.bold, color: isDark ? Colors.white70 : const Color(0xFF334155)), overflow: TextOverflow.ellipsis)),
          Expanded(flex: 4, child: Text('Nakshatra', style: GoogleFonts.outfit(fontSize: 12.5.sp, fontWeight: FontWeight.bold, color: isDark ? Colors.white70 : const Color(0xFF334155)), overflow: TextOverflow.ellipsis)),
          Expanded(flex: 2, child: Center(child: Text('Pada', style: GoogleFonts.outfit(fontSize: 12.5.sp, fontWeight: FontWeight.bold, color: isDark ? Colors.white70 : const Color(0xFF334155)), overflow: TextOverflow.ellipsis))),
          Expanded(flex: 1, child: Center(child: Text('RL', style: GoogleFonts.outfit(fontSize: 12.5.sp, fontWeight: FontWeight.bold, color: isDark ? Colors.white70 : const Color(0xFF334155)), overflow: TextOverflow.ellipsis))),
          Expanded(flex: 1, child: Center(child: Text('NL', style: GoogleFonts.outfit(fontSize: 12.5.sp, fontWeight: FontWeight.bold, color: isDark ? Colors.white70 : const Color(0xFF334155)), overflow: TextOverflow.ellipsis))),
          Expanded(flex: 1, child: Center(child: Text('SL', style: GoogleFonts.outfit(fontSize: 12.5.sp, fontWeight: FontWeight.bold, color: isDark ? Colors.white70 : const Color(0xFF334155)), overflow: TextOverflow.ellipsis))),
          Expanded(flex: 1, child: Center(child: Text('SSL', style: GoogleFonts.outfit(fontSize: 12.5.sp, fontWeight: FontWeight.bold, color: isDark ? Colors.white70 : const Color(0xFF334155)), overflow: TextOverflow.ellipsis))),
        ],
      ),
    );
  }
  // --- BOTTOM TAB: BHAVA CUSPS (Only shown when Bhava is selected) ---
  Widget _buildBhavaCuspsTable(bool isDark) {
    List<dynamic> cuspsList = [];
    if (_bhavaReferenceChart == 'D-1' || _kundliData?['divisional_charts'] == null || !_kundliData!['divisional_charts'].containsKey(_bhavaReferenceChart)) {
      cuspsList = _kundliData?['bhava_chalit']?['cusps'] as List<dynamic>? ?? [];
    } else {
      cuspsList = _kundliData!['divisional_charts'][_bhavaReferenceChart]['cusps'] as List<dynamic>? ?? [];
    }

    // Helper: builds a two-line cell  (degree on top, "Sign - Nakshatra" below)
    Widget _cuspCell({
      required String degree,
      required String sign,
      required String nakshatra,
      Color degreeColor = const Color(0xFF1E293B),
      bool isDarkMode = false,
    }) {
      return Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            degree,
            style: GoogleFonts.outfit(
              fontSize: 12.sp,
              fontWeight: FontWeight.w600,
              color: degreeColor,
            ),
          ),
          Text(
            '$sign - $nakshatra',
            style: GoogleFonts.outfit(
              fontSize: 10.sp,
              fontWeight: FontWeight.w400,
              color: isDarkMode ? Colors.white54 : const Color(0xFF64748B),
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ],
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // --- Header ---
          Container(
            height: 48.h,
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF334155).withValues(alpha: 0.5) : const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.vertical(top: Radius.circular(15.r)),
            ),
            padding: EdgeInsets.symmetric(horizontal: 10.w),
            child: Row(
              children: [
                Expanded(flex: 2, child: Text('Bhava', style: GoogleFonts.outfit(fontSize: 12.sp, fontWeight: FontWeight.bold, color: isDark ? Colors.white70 : const Color(0xFF334155)))),
                Expanded(flex: 4, child: Text('Bhava Start', style: GoogleFonts.outfit(fontSize: 12.sp, fontWeight: FontWeight.bold, color: isDark ? Colors.white70 : const Color(0xFF334155)))),
                Expanded(flex: 4, child: Text('Bhava Cusp', style: GoogleFonts.outfit(fontSize: 12.sp, fontWeight: FontWeight.bold, color: isDark ? Colors.white70 : const Color(0xFF334155)))),
                Expanded(flex: 4, child: Text('Bhava End', style: GoogleFonts.outfit(fontSize: 12.sp, fontWeight: FontWeight.bold, color: isDark ? Colors.white70 : const Color(0xFF334155)))),
              ],
            ),
          ),
          Divider(height: 1.h, color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
          // --- Rows ---
          ...cuspsList.asMap().entries.map((entry) {
            final idx = entry.key;
            final c = entry.value as Map<String, dynamic>;

            final houseNum = (c['house_number'] ?? idx + 1).toString();
            final rowBg = idx % 2 == 0
                ? Colors.transparent
                : (isDark ? const Color(0xFF334155).withValues(alpha: 0.2) : const Color(0xFFF8FAFC));

            final startDeg  = c['start_formatted']?.toString() ?? c['cusp_midpoint_formatted']?.toString() ?? '-';
            final startSign = c['start_sign']?.toString() ?? c['sign']?.toString() ?? '-';
            final startNak  = c['start_nakshatra']?.toString() ?? c['nakshatra']?.toString() ?? '-';

            final cuspDeg   = c['cusp_midpoint_formatted']?.toString() ?? '-';
            final cuspSign  = c['sign']?.toString() ?? '-';
            final cuspNak   = c['nakshatra']?.toString() ?? '-';

            final endDeg    = c['end_formatted']?.toString() ?? '-';
            final endSign   = c['end_sign']?.toString() ?? '-';
            final endNak    = c['end_nakshatra']?.toString() ?? '-';

            return Column(
              children: [
                Container(
                  height: 62.h,
                  color: rowBg,
                  padding: EdgeInsets.symmetric(horizontal: 10.w),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        flex: 2,
                        child: Text(
                          houseNum,
                          style: GoogleFonts.outfit(fontSize: 14.sp, fontWeight: FontWeight.bold, color: const Color(0xFF4338CA)),
                        ),
                      ),
                      Expanded(
                        flex: 4,
                        child: _cuspCell(
                          degree: startDeg,
                          sign: startSign,
                          nakshatra: startNak,
                          degreeColor: isDark ? Colors.white : const Color(0xFF1E293B),
                          isDarkMode: isDark,
                        ),
                      ),
                      Expanded(
                        flex: 4,
                        child: _cuspCell(
                          degree: cuspDeg,
                          sign: cuspSign,
                          nakshatra: cuspNak,
                          degreeColor: const Color(0xFF059669),
                          isDarkMode: isDark,
                        ),
                      ),
                      Expanded(
                        flex: 4,
                        child: _cuspCell(
                          degree: endDeg,
                          sign: endSign,
                          nakshatra: endNak,
                          degreeColor: isDark ? Colors.white70 : const Color(0xFF475569),
                          isDarkMode: isDark,
                        ),
                      ),
                    ],
                  ),
                ),
                if (idx < cuspsList.length - 1)
                  Divider(height: 1.h, color: isDark ? Colors.white12 : Colors.grey.shade200),
              ],
            );
          }),
        ],
      ),
    );
  }


  // --- BOTTOM TAB 1: PLANETS TABLE ---
  // --- KP CUSPS TABLE (Placidus / KP Mode) ---
  Widget _buildKpCuspsTable(bool isDark) {
    List<dynamic> cuspsList = [];
    if (_bhavaReferenceChart == 'D-1' || _kundliData?['divisional_charts'] == null || !_kundliData!['divisional_charts'].containsKey(_bhavaReferenceChart)) {
      cuspsList = _kundliData?['bhava_chalit']?['cusps'] as List<dynamic>? ?? [];
    } else {
      cuspsList = _kundliData!['divisional_charts'][_bhavaReferenceChart]['cusps'] as List<dynamic>? ?? [];
    }

    final headerStyle = GoogleFonts.outfit(fontSize: 10.5.sp, fontWeight: FontWeight.bold,
        color: isDark ? Colors.white70 : const Color(0xFF334155));

    Widget cell(String text, {Color? color, bool bold = false}) => Text(
      text,
      style: GoogleFonts.outfit(
        fontSize: 10.5.sp,
        fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
        color: color ?? (isDark ? Colors.white70 : const Color(0xFF1E293B)),
      ),
      overflow: TextOverflow.ellipsis,
    );

    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        child: SizedBox(
          width: 460.w,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // ---- Header ----
              Container(
                padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 10.h),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF334155).withValues(alpha: 0.5) : const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.vertical(top: Radius.circular(15.r)),
                ),
                child: Row(children: [
                  Expanded(flex: 3, child: Text('Bhava', style: headerStyle)),
                  Expanded(flex: 6, child: Text('Cusp', style: headerStyle)),
                  Expanded(flex: 5, child: Text('Rashi', style: headerStyle)),
                  Expanded(flex: 7, child: Text('Nakshatra', style: headerStyle)),
                  Expanded(flex: 2, child: Text('Pd', style: headerStyle)),
                  Expanded(flex: 2, child: Text('RL', style: headerStyle)),
                  Expanded(flex: 2, child: Text('NL', style: headerStyle)),
                  Expanded(flex: 2, child: Text('SL', style: headerStyle)),
                  Expanded(flex: 3, child: Text('SSL', style: headerStyle)),
                ]),
              ),
              Divider(height: 1.h, color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
              // ---- Rows ----
              ...cuspsList.asMap().entries.map((entry) {
                final idx = entry.key;
                final c   = entry.value as Map<String, dynamic>;

                final rowBg = idx % 2 == 0
                    ? Colors.transparent
                    : (isDark ? const Color(0xFF334155).withValues(alpha: 0.2) : const Color(0xFFF8FAFC));

                final house   = (c['house_number'] ?? idx + 1).toString();
                final cusp    = c['cusp_midpoint_formatted']?.toString() ?? '-';
                final rashi   = c['sign']?.toString() ?? '-';
                final nak     = c['nakshatra']?.toString() ?? '-';
                final pada    = c['pada']?.toString() ?? '-';
                final rl      = c['rl']?.toString() ?? '-';
                final nl      = c['nl']?.toString() ?? '-';
                final sl      = c['sl']?.toString() ?? '-';
                final ssl     = c['ssl']?.toString() ?? '-';

                return Column(children: [
                  Container(
                    color: rowBg,
                    padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 9.h),
                    child: Row(children: [
                      Expanded(flex: 3, child: cell(house, color: const Color(0xFF4338CA), bold: true)),
                      Expanded(flex: 6, child: cell(cusp, color: const Color(0xFF059669), bold: true)),
                      Expanded(flex: 5, child: cell(rashi)),
                      Expanded(flex: 7, child: cell(nak)),
                      Expanded(flex: 2, child: cell(pada)),
                      Expanded(flex: 2, child: cell(rl, color: const Color(0xFF7C3AED))),
                      Expanded(flex: 2, child: cell(nl, color: const Color(0xFFDB2777))),
                      Expanded(flex: 2, child: cell(sl, color: const Color(0xFFD97706))),
                      Expanded(flex: 3, child: cell(ssl, color: const Color(0xFF0891B2))),
                    ]),
                  ),
              if (idx < cuspsList.length - 1)
                Divider(height: 1.h, color: isDark ? Colors.white12 : Colors.grey.shade200),
            ]);
          }),
        ],
      ),
        ),
      ),
    );
  }

  // --- BOTTOM TAB 1: PLANETS TABLE ---
  Widget _buildBottomPlanetsTable(bool isDark) {
    final effectiveChartKey = (_activeChartKey == 'Bhava' && _bhavaReferenceChart == 'D-1') ? 'Bhava' : (_activeChartKey == 'Bhava' ? _bhavaReferenceChart : _activeChartKey);
    List<dynamic> basePlanets = (_kundliData?['planets'] as List<dynamic>?) ?? [];
    
    if (effectiveChartKey != 'D-1' && effectiveChartKey != 'Bhava') {
      final divCharts = _kundliData?['divisional_charts'] as Map<String, dynamic>?;
      if (divCharts != null && divCharts.containsKey(effectiveChartKey)) {
        basePlanets = (divCharts[effectiveChartKey]['planets'] as List<dynamic>?) ?? basePlanets;
      }
    }
    
    final List<Map<String, dynamic>> dynamicPlanets = [];
    
    for (var bp in basePlanets) {
      Map<String, dynamic> dp = Map<String, dynamic>.from(bp);
      final rawName = dp['name']?.toString() ?? '';
      final simpleName = dp['planet_name_simple']?.toString() ?? (rawName.isNotEmpty ? rawName.split(' ').first : '');
      
      final isLagna = simpleName.toLowerCase().contains('ascendant') || 
                      rawName.toLowerCase().contains('ascendant') || 
                      rawName.toLowerCase().contains('lagna');

      if (effectiveChartKey == 'Bhava') {
        if (isLagna) {
          dp['house'] = 1;
        } else {
          final bhavaPlanets = _kundliData?['bhava_chalit']?['planets'] as List<dynamic>?;
          if (bhavaPlanets != null) {
            final match = bhavaPlanets.firstWhere(
              (p) => p['planet']?.toString() == simpleName,
              orElse: () => null,
            );
            if (match != null) {
              dp['house'] = match['bhava_house'];
            }
          }
        }
      } else if (effectiveChartKey != 'D-1') {
        if (isLagna) {
          dp['house'] = 1;
        }
        // Divisional house is not calculated on frontend to respect "backend calculations only"
      }
      dynamicPlanets.add(dp);
    }
    final List<Map<String, dynamic>> processedPlanets = [];
    for (int idx = 0; idx < dynamicPlanets.length; idx++) {
      final p = dynamicPlanets[idx];
      final isLagna = (p['planet_name_simple']?.toString().toLowerCase().contains('ascendant') ?? false) ||
          (p['name']?.toString().toLowerCase().contains('ascendant') ?? false) ||
          (p['name']?.toString().toLowerCase().contains('lagna') ?? false);

      String displayName = p['table_display_name']?.toString() ?? '';
      if (displayName.isEmpty) {
        if (isLagna) {
          displayName = 'Lagna';
        } else {
          final rawName = p['name']?.toString();
          final simpleName = p['planet_name_simple']?.toString() ??
              (rawName != null && rawName.isNotEmpty ? rawName.split(' ').first : 'Planet');
          final isRetro = p['is_retrograde'] == true;
          final karakaCode = p['chara_karaka_code']?.toString() ?? '';
          final retroTag = isRetro ? ' (R)' : '';
          final karakaTag = karakaCode.isNotEmpty ? (isRetro ? '($karakaCode)' : ' ($karakaCode)') : '';
          displayName = '$simpleName$retroTag$karakaTag';
        }
      }

      String houseStr = p['house']?.toString() ?? '-';
      String deg = p['degree_formatted']?.toString() ?? "00:00:00";
      String rawSign = p['sign']?.toString() ?? 'Aries';
      String nak = p['nakshatra']?.toString() ?? '-';
      String pada = p['pada']?.toString() ?? '-';

      Map<String, dynamic>? kp = p['kp_lords'] as Map<String, dynamic>?;
      String rl = p['rl']?.toString() ?? kp?['rl']?.toString() ?? '-';
      String nl = p['nl']?.toString() ?? kp?['nl']?.toString() ?? '-';
      String sl = p['sl']?.toString() ?? kp?['sl']?.toString() ?? '-';
      String ssl = p['ssl']?.toString() ?? kp?['ssl']?.toString() ?? '-';

      final signDisplay = rawSign.split('(')[0].trim();

      final rowBg = isLagna
          ? (isDark ? const Color(0xFF881337).withValues(alpha: 0.28) : const Color(0xFFFFF1F2))
          : (idx.isOdd ? (isDark ? Colors.white.withValues(alpha: 0.02) : const Color(0xFFF8FAFC)) : Colors.transparent);

      processedPlanets.add({
        'original': p,
        'idx': idx,
        'isLagna': isLagna,
        'displayName': displayName,
        'houseStr': houseStr,
        'deg': deg,
        'signDisplay': signDisplay,
        'nak': nak,
        'pada': pada,
        'rl': rl,
        'nl': nl,
        'sl': sl,
        'ssl': ssl,
        'rowBg': rowBg,
      });
    }


    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 10.h),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    'Planetary Positions for ${_divisionalChartsInfo[effectiveChartKey] ?? "Rashi (D-1)"}',
                    style: GoogleFonts.outfit(fontSize: 12.5.sp, fontWeight: FontWeight.bold, color: const Color(0xFF4338CA)),
                    overflow: TextOverflow.ellipsis,
                    maxLines: 1,
                  ),
                ),
                SizedBox(width: 8.w),
                InkWell(
                  onTap: () => setState(() => _isCardViewMode = !_isCardViewMode),
                  child: Container(
                    padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 3.h),
                    decoration: BoxDecoration(
                      color: const Color(0xFF059669).withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(6.r),
                    ),
                    child: Text(
                      _isCardViewMode ? 'KP View' : 'Degree View',
                      style: GoogleFonts.outfit(fontSize: 10.sp, fontWeight: FontWeight.bold, color: const Color(0xFF059669)),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: _isCardViewMode
                ? SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    physics: const BouncingScrollPhysics(),
                    child: SizedBox(
                      width: 500,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _buildTableHeader(['Planet', 'House', 'Degree', 'Rashi', 'Nakshatra', 'Pada'], isDark),
                          Divider(height: 1.h),
                          Expanded(
                            child: ListView.separated(
                              itemCount: processedPlanets.length,
                              separatorBuilder: (_, __) => Divider(height: 1.h, color: isDark ? Colors.white12 : Colors.grey.shade200),
                              itemBuilder: (ctx, idx) {
                                final pp = processedPlanets[idx];
                                final p = pp['original'];
                                final displayName = pp['displayName'];
                                final houseStr = pp['houseStr'];
                                final deg = pp['deg'];
                                final signDisplay = pp['signDisplay'];
                                final nak = pp['nak'];
                                final pada = pp['pada'];
                                final nl = pp['nl'];
                                final sl = pp['sl'];
                                final ssl = pp['ssl'];
                                
                                final ownedHouses = (p['kp_owned_houses'] as List<dynamic>?)?.join(', ') ?? 'None';
                                final occupiedHouse = p['kp_occupied_house']?.toString() ?? '-';
                                final significators = (p['kp_significators'] as List<dynamic>?)?.join(', ') ?? '-';
                                final navSign = p['navamsha']?['navamsha_sign']?.toString() ?? '';
                                final dignity = p['dignity']?.toString() ?? 'Direct';
                                final planetCode = p['chara_karaka_code']?.toString() ?? '';
                                final colorHex = p['color']?.toString() ?? '#4338CA';
                                final color = Color(int.parse(colorHex.replaceAll('#', '0xFF')));

                                if (displayName == 'Lagna' || displayName == 'Ascendant') {
                                  return _buildPlanetCard(
                                    displayName, houseStr, deg, signDisplay, nak, pada, nl,
                                    isDark, isLagna: true,
                                    kpLords: 'KP Lords: Star: $nl • Sub: $sl • SS: $ssl   D9: $navSign',
                                    dignity: dignity,
                                    planetCode: planetCode,
                                    color: color,
                                  );
                                }

                                return _buildPlanetCard(
                                  displayName, houseStr, deg, signDisplay, nak, pada, nl,
                                  isDark,
                                  kpLords: 'KP Lords: Star: $nl • Sub: $sl • SS: $ssl   D9: $navSign',
                                  kpSignificators: 'Occupied: $occupiedHouse | Owned: $ownedHouses | Significators: $significators',
                                  dignity: dignity,
                                  planetCode: planetCode,
                                  color: color,
                                );
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                : SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // LEFT COLUMN (Sticky)
                        SizedBox(
                          width: 120.w,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Container(
                                height: 34.h,
                                color: isDark ? const Color(0xFF334155).withValues(alpha: 0.5) : const Color(0xFFF1F5F9),
                                padding: EdgeInsets.symmetric(horizontal: 10.w),
                                alignment: Alignment.centerLeft,
                                child: Text('Planet', style: GoogleFonts.outfit(fontSize: 12.5.sp, fontWeight: FontWeight.bold, color: isDark ? Colors.white70 : const Color(0xFF334155)), overflow: TextOverflow.ellipsis),
                              ),
                              Divider(height: 1.h),
                              ...processedPlanets.map((pp) {
                                final idx = pp['idx'];
                                return Column(
                                  children: [
                                    Container(
                                      height: 34.h,
                                      color: pp['rowBg'],
                                      padding: EdgeInsets.symmetric(horizontal: 10.w),
                                      alignment: Alignment.centerLeft,
                                      child: Text(pp['displayName'], style: GoogleFonts.outfit(fontSize: 13.sp, fontWeight: FontWeight.bold), overflow: TextOverflow.ellipsis),
                                    ),
                                    if (idx < processedPlanets.length - 1)
                                      Divider(height: 1.h, color: isDark ? Colors.white12 : Colors.grey.shade200),
                                  ],
                                );
                              }),
                            ],
                          ),
                        ),
                        // RIGHT COLUMNS (Scrollable Horizontally)
                        Expanded(
                          child: SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            physics: const BouncingScrollPhysics(),
                            child: SizedBox(
                              width: 830,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Container(
                                    height: 34.h,
                                    color: isDark ? const Color(0xFF334155).withValues(alpha: 0.5) : const Color(0xFFF1F5F9),
                                    padding: EdgeInsets.symmetric(horizontal: 10.w),
                                    child: Row(
                                      children: [
                                        Expanded(flex: 2, child: Align(alignment: Alignment.centerLeft, child: Text('House', style: GoogleFonts.outfit(fontSize: 12.5.sp, fontWeight: FontWeight.bold, color: isDark ? Colors.white70 : const Color(0xFF334155)), overflow: TextOverflow.ellipsis))),
                                        Expanded(flex: 3, child: Align(alignment: Alignment.centerLeft, child: Text('Degree', style: GoogleFonts.outfit(fontSize: 12.5.sp, fontWeight: FontWeight.bold, color: isDark ? Colors.white70 : const Color(0xFF334155)), overflow: TextOverflow.ellipsis))),
                                        Expanded(flex: 3, child: Align(alignment: Alignment.centerLeft, child: Text('Rashi', style: GoogleFonts.outfit(fontSize: 12.5.sp, fontWeight: FontWeight.bold, color: isDark ? Colors.white70 : const Color(0xFF334155)), overflow: TextOverflow.ellipsis))),
                                        Expanded(flex: 3, child: Align(alignment: Alignment.centerLeft, child: Text('Nakshatra', style: GoogleFonts.outfit(fontSize: 12.5.sp, fontWeight: FontWeight.bold, color: isDark ? Colors.white70 : const Color(0xFF334155)), overflow: TextOverflow.ellipsis))),
                                        Expanded(flex: 2, child: Center(child: Text('Pada', style: GoogleFonts.outfit(fontSize: 12.5.sp, fontWeight: FontWeight.bold, color: isDark ? Colors.white70 : const Color(0xFF334155)), overflow: TextOverflow.ellipsis))),
                                        Expanded(flex: 2, child: Center(child: Text('RL', style: GoogleFonts.outfit(fontSize: 12.5.sp, fontWeight: FontWeight.bold, color: isDark ? Colors.white70 : const Color(0xFF334155)), overflow: TextOverflow.ellipsis))),
                                        Expanded(flex: 2, child: Center(child: Text('NL', style: GoogleFonts.outfit(fontSize: 12.5.sp, fontWeight: FontWeight.bold, color: isDark ? Colors.white70 : const Color(0xFF334155)), overflow: TextOverflow.ellipsis))),
                                        Expanded(flex: 2, child: Center(child: Text('SL', style: GoogleFonts.outfit(fontSize: 12.5.sp, fontWeight: FontWeight.bold, color: isDark ? Colors.white70 : const Color(0xFF334155)), overflow: TextOverflow.ellipsis))),
                                        Expanded(flex: 2, child: Center(child: Text('SSL', style: GoogleFonts.outfit(fontSize: 12.5.sp, fontWeight: FontWeight.bold, color: isDark ? Colors.white70 : const Color(0xFF334155)), overflow: TextOverflow.ellipsis))),
                                      ],
                                    ),
                                  ),
                                  Divider(height: 1.h),
                                  ...processedPlanets.map((pp) {
                                    final idx = pp['idx'];
                                    return Column(
                                      children: [
                                        Container(
                                          height: 34.h,
                                          color: pp['rowBg'],
                                          padding: EdgeInsets.symmetric(horizontal: 10.w),
                                          child: Row(
                                            children: [
                                              Expanded(flex: 2, child: Align(alignment: Alignment.centerLeft, child: Text(pp['houseStr'], style: GoogleFonts.outfit(fontSize: 13.sp, fontWeight: FontWeight.w600, color: const Color(0xFF059669)), overflow: TextOverflow.ellipsis))),
                                              Expanded(flex: 3, child: Align(alignment: Alignment.centerLeft, child: Text(pp['deg'], style: GoogleFonts.outfit(fontSize: 13.sp, fontWeight: FontWeight.w500), overflow: TextOverflow.ellipsis))),
                                              Expanded(flex: 3, child: Align(alignment: Alignment.centerLeft, child: Text(pp['signDisplay'], style: GoogleFonts.outfit(fontSize: 13.sp, fontWeight: FontWeight.w500), overflow: TextOverflow.ellipsis))),
                                              Expanded(flex: 3, child: Align(alignment: Alignment.centerLeft, child: Text(pp['nak'], style: GoogleFonts.outfit(fontSize: 13.sp, fontWeight: FontWeight.w500), overflow: TextOverflow.ellipsis))),
                                              Expanded(flex: 2, child: Center(child: Text(pp['pada'], style: GoogleFonts.outfit(fontSize: 13.sp, fontWeight: FontWeight.bold), overflow: TextOverflow.ellipsis))),
                                              Expanded(flex: 2, child: Center(child: Text(pp['rl'], style: GoogleFonts.outfit(fontSize: 13.sp, fontWeight: FontWeight.w600, color: const Color(0xFF4338CA)), overflow: TextOverflow.ellipsis))),
                                              Expanded(flex: 2, child: Center(child: Text(pp['nl'], style: GoogleFonts.outfit(fontSize: 13.sp, fontWeight: FontWeight.w600, color: const Color(0xFF059669)), overflow: TextOverflow.ellipsis))),
                                              Expanded(flex: 2, child: Center(child: Text(pp['sl'], style: GoogleFonts.outfit(fontSize: 13.sp, fontWeight: FontWeight.w600, color: const Color(0xFFD97706)), overflow: TextOverflow.ellipsis))),
                                              Expanded(flex: 2, child: Center(child: Text(pp['ssl'], style: GoogleFonts.outfit(fontSize: 13.sp, fontWeight: FontWeight.w600, color: const Color(0xFF8B5CF6)), overflow: TextOverflow.ellipsis))),
                                            ],
                                          ),
                                        ),
                                        if (idx < processedPlanets.length - 1)
                                          Divider(height: 1.h, color: isDark ? Colors.white12 : Colors.grey.shade200),
                                      ],
                                    );
                                  }),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  // --- BOTTOM TAB 2: UPAGRAHA TABLE ---
  Widget _buildBottomUpagrahaTable(bool isDark) {
    final effectiveChartKey = (_activeChartKey == 'Bhava' && _bhavaReferenceChart == 'D-1') ? 'Bhava' : (_activeChartKey == 'Bhava' ? _bhavaReferenceChart : _activeChartKey);
    List<dynamic> upagrahas = (_kundliData?['upagrahas'] as List<dynamic>?) ?? [];
    if (effectiveChartKey != 'D-1' && effectiveChartKey != 'Bhava') {
      final divCharts = _kundliData?['divisional_charts'] as Map<String, dynamic>?;
      if (divCharts != null && divCharts.containsKey(effectiveChartKey)) {
        upagrahas = (divCharts[effectiveChartKey]['upagrahas'] as List<dynamic>?) ?? upagrahas;
      }
    }

    
    final List<Map<String, dynamic>> processedUpagrahas = [];
    for (int idx = 0; idx < upagrahas.length; idx++) {
      final u = upagrahas[idx] as Map<String, dynamic>;
      final rawName = u['name']?.toString() ?? 'Upagraha';
      final name = rawName.split('(')[0].trim();
      final code = u['short_code']?.toString() ?? '';
      final deg = u['degree_formatted']?.toString() ?? '00:00:00';
      final rawSign = u['sign']?.toString() ?? 'Aries';
      final signDisplay = rawSign.split('(')[0].trim();
      final nak = u['nakshatra']?.toString() ?? 'Ashwini';
      final pada = (u['pada'] ?? 1).toString();
      final nl = u['nakshatra_lord']?.toString() ?? '';
      final nlCode = _getLordShortCode(nl);

      processedUpagrahas.add({
        'idx': idx,
        'name': name,
        'deg': deg,
        'signDisplay': signDisplay,
        'nak': nak,
        'pada': pada,
        'nlCode': nlCode,
      });
    }

    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 10.h),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    'Upagraha Positions for ${_divisionalChartsInfo[_activeChartKey] ?? "Rashi (D-1)"}',
                    style: GoogleFonts.outfit(fontSize: 12.5.sp, fontWeight: FontWeight.bold, color: const Color(0xFF4338CA)),
                    overflow: TextOverflow.ellipsis,
                    maxLines: 1,
                  ),
                ),
                SizedBox(width: 8.w),
                Text(
                  '${upagrahas.length} Secondary Planets',
                  style: GoogleFonts.outfit(fontSize: 10.5.sp, color: isDark ? Colors.white54 : const Color(0xFF64748B)),
                ),
              ],
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // LEFT COLUMN (Sticky)
                  SizedBox(
                    width: 120.w,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Container(
                          height: 42.h,
                          color: isDark ? const Color(0xFF334155).withValues(alpha: 0.5) : const Color(0xFFF1F5F9),
                          padding: EdgeInsets.symmetric(horizontal: 10.w),
                          alignment: Alignment.centerLeft,
                          child: Text('Upagraha', style: GoogleFonts.outfit(fontSize: 12.5.sp, fontWeight: FontWeight.bold, color: isDark ? Colors.white70 : const Color(0xFF334155)), overflow: TextOverflow.ellipsis),
                        ),
                        Divider(height: 1.h),
                        ...processedUpagrahas.map((pp) {
                          final idx = pp['idx'];
                          return Column(
                            children: [
                              Container(
                                height: 42.h,
                                padding: EdgeInsets.symmetric(horizontal: 10.w),
                                alignment: Alignment.centerLeft,
                                child: Text(pp['name'], style: GoogleFonts.outfit(fontSize: 13.sp, fontWeight: FontWeight.w600), overflow: TextOverflow.ellipsis),
                              ),
                              if (idx < processedUpagrahas.length - 1)
                                Divider(height: 1.h, color: isDark ? Colors.white12 : Colors.grey.shade200),
                            ],
                          );
                        }),
                      ],
                    ),
                  ),
                  // RIGHT COLUMNS (Scrollable Horizontally)
                  Expanded(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      physics: const BouncingScrollPhysics(),
                      child: SizedBox(
                        width: 380.w,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Container(
                              height: 42.h,
                              color: isDark ? const Color(0xFF334155).withValues(alpha: 0.5) : const Color(0xFFF1F5F9),
                              padding: EdgeInsets.symmetric(horizontal: 10.w),
                              child: Row(
                                children: [
                                  Expanded(flex: 2, child: Align(alignment: Alignment.centerLeft, child: Text('Degree', style: GoogleFonts.outfit(fontSize: 12.5.sp, fontWeight: FontWeight.bold, color: isDark ? Colors.white70 : const Color(0xFF334155)), overflow: TextOverflow.ellipsis))),
                                  Expanded(flex: 2, child: Align(alignment: Alignment.centerLeft, child: Text('Rashi', style: GoogleFonts.outfit(fontSize: 12.5.sp, fontWeight: FontWeight.bold, color: isDark ? Colors.white70 : const Color(0xFF334155)), overflow: TextOverflow.ellipsis))),
                                  Expanded(flex: 3, child: Align(alignment: Alignment.centerLeft, child: Text('Nakshatra', style: GoogleFonts.outfit(fontSize: 12.5.sp, fontWeight: FontWeight.bold, color: isDark ? Colors.white70 : const Color(0xFF334155)), overflow: TextOverflow.ellipsis))),
                                  Expanded(flex: 1, child: Center(child: Text('Pada', style: GoogleFonts.outfit(fontSize: 12.5.sp, fontWeight: FontWeight.bold, color: isDark ? Colors.white70 : const Color(0xFF334155)), overflow: TextOverflow.ellipsis))),
                                  Expanded(flex: 2, child: Center(child: Text('NL', style: GoogleFonts.outfit(fontSize: 12.5.sp, fontWeight: FontWeight.bold, color: isDark ? Colors.white70 : const Color(0xFF334155)), overflow: TextOverflow.ellipsis))),
                                ],
                              ),
                            ),
                            Divider(height: 1.h),
                            ...processedUpagrahas.map((pp) {
                              final idx = pp['idx'];
                              return Column(
                                children: [
                                  Container(
                                    height: 42.h,
                                    padding: EdgeInsets.symmetric(horizontal: 10.w),
                                    child: Row(
                                      children: [
                                        Expanded(flex: 2, child: Align(alignment: Alignment.centerLeft, child: Text(pp['deg'], style: GoogleFonts.outfit(fontSize: 13.sp, fontWeight: FontWeight.w500), overflow: TextOverflow.ellipsis))),
                                        Expanded(flex: 2, child: Align(alignment: Alignment.centerLeft, child: Text(pp['signDisplay'], style: GoogleFonts.outfit(fontSize: 13.sp, fontWeight: FontWeight.w500), overflow: TextOverflow.ellipsis))),
                                        Expanded(flex: 3, child: Align(alignment: Alignment.centerLeft, child: Text(pp['nak'], style: GoogleFonts.outfit(fontSize: 13.sp, fontWeight: FontWeight.w500), overflow: TextOverflow.ellipsis))),
                                        Expanded(flex: 1, child: Center(child: Text(pp['pada'], style: GoogleFonts.outfit(fontSize: 13.sp, fontWeight: FontWeight.bold), overflow: TextOverflow.ellipsis))),
                                        Expanded(flex: 2, child: Center(child: Text(pp['nlCode'], style: GoogleFonts.outfit(fontSize: 13.sp, fontWeight: FontWeight.w600, color: const Color(0xFF059669)), overflow: TextOverflow.ellipsis))),
                                      ],
                                    ),
                                  ),
                                  if (idx < processedUpagrahas.length - 1)
                                    Divider(height: 1.h, color: isDark ? Colors.white12 : Colors.grey.shade200),
                                ],
                              );
                            }),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // --- BOTTOM TAB 3: ARUDHA TABLE ---
  Widget _buildBottomArudhaTable(bool isDark) {
    final effectiveChartKey = (_activeChartKey == 'Bhava' && _bhavaReferenceChart == 'D-1') ? 'Bhava' : (_activeChartKey == 'Bhava' ? _bhavaReferenceChart : _activeChartKey);
    List<dynamic> arudhas = (_kundliData?['arudha_padas'] as List<dynamic>?) ?? [];
    if (effectiveChartKey != 'D-1' && effectiveChartKey != 'Bhava') {
      final divCharts = _kundliData?['divisional_charts'] as Map<String, dynamic>?;
      if (divCharts != null && divCharts.containsKey(effectiveChartKey)) {
        arudhas = (divCharts[effectiveChartKey]['arudha_padas'] as List<dynamic>?) ?? arudhas;
      }
    }

    
    final List<Map<String, dynamic>> processedArudhas = [];
    for (int idx = 0; idx < arudhas.length; idx++) {
      final a = arudhas[idx] as Map<String, dynamic>;
      final code = a['code']?.toString() ?? 'A1';
      final rawName = a['name']?.toString() ?? '';
      final name = rawName.split('(')[0].trim();
      final deg = a['degree_formatted']?.toString() ?? '00:00:00';
      final rawSign = a['sign']?.toString() ?? 'Aries';
      final sign = rawSign.split('(')[0].trim();
      
      final nak = a['nakshatra']?.toString() ?? 'Ashwini';
      final pada = (a['pada'] ?? 1).toString();
      
      final rawNl = a['nakshatra_lord']?.toString() ?? '';
      final nl = (rawNl.isEmpty || rawNl == 'null' || rawNl == '-') 
          ? _getNakshatraLordFromNakshatra(nak) 
          : rawNl;

      final isArudhaLagna = code.startsWith('AL') || code.startsWith('UL');
      final rowBg = isArudhaLagna ? (isDark ? const Color(0xFF4338CA).withValues(alpha: 0.15) : const Color(0xFFEEF2FF)) : Colors.transparent;

      processedArudhas.add({
        'idx': idx,
        'code': code,
        'name': name,
        'deg': deg,
        'sign': sign,
        'nak': nak,
        'pada': pada,
        'nl': nl,
        'rowBg': rowBg,
      });
    }

    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 10.h),
            child: Text(
              'Arudha Pada Positions (Jaimini Classical System)',
              style: GoogleFonts.outfit(fontSize: 12.5.sp, fontWeight: FontWeight.bold, color: const Color(0xFF4338CA)),
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // LEFT COLUMN (Sticky)
                  SizedBox(
                    width: 120.w,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Container(
                          height: 48.h,
                          color: isDark ? const Color(0xFF334155).withValues(alpha: 0.5) : const Color(0xFFF1F5F9),
                          padding: EdgeInsets.symmetric(horizontal: 10.w),
                          alignment: Alignment.centerLeft,
                          child: Text('Arudha Pada', style: GoogleFonts.outfit(fontSize: 12.5.sp, fontWeight: FontWeight.bold, color: isDark ? Colors.white70 : const Color(0xFF334155)), overflow: TextOverflow.ellipsis),
                        ),
                        Divider(height: 1.h),
                        ...processedArudhas.map((pp) {
                          final idx = pp['idx'];
                          return Column(
                            children: [
                              Container(
                                height: 56.h,
                                color: pp['rowBg'],
                                padding: EdgeInsets.symmetric(horizontal: 10.w),
                                alignment: Alignment.centerLeft,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text(pp['code'], style: GoogleFonts.outfit(fontSize: 13.sp, fontWeight: FontWeight.bold, color: const Color(0xFF4338CA))),
                                    if ((pp['name'] as String).isNotEmpty)
                                      Text(pp['name'], style: GoogleFonts.outfit(fontSize: 11.sp, color: isDark ? Colors.white54 : Colors.black54)),
                                  ],
                                ),
                              ),
                              if (idx < processedArudhas.length - 1)
                                Divider(height: 1.h, color: isDark ? Colors.white12 : Colors.grey.shade200),
                            ],
                          );
                        }),
                      ],
                    ),
                  ),
                  // RIGHT COLUMNS (Scrollable Horizontally)
                  Expanded(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      physics: const BouncingScrollPhysics(),
                      child: SizedBox(
                        width: 380.w,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Container(
                              height: 48.h,
                              color: isDark ? const Color(0xFF334155).withValues(alpha: 0.5) : const Color(0xFFF1F5F9),
                              padding: EdgeInsets.symmetric(horizontal: 10.w),
                              child: Row(
                                children: [
                                  Expanded(flex: 3, child: Align(alignment: Alignment.centerLeft, child: Text('Degree', style: GoogleFonts.outfit(fontSize: 12.5.sp, fontWeight: FontWeight.bold, color: isDark ? Colors.white70 : const Color(0xFF334155)), overflow: TextOverflow.ellipsis))),
                                  Expanded(flex: 3, child: Align(alignment: Alignment.centerLeft, child: Text('Rashi', style: GoogleFonts.outfit(fontSize: 12.5.sp, fontWeight: FontWeight.bold, color: isDark ? Colors.white70 : const Color(0xFF334155)), overflow: TextOverflow.ellipsis))),
                                  Expanded(flex: 3, child: Align(alignment: Alignment.centerLeft, child: Text('Nakshatra', style: GoogleFonts.outfit(fontSize: 12.5.sp, fontWeight: FontWeight.bold, color: isDark ? Colors.white70 : const Color(0xFF334155)), overflow: TextOverflow.ellipsis))),
                                  Expanded(flex: 2, child: Align(alignment: Alignment.centerLeft, child: Text('Pada', style: GoogleFonts.outfit(fontSize: 12.5.sp, fontWeight: FontWeight.bold, color: isDark ? Colors.white70 : const Color(0xFF334155)), overflow: TextOverflow.ellipsis))),
                                  Expanded(flex: 2, child: Align(alignment: Alignment.centerLeft, child: Text('Nakshatra Lord', style: GoogleFonts.outfit(fontSize: 12.5.sp, fontWeight: FontWeight.bold, color: isDark ? Colors.white70 : const Color(0xFF334155)), overflow: TextOverflow.ellipsis))),
                                ],
                              ),
                            ),
                            Divider(height: 1.h),
                            ...processedArudhas.map((pp) {
                              final idx = pp['idx'];
                              return Column(
                                children: [
                                  Container(
                                    height: 56.h,
                                    color: pp['rowBg'],
                                    padding: EdgeInsets.symmetric(horizontal: 10.w),
                                    child: Row(
                                      children: [
                                        Expanded(flex: 3, child: Align(alignment: Alignment.centerLeft, child: Text(pp['deg'], style: GoogleFonts.outfit(fontSize: 13.sp, fontWeight: FontWeight.w500), overflow: TextOverflow.ellipsis))),
                                        Expanded(flex: 3, child: Align(alignment: Alignment.centerLeft, child: Text(pp['sign'], style: GoogleFonts.outfit(fontSize: 13.sp, fontWeight: FontWeight.w500), overflow: TextOverflow.ellipsis))),
                                        Expanded(flex: 3, child: Align(alignment: Alignment.centerLeft, child: Text(pp['nak'], style: GoogleFonts.outfit(fontSize: 13.sp, fontWeight: FontWeight.w500), overflow: TextOverflow.ellipsis))),
                                        Expanded(flex: 2, child: Align(alignment: Alignment.centerLeft, child: Text(pp['pada'], style: GoogleFonts.outfit(fontSize: 13.sp, fontWeight: FontWeight.bold), overflow: TextOverflow.ellipsis))),
                                        Expanded(flex: 2, child: Align(alignment: Alignment.centerLeft, child: Text(pp['nl'], style: GoogleFonts.outfit(fontSize: 13.sp, fontWeight: FontWeight.bold, color: const Color(0xFF059669)), overflow: TextOverflow.ellipsis))),
                                      ],
                                    ),
                                  ),
                                  if (idx < processedArudhas.length - 1)
                                    Divider(height: 1.h, color: isDark ? Colors.white12 : Colors.grey.shade200),
                                ],
                              );
                            }),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // --- BOTTOM TAB 4: OTHERS (Special Lagnas & Chara Karakas) ---
  Widget _buildBottomOthersTable(bool isDark) {
    List<dynamic> specialLagnas = (_kundliData?['special_lagnas'] as List<dynamic>?) ?? [];
    if (_activeChartKey != 'D-1' && _activeChartKey != 'Bhava') {
      final divCharts = _kundliData?['divisional_charts'] as Map<String, dynamic>?;
      if (divCharts != null && divCharts.containsKey(_activeChartKey)) {
        specialLagnas = (divCharts[_activeChartKey]['special_lagnas'] as List<dynamic>?) ?? specialLagnas;
      }
    }

    final List<Map<String, dynamic>> processedLagnas = [];
    for (int idx = 0; idx < specialLagnas.length; idx++) {
      final s = specialLagnas[idx] as Map<String, dynamic>;
      final rawName = s['name']?.toString() ?? '';
      
      String code = rawName;
      String name = rawName;
      
      final codeMatch = RegExp(r'\((.*?)\)').firstMatch(rawName);
      if (codeMatch != null) {
        code = codeMatch.group(1) ?? name;
        name = rawName.split('(')[0].trim();
      } else {
        // Create an acronym if no code exists
        code = rawName.split(' ').map((e) => e.isNotEmpty ? e[0].toUpperCase() : '').join('');
        if (code.length > 3) code = code.substring(0, 3);
      }
      
      final sign = s['sign']?.toString() ?? '';
      final signDisplay = sign.split('(')[0].trim();
      final deg = s['degree_formatted']?.toString() ?? '';
      final nak = s['nakshatra']?.toString() ?? '';
      final pada = s['pada']?.toString() ?? '-';
      final nl = s['nakshatra_lord']?.toString() ?? '-';
      final nlCode = _getLordShortCode(nl);
      final significance = s['significance']?.toString() ?? '';
      final prediction = s['prediction']?.toString() ?? '';

      processedLagnas.add({
        'idx': idx,
        'code': code,
        'name': name,
        'deg': deg,
        'signDisplay': signDisplay,
        'nak': nak,
        'pada': pada,
        'nlCode': nlCode,
        'nl': nl,
        'significance': significance,
        'prediction': prediction,
      });
    }

    return ListView(
      physics: const BouncingScrollPhysics(),
      children: [
        Container(
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1E293B) : Colors.white,
            borderRadius: BorderRadius.circular(16.r),
            border: Border.all(color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 10.h),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        'Special Lagnas & Mathematical Sphutas (${_divisionalChartsInfo[_activeChartKey] ?? "Rashi (D-1)"})',
                        style: GoogleFonts.outfit(fontSize: 12.5.sp, fontWeight: FontWeight.bold, color: const Color(0xFF4338CA)),
                        overflow: TextOverflow.ellipsis,
                        maxLines: 1,
                      ),
                    ),
                    Text(
                      'Tap row for prediction',
                      style: GoogleFonts.outfit(fontSize: 10.sp, color: isDark ? Colors.white38 : Colors.black45),
                    ),
                  ],
                ),
              ),
              Container(height: 1, color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // FIXED LEFT COLUMN
                  Container(
                    width: 110.w, // Slightly smaller to fit content
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF1E293B) : Colors.white,
                      border: Border(right: BorderSide(color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0))),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Container(
                          height: 32.h,
                          alignment: Alignment.centerLeft,
                          color: isDark ? const Color(0xFF334155).withValues(alpha: 0.5) : const Color(0xFFF1F5F9),
                          padding: EdgeInsets.symmetric(horizontal: 10.w),
                          child: Text('Objects', style: GoogleFonts.outfit(fontSize: 11.5.sp, fontWeight: FontWeight.bold, color: isDark ? Colors.white70 : const Color(0xFF475569))),
                        ),
                        ...processedLagnas.map((s) {
                          final isEven = s['idx'] % 2 == 0;
                          return InkWell(
                            onTap: () => _showSpecialLagnaDetailSheet(s, isDark),
                            child: Container(
                              height: 38.h,
                              alignment: Alignment.centerLeft,
                              color: isEven ? Colors.transparent : (isDark ? Colors.white.withValues(alpha: 0.02) : const Color(0xFFF8FAFC)),
                              padding: EdgeInsets.symmetric(horizontal: 10.w),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(s['code'], style: GoogleFonts.outfit(fontSize: 12.sp, fontWeight: FontWeight.bold, color: const Color(0xFF4338CA))),
                                  SizedBox(height: 2.h),
                                  Text(s['name'], style: GoogleFonts.outfit(fontSize: 9.sp, color: isDark ? Colors.white60 : Colors.black54), maxLines: 1, overflow: TextOverflow.ellipsis),
                                ],
                              ),
                            ),
                          );
                        }),
                      ],
                    ),
                  ),
                  // SCROLLABLE RIGHT COLUMNS
                  Expanded(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      physics: const BouncingScrollPhysics(),
                      child: SizedBox(
                        width: 320.w, // Added width for Nakshatra Lord
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Container(
                              height: 32.h,
                              color: isDark ? const Color(0xFF334155).withValues(alpha: 0.5) : const Color(0xFFF1F5F9),
                              padding: EdgeInsets.symmetric(horizontal: 10.w),
                              child: Row(
                                children: [
                                  Expanded(flex: 3, child: Text('Degree', style: GoogleFonts.outfit(fontSize: 11.5.sp, fontWeight: FontWeight.bold, color: isDark ? Colors.white70 : const Color(0xFF475569)))),
                                  Expanded(flex: 3, child: Text('Rashi', style: GoogleFonts.outfit(fontSize: 11.5.sp, fontWeight: FontWeight.bold, color: isDark ? Colors.white70 : const Color(0xFF475569)))),
                                  Expanded(flex: 4, child: Text('Nakshatra', style: GoogleFonts.outfit(fontSize: 11.5.sp, fontWeight: FontWeight.bold, color: isDark ? Colors.white70 : const Color(0xFF475569)))),
                                  Expanded(flex: 2, child: Text('Pada', style: GoogleFonts.outfit(fontSize: 11.5.sp, fontWeight: FontWeight.bold, color: isDark ? Colors.white70 : const Color(0xFF475569)), textAlign: TextAlign.center)),
                                  Expanded(flex: 3, child: Text('Lord', style: GoogleFonts.outfit(fontSize: 11.5.sp, fontWeight: FontWeight.bold, color: isDark ? Colors.white70 : const Color(0xFF475569)), textAlign: TextAlign.center)),
                                ],
                              ),
                            ),
                            ...processedLagnas.map((s) {
                              final isEven = s['idx'] % 2 == 0;
                              return InkWell(
                                onTap: () => _showSpecialLagnaDetailSheet(s, isDark),
                                child: Container(
                                  height: 38.h,
                                  color: isEven ? Colors.transparent : (isDark ? Colors.white.withValues(alpha: 0.02) : const Color(0xFFF8FAFC)),
                                  padding: EdgeInsets.symmetric(horizontal: 10.w),
                                  child: Row(
                                    children: [
                                      Expanded(flex: 3, child: Text(s['deg'], style: GoogleFonts.outfit(fontSize: 11.5.sp, fontWeight: FontWeight.w500))),
                                      Expanded(flex: 3, child: Text(s['signDisplay'], style: GoogleFonts.outfit(fontSize: 11.5.sp, fontWeight: FontWeight.w500, color: isDark ? Colors.white : const Color(0xFF0F172A)))),
                                      Expanded(flex: 4, child: Text(s['nak'], style: GoogleFonts.outfit(fontSize: 11.5.sp, fontWeight: FontWeight.w500, color: isDark ? Colors.white70 : const Color(0xFF334155)))),
                                      Expanded(flex: 2, child: Text(s['pada'], style: GoogleFonts.outfit(fontSize: 11.5.sp, fontWeight: FontWeight.w600), textAlign: TextAlign.center)),
                                      Expanded(flex: 3, child: Text(s['nlCode'], style: GoogleFonts.outfit(fontSize: 11.5.sp, fontWeight: FontWeight.w600, color: isDark ? Colors.white70 : const Color(0xFF334155)), textAlign: TextAlign.center)),
                                    ],
                                  ),
                                ),
                              );
                            }),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        SizedBox(height: 24.h),
      ],
    );
  }

  void _showSpecialLagnaDetailSheet(Map<String, dynamic> s, bool isDark) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) {
        final code = s['code']?.toString() ?? '';
        final name = s['name']?.toString() ?? '';
        final deg = s['deg']?.toString() ?? '-';
        final sign = s['signDisplay']?.toString() ?? '-';
        final nak = s['nak']?.toString() ?? '-';
        final pada = s['pada']?.toString() ?? '-';
        final lord = s['nl']?.toString() ?? '-';
        final significance = s['significance']?.toString() ?? '';
        final prediction = s['prediction']?.toString() ?? '';

        return Container(
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF0F172A) : Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24.r)),
            border: Border.all(color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.3),
                blurRadius: 20,
                offset: const Offset(0, -4),
              ),
            ],
          ),
          padding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 16.h),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 44.w,
                  height: 4.h,
                  decoration: BoxDecoration(
                    color: isDark ? Colors.white24 : Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(2.r),
                  ),
                ),
              ),
              SizedBox(height: 16.h),
              Row(
                children: [
                  Container(
                    padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 6.h),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF4338CA), Color(0xFF6366F1)],
                      ),
                      borderRadius: BorderRadius.circular(10.r),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF4338CA).withValues(alpha: 0.3),
                          blurRadius: 6,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Text(
                      code,
                      style: GoogleFonts.outfit(
                        fontSize: 14.sp,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  SizedBox(width: 12.w),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name,
                          style: GoogleFonts.outfit(
                            fontSize: 16.sp,
                            fontWeight: FontWeight.bold,
                            color: isDark ? Colors.white : const Color(0xFF1E293B),
                          ),
                        ),
                        Text(
                          'Classical Vedic Sphuta & Mathematical Lagna',
                          style: GoogleFonts.outfit(
                            fontSize: 11.sp,
                            color: isDark ? Colors.white54 : Colors.black54,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: Icon(Icons.close_rounded, color: isDark ? Colors.white70 : Colors.black54),
                    onPressed: () => Navigator.of(ctx).pop(),
                  ),
                ],
              ),
              SizedBox(height: 16.h),
              Container(
                padding: EdgeInsets.all(12.w),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(14.r),
                  border: Border.all(color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: _buildSphutaInfoCell('Degree', deg, Icons.navigation_rounded, isDark),
                    ),
                    Container(width: 1, height: 36.h, color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
                    Expanded(
                      child: _buildSphutaInfoCell('Rashi', sign, Icons.star_border_rounded, isDark),
                    ),
                    Container(width: 1, height: 36.h, color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
                    Expanded(
                      child: _buildSphutaInfoCell('Nakshatra', '$nak ($pada)', Icons.flare_rounded, isDark),
                    ),
                    Container(width: 1, height: 36.h, color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
                    Expanded(
                      child: _buildSphutaInfoCell('Lord', lord, Icons.person_outline_rounded, isDark),
                    ),
                  ],
                ),
              ),
              if (significance.isNotEmpty) ...[
                SizedBox(height: 14.h),
                Text(
                  'Astrological Significance',
                  style: GoogleFonts.outfit(
                    fontSize: 12.5.sp,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFF4338CA),
                  ),
                ),
                SizedBox(height: 4.h),
                Text(
                  significance,
                  style: GoogleFonts.outfit(
                    fontSize: 12.sp,
                    color: isDark ? Colors.white70 : const Color(0xFF334155),
                    height: 1.4,
                  ),
                ),
              ],
              if (prediction.isNotEmpty) ...[
                SizedBox(height: 14.h),
                Container(
                  padding: EdgeInsets.all(12.w),
                  decoration: BoxDecoration(
                    color: const Color(0xFF4338CA).withValues(alpha: isDark ? 0.15 : 0.06),
                    borderRadius: BorderRadius.circular(12.r),
                    border: Border.all(color: const Color(0xFF4338CA).withValues(alpha: 0.25)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.auto_awesome_rounded, size: 14.sp, color: const Color(0xFF4338CA)),
                          SizedBox(width: 6.w),
                          Text(
                            'Personalized Chart Prediction',
                            style: GoogleFonts.outfit(
                              fontSize: 12.sp,
                              fontWeight: FontWeight.bold,
                              color: const Color(0xFF4338CA),
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: 6.h),
                      Text(
                        prediction,
                        style: GoogleFonts.outfit(
                          fontSize: 12.5.sp,
                          fontWeight: FontWeight.w500,
                          color: isDark ? Colors.white : const Color(0xFF1E293B),
                          height: 1.45,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              SizedBox(height: 12.h),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.verified_rounded, size: 13.sp, color: const Color(0xFF10B981)),
                  SizedBox(width: 6.w),
                  Text(
                    'Precision Astronomical Ephemeris & Parashari Calculation',
                    style: GoogleFonts.outfit(
                      fontSize: 10.5.sp,
                      color: isDark ? Colors.white38 : Colors.black45,
                    ),
                  ),
                ],
              ),
              SizedBox(height: 8.h),
            ],
          ),
        );
      },
    );
  }

  Widget _buildSphutaInfoCell(String label, String value, IconData icon, bool isDark) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 4.w),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 10.sp, color: isDark ? Colors.white54 : const Color(0xFF64748B)),
              SizedBox(width: 3.w),
              Text(
                label,
                style: GoogleFonts.outfit(fontSize: 10.sp, color: isDark ? Colors.white54 : const Color(0xFF64748B)),
              ),
            ],
          ),
          SizedBox(height: 3.h),
          Text(
            value,
            style: GoogleFonts.outfit(
              fontSize: 11.sp,
              fontWeight: FontWeight.bold,
              color: isDark ? Colors.white : const Color(0xFF1E293B),
            ),
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _buildTableHeader(List<String> headers, bool isDark) {
    return Container(
      color: isDark ? const Color(0xFF334155).withValues(alpha: 0.5) : const Color(0xFFF1F5F9),
      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 8.h),
      child: Row(
        children: headers.map((header) {
          return Expanded(
            flex: 1,
            child: Text(header, style: GoogleFonts.outfit(fontSize: 12.5.sp, fontWeight: FontWeight.bold, color: isDark ? Colors.white70 : const Color(0xFF334155))),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildPlanetCard(String title, String house, String deg, String sign,
      String nak, String pada, String nakLord, bool isDark,
      {bool isLagna = false, required String kpLords, String? kpSignificators, required String dignity, String? planetCode, required Color color}) {
    return Container(
      margin: EdgeInsets.only(bottom: 12.h),
      padding: EdgeInsets.all(14.w),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(18.r),
        border: Border.all(color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 4.w,
                height: 40.h,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(4.r),
                ),
              ),
              SizedBox(width: 12.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          title,
                          style: GoogleFonts.outfit(
                            fontWeight: FontWeight.bold,
                            fontSize: 15.sp,
                            color: isDark ? Colors.white : const Color(0xFF334155),
                          ),
                        ),
                        if (planetCode != null && planetCode.isNotEmpty) ...[
                          SizedBox(width: 6.w),
                          Container(
                            padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 2.h),
                            decoration: BoxDecoration(
                              color: color.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(6.r),
                            ),
                            child: Text(
                              planetCode,
                              style: GoogleFonts.outfit(
                                fontSize: 10.sp,
                                fontWeight: FontWeight.bold,
                                color: color,
                              ),
                            ),
                          ),
                        ]
                      ],
                    ),
                    SizedBox(height: 4.h),
                    Text(
                      '$sign • House $house • $deg',
                      style: GoogleFonts.outfit(
                        fontWeight: FontWeight.w600,
                        fontSize: 13.sp,
                        color: color,
                      ),
                    ),
                    SizedBox(height: 2.h),
                    Text(
                      '$nak Pada $pada (Lord: $nakLord)',
                      style: GoogleFonts.outfit(
                        fontSize: 12.sp,
                        color: isDark ? Colors.white60 : Colors.black54,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 6.h),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10.r),
                ),
                child: Text(
                  dignity.split(' ')[0],
                  style: GoogleFonts.outfit(
                    color: color,
                    fontWeight: FontWeight.bold,
                    fontSize: 11.5.sp,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: 12.h),
          Text(
            kpLords,
            style: GoogleFonts.outfit(
              fontSize: 12.sp,
              fontWeight: FontWeight.bold,
              color: const Color(0xFF4338CA),
            ),
          ),
          if (kpSignificators != null) ...[
            SizedBox(height: 4.h),
            Text(
              kpSignificators,
              style: GoogleFonts.outfit(
                fontSize: 11.sp,
                fontWeight: FontWeight.w500,
                color: const Color(0xFF059669),
              ),
            ),
          ],
        ],
      ),
    );
  }

  // =========================================================================
  // TAB 2: PLANETS & KP LORDS TAB
  // =========================================================================
  Widget _buildLalKitabTab(BuildContext context, bool isDark) {
    if (_lalKitabData == null) {
      return const Center(child: CircularProgressIndicator(color: Color(0xFF4338CA)));
    }

    final planets = _lalKitabData!['planets'] as List<dynamic>? ?? [];
    final houses = _lalKitabData!['houses'] as List<dynamic>? ?? [];
    final dasha35 = _lalKitabData!['dasha_35_years'] as Map<String, dynamic>? ?? {};
    final defaultVarshphal = _lalKitabData!['varshphal'] as Map<String, dynamic>? ?? {};
    final varshphals = _lalKitabData!['varshphals'] as Map<String, dynamic>? ?? {};
    final availableYears = _lalKitabData!['available_varshphal_years'] as List<dynamic>? ?? [];

    final int defaultYear = (defaultVarshphal['target_year'] as num?)?.toInt() ?? DateTime.now().year;
    final int activeYear = _selectedVarshphalYear ?? defaultYear;
    final Map<String, dynamic> activeVarshphal = (varshphals[activeYear.toString()] as Map<String, dynamic>?) ?? defaultVarshphal;

    return ListView(
      padding: EdgeInsets.all(16.w),
      physics: const BouncingScrollPhysics(),
      children: [
        // Top Sub-Tab Navigation Bar
        Container(
          margin: EdgeInsets.only(bottom: 16.h),
          padding: EdgeInsets.all(4.w),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
            borderRadius: BorderRadius.circular(12.r),
            border: Border.all(color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
          ),
          child: Row(
            children: [
              _buildLkSubTabButton(0, 'Teva (Natal)', Icons.auto_awesome, isDark),
              _buildLkSubTabButton(1, 'Varshphal', Icons.calendar_today, isDark),
              _buildLkSubTabButton(2, '35-Yr Dasha', Icons.timeline, isDark),
            ],
          ),
        ),

        // Sub-Tab Content
        if (_lalKitabSubTabIndex == 0)
          _buildLalKitabTevaSubTab(context, isDark, planets, houses)
        else if (_lalKitabSubTabIndex == 1)
          _buildLalKitabVarshphalSubTab(context, isDark, activeVarshphal, availableYears, activeYear, defaultYear)
        else
          _buildLalKitabDashaSubTab(context, isDark, dasha35),
      ],
    );
  }

  Widget _buildLkSubTabButton(int index, String label, IconData icon, bool isDark) {
    final isSelected = _lalKitabSubTabIndex == index;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _lalKitabSubTabIndex = index),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: EdgeInsets.symmetric(vertical: 8.h),
          decoration: BoxDecoration(
            color: isSelected ? const Color(0xFF040133) : Colors.transparent,
            borderRadius: BorderRadius.circular(8.r),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: const Color(0xFF040133).withValues(alpha: 0.3),
                      blurRadius: 4,
                      offset: const Offset(0, 2),
                    )
                  ]
                : null,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 14.sp,
                color: isSelected ? Colors.white : (isDark ? Colors.white60 : const Color(0xFF64748B)),
              ),
              SizedBox(width: 5.w),
              Flexible(
                child: Text(
                  label,
                  style: GoogleFonts.outfit(
                    fontSize: 12.sp,
                    fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                    color: isSelected ? Colors.white : (isDark ? Colors.white70 : const Color(0xFF475569)),
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // =========================================================================
  // SUB-TAB 0: LAL KITAB TEVA (NATAL CHART & REMEDIES)
  // =========================================================================
  Widget _buildLalKitabTevaSubTab(BuildContext context, bool isDark, List<dynamic> planets, List<dynamic> houses) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 1. Lal Kitab Chart Box
        Container(
          padding: EdgeInsets.all(16.w),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1E293B) : Colors.white,
            borderRadius: BorderRadius.circular(16.r),
            border: Border.all(color: const Color(0xFF4338CA).withValues(alpha: 0.3)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.05),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.stars, color: Color(0xFFD97706), size: 18),
                  SizedBox(width: 6.w),
                  Text(
                    'Lal Kitab Natal Chart (Teva)',
                    style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 16.sp, color: isDark ? Colors.white : const Color(0xFF040133)),
                  ),
                ],
              ),
              SizedBox(height: 6.h),
              Container(
                padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 3.h),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF334155).withValues(alpha: 0.5) : const Color(0xFFEEF2FF),
                  borderRadius: BorderRadius.circular(12.r),
                  border: Border.all(color: const Color(0xFF4338CA).withValues(alpha: 0.2)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.tune_rounded, size: 12.sp, color: const Color(0xFF4338CA)),
                    SizedBox(width: 4.w),
                    Text(
                      'Ayanamsa: ${_getAyanamsaDisplayName(_selectedAyanamsa)}${_ayanamsaDegrees[_selectedAyanamsa] != null && _ayanamsaDegrees[_selectedAyanamsa] != 0.0 ? ' • ${_formatAyanamsaDMS(_ayanamsaDegrees[_selectedAyanamsa]!)}' : ''}',
                      style: GoogleFonts.outfit(
                        fontSize: 11.sp,
                        fontWeight: FontWeight.w600,
                        color: isDark ? const Color(0xFF818CF8) : const Color(0xFF4338CA),
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(height: 12.h),
              KundliInteractiveChart(
                chartStyle: _currentChartStyle,
                isDark: isDark,
                chartTypeKey: 'LalKitab',
                showUpagrahas: false,
                showDegrees: _showDegreesOnChart,
                kundliData: _lalKitabData,
              ),
            ],
          ),
        ),
        SizedBox(height: 24.h),

        // 2. Header and Table/Card toggle
        Row(
          children: [
            Expanded(
              child: Text(
                'Lal Kitab Houses & Remedies',
                style: GoogleFonts.outfit(
                  fontSize: 16.sp,
                  fontWeight: FontWeight.bold,
                  color: isDark ? Colors.white : const Color(0xFF1E293B),
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            SizedBox(width: 8.w),
            InkWell(
              onTap: () => setState(() => _isLalKitabTableViewMode = !_isLalKitabTableViewMode),
              borderRadius: BorderRadius.circular(8.r),
              child: Container(
                padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 5.h),
                decoration: BoxDecoration(
                  color: const Color(0xFF0284C7).withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8.r),
                  border: Border.all(color: const Color(0xFF0284C7).withValues(alpha: 0.2)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      _isLalKitabTableViewMode ? Icons.grid_view_rounded : Icons.table_chart_rounded,
                      size: 13.sp,
                      color: const Color(0xFF0284C7),
                    ),
                    SizedBox(width: 4.w),
                    Text(
                      _isLalKitabTableViewMode ? 'Card' : 'Table',
                      style: GoogleFonts.outfit(fontSize: 11.sp, fontWeight: FontWeight.bold, color: const Color(0xFF0284C7)),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        SizedBox(height: 14.h),

        // 3. Table or Card list
        if (_isLalKitabTableViewMode)
          _buildLkPlanetsTable(isDark, planets)
        else
          ...planets.map((p) => _buildLkPlanetCard(p as Map<String, dynamic>, isDark)),
      ],
    );
  }

  // =========================================================================
  // SUB-TAB 1: LAL KITAB VARSHPHAL (YEARLY CHART & 12-MONTH PROGRESSION)
  // =========================================================================
  Widget _buildLalKitabVarshphalSubTab(
    BuildContext context,
    bool isDark,
    Map<String, dynamic> varshphal,
    List<dynamic> availableYears,
    int activeYear,
    int defaultYear,
  ) {
    final planets = varshphal['planets'] as List<dynamic>? ?? [];
    final monthly = varshphal['monthly_timeline'] as List<dynamic>? ?? [];
    final completedAge = varshphal['completed_age'] ?? (activeYear - (_lalKitabData!['date_of_birth'] != null ? DateTime.tryParse(_lalKitabData!['date_of_birth'].toString())?.year ?? activeYear : activeYear));
    final runningYear = varshphal['running_year'] ?? (completedAge + 1);
    final yearLord = varshphal['year_lord']?.toString() ?? 'Mars';
    final startDate = varshphal['start_date']?.toString() ?? '';
    final endDate = varshphal['end_date']?.toString() ?? '';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 1. Year Control & Summary Card
        Container(
          padding: EdgeInsets.all(16.w),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: isDark
                  ? [const Color(0xFF040133), const Color(0xFF1E1B4B)]
                  : [const Color(0xFF040133), const Color(0xFF312E81)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(16.r),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF040133).withValues(alpha: 0.3),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            children: [
              // Navigation Stepper Row
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                    icon: const Icon(Icons.arrow_back_ios_rounded, color: Colors.white, size: 18),
                    onPressed: () {
                      setState(() {
                        _selectedVarshphalYear = activeYear - 1;
                      });
                    },
                    tooltip: 'Previous Year',
                  ),
                  Column(
                    children: [
                      Text(
                        'Varshphal $activeYear',
                        style: GoogleFonts.outfit(
                          fontSize: 20.sp,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                      SizedBox(height: 2.h),
                      Text(
                        'Age: $completedAge Yrs • Running ${runningYear}th Year',
                        style: GoogleFonts.outfit(
                          fontSize: 12.sp,
                          fontWeight: FontWeight.w500,
                          color: Colors.white70,
                        ),
                      ),
                    ],
                  ),
                  IconButton(
                    icon: const Icon(Icons.arrow_forward_ios_rounded, color: Colors.white, size: 18),
                    onPressed: () {
                      setState(() {
                        _selectedVarshphalYear = activeYear + 1;
                      });
                    },
                    tooltip: 'Next Year',
                  ),
                ],
              ),
              Divider(height: 20.h, color: Colors.white24),

              // Badges Row: Date span + Year Lord + Reset to Current
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  if (startDate.isNotEmpty && endDate.isNotEmpty)
                    Flexible(
                      child: Container(
                        padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(8.r),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.date_range, color: Colors.amberAccent, size: 13),
                            SizedBox(width: 4.w),
                            Flexible(
                              child: Text(
                                '$startDate - $endDate',
                                style: GoogleFonts.outfit(fontSize: 11.sp, color: Colors.white, fontWeight: FontWeight.w500),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  SizedBox(width: 8.w),
                  Container(
                    padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
                    decoration: BoxDecoration(
                      color: const Color(0xFFD97706).withValues(alpha: 0.85),
                      borderRadius: BorderRadius.circular(8.r),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.shield, color: Colors.white, size: 13),
                        SizedBox(width: 4.w),
                        Text(
                          'Year Lord: $yearLord',
                          style: GoogleFonts.outfit(fontSize: 11.sp, fontWeight: FontWeight.bold, color: Colors.white),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (activeYear != defaultYear) ...[
                SizedBox(height: 10.h),
                InkWell(
                  onTap: () => setState(() => _selectedVarshphalYear = defaultYear),
                  child: Container(
                    padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(12.r),
                    ),
                    child: Text(
                      'Back to Current Year ($defaultYear)',
                      style: GoogleFonts.outfit(fontSize: 11.sp, color: Colors.white, fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        SizedBox(height: 20.h),

        // 2. Interactive Varshphal Chart
        Container(
          padding: EdgeInsets.all(16.w),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1E293B) : Colors.white,
            borderRadius: BorderRadius.circular(16.r),
            border: Border.all(color: const Color(0xFF040133).withValues(alpha: 0.3)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.05),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.wb_sunny_rounded, color: Color(0xFFD97706), size: 18),
                  SizedBox(width: 6.w),
                  Text(
                    'Lal Kitab Varshphal Chart ($activeYear)',
                    style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 16.sp, color: isDark ? Colors.white : const Color(0xFF040133)),
                  ),
                ],
              ),
              SizedBox(height: 4.h),
              Text(
                'Annual progressed placements (Fixed Aries Kala Purusha) • ${_getAyanamsaDisplayName(_selectedAyanamsa)}',
                style: GoogleFonts.outfit(fontSize: 11.sp, color: isDark ? Colors.white60 : Colors.black54),
              ),
              SizedBox(height: 14.h),
              KundliInteractiveChart(
                chartStyle: _currentChartStyle,
                isDark: isDark,
                chartTypeKey: 'LalKitab',
                showUpagrahas: false,
                showDegrees: _showDegreesOnChart,
                kundliData: varshphal,
              ),
            ],
          ),
        ),
        SizedBox(height: 24.h),

        // 3. 12-Month Progression (Maasik Kundli Timeline)
        if (monthly.isNotEmpty) ...[
          Row(
            children: [
              Icon(Icons.calendar_month, color: const Color(0xFF0284C7), size: 18.sp),
              SizedBox(width: 8.w),
              Text(
                '12-Month Progression (Maasik Kundli)',
                style: GoogleFonts.outfit(
                  fontSize: 17.sp,
                  fontWeight: FontWeight.bold,
                  color: isDark ? Colors.white : const Color(0xFF1E293B),
                ),
              ),
            ],
          ),
          SizedBox(height: 4.h),
          Text(
            'Each month activates a progressive house from the birthday onwards',
            style: GoogleFonts.outfit(fontSize: 11.5.sp, color: isDark ? Colors.white60 : Colors.black54),
          ),
          SizedBox(height: 12.h),

          // Horizontal scroll of months
          SizedBox(
            height: 148.h,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              itemCount: monthly.length,
              separatorBuilder: (ctx, idx) => SizedBox(width: 10.w),
              itemBuilder: (ctx, idx) {
                final m = monthly[idx] as Map<String, dynamic>;
                final mNum = m['month_number'] ?? (idx + 1);
                final house = m['house'] ?? (idx + 1);
                final sign = m['sign']?.toString() ?? '';
                final mStart = m['start_date']?.toString() ?? '';
                final mEnd = m['end_date']?.toString() ?? '';
                final isCurr = m['is_current'] == true;
                final mPlanets = (m['planets_active'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? [];
                final significance = m['significance']?.toString() ?? '';

                return Container(
                  width: 180.w,
                  padding: EdgeInsets.all(12.w),
                  decoration: BoxDecoration(
                    color: isCurr
                        ? const Color(0xFF040133)
                        : (isDark ? const Color(0xFF1E293B) : Colors.white),
                    borderRadius: BorderRadius.circular(14.r),
                    border: Border.all(
                      color: isCurr
                          ? const Color(0xFFD97706)
                          : (isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
                      width: isCurr ? 2 : 1,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.04),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Container(
                            padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 2.h),
                            decoration: BoxDecoration(
                              color: isCurr ? const Color(0xFFD97706) : const Color(0xFF0284C7).withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(6.r),
                            ),
                            child: Text(
                              'Month $mNum',
                              style: GoogleFonts.outfit(
                                fontSize: 10.sp,
                                fontWeight: FontWeight.bold,
                                color: isCurr ? Colors.white : const Color(0xFF0284C7),
                              ),
                            ),
                          ),
                          if (isCurr)
                            Container(
                              padding: EdgeInsets.symmetric(horizontal: 5.w, vertical: 2.h),
                              decoration: BoxDecoration(
                                color: const Color(0xFF059669),
                                borderRadius: BorderRadius.circular(4.r),
                              ),
                              child: Text(
                                'ACTIVE NOW',
                                style: GoogleFonts.outfit(fontSize: 8.sp, fontWeight: FontWeight.bold, color: Colors.white),
                              ),
                            ),
                        ],
                      ),
                      Text(
                        'House $house ($sign)',
                        style: GoogleFonts.outfit(
                          fontSize: 13.sp,
                          fontWeight: FontWeight.bold,
                          color: isCurr ? Colors.white : (isDark ? Colors.white : const Color(0xFF1E293B)),
                        ),
                      ),
                      Text(
                        '$mStart - $mEnd',
                        style: GoogleFonts.outfit(
                          fontSize: 10.sp,
                          color: isCurr ? Colors.white70 : (isDark ? Colors.white60 : Colors.black54),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        significance,
                        style: GoogleFonts.outfit(
                          fontSize: 10.sp,
                          color: isCurr ? Colors.white60 : Colors.black45,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Row(
                        children: [
                          Icon(Icons.bubble_chart, size: 12.sp, color: isCurr ? Colors.amberAccent : const Color(0xFFD97706)),
                          SizedBox(width: 4.w),
                          Expanded(
                            child: Text(
                              mPlanets.isNotEmpty ? mPlanets.join(', ') : 'House Lord Active',
                              style: GoogleFonts.outfit(
                                fontSize: 11.sp,
                                fontWeight: FontWeight.w600,
                                color: isCurr ? Colors.amberAccent : const Color(0xFFD97706),
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
          SizedBox(height: 24.h),
        ],

        // 4. Annual Planetary Placements & Varshphal Remedies Header
        Row(
          children: [
            Expanded(
              child: Text(
                'Varshphal Placements & Remedies',
                style: GoogleFonts.outfit(
                  fontSize: 16.sp,
                  fontWeight: FontWeight.bold,
                  color: isDark ? Colors.white : const Color(0xFF1E293B),
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            SizedBox(width: 8.w),
            InkWell(
              onTap: () => setState(() => _isVarshphalTableViewMode = !_isVarshphalTableViewMode),
              borderRadius: BorderRadius.circular(8.r),
              child: Container(
                padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 5.h),
                decoration: BoxDecoration(
                  color: const Color(0xFF040133).withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8.r),
                  border: Border.all(color: const Color(0xFF040133).withValues(alpha: 0.2)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      _isVarshphalTableViewMode ? Icons.grid_view_rounded : Icons.table_chart_rounded,
                      size: 13.sp,
                      color: const Color(0xFF040133),
                    ),
                    SizedBox(width: 4.w),
                    Text(
                      _isVarshphalTableViewMode ? 'Card' : 'Table',
                      style: GoogleFonts.outfit(fontSize: 11.sp, fontWeight: FontWeight.bold, color: const Color(0xFF040133)),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        SizedBox(height: 14.h),

        if (_isVarshphalTableViewMode)
          _buildVarshphalPlanetsTable(isDark, planets)
        else
          ...planets.map((p) => _buildVarshphalPlanetCard(p as Map<String, dynamic>, isDark)),
      ],
    );
  }

  // =========================================================================
  // SUB-TAB 2: LAL KITAB 35-YEAR DASHA CYCLE (35 SAALA CHAKKAR)
  // =========================================================================
  Widget _buildLalKitabDashaSubTab(BuildContext context, bool isDark, Map<String, dynamic> dasha35) {
    final currentDasha = dasha35['current_dasha'] as Map<String, dynamic>? ?? {};
    final cycles = dasha35['cycles'] as List<dynamic>? ?? [];

    final activeCycleIndex = _selectedDashaCycleIndex.clamp(0, cycles.isEmpty ? 0 : cycles.length - 1);
    final activeCycle = (cycles.isNotEmpty ? cycles[activeCycleIndex] : {}) as Map<String, dynamic>;
    final mahadashas = activeCycle['mahadashas'] as List<dynamic>? ?? [];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 1. Current Running Dasha Spotlight Card
        if (currentDasha.isNotEmpty)
          Container(
            padding: EdgeInsets.all(16.w),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: isDark
                    ? [const Color(0xFF040133), const Color(0xFF1E1B4B)]
                    : [const Color(0xFF040133), const Color(0xFF312E81)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(16.r),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF040133).withValues(alpha: 0.35),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.flash_on, color: Colors.amberAccent, size: 16),
                    SizedBox(width: 4.w),
                    Expanded(
                      child: Text(
                        'CURRENT RUNNING DASHA',
                        style: GoogleFonts.outfit(
                          fontSize: 11.sp,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.5,
                          color: Colors.amberAccent,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    SizedBox(width: 6.w),
                    Container(
                      padding: EdgeInsets.symmetric(horizontal: 7.w, vertical: 3.h),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(12.r),
                      ),
                      child: Text(
                        currentDasha['cycle_name']?.toString() ?? 'Cycle 1',
                        style: GoogleFonts.outfit(fontSize: 9.5.sp, color: Colors.white, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 14.h),

                Row(
                  children: [
                    // Major Planet (Mahadasha)
                    Expanded(
                      child: Container(
                        padding: EdgeInsets.all(12.w),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(12.r),
                          border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Major Period (Mahadasha)',
                              style: GoogleFonts.outfit(fontSize: 10.5.sp, color: Colors.white70),
                            ),
                            SizedBox(height: 4.h),
                            Text(
                              '${currentDasha['mahadasha_planet'] ?? '-'}',
                              style: GoogleFonts.outfit(
                                fontSize: 18.sp,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                            SizedBox(height: 4.h),
                            Text(
                              '${currentDasha['mahadasha_start']} - ${currentDasha['mahadasha_end']}',
                              style: GoogleFonts.outfit(fontSize: 10.sp, color: Colors.white60),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              '${currentDasha['mahadasha_years']} Years Span',
                              style: GoogleFonts.outfit(fontSize: 10.sp, color: Colors.amberAccent, fontWeight: FontWeight.w600),
                            ),
                          ],
                        ),
                      ),
                    ),
                    SizedBox(width: 10.w),

                    // Sub Period (Antardasha)
                    Expanded(
                      child: Container(
                        padding: EdgeInsets.all(12.w),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(12.r),
                          border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Sub Period (Antardasha)',
                              style: GoogleFonts.outfit(fontSize: 10.5.sp, color: Colors.white70),
                            ),
                            SizedBox(height: 4.h),
                            Text(
                              '${currentDasha['antardasha_planet'] ?? '-'}',
                              style: GoogleFonts.outfit(
                                fontSize: 18.sp,
                                fontWeight: FontWeight.bold,
                                color: Colors.amberAccent,
                              ),
                            ),
                            SizedBox(height: 4.h),
                            Text(
                              '${currentDasha['antardasha_start']} - ${currentDasha['antardasha_end']}',
                              style: GoogleFonts.outfit(fontSize: 10.sp, color: Colors.white60),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              '${currentDasha['antardasha_months']} Months',
                              style: GoogleFonts.outfit(fontSize: 10.sp, color: Colors.white70, fontWeight: FontWeight.w600),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        SizedBox(height: 20.h),

        // 2. Cycle Selection Segment
        Text(
          'Lal Kitab 35-Year Cycles (35 Saala Chakkar)',
          style: GoogleFonts.outfit(
            fontSize: 17.sp,
            fontWeight: FontWeight.bold,
            color: isDark ? Colors.white : const Color(0xFF1E293B),
          ),
        ),
        SizedBox(height: 4.h),
        Text(
          'Repeating 35-year planetary progression sequence',
          style: GoogleFonts.outfit(fontSize: 11.5.sp, color: isDark ? Colors.white60 : Colors.black54),
        ),
        SizedBox(height: 12.h),

        // Cycle Buttons (Premium 2-Line Segmented Cards)
        Row(
          children: List.generate(cycles.length, (idx) {
            final isSelected = activeCycleIndex == idx;
            final cycleNumber = idx + 1;
            final isRunningCycle = (currentDasha['cycle'] as num?)?.toInt() == cycleNumber;

            String ageSpanText = 'Age 0–35';
            if (cycleNumber == 2) ageSpanText = 'Age 35–70';
            if (cycleNumber == 3) ageSpanText = 'Age 70–105';

            return Expanded(
              child: GestureDetector(
                onTap: () => setState(() => _selectedDashaCycleIndex = idx),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  margin: EdgeInsets.symmetric(horizontal: 4.w),
                  height: 56.h,
                  decoration: BoxDecoration(
                    gradient: isSelected
                        ? const LinearGradient(
                            colors: [Color(0xFF040133), Color(0xFF1E1B4B)],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          )
                        : null,
                    color: isSelected
                        ? null
                        : (isDark ? const Color(0xFF1E293B) : Colors.white),
                    borderRadius: BorderRadius.circular(12.r),
                    border: Border.all(
                      color: isSelected
                          ? const Color(0xFF040133)
                          : (isRunningCycle
                              ? const Color(0xFFD97706).withValues(alpha: 0.6)
                              : (isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0))),
                      width: isSelected || isRunningCycle ? 1.5 : 1.0,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: isSelected
                            ? const Color(0xFF040133).withValues(alpha: 0.3)
                            : Colors.black.withValues(alpha: isDark ? 0.15 : 0.03),
                        blurRadius: isSelected ? 6 : 3,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (isRunningCycle) ...[
                            Container(
                              width: 6.r,
                              height: 6.r,
                              decoration: const BoxDecoration(
                                color: Color(0xFFD97706),
                                shape: BoxShape.circle,
                              ),
                            ),
                            SizedBox(width: 4.w),
                          ],
                          Text(
                            'Cycle $cycleNumber',
                            style: GoogleFonts.outfit(
                              fontSize: 13.sp,
                              fontWeight: FontWeight.bold,
                              color: isSelected
                                  ? Colors.white
                                  : (isDark ? Colors.white : const Color(0xFF1E293B)),
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: 2.h),
                      Text(
                        ageSpanText,
                        style: GoogleFonts.outfit(
                          fontSize: 10.5.sp,
                          fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                          color: isSelected
                              ? Colors.amberAccent
                              : (isRunningCycle
                                  ? const Color(0xFFD97706)
                                  : (isDark ? Colors.white60 : const Color(0xFF64748B))),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
        ),
        SizedBox(height: 16.h),

        // 3. Mahadasha Expansion Tiles
        ...mahadashas.map((md) {
          final m = md as Map<String, dynamic>;
          final planet = m['planet']?.toString() ?? '';
          final durYears = m['duration_years']?.toString() ?? '';
          final ageSpan = m['age_span']?.toString() ?? '';
          final start = m['start_date']?.toString() ?? '';
          final end = m['end_date']?.toString() ?? '';
          final isCurr = m['is_current'] == true;
          final antardashas = m['antardashas'] as List<dynamic>? ?? [];

          Color planetColor = const Color(0xFF4338CA);
          if (planet == 'Sun' || planet == 'Mars') planetColor = const Color(0xFFDC2626);
          if (planet == 'Moon' || planet == 'Venus') planetColor = const Color(0xFF0284C7);
          if (planet == 'Jupiter') planetColor = const Color(0xFFD97706);
          if (planet == 'Mercury') planetColor = const Color(0xFF059669);
          if (planet == 'Saturn' || planet == 'Rahu' || planet == 'Ketu') planetColor = const Color(0xFF475569);

          return Container(
            margin: EdgeInsets.only(bottom: 12.h),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF1E293B) : Colors.white,
              borderRadius: BorderRadius.circular(14.r),
              border: Border.all(
                color: isCurr ? planetColor : (isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
                width: isCurr ? 2 : 1,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.04),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Theme(
              data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                initiallyExpanded: isCurr,
                leading: CircleAvatar(
                  radius: 18.r,
                  backgroundColor: planetColor.withValues(alpha: 0.15),
                  child: Text(
                    planet.substring(0, planet.length > 2 ? 2 : 1),
                    style: GoogleFonts.outfit(fontSize: 12.sp, fontWeight: FontWeight.bold, color: planetColor),
                  ),
                ),
                title: Row(
                  children: [
                    Text(
                      planet,
                      style: GoogleFonts.outfit(
                        fontSize: 15.sp,
                        fontWeight: FontWeight.bold,
                        color: isDark ? Colors.white : const Color(0xFF1E293B),
                      ),
                    ),
                    SizedBox(width: 8.w),
                    Container(
                      padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 2.h),
                      decoration: BoxDecoration(
                        color: planetColor.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(6.r),
                      ),
                      child: Text(
                        '$durYears Yrs',
                        style: GoogleFonts.outfit(fontSize: 10.5.sp, fontWeight: FontWeight.bold, color: planetColor),
                      ),
                    ),
                    if (isCurr) ...[
                      SizedBox(width: 6.w),
                      Container(
                        padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 2.h),
                        decoration: BoxDecoration(
                          color: const Color(0xFF059669),
                          borderRadius: BorderRadius.circular(6.r),
                        ),
                        child: Text(
                          'ACTIVE',
                          style: GoogleFonts.outfit(fontSize: 9.sp, fontWeight: FontWeight.bold, color: Colors.white),
                        ),
                      ),
                    ],
                  ],
                ),
                subtitle: Text(
                  '$start - $end ($ageSpan)',
                  style: GoogleFonts.outfit(fontSize: 11.5.sp, color: isDark ? Colors.white60 : Colors.black54),
                ),
                children: [
                  Container(
                    padding: EdgeInsets.fromLTRB(16.w, 0, 16.w, 14.h),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Divider(height: 1.h, color: isDark ? Colors.white12 : Colors.grey.shade200),
                        SizedBox(height: 10.h),
                        Text(
                          'Classical Antardashas (3 Equal Segments)',
                          style: GoogleFonts.outfit(
                            fontSize: 12.sp,
                            fontWeight: FontWeight.bold,
                            color: planetColor,
                          ),
                        ),
                        SizedBox(height: 8.h),
                        ...antardashas.map((ad) {
                          final a = ad as Map<String, dynamic>;
                          final aPlanet = a['planet']?.toString() ?? '';
                          final aDur = a['duration_formatted']?.toString() ?? '${a['duration_months']} M';
                          final aStart = a['start_date']?.toString() ?? '';
                          final aEnd = a['end_date']?.toString() ?? '';
                          final aCurr = a['is_current'] == true;

                          return Container(
                            margin: EdgeInsets.only(bottom: 6.h),
                            padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 8.h),
                            decoration: BoxDecoration(
                              color: aCurr
                                  ? planetColor.withValues(alpha: 0.1)
                                  : (isDark ? Colors.white.withValues(alpha: 0.03) : const Color(0xFFF8FAFC)),
                              borderRadius: BorderRadius.circular(8.r),
                              border: Border.all(
                                color: aCurr ? planetColor : (isDark ? Colors.white10 : const Color(0xFFE2E8F0)),
                              ),
                            ),
                            child: Row(
                              children: [
                                if (aCurr)
                                  const Icon(Icons.arrow_right, color: Color(0xFF059669), size: 18)
                                else
                                  const Icon(Icons.circle, size: 6, color: Colors.grey),
                                SizedBox(width: 8.w),
                                Expanded(
                                  child: Text(
                                    '$planet - $aPlanet ($aDur)',
                                    style: GoogleFonts.outfit(
                                      fontSize: 12.5.sp,
                                      fontWeight: aCurr ? FontWeight.bold : FontWeight.w500,
                                      color: aCurr ? (isDark ? Colors.white : const Color(0xFF040133)) : null,
                                    ),
                                  ),
                                ),
                                Text(
                                  '$aStart - $aEnd',
                                  style: GoogleFonts.outfit(
                                    fontSize: 10.5.sp,
                                    color: aCurr ? (isDark ? Colors.white70 : const Color(0xFF040133)) : Colors.grey,
                                  ),
                                ),
                              ],
                            ),
                          );
                        }),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }

  // =========================================================================
  // HELPER TABLES & CARDS
  // =========================================================================
  Widget _buildLkPlanetsTable(bool isDark, List<dynamic> planets) {
    final headerStyle = GoogleFonts.outfit(fontSize: 12.5.sp, fontWeight: FontWeight.bold, color: isDark ? Colors.white70 : const Color(0xFF334155));
    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Fixed Left Column
          SizedBox(
            width: 80.w,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  height: 40.h,
                  color: isDark ? const Color(0xFF334155).withValues(alpha: 0.5) : const Color(0xFFF1F5F9),
                  padding: EdgeInsets.symmetric(horizontal: 12.w),
                  alignment: Alignment.centerLeft,
                  child: Text('Planet', style: headerStyle, overflow: TextOverflow.ellipsis),
                ),
                Divider(height: 1.h, color: isDark ? Colors.white12 : Colors.grey.shade200),
                ...planets.asMap().entries.map((entry) {
                  final idx = entry.key;
                  final p = entry.value as Map<String, dynamic>;
                  final planet = p['planet']?.toString() ?? '';
                  final rowBg = idx.isOdd ? (isDark ? Colors.white.withValues(alpha: 0.02) : const Color(0xFFF8FAFC)) : Colors.transparent;

                  return Container(
                    height: 44.h,
                    color: rowBg,
                    padding: EdgeInsets.symmetric(horizontal: 12.w),
                    alignment: Alignment.centerLeft,
                    child: Text(planet, style: GoogleFonts.outfit(fontSize: 13.sp, fontWeight: FontWeight.bold), maxLines: 1, overflow: TextOverflow.ellipsis),
                  );
                }),
              ],
            ),
          ),

          // Scrollable Right Area
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    height: 40.h,
                    color: isDark ? const Color(0xFF334155).withValues(alpha: 0.5) : const Color(0xFFF1F5F9),
                    padding: EdgeInsets.symmetric(horizontal: 12.w),
                    child: Row(
                      children: [
                        SizedBox(width: 45.w, child: Text('House', style: headerStyle, overflow: TextOverflow.ellipsis)),
                        SizedBox(width: 70.w, child: Text('Sign', style: headerStyle, overflow: TextOverflow.ellipsis)),
                        SizedBox(width: 75.w, child: Text('Degree', style: headerStyle, overflow: TextOverflow.ellipsis)),
                        SizedBox(width: 85.w, child: Text('Dignity', style: headerStyle, overflow: TextOverflow.ellipsis)),
                        SizedBox(width: 65.w, child: Center(child: Text('Remedies', style: headerStyle, overflow: TextOverflow.ellipsis))),
                      ],
                    ),
                  ),
                  Divider(height: 1.h, color: isDark ? Colors.white12 : Colors.grey.shade200),
                  ...planets.asMap().entries.map((entry) {
                    final idx = entry.key;
                    final p = entry.value as Map<String, dynamic>;
                    final house = p['house']?.toString() ?? '';
                    final sign = p['lk_sign']?.toString() ?? p['sign']?.toString() ?? '';
                    final degree = p['longitude_formatted']?.toString() ?? p['degree_formatted']?.toString() ?? p['degree']?.toString() ?? '';
                    final dignity = p['dignity']?.toString() ?? 'Neutral';
                    final interp = p['interpretation'] as Map<String, dynamic>? ?? {};
                    final rem = (interp['rem'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? [];

                    final rowBg = idx.isOdd ? (isDark ? Colors.white.withValues(alpha: 0.02) : const Color(0xFFF8FAFC)) : Colors.transparent;

                    Color dignityColor = const Color(0xFF64748B);
                    if (dignity == 'Exalted') dignityColor = const Color(0xFF059669);
                    if (dignity == 'Debilitated') dignityColor = const Color(0xFFDC2626);

                    return Container(
                      height: 44.h,
                      color: rowBg,
                      padding: EdgeInsets.symmetric(horizontal: 12.w),
                      child: Row(
                        children: [
                          SizedBox(width: 45.w, child: Text(house, style: GoogleFonts.outfit(fontSize: 13.sp, fontWeight: FontWeight.w600, color: const Color(0xFF4338CA)), maxLines: 1, overflow: TextOverflow.ellipsis)),
                          SizedBox(width: 70.w, child: Text(sign, style: GoogleFonts.outfit(fontSize: 13.sp, fontWeight: FontWeight.w500), maxLines: 1, overflow: TextOverflow.ellipsis)),
                          SizedBox(width: 75.w, child: Text(degree, style: GoogleFonts.outfit(fontSize: 13.sp, fontWeight: FontWeight.w500), maxLines: 1, overflow: TextOverflow.ellipsis)),
                          SizedBox(width: 85.w, child: Text(dignity, style: GoogleFonts.outfit(fontSize: 13.sp, fontWeight: FontWeight.bold, color: dignityColor), maxLines: 1, overflow: TextOverflow.ellipsis)),
                          SizedBox(width: 65.w, child: Center(
                            child: rem.isNotEmpty 
                                ? Container(
                                    padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 2.h),
                                    decoration: BoxDecoration(color: const Color(0xFFD97706).withValues(alpha: 0.1), borderRadius: BorderRadius.circular(8.r)),
                                    child: Text('${rem.length}', style: GoogleFonts.outfit(fontSize: 12.sp, fontWeight: FontWeight.bold, color: const Color(0xFFD97706))),
                                  )
                                : Text('-', style: GoogleFonts.outfit(fontSize: 12.sp, color: Colors.grey)),
                          )),
                        ],
                      ),
                    );
                  }),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildVarshphalPlanetsTable(bool isDark, List<dynamic> planets) {
    final headerStyle = GoogleFonts.outfit(fontSize: 12.5.sp, fontWeight: FontWeight.bold, color: isDark ? Colors.white70 : const Color(0xFF334155));
    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Fixed Left Column
          SizedBox(
            width: 80.w,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  height: 40.h,
                  color: isDark ? const Color(0xFF334155).withValues(alpha: 0.5) : const Color(0xFFF1F5F9),
                  padding: EdgeInsets.symmetric(horizontal: 12.w),
                  alignment: Alignment.centerLeft,
                  child: Text('Planet', style: headerStyle, overflow: TextOverflow.ellipsis),
                ),
                Divider(height: 1.h, color: isDark ? Colors.white12 : Colors.grey.shade200),
                ...planets.asMap().entries.map((entry) {
                  final idx = entry.key;
                  final p = entry.value as Map<String, dynamic>;
                  final planet = p['planet']?.toString() ?? '';
                  final rowBg = idx.isOdd ? (isDark ? Colors.white.withValues(alpha: 0.02) : const Color(0xFFF8FAFC)) : Colors.transparent;

                  return Container(
                    height: 44.h,
                    color: rowBg,
                    padding: EdgeInsets.symmetric(horizontal: 12.w),
                    alignment: Alignment.centerLeft,
                    child: Text(planet, style: GoogleFonts.outfit(fontSize: 13.sp, fontWeight: FontWeight.bold), maxLines: 1, overflow: TextOverflow.ellipsis),
                  );
                }),
              ],
            ),
          ),

          // Scrollable Right Area
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    height: 40.h,
                    color: isDark ? const Color(0xFF334155).withValues(alpha: 0.5) : const Color(0xFFF1F5F9),
                    padding: EdgeInsets.symmetric(horizontal: 12.w),
                    child: Row(
                      children: [
                        SizedBox(width: 55.w, child: Text('Varsh H.', style: headerStyle, overflow: TextOverflow.ellipsis)),
                        SizedBox(width: 55.w, child: Text('Natal H.', style: headerStyle, overflow: TextOverflow.ellipsis)),
                        SizedBox(width: 70.w, child: Text('Sign', style: headerStyle, overflow: TextOverflow.ellipsis)),
                        SizedBox(width: 85.w, child: Text('Dignity', style: headerStyle, overflow: TextOverflow.ellipsis)),
                        SizedBox(width: 65.w, child: Text('Pakka', style: headerStyle, overflow: TextOverflow.ellipsis)),
                        SizedBox(width: 65.w, child: Center(child: Text('Remedies', style: headerStyle, overflow: TextOverflow.ellipsis))),
                      ],
                    ),
                  ),
                  Divider(height: 1.h, color: isDark ? Colors.white12 : Colors.grey.shade200),
                  ...planets.asMap().entries.map((entry) {
                    final idx = entry.key;
                    final p = entry.value as Map<String, dynamic>;
                    final annualHouse = p['house']?.toString() ?? '';
                    final natalHouse = p['natal_house']?.toString() ?? '';
                    final sign = p['sign']?.toString() ?? '';
                    final dignity = p['dignity']?.toString() ?? 'Neutral';
                    final isPakka = p['is_pakka_ghar'] == true;
                    final interp = p['interpretation'] as Map<String, dynamic>? ?? {};
                    final rem = (interp['rem'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? [];

                    final rowBg = idx.isOdd ? (isDark ? Colors.white.withValues(alpha: 0.02) : const Color(0xFFF8FAFC)) : Colors.transparent;

                    Color dignityColor = const Color(0xFF64748B);
                    if (dignity == 'Exalted') dignityColor = const Color(0xFF059669);
                    if (dignity == 'Debilitated') dignityColor = const Color(0xFFDC2626);

                    return Container(
                      height: 44.h,
                      color: rowBg,
                      padding: EdgeInsets.symmetric(horizontal: 12.w),
                      child: Row(
                        children: [
                          SizedBox(width: 55.w, child: Text(annualHouse, style: GoogleFonts.outfit(fontSize: 13.sp, fontWeight: FontWeight.bold, color: const Color(0xFF040133)), maxLines: 1, overflow: TextOverflow.ellipsis)),
                          SizedBox(width: 55.w, child: Text(natalHouse, style: GoogleFonts.outfit(fontSize: 12.sp, color: Colors.grey), maxLines: 1, overflow: TextOverflow.ellipsis)),
                          SizedBox(width: 70.w, child: Text(sign, style: GoogleFonts.outfit(fontSize: 12.5.sp, fontWeight: FontWeight.w500), maxLines: 1, overflow: TextOverflow.ellipsis)),
                          SizedBox(width: 85.w, child: Text(dignity, style: GoogleFonts.outfit(fontSize: 12.5.sp, fontWeight: FontWeight.bold, color: dignityColor), maxLines: 1, overflow: TextOverflow.ellipsis)),
                          SizedBox(width: 65.w, child: isPakka
                              ? Container(
                                  padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 2.h),
                                  decoration: BoxDecoration(color: const Color(0xFF059669).withValues(alpha: 0.1), borderRadius: BorderRadius.circular(6.r)),
                                  child: Text('Yes', style: GoogleFonts.outfit(fontSize: 11.sp, fontWeight: FontWeight.bold, color: const Color(0xFF059669))),
                                )
                              : Text('No', style: GoogleFonts.outfit(fontSize: 11.sp, color: Colors.grey))),
                          SizedBox(width: 65.w, child: Center(
                            child: rem.isNotEmpty 
                                ? Container(
                                    padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 2.h),
                                    decoration: BoxDecoration(color: const Color(0xFFD97706).withValues(alpha: 0.1), borderRadius: BorderRadius.circular(8.r)),
                                    child: Text('${rem.length}', style: GoogleFonts.outfit(fontSize: 12.sp, fontWeight: FontWeight.bold, color: const Color(0xFFD97706))),
                                  )
                                : Text('-', style: GoogleFonts.outfit(fontSize: 12.sp, color: Colors.grey)),
                          )),
                        ],
                      ),
                    );
                  }),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLkPlanetCard(Map<String, dynamic> p, bool isDark) {
    final planet = p['planet']?.toString() ?? '';
    final house = p['house']?.toString() ?? '';
    final lkSign = p['lk_sign']?.toString() ?? '';
    final degree = p['longitude_formatted']?.toString() ?? '';
    final dignity = p['dignity']?.toString() ?? '';
    final interp = p['interpretation'] as Map<String, dynamic>? ?? {};

    final pos = (interp['pos'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? [];
    final neg = (interp['neg'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? [];
    final rem = (interp['rem'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? [];

    Color accentColor = const Color(0xFF4338CA);
    if (planet == 'Sun' || planet == 'Mars') accentColor = const Color(0xFFDC2626);
    if (planet == 'Moon' || planet == 'Venus') accentColor = const Color(0xFF0284C7);
    if (planet == 'Jupiter') accentColor = const Color(0xFFD97706);
    if (planet == 'Mercury') accentColor = const Color(0xFF059669);
    if (planet == 'Saturn' || planet == 'Rahu' || planet == 'Ketu') accentColor = const Color(0xFF475569);

    return Container(
      margin: EdgeInsets.only(bottom: 16.h),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(color: accentColor.withValues(alpha: 0.3)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
            decoration: BoxDecoration(
              color: accentColor.withValues(alpha: 0.1),
              borderRadius: BorderRadius.only(topLeft: Radius.circular(16.r), topRight: Radius.circular(16.r)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 14.r,
                      backgroundColor: accentColor,
                      child: Text(planet[0], style: GoogleFonts.outfit(fontSize: 12.sp, color: Colors.white, fontWeight: FontWeight.bold)),
                    ),
                    SizedBox(width: 8.w),
                    Text(
                      planet,
                      style: GoogleFonts.outfit(fontSize: 16.sp, fontWeight: FontWeight.bold, color: isDark ? Colors.white : Colors.black87),
                    ),
                    SizedBox(width: 8.w),
                    Container(
                      padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 2.h),
                      decoration: BoxDecoration(color: accentColor.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(12.r)),
                      child: Text('House $house', style: GoogleFonts.outfit(fontSize: 11.sp, fontWeight: FontWeight.bold, color: accentColor)),
                    ),
                  ],
                ),
                Text(
                  '$lkSign $degree',
                  style: GoogleFonts.outfit(fontSize: 12.sp, color: isDark ? Colors.white60 : Colors.black54),
                ),
              ],
            ),
          ),
          Padding(
            padding: EdgeInsets.all(16.w),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (dignity.isNotEmpty && dignity != 'Neutral') ...[
                  Row(
                    children: [
                      Text('Dignity: ', style: GoogleFonts.outfit(fontSize: 12.sp, color: isDark ? Colors.white60 : Colors.black54)),
                      Text(
                        dignity,
                        style: GoogleFonts.outfit(fontSize: 12.sp, fontWeight: FontWeight.bold, color: dignity == 'Exalted' ? const Color(0xFF059669) : const Color(0xFFDC2626)),
                      ),
                    ],
                  ),
                  SizedBox(height: 12.h),
                ],
                if (pos.isNotEmpty) ...[
                  _buildLkSectionTitle('Positive Indications', const Color(0xFF059669)),
                  ...pos.map((e) => _buildLkBulletPoint(e, isDark)),
                  SizedBox(height: 12.h),
                ],
                if (neg.isNotEmpty) ...[
                  _buildLkSectionTitle('Potential Challenges', const Color(0xFFDC2626)),
                  ...neg.map((e) => _buildLkBulletPoint(e, isDark)),
                  SizedBox(height: 12.h),
                ],
                if (rem.isNotEmpty) ...[
                  _buildLkSectionTitle('Lal Kitab Remedies (Upaya)', const Color(0xFFD97706)),
                  Container(
                    padding: EdgeInsets.all(12.w),
                    decoration: BoxDecoration(
                      color: const Color(0xFFD97706).withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(12.r),
                      border: Border.all(color: const Color(0xFFD97706).withValues(alpha: 0.2)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ...rem.map((e) => Padding(
                              padding: EdgeInsets.only(bottom: 4.h),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('\u2022 ', style: GoogleFonts.outfit(fontSize: 13.sp, color: const Color(0xFFB45309), fontWeight: FontWeight.bold)),
                                  Expanded(child: Text(e, style: GoogleFonts.outfit(fontSize: 12.sp, color: isDark ? Colors.white70 : Colors.black87, height: 1.4))),
                                ],
                              ),
                            )),
                        SizedBox(height: 8.h),
                        Text(
                          'Note: These are traditional Lal Kitab astrological remedies.',
                          style: GoogleFonts.outfit(fontSize: 10.sp, fontStyle: FontStyle.italic, color: isDark ? Colors.white54 : Colors.black54),
                        )
                      ],
                    ),
                  )
                ],
              ],
            ),
          )
        ],
      ),
    );
  }

  Widget _buildVarshphalPlanetCard(Map<String, dynamic> p, bool isDark) {
    final planet = p['planet']?.toString() ?? '';
    final annualHouse = p['house']?.toString() ?? '';
    final natalHouse = p['natal_house']?.toString() ?? '';
    final sign = p['sign']?.toString() ?? '';
    final dignity = p['dignity']?.toString() ?? 'Neutral';
    final isPakka = p['is_pakka_ghar'] == true;
    final interp = p['interpretation'] as Map<String, dynamic>? ?? {};

    final pos = (interp['pos'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? [];
    final neg = (interp['neg'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? [];
    final rem = (interp['rem'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? [];

    Color accentColor = const Color(0xFF040133);
    if (planet == 'Sun' || planet == 'Mars') accentColor = const Color(0xFFDC2626);
    if (planet == 'Moon' || planet == 'Venus') accentColor = const Color(0xFF0284C7);
    if (planet == 'Jupiter') accentColor = const Color(0xFFD97706);
    if (planet == 'Mercury') accentColor = const Color(0xFF059669);

    return Container(
      margin: EdgeInsets.only(bottom: 16.h),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(color: accentColor.withValues(alpha: 0.3)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
            decoration: BoxDecoration(
              color: accentColor.withValues(alpha: 0.1),
              borderRadius: BorderRadius.only(topLeft: Radius.circular(16.r), topRight: Radius.circular(16.r)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 14.r,
                      backgroundColor: accentColor,
                      child: Text(planet[0], style: GoogleFonts.outfit(fontSize: 12.sp, color: Colors.white, fontWeight: FontWeight.bold)),
                    ),
                    SizedBox(width: 8.w),
                    Text(
                      planet,
                      style: GoogleFonts.outfit(fontSize: 16.sp, fontWeight: FontWeight.bold, color: isDark ? Colors.white : Colors.black87),
                    ),
                    SizedBox(width: 8.w),
                    Container(
                      padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 2.h),
                      decoration: BoxDecoration(color: accentColor.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(12.r)),
                      child: Text('Annual House $annualHouse (Natal: H$natalHouse)', style: GoogleFonts.outfit(fontSize: 11.sp, fontWeight: FontWeight.bold, color: accentColor)),
                    ),
                  ],
                ),
                Text(
                  sign,
                  style: GoogleFonts.outfit(fontSize: 12.sp, color: isDark ? Colors.white60 : Colors.black54),
                ),
              ],
            ),
          ),
          Padding(
            padding: EdgeInsets.all(16.w),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text('Dignity: ', style: GoogleFonts.outfit(fontSize: 12.sp, color: isDark ? Colors.white60 : Colors.black54)),
                    Text(
                      dignity,
                      style: GoogleFonts.outfit(fontSize: 12.sp, fontWeight: FontWeight.bold, color: dignity == 'Exalted' ? const Color(0xFF059669) : (dignity == 'Debilitated' ? const Color(0xFFDC2626) : const Color(0xFF64748B))),
                    ),
                    if (isPakka) ...[
                      SizedBox(width: 12.w),
                      Container(
                        padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 2.h),
                        decoration: BoxDecoration(color: const Color(0xFF059669).withValues(alpha: 0.15), borderRadius: BorderRadius.circular(6.r)),
                        child: Text('Permanent House (Pakka Ghar)', style: GoogleFonts.outfit(fontSize: 10.sp, fontWeight: FontWeight.bold, color: const Color(0xFF059669))),
                      ),
                    ],
                  ],
                ),
                SizedBox(height: 12.h),
                if (pos.isNotEmpty) ...[
                  _buildLkSectionTitle('Yearly Blessings & Opportunities', const Color(0xFF059669)),
                  ...pos.map((e) => _buildLkBulletPoint(e, isDark)),
                  SizedBox(height: 12.h),
                ],
                if (neg.isNotEmpty) ...[
                  _buildLkSectionTitle('Yearly Caution & Precautions', const Color(0xFFDC2626)),
                  ...neg.map((e) => _buildLkBulletPoint(e, isDark)),
                  SizedBox(height: 12.h),
                ],
                if (rem.isNotEmpty) ...[
                  _buildLkSectionTitle('Varshphal Annual Upaya (Perform for 40-43 days)', const Color(0xFFD97706)),
                  Container(
                    padding: EdgeInsets.all(12.w),
                    decoration: BoxDecoration(
                      color: const Color(0xFFD97706).withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(12.r),
                      border: Border.all(color: const Color(0xFFD97706).withValues(alpha: 0.2)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ...rem.map((e) => Padding(
                              padding: EdgeInsets.only(bottom: 4.h),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('\u2022 ', style: GoogleFonts.outfit(fontSize: 13.sp, color: const Color(0xFFB45309), fontWeight: FontWeight.bold)),
                                  Expanded(child: Text(e, style: GoogleFonts.outfit(fontSize: 12.sp, color: isDark ? Colors.white70 : Colors.black87, height: 1.4))),
                                ],
                              ),
                            )),
                        SizedBox(height: 8.h),
                        Text(
                          'Varshphal remedies are traditionally performed for 40 to 43 continuous days in daylight.',
                          style: GoogleFonts.outfit(fontSize: 10.sp, fontStyle: FontStyle.italic, color: isDark ? Colors.white54 : Colors.black54),
                        )
                      ],
                    ),
                  )
                ],
              ],
            ),
          )
        ],
      ),
    );
  }

  Widget _buildLkSectionTitle(String title, Color color) {
    return Padding(
      padding: EdgeInsets.only(bottom: 8.h),
      child: Text(
        title,
        style: GoogleFonts.outfit(fontSize: 13.sp, fontWeight: FontWeight.bold, color: color),
      ),
    );
  }

  Widget _buildLkBulletPoint(String text, bool isDark) {
    return Padding(
      padding: EdgeInsets.only(bottom: 4.h),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('\u2022 ', style: GoogleFonts.outfit(fontSize: 13.sp, color: isDark ? Colors.white54 : Colors.black54)),
          Expanded(child: Text(text, style: GoogleFonts.outfit(fontSize: 12.sp, color: isDark ? Colors.white70 : Colors.black87, height: 1.4))),
        ],
      ),
    );
  }

  Widget _buildBnnTab(BuildContext context, bool isDark) {
    if (_bnnData == null) {
      return const Center(child: CircularProgressIndicator(color: Color(0xFF4338CA)));
    }

    final overview = _bnnData!['overview'] as Map<String, dynamic>? ?? {};
    final bnnPlanets = _bnnData!['planets'] as List<dynamic>? ?? [];
    final natalPlanets = (_bnnData!['natal_planets'] as List<dynamic>?) ?? bnnPlanets;
    final relationships = _bnnData!['relationships'] as List<dynamic>? ?? [];
    final trineGroups = _bnnData!['trine_groups'] as List<dynamic>? ?? [];
    final charts = (_bnnData!['charts'] as Map<String, dynamic>?) ?? {};
    final relationshipsByLevel = (_bnnData!['relationships_by_level'] as Map<String, dynamic>?) ?? {};
    final trineGroupsByLevel = (_bnnData!['trine_groups_by_level'] as Map<String, dynamic>?) ?? {};

    final currentLevelKey = _bnnProgressionLevel == 0 ? 'major' : (_bnnProgressionLevel == 1 ? 'minor' : 'micro');
    final activeLevelTitle = _bnnProgressionLevel == 0 ? 'Major Progression' : (_bnnProgressionLevel == 1 ? 'Minor Progression' : 'Micro Progression');
    final currentProgressedPlanets = (charts[currentLevelKey] as List<dynamic>?) ?? bnnPlanets;
    final activeRelationships = (relationshipsByLevel[currentLevelKey] as List<dynamic>?) ?? relationships;
    final activeTrineGroups = (trineGroupsByLevel[currentLevelKey] as List<dynamic>?) ?? trineGroups;
    final events = _bnnData!['events'] as List<dynamic>? ?? [];
    final progressions = _bnnData!['progressions'] as Map<String, dynamic>? ?? {};
    final jupProgression = progressions['jupiter'] as Map<String, dynamic>? ?? {};
    final saturnProgression = progressions['saturn'] as Map<String, dynamic>? ?? {};
    final rahuProgression = progressions['rahu'] as Map<String, dynamic>? ?? {};
    final ketuProgression = progressions['ketu'] as Map<String, dynamic>? ?? {};
    final ageVal = overview['age'] ?? overview['current_age'];

    if (jupProgression['micro_progression'] == null && !_isScrubbingBnn) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_isScrubbingBnn) {
          _fetchBnnDataOnly();
        }
      });
    }

    const signNames = [
      'Aries', 'Taurus', 'Gemini', 'Cancer', 'Leo', 'Virgo',
      'Libra', 'Scorpio', 'Sagittarius', 'Capricorn', 'Aquarius', 'Pisces'
    ];

    final majorMap = (jupProgression['major_progression'] as Map<String, dynamic>?) ?? {};
    final minorMap = (jupProgression['minor_progression'] as Map<String, dynamic>?) ?? {};
    final microMap = (jupProgression['micro_progression'] as Map<String, dynamic>?) ?? {};

    final majorSign = majorMap['sign']?.toString() ??
        jupProgression['current_progressed_sign_name']?.toString() ??
        jupProgression['current_progressed_sign']?.toString() ??
        '';
    final minorSign = minorMap['sign']?.toString() ?? majorSign;
    final microSign = microMap['sign']?.toString() ?? minorSign;

    String formatPeriodSubtitle(Map<String, dynamic>? period) {
      if (period == null) return '';
      final start = period['age_start']?.toString() ?? '';
      final end = period['age_end']?.toString() ?? '';
      final sDate = period['start_date']?.toString();
      final eDate = period['end_date']?.toString();
      final hasDates = sDate != null && sDate.isNotEmpty && eDate != null && eDate.isNotEmpty;

      String ageStr = '';
      if (start.isNotEmpty && end.isNotEmpty) {
        ageStr = 'Age ${start}y - ${end}y';
      } else if (start.isNotEmpty) {
        ageStr = 'Age ${start}y';
      }

      if (hasDates) {
        return ageStr.isNotEmpty ? '$ageStr  •  $sDate to $eDate' : '$sDate to $eDate';
      }
      return ageStr;
    }
    
    // Map planets for the interactive chart directly from backend calculations.
    // Dynamically respects the active progression level (_bnnProgressionLevel: 0=Major, 1=Minor, 2=Micro)
    // or a custom inspected period selected from the timeline tree.
    final chartPlanets = currentProgressedPlanets.map((p) {
      int sIndex = (p['sign_index'] as num?)?.toInt() ?? 1;

      // If user tapped a specific period from the timeline tree to inspect it
      if (_bnnSelectedPeriod != null) {
        final selSign = _bnnSelectedPeriod!['sign_index'] as int?;
        if (selSign != null) {
          final pName = (p['planet'] ?? p['name'])?.toString() ?? '';
          if (pName == _bnnSelectedPlanet || (_bnnSelectedPlanet.isEmpty && pName == 'Jupiter')) {
            sIndex = selSign;
          }
        }
      }

      return {
        'name': (p['planet'] ?? p['name'])?.toString() ?? '',
        'planet': (p['planet'] ?? p['name'])?.toString() ?? '',
        'sign_index': sIndex,
        'degree_dms': (p['degree'] ?? p['degree_dms'])?.toString() ?? '',
        'is_retrograde': p['retrograde'] == true || p['is_retrograde'] == true,
      };
    }).toList();

    // Ascendant calculated dynamically from backend with active Ayanamsa
    final bnnOverview = _bnnData!['overview'] as Map<String, dynamic>? ?? {};
    final int ascSignIdx = (bnnOverview['ascendant_sign_index'] as num?)?.toInt() ??
        (_kundliData != null
            ? (((_kundliData!['planets'] as List<dynamic>?)
                    ?.firstWhere((p) => p['name'] == 'Ascendant' || p['name'] == 'Lagna', orElse: () => null)?['sign_index'] as num?)?.toInt() ?? 1)
            : 1);
    final String ascDms = bnnOverview['ascendant_dms']?.toString() ??
        bnnOverview['ascendant_degree']?.toString() ??
        (_kundliData != null
            ? ((_kundliData!['planets'] as List<dynamic>?)
                    ?.firstWhere((p) => p['name'] == 'Ascendant' || p['name'] == 'Lagna', orElse: () => null)?['degree_dms']?.toString() ?? '')
            : '');
    final String ascSignName = bnnOverview['ascendant_sign']?.toString() ??
        (ascSignIdx >= 1 && ascSignIdx <= 12 ? signNames[ascSignIdx - 1] : 'Aries');

    // Add Ascendant to chartPlanets for chart painter
    chartPlanets.add({
      'name': 'Ascendant',
      'planet': 'Ascendant',
      'sign_index': ascSignIdx,
      'degree_dms': ascDms,
      'is_retrograde': false,
    });

    final Map<String, dynamic> chartData = {
      'planets': chartPlanets,
      'ascendant_sign_index': ascSignIdx,
      'ascendant_sign': ascSignName,
      'ascendant_degree_formatted': ascDms,
      'ascendant_degree': ascDms,
    };

    Widget buildCardTitle(String title, IconData icon, Color color) {
      return Padding(
        padding: EdgeInsets.only(bottom: 12.h),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color, size: 20.sp),
            SizedBox(width: 8.w),
            Flexible(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 15.sp, color: isDark ? Colors.white : color),
              ),
            ),
          ],
        ),
      );
    }

    Widget buildDataRow(String label, String value, {Color? valueColor}) {
      return Padding(
        padding: EdgeInsets.only(bottom: 8.h),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(flex: 5, child: Text(label, style: GoogleFonts.outfit(fontSize: 12.sp, color: isDark ? Colors.white70 : Colors.black54))),
            SizedBox(width: 8.w),
            Expanded(flex: 6, child: Text(value, style: GoogleFonts.outfit(fontSize: 12.sp, fontWeight: FontWeight.bold, color: valueColor ?? (isDark ? Colors.white : Colors.black87)))),
          ],
        ),
      );
    }

    Widget buildProgressionCard({
      required String title,
      required String subtitle,
      required IconData icon,
      required Color color,
      required Map<String, dynamic> data,
    }) {
      if (data.isEmpty) {
        return Container(
          margin: EdgeInsets.only(bottom: 16.h),
          padding: EdgeInsets.all(16.w),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1E293B) : Colors.white,
            borderRadius: BorderRadius.circular(16.r),
            border: Border.all(color: color.withValues(alpha: 0.3)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              buildCardTitle(title, icon, color),
              Text('Data not available', style: GoogleFonts.outfit(color: Colors.grey)),
            ],
          ),
        );
      }

      final isRetro = data['is_retrograde'] == true;
      final hasExchange = data['has_exchange'] == true;
      final exchangePartner = data['exchange_partner']?.toString() ?? '';
      final exchangeSign = data['exchange_sign']?.toString() ?? '';
      final retroRule = data['retrograde_rule']?.toString();
      final major = data['major_progression'] as Map<String, dynamic>? ?? {};
      final minor = data['minor_progression'] as Map<String, dynamic>? ?? {};
      final minorPeriods = minor['active_periods'] as List<dynamic>? ?? [];
      final micro = data['micro_progression'] as Map<String, dynamic>? ?? {};
      final microPeriods = micro['active_periods'] as List<dynamic>? ?? [];
      final timeline = data['timeline'] as List<dynamic>? ?? [];

      final elapsedMajor = (data['elapsed_progression_years'] as num?)?.toDouble() ?? 0.0;
      final remainingMajor = (data['remaining_progression_years'] as num?)?.toDouble() ?? 0.0;
      final totalMajorDuration = (elapsedMajor + remainingMajor) > 0 ? (elapsedMajor + remainingMajor) : 1.0;
      final progressFraction = (elapsedMajor / totalMajorDuration).clamp(0.0, 1.0);

      return Container(
        margin: EdgeInsets.only(bottom: 16.h),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1E293B) : Colors.white,
          borderRadius: BorderRadius.circular(16.r),
          border: Border.all(color: color.withValues(alpha: 0.35)),
          boxShadow: [
            BoxShadow(
              color: color.withValues(alpha: 0.05),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Padding(
              padding: EdgeInsets.all(16.w),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: EdgeInsets.all(8.w),
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(10.r),
                        ),
                        child: Icon(icon, color: color, size: 20.sp),
                      ),
                      SizedBox(width: 10.w),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              style: GoogleFonts.outfit(
                                fontWeight: FontWeight.bold,
                                fontSize: 16.sp,
                                color: isDark ? Colors.white : color,
                              ),
                            ),
                            Text(
                              subtitle,
                              style: GoogleFonts.outfit(
                                fontSize: 11.sp,
                                color: isDark ? Colors.white60 : Colors.black54,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(20.r),
                        ),
                        child: Text(
                          'Cycle ${data['current_cycle'] ?? data['cycle'] ?? 1}',
                          style: GoogleFonts.outfit(
                            fontWeight: FontWeight.bold,
                            fontSize: 12.sp,
                            color: color,
                          ),
                        ),
                      ),
                    ],
                  ),

                  // Status Badges (Retrograde, Exchange, Direct, Reverse)
                  SizedBox(height: 10.h),
                  Wrap(
                    spacing: 6.w,
                    runSpacing: 6.h,
                    children: [
                      if (hasExchange)
                        Container(
                          padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 3.h),
                          decoration: BoxDecoration(
                            color: const Color(0xFF10B981).withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(6.r),
                            border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.4)),
                          ),
                          child: Text(
                            'Exchange with $exchangePartner (Shifts to $exchangeSign @ 36y)',
                            style: GoogleFonts.outfit(
                              fontSize: 10.sp,
                              fontWeight: FontWeight.bold,
                              color: const Color(0xFF10B981),
                            ),
                          ),
                        ),
                      if (isRetro)
                        Container(
                          padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 3.h),
                          decoration: BoxDecoration(
                            color: const Color(0xFFEF4444).withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(6.r),
                            border: Border.all(color: const Color(0xFFEF4444).withValues(alpha: 0.4)),
                          ),
                          child: Text(
                            retroRule != null && retroRule != 'N/A (Direct)' ? 'Retro: $retroRule' : 'Retrograde',
                            style: GoogleFonts.outfit(
                              fontSize: 10.sp,
                              fontWeight: FontWeight.bold,
                              color: const Color(0xFFEF4444),
                            ),
                          ),
                        )
                      else if (!hasExchange && data['direction'] != 'Reverse')
                        Container(
                          padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 3.h),
                          decoration: BoxDecoration(
                            color: const Color(0xFF3B82F6).withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(6.r),
                          ),
                          child: Text(
                            'Direct Progression',
                            style: GoogleFonts.outfit(
                              fontSize: 10.sp,
                              fontWeight: FontWeight.w600,
                              color: const Color(0xFF3B82F6),
                            ),
                          ),
                        ),
                      if (data['direction'] == 'Reverse')
                        Container(
                          padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 3.h),
                          decoration: BoxDecoration(
                            color: const Color(0xFF8B5CF6).withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(6.r),
                          ),
                          child: Text(
                            'Reverse Direction',
                            style: GoogleFonts.outfit(
                              fontSize: 10.sp,
                              fontWeight: FontWeight.bold,
                              color: const Color(0xFF8B5CF6),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),

            Divider(height: 1, color: isDark ? Colors.white12 : Colors.grey.shade200),

            // Natal & Progression Status Section (Dynamic per active progression level)
            Padding(
              padding: EdgeInsets.all(16.w),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  buildDataRow('Natal Position', '${data['natal_sign']} ${data['natal_degree']}'),
                  if (_bnnProgressionLevel == 0) ...[
                    buildDataRow(
                      'Major Progressed Sign',
                      '${data['current_progressed_sign_name']} (Sign ${data['current_progressed_sign_index']})',
                      valueColor: color,
                    ),
                    if (major['age_start'] != null && major['age_end'] != null)
                      buildDataRow(
                        'Major Period Age',
                        '${major['age_start']}y - ${major['age_end']}y (${major['duration']} yrs)',
                      ),
                    buildDataRow(
                      'Major Elapsed / Remaining',
                      '${data['elapsed_progression_years']}y elapsed / ${data['remaining_progression_years']}y remaining',
                    ),
                    if (major['rule_detail'] != null)
                      Padding(
                        padding: EdgeInsets.only(top: 4.h, bottom: 8.h),
                        child: Container(
                          width: double.infinity,
                          padding: EdgeInsets.all(8.w),
                          decoration: BoxDecoration(
                            color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(8.r),
                            border: Border.all(color: isDark ? Colors.white10 : Colors.black12),
                          ),
                          child: Text(
                            'Formula: ${major['rule_detail']}',
                            style: GoogleFonts.outfit(
                              fontSize: 11.sp,
                              fontStyle: FontStyle.italic,
                              color: isDark ? Colors.white70 : Colors.black87,
                            ),
                          ),
                        ),
                      ),
                    SizedBox(height: 4.h),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4.r),
                      child: LinearProgressIndicator(
                        value: progressFraction,
                        minHeight: 6.h,
                        backgroundColor: isDark ? Colors.white12 : Colors.grey.shade200,
                        valueColor: AlwaysStoppedAnimation<Color>(color),
                      ),
                    ),
                    SizedBox(height: 4.h),
                    Align(
                      alignment: Alignment.centerRight,
                      child: Text(
                        '${(progressFraction * 100).toStringAsFixed(1)}% of major cycle completed',
                        style: GoogleFonts.outfit(fontSize: 10.sp, color: Colors.grey),
                      ),
                    ),
                  ] else if (_bnnProgressionLevel == 1) ...[
                    buildDataRow(
                      'Active Minor Progressed Sign',
                      '${minor['sign'] ?? data['current_progressed_sign_name']} (Sign ${minor['sign_index'] ?? data['current_progressed_sign_index']})',
                      valueColor: color,
                    ),
                    if (minor['age_start'] != null && minor['age_end'] != null)
                      buildDataRow(
                        'Minor Period Age',
                        '${minor['age_start']}y - ${minor['age_end']}y (${minor['duration'] ?? 1.0} yrs)',
                      ),
                    if (minor['start_date'] != null && minor['end_date'] != null)
                      buildDataRow(
                        'Minor Active Dates',
                        '${minor['start_date']} to ${minor['end_date']}',
                      ),
                    if (minor['elapsed_years'] != null && minor['remaining_years'] != null)
                      buildDataRow(
                        'Minor Elapsed / Remaining',
                        '${minor['elapsed_years']}y elapsed / ${minor['remaining_years']}y remaining',
                      ),
                    buildDataRow(
                      'Parent Major Cycle Sign',
                      '${data['current_progressed_sign_name']} (Sign ${data['current_progressed_sign_index']})',
                    ),
                  ] else ...[
                    buildDataRow(
                      'Active Micro Progressed Sign',
                      '${micro['sign'] ?? minor['sign'] ?? data['current_progressed_sign_name']} (Sign ${micro['sign_index'] ?? minor['sign_index'] ?? data['current_progressed_sign_index']})',
                      valueColor: color,
                    ),
                    if (micro['age_start'] != null && micro['age_end'] != null)
                      buildDataRow(
                        'Micro Period Age',
                        '${micro['age_start']}y - ${micro['age_end']}y (${micro['duration'] ?? 0.08} yrs)',
                      ),
                    if (micro['start_date'] != null && micro['end_date'] != null)
                      buildDataRow(
                        'Micro Active Dates',
                        '${micro['start_date']} to ${micro['end_date']}',
                      ),
                    if (micro['elapsed_days'] != null && micro['remaining_days'] != null)
                      buildDataRow(
                        'Micro Elapsed / Remaining',
                        '${micro['elapsed_days']}d elapsed / ${micro['remaining_days']}d remaining',
                      ),
                    buildDataRow(
                      'Parent Minor Sign',
                      '${minor['sign'] ?? ''} (Sign ${minor['sign_index'] ?? ''})',
                    ),
                  ],

                  // Minor Progression Box
                  if (minor.isNotEmpty) ...[
                    SizedBox(height: 12.h),
                    Container(
                      padding: EdgeInsets.all(12.w),
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(12.r),
                        border: Border.all(color: color.withValues(alpha: 0.2)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Header: Title and rate badge
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Expanded(
                                child: Text(
                                  'Minor Progression (Sub-Period)',
                                  style: GoogleFonts.outfit(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 13.sp,
                                    color: color,
                                  ),
                                ),
                              ),
                              if (minor['rate_per_sign'] != null)
                                Container(
                                  padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 2.h),
                                  decoration: BoxDecoration(
                                    color: color.withValues(alpha: 0.1),
                                    borderRadius: BorderRadius.circular(4.r),
                                  ),
                                  child: Text(
                                    '${minor['rate_per_sign']}',
                                    style: GoogleFonts.outfit(
                                      fontSize: 9.sp,
                                      fontWeight: FontWeight.w600,
                                      color: color,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          SizedBox(height: 8.h),
                          Wrap(
                            spacing: 8.w,
                            runSpacing: 4.h,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                'Current Minor Sign: ${minor['sign']} (${minor['sign_index']})',
                                style: GoogleFonts.outfit(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12.sp,
                                  color: isDark ? Colors.white : Colors.black87,
                                ),
                              ),
                              Container(
                                padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 2.h),
                                decoration: BoxDecoration(
                                  color: Colors.blue.withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(4.r),
                                ),
                                child: Text(
                                  '${minor['elapsed_years']}y / ${minor['remaining_years']}y rem.',
                                  style: GoogleFonts.outfit(fontSize: 10.sp, color: Colors.blue, fontWeight: FontWeight.bold),
                                ),
                              ),
                            ],
                          ),

                          // Minor Sub-periods horizontal list
                          if (minorPeriods.isNotEmpty) ...[
                            SizedBox(height: 10.h),
                            Text(
                              'Cycle Sub-Periods (Minor):',
                              style: GoogleFonts.outfit(fontSize: 10.sp, fontWeight: FontWeight.bold, color: Colors.grey),
                            ),
                            SizedBox(height: 6.h),
                            SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Row(
                                children: minorPeriods.map((p) {
                                  final isCurrent = p['is_current'] == true;
                                  return Container(
                                    margin: EdgeInsets.only(right: 6.w),
                                    padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 6.h),
                                    decoration: BoxDecoration(
                                      color: isCurrent
                                          ? color
                                          : (isDark ? const Color(0xFF1E293B) : Colors.white),
                                      borderRadius: BorderRadius.circular(8.r),
                                      border: Border.all(
                                        color: isCurrent ? color : (isDark ? Colors.white24 : Colors.black12),
                                        width: isCurrent ? 1.5 : 1,
                                      ),
                                    ),
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          p['sign_name'].toString(),
                                          style: GoogleFonts.outfit(
                                            fontSize: 11.sp,
                                            fontWeight: FontWeight.bold,
                                            color: isCurrent ? Colors.white : (isDark ? Colors.white70 : Colors.black87),
                                          ),
                                        ),
                                        SizedBox(height: 2.h),
                                        Text(
                                          '${p['age_start']} - ${p['age_end']}y',
                                          style: GoogleFonts.outfit(
                                            fontSize: 9.sp,
                                            color: isCurrent ? Colors.white.withValues(alpha: 0.9) : Colors.grey,
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                }).toList(),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],

                  // Micro Progression Box (Sub-Sub-Period)
                  if (micro.isNotEmpty) ...[
                    SizedBox(height: 12.h),
                    Container(
                      padding: EdgeInsets.all(12.w),
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(12.r),
                        border: Border.all(color: color.withValues(alpha: 0.25)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Expanded(
                                child: Text(
                                  'Micro Progression (Sub-Sub-Period)',
                                  style: GoogleFonts.outfit(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 13.sp,
                                    color: color,
                                  ),
                                ),
                              ),
                              if (micro['rate_per_sign'] != null)
                                Container(
                                  padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 2.h),
                                  decoration: BoxDecoration(
                                    color: color.withValues(alpha: 0.1),
                                    borderRadius: BorderRadius.circular(4.r),
                                  ),
                                  child: Text(
                                    '${micro['rate_per_sign']}',
                                    style: GoogleFonts.outfit(
                                      fontSize: 9.sp,
                                      fontWeight: FontWeight.w600,
                                      color: color,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          SizedBox(height: 8.h),
                          Wrap(
                            spacing: 8.w,
                            runSpacing: 4.h,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                'Current Micro Sign: ${micro['sign']} (${micro['sign_index']})',
                                style: GoogleFonts.outfit(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12.sp,
                                  color: isDark ? Colors.white : Colors.black87,
                                ),
                              ),
                              if (micro['elapsed_days'] != null && micro['remaining_days'] != null)
                                Container(
                                  padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 2.h),
                                  decoration: BoxDecoration(
                                    color: Colors.green.withValues(alpha: 0.1),
                                    borderRadius: BorderRadius.circular(4.r),
                                  ),
                                  child: Text(
                                    '${micro['elapsed_days']}d / ${micro['remaining_days']}d rem.',
                                    style: GoogleFonts.outfit(fontSize: 10.sp, color: Colors.green, fontWeight: FontWeight.bold),
                                  ),
                                ),
                            ],
                          ),
                          if (micro['start_date'] != null && micro['end_date'] != null) ...[
                            SizedBox(height: 4.h),
                            Text(
                              'Date: ${micro['start_date']} to ${micro['end_date']}',
                              style: GoogleFonts.outfit(fontSize: 10.5.sp, color: isDark ? Colors.white60 : Colors.black54),
                            ),
                          ],
                          if (microPeriods.isNotEmpty) ...[
                            SizedBox(height: 10.h),
                            Text(
                              'Sub-Sub-Periods (Micro):',
                              style: GoogleFonts.outfit(fontSize: 10.sp, fontWeight: FontWeight.bold, color: Colors.grey),
                            ),
                            SizedBox(height: 6.h),
                            SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Row(
                                children: microPeriods.map((p) {
                                  final isCurrent = p['is_current'] == true;
                                  return Container(
                                    margin: EdgeInsets.only(right: 6.w),
                                    padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 6.h),
                                    decoration: BoxDecoration(
                                      color: isCurrent
                                          ? color
                                          : (isDark ? const Color(0xFF1E293B) : Colors.white),
                                      borderRadius: BorderRadius.circular(8.r),
                                      border: Border.all(
                                        color: isCurrent ? color : (isDark ? Colors.white24 : Colors.black12),
                                        width: isCurrent ? 1.5 : 1,
                                      ),
                                    ),
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          p['sign_name'].toString(),
                                          style: GoogleFonts.outfit(
                                            fontSize: 11.sp,
                                            fontWeight: FontWeight.bold,
                                            color: isCurrent ? Colors.white : (isDark ? Colors.white70 : Colors.black87),
                                          ),
                                        ),
                                        SizedBox(height: 2.h),
                                        Text(
                                          '${p['start_date'] ?? ''}',
                                          style: GoogleFonts.outfit(
                                            fontSize: 9.sp,
                                            color: isCurrent ? Colors.white.withValues(alpha: 0.9) : Colors.grey,
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                }).toList(),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),

            // Expandable Major Progression Timeline
            if (timeline.isNotEmpty)
              ExpansionTile(
                title: Text(
                  'Full Major Progression Timeline',
                  style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 13.sp, color: color),
                ),
                tilePadding: EdgeInsets.symmetric(horizontal: 16.w),
                children: timeline.map((round) {
                  final isCurrentMajor = round['progression_number'] == (data['current_cycle'] ?? data['cycle']);
                  return Container(
                    padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
                    color: isCurrentMajor ? color.withValues(alpha: 0.08) : Colors.transparent,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 22.w,
                          height: 22.h,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: isCurrentMajor ? color : (isDark ? Colors.white12 : Colors.grey.shade200),
                            shape: BoxShape.circle,
                          ),
                          child: Text(
                            '${round['progression_number']}',
                            style: GoogleFonts.outfit(
                              fontSize: 10.sp,
                              fontWeight: FontWeight.bold,
                              color: isCurrentMajor ? Colors.white : (isDark ? Colors.white70 : Colors.black87),
                            ),
                          ),
                        ),
                        SizedBox(width: 10.w),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    '${round['sign_name']} (Sign ${round['sign_index']})',
                                    style: GoogleFonts.outfit(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 12.sp,
                                      color: isCurrentMajor ? color : null,
                                    ),
                                  ),
                                  Text(
                                    'Age: ${round['age_start']}y - ${round['age_end']}y',
                                    style: GoogleFonts.outfit(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 11.sp,
                                      color: isCurrentMajor ? color : Colors.grey,
                                    ),
                                  ),
                                ],
                              ),
                              if (round['rule_detail'] != null)
                                Text(
                                  round['rule_detail'].toString(),
                                  style: GoogleFonts.outfit(fontSize: 10.sp, color: isDark ? Colors.white60 : Colors.black54),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
          ],
        ),
      );
    }

    final bnnSubTabs = [
      'Progressive Chart',
      'Progression Timeline',
      'Jupiter (Jeeva)',
      'Saturn (Karma)',
      'Rahu & Ketu',
      'Trine Groups',
      'Relationships',
      'Events',
    ];
    final activeSubTabIndex = _bnnSubTabIndex.clamp(0, bnnSubTabs.length - 1);

    return ListView(
      padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 16.h),
      children: [
        // Time Travel UI
        Container(
          padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
          margin: EdgeInsets.only(bottom: 12.h),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: isDark ? [const Color(0xFF1E293B), const Color(0xFF0F172A)] : [Colors.white, const Color(0xFFF8FAFC)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(16.r),
            border: Border.all(color: const Color(0xFF4338CA).withValues(alpha: 0.3)),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Time Travel Progression',
                      style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 13.5.sp),
                      overflow: TextOverflow.ellipsis,
                    ),
                    SizedBox(height: 2.h),
                    Text(
                      ageVal != null ? 'Age: $ageVal yrs' : 'Year: $_bnnTargetYear',
                      style: GoogleFonts.outfit(fontSize: 12.sp, color: const Color(0xFF4338CA), fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
              SizedBox(width: 8.w),
              Container(
                padding: EdgeInsets.symmetric(horizontal: 4.w, vertical: 2.h),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF0F172A) : const Color(0xFFEEF2FF),
                  borderRadius: BorderRadius.circular(10.r),
                  border: Border.all(color: const Color(0xFF4338CA).withValues(alpha: 0.2)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      icon: Icon(Icons.remove_circle_outline, size: 20.sp, color: const Color(0xFF4338CA)),
                      padding: EdgeInsets.all(4.w),
                      constraints: const BoxConstraints(),
                      onPressed: _isScrubbingBnn ? null : () => _changeBnnTargetYear(-1),
                    ),
                    Padding(
                      padding: EdgeInsets.symmetric(horizontal: 6.w),
                      child: _isScrubbingBnn 
                        ? SizedBox(width: 16.w, height: 16.h, child: const CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF4338CA)))
                        : Text('$_bnnTargetYear', style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 15.sp, color: const Color(0xFF4338CA))),
                    ),
                    IconButton(
                      icon: Icon(Icons.add_circle_outline, size: 20.sp, color: const Color(0xFF4338CA)),
                      padding: EdgeInsets.all(4.w),
                      constraints: const BoxConstraints(),
                      onPressed: _isScrubbingBnn ? null : () => _changeBnnTargetYear(1),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        // 3-Level Progression Hierarchy Selector (Major / Minor / Micro)
        Container(
          margin: EdgeInsets.only(bottom: 12.h),
          padding: EdgeInsets.all(4.w),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1E293B) : const Color(0xFFE2E8F0),
            borderRadius: BorderRadius.circular(12.r),
          ),
          child: Row(
            children: [
              Expanded(
                child: GestureDetector(
                  onTap: () => setState(() {
                    _bnnProgressionLevel = 0;
                    _bnnSelectedPeriod = null;
                  }),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    padding: EdgeInsets.symmetric(vertical: 8.h),
                    decoration: BoxDecoration(
                      color: _bnnProgressionLevel == 0 ? const Color(0xFF4338CA) : Colors.transparent,
                      borderRadius: BorderRadius.circular(10.r),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Major Progression',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.outfit(
                            fontWeight: _bnnProgressionLevel == 0 ? FontWeight.bold : FontWeight.w600,
                            fontSize: 10.5.sp,
                            color: _bnnProgressionLevel == 0 ? Colors.white : (isDark ? Colors.white70 : const Color(0xFF475569)),
                          ),
                        ),
                        Text(
                          '12y / 30y',
                          style: GoogleFonts.outfit(
                            fontSize: 9.sp,
                            color: _bnnProgressionLevel == 0 ? Colors.white.withValues(alpha: 0.8) : Colors.grey,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              SizedBox(width: 4.w),
              Expanded(
                child: GestureDetector(
                  onTap: () => setState(() {
                    _bnnProgressionLevel = 1;
                    _bnnSelectedPeriod = null;
                  }),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    padding: EdgeInsets.symmetric(vertical: 8.h),
                    decoration: BoxDecoration(
                      color: _bnnProgressionLevel == 1 ? const Color(0xFF4338CA) : Colors.transparent,
                      borderRadius: BorderRadius.circular(10.r),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Minor Progression',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.outfit(
                            fontWeight: _bnnProgressionLevel == 1 ? FontWeight.bold : FontWeight.w600,
                            fontSize: 10.5.sp,
                            color: _bnnProgressionLevel == 1 ? Colors.white : (isDark ? Colors.white70 : const Color(0xFF475569)),
                          ),
                        ),
                        Text(
                          '1.0y / 2.5y',
                          style: GoogleFonts.outfit(
                            fontSize: 9.sp,
                            color: _bnnProgressionLevel == 1 ? Colors.white.withValues(alpha: 0.8) : Colors.grey,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              SizedBox(width: 4.w),
              Expanded(
                child: GestureDetector(
                  onTap: () => setState(() {
                    _bnnProgressionLevel = 2;
                    _bnnSelectedPeriod = null;
                  }),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    padding: EdgeInsets.symmetric(vertical: 8.h),
                    decoration: BoxDecoration(
                      color: _bnnProgressionLevel == 2 ? const Color(0xFF4338CA) : Colors.transparent,
                      borderRadius: BorderRadius.circular(10.r),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Micro Progression',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.outfit(
                            fontWeight: _bnnProgressionLevel == 2 ? FontWeight.bold : FontWeight.w600,
                            fontSize: 10.5.sp,
                            color: _bnnProgressionLevel == 2 ? Colors.white : (isDark ? Colors.white70 : const Color(0xFF475569)),
                          ),
                        ),
                        Text(
                          '1.0m / 2.5m',
                          style: GoogleFonts.outfit(
                            fontSize: 9.sp,
                            color: _bnnProgressionLevel == 2 ? Colors.white.withValues(alpha: 0.8) : Colors.grey,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),

        // Active Hierarchy Path & Status Banner
        Container(
          margin: EdgeInsets.only(bottom: 12.h),
          padding: EdgeInsets.all(12.w),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1E293B) : const Color(0xFFEEF2FF),
            borderRadius: BorderRadius.circular(14.r),
            border: Border.all(color: const Color(0xFF4338CA).withValues(alpha: 0.25)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 6.w,
                runSpacing: 4.h,
                children: [
                  GestureDetector(
                    onTap: () => setState(() {
                      _bnnProgressionLevel = 0;
                      _bnnSelectedPeriod = null;
                    }),
                    child: Container(
                      padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 3.h),
                      decoration: BoxDecoration(
                        color: _bnnProgressionLevel == 0 && _bnnSelectedPeriod == null ? const Color(0xFF4338CA) : (isDark ? const Color(0xFF0F172A) : Colors.white),
                        borderRadius: BorderRadius.circular(6.r),
                        border: Border.all(color: _bnnProgressionLevel == 0 ? const Color(0xFF4338CA) : Colors.grey.withValues(alpha: 0.3)),
                      ),
                      child: Text(
                        'Major: $majorSign',
                        style: GoogleFonts.outfit(
                          fontSize: 10.5.sp,
                          fontWeight: _bnnProgressionLevel == 0 ? FontWeight.bold : FontWeight.w500,
                          color: _bnnProgressionLevel == 0 && _bnnSelectedPeriod == null ? Colors.white : (isDark ? Colors.white70 : Colors.black87),
                        ),
                      ),
                    ),
                  ),
                  Icon(Icons.chevron_right_rounded, size: 14.sp, color: Colors.grey),
                  GestureDetector(
                    onTap: () => setState(() {
                      _bnnProgressionLevel = 1;
                      _bnnSelectedPeriod = null;
                    }),
                    child: Container(
                      padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 3.h),
                      decoration: BoxDecoration(
                        color: _bnnProgressionLevel == 1 && _bnnSelectedPeriod == null ? const Color(0xFF4338CA) : (isDark ? const Color(0xFF0F172A) : Colors.white),
                        borderRadius: BorderRadius.circular(6.r),
                        border: Border.all(color: _bnnProgressionLevel == 1 ? const Color(0xFF4338CA) : Colors.grey.withValues(alpha: 0.3)),
                      ),
                      child: Text(
                        'Minor: $minorSign',
                        style: GoogleFonts.outfit(
                          fontSize: 10.5.sp,
                          fontWeight: _bnnProgressionLevel == 1 ? FontWeight.bold : FontWeight.w500,
                          color: _bnnProgressionLevel == 1 && _bnnSelectedPeriod == null ? Colors.white : (isDark ? Colors.white70 : Colors.black87),
                        ),
                      ),
                    ),
                  ),
                  Icon(Icons.chevron_right_rounded, size: 14.sp, color: Colors.grey),
                  GestureDetector(
                    onTap: () => setState(() {
                      _bnnProgressionLevel = 2;
                      _bnnSelectedPeriod = null;
                    }),
                    child: Container(
                      padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 3.h),
                      decoration: BoxDecoration(
                        color: _bnnProgressionLevel == 2 && _bnnSelectedPeriod == null ? const Color(0xFF4338CA) : (isDark ? const Color(0xFF0F172A) : Colors.white),
                        borderRadius: BorderRadius.circular(6.r),
                        border: Border.all(color: _bnnProgressionLevel == 2 ? const Color(0xFF4338CA) : Colors.grey.withValues(alpha: 0.3)),
                      ),
                      child: Text(
                        'Micro: $microSign',
                        style: GoogleFonts.outfit(
                          fontSize: 10.5.sp,
                          fontWeight: _bnnProgressionLevel == 2 ? FontWeight.bold : FontWeight.w500,
                          color: _bnnProgressionLevel == 2 && _bnnSelectedPeriod == null ? Colors.white : (isDark ? Colors.white70 : Colors.black87),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              SizedBox(height: 8.h),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _bnnSelectedPeriod != null
                              ? 'CUSTOM VIEW: ${_bnnSelectedPeriod!['sign_name']} (${_bnnSelectedPeriod!['level']?.toString().toUpperCase()})'
                              : (_bnnProgressionLevel == 0 ? 'ACTIVE: MAJOR PROGRESSION' : (_bnnProgressionLevel == 1 ? 'ACTIVE: MINOR PROGRESSION' : 'ACTIVE: MICRO PROGRESSION')),
                          style: GoogleFonts.outfit(fontSize: 11.sp, fontWeight: FontWeight.bold, color: const Color(0xFF4338CA)),
                        ),
                        SizedBox(height: 2.h),
                        Text(
                          _bnnSelectedPeriod != null
                              ? formatPeriodSubtitle(_bnnSelectedPeriod)
                              : (_bnnProgressionLevel == 0
                                  ? (majorMap.isNotEmpty ? formatPeriodSubtitle(majorMap) : 'Age ${overview['age'] ?? ''}y')
                                  : (_bnnProgressionLevel == 1
                                      ? (minorMap.isNotEmpty ? formatPeriodSubtitle(minorMap) : formatPeriodSubtitle(majorMap))
                                      : (microMap.isNotEmpty ? formatPeriodSubtitle(microMap) : formatPeriodSubtitle(minorMap)))),
                          style: GoogleFonts.outfit(fontSize: 10.sp, color: isDark ? Colors.white60 : Colors.black54),
                        ),
                      ],
                    ),
                  ),
                  if (_bnnSelectedPeriod != null)
                    GestureDetector(
                      onTap: () => setState(() => _bnnSelectedPeriod = null),
                      child: Container(
                        padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
                        decoration: BoxDecoration(
                          color: const Color(0xFF4338CA),
                          borderRadius: BorderRadius.circular(6.r),
                        ),
                        child: Text(
                          'Reset',
                          style: GoogleFonts.outfit(fontSize: 10.sp, fontWeight: FontWeight.bold, color: Colors.white),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),

        // Sub-tabs navigation bar (Image 2 format)
        Container(
          height: 46.h,
          margin: EdgeInsets.only(bottom: 16.h),
          padding: EdgeInsets.all(4.w),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1E293B) : const Color(0xFFE2E8F0),
            borderRadius: BorderRadius.circular(12.r),
          ),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: Row(
              children: List.generate(bnnSubTabs.length, (index) {
                final isSelected = activeSubTabIndex == index;
                return GestureDetector(
                  onTap: () => setState(() => _bnnSubTabIndex = index),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
                    decoration: BoxDecoration(
                      color: isSelected ? const Color(0xFF4F46E5) : Colors.transparent,
                      borderRadius: BorderRadius.circular(10.r),
                    ),
                    child: Text(
                      bnnSubTabs[index],
                      style: GoogleFonts.outfit(
                        fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                        fontSize: 13.5.sp,
                        color: isSelected
                            ? Colors.white
                            : (isDark ? Colors.white54 : const Color(0xFF64748B)),
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),
        ),

        // Tab Content
        if (activeSubTabIndex == 0) ...[
          // Progressive Chart (Dynamically Populated)
          Container(
            padding: EdgeInsets.all(16.w),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF1E293B) : Colors.white,
              borderRadius: BorderRadius.circular(16.r),
              border: Border.all(color: const Color(0xFF4338CA).withValues(alpha: 0.3)),
            ),
            child: Column(
              children: [
                buildCardTitle(
                  _bnnSelectedPeriod != null
                      ? 'Progressive Chart (BNN) — ${_bnnSelectedPeriod!['sign_name']} (${_bnnSelectedPeriod!['level']?.toString().toUpperCase()})'
                      : (_bnnProgressionLevel == 0
                          ? 'Progressive Chart (BNN) — Major (12y)'
                          : (_bnnProgressionLevel == 1
                              ? 'Progressive Chart (BNN) — Minor (1y)'
                              : 'Progressive Chart (BNN) — Micro (1m)')),
                  Icons.grid_on_rounded,
                  const Color(0xFF4338CA),
                ),
                KundliInteractiveChart(
                  chartStyle: _currentChartStyle,
                  isDark: isDark,
                  chartTypeKey: 'BNN',
                  showUpagrahas: false,
                  showDegrees: _showDegreesOnChart,
                  kundliData: chartData,
                ),
              ],
            ),
          ),
          SizedBox(height: 16.h),

          // Progressive Planetary Positions for the Active Level (Major, Minor, Micro)
          Container(
            margin: EdgeInsets.only(bottom: 16.h),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF1E293B) : Colors.white,
              borderRadius: BorderRadius.circular(16.r),
              border: Border.all(color: const Color(0xFF4338CA).withValues(alpha: 0.3)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.03),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: EdgeInsets.fromLTRB(16.w, 14.h, 16.w, 8.h),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Text(
                          'Progressive Positions ($activeLevelTitle)',
                          style: GoogleFonts.outfit(
                            fontWeight: FontWeight.bold,
                            fontSize: 14.5.sp,
                            color: const Color(0xFF4338CA),
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Container(
                        padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 3.h),
                        decoration: BoxDecoration(
                          color: const Color(0xFF4338CA).withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(6.r),
                        ),
                        child: Text(
                          _bnnProgressionLevel == 0 ? '12y / 30y Cycle' : (_bnnProgressionLevel == 1 ? 'Annual 1.0y' : 'Monthly 1.0m'),
                          style: GoogleFonts.outfit(
                            fontWeight: FontWeight.bold,
                            fontSize: 10.sp,
                            color: const Color(0xFF4338CA),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16.w),
                  child: Text(
                    'Planetary positions calculated dynamically from backend for the active level.',
                    style: GoogleFonts.outfit(fontSize: 10.5.sp, color: isDark ? Colors.white60 : Colors.black54),
                  ),
                ),
                SizedBox(height: 8.h),
                Container(
                  padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF1F5F9),
                    border: Border(
                      top: BorderSide(color: isDark ? Colors.white12 : Colors.black12),
                      bottom: BorderSide(color: isDark ? Colors.white12 : Colors.black12),
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(flex: 3, child: Text('Planet', style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 11.sp))),
                      Expanded(flex: 3, child: Text('Progressed Sign', style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 11.sp))),
                      Expanded(flex: 3, child: Text('Degree', style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 11.sp))),
                      Expanded(flex: 2, child: Text('Status', textAlign: TextAlign.right, style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 11.sp))),
                    ],
                  ),
                ),
                ...currentProgressedPlanets.map((p) {
                  final isProg = p['progression_level'] != null;
                  return Container(
                    padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
                    decoration: BoxDecoration(
                      color: isProg ? const Color(0xFF4338CA).withValues(alpha: 0.04) : Colors.transparent,
                      border: Border(bottom: BorderSide(color: isDark ? Colors.white10 : Colors.black12)),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          flex: 3,
                          child: Row(
                            children: [
                              Text(
                                p['planet'].toString(),
                                style: GoogleFonts.outfit(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12.sp,
                                  color: isProg ? const Color(0xFF4338CA) : (p['retrograde'] == true ? Colors.red : null),
                                ),
                              ),
                              if (isProg) ...[
                                SizedBox(width: 4.w),
                                Container(
                                  padding: EdgeInsets.symmetric(horizontal: 4.w, vertical: 1.h),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF10B981).withValues(alpha: 0.15),
                                    borderRadius: BorderRadius.circular(3.r),
                                  ),
                                  child: Text('Prog', style: GoogleFonts.outfit(fontSize: 8.sp, fontWeight: FontWeight.bold, color: const Color(0xFF10B981))),
                                ),
                              ],
                            ],
                          ),
                        ),
                        Expanded(
                          flex: 3,
                          child: Text(
                            p['sign'].toString(),
                            style: GoogleFonts.outfit(
                              fontSize: 12.sp,
                              fontWeight: isProg ? FontWeight.bold : FontWeight.normal,
                              color: isProg ? const Color(0xFF4338CA) : null,
                            ),
                          ),
                        ),
                        Expanded(
                          flex: 3,
                          child: Text(
                            p['degree']?.toString() ?? '',
                            style: GoogleFonts.outfit(fontSize: 11.sp, color: Colors.blue),
                          ),
                        ),
                        Expanded(
                          flex: 2,
                          child: Text(
                            p['retrograde'] == true ? '(R)' : 'Direct',
                            textAlign: TextAlign.right,
                            style: GoogleFonts.outfit(
                              fontSize: 10.5.sp,
                              color: p['retrograde'] == true ? Colors.red : (isDark ? Colors.white70 : Colors.black54),
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }),
              ],
            ),
          ),

          // Natal Planetary Positions (Birth Reference)
          ExpansionTile(
            initiallyExpanded: false,
            title: Text('Natal Planetary Positions (Birth Reference)', style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 15.sp)),
            collapsedBackgroundColor: isDark ? const Color(0xFF1E293B) : const Color(0xFFF8FAFC),
            backgroundColor: isDark ? const Color(0xFF1E293B) : Colors.white,
            children: natalPlanets.map((p) {
              return Container(
                padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
                decoration: BoxDecoration(border: Border(bottom: BorderSide(color: isDark ? Colors.white12 : Colors.black12))),
                child: Row(
                  children: [
                    Expanded(flex: 2, child: Text(p['planet'].toString(), style: GoogleFonts.outfit(fontWeight: FontWeight.bold, color: p['retrograde'] == true ? Colors.red : null))),
                    Expanded(flex: 2, child: Text(p['sign'].toString())),
                    Expanded(flex: 2, child: Text(p['degree'].toString(), style: GoogleFonts.outfit(color: Colors.blue))),
                    Expanded(flex: 2, child: Text(p['retrograde'] == true ? '(R)' : 'Direct', style: GoogleFonts.outfit(fontSize: 11.sp))),
                  ],
                ),
              );
            }).toList(),
          ),
        ] else if (activeSubTabIndex == 1) ...[
          // Progression Timeline Hierarchy (Table Format)
          Builder(
            builder: (context) {
              final planetKey = _bnnSelectedPlanet.toLowerCase().trim();
              final Map<String, dynamic> currentProg = (progressions[planetKey] as Map<String, dynamic>?) ?? jupProgression;
              final List<dynamic> timelineData = (currentProg['timeline'] as List<dynamic>?) ?? [];
              final String currentPlanetName = _bnnSelectedPlanet.isNotEmpty ? _bnnSelectedPlanet : 'Jupiter';

              return Container(
                padding: EdgeInsets.all(16.w),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF1E293B) : Colors.white,
                  borderRadius: BorderRadius.circular(16.r),
                  border: Border.all(color: const Color(0xFF4338CA).withValues(alpha: 0.3)),
                  boxShadow: [
                    BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 10, offset: const Offset(0, 4)),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    buildCardTitle('Progression Timeline Table', Icons.table_chart_rounded, const Color(0xFF4338CA)),
                    Text(
                      '3-level progression table (Major › Minor › Micro). Tap any row or action to inspect its progressive chart.',
                      style: GoogleFonts.outfit(fontSize: 11.sp, color: isDark ? Colors.white60 : Colors.black54),
                    ),
                    SizedBox(height: 12.h),

                    // Planet Filter Chips
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      physics: const BouncingScrollPhysics(),
                      child: Row(
                        children: [
                          {'name': 'Jupiter', 'label': 'Jupiter (12y)', 'color': const Color(0xFFD97706)},
                          {'name': 'Saturn', 'label': 'Saturn (30y)', 'color': const Color(0xFF2563EB)},
                          {'name': 'Rahu', 'label': 'Rahu (18y)', 'color': const Color(0xFF7C3AED)},
                        ].map((p) {
                          final isSelected = currentPlanetName.toLowerCase() == p['name']!.toString().toLowerCase();
                          final pColor = p['color'] as Color;
                          return GestureDetector(
                            onTap: () => setState(() {
                              _bnnSelectedPlanet = p['name']!.toString();
                              _bnnSelectedPeriod = null;
                            }),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              margin: EdgeInsets.only(right: 8.w),
                              padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 6.h),
                              decoration: BoxDecoration(
                                color: isSelected ? pColor : (isDark ? const Color(0xFF0F172A) : const Color(0xFFF1F5F9)),
                                borderRadius: BorderRadius.circular(20.r),
                                border: Border.all(color: isSelected ? pColor : (isDark ? Colors.white12 : Colors.black12)),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.circle, size: 8.sp, color: isSelected ? Colors.white : pColor),
                                  SizedBox(width: 6.w),
                                  Text(
                                    p['label']!.toString(),
                                    style: GoogleFonts.outfit(
                                      fontSize: 11.5.sp,
                                      fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                                      color: isSelected ? Colors.white : (isDark ? Colors.white70 : Colors.black87),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                    SizedBox(height: 14.h),

                    // Beautiful Responsive Full-Width Master Table
                    Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12.r),
                        border: Border.all(color: isDark ? const Color(0xFF334155) : const Color(0xFFCBD5E1)),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Column(
                        children: [
                          // Master Table Header Row
                          Container(
                            decoration: const BoxDecoration(
                              gradient: LinearGradient(
                                colors: [Color(0xFF3730A3), Color(0xFF4338CA)],
                                begin: Alignment.centerLeft,
                                end: Alignment.centerRight,
                              ),
                            ),
                            padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 10.h),
                            child: Row(
                              children: [
                                SizedBox(
                                  width: 32.w,
                                  child: Text('#', style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 11.sp, color: Colors.white)),
                                ),
                                Expanded(
                                  flex: 6,
                                  child: Text('Sign & Age', style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 11.sp, color: Colors.white)),
                                ),
                                Expanded(
                                  flex: 4,
                                  child: Text('Calendar Dates', style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 11.sp, color: Colors.white)),
                                ),
                                SizedBox(
                                  width: 84.w,
                                  child: Text('Action', textAlign: TextAlign.right, style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 11.sp, color: Colors.white)),
                                ),
                              ],
                            ),
                          ),

                          // Table Body Rows (Major Cycles)
                          ...timelineData.asMap().entries.map((entry) {
                            final roundIndex = entry.key;
                            final round = entry.value;
                            final isMajActive = round['is_current'] == true;
                            final minors = (round['minor_periods'] as List<dynamic>?) ?? [];
                            final isMajExpanded = _bnnExpandedMajorStep == round['progression_number'];

                            return Column(
                              children: [
                                // Major Cycle Row
                                InkWell(
                                  onTap: () {
                                    setState(() {
                                      _bnnExpandedMajorStep = isMajExpanded ? null : round['progression_number'];
                                    });
                                  },
                                  child: Container(
                                    padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 9.h),
                                    decoration: BoxDecoration(
                                      color: isMajActive
                                          ? const Color(0xFF4338CA).withValues(alpha: 0.08)
                                          : (roundIndex.isEven
                                              ? (isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC))
                                              : (isDark ? const Color(0xFF1E293B) : Colors.white)),
                                      border: Border(
                                        left: BorderSide(
                                          color: isMajActive ? const Color(0xFF4338CA) : Colors.transparent,
                                          width: 3.5.w,
                                        ),
                                        bottom: BorderSide(
                                          color: isDark ? Colors.white10 : const Color(0xFFE2E8F0),
                                        ),
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        // Cycle Number & Status
                                        SizedBox(
                                          width: 32.w,
                                          child: Container(
                                            width: 22.w,
                                            height: 22.w,
                                            alignment: Alignment.center,
                                            decoration: BoxDecoration(
                                              color: isMajActive ? const Color(0xFF4338CA) : (isDark ? Colors.white12 : Colors.grey.shade300),
                                              shape: BoxShape.circle,
                                            ),
                                            child: Text(
                                              '${round['progression_number']}',
                                              style: GoogleFonts.outfit(
                                                fontSize: 10.sp,
                                                fontWeight: FontWeight.bold,
                                                color: isMajActive ? Colors.white : (isDark ? Colors.white70 : Colors.black87),
                                              ),
                                            ),
                                          ),
                                        ),

                                        // Progressed Sign & Age
                                        Expanded(
                                          flex: 6,
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Wrap(
                                                crossAxisAlignment: WrapCrossAlignment.center,
                                                spacing: 4.w,
                                                runSpacing: 2.h,
                                                children: [
                                                  Text(
                                                    '${round['sign_name']}',
                                                    style: GoogleFonts.outfit(
                                                      fontWeight: FontWeight.bold,
                                                      fontSize: 12.sp,
                                                      color: isMajActive ? const Color(0xFF4338CA) : (isDark ? Colors.white : Colors.black87),
                                                    ),
                                                  ),
                                                  if (isMajActive)
                                                    Container(
                                                      padding: EdgeInsets.symmetric(horizontal: 4.w, vertical: 1.h),
                                                      decoration: BoxDecoration(
                                                        color: const Color(0xFF10B981).withValues(alpha: 0.15),
                                                        borderRadius: BorderRadius.circular(4.r),
                                                      ),
                                                      child: Text('Live', style: GoogleFonts.outfit(fontSize: 8.sp, fontWeight: FontWeight.bold, color: const Color(0xFF10B981))),
                                                    ),
                                                ],
                                              ),
                                              Text(
                                                '${round['age_start']}y - ${round['age_end']}y (${round['duration']}y)',
                                                style: GoogleFonts.outfit(fontSize: 9.5.sp, color: Colors.grey),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ],
                                          ),
                                        ),

                                        // Dates
                                        Expanded(
                                          flex: 4,
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                '${round['start_date'] ?? ''}',
                                                style: GoogleFonts.outfit(fontSize: 10.sp, fontWeight: FontWeight.w600, color: isDark ? Colors.white70 : Colors.black87),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                              Text(
                                                '→ ${round['end_date'] ?? ''}',
                                                style: GoogleFonts.outfit(fontSize: 9.5.sp, color: Colors.grey),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ],
                                          ),
                                        ),

                                        // Actions: Chart + Accordion
                                        SizedBox(
                                          width: 84.w,
                                          child: Row(
                                            mainAxisAlignment: MainAxisAlignment.end,
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              InkWell(
                                                onTap: () {
                                                  setState(() {
                                                    _bnnSelectedPeriod = round;
                                                    _bnnSelectedPlanet = currentPlanetName;
                                                    _bnnSubTabIndex = 0;
                                                  });
                                                },
                                                borderRadius: BorderRadius.circular(5.r),
                                                child: Container(
                                                  padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 3.h),
                                                  decoration: BoxDecoration(
                                                    color: const Color(0xFF4338CA).withValues(alpha: 0.12),
                                                    borderRadius: BorderRadius.circular(5.r),
                                                  ),
                                                  child: Row(
                                                    mainAxisSize: MainAxisSize.min,
                                                    children: [
                                                      Icon(Icons.grid_on_rounded, size: 10.sp, color: const Color(0xFF4338CA)),
                                                      SizedBox(width: 2.w),
                                                      Text('Chart', style: GoogleFonts.outfit(fontSize: 9.sp, fontWeight: FontWeight.bold, color: const Color(0xFF4338CA))),
                                                    ],
                                                  ),
                                                ),
                                              ),
                                              SizedBox(width: 4.w),
                                              InkWell(
                                                onTap: () {
                                                  setState(() {
                                                    _bnnExpandedMajorStep = isMajExpanded ? null : round['progression_number'];
                                                  });
                                                },
                                                borderRadius: BorderRadius.circular(5.r),
                                                child: Container(
                                                  padding: EdgeInsets.symmetric(horizontal: 4.w, vertical: 3.h),
                                                  decoration: BoxDecoration(
                                                    color: isMajExpanded ? const Color(0xFF4338CA) : Colors.transparent,
                                                    borderRadius: BorderRadius.circular(5.r),
                                                    border: Border.all(color: isMajExpanded ? const Color(0xFF4338CA) : Colors.grey.withValues(alpha: 0.4)),
                                                  ),
                                                  child: Icon(
                                                    isMajExpanded ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded,
                                                    size: 15.sp,
                                                    color: isMajExpanded ? Colors.white : Colors.grey,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),

                                // Sub-Table for 12 Minor Progression Periods
                                if (isMajExpanded && minors.isNotEmpty)
                                  Container(
                                    color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF1F5F9),
                                    padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 8.h),
                                    child: Column(
                                      children: [
                                        // Sub-Table Header
                                        Container(
                                          padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 6.h),
                                          margin: EdgeInsets.only(bottom: 4.h),
                                          decoration: BoxDecoration(
                                            color: isDark ? const Color(0xFF1E293B) : const Color(0xFFE2E8F0),
                                            borderRadius: BorderRadius.circular(6.r),
                                          ),
                                          child: Row(
                                            children: [
                                              SizedBox(width: 24.w, child: Text('#', style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 10.sp))),
                                              Expanded(flex: 6, child: Text('Minor Sign & Age', style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 10.sp))),
                                              Expanded(flex: 4, child: Text('Minor Dates', style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 10.sp))),
                                              SizedBox(width: 80.w, child: Text('Action', textAlign: TextAlign.right, style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 10.sp))),
                                            ],
                                          ),
                                        ),

                                        // 12 Minor Rows
                                        ...minors.map((minItem) {
                                          final isMinActive = minItem['is_current'] == true;
                                          final micros = (minItem['micro_periods'] as List<dynamic>?) ?? [];
                                          final isMinExpanded = _bnnExpandedMinorStep == minItem['step'] && isMajExpanded;

                                          return Column(
                                            children: [
                                              Container(
                                                padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 6.h),
                                                decoration: BoxDecoration(
                                                  color: isMinActive
                                                      ? const Color(0xFF4338CA).withValues(alpha: 0.08)
                                                      : (isDark ? const Color(0xFF131D36) : Colors.white),
                                                  border: Border(bottom: BorderSide(color: isDark ? Colors.white10 : Colors.black12)),
                                                ),
                                                child: Row(
                                                  children: [
                                                    SizedBox(
                                                      width: 24.w,
                                                      child: Text('${minItem['step']}.', style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 10.sp)),
                                                    ),
                                                    Expanded(
                                                      flex: 6,
                                                      child: Column(
                                                        crossAxisAlignment: CrossAxisAlignment.start,
                                                        children: [
                                                          Wrap(
                                                            crossAxisAlignment: WrapCrossAlignment.center,
                                                            spacing: 3.w,
                                                            runSpacing: 2.h,
                                                            children: [
                                                              Text(
                                                                '${minItem['sign_name']}',
                                                                style: GoogleFonts.outfit(
                                                                  fontWeight: isMinActive ? FontWeight.bold : FontWeight.w600,
                                                                  fontSize: 10.5.sp,
                                                                  color: isMinActive ? const Color(0xFF4338CA) : null,
                                                                ),
                                                              ),
                                                              if (isMinActive)
                                                                Container(
                                                                  padding: EdgeInsets.symmetric(horizontal: 3.w, vertical: 1.h),
                                                                  decoration: BoxDecoration(color: const Color(0xFF10B981).withValues(alpha: 0.2), borderRadius: BorderRadius.circular(3.r)),
                                                                  child: Text('Live', style: GoogleFonts.outfit(fontSize: 7.5.sp, fontWeight: FontWeight.bold, color: const Color(0xFF10B981))),
                                                                ),
                                                            ],
                                                          ),
                                                          Text('${minItem['age_start']}y - ${minItem['age_end']}y', style: GoogleFonts.outfit(fontSize: 9.sp, color: Colors.grey), maxLines: 1, overflow: TextOverflow.ellipsis),
                                                        ],
                                                      ),
                                                    ),
                                                    Expanded(
                                                      flex: 4,
                                                      child: Text(
                                                        '${minItem['start_date'] ?? ''}\n→ ${minItem['end_date'] ?? ''}',
                                                        style: GoogleFonts.outfit(fontSize: 9.sp, color: isDark ? Colors.white70 : Colors.black87),
                                                        maxLines: 2,
                                                        overflow: TextOverflow.ellipsis,
                                                      ),
                                                    ),
                                                    SizedBox(
                                                      width: 80.w,
                                                      child: Row(
                                                        mainAxisAlignment: MainAxisAlignment.end,
                                                        mainAxisSize: MainAxisSize.min,
                                                        children: [
                                                          InkWell(
                                                            onTap: () {
                                                              setState(() {
                                                                _bnnSelectedPeriod = minItem;
                                                                _bnnSelectedPlanet = currentPlanetName;
                                                                _bnnSubTabIndex = 0;
                                                              });
                                                            },
                                                            borderRadius: BorderRadius.circular(4.r),
                                                            child: Container(
                                                              padding: EdgeInsets.symmetric(horizontal: 5.w, vertical: 2.5.h),
                                                              decoration: BoxDecoration(color: const Color(0xFF4338CA).withValues(alpha: 0.1), borderRadius: BorderRadius.circular(4.r)),
                                                              child: Text('Chart', style: GoogleFonts.outfit(fontSize: 8.5.sp, fontWeight: FontWeight.bold, color: const Color(0xFF4338CA))),
                                                            ),
                                                          ),
                                                          SizedBox(width: 3.w),
                                                          InkWell(
                                                            onTap: () {
                                                              setState(() {
                                                                _bnnExpandedMinorStep = isMinExpanded ? null : minItem['step'];
                                                              });
                                                            },
                                                            borderRadius: BorderRadius.circular(4.r),
                                                            child: Container(
                                                              padding: EdgeInsets.symmetric(horizontal: 4.w, vertical: 2.5.h),
                                                              decoration: BoxDecoration(
                                                                color: isMinExpanded ? const Color(0xFF4338CA) : Colors.transparent,
                                                                borderRadius: BorderRadius.circular(4.r),
                                                                border: Border.all(color: isMinExpanded ? const Color(0xFF4338CA) : Colors.grey.withValues(alpha: 0.4)),
                                                              ),
                                                              child: Icon(
                                                                isMinExpanded ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down,
                                                                size: 13.sp,
                                                                color: isMinExpanded ? Colors.white : Colors.grey,
                                                              ),
                                                            ),
                                                          ),
                                                        ],
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),

                                              // 12 Micro Sub-division Grid / Chips
                                              if (isMinExpanded && micros.isNotEmpty)
                                                Container(
                                                  padding: EdgeInsets.all(8.w),
                                                  color: isDark ? const Color(0xFF0A0F1D) : const Color(0xFFE0E7FF).withValues(alpha: 0.4),
                                                  child: Column(
                                                    crossAxisAlignment: CrossAxisAlignment.start,
                                                    children: [
                                                      Text('12 Micro Periods (1.0m / step):', style: GoogleFonts.outfit(fontSize: 9.5.sp, fontWeight: FontWeight.bold, color: const Color(0xFF4338CA))),
                                                      SizedBox(height: 6.h),
                                                      Wrap(
                                                        spacing: 5.w,
                                                        runSpacing: 5.h,
                                                        children: micros.map((mic) {
                                                          final isMicActive = mic['is_current'] == true;
                                                          return GestureDetector(
                                                            onTap: () {
                                                              setState(() {
                                                                _bnnSelectedPeriod = mic;
                                                                _bnnSelectedPlanet = currentPlanetName;
                                                                _bnnSubTabIndex = 0;
                                                              });
                                                            },
                                                            child: Container(
                                                              padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 3.h),
                                                              decoration: BoxDecoration(
                                                                color: isMicActive ? const Color(0xFF10B981) : (isDark ? const Color(0xFF1E293B) : Colors.white),
                                                                borderRadius: BorderRadius.circular(4.r),
                                                                border: Border.all(color: isMicActive ? Colors.transparent : Colors.grey.withValues(alpha: 0.3)),
                                                              ),
                                                              child: Text(
                                                                '${mic['step']}. ${mic['sign_name']} (${mic['start_date'] ?? ''})',
                                                                style: GoogleFonts.outfit(
                                                                  fontSize: 8.5.sp,
                                                                  fontWeight: isMicActive ? FontWeight.bold : FontWeight.w500,
                                                                  color: isMicActive ? Colors.white : (isDark ? Colors.white70 : Colors.black87),
                                                                ),
                                                              ),
                                                            ),
                                                          );
                                                        }).toList(),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                            ],
                                          );
                                        }).toList(),
                                      ],
                                    ),
                                  ),
                              ],
                            );
                          }).toList(),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ] else if (activeSubTabIndex == 2) ...[
          // Jupiter Progression (Jeeva)
          buildProgressionCard(
            title: 'Jupiter Progression (Jeeva)',
            subtitle: 'Life Path, Wisdom & Major Evolution (12y Major / 1y Minor)',
            icon: Icons.loop_rounded,
            color: const Color(0xFFD97706),
            data: jupProgression,
          ),
        ] else if (activeSubTabIndex == 3) ...[
          // Saturn Progression (Karma)
          buildProgressionCard(
            title: 'Saturn Progression (Karma)',
            subtitle: 'Career, Duty & Life Lessons (30y Major / 2.5y Minor)',
            icon: Icons.work_history_rounded,
            color: const Color(0xFF2563EB),
            data: saturnProgression,
          ),
        ] else if (activeSubTabIndex == 4) ...[
          // Rahu Progression (Destiny & Desires)
          buildProgressionCard(
            title: 'Rahu Progression (Destiny & Desires)',
            subtitle: 'Reverse Direction (18y Major / 1.5y Minor)',
            icon: Icons.alt_route_rounded,
            color: const Color(0xFF7C3AED),
            data: rahuProgression,
          ),

          // Ketu Progression (Moksha)
          buildProgressionCard(
            title: 'Ketu Progression (Moksha)',
            subtitle: 'Opposite Rahu - Reverse Direction (18y Major / 1.5y Minor)',
            icon: Icons.spa_rounded,
            color: const Color(0xFF0D9488),
            data: ketuProgression,
          ),
        ] else if (activeSubTabIndex == 5) ...[
          // Trine Groups
          Container(
            padding: EdgeInsets.all(16.w),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF1E293B) : Colors.white,
              borderRadius: BorderRadius.circular(16.r),
              border: Border.all(color: const Color(0xFF059669).withValues(alpha: 0.3)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                buildCardTitle('Directional Trine Groups ($activeLevelTitle)', Icons.explore, const Color(0xFF059669)),
                ...activeTrineGroups.map((g) {
                  return Padding(
                    padding: EdgeInsets.only(bottom: 12.h),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(g['group'].toString(), style: GoogleFonts.outfit(fontWeight: FontWeight.bold, color: const Color(0xFF059669))),
                        Text(g['signs'].toString(), style: GoogleFonts.outfit(fontSize: 11.sp, color: Colors.grey)),
                        SizedBox(height: 4.h),
                        Text(((g['planets'] as List?) ?? []).isEmpty ? 'Empty' : ((g['planets'] as List?) ?? []).join(', '), style: GoogleFonts.outfit(fontWeight: FontWeight.w600)),
                      ],
                    ),
                  );
                }),
              ],
            ),
          ),
        ] else if (activeSubTabIndex == 6) ...[
          // Relationship Matrix
          ExpansionTile(
            initiallyExpanded: true,
            title: Text('BNN Relationship Matrix ($activeLevelTitle)', style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 15.sp)),
            collapsedBackgroundColor: isDark ? const Color(0xFF1E293B) : const Color(0xFFF8FAFC),
            backgroundColor: isDark ? const Color(0xFF1E293B) : Colors.white,
            children: activeRelationships.map((r) {
              final strength = (r['strength_percentage'] as num?)?.toInt() ?? 0;
              Color strengthColor = strength >= 75 ? Colors.green : (strength >= 50 ? Colors.orange : Colors.grey);
              return Container(
                padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
                decoration: BoxDecoration(border: Border(bottom: BorderSide(color: isDark ? Colors.white12 : Colors.black12))),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('${r['planet_a']} + ${r['planet_b']}', style: GoogleFonts.outfit(fontWeight: FontWeight.bold)),
                        Container(
                          padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 2.h),
                          decoration: BoxDecoration(color: strengthColor.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(4.r)),
                          child: Text('$strength%', style: GoogleFonts.outfit(color: strengthColor, fontWeight: FontWeight.bold, fontSize: 11.sp)),
                        )
                      ],
                    ),
                    SizedBox(height: 4.h),
                    Text('${r['relationship_type']} (${r['sign_distance']} signs)', style: GoogleFonts.outfit(fontSize: 11.sp, color: Colors.blue)),
                    Text(r['meaning'].toString(), style: GoogleFonts.outfit(fontSize: 11.sp, color: isDark ? Colors.white70 : Colors.black54)),
                  ],
                ),
              );
            }).toList(),
          ),
        ] else if (activeSubTabIndex == 7) ...[
          // Event Activation
          Container(
            padding: EdgeInsets.all(16.w),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF1E293B) : Colors.white,
              borderRadius: BorderRadius.circular(16.r),
              border: Border.all(color: const Color(0xFFE11D48).withValues(alpha: 0.3)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: buildCardTitle('Event Activation (Dynamic)', Icons.event_available, const Color(0xFFE11D48)),
                    ),
                    InkWell(
                      onTap: () => setState(() => _isBnnEventTableViewMode = !_isBnnEventTableViewMode),
                      borderRadius: BorderRadius.circular(8.r),
                      child: Container(
                        margin: EdgeInsets.only(bottom: 12.h),
                        padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
                        decoration: BoxDecoration(
                          color: const Color(0xFFE11D48).withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(8.r),
                        ),
                        child: Text(
                          _isBnnEventTableViewMode ? 'Card View' : 'Table View',
                          style: GoogleFonts.outfit(fontSize: 10.sp, fontWeight: FontWeight.bold, color: const Color(0xFFE11D48)),
                        ),
                      ),
                    ),
                  ],
                ),
                if (_isBnnEventTableViewMode)
                  Container(
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF1E293B) : Colors.white,
                      borderRadius: BorderRadius.circular(12.r),
                      border: Border.all(color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      children: [
                        Container(
                          color: isDark ? const Color(0xFF334155).withValues(alpha: 0.5) : const Color(0xFFF1F5F9),
                          padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 8.h),
                          child: Row(
                            children: [
                              Expanded(flex: 7, child: Text('Event', style: GoogleFonts.outfit(fontSize: 11.sp, fontWeight: FontWeight.bold, color: isDark ? Colors.white70 : const Color(0xFF334155)))),
                              Expanded(flex: 8, child: Text('Karakas', style: GoogleFonts.outfit(fontSize: 11.sp, fontWeight: FontWeight.bold, color: isDark ? Colors.white70 : const Color(0xFF334155)))),
                              Expanded(flex: 7, child: Text('Potential / Trst', style: GoogleFonts.outfit(fontSize: 11.sp, fontWeight: FontWeight.bold, color: isDark ? Colors.white70 : const Color(0xFF334155)))),
                              Expanded(flex: 6, child: Text('Status', style: GoogleFonts.outfit(fontSize: 11.sp, fontWeight: FontWeight.bold, color: isDark ? Colors.white70 : const Color(0xFF334155)))),
                            ],
                          ),
                        ),
                        ...events.asMap().entries.map((entry) {
                          final idx = entry.key;
                          final e = entry.value;
                          final rowBg = idx.isOdd ? (isDark ? Colors.white.withValues(alpha: 0.02) : const Color(0xFFF8FAFC)) : Colors.transparent;
                          final statusStr = e['status']?.toString() ?? 'Insufficient';
                          final isTriggered = statusStr.contains('Active') || statusStr.contains('Trigger');
                          final isStrong = statusStr.contains('Strong');
                          final isModerate = statusStr.contains('Moderate');
                          
                          Color badgeBg = isTriggered 
                              ? const Color(0xFF10B981).withValues(alpha: 0.15) 
                              : (isStrong 
                                  ? const Color(0xFF3B82F6).withValues(alpha: 0.15) 
                                  : (isModerate ? const Color(0xFFF59E0B).withValues(alpha: 0.15) : (isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05))));
                          Color badgeText = isTriggered 
                              ? const Color(0xFF10B981) 
                              : (isStrong 
                                  ? const Color(0xFF2563EB) 
                                  : (isModerate ? const Color(0xFFD97706) : Colors.grey));
                          
                          final dynamicScore = e['dynamic_score'] ?? e['strength'] ?? 0;
                          final natalStrength = e['natal_strength'] ?? 0;
                          
                          return Container(
                            color: rowBg,
                            padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 10.h),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Expanded(
                                  flex: 7, 
                                  child: Padding(
                                    padding: EdgeInsets.only(right: 4.w),
                                    child: Text(e['event'].toString(), style: GoogleFonts.outfit(fontSize: 11.5.sp, fontWeight: FontWeight.bold)),
                                  ),
                                ),
                                Expanded(
                                  flex: 8, 
                                  child: Padding(
                                    padding: EdgeInsets.only(right: 4.w),
                                    child: Text(e['karakas'].toString(), style: GoogleFonts.outfit(fontSize: 10.5.sp, color: isDark ? Colors.white70 : Colors.black87)),
                                  ),
                                ),
                                Expanded(
                                  flex: 7, 
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Row(
                                        mainAxisSize: MainAxisSize.min,
                                        crossAxisAlignment: CrossAxisAlignment.baseline,
                                        textBaseline: TextBaseline.alphabetic,
                                        children: [
                                          Text('$dynamicScore%', style: GoogleFonts.outfit(fontSize: 11.5.sp, color: const Color(0xFF2563EB), fontWeight: FontWeight.bold)),
                                          SizedBox(width: 3.w),
                                          Text('($natalStrength%)', style: GoogleFonts.outfit(fontSize: 9.sp, color: Colors.grey, fontWeight: FontWeight.w500)),
                                        ],
                                      ),
                                      SizedBox(height: 2.h),
                                      Wrap(
                                        spacing: 3.w,
                                        runSpacing: 2.h,
                                        children: [
                                          Container(
                                            padding: EdgeInsets.symmetric(horizontal: 4.w, vertical: 1.h),
                                            decoration: BoxDecoration(
                                              color: e['transit_trigger'] == 'Yes' ? const Color(0xFF10B981).withValues(alpha: 0.15) : (isDark ? Colors.white10 : Colors.grey.shade200),
                                              borderRadius: BorderRadius.circular(3.r),
                                            ),
                                            child: Text(
                                              e['transit_trigger'] == 'Yes' ? 'Trst: Yes' : 'Trst: No',
                                              style: GoogleFonts.outfit(fontSize: 8.5.sp, fontWeight: FontWeight.bold, color: e['transit_trigger'] == 'Yes' ? const Color(0xFF10B981) : Colors.grey),
                                            ),
                                          ),
                                          if (e['progression_trigger'] == 'Yes')
                                            Container(
                                              padding: EdgeInsets.symmetric(horizontal: 4.w, vertical: 1.h),
                                              decoration: BoxDecoration(
                                                color: const Color(0xFF6366F1).withValues(alpha: 0.15),
                                                borderRadius: BorderRadius.circular(3.r),
                                              ),
                                              child: Text(
                                                'Prog: Yes',
                                                style: GoogleFonts.outfit(fontSize: 8.5.sp, fontWeight: FontWeight.bold, color: const Color(0xFF6366F1)),
                                              ),
                                            ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                                Expanded(
                                  flex: 6, 
                                  child: Container(
                                    padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 4.h),
                                    decoration: BoxDecoration(
                                      color: badgeBg,
                                      borderRadius: BorderRadius.circular(6.r),
                                    ),
                                    child: Text(
                                      statusStr.replaceAll(' BNN confirmation', ''),
                                      textAlign: TextAlign.center,
                                      style: GoogleFonts.outfit(fontSize: 9.5.sp, fontWeight: FontWeight.bold, color: badgeText, height: 1.1),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        }),
                      ],
                    ),
                  )
                else
                  ...events.map((e) {
                    final statusStr = e['status']?.toString() ?? 'Insufficient';
                    final isTriggered = statusStr.contains('Active') || statusStr.contains('Trigger');
                    final isStrong = statusStr.contains('Strong');
                    final isModerate = statusStr.contains('Moderate');
                    Color badgeBg = isTriggered 
                        ? const Color(0xFF10B981).withValues(alpha: 0.15) 
                        : (isStrong ? const Color(0xFF3B82F6).withValues(alpha: 0.15) : (isModerate ? const Color(0xFFF59E0B).withValues(alpha: 0.15) : Colors.grey.withValues(alpha: 0.1)));
                    Color badgeText = isTriggered 
                        ? const Color(0xFF10B981) 
                        : (isStrong ? const Color(0xFF2563EB) : (isModerate ? const Color(0xFFD97706) : Colors.grey));
                    final dynamicScore = e['dynamic_score'] ?? e['strength'] ?? 0;
                    final natalStrength = e['natal_strength'] ?? 0;
                    
                    return Container(
                      margin: EdgeInsets.only(bottom: 12.h),
                      padding: EdgeInsets.all(12.w),
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(12.r),
                        border: Border.all(color: isTriggered ? const Color(0xFF10B981).withValues(alpha: 0.4) : (isDark ? Colors.white10 : Colors.black12)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(e['event'].toString(), style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 13.5.sp)),
                              Container(
                                padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 3.h),
                                decoration: BoxDecoration(color: badgeBg, borderRadius: BorderRadius.circular(6.r)),
                                child: Text(statusStr, style: GoogleFonts.outfit(fontSize: 10.sp, fontWeight: FontWeight.bold, color: badgeText)),
                              ),
                            ],
                          ),
                          SizedBox(height: 6.h),
                          Text('Karakas: ${e['karakas']}', style: GoogleFonts.outfit(fontSize: 11.5.sp)),
                          Text('Year Potential: $dynamicScore% (Birth Base: $natalStrength%)', style: GoogleFonts.outfit(fontSize: 11.5.sp, color: const Color(0xFF2563EB), fontWeight: FontWeight.bold)),
                          Text('Natal Connection: ${e['natal_connection']}', style: GoogleFonts.outfit(fontSize: 11.sp, color: isDark ? Colors.white70 : Colors.black54)),
                          if (e['progression_trigger'] != null)
                            Padding(
                              padding: EdgeInsets.only(top: 2.h),
                              child: Text('Progression: ${e['progression_trigger'] == 'Yes' ? 'Active (${e['progression_detail']})' : 'Dormant'}', style: GoogleFonts.outfit(fontSize: 10.5.sp, color: e['progression_trigger'] == 'Yes' ? const Color(0xFF6366F1) : Colors.grey)),
                            ),
                          Padding(
                            padding: EdgeInsets.only(top: 2.h),
                            child: Text('Transit: ${e['transit_trigger'] == 'Yes' ? 'Active (${e['transit_detail']})' : 'No major transit'}', style: GoogleFonts.outfit(fontSize: 10.5.sp, color: e['transit_trigger'] == 'Yes' ? const Color(0xFF10B981) : Colors.grey)),
                          ),
                        ],
                      ),
                    );
                  }),
              ],
            ),
          ),
        ],
        
        SizedBox(height: 48.h),
      ],
    );
  }

  Future<void> _fetchBnnDataOnly() async {
    setState(() => _isScrubbingBnn = true);
    try {
      final res = await AstroApiService.getBnn(
        name: _personName,
        dateOfBirth: _dobFormattedForApi,
        timeOfBirth: _tobFormattedForApi,
        placeOfBirth: _pob,
        latitude: _latitude,
        longitude: _longitude,
        timezone: _timezone,
          ayanamsa: _selectedAyanamsa,
          customAyanamsa: _customAyanamsa,
        targetDateStr: '$_bnnTargetYear-01-01',
      );
      if (mounted) {
        setState(() {
          _bnnData = res;
          _isScrubbingBnn = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isScrubbingBnn = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error loading BNN: $e')));
      }
    }
  }

  void _changeBnnTargetYear(int delta) {
    setState(() {
      _bnnTargetYear += delta;
      _bnnSelectedPeriod = null;
    });
    _fetchBnnDataOnly();
  }

  Future<void> _fetchJaiminiSubDasha(Map<String, dynamic> parentItem, String targetLevel) async {
    setState(() => _isLoadingJaiminiSubDasha = true);
    try {
      final subList = await AstroApiService.getJaiminiSubDasha(
        parentSign: parentItem['sign']?.toString() ?? 'Aries',
        startDate: parentItem['start_date']?.toString() ?? '',
        endDate: parentItem['end_date']?.toString() ?? '',
        targetLevel: targetLevel,
      );
      if (mounted) {
        setState(() {
          _isLoadingJaiminiSubDasha = false;
          if (targetLevel == 'sukshma') {
            parentItem['sukshma_dashas'] = subList;
            _jaiminiSelectedPratyantardasha = parentItem;
            _jaiminiSelectedSukshmaDasha = null;
          } else if (targetLevel == 'prana') {
            parentItem['prana_dashas'] = subList;
            _jaiminiSelectedSukshmaDasha = parentItem;
          }
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isLoadingJaiminiSubDasha = false);
    }
  }

  String _getJaiminiSignGlyph(String? sign) {
    if (sign == null) return '✦';
    switch (sign.toLowerCase().trim()) {
      case 'aries': return '♈';
      case 'taurus': return '♉';
      case 'gemini': return '♊';
      case 'cancer': return '♋';
      case 'leo': return '♌';
      case 'virgo': return '♍';
      case 'libra': return '♎';
      case 'scorpio': return '♏';
      case 'sagittarius': return '♐';
      case 'capricorn': return '♑';
      case 'aquarius': return '♒';
      case 'pisces': return '♓';
      default: return '✦';
    }
  }

  void _jumpToJaiminiActivePeriod(List<dynamic> dashas) {
    dynamic activeMd;
    for (var d in dashas) {
      if (d['is_active'] == true) {
        activeMd = d;
        break;
      }
    }
    if (activeMd == null && dashas.isNotEmpty) activeMd = dashas.first;
    if (activeMd == null) return;

    dynamic activeAd;
    final ads = (activeMd['antardashas'] as List<dynamic>? ?? []);
    for (var ad in ads) {
      if (ad['is_active'] == true) {
        activeAd = ad;
        break;
      }
    }
    if (activeAd == null && ads.isNotEmpty) activeAd = ads.first;

    dynamic activePd;
    if (activeAd != null) {
      final pds = (activeAd['pratyantardashas'] as List<dynamic>? ?? []);
      for (var pd in pds) {
        if (pd['is_active'] == true) {
          activePd = pd;
          break;
        }
      }
      if (activePd == null && pds.isNotEmpty) activePd = pds.first;
    }

    dynamic activeSd;
    if (activePd != null) {
      final sds = (activePd['sukshma_dashas'] as List<dynamic>? ?? []);
      for (var sd in sds) {
        if (sd['is_active'] == true) {
          activeSd = sd;
          break;
        }
      }
      if (activeSd == null && sds.isNotEmpty) activeSd = sds.first;
    }

    setState(() {
      _jaiminiSelectedMahadasha = activeMd as Map<String, dynamic>?;
      _jaiminiSelectedAntardasha = activeAd as Map<String, dynamic>?;
      _jaiminiSelectedPratyantardasha = activePd as Map<String, dynamic>?;
      _jaiminiSelectedSukshmaDasha = activeSd as Map<String, dynamic>?;
    });
  }

  Widget _buildJaiminiSpotlightCard(
    bool isDark,
    Map<String, dynamic> currentPeriod,
    List<dynamic> dashas,
  ) {
    final md = currentPeriod['mahadasha'] as Map<String, dynamic>? ?? {};
    final ad = currentPeriod['antardasha'] as Map<String, dynamic>? ?? {};
    final pd = currentPeriod['pratyantardasha'] as Map<String, dynamic>? ?? {};
    final sd = currentPeriod['sukshma_dasha'] as Map<String, dynamic>? ?? {};
    final pran = currentPeriod['prana_dasha'] as Map<String, dynamic>? ?? {};

    Widget buildTierChip(String label, Map<String, dynamic> tierData, Color accentColor) {
      final sign = tierData['sign']?.toString() ?? '-';
      final duration = tierData['duration']?.toString() ?? '';
      final lord = tierData['lord']?.toString() ?? '';
      final glyph = _getJaiminiSignGlyph(sign);

      return Container(
        padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 8.h),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(10.r),
          border: Border.all(color: accentColor.withValues(alpha: 0.35)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: EdgeInsets.symmetric(horizontal: 5.w, vertical: 2.h),
                  decoration: BoxDecoration(
                    color: accentColor.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(4.r),
                  ),
                  child: Text(
                    label,
                    style: GoogleFonts.outfit(
                      fontSize: 10.sp,
                      fontWeight: FontWeight.bold,
                      color: accentColor,
                    ),
                  ),
                ),
                SizedBox(width: 4.w),
                Text(glyph, style: GoogleFonts.outfit(fontSize: 12.sp)),
              ],
            ),
            SizedBox(height: 4.h),
            Text(
              sign,
              style: GoogleFonts.outfit(
                fontSize: 13.sp,
                fontWeight: FontWeight.bold,
                color: isDark ? Colors.white : const Color(0xFF1E293B),
              ),
            ),
            if (duration.isNotEmpty)
              Text(
                duration,
                style: GoogleFonts.outfit(
                  fontSize: 10.sp,
                  color: const Color(0xFF64748B),
                ),
              ),
            if (lord.isNotEmpty)
              Text(
                lord,
                style: GoogleFonts.outfit(
                  fontSize: 10.sp,
                  fontWeight: FontWeight.w500,
                  color: accentColor,
                ),
              ),
          ],
        ),
      );
    }

    return Container(
      margin: EdgeInsets.only(bottom: 16.h),
      padding: EdgeInsets.all(14.w),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isDark
              ? [const Color(0xFF1E1B4B), const Color(0xFF0F172A)]
              : [const Color(0xFFEEF2FF), Colors.white],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(color: const Color(0xFF4338CA).withValues(alpha: 0.4)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF4338CA).withValues(alpha: 0.08),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: EdgeInsets.all(6.w),
                decoration: BoxDecoration(
                  color: const Color(0xFF4338CA).withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.bolt_rounded, color: const Color(0xFF4338CA), size: 16.sp),
              ),
              SizedBox(width: 8.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'CURRENT RUNNING CHARA DASHA',
                      style: GoogleFonts.outfit(
                        fontSize: 11.sp,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.5,
                        color: const Color(0xFF4338CA),
                      ),
                    ),
                    Text(
                      'Live 5-tier backend synchronized breakdown',
                      style: GoogleFonts.outfit(
                        fontSize: 10.sp,
                        color: const Color(0xFF64748B),
                      ),
                    ),
                  ],
                ),
              ),
              InkWell(
                onTap: () => _jumpToJaiminiActivePeriod(dashas),
                borderRadius: BorderRadius.circular(8.r),
                child: Container(
                  padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 5.h),
                  decoration: BoxDecoration(
                    color: const Color(0xFF4338CA),
                    borderRadius: BorderRadius.circular(8.r),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.near_me_rounded, color: Colors.white, size: 12.sp),
                      SizedBox(width: 4.w),
                      Text(
                        'Jump to Active',
                        style: GoogleFonts.outfit(
                          fontSize: 11.sp,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: 12.h),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: Row(
              children: [
                buildTierChip('MD', md, const Color(0xFF4338CA)),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: 4.w),
                  child: Icon(Icons.arrow_forward_ios_rounded, size: 10.sp, color: const Color(0xFF94A3B8)),
                ),
                buildTierChip('AD', ad, const Color(0xFF7C3AED)),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: 4.w),
                  child: Icon(Icons.arrow_forward_ios_rounded, size: 10.sp, color: const Color(0xFF94A3B8)),
                ),
                buildTierChip('PD', pd, const Color(0xFF0284C7)),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: 4.w),
                  child: Icon(Icons.arrow_forward_ios_rounded, size: 10.sp, color: const Color(0xFF94A3B8)),
                ),
                buildTierChip('SD', sd, const Color(0xFF059669)),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: 4.w),
                  child: Icon(Icons.arrow_forward_ios_rounded, size: 10.sp, color: const Color(0xFF94A3B8)),
                ),
                buildTierChip('Pran', pran, const Color(0xFFD97706)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildJaiminiBreadcrumbBar(bool isDark) {
    final hasMd = _jaiminiSelectedMahadasha != null;
    final hasAd = _jaiminiSelectedAntardasha != null;
    final hasPd = _jaiminiSelectedPratyantardasha != null;
    final hasSd = _jaiminiSelectedSukshmaDasha != null;

    int currentLevelNum = 1;
    if (hasSd) {
      currentLevelNum = 5;
    } else if (hasPd) {
      currentLevelNum = 4;
    } else if (hasAd) {
      currentLevelNum = 3;
    } else if (hasMd) {
      currentLevelNum = 2;
    }

    Widget buildCrumb(String title, bool isSelected, VoidCallback onTap) {
      return InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(6.r),
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
          decoration: BoxDecoration(
            color: isSelected
                ? const Color(0xFF4338CA).withValues(alpha: 0.15)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(6.r),
            border: isSelected
                ? Border.all(color: const Color(0xFF4338CA).withValues(alpha: 0.4))
                : null,
          ),
          child: Text(
            title,
            style: GoogleFonts.outfit(
              fontSize: 12.sp,
              fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
              color: isSelected
                  ? const Color(0xFF4338CA)
                  : (isDark ? Colors.white70 : const Color(0xFF475569)),
            ),
          ),
        ),
      );
    }

    return Container(
      margin: EdgeInsets.only(bottom: 12.h),
      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 8.h),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(10.r),
        border: Border.all(color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
      ),
      child: Row(
        children: [
          if (currentLevelNum > 1) ...[
            InkWell(
              onTap: () {
                setState(() {
                  if (currentLevelNum == 5) {
                    _jaiminiSelectedSukshmaDasha = null;
                  } else if (currentLevelNum == 4) {
                    _jaiminiSelectedPratyantardasha = null;
                  } else if (currentLevelNum == 3) {
                    _jaiminiSelectedAntardasha = null;
                  } else if (currentLevelNum == 2) {
                    _jaiminiSelectedMahadasha = null;
                  }
                });
              },
              borderRadius: BorderRadius.circular(6.r),
              child: Container(
                padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 4.h),
                decoration: BoxDecoration(
                  color: const Color(0xFF4338CA).withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(6.r),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.arrow_back_rounded, size: 12.sp, color: const Color(0xFF4338CA)),
                    SizedBox(width: 2.w),
                    Text('Up', style: GoogleFonts.outfit(fontSize: 11.sp, fontWeight: FontWeight.bold, color: const Color(0xFF4338CA))),
                  ],
                ),
              ),
            ),
            SizedBox(width: 6.w),
          ],
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              child: Row(
                children: [
                  buildCrumb(
                    'Mahadasha',
                    !hasMd,
                    () => setState(() {
                      _jaiminiSelectedMahadasha = null;
                      _jaiminiSelectedAntardasha = null;
                      _jaiminiSelectedPratyantardasha = null;
                      _jaiminiSelectedSukshmaDasha = null;
                    }),
                  ),
                  if (hasMd) ...[
                    Padding(
                      padding: EdgeInsets.symmetric(horizontal: 2.w),
                      child: Icon(Icons.chevron_right_rounded, size: 14.sp, color: Colors.grey),
                    ),
                    buildCrumb(
                      'AD: ${_jaiminiSelectedMahadasha!['sign']}',
                      hasMd && !hasAd,
                      () => setState(() {
                        _jaiminiSelectedAntardasha = null;
                        _jaiminiSelectedPratyantardasha = null;
                        _jaiminiSelectedSukshmaDasha = null;
                      }),
                    ),
                  ],
                  if (hasAd) ...[
                    Padding(
                      padding: EdgeInsets.symmetric(horizontal: 2.w),
                      child: Icon(Icons.chevron_right_rounded, size: 14.sp, color: Colors.grey),
                    ),
                    buildCrumb(
                      'PD: ${_jaiminiSelectedAntardasha!['sign']}',
                      hasAd && !hasPd,
                      () => setState(() {
                        _jaiminiSelectedPratyantardasha = null;
                        _jaiminiSelectedSukshmaDasha = null;
                      }),
                    ),
                  ],
                  if (hasPd) ...[
                    Padding(
                      padding: EdgeInsets.symmetric(horizontal: 2.w),
                      child: Icon(Icons.chevron_right_rounded, size: 14.sp, color: Colors.grey),
                    ),
                    buildCrumb(
                      'SD: ${_jaiminiSelectedPratyantardasha!['sign']}',
                      hasPd && !hasSd,
                      () => setState(() {
                        _jaiminiSelectedSukshmaDasha = null;
                      }),
                    ),
                  ],
                  if (hasSd) ...[
                    Padding(
                      padding: EdgeInsets.symmetric(horizontal: 2.w),
                      child: Icon(Icons.chevron_right_rounded, size: 14.sp, color: Colors.grey),
                    ),
                    buildCrumb(
                      'Pran: ${_jaiminiSelectedSukshmaDasha!['sign']}',
                      true,
                      () {},
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildJaiminiDashaTable({
    required BuildContext context,
    required bool isDark,
    required List<dynamic> currentList,
    required int levelNum,
    required Function(Map<String, dynamic>) onPeriodTap,
  }) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
      ),
      clipBehavior: Clip.antiAlias,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        child: SizedBox(
          width: 480.w,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Table Header
              Container(
                color: const Color(0xFF4338CA),
                padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 12.h),
                child: Row(
                  children: [
                    SizedBox(
                      width: 145.w,
                      child: Text('Sign / Lord', style: GoogleFonts.outfit(fontSize: 12.sp, fontWeight: FontWeight.bold, color: Colors.white)),
                    ),
                    SizedBox(
                      width: 85.w,
                      child: Text('Duration', style: GoogleFonts.outfit(fontSize: 12.sp, fontWeight: FontWeight.bold, color: Colors.white)),
                    ),
                    SizedBox(
                      width: 115.w,
                      child: Text('Start Date', style: GoogleFonts.outfit(fontSize: 12.sp, fontWeight: FontWeight.bold, color: Colors.white)),
                    ),
                    SizedBox(
                      width: 120.w,
                      child: Text('End Date', style: GoogleFonts.outfit(fontSize: 12.sp, fontWeight: FontWeight.bold, color: Colors.white)),
                    ),
                  ],
                ),
              ),

              // Rows
              ...currentList.asMap().entries.map((entry) {
                final index = entry.key;
                final item = entry.value as Map<String, dynamic>;
                final isActive = item['is_active'] == true;
                final sign = item['sign']?.toString() ?? '';
                final glyph = _getJaiminiSignGlyph(sign);
                final lord = item['lord']?.toString() ?? '';
                final dur = item['duration_formatted']?.toString() ?? item['duration']?.toString() ?? '';
                final startStr = item['start_formatted']?.toString() ?? item['start_date']?.toString() ?? '';
                final endStr = item['end_formatted']?.toString() ?? item['end_date']?.toString() ?? '';

                final rowBg = isActive
                    ? (isDark ? const Color(0xFF1E1B4B).withValues(alpha: 0.6) : const Color(0xFFEEF2FF))
                    : (index.isEven
                        ? (isDark ? Colors.white.withValues(alpha: 0.02) : const Color(0xFFF8FAFC))
                        : Colors.transparent);

                return Material(
                  color: rowBg,
                  child: InkWell(
                    onTap: () => onPeriodTap(item),
                    child: Container(
                      padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 12.h),
                      decoration: BoxDecoration(
                        border: Border(
                          bottom: BorderSide(
                            color: isDark ? const Color(0xFF334155).withValues(alpha: 0.5) : const Color(0xFFE2E8F0),
                            width: 0.8,
                          ),
                        ),
                      ),
                      child: Row(
                        children: [
                          // Sign / Lord Column
                          SizedBox(
                            width: 145.w,
                            child: Row(
                              children: [
                                Container(
                                  width: 26.w,
                                  height: 26.w,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: isActive
                                        ? Colors.green.withValues(alpha: 0.15)
                                        : const Color(0xFF4338CA).withValues(alpha: 0.1),
                                    shape: BoxShape.circle,
                                    border: isActive ? Border.all(color: Colors.green.withValues(alpha: 0.5), width: 1) : null,
                                  ),
                                  child: Text(glyph, style: GoogleFonts.outfit(fontSize: 13.sp)),
                                ),
                                SizedBox(width: 8.w),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Flexible(
                                            child: Text(
                                              sign,
                                              style: GoogleFonts.outfit(
                                                fontSize: 13.sp,
                                                fontWeight: FontWeight.bold,
                                                color: isActive ? Colors.green : const Color(0xFF4338CA),
                                              ),
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                          if (isActive) ...[
                                            SizedBox(width: 4.w),
                                            Container(
                                              padding: EdgeInsets.symmetric(horizontal: 4.w, vertical: 1.h),
                                              decoration: BoxDecoration(
                                                color: Colors.green,
                                                borderRadius: BorderRadius.circular(4.r),
                                              ),
                                              child: Text('NOW', style: GoogleFonts.outfit(fontSize: 8.sp, fontWeight: FontWeight.bold, color: Colors.white)),
                                            ),
                                          ],
                                        ],
                                      ),
                                      if (lord.isNotEmpty)
                                        Text(
                                          'Lord: $lord',
                                          style: GoogleFonts.outfit(fontSize: 10.sp, color: const Color(0xFF64748B)),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),

                          // Duration Column
                          SizedBox(
                            width: 85.w,
                            child: Container(
                              margin: EdgeInsets.only(right: 8.w),
                              padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 3.h),
                              decoration: BoxDecoration(
                                color: const Color(0xFF4338CA).withValues(alpha: 0.08),
                                borderRadius: BorderRadius.circular(6.r),
                              ),
                              child: Text(
                                dur.contains('Yr') || dur.contains('Mo') || dur.contains('Day') || dur.contains('Hr') || dur.contains('Min') ? dur : '$dur Yrs',
                                style: GoogleFonts.outfit(fontSize: 11.sp, fontWeight: FontWeight.w600, color: const Color(0xFF4338CA)),
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                              ),
                            ),
                          ),

                          // Start Date Column
                          SizedBox(
                            width: 115.w,
                            child: Padding(
                              padding: EdgeInsets.only(right: 6.w),
                              child: Text(
                                startStr,
                                style: GoogleFonts.outfit(fontSize: 11.sp, color: isDark ? Colors.white70 : const Color(0xFF334155)),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),

                          // End Date Column
                          SizedBox(
                            width: 120.w,
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    endStr,
                                    style: GoogleFonts.outfit(fontSize: 11.sp, color: isDark ? Colors.white70 : const Color(0xFF334155)),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                if (levelNum < 5)
                                  Icon(Icons.chevron_right_rounded, size: 16.sp, color: const Color(0xFF4338CA)),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }),
            ],
          ),
        ),
      ),
    );
  }


  Widget _buildJaiminiTab(BuildContext context, bool isDark) {
    if (_jaiminiData == null) {
      return const Center(child: CircularProgressIndicator(color: Color(0xFF4338CA)));
    }

    final overview = _jaiminiData!['overview'] as Map<String, dynamic>? ?? {};
    final charaKarakas = _jaiminiData!['chara_karakas'] as List<dynamic>? ?? [];
    final arudhas = _jaiminiData!['arudha_padas'] as List<dynamic>? ?? [];
    final argalas = _jaiminiData!['argala_on_al'] as List<dynamic>? ?? [];
    final dashas = _jaiminiData!['chara_dasha'] as List<dynamic>? ?? [];
    final currentPeriod = _jaiminiData!['current_period'] as Map<String, dynamic>? ?? {};
    final rashiMatrix = _jaiminiData!['rashi_drishti'] as List<dynamic>? ?? [];
    final config = _jaiminiData!['config'] as Map<String, dynamic>? ?? {};
    final yogas = _jaiminiData!['jaimini_yogas'] as List<dynamic>? ?? [];
    final specialLagnas = _jaiminiData!['special_lagnas'] as List<dynamic>? ?? [];
    final kAnalysis = _jaiminiData!['karakamsha_analysis'] as List<dynamic>? ?? [];
    final transits = _jaiminiData!['current_transits'] as List<dynamic>? ?? [];

    Widget buildSectionTitle(String title, [String? subtitle]) {
      return Padding(
        padding: EdgeInsets.only(top: 24.h, bottom: 12.h),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: GoogleFonts.outfit(fontSize: 18.sp, fontWeight: FontWeight.bold, color: isDark ? Colors.white : const Color(0xFF1E293B)),
            ),
            if (subtitle != null) ...[
              SizedBox(height: 4.h),
              Text(
                subtitle,
                style: GoogleFonts.outfit(fontSize: 12.sp, color: isDark ? Colors.white70 : Colors.black54),
              ),
            ]
          ],
        ),
      );
    }

    final List<String> jaiminiSubTabs = [
      'Chara Karakas',
      'Arudha Padas',
      'Rashi Drishti',
      'Argala',
      'Chara Dasha',
      'Special Lagnas',
      'Karakamsha',
      'Yogas',
      'Transits',
    ];
    final activeSubTabIndex = _jaiminiSubTabIndex.clamp(0, jaiminiSubTabs.length - 1);

    String getJaiminiTabTitle(int index, dynamic scheme) {
      switch (index) {
        case 0: return 'Chara Karakas (${scheme ?? '7K'})';
        case 1: return 'Arudha Padas';
        case 2: return 'Rashi Drishti';
        case 3: return 'Argala on Arudha Lagna';
        case 4: return 'Chara Dasha Timeline';
        case 5: return 'Special Lagnas';
        case 6: return 'Karakamsha Analysis';
        case 7: return 'Jaimini Yogas';
        case 8: return 'Jaimini Transits';
        default: return '';
      }
    }

    String? getJaiminiTabSubtitle(int index, dynamic karakamsha) {
      switch (index) {
        case 0: return 'Planets ranked by exact degree to show soul desires.';
        case 1: return 'The illusion/image of each house in society.';
        case 2: return 'Sign-based aspects and mutual planetary sight.';
        case 3: return 'Planetary interventions and obstructions.';
        case 4: return 'Tap any period to drill down: Mahadasha -> Antardasha -> Pratyantardasha -> Sukshma Dasha -> Prana Dasha.';
        case 5: return 'Other Ascendants used in Jaimini.';
        case 6: return 'Houses counted from Karakamsha ($karakamsha).';
        case 7: return 'Special combinations.';
        case 8: return 'Activation for ${DateTime.now().toString().split(' ')[0]}';
        default: return null;
      }
    }

    
    Widget buildCustomTable({
      required List<String> headers,
      required List<int> flexes,
      required List<List<Widget>> rows,
    }) {
      return Container(
        width: double.infinity,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12.r),
          border: Border.all(color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              color: const Color(0xFF4338CA),
              padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 14.h),
              child: Row(
                children: List.generate(headers.length, (i) => Expanded(
                  flex: flexes[i],
                  child: Padding(
                    padding: EdgeInsets.only(right: 8.w),
                    child: Text(headers[i], style: GoogleFonts.outfit(fontSize: 13.sp, fontWeight: FontWeight.bold, color: Colors.white)),
                  ),
                )),
              ),
            ),
            ...rows.asMap().entries.map((entry) {
              final index = entry.key;
              final cells = entry.value;
              return Container(
                color: index.isEven ? (isDark ? Colors.white.withValues(alpha: 0.02) : const Color(0xFFF8FAFC)) : Colors.transparent,
                padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 16.h),
                child: Row(
                  children: List.generate(cells.length, (i) => Expanded(
                    flex: flexes[i],
                    child: Padding(
                      padding: EdgeInsets.only(right: 8.w),
                      child: cells[i],
                    ),
                  )),
                ),
              );
            }).toList(),
          ],
        ),
      );
    }

    Widget buildToggle() {
      return Container(
        padding: EdgeInsets.all(3.w),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(9.r),
          border: Border.all(color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            GestureDetector(
              onTap: () => setState(() => _isJaiminiCardView = false),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 5.h),
                decoration: BoxDecoration(
                  color: !_isJaiminiCardView ? const Color(0xFF4F46E5) : Colors.transparent,
                  borderRadius: BorderRadius.circular(7.r),
                  boxShadow: !_isJaiminiCardView
                      ? [
                          BoxShadow(
                            color: const Color(0xFF4F46E5).withValues(alpha: 0.3),
                            blurRadius: 4,
                            offset: const Offset(0, 1),
                          ),
                        ]
                      : null,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.table_rows_rounded,
                      size: 13.5.sp,
                      color: !_isJaiminiCardView ? Colors.white : (isDark ? Colors.white54 : const Color(0xFF64748B)),
                    ),
                    SizedBox(width: 4.w),
                    Text(
                      'Table',
                      style: GoogleFonts.outfit(
                        fontSize: 11.5.sp,
                        fontWeight: FontWeight.w600,
                        color: !_isJaiminiCardView ? Colors.white : (isDark ? Colors.white54 : const Color(0xFF64748B)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            GestureDetector(
              onTap: () => setState(() => _isJaiminiCardView = true),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 5.h),
                decoration: BoxDecoration(
                  color: _isJaiminiCardView ? const Color(0xFF4F46E5) : Colors.transparent,
                  borderRadius: BorderRadius.circular(7.r),
                  boxShadow: _isJaiminiCardView
                      ? [
                          BoxShadow(
                            color: const Color(0xFF4F46E5).withValues(alpha: 0.3),
                            blurRadius: 4,
                            offset: const Offset(0, 1),
                          ),
                        ]
                      : null,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.view_agenda_rounded,
                      size: 13.5.sp,
                      color: _isJaiminiCardView ? Colors.white : (isDark ? Colors.white54 : const Color(0xFF64748B)),
                    ),
                    SizedBox(width: 4.w),
                    Text(
                      'Cards',
                      style: GoogleFonts.outfit(
                        fontSize: 11.5.sp,
                        fontWeight: FontWeight.w600,
                        color: _isJaiminiCardView ? Colors.white : (isDark ? Colors.white54 : const Color(0xFF64748B)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    }

    return ListView(
      padding: EdgeInsets.all(16.w),
      physics: const BouncingScrollPhysics(),
      children: [
        // 1. Overview Section (Dropdown format)
        Container(
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1E293B) : Colors.white,
            borderRadius: BorderRadius.circular(16.r),
            border: Border.all(color: const Color(0xFF4338CA).withValues(alpha: 0.3)),
            boxShadow: [
              BoxShadow(color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.05), blurRadius: 10, offset: const Offset(0, 4)),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: Theme(
            data: Theme.of(context).copyWith(
              dividerColor: Colors.transparent,
              splashColor: Colors.transparent,
              highlightColor: Colors.transparent,
            ),
            child: ExpansionTile(
              initiallyExpanded: false,
              tilePadding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 4.h),
              childrenPadding: EdgeInsets.fromLTRB(16.w, 0, 16.w, 16.h),
              iconColor: const Color(0xFF4338CA),
              collapsedIconColor: isDark ? Colors.white70 : Colors.black54,
              title: Row(
                children: [
                  Icon(Icons.auto_awesome, color: const Color(0xFF4338CA), size: 18.sp),
                  SizedBox(width: 8.w),
                  Text('Jaimini Overview', style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 16.sp, color: isDark ? Colors.white : const Color(0xFF4338CA))),
                ],
              ),
              children: [
                Wrap(
                  spacing: 12.w,
                  runSpacing: 12.h,
                  children: [
                    _buildSummaryChip('Atmakaraka', overview['atmakaraka']?.toString() ?? '', isDark),
                    _buildSummaryChip('Karakamsha', overview['karakamsha']?.toString() ?? '', isDark),
                    _buildSummaryChip('Arudha Lagna', overview['arudha_lagna']?.toString() ?? '', isDark),
                    _buildSummaryChip('Upapada', overview['upapada']?.toString() ?? '', isDark),
                    _buildSummaryChip('Current Dasha', overview['current_dasha_sign']?.toString() ?? '', isDark),
                    _buildSummaryChip('Karaka Scheme', config['karaka_scheme']?.toString() ?? '7K', isDark),
                  ],
                ),
              ],
            ),
          ),
        ),

        buildSectionTitle('Jaimini Rasi Chart'),
        Container(
          padding: EdgeInsets.all(16.w),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1E293B) : Colors.white,
            borderRadius: BorderRadius.circular(16.r),
            border: Border.all(color: const Color(0xFF4338CA).withValues(alpha: 0.3)),
            boxShadow: [
              BoxShadow(color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.05), blurRadius: 10, offset: const Offset(0, 4)),
            ],
          ),
          child: KundliInteractiveChart(
            chartStyle: _currentChartStyle,
            isDark: isDark,
            chartTypeKey: 'Jaimini',
            showUpagrahas: false,
            showDegrees: _showDegreesOnChart,
            kundliData: _jaiminiData,
          ),
        ),

        // Sub-tabs navigation bar (Image 1 format)
        Container(
          height: 46.h,
          margin: EdgeInsets.only(top: 16.h, bottom: 8.h),
          padding: EdgeInsets.all(4.w),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1E293B) : const Color(0xFFE2E8F0),
            borderRadius: BorderRadius.circular(12.r),
          ),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: Row(
              children: List.generate(jaiminiSubTabs.length, (index) {
                final isSelected = activeSubTabIndex == index;
                return GestureDetector(
                  onTap: () => setState(() => _jaiminiSubTabIndex = index),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
                    decoration: BoxDecoration(
                      color: isSelected ? const Color(0xFF4F46E5) : Colors.transparent,
                      borderRadius: BorderRadius.circular(10.r),
                    ),
                    child: Text(
                      jaiminiSubTabs[index],
                      style: GoogleFonts.outfit(
                        fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                        fontSize: 13.5.sp,
                        color: isSelected
                            ? Colors.white
                            : (isDark ? Colors.white54 : const Color(0xFF64748B)),
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),
        ),

        // Section Title & Subtitle + View Toggle
        Padding(
          padding: EdgeInsets.only(top: 10.h, bottom: 12.h),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Text(
                      getJaiminiTabTitle(activeSubTabIndex, config['karaka_scheme']),
                      style: GoogleFonts.outfit(
                        fontSize: 17.sp,
                        fontWeight: FontWeight.bold,
                        color: isDark ? Colors.white : const Color(0xFF1E293B),
                        letterSpacing: -0.2,
                      ),
                    ),
                  ),
                  SizedBox(width: 10.w),
                  buildToggle(),
                ],
              ),
              if (getJaiminiTabSubtitle(activeSubTabIndex, overview['karakamsha']) != null) ...[
                SizedBox(height: 4.h),
                Text(
                  getJaiminiTabSubtitle(activeSubTabIndex, overview['karakamsha'])!,
                  style: GoogleFonts.outfit(
                    fontSize: 12.sp,
                    color: isDark ? Colors.white60 : const Color(0xFF64748B),
                  ),
                ),
              ],
            ],
          ),
        ),

        if (activeSubTabIndex == 0) ...[
          if (!_isJaiminiCardView)
            buildCustomTable(
              headers: ['Rank', 'Karaka', 'Planet', 'Eff. Degree', 'Sign'],
              flexes: [1, 2, 2, 2, 2],
              rows: charaKarakas.map((ck) => [
                Text(ck['rank'].toString(), style: GoogleFonts.outfit(fontSize: 13.sp, color: isDark ? Colors.white70 : Colors.black87)),
                Text(ck['karaka_code'].toString(), style: GoogleFonts.outfit(fontSize: 13.sp, fontWeight: FontWeight.bold, color: const Color(0xFF4338CA))),
                Text(ck['planet'].toString(), style: GoogleFonts.outfit(fontSize: 13.sp, fontWeight: FontWeight.bold, color: isDark ? Colors.white : const Color(0xFF1E293B))),
                Text(ck['effective_degree'].toString(), style: GoogleFonts.outfit(fontSize: 13.sp, color: isDark ? Colors.white70 : Colors.black87)),
                Text(ck['sign'].toString(), style: GoogleFonts.outfit(fontSize: 13.sp, color: isDark ? Colors.white70 : Colors.black87)),
              ]).toList(),
            )
          else
            ...charaKarakas.map((ck) {
              final code = ck['karaka_code']?.toString() ?? '';
              final planet = ck['planet']?.toString() ?? '';
              final degree = ck['effective_degree']?.toString() ?? '';
              final sign = ck['sign']?.toString() ?? '';
              final meaning = ck['meaning']?.toString() ?? '';

              Color badgeColor = const Color(0xFF64748B);
              if (code == 'AK') badgeColor = const Color(0xFFD97706);
              if (code == 'AmK') badgeColor = const Color(0xFF059669);
              if (code == 'DK') badgeColor = const Color(0xFFDC2626);

              return Container(
                margin: EdgeInsets.only(bottom: 12.h),
                padding: EdgeInsets.all(16.w),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF1E293B) : Colors.white,
                  borderRadius: BorderRadius.circular(16.r),
                  border: Border.all(color: badgeColor.withValues(alpha: 0.3)),
                  boxShadow: [
                    BoxShadow(color: Colors.black.withValues(alpha: 0.02), blurRadius: 4, offset: const Offset(0, 2)),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
                          decoration: BoxDecoration(
                            color: badgeColor.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(12.r),
                          ),
                          child: Text(code, style: GoogleFonts.outfit(fontSize: 14.sp, fontWeight: FontWeight.bold, color: badgeColor)),
                        ),
                        SizedBox(width: 12.w),
                        Expanded(child: Text(planet, style: GoogleFonts.outfit(fontSize: 16.sp, fontWeight: FontWeight.bold, color: isDark ? Colors.white : const Color(0xFF1E293B)))),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(degree, style: GoogleFonts.outfit(fontSize: 14.sp, fontWeight: FontWeight.bold, color: const Color(0xFF4338CA))),
                            Text(sign, style: GoogleFonts.outfit(fontSize: 11.sp, color: isDark ? Colors.white54 : Colors.black54)),
                          ],
                        ),
                      ],
                    ),
                    SizedBox(height: 10.h),
                    Text(meaning, style: GoogleFonts.outfit(fontSize: 12.sp, color: isDark ? Colors.white70 : Colors.black87)),
                  ],
                ),
              );
            }),
        ] else if (activeSubTabIndex == 2) ...[
          if (!_isJaiminiCardView)
            buildCustomTable(
              headers: ['Pada', 'Pada Sign', 'House Lord', 'Exception'],
              flexes: [1, 2, 2, 2],
              rows: arudhas.map((a) => [
                Text(a['name'].toString().split(' ').first, style: GoogleFonts.outfit(fontSize: 13.sp, fontWeight: FontWeight.bold, color: const Color(0xFF4338CA))),
                Text(a['final_pada'].toString(), style: GoogleFonts.outfit(fontSize: 13.sp, fontWeight: FontWeight.bold, color: isDark ? Colors.white : const Color(0xFF1E293B))),
                Text(a['sign_lord'].toString(), style: GoogleFonts.outfit(fontSize: 13.sp, color: isDark ? Colors.white70 : Colors.black87)),
                Text(a['exception'].toString(), style: GoogleFonts.outfit(fontSize: 13.sp, color: isDark ? Colors.white70 : Colors.black87)),
              ]).toList(),
            )
          else
            Wrap(
              spacing: 8.w,
              runSpacing: 8.h,
              children: arudhas.map((a) {
                final exception = a['exception']?.toString() ?? 'No';
                final hasEx = exception != 'No';
                return Container(
                  width: (MediaQuery.of(context).size.width - 40.w) / 2,
                  padding: EdgeInsets.all(12.w),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF1E293B) : Colors.white,
                    borderRadius: BorderRadius.circular(12.r),
                    border: Border.all(color: hasEx ? const Color(0xFF4338CA).withValues(alpha: 0.5) : const Color(0xFFCBD5E1).withValues(alpha: 0.3)),
                    boxShadow: [
                      BoxShadow(color: Colors.black.withValues(alpha: 0.02), blurRadius: 4, offset: const Offset(0, 2)),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(a['name']?.toString().split(' ').first ?? '', style: GoogleFonts.outfit(fontSize: 14.sp, fontWeight: FontWeight.bold, color: const Color(0xFF4338CA))),
                          if (hasEx) Icon(Icons.info_outline, size: 14.sp, color: const Color(0xFF4338CA)),
                        ],
                      ),
                      SizedBox(height: 4.h),
                      Text(a['final_pada']?.toString() ?? '', style: GoogleFonts.outfit(fontSize: 14.sp, fontWeight: FontWeight.bold, color: isDark ? Colors.white : const Color(0xFF1E293B))),
                      SizedBox(height: 4.h),
                      Text('Lord: ${a['sign_lord']}', style: GoogleFonts.outfit(fontSize: 11.sp, color: const Color(0xFF64748B))),
                    ],
                  ),
                );
              }).toList(),
            ),
        ] else if (activeSubTabIndex == 3) ...[
          if (!_isJaiminiCardView)
            buildCustomTable(
              headers: ['Sign', 'Aspects Signs', 'Planets in Sign'],
              flexes: [2, 4, 2],
              rows: rashiMatrix.map((rm) {
                final aspects = (rm['aspects'] as List).join(', ');
                final planets = (rm['planets_in_sign'] as List).join(', ');
                return [
                  Text(rm['sign'].toString(), style: GoogleFonts.outfit(fontSize: 13.sp, fontWeight: FontWeight.bold, color: const Color(0xFF4338CA))),
                  Text(aspects.isEmpty ? '-' : aspects, style: GoogleFonts.outfit(fontSize: 13.sp, color: isDark ? Colors.white70 : Colors.black87)),
                  Text(planets.isEmpty ? '-' : planets, style: GoogleFonts.outfit(fontSize: 13.sp, color: isDark ? Colors.white70 : Colors.black87)),
                ];
              }).toList(),
            )
          else
            Container(
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1E293B) : Colors.white,
                borderRadius: BorderRadius.circular(16.r),
                border: Border.all(color: const Color(0xFFCBD5E1).withValues(alpha: 0.3)),
              ),
              child: ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: rashiMatrix.length,
                separatorBuilder: (context, index) => Divider(height: 1, color: isDark ? Colors.white12 : const Color(0xFFE2E8F0)),
                itemBuilder: (context, index) {
                  final rm = rashiMatrix[index];
                  return Padding(
                    padding: EdgeInsets.all(12.w),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(rm['sign'].toString(), style: GoogleFonts.outfit(fontSize: 14.sp, fontWeight: FontWeight.bold, color: const Color(0xFF4338CA))),
                        SizedBox(height: 4.h),
                        Text('Aspects: ${(rm['aspects'] as List).join(', ')}', style: GoogleFonts.outfit(fontSize: 12.sp, color: isDark ? Colors.white70 : Colors.black87)),
                        if ((rm['planets_in_sign'] as List).isNotEmpty)
                          Padding(
                            padding: EdgeInsets.only(top: 2.h),
                            child: Text('Planets: ${(rm['planets_in_sign'] as List).join(', ')}', style: GoogleFonts.outfit(fontSize: 12.sp, color: const Color(0xFF64748B))),
                          ),
                      ],
                    ),
                  );
                },
              ),
            ),
        ] else if (activeSubTabIndex == 4) ...[
          if (!_isJaiminiCardView)
            buildCustomTable(
              headers: ['Argala Type', 'Causing Planets', 'Obstructing (Virodh)', 'Status'],
              flexes: [2, 2, 2, 2],
              rows: argalas.map((arg) {
                final argP = (arg['argala_planets'] as List).join(', ');
                final virP = (arg['virodh_planets'] as List).join(', ');
                return [
                  Text(arg['type'].toString(), style: GoogleFonts.outfit(fontSize: 13.sp, fontWeight: FontWeight.bold, color: const Color(0xFF4338CA))),
                  Text(argP.isEmpty ? 'None' : argP, style: GoogleFonts.outfit(fontSize: 13.sp, color: isDark ? Colors.white70 : Colors.black87)),
                  Text(virP.isEmpty ? 'None' : virP, style: GoogleFonts.outfit(fontSize: 13.sp, color: isDark ? Colors.white70 : Colors.black87)),
                  Text(arg['status'].toString(), style: GoogleFonts.outfit(fontSize: 13.sp, fontWeight: FontWeight.bold, color: arg['status'] == 'Effective' ? Colors.green : Colors.red)),
                ];
              }).toList(),
            )
          else
            ...argalas.map((arg) {
              final isEffective = arg['status'] == 'Effective';
              return Container(
                margin: EdgeInsets.only(bottom: 8.h),
                padding: EdgeInsets.all(14.w),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF1E293B) : Colors.white,
                  borderRadius: BorderRadius.circular(12.r),
                  border: Border.all(color: isEffective ? Colors.green.withValues(alpha: 0.3) : Colors.red.withValues(alpha: 0.3)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(arg['type']?.toString() ?? '', style: GoogleFonts.outfit(fontSize: 14.sp, fontWeight: FontWeight.bold, color: isDark ? Colors.white : const Color(0xFF1E293B))),
                          SizedBox(height: 4.h),
                          Text('By: ${arg['argala_planets']?.isEmpty == true ? 'None' : (arg['argala_planets'] as List).join(', ')}', style: GoogleFonts.outfit(fontSize: 12.sp, color: const Color(0xFF64748B))),
                          Text('Obstructed: ${arg['virodh_planets']?.isEmpty == true ? 'None' : (arg['virodh_planets'] as List).join(', ')}', style: GoogleFonts.outfit(fontSize: 12.sp, color: const Color(0xFF64748B))),
                        ],
                      ),
                    ),
                    Container(
                      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
                      decoration: BoxDecoration(
                        color: isEffective ? Colors.green.withValues(alpha: 0.1) : Colors.red.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(8.r),
                      ),
                      child: Text(arg['status']?.toString() ?? '', style: GoogleFonts.outfit(fontSize: 12.sp, fontWeight: FontWeight.bold, color: isEffective ? Colors.green : Colors.red)),
                    )
                  ],
                ),
              );
            }),
        ] else if (activeSubTabIndex == 5) ...[
          Builder(
            builder: (context) {
              final bool hasMd = _jaiminiSelectedMahadasha != null;
              final bool hasAd = _jaiminiSelectedAntardasha != null;
              final bool hasPd = _jaiminiSelectedPratyantardasha != null;
              final bool hasSd = _jaiminiSelectedSukshmaDasha != null;

              List<dynamic> currentList;
              String levelTitle;
              String levelSub;
              int levelNum;

              if (hasSd) {
                currentList = (_jaiminiSelectedSukshmaDasha!['prana_dashas'] as List<dynamic>? ?? []);
                levelTitle = 'Prana Dashas';
                levelSub = 'Level 5 (Sub-micro periods of ${_jaiminiSelectedSukshmaDasha!['sign']})';
                levelNum = 5;
              } else if (hasPd) {
                currentList = (_jaiminiSelectedPratyantardasha!['sukshma_dashas'] as List<dynamic>? ?? []);
                levelTitle = 'Sukshma Dashas';
                levelSub = 'Level 4 (Micro periods of ${_jaiminiSelectedPratyantardasha!['sign']})';
                levelNum = 4;
              } else if (hasAd) {
                currentList = (_jaiminiSelectedAntardasha!['pratyantardashas'] as List<dynamic>? ?? []);
                levelTitle = 'Pratyantardashas';
                levelSub = 'Level 3 (Sub-sub periods of ${_jaiminiSelectedAntardasha!['sign']})';
                levelNum = 3;
              } else if (hasMd) {
                currentList = (_jaiminiSelectedMahadasha!['antardashas'] as List<dynamic>? ?? []);
                levelTitle = 'Antardashas';
                levelSub = 'Level 2 (Sub-periods of ${_jaiminiSelectedMahadasha!['sign']})';
                levelNum = 2;
              } else {
                currentList = dashas;
                levelTitle = 'Mahadashas';
                levelSub = 'Level 1 (12 Major Rashi life cycles)';
                levelNum = 1;
              }

              void handlePeriodTap(Map<String, dynamic> item) {
                if (levelNum == 1) {
                  setState(() {
                    _jaiminiSelectedMahadasha = item;
                    _jaiminiSelectedAntardasha = null;
                    _jaiminiSelectedPratyantardasha = null;
                    _jaiminiSelectedSukshmaDasha = null;
                  });
                } else if (levelNum == 2) {
                  setState(() {
                    _jaiminiSelectedAntardasha = item;
                    _jaiminiSelectedPratyantardasha = null;
                    _jaiminiSelectedSukshmaDasha = null;
                  });
                } else if (levelNum == 3) {
                  if (item['sukshma_dashas'] != null && (item['sukshma_dashas'] as List).isNotEmpty) {
                    setState(() {
                      _jaiminiSelectedPratyantardasha = item;
                      _jaiminiSelectedSukshmaDasha = null;
                    });
                  } else {
                    _fetchJaiminiSubDasha(item, 'sukshma');
                  }
                } else if (levelNum == 4) {
                  if (item['prana_dashas'] != null && (item['prana_dashas'] as List).isNotEmpty) {
                    setState(() {
                      _jaiminiSelectedSukshmaDasha = item;
                    });
                  } else {
                    _fetchJaiminiSubDasha(item, 'prana');
                  }
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        '${item['sign']} Prana Dasha: ${item['start_formatted'] ?? item['start_date']} to ${item['end_formatted'] ?? item['end_date']} (${item['duration']})',
                        style: GoogleFonts.outfit(),
                      ),
                      backgroundColor: const Color(0xFF4338CA),
                      duration: const Duration(seconds: 3),
                    ),
                  );
                }
              }

              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 1. Live Running Dasha Spotlight Card
                  _buildJaiminiSpotlightCard(isDark, currentPeriod, dashas),

                  // 2. Interactive Breadcrumb Trail Bar
                  _buildJaiminiBreadcrumbBar(isDark),

                  // 3. Current Level Header
                  Padding(
                    padding: EdgeInsets.symmetric(vertical: 6.h),
                    child: Row(
                      children: [
                        Container(
                          padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 3.h),
                          decoration: BoxDecoration(
                            color: const Color(0xFF4338CA).withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(6.r),
                          ),
                          child: Text('L$levelNum', style: GoogleFonts.outfit(fontSize: 11.sp, fontWeight: FontWeight.bold, color: const Color(0xFF4338CA))),
                        ),
                        SizedBox(width: 8.w),
                        Text(levelTitle, style: GoogleFonts.outfit(fontSize: 15.sp, fontWeight: FontWeight.bold, color: isDark ? Colors.white : const Color(0xFF1E293B))),
                        SizedBox(width: 6.w),
                        Expanded(
                          child: Text(
                            levelSub,
                            style: GoogleFonts.outfit(fontSize: 11.sp, color: const Color(0xFF64748B)),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (levelNum < 5)
                          Text(
                            'Tap to view sub',
                            style: GoogleFonts.outfit(fontSize: 10.sp, fontStyle: FontStyle.italic, color: const Color(0xFF4338CA)),
                          ),
                      ],
                    ),
                  ),
                  SizedBox(height: 6.h),

                  // Loading Indicator if fetching sub-dashas on demand
                  if (_isLoadingJaiminiSubDasha)
                    Container(
                      padding: EdgeInsets.symmetric(vertical: 24.h),
                      alignment: Alignment.center,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          SizedBox(width: 18.w, height: 18.w, child: const CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF4338CA))),
                          SizedBox(width: 12.w),
                          Text('Calculating astronomical sub-periods...', style: GoogleFonts.outfit(fontSize: 13.sp, color: const Color(0xFF4338CA), fontWeight: FontWeight.w600)),
                        ],
                      ),
                    )
                  else if (currentList.isEmpty)
                    Container(
                      padding: EdgeInsets.all(16.w),
                      alignment: Alignment.center,
                      child: Text('No sub-periods available for this cycle.', style: GoogleFonts.outfit(fontSize: 13.sp, color: const Color(0xFF64748B))),
                    )
                  else if (!_isJaiminiCardView)
                    _buildJaiminiDashaTable(
                      context: context,
                      isDark: isDark,
                      currentList: currentList,
                      levelNum: levelNum,
                      onPeriodTap: handlePeriodTap,
                    )
                  else
                    Container(
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xFF1E293B) : Colors.white,
                        borderRadius: BorderRadius.circular(16.r),
                        border: Border.all(color: const Color(0xFFCBD5E1).withValues(alpha: 0.3)),
                      ),
                      child: ListView.separated(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: currentList.length,
                        separatorBuilder: (context, index) => Divider(height: 1, color: isDark ? Colors.white12 : const Color(0xFFE2E8F0)),
                        itemBuilder: (context, index) {
                          final item = currentList[index] as Map<String, dynamic>;
                          final isActive = item['is_active'] == true;
                          final sign = item['sign']?.toString() ?? '';
                          final glyph = _getJaiminiSignGlyph(sign);
                          final lord = item['lord']?.toString() ?? '';
                          final dur = item['duration_formatted']?.toString() ?? item['duration']?.toString() ?? '';
                          final startStr = item['start_formatted']?.toString() ?? item['start_date']?.toString() ?? '';
                          final endStr = item['end_formatted']?.toString() ?? item['end_date']?.toString() ?? '';

                          return InkWell(
                            onTap: () => handlePeriodTap(item),
                            child: Container(
                              padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 12.h),
                              decoration: BoxDecoration(
                                color: isActive ? (isDark ? const Color(0xFF1E1B4B).withValues(alpha: 0.5) : const Color(0xFFEEF2FF).withValues(alpha: 0.7)) : Colors.transparent,
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 42.w,
                                    height: 42.w,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: isActive
                                          ? Colors.green.withValues(alpha: 0.15)
                                          : const Color(0xFF4338CA).withValues(alpha: 0.1),
                                      shape: BoxShape.circle,
                                      border: isActive ? Border.all(color: Colors.green.withValues(alpha: 0.5)) : null,
                                    ),
                                    child: Column(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        Text(glyph, style: GoogleFonts.outfit(fontSize: 14.sp)),
                                        Text(
                                          sign.length >= 2 ? sign.substring(0, 2).toUpperCase() : sign,
                                          style: GoogleFonts.outfit(
                                            fontSize: 9.sp,
                                            fontWeight: FontWeight.bold,
                                            color: isActive ? Colors.green : const Color(0xFF4338CA),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  SizedBox(width: 12.w),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Flexible(
                                              child: Text(
                                                sign,
                                                style: GoogleFonts.outfit(
                                                  fontSize: 15.sp,
                                                  fontWeight: FontWeight.bold,
                                                  color: isActive
                                                      ? Colors.green
                                                      : (isDark ? Colors.white : const Color(0xFF1E293B)),
                                                ),
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                            if (isActive) ...[
                                              SizedBox(width: 6.w),
                                              Container(
                                                padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 2.h),
                                                decoration: BoxDecoration(
                                                  color: Colors.green.withValues(alpha: 0.15),
                                                  borderRadius: BorderRadius.circular(4.r),
                                                ),
                                                child: Text(
                                                  'ACTIVE NOW',
                                                  style: GoogleFonts.outfit(
                                                    fontSize: 9.sp,
                                                    fontWeight: FontWeight.bold,
                                                    color: Colors.green,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ],
                                        ),
                                        SizedBox(height: 2.h),
                                        Row(
                                          children: [
                                            if (lord.isNotEmpty)
                                              Text(
                                                'Lord: $lord • ',
                                                style: GoogleFonts.outfit(
                                                  fontSize: 11.sp,
                                                  color: const Color(0xFF64748B),
                                                ),
                                              ),
                                            Text(
                                              dur.contains('Yr') || dur.contains('Mo') || dur.contains('Day') || dur.contains('Hr') || dur.contains('Min') ? dur : '$dur Years',
                                              style: GoogleFonts.outfit(
                                                fontSize: 11.sp,
                                                fontWeight: FontWeight.w600,
                                                color: const Color(0xFF4338CA),
                                              ),
                                            ),
                                          ],
                                        ),
                                        SizedBox(height: 2.h),
                                        Text(
                                          '$startStr  →  $endStr',
                                          style: GoogleFonts.outfit(
                                            fontSize: 11.sp,
                                            color: isDark ? Colors.white60 : const Color(0xFF64748B),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (levelNum < 5)
                                    Icon(
                                      Icons.chevron_right_rounded,
                                      size: 20.sp,
                                      color: const Color(0xFF4338CA),
                                    ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                ],
              );
            },
          ),
        ] else if (activeSubTabIndex == 6) ...[
          if (!_isJaiminiCardView)
            buildCustomTable(
              headers: ['Lagna Name', 'Sign', 'Degree'],
              flexes: [2, 1, 1],
              rows: specialLagnas.map((sl) => [
                Text(sl['name'].toString(), style: GoogleFonts.outfit(fontSize: 13.sp, fontWeight: FontWeight.bold, color: isDark ? Colors.white : const Color(0xFF1E293B))),
                Text(sl['sign'].toString(), style: GoogleFonts.outfit(fontSize: 13.sp, color: isDark ? Colors.white70 : Colors.black87)),
                Text(sl['degree'].toString(), style: GoogleFonts.outfit(fontSize: 13.sp, color: isDark ? Colors.white70 : Colors.black87)),
              ]).toList(),
            )
          else
            Wrap(
              spacing: 8.w,
              runSpacing: 8.h,
              children: specialLagnas.map((sl) {
                return Container(
                  width: (MediaQuery.of(context).size.width - 40.w) / 2,
                  padding: EdgeInsets.all(12.w),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF1E293B) : Colors.white,
                    borderRadius: BorderRadius.circular(12.r),
                    border: Border.all(color: const Color(0xFFCBD5E1).withValues(alpha: 0.3)),
                    boxShadow: [
                      BoxShadow(color: Colors.black.withValues(alpha: 0.02), blurRadius: 4, offset: const Offset(0, 2)),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(sl['name']?.toString().split(' ').first ?? '', style: GoogleFonts.outfit(fontSize: 14.sp, fontWeight: FontWeight.bold, color: const Color(0xFF4338CA))),
                      SizedBox(height: 8.h),
                      Text(sl['sign']?.toString() ?? '', style: GoogleFonts.outfit(fontSize: 16.sp, fontWeight: FontWeight.bold, color: isDark ? Colors.white : const Color(0xFF1E293B))),
                      SizedBox(height: 4.h),
                      Text(sl['degree']?.toString() ?? '', style: GoogleFonts.outfit(fontSize: 12.sp, color: const Color(0xFF64748B))),
                    ],
                  ),
                );
              }).toList(),
            ),
        ] else if (activeSubTabIndex == 7) ...[
          if (!_isJaiminiCardView)
            buildCustomTable(
              headers: ['House', 'Sign', 'Planets', 'Rashi Drishti'],
              flexes: [1, 1, 2, 2],
              rows: kAnalysis.map((k) {
                final planets = (k['planets'] as List).join(', ');
                final drishti = (k['rashi_drishti_received_from'] as List).join(', ');
                return [
                  Text(k['house'].toString(), style: GoogleFonts.outfit(fontSize: 13.sp, fontWeight: FontWeight.bold, color: isDark ? Colors.white : const Color(0xFF1E293B))),
                  Text(k['sign'].toString(), style: GoogleFonts.outfit(fontSize: 13.sp, color: isDark ? Colors.white70 : Colors.black87)),
                  Text(planets.isEmpty ? '-' : planets, style: GoogleFonts.outfit(fontSize: 13.sp, color: isDark ? Colors.white70 : Colors.black87)),
                  Text(drishti.isEmpty ? '-' : drishti, style: GoogleFonts.outfit(fontSize: 13.sp, color: isDark ? Colors.white70 : Colors.black87)),
                ];
              }).toList(),
            )
          else
            Container(
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1E293B) : Colors.white,
                borderRadius: BorderRadius.circular(16.r),
                border: Border.all(color: const Color(0xFFCBD5E1).withValues(alpha: 0.3)),
              ),
              child: ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: kAnalysis.length,
                separatorBuilder: (context, index) => Divider(height: 1, color: isDark ? Colors.white12 : const Color(0xFFE2E8F0)),
                itemBuilder: (context, index) {
                  final k = kAnalysis[index];
                  final planets = (k['planets'] as List).join(', ');
                  final drishti = (k['rashi_drishti_received_from'] as List).join(', ');
                  return Padding(
                    padding: EdgeInsets.all(12.w),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: EdgeInsets.all(6.w),
                              decoration: BoxDecoration(color: const Color(0xFF4338CA).withValues(alpha: 0.1), shape: BoxShape.circle),
                              child: Text(k['house'].toString(), style: GoogleFonts.outfit(fontSize: 12.sp, fontWeight: FontWeight.bold, color: const Color(0xFF4338CA))),
                            ),
                            SizedBox(width: 8.w),
                            Text(k['sign'].toString(), style: GoogleFonts.outfit(fontSize: 14.sp, fontWeight: FontWeight.bold, color: isDark ? Colors.white : const Color(0xFF1E293B))),
                          ],
                        ),
                        SizedBox(height: 8.h),
                        Text('Planets: ${planets.isEmpty ? 'None' : planets}', style: GoogleFonts.outfit(fontSize: 12.sp, color: const Color(0xFF64748B))),
                        Text('Rashi Drishti: ${drishti.isEmpty ? 'None' : drishti}', style: GoogleFonts.outfit(fontSize: 12.sp, color: const Color(0xFF64748B))),
                      ],
                    ),
                  );
                },
              ),
            ),
        ] else if (activeSubTabIndex == 7) ...[
          if (yogas.isEmpty)
            Padding(
              padding: EdgeInsets.symmetric(vertical: 8.h),
              child: Text('No Jaimini Yogas formed.', style: GoogleFonts.outfit(fontSize: 14.sp, color: isDark ? Colors.white70 : Colors.black54)),
            )
          else if (!_isJaiminiCardView)
            buildCustomTable(
              headers: ['Yoga', 'Planets', 'Status'],
              flexes: [2, 3, 2],
              rows: yogas.map((y) => [
                Text(y['yoga'].toString(), style: GoogleFonts.outfit(fontSize: 13.sp, fontWeight: FontWeight.bold, color: Colors.amber.shade700)),
                Text(y['planets'].toString(), style: GoogleFonts.outfit(fontSize: 13.sp, color: isDark ? Colors.white70 : Colors.black87)),
                Text(y['status'].toString(), style: GoogleFonts.outfit(fontSize: 13.sp, fontWeight: FontWeight.bold, color: Colors.green)),
              ]).toList(),
            )
          else
            ...yogas.map((y) {
              return Container(
                margin: EdgeInsets.only(bottom: 8.h),
                padding: EdgeInsets.all(14.w),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF1E293B) : Colors.white,
                  borderRadius: BorderRadius.circular(12.r),
                  border: Border.all(color: Colors.amber.withValues(alpha: 0.3)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(y['yoga']?.toString() ?? '', style: GoogleFonts.outfit(fontSize: 14.sp, fontWeight: FontWeight.bold, color: Colors.amber.shade700)),
                        Container(
                          padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
                          decoration: BoxDecoration(color: Colors.green.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(6.r)),
                          child: Text(y['status']?.toString() ?? '', style: GoogleFonts.outfit(fontSize: 10.sp, fontWeight: FontWeight.bold, color: Colors.green)),
                        )
                      ],
                    ),
                    SizedBox(height: 4.h),
                    Text(y['planets']?.toString() ?? '', style: GoogleFonts.outfit(fontSize: 13.sp, color: isDark ? Colors.white : const Color(0xFF1E293B))),
                    Text(y['rule']?.toString() ?? '', style: GoogleFonts.outfit(fontSize: 12.sp, color: const Color(0xFF64748B))),
                    Text('Evidence: ${y['evidence']}', style: GoogleFonts.outfit(fontSize: 12.sp, color: const Color(0xFF64748B))),
                  ],
                ),
              );
            }),
        ] else if (activeSubTabIndex == 8) ...[
          if (transits.isEmpty)
            Padding(
              padding: EdgeInsets.symmetric(vertical: 8.h),
              child: Text('No major transit activations today.', style: GoogleFonts.outfit(fontSize: 14.sp, color: isDark ? Colors.white70 : Colors.black54)),
            )
          else if (!_isJaiminiCardView)
            buildCustomTable(
              headers: ['Planet', 'Current Sign', 'Connections'],
              flexes: [2, 2, 3],
              rows: transits.map((t) => [
                Text(t['transit_planet'].toString(), style: GoogleFonts.outfit(fontSize: 13.sp, fontWeight: FontWeight.bold, color: isDark ? Colors.white : const Color(0xFF1E293B))),
                Text(t['transit_sign'].toString(), style: GoogleFonts.outfit(fontSize: 13.sp, color: isDark ? Colors.white70 : Colors.black87)),
                Text((t['connections'] as List).join(', '), style: GoogleFonts.outfit(fontSize: 13.sp, color: isDark ? Colors.white70 : Colors.black87)),
              ]).toList(),
            )
          else
            Container(
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1E293B) : Colors.white,
                borderRadius: BorderRadius.circular(16.r),
                border: Border.all(color: const Color(0xFFCBD5E1).withValues(alpha: 0.3)),
              ),
              child: ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: transits.length,
                separatorBuilder: (context, index) => Divider(height: 1, color: isDark ? Colors.white12 : const Color(0xFFE2E8F0)),
                itemBuilder: (context, index) {
                  final t = transits[index];
                  return Padding(
                    padding: EdgeInsets.all(12.w),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(t['transit_planet'].toString(), style: GoogleFonts.outfit(fontSize: 14.sp, fontWeight: FontWeight.bold, color: const Color(0xFF4338CA))),
                            Text(t['transit_sign'].toString(), style: GoogleFonts.outfit(fontSize: 12.sp, fontWeight: FontWeight.bold, color: isDark ? Colors.white70 : Colors.black54)),
                          ],
                        ),
                        SizedBox(height: 4.h),
                        Text('Connections: ${(t['connections'] as List).join(', ')}', style: GoogleFonts.outfit(fontSize: 12.sp, color: const Color(0xFF64748B))),
                      ],
                    ),
                  );
                },
              ),
            ),
        ],
          
        SizedBox(height: 32.h),
      ],
    );
  }

  Widget _buildSummaryChip(String label, String value, bool isDark) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(8.r),
        border: Border.all(color: isDark ? Colors.white12 : Colors.black12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: GoogleFonts.outfit(fontSize: 10.sp, color: const Color(0xFF64748B))),
          SizedBox(height: 2.h),
          Text(value, style: GoogleFonts.outfit(fontSize: 13.sp, fontWeight: FontWeight.bold, color: isDark ? Colors.white : const Color(0xFF1E293B))),
        ],
      ),
    );
  }

  // Planet color map for Dasha UI
  static const Map<String, Color> _planetColors = {
    'Sun':     Color(0xFFFF8C00),
    'Moon':    Color(0xFF64B5F6),
    'Mars':    Color(0xFFEF5350),
    'Mercury': Color(0xFF66BB6A),
    'Jupiter': Color(0xFFFFD54F),
    'Venus':   Color(0xFFCE93D8),
    'Saturn':  Color(0xFF78909C),
    'Rahu':    Color(0xFF5C6BC0),
    'Ketu':    Color(0xFFFF7043),
    // Yogini
    'Mangala': Color(0xFFEF5350),
    'Pingala': Color(0xFFFF8C00),
    'Dhanya':  Color(0xFF66BB6A),
    'Bhramari':Color(0xFF64B5F6),
    'Bhadrika':Color(0xFFCE93D8),
    'Ulka':    Color(0xFF78909C),
    'Siddha':  Color(0xFFFFD54F),
    'Sankata': Color(0xFF5C6BC0),
  };

  Color _planetColor(String name) =>
      _planetColors[name] ?? const Color(0xFF4338CA);

  // Planet abbreviation
  String _planetAbbr(String name) {
    if (name.length <= 2) return name.toUpperCase();
    return name.substring(0, 2).toUpperCase();
  }

  Widget _buildDashaTab(BuildContext context, bool isDark) {
    final dashaTypes = [
      'Vimshottari Dasha', 'Ashtottari Dasha (Method 1)', 'Ashtottari Dasha (Method 2)', 'Yogini Dasha',
      'Chara Dasha (KN Rao)', 'Vimshottari Dasha (Tribhagi)',
      'Vimshottari Dasha (Kshema Tara)', 'Vimshottari Dasha (Utpanna Tara)', 'Vimshottari Dasha (Adhana Tara)',
      'Vimshottari Dasha (D1-Lagna)', 'Vimshottari Dasha (D1-Sun)', 'Vimshottari Dasha (D1-Moon)',
      'Vimshottari Dasha (D1-Mars)', 'Vimshottari Dasha (D1-Mercury)', 'Vimshottari Dasha (D1-Jupiter)',
      'Vimshottari Dasha (D1-Venus)', 'Vimshottari Dasha (D1-Saturn)', 'Vimshottari Dasha (D1-Rahu)',
      'Vimshottari Dasha (D1-Ketu)',
      'Vimshottari Dasha (D9-Lagna)', 'Vimshottari Dasha (D9-Sun)', 'Vimshottari Dasha (D9-Moon)',
      'Vimshottari Dasha (D9-Mars)', 'Vimshottari Dasha (D9-Mercury)', 'Vimshottari Dasha (D9-Jupiter)',
      'Vimshottari Dasha (D9-Venus)', 'Vimshottari Dasha (D9-Saturn)', 'Vimshottari Dasha (D9-Rahu)',
      'Vimshottari Dasha (D9-Ketu)',
      'Vimshottari Dasha (D10-Lagna)', 'Vimshottari Dasha (D10-Sun)', 'Vimshottari Dasha (D10-Moon)',
      'Vimshottari Dasha (D10-Mars)', 'Vimshottari Dasha (D10-Mercury)', 'Vimshottari Dasha (D10-Jupiter)',
      'Vimshottari Dasha (D10-Venus)', 'Vimshottari Dasha (D10-Saturn)', 'Vimshottari Dasha (D10-Rahu)',
      'Vimshottari Dasha (D10-Ketu)',
    ];



    return ListView(
      padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 14.h),
      physics: const BouncingScrollPhysics(),
      children: [

        // ── Selector Card ──────────────────────────────────────────────────
        Container(
          padding: EdgeInsets.all(16.w),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1E293B) : Colors.white,
            borderRadius: BorderRadius.circular(20.r),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF4338CA).withValues(alpha: 0.08),
                blurRadius: 16,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 4.w,
                    height: 18.h,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF4338CA), Color(0xFF7C3AED)],
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                      ),
                      borderRadius: BorderRadius.circular(4.r),
                    ),
                  ),
                  SizedBox(width: 10.w),
                  Text(
                    'Select Dasha Type',
                    style: GoogleFonts.outfit(
                      color: isDark ? Colors.white : const Color(0xFF1E293B),
                      fontSize: 14.sp,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              SizedBox(height: 12.h),
              DropdownButtonFormField<String>(
                value: _selectedDashaType,
                isExpanded: true,
                menuMaxHeight: 360,
                dropdownColor: isDark ? const Color(0xFF1E293B) : Colors.white,
                icon: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: const Color(0xFF4338CA).withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(6.r),
                  ),
                  child: const Icon(Icons.keyboard_arrow_down_rounded, color: Color(0xFF4338CA), size: 18),
                ),
                decoration: InputDecoration(
                  contentPadding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 13.h),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14.r),
                    borderSide: BorderSide(color: isDark ? Colors.white12 : const Color(0xFFE2E8F0), width: 1.5),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14.r),
                    borderSide: const BorderSide(color: Color(0xFF4338CA), width: 2),
                  ),
                  filled: true,
                  fillColor: isDark ? const Color(0xFF0F172A).withValues(alpha: 0.6) : const Color(0xFFF8FAFC),
                ),
                style: GoogleFonts.outfit(
                  color: isDark ? Colors.white : const Color(0xFF1E293B),
                  fontSize: 14.sp,
                  fontWeight: FontWeight.w500,
                ),
                items: dashaTypes.map((type) => DropdownMenuItem(
                  value: type,
                  child: Text(type, style: GoogleFonts.outfit(fontSize: 13.sp)),
                )).toList(),
                onChanged: (val) {
                  if (val != null && val != _selectedDashaType) {
                    _fetchDynamicDasha(val);
                  }
                },
              ),
              SizedBox(height: 14.h),
              InkWell(
                onTap: () => _showDaysInYearDialog(isDark),
                borderRadius: BorderRadius.circular(10.r),
                child: Container(
                  padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 10.h),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF334155).withValues(alpha: 0.5) : const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(10.r),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.calendar_today_rounded, size: 15, color: const Color(0xFF4338CA)),
                      SizedBox(width: 8.w),
                      Text('Days in Year', style: GoogleFonts.outfit(color: isDark ? Colors.white60 : Colors.black54, fontSize: 12.sp)),
                      const Spacer(),
                      Text(
                        _daysInYearDisplayLabel,
                        style: GoogleFonts.outfit(
                          color: const Color(0xFF4338CA),
                          fontSize: 13.sp,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      SizedBox(width: 6.w),
                      Icon(Icons.edit_outlined, size: 13, color: const Color(0xFF4338CA)),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        SizedBox(height: 16.h),


        // ── Section Title + View Toggle ─────────────────────────────────────
        if (!_isLoadingDasha) ...[
          Row(
            children: [
              Expanded(
                child: Text(
                  _selectedAntardasha != null
                      ? '${_selectedAntardasha!['planet']} Pratyantardasha'
                      : _selectedMahadasha != null
                          ? '${_selectedMahadasha!['planet']} Antardasha'
                          : _selectedDashaType,
                  style: GoogleFonts.outfit(
                    fontSize: 14.sp,
                    fontWeight: FontWeight.bold,
                    color: isDark ? Colors.white : const Color(0xFF1E293B),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              SizedBox(width: 8.w),
              // Table/Card toggle
              Container(
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF1E293B) : const Color(0xFFEEF2FF),
                  borderRadius: BorderRadius.circular(10.r),
                  border: Border.all(color: isDark ? Colors.white12 : const Color(0xFFD1D5DB)),
                ),
                child: Row(
                  children: [
                    GestureDetector(
                      onTap: () => setState(() => _isDashaCardView = false),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 6.h),
                        decoration: BoxDecoration(
                          color: !_isDashaCardView
                              ? const Color(0xFF4338CA)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(9.r),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.table_rows_rounded,
                              size: 14,
                              color: !_isDashaCardView ? Colors.white : (isDark ? Colors.white54 : Colors.black45),
                            ),
                            SizedBox(width: 4.w),
                            Text(
                              'Table',
                              style: GoogleFonts.outfit(
                                fontSize: 11.sp,
                                fontWeight: FontWeight.w600,
                                color: !_isDashaCardView ? Colors.white : (isDark ? Colors.white54 : Colors.black45),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    GestureDetector(
                      onTap: () => setState(() => _isDashaCardView = true),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 6.h),
                        decoration: BoxDecoration(
                          color: _isDashaCardView
                              ? const Color(0xFF4338CA)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(9.r),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.view_agenda_rounded,
                              size: 14,
                              color: _isDashaCardView ? Colors.white : (isDark ? Colors.white54 : Colors.black45),
                            ),
                            SizedBox(width: 4.w),
                            Text(
                              'Cards',
                              style: GoogleFonts.outfit(
                                fontSize: 11.sp,
                                fontWeight: FontWeight.w600,
                                color: _isDashaCardView ? Colors.white : (isDark ? Colors.white54 : Colors.black45),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (_selectedMahadasha != null) ...[
                SizedBox(width: 8.w),
                GestureDetector(
                  onTap: () => setState(() {
                    if (_selectedAntardasha != null) {
                      _selectedAntardasha = null;
                    } else {
                      _selectedMahadasha = null;
                    }
                  }),
                  child: Container(
                    padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 6.h),
                    decoration: BoxDecoration(
                      color: const Color(0xFF4338CA).withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(9.r),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.arrow_back_ios_rounded, size: 11, color: Color(0xFF4338CA)),
                        SizedBox(width: 3.w),
                        Text('Back', style: GoogleFonts.outfit(fontSize: 11.sp, color: const Color(0xFF4338CA), fontWeight: FontWeight.w600)),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
          SizedBox(height: 10.h),
        ],

        // ── Data Table / Cards ──────────────────────────────────────────────
        if (_isLoadingDasha)
          Center(
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: 60.h),
              child: Column(
                children: [
                  const CircularProgressIndicator(color: Color(0xFF4338CA), strokeWidth: 3),
                  SizedBox(height: 16.h),
                  Text('Calculating Dasha...', style: GoogleFonts.outfit(color: isDark ? Colors.white54 : Colors.black45, fontSize: 13.sp)),
                ],
              ),
            ),
          )
        else
          ...(_isDashaCardView ? _buildDashaCardRows(isDark) : _buildDashaTableRows(isDark)),

        SizedBox(height: 20.h),
      ],
    );
  }

  // ─── TABLE VIEW ────────────────────────────────────────────────────────────
  List<Widget> _buildDashaTableRows(bool isDark) {
    final timeline = _dynamicDashaTimeline ?? [];

    if (timeline.isEmpty) return [_buildDashaEmpty(isDark)];

    final List<dynamic> items = _selectedAntardasha != null
        ? (_selectedAntardasha!['pratyantardashas'] as List<dynamic>? ?? [])
        : _selectedMahadasha != null
            ? (_selectedMahadasha!['antardashas'] as List<dynamic>? ?? [])
            : timeline;

    // Build a proper table wrapper
    return [
      Container(
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1E293B) : Colors.white,
          borderRadius: BorderRadius.circular(16.r),
          border: Border.all(color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.15 : 0.04),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16.r),
          child: Column(
            children: [
              // Header row
              Container(
                padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 11.h),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: isDark
                        ? [const Color(0xFF3730A3), const Color(0xFF1E1B4B)]
                        : [const Color(0xFF4338CA), const Color(0xFF6366F1)],
                  ),
                ),
                child: Row(
                  children: [
                    SizedBox(width: 10.w),
                    Expanded(
                      flex: 4,
                      child: Text('Planet',
                          style: GoogleFonts.outfit(
                              fontWeight: FontWeight.bold,
                              fontSize: 12.sp,
                              color: Colors.white,
                              letterSpacing: 0.4)),
                    ),
                    Expanded(
                      flex: 5,
                      child: Text('Start Date',
                          style: GoogleFonts.outfit(
                              fontWeight: FontWeight.bold,
                              fontSize: 12.sp,
                              color: Colors.white70)),
                    ),
                    Expanded(
                      flex: 5,
                      child: Text('End Date',
                          style: GoogleFonts.outfit(
                              fontWeight: FontWeight.bold,
                              fontSize: 12.sp,
                              color: Colors.white70)),
                    ),
                    SizedBox(width: 16.w),
                  ],
                ),
              ),
              // Data rows
              ...items.asMap().entries.map((entry) {
                final idx = entry.key;
                final item = entry.value as Map<String, dynamic>;
                final planetName = item['lord']?.toString() ?? item['planet']?.toString() ?? '-';
                final startStr = item['start']?.toString() ?? item['start_date']?.toString() ?? '-';
                final endStr = item['end']?.toString() ?? item['end_date']?.toString() ?? '-';
                final isActive = item['is_active'] == true;
                final pColor = _planetColor(planetName);
                final isLast = idx == items.length - 1;

                return InkWell(
                  onTap: () {
                    if (_selectedMahadasha == null) {
                      // Drill into Antardasha
                      setState(() {
                        _selectedMahadasha = item;
                        _selectedAntardasha = null;
                      });
                    } else if (_selectedAntardasha == null) {
                      // Drill into Pratyantardasha
                      final pratis = item['pratyantardashas'];
                      if (pratis != null && (pratis as List).isNotEmpty) {
                        setState(() => _selectedAntardasha = item);
                      } else {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('No Pratyantardasha data for ${item['planet']}', style: GoogleFonts.outfit()),
                            backgroundColor: const Color(0xFF4338CA),
                            duration: const Duration(seconds: 2),
                          ),
                        );
                      }
                    } else {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('${item['planet']} Sookshma Dasha — deepest level reached', style: GoogleFonts.outfit()),
                          backgroundColor: const Color(0xFF4338CA),
                          duration: const Duration(seconds: 2),
                        ),
                      );
                    }
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 12.h),
                    decoration: BoxDecoration(
                      color: isActive
                          ? pColor.withValues(alpha: isDark ? 0.18 : 0.07)
                          : (idx.isEven
                              ? (isDark ? Colors.transparent : Colors.white)
                              : (isDark ? Colors.white.withValues(alpha: 0.02) : const Color(0xFFFAFAFF))),
                      border: isLast
                          ? null
                          : Border(bottom: BorderSide(
                              color: isDark ? const Color(0xFF334155) : const Color(0xFFE8EAF6),
                              width: 0.8,
                            )),
                    ),
                    child: Row(
                      children: [
                        // Colored dot
                        Container(
                          width: 10.w,
                          height: 10.w,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: pColor,
                            boxShadow: isActive
                                ? [BoxShadow(color: pColor.withValues(alpha: 0.5), blurRadius: 4)]
                                : [],
                          ),
                        ),
                        SizedBox(width: 10.w),
                        Expanded(
                          flex: 4,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                planetName,
                                style: GoogleFonts.outfit(
                                  color: isActive
                                      ? pColor
                                      : (isDark ? Colors.white : const Color(0xFF1E293B)),
                                  fontSize: 13.sp,
                                  fontWeight: isActive ? FontWeight.bold : FontWeight.w500,
                                ),
                              ),
                              if (isActive)
                                Container(
                                  margin: EdgeInsets.only(top: 2.h),
                                  padding: EdgeInsets.symmetric(horizontal: 5.w, vertical: 1.h),
                                  decoration: BoxDecoration(
                                    color: pColor.withValues(alpha: 0.15),
                                    borderRadius: BorderRadius.circular(4.r),
                                  ),
                                  child: Text('Active', style: GoogleFonts.outfit(color: pColor, fontSize: 9.sp, fontWeight: FontWeight.bold)),
                                ),
                            ],
                          ),
                        ),
                        Expanded(
                          flex: 5,
                          child: Text(
                            startStr,
                            style: GoogleFonts.outfit(
                              color: isDark ? Colors.white70 : Colors.black54,
                              fontSize: 12.sp,
                            ),
                          ),
                        ),
                        Expanded(
                          flex: 5,
                          child: Text(
                            endStr,
                            style: GoogleFonts.outfit(
                              color: isDark ? Colors.white70 : Colors.black54,
                              fontSize: 12.sp,
                            ),
                          ),
                        ),
                        Icon(
                          Icons.chevron_right_rounded,
                          size: 16,
                          color: isDark ? Colors.white24 : Colors.black12,
                        ),
                      ],
                    ),
                  ),
                );
              }),
            ],
          ),
        ),
      ),
    ];
  }

  // ─── CARD VIEW ─────────────────────────────────────────────────────────────
  List<Widget> _buildDashaCardRows(bool isDark) {
    final timeline = _dynamicDashaTimeline ?? [];

    if (timeline.isEmpty) return [_buildDashaEmpty(isDark)];

    final List<dynamic> items = _selectedAntardasha != null
        ? (_selectedAntardasha!['pratyantardashas'] as List<dynamic>? ?? [])
        : _selectedMahadasha != null
            ? (_selectedMahadasha!['antardashas'] as List<dynamic>? ?? [])
            : timeline;

    return items.asMap().entries.map((entry) {
      final item = entry.value as Map<String, dynamic>;
      final planetName = item['lord']?.toString() ?? item['planet']?.toString() ?? '-';
      final startStr = item['start']?.toString() ?? item['start_date']?.toString() ?? '-';
      final endStr = item['end']?.toString() ?? item['end_date']?.toString() ?? '-';
      final durationStr = item['duration_years'] != null
          ? '${item['duration_years']} yrs'
          : (item['duration_months'] != null ? '${item['duration_months']} mo' : '');
      final isActive = item['is_active'] == true;
      final isCompleted = item['is_completed'] == true;
      final pColor = _planetColor(planetName);

      return GestureDetector(
        onTap: () {
          if (_selectedMahadasha == null) {
            // Drill into Antardasha
            setState(() {
              _selectedMahadasha = item;
              _selectedAntardasha = null;
            });
          } else if (_selectedAntardasha == null) {
            // Drill into Pratyantardasha
            final pratis = item['pratyantardashas'];
            if (pratis != null && (pratis as List).isNotEmpty) {
              setState(() => _selectedAntardasha = item);
            } else {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('No Pratyantardasha data for ${item['planet']}', style: GoogleFonts.outfit()),
                  backgroundColor: const Color(0xFF4338CA),
                  duration: const Duration(seconds: 2),
                ),
              );
            }
          } else {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('${item['planet']} Sookshma Dasha — deepest level reached', style: GoogleFonts.outfit()),
                backgroundColor: const Color(0xFF4338CA),
                duration: const Duration(seconds: 2),
              ),
            );
          }
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          margin: EdgeInsets.only(bottom: 10.h),
          decoration: BoxDecoration(
            color: isActive
                ? pColor.withValues(alpha: isDark ? 0.2 : 0.07)
                : (isDark ? const Color(0xFF1E293B) : Colors.white),
            borderRadius: BorderRadius.circular(16.r),
            border: Border.all(
              color: isActive
                  ? pColor.withValues(alpha: 0.55)
                  : (isDark ? Colors.white.withValues(alpha: 0.07) : const Color(0xFFE2E8F0)),
              width: isActive ? 1.5 : 1,
            ),
            boxShadow: isActive
                ? [BoxShadow(color: pColor.withValues(alpha: 0.2), blurRadius: 12, offset: const Offset(0, 4))]
                : [BoxShadow(color: Colors.black.withValues(alpha: isDark ? 0.12 : 0.04), blurRadius: 6, offset: const Offset(0, 2))],
          ),
          child: Row(
            children: [
              // Left accent bar
              Container(
                width: 5.w,
                height: 76.h,
                decoration: BoxDecoration(
                  color: pColor,
                  borderRadius: BorderRadius.only(
                    topLeft: Radius.circular(16.r),
                    bottomLeft: Radius.circular(16.r),
                  ),
                ),
              ),
              SizedBox(width: 14.w),
              // Planet orb
              Container(
                width: 44.w,
                height: 44.w,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: pColor.withValues(alpha: isDark ? 0.22 : 0.12),
                  border: Border.all(color: pColor.withValues(alpha: isActive ? 0.7 : 0.35), width: 1.5),
                ),
                child: Center(
                  child: Text(
                    _planetAbbr(planetName),
                    style: GoogleFonts.outfit(
                      color: pColor,
                      fontSize: 13.sp,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
              SizedBox(width: 14.w),
              // Info
              Expanded(
                child: Padding(
                  padding: EdgeInsets.symmetric(vertical: 13.h),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              planetName,
                              style: GoogleFonts.outfit(
                                color: isActive ? pColor : (isDark ? Colors.white : const Color(0xFF1E293B)),
                                fontSize: 15.sp,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          if (isActive)
                            Container(
                              padding: EdgeInsets.symmetric(horizontal: 7.w, vertical: 2.h),
                              decoration: BoxDecoration(
                                color: pColor.withValues(alpha: 0.18),
                                borderRadius: BorderRadius.circular(20.r),
                                border: Border.all(color: pColor.withValues(alpha: 0.4)),
                              ),
                              child: Text('ACTIVE', style: GoogleFonts.outfit(color: pColor, fontSize: 9.sp, fontWeight: FontWeight.bold, letterSpacing: 0.8)),
                            )
                          else if (isCompleted)
                            Icon(Icons.check_circle_outline_rounded, size: 16, color: isDark ? Colors.white24 : Colors.black12),
                        ],
                      ),
                      SizedBox(height: 4.h),
                      Row(
                        children: [
                          Icon(Icons.play_arrow_rounded, size: 12, color: isDark ? Colors.white38 : Colors.black38),
                          SizedBox(width: 3.w),
                          Text(startStr, style: GoogleFonts.outfit(color: isDark ? Colors.white60 : Colors.black54, fontSize: 11.sp)),
                          Padding(
                            padding: EdgeInsets.symmetric(horizontal: 6.w),
                            child: Icon(Icons.arrow_forward_rounded, size: 11, color: isDark ? Colors.white24 : Colors.black26),
                          ),
                          Text(endStr, style: GoogleFonts.outfit(color: isDark ? Colors.white60 : Colors.black54, fontSize: 11.sp)),
                        ],
                      ),
                      if (durationStr.isNotEmpty) ...[
                        SizedBox(height: 3.h),
                        Text(durationStr, style: GoogleFonts.outfit(color: pColor.withValues(alpha: 0.8), fontSize: 10.sp, fontWeight: FontWeight.w600)),
                      ],
                    ],
                  ),
                ),
              ),
              Padding(
                padding: EdgeInsets.only(right: 12.w),
                child: Icon(
                  _selectedMahadasha == null ? Icons.chevron_right_rounded : Icons.touch_app_outlined,
                  size: 18,
                  color: isDark ? Colors.white24 : Colors.black12,
                ),
              ),
            ],
          ),
        ),
      );
    }).toList();
  }

  Widget _buildDashaEmpty(bool isDark) {
    return Center(
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: 40.h),
        child: Column(
          children: [
            Icon(Icons.hourglass_empty_rounded, size: 40, color: isDark ? Colors.white24 : Colors.black12),
            SizedBox(height: 12.h),
            Text('No Dasha data available.', style: GoogleFonts.outfit(color: isDark ? Colors.white38 : Colors.black38, fontSize: 14.sp)),
          ],
        ),
      ),
    );
  }


  Future<void> _fetchDynamicDasha(String dashaType) async {
    if (!mounted) return;
    setState(() {
      _isLoadingDasha = true;
      _selectedDashaType = dashaType;
      _selectedMahadasha = null;
    });
    try {
      final res = await AstroApiService.getDasha(
        dashaType: dashaType,
        name: _personName,
        dateOfBirth: _dobFormattedForApi,
        timeOfBirth: _tobFormattedForApi,
        placeOfBirth: _pob,
        latitude: _latitude,
        longitude: _longitude,
        timezone: _timezone,
        daysInYear: _currentDaysInYear,
        ayanamsa: _selectedAyanamsa,
        customAyanamsa: _customAyanamsa,
      );
      if (mounted) {
        setState(() {
          _dynamicRunningDasha = res['current_running_dasha'] as Map<String, dynamic>?;
          _dynamicDashaTimeline = res['dasha_timeline'] as List<dynamic>?;
          _dashaInitialFetchDone = true;
          _isLoadingDasha = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoadingDasha = false;
          _dashaInitialFetchDone = true; // Don't retry on error automatically
        });
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Failed to load $dashaType. Check your connection.', style: GoogleFonts.outfit()),
          backgroundColor: Colors.red,
          action: SnackBarAction(
            label: 'Retry',
            textColor: Colors.white,
            onPressed: () => _fetchDynamicDasha(dashaType),
          ),
        ));
      }
    }
  }

  double get _currentDaysInYear {
    if (_daysInYearType == 'Custom Days') {
      return double.tryParse(_customDaysInYear) ?? 365.256364;
    }
    switch (_daysInYearType) {
      case 'Mean Sidereal Year (365.256364 days)': return 365.256364;
      case 'Mean Sidereal Year (365.256364)': return 365.256364;
      case 'Mean Tropical Year (365.24219 days)': return 365.24219;
      case 'Year with 365.25 days': return 365.25;
      case 'Year with 365 days': return 365.0;
      case 'Savana Year (360 days)': return 360.0;
      default: return 365.256364;
    }
  }

  String get _daysInYearDisplayLabel {
    if (_daysInYearType == 'Custom Days') return _customDaysInYear;
    switch (_daysInYearType) {
      case 'Mean Sidereal Year (365.256364 days)': return '365.256364';
      case 'Mean Sidereal Year (365.256364)': return '365.256364';
      case 'Mean Tropical Year (365.24219 days)': return '365.24219';
      case 'Year with 365.25 days': return '365.25';
      case 'Year with 365 days': return '365';
      case 'Savana Year (360 days)': return '360';
      default: return '365.256364';
    }
  }

  void _showDaysInYearDialog(bool isDark) {
    final options = [
      'Mean Sidereal Year (365.256364 days)',
      'Mean Tropical Year (365.24219 days)',
      'Year with 365.25 days',
      'Year with 365 days',
      'Savana Year (360 days)',
      'Custom Days'
    ];

    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          backgroundColor: isDark ? const Color(0xFF1E293B) : Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text('Days in Year:', style: GoogleFonts.outfit(color: isDark ? Colors.white : Colors.black, fontWeight: FontWeight.bold)),
          contentPadding: const EdgeInsets.only(top: 10, bottom: 10),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: options.map((opt) {
              return InkWell(
                onTap: () {
                  Navigator.pop(ctx);
                  if (opt == 'Custom Days') {
                    _showCustomDaysInputDialog(isDark);
                  } else {
                    setState(() {
                      _daysInYearType = opt;
                      _customDaysInYear = '';
                    });
                    _fetchDynamicDasha(_selectedDashaType);
                  }
                },
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                  decoration: BoxDecoration(
                    color: _daysInYearType == opt ? const Color(0xFF4338CA).withValues(alpha: 0.05) : Colors.transparent,
                    border: Border(bottom: BorderSide(color: isDark ? Colors.white12 : Colors.black12, width: 0.5)),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          opt,
                          style: GoogleFonts.outfit(
                            color: _daysInYearType == opt 
                                ? const Color(0xFF4338CA) 
                                : (isDark ? Colors.white : Colors.black), 
                            fontSize: 14,
                            fontWeight: _daysInYearType == opt ? FontWeight.bold : FontWeight.normal,
                          ),
                        ),
                      ),
                      if (_daysInYearType == opt)
                        const Icon(Icons.check_circle_rounded, color: Color(0xFF4338CA), size: 20),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
        );
      },
    );
  }

  void _showCustomDaysInputDialog(bool isDark) {
    final TextEditingController customDaysCtrl = TextEditingController(text: _customDaysInYear);
    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          backgroundColor: isDark ? const Color(0xFF1E293B) : Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text('Custom Days:', style: GoogleFonts.outfit(color: isDark ? Colors.white : Colors.black, fontWeight: FontWeight.bold)),
          content: TextField(
            controller: customDaysCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            style: GoogleFonts.outfit(color: isDark ? Colors.white : Colors.black, fontSize: 14),
            decoration: InputDecoration(
              hintText: 'Enter days between 300 and 400',
              hintStyle: GoogleFonts.outfit(color: isDark ? Colors.white38 : Colors.black38),
              isDense: true,
              enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: isDark ? Colors.white24 : Colors.black12)),
              focusedBorder: const UnderlineInputBorder(borderSide: BorderSide(color: Color(0xFF4338CA))),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text('CANCEL', style: GoogleFonts.outfit(color: isDark ? Colors.white54 : Colors.black54)),
            ),
            TextButton(
              onPressed: () {
                final val = double.tryParse(customDaysCtrl.text);
                if (val == null || val < 300 || val > 400) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Invalid days, enter days between 300 and 400', style: GoogleFonts.outfit(color: Colors.black)),
                      backgroundColor: Colors.white,
                      behavior: SnackBarBehavior.floating,
                    ),
                  );
                } else {
                  setState(() {
                    _daysInYearType = 'Custom Days';
                    _customDaysInYear = customDaysCtrl.text;
                  });
                  Navigator.pop(ctx);
                  _fetchDynamicDasha(_selectedDashaType);
                }
              },
              child: Text('OK', style: GoogleFonts.outfit(color: const Color(0xFF4338CA), fontWeight: FontWeight.bold)),
            ),
          ],
        );
      },
    );
  }

  Widget _buildPlanetsTab(BuildContext context, bool isDark) {
    return KpSystemView(
      key: ValueKey('$_dobFormattedForApi-$_tobFormattedForApi-$_latitude-$_longitude-$_timezone-$_personName-$_showUpagrahasOnChart-$_showDegreesOnChart-$_selectedAyanamsa'),
      personName: _personName,
      dateOfBirth: _dobFormattedForApi,
      timeOfBirth: _tobFormattedForApi,
      placeOfBirth: _pob,
      latitude: _latitude,
      longitude: _longitude,
      timezone: _timezone,
      chartStyle: _currentChartStyle,
      isDark: isDark,
      onEditProfile: _showEditProfileDialog,
      showUpagrahas: _showUpagrahasOnChart,
      showDegrees: _showDegreesOnChart,
      initialAyanamsa: _selectedAyanamsa,
      onAyanamsaChanged: (newAyan) {
        setState(() => _selectedAyanamsa = newAyan);
        GlobalBirthProfile().updateAyanamsa(newAyan);
      },
    );
  }

  // =========================================================================
  // TAB 3: SHADBALA & YOGAS TAB
  // =========================================================================
  Widget _buildShadbalaAndYogasTab(BuildContext context, bool isDark) {
    final rawShadbala = _kundliData?['shadbala'];
    final List<Map<String, dynamic>> shadbalaItems = [];
    if (rawShadbala is List) {
      for (final item in rawShadbala) {
        if (item is Map) shadbalaItems.add(Map<String, dynamic>.from(item));
      }
    } else if (rawShadbala is Map) {
      final pMap = rawShadbala['planets'];
      if (pMap is Map) {
        for (final entry in pMap.entries) {
          final sData = Map<String, dynamic>.from(entry.value as Map);
          sData['planet'] = entry.key;
          shadbalaItems.add(sData);
        }
      }
    }

    final rawYogas = _kundliData?['vedic_yogas'] ?? _kundliData?['yogas'];
    final yogas = (rawYogas as List<dynamic>?) ?? [];

    return ListView(
      padding: EdgeInsets.all(16.w),
      physics: const BouncingScrollPhysics(),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('6-Fold Shadbala Planetary Strengths', style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 16.sp)),
            Container(
              padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
              decoration: BoxDecoration(
                color: const Color(0xFF4338CA).withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(10.r),
              ),
              child: Text(
                'Parashara System',
                style: GoogleFonts.outfit(fontSize: 10.sp, color: const Color(0xFF4338CA), fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        SizedBox(height: 6.h),
        Text('Measures 6 planetary forces: Positional (Sthana), Directional (Dig), Temporal (Kala), Motional (Chesta), Natural (Naisargika) & Aspectual (Drik)', style: GoogleFonts.outfit(fontSize: 11.5.sp, color: isDark ? Colors.white60 : Colors.black54)),
        SizedBox(height: 14.h),
        if (shadbalaItems.isEmpty)
          Center(child: Text('No Shadbala calculations available'))
        else ...[
          _buildConsolidatedShadbalaChart(shadbalaItems, isDark),
          SizedBox(height: 16.h),
          _buildShadbalaTable(shadbalaItems, isDark),
        ],

        SizedBox(height: 18.h),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('Classical Vedic Yogas Detected', style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 16.sp)),
            Container(
              padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
              decoration: BoxDecoration(
                color: const Color(0xFF059669).withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(10.r),
              ),
              child: Text(
                '${yogas.length} Active Yogas',
                style: GoogleFonts.outfit(fontSize: 10.sp, color: const Color(0xFF059669), fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        SizedBox(height: 10.h),
        if (yogas.isEmpty)
          Container(
            padding: EdgeInsets.all(16.w),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF1E293B) : Colors.white,
              borderRadius: BorderRadius.circular(16.r),
            ),
            child: Text('No major classical yogas detected in current placement.'),
          )
        else
          ...yogas.asMap().entries.map((entry) {
            final idx = entry.key;
            final y = entry.value as Map<String, dynamic>;
            final rawName = y['name']?.toString() ?? 'Yoga';
            final name = rawName.split('(')[0].trim();
            final category = y['category']?.toString() ?? 'Raja Yoga';
            final desc = y['description']?.toString() ?? '';
            final planetsInvolved = (y['planets_involved'] as List<dynamic>?)?.join(', ') ?? '';

            return StaggeredAnimatedItem(
              index: idx,
              child: Container(
                margin: EdgeInsets.only(bottom: 12.h),
                padding: EdgeInsets.all(16.w),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: isDark
                        ? [const Color(0xFF1E293B), const Color(0xFF0F172A)]
                        : [const Color(0xFFF0FDF4), Colors.white],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(16.r),
                  border: Border.all(color: const Color(0xFF059669).withValues(alpha: 0.35)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.military_tech_rounded, color: Color(0xFF059669), size: 20),
                        SizedBox(width: 8.w),
                        Expanded(
                          child: Text(
                            name,
                            style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 14.5.sp),
                          ),
                        ),
                        SizedBox(width: 8.w),
                        Container(
                          padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
                          decoration: BoxDecoration(
                            color: const Color(0xFF059669).withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(8.r),
                          ),
                          child: Text(
                            category,
                            style: GoogleFonts.outfit(fontSize: 10.sp, color: const Color(0xFF059669), fontWeight: FontWeight.bold),
                          ),
                        ),
                      ],
                    ),
                    if (desc.isNotEmpty) ...[
                      SizedBox(height: 6.h),
                      Text(desc, style: GoogleFonts.outfit(fontSize: 12.sp, color: isDark ? Colors.white70 : Colors.black87)),
                    ],
                    if (planetsInvolved.isNotEmpty) ...[
                      SizedBox(height: 6.h),
                      Text('Planets: $planetsInvolved', style: GoogleFonts.outfit(fontSize: 11.sp, color: isDark ? Colors.white54 : Colors.black54, fontStyle: FontStyle.italic)),
                    ],
                  ],
                ),
              ),
            );
          }),
      ],
    );
  }


  // =========================================================================
  // TAB 5: ASHTAKVARGA (SAV & BAV)
  // =========================================================================
  Widget _buildAshtakvargaTab(BuildContext context, bool isDark) {
    final allChartsData = _kundliData?['ashtakvarga'] as Map<String, dynamic>? ?? {};
    final ashtakvarga = allChartsData[_selectedAshtakavargaChartType] as Map<String, dynamic>? ?? {};
    
    int totalPoints = 0;
    List<dynamic> displayPoints = [];
    Map<String, dynamic>? bavMatrix = ashtakvarga['bav_matrix'] as Map<String, dynamic>?;
    
    if (_selectedAshtakavargaType == 'Sarva-Ashtakavarga') {
      totalPoints = (ashtakvarga['total_sav_points'] as num?)?.toInt() ?? 337;
      displayPoints = (ashtakvarga['sav_points'] as List<dynamic>?) ?? List.filled(12, 0);
    } else if (_selectedAshtakavargaType == 'Trikona Shodhana') {
      displayPoints = (ashtakvarga['sav_trikona'] as List<dynamic>?) ?? List.filled(12, 0);
      totalPoints = displayPoints.fold(0, (sum, item) => sum + (item as num).toInt());
      bavMatrix = ashtakvarga['bav_trikona'] as Map<String, dynamic>?;
    } else if (_selectedAshtakavargaType == 'Ekadhipatya Shodhana') {
      displayPoints = (ashtakvarga['sav_ekadhipatya'] as List<dynamic>?) ?? List.filled(12, 0);
      totalPoints = displayPoints.fold(0, (sum, item) => sum + (item as num).toInt());
      bavMatrix = ashtakvarga['bav_ekadhipatya'] as Map<String, dynamic>?;
    } else if (_selectedAshtakavargaType == 'Shodhya Pinda') {
      bavMatrix = null;
    } else if (_selectedAshtakavargaType.startsWith('Bhinna-Ashtakavarga of')) {
      final planet = _selectedAshtakavargaType.replaceAll('Bhinna-Ashtakavarga of ', '');
      displayPoints = (ashtakvarga['bav_matrix']?[planet] as List<dynamic>?) ?? List.filled(12, 0);
      totalPoints = displayPoints.fold(0, (sum, item) => sum + (item as num).toInt());
      bavMatrix = ashtakvarga['bav_matrix'] as Map<String, dynamic>?;
    }

    final chartTypes = [
      'D-1', 'D-9', 'D-2', 'D-3', 'D-4', 'D-5', 'D-6', 'D-7', 'D-8', 'D-10', 'D-11', 'D-12', 'D-16', 'D-20', 'D-24', 'D-27', 'D-30', 'D-40', 'D-45', 'D-60'
    ];
    
    final ashtakvargaTypes = [
      'Sarva-Ashtakavarga',
      'Trikona Shodhana',
      'Ekadhipatya Shodhana',
      'Shodhya Pinda',
      'Bhinna-Ashtakavarga of Sun',
      'Bhinna-Ashtakavarga of Moon',
      'Bhinna-Ashtakavarga of Mars',
      'Bhinna-Ashtakavarga of Mercury',
      'Bhinna-Ashtakavarga of Jupiter',
      'Bhinna-Ashtakavarga of Venus',
      'Bhinna-Ashtakavarga of Saturn',
      'Bhinna-Ashtakavarga of Lagna'
    ];

    return ListView(
      padding: EdgeInsets.all(16.w),
      physics: const BouncingScrollPhysics(),
      children: [
        
        // Chart Style Toggle
        Container(
          width: double.infinity,
          margin: EdgeInsets.only(bottom: 16.h),
          padding: EdgeInsets.all(4.w),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
            borderRadius: BorderRadius.circular(12.r),
            border: Border.all(color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
          ),
          child: Row(
            children: [
              Expanded(
                child: GestureDetector(
                  onTap: () => setState(() => _currentChartStyle = KundliChartStyle.northIndian),
                  child: Container(
                    padding: EdgeInsets.symmetric(vertical: 10.h),
                    decoration: BoxDecoration(
                      color: _currentChartStyle == KundliChartStyle.northIndian ? (isDark ? const Color(0xFF3B82F6) : Colors.white) : Colors.transparent,
                      borderRadius: BorderRadius.circular(8.r),
                      boxShadow: _currentChartStyle == KundliChartStyle.northIndian ? [BoxShadow(color: Colors.black12, blurRadius: 4, offset: const Offset(0, 2))] : [],
                    ),
                    alignment: Alignment.center,
                    child: Text('North Indian', style: GoogleFonts.outfit(fontSize: 14.sp, fontWeight: FontWeight.bold, color: _currentChartStyle == KundliChartStyle.northIndian ? (isDark ? Colors.white : const Color(0xFF3B82F6)) : (isDark ? Colors.white54 : Colors.black54))),
                  ),
                ),
              ),
              Expanded(
                child: GestureDetector(
                  onTap: () => setState(() => _currentChartStyle = KundliChartStyle.southIndian),
                  child: Container(
                    padding: EdgeInsets.symmetric(vertical: 10.h),
                    decoration: BoxDecoration(
                      color: _currentChartStyle == KundliChartStyle.southIndian ? (isDark ? const Color(0xFF3B82F6) : Colors.white) : Colors.transparent,
                      borderRadius: BorderRadius.circular(8.r),
                      boxShadow: _currentChartStyle == KundliChartStyle.southIndian ? [BoxShadow(color: Colors.black12, blurRadius: 4, offset: const Offset(0, 2))] : [],
                    ),
                    alignment: Alignment.center,
                    child: Text('South Indian', style: GoogleFonts.outfit(fontSize: 14.sp, fontWeight: FontWeight.bold, color: _currentChartStyle == KundliChartStyle.southIndian ? (isDark ? Colors.white : const Color(0xFF3B82F6)) : (isDark ? Colors.white54 : Colors.black54))),
                  ),
                ),
              ),
            ],
          ),
        ),
        // Premium Dropdown Filters Section
        Container(
          padding: EdgeInsets.all(16.w),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1E293B) : Colors.white,
            borderRadius: BorderRadius.circular(16.r),
            boxShadow: [
              BoxShadow(
                color: isDark ? Colors.black26 : const Color(0xFFE2E8F0).withValues(alpha: 0.8),
                blurRadius: 12,
                offset: const Offset(0, 4),
              )
            ],
            border: Border.all(color: isDark ? const Color(0xFF334155) : const Color(0xFFF1F5F9), width: 1.5),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.pie_chart_rounded, size: 18.sp, color: const Color(0xFF3B82F6)),
                  SizedBox(width: 8.w),
                  Text('Select Chart Type', style: GoogleFonts.outfit(color: isDark ? Colors.white70 : Colors.black87, fontSize: 13.sp, fontWeight: FontWeight.w600)),
                ],
              ),
              SizedBox(height: 8.h),
              Container(
                padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 4.h),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(10.r),
                  border: Border.all(color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: _selectedAshtakavargaChartType,
                    isExpanded: true,
                    icon: Icon(Icons.keyboard_arrow_down_rounded, color: const Color(0xFF3B82F6)),
                    dropdownColor: isDark ? const Color(0xFF1E293B) : Colors.white,
                    style: GoogleFonts.outfit(fontSize: 15.sp, fontWeight: FontWeight.w500, color: isDark ? Colors.white : Colors.black87),
                    items: chartTypes.map((String value) {
                      final label = _divisionalChartsInfo[value]?.split(' ')[0] ?? value;
                      return DropdownMenuItem<String>(value: value, child: Text('$label ($value)'));
                    }).toList(),
                    onChanged: (val) {
                      if (val != null) setState(() => _selectedAshtakavargaChartType = val);
                    },
                  ),
                ),
              ),
              
              SizedBox(height: 16.h),
              
              Row(
                children: [
                  Icon(Icons.filter_list_rounded, size: 18.sp, color: const Color(0xFF10B981)),
                  SizedBox(width: 8.w),
                  Text('Select Ashtakavarga Method', style: GoogleFonts.outfit(color: isDark ? Colors.white70 : Colors.black87, fontSize: 13.sp, fontWeight: FontWeight.w600)),
                ],
              ),
              SizedBox(height: 8.h),
              Container(
                padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 4.h),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(10.r),
                  border: Border.all(color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: _selectedAshtakavargaType,
                    isExpanded: true,
                    icon: Icon(Icons.keyboard_arrow_down_rounded, color: const Color(0xFF10B981)),
                    dropdownColor: isDark ? const Color(0xFF1E293B) : Colors.white,
                    style: GoogleFonts.outfit(fontSize: 15.sp, fontWeight: FontWeight.w500, color: isDark ? Colors.white : Colors.black87),
                    items: ashtakvargaTypes.map((String value) {
                      return DropdownMenuItem<String>(value: value, child: Text(value));
                    }).toList(),
                    onChanged: (val) {
                      if (val != null) setState(() => _selectedAshtakavargaType = val);
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
        SizedBox(height: 20.h),

        // Shodhya Pinda View
        if (_selectedAshtakavargaType == 'Shodhya Pinda')
          _buildShodhyaPindaView(ashtakvarga['shodhya_pinda'] as Map<String, dynamic>?, isDark)
        else ...[
          // Summary Header
          Container(
            padding: EdgeInsets.all(16.w),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(12.r),
              border: Border.all(color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('$_selectedAshtakavargaType for ($_selectedAshtakavargaChartType)', 
                     style: GoogleFonts.outfit(color: isDark ? Colors.white : Colors.black87, fontSize: 15.sp, fontWeight: FontWeight.bold)),
              ],
            ),
          ),
          
          SizedBox(height: 16.h),
          
          // Custom South Indian Chart Grid Layout
          
          _currentChartStyle == KundliChartStyle.northIndian
              ? _buildNorthIndianAshtakavargaChart(displayPoints, ashtakvarga['ascendant_sign_index'] ?? 1, isDark)
              : _buildSouthIndianAshtakavargaChart(displayPoints, isDark),

        ],
        
        if (bavMatrix != null && bavMatrix.isNotEmpty) ...[
          SizedBox(height: 24.h),
          Text('Bhinnashtakavarga (BAV) Matrix', style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 16.sp, color: isDark ? Colors.white : Colors.black87)),
          SizedBox(height: 12.h),
          Container(
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF1E293B) : Colors.white,
              borderRadius: BorderRadius.circular(16.r),
              border: Border.all(color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
            ),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: 16.h, horizontal: 12.w),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Header Row
                    Row(
                      children: [
                        SizedBox(width: 40.w, child: Text('Signs', style: GoogleFonts.outfit(fontSize: 12.sp, fontWeight: FontWeight.bold, color: isDark ? Colors.white54 : Colors.black54))),
                        ...['Su', 'Mo', 'Ma', 'Me', 'Ju', 'Ve', 'Sa', 'Tot', 'As'].map((col) => Container(
                          width: 32.w,
                          margin: EdgeInsets.symmetric(horizontal: 2.w),
                          alignment: Alignment.center,
                          child: Text(col, style: GoogleFonts.outfit(fontSize: 12.sp, fontWeight: FontWeight.bold, color: col == 'Tot' ? const Color(0xFF059669) : (isDark ? Colors.white54 : Colors.black54))),
                        )),
                      ],
                    ),
                    SizedBox(height: 12.h),
                    // Sign Rows (1 to 12)
                    ...List.generate(12, (rowIndex) {
                      int totalInSign = 0;
                      List<int> planetVals = [];
                      for (String p in ['Sun', 'Moon', 'Mars', 'Mercury', 'Jupiter', 'Venus', 'Saturn', 'Lagna']) {
                        final pts = (bavMatrix![p] as List<dynamic>?)?.map((x) => (x as num).toInt()).toList() ?? List.filled(12, 0);
                        final val = pts[rowIndex];
                        planetVals.add(val);
                        totalInSign += val;
                      }
                      
                      return Padding(
                        padding: EdgeInsets.symmetric(vertical: 3.h),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 40.w,
                              child: Text('${rowIndex + 1}', style: GoogleFonts.outfit(fontSize: 13.sp, fontWeight: FontWeight.bold, color: isDark ? Colors.white : Colors.black87)),
                            ),
                            ...planetVals.sublist(0, 7).map((val) {
                              bool isHigh = val >= 5;
                              bool isLow = val <= 3;
                              
                              Color bgColor = isHigh ? const Color(0xFF10B981).withValues(alpha: 0.15) 
                                          : (isLow ? const Color(0xFFEF4444).withValues(alpha: 0.1) 
                                          : (isDark ? const Color(0xFF334155).withValues(alpha: 0.5) : const Color(0xFFF1F5F9)));
                                          
                              Color textColor = isHigh ? (isDark ? const Color(0xFF34D399) : const Color(0xFF059669))
                                            : (isLow ? (isDark ? const Color(0xFFF87171) : const Color(0xFFDC2626))
                                            : (isDark ? Colors.white70 : Colors.black87));
                                            
                              return Container(
                                width: 32.w,
                                height: 32.h,
                                margin: EdgeInsets.symmetric(horizontal: 2.w),
                                decoration: BoxDecoration(
                                  color: bgColor,
                                  borderRadius: BorderRadius.circular(6.r),
                                ),
                                alignment: Alignment.center,
                                child: Text('$val', style: GoogleFonts.outfit(fontSize: 13.sp, fontWeight: FontWeight.bold, color: textColor)),
                              );
                            }),
                            Container(
                              width: 32.w,
                              height: 32.h,
                              margin: EdgeInsets.symmetric(horizontal: 2.w),
                              decoration: BoxDecoration(
                                color: const Color(0xFF10B981).withValues(alpha: 0.2),
                                borderRadius: BorderRadius.circular(6.r),
                              ),
                              alignment: Alignment.center,
                              child: Text('${totalInSign - planetVals.last}', style: GoogleFonts.outfit(fontSize: 13.sp, fontWeight: FontWeight.bold, color: const Color(0xFF059669))),
                            ),
                            // Lagna (As) Column Data
                            Container(
                              width: 32.w,
                              height: 32.h,
                              margin: EdgeInsets.symmetric(horizontal: 2.w),
                              alignment: Alignment.center,
                              child: Text('${planetVals.last}', style: GoogleFonts.outfit(fontSize: 13.sp, fontWeight: FontWeight.bold, color: isDark ? Colors.white70 : Colors.black87)),
                            ),
                          ],
                        ),
                      );
                    })
                  ],
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }


  // =========================================================================
  // CUSTOM NORTH INDIAN CHART WIDGET
  // =========================================================================
  Widget _buildNorthIndianAshtakavargaChart(List<dynamic> points, int ascSignIdx, bool isDark) {
    if (points.length < 12) return SizedBox.shrink();

    return Container(
      width: double.infinity,
      height: 320.h,
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: isDark ? Colors.black26 : const Color(0xFFE2E8F0).withValues(alpha: 0.8),
            blurRadius: 10,
            offset: const Offset(0, 4),
          )
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10.r),
        child: CustomPaint(
          painter: _NorthIndianAshtakavargaPainter(points: points, ascSignIdx: ascSignIdx, isDark: isDark),
        ),
      ),
    );
  }

  // =========================================================================
  // CUSTOM SOUTH INDIAN CHART WIDGET
  // =========================================================================
  Widget _buildSouthIndianAshtakavargaChart(List<dynamic> points, bool isDark) {
    if (points.length < 12) return SizedBox.shrink();
    
    Color borderColor = isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0);
    Color textColor = isDark ? Colors.white : Colors.black87;
    
    Widget buildBox(int signIndex) {
      final point = (points[signIndex - 1] as num).toInt();
      
      Color bgColor = Colors.transparent;
      if (point >= 30) {
        bgColor = const Color(0xFF10B981).withValues(alpha: 0.08); // Subtle green
      } else if (point <= 25) {
        bgColor = const Color(0xFFEF4444).withValues(alpha: 0.05); // Subtle red
      }
      
      return Container(
        decoration: BoxDecoration(
          border: Border.all(color: borderColor, width: 0.5),
          color: bgColor,
        ),
        alignment: Alignment.center,
        child: Text(
          '$point', 
          style: GoogleFonts.outfit(
            fontSize: 18.sp, 
            fontWeight: FontWeight.bold, 
            color: point >= 30 ? const Color(0xFF10B981) : (point <= 25 ? const Color(0xFFEF4444) : textColor)
          )
        ),
      );
    }
    
    Widget buildCenterLogo() {
      return Container(
        decoration: BoxDecoration(
          border: Border.all(color: borderColor, width: 0.5),
          gradient: LinearGradient(
            colors: isDark ? [const Color(0xFF1E293B), const Color(0xFF0F172A)] : [const Color(0xFFF8FAFC), const Color(0xFFF1F5F9)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          )
        ),
        alignment: Alignment.center,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Padding(
            padding: EdgeInsets.all(4.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.grid_view_rounded, color: isDark ? Colors.white24 : Colors.black12, size: 24.sp),
                SizedBox(height: 4.h),
                Text('SOUTH\nINDIAN\nCHART', textAlign: TextAlign.center, style: GoogleFonts.outfit(color: isDark ? Colors.white30 : Colors.black26, fontSize: 12.sp, fontWeight: FontWeight.bold, letterSpacing: 1.2)),
              ],
            ),
          ),
        ),
      );
    }

    return Container(
      width: double.infinity,
      height: 320.h,
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(color: borderColor, width: 1.5),
        boxShadow: [
          BoxShadow(
            color: isDark ? Colors.black26 : const Color(0xFFE2E8F0).withValues(alpha: 0.8),
            blurRadius: 10,
            offset: const Offset(0, 4),
          )
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10.r),
        child: Column(
          children: [
            Expanded(child: Row(
              children: [
                Expanded(child: buildBox(12)), // Pisces
                Expanded(child: buildBox(1)),  // Aries
                Expanded(child: buildBox(2)),  // Taurus
                Expanded(child: buildBox(3)),  // Gemini
              ],
            )),
            Expanded(child: Row(
              children: [
                Expanded(child: buildBox(11)), // Aquarius
                Expanded(flex: 2, child: buildCenterLogo()), // Center Empty
                Expanded(child: buildBox(4)),  // Cancer
              ],
            )),
            Expanded(child: Row(
              children: [
                Expanded(child: buildBox(10)), // Capricorn
                Expanded(flex: 2, child: Container(decoration: BoxDecoration(color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC), border: Border.all(color: borderColor, width: 0.5)))),
                Expanded(child: buildBox(5)),  // Leo
              ],
            )),
            Expanded(child: Row(
              children: [
                Expanded(child: buildBox(9)),  // Sagittarius
                Expanded(child: buildBox(8)),  // Scorpio
                Expanded(child: buildBox(7)),  // Libra
                Expanded(child: buildBox(6)),  // Virgo
              ],
            )),
          ],
        ),
      ),
    );
  }

  // =========================================================================
  // SHODHYA PINDA VIEW
  // =========================================================================
  Widget _buildShodhyaPindaView(Map<String, dynamic>? pinda, bool isDark) {
    if (pinda == null || pinda.isEmpty) return SizedBox.shrink();
    
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Shodhya Pinda Multipliers', style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 16.sp, color: isDark ? Colors.white : Colors.black87)),
        SizedBox(height: 12.h),
        ...['Sun', 'Moon', 'Mars', 'Mercury', 'Jupiter', 'Venus', 'Saturn'].map((planet) {
          final val = pinda[planet] ?? 0;
          return Container(
            margin: EdgeInsets.only(bottom: 8.h),
            padding: EdgeInsets.all(12.w),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF1E293B) : Colors.white,
              borderRadius: BorderRadius.circular(12.r),
              border: Border.all(color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(planet, style: GoogleFonts.outfit(fontSize: 14.sp, fontWeight: FontWeight.w600, color: isDark ? Colors.white70 : Colors.black87)),
                Text('$val', style: GoogleFonts.outfit(fontSize: 15.sp, fontWeight: FontWeight.bold, color: const Color(0xFF3B82F6))),
              ],
            ),
          );
        }),
      ],
    );
  }

  // TAB 6: STRENGTH
  Widget _buildStrengthTab(BuildContext context, bool isDark) {
    return StatefulBuilder(
      builder: (BuildContext context, StateSetter setState) {
        int localTabIndex = _strengthSubTabIndex; // Sync with persistent parent state
        final shadbala = (_kundliData?['shadbala'] as List?) ?? [];
        final bhavaBala = (_kundliData?['bhava_bala'] as List?) ?? [];

        List currentList = [];
        String title = "";
        String valueKey = "";
        String nameKey = "";
        double maxVal = 100.0;
        
        if (localTabIndex == 0) {
          currentList = shadbala;
          title = "Shadbala Strength";
          valueKey = "strength";
          nameKey = "planet";
          // Dynamic max from data with 20% buffer
          maxVal = shadbala.isEmpty ? 2.0 : (shadbala
            .map((e) => (e[valueKey] as num?)?.toDouble() ?? 0.0)
            .reduce((a, b) => a > b ? a : b)) * 1.2;
          if (maxVal <= 0) maxVal = 2.0;
        } else if (localTabIndex == 1) {
          currentList = bhavaBala;
          title = "Bhava Bala (In Rupas)";
          valueKey = "strength";
          nameKey = "sign";
          // Dynamic max from data with 20% buffer
          maxVal = bhavaBala.isEmpty ? 15.0 : (bhavaBala
            .map((e) => (e[valueKey] as num?)?.toDouble() ?? 0.0)
            .reduce((a, b) => a > b ? a : b)) * 1.2;
          if (maxVal <= 0) maxVal = 15.0;
        }

        return ListView(
          padding: EdgeInsets.all(16.w),
          physics: const BouncingScrollPhysics(),
          children: [
            // Segmented Control
            Container(
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1E293B) : Colors.grey.shade200,
                borderRadius: BorderRadius.circular(12.r),
              ),
              child: Row(
                children: ['Shadbala', 'Bhava Bala', 'Vimsopaka'].asMap().entries.map((entry) {
                  final isSelected = localTabIndex == entry.key;
                  return Expanded(
                    child: GestureDetector(
                      onTap: () {
                        this.setState(() {
                          _strengthSubTabIndex = entry.key;
                        });
                        setState(() => localTabIndex = entry.key);
                      },
                      child: Container(
                        padding: EdgeInsets.symmetric(vertical: 12.h),
                        decoration: BoxDecoration(
                          color: isSelected ? const Color(0xFF4338CA) : Colors.transparent,
                          borderRadius: BorderRadius.circular(12.r),
                          boxShadow: isSelected ? [BoxShadow(color: const Color(0xFF4338CA).withValues(alpha: 0.3), blurRadius: 8, offset: const Offset(0, 2))] : [],
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          entry.value,
                          style: GoogleFonts.outfit(
                            fontSize: 13.sp,
                            fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                            color: isSelected ? Colors.white : (isDark ? Colors.white60 : Colors.black54),
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
             ),
            ),
            SizedBox(height: 20.h),

            if (localTabIndex == 2) ...[
              _buildVimsopakaContent(context, isDark, setState),
            ] else ...[
              if (localTabIndex == 1) ...[
                Container(
                  padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF1E293B) : Colors.white,
                    borderRadius: BorderRadius.circular(16.r),
                    border: Border.all(color: const Color(0xFF4338CA).withValues(alpha: 0.2)),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF4338CA).withValues(alpha: 0.05),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: EdgeInsets.all(10.w),
                        decoration: BoxDecoration(
                          color: const Color(0xFF4338CA).withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(12.r),
                        ),
                        child: Icon(Icons.architecture_rounded, color: const Color(0xFF4338CA), size: 24),
                      ),
                      SizedBox(width: 16.w),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Bhava System Configuration',
                              style: GoogleFonts.outfit(
                                fontSize: 12.sp,
                                fontWeight: FontWeight.w600,
                                color: isDark ? Colors.white60 : Colors.black54,
                              ),
                            ),
                            SizedBox(height: 4.h),
                            DropdownButtonHideUnderline(
                              child: DropdownButton<String>(
                                value: _selectedBhavaSystem,
                                isExpanded: true,
                                isDense: true,
                                dropdownColor: isDark ? const Color(0xFF1E293B) : Colors.white,
                                style: GoogleFonts.outfit(
                                  fontSize: 15.sp,
                                  color: const Color(0xFF4338CA),
                                  fontWeight: FontWeight.bold,
                                ),
                                icon: const Icon(Icons.expand_more_rounded, color: Color(0xFF4338CA)),
                                items: ['Porphyry (Sripathi)', 'Equal Houses', 'Placidus (KP)'].map((String sys) {
                                  return DropdownMenuItem<String>(
                                    value: sys,
                                    child: Text(sys),
                                  );
                                }).toList(),
                                onChanged: (String? val) {
                                  if (val != null) {
                                    // Call the parent StatefulWidget setState to trigger data refresh
                                    this.setState(() {
                                      _selectedBhavaSystem = val;
                                    });
                                    _fetchKundliData();
                                  }
                                },
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(height: 16.h),
              ],
              SizedBox(height: 4.h),
            
              // Bar Chart Section
              Text(title, style: GoogleFonts.outfit(fontSize: 18.sp, fontWeight: FontWeight.bold, color: isDark ? Colors.white : Colors.black87)),
              if (localTabIndex == 0) ...[
                SizedBox(height: 3.h),
                Text(
                  'Ratio to Parashara Minimum (≥ 1.00 indicates fully adequate strength)',
                  style: GoogleFonts.outfit(fontSize: 12.sp, color: isDark ? Colors.white60 : Colors.black54),
                ),
              ],
              SizedBox(height: 14.h),
            
              Container(
                padding: EdgeInsets.all(16.w),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF1E293B) : Colors.white,
                  borderRadius: BorderRadius.circular(20.r),
                  border: Border.all(color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
                ),
                child: Column(
                  children: currentList.map((item) {
                    final name = item[nameKey] ?? (localTabIndex == 1 ? "${item['house']}" : "");
                    final displayTitle = localTabIndex == 1 ? "${item['house']} ($name)" : name;
                    double val = (item[valueKey] as num?)?.toDouble() ?? 0.0;
                    final colorHex = item['color'] as String? ?? "#4338CA";
                    Color barColor = Color(int.parse(colorHex.replaceAll('#', '0xFF')));
                  
                    return Padding(
                      padding: EdgeInsets.only(bottom: 12.h),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 80.w,
                            child: Text(displayTitle, style: GoogleFonts.outfit(fontSize: 13.sp, fontWeight: FontWeight.bold, color: isDark ? Colors.white70 : Colors.black87)),
                          ),
                          Expanded(
                            child: LayoutBuilder(
                              builder: (context, constraints) {
                                final double fillRatio = (val / maxVal).clamp(0.0, 1.0);
                                return Stack(
                                  children: [
                                    Container(
                                      height: 12.h,
                                      decoration: BoxDecoration(
                                        color: isDark ? const Color(0xFF334155) : Colors.grey.shade200,
                                        borderRadius: BorderRadius.circular(6.r),
                                      ),
                                    ),
                                    Container(
                                      height: 12.h,
                                      width: constraints.maxWidth * fillRatio,
                                      decoration: BoxDecoration(
                                        color: barColor,
                                        borderRadius: BorderRadius.circular(6.r),
                                        boxShadow: [
                                          BoxShadow(color: barColor.withValues(alpha: 0.4), blurRadius: 4, offset: const Offset(0, 2))
                                        ]
                                      ),
                                    ),
                                  ],
                                );
                              }
                            ),
                          ),
                          SizedBox(
                            width: 60.w,
                            child: Text(
                              localTabIndex == 0 ? ' ${val.toStringAsFixed(2)}' : ' ${val.toStringAsFixed(1)}',
                              textAlign: TextAlign.right,
                              style: GoogleFonts.outfit(fontSize: 13.sp, fontWeight: FontWeight.bold, color: isDark ? Colors.white : Colors.black87),
                            ),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
              ),
            
              SizedBox(height: 24.h),
            
              // Detailed Table Section
              Text("Detailed Breakdown", style: GoogleFonts.outfit(fontSize: 18.sp, fontWeight: FontWeight.bold, color: isDark ? Colors.white : Colors.black87)),
              SizedBox(height: 16.h),
            
              _buildFixedColumnBreakdownTable(
                context: context,
                isDark: isDark,
                localTabIndex: localTabIndex,
                currentList: currentList,
              ),
            
            ]
            ],
        );
      }
    );
  }

  Widget _buildVimsopakaContent(BuildContext context, bool isDark, StateSetter setState) {
    final vimsopakaMap = (_kundliData?['vimsopaka'] as Map?) ?? {};
    final listKey = _selectedVimsopakaRelation == 'As per respective Varga Chart' ? 'respective' : 'rashi';
    final List<dynamic> vimsopakaList = (vimsopakaMap[listKey] as List?) ?? [];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Dropdown
        Container(
          padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1E293B) : Colors.white,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: const Color(0xFF4338CA).withValues(alpha: 0.3)),
          ),
          child: Row(
            children: [
              Text(
                'Planetary Relationships: ',
                style: GoogleFonts.outfit(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: isDark ? Colors.white70 : Colors.black87,
                ),
              ),
              SizedBox(width: 8),
              Expanded(
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: _selectedVimsopakaRelation,
                    isExpanded: true,
                    isDense: true,
                    dropdownColor: isDark ? const Color(0xFF1E293B) : Colors.white,
                    style: GoogleFonts.outfit(
                      fontSize: 13,
                      color: const Color(0xFF4338CA),
                      fontWeight: FontWeight.bold,
                    ),
                    icon: const Icon(Icons.arrow_drop_down, color: Color(0xFF4338CA)),
                    items: ['As per respective Varga Chart', 'As per Rashi Chart for all Vargas'].map((String sys) {
                      return DropdownMenuItem<String>(
                        value: sys,
                        child: Text(sys, overflow: TextOverflow.ellipsis),
                      );
                    }).toList(),
                    onChanged: (String? val) {
                      if (val != null) {
                        setState(() {
                          _selectedVimsopakaRelation = val;
                        });
                        this.setState(() {});
                      }
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
        SizedBox(height: 16),
        
        // Vertical Bar Chart
        Container(
          padding: EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1E293B) : Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFF4338CA).withValues(alpha: 0.2)),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF4338CA).withValues(alpha: 0.05),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                "Vimsopaka Bala (Shodasa Varga)",
                style: GoogleFonts.outfit(fontSize: 16, fontWeight: FontWeight.bold, color: isDark ? Colors.white : Colors.black87),
              ),
              SizedBox(height: 24),
              SizedBox(
                height: 260,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: vimsopakaList.map((item) {
                    final double val = (item['shodasa_varga'] as num?)?.toDouble() ?? 0.0;
                    final double ratio = (val / 20.0).clamp(0.0, 1.0);
                    final String planetShort = (item['planet'] as String).substring(0, 2);
                    
                    List<Color> gradientColors;
                    Color shadowColor;
                    if (val >= 15) {
                      gradientColors = [const Color(0xFF10B981), const Color(0xFF34D399)]; // Vibrant Green
                      shadowColor = const Color(0xFF10B981);
                    } else if (val >= 11) {
                      gradientColors = [const Color(0xFF4338CA), const Color(0xFF6366F1)]; // Deep Indigo to Purple-Blue
                      shadowColor = const Color(0xFF4338CA);
                    } else if (val >= 7) {
                      gradientColors = [const Color(0xFFF59E0B), const Color(0xFFFBBF24)]; // Vibrant Orange
                      shadowColor = const Color(0xFFF59E0B);
                    } else {
                      gradientColors = [const Color(0xFFEF4444), const Color(0xFFF87171)]; // Vibrant Red
                      shadowColor = const Color(0xFFEF4444);
                    }
                    
                    return Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Text(
                          val.toStringAsFixed(2),
                          style: GoogleFonts.outfit(fontSize: 12, fontWeight: FontWeight.w700, color: isDark ? Colors.white70 : Colors.black87),
                        ),
                        SizedBox(height: 8),
                        Container(
                          width: 36,
                          height: 180 * ratio,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: gradientColors,
                              begin: Alignment.bottomCenter,
                              end: Alignment.topCenter,
                            ),
                            borderRadius: BorderRadius.circular(6),
                            boxShadow: [
                              BoxShadow(color: shadowColor.withValues(alpha: 0.4), blurRadius: 8, offset: const Offset(0, 4)),
                            ],
                          ),
                        ),
                        SizedBox(height: 12),
                        Text(
                          planetShort,
                          style: GoogleFonts.outfit(fontSize: 14, fontWeight: FontWeight.bold, color: isDark ? Colors.white : Colors.black87),
                        ),
                      ],
                    );
                  }).toList(),
                ),
              ),
            ],
          ),
        ),
        
        SizedBox(height: 16),
        
        // Detailed Table Section
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          child: Container(
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF1E293B) : Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
            ),
            child: DataTable(
              columnSpacing: 18.0,
              horizontalMargin: 12.0,
              headingRowHeight: 40.0,
              dataRowMinHeight: 36.0,
              dataRowMaxHeight: 38.0,
              headingTextStyle: GoogleFonts.outfit(fontWeight: FontWeight.bold, color: isDark ? Colors.white : Colors.black87, fontSize: 13),
              dataTextStyle: GoogleFonts.outfit(fontSize: 13, color: isDark ? Colors.white70 : Colors.black87),
              columns: [
                DataColumn(label: Text('Planet')),
                DataColumn(label: Text('Shad Varga')),
                DataColumn(label: Text('Sapta Varga')),
                DataColumn(label: Text('Dasa Varga')),
                DataColumn(label: Text('Shodasa Varga')),
              ],
              rows: vimsopakaList.map<DataRow>((item) {
                return DataRow(cells: [
                  DataCell(Text('${item['planet']}')),
                  DataCell(Text('${item['shad_varga']}')),
                  DataCell(Text('${item['sapta_varga']}')),
                  DataCell(Text('${item['dasa_varga']}')),
                  DataCell(Text('${item['shodasa_varga']}')),
                ]);
              }).toList(),
            ),
          ),
        ),
      ],
    );
  }


  Widget _buildFixedColumnBreakdownTable({
    required BuildContext context,
    required bool isDark,
    required int localTabIndex,
    required List<dynamic> currentList,
  }) {
    final headerStyle = GoogleFonts.outfit(
      fontWeight: FontWeight.bold,
      color: const Color(0xFF4338CA),
      fontSize: 13.sp,
    );
    final dataStyle = GoogleFonts.outfit(
      fontSize: 13.sp,
      color: isDark ? Colors.white70 : Colors.black87,
    );

    final String fixedHeader = localTabIndex == 0 ? 'Bala' : 'Bhava';
    final List<DataColumn> scrollableColumns = [];
    final List<DataRow> fixedRows = [];
    final List<DataRow> scrollableRows = [];

    if (localTabIndex == 0) {
      final planets = ['Sun', 'Moon', 'Mars', 'Mercury', 'Jupiter', 'Venus', 'Saturn'];
      for (var p in planets) {
        scrollableColumns.add(DataColumn(label: Text(p)));
      }

      final map = {for (var item in currentList) item['planet']?.toString() ?? '': item};

      String val(String planet, String key, {int decimals = 2}) {
        final pData = map[planet];
        if (pData == null) return '-';
        final v = pData[key];
        if (v is num) return v.toStringAsFixed(decimals);
        return v?.toString() ?? '-';
      }

      final rowDefinitions = <Map<String, dynamic>>[
        {'label': 'Uchcha', 'key': 'uchcha'},
        {'label': 'Saptavargaja', 'key': 'saptavargaja'},
        {'label': 'Oja-Yugma', 'key': 'oja_yugma'},
        {'label': 'Kendradi', 'key': 'kendradi'},
        {'label': 'Drekkana', 'key': 'drekkana'},
        {'label': 'Sthana Bala', 'key': 'sthana_bala', 'isSubTotal': true, 'color': const Color(0xFF2563EB)},
        {'label': 'Dig Bala', 'key': 'dig_bala', 'isSubTotal': true, 'color': const Color(0xFF2563EB)},
        {'label': 'Natonnata', 'key': 'natonnata'},
        {'label': 'Paksha', 'key': 'paksha'},
        {'label': 'Tribhaga', 'key': 'tribhaga'},
        {'label': 'Abda', 'key': 'abda'},
        {'label': 'Maasa', 'key': 'maasa'},
        {'label': 'Vaara', 'key': 'vaara'},
        {'label': 'Hora', 'key': 'hora'},
        {'label': 'Ayana', 'key': 'ayana'},
        {'label': 'Yuddha', 'key': 'yuddha'},
        {'label': 'Kaala Bala', 'key': 'kala_bala', 'isSubTotal': true, 'color': const Color(0xFF2563EB)},
        {'label': 'Chesta', 'key': 'chesta_bala'},
        {'label': 'Naisargika', 'key': 'naisargika_bala'},
        {'label': 'Drig Bala', 'key': 'drik_bala', 'isSubTotal': true, 'color': const Color(0xFF2563EB)},
        {'label': 'Total (Virupas)', 'key': 'total_virupas', 'isTotal': true, 'color': const Color(0xFF10B981)},
        {'label': 'Total (Rupas)', 'key': 'total_rupas', 'isTotal': true, 'color': const Color(0xFF10B981)},
        {'label': 'Required (Rupas)', 'key': 'minimum', 'decimals': 1},
        {'label': 'Strength Ratio', 'key': 'strength'},
        {'label': 'Rank', 'key': 'rank', 'decimals': 0},
        {'label': 'Ishta Phala', 'key': 'ishta_phala'},
        {'label': 'Kashta Phala', 'key': 'kashta_phala'},
      ];

      for (var def in rowDefinitions) {
        final label = def['label'] as String;
        final key = def['key'] as String;
        final isSubTotal = def['isSubTotal'] == true;
        final isTotal = def['isTotal'] == true;
        final decimals = (def['decimals'] as int?) ?? 2;
        final Color? customColor = def['color'] as Color?;

        final textStyle = TextStyle(
          fontWeight: (isSubTotal || isTotal) ? FontWeight.bold : FontWeight.normal,
          color: customColor ?? ((isSubTotal || isTotal) ? (isDark ? Colors.blue.shade300 : const Color(0xFF1E3A8A)) : null),
        );

        fixedRows.add(DataRow(
          cells: [
            DataCell(
              ConstrainedBox(
                constraints: BoxConstraints(minWidth: 105.w, maxWidth: 125.w),
                child: Text(
                  label,
                  style: textStyle,
                  overflow: TextOverflow.ellipsis,
                  maxLines: 1,
                ),
              ),
            ),
          ],
        ));

        scrollableRows.add(DataRow(
          cells: planets.map((p) => DataCell(Text(val(p, key, decimals: decimals), style: textStyle))).toList(),
        ));
      }
    } else {
      scrollableColumns.addAll([
        const DataColumn(label: Text('Bhava Bala')),
        const DataColumn(label: Text('In Rupas')),
        const DataColumn(label: Text('Bhava Cusp')),
        const DataColumn(label: Text('Adhipati of Cusp')),
        const DataColumn(label: Text('Adhipati Bala')),
        const DataColumn(label: Text('Dig Bala')),
        const DataColumn(label: Text('Drig Bala')),
      ]);

      for (var item in currentList) {
        final double adhipatiBala = (item['adhipati_bala'] as num?)?.toDouble() ?? 0.0;
        final double digBala = (item['dig_bala'] as num?)?.toDouble() ?? 0.0;
        final double drigBala = (item['drig_bala'] as num?)?.toDouble() ?? 0.0;
        final double totalVirupas = adhipatiBala + digBala + drigBala;
        final double totalRupas = (item['rupas'] as num?)?.toDouble() ?? (item['strength'] as num?)?.toDouble() ?? (totalVirupas / 60.0);

        fixedRows.add(DataRow(
          cells: [
            DataCell(
              ConstrainedBox(
                constraints: BoxConstraints(minWidth: 65.w, maxWidth: 85.w),
                child: Text('${item['house'] ?? ''}', style: const TextStyle(fontWeight: FontWeight.bold)),
              ),
            ),
          ],
        ));

        scrollableRows.add(DataRow(
          cells: [
            DataCell(Text(totalVirupas.toStringAsFixed(2), style: const TextStyle(fontWeight: FontWeight.bold))),
            DataCell(Text(totalRupas.toStringAsFixed(2), style: const TextStyle(fontWeight: FontWeight.bold))),
            DataCell(Text('${item['sign'] ?? ''}')),
            DataCell(Text('${item['adhipati'] ?? ''}')),
            DataCell(Text(adhipatiBala.toStringAsFixed(2))),
            DataCell(Text(digBala.toStringAsFixed(2))),
            DataCell(Text(drigBala.toStringAsFixed(2))),
          ],
        ));
      }
    }

    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. Fixed "Bala" / "Bhava" identifier column on the left
          Container(
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF1E293B) : Colors.white,
              border: Border(
                right: BorderSide(
                  color: isDark ? const Color(0xFF334155) : const Color(0xFFCBD5E1),
                  width: 1.5.w,
                ),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.06),
                  blurRadius: 4,
                  offset: const Offset(2, 0),
                ),
              ],
            ),
            child: DataTable(
              columnSpacing: 0,
              horizontalMargin: 12.w,
              headingRowHeight: 40.0,
              dataRowMinHeight: 38.0,
              dataRowMaxHeight: 38.0,
              headingTextStyle: headerStyle,
              dataTextStyle: dataStyle,
              border: TableBorder(
                horizontalInside: BorderSide(
                  color: isDark ? const Color(0xFF334155).withValues(alpha: 0.5) : const Color(0xFFE2E8F0),
                  width: 1.0,
                ),
              ),
              columns: [
                DataColumn(
                  label: ConstrainedBox(
                    constraints: BoxConstraints(
                      minWidth: localTabIndex == 0 ? 105.w : 65.w,
                      maxWidth: localTabIndex == 0 ? 125.w : 85.w,
                    ),
                    child: Text(fixedHeader, style: headerStyle),
                  ),
                ),
              ],
              rows: fixedRows,
            ),
          ),
          // 2. Horizontally scrollable data columns on the right
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              child: DataTable(
                columnSpacing: 18.w,
                horizontalMargin: 16.w,
                headingRowHeight: 40.0,
                dataRowMinHeight: 38.0,
                dataRowMaxHeight: 38.0,
                headingTextStyle: headerStyle,
                dataTextStyle: dataStyle,
                border: TableBorder(
                  horizontalInside: BorderSide(
                    color: isDark ? const Color(0xFF334155).withValues(alpha: 0.5) : const Color(0xFFE2E8F0),
                    width: 1.0,
                  ),
                ),
                columns: scrollableColumns,
                rows: scrollableRows,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // TAB 7: KOT CHAKRA
  Widget _buildKotChakraTab(BuildContext context, bool isDark) {
    if (_kotaChakraData == null) {
      return Center(child: Text('Kot Chakra data not available', style: GoogleFonts.outfit(color: isDark ? Colors.white70 : Colors.black87)));
    }

    final overview = _kotaChakraData!['overview'] as Map<String, dynamic>? ?? {};
    final natal = _kotaChakraData!['natal_reference'] as Map<String, dynamic>? ?? {};
    final zones = _kotaChakraData!['zones'] as Map<String, dynamic>? ?? {};
    final transits = _kotaChakraData!['transits'] as List<dynamic>? ?? [];
    final nakMapping = _kotaChakraData!['nakshatra_mapping'] as List<dynamic>? ?? [];
    final alerts = _kotaChakraData!['alerts'] as List<dynamic>? ?? [];

    final stambhaPlanets = zones['STAMBHA'] as List<dynamic>? ?? [];
    final madhyaPlanets = zones['MADHYA'] as List<dynamic>? ?? [];
    final prakaaraPlanets = zones['PRAKAARA'] as List<dynamic>? ?? [];
    final bahyaPlanets = zones['BAHYA'] as List<dynamic>? ?? [];

    Widget buildCollapsibleSection(String title, String? subtitle, IconData icon, Color color, {required Widget child, required bool isDark, bool initiallyExpanded = false}) {
      return Container(
        margin: EdgeInsets.only(bottom: 16.h),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1E293B) : Colors.white,
          borderRadius: BorderRadius.circular(16.r),
          border: Border.all(color: color.withValues(alpha: 0.3), width: 1.5),
          boxShadow: [
            BoxShadow(
              color: color.withValues(alpha: 0.05),
              blurRadius: 8,
              offset: const Offset(0, 2),
            )
          ],
        ),
        child: Theme(
          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
          child: ExpansionTile(
            initiallyExpanded: initiallyExpanded,
            tilePadding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 4.h),
            iconColor: color,
            collapsedIconColor: isDark ? Colors.white70 : Colors.black54,
            title: Row(
              children: [
                Container(
                  padding: EdgeInsets.all(8.w),
                  decoration: BoxDecoration(color: color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(8.r)),
                  child: Icon(icon, color: color, size: 20.sp),
                ),
                SizedBox(width: 12.w),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: GoogleFonts.outfit(fontSize: 16.sp, fontWeight: FontWeight.bold, color: isDark ? Colors.white : const Color(0xFF1E293B))),
                      if (subtitle != null) ...[
                        SizedBox(height: 2.h),
                        Text(subtitle, style: GoogleFonts.outfit(fontSize: 12.sp, color: color)),
                      ]
                    ],
                  ),
                ),
              ],
            ),
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(16.w, 0, 16.w, 16.h),
                child: child,
              )
            ],
          ),
        ),
      );
    }

    Widget buildCustomTable({
      required List<String> headers,
      required List<List<Widget>> rows,
    }) {
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12.r),
            border: Border.all(color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
          ),
          clipBehavior: Clip.antiAlias,
          child: DataTable(
            headingRowColor: WidgetStateProperty.all(const Color(0xFF4338CA)),
            dataRowMaxHeight: double.infinity,
            dataRowMinHeight: 48.h,
            headingTextStyle: GoogleFonts.outfit(fontSize: 13.sp, fontWeight: FontWeight.bold, color: Colors.white),
            columnSpacing: 16.w,
            horizontalMargin: 16.w,
            columns: headers.map((h) => DataColumn(label: Text(h))).toList(),
            rows: rows.asMap().entries.map((entry) {
              final index = entry.key;
              final cells = entry.value;
              return DataRow(
                color: WidgetStateProperty.all(index.isEven ? (isDark ? Colors.white.withValues(alpha: 0.02) : const Color(0xFFF8FAFC)) : Colors.transparent),
                cells: cells.map((c) => DataCell(Padding(
                  padding: EdgeInsets.symmetric(vertical: 8.h),
                  child: c,
                ))).toList(),
              );
            }).toList(),
          ),
        ),
      );
    }

    Widget buildZoneTable(String title, List<dynamic> pList, Color color) {
      return buildCollapsibleSection(
        title,
        '${pList.length} Planets',
        Icons.group_work,
        color,
        isDark: isDark,
        child: pList.isEmpty ? Padding(padding: EdgeInsets.all(16.w), child: Text('No planets in this zone.', style: GoogleFonts.outfit(color: isDark ? Colors.white54 : Colors.black54))) : buildCustomTable(
          headers: ['Planet', 'Nakshatra', 'Rel Pos', 'Nature', 'Move'],
          rows: pList.map((p) => [
            Text(p['planet'].toString(), style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 12.sp, color: isDark ? Colors.white : Colors.black87)),
            Text(p['nakshatra'].toString(), style: GoogleFonts.outfit(fontSize: 12.sp, color: isDark ? Colors.white70 : Colors.black87)),
            Text(p['relative_position'].toString(), style: GoogleFonts.outfit(fontSize: 12.sp, color: isDark ? Colors.white70 : Colors.black87)),
            Text(p['nature'].toString(), style: GoogleFonts.outfit(fontSize: 12.sp, color: isDark ? Colors.white70 : Colors.black87)),
            Text(p['movement'].toString(), style: GoogleFonts.outfit(fontSize: 12.sp, color: isDark ? Colors.white70 : Colors.black87)),
          ]).toList(),
        ),
      );
    }

    return ListView(
      padding: EdgeInsets.all(16.w),
      physics: const BouncingScrollPhysics(),
      children: [
        // TRANSIT DATE PICKER
        Container(
          margin: EdgeInsets.only(bottom: 16.h),
          padding: EdgeInsets.all(16.w),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1E293B) : Colors.white,
            borderRadius: BorderRadius.circular(16.r),
            border: Border.all(color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
            boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 10, offset: const Offset(0, 4))],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Transit Date & Time', style: GoogleFonts.outfit(fontSize: 14.sp, fontWeight: FontWeight.bold, color: isDark ? Colors.white : Colors.black87)),
              SizedBox(height: 12.h),
              Row(
                children: [
                  Expanded(
                    child: InkWell(
                      onTap: () async {
                        final dt = DateTime.tryParse(_transitDate);
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: dt ?? DateTime.now(),
                          firstDate: DateTime(1900),
                          lastDate: DateTime(2100),
                        );
                        if (picked != null) {
                          setState(() {
                            _transitDate = DateFormat('yyyy-MM-dd').format(picked);
                          });
                          _fetchKundliData();
                        }
                      },
                      child: Container(
                        padding: EdgeInsets.symmetric(vertical: 12.h, horizontal: 12.w),
                        decoration: BoxDecoration(border: Border.all(color: Colors.grey.shade300), borderRadius: BorderRadius.circular(8.r)),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(_transitDate, style: GoogleFonts.outfit(color: isDark ? Colors.white : Colors.black87)),
                            Icon(Icons.calendar_today, size: 16.sp, color: Colors.grey),
                          ],
                        ),
                      ),
                    ),
                  ),
                  SizedBox(width: 12.w),
                  Expanded(
                    child: InkWell(
                      onTap: () async {
                        final timeParts = _transitTime.split(':');
                        final tod = TimeOfDay(hour: int.parse(timeParts[0]), minute: int.parse(timeParts[1]));
                        final picked = await showTimePicker(context: context, initialTime: tod);
                        if (picked != null) {
                          setState(() {
                            _transitTime = '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
                          });
                          _fetchKundliData();
                        }
                      },
                      child: Container(
                        padding: EdgeInsets.symmetric(vertical: 12.h, horizontal: 12.w),
                        decoration: BoxDecoration(border: Border.all(color: Colors.grey.shade300), borderRadius: BorderRadius.circular(8.r)),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(_transitTime, style: GoogleFonts.outfit(color: isDark ? Colors.white : Colors.black87)),
                            Icon(Icons.access_time, size: 16.sp, color: Colors.grey),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),

        // SUMMARY CARD
        Container(
          padding: EdgeInsets.all(16.w),
          decoration: BoxDecoration(
            gradient: const LinearGradient(colors: [Color(0xFF4C1D95), Color(0xFF6D28D9), Color(0xFF8B5CF6)]),
            borderRadius: BorderRadius.circular(20.r),
            boxShadow: [BoxShadow(color: const Color(0xFF6D28D9).withValues(alpha: 0.35), blurRadius: 12, offset: const Offset(0, 4))],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Kota Chakra', style: GoogleFonts.outfit(color: Colors.white, fontSize: 18.sp, fontWeight: FontWeight.bold)),
                  Icon(Icons.fort_rounded, color: Colors.white, size: 28),
                ],
              ),
              SizedBox(height: 8.h),
              Text('Reference Nakshatra: ${natal['janma_nakshatra']}', style: GoogleFonts.outfit(color: Colors.white70, fontSize: 13.sp)),
              Text('Kota Swami: ${natal['kota_swami']}', style: GoogleFonts.outfit(color: Colors.white70, fontSize: 13.sp)),
              Text('Kota Paala: ${natal['kota_paala']}', style: GoogleFonts.outfit(color: Colors.white70, fontSize: 13.sp)),
              SizedBox(height: 12.h),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Stambha: ${stambhaPlanets.length}', style: GoogleFonts.outfit(color: Colors.white, fontSize: 12.sp, fontWeight: FontWeight.bold)),
                  Text('Madhya: ${madhyaPlanets.length}', style: GoogleFonts.outfit(color: Colors.white, fontSize: 12.sp, fontWeight: FontWeight.bold)),
                  Text('Prakaara: ${prakaaraPlanets.length}', style: GoogleFonts.outfit(color: Colors.white, fontSize: 12.sp, fontWeight: FontWeight.bold)),
                  Text('Bahya: ${bahyaPlanets.length}', style: GoogleFonts.outfit(color: Colors.white, fontSize: 12.sp, fontWeight: FontWeight.bold)),
                ],
              ),
            ],
          ),
        ),
        SizedBox(height: 16.h),

        // 4 ZONES (TABLES)
        buildZoneTable('Bahya (Exterior)', bahyaPlanets, const Color(0xFF10B981)),
        SizedBox(height: 16.h),
        buildZoneTable('Prakaara (Boundary)', prakaaraPlanets, const Color(0xFF3B82F6)),
        SizedBox(height: 16.h),
        buildZoneTable('Madhya (Middle)', madhyaPlanets, const Color(0xFFF59E0B)),
        SizedBox(height: 16.h),
        buildZoneTable('Stambha (Inner Pillar)', stambhaPlanets, const Color(0xFFEF4444)),
        SizedBox(height: 16.h),

        // ALL TRANSITS TABLE
        buildCollapsibleSection(
          'Transit Planetary Positions',
          'All calculated transits',
          Icons.public,
          const Color(0xFF6366F1),
          isDark: isDark,
          child: buildCustomTable(
            headers: ['Planet', 'Deg', 'Nak', 'Pd', 'R', 'Zone'],
            rows: transits.map((p) => [
              Text(p['planet'].toString(), style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 11.sp, color: isDark ? Colors.white : Colors.black87)),
              Text(p['longitude'].toString().split('.').first, style: GoogleFonts.outfit(fontSize: 11.sp, color: isDark ? Colors.white70 : Colors.black87)),
              Text(p['nakshatra'].toString(), style: GoogleFonts.outfit(fontSize: 11.sp, color: isDark ? Colors.white70 : Colors.black87)),
              Text(p['pada'].toString(), style: GoogleFonts.outfit(fontSize: 11.sp, color: isDark ? Colors.white70 : Colors.black87)),
              Text(p['retrograde'] == true ? 'R' : '', style: GoogleFonts.outfit(fontSize: 11.sp, color: Colors.redAccent)),
              Text(p['zone'].toString().substring(0, 3), style: GoogleFonts.outfit(fontSize: 11.sp, color: isDark ? Colors.white70 : Colors.black87)),
            ]).toList(),
          ),
        ),
        SizedBox(height: 16.h),

        // MOVEMENT
        buildCollapsibleSection(
          'Movement Analysis',
          'Pravesha, Nirgamana, Stall',
          Icons.sync_alt,
          const Color(0xFF06B6D4),
          isDark: isDark,
          child: buildCustomTable(
            headers: ['Planet', 'Movement', 'Zone', 'Nature'],
            rows: transits.map((p) => [
              Text(p['planet'].toString(), style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 12.sp, color: isDark ? Colors.white : Colors.black87)),
              Text(p['movement'].toString(), style: GoogleFonts.outfit(fontSize: 12.sp, color: p['movement'] == 'PRAVESHA' ? Colors.green : p['movement'] == 'NIRGAMANA' ? Colors.orange : (isDark ? Colors.white70 : Colors.black87))),
              Text(p['zone'].toString(), style: GoogleFonts.outfit(fontSize: 12.sp, color: isDark ? Colors.white70 : Colors.black87)),
              Text(p['nature'].toString(), style: GoogleFonts.outfit(fontSize: 12.sp, color: isDark ? Colors.white70 : Colors.black87)),
            ]).toList(),
          ),
        ),
        SizedBox(height: 16.h),

        // ALERTS
        if (alerts.isNotEmpty)
          buildCollapsibleSection(
            'Kota Alerts',
            '${alerts.length} active conditions',
            Icons.warning_amber_rounded,
            const Color(0xFFEF4444),
            isDark: isDark,
            child: Column(
              children: alerts.map((a) => Container(
                margin: EdgeInsets.only(bottom: 8.h),
                padding: EdgeInsets.all(12.w),
                decoration: BoxDecoration(
                  color: Colors.redAccent.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8.r),
                  border: Border.all(color: Colors.redAccent.withValues(alpha: 0.3)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.info_outline, color: Colors.redAccent, size: 20.sp),
                    SizedBox(width: 8.w),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(a['rule'].toString(), style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 13.sp, color: isDark ? Colors.white : Colors.black87)),
                          SizedBox(height: 4.h),
                          Text(a['details'].toString(), style: GoogleFonts.outfit(fontSize: 12.sp, color: isDark ? Colors.white70 : Colors.black87)),
                        ],
                      ),
                    ),
                  ],
                ),
              )).toList(),
            ),
          ),
          
        if (alerts.isNotEmpty) SizedBox(height: 16.h),

        // NAKSHATRA MAPPING MASTER TABLE
        buildCollapsibleSection(
          '28-Nakshatra Reference',
          'Including Abhijit',
          Icons.star_border,
          const Color(0xFF8B5CF6),
          isDark: isDark,
          child: buildCustomTable(
            headers: ['#', 'Nakshatra', 'Rel', 'Zone'],
            rows: nakMapping.map((n) => [
              Text(n['index'].toString(), style: GoogleFonts.outfit(fontSize: 12.sp, color: isDark ? Colors.white70 : Colors.black87)),
              Text(n['nakshatra'].toString(), style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 12.sp, color: isDark ? Colors.white : Colors.black87)),
              Text(n['relative_position'].toString(), style: GoogleFonts.outfit(fontSize: 12.sp, color: isDark ? Colors.white70 : Colors.black87)),
              Text(n['zone'].toString(), style: GoogleFonts.outfit(fontSize: 12.sp, color: isDark ? Colors.white70 : Colors.black87)),
            ]).toList(),
          ),
        ),
      ],
    );
  }

  Widget _buildProfileChip(IconData icon, String text) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: Colors.white70, size: 13),
        SizedBox(width: 4.w),
        Text(text, style: GoogleFonts.outfit(color: Colors.white, fontSize: 11.5.sp, fontWeight: FontWeight.w500)),
      ],
    );
  }

  Widget _buildAscendantBadge(String label, String value) {
    return Expanded(
      child: Column(
        children: [
          Text(label, style: GoogleFonts.outfit(color: Colors.white70, fontSize: 10.sp), textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis),
          SizedBox(height: 2.h),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: GoogleFonts.outfit(color: Colors.white, fontSize: 11.5.sp, fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
              maxLines: 2,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildConsolidatedShadbalaChart(List<dynamic> items, bool isDark) {
    double maxRupas = 0;
    for (var item in items) {
      double r = (item['total_rupas'] ?? item['total_shadbala_rupas'] as num?)?.toDouble() ?? 0;
      if (r > maxRupas) maxRupas = r;
    }
    maxRupas = maxRupas > 0 ? maxRupas * 1.2 : 10.0;

    final planetOrder = {"Sun": 1, "Moon": 2, "Mars": 3, "Mercury": 4, "Jupiter": 5, "Venus": 6, "Saturn": 7};
    final sortedItems = List<dynamic>.from(items)..sort((a, b) {
      int orderA = planetOrder[a['planet']?.toString()] ?? 99;
      int orderB = planetOrder[b['planet']?.toString()] ?? 99;
      return orderA.compareTo(orderB);
    });

    return Container(
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Shadbala Strength (Total Rupas)', style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 14.sp)),
          SizedBox(height: 20.h),
          SizedBox(
            height: 180.h,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: sortedItems.map((sData) {
                final pName = sData['planet']?.toString() ?? 'P';
                final shortName = pName.length > 2 ? pName.substring(0, 2) : pName;
                final rupas = (sData['total_rupas'] ?? sData['total_shadbala_rupas'] as num?)?.toDouble() ?? 0;
                double percent = (rupas / maxRupas).clamp(0.0, 1.0).toDouble();
                
                return Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Text(rupas.toStringAsFixed(2), style: GoogleFonts.outfit(fontSize: 10.sp, fontWeight: FontWeight.bold)),
                      SizedBox(height: 6.h),
                      Stack(
                        alignment: Alignment.bottomCenter,
                        children: [
                          Container(
                            height: 120.0.h,
                            width: 24.w,
                            decoration: BoxDecoration(
                              color: isDark ? Colors.white12 : Colors.grey.shade200,
                              borderRadius: BorderRadius.vertical(top: Radius.circular(4)),
                            ),
                          ),
                          Container(
                            height: 120.0.h * percent,
                            width: 24.w,
                            decoration: const BoxDecoration(
                              color: Color(0xFF009688),
                              borderRadius: BorderRadius.vertical(top: Radius.circular(4)),
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: 8.h),
                      Text(shortName, style: GoogleFonts.outfit(fontSize: 11.sp, fontWeight: FontWeight.bold, color: isDark ? Colors.white70 : Colors.black87)),
                    ],
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildShadbalaTable(List<dynamic> items, bool isDark) {
    final planetOrder = {"Sun": 1, "Moon": 2, "Mars": 3, "Mercury": 4, "Jupiter": 5, "Venus": 6, "Saturn": 7};
    final sortedItems = List<dynamic>.from(items)..sort((a, b) {
      int orderA = planetOrder[a['planet']?.toString()] ?? 99;
      int orderB = planetOrder[b['planet']?.toString()] ?? 99;
      return orderA.compareTo(orderB);
    });

    Widget buildRow(String title, String key, {bool isHeader = false, bool isTotal = false, bool isCategory = false}) {
      return Container(
        padding: EdgeInsets.symmetric(vertical: 10.h, horizontal: 8.w),
        color: isHeader ? (isDark ? const Color(0xFF334155).withValues(alpha: 0.5) : const Color(0xFFF1F5F9)) : Colors.transparent,
        child: Row(
          children: [
            Expanded(
              flex: 3,
              child: Text(
                title,
                style: GoogleFonts.outfit(
                  fontSize: 11.sp,
                  fontWeight: isHeader || isTotal || isCategory ? FontWeight.bold : FontWeight.w500,
                  color: isHeader 
                      ? (isDark ? Colors.white70 : const Color(0xFF334155)) 
                      : (isTotal || isCategory ? const Color(0xFF009688) : (isDark ? Colors.white : Colors.black87)),
                ),
              ),
            ),
            ...sortedItems.map((sData) {
              final breakdown = (sData['breakdown_virupas'] as Map<String, dynamic>?) ?? {};
              String valStr = '';
              if (isHeader) {
                final pName = sData['planet']?.toString() ?? '';
                valStr = pName.length > 2 ? pName.substring(0, 3) : pName;
              } else if (key == 'rank') {
                final val = sData[key] ?? breakdown[key] ?? 0;
                valStr = val.toString();
              } else {
                final val = sData[key] ?? breakdown[key] ?? 0;
                double numVal = (val is num) ? val.toDouble() : double.tryParse(val.toString()) ?? 0.0;
                valStr = numVal.toStringAsFixed(2);
              }
              return Expanded(
                flex: 2,
                child: Text(
                  valStr,
                  style: GoogleFonts.outfit(
                    fontSize: 10.5.sp,
                    fontWeight: isHeader || isTotal || isCategory ? FontWeight.bold : FontWeight.w500,
                    color: isHeader 
                        ? (isDark ? Colors.white : Colors.black) 
                        : (isTotal || isCategory ? const Color(0xFF009688) : (isDark ? Colors.white70 : Colors.black87)),
                  ),
                  textAlign: TextAlign.center,
                ),
              );
            }),
          ],
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
      ),
      child: Column(
        children: [
          buildRow('Bala', '', isHeader: true),
          buildRow('Uchcha', 'uchcha'),
          buildRow('Saptavargaja', 'saptavargaja'),
          buildRow('Oja-Yugma', 'oja_yugma'),
          buildRow('Kendradi', 'kendradi'),
          buildRow('Drekkana', 'drekkana'),
          Divider(height: 1.h),
          buildRow('Sthana Bala', 'sthana_bala', isCategory: true),
          Divider(height: 1.h),
          buildRow('Dig Bala', 'dig_bala', isCategory: true),
          Divider(height: 1.h),
          buildRow('Natonnata', 'natonnata'),
          buildRow('Paksha', 'paksha'),
          buildRow('Tribhaga', 'tribhaga'),
          buildRow('Abda', 'abda'),
          buildRow('Maasa', 'maasa'),
          buildRow('Vaara', 'vaara'),
          buildRow('Hora', 'hora'),
          buildRow('Ayana', 'ayana'),
          buildRow('Yuddha', 'yuddha'),
          Divider(height: 1.h),
          buildRow('Kaala Bala', 'kala_bala', isCategory: true),
          Divider(height: 1.h),
          buildRow('Cheshta', 'chesta_bala', isCategory: true),
          Divider(height: 1.h),
          buildRow('Naisargika', 'naisargika_bala', isCategory: true),
          Divider(height: 1.h),
          buildRow('Drig Bala', 'drik_bala', isCategory: true),
          Divider(height: 1.h),
          buildRow('Shadbala', 'total_virupas', isCategory: true),
          buildRow('In Rupas', 'total_rupas', isCategory: true),
          buildRow('Minimum', 'minimum'),
          Divider(height: 1.h),
          buildRow('Strength', 'strength', isCategory: true),
          buildRow('Rank', 'rank', isCategory: true),
          Divider(height: 1.h),
          buildRow('Ishta Phala', 'ishta_phala'),
          buildRow('Kashta Phala', 'kashta_phala'),
        ],
      ),
    );
  }

  Widget _buildBalaChip(String text, bool isDark) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(8.r),
      ),
      child: Text(text, style: GoogleFonts.outfit(fontSize: 10.5.sp, fontWeight: FontWeight.w500)),
    );
  }

  String _formatPlanetDisplayName(String name, String sanskrit) {
    String cleanSanskrit = sanskrit.replaceAll(RegExp(r'\([^)]*\)'), '').trim();
    if (cleanSanskrit.isNotEmpty && !name.contains(cleanSanskrit)) {
      return '$name ($cleanSanskrit)';
    }
    return name;
  }

  Widget _buildDetailedPlanetCard(
    int index,
    String name,
    String sanskrit,
    String sign,
    String degree,
    double speed,
    bool isRetro,
    String nakshatra,
    String pada,
    String house,
    String nakshatraLord,
    String starLord,
    String subLord,
    String subSubLord,
    String navSign,
    bool isVargottama,
    String dignity,
    Color accentColor,
    bool isDark, {
    String? kpSignificators,
  }) {
    final displayName = _formatPlanetDisplayName(name, sanskrit);

    return StaggeredAnimatedItem(
      index: index,
      child: Container(
        margin: EdgeInsets.only(bottom: 10.h),
        padding: EdgeInsets.all(14.w),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1E293B) : Colors.white,
          borderRadius: BorderRadius.circular(16.r),
          border: Border.all(
            color: isVargottama
                ? const Color(0xFF059669).withValues(alpha: 0.6)
                : (isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
          ),
        ),
        child: Column(
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Container(
                  width: 4.w,
                  height: 48.h,
                  decoration: BoxDecoration(color: accentColor, borderRadius: BorderRadius.circular(2.r)),
                ),
                SizedBox(width: 10.w),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              displayName,
                              style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 14.5.sp),
                              overflow: TextOverflow.ellipsis,
                              maxLines: 1,
                            ),
                          ),
                          if (isRetro) ...[
                            SizedBox(width: 4.w),
                            Container(
                              padding: EdgeInsets.symmetric(horizontal: 4.w, vertical: 1.h),
                              decoration: BoxDecoration(
                                color: Colors.red.withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(4.r),
                              ),
                              child: Text('R', style: GoogleFonts.outfit(fontSize: 9.5.sp, fontWeight: FontWeight.bold, color: Colors.red)),
                            ),
                          ],
                          if (isVargottama) ...[
                            SizedBox(width: 4.w),
                            Container(
                              padding: EdgeInsets.symmetric(horizontal: 5.w, vertical: 1.h),
                              decoration: BoxDecoration(
                                color: const Color(0xFF059669).withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(4.r),
                              ),
                              child: Text('Vargottama 🌟', style: GoogleFonts.outfit(fontSize: 9.0.sp, fontWeight: FontWeight.bold, color: const Color(0xFF059669))),
                            ),
                          ],
                        ],
                      ),
                      SizedBox(height: 2.h),
                      Text(
                        '$sign • House $house • $degree (${speed >= 0 ? '+' : ''}${speed.toStringAsFixed(3)}°/d)',
                        style: GoogleFonts.outfit(fontSize: 11.5.sp, color: accentColor, fontWeight: FontWeight.w600),
                      ),
                      Text(
                        '$nakshatra Pada $pada (Lord: $nakshatraLord)',
                        style: GoogleFonts.outfit(fontSize: 10.5.sp, color: isDark ? Colors.white60 : Colors.black54),
                      ),
                    ],
                  ),
                ),
                SizedBox(width: 6.w),
                Container(
                  constraints: const BoxConstraints(maxWidth: 130),
                  padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
                  decoration: BoxDecoration(
                    color: accentColor.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(10.r),
                  ),
                  child: Text(
                    dignity,
                    style: GoogleFonts.outfit(fontSize: 10.5.sp, fontWeight: FontWeight.bold, color: accentColor),
                    textAlign: TextAlign.center,
                  ),
                ),
              ],
            ),
            SizedBox(height: 8.h),
            Container(
              padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 6.h),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(10.r),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'KP Lords: Star: $starLord • Sub: $subLord${subSubLord.isNotEmpty ? ' • SS: $subSubLord' : ''}',
                      style: GoogleFonts.outfit(fontSize: 10.5.sp, fontWeight: FontWeight.w600, color: const Color(0xFF4338CA)),
                    ),
                  ),
                  if (navSign.isNotEmpty) ...[
                    SizedBox(width: 6.w),
                    Text(
                      'D9: $navSign',
                      style: GoogleFonts.outfit(fontSize: 10.5.sp, fontWeight: FontWeight.w600, color: isDark ? Colors.white70 : Colors.black87),
                    ),
                  ],
                ],
              ),
            ),
            if (kpSignificators != null) ...[
              SizedBox(height: 8.h),
              Container(
                padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 6.h),
                decoration: BoxDecoration(
                  color: const Color(0xFF059669).withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10.r),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        kpSignificators,
                        style: GoogleFonts.outfit(
                          fontSize: 11.sp,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFF059669),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
  // TAB 6: PANCHANGA
  // =========================================================================
  Widget _buildPanchangaTab(BuildContext context, bool isDark) {
    final panchanga = _kundliData?['panchanga'] as Map<String, dynamic>?;
    if (panchanga == null) {
      return Center(child: Text('Panchanga data not available.'));
    }

    Widget buildSectionHeader(String title, {String? trailing}) {
      return Padding(
        padding: EdgeInsets.only(top: 24.h, bottom: 12.h),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              title,
              style: GoogleFonts.outfit(
                fontSize: 18.sp,
                fontWeight: FontWeight.bold,
                color: isDark ? Colors.white : const Color(0xFF334155),
              ),
            ),
            if (trailing != null)
              Container(
                padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
                decoration: BoxDecoration(
                  color: const Color(0xFFFDE68A).withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(12.r),
                ),
                child: Text(
                  trailing,
                  style: GoogleFonts.outfit(
                    fontSize: 11.sp,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFFD97706),
                  ),
                ),
              ),
          ],
        ),
      );
    }

    Widget buildTopGradientCard() {
      return Container(
        padding: EdgeInsets.all(20.w),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFFF59E0B), Color(0xFFD97706)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(20.r),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFFF59E0B).withValues(alpha: 0.3),
              blurRadius: 12,
              offset: const Offset(0, 4),
            )
          ],
        ),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildTimeColumn(Icons.wb_sunny_rounded, 'Sunrise', panchanga['sunrise']?.toString() ?? ''),
                _buildTimeColumn(Icons.wb_twilight_rounded, 'Sunset', panchanga['sunset']?.toString() ?? ''),
                _buildTimeColumn(Icons.nights_stay_rounded, 'Moonrise', panchanga['moonrise']?.toString() ?? ''),
                _buildTimeColumn(Icons.bedtime_rounded, 'Moonset', panchanga['moonset']?.toString() ?? ''),
              ],
            ),
            SizedBox(height: 16.h),
            Container(height: 1.h, color: Colors.white.withValues(alpha: 0.2)),
            SizedBox(height: 12.h),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Vikram Samvat: ${panchanga['samvatsara_vikram']}',
                  style: GoogleFonts.outfit(color: Colors.white, fontSize: 12.sp, fontWeight: FontWeight.w600),
                ),
                Text(
                  'Shaka: ${panchanga['samvatsara_shaka']}',
                  style: GoogleFonts.outfit(color: Colors.white, fontSize: 12.sp, fontWeight: FontWeight.w600),
                ),
              ],
            )
          ],
        ),
      );
    }

    Widget buildDetailCard(IconData icon, Color iconColor, String title, String badgeText, String details, String timing) {
      return Container(
        margin: EdgeInsets.only(bottom: 12.h),
        padding: EdgeInsets.all(16.w),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1E293B) : Colors.white,
          borderRadius: BorderRadius.circular(16.r),
          border: Border.all(color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
          boxShadow: [
            BoxShadow(
              color: (isDark ? Colors.black : const Color(0xFF94A3B8)).withValues(alpha: 0.05),
              blurRadius: 8,
              offset: const Offset(0, 2),
            )
          ],
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: EdgeInsets.all(12.w),
              decoration: BoxDecoration(
                color: iconColor.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: iconColor, size: 24),
            ),
            SizedBox(width: 16.w),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          title,
                          style: GoogleFonts.outfit(
                            fontSize: 15.sp,
                            fontWeight: FontWeight.bold,
                            color: iconColor,
                          ),
                        ),
                      ),
                      if (badgeText.isNotEmpty)
                        Container(
                          padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF3F4F6),
                            borderRadius: BorderRadius.circular(8.r),
                          ),
                          child: Text(
                            badgeText,
                            style: GoogleFonts.outfit(fontSize: 10.sp, fontWeight: FontWeight.w600, color: const Color(0xFF475569)),
                          ),
                        ),
                    ],
                  ),
                  SizedBox(height: 6.h),
                  Text(
                    details,
                    style: GoogleFonts.outfit(
                      fontSize: 13.5.sp,
                      fontWeight: FontWeight.w600,
                      color: isDark ? Colors.white70 : const Color(0xFF475569),
                    ),
                  ),
                  SizedBox(height: 6.h),
                  Text(
                    timing,
                    style: GoogleFonts.outfit(
                      fontSize: 12.sp,
                      color: isDark ? Colors.white54 : const Color(0xFF64748B),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    Widget buildListRow(String label, String value, {bool isHighlight = false, bool isDanger = false}) {
      Color valColor = isDark ? Colors.white : Colors.black87;
      if (isHighlight) valColor = const Color(0xFF10B981);
      if (isDanger) valColor = const Color(0xFFEF4444);

      return Padding(
        padding: EdgeInsets.symmetric(vertical: 10.h, horizontal: 16.w),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 5,
              child: Text(
                label,
                style: GoogleFonts.outfit(
                  fontSize: 14.sp,
                  fontWeight: FontWeight.bold,
                  color: isDark ? Colors.white70 : const Color(0xFF475569),
                ),
              ),
            ),
            Expanded(
              flex: 7,
              child: Text(
                value,
                style: GoogleFonts.outfit(
                  fontSize: 14.sp,
                  fontWeight: FontWeight.w600,
                  color: valColor,
                ),
              ),
            ),
          ],
        ),
      );
    }

    Widget buildSimpleCard(List<Widget> rows) {
      return Container(
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1E293B) : Colors.white,
          borderRadius: BorderRadius.circular(16.r),
          border: Border.all(color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
        ),
        child: Column(
          children: [
            for (int i = 0; i < rows.length; i++) ...[
              rows[i],
              if (i < rows.length - 1)
                Divider(height: 1.h, thickness: 1, color: isDark ? const Color(0xFF334155) : const Color(0xFFF1F5F9)),
            ]
          ],
        ),
      );
    }

    return ListView(
      padding: EdgeInsets.all(16.w),
      physics: const BouncingScrollPhysics(),
      children: [
        // Location & Date Context
        Center(
          child: Text(
            'Date: ${panchanga['formatted_date'] ?? ''} | Place: ${panchanga['place'] ?? ''}',
            style: GoogleFonts.outfit(fontSize: 13.sp, fontWeight: FontWeight.w500, color: isDark ? Colors.white60 : Colors.black54),
          ),
        ),
        SizedBox(height: 16.h),
        
        buildTopGradientCard(),

        buildSectionHeader('The 5 Essential Elements', trailing: 'Vedic Panchanga'),
        
        buildDetailCard(
          Icons.calendar_today_rounded,
          const Color(0xFFF59E0B),
          '1. Vaara (Vedic Day)',
          '',
          panchanga['vaara']?.toString() ?? '',
          'Governed by ${panchanga['vaara']?.toString().split(' ').last.replaceAll(RegExp(r'[()]'), '') ?? ''}',
        ),
        
        buildDetailCard(
          Icons.brightness_4_rounded,
          const Color(0xFFF97316),
          '2. Tithi (Lunar Day)',
          panchanga['tithi']?['deity_or_nature']?.toString().split('/').first.trim() ?? '',
          panchanga['tithi']?['name']?.toString() ?? '',
          panchanga['tithi']?['timing']?.toString() ?? '',
        ),
        
        buildDetailCard(
          Icons.star_rounded,
          const Color(0xFF8B5CF6),
          '3. Nakshatra (Lunar Mansion)',
          'Star',
          panchanga['nakshatra']?['name']?.toString() ?? '',
          panchanga['nakshatra']?['timing']?.toString() ?? '',
        ),
        
        buildDetailCard(
          Icons.self_improvement_rounded,
          const Color(0xFF10B981),
          '4. Yoga (Solar-Lunar Angle)',
          'Benefic',
          panchanga['yoga']?['name']?.toString() ?? '',
          panchanga['yoga']?['timing']?.toString() ?? '',
        ),
        
        buildDetailCard(
          Icons.bubble_chart_rounded,
          const Color(0xFF06B6D4),
          '5. Karana (Half-Tithi)',
          'Action',
          panchanga['karana']?['name']?.toString() ?? '',
          panchanga['karana']?['timing']?.toString() ?? '',
        ),

        buildSectionHeader('Luminaries & Timings'),
        buildSimpleCard([
          buildListRow('Sun Sign', panchanga['sun_sign']?.toString() ?? ''),
          buildListRow('Moon Sign', panchanga['moon_sign']?.toString() ?? ''),
          buildListRow('Vedic Sunrise', panchanga['vedic_sunrise']?.toString() ?? ''),
          buildListRow('Vedic Sunset', panchanga['vedic_sunset']?.toString() ?? ''),
          buildListRow('Sidereal Time', panchanga['sidereal_time']?.toString() ?? ''),
          buildListRow('Day Duration', panchanga['day_duration']?.toString() ?? ''),
          buildListRow('Night Duration', panchanga['night_duration']?.toString() ?? ''),
        ]),

        buildSectionHeader('Auspicious Muhurtas'),
        buildSimpleCard([
          buildListRow('Abhijit Muhurta', '${panchanga['abhijit_muhurta']?['start_time'] ?? ''} - ${panchanga['abhijit_muhurta']?['end_time'] ?? ''}', isHighlight: true),
          buildListRow('Amrita Kala', '${panchanga['amrita_kala']?['start_time'] ?? ''} - ${panchanga['amrita_kala']?['end_time'] ?? ''}', isHighlight: true),
        ]),

        buildSectionHeader('Inauspicious Timings'),
        buildSimpleCard([
          buildListRow('Rahu Kala', '${panchanga['rahu_kaal']?['start_time'] ?? ''} - ${panchanga['rahu_kaal']?['end_time'] ?? ''}', isDanger: true),
          buildListRow('Yamaganda Kala', '${panchanga['yamaganda']?['start_time'] ?? ''} - ${panchanga['yamaganda']?['end_time'] ?? ''}', isDanger: true),
          buildListRow('Gulika Kala', '${panchanga['gulika_kaal']?['start_time'] ?? ''} - ${panchanga['gulika_kaal']?['end_time'] ?? ''}', isDanger: true),
          buildListRow('Dur Muhurta', '${panchanga['dur_muhurta']?['start_time'] ?? ''} - ${panchanga['dur_muhurta']?['end_time'] ?? ''}', isDanger: true),
          buildListRow('Varjyam', '${panchanga['varjyam']?['start_time'] ?? ''} - ${panchanga['varjyam']?['end_time'] ?? ''}', isDanger: true),
        ]),

        buildSectionHeader('Ritu, Ayana & Maasa'),
        buildSimpleCard([
          buildListRow('Chandra Maasa (Amanta)', panchanga['chandra_maasa_amanta']?.toString() ?? ''),
          buildListRow('Chandra Maasa (Purnimanta)', panchanga['chandra_maasa_purnimanta']?.toString() ?? ''),
          buildListRow('Drika Ritu', panchanga['drika_ritu']?.toString() ?? ''),
          buildListRow('Vedic Ritu', panchanga['vedic_ritu']?.toString() ?? ''),
          buildListRow('Drika Ayana', panchanga['drika_ayana']?.toString() ?? ''),
          buildListRow('Vedic Ayana', panchanga['vedic_ayana']?.toString() ?? ''),
        ]),
        
        SizedBox(height: 24.h),
      ],
    );
  }

  Widget _buildTimeColumn(IconData icon, String label, String time) {
    return Column(
      children: [
        Icon(icon, color: Colors.white, size: 20),
        SizedBox(height: 6.h),
        Text(label, style: GoogleFonts.outfit(color: Colors.white70, fontSize: 11.sp, fontWeight: FontWeight.w500)),
        SizedBox(height: 2.h),
        Text(time, style: GoogleFonts.outfit(color: Colors.white, fontSize: 13.sp, fontWeight: FontWeight.bold)),
      ],
    );
  }
}

class _LocationSelectorSheet extends StatefulWidget {
  final Function(Map<String, String> city) onSelect;

  const _LocationSelectorSheet({required this.onSelect});

  @override
  State<_LocationSelectorSheet> createState() => _LocationSelectorSheetState();
}

class _LocationSelectorSheetState extends State<_LocationSelectorSheet> {
  final TextEditingController _searchCtrl = TextEditingController();
  bool _isSearching = false;
  List<Map<String, String>> _searchResults = [];
  Timer? _debounceTimer;

  @override
  void initState() {
    super.initState();
    _fetchPlaces('');
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _debounceTimer?.cancel();
    super.dispose();
  }

  Future<void> _fetchPlaces(String query) async {
    setState(() => _isSearching = true);
    try {
      final results = await AstroApiService.getPlaces(query: query);
      if (mounted) {
        setState(() {
          _searchResults = results;
          _isSearching = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isSearching = false);
      }
    }
  }

  void _onSearchChanged(String query) {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 300), () {
      _fetchPlaces(query);
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      height: MediaQuery.of(context).size.height * 0.75,
      padding: EdgeInsets.all(24.w),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF161A25) : Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(32.r)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 40.w,
              height: 4.h,
              decoration: BoxDecoration(
                color: Colors.grey.withValues(alpha: 0.3),
                borderRadius: BorderRadius.circular(2.r),
              ),
            ),
          ),
          SizedBox(height: 20.h),
          Text(
            'Select Location',
            style: GoogleFonts.outfit(
              fontSize: 20.sp,
              fontWeight: FontWeight.bold,
              color: isDark ? Colors.white : Colors.black87,
            ),
          ),
          SizedBox(height: 14.h),
          TextField(
            controller: _searchCtrl,
            style: TextStyle(color: isDark ? Colors.white : Colors.black87),
            decoration: InputDecoration(
              hintText: 'Search for a city (e.g. Chennai, Mumbai)...',
              hintStyle: TextStyle(color: isDark ? Colors.white54 : Colors.black54),
              prefixIcon: const Icon(Icons.search, color: Color(0xFF4338CA)),
              suffixIcon: _searchCtrl.text.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear, size: 18),
                      onPressed: () {
                        _searchCtrl.clear();
                        _fetchPlaces('');
                      },
                    )
                  : null,
              filled: true,
              fillColor: isDark ? Colors.black.withValues(alpha: 0.2) : Colors.grey.withValues(alpha: 0.1),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(16.r), borderSide: BorderSide.none),
            ),
            onChanged: _onSearchChanged,
          ),
          SizedBox(height: 16.h),
          Expanded(
            child: _isSearching
                ? const Center(child: CircularProgressIndicator(color: Color(0xFF4338CA)))
                : _searchResults.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.location_off_rounded, size: 40.sp, color: Colors.grey),
                            SizedBox(height: 8.h),
                            Text(
                              'No matching locations found',
                              style: GoogleFonts.outfit(fontSize: 14.sp, color: isDark ? Colors.white60 : Colors.black54),
                            ),
                            SizedBox(height: 4.h),
                            Text(
                              'You can also type your city and coordinates directly in the form.',
                              textAlign: TextAlign.center,
                              style: GoogleFonts.outfit(fontSize: 12.sp, color: Colors.grey),
                            ),
                          ],
                        ),
                      )
                    : ListView.builder(
                        itemCount: _searchResults.length,
                        itemBuilder: (context, index) {
                          final city = _searchResults[index];
                          final cityName = city['city'] ?? 'Unknown';
                          return ListTile(
                            leading: const Icon(Icons.location_on, color: Color(0xFF4338CA)),
                            title: Text(
                              cityName,
                              style: GoogleFonts.outfit(fontSize: 15.sp, fontWeight: FontWeight.w600, color: isDark ? Colors.white : Colors.black87),
                            ),
                            subtitle: Text(
                              '${city['coords']} • ${city['tz']}',
                              style: GoogleFonts.outfit(fontSize: 12.sp, color: isDark ? Colors.white54 : Colors.black54),
                            ),
                            onTap: () {
                              widget.onSelect(city);
                              Navigator.pop(context);
                            },
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}

class _EditBirthDetailsDialog extends StatefulWidget {
  final String initialName;
  final DateTime? initialDateTime;
  final String initialDob;
  final String initialTob;
  final String initialPob;
  final double initialLat;
  final double initialLon;
  final double initialTz;
  final bool isKpMode;
  final bool isProfileAlreadySet;
  final Function(String name, DateTime birthDateTime, String pob, double lat, double lon, double tz) onSave;

  const _EditBirthDetailsDialog({
    required this.initialName,
    this.initialDateTime,
    required this.initialDob,
    required this.initialTob,
    required this.initialPob,
    required this.initialLat,
    required this.initialLon,
    required this.initialTz,
    this.isKpMode = false,
    this.isProfileAlreadySet = false,
    required this.onSave,
  });

  @override
  State<_EditBirthDetailsDialog> createState() => _EditBirthDetailsDialogState();
}

class _EditBirthDetailsDialogState extends State<_EditBirthDetailsDialog> {
  late TextEditingController _nameCtrl;
  late TextEditingController _pobCtrl;
  late TextEditingController _latCtrl;
  late TextEditingController _lonCtrl;
  late TextEditingController _tzCtrl;
  DateTime? _selectedDate;
  TimeOfDay? _selectedTime;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    final bool isStatic = widget.initialPob.toLowerCase().contains('hajipur');

    _nameCtrl = TextEditingController(text: widget.initialName.isNotEmpty ? widget.initialName : 'User');
    _pobCtrl = TextEditingController(text: isStatic ? '' : (widget.initialPob.isNotEmpty ? widget.initialPob : 'New Delhi, Delhi, India'));
    _latCtrl = TextEditingController(
      text: (!isStatic && widget.initialLat != 0.0) ? widget.initialLat.toString() : '28.6139',
    );
    _lonCtrl = TextEditingController(
      text: (!isStatic && widget.initialLon != 0.0) ? widget.initialLon.toString() : '77.2090',
    );
    _tzCtrl = TextEditingController(
      text: (widget.initialTz != 0.0) ? widget.initialTz.toString() : '5.5',
    );

    if (widget.isProfileAlreadySet && !isStatic && widget.initialDateTime != null) {
      _selectedDate = widget.initialDateTime;
      _selectedTime = TimeOfDay(
        hour: widget.initialDateTime!.hour,
        minute: widget.initialDateTime!.minute,
      );
    } else if (widget.isProfileAlreadySet && !isStatic && widget.initialDob.isNotEmpty && widget.initialTob.isNotEmpty) {
      _selectedDate = _parseDob(widget.initialDob);
      _selectedTime = _parseTob(widget.initialTob);
    } else {
      _selectedDate = now;
      _selectedTime = TimeOfDay(hour: now.hour, minute: now.minute);
    }

    _selectedDate ??= now;
    _selectedTime ??= TimeOfDay(hour: now.hour, minute: now.minute);
  }

  DateTime? _parseDob(String raw) {
    final s = raw.trim();
    if (s.isEmpty) return null;
    final formats = [
      DateFormat('dd MMM yyyy'),
      DateFormat('d MMM yyyy'),
      DateFormat('yyyy-MM-dd'),
      DateFormat('dd/MM/yyyy'),
      DateFormat('dd-MM-yyyy'),
    ];
    for (final f in formats) {
      try {
        return f.parse(s);
      } catch (_) {}
    }
    return null;
  }

  TimeOfDay? _parseTob(String raw) {
    final s = raw.replaceAll('\u202F', ' ').replaceAll('\u00A0', ' ').trim();
    if (s.isEmpty) return null;

    final match = RegExp(r'^(\d{1,2})[:.](\d{2})(?::\d{2})?\s*([AaPp][Mm])?').firstMatch(s);
    if (match != null) {
      int h = int.parse(match.group(1)!);
      final m = int.parse(match.group(2)!);
      final ampm = match.group(3)?.toUpperCase();
      if (ampm != null) {
        if (ampm == 'PM' && h < 12) h += 12;
        if (ampm == 'AM' && h == 12) h = 0;
      }
      return TimeOfDay(hour: h.clamp(0, 23), minute: m.clamp(0, 59));
    }

    final formats = [
      DateFormat('hh:mm a'),
      DateFormat('h:mm a'),
      DateFormat('HH:mm:ss'),
      DateFormat('HH:mm'),
    ];
    for (final f in formats) {
      try {
        final dt = f.parse(s);
        return TimeOfDay(hour: dt.hour, minute: dt.minute);
      } catch (_) {}
    }
    return null;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _pobCtrl.dispose();
    _latCtrl.dispose();
    _lonCtrl.dispose();
    _tzCtrl.dispose();
    super.dispose();
  }

  void _showLocationSelector() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => _LocationSelectorSheet(
        onSelect: (city) {
          setState(() {
            _pobCtrl.text = city['city'] ?? '';
            _latCtrl.text = city['lat_val'] ?? _latCtrl.text;
            _lonCtrl.text = city['lon_val'] ?? _lonCtrl.text;
            _tzCtrl.text = city['tz_val'] ?? _tzCtrl.text;
          });
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final formattedDob = _selectedDate != null
        ? DateFormat('dd MMM yyyy').format(_selectedDate!)
        : 'Select Date';
    final formattedTob = _selectedTime != null
        ? DateFormat('hh:mm a').format(DateTime(2020, 1, 1, _selectedTime!.hour, _selectedTime!.minute))
        : 'Select Time';

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 24.h),
      child: Container(
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF0F172A) : Colors.white,
          borderRadius: BorderRadius.circular(26.r),
          border: Border.all(
            color: isDark ? const Color(0xFF1E293B) : const Color(0xFFE2E8F0),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.5 : 0.15),
              blurRadius: 24,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: EdgeInsets.all(20.w),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Color(0xFF1E1B4B), Color(0xFF312E81), Color(0xFF4338CA)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.stars_rounded, color: Colors.amber, size: 28),
                    SizedBox(width: 12.w),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Edit Birth Profile',
                            style: GoogleFonts.outfit(
                              fontWeight: FontWeight.bold,
                              fontSize: 18.sp,
                              color: Colors.white,
                            ),
                          ),
                          Text(
                            'Recalculate Planetary Placements',
                            style: GoogleFonts.outfit(
                              fontSize: 12.sp,
                              color: Colors.white70,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: EdgeInsets.all(20.w),
                child: Column(
                  children: [
                    TextField(
                      controller: _nameCtrl,
                      decoration: InputDecoration(
                        labelText: 'Full Name',
                        hintText: 'Enter Full Name',
                        prefixIcon: const Icon(Icons.person_rounded, color: Color(0xFF4338CA)),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14.r)),
                      ),
                    ),
                    SizedBox(height: 14.h),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Date & Time',
                          style: GoogleFonts.outfit(
                            fontSize: 12.sp,
                            fontWeight: FontWeight.w600,
                            color: isDark ? Colors.white70 : const Color(0xFF475569),
                          ),
                        ),
                        InkWell(
                          onTap: () {
                            final now = DateTime.now();
                            setState(() {
                              _selectedDate = now;
                              _selectedTime = TimeOfDay(hour: now.hour, minute: now.minute);
                            });
                          },
                          borderRadius: BorderRadius.circular(8.r),
                          child: Container(
                            padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 3.h),
                            decoration: BoxDecoration(
                              color: const Color(0xFF4338CA).withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(8.r),
                            ),
                            child: Row(
                              children: [
                                Icon(Icons.access_time_filled_rounded, size: 13.sp, color: const Color(0xFF4338CA)),
                                SizedBox(width: 4.w),
                                Text(
                                  'Use Current Time',
                                  style: GoogleFonts.outfit(
                                    fontSize: 11.sp,
                                    fontWeight: FontWeight.bold,
                                    color: const Color(0xFF4338CA),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 6.h),
                    Row(
                      children: [
                        Expanded(
                          child: InkWell(
                            onTap: () async {
                              final dt = await showDatePicker(
                                context: context,
                                initialDate: _selectedDate ?? DateTime.now(),
                                firstDate: DateTime(1900),
                                lastDate: DateTime(2100),
                                builder: (context, child) {
                                  return Theme(
                                    data: Theme.of(context).copyWith(
                                      colorScheme: ColorScheme.fromSeed(
                                        seedColor: const Color(0xFF4338CA),
                                        brightness: isDark ? Brightness.dark : Brightness.light,
                                      ),
                                    ),
                                    child: child!,
                                  );
                                },
                              );
                              if (dt != null) {
                                setState(() => _selectedDate = dt);
                              }
                            },
                            borderRadius: BorderRadius.circular(14.r),
                            child: Container(
                              padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 13.h),
                              decoration: BoxDecoration(
                                border: Border.all(color: isDark ? Colors.white24 : Colors.grey.shade400),
                                borderRadius: BorderRadius.circular(14.r),
                              ),
                              child: Row(
                                children: [
                                  const Icon(Icons.calendar_today_rounded, size: 18, color: Color(0xFF4338CA)),
                                  SizedBox(width: 8.w),
                                  Expanded(
                                    child: Text(
                                      formattedDob,
                                      overflow: TextOverflow.ellipsis,
                                      style: GoogleFonts.outfit(
                                        fontSize: 12.5.sp,
                                        fontWeight: FontWeight.w600,
                                        color: isDark ? Colors.white : Colors.black87,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        SizedBox(width: 10.w),
                        Expanded(
                          child: InkWell(
                            onTap: () async {
                              final tm = await showTimePicker(
                                context: context,
                                initialTime: _selectedTime ?? TimeOfDay.now(),
                                builder: (context, child) {
                                  return Theme(
                                    data: Theme.of(context).copyWith(
                                      colorScheme: ColorScheme.fromSeed(
                                        seedColor: const Color(0xFF4338CA),
                                        brightness: isDark ? Brightness.dark : Brightness.light,
                                      ),
                                    ),
                                    child: child!,
                                  );
                                },
                              );
                              if (tm != null) {
                                setState(() => _selectedTime = tm);
                              }
                            },
                            borderRadius: BorderRadius.circular(14.r),
                            child: Container(
                              padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 13.h),
                              decoration: BoxDecoration(
                                border: Border.all(color: isDark ? Colors.white24 : Colors.grey.shade400),
                                borderRadius: BorderRadius.circular(14.r),
                              ),
                              child: Row(
                                children: [
                                  const Icon(Icons.access_time_rounded, size: 18, color: Color(0xFF4338CA)),
                                  SizedBox(width: 8.w),
                                  Expanded(
                                    child: Text(
                                      formattedTob,
                                      overflow: TextOverflow.ellipsis,
                                      style: GoogleFonts.outfit(
                                        fontSize: 12.5.sp,
                                        fontWeight: FontWeight.w600,
                                        color: isDark ? Colors.white : Colors.black87,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 14.h),
                    TextField(
                      controller: _pobCtrl,
                      readOnly: false,
                      decoration: InputDecoration(
                        labelText: 'Place of Birth',
                        hintText: 'e.g. Kanyakumari, Tamil Nadu, India',
                        prefixIcon: const Icon(Icons.location_on_rounded, color: Color(0xFF4338CA)),
                        suffixIcon: IconButton(
                          icon: const Icon(Icons.search_rounded, color: Color(0xFF4338CA)),
                          tooltip: 'Search City Coordinates',
                          onPressed: _showLocationSelector,
                        ),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14.r)),
                      ),
                    ),
                    SizedBox(height: 14.h),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _latCtrl,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                            decoration: InputDecoration(
                              labelText: 'Latitude',
                              hintText: 'e.g. 28.6139',
                              prefixIcon: const Icon(Icons.explore_rounded, color: Color(0xFF059669)),
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14.r)),
                            ),
                          ),
                        ),
                        SizedBox(width: 10.w),
                        Expanded(
                          child: TextField(
                            controller: _lonCtrl,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                            decoration: InputDecoration(
                              labelText: 'Longitude',
                              hintText: 'e.g. 77.2090',
                              prefixIcon: const Icon(Icons.explore_rounded, color: Color(0xFF059669)),
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14.r)),
                            ),
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 14.h),
                    TextField(
                      controller: _tzCtrl,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                      decoration: InputDecoration(
                        labelText: 'Time Zone Offset (e.g. 5.5 for IST)',
                        hintText: 'e.g. 5.5',
                        prefixIcon: const Icon(Icons.schedule_rounded, color: Color(0xFFD97706)),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14.r)),
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 18),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF0B1120) : const Color(0xFFF8FAFC),
                  borderRadius: const BorderRadius.vertical(bottom: Radius.circular(26)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: Text(
                          'Cancel',
                          style: GoogleFonts.outfit(
                            fontWeight: FontWeight.w600,
                            color: isDark ? Colors.white60 : Colors.black54,
                          ),
                        ),
                      ),
                    ),
                    SizedBox(width: 12.w),
                    Expanded(
                      flex: 3,
                      child: BouncyTouchCard(
                        onTap: () {
                          if (_selectedDate == null || _selectedTime == null) {
                            showDialog(
                              context: context,
                              builder: (c) => AlertDialog(
                                backgroundColor: isDark ? const Color(0xFF1E293B) : Colors.white,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                                title: Text(
                                  'Missing Information',
                                  style: GoogleFonts.outfit(
                                    color: isDark ? Colors.white : Colors.black,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                content: Text(
                                  'Please select your Date and Time of birth to continue.',
                                  style: GoogleFonts.outfit(
                                    color: isDark ? Colors.white70 : Colors.black87,
                                  ),
                                ),
                                actions: [
                                  TextButton(
                                    onPressed: () => Navigator.pop(c),
                                    child: Text(
                                      'OK',
                                      style: GoogleFonts.outfit(
                                        color: const Color(0xFF4338CA),
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            );
                            return;
                          }

                          final birthDateTime = DateTime(
                            _selectedDate!.year,
                            _selectedDate!.month,
                            _selectedDate!.day,
                            _selectedTime!.hour,
                            _selectedTime!.minute,
                          );

                          final name = _nameCtrl.text.trim().isEmpty ? 'User' : _nameCtrl.text.trim();
                          final pob = _pobCtrl.text.trim().isEmpty ? 'Unknown' : _pobCtrl.text.trim();
                          final lat = double.tryParse(_latCtrl.text.trim()) ?? widget.initialLat;
                          final lon = double.tryParse(_lonCtrl.text.trim()) ?? widget.initialLon;
                          final tz = double.tryParse(_tzCtrl.text.trim()) ?? widget.initialTz;

                          widget.onSave(name, birthDateTime, pob, lat, lon, tz);
                          Navigator.pop(context);
                        },
                        child: Container(
                          padding: EdgeInsets.symmetric(vertical: 14.h),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Color(0xFF4338CA), Color(0xFF6366F1)],
                            ),
                            borderRadius: BorderRadius.circular(14.r),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFF4338CA).withValues(alpha: 0.38),
                                blurRadius: 12,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(Icons.check_circle_rounded, color: Colors.white, size: 18),
                              SizedBox(width: 8.w),
                              Text(
                                'Save & Calculate',
                                style: GoogleFonts.outfit(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14.sp,
                                  color: Colors.white,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}



class _NorthIndianAshtakavargaPainter extends CustomPainter {
  final List<dynamic> points;
  final int ascSignIdx;
  final bool isDark;

  _NorthIndianAshtakavargaPainter({required this.points, required this.ascSignIdx, required this.isDark});

  @override
  void paint(Canvas canvas, Size size) {
    final strokeColor = isDark ? const Color(0xFF6366F1) : const Color(0xFF4338CA);
    final linePaint = Paint()
      ..color = strokeColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;

    final bgFill = Paint()
      ..color = isDark ? const Color(0xFF1E293B) : Colors.white
      ..style = PaintingStyle.fill;

    final w = size.width;
    final h = size.height;

    // Background
    final rect = Rect.fromLTWH(0, 0, w, h);
    canvas.drawRect(rect, bgFill);

    // Diagonals and inner diamond
    canvas.drawLine(Offset.zero, Offset(w, h), linePaint);
    canvas.drawLine(Offset(w, 0), Offset(0, h), linePaint);

    final kendraPath = Path()
      ..moveTo(w / 2, 0)
      ..lineTo(w, h / 2)
      ..lineTo(w / 2, h)
      ..lineTo(0, h / 2)
      ..close();
    canvas.drawPath(kendraPath, linePaint);

    // Outline
    canvas.drawRect(rect, linePaint);

    // House Centers for Text Placement
    final houseCenters = [
      Offset(w * 0.50, h * 0.20), // H1
      Offset(w * 0.25, h * 0.12), // H2
      Offset(w * 0.12, h * 0.25), // H3
      Offset(w * 0.25, h * 0.50), // H4
      Offset(w * 0.12, h * 0.75), // H5
      Offset(w * 0.25, h * 0.88), // H6
      Offset(w * 0.50, h * 0.80), // H7
      Offset(w * 0.75, h * 0.88), // H8
      Offset(w * 0.88, h * 0.75), // H9
      Offset(w * 0.75, h * 0.50), // H10
      Offset(w * 0.88, h * 0.25), // H11
      Offset(w * 0.75, h * 0.12), // H12
    ];

    for (int hIdx = 1; hIdx <= 12; hIdx++) {
      final signNumber = ((ascSignIdx + hIdx - 2) % 12) + 1;
      final point = (points[signNumber - 1] as num).toInt();
      
      final textColor = point >= 30 ? const Color(0xFF10B981) : (point <= 25 ? const Color(0xFFEF4444) : (isDark ? Colors.white : Colors.black87));
      
      final tp = TextPainter(
        text: TextSpan(
          text: '$point',
          style: GoogleFonts.outfit(
            color: textColor,
            fontSize: 22,
            fontWeight: FontWeight.bold,
          ),
        ),
        textAlign: TextAlign.center,
        textDirection: ui.TextDirection.ltr,
      );
      tp.layout();
      
      final center = houseCenters[hIdx - 1];
      tp.paint(canvas, Offset(center.dx - tp.width / 2, center.dy - tp.height / 2));
      
      // Draw tiny sign number
      final signTp = TextPainter(
        text: TextSpan(
          text: '$signNumber',
          style: GoogleFonts.outfit(
            color: isDark ? Colors.white30 : Colors.black26,
            fontSize: 10,
            fontWeight: FontWeight.bold,
          ),
        ),
        textAlign: TextAlign.center,
        textDirection: ui.TextDirection.ltr,
      );
      signTp.layout();
      
      // Position tiny sign number slightly above or below depending on house
      double sDx = center.dx - signTp.width / 2;
      double sDy = center.dy - tp.height / 2 - signTp.height - 2;
      
      if (hIdx == 1) sDy = center.dy - tp.height / 2 - signTp.height - 4;
      if (hIdx == 4) sDy = center.dy + tp.height / 2 + 2;
      if (hIdx == 7) sDy = center.dy + tp.height / 2 + 4;
      if (hIdx == 10) sDy = center.dy + tp.height / 2 + 2;
      
      signTp.paint(canvas, Offset(sDx, sDy));
    }
  }

  @override
  bool shouldRepaint(covariant _NorthIndianAshtakavargaPainter oldDelegate) {
    return true;
  }
}
