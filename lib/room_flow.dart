import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'top_screen.dart';
import 'vote_result.dart';

enum _RoomScreen {
  create,
  join,
  lobby,
  queue,
  topics,
  presentation,
  selection,
  preview,
  speech,
  vote,
  result,
  exhausted,
  gameEnd,
}

/// Local demonstration of the room screens while the shared API is pending.
class RoomFlow extends StatefulWidget {
  const RoomFlow({super.key, required this.create, this.now = DateTime.now});

  final bool create;
  final DateTime Function() now;

  @override
  State<RoomFlow> createState() => _RoomFlowState();
}

class _RoomFlowState extends State<RoomFlow> {
  static const _minimumPlayers = 4;
  static const _capacity = 30;
  static const _sampleCode = '123456';
  static const _fullRoomCode = '654321';

  final _roomName = TextEditingController();
  final _joinCode = TextEditingController();
  final _topics = List.generate(3, (_) => TextEditingController());
  late var _screen = widget.create ? _RoomScreen.create : _RoomScreen.join;
  Timer? _clock;
  DateTime? _deadline;
  DateTime? _lockedUntil;
  bool _submitted = false;
  bool _confirmedExit = false;
  int _failedAttempts = 0;
  int _count = 0;
  final _unusedTopics = <String>[];
  final _history = <VoteResult>[];
  int _game = 1;
  String _currentTopic = '';
  String? _notice;
  bool _isPresenter = false;
  bool _redrawUsed = false;
  bool _revoteUsed = false;
  VoteChoice? _vote;
  VoteResult? _result;
  String _code = '';
  String? _error;

  bool get _inRoom => switch (_screen) {
    _RoomScreen.create || _RoomScreen.join => false,
    _ => true,
  };

  int _remaining(DateTime? until) {
    if (until == null) return 0;
    return max(
      0,
      (until.difference(widget.now()).inMilliseconds / 1000).ceil(),
    );
  }

  @override
  void initState() {
    super.initState();
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_deadline != null) {
        setState(() {
          if (_remaining(_deadline) == 0) _advanceTimedScreen();
        });
      } else if (_screen == _RoomScreen.join && _lockedUntil != null) {
        setState(() {
          if (_remaining(_lockedUntil) == 0) {
            _lockedUntil = null;
            _failedAttempts = 0;
          }
        });
      }
    });
  }

  @override
  void dispose() {
    _clock?.cancel();
    _roomName.dispose();
    _joinCode.dispose();
    for (final topic in _topics) {
      topic.dispose();
    }
    super.dispose();
  }

  void _createRoom() {
    setState(() {
      do {
        _code = Random().nextInt(1000000).toString().padLeft(6, '0');
      } while (_code == _sampleCode || _code == _fullRoomCode);
      _count = 1;
      _screen = _RoomScreen.lobby;
    });
  }

  void _joinRoom() {
    if (_remaining(_lockedUntil) > 0) return;
    final code = _joinCode.text;
    setState(() {
      if (code.length != 6) {
        _error = '参加コードは数字6桁で入力してください。';
      } else if (code == _sampleCode || code == _fullRoomCode) {
        _code = code;
        _count = code == _sampleCode ? 3 : _capacity;
        _screen = code == _sampleCode ? _RoomScreen.lobby : _RoomScreen.queue;
        _failedAttempts = 0;
        _error = null;
      } else {
        _failedAttempts++;
        _error = 'この参加コードのルームが見つかりません。';
        if (_failedAttempts >= 5) {
          _lockedUntil = widget.now().add(const Duration(minutes: 1));
          _error = null;
        }
      }
    });
  }

  void _startTopics() {
    _screen = _RoomScreen.topics;
    _deadline = widget.now().add(const Duration(minutes: 2));
    _submitted = false;
    _error = null;
    _notice = null;
    for (final topic in _topics) {
      topic.clear();
    }
  }

  void _finishTopics() {
    final topics = _topics
        .map((topic) => topic.text.trim())
        .where((topic) => topic.isNotEmpty);
    _unusedTopics.addAll(topics);
    if (_unusedTopics.isEmpty) {
      _startTopics();
      _error = 'テーマが0件だったため、入力時間をリセットしました。';
      return;
    }
    _waitForPresenter('テーマを${_unusedTopics.length}件受け付けました。');
  }

  void _setPhase(_RoomScreen screen, String notice, {int? seconds}) {
    _screen = screen;
    _notice = notice;
    _deadline = seconds == null
        ? null
        : widget.now().add(Duration(seconds: seconds));
  }

  void _waitForPresenter(String notice) {
    _setPhase(_RoomScreen.presentation, notice, seconds: 60);
  }

  void _startPresentation({required bool isPresenter}) {
    _isPresenter = isPresenter;
    _redrawUsed = false;
    _revoteUsed = false;
    _currentTopic = _unusedTopics.removeAt(
      Random().nextInt(_unusedTopics.length),
    );
    _setPhase(
      _RoomScreen.preview,
      isPresenter ? 'あなたが発表者です。テーマを確認してください。' : '発表者がテーマを確認しています。',
      seconds: 10,
    );
  }

  void _redrawTopic() {
    if (_remaining(_deadline) == 0 || _redrawUsed || _unusedTopics.isEmpty) {
      return;
    }
    final previous = _currentTopic;
    _currentTopic = _unusedTopics.removeAt(
      Random().nextInt(_unusedTopics.length),
    );
    _unusedTopics.add(previous);
    _redrawUsed = true;
    _notice = 'テーマを再抽選しました。';
  }

  void _beginVote({bool retry = false}) {
    _vote = null;
    _setPhase(
      _RoomScreen.vote,
      retry ? '再投票を開始しました。' : '投票を開始しました。',
      seconds: 30,
    );
  }

  void _finishVote() {
    _result = VoteResult(
      game: _game,
      topic: _currentTopic,
      eligible: _count - 1,
      suspicious: _vote == VoteChoice.suspicious ? 1 : 0,
      notSuspicious: _vote == VoteChoice.notSuspicious ? 1 : 0,
    );
    _setPhase(_RoomScreen.result, '投票を締め切りました。結果を確認できます。');
  }

  void _nextPresentation() {
    _history.add(_result!);
    _result = null;
    if (_unusedTopics.isEmpty) {
      _setPhase(_RoomScreen.exhausted, '今回のテーマをすべて使い切りました。');
    } else {
      _waitForPresenter('次の発表者を募集しています。');
    }
  }

  void _chooseExhaustedAction({required bool end}) {
    if (end) {
      _setPhase(_RoomScreen.gameEnd, 'ゲームが終了しました。', seconds: 30);
    } else {
      _startTopics();
    }
  }

  void _advanceTimedScreen() {
    switch (_screen) {
      case _RoomScreen.topics:
        _finishTopics();
      case _RoomScreen.presentation:
        _setPhase(_RoomScreen.selection, '抽選であなたが選ばれました。', seconds: 10);
      case _RoomScreen.selection:
        _startPresentation(isPresenter: false);
      case _RoomScreen.preview:
        _setPhase(_RoomScreen.speech, '発表が始まりました。');
      case _RoomScreen.vote:
        _finishVote();
      case _RoomScreen.gameEnd:
        _game++;
        _startTopics();
      default:
        break;
    }
  }

  void _chooseVote(VoteChoice choice) {
    if (_remaining(_deadline) == 0 || _isPresenter) return;
    setState(() => _vote = choice);
  }

  Widget _remainingTime() {
    final seconds = _remaining(_deadline);
    final time =
        '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
    return Text('残り $time', style: Theme.of(context).textTheme.headlineMedium);
  }

  Future<void> _showHistory() async {
    final results = [..._history, ?_result];
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('結果履歴'),
        content: SizedBox(
          width: 440,
          child: results.isEmpty
              ? const Text('まだ発表結果がありません。')
              : ListView.builder(
                  shrinkWrap: true,
                  itemCount: results.length,
                  itemBuilder: (context, index) => VoteResultCard(
                    result: results[results.length - 1 - index],
                  ),
                ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('閉じる'),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmExit() async {
    final queued = _screen == _RoomScreen.queue;
    final exit = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(queued ? '待機をキャンセルしますか？' : 'ルームから退出しますか？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('戻る'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(queued ? '待機をキャンセル' : '退出する'),
          ),
        ],
      ),
    );
    if (!mounted || exit != true) return;
    setState(() => _confirmedExit = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.of(context).pop();
    });
  }

  Future<void> _showInvite() async {
    final copy = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('招待情報'),
        content: SelectableText('参加コード\n$_code'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('閉じる'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('コードをコピー'),
          ),
        ],
      ),
    );
    if (!mounted || copy != true) return;
    var message = '参加コードをコピーしました';
    try {
      await Clipboard.setData(ClipboardData(text: _code));
    } on PlatformException {
      message = 'コピーできませんでした。招待情報からコードを選択してください。';
    }
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  List<Widget> _content() {
    switch (_screen) {
      case _RoomScreen.create:
        return [
          TextField(
            controller: _roomName,
            maxLength: 80,
            decoration: const InputDecoration(labelText: 'ルーム名（任意）'),
            onSubmitted: (_) => _createRoom(),
          ),
          FilledButton(onPressed: _createRoom, child: const Text('ルームを作成')),
        ];
      case _RoomScreen.join:
        final locked = _remaining(_lockedUntil);
        return [
          const Text('数字6桁の参加コードを入力してください。'),
          TextField(
            controller: _joinCode,
            enabled: locked == 0,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            maxLength: 6,
            decoration: InputDecoration(labelText: '参加コード', errorText: _error),
            onChanged: (_) {
              if (_error != null) setState(() => _error = null);
            },
            onSubmitted: (_) => _joinRoom(),
          ),
          if (locked > 0) Text('コード入力制限中 · あと $locked 秒'),
          FilledButton(
            onPressed: locked == 0 ? _joinRoom : null,
            child: const Text('参加する'),
          ),
          const Text('デモ参加コード\n123456（空きあり） / 654321（満員）'),
        ];
      case _RoomScreen.queue:
        return [
          const Text('満員 · 30 / 30人'),
          const Text('あなたの待機順位は1番です。空きができると自動で入室します。'),
          OutlinedButton(
            onPressed: _confirmExit,
            child: const Text('待機をキャンセル'),
          ),
          OutlinedButton(
            onPressed: () => setState(() => _screen = _RoomScreen.lobby),
            child: const Text('デモで空席をつくる'),
          ),
        ];
      case _RoomScreen.lobby:
        final name = _roomName.text.trim();
        return [
          if (name.isNotEmpty) Text(name),
          Text(widget.create ? '管理者' : '参加者'),
          Text('参加人数  $_count / $_capacity人'),
          Text('参加コード  $_code'),
          OutlinedButton(onPressed: _showInvite, child: const Text('招待情報を表示')),
          if (widget.create)
            FilledButton(
              onPressed: _count < _minimumPlayers
                  ? null
                  : () => setState(_startTopics),
              child: const Text('ゲーム開始'),
            )
          else
            const Text('管理者がゲームを開始するまでお待ちください。'),
          if (_count < _minimumPlayers) const Text('4人以上でゲームを開始できます。'),
          OutlinedButton(
            onPressed: _count < _capacity
                ? () => setState(() => _count++)
                : null,
            child: const Text('デモ参加者を追加'),
          ),
          if (!widget.create)
            OutlinedButton(
              onPressed: _count < _minimumPlayers
                  ? null
                  : () => setState(_startTopics),
              child: const Text('デモで管理者が開始'),
            ),
        ];
      case _RoomScreen.topics:
        return [
          _remainingTime(),
          const Text('テーマを最大3件入力できます。空欄のままでも完了できます。'),
          if (_error case final message?) Text(message),
          for (var index = 0; index < _topics.length; index++)
            TextField(
              controller: _topics[index],
              enabled: !_submitted,
              maxLength: 300,
              decoration: InputDecoration(labelText: 'テーマ ${index + 1}'),
            ),
          FilledButton(
            onPressed: _submitted
                ? null
                : () => setState(() {
                    FocusScope.of(context).unfocus();
                    _submitted = true;
                    _error = null;
                  }),
            child: const Text('入力を完了'),
          ),
          if (_submitted) const Text('入力を受け付けました。締切までお待ちください。'),
        ];
      case _RoomScreen.presentation:
        return [
          _remainingTime(),
          Text('未使用テーマ ${_unusedTopics.length}件'),
          FilledButton(
            onPressed: () =>
                setState(() => _startPresentation(isPresenter: true)),
            child: const Text('発表にエントリー'),
          ),
          OutlinedButton(
            onPressed: () =>
                setState(() => _startPresentation(isPresenter: false)),
            child: const Text('デモ参加者が発表する'),
          ),
        ];
      case _RoomScreen.selection:
        return [
          _remainingTime(),
          FilledButton(
            onPressed: () =>
                setState(() => _startPresentation(isPresenter: true)),
            child: const Text('承諾'),
          ),
          OutlinedButton(
            onPressed: () =>
                setState(() => _startPresentation(isPresenter: false)),
            child: const Text('辞退'),
          ),
        ];
      case _RoomScreen.preview:
        return [
          _remainingTime(),
          if (_isPresenter) ...[
            Text(_currentTopic, style: Theme.of(context).textTheme.titleLarge),
            OutlinedButton(
              onPressed: !_redrawUsed && _unusedTopics.isNotEmpty
                  ? () => setState(_redrawTopic)
                  : null,
              child: const Text('テーマを再抽選（1回）'),
            ),
          ],
        ];
      case _RoomScreen.speech:
        return [
          Text(_currentTopic, style: Theme.of(context).textTheme.titleLarge),
          const Text('発表中 · 時間制限なし'),
          FilledButton(
            onPressed: () => setState(_beginVote),
            child: Text(_isPresenter ? '発表を終了' : 'デモ参加者が発表を終了'),
          ),
        ];
      case _RoomScreen.vote:
        return [
          _remainingTime(),
          Text(_currentTopic, style: Theme.of(context).textTheme.titleLarge),
          Text('投票済 ${_vote == null ? 0 : 1} / ${_count - 1}人'),
          if (_isPresenter)
            const Text('発表者は投票できません。締切までお待ちください。')
          else ...[
            const Text('締切まで投票先を変更できます。'),
            for (final choice in VoteChoice.values)
              Semantics(
                selected: _vote == choice,
                child: OutlinedButton.icon(
                  icon: Icon(
                    _vote == choice
                        ? Icons.check_circle
                        : Icons.circle_outlined,
                  ),
                  onPressed: () => _chooseVote(choice),
                  label: Text(choice.label),
                ),
              ),
            if (_vote case final vote?)
              Semantics(liveRegion: true, child: Text('投票済み · ${vote.label}')),
          ],
        ];
      case _RoomScreen.result:
        return [
          VoteResultCard(result: _result!),
          if (_result!.votes == 0 && !_revoteUsed)
            OutlinedButton(
              onPressed: () => setState(() {
                _revoteUsed = true;
                _beginVote(retry: true);
              }),
              child: Text(_isPresenter ? '再投票（1回）' : 'デモ参加者が再投票を開始'),
            ),
          FilledButton(
            onPressed: () => setState(_nextPresentation),
            child: Text(_isPresenter ? '次の発表へ' : 'デモ参加者が次の発表へ進む'),
          ),
        ];
      case _RoomScreen.exhausted:
        return [
          FilledButton(
            onPressed: () => setState(() => _chooseExhaustedAction(end: false)),
            child: Text(widget.create ? 'テーマを追加' : 'デモ管理者がテーマを追加'),
          ),
          OutlinedButton(
            onPressed: () => setState(() => _chooseExhaustedAction(end: true)),
            child: Text(widget.create ? 'ゲームを終了' : 'デモ管理者がゲームを終了'),
          ),
        ];
      case _RoomScreen.gameEnd:
        return [
          _remainingTime(),
          const Text('カウントダウン後、新しいゲームのテーマ入力が始まります。'),
          for (final result in _history.where((result) => result.game == _game))
            VoteResultCard(result: result),
        ];
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = switch (_screen) {
      _RoomScreen.create => 'ルーム作成',
      _RoomScreen.join => 'ルーム参加',
      _RoomScreen.lobby => 'ルーム待機',
      _RoomScreen.queue => '満員待機',
      _RoomScreen.topics => 'テーマ入力',
      _RoomScreen.presentation => '発表待機',
      _RoomScreen.selection => '発表者の抽選',
      _RoomScreen.preview => 'テーマ確認',
      _RoomScreen.speech => '発表',
      _RoomScreen.vote => '匿名投票',
      _RoomScreen.result => '投票結果',
      _RoomScreen.exhausted => 'テーマ終了',
      _RoomScreen.gameEnd => 'ゲーム終了',
    };
    return PopScope(
      canPop: !_inRoom || _confirmedExit,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _inRoom) _confirmExit();
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('white'),
          actions: [
            if (_screen.index >= _RoomScreen.topics.index)
              TextButton(onPressed: _showHistory, child: const Text('履歴')),
            if (_inRoom && _screen != _RoomScreen.queue)
              TextButton(onPressed: _confirmExit, child: const Text('退出')),
          ],
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 16,
                  children: [
                    const Text(
                      'ローカルデモ',
                      style: TextStyle(color: TopScreen.accent),
                    ),
                    Text(
                      title,
                      style: Theme.of(context).textTheme.headlineLarge,
                    ),
                    if (_notice case final notice?)
                      Semantics(
                        liveRegion: true,
                        child: Card(
                          child: ListTile(
                            leading: const Icon(Icons.notifications_outlined),
                            title: Text(notice),
                          ),
                        ),
                      ),
                    ..._content(),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
