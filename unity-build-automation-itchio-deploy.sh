
---

### `itchio-uploader.sh` (script file)

```bash
#!/usr/bin/env bash
#
# Unity Build Automation → itch.io post-build script
#
# - Runs on Unity Build Automation (DevOps) Windows builders (Cygwin bash)
# - Downloads the official itch.io “butler” CLI if not already present
# - Locates the Unity WebGL build output folder (must include index.html)
# - Copies the build, zips it into a valid .zip for itch.io uploads
# - Pushes the zip to itch.io under the specified channel via butler
#
# Usage:
#   1. Add this script to your repo and commit it
#   2. Make the script executable (chmod +x)
#   3. In Unity Build Automation, configure it as a **Post-build Script**
#   4. Add your itch.io API key in an env var named `BUTLER_API_KEY`
#   5. Update the configuration block below to match your project

set -e

echo "== Unity Build Automation → itch.io uploader =="

# ------------------------------------------------------------------------------
# 1. USER CONFIGURATION — update these values for your game/project
# ------------------------------------------------------------------------------

ITCH_USERNAME="your_username_here"         # itch.io username
ITCH_GAME_SLUG="your_game_slug_here"       # the slug of your game on itch.io
ITCH_CHANNEL="webgl"                       # channel name (e.g. webgl/html5/demo)

UCB_TARGET_NAME="webgl"                    # Unity Build Automation target name
UCB_BUILD_FOLDER_NAME="YourBuildFolderName" # Folder name that contains index.html

# ------------------------------------------------------------------------------
# 2. ENVIRONMENT CHECKS
# ------------------------------------------------------------------------------

echo "[Step] Checking environment..."
echo "  BUILDER_OS: ${BUILDER_OS:-<not set>}"
if [[ "${BUILDER_OS:-}" != "WINDOWS" ]]; then
  echo "ERROR: This script is written for the WINDOWS builder image (Cygwin bash)."
  echo "       Current BUILDER_OS = '${BUILDER_OS:-unset}'."
  exit 1
fi

if [[ -z "${BUTLER_API_KEY:-}" ]]; then
  echo "ERROR: Environment variable BUTLER_API_KEY is not set."
  echo "       Define it as a secret environment variable in your Unity Build Automation project."
  exit 1
fi

BUILD_DIR="${WORKSPACE:-$PWD}"
echo "  Workspace directory: $BUILD_DIR"

# Mask the API key in logs (if supported)
echo "::mask-value::$BUTLER_API_KEY" || true

# ------------------------------------------------------------------------------
# 3. INSTALL OR REUSE BUTLER CLI
# ------------------------------------------------------------------------------

BUTLER_EXE="$BUILD_DIR/butler.exe"

if [[ -x "$BUTLER_EXE" ]]; then
  echo "[Step] Reusing existing butler executable."
else
  echo "[Step] Downloading butler CLI..."

  ZIP_URL="https://broth.itch.ovh/butler/windows-amd64/LATEST/archive/default"
  ZIP_FILE="$BUILD_DIR/butler_win.zip"

  curl -L -o "$ZIP_FILE" "$ZIP_URL" || { echo "ERROR: Download of butler CLI failed."; exit 1; }
  if [[ ! -s "$ZIP_FILE" ]]; then
    echo "ERROR: Downloaded butler archive is empty: $ZIP_FILE"; exit 1
  fi

  DEST_DIR="$BUILD_DIR/butler_temp"
  mkdir -p "$DEST_DIR"

  WIN_ZIP_PATH=$(cygpath -w "$ZIP_FILE")
  WIN_DEST_PATH=$(cygpath -w "$DEST_DIR")

  powershell.exe -NoProfile -Command "Expand-Archive -LiteralPath '$WIN_ZIP_PATH' -DestinationPath '$WIN_DEST_PATH' -Force"
  if [[ $? -ne 0 ]]; then
    echo "ERROR: PowerShell Expand-Archive failed."; exit 1
  fi

  FOUND=$(find "$DEST_DIR" -type f -iname "butler.exe" | head -n1)
  if [[ -z "$FOUND" ]]; then
    echo "ERROR: butler.exe not found after extraction."; exit 1
  fi

  mv "$FOUND" "$BUTLER_EXE" || { echo "ERROR: Moving butler.exe failed."; exit 1; }
  chmod +x "$BUTLER_EXE" || { echo "ERROR: chmod of butler.exe failed."; exit 1; }

  rm -rf "$DEST_DIR" "$ZIP_FILE"
fi

echo "  Butler version --> $("$BUTLER_EXE" -V)"

# ------------------------------------------------------------------------------
# 4. LOCATE WEBGL BUILD OUTPUT
# ------------------------------------------------------------------------------

echo "[Step] Locating Unity WebGL build output..."
ARTIFACT_DIR_UNIX="$BUILD_DIR/.build/last/$UCB_TARGET_NAME/$UCB_BUILD_FOLDER_NAME"
echo "  Expecting folder: $ARTIFACT_DIR_UNIX"

if [[ ! -d "$ARTIFACT_DIR_UNIX" ]]; then
  echo "ERROR: Build folder not found at: $ARTIFACT_DIR_UNIX"
  exit 1
fi

if [[ ! -f "$ARTIFACT_DIR_UNIX/index.html" ]]; then
  echo "ERROR: index.html not found at root of build folder."
  exit 1
fi

UPLOAD_DIR_UNIX="$BUILD_DIR/itch_upload"
rm -rf "$UPLOAD_DIR_UNIX"
mkdir -p "$UPLOAD_DIR_UNIX"

echo "  Copying build contents to upload directory..."
cp -R "$ARTIFACT_DIR_UNIX"/. "$UPLOAD_DIR_UNIX"

# ------------------------------------------------------------------------------
# 5. ZIP THE BUILD FOLDER
# ------------------------------------------------------------------------------

echo "[Step] Zipping the build directory..."
UPLOAD_ZIP_UNIX="$BUILD_DIR/itch_upload.zip"
rm -f "$UPLOAD_ZIP_UNIX"

WIN_UPLOAD_SRC="$(cygpath -w "$UPLOAD_DIR_UNIX")\\*"
WIN_UPLOAD_ZIP="$(cygpath -w "$UPLOAD_ZIP_UNIX")"

powershell.exe -NoProfile -Command "Compress-Archive -Path '$WIN_UPLOAD_SRC' -DestinationPath '$WIN_UPLOAD_ZIP' -Force"
if [[ $? -ne 0 || ! -f "$UPLOAD_ZIP_UNIX" ]]; then
  echo "ERROR: Failed to create upload zip."; exit 1
fi

echo "  Zip created: $UPLOAD_ZIP_UNIX"

# ------------------------------------------------------------------------------
# 6. PUSH TO ITCH.IO VIA BUTLER
# ------------------------------------------------------------------------------

echo "[Step] Uploading to itch.io..."
TARGET="$ITCH_USERNAME/$ITCH_GAME_SLUG:$ITCH_CHANNEL"
WIN_UPLOAD_ZIP="$(cygpath -w "$UPLOAD_ZIP_UNIX")"

USER_VERSION="$(date -u +%Y%m%d%H%M%S)"
echo "  Target: $TARGET"
echo "  Uploading version: $USER_VERSION"

"$BUTLER_EXE" push "$WIN_UPLOAD_ZIP" "$TARGET" --userversion "$USER_VERSION" || { echo "ERROR: butler push failed."; exit 1; }

echo "== Finished upload to itch.io =="
exit 0
