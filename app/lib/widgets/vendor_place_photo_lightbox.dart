import 'package:flutter/material.dart';
import 'package:app/widgets/inn_data_aware_image.dart';

/// Fullscreen swipe viewer for vendor place photos (matches user-facing booking vendor profile).
void showVendorPlacePhotoLightbox(
  BuildContext context, {
  required List<String> urls,
  int initialIndex = 0,
}) {
  if (urls.isEmpty) return;
  final i = initialIndex.clamp(0, urls.length - 1);
  showDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierColor: Colors.black.withOpacity(0.92),
    useSafeArea: false,
    builder: (dialogContext) {
      return Dialog(
        insetPadding: EdgeInsets.zero,
        backgroundColor: Colors.transparent,
        child: SizedBox(
          width: MediaQuery.sizeOf(dialogContext).width,
          height: MediaQuery.sizeOf(dialogContext).height,
          child: _VendorPlacePhotosLightbox(urls: urls, initialIndex: i),
        ),
      );
    },
  );
}

class _VendorPlacePhotosLightbox extends StatefulWidget {
  final List<String> urls;
  final int initialIndex;

  const _VendorPlacePhotosLightbox({
    required this.urls,
    required this.initialIndex,
  });

  @override
  State<_VendorPlacePhotosLightbox> createState() =>
      _VendorPlacePhotosLightboxState();
}

class _VendorPlacePhotosLightboxState extends State<_VendorPlacePhotosLightbox> {
  late final PageController _pageController;
  late int _current;

  @override
  void initState() {
    super.initState();
    _current = widget.initialIndex.clamp(0, widget.urls.length - 1);
    _pageController = PageController(initialPage: _current);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: Stack(
        fit: StackFit.expand,
        children: [
          PageView.builder(
            controller: _pageController,
            itemCount: widget.urls.length,
            onPageChanged: (idx) => setState(() => _current = idx),
            itemBuilder: (context, idx) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: InnDataAwareImage(
                    imageUrl: widget.urls[idx],
                    fit: BoxFit.contain,
                    placeholder: const Center(
                      child: SizedBox(
                        width: 36,
                        height: 36,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white54,
                        ),
                      ),
                    ),
                    errorWidget: const Icon(
                      Icons.image_not_supported_outlined,
                      color: Colors.white54,
                      size: 56,
                    ),
                  ),
                ),
              );
            },
          ),
          SafeArea(
            child: Stack(
              children: [
                if (widget.urls.length > 1)
                  Align(
                    alignment: Alignment.topLeft,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 8, 0, 0),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: Colors.black.withOpacity(0.45),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 6),
                          child: Text(
                            '${_current + 1} / ${widget.urls.length}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                Align(
                  alignment: Alignment.topRight,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(0, 4, 4, 0),
                    child: IconButton(
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.black.withOpacity(0.45),
                        foregroundColor: Colors.white,
                      ),
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
