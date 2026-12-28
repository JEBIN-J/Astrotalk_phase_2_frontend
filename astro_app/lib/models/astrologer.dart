import 'dart:convert';
import 'dart:typed_data';

/// An astrologer added in the admin panel.
class Astrologer {
  final int id;
  final String name;
  final List<String> specialties;
  final List<String> languages;
  final int experience;
  final int price;
  final String about;

  /// Decoded once, so scrolling doesn't decode it again.
  final Uint8List? photo;

  Astrologer.fromJson(Map<String, dynamic> json)
      : id = json['id'] as int,
        name = json['name'] as String,
        specialties = List<String>.from(json['specialties'] as List),
        languages = List<String>.from(json['languages'] as List),
        experience = json['experience'] as int,
        price = json['price'] as int,
        about = json['about'] as String? ?? '',
        photo = _decode(json['photo'] as String? ?? '');

  String get experienceText => experience == 1 ? '1 year' : '$experience years';

  static Uint8List? _decode(String dataUrl) {
    final comma = dataUrl.indexOf(',');
    if (comma < 0) return null;
    try {
      return base64Decode(dataUrl.substring(comma + 1));
    } on FormatException {
      return null;
    }
  }
}
