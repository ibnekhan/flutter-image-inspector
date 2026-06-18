/// Flutter Image Inspector Package
/// 
/// A Flutter package for analyzing images including blur detection,
/// quality assessment, and OCR text recognition.
/// 
/// ## Features
/// 
/// - **Blur Detection**: Detects overall and localized blur in images
/// - **Quality Assessment**: Evaluates image quality based on multiple factors
/// - **OCR**: Extracts text from images using Google ML Kit
/// 
/// ## Usage
/// 
/// ```dart
/// import 'package:flutter_image_inspector/flutter_image_inspector.dart';
/// 
/// final service = ImageAnalysisService();
/// final result = await service.analyzeImage(imageBytes);
/// 
/// print('Blur score: ${result.blurScore}');
/// print('Quality: ${result.qualityScore}');
/// print('Has text: ${result.hasText}');
/// ```
export 'src/models/analysis_result.dart';
export 'src/models/analysis_config.dart';
export 'src/services/image_analysis_service.dart';
