import 'package:flutter/material.dart';
import 'models/user_profile.dart';
import 'screens/home_screen.dart';
import 'screens/setup_screen.dart';
import 'services/audio_service.dart';
import 'services/permission_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Request Bluetooth, Wi-Fi, Location, Microphone & Storage permissions on startup
  await PermissionService.instance.requestAllStartupPermissions();
  await AudioService.instance.init();

  final savedProfile = await UserProfile.load();
  runApp(FutMinnaVoiceApp(initialProfile: savedProfile));
}

class FutMinnaVoiceApp extends StatelessWidget {
  final UserProfile? initialProfile;

  const FutMinnaVoiceApp({super.key, this.initialProfile});

  static const Color futMinnaGreen = Color(0xFF006400);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'FUT Minna Voice',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: futMinnaGreen,
          primary: futMinnaGreen,
        ),
        useMaterial3: true,
      ),
      home: initialProfile != null
          ? HomeScreen(profile: initialProfile!)
          : const SetupScreen(),
    );
  }
}
