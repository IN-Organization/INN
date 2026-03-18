import 'package:flutter/material.dart';
import 'package:app/models/user_model.dart';
import 'package:app/models/operating_hours.dart';
import 'package:app/app_colors.dart';
import 'package:app/services/auth_service.dart';
import 'package:app/services/storage_service.dart';
import 'package:app/vendor/pages/vendor_onboarding_screen.dart';

class VendorProfileEditScreen extends StatefulWidget {
  final AppUser vendor;
  final void Function(AppUser updatedVendor) onSaved;

  const VendorProfileEditScreen({
    Key? key,
    required this.vendor,
    required this.onSaved,
  }) : super(key: key);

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
  final _emailController = TextEditingController();
  final _defaultCapacityController = TextEditingController();
  final _priceRangeMinController = TextEditingController();
  final _storageService = StorageService();

  late Map<String, DayHours> _operatingHours;
  late Set<String> _selectedCategories;
  String? _selectedLocation;
  bool _isSaving = false;
  String? _profilePhotoUrl;
  final List<String?> _placePhotoUrls = [null, null, null, null];
  final List<bool> _placeUploading = [false, false, false, false];
  bool _profileUploading = false;
  bool _isReservable = false;
  int _reservationSlotMinutes = 60;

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
    _emailController.text = widget.vendor.email;
    _defaultCapacityController.text =
        (widget.vendor.defaultCapacity ?? 50).toString();
    _profilePhotoUrl = widget.vendor.profilePhotoUrl;
    final placeUrls = widget.vendor.placePhotoUrls ?? [];
    for (var i = 0; i < 4 && i < placeUrls.length; i++)
      _placePhotoUrls[i] = placeUrls[i];
    _operatingHours = Map.fromEntries(
      kWeekdayKeys.map((k) => MapEntry(
          k, widget.vendor.effectiveOperatingHours[k] ?? const DayHours())),
    );
    _isReservable = widget.vendor.isReservable ?? false;
    final slot = widget.vendor.reservationSlotMinutes ?? 60;
    _reservationSlotMinutes =
        _slotOptions.any((o) => o.minutes == slot) ? slot : 60;
    _selectedCategories = Set.from(widget.vendor.activityCategories ?? []);
    _selectedLocation = widget.vendor.venueLocation;
    if (widget.vendor.priceRangeMin != null)
      _priceRangeMinController.text = widget.vendor.priceRangeMin.toString();
  }

  @override
  void dispose() {
    _businessNameController.dispose();
    _descriptionController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _defaultCapacityController.dispose();
    _priceRangeMinController.dispose();
    super.dispose();
  }

  Future<void> _pickAndUploadProfile() async {
    if (_profileUploading) return;
    setState(() => _profileUploading = true);
    try {
      final url = await _storageService.pickAndUploadProfile(widget.vendor.uid);
      if (mounted && url != null) setState(() => _profilePhotoUrl = url);
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Profile photo updated')));
    } catch (e) {
      if (mounted) {
        final msg = '$e'.contains('object-not-found') ||
                '$e'.contains('permission-denied')
            ? 'Upload failed. In Firebase Console → Storage → Rules, allow write to vendors/{userId} for authenticated users.'
            : 'Upload failed: $e';
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(msg), duration: const Duration(seconds: 5)));
      }
    }
    if (mounted) setState(() => _profileUploading = false);
  }

  Future<void> _pickAndUploadPlace(int index) async {
    if (_placeUploading[index]) return;
    setState(() => _placeUploading[index] = true);
    try {
      final url = await _storageService.pickAndUploadPlacePhoto(
          widget.vendor.uid, index);
      if (mounted && url != null) setState(() => _placePhotoUrls[index] = url);
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Photo added')));
    } catch (e) {
      if (mounted) {
        final msg = '$e'.contains('object-not-found') ||
                '$e'.contains('permission-denied')
            ? 'Upload failed. In Firebase Console → Storage → Rules, allow write to vendors/{userId} for authenticated users.'
            : 'Upload failed: $e';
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
    final period = h < 12 ? 'AM' : 'PM';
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

  Future<void> _save() async {
    if (!_formKey.currentState!.validate() || _isSaving) return;
    setState(() => _isSaving = true);
    try {
      final capacity = int.tryParse(_defaultCapacityController.text.trim());
      final placeUrls = _placePhotoUrls.whereType<String>().toList();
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
        placePhotoUrls: placeUrls.isEmpty ? null : placeUrls,
        operatingHours: _operatingHours,
        isReservable: _isReservable,
        reservationSlotMinutes: _isReservable ? _reservationSlotMinutes : null,
        activityCategories: _selectedCategories.isEmpty
            ? null
            : (List<String>.from(_selectedCategories)..sort()),
        venueLocation:
            _selectedLocation?.isEmpty ?? true ? null : _selectedLocation,
        priceRangeMin: int.tryParse(_priceRangeMinController.text.trim()),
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
        placePhotoUrls: placeUrls.isEmpty ? null : placeUrls,
        operatingHours: _operatingHours,
        isReservable: _isReservable,
        reservationSlotMinutes: _isReservable ? _reservationSlotMinutes : null,
        activityCategories: _selectedCategories.isEmpty
            ? null
            : (List<String>.from(_selectedCategories)..sort()),
        venueLocation:
            _selectedLocation?.isEmpty ?? true ? null : _selectedLocation,
        priceRangeMin: int.tryParse(_priceRangeMinController.text.trim()),
      );
      if (mounted) {
        widget.onSaved(updated);
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Profile saved')));
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Failed to save: $e')));
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade50,
      appBar: AppBar(
        title: const Text('Edit Profile'),
        backgroundColor: innGreen,
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          TextButton(
            onPressed: _isSaving ? null : _save,
            child: _isSaving
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: Colors.white))
                : const Text('Save',
                    style: TextStyle(
                        color: Colors.white, fontWeight: FontWeight.w600)),
          ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 40),
          children: [
            _sectionTitle('Profile photo'),
            const SizedBox(height: 8),
            Text(
              'Choose an image from your phone. It will upload when you tap below.',
              style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
            ),
            const SizedBox(height: 14),
            _ImagePickCard(
              label: 'Profile photo',
              imageUrl: _profilePhotoUrl,
              isLoading: _profileUploading,
              onTap: _pickAndUploadProfile,
              onRemove:
                  (_profilePhotoUrl != null && _profilePhotoUrl!.isNotEmpty)
                      ? _removeProfilePhoto
                      : null,
            ),
            const SizedBox(height: 24),
            _sectionTitle('Place photos (up to 4)'),
            const SizedBox(height: 8),
            Text(
                'Choose photos from your phone to show your place. Tap a slot to add or change.',
                style: TextStyle(fontSize: 13, color: Colors.grey.shade600)),
            const SizedBox(height: 14),
            LayoutBuilder(
              builder: (context, constraints) {
                const spacing = 10.0;
                const rowCount = 2;
                final cellWidth = (constraints.maxWidth - spacing) / 2;
                final cellHeight = 180.0;
                final gridHeight = rowCount * cellHeight + spacing;
                final ratio = cellWidth / cellHeight;
                return SizedBox(
                  height: gridHeight,
                  child: GridView.count(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    crossAxisCount: 2,
                    mainAxisSpacing: spacing,
                    crossAxisSpacing: spacing,
                    childAspectRatio: ratio,
                    children: List.generate(
                        4,
                        (i) => _ImagePickCard(
                              label: 'Photo ${i + 1}',
                              imageUrl: _placePhotoUrls[i],
                              isLoading: _placeUploading[i],
                              onTap: () => _pickAndUploadPlace(i),
                              onRemove: () => _removePlacePhoto(i),
                            )),
                  ),
                );
              },
            ),
            const SizedBox(height: 28),
            _sectionTitle('Business Information'),
            const SizedBox(height: 12),
            TextFormField(
              controller: _businessNameController,
              decoration: const InputDecoration(
                labelText: 'Business Name',
                border: OutlineInputBorder(),
                filled: true,
                fillColor: Colors.white,
              ),
              textCapitalization: TextCapitalization.words,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _descriptionController,
              decoration: const InputDecoration(
                labelText: 'Description',
                border: OutlineInputBorder(),
                filled: true,
                fillColor: Colors.white,
                alignLabelWithHint: true,
              ),
              maxLines: 3,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _phoneController,
              decoration: const InputDecoration(
                labelText: 'Phone',
                border: OutlineInputBorder(),
                filled: true,
                fillColor: Colors.white,
              ),
              keyboardType: TextInputType.phone,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _emailController,
              decoration: const InputDecoration(
                labelText: 'Email',
                border: OutlineInputBorder(),
                filled: true,
                fillColor: Colors.white,
              ),
              keyboardType: TextInputType.emailAddress,
              readOnly: true,
            ),
            const SizedBox(height: 28),
            _sectionTitle('Discovery & filtering'),
            const SizedBox(height: 6),
            Text(
              'Used in the user app to filter and find your venue.',
              style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
            ),
            const SizedBox(height: 12),
            Text('Partner categories',
                style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey.shade800)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: kActivityCategories.map((cat) {
                final selected = _selectedCategories.contains(cat);
                return FilterChip(
                  label: Text(cat, style: const TextStyle(fontSize: 13)),
                  selected: selected,
                  onSelected: (v) {
                    setState(() {
                      if (v) {
                        _selectedCategories
                          ..clear()
                          ..add(cat);
                      } else {
                        _selectedCategories.remove(cat);
                      }
                    });
                  },
                  selectedColor: innGreen.withOpacity(0.3),
                  checkmarkColor: innGreen,
                );
              }).toList(),
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              value: _selectedLocation != null &&
                      kVenueLocationOptions.contains(_selectedLocation)
                  ? _selectedLocation
                  : null,
              decoration: const InputDecoration(
                labelText: 'Location (area)',
                border: OutlineInputBorder(),
                filled: true,
                fillColor: Colors.white,
              ),
              items: kVenueLocationOptions
                  .map((loc) => DropdownMenuItem(value: loc, child: Text(loc)))
                  .toList(),
              onChanged: (v) => setState(() => _selectedLocation = v),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _priceRangeMinController,
              decoration: const InputDecoration(
                labelText: 'Price (starting from)',
                hintText: '0',
                border: OutlineInputBorder(),
                filled: true,
                fillColor: Colors.white,
                prefixText: 'EGP ',
              ),
              keyboardType: TextInputType.number,
            ),
            const SizedBox(height: 28),
            _sectionTitle('Operating Hours'),
            const SizedBox(height: 6),
            Text(
              'Set open/closed and times for each day. These hours define when slots are available for booking.',
              style: TextStyle(
                  fontSize: 13, color: Colors.grey.shade600, height: 1.3),
            ),
            const SizedBox(height: 16),
            Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                      color: Colors.black.withOpacity(0.06),
                      blurRadius: 12,
                      offset: const Offset(0, 2))
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Column(
                  children: [
                    for (int i = 0; i < kWeekdayKeys.length; i++) ...[
                      _OperatingHoursRow(
                        day: kWeekdayKeys[i],
                        hours: _operatingHours[kWeekdayKeys[i]]!,
                        onToggle: (v) {
                          final day = kWeekdayKeys[i];
                          final h = _operatingHours[day]!;
                          setState(() {
                            _operatingHours[day] = h.copyWith(
                              isOpen: v,
                              openTime: v ? (h.openTime ?? '08:00') : null,
                              closeTime: v ? (h.closeTime ?? '20:00') : null,
                            );
                          });
                        },
                        onPickOpen: () =>
                            _pickTime(context, kWeekdayKeys[i], true),
                        onPickClose: () =>
                            _pickTime(context, kWeekdayKeys[i], false),
                        formatTime: _formatTimeForDisplay,
                        isLast: i == kWeekdayKeys.length - 1,
                      ),
                      if (i < kWeekdayKeys.length - 1)
                        Divider(
                            height: 1,
                            indent: 16,
                            endIndent: 16,
                            color: Colors.grey.shade300),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 28),
            _sectionTitle('Reservations'),
            const SizedBox(height: 6),
            Text(
              'Allow customers to reserve time slots. Slot duration defines the length of each reservation.',
              style: TextStyle(
                  fontSize: 13, color: Colors.grey.shade600, height: 1.3),
            ),
            const SizedBox(height: 16),
            Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                      color: Colors.black.withOpacity(0.06),
                      blurRadius: 12,
                      offset: const Offset(0, 2))
                ],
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
                                  'Accept reservations',
                                  style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.grey.shade800),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  _isReservable
                                      ? 'Customers can book time slots'
                                      : 'Reservations are disabled',
                                  style: TextStyle(
                                      fontSize: 13,
                                      color: Colors.grey.shade600),
                                ),
                              ],
                            ),
                          ),
                          Switch(
                            value: _isReservable,
                            onChanged: (v) => setState(() => _isReservable = v),
                            activeColor: innGreen,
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
                              'Slot duration per reservation',
                              style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.grey.shade800),
                            ),
                            const SizedBox(height: 10),
                            DropdownButtonFormField<int>(
                              value: _reservationSlotMinutes,
                              decoration: const InputDecoration(
                                border: OutlineInputBorder(),
                                filled: true,
                                fillColor: Colors.white,
                                contentPadding: EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 12),
                              ),
                              items: _slotOptions
                                  .map((o) => DropdownMenuItem<int>(
                                      value: o.minutes, child: Text(o.label)))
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
            const SizedBox(height: 28),
            _sectionTitle('Default Settings'),
            const SizedBox(height: 12),
            TextFormField(
              controller: _defaultCapacityController,
              decoration: const InputDecoration(
                labelText: 'Default Capacity (guests)',
                border: OutlineInputBorder(),
                filled: true,
                fillColor: Colors.white,
              ),
              keyboardType: TextInputType.number,
              validator: (v) {
                final n = int.tryParse(v ?? '');
                if (n == null || n < 1) return 'Enter a valid number';
                return null;
              },
            ),
            const SizedBox(height: 32),
            SizedBox(
              height: 50,
              child: ElevatedButton(
                onPressed: _isSaving ? null : _save,
                style: ElevatedButton.styleFrom(
                  backgroundColor: innGreen,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
                child: _isSaving
                    ? const SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white))
                    : const Text('Save changes'),
              ),
            ),
          ],
        ),
      ),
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
}

class _ImagePickCard extends StatelessWidget {
  final String label;
  final String? imageUrl;
  final bool isLoading;
  final VoidCallback onTap;
  final VoidCallback? onRemove;

  const _ImagePickCard({
    required this.label,
    required this.imageUrl,
    required this.isLoading,
    required this.onTap,
    this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final hasImage = imageUrl != null && imageUrl!.isNotEmpty;
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(12),
      elevation: 2,
      shadowColor: Colors.black.withOpacity(0.06),
      child: InkWell(
        onTap: isLoading ? null : onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.grey.shade300),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AspectRatio(
                aspectRatio: 1.65,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: hasImage
                      ? Image.network(
                          imageUrl!,
                          fit: BoxFit.cover,
                          width: double.infinity,
                          errorBuilder: (_, __, ___) => _placeholder(),
                        )
                      : _placeholder(),
                ),
              ),
              const SizedBox(height: 6),
              if (isLoading)
                const SizedBox(
                  height: 20,
                  width: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              else
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    GestureDetector(
                      onTap: onTap,
                      child: Text(
                        hasImage ? 'Change' : 'Choose from gallery',
                        style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: innGreen),
                      ),
                    ),
                    if (hasImage && onRemove != null) ...[
                      const SizedBox(width: 12),
                      GestureDetector(
                        onTap: onRemove,
                        child: Text(
                          'Remove',
                          style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: Colors.red.shade700),
                        ),
                      ),
                    ],
                  ],
                ),
              const SizedBox(height: 2),
              Text(
                label,
                style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _placeholder() {
    return Container(
      color: Colors.grey.shade100,
      child: Icon(Icons.add_photo_alternate_outlined,
          size: 40, color: Colors.grey.shade400),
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
  final bool isLast;

  const _OperatingHoursRow({
    required this.day,
    required this.hours,
    required this.onToggle,
    required this.onPickOpen,
    required this.onPickClose,
    required this.formatTime,
    required this.isLast,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 12, 16, isLast ? 12 : 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SizedBox(
                width: 96,
                child: Text(
                  kWeekdayLabels[day]!,
                  style: const TextStyle(
                      fontWeight: FontWeight.w600, fontSize: 15),
                ),
              ),
              Switch(
                  value: hours.isOpen,
                  onChanged: onToggle,
                  activeColor: innGreen),
              const SizedBox(width: 8),
              Text(
                hours.isOpen ? 'Open' : 'Closed',
                style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
              ),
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
