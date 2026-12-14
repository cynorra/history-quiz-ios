import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'account.dart';
import 'ads.dart';
import 'app.dart';
import 'data.dart';
import 'stats.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  final prefs = await SharedPreferences.getInstance();
  runApp(HistoryApp(Services(prefs, Stats(prefs), Repository(), Account())));
  WidgetsBinding.instance.addPostFrameCallback((_) => Ads.initialize());
}
