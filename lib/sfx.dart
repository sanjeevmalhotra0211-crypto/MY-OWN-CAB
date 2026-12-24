import 'package:audioplayers/audioplayers.dart';

class Sfx {
  static final AudioPlayer _one = AudioPlayer();
  static final AudioPlayer _loop = AudioPlayer();

  static Future<void> play(String name) async {
    try {
      await _one.stop();
      await _one.play(AssetSource('sounds/$name.wav'));
    } catch (_) {}
  }

  static Future<void> startBell() async {
    try {
      await _loop.setReleaseMode(ReleaseMode.loop);
      await _loop.play(AssetSource('sounds/ride_bell.wav'));
    } catch (_) {}
  }

  static Future<void> stopBell() async {
    try {
      await _loop.stop();
    } catch (_) {}
  }
}
