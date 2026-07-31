#!/bin/bash
set -e

COMFY=/ComfyUI

# === Network Volume: переносим папку models на постоянное хранилище /workspace ===
if [ -d /workspace ]; then
  mkdir -p /workspace/ComfyUI/models
  if [ ! -L "$COMFY/models" ]; then
    echo "[volume] Переношу models на Network Volume (/workspace/ComfyUI/models)"
    rm -rf "$COMFY/models"
    ln -sfn /workspace/ComfyUI/models "$COMFY/models"
  else
    echo "[volume] models уже симлинк на Network Volume, пропускаю"
  fi
else
  echo "[volume] /workspace не найден — работаю без Network Volume (модели будут в Container Disk)"
fi

mkdir -p "$COMFY/models/checkpoints" \
  "$COMFY/models/checkpoints/special" \
  "$COMFY/models/checkpoints/Illustrious" \
  "$COMFY/models/diffusion_models/Anima" \
  "$COMFY/models/text_encoders" \
  "$COMFY/models/clip" \
  "$COMFY/models/vae" \
  "$COMFY/models/controlnet" \
  "$COMFY/models/loras/Anima/Style" \
  "$COMFY/models/upscale_models" \
  "$COMFY/models/sams" \
  "$COMFY/models/ultralytics/bbox" \
  "$COMFY/models/ultralytics/segm" \
  "$COMFY/models/AuraSR"

download_if_missing() {
  local url="$1"
  local dest="$2"
  if [ -f "$dest" ] && [ -s "$dest" ]; then
    echo "[skip] $dest"
    return 0
  fi
  echo "[download] $dest"
  mkdir -p "$(dirname "$dest")"
  local headers=()
  if [ -n "$HF_TOKEN" ] && [[ "$url" == *"huggingface.co"* ]]; then
    headers+=(--header="Authorization: Bearer ${HF_TOKEN}")
  fi
  for i in 1 2 3; do
    if wget -q --show-progress --timeout=90 "${headers[@]}" -O "$dest.tmp" "$url"; then
      if [ -s "$dest.tmp" ] && [ "$(wc -c < "$dest.tmp")" -gt 1000 ]; then
        mv "$dest.tmp" "$dest"
        echo "[ok] $(du -h "$dest" | cut -f1)  $dest"
        return 0
      fi
      echo "  file too small / error page, retry $i..."
      rm -f "$dest.tmp"
    else
      echo "  wget failed, retry $i..."
    fi
    sleep 3
  done
  echo "[ERROR] failed: $url"
  rm -f "$dest.tmp"
  return 1
}

civitai_url() {
  local u="$1"
  if [[ "$u" == *"token="* ]]; then echo "$u"; return; fi
  if [[ "$u" == *"?"* ]]; then echo "${u}&token=${CIVITAI_TOKEN}"; else echo "${u}?token=${CIVITAI_TOKEN}"; fi
}

echo "=============================================="
echo " ComfyUI Anima+Illustrious bootstrap"
echo "=============================================="

echo "=== [1/6] Anima base + VAE + text encoder ==="
download_if_missing \
  "https://huggingface.co/circlestone-labs/Anima/resolve/main/split_files/text_encoders/qwen_3_06b_base.safetensors" \
  "$COMFY/models/text_encoders/qwen_3_06b_base.safetensors" || true
if [ -f "$COMFY/models/text_encoders/qwen_3_06b_base.safetensors" ] && [ ! -e "$COMFY/models/clip/qwen_3_06b_base.safetensors" ]; then
  ln -sf ../text_encoders/qwen_3_06b_base.safetensors "$COMFY/models/clip/qwen_3_06b_base.safetensors"
fi
download_if_missing \
  "https://huggingface.co/Comfy-Org/Qwen-Image_ComfyUI/resolve/main/split_files/vae/qwen_image_vae.safetensors" \
  "$COMFY/models/vae/qwen_image_vae.safetensors" || true
download_if_missing \
  "https://huggingface.co/stabilityai/sdxl-vae/resolve/main/sdxl_vae.safetensors" \
  "$COMFY/models/vae/sdxl_vae.safetensors" || true

echo "=== [2/6] ControlNet / SAM / Upscalers ==="
download_if_missing \
  "https://huggingface.co/kohya-ss/Anima-LLLite/resolve/main/anima-lllite-inpainting-v2.safetensors" \
  "$COMFY/models/controlnet/anima-lllite-inpainting-v2.safetensors" || true
download_if_missing \
  "https://dl.fbaipublicfiles.com/segment_anything/sam_vit_l_0b3195.pth" \
  "$COMFY/models/sams/sam_vit_l_0b3195.pth" || true
download_if_missing \
  "https://huggingface.co/Comfy-Org/sam3.1/resolve/main/checkpoints/sam3.1_multiplex_fp16.safetensors" \
  "$COMFY/models/checkpoints/special/sam3.1_multiplex_fp16.safetensors" || true
download_if_missing \
  "https://huggingface.co/FacehugmanIII/4x_foolhardy_Remacri/resolve/main/4x_foolhardy_Remacri.pth" \
  "$COMFY/models/upscale_models/4x_foolhardy_Remacri.pth" || true
download_if_missing \
  "https://huggingface.co/ai-forever/Real-ESRGAN/resolve/main/RealESRGAN_x4.pth" \
  "$COMFY/models/upscale_models/RealESRGAN_x4.pth" || true
download_if_missing \
  "https://huggingface.co/Kim2091/2x-AnimeSharpV4/resolve/main/2x-AnimeSharpV4_Fast_RCAN_PU.safetensors" \
  "$COMFY/models/upscale_models/2x-AnimeSharpV4_Fast_RCAN_PU.safetensors" || true
download_if_missing \
  "https://huggingface.co/fal/AuraSR-v2/resolve/main/model.safetensors" \
  "$COMFY/models/AuraSR/aura-sr-v2.safetensors" || true

echo "=== [3/6] Ultralytics detectors ==="
download_if_missing \
  "https://huggingface.co/Bingsu/adetailer/resolve/main/face_yolov8n_v2.pt" \
  "$COMFY/models/ultralytics/bbox/face_yolov8n_v2.pt" || true
download_if_missing \
  "https://huggingface.co/Bingsu/adetailer/resolve/main/hand_yolov8s.pt" \
  "$COMFY/models/ultralytics/bbox/hand_yolov8s.pt" || true
download_if_missing \
  "https://huggingface.co/Anzhc/Anzhcs_YOLOs/resolve/main/Anzhc%20Face%20seg%201024%20v2%20y8n.pt" \
  "$COMFY/models/ultralytics/bbox/face_anzhc.pt" || true
download_if_missing \
  "https://huggingface.co/Tenofas/ComfyUI/resolve/main/ultralytics/bbox/Eyeful_v2-Paired.pt" \
  "$COMFY/models/ultralytics/bbox/eyes_detector.pt" || true
download_if_missing \
  "https://huggingface.co/Nudimmud/adetailers/resolve/main/cockAndBallDetection2D_v20.pt" \
  "$COMFY/models/ultralytics/segm/cockAndBallDetection2D_v20.pt" || true
download_if_missing \
  "https://huggingface.co/saliacoel/x/resolve/main/pussyPubesAnusDetector_v10.pt" \
  "$COMFY/models/ultralytics/segm/pussyPubesAnusDetector_v10.pt" || true
if [ ! -s "$COMFY/models/ultralytics/segm/pussyPubesAnusDetector_v10.pt" ] && [ -n "$CIVITAI_TOKEN" ]; then
  download_if_missing "$(civitai_url "https://civitai.red/api/download/models/1878801?fileId=1778432")" \
    "$COMFY/models/ultralytics/segm/pussyPubesAnusDetector_v10.pt" || true
fi

echo "=== [4/6] WAI-ANIMA checkpoint (HF mirror) ==="
download_if_missing \
  "https://huggingface.co/dilililidililidada/4/resolve/main/waiANIMA_v10Base10.safetensors" \
  "$COMFY/models/diffusion_models/Anima/waiANIMA_v10Base10.safetensors" || true

echo "=== [5/6] Civitai models ==="
if [ -n "$CIVITAI_TOKEN" ]; then
  if [ -z "$CHECKPOINT_URLS" ]; then
    CHECKPOINT_URLS="https://civitai.red/api/download/models/3004325?fileId=2883685,https://civitai.red/api/download/models/3043144?fileId=2921833,https://civitai.red/api/download/models/2993593?fileId=2873407"
    echo "[info] CHECKPOINT_URLS = default (3 checkpoints)"
  fi
  IFS=',' read -ra CKPT_URLS <<< "$CHECKPOINT_URLS"
  ckpt_names=(
    "Illustrious/waiIllustriousSDXL_v160.safetensors"
    "ckpt_3043144.safetensors"
    "ckpt_2993593.safetensors"
  )
  i=0
  for url in "${CKPT_URLS[@]}"; do
    url=$(echo "$url" | xargs)
    name="${ckpt_names[$i]:-ckpt_$((i+1)).safetensors}"
    download_if_missing "$(civitai_url "$url")" \
      "$COMFY/models/checkpoints/$name" || true
    i=$((i+1))
  done

  if [ -n "$ILLUSTRIOUS_URL" ]; then
    download_if_missing "$(civitai_url "$ILLUSTRIOUS_URL")" \
      "$COMFY/models/checkpoints/Illustrious/waiIllustriousSDXL_v160.safetensors" || true
  fi

  if [ -z "$STYLE_LORA_URLS" ]; then
    STYLE_LORA_URLS="https://civitai.red/api/download/models/3058455?fileId=2937147,https://civitai.red/api/download/models/3051855?fileId=2930627,https://civitai.red/api/download/models/2985705?fileId=2865253,https://civitai.red/api/download/models/2814440?fileId=2700355,https://civitai.red/api/download/models/2966300?fileId=2845728,https://civitai.red/api/download/models/3142637?fileId=3022930,https://civitai.red/api/download/models/3174127?fileId=3054626"
    echo "[info] STYLE_LORA_URLS = default (Arxio, Minovart + 5 styles)"
  fi
  IFS=',' read -ra STYLE_URLS <<< "$STYLE_LORA_URLS"
  style_names=(
    "Arxio.safetensors"
    "Minovart.safetensors"
    "style_2985705.safetensors"
    "style_2814440.safetensors"
    "style_2966300.safetensors"
    "style_3142637.safetensors"
    "style_3174127.safetensors"
  )
  i=0
  for url in "${STYLE_URLS[@]}"; do
    url=$(echo "$url" | xargs)
    name="${style_names[$i]:-style_$((i+1)).safetensors}"
    download_if_missing "$(civitai_url "$url")" \
      "$COMFY/models/loras/Anima/Style/$name" || true
    i=$((i+1))
  done

  if [ -n "$ANIMA_CHECKPOINT_URLS" ]; then
    IFS=',' read -ra ANIMA_URLS <<< "$ANIMA_CHECKPOINT_URLS"
    i=1
    for url in "${ANIMA_URLS[@]}"; do
      url=$(echo "$url" | xargs)
      if [ $i -eq 1 ]; then
        dest="$COMFY/models/diffusion_models/Anima/waiANIMA_v10Base10.safetensors"
      else
        dest="$COMFY/models/diffusion_models/anima_extra_${i}.safetensors"
      fi
      download_if_missing "$(civitai_url "$url")" "$dest" || true
      i=$((i+1))
    done
  fi

  if [ -z "$CHARACTER_LORA_URLS" ]; then
    CHARACTER_LORA_URLS="https://civitai.red/api/download/models/3106822?fileId=2986750,https://civitai.red/api/download/models/3017309?fileId=2896249"
    echo "[info] CHARACTER_LORA_URLS = default (2 characters)"
  fi
  IFS=',' read -ra CHAR_URLS <<< "$CHARACTER_LORA_URLS"
  char_names=("character_3106822.safetensors" "character_3017309.safetensors")
  i=0
  for url in "${CHAR_URLS[@]}"; do
    url=$(echo "$url" | xargs)
    name="${char_names[$i]:-character_$((i+1)).safetensors}"
    download_if_missing "$(civitai_url "$url")" \
      "$COMFY/models/loras/$name" || true
    i=$((i+1))
  done

  download_if_missing "$(civitai_url "https://civitai.red/api/download/models/2560840")" \
    "$COMFY/models/loras/anima_turbo_lora.safetensors" || true
  download_if_missing "$(civitai_url "https://civitai.red/api/download/models/2650553")" \
    "$COMFY/models/loras/anima_edit_lora.safetensors" || true
  download_if_missing "$(civitai_url "https://civitai.red/api/download/models/1313556")" \
    "$COMFY/models/ultralytics/bbox/nsfw_detailer.safetensors" || true

  if [ -n "$BODY_DETECTOR_URL" ]; then
    download_if_missing "$(civitai_url "$BODY_DETECTOR_URL")" \
      "$COMFY/models/ultralytics/bbox/body_detector.pt" || true
  fi
else
  echo "[!] CIVITAI_TOKEN not set — Civitai models skipped"
fi

echo "=== [6/6] EXTRA_DOWNLOADS ==="
if [ -n "$EXTRA_DOWNLOADS" ]; then
  IFS=';' read -ra ITEMS <<< "$EXTRA_DOWNLOADS"
  for item in "${ITEMS[@]}"; do
    item=$(echo "$item" | xargs)
    [ -z "$item" ] && continue
    url="${item%%|*}"
    dest="${item#*|}"
    if [ -n "$url" ] && [ -n "$dest" ] && [ "$url" != "$dest" ]; then
      if [[ "$url" == *"civitai."* ]] && [ -n "$CIVITAI_TOKEN" ]; then
        url=$(civitai_url "$url")
      fi
      download_if_missing "$url" "$dest" || true
    fi
  done
else
  echo "[skip] EXTRA_DOWNLOADS empty"
fi

echo "=============================================="
echo " Bootstrap done. Starting ComfyUI on :8188"
echo "=============================================="
cd "$COMFY"
exec python main.py --listen 0.0.0.0 --port 8188
