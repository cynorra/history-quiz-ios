import 'dart:io' show Platform;
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import '../app.dart';
import '../feedback.dart';
import '../ads.dart';
import '../links.dart';
import '../reminders.dart';
import '../stats.dart';
import '../strings.dart';
import '../theme.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen(this.services, {super.key});
  final Services services;
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  Services get s => widget.services;
  bool _busy = false;

  void _say(String key) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t(key))));

  Future<void> _run(Future<void> Function() action, String failure) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } catch (e) {
      debugPrint('$failure: $e');
      // Closing the Apple or Google sheet is not an error worth a message.
      if (mounted && !'$e'.toLowerCase().contains('cancel')) _say(failure);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _signIn(Future<void> Function() provider) => _run(() async {
        await provider();
        final name = s.account.user?.displayName?.trim() ?? '';
        if (name.isNotEmpty) await s.stats.setUsername(name);
        await s.publishScore();
      }, 'sign_in_failed');

  Future<void> _delete() async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(t('delete_account_confirm_title')),
        content: Text(t('delete_account_confirm_msg')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(t('close'))),
          TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(t('delete_account_button'), style: const TextStyle(color: bad))),
        ],
      ),
    );
    if (sure != true) return;
    await _run(() async {
      await s.account.delete(s.repository.removeFromLeaderboard);
      await s.account.signOut();
      await s.stats.reset();
      if (mounted) _say('delete_account_success');
    }, 'delete_account_failed');
  }

  Future<void> _pick(String title, Map<String, String> options, ValueChanged<String> onPick) async {
    final picked = await showDialog<String>(
      context: context,
      builder: (context) => SimpleDialog(title: Text(t(title)), children: [
        for (final o in options.entries)
          SimpleDialogOption(onPressed: () => Navigator.pop(context, o.key), child: Text(o.value)),
      ]),
    );
    if (picked != null) {
      Fx.click();
      onPick(picked);
    }
  }

  Future<void> _toggleReminder() async {
    Fx.click();
    if (s.prefs.getBool('reminder') ?? false) {
      await Reminders.disable();
      await s.prefs.setBool('reminder', false);
    } else if (await Reminders.enable()) {
      await s.prefs.setBool('reminder', true);
    } else if (mounted) {
      _say('notifications_denied');
    }
    if (mounted) setState(() {});
  }

  void _pickCountry() => _pick('country_picker_title',
          {for (final c in countryCodes) c: t('country_label_${c.toLowerCase()}')}, (c) async {
        await s.stats.setCountry(c);
        await s.publishScore();
      });

  void _pickLanguage() => _pick('language_picker_title',
          {'': t('language_system'), 'en': t('language_en'), 'tr': t('language_tr')}, (l) async {
        await s.prefs.setString('language', l);
        s.language.value = l;
        languageCode = s.resolvedLanguage;
        if (s.prefs.getBool('reminder') ?? false) await Reminders.schedule();
      });

  void _invite() {
    final box = context.findRenderObject() as RenderBox?;
    SharePlus.instance.share(ShareParams(
        text: t('invite_share_message_format', [s.stats.score, appStoreUrl]),
        sharePositionOrigin: box == null ? null : box.localToGlobal(Offset.zero) & box.size));
  }

  Widget _row(IconData icon, String title, VoidCallback onTap) =>
      ListTile(leading: Icon(icon), title: Text(title), onTap: onTap, contentPadding: EdgeInsets.zero);

  Widget _badge(MapEntry<String, String> a) {
    final on = s.stats.unlocked.contains(a.key);
    return SizedBox(
      width: 98,
      child: Column(children: [
        CircleAvatar(
          radius: 30,
          backgroundColor: on ? accentSoft : surfaceHigh,
          child: Text(a.value, style: serif(17, color: on ? accent : paperFaint)),
        ),
        const SizedBox(height: 6),
        Text(t('achievement_${a.key}'),
            textAlign: TextAlign.center, style: TextStyle(fontSize: 11, color: on ? paper : paperFaint)),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final stats = s.stats;
    return StreamBuilder(
      stream: s.account.changes,
      builder: (context, _) => ListenableBuilder(
        listenable: stats,
        builder: (context, _) {
          final user = s.account.user;
          final rank = stats.score > 2000
              ? 'rank_master'
              : stats.score > 1000
                  ? 'rank_researcher'
                  : 'rank_apprentice';
          final reminder = s.prefs.getBool('reminder') ?? false;
          final inLevel = stats.score % scorePerLevel;
          final language = s.language.value.isEmpty ? 'system' : s.language.value;
          return ListView(padding: const EdgeInsets.all(20), children: [
            PageTitle(stats.username, t(rank)),
            if (_busy) const LinearProgressIndicator(),
            if (user == null) ...[
              Text(t('sign_in_hint'), style: const TextStyle(color: paperDim)),
              const SizedBox(height: 10),
              if (Platform.isIOS)
                FilledButton.icon(
                    style: FilledButton.styleFrom(backgroundColor: paper, foregroundColor: ink),
                    onPressed: () => _signIn(s.account.signInWithApple),
                    icon: const Icon(Icons.apple),
                    label: Text(t('apple_sign_in_button'))),
              const SizedBox(height: 8),
              OutlinedButton(
                  onPressed: () => _signIn(s.account.signInWithGoogle), child: const Text('Google')),
            ] else
              OutlinedButton(
                  onPressed: () => _run(s.account.signOut, 'sign_in_failed'),
                  child: Text(t('sign_out_button'))),
            const SizedBox(height: 18),
            Panel(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(t('level_label', [stats.level]), style: serif(22)),
                const SizedBox(height: 10),
                LinearProgressIndicator(value: inLevel / scorePerLevel),
                const SizedBox(height: 8),
                Text(t('level_xp_progress', [inLevel, scorePerLevel]),
                    style: const TextStyle(color: paperDim)),
                const SizedBox(height: 14),
                Text('${t('correct_answers')}: ${stats.correct}   ·   ${t('wrong_answers')}: ${stats.wrong}'),
                Text(t('accuracy_rate', [stats.accuracy])),
              ]),
            ),
            Text(t('achievements_title'), style: serif(22)),
            const SizedBox(height: 12),
            Wrap(spacing: 8, runSpacing: 14, children: achievements.entries.map(_badge).toList()),
            const SizedBox(height: 22),
            _row(Icons.flag_outlined,
                '${t('change_default_country')}: ${t('country_label_${stats.country.toLowerCase()}')}', _pickCountry),
            _row(Icons.translate, t('language_button', [t('language_$language')]), _pickLanguage),
            _row(reminder ? Icons.notifications_active_outlined : Icons.notifications_off_outlined,
                t(reminder ? 'notifications_on' : 'notifications_off'), _toggleReminder),
            _row(Icons.ios_share, t('invite_share_button'), _invite),
            _row(Icons.privacy_tip_outlined, t('privacy_policy_button'),
                () => launchUrl(Uri.parse(privacyUrl), mode: LaunchMode.externalApplication)),
            if (Ads.privacyOptionsRequired) _row(Icons.tune, t('ad_privacy'), Ads.showPrivacyOptions),
            _row(Icons.mail_outline, t('contact'), () => launchUrl(Uri(scheme: 'mailto', path: supportEmail, query: 'subject=History%20Quiz'))),
            if (user != null) _row(Icons.delete_outline, t('delete_account_button'), _delete),
          ]);
        },
      ),
    );
  }
}
