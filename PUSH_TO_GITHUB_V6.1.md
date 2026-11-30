# Push V6.1.0 to GitHub from Ubuntu/VPS

This ZIP is a source snapshot and does not contain `.git` history or credentials. The commands below clone the existing repository, create an upgrade branch, copy the upgraded source over it, and push the branch for review.

## 1. Prerequisites

```bash
sudo apt update
sudo apt install -y git unzip rsync
```

Authenticate with GitHub CLI if available:

```bash
gh auth login
gh auth setup-git
```

Alternatively, use your configured SSH key. Do not paste a personal access token into a command or commit it to the repository.

## 2. Clone and create the branch

```bash
cd ~
git clone https://github.com/padukarezz12-droid/PadukaRezzTVRemote-v6.git
cd PadukaRezzTVRemote-v6
git fetch origin
git switch -c feature/v6-ultimate-upgrade origin/main
```

If the repository's default branch is not `main`, replace `origin/main` with the actual default branch.

## 3. Upload and extract the ZIP

Upload `PadukaRezzTVRemote-v6.1.0-ULTIMATE.zip` to your VPS, for example into `~/`. Then run:

```bash
mkdir -p ~/paduka-v6.1-stage
unzip -q ~/PadukaRezzTVRemote-v6.1.0-ULTIMATE.zip -d ~/paduka-v6.1-stage
rsync -av ~/paduka-v6.1-stage/PadukaRezzTVRemote-v6-main/ ./
```

Review before committing:

```bash
git status --short
git diff --stat
git diff --check
```

## 4. Commit and push

```bash
git add -A
git commit -m "feat: upgrade Paduka Rezz TV Remote to 6.1.0"
git push -u origin feature/v6-ultimate-upgrade
```

Open a Pull Request from `feature/v6-ultimate-upgrade` into `main`. Review the diff before merging. Do not use force-push.

## 5. Run and download the Android build

GitHub Actions should run automatically on the push. Open the repository → Actions → latest `Paduka Rezz TV Remote CI` run. Confirm format, analyze, tests, APK, and AAB steps all succeed. Download the artifact named `paduka-rezz-tv-remote-v6.1.0-android`.

## Local Flutter checks (optional)

```bash
flutter pub get
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test --reporter expanded
flutter build apk --release
flutter build appbundle --release
```

The release build currently uses debug signing for personal testing. It is not a Play Store upload-signed release.
