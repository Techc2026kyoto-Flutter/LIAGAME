import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'room_home.dart';
import 'top_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (supabaseUrl.isNotEmpty && publishableKey.isNotEmpty) {
    await Supabase.initialize(url: supabaseUrl, publishableKey: publishableKey);
  }
  runApp(const WhiteTopApp());
}

class WhiteTopApp extends StatelessWidget {
  const WhiteTopApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'white',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        colorScheme: const ColorScheme.dark(
          primary: TopScreen.accent,
          surface: Color(0xFF1A232E),
        ),
        scaffoldBackgroundColor: TopScreen.background,
      ),
      home: const RoomHome(),
    );
  }
}
