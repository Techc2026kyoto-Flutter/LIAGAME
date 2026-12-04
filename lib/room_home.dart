import 'dart:async';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'top_screen.dart';

const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
const publishableKey = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');

class RoomHome extends StatefulWidget {
  const RoomHome({super.key});
  @override
  State<RoomHome> createState() => _RoomHomeState();
}

class _RoomHomeState extends State<RoomHome> {
  final code = TextEditingController();
  Map<String, dynamic>? room;
  bool joining = false;
  bool busy = false;
  String? error;
  Timer? timer;
  Timer? countdown;
  int blockedSeconds = 0;

  void showLimit(DateTime deadline) {
    countdown?.cancel();
    void tick() {
      final remaining =
          (deadline.difference(DateTime.now()).inMilliseconds / 1000).ceil();
      setState(() => blockedSeconds = remaining.clamp(0, 60));
      if (blockedSeconds == 0) countdown?.cancel();
    }

    countdown = Timer.periodic(const Duration(seconds: 1), (_) => tick());
    tick();
  }

  String? roomId;
  bool fromInvite = false;
  String? invitedRoomId;

  bool get configured => supabaseUrl.isNotEmpty && publishableKey.isNotEmpty;

  @override
  void initState() {
    super.initState();
    if (configured) restore();
  }

  Future<void> restore() async {
    busy = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      roomId = prefs.getString('room.id');

      final invite = Uri.base.queryParameters['code'];
      if (roomId == null && invite != null) {
        joining = true;
        code.text = invite;
        fromInvite = true;
        invitedRoomId = Uri.base.queryParameters['room'];
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
    if (mounted && roomId != null) await request('state');
  }

  Future<void> request(String action) async {
    if (busy) return;
    if (!configured) {
      setState(() => error = 'Supabaseの接続設定が必要です');
      return;
    }
    setState(() => busy = true);
    try {
      final client = Supabase.instance.client;
      if (client.auth.currentSession == null) {
        await client.auth.signInAnonymously();
      }
      Future<Map<String, dynamic>> call(String op, String? value) async =>
          Map<String, dynamic>.from(
            await client.rpc(
                  'room_action',
                  params: {
                    'action': op == 'join' && fromInvite ? 'join_invite' : op,
                    'room_id_arg': op == 'join' && fromInvite
                        ? invitedRoomId
                        : roomId,
                    'code_arg': value,
                  },
                )
                as Map,
          );
      final result = await call(action, code.text);
      final prefs = await SharedPreferences.getInstance();
      if (result['error'] == 'ROOM_CLOSED' ||
          result['error'] == 'NOT_MEMBER' ||
          result['left'] == true) {
        timer?.cancel();
        timer = null;
        room = null;
        roomId = null;
        joining = false;
        await prefs.remove('room.id');
      }
      if (mounted && result['error'] == 'RATE_LIMIT') {
        showLimit(DateTime.parse(result['until'] as String));
      }
      error = switch (result['error']) {
        'ROOM_CLOSED' => 'ルームは終了しました',
        'NOT_MEMBER' => '参加が終了しました。参加コードから再参加できます',
        'INVALID_CODE' => '参加コードを確認してください',
        'RATE_LIMIT' => null,
        null => null,
        _ => '参加状態を確認できませんでした',
      };
      if (result['room_id'] != null) {
        if (result['room_id'] != roomId) {
          await prefs.setString('room.id', result['room_id'] as String);
        }
        room = result;
        roomId = result['room_id'] as String;
      }
    } catch (_) {
      error = '更新できませんでした。接続とルームの状態を確認してください';
    } finally {
      if (mounted) {
        if (roomId != null) {
          timer ??= Timer.periodic(
            const Duration(seconds: 2),
            (_) => request('state'),
          );
        }
        setState(() => busy = false);
      }
    }
  }

  Future<void> confirm(String action, String title) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('キャンセル'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('確認'),
          ),
        ],
      ),
    );
    if (yes == true && mounted) await request(action);
  }

  @override
  void dispose() {
    timer?.cancel();
    countdown?.cancel();
    code.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final data = room;
    final invite = data == null
        ? ''
        : Uri.base
              .replace(
                queryParameters: {
                  'code': data['code'] as String,
                  'room': data['room_id'] as String,
                },
                fragment: '',
              )
              .toString();
    if (data == null && !joining) {
      return Stack(
        children: [
          TopScreen(
            onCreateRoom: () => request('create'),
            onJoinRoom: () => setState(() {
              fromInvite = false;
              joining = true;
              error = null;
            }),
          ),
          if (error != null)
            Align(
              alignment: Alignment.bottomCenter,
              child: Material(child: Text(error!)),
            ),
        ],
      );
    }
    return Scaffold(
      appBar: AppBar(title: Text(data == null ? 'ルームに参加' : 'ルーム')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.all(24),
            children: [
              if (data == null) ...[
                TextField(
                  enabled: blockedSeconds == 0,
                  controller: code,
                  onChanged: (_) => fromInvite = false,
                  keyboardType: TextInputType.number,
                  maxLength: 6,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: const InputDecoration(labelText: '6桁の参加コード'),
                ),
                FilledButton(
                  onPressed: busy || blockedSeconds > 0
                      ? null
                      : () => request('join'),
                  child: Text(
                    blockedSeconds > 0 ? '再入力まで残り$blockedSeconds秒' : '参加する',
                  ),
                ),
                TextButton(
                  onPressed: () => setState(() {
                    joining = false;
                    error = null;
                  }),
                  child: const Text('戻る'),
                ),
              ] else ...[
                SelectableText('参加コード ${data['code']}'),
                SelectableText(invite),
                Center(
                  child: QrImageView(
                    data: invite,
                    size: 160,
                    backgroundColor: Colors.white,
                  ),
                ),
                Text('参加人数 ${data['count']} / 30人'),
                if (data['position'] != null)
                  Text('満員のため待機中　${data['position']}番目')
                else
                  Text(
                    data['paused_at'] != null
                        ? '人数不足で一時停止中'
                        : data['game_id'] != null
                        ? 'ゲーム進行中'
                        : '開始を待っています',
                  ),
                if (data['admin'] == true) ...[
                  const Text('あなたは管理者です'),
                  if (data['game_id'] == null)
                    FilledButton(
                      onPressed: busy || (data['count'] as int) < 4
                          ? null
                          : () => request('start'),
                      child: const Text('ゲーム開始'),
                    )
                  else
                    FilledButton(
                      onPressed: busy
                          ? null
                          : () => confirm('end', 'ゲームを終了しますか？'),
                      child: const Text('ゲーム終了'),
                    ),
                ],
                TextButton(
                  onPressed: busy
                      ? null
                      : () => confirm('leave', 'ルームから退出しますか？'),
                  child: const Text('退出'),
                ),
              ],
              if (error != null) Text(error!),
            ],
          ),
        ),
      ),
    );
  }
}
