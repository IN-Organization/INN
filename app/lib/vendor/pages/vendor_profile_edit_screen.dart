import 'package:flutter/material.dart';
import 'package:app/models/user_model.dart';
import 'package:app/models/operating_hours.dart';
import 'package:app/app_colors.dart';
import 'package:app/services/api_client.dart';
import 'package:app/services/auth_service.dart';
import 'package:app/services/storage_service.dart';
import 'package:app/services/inn_api_service.dart';
import 'package:app/vendor/pages/vendor_onboarding_screen.dart';
import 'package:app/formatting/price_display.dart';
import 'package:app/vendor/vendor_language_controller.dart';
import 'package:app/widgets/inn_data_aware_image.dart';

class VendorProfileEditScreen extends StatefulWidget {
  final AppUser vendor;
  final void Function(AppUser updatedVendor) onSaved;

  const VendorProfileEditScreen({
    super.key,
    required this.vendor,
    required this.onSaved,
  });

  @override
  State<VendorProfileEditScreen> createState() =>
      _VendorProfileEditScreenState();
}

class _VendorProfileEditScreenState extends State<VendorProfileEditScreen> {
  final _authService = AuthService();
  final _formKey = GlobalKey<FormState>();
  final _businessNameController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _phoneController = TextEditingController();
  final _defaultCapacityController = TextEditingController();
  final _locationLinkController = TextEditingController();
  final _offeringNameController = TextEditingController();
  final _offeringPriceController = TextEditingController();
  final _offeringDescriptionController = TextEditingController();
  final _storageService = StorageService();
  final List<Map<String, dynamic>> _offerings = [];
  bool _isLoadingOfferings = true;
  String? _offeringsLoadError;
  int _offeringsFetchGen = 0;

  late Map<String, DayHours> _operatingHours;
  String? _selectedPartnerCategory;
  String? _selectedLocation;
  bool _isSaving = false;
  String? _profilePhotoUrl;
  String? _coverPhotoUrl;
  final List<String?> _placePhotoUrls = [null, null, null];
  final List<bool> _placeUploading = [false, false, false];
  bool _profileUploading = false;
  bool _coverUploading = false;
  bool _isReservable = false;
  int _reservationSlotMinutes = 60;

  final _apiService = InnApiService();
  List<String> _dynamicCategories = [];
  bool _isLoadingCategories = true;

  /// Available reservation slot durations (minutes, label)
  static const List<({String label, int minutes})> _slotOptions = [
    (label: '30 minutes', minutes: 30),
    (label: '1 hour', minutes: 60),
    (label: '1.5 hours', minutes: 90),
    (label: '2 hours', minutes: 120),
  ];

  @override
  void initState() {
    super.initState();
    _businessNameController.text = widget.vendor.vendorDisplayName;
    _descriptionController.text = widget.vendor.description ?? '';
    _phoneController.text = widget.vendor.phoneNumber;
    _defaultCapacityController.text =
        (widget.vendor.defaultCapacity ?? 50).toString();
    _profilePhotoUrl = widget.vendor.profilePhotoUrl;
    _coverPhotoUrl = widget.vendor.coverPhotoUrl;
    final placeUrls = widget.vendor.placePhotoUrls ?? [];
    for (var i = 0; i < _placePhotoUrls.length && i < placeUrls.length; i++) {
      _placePhotoUrls[i] = placeUrls[i];
    }
    _operatingHours = Map.fromEntries(
      kWeekdayKeys.map((k) => MapEntry(
          k, widget.vendor.effectiveOperatingHours[k] ?? const DayHours())),
    );
    _isReservable = widget.vendor.isReservable ?? false;
    final slot = widget.vendor.reservationSlotMinutes ?? 60;
    _reservationSlotMinutes =
        _slotOptions.any((o) => o.minutes == slot) ? slot : 60;
    _selectedPartnerCategory = widget.vendor.partnerCategory;
    _selectedLocation = widget.vendor.businessAddress;
    _locationLinkController.text = widget.vendor.locationLink ?? '';
    _fetchCategories();
    _fetchOfferings();
  }

  Future<void> _fetchOfferings() async {
    final gen = ++_offeringsFetchGen;
    setState(() {
      _isLoadingOfferings = true;
      _offeringsLoadError = null;
    });
    try {
      final offs = await _apiService.getVendorOfferings(
        widget.vendor.uid,
        bypassCache: true,
      );
      if (!mounted || gen != _offeringsFetchGen) return;
      setState(() {
        _offerings.clear();
        if (offs.isNotEmpty) {
          _offerings.add(Map<String, dynamic>.from(offs.first));
        } else {
          _offerings.add({'name': '', 'price': 0, 'description': ''});
        }
        _applyOfferingToControllers();
        _isLoadingOfferings = false;
      });
    } catch (e) {
      if (!mounted || gen != _offeringsFetchGen) return;
      setState(() {
        _offeringsLoadError = e is ApiException
            ? e.toUserMessage()
            : vendorText(context, 'Could not load offering', 'تعذر تحميل العرض');
        _offerings.clear();
        _offerings.add({'name': '', 'price': 0, 'description': ''});
        _applyOfferingToControllers();
        _isLoadingOfferings = false;
      });
    }
  }

  void _applyOfferingToControllers() {
    final off = _offerings.isNotEmpty ? _offerings.first : null;
    _offeringNameController.text = (off?['name'] as String? ?? '').trim();
    final raw = off?['price'];
    final p = raw is num
        ? raw.toDouble()
        : double.tryParse(raw?.toString().trim() ?? '') ?? 0;
    _offeringPriceController.text =
        p > 0 ? formatPriceNumber(p) : '';
    _offeringDescriptionController.text =
        (off?['description'] as String? ?? '').trim();
  }

  Map<String, dynamic> _offeringPayloadFromControllers() {
    final existing = _offerings.isNotEmpty ? _offerings.first : <String, dynamic>{};
    final price =
        double.tryParse(_offeringPriceController.text.trim().replaceAll(',', '')) ??
            0;
    return {
      ...existing,
      'name': _offeringNameController.text.trim(),
      'price': price,
      'description': _offeringDescriptionController.text.trim(),
    };
  }

  Future<void> _fetchCategories() async {
    try {
      final cats = await _apiService.getVendorCategories();
      if (mounted) {
        setState(() {
          _dynamicCategories = cats.isNotEmpty ? cats : kActivityCategories;
          // Ensure the pre-selected category is in the list so DropdownButtonFormField doesn't assert.
          if (_selectedPartnerCategory != null &&
              !_dynamicCategories.contains(_selectedPartnerCategory)) {
            _dynamicCategories.add(_selectedPartnerCategory!);
          }
          _isLoadingCategories = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _dynamicCategories = kActivityCategories;
          if (_selectedPartnerCategory != null &&
              !_dynamicCategories.contains(_selectedPartnerCategory)) {
            _dynamicCategories.add(_selectedPartnerCategory!);
          }
          _isLoadingCategories = false;
        });
      }
    }
  }

  @override
  void dispose() {
    _businessNameController.dispose();
    _descriptionController.dispose();
    _phoneController.dispose();
    _defaultCapacityController.dispose();
    _locationLinkController.dispose();
    _offeringNameController.dispose();
    _offeringPriceController.dispose();
    _offeringDescriptionController.dispose();
    super.dispose();
  }

  bool get _uploadsLocked =>
      _isSaving || _profileUploading || _coverUploading || _placeUploading.any((u) => u);

  Future<void> _pickAndUploadCover() async {
    if (_coverUploading || _uploadsLocked) return;
    setState(() => _coverUploading = true);
    try {
      final url = await _storageService.pickAndUploadCover(widget.vendor.uid);
      if (mounted && url != null) setState(() => _coverPhotoUrl = url);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              vendorText(context, 'Cover image updated', 'تم تحديث صورة الغلاف'),
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${vendorText(context, 'Upload failed', 'فشل الرفع')}: $e'),
            duration: const Duration(seconds: 5),
          ),
        );
      }
    }
    if (mounted) setState(() => _coverUploading = false);
  }

  void _removeCoverPhoto() {
    setState(() => _coverPhotoUrl = '');
  }

  Future<void> _pickAndUploadProfile() async {
    if (_profileUploading || _uploadsLocked) return;
    setState(() => _profileUploading = true);
    try {
      final url = await _storageService.pickAndUploadProfile(widget.vendor.uid);
      if (mounted && url != null) setState(() => _profilePhotoUrl = url);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(vendorText(context, 'Profile photo updated', 'تم تحديث صورة الملف'))));
      }
    } catch (e) {
      if (mounted) {
        final msg = '$e'.contains('object-not-found') ||
                '$e'.contains('permission-denied')
            ? vendorText(
                context,
                'Upload failed. In Firebase Console -> Storage -> Rules, allow write to vendors/{userId} for authenticated users.',
                'فشل الرفع. تحقق من قواعد التخزين في Firebase للسماح بالكتابة للمستخدم الموثق.')
            : '${vendorText(context, 'Upload failed', 'فشل الرفع')}: $e';
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(msg), duration: const Duration(seconds: 5)));
      }
    }
    if (mounted) setState(() => _profileUploading = false);
  }

  Future<void> _pickAndUploadPlace(int index) async {
    if (_placeUploading[index] || _uploadsLocked) return;
    setState(() => _placeUploading[index] = true);
    try {
      final url = await _storageService.pickAndUploadPlacePhoto(
          widget.vendor.uid, index);
      if (mounted && url != null) setState(() => _placePhotoUrls[index] = url);
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(vendorText(context, 'Photo added', 'تمت إضافة الصورة'))));
      }
    } catch (e) {
      if (mounted) {
        final msg = '$e'.contains('object-not-found') ||
                '$e'.contains('permission-denied')
            ? vendorText(
                context,
                'Upload failed. In Firebase Console -> Storage -> Rules, allow write to vendors/{userId} for authenticated users.',
                'فشل الرفع. تحقق من قواعد التخزين في Firebase للسماح بالكتابة للمستخدم الموثق.')
            : '${vendorText(context, 'Upload failed', 'فشل الرفع')}: $e';
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(msg), duration: const Duration(seconds: 5)));
      }
    }
    if (mounted) setState(() => _placeUploading[index] = false);
  }

  void _removePlacePhoto(int index) {
    setState(() => _placePhotoUrls[index] = null);
  }

  void _removeProfilePhoto() {
    // Set to empty string so it is treated as "no image" in UI and sent to backend on save.
    setState(() => _profilePhotoUrl = '');
  }

  String _formatTimeForDisplay(String? time) {
    if (time == null || time.isEmpty) return '--:--';
    final parts = time.split(':');
    if (parts.length < 2) return time;
    final h = int.tryParse(parts[0]) ?? 0;
    final m = int.tryParse(parts[1]) ?? 0;
    final hour12 = h == 0 ? 12 : (h > 12 ? h - 12 : h);
    final period = h < 12
        ? (VendorLanguageController.isArabic ? 'ص' : 'AM')
        : (VendorLanguageController.isArabic ? 'م' : 'PM');
    return '$hour12:${m.toString().padLeft(2, '0')} $period';
  }

  Future<void> _pickTime(BuildContext context, String day, bool isOpen) async {
    final dayHours = _operatingHours[day]!;
    final current = isOpen ? dayHours.openTime : dayHours.closeTime;
    final initial =
        timeOfDayFromString(current) ?? const TimeOfDay(hour: 8, minute: 0);
    final picked = await showTimePicker(context: context, initialTime: initial);
    if (picked == null || !mounted) return;
    final s = timeOfDayToString(picked);
    setState(() {
      _operatingHours[day] = dayHours.copyWith(
        openTime: isOpen ? s : dayHours.openTime,
        closeTime: isOpen ? dayHours.closeTime : s,
      );
    });
  }

  String? _offeringsValidationMessage() {
    final name = _offeringNameController.text.trim();
    final p = double.tryParse(
            _offeringPriceController.text.trim().replaceAll(',', '')) ??
        double.nan;
    if (name.isEmpty) {
      return vendorText(
        context,
        'Enter a name for your offering.',
        'أدخل اسمًا للعرض.',
      );
    }
    if (p.isNaN || p < 0) {
      return vendorText(
        context,
        'Enter a valid price (0 or greater).',
        'أدخل سعرًا صالحًا (صفر أو أكبر).',
      );
    }
    return null;
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate() || _isSaving) return;
    final offeringErr = _offeringsValidationMessage();
    if (offeringErr != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(offeringErr)));
      return;
    }
    if (_selectedPartnerCategory == null ||
        _selectedPartnerCategory!.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(vendorText(
            context,
            'Select a partner category.',
            'اختر فئة الشريك.',
          )),
        ),
      );
      return;
    }
    if (_selectedLocation == null || _selectedLocation!.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(vendorText(
            context,
            'Select a location (area).',
            'اختر موقعًا (المنطقة).',
          )),
        ),
      );
      return;
    }

    setState(() => _isSaving = true);
    try {
      final capacity = int.tryParse(_defaultCapacityController.text.trim());
      final placeUrls = _placePhotoUrls.whereType<String>().toList();
      final offeringPayload = _offeringPayloadFromControllers();

      await _apiService.syncVendorOfferings([offeringPayload]);

      await _authService.updateVendorProfile(
        uid: widget.vendor.uid,
        businessName: _businessNameController.text.trim().isEmpty
            ? null
            : _businessNameController.text.trim(),
        description: _descriptionController.text.trim().isEmpty
            ? null
            : _descriptionController.text.trim(),
        defaultCapacity: capacity,
        phoneNumber: _phoneController.text.trim(),
        profilePhotoUrl: _profilePhotoUrl,
        coverPhotoUrl: _coverPhotoUrl,
        placePhotoUrls: placeUrls.isEmpty ? null : placeUrls,
        operatingHours: _operatingHours,
        isReservable: _isReservable,
        reservationSlotMinutes: _isReservable ? _reservationSlotMinutes : null,
        partnerCategory: _selectedPartnerCategory,
        businessAddress:
            _selectedLocation?.isEmpty ?? true ? null : _selectedLocation,
        locationLink: _locationLinkController.text.trim(),
      );

      final updated = widget.vendor.copyWith(
        businessName: _businessNameController.text.trim().isEmpty
            ? widget.vendor.businessName
            : _businessNameController.text.trim(),
        description: _descriptionController.text.trim().isEmpty
            ? null
            : _descriptionController.text.trim(),
        defaultCapacity: capacity ?? widget.vendor.defaultCapacity,
        phoneNumber: _phoneController.text.trim(),
        profilePhotoUrl: _profilePhotoUrl,
        coverPhotoUrl: _coverPhotoUrl,
        placePhotoUrls: placeUrls.isEmpty ? null : placeUrls,
        operatingHours: _operatingHours,
        isReservable: _isReservable,
        reservationSlotMinutes: _isReservable ? _reservationSlotMinutes : null,
        partnerCategory: _selectedPartnerCategory,
        businessAddress:
            _selectedLocation?.isEmpty ?? true ? null : _selectedLocation,
        locationLink: _locationLinkController.text.trim().isEmpty
            ? null
            : _locationLinkController.text.trim(),
      );
      if (mounted) {
        widget.onSaved(updated);
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(vendorText(context, 'Profile saved', 'تم حفظ الملف'))));
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) {
        final detail =
            e is ApiException ? e.toUserMessage() : e.toString();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '${vendorText(context, 'Failed to save', 'فشل الحفظ')}: $detail',
            ),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final orderedWeekdayKeys = [
      if (kWeekdayKeys.contains('sun')) 'sun',
      ...kWeekdayKeys.where((day) => day != 'sun'),
    ];

    return ValueListenableBuilder<Locale>(
      valueListenable: VendorLanguageController.locale,
      builder: (context, locale, _) {
        final isArabic = locale.languageCode == 'ar';
        final themed = Theme.of(context).copyWith(
          textTheme: isArabic
              ? Theme.of(context).textTheme.apply(fontFamily: 'Cairo')
              : Theme.of(context).textTheme,
          primaryTextTheme: isArabic
              ? Theme.of(context).primaryTextTheme.apply(fontFamily: 'Cairo')
              : Theme.of(context).primaryTextTheme,
        );
        return Directionality(
          textDirection: isArabic ? TextDirection.rtl : TextDirection.ltr,
          child: Theme(
            data: themed,
            child: DefaultTextStyle.merge(
              style: TextStyle(fontFamily: isArabic ? 'Cairo' : null),
              child: Scaffold(
                backgroundColor: Colors.white,
                body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(32, 0, 32, 40),
            children: [
              const SizedBox(height: 35),
              Row(
                children: [
                  InkWell(
                    onTap: () => Navigator.of(context).pop(),
                    borderRadius: BorderRadius.circular(999),
                    child: const Padding(
                      padding: EdgeInsets.all(2),
                      child: Icon(
                        Icons.chevron_left_rounded,
                        size: 32,
                        color: Colors.black,
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text(
                      vendorText(context, 'Edit Profile', 'تعديل الملف الشخصي'),
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: Colors.black87,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: _isSaving ? null : _save,
                    child: _isSaving
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: innGreen,
                            ),
                          )
                        : Text(
                            vendorText(context, 'Save', 'حفظ'),
                            style: const TextStyle(
                              color: innGreen,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              _sectionTitle(vendorText(context, 'Place logo', 'شعار المكان')),
              const SizedBox(height: 12),
              _PlaceLogoPicker(
                imageUrl: _profilePhotoUrl,
                isLoading: _profileUploading,
                onTap: _pickAndUploadProfile,
                onRemove:
                    (_profilePhotoUrl != null && _profilePhotoUrl!.isNotEmpty)
                        ? _removeProfilePhoto
                        : null,
              ),
              _sectionDivider(),
              _sectionTitle(
                vendorText(context, 'Cover image', 'صورة الغلاف'),
              ),
              const SizedBox(height: 6),
              Text(
                vendorText(
                  context,
                  'Shown on the Activities browse card (wide photo at the top).',
                  'تظهر في بطاقة الأنشطة (الصورة العريضة في الأعلى).',
                ),
                style: TextStyle(
                  fontSize: 13,
                  color: Colors.grey.shade600,
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 12),
              _CoverPhotoBannerPicker(
                imageUrl: _coverPhotoUrl,
                isLoading: _coverUploading,
                onTap: _pickAndUploadCover,
                onRemove: (_coverPhotoUrl != null && _coverPhotoUrl!.isNotEmpty)
                    ? _removeCoverPhoto
                    : null,
              ),
              _sectionDivider(),
              _sectionTitle(
                  vendorText(context, 'Place photos (up to 3)', 'صور المكان (حتى 3)')),
              const SizedBox(height: 12),
              _PlacePhotosStrip(
                imageUrls: _placePhotoUrls,
                uploading: _placeUploading,
                onPick: _pickAndUploadPlace,
                onRemove: _removePlacePhoto,
              ),
              _sectionDivider(),
              _sectionTitle(vendorText(context, 'Business Information', 'معلومات النشاط')),
              const SizedBox(height: 12),
              _fieldLabel(vendorText(context, 'Business Name', 'اسم النشاط')),
              const SizedBox(height: 6),
              TextFormField(
                controller: _businessNameController,
                decoration: _inputDecoration(),
                textCapitalization: TextCapitalization.words,
              ),
              const SizedBox(height: 24),
              _fieldLabel(vendorText(context, 'Description', 'الوصف')),
              const SizedBox(height: 6),
              TextFormField(
                controller: _descriptionController,
                decoration: _inputDecoration(),
                maxLines: 3,
              ),
              const SizedBox(height: 24),
              _fieldLabel(vendorText(context, 'Phone', 'الهاتف')),
              const SizedBox(height: 6),
              TextFormField(
                controller: _phoneController,
                decoration: _inputDecoration(),
                keyboardType: TextInputType.phone,
                validator: (v) {
                  if (v == null || v.trim().isEmpty) {
                    return vendorText(
                      context,
                      'Phone number is required',
                      'رقم الهاتف مطلوب',
                    );
                  }
                  return null;
                },
              ),
              const SizedBox(height: 24),
              _fieldLabel(vendorText(context, 'Email', 'البريد الإلكتروني')),
              const SizedBox(height: 6),
              InputDecorator(
                decoration: _inputDecoration().copyWith(
                  fillColor: const Color(0xFFF3F4F6),
                  suffixIcon: Icon(
                    Icons.lock_outline_rounded,
                    size: 20,
                    color: Theme.of(context)
                        .colorScheme
                        .onSurfaceVariant
                        .withValues(alpha: 0.65),
                  ),
                  helperText: vendorText(
                    context,
                    'Official contact email for IN — it cannot be changed in this app.',
                    'البريد الرسمي للتواصل مع IN — لا يمكن تغييره من التطبيق.',
                  ),
                  helperMaxLines: 3,
                ),
                child: SelectableText(
                  widget.vendor.email.trim().isEmpty
                      ? '—'
                      : widget.vendor.email.trim(),
                  style: TextStyle(
                    fontSize: 14,
                    color: Theme.of(context).colorScheme.onSurface.withValues(
                          alpha: widget.vendor.email.trim().isEmpty
                              ? 0.45
                              : 1,
                        ),
                  ),
                ),
              ),
              _sectionDivider(),
              _sectionTitle(
                  vendorText(context, 'Discovery & filtering', 'الاكتشاف والتصفية')),
              const SizedBox(height: 12),
              _fieldLabel(vendorText(context, 'Partner categories', 'فئات الشريك')),
              const SizedBox(height: 6),
              DropdownButtonFormField<String>(
                value: _selectedPartnerCategory != null &&
                        _dynamicCategories.contains(_selectedPartnerCategory)
                    ? _selectedPartnerCategory
                    : null,
                decoration: _inputDecoration(),
                hint: Text(_isLoadingCategories
                    ? vendorText(context, 'Loading categories...', 'جاري تحميل الفئات...')
                    : vendorText(context, 'Select category', 'اختر فئة')),
                isExpanded: true,
                icon: _isLoadingCategories
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: innGreen))
                    : const Icon(Icons.keyboard_arrow_down_rounded),
                iconEnabledColor: const Color(0xFF7A7A7A),
                dropdownColor: Colors.white,
                menuMaxHeight: 260,
                borderRadius: const BorderRadius.all(Radius.circular(12)),
                elevation: 4,
                style: const TextStyle(fontSize: 14, color: Colors.black87),
                items: _dynamicCategories
                    .map(
                        (cat) => DropdownMenuItem(value: cat, child: Text(cat)))
                    .toList(),
                onChanged: _isLoadingCategories
                    ? null
                    : (v) {
                        setState(() {
                          _selectedPartnerCategory = v;
                        });
                      },
              ),
              const SizedBox(height: 24),
              _fieldLabel(vendorText(context, 'Location (area)', 'الموقع (المنطقة)')),
              const SizedBox(height: 6),
              DropdownButtonFormField<String>(
                value: _selectedLocation != null &&
                        kVendorLocationOptions.contains(_selectedLocation)
                    ? _selectedLocation
                    : null,
                decoration: _inputDecoration(),
                isExpanded: true,
                icon: const Icon(Icons.keyboard_arrow_down_rounded),
                iconEnabledColor: const Color(0xFF7A7A7A),
                dropdownColor: Colors.white,
                menuMaxHeight: 260,
                borderRadius: const BorderRadius.all(Radius.circular(12)),
                elevation: 4,
                style: const TextStyle(fontSize: 14, color: Colors.black87),
                items: kVendorLocationOptions
                    .map(
                        (loc) => DropdownMenuItem(value: loc, child: Text(loc)))
                    .toList(),
                onChanged: (v) => setState(() => _selectedLocation = v),
              ),
              const SizedBox(height: 24),
              _fieldLabel(vendorText(
                context,
                'Directions link (Maps)',
                'رابط الاتجاهات (خرائط)',
              )),
              const SizedBox(height: 6),
              TextFormField(
                controller: _locationLinkController,
                decoration: _inputDecoration().copyWith(
                  hintText: 'https://maps.google.com/...',
                ),
                keyboardType: TextInputType.url,
                autocorrect: false,
              ),
              const SizedBox(height: 8),
              Text(
                vendorText(
                  context,
                  'Guests tap directions on the plan screen to open this link.',
                  'يضغط الضيوط على الاتجاهات في خطة الفعالية لفتح هذا الرابط.',
                ),
                style: const TextStyle(fontSize: 12, color: Color(0xFF6B7280)),
              ),
              const SizedBox(height: 24),
              _sectionDivider(),
              _buildOfferingsSection(),
              _sectionDivider(),
              _sectionTitle(vendorText(context, 'Operating Hours', 'ساعات العمل')),
              const SizedBox(height: 16),
              Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Column(
                    children: [
                      for (int i = 0; i < orderedWeekdayKeys.length; i++) ...[
                        Container(
                          margin: EdgeInsets.fromLTRB(12, i == 0 ? 12 : 0, 12,
                              i == orderedWeekdayKeys.length - 1 ? 12 : 10),
                          decoration: BoxDecoration(
                            border: Border.all(
                                color: const Color(0xFFE5E7EB), width: 1),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: _OperatingHoursRow(
                            day: orderedWeekdayKeys[i],
                            hours: _operatingHours[orderedWeekdayKeys[i]]!,
                            onToggle: (v) {
                              final day = orderedWeekdayKeys[i];
                              final h = _operatingHours[day]!;
                              setState(() {
                                _operatingHours[day] = h.copyWith(
                                  isOpen: v,
                                  openTime: v ? (h.openTime ?? '08:00') : null,
                                  closeTime:
                                      v ? (h.closeTime ?? '20:00') : null,
                                );
                              });
                            },
                            onPickOpen: () =>
                                _pickTime(context, orderedWeekdayKeys[i], true),
                            onPickClose: () => _pickTime(
                                context, orderedWeekdayKeys[i], false),
                            formatTime: _formatTimeForDisplay,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              _sectionDivider(),
              _sectionTitle(vendorText(context, 'Reservations', 'الحجوزات')),
              const SizedBox(height: 16),
              Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    vendorText(context, 'Accept reservations', 'قبول الحجوزات'),
                                    style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w600,
                                        color: Colors.grey.shade800),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    _isReservable
                                        ? vendorText(context,
                                            'Customers can book time slots', 'يمكن للعملاء حجز الفترات')
                                        : vendorText(context,
                                            'Reservations are disabled', 'الحجوزات معطلة'),
                                    style: TextStyle(
                                        fontSize: 13,
                                        color: Colors.grey.shade600),
                                  ),
                                ],
                              ),
                            ),
                            _ModernSwitch(
                              value: _isReservable,
                              onChanged: (v) =>
                                  setState(() => _isReservable = v),
                            ),
                          ],
                        ),
                      ),
                      if (_isReservable) ...[
                        Divider(
                            height: 1,
                            indent: 16,
                            endIndent: 16,
                            color: Colors.grey.shade300),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                vendorText(context, 'Slot duration per reservation',
                                    'مدة الفترة لكل حجز'),
                                style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.grey.shade800),
                              ),
                              const SizedBox(height: 10),
                              DropdownButtonFormField<int>(
                                value: _reservationSlotMinutes,
                                decoration: _inputDecoration(
                                  contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 12, vertical: 12),
                                ),
                                isExpanded: true,
                                icon: const Icon(
                                    Icons.keyboard_arrow_down_rounded),
                                iconEnabledColor: const Color(0xFF7A7A7A),
                                dropdownColor: Colors.white,
                                menuMaxHeight: 260,
                                borderRadius:
                                    const BorderRadius.all(Radius.circular(12)),
                                elevation: 4,
                                style: const TextStyle(
                                    fontSize: 14, color: Colors.black87),
                                items: _slotOptions
                                    .map((o) => DropdownMenuItem<int>(
                                        value: o.minutes,
                                        child: Text(
                                          o.minutes == 30
                                              ? vendorText(context, '30 minutes', '30 دقيقة')
                                              : o.minutes == 60
                                                  ? vendorText(context, '1 hour', 'ساعة واحدة')
                                                  : o.minutes == 90
                                                      ? vendorText(context, '1.5 hours', 'ساعة ونصف')
                                                      : vendorText(context, '2 hours', 'ساعتان'),
                                        )))
                                    .toList(),
                                onChanged: (v) => setState(
                                    () => _reservationSlotMinutes = v ?? 60),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              _sectionDivider(),
              _sectionTitle(vendorText(context, 'Default Settings', 'الإعدادات الافتراضية')),
              const SizedBox(height: 12),
              _fieldLabel(vendorText(
                  context, 'Default Capacity (guests)', 'السعة الافتراضية (ضيوف)')),
              const SizedBox(height: 6),
              TextFormField(
                controller: _defaultCapacityController,
                decoration: _inputDecoration(),
                keyboardType: TextInputType.number,
                validator: (v) {
                  final n = int.tryParse(v ?? '');
                  if (n == null || n < 1) {
                    return vendorText(
                        context, 'Enter a valid number', 'ادخل رقما صحيحا');
                  }
                  return null;
                },
              ),
              const SizedBox(height: 32),
              SizedBox(
                height: 54,
                child: ElevatedButton(
                  onPressed: _isSaving ? null : _save,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: innGreen,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shadowColor: Colors.transparent,
                    minimumSize: const Size.fromHeight(54),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(29)),
                  ),
                  child: _isSaving
                      ? const SizedBox(
                          width: 24,
                          height: 24,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white))
                      : Text(vendorText(context, 'Save changes', 'حفظ التغييرات')),
                ),
              ),
            ],
          ),
        ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _sectionTitle(String text) {
    return Text(
      text,
      style: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w700,
          color: Colors.grey.shade800),
    );
  }

  Widget _fieldLabel(String text) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w500,
        color: Colors.black,
      ),
    );
  }

  Widget _sectionDivider() {
    return const Column(
      children: [
        SizedBox(height: 32),
        Divider(
          height: 1,
          thickness: 1,
          color: Color(0xFFD1D1D1),
        ),
        SizedBox(height: 32),
      ],
    );
  }

  InputDecoration _inputDecoration({
    String? hintText,
    String? prefixText,
    EdgeInsetsGeometry? contentPadding,
  }) {
    const borderColor = Color(0xFFE5E7EB);
    const borderRadius = BorderRadius.all(Radius.circular(8));
    const borderSide = BorderSide(color: borderColor, width: 1);

    return InputDecoration(
      hintText: hintText,
      prefixText: prefixText,
      filled: true,
      fillColor: Colors.white,
      contentPadding: contentPadding ??
          const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      border: const OutlineInputBorder(
        borderRadius: borderRadius,
        borderSide: borderSide,
      ),
      enabledBorder: const OutlineInputBorder(
        borderRadius: borderRadius,
        borderSide: borderSide,
      ),
      focusedBorder: const OutlineInputBorder(
        borderRadius: borderRadius,
        borderSide: borderSide,
      ),
      disabledBorder: const OutlineInputBorder(
        borderRadius: borderRadius,
        borderSide: borderSide,
      ),
      errorBorder: const OutlineInputBorder(
        borderRadius: borderRadius,
        borderSide: BorderSide(color: Colors.red, width: 1),
      ),
      focusedErrorBorder: const OutlineInputBorder(
        borderRadius: borderRadius,
        borderSide: BorderSide(color: Colors.red, width: 1),
      ),
    );
  }
  Widget _buildOfferingsSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle(
          vendorText(context, 'Offering & price *', 'العرض والسعر *'),
        ),
        const SizedBox(height: 6),
        Text(
          vendorText(
            context,
            'One price point for your venue (e.g. per person or standard ticket).',
            'نقطة سعر واحدة لمكانك (مثال: للفرد أو تذكرة قياسية).',
          ),
          style: TextStyle(fontSize: 13, color: Colors.grey.shade600, height: 1.35),
        ),
        const SizedBox(height: 12),
        if (_isLoadingOfferings)
          const Center(child: CircularProgressIndicator(color: innGreen))
        else ...[
          if (_offeringsLoadError != null) ...[
            Text(
              _offeringsLoadError!,
              style: const TextStyle(color: Colors.red, fontSize: 13),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: _isSaving ? null : _fetchOfferings,
              child: Text(vendorText(context, 'Retry', 'إعادة المحاولة')),
            ),
            const SizedBox(height: 8),
          ],
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              border: Border.all(color: Colors.grey.shade300),
              borderRadius: BorderRadius.circular(12),
              color: Colors.grey.shade50,
            ),
            child: Column(
              children: [
                TextFormField(
                  controller: _offeringNameController,
                  enabled: !_isSaving,
                  decoration: _inputDecoration(
                    hintText: vendorText(
                      context,
                      'Offering name (e.g. Adult ticket)',
                      'اسم العرض (مثال: تذكرة بالغ)',
                    ),
                  ),
                  textCapitalization: TextCapitalization.sentences,
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      flex: 1,
                      child: TextFormField(
                        controller: _offeringPriceController,
                        enabled: !_isSaving,
                        decoration: _inputDecoration(
                          hintText: vendorText(context, 'Price', 'السعر'),
                          prefixText: 'EGP ',
                        ),
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 2,
                      child: TextFormField(
                        controller: _offeringDescriptionController,
                        enabled: !_isSaving,
                        decoration: _inputDecoration(
                          hintText: vendorText(
                            context,
                            'Short description',
                            'وصف قصير',
                          ),
                        ),
                        textCapitalization: TextCapitalization.sentences,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _CoverPhotoBannerPicker extends StatelessWidget {
  final String? imageUrl;
  final bool isLoading;
  final VoidCallback onTap;
  final VoidCallback? onRemove;

  const _CoverPhotoBannerPicker({
    required this.imageUrl,
    required this.isLoading,
    required this.onTap,
    this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final hasImage = imageUrl != null && imageUrl!.isNotEmpty;
    return AspectRatio(
      aspectRatio: 16 / 9,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Material(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              onTap: isLoading ? null : onTap,
              borderRadius: BorderRadius.circular(14),
              child: Ink(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFE5E7EB)),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(13),
                  child: hasImage
                      ? InnDataAwareImage(
                          imageUrl: imageUrl!,
                          fit: BoxFit.cover,
                          placeholder: ColoredBox(color: Colors.grey.shade100),
                          errorWidget: _placeholder(),
                        )
                      : _placeholder(),
                ),
              ),
            ),
          ),
          if (isLoading)
            Positioned.fill(
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.22),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Center(
                  child: SizedBox(
                    width: 28,
                    height: 28,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ),
          if (hasImage && onRemove != null)
            Positioned(
              top: 8,
              right: 8,
              child: GestureDetector(
                onTap: isLoading ? null : onRemove,
                child: Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.65),
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 1.2),
                  ),
                  child: const Icon(Icons.close, size: 16, color: Colors.white),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _placeholder() {
    return ColoredBox(
      color: Colors.grey.shade100,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.add_photo_alternate_outlined,
              size: 36, color: Colors.grey.shade500),
          const SizedBox(height: 8),
          Text(
            'Add cover',
            style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
          ),
        ],
      ),
    );
  }
}

class _PlaceLogoPicker extends StatelessWidget {
  final String? imageUrl;
  final bool isLoading;
  final VoidCallback onTap;
  final VoidCallback? onRemove;

  const _PlaceLogoPicker({
    required this.imageUrl,
    required this.isLoading,
    required this.onTap,
    this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final hasImage = imageUrl != null && imageUrl!.isNotEmpty;
    return Center(
      child: SizedBox(
        width: 120,
        height: 120,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Material(
              color: Colors.transparent,
              shape: const CircleBorder(),
              child: InkWell(
                onTap: isLoading ? null : onTap,
                customBorder: const CircleBorder(),
                child: Container(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white,
                    border:
                        Border.all(color: const Color(0xFFE5E7EB), width: 1.2),
                  ),
                  child: ClipOval(
                    child: hasImage
                        ? InnDataAwareImage(
                            imageUrl: imageUrl!,
                            fit: BoxFit.cover,
                            placeholder: ColoredBox(
                              color: Colors.grey.shade100,
                            ),
                            errorWidget: _placeholderCircle(),
                          )
                        : _placeholderCircle(),
                  ),
                ),
              ),
            ),
            if (isLoading)
              Positioned.fill(
                child: Container(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.black.withOpacity(0.22),
                  ),
                  child: const Center(
                    child: SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ),
            if (hasImage && onRemove != null)
              Positioned(
                top: -6,
                right: -6,
                child: GestureDetector(
                  onTap: isLoading ? null : onRemove,
                  child: Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.65),
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 1.2),
                    ),
                    child:
                        const Icon(Icons.close, size: 14, color: Colors.white),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _placeholderCircle() {
    return Container(
      color: Colors.grey.shade100,
      alignment: Alignment.center,
      child: Icon(Icons.add, size: 40, color: Colors.grey.shade500),
    );
  }
}

class _PlacePhotosStrip extends StatelessWidget {
  final List<String?> imageUrls;
  final List<bool> uploading;
  final ValueChanged<int> onPick;
  final ValueChanged<int> onRemove;

  const _PlacePhotosStrip({
    required this.imageUrls,
    required this.uploading,
    required this.onPick,
    required this.onRemove,
  });

  static const int _maxPhotos = 3;

  @override
  Widget build(BuildContext context) {
    final filledIndexes = <int>[];
    for (var i = 0; i < _maxPhotos; i++) {
      final value = i < imageUrls.length ? imageUrls[i] : null;
      if (value != null && value.isNotEmpty) filledIndexes.add(i);
    }

    int? firstEmptyIndex;
    for (var i = 0; i < _maxPhotos; i++) {
      final value = i < imageUrls.length ? imageUrls[i] : null;
      if (value == null || value.isEmpty) {
        firstEmptyIndex = i;
        break;
      }
    }

    final remaining = _maxPhotos - filledIndexes.length;

    final rowChildren = <Widget>[
      for (final index in filledIndexes) ...[
        _PlacePhotoTile(
          imageUrl: imageUrls[index],
          isLoading: uploading[index],
          onTap: () => onPick(index),
          onRemove: () => onRemove(index),
        ),
        const SizedBox(width: 10),
      ],
    ];
    final emptyIdx = firstEmptyIndex;
    if (emptyIdx != null) {
      rowChildren.add(
        _AddPlacePhotoTile(
          remaining: remaining,
          total: _maxPhotos,
          isLoading: uploading[emptyIdx],
          onTap: () => onPick(emptyIdx),
        ),
      );
    }

    return SizedBox(
      height: 112,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(children: rowChildren),
      ),
    );
  }
}

class _PlacePhotoTile extends StatelessWidget {
  final String? imageUrl;
  final bool isLoading;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  const _PlacePhotoTile({
    required this.imageUrl,
    required this.isLoading,
    required this.onTap,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 104,
      height: 104,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Material(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            elevation: 0,
            child: InkWell(
              onTap: isLoading ? null : onTap,
              borderRadius: BorderRadius.circular(14),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    (imageUrl != null && imageUrl!.isNotEmpty)
                        ? InnDataAwareImage(
                            imageUrl: imageUrl!,
                            fit: BoxFit.cover,
                            placeholder: ColoredBox(color: Colors.grey.shade100),
                            errorWidget: Container(
                              color: Colors.grey.shade100,
                              alignment: Alignment.center,
                              child: Icon(Icons.image_outlined,
                                  size: 30, color: Colors.grey.shade400),
                            ),
                          )
                        : Container(
                            color: Colors.grey.shade100,
                            alignment: Alignment.center,
                            child: Icon(Icons.image_outlined,
                                size: 30, color: Colors.grey.shade400),
                          ),
                    if (isLoading)
                      Container(
                        color: Colors.black.withOpacity(0.28),
                        alignment: Alignment.center,
                        child: const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            top: -8,
            right: -8,
            child: GestureDetector(
              onTap: isLoading ? null : onRemove,
              child: Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.65),
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 1.2),
                ),
                child: const Icon(Icons.close, size: 14, color: Colors.white),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AddPlacePhotoTile extends StatelessWidget {
  final int remaining;
  final int total;
  final bool isLoading;
  final VoidCallback onTap;

  const _AddPlacePhotoTile({
    required this.remaining,
    required this.total,
    required this.isLoading,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 104,
      height: 104,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: isLoading ? null : onTap,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            decoration: BoxDecoration(
              color: Colors.grey.shade50,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: Colors.grey.shade300,
                width: 1.2,
              ),
            ),
            child: isLoading
                ? const Center(
                    child: SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  )
                : Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.add_photo_alternate_outlined,
                          size: 30, color: Colors.grey.shade500),
                      const SizedBox(height: 6),
                      Text(
                        '$remaining/$total',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w500,
                          color: Colors.grey.shade600,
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

class _OperatingHoursRow extends StatelessWidget {
  final String day;
  final DayHours hours;
  final ValueChanged<bool> onToggle;
  final VoidCallback onPickOpen;
  final VoidCallback onPickClose;
  final String Function(String?) formatTime;

  const _OperatingHoursRow({
    required this.day,
    required this.hours,
    required this.onToggle,
    required this.onPickOpen,
    required this.onPickClose,
    required this.formatTime,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      VendorLanguageController.isArabic
                          ? ({
                              'sun': 'الأحد',
                              'mon': 'الاثنين',
                              'tue': 'الثلاثاء',
                              'wed': 'الأربعاء',
                              'thu': 'الخميس',
                              'fri': 'الجمعة',
                              'sat': 'السبت',
                            }[day] ??
                              kWeekdayLabels[day]!)
                          : kWeekdayLabels[day]!,
                      style: const TextStyle(
                          fontWeight: FontWeight.w600, fontSize: 15),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      hours.isOpen
                          ? vendorText(context, 'Open', 'مفتوح')
                          : vendorText(context, 'Closed', 'مغلق'),
                      style:
                          TextStyle(fontSize: 13, color: Colors.grey.shade600),
                    ),
                  ],
                ),
              ),
              _ModernSwitch(value: hours.isOpen, onChanged: onToggle),
            ],
          ),
          if (hours.isOpen) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: onPickOpen,
                    icon: const Icon(Icons.schedule, size: 18),
                    label: Text(formatTime(hours.openTime)),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.grey.shade800,
                      padding: const EdgeInsets.symmetric(vertical: 10),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: onPickClose,
                    icon: const Icon(Icons.schedule, size: 18),
                    label: Text(formatTime(hours.closeTime)),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.grey.shade800,
                      padding: const EdgeInsets.symmetric(vertical: 10),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _ModernSwitch extends StatelessWidget {
  final bool value;
  final ValueChanged<bool> onChanged;

  const _ModernSwitch({
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Switch(
      value: value,
      onChanged: onChanged,
      activeColor: Colors.white,
      activeTrackColor: innGreen,
      inactiveThumbColor: Colors.white,
      inactiveTrackColor: const Color(0xFFE5E7EB),
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
    );
  }
}
