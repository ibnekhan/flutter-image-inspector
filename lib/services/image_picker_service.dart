import 'dart:io';
import 'dart:developer' as developer;
import 'package:image_picker/image_picker.dart';

/// Service for picking and capturing images from gallery and camera
class ImagePickerService {
  static const String _logTag = 'ImagePickerService';
  final ImagePicker _picker = ImagePicker();

  /// Pick an image from the device gallery
  /// Returns the selected image file, or null if no image was selected
  Future<File?> pickImageFromGallery() async {
    try {
      developer.log(
        'Starting image pick from gallery',
        name: _logTag,
      );

      final XFile? image = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 100,
      );

      if (image != null) {
        final File imageFile = File(image.path);

        developer.log(
          'Image picked successfully from gallery',
          name: _logTag,
        );
        developer.log(
          'Image path: ${image.path}',
          name: _logTag,
        );
        developer.log(
          'Image size: ${imageFile.lengthSync()} bytes',
          name: _logTag,
        );

        return imageFile;
      }

      developer.log(
        'No image selected from gallery (user cancelled)',
        name: _logTag,
      );

      return null;
    } catch (e, stackTrace) {
      developer.log(
        'Error picking image from gallery: $e',
        name: _logTag,
        error: e,
        stackTrace: stackTrace,
        level: 1000, // Error level
      );
      throw Exception('Failed to pick image from gallery: $e');
    }
  }

  /// Capture an image from the device camera
  /// Returns the captured image file, or null if no image was captured
  Future<File?> captureImageFromCamera() async {
    try {
      developer.log(
        'Starting image capture from camera',
        name: _logTag,
      );

      final XFile? image = await _picker.pickImage(
        source: ImageSource.camera,
        imageQuality: 100,
      );

      if (image != null) {
        final File imageFile = File(image.path);

        developer.log(
          'Image captured successfully from camera',
          name: _logTag,
        );
        developer.log(
          'Image path: ${image.path}',
          name: _logTag,
        );
        developer.log(
          'Image size: ${imageFile.lengthSync()} bytes',
          name: _logTag,
        );

        return imageFile;
      }

      developer.log(
        'No image captured from camera (user cancelled)',
        name: _logTag,
      );

      return null;
    } catch (e, stackTrace) {
      developer.log(
        'Error capturing image from camera: $e',
        name: _logTag,
        error: e,
        stackTrace: stackTrace,
        level: 1000, // Error level
      );
      throw Exception('Failed to capture image from camera: $e');
    }
  }
}
