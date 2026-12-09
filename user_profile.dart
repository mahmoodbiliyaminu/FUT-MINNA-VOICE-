import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

class UserProfile {
  static const String _storageKey = 'fut_minna_voice_profile';

  static const List<String> departments = [
    'TEE',
    'CPE',
    'EEE',
    'MEE',
    'CVE',
    'CHM',
  ];

  static const List<String> hostels = [
    'Gidan Kwano Male Hostel',
    'Gidan Kwano Female Hostel',
    'Bosso Campus',
  ];

  final String fullName;
  final String matricNo;
  final String department;
  final String hostelCampus;

  const UserProfile({
    required this.fullName,
    required this.matricNo,
    required this.department,
    required this.hostelCampus,
  });

  /// Required wire format: "Name|Dept|UserId"
  String get deviceName => '$fullName|$department|$matricNo';

  Map<String, dynamic> toJson() => {
        'fullName': fullName,
        'matricNo': matricNo,
        'department': department,
        'hostelCampus': hostelCampus,
      };

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    return UserProfile(
      fullName: json['fullName']?.toString() ?? '',
      matricNo: json['matricNo']?.toString() ?? '',
      department: json['department']?.toString() ?? departments.first,
      hostelCampus: json['hostelCampus']?.toString() ?? hostels.first,
    );
  }

  static Future<void> save(UserProfile profile) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_storageKey, jsonEncode(profile.toJson()));
  }

  static Future<UserProfile?> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_storageKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final profile = UserProfile.fromJson(decoded);
      if (profile.fullName.isEmpty || profile.matricNo.isEmpty) return null;
      return profile;
    } catch (_) {
      return null;
    }
  }
}
