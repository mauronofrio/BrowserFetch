#!/usr/bin/env bash
# Tests fetch.sh on the current system, starting from a clean install.
fetch="$(cd "$(dirname "$0")/.." && pwd)/skills/BrowserFetch/scripts/fetch.sh"
BROWSER_FETCH_HOME=$(mktemp -d)/"cache with spaces"
export BROWSER_FETCH_HOME
failed=0

check() { # name, expected text, output
  case "$3" in
    *"$2"*) echo "ok   $1" ;;
    *) echo "FAIL $1: expected '$2'"; echo "$3"; failed=1 ;;
  esac
}

echo "System: $(uname -s) $(uname -m), bash $BASH_VERSION"

out=$(bash "$fetch" https://example.com 2>&1)
check "install and download" "[HTTP 200]" "$out"
check "extracted text" "documentation examples" "$out"
case "$out" in *"<html"*) echo "FAIL HTML not converted"; failed=1 ;; esac

profile() { # browser, user agent, ja4
  local out
  out=$(bash "$fetch" -b "$1" https://tls.browserleaks.com/json 2>&1)
  check "$1: user agent" "$2" "$out"
  check "$1: JA4" "$3" "$out"
}
profile chrome  "Chrome/152."  t13d1517h2_8daaf6152771_cb7bf5808d99
profile firefox "Firefox/160." t13d1517h2_8daaf6152771_3cbfd9057e0d
profile safari  "Version/27."  t13d2013h2_a09f3c656075_7f0f34a4126d

if bash "$fetch" file:///etc/passwd >/dev/null 2>&1; then
  echo "FAIL file:// URL accepted"; failed=1
else
  echo "ok   file:// URL rejected"
fi

exit $failed
