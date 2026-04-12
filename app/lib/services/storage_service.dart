import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:image_picker/image_picker.dart';

import 'package:app/services/api_client.dart';

/// Target dimensions and quality per image role.
class ImageCompressConfig {
  final int maxWidth;
  final int maxHeight;
  final int quality;

  const ImageCompressConfig({
    required this.maxWidth,
    required this.maxHeight,
    required this.quality,
  });
}

const _kCoverConfig = ImageCompressConfig(maxWidth: 1920, maxHeight: 1080, quality: 80);
const _kProfileConfig = ImageCompressConfig(maxWidth: 400, maxHeight: 400, quality: 85);
const _kPlaceConfig = ImageCompressConfig(maxWidth: 1280, maxHeight: 960, quality: 80);

/// Uploads images via IN backend → Supabase (or Firebase) Storage; DB stores short public URLs only.
class StorageService {
  final ApiClient _api = ApiClient();
  final ImagePicker _picker = ImagePicker();

  /// Pick an image from the device gallery. Returns XFile or null if cancelled.
  Future<XFile?> pickImageFromGallery() async {
    return _picker.pickImage(source: ImageSource.gallery);
  }

  /// Compress [bytes] according to [config] and return the compressed bytes.
  Future<Uint8List> _compress(Uint8List bytes, ImageCompressConfig config) async {
    final result = await FlutterImageCompress.compressWithList(
      bytes,
      minWidth: config.maxWidth,
      minHeight: config.maxHeight,
      quality: config.quality,
      format: CompressFormat.jpeg,
    );
    return result;
  }

  /// For [scope] `vendor` only: `profile` (default), `place`, or `cover` → backend folders under `vendors/{uid}/`.
  Future<String> _uploadBytes({
    required String uid,
    required List<int> bytes,
    required ImageCompressConfig config,
    required String scope,
    String? variant,
  }) async {
    if (uid.isEmpty) {
      throw StateError('User ID is required for upload');
    }
    final raw = bytes is Uint8List ? bytes : Uint8List.fromList(bytes);
    final compressed = await _compress(raw, config);
    final dataUri =
        'data:image/jpeg;base64,${base64Encode(compressed)}';
    final body = <String, dynamic>{
      'image': dataUri,
      'scope': scope,
      if (variant != null) 'variant': variant,
    };
    final res = await _api.post('/api/media/upload-image', body: body);
    final url = res['url'] as String? ?? res['imageUrl'] as String?;
    if (url == null || url.isEmpty) {
      throw StateError('Upload response missing url');
    }
    return url;
  }

  /// Upload image bytes to users/{uid}/... via API.
  Future<String> uploadUserImageBytes({
    required String uid,
    required List<int> bytes,
    required String filename,
    ImageCompressConfig config = _kProfileConfig,
  }) async {
    return _uploadBytes(
      uid: uid,
      bytes: bytes,
      config: config,
      scope: 'user',
    );
  }

  /// Upload image bytes via API to `vendors/{uid}/profile|places|cover/` depending on [kind].
  Future<String> uploadVendorImageBytes({
    required String uid,
    required List<int> bytes,
    required String filename,
    ImageCompressConfig config = _kPlaceConfig,
    String kind = 'profile',
  }) async {
    return _uploadBytes(
      uid: uid,
      bytes: bytes,
      config: config,
      scope: 'vendor',
      variant: kind,
    );
  }

  /// Pick image from gallery, upload as cover, return public URL.
  Future<String?> pickAndUploadCover(String uid) async {
    final xFile = await pickImageFromGallery();
    if (xFile == null) return null;
    final bytes = await xFile.readAsBytes();
    return uploadVendorImageBytes(
      uid: uid,
      bytes: bytes,
      filename: 'cover.jpg',
      config: _kCoverConfig,
      kind: 'cover',
    );
  }

  /// Pick image from gallery, upload as profile, return public URL.
  Future<String?> pickAndUploadProfile(String uid) async {
    final xFile = await pickImageFromGallery();
    if (xFile == null) return null;
    final bytes = await xFile.readAsBytes();
    return uploadVendorImageBytes(
      uid: uid,
      bytes: bytes,
      filename: 'profile.jpg',
      config: _kProfileConfig,
      kind: 'profile',
    );
  }

  /// Pick image from gallery, upload as end-user profile to users/{uid}/...
  Future<String?> pickAndUploadUserProfile(String uid) async {
    final xFile = await pickImageFromGallery();
    if (xFile == null) return null;
    final bytes = await xFile.readAsBytes();
    return uploadUserImageBytes(
      uid: uid,
      bytes: bytes,
      filename: 'profile.jpg',
      config: _kProfileConfig,
    );
  }

  /// Pick image from gallery, upload as place photo at [index] (0–3), return public URL.
  Future<String?> pickAndUploadPlacePhoto(String uid, int index) async {
    final xFile = await pickImageFromGallery();
    if (xFile == null) return null;
    final bytes = await xFile.readAsBytes();
    return uploadVendorImageBytes(
      uid: uid,
      bytes: bytes,
      filename: 'place_$index.jpg',
      config: _kPlaceConfig,
      kind: 'place',
    );
  }
}
