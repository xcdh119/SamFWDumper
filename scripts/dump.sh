#!/bin/bash
# =============================================================================
# SamFWDumper - Automated Samsung Firmware Extraction
# Copyright (C) 2026 Xiatsuma
# Licensed under PolyForm Noncommercial License 1.0.0
# https://polyformproject.org/licenses/noncommercial/1.0.0
#
# You may NOT use this file except in compliance with the License.
# Commercial use, removal of this header, or distribution without attribution
# is strictly prohibited. For permissions: https://github.com/Xiatsuma
# =============================================================================
set -e

echo "═══════════════════════════════════════"
echo "   Universal Samsung Firmware Extractor"
echo "═══════════════════════════════════════"

URL="$1"
COMPRESSION_LEVEL="${2:-6}"
SELECTED_PARTITIONS="$3"

[ -z "$URL" ] && { echo "❌ No URL"; exit 1; }
[ -z "$SELECTED_PARTITIONS" ] && { echo "❌ No partitions selected"; exit 1; }

case "$COMPRESSION_LEVEL" in
  0) XZ_FLAGS="-0" ;;
  3) XZ_FLAGS="-3" ;;
  6) XZ_FLAGS="-6" ;;
  9) XZ_FLAGS="-9" ;;
  *) XZ_FLAGS="-6" ;;
esac

echo "Compression level: $COMPRESSION_LEVEL"
echo "Partitions to extract: $SELECTED_PARTITIONS"

chmod +x tools/android-tools/* tools/erofs-utils/* 2>/dev/null || true

SUPER_PARTS="system system_ext product vendor vendor_dlkm system_dlkm odm odm_dlkm"
NEED_SUPER=false
for PART in $SELECTED_PARTITIONS; do
  for SP in $SUPER_PARTS; do
    if [ "$PART" = "$SP" ]; then
      NEED_SUPER=true
      break 2
    fi
  done
done

echo ""; echo "[1/5] Downloading..."
DOWNLOAD_DIR=$(mktemp -d "$PWD/.firmware.XXXXXXXX")
trap 'rm -rf -- "$DOWNLOAD_DIR"' EXIT
mkdir "$DOWNLOAD_DIR/files"
DRIVE_ID=$(python3 - "$URL" <<'PYTHON'
import re, sys
from urllib.parse import urlsplit, parse_qs
url = urlsplit(sys.argv[1])
if url.scheme not in ('https', 'http') or not url.hostname:
    sys.exit('Expected an HTTP(S) firmware link')
if url.hostname in ('drive.google.com', 'drive.usercontent.google.com', 'docs.google.com'):
    match = re.search(r'/file/d/([\w-]+)', url.path)
    ident = match[1] if match else parse_qs(url.query).get('id', [''])[0]
    if not re.fullmatch(r'[a-zA-Z0-9_-]+', ident):
        sys.exit('Expected a Google Drive file link, not a folder')
    print(ident)
PYTHON
)
if [[ -z "$DRIVE_ID" ]]; then
  unset GDRIVE_CLIENT_ID GDRIVE_CLIENT_SECRET GDRIVE_REFRESH_TOKEN
fi
FIRMWARE_URL="$URL" python3 - "$DRIVE_ID" "$DOWNLOAD_DIR/files" <<'PYTHON'
import json, os, pathlib, re, sys, time
from urllib.parse import unquote
from http.client import IncompleteRead
from urllib.error import HTTPError, URLError
from urllib.parse import urlencode, urlsplit, parse_qs
from urllib.request import Request, urlopen

file_id, directory = sys.argv[1:]


def readable(n):
    for unit in ('B', 'KiB', 'MiB', 'GiB', 'TiB'):
        if n < 1024 or unit == 'TiB':
            return f'{n:.2f} {unit}'
        n /= 1024


def transfer(response, dest, expected):
    length = int(response.headers.get('Content-Length') or 0)
    total = expected or length
    label = readable(total) if total else '未知'
    print(f'开始下载 | 文件大小：{label}', flush=True)
    started = last = time.monotonic()
    done = previous = 0
    with dest.open('wb') as out:
        while chunk := response.read(1024 * 1024):
            done += out.write(chunk)
            now = time.monotonic()
            if now - last < 10 or (total and done >= total):
                continue
            speed = (done - previous) / (now - last)
            line = f'已下载 {readable(done)} | {readable(speed)}/s'
            if total:
                seconds = max(1, round((total - done) / speed))
                eta = f'{seconds // 3600:02}:{seconds // 60 % 60:02}:{seconds % 60:02}'
                percent = min(99.9, 100 * done / total)
                line = f'已下载 {readable(done)} / {label} | {percent:.1f}% | {readable(speed)}/s | 预计剩余 {eta}'
            print(line, flush=True)
            last, previous = now, done
    if not done or (total and done != total) or (length and done != length):
        raise ConnectionError('Incomplete download')
    elapsed = max(time.monotonic() - started, 0.001)
    print(f'传输结束 | {readable(done)} | 100% | 平均 {readable(done / elapsed)}/s | 正在校验 ZIP', flush=True)


def fetch(req, dest=None, expected=0):
    for attempt in range(3):
        try:
            with urlopen(req, timeout=120) as response:
                if dest is None:
                    return json.load(response)
                if not file_id:
                    fallback = unquote(urlsplit(response.geturl()).path.split('/')[-1])
                    name = response.headers.get_filename() or fallback
                    name = re.sub(r'[^A-Za-z0-9_.-]', '_', name).strip('.')[:220]
                    dest = pathlib.Path(directory) / (name or 'firmware.zip')
                transfer(response, dest, expected)
                return
        except HTTPError as exc:
            if not file_id and (exc.code not in (429, 500, 502, 503, 504) or attempt == 2):
                sys.exit(f'Direct download HTTP {exc.code}. Check link and access.')
            try:
                error = json.loads(exc.read(65536)).get('error')
                reason = error if isinstance(error, str) else error['errors'][0]['reason']
            except (ValueError, AttributeError, TypeError, KeyError, IndexError):
                reason = 'unknown'
            if not isinstance(reason, str) or not re.fullmatch('[A-Za-z0-9_]{1,80}', reason):
                reason = 'unknown'
            if reason == 'downloadQuotaExceeded':
                sys.exit('Drive download quota exceeded. Try later.')
            if exc.code not in (429, 500, 502, 503, 504) or attempt == 2:
                hint = {400: 'Check OAuth client and refresh token.',
                        401: 'Renew OAuth authorization.',
                        403: 'Check Drive API, scope, download permissions and quota.',
                        404: 'Check file ID and account access.'}.get(exc.code, '')
                sys.exit(f'Google API HTTP {exc.code}: {reason}. {hint}')
        except (URLError, TimeoutError, ConnectionError, IncompleteRead):
            if attempt == 2:
                sys.exit('Network failure or incomplete response after three attempts')
        print(f'传输中断或服务暂不可用，准备重新请求（第 {attempt + 2}/3 次）', flush=True)
        time.sleep(2 ** attempt)


if not file_id:
    print('Downloading via direct link...', flush=True)
    fetch(Request(os.environ['FIRMWARE_URL']), pathlib.Path(directory) / 'firmware.zip')
    sys.exit(0)

print('Downloading via Google Drive API v3 (OAuth)...', flush=True)
keys = ('GDRIVE_CLIENT_ID', 'GDRIVE_CLIENT_SECRET', 'GDRIVE_REFRESH_TOKEN')
missing = [k for k in keys if not os.getenv(k)]
if missing:
    sys.exit('Configure GitHub Actions repository secrets: ' + ', '.join(missing))


form = dict(zip(('client_id', 'client_secret', 'refresh_token'), (os.environ[k] for k in keys)))
form['grant_type'] = 'refresh_token'
token = fetch(Request('https://oauth2.googleapis.com/token', data=urlencode(form).encode())).get('access_token')
if not token:
    sys.exit('OAuth did not return an access token')
base = 'https://www.googleapis.com/drive/v3/files/' + file_id + '?supportsAllDrives=true&'
resource = parse_qs(urlsplit(os.getenv('FIRMWARE_URL', '')).query).get('resourcekey', [''])[0]


def drive_request(params):
    req = Request(base + params)
    # Never forward credentials to a redirect destination.
    req.add_unredirected_header('Authorization', 'Bearer ' + token)
    if re.fullmatch('[A-Za-z0-9_-]+', resource):
        req.add_unredirected_header('X-Goog-Drive-Resource-Keys', file_id + '/' + resource)
    return req


meta = fetch(drive_request('fields=name,size,capabilities(canDownload)'))
if not meta.get('capabilities', {}).get('canDownload', True):
    sys.exit('Drive account does not have download permission')
name = re.sub(r'[^A-Za-z0-9_.-]', '_', meta['name']).strip('.')[:220] or 'firmware.zip'
dest = pathlib.Path(directory) / name
fetch(drive_request('alt=media'), dest, int(meta.get('size') or 0))
PYTHON
unset GDRIVE_CLIENT_ID GDRIVE_CLIENT_SECRET GDRIVE_REFRESH_TOKEN
ZIP_PATH=$(python3 - "$DOWNLOAD_DIR/files" <<'PYTHON'
import pathlib, sys, zipfile
files = [p for p in pathlib.Path(sys.argv[1]).iterdir() if p.is_file()]
for p in files:
    if zipfile.is_zipfile(p):
        print(p)
        break
else:
    for p in files:
        with p.open('rb') as f:
            kind = 'HTML page' if b'<html' in f.read(1024).lower() else 'non-ZIP response'
        print(f'{kind} ({p.stat().st_size} bytes)', file=sys.stderr)
    sys.exit('No valid ZIP. Check link expiry, sharing permissions and quota.')
PYTHON
)
ZIP_FILE=${ZIP_PATH##*/}
echo "Downloaded ZIP: $(du -h "$ZIP_PATH" | cut -f1)"

CSC_CODE=$(echo "$ZIP_FILE" | sed 's/\.zip$//' | tr '_' '\n' | grep -E '^[A-Z]{3}$' | grep -v -E '^(COM|SAM|FAC)$' | head -1)
AP_CODE=$(echo "$ZIP_FILE" | sed 's/\.zip$//' | tr '_' '\n' | grep -E '^[A-Z][A-Z0-9]{11,}$' | head -1)
CSC_CODE=${CSC_CODE:-Unknown}
AP_CODE=${AP_CODE:-Unknown}
echo "$CSC_CODE" > csc_code.txt
echo "$AP_CODE" > ap_code.txt
echo "Firmware: $AP_CODE | CSC: $CSC_CODE"

mv -- "$ZIP_PATH" firmware.zip

echo ""; echo "[2/5] Extracting ZIP..."
unzip -o "firmware.zip" >/dev/null 2>&1
rm -f "firmware.zip"
echo "✅ Done"

echo ""; echo "[3/5] Extracting AP..."
AP_FILE=$(find . -name "AP_*.tar.md5" -o -name "AP_*.tar" | head -n 1)
[ -z "$AP_FILE" ] && { echo "❌ AP file not found"; exit 1; }
echo "  Extracting: $(basename "$AP_FILE")"

EXTRACT_ARGS=()
for PART in $SELECTED_PARTITIONS; do
  EXTRACT_ARGS+=("*${PART}.img*" "*${PART}_a.img*" "*${PART}_b.img*")
done
$NEED_SUPER && EXTRACT_ARGS+=("*super.img*")

tar --no-anchored --wildcards -xf "$AP_FILE" "${EXTRACT_ARGS[@]}" 2>/dev/null || tar -xf "$AP_FILE" >/dev/null 2>&1
rm -f "$AP_FILE"
echo "✅ Done"

echo ""; echo "[4/5] Extracting partitions..."
mkdir -p processed

echo "  Processing individual partitions..."
for PART in $SELECTED_PARTITIONS; do
  [ -f "processed/${PART}.img.xz" ] && continue
  [ -f "processed/${PART}_a.img.xz" ] && continue
  [ -f "processed/${PART}_b.img.xz" ] && continue

  FILE=$(find . -maxdepth 1 \( -name "${PART}.img.lz4" -o -name "${PART}.img" -o -name "${PART}_a.img.lz4" -o -name "${PART}_a.img" -o -name "${PART}_b.img.lz4" -o -name "${PART}_b.img" \) | head -n 1)
  if [ -n "$FILE" ] && [ -f "$FILE" ]; then
    echo "    ✓ Found: $(basename "$FILE")"

    if [[ "$FILE" == *.lz4 ]]; then
      lz4 -d "$FILE" "${FILE%.lz4}" 2>/dev/null || true
      FILE="${FILE%.lz4}"
    fi

    BASENAME=$(basename "$FILE")
    if xz $XZ_FLAGS -T0 "$FILE" 2>/dev/null; then
      mv "${FILE}.xz" "processed/${BASENAME}.xz"
    else
      cp "$FILE" "processed/${BASENAME}"
    fi
  fi
done

SUPER_FILE=$(find . -maxdepth 1 -name "super.img*" | head -n 1)
if $NEED_SUPER && [ -n "$SUPER_FILE" ] && [ -f "$SUPER_FILE" ]; then
  echo ""; echo "  Extracting super.img..."

  if [[ "$SUPER_FILE" == *.lz4 ]]; then
    echo "    Decompressing LZ4..."
    lz4 -d "$SUPER_FILE" "super.img" 2>/dev/null || { echo "    ❌ LZ4 failed"; exit 1; }
    SUPER_FILE="super.img"
  fi

  if file "$SUPER_FILE" 2>/dev/null | grep -q "sparse"; then
    echo "    Converting sparse image..."
    if command -v simg2img &>/dev/null; then
      simg2img "$SUPER_FILE" "super.raw.img" 2>/dev/null
    elif [ -f "tools/android-tools/simg2img" ]; then
      tools/android-tools/simg2img "$SUPER_FILE" "super.raw.img" 2>/dev/null
    else
      echo "    ⚠️ simg2img not found"
      exit 1
    fi
    [ -f "super.raw.img" ] && SUPER_FILE="super.raw.img"
  fi

  echo "    Extracting dynamic partitions..."
  mkdir -p super_dump

  if [ -f "tools/android-tools/lpunpack" ]; then
    tools/android-tools/lpunpack "$SUPER_FILE" super_dump 2>/dev/null || { echo "      ❌ lpunpack failed"; exit 1; }
  else
    echo "      ❌ lpunpack not found"
    exit 1
  fi

  echo "    Compressing ONLY selected partitions..."
  for PART in $SELECTED_PARTITIONS; do
    for SUFFIX in "_a" "" "_b"; do
      IMG_FILE="super_dump/${PART}${SUFFIX}.img"
      if [ -f "$IMG_FILE" ]; then
        BASENAME="${PART}${SUFFIX}.img"
        echo "      ✓ $BASENAME"
        if xz $XZ_FLAGS -T0 "$IMG_FILE" 2>/dev/null; then
          mv "${IMG_FILE}.xz" "processed/${BASENAME}.xz"
        else
          cp "$IMG_FILE" "processed/${BASENAME}"
        fi
        break
      fi
    done
  done

  rm -rf super_dump super.img super.raw.img
elif $NEED_SUPER; then
  echo "  ⚠️ super.img not found"
fi

echo ""; echo "[5/5] Results:"; cd processed
FILE_COUNT=$(ls -1 | wc -l)
[ "$FILE_COUNT" -eq 0 ] && { echo "❌ Nothing extracted!"; exit 1; }

TOTAL_SIZE=$(du -sh . | cut -f1)
echo "═══════════════════════════════════════"
echo "✅ Extracted $FILE_COUNT partitions"
echo "Total size: $TOTAL_SIZE"
echo "Compression: Level $COMPRESSION_LEVEL"
echo ""; echo "Files:"
ls -lh
echo "═══════════════════════════════════════"
echo "✅ Done!"