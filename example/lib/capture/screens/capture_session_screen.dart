import 'dart:io';

import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';

import '../../services/image_picker_service.dart';
import '../../services/permission_service.dart';
import '../models/capture_mode.dart';
import '../models/ingredient_capture_result.dart';
import '../models/product_capture_result.dart';
import '../providers/capture_session_provider.dart';
import 'guided_camera_screen.dart';
import 'ingredient_result_screen.dart';

/// Collects a product submission: 2–3 product photos + one ingredient photo.
class CaptureSessionScreen extends StatelessWidget {
  const CaptureSessionScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => CaptureSessionProvider(),
      child: const _CaptureSessionView(),
    );
  }
}

class _CaptureSessionView extends StatefulWidget {
  const _CaptureSessionView();

  @override
  State<_CaptureSessionView> createState() => _CaptureSessionViewState();
}

class _CaptureSessionViewState extends State<_CaptureSessionView> {
  final ImagePickerService _picker = ImagePickerService();
  final PermissionService _permissions = PermissionService();

  Future<void> _addProduct() async {
    final fromCamera = await _pickSource('Add product photo');
    if (fromCamera == null || !mounted) return;
    final file = await _getImage(camera: fromCamera, mode: CaptureMode.product);
    if (file == null || !mounted) return;
    await context.read<CaptureSessionProvider>().addProduct(file);
  }

  Future<void> _captureIngredients() async {
    final fromCamera = await _pickSource('Capture ingredients');
    if (fromCamera == null || !mounted) return;
    final file = await _getImage(camera: fromCamera, mode: CaptureMode.ingredients);
    if (file == null || !mounted) return;
    await context.read<CaptureSessionProvider>().setIngredients(
          file,
          fromCamera ? CaptureSource.camera : CaptureSource.gallery,
        );
  }

  Future<bool?> _pickSource(String title) {
    return showModalBottomSheet<bool>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                title,
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.camera_alt),
              title: const Text('Take photo'),
              onTap: () => Navigator.pop(ctx, true),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: const Text('Choose from gallery'),
              onTap: () => Navigator.pop(ctx, false),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Future<File?> _getImage({
    required bool camera,
    required CaptureMode mode,
  }) async {
    if (!await _ensurePermission(camera)) return null;
    if (!mounted) return null;
    if (camera) {
      return Navigator.push<File>(
        context,
        MaterialPageRoute(builder: (_) => GuidedCameraScreen(mode: mode)),
      );
    }
    return _picker.pickImageFromGallery();
  }

  Future<bool> _ensurePermission(bool isCamera) async {
    final granted = isCamera
        ? await _permissions.isCameraPermissionGranted()
        : await _permissions.isPhotoLibraryPermissionGranted();
    if (granted) return true;

    final status = isCamera
        ? await _permissions.requestCameraPermission()
        : await _permissions.requestPhotoLibraryPermission();

    if (status == PermissionStatus.permanentlyDenied) {
      if (mounted) _showSettingsDialog(isCamera);
      return false;
    }
    return true;
  }

  void _showSettingsDialog(bool isCamera) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('${isCamera ? 'Camera' : 'Photo Library'} permission'),
        content: Text(
          'This app needs ${isCamera ? 'camera' : 'photo library'} access to '
          'scan products. Please enable it in app settings.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(dialogContext).pop();
              _permissions.openAppSettings();
            },
            child: const Text('Open Settings'),
          ),
        ],
      ),
    );
  }

  Future<void> _submit() async {
    final provider = context.read<CaptureSessionProvider>();
    final ing = provider.ingredients;
    final chars = ing?.extractedText.trim().length ?? 0;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Submit product'),
        content: Text(
          'Ready to submit:\n'
          '• ${provider.products.length} product photo(s)\n'
          '• Ingredients photo with $chars characters extracted\n\n'
          'This demo has no backend — wire your upload API here.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<CaptureSessionProvider>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Submit Product'),
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
      ),
      body: Stack(
        children: [
          ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _SectionHeader(
                'Product photos',
                '${provider.products.length}/${CaptureSessionProvider.maxProducts}'
                    ' · at least ${CaptureSessionProvider.minProducts}',
              ),
              const SizedBox(height: 8),
              _ProductGrid(
                products: provider.products,
                canAdd: provider.canAddProduct,
                onAdd: provider.isProcessing ? null : _addProduct,
                onRemove: provider.removeProduct,
              ),
              const SizedBox(height: 24),
              const _SectionHeader('Ingredients photo', 'required'),
              const SizedBox(height: 8),
              _IngredientsSlot(
                result: provider.ingredients,
                onCapture: provider.isProcessing ? null : _captureIngredients,
                onView: (r) => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => IngredientResultScreen(result: r),
                  ),
                ),
                onRemove: provider.clearIngredients,
              ),
              if (provider.error != null) ...[
                const SizedBox(height: 16),
                Text(
                  provider.error!,
                  style: const TextStyle(color: Colors.red),
                  textAlign: TextAlign.center,
                ),
              ],
              const SizedBox(height: 32),
              FilledButton.icon(
                onPressed: provider.canSubmit ? _submit : null,
                icon: const Icon(Icons.cloud_upload),
                label: const Text('Submit'),
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
              ),
              if (!provider.canSubmit)
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: Text(
                    'Add at least ${CaptureSessionProvider.minProducts} product '
                    'photos and one ingredients photo.',
                    style: TextStyle(color: Colors.grey, fontSize: 12),
                    textAlign: TextAlign.center,
                  ),
                ),
            ],
          ),
          if (provider.isProcessing)
            const ColoredBox(
              color: Color(0x66000000),
              child: Center(child: CircularProgressIndicator()),
            ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.title, this.subtitle);

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        Text(subtitle, style: const TextStyle(color: Colors.grey)),
      ],
    );
  }
}

class _ProductGrid extends StatelessWidget {
  const _ProductGrid({
    required this.products,
    required this.canAdd,
    required this.onAdd,
    required this.onRemove,
  });

  final List<ProductCaptureResult> products;
  final bool canAdd;
  final VoidCallback? onAdd;
  final void Function(int) onRemove;

  @override
  Widget build(BuildContext context) {
    const tile = 96.0;
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        for (var i = 0; i < products.length; i++)
          SizedBox(
            width: tile,
            height: tile,
            child: Stack(
              children: [
                Positioned.fill(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Image.file(File(products[i].imagePath), fit: BoxFit.cover),
                  ),
                ),
                if (!products[i].sharp)
                  const Positioned(
                    left: 4,
                    bottom: 4,
                    child: Icon(Icons.blur_on, color: Colors.orange, size: 18),
                  ),
                Positioned(
                  right: 0,
                  top: 0,
                  child: GestureDetector(
                    onTap: () => onRemove(i),
                    child: const CircleAvatar(
                      radius: 12,
                      backgroundColor: Colors.black54,
                      child: Icon(Icons.close, size: 16, color: Colors.white),
                    ),
                  ),
                ),
              ],
            ),
          ),
        if (canAdd)
          GestureDetector(
            onTap: onAdd,
            child: Container(
              width: tile,
              height: tile,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.grey),
              ),
              child: const Icon(Icons.add_a_photo, color: Colors.grey),
            ),
          ),
      ],
    );
  }
}

class _IngredientsSlot extends StatelessWidget {
  const _IngredientsSlot({
    required this.result,
    required this.onCapture,
    required this.onView,
    required this.onRemove,
  });

  final IngredientCaptureResult? result;
  final VoidCallback? onCapture;
  final void Function(IngredientCaptureResult) onView;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final r = result;
    if (r == null) {
      return SizedBox(
        width: double.infinity,
        child: OutlinedButton.icon(
          onPressed: onCapture,
          icon: const Icon(Icons.receipt_long),
          label: const Text('Add ingredients photo'),
          style: OutlinedButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 16),
          ),
        ),
      );
    }

    final Color color;
    final String status;
    if (!r.passed) {
      color = Colors.red;
      status = 'Needs recapture';
    } else if (r.hasWarnings) {
      color = Colors.orange;
      status = 'Captured (warnings)';
    } else {
      color = Colors.green;
      status = 'Ready';
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.file(
                File(r.imagePath),
                width: 64,
                height: 64,
                fit: BoxFit.cover,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(status, style: TextStyle(color: color, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 4),
                  Text(
                    '${r.extractedText.trim().length} characters extracted',
                    style: const TextStyle(color: Colors.grey, fontSize: 12),
                  ),
                ],
              ),
            ),
            TextButton(onPressed: () => onView(r), child: const Text('View')),
            IconButton(
              onPressed: onRemove,
              icon: const Icon(Icons.delete_outline),
              tooltip: 'Remove',
            ),
          ],
        ),
      ),
    );
  }
}
