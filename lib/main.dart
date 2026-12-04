import 'package:flutter/material.dart';
import 'top_screen.dart';

void main() => runApp(const WhiteTopApp());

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
      home: Builder(
        builder: (context) => TopScreen(
          // Replace these callbacks with navigation when the next screens exist.
          onCreateRoom: () => ScaffoldMessenger.of(
            context,
          ).showSnackBar(const SnackBar(content: Text('ルーム作成画面への接続予定です'))),
          onJoinRoom: () => ScaffoldMessenger.of(
            context,
          ).showSnackBar(const SnackBar(content: Text('ルーム参加画面への接続予定です'))),
        ),
      ),
    );
  }
}
