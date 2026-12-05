import 'package:flutter/material.dart';

enum VoteChoice {
  suspicious('怪しい'),
  notSuspicious('怪しくない');

  const VoteChoice(this.label);
  final String label;
}

class VoteResult {
  const VoteResult({
    required this.game,
    required this.topic,
    required this.eligible,
    required this.suspicious,
    required this.notSuspicious,
  });

  final int game;
  final String topic;
  final int eligible;
  final int suspicious;
  final int notSuspicious;

  int get votes => suspicious + notSuspicious;
}

class VoteResultCard extends StatelessWidget {
  const VoteResultCard({super.key, required this.result});

  final VoteResult result;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: [
            Text('ゲーム ${result.game}'),
            Text(result.topic, style: Theme.of(context).textTheme.titleLarge),
            for (final choice in VoteChoice.values) _choiceRow(choice),
            Text('棄権 ${result.eligible - result.votes}人'),
          ],
        ),
      ),
    );
  }

  Widget _choiceRow(VoteChoice choice) {
    final count = switch (choice) {
      VoteChoice.suspicious => result.suspicious,
      VoteChoice.notSuspicious => result.notSuspicious,
    };
    final share = result.votes == 0 ? 0.0 : count / result.votes;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 6,
      children: [
        Text('${choice.label}  $count票  ${(share * 100).round()}%'),
        ExcludeSemantics(child: LinearProgressIndicator(value: share)),
      ],
    );
  }
}
