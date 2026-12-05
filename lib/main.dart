import 'package:flutter/material.dart';
import 'room_flow.dart';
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
          onCreateRoom: () => _openRoomFlow(context, create: true),
          onJoinRoom: () => _openRoomFlow(context, create: false),
        ),
      ),
    );
  }

  void _openRoomFlow(BuildContext context, {required bool create}) {
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => RoomFlow(create: create)));
  }
}
