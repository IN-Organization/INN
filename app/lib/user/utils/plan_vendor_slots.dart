/// Whether the host plan flow should open the time-slot bottom sheet for [vendor].
///
/// Dashboard-created partners often have `is_reservable = false` while still having
/// weekly hours; treat any open day in [operatingHours] as bookable.
bool vendorAcceptsPlanSlotPick(Map<String, dynamic> vendor) {
  if (vendor['isReservable'] == true || vendor['is_reservable'] == true) {
    return true;
  }

  final oh = vendor['operatingHours'] ?? vendor['operating_hours'];
  if (oh is Map) {
    for (final entry in oh.entries) {
      final day = entry.value;
      if (day is Map && (day['isOpen'] == true || day['is_open'] == true)) {
        return true;
      }
    }
  }

  return false;
}
