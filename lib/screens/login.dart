import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../api.dart';
import '../state.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final phone = TextEditingController();
  final otp = TextEditingController();
  String? verificationId;
  bool busy = false;
  String role = AppState.I.mode;

  Future<void> _finish(PhoneAuthCredential cred) async {
    try {
      final uc = await FirebaseAuth.instance.signInWithCredential(cred);
      final idToken = await uc.user!.getIdToken();
      final r = await Api.I.post('auth/login', {'id_token': idToken});
      await Api.I.setToken(r['token'] as String);
      AppState.I.setMode(role);
      AppState.I.apply(r);
    } on ApiError catch (e) {
      if (mounted) toast(context, e.message);
    } on FirebaseAuthException catch (e) {
      if (mounted) toast(context, e.message ?? 'OTP failed');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> sendOtp() async {
    final n = phone.text.replaceAll(RegExp(r'\D'), '');
    if (n.length != 10) {
      toast(context, 'Enter a valid 10-digit mobile number');
      return;
    }
    setState(() => busy = true);
    await FirebaseAuth.instance.verifyPhoneNumber(
      phoneNumber: '+91$n',
      timeout: const Duration(seconds: 60),
      verificationCompleted: (c) => _finish(c),
      verificationFailed: (e) {
        if (mounted) {
          setState(() => busy = false);
          toast(context, e.message ?? 'Could not send OTP');
        }
      },
      codeSent: (id, _) {
        if (mounted) {
          setState(() {
            verificationId = id;
            busy = false;
          });
        }
      },
      codeAutoRetrievalTimeout: (id) => verificationId = id,
    );
  }

  Future<void> verify() async {
    if (otp.text.trim().length != 6 || verificationId == null) {
      toast(context, 'Enter the 6-digit OTP');
      return;
    }
    setState(() => busy = true);
    await _finish(PhoneAuthProvider.credential(verificationId: verificationId!, smsCode: otp.text.trim()));
  }

  Widget _seg(String v, String label) {
    final on = role == v;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => role = v),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 13),
          decoration: BoxDecoration(color: on ? kInk : Colors.transparent, borderRadius: BorderRadius.circular(11)),
          child: Text(label,
              textAlign: TextAlign.center,
              style: TextStyle(fontWeight: FontWeight.w700, color: on ? Colors.white : kGrey)),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final otpStage = verificationId != null;
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.all(24), children: [
          const SizedBox(height: 24),
          Align(
              alignment: Alignment.centerLeft,
              child: Image.asset('assets/pin.png', height: 72, errorBuilder: (c, e, s) => const Icon(Icons.local_taxi, color: kInk, size: 40))),
          const SizedBox(height: 20),
          const Text('Login with mobile', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: kInk)),
          const SizedBox(height: 6),
          const Text('Free OTP verification, no password needed.', style: TextStyle(color: kGrey)),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(color: kBg, borderRadius: BorderRadius.circular(14)),
            child: Row(children: [_seg('passenger', 'Passenger'), _seg('driver', 'Driver')]),
          ),
          const SizedBox(height: 20),
          TextField(
              controller: phone,
              enabled: !otpStage,
              keyboardType: TextInputType.phone,
              maxLength: 10,
              decoration: const InputDecoration(prefixText: '+91  ', labelText: 'Mobile number', counterText: '')),
          if (otpStage) ...[
            const SizedBox(height: 14),
            TextField(
                controller: otp,
                keyboardType: TextInputType.number,
                maxLength: 6,
                decoration: const InputDecoration(labelText: 'Enter 6-digit OTP', counterText: '')),
          ],
          const SizedBox(height: 22),
          ElevatedButton(
              style: yellowBtn(),
              onPressed: busy ? null : (otpStage ? verify : sendOtp),
              child: busy
                  ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5))
                  : Text(otpStage ? 'Verify & Continue' : 'Send OTP')),
          if (otpStage)
            TextButton(
                onPressed: () => setState(() {
                      verificationId = null;
                      otp.clear();
                    }),
                child: const Text('Change number')),
        ]),
      ),
    );
  }
}
