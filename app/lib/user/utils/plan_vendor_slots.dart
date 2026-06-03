/// Whether the host plan flow should open the time-slot bottom sheet for [vendor].
///
/// Requires explicit `isReservable: true` (partner "Opened" toggle on home).
bool vendorAcceptsPlanSlotPick(Map<String, dynamic> vendor) {
  return vendor['isReservable'] == true || vendor['is_reservable'] == true;
}

/// Same rule for direct activity booking UI.
bool vendorIsOpenForReservations(Map<String, dynamic> vendor) {
  return vendorAcceptsPlanSlotPick(vendor);
}
