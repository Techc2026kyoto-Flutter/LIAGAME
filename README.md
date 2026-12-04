# white トップ画面

Flutter Webでトップ画面だけを作った独立プロジェクトです。

## 起動

このフォルダで実行します。

```powershell
flutter pub get
flutter run -d chrome
```

- `lib/main.dart` がアプリの入口です。
- `lib/top_screen.dart` がトップ画面です。
- ルーム作成・参加ボタンは、接続予定のメッセージを表示します。
- 次の画面ができたら `onCreateRoom` と `onJoinRoom` に画面遷移を指定します。
- 「遊び方を見る」は説明ダイアログを開きます。
