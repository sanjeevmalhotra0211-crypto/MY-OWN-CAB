import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'api.dart';
import 'push.dart';
import 'state.dart';
import 'screens/login.dart';
import 'screens/shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await Firebase.initializeApp(
        options: const FirebaseOptions(
            apiKey: String.fromEnvironment('FB_API_KEY'),
            appId: String.fromEnvironment('FB_APP_ID'),
            messagingSenderId: String.fromEnvironment('FB_SENDER_ID'),
            projectId: String.fromEnvironment('FB_PROJECT_ID')));
  } catch (_) {}
  await Push.init();
  await Api.I.init();
  final m = Api.I.prefs.getString('mode');
  if (m != null) AppState.I.mode = m;
  runApp(const MyOwnCab());
}

class MyOwnCab extends StatelessWidget {
  const MyOwnCab({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'My Own Cab',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: kBg,
        colorScheme: ColorScheme.fromSeed(seedColor: kYellow, primary: kInk),
        navigationBarTheme: const NavigationBarThemeData(indicatorColor: kYellow),
        appBarTheme: const AppBarTheme(backgroundColor: kInk, foregroundColor: Colors.white),
        inputDecorationTheme: InputDecorationTheme(
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12))),
      ),
      home: const Boot(),
    );
  }
}

class Boot extends StatefulWidget {
  const Boot({super.key});
  @override
  State<Boot> createState() => _BootState();
}

class _BootState extends State<Boot> {
  bool ready = false;
  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    await Api.I.loadConfig();
    if (Api.I.token != null) await AppState.I.refresh();
    AppState.I.addListener(() {
      if (mounted) setState(() {});
    });
    await Future.delayed(const Duration(milliseconds: 1600));
    if (mounted) setState(() => ready = true);
  }

  @override
  Widget build(BuildContext context) {
    if (!ready) {
      final w = MediaQuery.of(context).size.width;
      return Scaffold(
        body: Container(
          width: double.infinity,
          decoration: const BoxDecoration(
            gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF08080A), Color(0xFF1A160A)]),
          ),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            const Spacer(flex: 5),
            Image.asset('assets/logo_full.png', width: w * 0.9, gaplessPlayback: true,
                errorBuilder: (c, e, s) => const Text('My Own Cab', style: TextStyle(color: kYellow, fontSize: 32, fontWeight: FontWeight.w800))),
            const Spacer(flex: 4),
            const SizedBox(width: 140, child: LinearProgressIndicator(color: kYellow, backgroundColor: Color(0xFF3A3626), minHeight: 5)),
            const SizedBox(height: 14),
            const Text('v1.0.0', style: TextStyle(color: Colors.white54, fontSize: 12)),
            const SizedBox(height: 40),
          ]),
        ),
      );
    }
    return AppState.I.loggedIn ? const Shell() : const LoginScreen();
  }
}
