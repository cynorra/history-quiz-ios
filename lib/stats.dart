import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

const scorePerLevel = 500;

/// Achievement id and the short mark shown on its badge.
const achievements = {
  'first_quiz': 'I',
  'perfect_quiz': '100%',
  'streak_3': '3d',
  'streak_7': '7d',
  'correct_50': '50',
  'correct_100': '100',
};

const countryCodes = ['TR', 'US', 'UK', 'GLOBAL'];

String dayKey(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// The player's progress, kept on the device.
class Stats extends ChangeNotifier {
  Stats(this._prefs, {DateTime Function()? clock}) : _clock = clock ?? DateTime.now;

  final SharedPreferences _prefs;
  final DateTime Function() _clock;

  int get correct => _prefs.getInt('correct') ?? 0;
  int get wrong => _prefs.getInt('wrong') ?? 0;
  int get score => _prefs.getInt('score') ?? 0;
  int get level => score ~/ scorePerLevel + 1;
  int get accuracy => correct + wrong == 0 ? 0 : correct * 100 ~/ (correct + wrong);
  List<String> get unlocked => _prefs.getStringList('unlocked') ?? const [];

  /// Days in a row with a finished quiz; 0 once a day has been missed.
  int get streak {
    final last = _prefs.getString('lastDay');
    final now = _clock();
    final yesterday = DateTime(now.year, now.month, now.day - 1);
    return last == dayKey(now) || last == dayKey(yesterday) ? _prefs.getInt('streak') ?? 0 : 0;
  }

  String get username {
    var name = _prefs.getString('username');
    if (name == null) {
      name = 'Historian_${1000 + Random().nextInt(9000)}';
      _prefs.setString('username', name);
    }
    return name;
  }

  String get country =>
      _prefs.getString('country') ??
      (PlatformDispatcher.instance.locale.countryCode == 'TR' ? 'TR' : 'GLOBAL');

  Future<void> setUsername(String name) async {
    await _prefs.setString('username', name.length > 60 ? name.substring(0, 60) : name);
    notifyListeners();
  }

  Future<void> setCountry(String code) async {
    await _prefs.setString('country', code);
    notifyListeners();
  }

  /// Saves a finished quiz and returns the achievements it unlocked.
  Future<List<String>> record({required int right, required int missed, required int points}) async {
    final today = dayKey(_clock());
    final days = _prefs.getString('lastDay') == today ? max(streak, 1) : streak + 1;
    await _prefs.setInt('correct', correct + right);
    await _prefs.setInt('wrong', wrong + missed);
    await _prefs.setInt('score', score + points);
    await _prefs.setInt('streak', days);
    await _prefs.setString('lastDay', today);

    final earned = {
      'first_quiz': correct + wrong >= 1,
      'perfect_quiz': missed == 0 && right > 0,
      'streak_3': days >= 3,
      'streak_7': days >= 7,
      'correct_50': correct >= 50,
      'correct_100': correct >= 100,
    };
    final had = unlocked.toSet();
    final fresh = [
      for (final e in earned.entries)
        if (e.value && !had.contains(e.key)) e.key
    ];
    await _prefs.setStringList('unlocked', [...had, ...fresh]);
    notifyListeners();
    return fresh;
  }

  /// Takes over higher totals already on the server (new phone, reinstall).
  Future<void> adopt(int serverScore, int serverCorrect, int serverWrong) async {
    await _prefs.setInt('score', max(score, serverScore));
    await _prefs.setInt('correct', max(correct, serverCorrect));
    await _prefs.setInt('wrong', max(wrong, serverWrong));
    notifyListeners();
  }

  Future<void> reset() async {
    for (final key in ['correct', 'wrong', 'score', 'streak', 'lastDay', 'unlocked', 'username']) {
      await _prefs.remove(key);
    }
    notifyListeners();
  }
}
