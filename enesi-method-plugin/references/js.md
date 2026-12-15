# Allegato JavaScript e TypeScript

Si usa con `checklist.md` quando cambiano file `.js`, `.ts`, `.jsx`, `.tsx`, `.vue`, `.svelte`, `.mjs`, `.cjs`.

## XSS nel DOM (Critico)

- `innerHTML`, `outerHTML`, `insertAdjacentHTML`, `document.write` con dati non fidati (risposte di API, URL, campi dei form, `localStorage`). Preferire `textContent` o un sanificatore (DOMPurify) con configurazione stretta.
- `v-html` (Vue), `dangerouslySetInnerHTML` (React), `{@html}` (Svelte), `[innerHTML]` e `bypassSecurityTrust*` (Angular) su dati non fidati.
- Valori di `location`, `document.referrer`, `window.name`, parametri URL che arrivano a un sink HTML, a `href`/`src` (URL `javascript:`) o a `setAttribute` su gestori di eventi.
- Template di stringhe usati per costruire HTML.

## Esecuzione di codice (Critico)

- `eval`, `new Function`, `setTimeout`/`setInterval` con stringa, import dinamico con percorso da input.
- `child_process` (`exec`, `spawn` con shell) con input, in codice Node.
- `postMessage`: il gestore `message` controlla `event.origin` contro una lista ammessa; l'invio non usa `'*'` come origine di destinazione con dati sensibili.
- Prototype pollution: unione ricorsiva o assegnazione per chiave (`obj[a][b] = v`) con chiavi da input senza bloccare `__proto__`, `constructor`, `prototype`; usare `Object.create(null)` o `Map`.
- `RegExp` costruite da input o con backtracking catastrofico (ReDoS).

## Segreti nel bundle (Critico)

- Chiavi API private, token, password, URL interni in codice che finisce nel browser o in variabili con prefisso pubblico (`VITE_`, `NEXT_PUBLIC_`, `REACT_APP_`, `PUBLIC_`).
- File `.env`, mappe dei sorgenti con segreti, token in `localStorage` quando un cookie `httpOnly` sarebbe possibile.

## Richieste e CSRF (Importante)

- `fetch`/`axios` verso endpoint che modificano dati con cookie di sessione: serve token anti-CSRF o cookie `SameSite`, non solo il metodo POST; `credentials: 'include'` verso origini non fidate.
- CORS troppo largo lato server (`*` con credenziali, origine riflessa).
- Dati dell'utente messi nell'URL di richieste verso terze parti; URL costruiti da input verso risorse interne (SSRF in Node).
- Risposte usate senza controllare stato e forma; errori ingoiati (`.catch(() => {})`).

## Dipendenze (Importante)

- Nuove dipendenze: necessarie, mantenute, note; versioni fissate dal file di blocco (`package-lock.json`, `pnpm-lock.yaml`, `yarn.lock`) aggiornato insieme a `package.json`.
- Script `postinstall` sospetti; pacchetti con nome simile a uno famoso; `npm audit` fallito (esito passato dal command).
- Librerie caricate da CDN senza versione fissa né `integrity`.

## Correttezza (Importante/Minore)

- Promise non attese o senza gestione degli errori; condizioni di gara tra richieste; listener e timer non rimossi (perdite di memoria).
- Confronti con `==` su valori di tipo diverso; `parseInt` senza base; stato mutato direttamente nei framework reattivi.
- Residui di debug (`console.log`, `debugger`), codice commentato, `any` aggiunti senza motivo in TypeScript.
- Accessibilità di base nei componenti nuovi (etichette, ruoli, tastiera) come Minore.
