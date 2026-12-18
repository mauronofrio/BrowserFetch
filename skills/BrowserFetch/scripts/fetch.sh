#!/usr/bin/env bash
# Uso: fetch.sh [-b chrome|firefox|safari] [-r] URL [opzioni curl...]
#   -b  browser da impersonare (default: chrome)
#   -r  mostra il corpo originale, senza convertire l'HTML in testo
set -o pipefail
umask 077

VERSION=2.4.2
MAX_CHARS=25000
ROOT="${BROWSER_FETCH_HOME:-$HOME/.cache/browser-fetch}"
BIN_DIR="$ROOT/bin-$VERSION"

die() { echo "browser-fetch: $*" >&2; exit 1; }

install_bin() {
  local os arch target sum file tmp actual
  arch=$(uname -m)
  case "$arch" in arm64|aarch64) arch=arm64 ;; x86_64|amd64) arch=x64 ;; esac
  case "$(uname -s)" in
    Darwin) os=macos ;;
    Linux) os=linux; case "$(ldd --version 2>&1)" in *musl*) os=musl ;; esac ;;
    MINGW*|MSYS*|CYGWIN*) os=windows ;;
    *) os=unknown ;;
  esac
  case "$os-$arch" in
    windows-x64)   target=x86_64-win32;       sum=298626c1a8658012e3c33941dca5602a2ea544677f505e349c5777693ea8425c ;;
    windows-arm64) target=arm64-win32;        sum=4eb0af3ae2dcfe3cc524f10f9534355a6990e3c9208078cebdcaa8cb10ab7374 ;;
    macos-x64)     target=x86_64-macos;       sum=02d96d9a5ffd6f0a62431a9a69add5183a640eb90405064f8eb85f9f534cb5c0 ;;
    macos-arm64)   target=arm64-macos;        sum=9ee558d645486781105c97195bb261540339f40b2275fdb416b29718f537f6ee ;;
    linux-x64)     target=x86_64-linux-gnu;   sum=e188d0f777afe0f084371d51363fc5afa75d4131855b4cd465ff2ac5712829c3 ;;
    linux-arm64)   target=aarch64-linux-gnu;  sum=edcb1cb8d218a7ed64bd23d6b769e6a1102d4bc8c15d6afac5b946261e0a339c ;;
    musl-x64)      target=x86_64-linux-musl;  sum=aee33c289653a64201fe053545ad52cd3bbd94c7a93424fc08c6db569eb79f4f ;;
    musl-arm64)    target=aarch64-linux-musl; sum=34e49caa81d0c52d2460c30436d54b3030664fa197e53daf5b16e12701e12a7a ;;
    *) die "piattaforma non supportata: $(uname -s) $(uname -m)" ;;
  esac
  file="curl-impersonate-v$VERSION.$target.tar.gz"
  tmp=$(mktemp -d "$ROOT/install.XXXXXX") || die "cartella temporanea non creata"
  curl -fsSL --max-time 120 -o "$tmp/a.tgz" \
    "https://github.com/lexiforest/curl-impersonate/releases/download/v$VERSION/$file" \
    || { rm -rf "$tmp"; die "download fallito: $file"; }
  if command -v sha256sum >/dev/null; then actual=$(sha256sum < "$tmp/a.tgz")
  else actual=$(shasum -a 256 < "$tmp/a.tgz"); fi
  [ "${actual%% *}" = "$sum" ] || { rm -rf "$tmp"; die "SHA-256 non corrispondente, installazione annullata"; }
  mkdir "$tmp/x" && (cd "$tmp/x" && tar -xzf ../a.tgz) || { rm -rf "$tmp"; die "estrazione fallita"; }
  mv "$tmp/x" "$BIN_DIR" 2>/dev/null   # se un'altra istanza ha gia' finito, va bene la sua
  rm -rf "$tmp"
}

to_text() {
  perl -0777 -pe '
    s/<!--.*?-->//gs; s/<(script|style|noscript|svg|head)\b.*?<\/\1>//gis;
    s/<a\b[^>]*?\bhref="(https?:[^"]+)"[^>]*>(.*?)<\/a>/$2 ($1)/gis;
    s/<(br|\/p|\/div|\/li|\/h\d|\/tr)\b[^>]*>/\n/gi; s/<[^>]+>//g;
    s/&nbsp;|&#160;/ /g; s/&lt;/</g; s/&gt;/>/g; s/&quot;/"/g; s/&#0?39;/\x27/g; s/&amp;/&/g;
    s/[ \t]+/ /g; s/\s*\n\s*/\n/g' "$1"
}

browser=chrome raw=0
while getopts "b:r" o; do
  case $o in b) browser=$OPTARG ;; r) raw=1 ;; *) die "opzione non valida" ;; esac
done
shift $((OPTIND - 1))
url=$1; [ -n "$url" ] || die "uso: fetch.sh [-b chrome|firefox|safari] [-r] URL [opzioni curl...]"
shift
case "$url" in http://*|https://*) ;; *) die "URL non valido: $url" ;; esac
case "$browser" in
  chrome) profile=chrome152 ;;
  firefox) profile=firefox160 ;;
  safari) profile=safari270 ;;
  *) die "browser sconosciuto: $browser" ;;
esac

mkdir -p "$ROOT/out" || die "impossibile creare $ROOT"
[ -d "$BIN_DIR" ] || install_bin
exe="$BIN_DIR/curl-impersonate"; [ -f "$exe.exe" ] && exe="$exe.exe"
[ -f "$exe" ] || die "eseguibile assente in $BIN_DIR"
find "$ROOT/out" -type f -mtime +1 -delete 2>/dev/null

out=$(mktemp "$ROOT/out/$browser.XXXXXX") || die "file di output non creato"
jar="$ROOT/$browser.cookies"; [ -f "$jar" ] || : > "$jar"
meta=$("$exe" --impersonate "$profile" --compressed -sS -L --max-redirs 10 \
  --proto '=http,https' --connect-timeout 10 --max-time 60 --retry 2 --retry-max-time 60 \
  -b "$jar" -c "$jar" -o "$out" \
  -w '%{http_code}|%{content_type}|%{url_effective}' "$@" "$url") || die "richiesta fallita (curl $?)"

code=${meta%%|*}; rest=${meta#*|}; type=${rest%%|*}; final=${rest#*|}
echo "[HTTP $code] [$type] [$browser] $final"
echo "[corpo completo: $out]"
case "$type" in
  *html*) if [ $raw = 0 ] && command -v perl >/dev/null; then to_text "$out" > "$out.txt"; out="$out.txt"; echo "[testo estratto: $out]"; fi ;;
  text/*|*json*|*xml*|*javascript*|"") ;;
  *) echo "[contenuto binario non mostrato]"; exit 0 ;;
esac
size=$(($(wc -c < "$out")))
echo "---"
head -c "$MAX_CHARS" "$out"; echo
[ "$size" -le "$MAX_CHARS" ] || echo "[troncato a $MAX_CHARS di $size byte: il resto e' nel file indicato sopra]"
[ "$code" -lt 400 ] 2>/dev/null
