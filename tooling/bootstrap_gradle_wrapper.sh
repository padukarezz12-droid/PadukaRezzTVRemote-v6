#!/usr/bin/env bash
set -euo pipefail

# This archive intentionally avoids shipping an unverified wrapper JAR.
# Generate the official Gradle wrapper using an installed Gradle CLI.
GRADLE_VERSION="${GRADLE_VERSION:-8.11.1}"
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ANDROID_DIR="$ROOT_DIR/android"
TEMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TEMP_DIR"' EXIT

if ! command -v gradle >/dev/null 2>&1; then
  echo "Gradle CLI tidak ditemukan. Install Gradle ${GRADLE_VERSION}, lalu jalankan ulang script ini." >&2
  exit 1
fi

printf 'plugins {}\n' > "$TEMP_DIR/build.gradle"
(
  cd "$TEMP_DIR"
  gradle wrapper --gradle-version "$GRADLE_VERSION" --distribution-type bin --no-daemon
)

mkdir -p "$ANDROID_DIR/gradle/wrapper"
cp "$TEMP_DIR/gradlew" "$ANDROID_DIR/gradlew"
cp "$TEMP_DIR/gradlew.bat" "$ANDROID_DIR/gradlew.bat"
cp "$TEMP_DIR/gradle/wrapper/gradle-wrapper.jar" "$ANDROID_DIR/gradle/wrapper/gradle-wrapper.jar"
cp "$TEMP_DIR/gradle/wrapper/gradle-wrapper.properties" "$ANDROID_DIR/gradle/wrapper/gradle-wrapper.properties"
chmod +x "$ANDROID_DIR/gradlew"

echo "Gradle Wrapper ${GRADLE_VERSION} dibuat di android/."
