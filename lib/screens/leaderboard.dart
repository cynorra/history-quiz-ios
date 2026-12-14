import 'package:flutter/material.dart';
import '../app.dart';
import '../feedback.dart';
import '../models.dart';
import '../strings.dart';
import '../theme.dart';

class LeaderboardScreen extends StatefulWidget {
  const LeaderboardScreen(this.services, {super.key});
  final Services services;
  @override
  State<LeaderboardScreen> createState() => _LeaderboardScreenState();
}

class _LeaderboardScreenState extends State<LeaderboardScreen> {
  bool _country = false;
  late Future<List<Rank>> _ranks = _load();

  Future<List<Rank>> _load() => widget.services.repository
      .leaderboard(country: _country ? widget.services.stats.country : null);

  @override
  Widget build(BuildContext context) {
    final me = widget.services.account.user?.uid;
    return FutureBuilder(
      future: _ranks,
      builder: (context, snap) => ListView(padding: const EdgeInsets.all(20), children: [
        PageTitle(t('leaderboard_title'), t('leaderboard_subtitle')),
        SegmentedButton<bool>(
          segments: [
            ButtonSegment(value: false, label: Text(t('leaderboard_tab_global'))),
            ButtonSegment(value: true, label: Text(t('leaderboard_tab_country'))),
          ],
          selected: {_country},
          onSelectionChanged: (v) {
            Fx.click();
            setState(() {
              _country = v.first;
              _ranks = _load();
            });
          },
        ),
        const SizedBox(height: 14),
        if (me == null)
          Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(t('sign_in_hint'), style: const TextStyle(color: paperDim))),
        if (snap.connectionState != ConnectionState.done)
          const Center(child: CircularProgressIndicator())
        else if (snap.hasError)
          Text(t('leaderboard_load_error'))
        else if (snap.data!.isEmpty)
          Text(t('leaderboard_empty'))
        else
          for (final (i, r) in snap.data!.indexed)
            Panel(
              padding: const EdgeInsets.all(14),
              child: Row(children: [
                SizedBox(
                    width: 38,
                    child: Text('${i + 1}', style: serif(20, color: i < 3 ? accent : paperDim))),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(r.name,
                        style: TextStyle(
                            fontWeight: FontWeight.w600, color: r.uid == me ? accent : paper)),
                    Text(t('leaderboard_stats_mini', [r.correct, r.wrong]),
                        style: const TextStyle(color: paperFaint, fontSize: 12)),
                  ]),
                ),
                Text(t('points_suffix', [r.score]), style: const TextStyle(fontWeight: FontWeight.w600)),
              ]),
            ),
      ]),
    );
  }
}
