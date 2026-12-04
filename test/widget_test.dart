import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:white_top/main.dart';

void main() {
  testWidgets('Top screen opens directly at mobile width', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const WhiteTopApp());
    expect(find.text('ルームをつくる'), findsOneWidget);
    expect(find.text('ルームに参加'), findsOneWidget);
    await tester.tap(find.text('ルームをつくる'));
    await tester.pump();
    expect(find.text('Supabaseの接続設定が必要です'), findsOneWidget);
    await tester.tap(find.text('遊び方を見る'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    await tester.tap(find.text('閉じる'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
