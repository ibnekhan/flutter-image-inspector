import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/image_analysis_provider.dart';
import '../models/analysis_result.dart';

class AnalysisResultScreen extends StatefulWidget {
  const AnalysisResultScreen({super.key});

  @override
  State<AnalysisResultScreen> createState() => _AnalysisResultScreenState();
}

class _AnalysisResultScreenState extends State<AnalysisResultScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<ImageAnalysisProvider>().analyzeImage();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Analysis Results'),
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
      ),
      body: Consumer<ImageAnalysisProvider>(
        builder: (context, provider, child) {
          if (provider.isAnalyzing) {
            return const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 16),
                  Text('Analyzing image...'),
                ],
              ),
            );
          }

          if (provider.errorMessage != null) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.error_outline, size: 64, color: Colors.red),
                    const SizedBox(height: 16),
                    Text(
                      provider.errorMessage!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 16),
                    ),
                    const SizedBox(height: 24),
                    ElevatedButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Go Back'),
                    ),
                  ],
                ),
              ),
            );
          }

          final result = provider.analysisResult;
          final image = provider.selectedImage;

          if (result == null || image == null) {
            return const Center(child: Text('No analysis results available'));
          }

          return SingleChildScrollView(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Image Preview
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.file(
                    image,
                    fit: BoxFit.contain,
                    height: 300,
                  ),
                ),
                const SizedBox(height: 24),

                // Analysis Results
                _buildResultCard(
                  'Blur Detection (Overall)',
                  result.isBlurry ? 'Blurry' : 'Sharp',
                  result.blurDescription,
                  result.blurScore,
                  result.isBlurry ? Colors.orange : Colors.green,
                ),
                const SizedBox(height: 16),

                // Localized Blur Detection
                if (result.localizedBlurScores != null &&
                    result.localizedBlurScores!.isNotEmpty) ...[
                  _buildLocalizedBlurCard(result.localizedBlurScores!),
                  const SizedBox(height: 16),
                ],

                _buildResultCard(
                  'Quality Assessment',
                  result.qualityDescription,
                  'Overall image quality',
                  result.qualityScore,
                  _getQualityColor(result.qualityScore),
                ),
                const SizedBox(height: 16),

                _buildInfoCard(
                  'Image Information',
                  [
                    'Dimensions: ${result.width} × ${result.height}',
                    'File Size: ${result.fileSizeMB.toStringAsFixed(2)} MB',
                  ],
                ),
                const SizedBox(height: 16),

                // OCR Results
                if (result.hasText) ...[
                  _buildTextCard(
                    'Text Detection (OCR)',
                    result.extractedText ?? 'No text found',
                  ),
                  const SizedBox(height: 16),
                ] else
                  _buildInfoCard(
                    'Text Detection',
                    ['No text detected in image'],
                  ),

                const SizedBox(height: 24),

                // Action Buttons
                ElevatedButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Analyze Another Image'),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildResultCard(
    String title,
    String status,
    String description,
    double score,
    Color statusColor,
  ) {
    return Card(
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    status,
                    style: TextStyle(
                      color: statusColor,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(description),
            const SizedBox(height: 12),
            LinearProgressIndicator(
              value: score,
              backgroundColor: Colors.grey[300],
              valueColor: AlwaysStoppedAnimation<Color>(statusColor),
            ),
            const SizedBox(height: 4),
            Text(
              'Score: ${(score * 100).toStringAsFixed(1)}%',
              style: TextStyle(fontSize: 12, color: Colors.grey[600]),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoCard(String title, List<String> items) {
    return Card(
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            ...items.map((item) => Padding(
                  padding: const EdgeInsets.only(bottom: 8.0),
                  child: Row(
                    children: [
                      const Icon(Icons.info_outline, size: 16),
                      const SizedBox(width: 8),
                      Expanded(child: Text(item)),
                    ],
                  ),
                )),
          ],
        ),
      ),
    );
  }

  Widget _buildTextCard(String title, String text) {
    return Card(
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.text_fields, color: Colors.blue),
                const SizedBox(width: 8),
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.grey[100],
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                text,
                style: const TextStyle(fontSize: 14),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Color _getQualityColor(double score) {
    if (score >= 0.8) return Colors.green;
    if (score >= 0.6) return Colors.blue;
    if (score >= 0.4) return Colors.orange;
    return Colors.red;
  }

  Widget _buildLocalizedBlurCard(Map<String, double> localizedBlurScores) {
    // Check if there's significant variation (localized blur)
    final scores = localizedBlurScores.values.toList();
    final minScore = scores.reduce((a, b) => a < b ? a : b);
    final maxScore = scores.reduce((a, b) => a > b ? a : b);
    final hasLocalizedBlur = (maxScore - minScore) > 0.3;

    // Find most blurry region
    String? mostBlurryRegion;
    double maxBlur = 0.0;
    localizedBlurScores.forEach((region, score) {
      if (score > maxBlur) {
        maxBlur = score;
        mostBlurryRegion = region;
      }
    });

    return Card(
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Localized Blur Detection',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                if (hasLocalizedBlur)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.orange.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Text(
                      'Localized Blur Detected',
                      style: TextStyle(
                        color: Colors.orange,
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            if (hasLocalizedBlur && mostBlurryRegion != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 12.0),
                child: Text(
                  'Most blurry region: ${_formatRegionName(mostBlurryRegion!)} (${(maxBlur * 100).toStringAsFixed(1)}% blur)',
                  style: const TextStyle(
                    fontWeight: FontWeight.w500,
                    color: Colors.orange,
                  ),
                ),
              ),
            const Text(
              'Blur scores by region:',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
            ),
            const SizedBox(height: 8),
            ...localizedBlurScores.entries.map((entry) {
              final regionName = _formatRegionName(entry.key);
              final blurScore = entry.value;
              final isBlurry = blurScore > 0.5;
              return Padding(
                padding: const EdgeInsets.only(bottom: 8.0),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        regionName,
                        style: const TextStyle(fontSize: 14),
                      ),
                    ),
                    SizedBox(
                      width: 100,
                      child: LinearProgressIndicator(
                        value: blurScore,
                        backgroundColor: Colors.grey[300],
                        valueColor: AlwaysStoppedAnimation<Color>(
                          isBlurry ? Colors.orange : Colors.green,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      width: 50,
                      child: Text(
                        '${(blurScore * 100).toStringAsFixed(0)}%',
                        style: TextStyle(
                          fontSize: 12,
                          color: isBlurry ? Colors.orange : Colors.green,
                          fontWeight: FontWeight.w500,
                        ),
                        textAlign: TextAlign.right,
                      ),
                    ),
                  ],
                ),
              );
            }),
          ],
        ),
      ),
    );
  }

  String _formatRegionName(String region) {
    switch (region) {
      case 'center':
        return 'Center';
      case 'topLeft':
        return 'Top Left';
      case 'topCenter':
        return 'Top Center';
      case 'topRight':
        return 'Top Right';
      case 'middleLeft':
        return 'Middle Left';
      case 'middleRight':
        return 'Middle Right';
      case 'bottomLeft':
        return 'Bottom Left';
      case 'bottomCenter':
        return 'Bottom Center';
      case 'bottomRight':
        return 'Bottom Right';
      default:
        return region;
    }
  }
}
