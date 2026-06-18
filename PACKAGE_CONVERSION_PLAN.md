# Flutter Package Conversion Plan
## Converting flutter-image-inspector to a pub.dev Package

### 📋 Overview
Convert the current Flutter app into a reusable package that can be published to pub.dev, allowing other developers to use the image analysis functionality in their apps.

---

## 🎯 Goals

1. **Extract Core Functionality** - Make image analysis reusable
2. **Create Package Structure** - Follow pub.dev standards
3. **Keep Example App** - Move current app to `example/` directory
4. **Add Documentation** - Comprehensive README and API docs
5. **Prepare for Publishing** - Meet pub.dev requirements

---

## 📁 Proposed Project Structure

```
flutter-image-inspector/
├── lib/
│   ├── flutter_image_inspector.dart          # Main export file
│   ├── src/
│   │   ├── models/
│   │   │   └── analysis_result.dart          # AnalysisResult model
│   │   └── services/
│   │       ├── image_analysis_service.dart    # Core analysis service
│   │       └── blur_detection.dart           # Blur detection algorithms (optional split)
│   └── flutter_image_inspector.dart          # Public API exports
│
├── example/                                   # Example app (current app)
│   ├── lib/
│   │   ├── main.dart                         # Example app entry
│   │   ├── screens/
│   │   │   ├── home_screen.dart
│   │   │   └── analysis_result_screen.dart
│   │   ├── providers/
│   │   │   └── image_analysis_provider.dart
│   │   └── services/
│   │       ├── image_picker_service.dart      # Example-specific
│   │       └── permission_service.dart        # Example-specific
│   ├── pubspec.yaml                          # Example app dependencies
│   └── android/                              # Example app configs
│   └── ios/                                  # Example app configs
│
├── test/                                     # Package tests
│   ├── image_analysis_service_test.dart
│   └── analysis_result_test.dart
│
├── pubspec.yaml                              # Package dependencies
├── README.md                                 # Package documentation
├── CHANGELOG.md                              # Version history
├── LICENSE                                   # License file
└── analysis_options.yaml                     # Linter config
```

---

## 🔄 Step-by-Step Conversion Plan

### Phase 1: Restructure Project (Foundation)

#### Step 1.1: Create Package Structure
- [ ] Create `lib/src/` directory structure
- [ ] Move core services to `lib/src/services/`
- [ ] Move models to `lib/src/models/`
- [ ] Create main export file `lib/flutter_image_inspector.dart`

#### Step 1.2: Create Example App
- [ ] Create `example/` directory
- [ ] Move current app code to `example/lib/`
- [ ] Move `android/` and `ios/` to `example/` (or keep at root for package)
- [ ] Create `example/pubspec.yaml` with package dependency

#### Step 1.3: Update Package pubspec.yaml
- [ ] Change `publish_to: 'none'` → `publish_to: 'https://pub.dev'`
- [ ] Update package name (keep or change)
- [ ] Update description for package
- [ ] Remove app-specific dependencies (move to example)
- [ ] Keep only package dependencies:
  - `image` (for image processing)
  - `google_mlkit_text_recognition` (for OCR)
  - `flutter` SDK

---

### Phase 2: Refactor Core Code (Package API)

#### Step 2.1: Extract Core Service
- [ ] Refactor `ImageAnalysisService` to accept `Uint8List` instead of `File`
  - Makes it platform-agnostic
  - Users can pass image bytes from any source
- [ ] Remove `dart:io` dependency from core service
- [ ] Keep analysis logic intact

#### Step 2.2: Create Public API
- [ ] Create `lib/flutter_image_inspector.dart`:
  ```dart
  library flutter_image_inspector;
  
  export 'src/models/analysis_result.dart';
  export 'src/services/image_analysis_service.dart';
  ```

#### Step 2.3: Update Imports
- [ ] Update all internal imports to use `package:` imports
- [ ] Update example app to import package

---

### Phase 3: Separate Concerns (Optional but Recommended)

#### Step 3.1: Split Services (Optional)
- [ ] Extract blur detection to `blur_detection.dart`
- [ ] Extract quality assessment to `quality_assessment.dart`
- [ ] Keep OCR in main service or separate file

#### Step 3.2: Make Services Configurable
- [ ] Add configuration options:
  - Blur detection sensitivity
  - Quality thresholds
  - OCR language options

---

### Phase 4: Example App Setup

#### Step 4.1: Create Example App
- [ ] Move current app to `example/lib/`
- [ ] Update `example/pubspec.yaml`:
  ```yaml
  dependencies:
    flutter:
      sdk: flutter
    flutter_image_inspector:
      path: ../
    # Other example-specific dependencies
  ```

#### Step 4.2: Keep Helper Services in Example
- [ ] `ImagePickerService` - stays in example (users implement their own)
- [ ] `PermissionService` - stays in example (users implement their own)
- [ ] `ImageAnalysisProvider` - stays in example (users choose state management)

---

### Phase 5: Documentation & Publishing Prep

#### Step 5.1: Update README.md
- [ ] Add package description
- [ ] Add installation instructions
- [ ] Add usage examples
- [ ] Add API documentation
- [ ] Add feature list
- [ ] Add screenshots/GIFs

#### Step 5.2: Create CHANGELOG.md
- [ ] Document version history
- [ ] Follow semantic versioning

#### Step 5.3: Add LICENSE
- [ ] Choose license (MIT recommended for pub.dev)
- [ ] Add LICENSE file

#### Step 5.4: Add Tests
- [ ] Unit tests for `ImageAnalysisService`
- [ ] Unit tests for `AnalysisResult`
- [ ] Test blur detection algorithms
- [ ] Test quality assessment

---

### Phase 6: Package Configuration

#### Step 6.1: Update pubspec.yaml for Package
```yaml
name: flutter_image_inspector
description: A Flutter package for analyzing images including blur detection, quality assessment, and OCR text recognition.
version: 1.0.0
homepage: https://github.com/ibnekhan/flutter-image-inspector
repository: https://github.com/ibnekhan/flutter-image-inspector
issue_tracker: https://github.com/ibnekhan/flutter-image-inspector/issues

environment:
  sdk: '>=3.9.0 <4.0.0'
  flutter: ">=3.0.0"

dependencies:
  flutter:
    sdk: flutter
  image: ^4.3.0
  google_mlkit_text_recognition: ^0.12.0

dev_dependencies:
  flutter_test:
    sdk: flutter
  flutter_lints: ^5.0.0

flutter:
  # No uses-material-design for packages
```

#### Step 6.2: Platform Support
- [ ] Ensure Android support
- [ ] Ensure iOS support
- [ ] Test on both platforms

---

## 📝 Key Changes Required

### 1. ImageAnalysisService Refactoring

**Current:**
```dart
Future<AnalysisResult> analyzeImage(File imageFile) async {
  final Uint8List imageBytes = await imageFile.readAsBytes();
  // ...
}
```

**Package Version:**
```dart
Future<AnalysisResult> analyzeImage(Uint8List imageBytes) async {
  // Remove File dependency - accept bytes directly
  // ...
}
```

**Benefits:**
- Platform-agnostic (works with web, mobile, desktop)
- Users can pass image bytes from any source
- More flexible API

### 2. Remove App-Specific Dependencies

**Move to Example App:**
- `image_picker` - Users choose their own image picker
- `camera` - Users choose their own camera solution
- `permission_handler` - Users handle permissions their way
- `provider` - Users choose their state management
- `path_provider` - Not needed in core package

**Keep in Package:**
- `image` - Core image processing
- `google_mlkit_text_recognition` - OCR functionality

### 3. Public API Design

**Simple API:**
```dart
import 'package:flutter_image_inspector/flutter_image_inspector.dart';

final service = ImageAnalysisService();
final result = await service.analyzeImage(imageBytes);
print('Blur score: ${result.blurScore}');
print('Quality: ${result.qualityScore}');
print('Has text: ${result.hasText}');
```

---

## ✅ Pre-Publishing Checklist

### Code Quality
- [ ] All code follows Dart/Flutter style guide
- [ ] No linter warnings
- [ ] All public APIs documented
- [ ] Code formatted (`dart format .`)

### Testing
- [ ] Unit tests written and passing
- [ ] Example app works correctly
- [ ] Tested on Android
- [ ] Tested on iOS

### Documentation
- [ ] README.md complete
- [ ] API documentation added
- [ ] Usage examples provided
- [ ] CHANGELOG.md created
- [ ] LICENSE file added

### Package Configuration
- [ ] `pubspec.yaml` properly configured
- [ ] Version follows semantic versioning
- [ ] Dependencies are correct
- [ ] No platform-specific code in core package

### Publishing
- [ ] Run `flutter pub publish --dry-run`
- [ ] Fix any issues found
- [ ] Verify package name availability on pub.dev
- [ ] Publish: `flutter pub publish`

---

## 🚀 Publishing Steps

1. **Test Locally:**
   ```bash
   flutter pub publish --dry-run
   ```

2. **Verify Package:**
   ```bash
   flutter analyze
   flutter test
   ```

3. **Publish:**
   ```bash
   flutter pub publish
   ```

4. **After Publishing:**
   - Package will be available at: `https://pub.dev/packages/flutter_image_inspector`
   - Users can add: `flutter_image_inspector: ^1.0.0` to their `pubspec.yaml`

---

## 📦 Package Name Considerations

**Current:** `flutter_image_inspector`

**Options:**
1. Keep: `flutter_image_inspector` (descriptive, clear)
2. Shorter: `image_inspector` (if available)
3. More specific: `image_quality_analyzer` (if available)

**Check availability:** https://pub.dev/packages/flutter_image_inspector

---

## 🎨 Example Usage (After Conversion)

### Basic Usage
```dart
import 'package:flutter_image_inspector/flutter_image_inspector.dart';
import 'package:image_picker/image_picker.dart';

final picker = ImagePicker();
final image = await picker.pickImage(source: ImageSource.gallery);
if (image != null) {
  final bytes = await image.readAsBytes();
  
  final service = ImageAnalysisService();
  final result = await service.analyzeImage(bytes);
  
  print('Blur: ${result.blurScore}');
  print('Quality: ${result.qualityScore}');
  print('Text: ${result.extractedText}');
}
```

### Advanced Usage
```dart
final service = ImageAnalysisService();

// Analyze image from bytes
final result = await service.analyzeImage(imageBytes);

// Check blur
if (result.isBlurry) {
  print('Image is blurry: ${result.blurScore}');
}

// Check localized blur
if (result.hasLocalizedBlur) {
  print('Most blurry region: ${result.mostBlurryRegion}');
}

// Check quality
print('Quality: ${result.qualityDescription}');
```

---

## ⚠️ Important Notes

1. **Breaking Changes:** Converting to package will require API changes
2. **Version:** Start with `1.0.0` for first release
3. **Backward Compatibility:** Current app will need updates to use package
4. **Documentation:** Comprehensive docs are crucial for package adoption
5. **Testing:** More tests needed for package reliability

---

## 📅 Estimated Timeline

- **Phase 1-2:** 2-3 hours (restructuring)
- **Phase 3:** 1-2 hours (refactoring)
- **Phase 4:** 1 hour (example app)
- **Phase 5:** 2-3 hours (documentation)
- **Phase 6:** 1 hour (configuration)
- **Testing:** 1-2 hours

**Total:** ~8-12 hours

---

## 🎯 Success Criteria

✅ Package can be installed via `pubspec.yaml`  
✅ Example app demonstrates all features  
✅ All tests pass  
✅ Documentation is complete  
✅ Package published to pub.dev  
✅ Other developers can use it successfully  

---

## Next Steps

1. Review and approve this plan
2. Start with Phase 1 (restructuring)
3. Test incrementally after each phase
4. Get feedback before publishing
5. Publish to pub.dev
