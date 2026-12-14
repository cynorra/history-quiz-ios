import 'package:flutter/material.dart';
import '../app.dart';
import '../models.dart';
import '../strings.dart';
import '../theme.dart';

class GuideScreen extends StatefulWidget {
  const GuideScreen(this.services, {super.key});
  final Services services;
  @override
  State<GuideScreen> createState() => _GuideScreenState();
}

class _GuideScreenState extends State<GuideScreen> {
  late final Future<List<Fact>> _facts = widget.services.repository.facts();
  String _query = '';

  @override
  Widget build(BuildContext context) => FutureBuilder(
        future: _facts,
        builder: (context, snap) {
          final q = _query.toLowerCase();
          final facts = (snap.data ?? const <Fact>[])
              .where((f) => '${f.title} ${f.summary} ${f.detail}'.toLowerCase().contains(q))
              .toList();
          return ListView(
              padding: const EdgeInsets.all(20),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              children: [
                PageTitle(t('history_explorer_title'), t('history_explorer_subtitle')),
                TextField(
                  onChanged: (v) => setState(() => _query = v.trim()),
                  decoration: InputDecoration(
                    hintText: t('history_explorer_search_hint'),
                    prefixIcon: const Icon(Icons.search),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                ),
                const SizedBox(height: 14),
                if (!snap.hasData) const Center(child: CircularProgressIndicator()),
                for (final f in facts)
                  Panel(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(f.date, style: const TextStyle(color: accent, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 6),
                      Text(f.title, style: serif(20)),
                      const SizedBox(height: 8),
                      Text(f.summary),
                      const SizedBox(height: 8),
                      Text(f.detail, style: const TextStyle(color: paperDim)),
                    ]),
                  ),
              ]);
        },
      );
}
