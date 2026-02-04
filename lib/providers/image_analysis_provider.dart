import 'package:flutter/material.dart';
import 'dart:io';
import '../services/image_analysis_service.dart';
import '../models/analysis_result.dart';

class ImageAnalysisProvider extends ChangeNotifier {
  final ImageAnalysisService _analysisService = ImageAnalysisService();
  
  File? _selectedImage;
  AnalysisResult? _analysisResult;
  bool _isAnalyzing = false;
  String? _errorMessage;

  File? get selectedImage => _selectedImage;
  AnalysisResult? get analysisResult => _analysisResult;
  bool get isAnalyzing => _isAnalyzing;
  String? get errorMessage => _errorMessage;

  void setSelectedImage(File? image) {
    _selectedImage = image;
    _analysisResult = null;
    _errorMessage = null;
    notifyListeners();
  }

  Future<void> analyzeImage() async {
    if (_selectedImage == null) return;

    _isAnalyzing = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _analysisResult = await _analysisService.analyzeImage(_selectedImage!);
      _errorMessage = null;
    } catch (e) {
      _errorMessage = 'Error analyzing image: ${e.toString()}';
      _analysisResult = null;
    } finally {
      _isAnalyzing = false;
      notifyListeners();
    }
  }

  void clearResults() {
    _selectedImage = null;
    _analysisResult = null;
    _errorMessage = null;
    notifyListeners();
  }
}
