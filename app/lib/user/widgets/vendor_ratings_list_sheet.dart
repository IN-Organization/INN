import 'package:flutter/material.dart';
import 'package:app/app_colors.dart';
import 'package:app/services/inn_api_service.dart';
import 'package:app/widgets/inn_profile_photo.dart';

String _ratingStr(Map<String, dynamic> m, List<String> keys) {
  for (final k in keys) {
    final o = m[k];
    if (o == null) continue;
    final s = o.toString().trim();
    if (s.isNotEmpty) return s;
  }
  return '';
}

int _ratingStars(Map<String, dynamic> m) {
  final raw = m['stars'];
  if (raw is num) return raw.toInt().clamp(0, 5);
  return int.tryParse(raw?.toString() ?? '')?.clamp(0, 5) ?? 0;
}

/// Bottom sheet listing users who rated a vendor (stars + optional comment).
Future<void> showVendorRatingsListSheet({
  required BuildContext context,
  required String vendorId,
  String? vendorName,
  List<Map<String, dynamic>>? initialRatings,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) {
      return _VendorRatingsListSheet(
        vendorId: vendorId.trim(),
        vendorName: vendorName?.trim(),
        initialRatings: initialRatings,
      );
    },
  );
}

class _VendorRatingsListSheet extends StatefulWidget {
  final String vendorId;
  final String? vendorName;
  final List<Map<String, dynamic>>? initialRatings;

  const _VendorRatingsListSheet({
    required this.vendorId,
    this.vendorName,
    this.initialRatings,
  });

  @override
  State<_VendorRatingsListSheet> createState() =>
      _VendorRatingsListSheetState();
}

class _VendorRatingsListSheetState extends State<_VendorRatingsListSheet> {
  final InnApiService _api = InnApiService();
  late Future<List<Map<String, dynamic>>> _future;

  @override
  void initState() {
    super.initState();
    _future = _api.getVendorRatings(
      widget.vendorId,
      preloaded: widget.initialRatings,
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final sub = Theme.of(context).brightness == Brightness.dark
        ? Colors.grey.shade400
        : Colors.grey.shade600;
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final title = (widget.vendorName ?? '').isNotEmpty
        ? 'Ratings for ${widget.vendorName}'
        : 'Ratings';

    return Material(
      color: cs.surface,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: EdgeInsets.only(bottom: 40 + bottomInset),
        child: SafeArea(
          top: false,
          bottom: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 10),
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: cs.outline.withOpacity(0.25),
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 12, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      onPressed: () => Navigator.of(context).pop(),
                      icon: Icon(Icons.close_rounded, color: sub),
                    ),
                  ],
                ),
              ),
              Flexible(
                child: FutureBuilder<List<Map<String, dynamic>>>(
                  future: _future,
                  builder: (context, snap) {
                    if (snap.connectionState == ConnectionState.waiting) {
                      return const Padding(
                        padding: EdgeInsets.all(32),
                        child: Center(
                          child: CircularProgressIndicator(color: innGreen),
                        ),
                      );
                    }
                    if (snap.hasError) {
                      return Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          'Could not load ratings.',
                          style: TextStyle(color: sub),
                          textAlign: TextAlign.center,
                        ),
                      );
                    }
                    final items = snap.data ?? const [];
                    if (items.isEmpty) {
                      return Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          'No ratings yet.',
                          style: TextStyle(color: sub),
                          textAlign: TextAlign.center,
                        ),
                      );
                    }
                    return ListView.separated(
                      shrinkWrap: true,
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                      itemCount: items.length,
                      separatorBuilder: (_, __) => Divider(
                        height: 20,
                        color: cs.outline.withOpacity(0.12),
                      ),
                      itemBuilder: (_, index) {
                        final row = items[index];
                        final fullName = _ratingStr(row, [
                          'fullName',
                          'full_name',
                        ]);
                        final username = _ratingStr(row, ['username']);
                        final photo = _ratingStr(row, [
                          'profilePhotoUrl',
                          'profile_photo_url',
                        ]);
                        final comment = _ratingStr(row, ['comment']);
                        final stars = _ratingStars(row);
                        final displayName =
                            fullName.isNotEmpty ? fullName : 'User';
                        final handle = username.isNotEmpty ? '@$username' : '';

                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(999),
                              child: InnProfilePhoto(
                                key: ValueKey(
                                  'vendor-rating-${row['id'] ?? index}',
                                ),
                                profilePhotoUrl:
                                    photo.isEmpty ? null : photo,
                                width: 44,
                                height: 44,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    displayName,
                                    style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  if (handle.isNotEmpty) ...[
                                    const SizedBox(height: 2),
                                    Text(
                                      handle,
                                      style: TextStyle(
                                        fontSize: 13,
                                        color: sub,
                                      ),
                                    ),
                                  ],
                                  const SizedBox(height: 6),
                                  Row(
                                    children: List.generate(5, (i) {
                                      final filled = stars >= i + 1;
                                      return Icon(
                                        filled
                                            ? Icons.star_rounded
                                            : Icons.star_outline_rounded,
                                        size: 16,
                                        color: filled
                                            ? Colors.amber.shade700
                                            : cs.outline.withOpacity(0.35),
                                      );
                                    }),
                                  ),
                                  if (comment.isNotEmpty) ...[
                                    const SizedBox(height: 8),
                                    Text(
                                      comment,
                                      style: TextStyle(
                                        fontSize: 14,
                                        height: 1.35,
                                        color: cs.onSurface.withOpacity(0.85),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
