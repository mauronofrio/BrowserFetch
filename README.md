# BrowserFetch

[![Test](https://github.com/mauronofrio/BrowserFetch/actions/workflows/test.yml/badge.svg)](https://github.com/mauronofrio/BrowserFetch/actions/workflows/test.yml)

[Italiano](README.it.md)

A Claude Code plugin that replaces the built-in `WebFetch` tool. It downloads web pages with the TLS and HTTP/2 fingerprint of a real browser, using the native [curl-impersonate](https://github.com/lexiforest/curl-impersonate) executable. No Python or Node required.

Profiles: Chrome 152 (default), Firefox 160, Safari 27.

## Install

In Claude Code 2.1.275 or later:

```
/plugin install BrowserFetch --marketplace mauronofrio/BrowserFetch
```

You need `bash`, `curl` and `tar`. On Windows, [Git for Windows](https://git-scm.com/download/win) provides them. `perl` is optional and converts HTML to text.

The plugin includes a hook that blocks every `WebFetch` call and points Claude to BrowserFetch. This also applies to subagents: those without shell access can no longer read web pages. To get `WebFetch` back, disable the plugin.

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
- "Fetch this page as Firefox and show me the original HTML"

Or run the script yourself:

```bash
bash skills/BrowserFetch/scripts/fetch.sh [-b chrome|firefox|safari] [-r] URL [curl options]
```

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
