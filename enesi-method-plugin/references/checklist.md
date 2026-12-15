# Checklist generica di revisione

Vale per qualsiasi stack. Gravità indicativa: sicurezza e perdita di dati sono Critico; correttezza e lacune serie sono Importante; il resto è Minore.

## Sicurezza (Critico)

- Query costruite concatenando input (SQL, NoSQL, LDAP): servono parametri legati. Nomi di colonne e direzioni di ordinamento non si legano: confrontali con una lista ammessa.
- Esecuzione di comandi o codice con input (`exec`, `system`, `eval`, shell), deserializzazione di dati non fidati.
- Output non escapato verso HTML, JavaScript o URL (XSS); redirect verso indirizzi dati dall'utente senza lista ammessa.
- Percorsi di file costruiti da input (path traversal); upload senza controllo di tipo, dimensione e nome, o salvati in una cartella eseguibile.
- Segreti nel codice, nei log, nei messaggi di errore o committati (password, token, chiavi, `.env`); password salvate senza hash adatto (mai MD5/SHA1).
- Cookie di sessione senza `secure`/`httponly`, sessione non rigenerata al login, token senza scadenza.
- Modalità debug o stack trace esposti in produzione.

## Autorizzazioni (Critico)

- Autenticato non vuol dire autorizzato: ogni lettura o scrittura di dati protetti verifica proprietà o ruolo (IDOR: record caricato per id senza controllare l'utente).
- Campi che il client non deve poter impostare (ruolo, amministratore, proprietario, tenant) letti dall'input.
- Rotte o azioni amministrative protette solo dall'interfaccia.
- Endpoint sensibili (login, reset password, OTP, registrazione, costosi) senza limite di richieste; risposte che rivelano se un account esiste.

## Validazione degli input (Importante)

- Ogni azione che riceve input lo valida: tipo, intervallo, lunghezza, formato, esistenza/unicità dove serve.
- L'input grezzo non arriva al database né a file system senza validazione.
- Valori monetari, date e booleani gestiti con il tipo giusto (niente float per i soldi).

## Gestione degli errori (Importante)

- Eccezioni ingoiate (catch vuoto) su percorsi critici; errori che lasciano dati a metà.
- Operazioni con più scritture senza transazione; operazioni ripetibili (job, webhook) non idempotenti.
- Messaggi di errore che rivelano dettagli interni all'utente.

## Query e prestazioni (Importante)

- Query dentro cicli (N+1); query senza limite su tabelle grandi; carico di tutti i record in memoria.
- Filtri o ordinamenti su colonne senza indice, dove la tabella è grande.
- Chiamate a servizi esterni senza timeout, o dentro un ciclo.

## Logica nel posto giusto (Minore, Importante se rompe l'architettura del progetto)

- Logica di business ammucchiata in controller, template o rotte quando il progetto la tiene altrove.
- Duplicazioni, codice morto, numeri magici, annidamenti profondi, metodi molto lunghi, nomi poco chiari.
- Residui di debug (`dd`, `var_dump`, `console.log`, `print_r`), import inutilizzati, commenti con codice spento.

## Test (Importante)

- Comportamento nuovo senza test, soprattutto autorizzazioni e validazioni; test cancellati o resi più deboli per farli passare.
- Test che non possono fallire (nessuna asserzione utile), dipendenti da ordine o da dati esterni.

## Migrazioni e dati (Critico se distruttive)

- Migrazioni che cancellano, rinominano o cambiano il tipo di colonne con dati, o aggiungono `NOT NULL` su tabelle piene senza valore predefinito.
- Rollback assente o che non annulla davvero la modifica; perdita di dati irreversibile senza piano di backup.
- Migrazione che mescola cambio di struttura e trasformazione di dati grandi.

## Prontezza al rilascio (Importante)

- Configurazione che richiede passi non documentati; nuove variabili d'ambiente non elencate in un file di esempio.
- Dipendenze aggiunte senza motivo, abbandonate o con avvisi di sicurezza noti; file di blocco non aggiornato.
- Modifiche incompatibili con chi usa già l'API, le rotte o il formato dei dati, senza avviso.

## Come giudicare

- Segnala solo ciò che si vede nel diff o nei file citati; se per decidere serve un contesto che non hai, dillo come domanda nel problema invece di assumere l'errore.
- Non chiedere regole di stile che il progetto non segue già.
