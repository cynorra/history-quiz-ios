import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'account.dart';
import 'data.dart';
import 'feedback.dart';
import 'screens/categories.dart';
import 'screens/daily.dart';
import 'screens/guide.dart';
import 'screens/leaderboard.dart';
import 'screens/profile.dart';
import 'screens/quiz.dart';
import 'shots.dart';
import 'stats.dart';
import 'strings.dart';
import 'theme.dart';

/// What the screens share.
class Services {
  Services(this.prefs, this.stats, this.repository, this.account);
  final SharedPreferences prefs;
  final Stats stats;
  final Repository repository;
  final Account account;

  /// '' follows the phone; 'en' or 'tr' is the player's choice.
  late final language = ValueNotifier(prefs.getString('language') ?? '');

  String get resolvedLanguage => language.value.isNotEmpty
      ? language.value
      : WidgetsBinding.instance.platformDispatcher.locale.languageCode == 'tr'
          ? 'tr'
          : 'en';

  Future<void> publishScore() async {
    final uid = account.user?.uid;
    if (uid == null) return;
    try {
      await repository.publish(uid, stats);
    } catch (e) {
      debugPrint('Score not published: $e');
    }
  }
}

class HistoryApp extends StatelessWidget {
  const HistoryApp(this.services, {super.key});
  final Services services;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
        valueListenable: services.language,
        builder: (context, _, _) {
          languageCode = services.resolvedLanguage;
          return MaterialApp(
            title: 'History Quiz Pro',
            debugShowCheckedModeBanner: false,
            theme: appTheme(),
            home: Home(services, key: ValueKey(languageCode)),
          );
        },
      );
}

class Home extends StatefulWidget {
  const Home(this.services, {super.key});
  final Services services;
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  int _tab = const {'categories': 1, 'explorer': 3, 'profile': 4}[shot] ?? 0;

  @override
  void initState() {
    super.initState();
    if (shot == 'quiz') {
      WidgetsBinding.instance.addPostFrameCallback((_) => Navigator.of(context)
          .push(MaterialPageRoute(builder: (_) => QuizScreen(widget.services, 'GLOBAL'))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.services;
    final tabs = [
      (Icons.today_outlined, 'nav_daily', () => DailyScreen(s)),
      (Icons.public, 'nav_categories', () => CategoriesScreen(s)),
      (Icons.emoji_events_outlined, 'nav_leaderboard', () => LeaderboardScreen(s)),
      // The guide's texts exist only in Turkish.
      if (languageCode == 'tr') (Icons.menu_book_outlined, 'nav_explorer', () => GuideScreen(s)),
      (Icons.person_outline, 'nav_profile', () => ProfileScreen(s)),
    ];
    return Scaffold(
      body: SafeArea(bottom: false, child: tabs[_tab].$3()),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) {
          Fx.click();
          setState(() => _tab = i);
        },
        destinations: [
          for (final tab in tabs) NavigationDestination(icon: Icon(tab.$1), label: t(tab.$2)),
        ],
      ),
    );
  }
}
