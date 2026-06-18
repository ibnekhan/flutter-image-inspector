import 'dart:developer' as developer;
import 'package:permission_handler/permission_handler.dart' show Permission, PermissionStatus;
import 'package:permission_handler/permission_handler.dart' as permission_handler;

/// Service for handling app permissions (camera, photos, etc.)
class PermissionService {
  static const String _logTag = 'PermissionService';

  /// Request camera permission
  /// Returns PermissionStatus to allow checking if permanently denied
  Future<PermissionStatus> requestCameraPermission() async {
    try {
      developer.log(
        'Requesting camera permission',
        name: _logTag,
      );

      final PermissionStatus status = await Permission.camera.request();

      developer.log(
        'Camera permission status: $status',
        name: _logTag,
      );

      if (!status.isGranted) {
        developer.log(
          'Camera permission denied. Status: $status',
          name: _logTag,
          level: 900, // Warning level
        );
      }

      return status;
    } catch (e, stackTrace) {
      developer.log(
        'Error requesting camera permission: $e',
        name: _logTag,
        error: e,
        stackTrace: stackTrace,
        level: 1000, // Error level
      );
      return PermissionStatus.denied;
    }
  }

  /// Check if camera permission is permanently denied
  Future<bool> isCameraPermissionPermanentlyDenied() async {
    try {
      final PermissionStatus status = await Permission.camera.status;
      final bool isPermanentlyDenied = status == PermissionStatus.permanentlyDenied;

      developer.log(
        'Camera permission permanently denied check: $isPermanentlyDenied (status: $status)',
        name: _logTag,
      );

      return isPermanentlyDenied;
    } catch (e, stackTrace) {
      developer.log(
        'Error checking if camera permission is permanently denied: $e',
        name: _logTag,
        error: e,
        stackTrace: stackTrace,
        level: 1000,
      );
      return false;
    }
  }

  /// Request photo library permission
  /// Returns PermissionStatus to allow checking if permanently denied
  Future<PermissionStatus> requestPhotoLibraryPermission() async {
    try {
      developer.log(
        'Requesting photo library permission',
        name: _logTag,
      );

      // Use photos permission (works on both iOS and Android)
      // On Android 13+, photos permission handles media access
      final PermissionStatus status = await Permission.photos.request();

      developer.log(
        'Photo library permission status: $status',
        name: _logTag,
      );

      if (!status.isGranted) {
        developer.log(
          'Photo library permission denied. Status: $status',
          name: _logTag,
          level: 900, // Warning level
        );
      }

      return status;
    } catch (e, stackTrace) {
      developer.log(
        'Error requesting photo library permission: $e',
        name: _logTag,
        error: e,
        stackTrace: stackTrace,
        level: 1000, // Error level
      );
      return PermissionStatus.denied;
    }
  }

  /// Check if photo library permission is permanently denied
  Future<bool> isPhotoLibraryPermissionPermanentlyDenied() async {
    try {
      final PermissionStatus status = await Permission.photos.status;
      final bool isPermanentlyDenied = status == PermissionStatus.permanentlyDenied;

      developer.log(
        'Photo library permission permanently denied check: $isPermanentlyDenied (status: $status)',
        name: _logTag,
      );

      return isPermanentlyDenied;
    } catch (e, stackTrace) {
      developer.log(
        'Error checking if photo library permission is permanently denied: $e',
        name: _logTag,
        error: e,
        stackTrace: stackTrace,
        level: 1000,
      );
      return false;
    }
  }

  /// Check if camera permission is granted
  Future<bool> isCameraPermissionGranted() async {
    try {
      final PermissionStatus status = await Permission.camera.status;
      final bool isGranted = status.isGranted;

      developer.log(
        'Camera permission check: $isGranted (status: $status)',
        name: _logTag,
      );

      return isGranted;
    } catch (e, stackTrace) {
      developer.log(
        'Error checking camera permission: $e',
        name: _logTag,
        error: e,
        stackTrace: stackTrace,
        level: 1000,
      );
      return false;
    }
  }

  /// Check if photo library permission is granted
  Future<bool> isPhotoLibraryPermissionGranted() async {
    try {
      final PermissionStatus status = await Permission.photos.status;
      final bool isGranted = status.isGranted;

      developer.log(
        'Photo library permission check: $isGranted (status: $status)',
        name: _logTag,
      );

      return isGranted;
    } catch (e, stackTrace) {
      developer.log(
        'Error checking photo library permission: $e',
        name: _logTag,
        error: e,
        stackTrace: stackTrace,
        level: 1000,
      );
      return false;
    }
  }

  /// Open app settings if permission is permanently denied
  Future<bool> openAppSettings() async {
    try {
      developer.log(
        'Opening app settings',
        name: _logTag,
      );

      final bool opened = await permission_handler.openAppSettings();

      developer.log(
        'App settings opened: $opened',
        name: _logTag,
      );

      return opened;
    } catch (e, stackTrace) {
      developer.log(
        'Error opening app settings: $e',
        name: _logTag,
        error: e,
        stackTrace: stackTrace,
        level: 1000,
      );
      return false;
    }
  }

  /// Request both camera and photo library permissions
  /// Returns a map with the status of each permission
  Future<Map<String, PermissionStatus>> requestAllPermissions() async {
    developer.log(
      'Requesting all permissions (camera and photo library)',
      name: _logTag,
    );

    final PermissionStatus cameraStatus = await requestCameraPermission();
    final PermissionStatus photoStatus = await requestPhotoLibraryPermission();

    developer.log(
      'All permissions requested - Camera: $cameraStatus, Photo: $photoStatus',
      name: _logTag,
    );

    return {
      'camera': cameraStatus,
      'photo': photoStatus,
    };
  }
}
