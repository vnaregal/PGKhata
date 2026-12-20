import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme.dart';
import '../../../core/phone.dart';
import '../application/auth_controller.dart';

class OtpScreen extends ConsumerStatefulWidget {
  const OtpScreen({super.key});
  @override
  ConsumerState<OtpScreen> createState() => _OtpScreenState();
}

class _OtpScreenState extends ConsumerState<OtpScreen> {
  final _boxes = List.generate(6, (_) => TextEditingController());
  final _nodes = List.generate(6, (_) => FocusNode());
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => mounted ? setState(() {}) : null);
  }

  @override
  void dispose() {
    _ticker?.cancel();
    for (final c in _boxes) {
      c.dispose();
    }
    for (final n in _nodes) {
      n.dispose();
    }
    super.dispose();
  }

  String get _code => _boxes.map((c) => c.text).join();

  void _onChanged(int i, String v) {
    final digits = v.replaceAll(RegExp(r'\D'), '');
    if (digits.length >= 6) {
      // Paste of the whole code fills all boxes and submits.
      for (var k = 0; k < 6; k++) {
        _boxes[k].text = digits[k];
      }
      _nodes[5].unfocus();
      _verify();
      return;
    }
    if (digits.length > 1) {
      _boxes[i].text = digits.substring(digits.length - 1);
    }
    if (digits.isEmpty && i > 0) _nodes[i - 1].requestFocus(); // backspace goes back
    if (digits.isNotEmpty && i < 5) _nodes[i + 1].requestFocus();
    if (_code.length == 6) _verify();
  }

  void _verify() => ref.read(authControllerProvider.notifier).verifyOtp(_code);

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(authControllerProvider);
    if (s is! AuthCodeSent) {
      return const Scaffold(backgroundColor: Colors.white, body: Center(child: CircularProgressIndicator()));
    }
    final wait = s.resendAvailableAt.difference(DateTime.now()).inSeconds;
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: AppColors.ink,
        leading: BackButton(onPressed: () {
          ref.read(authControllerProvider.notifier).changeNumber();
          context.go('/login');
        }),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(22, 8, 22, 22),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Enter OTP', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            Text('We sent a 6-digit code to ${formatIndianMobile(s.phone10)}.',
                style: const TextStyle(color: AppColors.muted, fontSize: 16, height: 1.45)),
            const SizedBox(height: 24),
            Row(children: [
              for (var i = 0; i < 6; i++) ...[
                if (i > 0) const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _boxes[i],
                    focusNode: _nodes[i],
                    autofocus: i == 0,
                    textAlign: TextAlign.center,
                    keyboardType: TextInputType.number,
                    autofillHints: i == 0 ? const [AutofillHints.oneTimeCode] : null,
                    style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: const InputDecoration(contentPadding: EdgeInsets.symmetric(vertical: 12)),
                    onChanged: (v) => _onChanged(i, v),
                  ),
                ),
              ],
            ]),
            if (s.error != null) ...[
              const SizedBox(height: 8),
              Text(s.error!, style: const TextStyle(color: AppColors.red, fontSize: 13)),
            ],
            const SizedBox(height: 20),
            FilledButton(
              onPressed: s.verifying ? null : _verify,
              child: s.verifying
                  ? const SizedBox(height: 22, width: 22, child: CircularProgressIndicator(strokeWidth: 2.5))
                  : const Text('Verify'),
            ),
            const SizedBox(height: 12),
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              TextButton(
                onPressed: wait > 0 ? null : () => ref.read(authControllerProvider.notifier).resendOtp(),
                child: Text(wait > 0 ? 'Resend in 0:${wait.toString().padLeft(2, '0')}' : 'Resend OTP'),
              ),
              TextButton(
                onPressed: () {
                  ref.read(authControllerProvider.notifier).changeNumber();
                  context.go('/login');
                },
                child: const Text('Change number'),
              ),
            ]),
          ]),
        ),
      ),
    );
  }
}
