/// Result of image analysis containing blur, quality, and OCR metrics
/// 
/// This class encapsulates all the analysis results from [ImageAnalysisService].
/// Fields may be null or have default values if the corresponding feature was disabled.
class AnalysisResult {
  /// Whether the image is blurry (only meaningful if blur detection was enabled)
  final bool isBlurry;
  
  /// Blur score: 0.0 (sharp) to 1.0 (very blurry) - average across entire image
  /// Default: 0.0 if blur detection was disabled
  final double blurScore;
  
  /// Blur scores for different regions (null if blur detection was disabled)
  final Map<String, double>? localizedBlurScores;
  
  /// Quality score: 0.0 (low) to 1.0 (high)
  /// Default: 0.0 if quality assessment was disabled
  /// Note: When large text is detected, this score incorporates readability.
  final double qualityScore;
  
  /// Readability score: 0.0 (low) to 1.0 (high)
  /// Text-focused quality assessment predicting OCR success probability.
  /// Null if readability assessment was disabled or no significant text detected.
  final double? readabilityScore;
  
  /// Whether text was detected (only meaningful if OCR was enabled)
  final bool hasText;
  
  /// Extracted text content (null if OCR was disabled or no text found)
  final String? extractedText;
  
  /// Whether text appears to be cut off at image edges
  /// Only meaningful if readability assessment was enabled.
  final bool isCutOff;
  
  /// List of edges where text appears to be cut off
  /// Possible values: "top", "bottom", "left", "right"
  /// Null if readability assessment was disabled or no cut-off detected.
  final List<String>? cutOffEdges;
  
  /// Image width in pixels (always available)
  final int width;
  
  /// Image height in pixels (always available)
  final int height;
  
  /// File size in megabytes (always available)
  final double fileSizeMB;

  AnalysisResult({
    this.isBlurry = false,
    this.blurScore = 0.0,
    this.localizedBlurScores,
    this.qualityScore = 0.0,
    this.readabilityScore,
    this.hasText = false,
    this.extractedText,
    this.isCutOff = false,
    this.cutOffEdges,
    required this.width,
    required this.height,
    required this.fileSizeMB,
  });

  String get qualityDescription {
    if (qualityScore >= 0.8) return 'High';
    if (qualityScore >= 0.6) return 'Medium';
    if (qualityScore >= 0.4) return 'Low';
    return 'Very Low';
  }

  String get blurDescription {
    if (blurScore < 0.3) return 'Sharp';
    if (blurScore < 0.5) return 'Slightly Blurry';
    if (blurScore < 0.7) return 'Blurry';
    return 'Very Blurry';
  }

  /// Get the most blurry region from localized blur scores
  String? get mostBlurryRegion {
    if (localizedBlurScores == null || localizedBlurScores!.isEmpty) {
      return null;
    }
    
    String? maxRegion;
    double maxBlur = 0.0;
    
    localizedBlurScores!.forEach((region, score) {
      if (score > maxBlur) {
        maxBlur = score;
        maxRegion = region;
      }
    });
    
    return maxRegion;
  }

  /// Check if there's significant variation in blur across regions
  /// Returns true if blur varies significantly (indicating localized blur)
  bool get hasLocalizedBlur {
    if (localizedBlurScores == null || localizedBlurScores!.length < 2) {
      return false;
    }
    
    final scores = localizedBlurScores!.values.toList();
    final minScore = scores.reduce((a, b) => a < b ? a : b);
    final maxScore = scores.reduce((a, b) => a > b ? a : b);
    
    // If difference between min and max is > 0.3, we have localized blur
    return (maxScore - minScore) > 0.3;
  }
}
