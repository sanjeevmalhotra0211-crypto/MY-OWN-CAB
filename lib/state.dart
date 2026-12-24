import 'package:flutter/material.dart';
import 'api.dart';

const kInk = Color(0xFF111113);
const kYellow = Color(0xFFFFC20E);
const kBg = Color(0xFFF5F6F8);
const kGrey = Color(0xFF5B6577);

double numOf(dynamic v) => v is num ? v.toDouble() : double.tryParse('$v') ?? 0;
int idOf(dynamic v) => v is num ? v.toInt() : (int.tryParse('$v') ?? 0);

class AppState extends ChangeNotifier {
  static final AppState I = AppState._();
  AppState._();
  Map<String, dynamic>? user;
  Map<String, dynamic>? driver;
  String mode = 'passenger';

  bool get loggedIn => user != null;
  bool get driverApproved => driver != null && driver!['status'] == 'approved';
  double get userWallet => numOf(user?['wallet']);
  double get driverWallet => numOf(driver?['wallet']);

  void apply(Map<String, dynamic> m) {
    user = m['user'] as Map<String, dynamic>?;
    driver = m['driver'] as Map<String, dynamic>?;
    notifyListeners();
  }

  Future<void> refresh() async {
    try {
      apply(await Api.I.get('me'));
    } on ApiError catch (e) {
      if (e.code == 401) await logout();
    } catch (_) {}
  }

  void setMode(String m) {
    mode = m;
    Api.I.prefs.setString('mode', m);
    notifyListeners();
  }

  Future<void> logout() async {
    await Api.I.setToken(null);
    user = null;
    driver = null;
    notifyListeners();
  }
}

void toast(BuildContext c, String m) =>
    ScaffoldMessenger.of(c).showSnackBar(SnackBar(content: Text(m)));

ButtonStyle yellowBtn() => ElevatedButton.styleFrom(
    backgroundColor: kYellow,
    foregroundColor: kInk,
    minimumSize: const Size.fromHeight(54),
    textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)));
