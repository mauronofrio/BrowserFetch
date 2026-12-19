#!/usr/bin/env bash
# Usage: fetch.sh [-b chrome|firefox|safari] [-r] [-g REGEX | -q] URL [curl options...]
#   -b  browser to impersonate (default: chrome)
#   -r  keep the original body, without converting HTML to text
#   -g  print only the lines that match REGEX (extended, case-insensitive), with context
#   -q  print only the path of the file with the content; status goes to stderr
# Long pages are shown as an outline plus their beginning; the full text stays in the file.
set -o pipefail
umask 077

VERSION=2.4.2
FULL_CHARS=8000      # up to this size, the whole page is printed
PREVIEW_CHARS=1500
MAX_CHARS=25000     # cap on -g output
MAX_HEADINGS=80
ROOT="${BROWSER_FETCH_HOME:-$HOME/.cache/browser-fetch}"
# On Windows use C:/... paths, which tools outside Git Bash can open too
command -v cygpath >/dev/null && ROOT=$(cygpath -m "$ROOT")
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
    *) die "unsupported platform: $(uname -s) $(uname -m)" ;;
  esac
  file="curl-impersonate-v$VERSION.$target.tar.gz"
  tmp=$(mktemp -d "$ROOT/install.XXXXXX") || die "could not create a temporary folder"
  curl -fsSL --connect-timeout 10 --retry 2 --max-time 120 -o "$tmp/a.tgz" \
    "https://github.com/lexiforest/curl-impersonate/releases/download/v$VERSION/$file" \
    || { rm -rf "$tmp"; die "download failed: $file"; }
  if command -v sha256sum >/dev/null; then actual=$(sha256sum < "$tmp/a.tgz")
  else actual=$(shasum -a 256 < "$tmp/a.tgz"); fi
  [ "${actual%% *}" = "$sum" ] || { rm -rf "$tmp"; die "SHA-256 mismatch, installation aborted"; }
  mkdir "$tmp/x" && (cd "$tmp/x" && tar -xzf ../a.tgz) || { rm -rf "$tmp"; die "extraction failed"; }
  mv "$tmp/x" "$BIN_DIR" 2>/dev/null   # if another instance finished first, its copy is fine
  rm -rf "$tmp"
}

to_text() {
  perl -0777 -pe '
    s/<!--.*?-->//gs; s/<(script|style|noscript|svg|head)\b.*?<\/\1>//gis;
    s{<h([1-6])\b[^>]*>(.*?)</h\1>}{
      my ($n, $t) = ($1, $2); $t =~ s/<[^>]+>/ /g; $t =~ s/\s+/ /g; $t =~ s/^ | $//g;
      $t eq "" ? "\n" : "\n" . ("#" x $n) . " $t\n"
    }gise;
    s/<a\b[^>]*?\bhref="(https?:[^"]+)"[^>]*>(.*?)<\/a>/$2 ($1)/gis;
    s/<(br|\/p|\/div|\/li|\/h\d|\/tr)\b[^>]*>/\n/gi; s/<[^>]+>//g;
    s/&nbsp;|&#160;/ /g; s/&lt;/</g; s/&gt;/>/g; s/&quot;/"/g; s/&#0?39;|&#x27;/\x27/gi; s/&amp;/&/g;
    s/[ \t]+/ /g; s/\s*\n\s*/\n/g' "$1"
}

pdf_to_text() { # fails if pdftotext is missing or the PDF has no text, e.g. a scan
  command -v pdftotext >/dev/null || return 1
  pdftotext -layout -enc UTF-8 "$1" "$2.raw" 2>/dev/null && grep -q '[[:alnum:]]' "$2.raw" || { rm -f "$2.raw"; return 1; }
  LC_ALL=C awk 'BEGIN { RS = "\f" } /[^ \t\r\n]/ { printf "## Page %d\n%s\n", NR, $0 }' "$2.raw" > "$2"
  rm -f "$2.raw"
}

outline() { # headings with line numbers, ignoring fenced code blocks
  LC_ALL=C awk -v max="$MAX_HEADINGS" '
    /^ *```/ { code = !code; next }
    !code && /^#+ / { n++; if (n <= max) print NR ": " substr($0, 1, 200) }
    END { if (n > max) print "[" n - max " more headings]" }' "$1"
}

show_matches() {
  local count
  count=$(grep -ciE -e "$regex" "$1")
  echo "[$count of $lines lines match; the rest is in the file above]"
  [ "$count" -gt 0 ] || return 0
  echo "---"
  grep -niE -C 2 -e "$regex" "$1" |
    LC_ALL=C awk 'length > 1000 { $0 = substr($0, 1, 1000) " [line cut]" } 1' > "$1.match"
  head -c "$MAX_CHARS" "$1.match"
  [ "$(wc -c < "$1.match")" -le "$MAX_CHARS" ] || { echo; echo "[matches cut at $MAX_CHARS bytes: use a narrower regex]"; }
  rm -f "$1.match"
}

show_page() {
  local headings start
  if [ "$size" -le "$FULL_CHARS" ]; then echo "---"; cat "$1"; echo; return; fi
  echo "[long page: $size bytes, $lines lines; only the outline and the beginning are shown]"
  headings=$(outline "$1")
  [ -z "$headings" ] || { echo "--- outline (line: heading)"; echo "$headings"; }
  echo "--- beginning"
  start=$(LC_ALL=C grep -n -m1 "^# " "$1" | cut -d: -f1)   # skip menus above the main title
  tail -n +"${start:-1}" "$1" | head -c "$PREVIEW_CHARS"; echo
  echo "[filter the file above with grep or awk, or read it from the line you need]"
}

browser=chrome raw=0 quiet=0 regex=
while getopts "b:rg:q" o; do
  case $o in b) browser=$OPTARG ;; r) raw=1 ;; g) regex=$OPTARG ;; q) quiet=1 ;; *) die "invalid option" ;; esac
done
shift $((OPTIND - 1))
url=$1; [ -n "$url" ] || die "usage: fetch.sh [-b chrome|firefox|safari] [-r] [-g REGEX | -q] URL [curl options...]"
shift
case "$url" in http://*|https://*) ;; *) die "invalid URL: $url" ;; esac
if [ -n "$regex" ]; then
  [ $quiet = 0 ] || die "-g and -q cannot be combined"
  echo | grep -E -e "$regex" >/dev/null 2>&1; [ $? -le 1 ] || die "invalid regex: $regex"
fi
case "$browser" in
  chrome) profile=chrome152 ;;
  firefox) profile=firefox160 ;;
  safari) profile=safari270 ;;
  *) die "unknown browser: $browser" ;;
esac

mkdir -p "$ROOT/out" || die "could not create $ROOT"
[ -d "$BIN_DIR" ] || install_bin
exe="$BIN_DIR/curl-impersonate"; [ -f "$exe.exe" ] && exe="$exe.exe"
[ -f "$exe" ] || die "executable missing from $BIN_DIR"
find "$ROOT/out" -type f -mtime +1 -delete 2>/dev/null

out=$(mktemp "$ROOT/out/$browser.XXXXXX") || die "could not create the output file"
jar="$ROOT/$browser.cookies"; [ -f "$jar" ] || : > "$jar"
meta=$("$exe" --impersonate "$profile" --compressed -sS -L --max-redirs 10 \
  --proto '=http,https' --connect-timeout 10 --max-time 60 --retry 2 --retry-max-time 60 \
  -b "$jar" -c "$jar" -o "$out" \
  -w '%{http_code}|%{content_type}|%{url_effective}' "$@" "$url") || die "request failed (curl $?)"

code=${meta%%|*}; rest=${meta#*|}; type=${rest%%|*}; final=${rest#*|}
ok() { [ "$code" -lt 400 ] 2>/dev/null; }

text=1 ext=
if [ "$(LC_ALL=C head -c 5 "$out" | tr -d "\0")" = "%PDF-" ]; then ext=pdf; else
  case "$type" in image/png*) ext=png ;; image/jpeg*) ext=jpg ;; image/gif*) ext=gif ;; image/webp*) ext=webp ;; esac
fi
[ -z "$ext" ] || { mv "$out" "$out.$ext" && out="$out.$ext"; }
body=$out
if [ "$ext" = pdf ]; then
  if [ $raw = 0 ] && pdf_to_text "$out" "$out.txt"; then body="$out.txt"; else text=0; fi
elif [ -n "$ext" ]; then text=0
else case "$type" in
  *html*) if [ $raw = 0 ] && command -v perl >/dev/null; then to_text "$out" > "$out.txt"; body="$out.txt"; fi ;;
  text/*|*json*|*xml*|*javascript*|"") ;;
  *) text=0 ;;
esac; fi

status="[HTTP $code] [$type] [$browser] $final"
if [ $quiet = 1 ]; then echo "$status" >&2; echo "$body"; ok; exit; fi
echo "$status"
echo "[full body: $out]"
[ "$body" = "$out" ] || echo "[extracted text: $body]"
if [ $text = 0 ]; then
  if [ -n "$ext" ]; then echo "[$ext file: open the full body with the Read tool]"; else echo "[binary content not shown]"; fi
  ok; exit
fi
size=$(($(wc -c < "$body"))) lines=$(($(wc -l < "$body")))
if [ -n "$regex" ]; then show_matches "$body"; else show_page "$body"; fi
ok
