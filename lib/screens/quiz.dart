import 'dart:async';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:share_plus/share_plus.dart';
import '../ads.dart';
import '../app.dart';
import '../feedback.dart';
import '../links.dart';
import '../models.dart';
import '../strings.dart';
import '../theme.dart';

const secondsPerQuestion = 20;

/// Points for a correct answer that is the [combo]th in a row.
int pointsFor(int combo) => combo >= 5 ? 200 : (combo >= 3 ? 150 : 100);

class QuizScreen extends StatefulWidget {
  const QuizScreen(this.services, this.code, {super.key});
  final Services services;
  final String code;
  @override
  State<QuizScreen> createState() => _QuizScreenState();
}

class _QuizScreenState extends State<QuizScreen> {
  Quiz? _quiz;
  String? _error;
  int _index = 0, _right = 0, _missed = 0, _score = 0, _combo = 0;
  int _left = secondsPerQuestion;
  int? _picked; // -1 when the time ran out
  Set<int> _removed = {};
  bool _hintUsed = false, _finished = false;
  Timer? _timer, _next;

  Question get _question => _quiz!.questions[_index];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final quiz = await widget.services.repository.dailyQuiz(widget.code);
      if (!mounted) return;
      if (quiz.questions.isEmpty) {
        setState(() => _error = 'quiz_no_questions_today');
      } else {
        setState(() => _quiz = quiz);
        _startTimer();
      }
    } catch (e) {
      debugPrint('Quiz not loaded: $e');
      if (mounted) setState(() => _error = 'quiz_load_error');
    }
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      setState(() => _left--);
      if (_left <= 0) _answer(-1);
    });
  }

  void _answer(int choice) {
    if (_picked != null || _finished) return;
    _timer?.cancel();
    final right = choice == _question.correct;
    setState(() {
      _picked = choice;
      if (right) {
        _right++;
        _combo++;
        _score += pointsFor(_combo);
      } else {
        _missed++;
        _combo = 0;
      }
    });
    right ? Fx.correct() : Fx.wrong();
    _next = Timer(const Duration(milliseconds: 1200), _advance);
  }

  void _advance() {
    if (_index + 1 >= _quiz!.questions.length) {
      _finish();
      return;
    }
    setState(() {
      _index++;
      _picked = null;
      _removed = {};
      _hintUsed = false;
      _left = secondsPerQuestion;
    });
    _startTimer();
  }

  Future<void> _hint() async {
    Fx.click();
    _timer?.cancel();
    final index = _index;
    setState(() => _hintUsed = true);
    var earned = false;
    final shown = await Ads.showRewarded(() {
      earned = true;
      if (!mounted || _index != index) return;
      final wrong = [
        for (var i = 0; i < _question.options.length; i++)
          if (i != _question.correct) i
      ]..shuffle();
      setState(() => _removed = wrong.take(2).toSet());
    });
    if (mounted && _index == index && !earned) {
      setState(() => _hintUsed = false);
      if (!shown) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t('ad_not_ready'))));
      }
    }
    if (mounted && _index == index && _picked == null && !_finished) _startTimer();
  }

  Future<void> _finish() async {
    if (_finished) return;
    _finished = true;
    _timer?.cancel();
    _next?.cancel();
    final navigator = Navigator.of(context);
    if (_right + _missed == 0) {
      navigator.pop();
      return;
    }
    final stats = widget.services.stats;
    final levelBefore = stats.level;
    final unlocked = await stats.record(right: _right, missed: _missed, points: _score);
    unawaited(widget.services.publishScore());
    Fx.victory();
    Ads.showInterstitial();
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isDismissible: false,
      enableDrag: false,
      isScrollControlled: true,
      backgroundColor: surfaceHigh,
      builder: (_) => _Result(
        score: _score,
        right: _right,
        missed: _missed,
        streak: stats.streak,
        level: stats.level > levelBefore ? stats.level : null,
        unlocked: unlocked,
      ),
    );
    navigator.pop();
  }

  void _shareQuestion() {
    final o = [..._question.options, '', '', '', ''];
    final box = context.findRenderObject() as RenderBox?;
    SharePlus.instance.share(ShareParams(
        text: t('share_question_message', [_question.text, o[0], o[1], o[2], o[3], appStoreUrl]),
        sharePositionOrigin: box == null ? null : box.localToGlobal(Offset.zero) & box.size));
  }

  @override
  void dispose() {
    _timer?.cancel();
    _next?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final quiz = _quiz;
    return Scaffold(
      appBar: AppBar(
        title: Text(quiz?.title ?? '', style: serif(18)),
        actions: [
          if (quiz != null) TextButton(onPressed: _finish, child: Text(t('finish_quiz'))),
        ],
      ),
      body: SafeArea(
        child: quiz == null
            ? Center(
                child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: _error == null
                        ? const CircularProgressIndicator()
                        : Text(t(_error!), textAlign: TextAlign.center)))
            : ListView(padding: const EdgeInsets.all(20), children: [
                LinearProgressIndicator(value: _index / quiz.questions.length),
                const SizedBox(height: 14),
                Row(children: [
                  Text(t('question_number', [_index + 1, quiz.questions.length]),
                      style: const TextStyle(color: paperDim)),
                  const Spacer(),
                  if (_combo >= 3)
                    Padding(
                        padding: const EdgeInsets.only(right: 12),
                        child: Text(t(_combo >= 5 ? 'combo_x2' : 'combo_x1_5'),
                            style: const TextStyle(color: accent, fontWeight: FontWeight.w700))),
                  Text(t('timer_seconds_format', [_left]),
                      style: serif(22, color: _left <= 5 ? bad : paper)),
                ]),
                const SizedBox(height: 14),
                Panel(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(_question.era,
                        style: const TextStyle(color: accent, fontSize: 12, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 8),
                    Text(_question.text, style: serif(22, weight: FontWeight.w500)),
                  ]),
                ),
                for (var i = 0; i < _question.options.length; i++) _option(i),
                const SizedBox(height: 8),
                Row(children: [
                  Expanded(
                      child: OutlinedButton.icon(
                          onPressed: _hintUsed || _picked != null ? null : _hint,
                          icon: const Icon(Icons.lightbulb_outline),
                          label: Text(t('hint_button')))),
                  const SizedBox(width: 10),
                  Expanded(
                      child: OutlinedButton.icon(
                          onPressed: _shareQuestion,
                          icon: const Icon(Icons.ios_share),
                          label: Text(t('btn_share_question')))),
                ]),
              ]),
      ),
    );
  }

  Widget _option(int i) {
    final answered = _picked != null;
    final correct = answered && i == _question.correct;
    final wrong = answered && i == _picked && !correct;
    final color = correct ? ok : (wrong ? bad : paper);
    final dim = _removed.contains(i) || (answered && !correct && !wrong);
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 250),
      opacity: dim ? 0.35 : 1,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: OutlinedButton(
          onPressed: answered || _removed.contains(i) ? null : () => _answer(i),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(56),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            foregroundColor: color,
            disabledForegroundColor: color,
            backgroundColor: correct || wrong ? color.withValues(alpha: 0.15) : surface,
            side: BorderSide(color: correct || wrong ? color : line),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
          child: Text(_question.options[i], textAlign: TextAlign.center),
        ),
      ),
    );
  }
}

class _Result extends StatelessWidget {
  _Result({
    required this.score,
    required this.right,
    required this.missed,
    required this.streak,
    required this.level,
    required this.unlocked,
  });
  final int score, right, missed, streak;
  final int? level;
  final List<String> unlocked;
  final _card = GlobalKey();

  Future<void> _share(BuildContext context) async {
    final box = context.findRenderObject() as RenderBox?;
    final origin = box == null ? null : box.localToGlobal(Offset.zero) & box.size;
    final boundary = _card.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 3);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    await SharePlus.instance.share(ShareParams(
      files: [XFile.fromData(data!.buffer.asUint8List(), mimeType: 'image/png')],
      fileNameOverrides: const ['history-quiz.png'],
      text: '${t('share_caption', [score])}\n$appStoreUrl',
      sharePositionOrigin: origin,
    ));
  }

  @override
  Widget build(BuildContext context) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(children: [
            RepaintBoundary(
              key: _card,
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(28),
                decoration: BoxDecoration(
                    color: surface,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: line)),
                child: Column(children: [
                  const Text('HISTORY QUIZ PRO',
                      style: TextStyle(color: paperDim, fontSize: 12, letterSpacing: 2)),
                  const SizedBox(height: 12),
                  Text(t(right < missed ? 'share_result_title_keep_going' : 'share_result_title'),
                      style: serif(26)),
                  const SizedBox(height: 8),
                  Text(t('result_score_format', [score]), style: serif(38, color: accent)),
                  const SizedBox(height: 8),
                  Text(t('result_correct_wrong_format', [right, missed])),
                  const SizedBox(height: 4),
                  Text(plural('result_streak_format', streak), style: const TextStyle(color: paperDim)),
                  if (level != null)
                    Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: Text(t('level_up_celebration', [level!]),
                            style: const TextStyle(color: ok))),
                  if (unlocked.isNotEmpty)
                    Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: Text(
                            t('new_achievement_prefix') +
                                unlocked.map((a) => t('achievement_$a')).join(', '),
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: ok))),
                ]),
              ),
            ),
            const SizedBox(height: 16),
            Builder(
                builder: (context) => FilledButton.icon(
                    onPressed: () => _share(context),
                    icon: const Icon(Icons.ios_share),
                    label: Text(t('share_button')))),
            const SizedBox(height: 8),
            OutlinedButton(onPressed: () => Navigator.pop(context), child: Text(t('close'))),
          ]),
        ),
      );
}
