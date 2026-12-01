import 'package:flutter/material.dart';

/// Top screen. The parent controls navigation and room creation.
class TopScreen extends StatelessWidget {
  const TopScreen({
    super.key,
    required this.onCreateRoom,
    required this.onJoinRoom,
  });

  final VoidCallback onCreateRoom;
  final VoidCallback onJoinRoom;

  static const background = Color(0xFF10161E);
  static const foreground = Color(0xFFF2F5F4);
  static const accent = Color(0xFFBCF58C);
  static const secondary = Color(0xFFA6B2BD);

  void showRules(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('whiteの遊び方'),
        content: const SingleChildScrollView(
          child: Text(
            'みんなでテーマを出し、抽選したテーマについて1人が話します。\n\n'
            '話の内容は、本当でも嘘でも自由。聞いた人は30秒以内に「怪しい」「怪しくない」を選びます。\n\n'
            '結果は票数と割合で表示します。誰がどちらに投票したかは表示しません。\n\n'
            '答え合わせはせず、結果をきっかけに会話を楽しんでください。',
            style: TextStyle(height: 1.7),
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: background,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final compact = constraints.maxWidth < 700;
            return SingleChildScrollView(
              padding: EdgeInsets.symmetric(
                horizontal: compact ? 24 : 64,
                vertical: 24,
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1060),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(
                            Icons.blur_on_rounded,
                            color: accent,
                            size: 30,
                          ),
                          const SizedBox(width: 8),
                          const Text(
                            'white',
                            style: TextStyle(
                              color: foreground,
                              fontSize: 28,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -1,
                            ),
                          ),
                          const Spacer(),
                        ],
                      ),
                      SizedBox(height: compact ? 52 : 70),
                      Text(
                        'その話、\n信じる？',
                        style: TextStyle(
                          color: foreground,
                          fontSize: compact ? 62 : 88,
                          height: 1.16,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -2,
                        ),
                      ),
                      const SizedBox(height: 24),
                      const Text(
                        '本当でも、嘘でも。\nみんなの直感を、匿名の一票に。',
                        style: TextStyle(
                          color: secondary,
                          fontSize: 20,
                          height: 1.7,
                        ),
                      ),
                      const SizedBox(height: 38),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 480),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            FilledButton.icon(
                              onPressed: onCreateRoom,
                              icon: const Icon(Icons.add_rounded),
                              label: const Text('ルームをつくる'),
                              style: FilledButton.styleFrom(
                                backgroundColor: accent,
                                foregroundColor: background,
                                minimumSize: const Size.fromHeight(62),
                                textStyle: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            const SizedBox(height: 14),
                            OutlinedButton.icon(
                              onPressed: onJoinRoom,
                              icon: const Icon(Icons.login_rounded),
                              label: const Text('ルームに参加'),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: foreground,
                                minimumSize: const Size.fromHeight(62),
                                side: const BorderSide(
                                  color: Color(0xFF52616C),
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                textStyle: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),
                            TextButton.icon(
                              onPressed: () => showRules(context),
                              icon: const Icon(
                                Icons.help_outline_rounded,
                                size: 18,
                              ),
                              label: const Text('遊び方を見る'),
                              style: TextButton.styleFrom(
                                foregroundColor: secondary,
                                minimumSize: const Size.fromHeight(48),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 38),
                      const Divider(color: Color(0xFF303C46)),
                      const SizedBox(height: 18),
                      const Text(
                        '発表者も投票者も、画面上では匿名。',
                        style: TextStyle(
                          color: secondary,
                          fontSize: 14,
                          height: 1.7,
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
