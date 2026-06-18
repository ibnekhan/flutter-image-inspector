import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../models/ingredient_capture_result.dart';
import '../models/product_capture_result.dart';
import '../pipeline/label_capture_validator.dart';

/// Holds one product submission: 2–3 product photos plus the ingredient photo.
class CaptureSessionProvider extends ChangeNotifier {
  final LabelCaptureValidator _validator = LabelCaptureValidator();

  final List<ProductCaptureResult> products = [];
  IngredientCaptureResult? ingredients;

  bool _isProcessing = false;
  String? _error;

  static const int minProducts = 2;
  static const int maxProducts = 3;

  bool get isProcessing => _isProcessing;
  String? get error => _error;
  bool get canAddProduct => products.length < maxProducts;
  bool get canSubmit => products.length >= minProducts && ingredients != null;

  Future<void> addProduct(File file) async {
    if (products.length >= maxProducts) return;
    await _run(() async {
      products.add(await _validator.validateProduct(file));
    });
  }

  Future<void> setIngredients(File file, CaptureSource source) async {
    await _run(() async {
      final dir = await getTemporaryDirectory();
      ingredients = await _validator.validate(file, source, dir);
    });
  }

  void removeProduct(int index) {
    if (index >= 0 && index < products.length) {
      products.removeAt(index);
      notifyListeners();
    }
  }

  void clearIngredients() {
    ingredients = null;
    notifyListeners();
  }

  Future<void> _run(Future<void> Function() action) async {
    _isProcessing = true;
    _error = null;
    notifyListeners();
    try {
      await action();
    } catch (e) {
      _error = 'Could not process image: $e';
    } finally {
      _isProcessing = false;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _validator.dispose();
    super.dispose();
  }
}
