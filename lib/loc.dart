import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';

Future<Position?> getPos() async {
  try {
    if (!await Geolocator.isLocationServiceEnabled()) return null;
    var p = await Geolocator.checkPermission();
    if (p == LocationPermission.denied) p = await Geolocator.requestPermission();
    if (p == LocationPermission.denied || p == LocationPermission.deniedForever) return null;
    return await Geolocator.getCurrentPosition();
  } catch (_) {
    return null;
  }
}

Future<void> openUri(Uri u) async {
  try {
    await launchUrl(u, mode: LaunchMode.externalApplication);
  } catch (_) {}
}

void dial(String phone) => openUri(Uri(scheme: 'tel', path: phone));
void navigateTo(double lat, double lng) => openUri(Uri.parse('geo:$lat,$lng?q=$lat,$lng'));
