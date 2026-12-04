# white 匿名心理戦ゲーム

Flutter Web と Supabase でルームを作成・管理します。

## ローカルで起動

Docker、Supabase CLI、Flutter SDK を用意し、プロジェクト直下で実行します。

```powershell
supabase start
supabase migration up --local
supabase status
flutter pub get
flutter run -d chrome --dart-define=SUPABASE_URL=http://127.0.0.1:54321 --dart-define=SUPABASE_PUBLISHABLE_KEY=<表示された公開キー>
```

共有環境では対象プロジェクトで匿名サインインを有効にし、CLI でリンクしてマイグレーションを適用します。Flutter のビルドには同じプロジェクトの URL と publishable key（または anon key）を渡します。管理用キーは不要です。

## ゲーム進行担当との接続

匿名セッションは Supabase Flutter がブラウザに保存します。ログイン済みクライアントから RPC `room_action` を呼びます。

| action | 引数 | 動作 |
|---|---|---|
| create | なし | 6桁コードを発行し作成者が管理者になる |
| join | code_arg | 入室または先着待機。同じ匿名ユーザーの再送は同じ席を返す |
| join_invite | code_arg、room_id_arg | URL・QRから指定のルームに参加。旧URLはコードの再利用履歴があれば終了扱い |
| state | room_id_arg | 自分の接続を更新し、最新状態を取得 |
| start / end | room_id_arg | 管理者がゲームを開始・終了。開始には4人以上が必要 |
| leave | room_id_arg | 正式退出、または待機取消 |

状態は room_id、code、count、admin（自分の権限）、position（待機時のみ順位）、game_id、paused_at を返します。共有画面は2秒ごとの RPC で同期します。管理者は退出時に在室者のうち最古の参加者に移ります。

room_internal スキーマ内の members.participant_id は参加単位のID、user_id は匿名セッション単位のIDです。後続の投票処理では正式退出・再参加をまたぐ重複判定に user_id を使えます。参加者集合・権限を参照する処理はサーバー側で同じルーム行をロックし、refresh を呼んでから判断してください。

30秒間ハートビートが途切れると席を解放します。待機者は最終通信から6秒を超えると繰り上げをスキップし、30秒で列から外れます。人数不足による停止と全員退出の猶予は各5分です。サーバーは各操作時と10秒周期の pg_cron で期限を処理します。ゲーム開始時に発行する game_id がテーマ・発表担当との接続点です。
