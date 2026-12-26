import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/config/app_config.dart';
import '../../core/theme/app_theme.dart';
import '../../data/providers/app_providers.dart';
import '../../data/providers/auth_provider.dart';
import '../../data/providers/cart_provider.dart';
import '../auth/lazy_login_sheet.dart';
import '../shared/widgets/precision_card.dart';
import 'legal_policy_sheet.dart';

Future<void> showSettingsSheet(BuildContext context, WidgetRef ref) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppColors.surfaceCard,
    builder: (context) => const SettingsSheet(),
  );
}

class SettingsSheet extends ConsumerStatefulWidget {
  const SettingsSheet({super.key});

  @override
  ConsumerState<SettingsSheet> createState() => _SettingsSheetState();
}

class _SettingsSheetState extends ConsumerState<SettingsSheet> {
  bool _isDeleting = false;

  Future<void> _launchExternal(Uri uri, String errorMessage) async {
    final launched = await launchUrl(
      uri,
      mode: LaunchMode.externalApplication,
    );
    if (!launched && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(errorMessage)),
      );
    }
  }

  Future<void> _handleDeleteAccount() async {
    final user = ref.read(authProvider).valueOrNull;
    if (user == null) {
      final action = await showDialog<String>(
        context: context,
        builder: (dialogCtx) => AlertDialog(
          title: const Text('Delete Account'),
          content: const Text(
            'Sign in with your phone number to delete your account immediately in-app, or open our web deletion portal.',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogCtx).pop('cancel'),
              child: const Text('Cancel'),
            ),
            OutlinedButton(
              onPressed: () => Navigator.of(dialogCtx).pop('web'),
              child: const Text('Web Portal'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogCtx).pop('signin'),
              child: const Text('Sign In'),
            ),
          ],
        ),
      );

      if (!mounted) return;
      if (action == 'web') {
        await _launchExternal(
          Uri.parse(AppConfig.legalUrls.deleteAccount),
          'Unable to open account deletion link.',
        );
      } else if (action == 'signin') {
        await showLazyLoginSheet(
          context,
          ref,
          contextTitle: 'Sign In to Delete Account',
        );
      }
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Confirm Account Deletion'),
        content: const Text(
          'This will permanently delete your account, saved addresses, and local session data. Active orders can still be tracked with our support team.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.error,
              foregroundColor: AppColors.onError,
            ),
            onPressed: () => Navigator.of(dialogCtx).pop(true),
            child: const Text('Delete Permanently'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) {
      return;
    }

    setState(() => _isDeleting = true);
    try {
      await ref.read(authProvider.notifier).deleteAccount();
      await ref.read(cartProvider.notifier).clear();
      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Your account and local session have been deleted.'),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to delete account: $e')),
      );
    } finally {
      if (mounted) {
        setState(() => _isDeleting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider).valueOrNull;
    final settings = ref.watch(appSettingsProvider).valueOrNull;
    final theme = Theme.of(context);
    final maxHeight = MediaQuery.sizeOf(context).height * 0.88;

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          const SizedBox(height: AppSpacing.sm),
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: AppColors.outlineVariant,
              borderRadius: BorderRadius.circular(AppRadii.pill),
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
                        'Settings & Legal',
                        style: theme.textTheme.headlineSmall,
                      ),
                      Text(
                        AppConfig.appName,
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  tooltip: 'Close Settings',
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.pageMargin),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  PrecisionCard(
                    child: Row(
                      children: <Widget>[
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: user != null
                                ? AppColors.tertiaryContainer
                                : AppColors.surfaceLow,
                            borderRadius: BorderRadius.circular(AppRadii.card),
                          ),
                          child: Icon(
                            user != null
                                ? Icons.verified_user_outlined
                                : Icons.person_outline,
                            color: user != null
                                ? AppColors.tertiary
                                : AppColors.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                user != null
                                    ? (user.name.isNotEmpty
                                        ? user.name
                                        : 'Signed-In Customer')
                                    : 'Guest Mode',
                                style: theme.textTheme.titleMedium,
                              ),
                              Text(
                                user != null
                                    ? user.phone
                                    : 'Sign in with phone OTP to manage orders',
                                style: theme.textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        if (user == null)
                          FilledButton(
                            onPressed: () => showLazyLoginSheet(
                              context,
                              ref,
                              contextTitle: 'Sign In to Account',
                            ),
                            child: const Text('Sign In'),
                          )
                        else
                          OutlinedButton(
                            onPressed: () async {
                              await ref.read(authProvider.notifier).logout();
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Signed out of your account.'),
                                  ),
                                );
                              }
                            },
                            child: const Text('Sign Out'),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  PrecisionCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'Store Support & Hours',
                          style: theme.textTheme.titleMedium,
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          'Shop Hours: ${settings?.formattedShopHours ?? AppConfig.shopHours}',
                          style: theme.textTheme.bodySmall,
                        ),
                        const SizedBox(height: AppSpacing.md),
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () => _launchExternal(
                                  AppConfig.buildTelUri(),
                                  'Unable to start phone call.',
                                ),
                                icon: const Icon(Icons.call_outlined, size: 18),
                                label: const Text('Call Store'),
                              ),
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            Expanded(
                              child: FilledButton.icon(
                                style: FilledButton.styleFrom(
                                  backgroundColor: AppColors.secondary,
                                  foregroundColor: AppColors.onSecondary,
                                ),
                                onPressed: () => _launchExternal(
                                  AppConfig.buildWhatsAppUri(
                                    message:
                                        'Hello ${AppConfig.appName}, I need support.',
                                  ),
                                  'Unable to open WhatsApp.',
                                ),
                                icon: const Icon(Icons.chat_outlined, size: 18),
                                label: const Text('WhatsApp'),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  PrecisionCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: <Widget>[
                            Expanded(
                              child: Text(
                                'Legal & Consumer Protection',
                                style: theme.textTheme.titleMedium,
                              ),
                            ),
                            TextButton(
                              onPressed: () => showLegalPolicySheet(context),
                              child: const Text('View Policies'),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        _DisclosureLine(
                          label: 'Business Name',
                          value: AppConfig.legalBusinessName,
                        ),
                        _DisclosureLine(
                          label: 'Registered Address',
                          value: AppConfig.registeredAddress,
                        ),
                        _DisclosureLine(
                          label: 'GSTIN',
                          value: AppConfig.gstin,
                        ),
                        _DisclosureLine(
                          label: 'Grievance Officer',
                          value: AppConfig.grievanceOfficerName,
                        ),
                        _DisclosureLine(
                          label: 'Grievance Email',
                          value: AppConfig.grievanceOfficerEmail,
                        ),
                        _DisclosureLine(
                          label: 'Grievance Phone',
                          value: AppConfig.grievanceOfficerPhone,
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Wrap(
                          spacing: AppSpacing.sm,
                          runSpacing: AppSpacing.xs,
                          children: <Widget>[
                            OutlinedButton(
                              onPressed: () => _launchExternal(
                                Uri.parse(AppConfig.legalUrls.privacy),
                                'Unable to open Privacy Policy.',
                              ),
                              child: const Text('Privacy Policy'),
                            ),
                            OutlinedButton(
                              onPressed: () => _launchExternal(
                                Uri.parse(AppConfig.legalUrls.terms),
                                'Unable to open Terms of Service.',
                              ),
                              child: const Text('Terms of Service'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  PrecisionCard(
                    borderColor: AppColors.errorContainer,
                    backgroundColor: AppColors.surfaceCard,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'Account & Data Deletion',
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: AppColors.error,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          'Permanently delete your account profile, saved addresses, and local app data.',
                          style: theme.textTheme.bodySmall,
                        ),
                        const SizedBox(height: AppSpacing.md),
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.error,
                              side: const BorderSide(color: AppColors.error),
                            ),
                            onPressed:
                                _isDeleting ? null : _handleDeleteAccount,
                            icon: _isDeleting
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.delete_forever_outlined),
                            label: Text(
                              _isDeleting
                                  ? 'Deleting Account...'
                                  : 'Delete Account',
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DisclosureLine extends StatelessWidget {
  const _DisclosureLine({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
      child: RichText(
        text: TextSpan(
          style: theme.textTheme.bodySmall,
          children: <InlineSpan>[
            TextSpan(
              text: '$label: ',
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                color: AppColors.onSurface,
              ),
            ),
            TextSpan(text: value),
          ],
        ),
      ),
    );
  }
}
