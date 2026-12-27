import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

import '../../core/config/app_config.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/app_settings.dart';
import '../../data/models/service_booking.dart';
import '../../data/providers/app_providers.dart';
import '../../data/providers/auth_provider.dart';
import '../../data/providers/orders_provider.dart';
import '../../data/services/image_compression_service.dart';
import '../auth/lazy_login_sheet.dart';
import '../checkout/order_confirmation_view.dart';
import '../shared/widgets/precision_card.dart';

class ServicesScreen extends ConsumerStatefulWidget {
  const ServicesScreen({super.key});

  @override
  ConsumerState<ServicesScreen> createState() => _ServicesScreenState();
}

class _ServicesScreenState extends ConsumerState<ServicesScreen> {
  static const List<({String label, String fullName, IconData icon})> _devices =
      <({String label, String fullName, IconData icon})>[
    (label: 'AC', fullName: 'Split / Window AC', icon: Icons.ac_unit),
    (label: 'TV', fullName: '4K / LED / OLED TV', icon: Icons.tv),
    (label: 'Fridge', fullName: 'Refrigerator', icon: Icons.kitchen),
    (label: 'Laptop', fullName: 'Laptop / Desktop', icon: Icons.laptop_mac),
    (
      label: 'Washer',
      fullName: 'Washing Machine',
      icon: Icons.local_laundry_service,
    ),
    (label: 'Microwave', fullName: 'Microwave / Oven', icon: Icons.microwave),
  ];

  static const List<String> _commonIssues = <String>[
    'Not Cooling / Heating',
    "Won't Power On",
    'Display / No Picture',
    'Unusual Noise / Leak',
    'Port / Board Repair',
  ];

  static const List<String> _timeSlots = <String>[
    '10:00 AM - 1:00 PM',
    '1:00 PM - 4:00 PM',
    '4:00 PM - 7:00 PM',
  ];

  final _formKey = GlobalKey<FormState>();
  final _noteController = TextEditingController();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _addressController = TextEditingController();
  final _pincodeController = TextEditingController();

  String _selectedDevice = _devices.first.fullName;
  final Set<String> _selectedIssues = <String>{_commonIssues.first};
  int _selectedDayOffset = 0;
  String _selectedSlot = _timeSlots.first;

  CompressedImageResult? _devicePhoto;
  bool _isCompressing = false;
  bool _isSubmitting = false;
  bool _prefilledFromAuth = false;
  ServiceBooking? _submittedBooking;

  @override
  void initState() {
    super.initState();
    _prefillFromUser();
  }

  @override
  void dispose() {
    _noteController.dispose();
    _nameController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    _pincodeController.dispose();
    super.dispose();
  }

  void _prefillFromUser() {
    final user = ref.read(authProvider).valueOrNull;
    if (user == null || _prefilledFromAuth) return;
    _prefilledFromAuth = true;
    final defaultAddr = user.defaultAddress;
    if (_nameController.text.isEmpty) {
      _nameController.text = defaultAddr?.recipientName.isNotEmpty == true
          ? defaultAddr!.recipientName
          : user.name;
    }
    if (_phoneController.text.isEmpty) {
      final ten = Formatters.normalizeTenDigitPhone(
        defaultAddr?.phone.isNotEmpty == true ? defaultAddr!.phone : user.phone,
      );
      if (ten.length == 10) {
        _phoneController.text = ten;
      }
    }
    if (_addressController.text.isEmpty && defaultAddr != null) {
      _addressController.text = defaultAddr.addressLine;
    }
    if (_pincodeController.text.isEmpty && defaultAddr != null) {
      _pincodeController.text = defaultAddr.pincode;
    }
  }

  Future<void> _pickPhoto(ImageSource source) async {
    setState(() => _isCompressing = true);
    try {
      final compressor = ref.read(imageCompressionServiceProvider);
      final result = await compressor.pickAndCompress(source: source);
      if (!mounted) return;
      if (result != null) {
        setState(() => _devicePhoto = result);
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not attach photo: $e')),
      );
    } finally {
      if (mounted) {
        setState(() => _isCompressing = false);
      }
    }
  }

  Future<void> _showPhotoSourcePicker() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      useSafeArea: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Choose from Gallery'),
              onTap: () => Navigator.of(ctx).pop(ImageSource.gallery),
            ),
            ListTile(
              leading: const Icon(Icons.camera_alt_outlined),
              title: const Text('Take a Photo'),
              onTap: () => Navigator.of(ctx).pop(ImageSource.camera),
            ),
          ],
        ),
      ),
    );
    if (source != null && mounted) {
      await _pickPhoto(source);
    }
  }

  Future<void> _handleSubmitBooking() async {
    var user = ref.read(authProvider).valueOrNull;
    if (user == null) {
      final ok = await showLazyLoginSheet(
        context,
        ref,
        contextTitle: 'Book Technician',
        contextAmountText: Formatters.inr(AppConfig.defaultVisitingCharge),
      );
      if (!ok || !mounted) {
        return;
      }
      user = ref.read(authProvider).valueOrNull;
      if (user == null) return;
      _prefillFromUser();
    }

    if (!_formKey.currentState!.validate()) {
      return;
    }
    if (_selectedIssues.isEmpty && _noteController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Select at least one issue or enter a technician note.'),
        ),
      );
      return;
    }

    final date = DateTime.now().add(Duration(days: _selectedDayOffset));
    final dayLabel = DateFormat('EEE, dd MMM').format(date);
    final preferredSlot = '$dayLabel · $_selectedSlot';

    final issueParts = <String>[
      ..._selectedIssues,
      if (_noteController.text.trim().isNotEmpty) _noteController.text.trim(),
    ];

    setState(() => _isSubmitting = true);
    try {
      final booking = await ref.read(ordersProvider.notifier).submitBooking(
            customerName: _nameController.text.trim(),
            phone: _phoneController.text.trim().isNotEmpty
                ? _phoneController.text.trim()
                : user.phone,
            address: _addressController.text.trim(),
            pincode: _pincodeController.text.trim(),
            deviceType: _selectedDevice,
            issueDescription: issueParts.join(' — '),
            preferredSlot: preferredSlot,
            visitingCharge: AppConfig.defaultVisitingCharge.toDouble(),
            devicePhoto: _devicePhoto,
          );
      if (!mounted) return;
      setState(() => _submittedBooking = booking);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not submit booking: $e')),
      );
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  void _resetForm() {
    setState(() {
      _submittedBooking = null;
      _devicePhoto = null;
      _noteController.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final settings =
        ref.watch(appSettingsProvider).valueOrNull ?? AppSettings.defaults();
    ref.listen(authProvider, (_, next) {
      if (next.valueOrNull != null) {
        _prefillFromUser();
      }
    });
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const Text('Home Repair'),
            Text(
              'Same-day certified technicians',
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
        actions: const <Widget>[
          Padding(
            padding: EdgeInsets.only(right: AppSpacing.pageMargin),
            child: Center(
              child: PrecisionBadge(
                label: '90-DAY WARRANTY',
                backgroundColor: AppColors.tertiaryContainer,
                textColor: AppColors.onTertiaryContainer,
              ),
            ),
          ),
        ],
      ),
      body: _submittedBooking != null
          ? SafeArea(
              child: OrderConfirmationView.booking(
                booking: _submittedBooking!,
                onDone: _resetForm,
              ),
            )
          : SafeArea(
              child: Form(
                key: _formKey,
                child: ListView(
                  padding: const EdgeInsets.all(AppSpacing.pageMargin),
                  children: <Widget>[
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            '1. Device Type',
                            style: theme.textTheme.headlineSmall,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Flexible(
                          child: Text(
                            _selectedDevice,
                            style: AppTheme.monoStyle(
                              fontSize: 12,
                              color: AppColors.primary,
                            ),
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.end,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final itemWidth =
                            (constraints.maxWidth - (AppSpacing.sm * 2)) / 3;
                        return Wrap(
                          spacing: AppSpacing.sm,
                          runSpacing: AppSpacing.sm,
                          children: _devices.map((device) {
                            final selected = _selectedDevice == device.fullName;
                            return SizedBox(
                              width: itemWidth,
                              child: PrecisionCard(
                                backgroundColor: selected
                                    ? AppColors.secondary
                                    : AppColors.surfaceCard,
                                borderColor: selected
                                    ? AppColors.secondary
                                    : AppColors.outlineVariant,
                                padding: const EdgeInsets.symmetric(
                                  vertical: AppSpacing.md,
                                  horizontal: AppSpacing.sm,
                                ),
                                onTap: () => setState(
                                  () => _selectedDevice = device.fullName,
                                ),
                                child: ConstrainedBox(
                                  constraints:
                                      const BoxConstraints(minHeight: 48),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: <Widget>[
                                      Icon(
                                        device.icon,
                                        color: selected
                                            ? AppColors.onSecondary
                                            : AppColors.onSurface,
                                      ),
                                      const SizedBox(height: AppSpacing.xs),
                                      Text(
                                        device.label,
                                        style: theme.textTheme.labelMedium
                                            ?.copyWith(
                                          color: selected
                                              ? AppColors.onSecondary
                                              : AppColors.onSurface,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          }).toList(growable: false),
                        );
                      },
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    Text(
                      "2. What's the Issue?",
                      style: theme.textTheme.headlineSmall,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.sm,
                      children: _commonIssues.map((issue) {
                        final selected = _selectedIssues.contains(issue);
                        return FilterChip(
                          label: Text(issue),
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
                          onSelected: (isSel) {
                            setState(() {
                              if (isSel) {
                                _selectedIssues.add(issue);
                              } else {
                                _selectedIssues.remove(issue);
                              }
                            });
                          },
                        );
                      }).toList(growable: false),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    TextFormField(
                      controller: _noteController,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Optional Note for Technician',
                        hintText:
                            'E.g. LG 1.5 Ton inverter AC showing CH05 error...',
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    Text(
                      '3. Device Photo (Optional)',
                      style: theme.textTheme.headlineSmall,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    PrecisionCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          if (_devicePhoto != null) ...<Widget>[
                            Row(
                              children: <Widget>[
                                ClipRRect(
                                  borderRadius:
                                      BorderRadius.circular(AppRadii.sm),
                                  child: Image.memory(
                                    _devicePhoto!.bytes,
                                    width: 64,
                                    height: 64,
                                    fit: BoxFit.cover,
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.md),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Text(
                                        _devicePhoto!.fileName,
                                        style: theme.textTheme.titleSmall,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      Text(
                                        'Compressed: ${(_devicePhoto!.sizeBytes / 1024).toStringAsFixed(1)} KB',
                                        style: AppTheme.monoStyle(
                                          fontSize: 11,
                                          color: AppColors.tertiary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  onPressed: () =>
                                      setState(() => _devicePhoto = null),
                                  tooltip: 'Remove photo',
                                  icon: const Icon(Icons.delete_outline),
                                ),
                              ],
                            ),
                            const SizedBox(height: AppSpacing.sm),
                          ],
                          OutlinedButton.icon(
                            onPressed:
                                _isCompressing ? null : _showPhotoSourcePicker,
                            icon: _isCompressing
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.add_a_photo_outlined),
                            label: Text(
                              _isCompressing
                                  ? 'Compressing Photo...'
                                  : (_devicePhoto == null
                                      ? 'Upload Photo of Fault'
                                      : 'Replace Photo'),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    Text(
                      '4. Preferred Date & Time Slot',
                      style: theme.textTheme.headlineSmall,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Row(
                      children: List<Widget>.generate(3, (index) {
                        final date =
                            DateTime.now().add(Duration(days: index));
                        final dayText = index == 0
                            ? 'Today'
                            : index == 1
                                ? 'Tomorrow'
                                : DateFormat('EEE').format(date);
                        final dateText = DateFormat('dd MMM').format(date);
                        final selected = _selectedDayOffset == index;
                        return Expanded(
                          child: Padding(
                            padding: EdgeInsets.only(
                              right: index < 2 ? AppSpacing.sm : 0,
                            ),
                            child: PrecisionCard(
                              backgroundColor: selected
                                  ? AppColors.secondary
                                  : AppColors.surfaceCard,
                              borderColor: selected
                                  ? AppColors.secondary
                                  : AppColors.outlineVariant,
                              padding: const EdgeInsets.symmetric(
                                vertical: AppSpacing.sm,
                                horizontal: AppSpacing.xs,
                              ),
                              onTap: () =>
                                  setState(() => _selectedDayOffset = index),
                              child: ConstrainedBox(
                                constraints:
                                    const BoxConstraints(minHeight: 48),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: <Widget>[
                                    Text(
                                      dayText,
                                      style: theme.textTheme.labelMedium
                                          ?.copyWith(
                                        color: selected
                                            ? AppColors.onSecondary
                                            : AppColors.onSurface,
                                      ),
                                    ),
                                    Text(
                                      dateText,
                                      style: AppTheme.monoStyle(
                                        fontSize: 11,
                                        color: selected
                                            ? AppColors.secondaryContainer
                                            : AppColors.onSurfaceVariant,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        );
                      }),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.sm,
                      children: _timeSlots.map((slot) {
                        final selected = _selectedSlot == slot;
                        return ChoiceChip(
                          label: Text(slot),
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
                          onSelected: (_) =>
                              setState(() => _selectedSlot = slot),
                        );
                      }).toList(growable: false),
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    Text(
                      '5. Visit Address & Contact',
                      style: theme.textTheme.headlineSmall,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    TextFormField(
                      key: const Key('services_name_field'),
                      controller: _nameController,
                      decoration: const InputDecoration(
                        labelText: 'Full Name',
                        hintText: 'Customer name',
                      ),
                      validator: (v) => (v == null || v.trim().length < 2)
                          ? 'Enter your name'
                          : null,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    TextFormField(
                      key: const Key('services_phone_field'),
                      controller: _phoneController,
                      keyboardType: TextInputType.phone,
                      inputFormatters: <TextInputFormatter>[
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(10),
                      ],
                      decoration: const InputDecoration(
                        labelText: 'Mobile Number (+91)',
                        hintText: '10-digit mobile',
                      ),
                      validator: (v) =>
                          Formatters.isValidIndianPhone(v ?? '')
                              ? null
                              : 'Enter valid 10-digit Indian mobile',
                    ),
                    const SizedBox(height: AppSpacing.md),
                    TextFormField(
                      key: const Key('services_address_field'),
                      controller: _addressController,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Complete Address',
                        hintText: 'House/Flat no., street, landmark',
                      ),
                      validator: (v) => (v == null || v.trim().length < 6)
                          ? 'Enter complete address'
                          : null,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    TextFormField(
                      key: const Key('services_pincode_field'),
                      controller: _pincodeController,
                      keyboardType: TextInputType.number,
                      inputFormatters: <TextInputFormatter>[
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(6),
                      ],
                      decoration: InputDecoration(
                        labelText: 'Pincode',
                        hintText:
                            'Serviceable: ${settings.serviceablePincodes.join(', ')}',
                      ),
                      validator: (v) {
                        final raw = (v ?? '').trim();
                        if (!Formatters.isValidPincode(raw)) {
                          return 'Enter a valid 6-digit pincode';
                        }
                        if (!settings.isPincodeServiceable(raw)) {
                          return 'Currently serviceable only in: ${settings.serviceablePincodes.join(', ')}';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    PrecisionCard(
                      backgroundColor: AppColors.secondary,
                      borderColor: AppColors.secondary,
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      child: Row(
                        children: <Widget>[
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  'Technician Visiting Charge',
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    color: AppColors.onSecondary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Adjusted in final repair bill if you proceed with repair.',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: AppColors.secondaryContainer,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: AppSpacing.md),
                          Text(
                            Formatters.inr(AppConfig.defaultVisitingCharge),
                            style: AppTheme.monoStyle(
                              fontSize: 22,
                              lineHeight: 28,
                              color: AppColors.inversePrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                  ],
                ),
              ),
            ),
      bottomNavigationBar: _submittedBooking != null
          ? null
          : Container(
              decoration: const BoxDecoration(
                color: AppColors.surfaceCard,
                border: Border(
                  top: BorderSide(color: AppColors.outlineVariant),
                ),
              ),
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.pageMargin),
                  child: Row(
                    children: <Widget>[
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            'Visiting Fee',
                            style: theme.textTheme.bodySmall,
                          ),
                          Text(
                            Formatters.inr(AppConfig.defaultVisitingCharge),
                            style: AppTheme.monoStyle(
                              fontSize: 18,
                              lineHeight: 22,
                              color: AppColors.primary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(width: AppSpacing.lg),
                      Expanded(
                        child: FilledButton(
                          key: const Key('services_book_technician_btn'),
                          onPressed:
                              _isSubmitting ? null : _handleSubmitBooking,
                          child: _isSubmitting
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: AppColors.onPrimary,
                                  ),
                                )
                              : const Text('Book Technician'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
    );
  }
}
