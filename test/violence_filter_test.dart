import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:history_quiz/data.dart';
import 'package:history_quiz/strings.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test('violent crime news is left out, history stays', () async {
    languageCode = 'en';
    final client = MockClient((_) async => http.Response(
        jsonEncode({
          'selected': [
            {'year': 2012, 'text': 'A gunman opened fire at a school.'},
            {'year': 2025, 'text': 'Two people are stabbed to death at home.'},
            {'year': 1995, 'text': 'The Dayton Agreement ends the Bosnian War.'},
            {'year': 1911, 'text': 'Roald Amundsen reaches the South Pole.'},
          ]
        }),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'}));
    final events = await Repository.onThisDay(client: client);
    expect(events.map((e) => e.split(' ').first), ['1995', '1911']);
  });
}
