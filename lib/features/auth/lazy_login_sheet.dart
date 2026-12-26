import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../data/providers/auth_provider.dart';
import '../../data/services/cms_api_client.dart';
import '../settings/legal_policy_sheet.dart';

Future<bool> showLazyLoginSheet(
  BuildContext context,
  WidgetRef ref, {
  String contextTitle = 'Quick Phone Sign In',
  String? contextAmountText,
}) async {
  final result = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppColors.surfaceCard,
    builder: (context) => LazyLoginSheet(
      contextTitle: contextTitle,
      contextAmountText: contextAmountText,
    ),
  );
  return result ?? false;
}

class LazyLoginSheet extends ConsumerStatefulWidget {
  const LazyLoginSheet({
    super.key,
    this.contextTitle = 'Quick Phone Sign In',
    this.contextAmountText,
  });

  final String contextTitle;
  final String? contextAmountText;

  @override
  ConsumerState<LazyLoginSheet> createState() => _LazyLoginSheetState();
}

class _LazyLoginSheetState extends ConsumerState<LazyLoginSheet> {
  final _phoneController = TextEditingController();
  final _otpController = TextEditingController();

  bool _otpSent = false;
  bool _isSending = false;
  bool _isVerifying = false;
  String? _errorText;
  int _resendSeconds = 0;
  Timer? _resendTimer;

  @override
  void dispose() {
    _resendTimer?.cancel();
    _phoneController.dispose();
    _otpController.dispose();
    super.dispose();
  }

  void _startResendTimer() {
    _resendTimer?.cancel();
    setState(() => _resendSeconds = 30);
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_resendSeconds <= 1) {
        timer.cancel();
        setState(() => _resendSeconds = 0);
      } else {
        setState(() => _resendSeconds--);
      }
    });
  }

  Future<void> _handleSendOtp() async {
    final rawPhone = _phoneController.text.trim();
    if (!Formatters.isValidIndianPhone(rawPhone)) {
      setState(() {
        _errorText = 'Enter a valid 10-digit Indian mobile number.';
      });
      return;
    }

    setState(() {
      _isSending = true;
      _errorText = null;
    });

    try {
      await ref.read(authProvider.notifier).sendOtp(rawPhone);
      if (!mounted) return;
      setState(() {
        _otpSent = true;
      });
      _startResendTimer();
    } on CmsApiException catch (e) {
      if (!mounted) return;
      setState(() => _errorText = e.message);
    } catch (e) {
      if (!mounted) return;
      setState(() => _errorText = 'Could not send OTP: $e');
    } finally {
      if (mounted) {
        setState(() => _isSending = false);
      }
    }
  }

  Future<void> _handleVerifyOtp() async {
    final rawPhone = _phoneController.text.trim();
    final otp = _otpController.text.trim();

    if (!Formatters.isValidIndianPhone(rawPhone)) {
      setState(() {
        _errorText = 'Enter a valid 10-digit Indian mobile number.';
      });
      return;
    }
    if (!RegExp(r'^\d{6}$').hasMatch(otp)) {
      setState(() {
        _errorText = 'Enter the 6-digit OTP sent to your phone.';
      });
      return;
    }

    setState(() {
      _isVerifying = true;
      _errorText = null;
    });

    try {
      await ref.read(authProvider.notifier).verifyOtp(rawPhone, otp);
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on CmsApiException catch (e) {
      if (!mounted) return;
      setState(() => _errorText = e.message);
    } catch (e) {
      if (!mounted) return;
      setState(() => _errorText = 'OTP verification failed: $e');
    } finally {
      if (mounted) {
        setState(() => _isVerifying = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            const SizedBox(height: AppSpacing.sm),
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.outlineVariant,
                  borderRadius: BorderRadius.circular(AppRadii.pill),
                ),
              ),
            ),
            if (widget.contextAmountText != null)
              Container(
                margin: const EdgeInsets.fromLTRB(
                  AppSpacing.pageMargin,
                  AppSpacing.md,
                  AppSpacing.pageMargin,
                  0,
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.sm,
                ),
                decoration: BoxDecoration(
                  color: AppColors.secondary,
                  borderRadius: BorderRadius.circular(AppRadii.card),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    Text(
                      widget.contextTitle,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: AppColors.onSecondary,
                      ),
                    ),
                    Text(
                      widget.contextAmountText!,
                      style: AppTheme.monoStyle(
                        fontSize: 13,
                        color: AppColors.onSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.pageMargin,
                AppSpacing.md,
                AppSpacing.sm,
                AppSpacing.md,
              ),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'Quick Sign In',
                          style: theme.textTheme.headlineSmall,
                        ),
                        Text(
                          'Verify your +91 mobile number via 6-digit OTP',
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(false),
                    tooltip: 'Close Sign In',
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.pageMargin),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text(
                    'Mobile Number',
                    style: theme.textTheme.titleSmall,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Container(
                        height: 48,
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.md,
                        ),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: AppColors.surfaceLow,
                          borderRadius: BorderRadius.circular(AppRadii.card),
                          border: Border.all(color: AppColors.outlineVariant),
                        ),
                        child: Text(
                          '+91',
                          style: AppTheme.monoStyle(
                            fontSize: 14,
                            lineHeight: 18,
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: TextField(
                          key: const Key('lazy_login_phone_field'),
                          controller: _phoneController,
                          keyboardType: TextInputType.phone,
                          autofillHints: const <String>[
                            AutofillHints.telephoneNumberNational,
                          ],
                          inputFormatters: <TextInputFormatter>[
                            FilteringTextInputFormatter.digitsOnly,
                            LengthLimitingTextInputFormatter(10),
                          ],
                          style: AppTheme.monoStyle(
                            fontSize: 14,
                            lineHeight: 18,
                          ),
                          decoration: const InputDecoration(
                            hintText: '10-digit mobile',
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      FilledButton(
                        key: const Key('lazy_login_send_otp_btn'),
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.secondary,
                          foregroundColor: AppColors.onSecondary,
                        ),
                        onPressed:
                            (_isSending || _resendSeconds > 0) ? null : _handleSendOtp,
                        child: _isSending
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: AppColors.onSecondary,
                                ),
                              )
                            : Text(
                                _resendSeconds > 0
                                    ? '${_resendSeconds}s'
                                    : (_otpSent ? 'Resend' : 'Send OTP'),
                              ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      Text(
                        'Enter 6-Digit OTP',
                        style: theme.textTheme.titleSmall,
                      ),
                      if (_otpSent)
                        Text(
                          _resendSeconds > 0
                              ? 'Resend in ${_resendSeconds}s'
                              : 'OTP Sent',
                          style: AppTheme.monoStyle(
                            fontSize: 12,
                            color: AppColors.tertiary,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  TextField(
                    key: const Key('lazy_login_otp_field'),
                    controller: _otpController,
                    keyboardType: TextInputType.number,
                    autofillHints: const <String>[AutofillHints.oneTimeCode],
                    inputFormatters: <TextInputFormatter>[
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(6),
                    ],
                    textAlign: TextAlign.center,
                    style: AppTheme.monoStyle(
                      fontSize: 18,
                      lineHeight: 24,
                    ).copyWith(letterSpacing: 6),
                    decoration: const InputDecoration(
                      hintText: '••••••',
                    ),
                  ),
                  if (_errorText != null) ...<Widget>[
                    const SizedBox(height: AppSpacing.md),
                    Container(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      decoration: BoxDecoration(
                        color: AppColors.errorContainer,
                        borderRadius: BorderRadius.circular(AppRadii.card),
                        border: Border.all(color: AppColors.error),
                      ),
                      child: Text(
                        _errorText!,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: AppColors.onErrorContainer,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.lg),
                  FilledButton.icon(
                    key: const Key('lazy_login_verify_btn'),
                    onPressed: _isVerifying ? null : _handleVerifyOtp,
                    icon: _isVerifying
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppColors.onPrimary,
                            ),
                          )
                        : const Icon(Icons.arrow_forward),
                    label: Text(
                      _isVerifying ? 'Verifying...' : 'Verify & Continue',
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Center(
                    child: TextButton(
                      onPressed: () => showLegalPolicySheet(
                        context,
                        initialTab: 'privacy',
                      ),
                      child: const Text(
                        'By continuing, you agree to Terms & Privacy Policy',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
