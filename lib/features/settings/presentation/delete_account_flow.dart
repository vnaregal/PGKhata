import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/theme.dart';
import '../../../core/failure_mapper.dart';
import '../../../core/phone.dart';
import '../../../core/result.dart';
import '../../../core/widgets/common.dart';
import '../../auth/data/auth_repository.dart';
import '../application/account_controller.dart';

/// LLD 13.10: type DELETE → internet check → fresh OTP → delete data → delete user.
Future<void> startDeleteAccount(BuildContext context, WidgetRef ref) async {
  final typed = await showAppSheet<bool>(context, (_) => const _TypeDeleteSheet());
  if (typed != true || !context.mounted) return;
  final account = ref.read(accountControllerProvider);
  if (!await account.hasInternet()) {
    if (context.mounted) showSnack(context, 'Deleting your account needs internet. Connect and try again.');
    return;
  }
  if (!context.mounted) return;
  await showAppSheet<void>(context, (_) => const _ReauthAndDeleteSheet());
}

class _TypeDeleteSheet extends StatefulWidget {
  const _TypeDeleteSheet();
  @override
  State<_TypeDeleteSheet> createState() => _TypeDeleteSheetState();
}

class _TypeDeleteSheetState extends State<_TypeDeleteSheet> {
  final _c = TextEditingController();
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SheetScaffold(
        title: 'Delete account and all data?',
        lead: 'All rooms, tenants and payments will be deleted permanently. This cannot be undone. '
            'Type DELETE to continue.',
        children: [
          TextField(
            controller: _c,
            textCapitalization: TextCapitalization.characters,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(hintText: 'DELETE'),
          ),
          const SizedBox(height: 16),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.red),
            onPressed: _c.text.trim() == 'DELETE' ? () => Navigator.pop(context, true) : null,
            child: const Text('Continue'),
          ),
        ],
      );
}

class _ReauthAndDeleteSheet extends ConsumerStatefulWidget {
  const _ReauthAndDeleteSheet();
  @override
  ConsumerState<_ReauthAndDeleteSheet> createState() => _ReauthAndDeleteSheetState();
}

class _ReauthAndDeleteSheetState extends ConsumerState<_ReauthAndDeleteSheet> {
  final _otp = TextEditingController();
  String? _verificationId;
  String? _error;
  String? _progress;
  bool _busy = false;

  String get _phone10 => normalizeIndianMobile(ref.read(authRepositoryProvider).currentUser?.phoneNumber ?? '') ?? '';

  @override
  void initState() {
    super.initState();
    _send();
  }

  @override
  void dispose() {
    _otp.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final r = await ref.read(authRepositoryProvider).sendOtp(_phone10);
      if (!mounted) return;
      switch (r) {
        case AutoVerified():
          await _deleteAll();
        case CodeSent(:final verificationId):
          setState(() {
            _verificationId = verificationId;
            _busy = false;
          });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = mapFailure(e).message;
        });
      }
    }
  }

  Future<void> _verify() async {
    final id = _verificationId;
    if (id == null || _otp.text.length != 6) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(authRepositoryProvider).verifyOtp(id, _otp.text);
      await _deleteAll();
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = mapFailure(e).message;
        });
      }
    }
  }

  Future<void> _deleteAll() async {
    setState(() {
      _busy = true;
      _progress = 'Deleting…';
    });
    final messenger = ScaffoldMessenger.of(context);
    final r = await ref.read(accountControllerProvider).deleteAllData(
          onProgress: (n) => mounted ? setState(() => _progress = 'Deleting… $n items removed') : null,
        );
    switch (r) {
      case Ok():
        messenger.showSnackBar(const SnackBar(content: Text('Your account and data were deleted.')));
        if (mounted) Navigator.pop(context);
      case Fail():
        if (mounted) {
          setState(() {
            _busy = false;
            _progress = null;
            _error = 'Deletion stopped. Your remaining data is safe. Try again.';
          });
        }
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: !_busy,
        child: SheetScaffold(
          title: 'Confirm with OTP',
          lead: 'We sent a code to ${formatIndianMobile(_phone10)} to confirm it\'s you.',
          children: [
            if (_progress != null) ...[
              const LinearProgressIndicator(),
              const SizedBox(height: 10),
              Text(_progress!, textAlign: TextAlign.center),
            ] else ...[
              TextField(
                controller: _otp,
                enabled: !_busy && _verificationId != null,
                keyboardType: TextInputType.number,
                autofillHints: const [AutofillHints.oneTimeCode],
                inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
                decoration: InputDecoration(labelText: '6-digit OTP', errorText: _error, errorMaxLines: 3),
              ),
              const SizedBox(height: 16),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: AppColors.red),
                onPressed: _busy || _verificationId == null ? null : _verify,
                child: const Text('Delete everything'),
              ),
              TextButton(onPressed: _busy ? null : _send, child: const Text('Resend OTP')),
            ],
          ],
        ),
      );
}
