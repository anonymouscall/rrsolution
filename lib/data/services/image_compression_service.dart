import 'package:flutter/services.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:image_picker/image_picker.dart';

class CompressedImageResult {
  const CompressedImageResult({
    required this.bytes,
    required this.fileName,
    required this.mimeType,
    required this.sizeBytes,
  });

  final Uint8List bytes;
  final String fileName;
  final String mimeType;
  final int sizeBytes;
}

typedef BytesCompressor = Future<Uint8List> Function(
  Uint8List bytes, {
  required int minWidth,
  required int minHeight,
  required int quality,
  required CompressFormat format,
});

class ImageCompressionService {
  ImageCompressionService({
    ImagePicker? picker,
    BytesCompressor? compressor,
  })  : _picker = picker ?? ImagePicker(),
        _compressor = compressor ?? _defaultCompressWithList;

  static const int maxDimension = 1280;
  static const int defaultQuality = 75;
  static const int maxSizeBytes = 500 * 1024; // 500 KB

  final ImagePicker _picker;
  final BytesCompressor _compressor;

  static Future<Uint8List> _defaultCompressWithList(
    Uint8List bytes, {
    required int minWidth,
    required int minHeight,
    required int quality,
    required CompressFormat format,
  }) {
    return FlutterImageCompress.compressWithList(
      bytes,
      minWidth: minWidth,
      minHeight: minHeight,
      quality: quality,
      format: format,
    );
  }

  Future<CompressedImageResult?> pickAndCompress({
    ImageSource source = ImageSource.gallery,
    bool preferWebp = true,
  }) async {
    final picked = await _picker.pickImage(
      source: source,
      maxWidth: maxDimension.toDouble(),
      maxHeight: maxDimension.toDouble(),
      imageQuality: defaultQuality,
    );
    if (picked == null) {
      return null;
    }

    final rawBytes = await picked.readAsBytes();
    final stem = _stripExtension(picked.name);
    return compressBytes(
      rawBytes,
      baseName: stem.isEmpty ? 'upload' : stem,
      preferWebp: preferWebp,
    );
  }

  Future<CompressedImageResult> compressBytes(
    Uint8List inputBytes, {
    String baseName = 'upload',
    bool preferWebp = true,
  }) async {
    final primaryFormat =
        preferWebp ? CompressFormat.webp : CompressFormat.jpeg;
    final fallbackFormat = CompressFormat.jpeg;

    Uint8List? output;
    var usedFormat = primaryFormat;

    for (final quality in <int>[defaultQuality, 60, 45]) {
      try {
        final candidate = await _compressor(
          inputBytes,
          minWidth: maxDimension,
          minHeight: maxDimension,
          quality: quality,
          format: primaryFormat,
        );
        if (candidate.isNotEmpty) {
          output = candidate;
          usedFormat = primaryFormat;
          if (candidate.lengthInBytes <= maxSizeBytes) {
            break;
          }
        }
      } on UnimplementedError {
        break;
      } on MissingPluginException {
        break;
      } catch (_) {
        break;
      }
    }

    if (output == null || output.isEmpty) {
      for (final quality in <int>[defaultQuality, 60, 45]) {
        try {
          final candidate = await _compressor(
            inputBytes,
            minWidth: maxDimension,
            minHeight: maxDimension,
            quality: quality,
            format: fallbackFormat,
          );
          if (candidate.isNotEmpty) {
            output = candidate;
            usedFormat = fallbackFormat;
            if (candidate.lengthInBytes <= maxSizeBytes) {
              break;
            }
          }
        } on UnimplementedError {
          break;
        } on MissingPluginException {
          break;
        } catch (_) {
          break;
        }
      }
    }

    final finalBytes = (output != null && output.isNotEmpty)
        ? output
        : inputBytes;
    final isWebp = output != null &&
        output.isNotEmpty &&
        usedFormat == CompressFormat.webp;
    final ext = isWebp ? 'webp' : 'jpg';
    final mimeType = isWebp ? 'image/webp' : 'image/jpeg';

    return CompressedImageResult(
      bytes: finalBytes,
      fileName: '${baseName}_${DateTime.now().millisecondsSinceEpoch}.$ext',
      mimeType: mimeType,
      sizeBytes: finalBytes.lengthInBytes,
    );
  }

  static String _stripExtension(String fileName) {
    final dot = fileName.lastIndexOf('.');
    final raw = dot > 0 ? fileName.substring(0, dot) : fileName;
    return raw.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
  }
}
