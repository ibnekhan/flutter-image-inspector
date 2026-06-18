import 'dart:developer' as developer;
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import '../models/analysis_result.dart';
import '../models/analysis_config.dart';

/// Service for analyzing images (blur detection, quality assessment, OCR)
/// 
/// This service provides image analysis capabilities including:
/// - Blur detection (overall and localized)
/// - Quality assessment
/// - OCR text recognition
/// 
/// Example:
/// ```dart
/// final service = ImageAnalysisService();
/// final result = await service.analyzeImage(imageBytes);
/// print('Blur score: ${result.blurScore}');
/// ```
class ImageAnalysisService {
  static const String _logTag = 'ImageAnalysisService';
  final TextRecognizer _textRecognizer = TextRecognizer();

  /// Log a message only in debug mode
  void _debugLog(String message, {int level = 0}) {
    if (kDebugMode) {
      developer.log(message, name: _logTag, level: level);
    }
  }

  /// Log configuration state
  void _logConfig(AnalysisConfig config) {
    if (!kDebugMode) return;
    
    _debugLog('=== Image Analysis Configuration ===');
    _debugLog('Blur Detection: ${config.enableBlurDetection ? "ENABLED" : "DISABLED"}');
    _debugLog('Quality Assessment: ${config.enableQualityAssessment ? "ENABLED" : "DISABLED"}');
    _debugLog('Readability Assessment: ${config.enableReadabilityAssessment ? "ENABLED" : "DISABLED"}');
    _debugLog('OCR: ${config.enableOCR ? "ENABLED" : "DISABLED"}');
    
    // Log feature dependencies
    if (config.enableReadabilityAssessment) {
      _debugLog('  → Cut-off detection: AUTO-ENABLED (requires readability)');
    }
    if (config.enableReadabilityAssessment && !config.enableOCR) {
      _debugLog('  → OCR will run internally for readability/cut-off detection');
    }
    _debugLog('=====================================');
  }

  /// Analyze an image with configurable features
  /// 
  /// Supports both image bytes and file path input.
  /// 
  /// **Input options:**
  /// - Provide `imageBytes` for platform-agnostic analysis
  /// - Provide `imageFilePath` for file-based analysis (better OCR support)
  /// - Provide both: `imageBytes` will be used for analysis, `imageFilePath` for OCR
  /// 
  /// **Feature configuration:**
  /// - By default, only quality assessment is enabled
  /// - Use [config] to enable/disable blur detection, quality assessment, and OCR
  /// 
  /// **Performance:** Disabled features are completely skipped for optimal performance
  /// 
  /// Example:
  /// ```dart
  /// // Only quality (default)
  /// final result = await service.analyzeImage(imageBytes: bytes);
  /// 
  /// // Only OCR
  /// final result = await service.analyzeImage(
  ///   imageBytes: bytes,
  ///   config: AnalysisConfig(enableOCR: true),
  /// );
  /// 
  /// // Only blur detection
  /// final result = await service.analyzeImage(
  ///   imageBytes: bytes,
  ///   config: AnalysisConfig(enableBlurDetection: true),
  /// );
  /// ```
  /// 
  /// Returns [AnalysisResult] containing enabled analysis metrics:
  /// - Blur score (if blur detection enabled)
  /// - Quality score (if quality assessment enabled)
  /// - OCR text (if OCR enabled)
  /// - Image dimensions and file size (always included)
  /// 
  /// Throws [Exception] if image cannot be decoded or if neither imageBytes nor imageFilePath provided
  Future<AnalysisResult> analyzeImage({
    Uint8List? imageBytes,
    String? imageFilePath,
    AnalysisConfig config = const AnalysisConfig(),
  }) async {
    final Stopwatch stopwatch = Stopwatch()..start();

    try {
      // Read image bytes if file path provided
      Uint8List finalImageBytes;
      if (imageBytes != null) {
        finalImageBytes = imageBytes;
      } else if (imageFilePath != null) {
        _debugLog('Reading image from file: $imageFilePath');
        final file = File(imageFilePath);
        if (!await file.exists()) {
          throw Exception('Image file not found: $imageFilePath');
        }
        finalImageBytes = await file.readAsBytes();
      } else {
        throw ArgumentError(
          'Either imageBytes or imageFilePath must be provided',
        );
      }

      // Log configuration in debug mode
      _logConfig(config);
      
      _debugLog('Starting image analysis');
      _debugLog('Image bytes: ${finalImageBytes.length} bytes');

      // Decode image (needed for dimensions and enabled features)
      _debugLog('Decoding image');
      final img.Image? decodedImage = img.decodeImage(finalImageBytes);

      if (decodedImage == null) {
        _debugLog('Failed to decode image', level: 1000); // Error level
        throw Exception('Failed to decode image');
      }

      _debugLog('Image decoded successfully: ${decodedImage.width}x${decodedImage.height}');

      // Get image dimensions
      final int width = decodedImage.width;
      final int height = decodedImage.height;

      // Calculate file size in MB (from bytes)
      final double fileSizeMB = finalImageBytes.length / (1024 * 1024);
      _debugLog('Image dimensions: $width x $height, File size: ${fileSizeMB.toStringAsFixed(2)} MB');

      // Initialize default values for disabled features
      bool isBlurry = false;
      double blurScore = 0.0;
      Map<String, double>? localizedBlurScores;
      double qualityScore = 0.0;
      double? readabilityScore;
      bool hasText = false;
      String? extractedText;
      bool isCutOff = false;
      List<String>? cutOffEdges;

      // Analyze blur detection (if enabled)
      if (config.enableBlurDetection) {
        // Analyze localized blur first (detects blur spots in specific regions)
        _debugLog('Starting localized blur analysis');
        final Stopwatch localizedBlurStopwatch = Stopwatch()..start();
        localizedBlurScores = _calculateLocalizedBlurScore(decodedImage);
        localizedBlurStopwatch.stop();

        _debugLog('Localized blur analysis completed in ${localizedBlurStopwatch.elapsedMilliseconds}ms');
        _debugLog('Localized blur scores: $localizedBlurScores');
        // Log detailed scores for debugging
        localizedBlurScores.forEach((region, score) {
          _debugLog('  $region: ${(score * 100).toStringAsFixed(1)}% blur');
        });

        // Calculate overall blur score - now considers both average AND maximum blur
        _debugLog('Starting overall blur analysis');
        final Stopwatch blurStopwatch = Stopwatch()..start();
        final double averageBlurScore = _calculateBlurScore(decodedImage);
        
        // Find maximum blur from localized regions
        double maxLocalizedBlur = 0.0;
        if (localizedBlurScores.isNotEmpty) {
          maxLocalizedBlur = localizedBlurScores.values.reduce((a, b) => a > b ? a : b);
        }
        
        // Combine average and maximum blur: if localized blur is high, it should influence overall score
        // Weight: 50% average (for uniform blur), 50% maximum (for localized blur spots)
        blurScore = (averageBlurScore * 0.5) + (maxLocalizedBlur * 0.5);
        
        blurStopwatch.stop();
        // Lower threshold to 0.2, or if any region has >40% blur, consider it blurry
        isBlurry = blurScore > 0.2 || maxLocalizedBlur > 0.4;

        _debugLog('Blur analysis completed in ${blurStopwatch.elapsedMilliseconds}ms');
        _debugLog('Average blur score: ${averageBlurScore.toStringAsFixed(3)}, Max localized blur: ${maxLocalizedBlur.toStringAsFixed(3)}, Combined: ${blurScore.toStringAsFixed(3)}, Is blurry: $isBlurry');
      } else {
        _debugLog('Blur detection DISABLED - skipping blur analysis');
      }

      // Perform OCR (if enabled or needed for readability/cut-off detection)
      bool ocrPerformed = false;
      int textWordCount = 0;
      if (config.enableOCR || config.enableReadabilityAssessment) {
        final String ocrReason = config.enableOCR 
            ? 'OCR enabled' 
            : 'Readability assessment requires OCR';
        _debugLog('Starting OCR text recognition ($ocrReason)');
        final Stopwatch ocrStopwatch = Stopwatch()..start();
        
        // ML Kit's TextRecognizer reads images from a file path. When only raw
        // bytes are supplied we write them to a temporary file first, because
        // InputImage.fromBytes expects uncompressed pixel data (NV21/BGRA) — not
        // encoded JPEG/PNG — so passing encoded bytes there is unreliable.
        Directory? ocrTempDir;
        try {
          InputImage inputImage;

          if (imageFilePath != null && imageFilePath.isNotEmpty) {
            _debugLog('Using file path for OCR: $imageFilePath');
            inputImage = InputImage.fromFilePath(imageFilePath);
          } else {
            _debugLog('No file path provided; writing bytes to a temp file for OCR');
            ocrTempDir = await Directory.systemTemp.createTemp('fii_ocr_');
            final File tempFile = File('${ocrTempDir.path}/ocr_image');
            await tempFile.writeAsBytes(finalImageBytes, flush: true);
            _debugLog('Wrote ${finalImageBytes.length} bytes to temp file: ${tempFile.path}');
            inputImage = InputImage.fromFilePath(tempFile.path);
          }

          final RecognizedText recognizedText =
              await _textRecognizer.processImage(inputImage);
          hasText = recognizedText.text.isNotEmpty;
          extractedText = hasText ? recognizedText.text : null;

          // Count words for determining if text is "large amount"
          if (hasText && extractedText != null) {
            textWordCount = extractedText.trim().split(RegExp(r'\s+')).length;
          }

          ocrPerformed = true;

          ocrStopwatch.stop();
          _debugLog('OCR completed in ${ocrStopwatch.elapsedMilliseconds}ms. Text detected: $hasText, Word count: $textWordCount');
        } catch (e) {
          _debugLog('OCR failed: $e', level: 900); // Warning level
          // OCR failed, but continue with other analysis
          hasText = false;
          extractedText = null;
          textWordCount = 0;
        } finally {
          // Clean up the temporary file/directory if we created one
          if (ocrTempDir != null) {
            try {
              await ocrTempDir.delete(recursive: true);
            } catch (e) {
              _debugLog('Failed to delete OCR temp directory: $e', level: 900);
            }
          }
        }
      } else {
        _debugLog('OCR DISABLED - skipping text recognition');
      }

      // Log OCR results if enabled
      if (config.enableOCR && hasText && extractedText != null) {
        _debugLog('Text detected: $hasText, Text length: ${extractedText.length}');
        final String preview = extractedText.length > 100
            ? '${extractedText.substring(0, 100)}...'
            : extractedText;
        _debugLog('Extracted text preview: $preview');
      }

      // Readability assessment and cut-off detection (if enabled)
      if (config.enableReadabilityAssessment) {
        _debugLog('Starting readability assessment');
        final Stopwatch readabilityStopwatch = Stopwatch()..start();
        
        // Check if we have significant text (more than 4-5 words)
        final bool hasLargeText = textWordCount > 5;
        _debugLog('Text word count: $textWordCount (large text: $hasLargeText)');
        
        // Calculate readability score (only if large text detected or always if enabled)
        if (hasLargeText || config.enableReadabilityAssessment) {
          readabilityScore = _calculateReadabilityScore(
            decodedImage,
            blurScore,
            width,
            height,
            fileSizeMB,
            hasLargeText,
          );
          
          _debugLog('Readability score: ${readabilityScore.toStringAsFixed(3)}');
        }
        
        // Cut-off detection (always enabled with readability)
        _debugLog('Starting cut-off detection');
        final cutOffResult = await _detectCutOff(
          decodedImage,
          imageFilePath,
          hasText ? extractedText : null,
          ocrPerformed,
        );
        isCutOff = cutOffResult['isCutOff'] as bool;
        cutOffEdges = cutOffResult['edges'] as List<String>?;
        
        readabilityStopwatch.stop();
        _debugLog('Readability assessment completed in ${readabilityStopwatch.elapsedMilliseconds}ms');
        _debugLog('Cut-off detected: $isCutOff${cutOffEdges != null ? ", Edges: $cutOffEdges" : ""}');
      } else {
        _debugLog('Readability assessment DISABLED - skipping readability analysis');
      }

      // Analyze quality (if enabled) - incorporate readability if large text detected
      if (config.enableQualityAssessment) {
        _debugLog('Starting quality analysis');
        // Use blur score if blur detection was enabled, otherwise 0.0
        final double blurForQuality = config.enableBlurDetection ? blurScore : 0.0;
        
        // Check if we should incorporate readability into quality score
        final bool hasLargeText = textWordCount > 5;
        final double? readabilityForQuality = hasLargeText ? readabilityScore : null;
        
        if (hasLargeText && readabilityForQuality != null) {
          _debugLog('Large text detected - quality score will incorporate readability');
        }
        
        qualityScore = _calculateQualityScore(
          decodedImage,
          blurForQuality,
          width,
          height,
          fileSizeMB,
          readabilityForQuality,
        );

        _debugLog('Quality score: ${qualityScore.toStringAsFixed(3)}${hasLargeText ? " (incorporates readability)" : ""}');
      } else {
        _debugLog('Quality assessment DISABLED - skipping quality analysis');
      }

      stopwatch.stop();

      _debugLog('Image analysis completed successfully in ${stopwatch.elapsedMilliseconds}ms');

      return AnalysisResult(
        isBlurry: isBlurry,
        blurScore: blurScore,
        localizedBlurScores: localizedBlurScores,
        qualityScore: qualityScore,
        readabilityScore: readabilityScore,
        hasText: hasText,
        extractedText: extractedText,
        isCutOff: isCutOff,
        cutOffEdges: cutOffEdges,
        width: width,
        height: height,
        fileSizeMB: fileSizeMB,
      );
    } catch (e, stackTrace) {
      stopwatch.stop();
      _debugLog('Error analyzing image: $e', level: 1000); // Error level
      if (kDebugMode) {
        developer.log(
          'Error analyzing image: $e',
          name: _logTag,
          error: e,
          stackTrace: stackTrace,
          level: 1000,
        );
      }
      _debugLog('Analysis failed after ${stopwatch.elapsedMilliseconds}ms', level: 1000);
      rethrow;
    }
  }

  /// Calculate blur score using Laplacian variance method
  /// This method detects overall/average blur across the entire image.
  /// For localized blur detection (e.g., blurry spot in center), see _calculateLocalizedBlurScore
  /// 
  /// Returns a value between 0.0 (sharp) and 1.0 (very blurry)
  double _calculateBlurScore(img.Image image) {
    _debugLog('Calculating blur score for image ${image.width}x${image.height}');
    // Convert to grayscale for blur detection
    final img.Image gray = img.grayscale(image);
    
    // Helper function to get grayscale value from pixel
    // For grayscale images, all channels are the same, so we use red channel
    int getGrayValue(img.Pixel pixel) {
      return pixel.r.toInt();
    }
    
    // Calculate Laplacian variance across the entire image
    // This gives us an AVERAGE blur score - works well for uniform blur
    // but may miss localized blur spots
    double variance = 0.0;
    double mean = 0.0;
    int count = 0;

    // Sample pixels for performance (every 2nd pixel)
    // We scan the ENTIRE image to get an average blur measurement
    for (int y = 1; y < gray.height - 1; y += 2) {
      for (int x = 1; x < gray.width - 1; x += 2) {
        final int center = getGrayValue(gray.getPixel(x, y));
        final int right = getGrayValue(gray.getPixel(x + 1, y));
        final int bottom = getGrayValue(gray.getPixel(x, y + 1));
        final int left = getGrayValue(gray.getPixel(x - 1, y));
        final int top = getGrayValue(gray.getPixel(x, y - 1));
        
        // Laplacian operator: measures edge strength at this pixel
        // High value = sharp edge, Low value = blurry/no edge
        // Formula: L = |4*center - (left + right + top + bottom)|
        final double laplacian = (center * 4 - right - bottom - left - top).abs().toDouble();
        
        mean += laplacian;
        count++;
      }
    }

    if (count == 0) return 0.5;

    mean /= count;

    // Calculate variance - measures consistency of edge strength
    // High variance = mix of sharp and blurry areas OR many strong edges
    // Low variance = uniformly blurry (no strong edges anywhere)
    for (int y = 1; y < gray.height - 1; y += 2) {
      for (int x = 1; x < gray.width - 1; x += 2) {
        final int center = getGrayValue(gray.getPixel(x, y));
        final int right = getGrayValue(gray.getPixel(x + 1, y));
        final int bottom = getGrayValue(gray.getPixel(x, y + 1));
        final int left = getGrayValue(gray.getPixel(x - 1, y));
        final int top = getGrayValue(gray.getPixel(x, y - 1));
        
        final double laplacian = (center * 4 - right - bottom - left - top).abs().toDouble();
        
        variance += (laplacian - mean) * (laplacian - mean);
      }
    }

    variance /= count;

    // Use the same improved method as region blur for consistency
    // Calculate gradient magnitude for overall image
    double totalGradient = 0.0;
    int gradientCount = 0;
    
    for (int y = 1; y < gray.height - 1; y++) {
      for (int x = 1; x < gray.width - 1; x++) {
        final int center = getGrayValue(gray.getPixel(x, y));
        final int right = getGrayValue(gray.getPixel(x + 1, y));
        final int bottom = getGrayValue(gray.getPixel(x, y + 1));
        
        final double gx = (right - center).abs().toDouble();
        final double gy = (bottom - center).abs().toDouble();
        final double gradient = (gx + gy) / 2.0;
        
        totalGradient += gradient;
        gradientCount++;
      }
    }
    
    final double avgGradient = gradientCount > 0 ? totalGradient / gradientCount : 0.0;
    
    // Combine variance and gradient methods
    final double varianceBlur = 1.0 - (variance / 100.0).clamp(0.0, 1.0);
    final double gradientBlur = 1.0 - (avgGradient / 30.0).clamp(0.0, 1.0);
    final double normalizedBlur = (varianceBlur * 0.4) + (gradientBlur * 0.6);

    _debugLog('Blur calculation: variance=$variance, avgGradient=$avgGradient, varianceBlur=${varianceBlur.toStringAsFixed(3)}, gradientBlur=${gradientBlur.toStringAsFixed(3)}, normalized=$normalizedBlur');

    return normalizedBlur.clamp(0.0, 1.0);
  }

  /// Calculate localized blur detection by analyzing image regions separately
  /// Uses a grid-based approach to detect blur spots anywhere in the image
  /// Returns a map with blur scores for different regions
  Map<String, double> _calculateLocalizedBlurScore(img.Image image) {
    final img.Image gray = img.grayscale(image);
    
    int getGrayValue(img.Pixel pixel) {
      return pixel.r.toInt();
    }
    
    // Use a grid-based approach: divide image into a 3x3 grid (9 regions)
    // This provides better coverage than just 5 fixed regions
    final int gridCols = 3;
    final int gridRows = 3;
    final int regionWidth = gray.width ~/ gridCols;
    final int regionHeight = gray.height ~/ gridRows;
    
    final Map<String, double> blurScores = {};
    
    // Calculate blur for each grid cell
    for (int row = 0; row < gridRows; row++) {
      for (int col = 0; col < gridCols; col++) {
        final int startX = col * regionWidth;
        final int startY = row * regionHeight;
        
        // Ensure we don't go out of bounds
        final int width = (col == gridCols - 1) 
            ? gray.width - startX 
            : regionWidth;
        final int height = (row == gridRows - 1) 
            ? gray.height - startY 
            : regionHeight;
        
        final double regionBlur = _calculateRegionBlur(
          gray,
          startX,
          startY,
          width,
          height,
          getGrayValue,
        );
        
        // Name regions: topLeft, topCenter, topRight, middleLeft, center, middleRight, bottomLeft, bottomCenter, bottomRight
        String regionName;
        if (row == 0) {
          if (col == 0) {
            regionName = 'topLeft';
          } else if (col == 1) {
            regionName = 'topCenter';
          } else {
            regionName = 'topRight';
          }
        } else if (row == 1) {
          if (col == 0) {
            regionName = 'middleLeft';
          } else if (col == 1) {
            regionName = 'center';
          } else {
            regionName = 'middleRight';
          }
        } else {
          if (col == 0) {
            regionName = 'bottomLeft';
          } else if (col == 1) {
            regionName = 'bottomCenter';
          } else {
            regionName = 'bottomRight';
          }
        }
        
        blurScores[regionName] = regionBlur;
      }
    }
    
    // Also keep the old 5-region approach for backward compatibility
    // But prioritize the grid-based results
    return blurScores;
  }

  /// Calculate blur score for a specific region of the image
  /// Uses multiple methods: Laplacian variance + gradient magnitude analysis
  double _calculateRegionBlur(
    img.Image gray,
    int startX,
    int startY,
    int width,
    int height,
    int Function(img.Pixel) getGrayValue,
  ) {
    final int endX = (startX + width).clamp(0, gray.width - 1);
    final int endY = (startY + height).clamp(0, gray.height - 1);
    
    // Method 1: Laplacian variance (original method)
    double variance = 0.0;
    double mean = 0.0;
    int count = 0;
    double maxLaplacian = 0.0;
    
    // Sample every pixel (not every 2nd) for better detection of small blur spots
    for (int y = startY + 1; y < endY - 1; y++) {
      for (int x = startX + 1; x < endX - 1; x++) {
        final int center = getGrayValue(gray.getPixel(x, y));
        final int right = getGrayValue(gray.getPixel(x + 1, y));
        final int bottom = getGrayValue(gray.getPixel(x, y + 1));
        final int left = getGrayValue(gray.getPixel(x - 1, y));
        final int top = getGrayValue(gray.getPixel(x, y - 1));
        
        final double laplacian = (center * 4 - right - bottom - left - top).abs().toDouble();
        mean += laplacian;
        if (laplacian > maxLaplacian) maxLaplacian = laplacian;
        count++;
      }
    }
    
    if (count == 0) return 0.5;
    
    mean /= count;
    
    // Calculate variance for this region
    for (int y = startY + 1; y < endY - 1; y++) {
      for (int x = startX + 1; x < endX - 1; x++) {
        final int center = getGrayValue(gray.getPixel(x, y));
        final int right = getGrayValue(gray.getPixel(x + 1, y));
        final int bottom = getGrayValue(gray.getPixel(x, y + 1));
        final int left = getGrayValue(gray.getPixel(x - 1, y));
        final int top = getGrayValue(gray.getPixel(x, y - 1));
        
        final double laplacian = (center * 4 - right - bottom - left - top).abs().toDouble();
        variance += (laplacian - mean) * (laplacian - mean);
      }
    }
    
    variance /= count;
    
    // Method 2: Gradient magnitude analysis
    // Blurred areas have lower gradient magnitudes
    double totalGradient = 0.0;
    int gradientCount = 0;
    
    for (int y = startY + 1; y < endY - 1; y++) {
      for (int x = startX + 1; x < endX - 1; x++) {
        final int center = getGrayValue(gray.getPixel(x, y));
        final int right = getGrayValue(gray.getPixel(x + 1, y));
        final int bottom = getGrayValue(gray.getPixel(x, y + 1));
        
        // Calculate gradient magnitude (Sobel-like)
        final double gx = (right - center).abs().toDouble();
        final double gy = (bottom - center).abs().toDouble();
        final double gradient = (gx + gy) / 2.0;
        
        totalGradient += gradient;
        gradientCount++;
      }
    }
    
    final double avgGradient = gradientCount > 0 ? totalGradient / gradientCount : 0.0;
    
    // Combine both methods
    // Normalize variance: lower variance = more blurry
    // For images with mixed sharp/blurry areas, variance can be misleading
    // So we also consider the average gradient magnitude
    final double varianceBlur = 1.0 - (variance / 100.0).clamp(0.0, 1.0); // More sensitive threshold
    
    // Normalize gradient: lower gradient = more blurry
    // Typical sharp images have avg gradient > 20, blurry < 10
    final double gradientBlur = 1.0 - (avgGradient / 30.0).clamp(0.0, 1.0);
    
    // Combine: if either method detects blur, we consider it blurry
    // Weight gradient more heavily as it's better at detecting content blur
    final double combinedBlur = (varianceBlur * 0.4) + (gradientBlur * 0.6);
    
    return combinedBlur.clamp(0.0, 1.0);
  }

  /// Calculate overall quality score based on multiple factors
  /// 
  /// If [readabilityScore] is provided and not null, it indicates large text was detected.
  /// In that case, blend base quality (50%) with readability (50%).
  double _calculateQualityScore(
    img.Image image,
    double blurScore,
    int width,
    int height,
    double fileSizeMB,
    double? readabilityScore,
  ) {
    // Factor 1: Resolution score (higher resolution = better quality)
    // Dynamic: Don't penalize low resolution if image is sharp
    // Consider sharpness-adjusted resolution threshold
    final double sharpnessFactor = 1.0 - blurScore;
    final double resolutionScore = ((width * height) / (1920 * 1080)).clamp(0.0, 1.0);
    // If image is very sharp, don't penalize low resolution as much
    final double adjustedResolutionScore = resolutionScore * 0.7 + (sharpnessFactor * 0.3);
    
    // Factor 2: Blur score (less blur = better quality)
    final double sharpnessScore = 1.0 - blurScore;
    
    // Factor 3: Compression quality score (replaces simple file size)
    final double compressionScore = _calculateCompressionQualityScore(
      width,
      height,
      fileSizeMB,
    );
    
    // Base quality score (general image quality)
    final double baseQualityScore = (
      adjustedResolutionScore * 0.3 +
      sharpnessScore * 0.5 +
      compressionScore * 0.2
    );
    
    // If large text detected, blend with readability score
    if (readabilityScore != null) {
      // Blend: 50% base quality + 50% readability
      return ((baseQualityScore * 0.5) + (readabilityScore * 0.5)).clamp(0.0, 1.0);
    }
    
    return baseQualityScore.clamp(0.0, 1.0);
  }

  /// Calculate compression quality score based on bits per pixel
  /// 
  /// Accounts for compression ratio relative to resolution.
  /// Penalizes over-compression (artifacts) and inefficient compression.
  double _calculateCompressionQualityScore(
    int width,
    int height,
    double fileSizeMB,
  ) {
    // Calculate bits per pixel
    final int totalPixels = width * height;
    final int totalBytes = (fileSizeMB * 1024 * 1024).toInt();
    final double bitsPerPixel = totalBytes > 0 ? (totalBytes * 8) / totalPixels : 0.0;
    
    // Expected bpp ranges based on resolution (dynamic)
    // Higher resolution can tolerate lower bpp (more pixels = more redundancy)
    final int megapixels = (totalPixels / 1000000).round();
    double minGoodBpp, maxGoodBpp;
    
    if (megapixels >= 8) {  // 4K+ (8+ MP)
      minGoodBpp = 0.3;
      maxGoodBpp = 1.5;
    } else if (megapixels >= 2) {  // 1080p+ (2-8 MP)
      minGoodBpp = 0.5;
      maxGoodBpp = 2.0;
    } else {  // Lower res (< 2 MP)
      minGoodBpp = 1.0;
      maxGoodBpp = 3.0;
    }
    
    // Score calculation
    double compressionScore;
    
    if (bitsPerPixel < minGoodBpp) {
      // Over-compressed: penalize heavily (artifacts make text unreadable)
      compressionScore = (bitsPerPixel / minGoodBpp) * 0.5; // Max 0.5 for over-compressed
    } else if (bitsPerPixel <= maxGoodBpp) {
      // Good range: linear scale from 0.5 to 1.0
      compressionScore = 0.5 + ((bitsPerPixel - minGoodBpp) / (maxGoodBpp - minGoodBpp)) * 0.5;
    } else {
      // Over-compressed (uncompressed/inefficient): slight penalty
      compressionScore = 1.0 - ((bitsPerPixel - maxGoodBpp) / maxGoodBpp).clamp(0.0, 0.3);
    }
    
    return compressionScore.clamp(0.0, 1.0);
  }

  /// Calculate readability score (text-focused quality assessment)
  /// 
  /// Predicts OCR success probability based on factors affecting text readability.
  /// Only calculated when large text is detected or readability assessment is enabled.
  double _calculateReadabilityScore(
    img.Image image,
    double blurScore,
    int width,
    int height,
    double fileSizeMB,
    bool hasLargeText,
  ) {
    // Factor 1: Sharpness for text (60% weight - most critical)
    // Text requires higher sharpness than general images
    final double textSharpnessScore = (1.0 - blurScore).clamp(0.0, 1.0);
    
    // Factor 2: Resolution adequacy for text (20% weight)
    // Dynamic threshold: if image is sharp, lower resolution is acceptable
    // For text, we need minimum resolution but sharpness matters more
    final double sharpnessFactor = 1.0 - blurScore;
    final double resolutionScore = ((width * height) / (1920 * 1080)).clamp(0.0, 1.0);
    // If very sharp, accept lower resolution (cropped high-quality image)
    final double textResolutionScore = resolutionScore * 0.6 + (sharpnessFactor * 0.4);
    
    // Factor 3: Compression quality for text (20% weight)
    // Text artifacts are more critical than general compression
    final double compressionScore = _calculateCompressionQualityScore(
      width,
      height,
      fileSizeMB,
    );
    
    // Weighted average (text-focused)
    final double readabilityScore = (
      textSharpnessScore * 0.6 +
      textResolutionScore * 0.2 +
      compressionScore * 0.2
    );
    
    return readabilityScore.clamp(0.0, 1.0);
  }

  /// Detect if text is cut off at image edges
  /// 
  /// Uses hybrid approach: image analysis (edge detection) + optional OCR.
  /// Returns map with 'isCutOff' boolean and 'edges' list.
  Future<Map<String, dynamic>> _detectCutOff(
    img.Image image,
    String? imageFilePath,
    String? extractedText,
    bool ocrPerformed,
  ) async {
    final List<String> cutOffEdges = [];
    bool isCutOff = false;
    
    // Method 1: Image analysis - detect high-contrast edges near image boundaries
    // This works even without OCR
    final img.Image gray = img.grayscale(image);
    final int edgeThreshold = 10; // Pixels from edge to analyze
    final double contrastThreshold = 30.0; // Minimum contrast for text-like patterns
    
    // Check top edge
    if (_hasTextLikePatternNearEdge(gray, 'top', edgeThreshold, contrastThreshold)) {
      cutOffEdges.add('top');
      isCutOff = true;
    }
    
    // Check bottom edge
    if (_hasTextLikePatternNearEdge(gray, 'bottom', edgeThreshold, contrastThreshold)) {
      cutOffEdges.add('bottom');
      isCutOff = true;
    }
    
    // Check left edge
    if (_hasTextLikePatternNearEdge(gray, 'left', edgeThreshold, contrastThreshold)) {
      cutOffEdges.add('left');
      isCutOff = true;
    }
    
    // Check right edge
    if (_hasTextLikePatternNearEdge(gray, 'right', edgeThreshold, contrastThreshold)) {
      cutOffEdges.add('right');
      isCutOff = true;
    }
    
    // Method 2: OCR-based detection (if OCR was performed and text found)
    if (ocrPerformed && extractedText != null && extractedText.isNotEmpty) {
      // Check if text appears incomplete (ends abruptly, incomplete words)
      // This is a heuristic - incomplete text might indicate cut-off
      final words = extractedText.trim().split(RegExp(r'\s+'));
      if (words.isNotEmpty) {
        // Check if last word is very short (might be cut off)
        final lastWord = words.last;
        if (lastWord.length < 3 && words.length > 1) {
          // Might be cut off, but don't add duplicate edges
          if (!isCutOff) {
            // Text seems incomplete but no edge pattern detected
            // This could be natural text ending, so we're conservative
          }
        }
      }
    }
    
    return {
      'isCutOff': isCutOff,
      'edges': cutOffEdges.isNotEmpty ? cutOffEdges : null,
    };
  }

  /// Check if there are text-like patterns near a specific edge
  /// 
  /// Text-like patterns: high contrast, vertical/horizontal edges
  bool _hasTextLikePatternNearEdge(
    img.Image gray,
    String edge,
    int threshold,
    double contrastThreshold,
  ) {
    int getGrayValue(img.Pixel pixel) => pixel.r.toInt();
    
    double totalContrast = 0.0;
    int contrastCount = 0;
    
    if (edge == 'top') {
      // Analyze top edge region
      for (int y = 0; y < threshold.clamp(0, gray.height - 1); y++) {
        for (int x = 1; x < gray.width - 1; x++) {
          final int center = getGrayValue(gray.getPixel(x, y));
          final int right = getGrayValue(gray.getPixel(x + 1, y));
          final int bottom = getGrayValue(gray.getPixel(x, y + 1));
          
          final double horizontalContrast = (center - right).abs().toDouble();
          final double verticalContrast = (center - bottom).abs().toDouble();
          final double maxContrast = horizontalContrast > verticalContrast 
              ? horizontalContrast 
              : verticalContrast;
          
          if (maxContrast > contrastThreshold) {
            totalContrast += maxContrast;
            contrastCount++;
          }
        }
      }
    } else if (edge == 'bottom') {
      // Analyze bottom edge region
      final int startY = (gray.height - threshold).clamp(0, gray.height - 1);
      for (int y = startY; y < gray.height - 1; y++) {
        for (int x = 1; x < gray.width - 1; x++) {
          final int center = getGrayValue(gray.getPixel(x, y));
          final int right = getGrayValue(gray.getPixel(x + 1, y));
          final int top = getGrayValue(gray.getPixel(x, y - 1));
          
          final double horizontalContrast = (center - right).abs().toDouble();
          final double verticalContrast = (center - top).abs().toDouble();
          final double maxContrast = horizontalContrast > verticalContrast 
              ? horizontalContrast 
              : verticalContrast;
          
          if (maxContrast > contrastThreshold) {
            totalContrast += maxContrast;
            contrastCount++;
          }
        }
      }
    } else if (edge == 'left') {
      // Analyze left edge region
      for (int x = 0; x < threshold.clamp(0, gray.width - 1); x++) {
        for (int y = 1; y < gray.height - 1; y++) {
          final int center = getGrayValue(gray.getPixel(x, y));
          final int right = getGrayValue(gray.getPixel(x + 1, y));
          final int bottom = getGrayValue(gray.getPixel(x, y + 1));
          
          final double horizontalContrast = (center - right).abs().toDouble();
          final double verticalContrast = (center - bottom).abs().toDouble();
          final double maxContrast = horizontalContrast > verticalContrast 
              ? horizontalContrast 
              : verticalContrast;
          
          if (maxContrast > contrastThreshold) {
            totalContrast += maxContrast;
            contrastCount++;
          }
        }
      }
    } else if (edge == 'right') {
      // Analyze right edge region
      final int startX = (gray.width - threshold).clamp(0, gray.width - 1);
      for (int x = startX; x < gray.width - 1; x++) {
        for (int y = 1; y < gray.height - 1; y++) {
          final int center = getGrayValue(gray.getPixel(x, y));
          final int left = getGrayValue(gray.getPixel(x - 1, y));
          final int bottom = getGrayValue(gray.getPixel(x, y + 1));
          
          final double horizontalContrast = (center - left).abs().toDouble();
          final double verticalContrast = (center - bottom).abs().toDouble();
          final double maxContrast = horizontalContrast > verticalContrast 
              ? horizontalContrast 
              : verticalContrast;
          
          if (maxContrast > contrastThreshold) {
            totalContrast += maxContrast;
            contrastCount++;
          }
        }
      }
    }
    
    // If we found significant contrast patterns near edge, likely text cut-off
    if (contrastCount > 0) {
      final double avgContrast = totalContrast / contrastCount;
      // Threshold: if average contrast is high and we have enough samples, likely cut-off
      return avgContrast > contrastThreshold * 1.5 && contrastCount > 10;
    }
    
    return false;
  }

  /// Dispose resources and clean up
  void dispose() {
    _debugLog('Disposing ImageAnalysisService');
    _textRecognizer.close();
  }
}
