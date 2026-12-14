import 'package:flutter/material.dart';
import '../app.dart';
import '../feedback.dart';
import '../models.dart';
import '../strings.dart';
import '../theme.dart';
import 'quiz.dart';

class CategoriesScreen extends StatefulWidget {
  const CategoriesScreen(this.services, {super.key});
  final Services services;
  @override
  State<CategoriesScreen> createState() => _CategoriesScreenState();
}

class _CategoriesScreenState extends State<CategoriesScreen> {
  late final Future<List<Category>> _categories = widget.services.repository.categories();

  @override
  Widget build(BuildContext context) => FutureBuilder(
        future: _categories,
        builder: (context, snap) => ListView(padding: const EdgeInsets.all(20), children: [
          PageTitle(t('categories_title'), t('categories_subtitle')),
          if (!snap.hasData) const Center(child: CircularProgressIndicator()),
          for (final c in snap.data ?? const <Category>[])
            Panel(
              onTap: () {
                Fx.click();
                Navigator.of(context)
                    .push(MaterialPageRoute(builder: (_) => QuizScreen(widget.services, c.code)));
              },
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(c.badge,
                    style: const TextStyle(color: accent, fontSize: 11, fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                Text(c.title, style: serif(21)),
                const SizedBox(height: 6),
                Text(c.description, style: const TextStyle(color: paperDim)),
                const SizedBox(height: 10),
                Text(plural('questions_available', c.count),
                    style: const TextStyle(color: paperFaint, fontSize: 12)),
              ]),
            ),
        ]),
      );
}
