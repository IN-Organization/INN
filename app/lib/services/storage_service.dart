import 'dart:typed_data';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:image_picker/image_picker.dart';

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

/// Uploads vendor images to Firebase Storage and returns the download URL.
class StorageService {
  final FirebaseStorage _storage = FirebaseStorage.instance;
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

  /// Upload image bytes to users/{uid}/{filename} (end-user profile photos).
  /// Requires Storage rules to allow write under users/{userId}/ for authenticated users.
  Future<String> uploadUserImageBytes({
    required String uid,
    required List<int> bytes,
    required String filename,
    ImageCompressConfig config = _kProfileConfig,
  }) async {
    if (uid.isEmpty) {
      throw FirebaseException(
        plugin: 'firebase_storage',
        code: 'invalid-argument',
        message: 'User ID is required for upload',
      );
    }
    final raw = bytes is Uint8List ? bytes : Uint8List.fromList(bytes);
    final compressed = await _compress(raw, config);
    final ref = _storage.ref().child('users').child(uid).child(filename);
    final metadata = SettableMetadata(contentType: 'image/jpeg');
    final snapshot = await ref.putData(compressed, metadata);
    if (snapshot.bytesTransferred != snapshot.totalBytes) {
      throw FirebaseException(
        plugin: 'firebase_storage',
        code: 'internal',
        message: 'Upload did not complete fully',
      );
    }
    return ref.getDownloadURL();
  }

  /// Upload image bytes to vendors/{uid}/{filename} and return the download URL.
  /// Requires Firebase Storage rules to allow write under vendors/{userId}/ for authenticated users.
  Future<String> uploadVendorImageBytes({
    required String uid,
    required List<int> bytes,
    required String filename,
    ImageCompressConfig config = _kPlaceConfig,
  }) async {
    if (uid.isEmpty) {
      throw FirebaseException(
        plugin: 'firebase_storage',
        code: 'invalid-argument',
        message: 'User ID is required for upload',
      );
    }

    final raw = bytes is Uint8List ? bytes : Uint8List.fromList(bytes);
    final compressed = await _compress(raw, config);

    final ref = _storage.ref().child('vendors').child(uid).child(filename);
    final metadata = SettableMetadata(contentType: 'image/jpeg');
    final task = ref.putData(compressed, metadata);
    final snapshot = await task;
    if (snapshot.bytesTransferred != snapshot.totalBytes) {
      throw FirebaseException(
        plugin: 'firebase_storage',
        code: 'internal',
        message: 'Upload did not complete fully',
      );
    }
    final url = await ref.getDownloadURL();
    return url;
  }

  /// Pick image from gallery, upload as cover, return download URL.
  Future<String?> pickAndUploadCover(String uid) async {
    final xFile = await pickImageFromGallery();
    if (xFile == null) return null;
    final bytes = await xFile.readAsBytes();
    return uploadVendorImageBytes(
      uid: uid,
      bytes: bytes,
      filename: 'cover.jpg',
      config: _kCoverConfig,
    );
  }

  /// Pick image from gallery, upload as profile, return download URL.
  Future<String?> pickAndUploadProfile(String uid) async {
    final xFile = await pickImageFromGallery();
    if (xFile == null) return null;
    final bytes = await xFile.readAsBytes();
    return uploadVendorImageBytes(
      uid: uid,
      bytes: bytes,
      filename: 'profile.jpg',
      config: _kProfileConfig,
    );
  }

  /// Pick image from gallery, upload as end-user profile to users/{uid}/profile.jpg.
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

  /// Pick image from gallery, upload as place photo at [index] (0–2), return download URL.
  Future<String?> pickAndUploadPlacePhoto(String uid, int index) async {
    final xFile = await pickImageFromGallery();
    if (xFile == null) return null;
    final bytes = await xFile.readAsBytes();
    return uploadVendorImageBytes(
      uid: uid,
      bytes: bytes,
      filename: 'place_$index.jpg',
      config: _kPlaceConfig,
    );
  }
}
