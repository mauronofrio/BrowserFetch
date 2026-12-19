# BrowserFetch

[![Test](https://github.com/mauronofrio/BrowserFetch/actions/workflows/test.yml/badge.svg)](https://github.com/mauronofrio/BrowserFetch/actions/workflows/test.yml)

[Italiano](README.it.md)

A Claude Code plugin that replaces the built-in `WebFetch` tool. It downloads web pages with the TLS and HTTP/2 fingerprint of a real browser, using the native [curl-impersonate](https://github.com/lexiforest/curl-impersonate) executable. No Python or Node required.

- **Three browser profiles:** Chrome 152 (default), Firefox 160 and Safari 27, each with its own persistent cookies.
- **Less text in the context:** long pages are shown as an outline, and Claude can filter them before reading.
- **PDF support:** text is extracted page by page.
- **Windows, macOS and Linux:** the right executable is downloaded and verified on first use.

## Install

In Claude Code 2.1.275 or later:

```
/plugin install BrowserFetch --marketplace mauronofrio/BrowserFetch
```

You need `bash`, `curl` and `tar`. On Windows, [Git for Windows](https://git-scm.com/download/win) provides them. `perl` converts HTML to text and `pdftotext` extracts text from PDFs. Both are optional, and Git for Windows includes them. To get `pdftotext` elsewhere, install poppler: `brew install poppler` on macOS, `sudo apt install poppler-utils` on Debian and Ubuntu.

The plugin includes a hook that blocks every `WebFetch` call and points Claude to BrowserFetch. This also applies to subagents: those without shell access can no longer read web pages. To get `WebFetch` back, disable the plugin.

To update, run this in a terminal and restart Claude Code:

```
claude plugin update BrowserFetch@BrowserFetch
```

### Skill only

```
npx skills add mauronofrio/BrowserFetch
```

This installs the skill without the hook. To make Claude always use it, deny `WebFetch` in `~/.claude/settings.json`, keeping your other settings:

```json
{
  "permissions": {
    "deny": ["WebFetch"]
  }
}
```

## Usage

Ask Claude, for example:

- "Read https://example.com and summarize it"
- "Compare the install instructions on these two pages: ..."
- "What does this PDF say about pricing? ..."
- "Fetch this page as Firefox and show me the original HTML"

Or run the script yourself:

```bash
bash skills/BrowserFetch/scripts/fetch.sh [-b chrome|firefox|safari] [-r] [-g REGEX | -q] URL [curl options]
```

### Long pages

Pages over 8,000 bytes are not printed in full. The script shows an outline with line numbers and the beginning of the page, and saves the full text to a file. This lets Claude filter the content before it enters the context:

- `-g REGEX` prints only the matching lines, with context.
- `-q` prints only the path of the saved file, for custom filters with grep or awk.

### PDFs and images

PDFs are converted to text, with one heading per page. If `pdftotext` is missing or the PDF is a scan, Claude is told to open the file with its Read tool instead. The same applies to images.

## What it downloads and stores

On first use, the script downloads curl-impersonate 2.4.2 from its GitHub releases and verifies its SHA-256. After that, it only contacts the URLs you ask for and any redirects. The plugin has no telemetry.

The executable, cookies and downloaded pages are stored in `~/.cache/browser-fetch`. Pages older than one day are deleted on the next use. Cookies stay until you delete that folder.

## Limits

- It does not run JavaScript.
- It does not bypass CAPTCHAs or blocks: Claude is told to stop and report them.
- Tested with GitHub Actions on Windows, macOS and Linux (x64 and ARM64), and on Alpine Linux x64.

## Support

Report problems in the [issues](https://github.com/mauronofrio/BrowserFetch/issues).

## License

[MIT](LICENSE). `curl-impersonate` is not included in this repository: it is downloaded from its own project, under its own licenses.
