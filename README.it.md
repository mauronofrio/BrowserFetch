# BrowserFetch

[![Test](https://github.com/mauronofrio/BrowserFetch/actions/workflows/test.yml/badge.svg)](https://github.com/mauronofrio/BrowserFetch/actions/workflows/test.yml)

[English](README.md)

Skill per Claude Code che scarica le pagine web con il fingerprint TLS e HTTP/2 di un browser reale, al posto del tool interno `WebFetch`. Usa l'eseguibile nativo [curl-impersonate](https://github.com/lexiforest/curl-impersonate): non servono Python o Node.

Profili: Chrome 152 (predefinito), Firefox 160, Safari 27.

## Requisiti

`bash`, `curl` e `tar`. Su Windows li fornisce [Git for Windows](https://git-scm.com/download/win). `perl` converte l'HTML in testo e `pdftotext` estrae il testo dai PDF. Sono entrambi facoltativi e inclusi in Git for Windows. Su macOS e Linux `pdftotext` fa parte di poppler.

## Installazione

In Claude Code (2.1.275 o successivo):

```
/plugin install BrowserFetch --marketplace mauronofrio/BrowserFetch
```

In alternativa, copia `skills/BrowserFetch` in `~/.claude/skills/`.

Il plugin sostituisce `WebFetch`: un hook ne blocca ogni chiamata e indirizza Claude a BrowserFetch. Vale anche per i subagent; quelli che non possono usare la shell non potranno leggere pagine web.

Se invece copi solo la skill, disattiva `WebFetch` a mano in `~/.claude/settings.json`, conservando le altre impostazioni:

```json
{
  "permissions": {
    "deny": ["WebFetch"]
  }
}
```

## Uso

Chiedi a Claude di leggere un URL, oppure lancia lo script:

```bash
bash skills/BrowserFetch/scripts/fetch.sh [-b chrome|firefox|safari] [-r] [-g REGEX | -q] URL [opzioni curl]
```

Le pagine oltre 8.000 byte non vengono mostrate per intero: lo script stampa un indice con i numeri di riga e l'inizio, e salva il testo completo su file. Così Claude può filtrare il contenuto prima di leggerlo:

- `-g REGEX` mostra solo le righe corrispondenti, con un po' di contesto.
- `-q` stampa solo il percorso del file, per filtri su misura con grep o awk.

I PDF vengono convertiti in testo, con un titolo per pagina. Se manca `pdftotext` o il PDF è una scansione, Claude apre il file con lo strumento Read. Lo stesso vale per le immagini.

Al primo uso lo script scarica l'eseguibile e ne verifica lo SHA-256. Eseguibile, cookie e pagine scaricate stanno in `~/.cache/browser-fetch`.

## Limiti

- Non esegue JavaScript.
- Non aggira CAPTCHA o blocchi: Claude si ferma e lo segnala.
- Testato con GitHub Actions su Windows, macOS e Linux (x64 e ARM64) e su Alpine Linux x64.

## Licenza

[MIT](LICENSE). `curl-impersonate` non è incluso nel repo: viene scaricato dal suo progetto, con le proprie licenze.
