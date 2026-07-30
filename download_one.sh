#!/bin/bash
# Quick single-file download from RunPod Web Terminal
# Usage:
#   bash /download_one.sh "URL" "/ComfyUI/models/..../file"

set -e
URL="$1"
DEST="$2"

if [ -z "$URL" ] || [ -z "$DEST" ]; then
  echo "Usage: $0 <URL> <DEST_PATH>"
  exit 1
fi

if [ -n "$CIVITAI_TOKEN" ] && [[ "$URL" == *"civitai."* ]] && [[ "$URL" != *"token="* ]]; then
  if [[ "$URL" == *"?"* ]]; then URL="${URL}&token=${CIVITAI_TOKEN}"; else URL="${URL}?token=${CIVITAI_TOKEN}"; fi
fi

mkdir -p "$(dirname "$DEST")"
echo "Downloading -> $DEST"
wget --show-progress -O "$DEST.tmp" "$URL"
mv "$DEST.tmp" "$DEST"
ls -lh "$DEST"
echo "OK"
