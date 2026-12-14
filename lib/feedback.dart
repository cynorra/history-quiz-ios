import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';

/// Short sounds and haptics. The sounds follow the silent switch and mix with music.
class Fx {
  static final _players = <String, AudioPlayer>{};

  static Future<void> _play(String name) async {
    try {
      var player = _players[name];
      if (player == null) {
        player = _players[name] = AudioPlayer();
        await player.setAudioContext(
            AudioContext(iOS: AudioContextIOS(category: AVAudioSessionCategory.ambient)));
      }
      await player.stop();
      await player.play(AssetSource('sounds/$name.wav'));
    } catch (_) {
      // Sound is optional.
    }
  }

  static void click() {
    HapticFeedback.selectionClick();
    _play('click');
  }

  static void correct() {
    HapticFeedback.lightImpact();
    _play('correct');
  }

  static void wrong() {
    HapticFeedback.heavyImpact();
    _play('wrong');
  }

  static void victory() => _play('victory');
}
