# BrowserFetch

[![Test](https://github.com/mauronofrio/BrowserFetch/actions/workflows/test.yml/badge.svg)](https://github.com/mauronofrio/BrowserFetch/actions/workflows/test.yml)

[English](README.md)

Plugin per Claude Code che sostituisce lo strumento interno `WebFetch`. Scarica le pagine web con il fingerprint TLS e HTTP/2 di un browser reale, usando l'eseguibile nativo [curl-impersonate](https://github.com/lexiforest/curl-impersonate). Non servono Python o Node.

- **Tre profili browser:** Chrome 152 (predefinito), Firefox 160 e Safari 27, ciascuno con i propri cookie persistenti.
- **Meno testo nel contesto:** le pagine lunghe vengono mostrate come indice, e Claude può filtrarle prima di leggerle.
- **Supporto PDF:** il testo viene estratto pagina per pagina.
- **Windows, macOS e Linux:** al primo uso viene scaricato e verificato l'eseguibile giusto.

## Installazione

In Claude Code 2.1.275 o successivo:

```
/plugin install BrowserFetch --marketplace mauronofrio/BrowserFetch
```

Servono `bash`, `curl` e `tar`. Su Windows li fornisce [Git for Windows](https://git-scm.com/download/win). `perl` converte l'HTML in testo e `pdftotext` estrae il testo dai PDF: sono entrambi facoltativi e inclusi in Git for Windows. Per avere `pdftotext` sugli altri sistemi, installa poppler: `brew install poppler` su macOS, `sudo apt install poppler-utils` su Debian e Ubuntu.

Il plugin include un hook che blocca ogni chiamata a `WebFetch` e indirizza Claude a BrowserFetch. Vale anche per i subagent: quelli che non possono usare la shell non potranno più leggere pagine web. Per riavere `WebFetch`, disattiva il plugin.

Per aggiornare, esegui questo comando nel terminale e riavvia Claude Code:

```
claude plugin update BrowserFetch@BrowserFetch
```

### Solo la skill

```
npx skills add mauronofrio/BrowserFetch
```

Installa la skill senza l'hook. Perché Claude la usi sempre, disattiva `WebFetch` in `~/.claude/settings.json`, conservando le altre impostazioni:

```json
{
  "permissions": {
    "deny": ["WebFetch"]
  }
}
```

## Uso

Chiedi a Claude, per esempio:

- "Leggi https://example.com e riassumilo"
- "Confronta le istruzioni di installazione di queste due pagine: ..."
- "Cosa dice questo PDF sui prezzi? ..."
- "Scarica questa pagina come Firefox e mostrami l'HTML originale"

Oppure lancia lo script:

```bash
bash skills/BrowserFetch/scripts/fetch.sh [-b chrome|firefox|safari] [-r] [-g REGEX | -q] URL [opzioni curl]
```

### Pagine lunghe

Le pagine oltre 8.000 byte non vengono mostrate per intero. Lo script stampa un indice con i numeri di riga e l'inizio della pagina, e salva il testo completo su file. Così Claude può filtrare il contenuto prima che entri nel contesto:

- `-g REGEX` mostra solo le righe corrispondenti, con un po' di contesto.
- `-q` stampa solo il percorso del file salvato, per filtri su misura con grep o awk.

### PDF e immagini

I PDF vengono convertiti in testo, con un titolo per pagina. Se manca `pdftotext` o il PDF è una scansione, lo script indica a Claude di aprire il file con lo strumento Read. Lo stesso vale per le immagini.

## Cosa scarica e conserva

Al primo uso lo script scarica curl-impersonate 2.4.2 dalle release su GitHub e ne verifica lo SHA-256. Dopo contatta solo gli URL richiesti e gli eventuali redirect. Il plugin non ha telemetria.

Eseguibile, cookie e pagine scaricate stanno in `~/.cache/browser-fetch`. Le pagine più vecchie di un giorno vengono eliminate all'uso successivo. I cookie restano finché non elimini quella cartella.

## Limiti

- Non esegue JavaScript.
- Non aggira CAPTCHA o blocchi: Claude ha istruzione di fermarsi e segnalarli.
- Testato con GitHub Actions su Windows, macOS e Linux (x64 e ARM64) e su Alpine Linux x64.

## Supporto

Segnala i problemi nelle [issue](https://github.com/mauronofrio/BrowserFetch/issues).

## Licenza

[MIT](LICENSE). `curl-impersonate` non è incluso in questo repository: viene scaricato dal suo progetto, con le proprie licenze.
