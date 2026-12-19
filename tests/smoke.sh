#!/usr/bin/env bash
# Tests fetch.sh on the current system, starting from a clean install.
fetch="$(cd "$(dirname "$0")/.." && pwd)/skills/BrowserFetch/scripts/fetch.sh"
BROWSER_FETCH_HOME=$(mktemp -d)/"cache with spaces"
export BROWSER_FETCH_HOME
failed=0

fail() { # message, optional output; on GitHub it also becomes an annotation
  echo "FAIL $1"; [ -z "$2" ] || echo "$2"
  [ -z "$GITHUB_ACTIONS" ] || { printf "::error::%s" "$1 | $2" | head -c 3000 | awk "{ printf \"%s%s\", (NR > 1 ? \"%0A\" : \"\"), \$0 } END { print \"\" }"; }
  failed=1
}

get() { # runs fetch.sh, repeating it once only if the network failed
  local out rc err="$BROWSER_FETCH_HOME.err"
  out=$(bash "$fetch" "$@" 2>"$err"); rc=$?
  if grep -qE 'request failed|download failed' "$err"; then
    echo "network error, trying again: $(cat "$err")" >&2
    out=$(bash "$fetch" "$@" 2>"$err"); rc=$?
  fi
  cat "$err" >&2
  printf '%s\n' "$out"
  return $rc
}

check() { # name, expected text, output
  case "$3" in
    *"$2"*) echo "ok   $1" ;;
    *) fail "$1: expected '$2'" "$3" ;;
  esac
}

echo "System: $(uname -s) $(uname -m), bash $BASH_VERSION"

out=$(get https://example.com 2>&1)
check "install and download" "[HTTP 200]" "$out"
check "extracted text" "documentation examples" "$out"
case "$out" in *"<html"*) fail "HTML not converted" ;; esac

profile() { # browser, user agent, ja4
  local out
  out=$(get -b "$1" https://tls.browserleaks.com/json 2>&1)
  check "$1: user agent" "$2" "$out"
  check "$1: JA4" "$3" "$out"
}
profile chrome  "Chrome/152."  t13d1517h2_8daaf6152771_cb7bf5808d99
profile firefox "Firefox/160." t13d1517h2_8daaf6152771_3cbfd9057e0d
profile safari  "Version/27."  t13d2013h2_a09f3c656075_7f0f34a4126d

# A long page, pinned to a release so its content never changes
long=https://raw.githubusercontent.com/lexiforest/curl-impersonate/v2.4.2/README.md
out=$(get "$long" 2>&1)
check "long page: outline" ": ## Basic usage" "$out"
check "long page: preview only" "only the outline and the beginning" "$out"
[ ${#out} -lt 12000 ] || { fail "long page: ${#out} characters printed"; }

out=$(get -g 'http3-ONLY' "$long" 2>&1)
check "-g: matching line" 'requires HTTP/3' "$out"
case "$out" in *"## Sponsors"*) fail "-g: unrelated lines printed" ;; esac
check "-g: no match" "[0 of " "$(get -g 'zzz-not-there' https://example.com 2>&1)"
check "-g: invalid regex" "invalid regex" "$(get -g '(' https://example.com 2>&1)"

file=$(get -q "$long" 2>/dev/null)
if [ -f "$file" ] && grep -q '^## Basic usage' "$file"; then echo "ok   -q: path only"
else fail "-q: got '$file'"; fi

pdf=https://raw.githubusercontent.com/mozilla/pdf.js/v4.0.379/web/compressed.tracemonkey-pldi-09.pdf
if command -v pdftotext >/dev/null; then
  out=$(get "$pdf" 2>&1)
  check "PDF: pages in the outline" ": ## Page 14" "$out"
  check "PDF: text" "Just-in-Time" "$out"
else
  echo "     (pdftotext not installed)"
fi
check "PDF: fallback to the Read tool" "open the full body with the Read tool" "$(get -r "$pdf" 2>&1)"

if get file:///etc/passwd >/dev/null 2>&1; then
  fail "file:// URL accepted"
else
  echo "ok   file:// URL rejected"
fi

exit $failed
