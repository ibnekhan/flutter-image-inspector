/// Configuration for image analysis features
/// 
/// Allows enabling/disabling specific analysis features for performance
/// and use-case optimization.
/// 
/// Example:
/// ```dart
/// // Default: blur detection, quality, and readability enabled
/// final config = AnalysisConfig();
/// 
/// // Only OCR
/// final config = AnalysisConfig(
///   enableBlurDetection: false,
///   enableQualityAssessment: false,
///   enableReadabilityAssessment: false,
///   enableOCR: true,
/// );
/// 
/// // Only blur detection
/// final config = AnalysisConfig(
///   enableBlurDetection: true,
///   enableQualityAssessment: false,
///   enableReadabilityAssessment: false,
///   enableOCR: false,
/// );
/// ```
class AnalysisConfig {
  /// Enable blur detection (overall and localized)
  /// 
  /// When disabled, blur-related calculations are skipped for better performance.
  /// Default: `true`
  final bool enableBlurDetection;

  /// Enable image quality assessment
  /// 
  /// When disabled, quality calculations are skipped.
  /// Default: `true`
  final bool enableQualityAssessment;

  /// Enable readability assessment (text-focused quality)
  /// 
  /// When enabled, calculates readability score and detects cut-off text.
  /// Cut-off detection is automatically enabled when readability is enabled.
  /// Default: `true`
  final bool enableReadabilityAssessment;

  /// Enable OCR text recognition
  /// 
  /// When disabled, OCR processing is skipped for better performance.
  /// OCR may still be used internally for cut-off detection if readability is enabled.
  /// Default: `false`
  final bool enableOCR;

  const AnalysisConfig({
    this.enableBlurDetection = true,
    this.enableQualityAssessment = true,
    this.enableReadabilityAssessment = true,
    this.enableOCR = false,
  });

  /// Create config with all features enabled
  const AnalysisConfig.all()
      : enableBlurDetection = true,
        enableQualityAssessment = true,
        enableReadabilityAssessment = true,
        enableOCR = true;

  /// Create config with all features disabled (only basic info)
  const AnalysisConfig.none()
      : enableBlurDetection = false,
        enableQualityAssessment = false,
        enableReadabilityAssessment = false,
        enableOCR = false;
}
