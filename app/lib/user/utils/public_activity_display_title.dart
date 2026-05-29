/// Display title for a public activity listing map from the API.
class PublicActivityDisplayTitle {
  PublicActivityDisplayTitle._();

  static String _str(Map<String, dynamic> m, List<String> keys) {
    for (final k in keys) {
      final o = m[k];
      if (o == null) continue;
      final s = o.toString().trim();
      if (s.isNotEmpty) return s;
    }
    return '';
  }

  /// User-facing post text: stored [title], then offering name, then fallback.
  static String fromListing(Map<String, dynamic> listing) {
    final title = _str(listing, ['title']).trim();
    if (title.isNotEmpty) return title;
    return offeringDefault(listing);
  }

  /// Default post text from the vendor offering (before user customization).
  static String offeringDefault(Map<String, dynamic> listing) {
    final offering =
        _str(listing, ['offeringName', 'offering_name']).trim();
    if (offering.isNotEmpty) return offering;
    return 'Activity';
  }
}
