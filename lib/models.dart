class Question {
  const Question(this.text, this.options, this.correct, this.explanation, this.era);
  final String text;
  final List<String> options;
  final int correct;
  final String explanation;
  final String era;
}

class Quiz {
  const Quiz(this.title, this.questions);
  final String title;
  final List<Question> questions;

  /// Reads a `daily_quizzes` document; broken and repeated questions are dropped.
  factory Quiz.fromMap(Map<String, dynamic> data) {
    final seen = <String>{};
    final questions = <Question>[];
    for (final raw in (data['questions'] as List?) ?? const []) {
      final q = Map<String, dynamic>.from(raw as Map);
      final text = (q['questionText'] as String?)?.trim() ?? '';
      final options = [for (final o in (q['options'] as List?) ?? const []) '$o'].take(4).toList();
      final correct = (q['correctOptionIndex'] as num?)?.toInt() ?? 0;
      final key = text.toLowerCase().replaceAll(RegExp(r'\s+'), '');
      if (text.isEmpty || options.length < 2 || correct < 0 || correct >= options.length || !seen.add(key)) {
        continue;
      }
      questions.add(Question(
          text, options, correct, q['explanation'] as String? ?? '', q['era'] as String? ?? ''));
    }
    return Quiz(data['title'] as String? ?? '', questions);
  }
}

class Category {
  const Category(this.code, this.title, this.description, this.badge, this.count);
  final String code;
  final String title;
  final String description;
  final String badge;
  final int count;
}

class Fact {
  const Fact(this.title, this.date, this.summary, this.detail);
  final String title;
  final String date;
  final String summary;
  final String detail;
}

class Rank {
  const Rank(this.uid, this.name, this.score, this.correct, this.wrong);
  final String uid;
  final String name;
  final int score;
  final int correct;
  final int wrong;
}
