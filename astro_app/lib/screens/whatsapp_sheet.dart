import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/astro_api_service.dart';
import '../widgets/home_parts.dart';

/// Asks for the user's WhatsApp number, and lets them change or remove it later.
class WhatsAppSheet extends StatefulWidget {
  final String saved;
  const WhatsAppSheet({super.key, this.saved = ''});

  static const _phoneKey = 'whatsapp_phone';
  static const _askedKey = 'whatsapp_asked';

  /// Opens the sheet once, the first time the app is used.
  static Future<void> askOnce(BuildContext context) async {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(_askedKey) ?? false) return;
    await prefs.setBool(_askedKey, true);
    if (context.mounted) await open(context);
  }

  static Future<void> open(BuildContext context) async {
    final prefs = await SharedPreferences.getInstance();
    if (!context.mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: HomeColors.of(context).background,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => WhatsAppSheet(saved: prefs.getString(_phoneKey) ?? ''),
    );
  }

  @override
  State<WhatsAppSheet> createState() => _WhatsAppSheetState();
}

class _WhatsAppSheetState extends State<WhatsAppSheet> {
  static const _channel = MethodChannel('astro_app/phone');
  late final _phone = TextEditingController(text: widget.saved);
  String? _error;
  bool _busy = false;

  bool get _hasSaved => widget.saved.isNotEmpty;

  @override
  void initState() {
    super.initState();
    if (!_hasSaved) _pick();
  }

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  /// Android can offer the phone's own number. Elsewhere it has to be typed.
  Future<void> _pick() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      final phone = await _channel.invokeMethod<String>('pick');
      if (mounted && phone != null && _phone.text.isEmpty) _phone.text = phone;
    } catch (e) {
      debugPrint('Could not offer the phone number: $e');
    }
  }

  Future<void> _save({bool remove = false}) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final (phone, error) = await AstroApiService.setWhatsAppNumber(remove ? null : _phone.text);
    if (error == null) {
      final prefs = await SharedPreferences.getInstance();
      await (phone == null ? prefs.remove(WhatsAppSheet._phoneKey) : prefs.setString(WhatsAppSheet._phoneKey, phone));
    }
    if (!mounted) return;
    if (error != null) {
      setState(() {
        _busy = false;
        _error = error;
      });
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    Navigator.pop(context);
    messenger.showSnackBar(SnackBar(content: Text(remove ? 'WhatsApp messages are turned off.' : 'You will get messages on WhatsApp.')));
  }

  @override
  Widget build(BuildContext context) {
    final c = HomeColors.of(context);
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(20.w, 22.h, 20.w, 20.h + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        CircleAvatar(radius: 30.r, backgroundColor: const Color(0xFF128C4B), child: Icon(Icons.chat_rounded, color: Colors.white, size: 30.r)),
        SizedBox(height: 14.h),
        Text('Get messages on WhatsApp', textAlign: TextAlign.center, style: homeText(20, c.text, FontWeight.w800)),
        SizedBox(height: 6.h),
        Text('Hear from our astrologers about your readings.', textAlign: TextAlign.center, style: homeText(14, c.muted)),
        SizedBox(height: 18.h),
        TextField(
          controller: _phone,
          enabled: !_busy,
          keyboardType: TextInputType.phone,
          autofillHints: const [AutofillHints.telephoneNumber],
          style: homeText(16, c.text),
          onSubmitted: (_) => _save(),
          decoration: InputDecoration(
            labelText: 'WhatsApp number',
            labelStyle: homeText(14, c.muted),
            hintText: '+91 98765 43210',
            hintStyle: homeText(16, c.muted),
            errorText: _error,
            errorMaxLines: 3,
            prefixIcon: Icon(Icons.phone_rounded, color: c.accent),
            filled: true,
            fillColor: c.card,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14.r)),
          ),
        ),
        SizedBox(height: 12.h),
        Text(
          'By agreeing, you let AstroTalk and its astrologers message you on WhatsApp. You can turn this off at any time in Profile.',
          style: homeText(12.5, c.muted),
        ),
        SizedBox(height: 16.h),
        FilledButton(
          onPressed: _busy ? null : _save,
          style: FilledButton.styleFrom(backgroundColor: HomeColors.gold, foregroundColor: HomeColors.ink, padding: EdgeInsets.symmetric(vertical: 14.h)),
          child: Text(_hasSaved ? 'Save number' : 'Agree and continue', style: homeText(15.5, HomeColors.ink, FontWeight.w700)),
        ),
        TextButton(
          onPressed: _busy ? null : () => _hasSaved ? _save(remove: true) : Navigator.pop(context),
          child: Text(_hasSaved ? 'Turn off messages' : 'Not now', style: homeText(14, c.accent, FontWeight.w600)),
        ),
      ]),
    );
  }
}
