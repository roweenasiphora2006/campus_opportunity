
#!/bin/bash
set -e

echo "Installing Flutter 3.47.9..."

git clone --depth 1 --branch 3.47.9 \
  https://github.com/flutter/flutter.git /tmp/flutter

export PATH="/tmp/flutter/bin:$PATH"

echo "Checking Flutter version..."
flutter --version

echo "Installing project dependencies..."
flutter pub get

echo "Building Flutter web application..."
flutter build web --release

echo "Flutter web build completed!"
