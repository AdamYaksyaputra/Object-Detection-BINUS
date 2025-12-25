import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';

/// Utility class for adding watermark to images using image package
class WatermarkUtils {
  /// Add watermark text to an image file
  /// Returns the path to the new watermarked image file
  static Future<File?> addWatermark({
    required File originalImage,
    required String userName,
    required String captureTime,
    double? latitude,
    double? longitude,
  }) async {
    try {
      // Read and decode original image
      final bytes = await originalImage.readAsBytes();
      img.Image? image = img.decodeImage(bytes);
      
      if (image == null) {
        debugPrint('Failed to decode image');
        return null;
      }
      
      // Resize if image is too large (max 1920px width for faster processing)
      if (image.width > 1920) {
        image = img.copyResize(image, width: 1920);
      }
      
      // Define watermark text lines
      final line1 = 'User: $userName';
      final line2 = 'Time: $captureTime';
      final line3 = 'Lat: ${latitude?.toStringAsFixed(6) ?? "-"}, Lng: ${longitude?.toStringAsFixed(6) ?? "-"}';
      
      // Calculate position (bottom of image) - larger bar for better visibility
      final barHeight = (image.height * 0.12).clamp(80, 160).toInt(); // 12% of image height
      final y = image.height - barHeight;
      
      // Draw semi-transparent black bar at bottom
      img.fillRect(
        image,
        x1: 0,
        y1: y,
        x2: image.width,
        y2: image.height,
        color: img.ColorRgba8(0, 0, 0, 200),
      );
      
      // Draw white text on the bar - multiple lines with arial24 font
      final lineHeight = (barHeight / 4).toInt();
      img.drawString(
        image,
        line1,
        font: img.arial24,
        x: 10,
        y: y + 8,
        color: img.ColorRgba8(255, 255, 255, 255),
      );
      img.drawString(
        image,
        line2,
        font: img.arial24,
        x: 10,
        y: y + 8 + lineHeight,
        color: img.ColorRgba8(255, 255, 255, 255),
      );
      img.drawString(
        image,
        line3,
        font: img.arial24,
        x: 10,
        y: y + 8 + lineHeight * 2,
        color: img.ColorRgba8(255, 255, 255, 255),
      );
      
      // Encode to JPEG for smaller file size
      final watermarkedBytes = img.encodeJpg(image, quality: 85);
      
      // Save to temporary file
      final tempDir = await getTemporaryDirectory();
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final watermarkedFile = File('${tempDir.path}/watermarked_$timestamp.jpg');
      await watermarkedFile.writeAsBytes(watermarkedBytes);
      
      return watermarkedFile;
    } catch (e) {
      debugPrint('Error adding watermark: $e');
      return null;
    }
  }
}
