import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:permission_handler/permission_handler.dart';
import '../providers/image_analysis_provider.dart';
import '../services/image_picker_service.dart';
import '../services/permission_service.dart';
import 'analysis_result_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final ImagePickerService _imagePickerService = ImagePickerService();
  final PermissionService _permissionService = PermissionService();

  Future<void> _pickImageFromGallery() async {
    try {
      // Check current permission status first
      final bool hasPermission =
          await _permissionService.isPhotoLibraryPermissionGranted();

      if (!hasPermission) {
        // Request permission - this will show native dialog
        final status = await _permissionService.requestPhotoLibraryPermission();

        // If permanently denied, show settings dialog
        if (status == PermissionStatus.permanentlyDenied) {
          if (mounted) {
            _showPermissionDeniedDialog(
              context,
              'Photo Library Permission',
              'This app needs access to your photo library to select images. Please grant permission in app settings.',
            );
          }
          return;
        }

        // If still not granted (but not permanent), try image_picker anyway
        // It might handle the permission request differently
        if (!status.isGranted) {
          // Continue to image_picker - it might show its own dialog
        }
      }

      // Now try to pick image
      final File? image = await _imagePickerService.pickImageFromGallery();

      if (image != null && mounted) {
        context.read<ImageAnalysisProvider>().setSelectedImage(image);
        _navigateToAnalysis();
      } else if (image == null) {
        // User cancelled or permission issue - check if permanently denied
        try {
          final bool isPermanentlyDenied =
              await _permissionService.isPhotoLibraryPermissionPermanentlyDenied();
          if (isPermanentlyDenied && mounted) {
            _showPermissionDeniedDialog(
              context,
              'Photo Library Permission',
              'This app needs access to your photo library to select images. Please grant permission in app settings.',
            );
          }
        } catch (_) {
          // Ignore - user might have just cancelled
        }
      }
    } catch (e) {
      // Check if error is due to permanently denied permission
      if (e.toString().contains('invalid_source') ||
          e.toString().contains('permission') ||
          e.toString().contains('denied')) {
        try {
          final bool isPermanentlyDenied =
              await _permissionService.isPhotoLibraryPermissionPermanentlyDenied();
          if (isPermanentlyDenied && mounted) {
            _showPermissionDeniedDialog(
              context,
              'Photo Library Permission',
              'This app needs access to your photo library to select images. Please grant permission in app settings.',
            );
            return;
          }
        } catch (_) {
          // Ignore errors checking permission status
        }
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _captureImageFromCamera() async {
    try {
      // Check current permission status first
      final bool hasPermission =
          await _permissionService.isCameraPermissionGranted();

      if (!hasPermission) {
        // Request permission - this will show native dialog
        final status = await _permissionService.requestCameraPermission();

        // If permanently denied, show settings dialog
        if (status == PermissionStatus.permanentlyDenied) {
          if (mounted) {
            _showPermissionDeniedDialog(
              context,
              'Camera Permission',
              'This app needs access to your camera to capture images. Please grant permission in app settings.',
            );
          }
          return;
        }

        // If still not granted (but not permanent), try image_picker anyway
        // It might handle the permission request differently
        if (!status.isGranted) {
          // Continue to image_picker - it might show its own dialog
        }
      }

      // Now try to capture image
      final File? image = await _imagePickerService.captureImageFromCamera();

      if (image != null && mounted) {
        context.read<ImageAnalysisProvider>().setSelectedImage(image);
        _navigateToAnalysis();
      } else if (image == null) {
        // User cancelled or permission issue - check if permanently denied
        try {
          final bool isPermanentlyDenied =
              await _permissionService.isCameraPermissionPermanentlyDenied();
          if (isPermanentlyDenied && mounted) {
            _showPermissionDeniedDialog(
              context,
              'Camera Permission',
              'This app needs access to your camera to capture images. Please grant permission in app settings.',
            );
          }
        } catch (_) {
          // Ignore - user might have just cancelled
        }
      }
    } catch (e) {
      // Check if error is due to permanently denied permission
      if (e.toString().contains('invalid_source') ||
          e.toString().contains('permission') ||
          e.toString().contains('denied')) {
        try {
          final bool isPermanentlyDenied =
              await _permissionService.isCameraPermissionPermanentlyDenied();
          if (isPermanentlyDenied && mounted) {
            _showPermissionDeniedDialog(
              context,
              'Camera Permission',
              'This app needs access to your camera to capture images. Please grant permission in app settings.',
            );
            return;
          }
        } catch (_) {
          // Ignore errors checking permission status
        }
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _showPermissionDeniedDialog(
    BuildContext context,
    String title,
    String message,
  ) {
    showDialog(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(dialogContext).pop();
              _permissionService.openAppSettings();
            },
            child: const Text('Open Settings'),
          ),
        ],
      ),
    );
  }

  void _navigateToAnalysis() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const AnalysisResultScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Image Inspector'),
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.image_search,
                size: 100,
                color: Theme.of(context).colorScheme.primary,
              ),
              const SizedBox(height: 32),
              const Text(
                'Select an image to analyze',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 48),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _pickImageFromGallery,
                  icon: const Icon(Icons.photo_library),
                  label: const Text('Pick from Gallery'),
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _captureImageFromCamera,
                  icon: const Icon(Icons.camera_alt),
                  label: const Text('Capture from Camera'),
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
