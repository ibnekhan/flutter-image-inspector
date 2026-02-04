class AnalysisResult {
  final bool isBlurry;
  final double blurScore; // 0.0 (sharp) to 1.0 (very blurry) - average across entire image
  final Map<String, double>? localizedBlurScores; // Blur scores for different regions
  final double qualityScore; // 0.0 (low) to 1.0 (high)
  final bool hasText;
  final String? extractedText;
  final int width;
  final int height;
  final double fileSizeMB;

  AnalysisResult({
    required this.isBlurry,
    required this.blurScore,
    this.localizedBlurScores,
    required this.qualityScore,
    required this.hasText,
    this.extractedText,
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
