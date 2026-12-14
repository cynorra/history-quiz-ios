import 'dart:convert';
import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:http/http.dart' as http;
import 'models.dart';
import 'stats.dart';
import 'strings.dart';

/// Content and ranking, shared with the Android app's Firestore database.
class Repository {
  Repository({FirebaseFirestore? db}) : _db = db ?? FirebaseFirestore.instance;
  final FirebaseFirestore _db;

  /// Today's quiz for [code]; falls back to yesterday's, then to the newest one.
  Future<Quiz> dailyQuiz(String code, {DateTime? now}) async {
    final today = now ?? DateTime.now();
    final quizzes = _db.collection('daily_quizzes');
    final lower = code.toLowerCase();
    for (final day in [today, DateTime(today.year, today.month, today.day - 1)]) {
      final doc = await quizzes.doc('${dayKey(day)}_$lower').get();
      if (doc.exists) return Quiz.fromMap(doc.data()!);
    }
    final any = await quizzes.where('countryCode', isEqualTo: code.toUpperCase()).limit(10).get();
    if (any.docs.isEmpty) return const Quiz('', []);
    final docs = [for (final d in any.docs) d.data()]
      ..sort((a, b) => '${b['date'] ?? ''}'.compareTo('${a['date'] ?? ''}'));
    return Quiz.fromMap(docs.first);
  }

  Future<List<Category>> categories() async {
    try {
      final snap =
          await _db.collection('categories').orderBy('totalQuestionsCount', descending: true).get();
      if (snap.docs.isNotEmpty) {
        return [
          for (final d in snap.docs)
            Category(
              d.data()['countryCode'] as String? ?? 'GLOBAL',
              _localized(d.data(), 'title'),
              _localized(d.data(), 'description'),
              _localized(d.data(), 'categoryBadge'),
              (d.data()['totalQuestionsCount'] as num?)?.toInt() ?? 0,
            )
        ];
      }
    } catch (_) {
      // Offline: the built-in list below.
    }
    return defaultCategories();
  }

  static List<Category> defaultCategories() => [
        for (final c in const [
          ('TR', 'tr', 244),
          ('GLOBAL', 'global', 133),
          ('TR_INKILAP', 'inkilap', 120),
          ('TR_OSMANLI', 'osmanli', 74),
          ('UK', 'uk', 74),
          ('US', 'us', 64),
          ('ANCIENT', 'ancient', 60),
          ('TR_TURK_ISLAM', 'turk_islam', 50),
          ('MODERN', 'modern', 45),
          ('MEDIEVAL', 'medieval', 32),
        ])
          Category(c.$1, t('cat_${c.$2}_title'), t('cat_${c.$2}_desc'), t('cat_${c.$2}_badge'), c.$3)
      ];

  static String _localized(Map<String, dynamic> data, String field) {
    final other = languageCode == 'tr' ? null : data['${field}_$languageCode'] as String?;
    return (other != null && other.isNotEmpty) ? other : data[field] as String? ?? '';
  }

  Future<List<Fact>> facts() async {
    try {
      final snap = await _db.collection('historical_facts').get();
      if (snap.docs.isNotEmpty) {
        return [
          for (final d in snap.docs)
            Fact(
              _localized(d.data(), 'topicTitle'),
              d.data()['dateOrEra'] as String? ?? '',
              _localized(d.data(), 'summaryAnswer'),
              _localized(d.data(), 'detailedContent'),
            )
        ];
      }
    } catch (_) {
      // Offline: the built-in cards below.
    }
    return defaultFacts();
  }

  static List<Fact> defaultFacts() => languageCode == 'tr'
      ? const [
          Fact(
              'İstanbul kaç yılında fethedildi?',
              '1453',
              "İstanbul 29 Mayıs 1453'te Fatih Sultan Mehmet tarafından fethedildi.",
              'Doğu Roma İmparatorluğu sona erdi; bu olay sıklıkla Orta Çağ’ın sonu sayılır.'),
          Fact(
              'ABD Bağımsızlık Bildirgesi ne zaman kabul edildi?',
              '1776',
              "4 Temmuz 1776'da kabul edildi.",
              'Metni büyük ölçüde Thomas Jefferson kaleme aldı.'),
          Fact(
              'Kurtuluş Savaşı ne zaman başladı?',
              '1919',
              "Mustafa Kemal Paşa'nın 19 Mayıs 1919'da Samsun'a çıkışıyla başladı.",
              'Amasya Genelgesi ile Erzurum ve Sivas kongreleri hareketi örgütledi.'),
          Fact(
              'Magna Carta hangi yılda mühürlendi?',
              '1215',
              "İngiltere Kralı John tarafından 1215'te mühürlendi.",
              'Kralın yetkilerini yazılı olarak sınırlayan ilk belgelerden biridir.'),
        ]
      : const [
          Fact('When was Istanbul conquered?', '1453', 'Mehmed II took Constantinople on 29 May 1453.',
              'The Eastern Roman Empire ended; the date is often used to close the Middle Ages.'),
          Fact('When was the US Declaration of Independence adopted?', '1776',
              'It was adopted on 4 July 1776.', 'Thomas Jefferson wrote most of the text.'),
          Fact(
              'When did the Turkish War of Independence begin?',
              '1919',
              'It began with Mustafa Kemal Pasha landing at Samsun on 19 May 1919.',
              'The Amasya Circular and the Erzurum and Sivas congresses organised the movement.'),
          Fact('When was Magna Carta sealed?', '1215', 'King John of England sealed it in 1215.',
              'It is one of the first written limits on royal power.'),
        ];

  Future<List<Rank>> leaderboard({String? country}) async {
    Query<Map<String, dynamic>> query = _db.collection('leaderboard');
    if (country != null) query = query.where('countryCode', isEqualTo: country);
    final snap = await query.orderBy('score', descending: true).limit(50).get();
    return [
      for (final d in snap.docs)
        Rank(
          d.id,
          d.data()['username'] as String? ?? '',
          (d.data()['score'] as num?)?.toInt() ?? 0,
          (d.data()['correctAnswers'] as num?)?.toInt() ?? 0,
          (d.data()['wrongAnswers'] as num?)?.toInt() ?? 0,
        )
    ];
  }

  /// Publishes the totals of signed-in [uid]. The rules only allow one quiz's
  /// worth of growth per write, so a larger gap is closed over several writes.
  Future<void> publish(String uid, Stats stats) async {
    final ref = _db.collection('leaderboard').doc(uid);
    var score = stats.score, right = stats.correct, missed = stats.wrong;
    final old = (await ref.get()).data();
    if (old != null) {
      final oldScore = (old['score'] as num?)?.toInt() ?? 0;
      final oldRight = (old['correctAnswers'] as num?)?.toInt() ?? 0;
      final oldMissed = (old['wrongAnswers'] as num?)?.toInt() ?? 0;
      await stats.adopt(oldScore, oldRight, oldMissed);
      score = min(stats.score, oldScore + 6000);
      right = min(stats.correct, oldRight + 30);
      missed = min(stats.wrong, oldMissed + 30);
    }
    await ref.set({
      'username': stats.username,
      'countryCode': stats.country,
      'countryFlag': stats.country == 'GLOBAL' ? 'GL' : stats.country,
      'avatarUrl': null,
      'score': score,
      'correctAnswers': right,
      'wrongAnswers': missed,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> removeFromLeaderboard(String uid) => _db.collection('leaderboard').doc(uid).delete();

  /// Violent crime and terror news is left out. Wars and other history stay.
  static final _grim = RegExp(
      r'\b(kill|stab|gunman|gunmen|shooting|shot dead|massacre|murder|bombing|suicide bomb|terror|rape|beheaded)'
      r'|katliam|katled|cinayet|silahlı saldır|bombalı|intihar saldır|bıçak|terör|tecavüz',
      caseSensitive: false);

  /// Up to three events of this day from Wikipedia; empty when unavailable.
  static Future<List<String>> onThisDay({http.Client? client, DateTime? now}) async {
    final web = client ?? http.Client();
    final day = now ?? DateTime.now();
    final mm = day.month.toString().padLeft(2, '0'), dd = day.day.toString().padLeft(2, '0');
    final lang = languageCode == 'tr' ? 'tr' : 'en';
    try {
      for (final kind in ['selected', 'events']) {
        final res = await web.get(
            Uri.parse('https://$lang.wikipedia.org/api/rest_v1/feed/onthisday/$kind/$mm/$dd'),
            headers: const {'User-Agent': 'HistoryQuizPro/1.0 (iOS app)'}).timeout(const Duration(seconds: 8));
        if (res.statusCode != 200) continue;
        final events = (jsonDecode(utf8.decode(res.bodyBytes)) as Map)[kind] as List? ?? const [];
        final out = <String>[];
        for (final e in events) {
          if (out.length == 3) break;
          if (e is! Map || e['year'] is! int) continue;
          final year = e['year'] as int;
          final text = '${e['text'] ?? ''}'.trim();
          if (text.isEmpty || text.length > 220) continue;
          if (_grim.hasMatch(text)) continue;
          final era = year < 0 ? (lang == 'tr' ? ' MÖ' : ' BC') : '';
          out.add('${year.abs()}$era  —  $text');
        }
        if (out.isNotEmpty) return out;
      }
    } catch (_) {
      // The card simply stays hidden.
    }
    return const [];
  }
}
