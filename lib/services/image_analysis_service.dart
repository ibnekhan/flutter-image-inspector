import 'dart:io';
import 'dart:typed_data';
import 'dart:developer' as developer;
import 'package:image/image.dart' as img;
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import '../models/analysis_result.dart';

/// Service for analyzing images (blur detection, quality assessment, OCR)
class ImageAnalysisService {
  static const String _logTag = 'ImageAnalysisService';
  final TextRecognizer _textRecognizer = TextRecognizer();

  /// Analyze an image for blur, quality, and text content
  /// Returns AnalysisResult containing all analysis metrics
  Future<AnalysisResult> analyzeImage(File imageFile) async {
    final Stopwatch stopwatch = Stopwatch()..start();

    try {
      developer.log(
        'Starting image analysis',
        name: _logTag,
      );
      developer.log(
        'Image path: ${imageFile.path}',
        name: _logTag,
      );

      // Read image file
      developer.log(
        'Reading image file',
        name: _logTag,
      );
      final Uint8List imageBytes = await imageFile.readAsBytes();
      developer.log(
        'Image file read: ${imageBytes.length} bytes',
        name: _logTag,
      );

      // Decode image
      developer.log(
        'Decoding image',
        name: _logTag,
      );
      final img.Image? decodedImage = img.decodeImage(imageBytes);

      if (decodedImage == null) {
        developer.log(
          'Failed to decode image',
          name: _logTag,
          level: 1000, // Error level
        );
        throw Exception('Failed to decode image');
      }

      developer.log(
        'Image decoded successfully: ${decodedImage.width}x${decodedImage.height}',
        name: _logTag,
      );

      // Get image dimensions
      final int width = decodedImage.width;
      final int height = decodedImage.height;

      // Calculate file size in MB
      final double fileSizeMB = imageFile.lengthSync() / (1024 * 1024);
      developer.log(
        'Image dimensions: $width x $height, File size: ${fileSizeMB.toStringAsFixed(2)} MB',
        name: _logTag,
      );

      // Analyze localized blur first (detects blur spots in specific regions)
      developer.log(
        'Starting localized blur analysis',
        name: _logTag,
      );
      final Stopwatch localizedBlurStopwatch = Stopwatch()..start();
      final Map<String, double> localizedBlurScores = _calculateLocalizedBlurScore(decodedImage);
      localizedBlurStopwatch.stop();

      developer.log(
        'Localized blur analysis completed in ${localizedBlurStopwatch.elapsedMilliseconds}ms',
        name: _logTag,
      );
      developer.log(
        'Localized blur scores: $localizedBlurScores',
        name: _logTag,
      );
      // Log detailed scores for debugging
      localizedBlurScores.forEach((region, score) {
        developer.log(
          '  $region: ${(score * 100).toStringAsFixed(1)}% blur',
          name: _logTag,
        );
      });

      // Calculate overall blur score - now considers both average AND maximum blur
      developer.log(
        'Starting overall blur analysis',
        name: _logTag,
      );
      final Stopwatch blurStopwatch = Stopwatch()..start();
      final double averageBlurScore = _calculateBlurScore(decodedImage);
      
      // Find maximum blur from localized regions
      double maxLocalizedBlur = 0.0;
      if (localizedBlurScores.isNotEmpty) {
        maxLocalizedBlur = localizedBlurScores.values.reduce((a, b) => a > b ? a : b);
      }
      
      // Combine average and maximum blur: if localized blur is high, it should influence overall score
      // Weight: 50% average (for uniform blur), 50% maximum (for localized blur spots)
      // This gives more weight to localized blur detection
      final double blurScore = (averageBlurScore * 0.5) + (maxLocalizedBlur * 0.5);
      
      blurStopwatch.stop();
      // Lower threshold to 0.2, or if any region has >40% blur, consider it blurry
      final bool isBlurry = blurScore > 0.2 || maxLocalizedBlur > 0.4;

      developer.log(
        'Blur analysis completed in ${blurStopwatch.elapsedMilliseconds}ms',
        name: _logTag,
      );
      developer.log(
        'Average blur score: ${averageBlurScore.toStringAsFixed(3)}, Max localized blur: ${maxLocalizedBlur.toStringAsFixed(3)}, Combined: ${blurScore.toStringAsFixed(3)}, Is blurry: $isBlurry',
        name: _logTag,
      );

      // Analyze quality
      developer.log(
        'Starting quality analysis',
        name: _logTag,
      );
      final double qualityScore = _calculateQualityScore(
        decodedImage,
        blurScore,
        width,
        height,
        fileSizeMB,
      );

      developer.log(
        'Quality score: ${qualityScore.toStringAsFixed(3)}',
        name: _logTag,
      );

      // Perform OCR
      developer.log(
        'Starting OCR text recognition',
        name: _logTag,
      );
      final Stopwatch ocrStopwatch = Stopwatch()..start();
      final InputImage inputImage = InputImage.fromFilePath(imageFile.path);
      final RecognizedText recognizedText =
          await _textRecognizer.processImage(inputImage);
      ocrStopwatch.stop();

      final bool hasText = recognizedText.text.isNotEmpty;
      final String? extractedText = hasText ? recognizedText.text : null;

      developer.log(
        'OCR completed in ${ocrStopwatch.elapsedMilliseconds}ms',
        name: _logTag,
      );
      developer.log(
        'Text detected: $hasText, Text length: ${recognizedText.text.length}',
        name: _logTag,
      );

      if (hasText && extractedText != null) {
        final String preview = extractedText.length > 100
            ? '${extractedText.substring(0, 100)}...'
            : extractedText;
        developer.log(
          'Extracted text preview: $preview',
          name: _logTag,
        );
      }

      stopwatch.stop();

      developer.log(
        'Image analysis completed successfully in ${stopwatch.elapsedMilliseconds}ms',
        name: _logTag,
      );

      return AnalysisResult(
        isBlurry: isBlurry,
        blurScore: blurScore,
        localizedBlurScores: localizedBlurScores,
        qualityScore: qualityScore,
        hasText: hasText,
        extractedText: extractedText,
        width: width,
        height: height,
        fileSizeMB: fileSizeMB,
      );
    } catch (e, stackTrace) {
      stopwatch.stop();
      developer.log(
        'Error analyzing image: $e',
        name: _logTag,
        error: e,
        stackTrace: stackTrace,
        level: 1000, // Error level
      );
      developer.log(
        'Analysis failed after ${stopwatch.elapsedMilliseconds}ms',
        name: _logTag,
        level: 1000,
      );
      rethrow;
    }
  }

  /// Calculate blur score using Laplacian variance method
  /// This method detects overall/average blur across the entire image.
  /// For localized blur detection (e.g., blurry spot in center), see _calculateLocalizedBlurScore
  /// 
  /// Returns a value between 0.0 (sharp) and 1.0 (very blurry)
  double _calculateBlurScore(img.Image image) {
    developer.log(
      'Calculating blur score for image ${image.width}x${image.height}',
      name: _logTag,
    );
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

    developer.log(
      'Blur calculation: variance=$variance, avgGradient=$avgGradient, varianceBlur=${varianceBlur.toStringAsFixed(3)}, gradientBlur=${gradientBlur.toStringAsFixed(3)}, normalized=$normalizedBlur',
      name: _logTag,
    );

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
  double _calculateQualityScore(
    img.Image image,
    double blurScore,
    int width,
    int height,
    double fileSizeMB,
  ) {
    // Factor 1: Resolution score (higher resolution = better quality)
    // Consider 1920x1080 as good baseline (score = 0.7)
    final double resolutionScore = ((width * height) / (1920 * 1080)).clamp(0.0, 1.0);
    
    // Factor 2: Blur score (less blur = better quality)
    final double sharpnessScore = 1.0 - blurScore;
    
    // Factor 3: File size score (reasonable file size indicates good compression/quality)
    // 1-5 MB is considered good range
    final double fileSizeScore = (fileSizeMB / 5.0).clamp(0.0, 1.0);
    
    // Weighted average
    final double qualityScore = (
      resolutionScore * 0.3 +
      sharpnessScore * 0.5 +
      fileSizeScore * 0.2
    );
    
    return qualityScore.clamp(0.0, 1.0);
  }

  /// Dispose resources and clean up
  void dispose() {
    developer.log(
      'Disposing ImageAnalysisService',
      name: _logTag,
    );
    _textRecognizer.close();
  }
}
