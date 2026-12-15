# Allegato PHP legacy (Master v7, EAV)

Si usa con `checklist.md` su codice PHP procedurale del vecchio Master v7 (MySQL con modello EAV). Qui non ci sono framework che proteggono per te: ogni punto sotto è Critico salvo diversa indicazione.

## SQL

- Query costruite concatenando o interpolando `$_GET`, `$_POST`, `$_REQUEST`, `$_COOKIE`, `$_SERVER`, anche dopo `addslashes` o un `trim`: servono query preparate (PDO o mysqli con parametri legati).
- Nelle query EAV controlla separatamente: il nome dell'attributo o della tabella costruito da input, i valori nei `JOIN` e nei `IN (...)` composti con `implode`, `ORDER BY` e `LIMIT` da input (confronto con lista ammessa, cast a intero).
- `mysql_*` rimosse o `mysqli_real_escape_string` usate come unica difesa su valori non quotati.

## Input non filtrati

- Uso diretto delle variabili superglobali senza controllo di tipo, intervallo e formato; `extract($_POST)`, `$$var`, `register_globals` simulati.
- Identificatori numerici non convertiti con `(int)`; confronti deboli (`==`) su token o password.

## Include e file

- `include`/`require` con percorso o nome da input (anche con prefisso o suffisso fisso): inclusione di file locali o remoti; servono lista ammessa e percorsi fissi.
- Percorsi di file costruiti da input (`../`), `file_get_contents`/`readfile`/`unlink` su valori dell'utente, `eval`, `preg_replace` con `/e`, `unserialize` su dati non fidati.
- `exec`, `system`, `shell_exec`, `passthru`, backtick con input non passato da `escapeshellarg`.

## Output

- `echo`/`print` di dati di richiesta o del database in HTML senza `htmlspecialchars($s, ENT_QUOTES, 'UTF-8')`; valori in attributi, `<script>`, URL e `href` (`javascript:`).
- Redirect con `header('Location: ' . $_GET[...])` senza lista ammessa; header costruiti da input (iniezione di newline).
- `display_errors` attivo, messaggi di errore SQL o `print_r` di debug mostrati all'utente.

## Sessioni e autenticazione

- `session_regenerate_id(true)` dopo il login e al cambio di privilegi; logout che distrugge la sessione e il cookie.
- Identificativo di sessione in URL; cookie senza `secure`/`httponly`/`samesite`.
- Password con MD5, SHA1 o senza sale: usare `password_hash`/`password_verify`.
- Controllo del ruolo fatto solo nell'interfaccia o in una pagina: ogni script PHP raggiungibile deve verificare la sessione da sé.
- Form che modificano dati senza token anti-CSRF.

## Upload

- Tipo controllato solo da `$_FILES[...]['type']` o dall'estensione del client; nome originale usato per salvare; cartella di destinazione eseguibile (`.php`, `.phtml`, `.phar` caricabili) o dentro la radice web.
- Servono lista ammessa di estensioni e MIME verificato lato server (`finfo`), nome generato, limite di dimensione, cartella non eseguibile.

## Credenziali e configurazione

- Password del database, chiavi API, token nel codice o in file di configurazione versionati; file `.sql`, backup, `phpinfo()` o `test.php` lasciati nella radice web.
- File di configurazione leggibili dal web; segreti stampati nei log.

## Altro

- Dati personali in chiaro nei log o in URL; query dentro cicli (N+1) sulle tabelle EAV; `catch` vuoti; modifiche a più tabelle senza transazione.
