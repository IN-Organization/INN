import 'package:flutter/material.dart';
import 'package:app/models/user_model.dart';
import 'package:app/app_colors.dart';
import 'package:app/services/auth_service.dart';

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

  /// Returns true if vendor has already completed onboarding (description, capacity, category, location, price).
  static bool isComplete(AppUser vendor) {
    final hasDescription =
        vendor.description != null && vendor.description!.trim().isNotEmpty;
    final hasCapacity =
        vendor.defaultCapacity != null && vendor.defaultCapacity! > 0;
    final hasCategory =
        vendor.partnerCategory != null && vendor.partnerCategory!.isNotEmpty;
    final hasLocation =
        vendor.businessAddress != null && vendor.businessAddress!.isNotEmpty;
    final hasPrice = vendor.priceRangeMin != null;
    return hasDescription &&
        hasCapacity &&
        hasCategory &&
        hasLocation &&
        hasPrice;
  }

  @override
  State<VendorOnboardingScreen> createState() => _VendorOnboardingScreenState();
}

class _VendorOnboardingScreenState extends State<VendorOnboardingScreen> {
  final _authService = AuthService();
  final _formKey = GlobalKey<FormState>();
  final _descriptionController = TextEditingController();
  final _capacityController = TextEditingController();
  final _priceController = TextEditingController();

  String? _selectedPartnerCategory;
  String? _selectedLocation;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _descriptionController.text = widget.vendor.description ?? '';
    _capacityController.text = (widget.vendor.defaultCapacity ?? 50).toString();
    _selectedPartnerCategory = widget.vendor.partnerCategory;
    _selectedLocation = widget.vendor.businessAddress;
    if (widget.vendor.priceRangeMin != null) {
      _priceController.text = widget.vendor.priceRangeMin.toString();
    }
  }

  @override
  void dispose() {
    _descriptionController.dispose();
    _capacityController.dispose();
    _priceController.dispose();
    super.dispose();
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
    final price = int.tryParse(_priceController.text.trim());
    if (price == null || price < 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter a valid price')),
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
      await _authService.updateVendorProfile(
        uid: widget.vendor.uid,
        description: description,
        defaultCapacity: capacity,
        partnerCategory: _selectedPartnerCategory,
        businessAddress: _selectedLocation,
        priceRangeMin: price,
      );
      final updated = widget.vendor.copyWith(
        description: description,
        defaultCapacity: capacity,
        partnerCategory: _selectedPartnerCategory,
        businessAddress: _selectedLocation,
        priceRangeMin: price,
      );
      if (mounted) {
        widget.onComplete(updated);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content:
                  Text('Profile saved. You can now be discovered by users.')),
        );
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
    return Scaffold(
      backgroundColor: Colors.grey.shade50,
      appBar: AppBar(
        title: const Text('Complete your vendor profile'),
        backgroundColor: innGreen,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 40),
          children: [
            Text(
              'Add details so users can find and filter your vendor.',
              style: TextStyle(
                  fontSize: 15, color: Colors.grey.shade700, height: 1.4),
            ),
            const SizedBox(height: 28),
            _sectionTitle('Description'),
            const SizedBox(height: 6),
            Text(
              'Describe your vendor for users.',
              style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _descriptionController,
              decoration: const InputDecoration(
                labelText: 'Description',
                hintText: 'e.g. A cozy cafe with outdoor seating...',
                border: OutlineInputBorder(),
                filled: true,
                fillColor: Colors.white,
                alignLabelWithHint: true,
              ),
              maxLines: 3,
              validator: (v) {
                if (v == null || v.trim().isEmpty) return 'Enter a description';
                return null;
              },
            ),
            const SizedBox(height: 28),
            _sectionTitle('Capacity'),
            const SizedBox(height: 6),
            Text(
              'Default number of guests your vendor can accommodate.',
              style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _capacityController,
              decoration: const InputDecoration(
                labelText: 'Capacity (guests)',
                hintText: '50',
                border: OutlineInputBorder(),
                filled: true,
                fillColor: Colors.white,
              ),
              keyboardType: TextInputType.number,
              validator: (v) {
                final n = int.tryParse(v ?? '');
                if (n == null || n < 1) {
                  return 'Enter a valid capacity (at least 1)';
                }
                return null;
              },
            ),
            const SizedBox(height: 28),
            _sectionTitle('Partner category'),
            const SizedBox(height: 6),
            DropdownButtonFormField<String>(
              value: _selectedPartnerCategory,
              decoration: const InputDecoration(
                labelText: 'Category',
                border: OutlineInputBorder(),
                filled: true,
                fillColor: Colors.white,
              ),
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
            const SizedBox(height: 28),
            _sectionTitle('Location'),
            const SizedBox(height: 6),
            Text(
              'Where is your vendor located?',
              style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: _selectedLocation != null &&
                      kVendorLocationOptions.contains(_selectedLocation)
                  ? _selectedLocation
                  : null,
              decoration: const InputDecoration(
                labelText: 'Area',
                border: OutlineInputBorder(),
                filled: true,
                fillColor: Colors.white,
              ),
              items: kVendorLocationOptions
                  .map((loc) => DropdownMenuItem(value: loc, child: Text(loc)))
                  .toList(),
              onChanged: (v) => setState(() => _selectedLocation = v),
              validator: (v) =>
                  (v == null || v.isEmpty) ? 'Select a location' : null,
            ),
            const SizedBox(height: 28),
            _sectionTitle('Price'),
            const SizedBox(height: 6),
            Text(
              'Price of the location (e.g. starting price per person or per session).',
              style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _priceController,
              decoration: const InputDecoration(
                labelText: 'Price (starting from)',
                hintText: '0',
                border: OutlineInputBorder(),
                filled: true,
                fillColor: Colors.white,
                prefixText: 'EGP ',
              ),
              keyboardType: TextInputType.number,
              validator: (v) {
                final n = int.tryParse(v ?? '');
                if (n == null || n < 0) return 'Enter a valid price';
                return null;
              },
            ),
            const SizedBox(height: 36),
            SizedBox(
              height: 52,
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
                            strokeWidth: 2, color: Colors.white),
                      )
                    : const Text('Save and continue'),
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
