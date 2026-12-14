import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:history_quiz/account.dart';
import 'package:history_quiz/app.dart';
import 'package:history_quiz/data.dart';
import 'package:history_quiz/models.dart';
import 'package:history_quiz/screens/quiz.dart';
import 'package:history_quiz/stats.dart';
import 'package:history_quiz/strings.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> quizDoc(String code, String date) => {
      'title': 'Quiz $date',
      'countryCode': code,
      'date': date,
      'questions': [
        {
          'questionText': 'When was Istanbul conquered?',
          'options': ['1453', '1071', '1299', '1923'],
          'correctOptionIndex': 0,
          'era': 'Ottoman'
        },
      ],
    };

void main() {
  late FakeFirebaseFirestore db;
  late Repository repo;
  late SharedPreferences prefs;
  var now = DateTime(2026, 12, 14, 12);

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    db = FakeFirebaseFirestore();
    repo = Repository(db: db);
    now = DateTime(2026, 12, 14, 12);
  });

  test('broken and repeated questions are dropped', () {
    final data = quizDoc('TR', '2026-12-14');
    final q = (data['questions'] as List).first as Map<String, dynamic>;
    (data['questions'] as List)
      ..add(q)
      ..add({'questionText': 'Bad index', 'options': ['a', 'b'], 'correctOptionIndex': 7});
    expect(Quiz.fromMap(data).questions.length, 1);
  });

  test('quiz falls back to yesterday, then to the newest one', () async {
    await db.doc('daily_quizzes/2026-12-13_tr').set(quizDoc('TR', '2026-12-13'));
    expect((await repo.dailyQuiz('TR', now: now)).title, 'Quiz 2026-12-13');
    await db.doc('daily_quizzes/2026-12-01_us').set(quizDoc('US', '2026-12-01'));
    await db.doc('daily_quizzes/2026-12-05_us').set(quizDoc('US', '2026-12-05'));
    expect((await repo.dailyQuiz('US', now: now)).title, 'Quiz 2026-12-05');
    expect((await repo.dailyQuiz('UK', now: now)).questions, isEmpty);
  });

  test('streak grows day by day and breaks after a gap', () async {
    final stats = Stats(prefs, clock: () => now);
    await stats.record(right: 2, missed: 0, points: 200);
    await stats.record(right: 1, missed: 1, points: 100);
    expect(stats.streak, 1);
    now = DateTime(2026, 12, 15, 9);
    await stats.record(right: 1, missed: 0, points: 100);
    expect(stats.streak, 2);
    expect(stats.unlocked, containsAll(['first_quiz', 'perfect_quiz']));
    now = DateTime(2026, 12, 18, 9);
    expect(stats.streak, 0);
    await stats.record(right: 1, missed: 0, points: 100);
    expect(stats.streak, 1);
    expect(stats.score, 500);
    expect(stats.level, 2);
  });

  test('publishing never lowers the ranking and grows within the rule limits', () async {
    await db.doc('leaderboard/u1').set({'score': 9000, 'correctAnswers': 80, 'wrongAnswers': 5});
    final stats = Stats(prefs);
    await stats.record(right: 3, missed: 1, points: 300);
    await repo.publish('u1', stats);
    var row = (await db.doc('leaderboard/u1').get()).data()!;
    expect(row['score'], 9000);
    expect(stats.score, 9000);
    await stats.record(right: 1, missed: 0, points: 7000);
    await repo.publish('u1', stats);
    row = (await db.doc('leaderboard/u1').get()).data()!;
    expect(row['score'], 15000);
  });

  test('combo points', () {
    expect([1, 2, 3, 4, 5].map(pointsFor), [100, 100, 150, 150, 200]);
  });

  test('texts fill their placeholders in both languages', () {
    for (final lang in ['en', 'tr']) {
      languageCode = lang;
      expect(t('question_number', [2, 18]), allOf(contains('2'), contains('18'), isNot(contains('{'))));
      expect(Repository.defaultCategories().map((c) => c.title), everyElement(isNot(startsWith('cat_'))));
    }
    languageCode = 'en';
  });

  testWidgets('the app opens and a quiz can be played to its result', (tester) async {
    await db.doc('daily_quizzes/${dayKey(DateTime.now())}_global').set(quizDoc('GLOBAL', 'today'));
    final services = Services(prefs, Stats(prefs), repo, Account(auth: MockFirebaseAuth()));
    await tester.pumpWidget(HistoryApp(services));
    await tester.pump();
    await tester.tap(find.text(t('global_test')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('1453'));
    await tester.pump(const Duration(milliseconds: 1300));
    await tester.pumpAndSettle();
    expect(find.text(t('result_score_format', [100])), findsOneWidget);
    expect(services.stats.score, 100);
  });

  testWidgets('the guide tab is shown only in Turkish', (tester) async {
    final services = Services(prefs, Stats(prefs), repo, Account(auth: MockFirebaseAuth()));
    services.language.value = 'en';
    await tester.pumpWidget(HistoryApp(services));
    await tester.pump();
    expect(find.text('Guide'), findsNothing);
    services.language.value = 'tr';
    await tester.pumpAndSettle();
    expect(find.text('Rehber'), findsOneWidget);
    languageCode = 'en';
  });
}
