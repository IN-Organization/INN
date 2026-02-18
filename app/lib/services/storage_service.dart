import 'dart:typed_data';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';

/// Uploads vendor images to Firebase Storage and returns the download URL.
class StorageService {
  final FirebaseStorage _storage = FirebaseStorage.instance;
  final ImagePicker _picker = ImagePicker();

  /// Pick an image from the device gallery. Returns XFile or null if cancelled.
  Future<XFile?> pickImageFromGallery() async {
    return _picker.pickImage(source: ImageSource.gallery, imageQuality: 85);
  }

  /// Upload image bytes to vendors/{uid}/{filename} and return the download URL.
  /// Requires Firebase Storage rules to allow write under vendors/{userId}/ for authenticated users.
  Future<String> uploadVendorImageBytes({
    required String uid,
    required List<int> bytes,
    required String filename,
  }) async {
    if (uid.isEmpty) {
      throw FirebaseException(
        plugin: 'firebase_storage',
        code: 'invalid-argument',
        message: 'User ID is required for upload',
      );
    }
    final ref = _storage.ref().child('vendors').child(uid).child(filename);
    final data = bytes is Uint8List ? bytes : Uint8List.fromList(bytes);
    final metadata = SettableMetadata(contentType: 'image/jpeg');
    final task = ref.putData(data, metadata);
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
    return uploadVendorImageBytes(uid: uid, bytes: bytes, filename: 'cover.jpg');
  }

  /// Pick image from gallery, upload as profile, return download URL.
  Future<String?> pickAndUploadProfile(String uid) async {
    final xFile = await pickImageFromGallery();
    if (xFile == null) return null;
    final bytes = await xFile.readAsBytes();
    return uploadVendorImageBytes(uid: uid, bytes: bytes, filename: 'profile.jpg');
  }

  /// Pick image from gallery, upload as place photo at [index] (0–3), return download URL.
  Future<String?> pickAndUploadPlacePhoto(String uid, int index) async {
    final xFile = await pickImageFromGallery();
    if (xFile == null) return null;
    final bytes = await xFile.readAsBytes();
    return uploadVendorImageBytes(uid: uid, bytes: bytes, filename: 'place_$index.jpg');
  }
}
