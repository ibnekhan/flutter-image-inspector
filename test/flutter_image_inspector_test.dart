import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_image_inspector/flutter_image_inspector.dart';

void main() {
  group('AnalysisConfig', () {
    test('default constructor enables blur, quality and readability but not OCR',
        () {
      const config = AnalysisConfig();
      expect(config.enableBlurDetection, isTrue);
      expect(config.enableQualityAssessment, isTrue);
      expect(config.enableReadabilityAssessment, isTrue);
      expect(config.enableOCR, isFalse);
    });

    test('.all() enables every feature', () {
      const config = AnalysisConfig.all();
      expect(config.enableBlurDetection, isTrue);
      expect(config.enableQualityAssessment, isTrue);
      expect(config.enableReadabilityAssessment, isTrue);
      expect(config.enableOCR, isTrue);
    });

    test('.none() disables every feature', () {
      const config = AnalysisConfig.none();
      expect(config.enableBlurDetection, isFalse);
      expect(config.enableQualityAssessment, isFalse);
      expect(config.enableReadabilityAssessment, isFalse);
      expect(config.enableOCR, isFalse);
    });

    test('individual features can be overridden', () {
      const config = AnalysisConfig(
        enableBlurDetection: false,
        enableQualityAssessment: false,
        enableReadabilityAssessment: false,
        enableOCR: true,
      );
      expect(config.enableBlurDetection, isFalse);
      expect(config.enableQualityAssessment, isFalse);
      expect(config.enableReadabilityAssessment, isFalse);
      expect(config.enableOCR, isTrue);
    });
  });

  group('AnalysisResult', () {
    AnalysisResult buildResult({
      double blurScore = 0.0,
      double qualityScore = 0.0,
      Map<String, double>? localizedBlurScores,
    }) {
      return AnalysisResult(
        blurScore: blurScore,
        qualityScore: qualityScore,
        localizedBlurScores: localizedBlurScores,
        width: 1920,
        height: 1080,
        fileSizeMB: 1.0,
      );
    }

    group('qualityDescription', () {
      test('returns High for scores >= 0.8', () {
        expect(buildResult(qualityScore: 0.8).qualityDescription, 'High');
        expect(buildResult(qualityScore: 0.95).qualityDescription, 'High');
      });
      test('returns Medium for scores in [0.6, 0.8)', () {
        expect(buildResult(qualityScore: 0.6).qualityDescription, 'Medium');
        expect(buildResult(qualityScore: 0.79).qualityDescription, 'Medium');
      });
      test('returns Low for scores in [0.4, 0.6)', () {
        expect(buildResult(qualityScore: 0.4).qualityDescription, 'Low');
        expect(buildResult(qualityScore: 0.59).qualityDescription, 'Low');
      });
      test('returns Very Low for scores < 0.4', () {
        expect(buildResult(qualityScore: 0.39).qualityDescription, 'Very Low');
        expect(buildResult(qualityScore: 0.0).qualityDescription, 'Very Low');
      });
    });

    group('blurDescription', () {
      test('returns Sharp for scores < 0.3', () {
        expect(buildResult(blurScore: 0.0).blurDescription, 'Sharp');
        expect(buildResult(blurScore: 0.29).blurDescription, 'Sharp');
      });
      test('returns Slightly Blurry for scores in [0.3, 0.5)', () {
        expect(buildResult(blurScore: 0.3).blurDescription, 'Slightly Blurry');
        expect(buildResult(blurScore: 0.49).blurDescription, 'Slightly Blurry');
      });
      test('returns Blurry for scores in [0.5, 0.7)', () {
        expect(buildResult(blurScore: 0.5).blurDescription, 'Blurry');
        expect(buildResult(blurScore: 0.69).blurDescription, 'Blurry');
      });
      test('returns Very Blurry for scores >= 0.7', () {
        expect(buildResult(blurScore: 0.7).blurDescription, 'Very Blurry');
        expect(buildResult(blurScore: 1.0).blurDescription, 'Very Blurry');
      });
    });

    group('mostBlurryRegion', () {
      test('returns null when localizedBlurScores is null', () {
        expect(buildResult().mostBlurryRegion, isNull);
      });
      test('returns null when localizedBlurScores is empty', () {
        expect(buildResult(localizedBlurScores: {}).mostBlurryRegion, isNull);
      });
      test('returns the region with the highest blur score', () {
        final result = buildResult(localizedBlurScores: {
          'topLeft': 0.1,
          'center': 0.8,
          'bottomRight': 0.4,
        });
        expect(result.mostBlurryRegion, 'center');
      });
    });

    group('hasLocalizedBlur', () {
      test('returns false when localizedBlurScores is null', () {
        expect(buildResult().hasLocalizedBlur, isFalse);
      });
      test('returns false when there are fewer than 2 regions', () {
        expect(
          buildResult(localizedBlurScores: {'center': 0.9}).hasLocalizedBlur,
          isFalse,
        );
      });
      test('returns false when blur variation is within 0.3', () {
        final result = buildResult(localizedBlurScores: {
          'a': 0.4,
          'b': 0.6, // difference of 0.2
        });
        expect(result.hasLocalizedBlur, isFalse);
      });
      test('returns true when blur variation exceeds 0.3', () {
        final result = buildResult(localizedBlurScores: {
          'a': 0.1,
          'b': 0.8, // difference of 0.7
        });
        expect(result.hasLocalizedBlur, isTrue);
      });
    });

    test('width, height and fileSizeMB are always available', () {
      final result = buildResult();
      expect(result.width, 1920);
      expect(result.height, 1080);
      expect(result.fileSizeMB, 1.0);
    });

    test('disabled-feature fields fall back to safe defaults', () {
      final result = buildResult();
      expect(result.isBlurry, isFalse);
      expect(result.blurScore, 0.0);
      expect(result.localizedBlurScores, isNull);
      expect(result.qualityScore, 0.0);
      expect(result.readabilityScore, isNull);
      expect(result.hasText, isFalse);
      expect(result.extractedText, isNull);
      expect(result.isCutOff, isFalse);
      expect(result.cutOffEdges, isNull);
    });
  });
}
