import 'package:flutter/material.dart';
import 'package:app/models/user_model.dart';
import 'package:app/app_colors.dart';
import 'package:app/services/auth_service.dart';
import 'package:app/services/storage_service.dart';
import 'package:app/widgets/auth_widgets.dart';
import 'package:app/widgets/inn_data_aware_image.dart';

/// Activity categories for vendor filtering (user app).
const List<String> kActivityCategories = [
  'Restaurants',
  'Cafés',
  'Dessert',
  'Padel',
  'Football',
  'Gym',
  'Bowling',
  'Billiards',
  'Cinema',
  'Gaming / VR',
  'Escape Room',
  'Parks / Outdoor',
  'Boat Trip',
];

/// Location options for vendor.
const List<String> kVendorLocationOptions = [
  'New Cairo',
  'Maadi',
  'Zamalek',
  'El Sheikh Zayed',
];

class VendorOnboardingScreen extends StatefulWidget {
  final AppUser vendor;
  final void Function(AppUser updatedVendor) onComplete;

  const VendorOnboardingScreen({
    super.key,
    required this.vendor,
    required this.onComplete,
  });

  /// Returns true if vendor has already completed onboarding
  /// (partner name, description, capacity, category, location).
  static bool isComplete(AppUser vendor) {
    final hasPartnerName =
        vendor.businessName != null && vendor.businessName!.trim().isNotEmpty;
    final hasDescription =
        vendor.description != null && vendor.description!.trim().isNotEmpty;
    final hasCapacity =
        vendor.defaultCapacity != null && vendor.defaultCapacity! > 0;
    final hasCategory =
        vendor.partnerCategory != null && vendor.partnerCategory!.isNotEmpty;
    final hasLocation =
        vendor.businessAddress != null && vendor.businessAddress!.isNotEmpty;
    return hasPartnerName &&
        hasDescription &&
        hasCapacity &&
        hasCategory &&
        hasLocation;
  }

  @override
  State<VendorOnboardingScreen> createState() => _VendorOnboardingScreenState();
}

class _VendorOnboardingScreenState extends State<VendorOnboardingScreen> {
  final _authService = AuthService();
  final _storageService = StorageService();
  final _formKey = GlobalKey<FormState>();
  final _partnerNameController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _capacityController = TextEditingController();
  final _locationLinkController = TextEditingController();

  String? _selectedPartnerCategory;
  String? _selectedLocation;
  final List<String?> _placePhotoUrls = [null, null, null];
  final List<bool> _placeUploading = [false, false, false];
  String? _coverPhotoUrl;
  bool _coverUploading = false;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _partnerNameController.text = widget.vendor.businessName ?? '';
    _descriptionController.text = widget.vendor.description ?? '';
    _capacityController.text = (widget.vendor.defaultCapacity ?? 50).toString();
    _selectedPartnerCategory = widget.vendor.partnerCategory;
    _selectedLocation = widget.vendor.businessAddress;
    _locationLinkController.text = widget.vendor.locationLink ?? '';
    _coverPhotoUrl = widget.vendor.coverPhotoUrl;
    final placeUrls = widget.vendor.placePhotoUrls ?? [];
    for (var i = 0; i < _placePhotoUrls.length && i < placeUrls.length; i++) {
      _placePhotoUrls[i] = placeUrls[i];
    }
  }

  @override
  void dispose() {
    _partnerNameController.dispose();
    _descriptionController.dispose();
    _capacityController.dispose();
    _locationLinkController.dispose();
    super.dispose();
  }

  Future<void> _pickAndUploadCover() async {
    if (_coverUploading) return;
    setState(() => _coverUploading = true);
    try {
      final url = await _storageService.pickAndUploadCover(widget.vendor.uid);
      if (mounted && url != null) setState(() => _coverPhotoUrl = url);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Cover upload failed: $e')),
      );
    } finally {
      if (mounted) setState(() => _coverUploading = false);
    }
  }

  Future<void> _pickAndUploadPlace(int index) async {
    if (_placeUploading[index]) return;
    setState(() => _placeUploading[index] = true);
    try {
      final url = await _storageService.pickAndUploadPlacePhoto(
        widget.vendor.uid,
        index,
      );
      if (mounted && url != null) {
        setState(() => _placePhotoUrls[index] = url);
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Upload failed: $e')),
      );
    } finally {
      if (mounted) setState(() => _placeUploading[index] = false);
    }
  }

  void _removePlacePhoto(int index) {
    setState(() => _placePhotoUrls[index] = null);
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedPartnerCategory == null || _selectedPartnerCategory!.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Select a partner category')),
      );
      return;
    }
    if (_selectedLocation == null || _selectedLocation!.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Select a location')),
      );
      return;
    }
    final capacity = int.tryParse(_capacityController.text.trim());
    if (capacity == null || capacity < 1) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter a valid capacity (at least 1)')),
      );
      return;
    }
    final partnerName = _partnerNameController.text.trim();
    if (partnerName.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter partner name')),
      );
      return;
    }
    final description = _descriptionController.text.trim();
    if (description.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter a description')),
      );
      return;
    }

    setState(() => _isSaving = true);
    try {
      final placeUrls = _placePhotoUrls.whereType<String>().toList();
      await _authService.updateVendorProfile(
        uid: widget.vendor.uid,
        businessName: partnerName,
        description: description,
        defaultCapacity: capacity,
        partnerCategory: _selectedPartnerCategory,
        businessAddress: _selectedLocation,
        locationLink: _locationLinkController.text.trim(),
        coverPhotoUrl: _coverPhotoUrl,
        placePhotoUrls: placeUrls.isEmpty ? null : placeUrls,
      );
      final updated = widget.vendor.copyWith(
        businessName: partnerName,
        description: description,
        defaultCapacity: capacity,
        partnerCategory: _selectedPartnerCategory,
        businessAddress: _selectedLocation,
        locationLink: _locationLinkController.text.trim().isEmpty
            ? null
            : _locationLinkController.text.trim(),
        coverPhotoUrl: _coverPhotoUrl,
        placePhotoUrls: placeUrls.isEmpty ? null : placeUrls,
      );
      if (mounted) {
        widget.onComplete(updated);
        if (Navigator.of(context).canPop()) {
          Navigator.of(context).pop();
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
                content:
                    Text('Profile saved. You can now be discovered by users.')),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to save: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final fieldDecoration = InputDecoration(
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(
          color: cs.outline.withOpacity(0.45),
          width: 1,
        ),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(
          color: cs.outline.withOpacity(0.45),
          width: 1,
        ),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(
          color: cs.primary,
          width: 1,
        ),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: Colors.red, width: 1),
      ),
      filled: true,
      fillColor: cs.surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      isDense: true,
    );

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        toolbarHeight: 100,
        leading: Padding(
          padding: const EdgeInsets.only(top: 44, left: 8),
          child: IconButton(
            icon: Icon(Icons.chevron_left_rounded, color: cs.onSurface, size: 32),
            onPressed: () => Navigator.of(context).pop(),
          ),
        ),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 40),
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Complete your vendor profile',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: cs.onSurface,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'Add details so users can find and filter your vendor.',
                  style: TextStyle(
                    fontSize: 13,
                    color: cs.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            CustomTextField(
              label: 'Partner Name',
              hintText: 'Enter your partner name',
              controller: _partnerNameController,
              validator: (v) {
                if (v == null || v.trim().isEmpty) return 'Enter partner name';
                return null;
              },
            ),
            Padding(
              padding: const EdgeInsets.only(top: 24),
              child: Text(
                'Description',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: cs.onSurface,
                ),
              ),
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: _descriptionController,
              style: TextStyle(color: cs.onSurface),
              decoration: fieldDecoration.copyWith(
                hintText: 'e.g. A cozy cafe with outdoor seating...',
                alignLabelWithHint: true,
              ),
              maxLines: 3,
              validator: (v) {
                if (v == null || v.trim().isEmpty) return 'Enter a description';
                return null;
              },
            ),
            Padding(
              padding: const EdgeInsets.only(top: 24),
              child: Text(
                'Cover image',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: cs.onSurface,
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Wide photo shown on the Activities browse card.',
              style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant),
            ),
            const SizedBox(height: 10),
            AspectRatio(
              aspectRatio: 16 / 9,
              child: Material(
                color: cs.surface,
                borderRadius: BorderRadius.circular(14),
                child: InkWell(
                  onTap: _coverUploading ? null : _pickAndUploadCover,
                  borderRadius: BorderRadius.circular(14),
                  child: Ink(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: cs.outline.withOpacity(0.28),
                        width: 1.2,
                      ),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(13),
                      child: _coverPhotoUrl != null &&
                              _coverPhotoUrl!.isNotEmpty
                          ? Stack(
                              fit: StackFit.expand,
                              children: [
                                InnDataAwareImage(
                                  imageUrl: _coverPhotoUrl!,
                                  fit: BoxFit.cover,
                                  placeholder: ColoredBox(
                                    color: cs.surfaceContainerHighest,
                                  ),
                                  errorWidget: Icon(
                                    Icons.image_outlined,
                                    color: cs.onSurfaceVariant,
                                  ),
                                ),
                                if (_coverUploading)
                                  ColoredBox(
                                    color: Colors.black26,
                                    child: const Center(
                                      child: CircularProgressIndicator(),
                                    ),
                                  ),
                              ],
                            )
                          : Center(
                              child: _coverUploading
                                  ? const CircularProgressIndicator()
                                  : Icon(
                                      Icons.add_photo_alternate_outlined,
                                      size: 40,
                                      color: cs.onSurfaceVariant,
                                    ),
                            ),
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(top: 24),
              child: Text(
                'Place photos (up to 3)',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: cs.onSurface,
                ),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 104,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: 3,
                separatorBuilder: (_, __) => const SizedBox(width: 10),
                itemBuilder: (context, index) {
                  final imageUrl = _placePhotoUrls[index];
                  final hasImage = imageUrl != null && imageUrl.isNotEmpty;
                  return SizedBox(
                    width: 104,
                    height: 104,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Material(
                          color: cs.surface,
                          borderRadius: BorderRadius.circular(14),
                          child: InkWell(
                            onTap: _placeUploading[index]
                                ? null
                                : () => _pickAndUploadPlace(index),
                            borderRadius: BorderRadius.circular(14),
                            child: Container(
                              decoration: BoxDecoration(
                                color: cs.surface,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: cs.outline.withOpacity(0.28),
                                  width: 1.2,
                                ),
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(14),
                                child: Stack(
                                  fit: StackFit.expand,
                                  children: [
                                    if (hasImage)
                                      InnDataAwareImage(
                                        imageUrl: imageUrl!,
                                        fit: BoxFit.cover,
                                        placeholder:
                                            ColoredBox(color: cs.surfaceContainerHighest),
                                        errorWidget: Icon(
                                          Icons.image_outlined,
                                          size: 30,
                                          color: cs.onSurfaceVariant,
                                        ),
                                      )
                                    else
                                      Center(
                                        child: Icon(
                                          Icons.add_photo_alternate_outlined,
                                          size: 30,
                                          color: cs.onSurfaceVariant,
                                        ),
                                      ),
                                    if (_placeUploading[index])
                                      Container(
                                        color: Colors.black.withOpacity(0.22),
                                        child: const Center(
                                          child: SizedBox(
                                            width: 22,
                                            height: 22,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: Colors.white,
                                            ),
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                        if (hasImage)
                          Positioned(
                            top: -8,
                            right: -8,
                            child: GestureDetector(
                              onTap: _placeUploading[index]
                                  ? null
                                  : () => _removePlacePhoto(index),
                              child: Container(
                                width: 24,
                                height: 24,
                                decoration: BoxDecoration(
                                  color: Colors.black.withOpacity(0.65),
                                  shape: BoxShape.circle,
                                  border:
                                      Border.all(color: Colors.white, width: 1.2),
                                ),
                                child: const Icon(
                                  Icons.close,
                                  size: 14,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  );
                },
              ),
            ),
            CustomTextField(
              label: 'Capacity (guests)',
              hintText: '50',
              controller: _capacityController,
              keyboardType: TextInputType.number,
              validator: (v) {
                final n = int.tryParse(v ?? '');
                if (n == null || n < 1) {
                  return 'Enter a valid capacity (at least 1)';
                }
                return null;
              },
            ),
            Padding(
              padding: const EdgeInsets.only(top: 24),
              child: Text(
                'Category',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: cs.onSurface,
                ),
              ),
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              value: _selectedPartnerCategory,
              decoration: fieldDecoration.copyWith(hintText: 'Select category'),
              style: TextStyle(color: cs.onSurface),
              dropdownColor: cs.surface,
              hint: const Text('Select category'),
              isExpanded: true,
              items: kActivityCategories
                  .map((cat) => DropdownMenuItem(value: cat, child: Text(cat)))
                  .toList(),
              onChanged: (v) {
                setState(() {
                  _selectedPartnerCategory = v;
                });
              },
            ),
            Padding(
              padding: const EdgeInsets.only(top: 24),
              child: Text(
                'Area',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: cs.onSurface,
                ),
              ),
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              value: _selectedLocation != null &&
                      kVendorLocationOptions.contains(_selectedLocation)
                  ? _selectedLocation
                  : null,
              decoration: fieldDecoration.copyWith(hintText: 'Select location'),
              style: TextStyle(color: cs.onSurface),
              dropdownColor: cs.surface,
              items: kVendorLocationOptions
                  .map((loc) => DropdownMenuItem(value: loc, child: Text(loc)))
                  .toList(),
              onChanged: (v) => setState(() => _selectedLocation = v),
              validator: (v) =>
                  (v == null || v.isEmpty) ? 'Select a location' : null,
            ),
            CustomTextField(
              label: 'Location Link (Maps)',
              hintText: 'https://maps.google.com/...',
              controller: _locationLinkController,
              keyboardType: TextInputType.url,
            ),
            const SizedBox(height: 36),
            CustomButton(
              text: 'Save',
              onPressed: _save,
              isLoading: _isSaving,
              backgroundColor: innGreen,
            ),
          ],
        ),
      ),
    );
  }
}
