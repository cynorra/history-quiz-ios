import 'package:flutter/material.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import '../ads.dart';
import '../app.dart';
import '../data.dart';
import '../feedback.dart';
import '../strings.dart';
import '../theme.dart';
import 'quiz.dart';

class DailyScreen extends StatefulWidget {
  const DailyScreen(this.services, {super.key});
  final Services services;
  @override
  State<DailyScreen> createState() => _DailyScreenState();
}

class _DailyScreenState extends State<DailyScreen> {
  late final Future<List<String>> _events = Repository.onThisDay();
  late final Future<void> _dates = initializeDateFormatting();

  void _start(String code) {
    Fx.click();
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => QuizScreen(widget.services, code)));
  }

  @override
  Widget build(BuildContext context) {
    final stats = widget.services.stats;
    return ListenableBuilder(
      listenable: stats,
      builder: (context, _) => Column(children: [
        Expanded(
          child: ListView(padding: const EdgeInsets.all(20), children: [
            FutureBuilder(
              future: _dates,
              builder: (context, snap) => Text(
                  snap.connectionState == ConnectionState.done
                      ? DateFormat('EEEE d MMMM', languageCode).format(DateTime.now())
                      : '',
                  style: const TextStyle(color: accent, fontWeight: FontWeight.w600)),
            ),
            const SizedBox(height: 6),
            PageTitle(t('daily_quiz_title'), t('daily_quiz_subtitle')),
            FilledButton(onPressed: () => _start('GLOBAL'), child: Text(t('global_test'))),
            if (stats.country != 'GLOBAL') ...[
              const SizedBox(height: 10),
              OutlinedButton(
                  onPressed: () => _start(stats.country),
                  child: Text(t('country_quiz_button_format',
                      [t('country_label_${stats.country.toLowerCase()}')]))),
            ],
            const SizedBox(height: 20),
            Row(children: [
              _Stat('${stats.streak}', t('daily_streak_title')),
              _Stat('${stats.score}', t('stat_score_label')),
              _Stat('${stats.accuracy}%', t('stat_accuracy_label')),
            ]),
            const SizedBox(height: 20),
            FutureBuilder(
              future: _events,
              builder: (context, snap) {
                final events = snap.data ?? const <String>[];
                if (events.isEmpty) return const SizedBox.shrink();
                return Panel(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(t('on_this_day_title'), style: serif(22)),
                    for (final e in events)
                      Padding(padding: const EdgeInsets.only(top: 12), child: Text(e)),
                    const SizedBox(height: 12),
                    Text(t('on_this_day_source'), style: const TextStyle(color: paperFaint, fontSize: 12)),
                  ]),
                );
              },
            ),
          ]),
        ),
        const BannerSlot(),
      ]),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.value, this.label);
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) => Expanded(
        child: Column(children: [
          Text(value, style: serif(28, color: accent)),
          const SizedBox(height: 4),
          Text(label, textAlign: TextAlign.center, style: const TextStyle(color: paperDim, fontSize: 12)),
        ]),
      );
}
