# Image Inspector Mobile App

Image Inspector Mobile app implemented in Flutter.

## What is this repository for?

This repository contains the source code for the Image Inspector mobile application, a Flutter-based app that allows users to pick or capture images and analyze them for:
- **Blur Detection**: Detects if an image is blurry and provides a blur score
- **Quality Assessment**: Evaluates overall image quality based on resolution, sharpness, and file size
- **OCR Detection**: Extracts text from images using Google ML Kit
- **Image Information**: Displays image dimensions, file size, and other metadata

**Current Version:** 1.0.0+1

## Features

- 📸 Pick images from gallery
- 📷 Capture images from camera
- 🔍 Blur detection using Laplacian variance algorithm
- ⭐ Quality assessment with multi-factor analysis
- 📝 OCR text recognition using Google ML Kit
- 📊 Detailed analysis results with visual indicators
- 🎨 Modern Material Design 3 UI

## How do I get set up?

### Prerequisites

- Flutter SDK (managed via FVM - see setup below)
- Dart SDK >=3.9.0 <4.0.0
- Android Studio / IntelliJ IDEA or VS Code
- Xcode (for iOS development on macOS)
- Git

### Quick Start

1. Clone the repository
2. Install FVM (see FVM Setup section below)
3. **Create `android/local.properties`** (see Configuration section below)
4. Install project dependencies: `fvm flutter pub get`
5. Run the app: `fvm flutter run`

### Configuration

#### Android local.properties Setup

The `android/local.properties` file is required for Android builds but is gitignored (contains user-specific paths). You need to create this file manually with the following values:

1. **Create the file**:
   ```bash
   touch android/local.properties
   ```

2. **Add the following content** (update paths to match your system):
   ```properties
   # Android SDK location (required)
   sdk.dir=/path/to/your/Android/sdk
   
   # Flutter SDK location (required if not using FVM, optional with FVM)
   flutter.sdk=/path/to/your/flutter/sdk
   
   # Optional: Version information (defaults are used if not specified)
   flutter.buildMode=debug
   flutter.versionName=1.0.0
   flutter.versionCode=1
   ```

3. **Finding your Android SDK path**:
   - **macOS/Linux**: Usually at `~/Library/Android/sdk` (macOS) or `~/Android/Sdk` (Linux)
   - **Windows**: Usually at `C:\Users\<YourUsername>\AppData\Local\Android\Sdk`
   - Or check Android Studio: `File` → `Settings` → `Appearance & Behavior` → `System Settings` → `Android SDK` → `Android SDK Location`

4. **Finding your Flutter SDK path**:
   - **If using FVM**: Use `fvm flutter --version` to see the path, or check `.fvm/flutter_sdk`
   - **If using system Flutter**: Use `flutter --version` to see the path, or check `which flutter`

**Example `local.properties` (macOS with FVM)**:
```properties
sdk.dir=/Users/yourusername/Library/Android/sdk
flutter.sdk=/Users/yourusername/fvm/versions/3.35.7
flutter.buildMode=debug
flutter.versionName=1.0.0
flutter.versionCode=1
```

**Note**: The `flutter.versionCode` and `flutter.versionName` are optional - defaults will be used if not specified. The `sdk.dir` is **required** for Android builds to work.

#### App Permissions

The app requires the following permissions:
- **Camera**: For capturing images
- **Photo Library**: For selecting images from gallery
- **Storage**: For accessing image files

These permissions are automatically configured in:
- `android/app/src/main/AndroidManifest.xml` (Android)
- `ios/Runner/Info.plist` (iOS)

### Dependencies

All dependencies are managed through `pubspec.yaml`. Install them with:
```bash
fvm flutter pub get
```

Key dependencies:
- `image_picker`: For picking and capturing images
- `camera`: For camera access
- `image`: For image processing and analysis
- `google_mlkit_text_recognition`: For OCR text detection
- `provider`: For state management

### Running Tests

```bash
fvm flutter test
```

### Building the App

```bash
# Build APK for Android
fvm flutter build apk

# Build iOS app (macOS only)
fvm flutter build ios
```

## Flutter Version Management (FVM) Setup

This project uses FVM (Flutter Version Management) to ensure consistent Flutter versions across all developers and environments.

### Prerequisites

1. **Install FVM** (if not already installed):
   ```bash
   # Using Homebrew (macOS)
   brew tap leoafarias/fvm
   brew install fvm
   
   # Using Dart pub
   dart pub global activate fvm
   ```

2. **Verify FVM installation**:
   ```bash
   fvm --version
   ```

### Project Setup

1. **Install the required Flutter version**:
   ```bash
   fvm install
   ```

2. **Use the project's Flutter version**:
   ```bash
   fvm use
   ```

3. **Get dependencies**:
   ```bash
   fvm flutter pub get
   ```

### IDE Configuration

#### Android Studio / IntelliJ IDEA

The project includes pre-configured IDE settings for Android Studio. The Flutter SDK path is automatically set to use FVM.

**Manual configuration** (if needed):
1. Open Android Studio
2. Go to `File` → `Settings` → `Languages & Frameworks` → `Flutter`
3. Set Flutter SDK path to: `$PROJECT_DIR$/.fvm/flutter_sdk`

#### VS Code

The project includes pre-configured VS Code settings. The Flutter SDK path is automatically set to use FVM.

**Manual configuration** (if needed):
1. Open VS Code
2. Go to `File` → `Preferences` → `Settings`
3. Search for "dart.flutterSdkPath"
4. Set it to: `.fvm/flutter_sdk`

### Common Commands

```bash
# Run the app
fvm flutter run

# Build the app
fvm flutter build

# Run tests
fvm flutter test

# Analyze code
fvm flutter analyze

# Format code
fvm flutter format

# Get dependencies
fvm flutter pub get

# Upgrade dependencies
fvm flutter pub upgrade
```

### Switching Flutter Versions

If you need to switch to a different Flutter version:

1. **Update .fvmrc**:
   ```bash
   fvm use <version>
   ```

2. **Install the new version**:
   ```bash
   fvm install
   ```

3. **Update dependencies**:
   ```bash
   fvm flutter pub get
   ```

### Troubleshooting

**Issue**: Android Studio doesn't recognize Flutter SDK
- **Solution**: Restart Android Studio after setting the Flutter SDK path

**Issue**: VS Code shows Flutter SDK not found
- **Solution**: Reload VS Code window (`Cmd+Shift+P` → "Developer: Reload Window")

**Issue**: Build fails with version mismatch
- **Solution**: Run `fvm use` to ensure you're using the correct Flutter version

**Issue**: Camera or gallery permissions not working
- **Solution**: Ensure permissions are properly configured in AndroidManifest.xml (Android) or Info.plist (iOS)

## Project Structure

```
lib/
├── main.dart                 # App entry point
├── models/
│   └── analysis_result.dart  # Analysis result data model
├── providers/
│   └── image_analysis_provider.dart  # State management
├── screens/
│   ├── home_screen.dart      # Main screen for image selection
│   └── analysis_result_screen.dart  # Results display screen
└── services/
    ├── image_analysis_service.dart  # Image analysis logic
    └── image_picker_service.dart    # Image picker/camera logic
```

## How It Works

### Blur Detection
The app uses the Laplacian variance method to detect blur:
1. Converts image to grayscale
2. Applies Laplacian operator to detect edges
3. Calculates variance of Laplacian values
4. Lower variance indicates more blur

### Quality Assessment
Quality score is calculated based on:
- **Resolution** (30% weight): Higher resolution = better quality
- **Sharpness** (50% weight): Less blur = better quality
- **File Size** (20% weight): Reasonable file size indicates good compression

### OCR Detection
Uses Google ML Kit Text Recognition to:
1. Process the image
2. Detect and extract text
3. Display extracted text in results

## Contribution Guidelines

### Code Standards

All code follows Flutter best practices:
- Uses Provider for state management
- Follows Material Design 3 guidelines
- Implements proper error handling
- Uses const constructors where possible

### Commit Messages

All commits should follow conventional commit format:
```
<type>: <description>
```

Types: `feat`, `fix`, `docs`, `style`, `refactor`, `test`, `chore`

## License

This project is open source and available for use.

## Support

For questions or issues:
- Check existing issues in the repository
- Review the Flutter documentation
- Contact the development team
