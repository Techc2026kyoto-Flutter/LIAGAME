import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:white_top/main.dart';
import 'package:white_top/room_flow.dart';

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
    await tester.pumpAndSettle();
    expect(find.text('ルーム作成'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('遊び方を見る'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    await tester.tap(find.text('閉じる'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Host starts with four players and completes a presentation and vote',
    (tester) async {
      var now = DateTime(2026);
      await tester.pumpWidget(
        MaterialApp(home: RoomFlow(create: true, now: () => now)),
      );
      await tester.tap(find.text('ルームを作成'));
      await tester.pumpAndSettle();

      final start = find.widgetWithText(FilledButton, 'ゲーム開始');
      expect(tester.widget<FilledButton>(start).onPressed, isNull);
      for (var index = 0; index < 3; index++) {
        await tester.tap(find.text('デモ参加者を追加'));
        await tester.pump();
      }
      await tester.tap(start);
      await tester.pumpAndSettle();
      expect(find.text('残り 2:00'), findsOneWidget);

      now = now.add(const Duration(minutes: 2));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('テーマが0件だったため、入力時間をリセットしました。'), findsOneWidget);

      await tester.enterText(find.byType(TextField).first, '旅行');
      await tester.ensureVisible(find.text('入力を完了'));
      await tester.tap(find.text('入力を完了'));
      await tester.pumpAndSettle();
      expect(find.text('テーマ入力'), findsOneWidget);

      now = now.add(const Duration(minutes: 2));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('発表待機'), findsOneWidget);
      expect(find.text('テーマを1件受け付けました。'), findsOneWidget);

      await tester.tap(find.text('デモ参加者が発表する'));
      await tester.pumpAndSettle();
      expect(find.text('テーマ確認'), findsOneWidget);
      expect(find.text('残り 0:10'), findsOneWidget);
      now = now.add(const Duration(seconds: 10));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('発表中 · 時間制限なし'), findsOneWidget);
      await tester.tap(find.text('デモ参加者が発表を終了'));
      await tester.pumpAndSettle();

      expect(find.text('残り 0:30'), findsOneWidget);
      now = now.add(const Duration(seconds: 30));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('棄権 3人'), findsOneWidget);
      final retry = find.text('デモ参加者が再投票を開始');
      await tester.ensureVisible(retry);
      await tester.tap(retry);
      await tester.pumpAndSettle();
      expect(find.text('再投票を開始しました。'), findsOneWidget);
      await tester.tap(find.text('怪しい'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('怪しくない'));
      await tester.pumpAndSettle();
      expect(find.text('投票済 1 / 3人'), findsOneWidget);

      now = now.add(const Duration(seconds: 30));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('投票結果'), findsOneWidget);
      expect(find.text('怪しい  0票  0%'), findsOneWidget);
      expect(find.text('怪しくない  1票  100%'), findsOneWidget);
      expect(find.text('棄権 2人'), findsOneWidget);

      final next = find.text('デモ参加者が次の発表へ進む');
      await tester.ensureVisible(next);
      await tester.tap(next);
      await tester.pumpAndSettle();
      expect(find.text('テーマ終了'), findsOneWidget);
      await tester.tap(find.text('履歴'));
      await tester.pumpAndSettle();
      expect(find.text('結果履歴'), findsOneWidget);
      expect(find.text('旅行'), findsOneWidget);
      expect(find.text('怪しくない  1票  100%'), findsOneWidget);
    },
  );

  testWidgets('Joining a full room waits until a seat opens', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: RoomFlow(create: false)));
    await tester.enterText(find.byType(TextField), '654321');
    await tester.tap(find.text('参加する'));
    await tester.pumpAndSettle();
    expect(find.text('満員待機'), findsOneWidget);

    await tester.tap(find.text('デモで空席をつくる'));
    await tester.pumpAndSettle();
    expect(find.text('ルーム待機'), findsOneWidget);
    expect(find.text('参加人数  30 / 30人'), findsOneWidget);
    expect(find.text('ゲーム開始'), findsNothing);
  });
}
