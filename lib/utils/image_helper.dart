import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

final ImagePicker _picker = ImagePicker();

/// Picks a product image from Camera or Gallery and returns a compact JPEG data URL
/// so it stores cleanly in offline SQLite and cross-compatible JSON backups.
Future<String?> pickProductImageDataUrl({required bool fromCamera}) async {
  final XFile? file = await _picker.pickImage(
    source: fromCamera ? ImageSource.camera : ImageSource.gallery,
    maxWidth: 720,
    maxHeight: 720,
    imageQuality: 82,
  );
  if (file == null) return null;
  final bytes = await file.readAsBytes();
  final b64 = base64Encode(bytes);
  return 'data:image/jpeg;base64,$b64';
}

/// Picks a business logo image from Gallery and returns a data URL.
Future<String?> pickLogoDataUrl() async {
  final XFile? file = await _picker.pickImage(
    source: ImageSource.gallery,
    maxWidth: 360,
    maxHeight: 360,
    imageQuality: 90,
  );
  if (file == null) return null;
  final bytes = await file.readAsBytes();
  final lower = file.name.toLowerCase();
  final mime = lower.endsWith('.png')
      ? 'image/png'
      : lower.endsWith('.webp')
          ? 'image/webp'
          : 'image/jpeg';
  return 'data:$mime;base64,${base64Encode(bytes)}';
}

/// Decodes a data URL (or loads a bundled asset path) into raw bytes.
Future<Uint8List?> decodeImageSourceBytes(String? source) async {
  if (source == null || source.trim().isEmpty) return null;
  if (source.startsWith('data:')) {
    final commaIdx = source.indexOf(',');
    if (commaIdx < 0) return null;
    try {
      return base64Decode(source.substring(commaIdx + 1));
    } catch (_) {
      return null;
    }
  }
  if (source.startsWith('assets/')) {
    try {
      final data = await rootBundle.load(source);
      return data.buffer.asUint8List();
    } catch (_) {
      return null;
    }
  }
  return null;
}

/// Synchronously decodes a base64 data URL into bytes.
Uint8List? decodeBase64DataUrlSync(String? source) {
  if (source == null || !source.startsWith('data:')) return null;
  final commaIdx = source.indexOf(',');
  if (commaIdx < 0) return null;
  try {
    return base64Decode(source.substring(commaIdx + 1));
  } catch (_) {
    return null;
  }
}
