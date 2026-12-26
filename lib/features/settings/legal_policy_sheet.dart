import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/config/app_config.dart';
import '../../core/theme/app_theme.dart';
import '../shared/widgets/precision_card.dart';

Future<void> showLegalPolicySheet(
  BuildContext context, {
  String initialTab = 'returns',
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppColors.surfaceCard,
    builder: (context) => LegalPolicySheet(initialTab: initialTab),
  );
}

class LegalPolicySheet extends StatefulWidget {
  const LegalPolicySheet({
    super.key,
    this.initialTab = 'returns',
  });

  final String initialTab;

  @override
  State<LegalPolicySheet> createState() => _LegalPolicySheetState();
}

class _LegalPolicySheetState extends State<LegalPolicySheet> {
  static const List<({String key, String label})> _tabs =
      <({String key, String label})>[
    (key: 'returns', label: 'Returns'),
    (key: 'warranty', label: 'Warranty'),
    (key: 'privacy', label: 'Privacy'),
    (key: 'terms', label: 'Terms'),
  ];

  late String _activeTab;

  @override
  void initState() {
    super.initState();
    final validKeys = _tabs.map((e) => e.key).toSet();
    _activeTab = validKeys.contains(widget.initialTab)
        ? widget.initialTab
        : 'returns';
  }

  Future<void> _openExternalUrl(String url) async {
    final uri = Uri.parse(url);
    final launched = await launchUrl(
      uri,
      mode: LaunchMode.externalApplication,
    );
    if (!launched && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Unable to open policy link.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final maxHeight = MediaQuery.sizeOf(context).height * 0.85;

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
                        'Legal & Store Policies',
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
                  tooltip: 'Close Policies',
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.pageMargin,
              vertical: AppSpacing.md,
            ),
            child: Row(
              children: _tabs.map((tab) {
                final selected = _activeTab == tab.key;
                return Padding(
                  padding: const EdgeInsets.only(right: AppSpacing.sm),
                  child: ChoiceChip(
                    label: Text(tab.label),
                    selected: selected,
                    showCheckmark: false,
                    materialTapTargetSize: MaterialTapTargetSize.padded,
                    labelStyle: theme.textTheme.labelMedium?.copyWith(
                      color: selected
                          ? AppColors.onSecondary
                          : AppColors.onSurface,
                    ),
                    selectedColor: AppColors.secondary,
                    backgroundColor: AppColors.surfaceCard,
                    onSelected: (_) {
                      setState(() => _activeTab = tab.key);
                    },
                  ),
                );
              }).toList(growable: false),
            ),
          ),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.pageMargin,
                0,
                AppSpacing.pageMargin,
                AppSpacing.lg,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  _buildPolicyBody(theme),
                  const SizedBox(height: AppSpacing.lg),
                  _ConsumerProtectionCard(
                    onOpenPrivacy: () =>
                        _openExternalUrl(AppConfig.legalUrls.privacy),
                    onOpenTerms: () =>
                        _openExternalUrl(AppConfig.legalUrls.terms),
                    onOpenDeletePortal: () =>
                        _openExternalUrl(AppConfig.legalUrls.deleteAccount),
                  ),
                ],
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.all(AppSpacing.pageMargin),
            decoration: const BoxDecoration(
              color: AppColors.surfaceCard,
              border: Border(top: BorderSide(color: AppColors.outlineVariant)),
            ),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.secondary,
                  foregroundColor: AppColors.onSecondary,
                ),
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Done'),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPolicyBody(ThemeData theme) {
    switch (_activeTab) {
      case 'warranty':
        return _PolicySection(
          title: 'Hardware & Home-Repair Warranty',
          paragraphs: <String>[
            'All electronics sold by ${AppConfig.appName} include official manufacturer or seller warranty as specified on each product page (with GST Tax Invoice and serial/IMEI record).',
            'On-site and bench repair services carry a 90-day service warranty covering the specific component replaced or reworked.',
            'Physical impact, unauthorized third-party tampering, or liquid damage after repair is excluded from warranty coverage.',
          ],
        );
      case 'privacy':
        return _PolicySection(
          title: 'Privacy & Data Handling',
          paragraphs: <String>[
            '${AppConfig.appName} collects your mobile number, delivery address, order history, and optional payment/device photos strictly to fulfill product deliveries, GST invoicing, and repair bookings.',
            'UPI token advance payments (${AppConfig.tokenAdvanceAmount} INR) are initiated through your chosen UPI app; we never store UPI PINs, bank credentials, or card numbers.',
            'You can permanently delete your account and personal records anytime from Settings -> Delete Account or via our web deletion portal.',
          ],
        );
      case 'terms':
        return _PolicySection(
          title: 'Terms of Sale & Service',
          paragraphs: <String>[
            'All product prices are inclusive of applicable GST in Indian Rupees (INR).',
            'Orders use a ₹${AppConfig.tokenAdvanceAmount} UPI token advance (adjusted in the final bill) with the remaining balance payable via Cash/UPI on Delivery after verification.',
            'Our verification desk confirms orders and repair slots during shop hours (${AppConfig.shopHours}). Orders placed after hours are confirmed the next business morning.',
          ],
        );
      case 'returns':
      default:
        return _PolicySection(
          title: '7-Day Replacement & Returns',
          paragraphs: <String>[
            'Defective, damaged-on-arrival (DOA), or mismatched electronics are eligible for free replacement or pickup within 7 days of delivery when accompanied by original packaging and GST invoice.',
            'Token advance refunds for cancelled or unserviceable orders are processed back to the source UPI ID within 3–5 business days.',
            'For immediate help, contact support at ${AppConfig.supportPhone}.',
          ],
        );
    }
  }
}

class _PolicySection extends StatelessWidget {
  const _PolicySection({
    required this.title,
    required this.paragraphs,
  });

  final String title;
  final List<String> paragraphs;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return PrecisionCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(title, style: theme.textTheme.titleMedium),
          const SizedBox(height: AppSpacing.sm),
          for (var i = 0; i < paragraphs.length; i++) ...<Widget>[
            Text(
              paragraphs[i],
              style: theme.textTheme.bodyMedium?.copyWith(
                color: AppColors.onSurfaceVariant,
              ),
            ),
            if (i < paragraphs.length - 1)
              const SizedBox(height: AppSpacing.sm),
          ],
        ],
      ),
    );
  }
}

class _ConsumerProtectionCard extends StatelessWidget {
  const _ConsumerProtectionCard({
    required this.onOpenPrivacy,
    required this.onOpenTerms,
    required this.onOpenDeletePortal,
  });

  final VoidCallback onOpenPrivacy;
  final VoidCallback onOpenTerms;
  final VoidCallback onOpenDeletePortal;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return PrecisionCard(
      backgroundColor: AppColors.surfaceLow,
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'Consumer Protection (E-Commerce) Rules, 2020',
            style: theme.textTheme.titleSmall,
          ),
          const SizedBox(height: AppSpacing.sm),
          _InfoRow(label: 'Legal Entity', value: AppConfig.legalBusinessName),
          _InfoRow(label: 'Address', value: AppConfig.registeredAddress),
          _InfoRow(label: 'GSTIN', value: AppConfig.gstin),
          _InfoRow(
            label: 'Grievance Officer',
            value: AppConfig.grievanceOfficerName,
          ),
          _InfoRow(
            label: 'Grievance Email',
            value: AppConfig.grievanceOfficerEmail,
          ),
          _InfoRow(
            label: 'Grievance Phone',
            value: AppConfig.grievanceOfficerPhone,
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            children: <Widget>[
              OutlinedButton.icon(
                onPressed: onOpenPrivacy,
                icon: const Icon(Icons.open_in_new, size: 16),
                label: const Text('Privacy URL'),
              ),
              OutlinedButton.icon(
                onPressed: onOpenTerms,
                icon: const Icon(Icons.open_in_new, size: 16),
                label: const Text('Terms URL'),
              ),
              OutlinedButton.icon(
                onPressed: onOpenDeletePortal,
                icon: const Icon(Icons.open_in_new, size: 16),
                label: const Text('Delete Data URL'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(
            width: 118,
            child: Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: theme.textTheme.bodySmall?.copyWith(
                color: AppColors.onSurface,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
