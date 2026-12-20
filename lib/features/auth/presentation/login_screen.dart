import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme.dart';
import '../application/auth_controller.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});
  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  late final TextEditingController _phone;

  @override
  void initState() {
    super.initState();
    final s = ref.read(authControllerProvider);
    _phone = TextEditingController(text: s is AuthIdle ? s.phone10 : '');
  }

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  void _submit() => ref.read(authControllerProvider.notifier).sendOtp(_phone.text);

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(authControllerProvider);
    ref.listen(authControllerProvider, (prev, next) {
      if (next is AuthCodeSent && prev is! AuthCodeSent) context.go('/login/otp');
    });
    final sending = s is AuthSending;
    final error = s is AuthIdle ? s.error : null;
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(22, 28, 22, 22),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const _Logo(),
            const Text('PG Khata', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            const Text('Rooms, tenants and rent for your PG, in one place. Log in with your mobile number.',
                style: TextStyle(color: AppColors.muted, height: 1.45, fontSize: 16)),
            const SizedBox(height: 28),
            TextField(
              controller: _phone,
              autofocus: true,
              keyboardType: TextInputType.phone,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _submit(),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9+ \-]')),
                LengthLimitingTextInputFormatter(16)
              ],
              style: const TextStyle(fontSize: 18, letterSpacing: 1),
              decoration: InputDecoration(
                labelText: 'Mobile number',
                prefixText: '+91  ',
                errorText: error,
                errorMaxLines: 3,
              ),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: sending ? null : _submit,
              child: sending
                  ? const SizedBox(height: 22, width: 22, child: CircularProgressIndicator(strokeWidth: 2.5))
                  : const Text('Send OTP'),
            ),
            const SizedBox(height: 16),
            const Text('We\'ll send a 6-digit code by SMS.', style: TextStyle(color: AppColors.muted, fontSize: 13)),
          ]),
        ),
      ),
    );
  }
}

class _Logo extends StatelessWidget {
  const _Logo();
  @override
  Widget build(BuildContext context) => Container(
        width: 72,
        height: 72,
        margin: const EdgeInsets.only(top: 20, bottom: 16),
        decoration: BoxDecoration(color: AppColors.brand, borderRadius: BorderRadius.circular(20)),
        child: const Icon(Icons.menu_book_rounded, color: Colors.white, size: 38),
      );
}
