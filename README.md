# a6000 — app iPhone per Sony Alpha 6000

App personale che, via Wi-Fi, **scarica i JPEG originali (24 MP, EXIF intatti)** dalla a6000 nel Rullino e permette di **controllare la fotocamera a distanza**: anteprima dal vivo, scatto, diaframma, tempo, ISO, esposizione, bilanciamento del bianco, autoscatto e zoom.

## 1. Installazione (gratis, da Windows)

1. Su GitHub apri **Actions**, poi l'ultima esecuzione verde, poi **Artifacts**, e scarica `A6000-ipa`. È uno zip che contiene `A6000.ipa`.
2. Apri **Sideloadly**, collega l'iPhone col cavo, trascina dentro `A6000.ipa`, inserisci il tuo Apple ID e premi **Start**.
3. Al primo avvio, sull'iPhone:
   - **Impostazioni → Generali → VPN e gestione dispositivi**: tocca il tuo Apple ID e poi **Autorizza**;
   - **Impostazioni → Privacy e sicurezza → Modalità sviluppatore**: attivala e riavvia.
4. Con l'Apple ID gratuito l'app **scade dopo 7 giorni**: per rinnovarla ripeti il punto 2. In alternativa puoi usare **AltStore + AltServer** sul PC, che la rinnovano da soli quando PC e iPhone sono sulla stessa rete.
5. Al primo uso l'app chiede il permesso per la **rete locale** (serve per parlare con la fotocamera) e per aggiungere foto al **Rullino**. Accetta entrambi. Se subito dopo aver accettato l'app dice di collegarti alla fotocamera, tocca **Riprova**.

## 2. Avvio automatico quando ti colleghi alla fotocamera

1. Apri **Comandi Rapidi**, vai su **Automazione**, tocca **+** e scegli **Wi-Fi**.
2. Seleziona la rete della fotocamera (`DIRECT-xxxx:ILCE-6000`) e la condizione **Si connette**.
3. Scegli **Esegui immediatamente**.
4. Come azione metti **Apri app** con l'app **a6000**.

## 3. Trasferire le foto

1. Sulla fotocamera: **MENU → Wireless → Invia a smartphone**. Puoi scegliere "Seleziona su questo dispositivo" (solo le foto scelte) oppure "Seleziona su smartphone" (tutte).
2. Sull'iPhone collegati al Wi-Fi `DIRECT-xxxx:ILCE-6000` (la password è mostrata sulla fotocamera la prima volta). L'app apre da sola la schermata **Importa**.
3. Tocca **Scarica nuove (N)** oppure **Seleziona** per scegliere tu le foto. Le foto già importate hanno una spunta verde.
4. Trascina in basso la griglia per ricaricare l'elenco.

Le foto marcate **RAW** non si possono trasferire via Wi-Fi: è un limite della a6000 (vedi il punto 5).

## 4. Controllo remoto

1. Sulla fotocamera: **MENU → Applicazione → Smart Remote incorporato** (a volte si chiama "Controllo remoto smart").
2. Collegati al suo Wi-Fi. L'app apre da sola la schermata **Remoto**.
3. Tocca un parametro per cambiarlo. Il cerchio bianco scatta, **AF** mette a fuoco, e la lente +/− compare solo con un obiettivo motorizzato.
4. Con **Salva scatti nel Rullino** attivo, ogni scatto remoto viene salvato in qualità originale.

I parametri che compaiono dipendono dalla modalità impostata sulla ghiera: in **M** vedi diaframma e tempo, in **A** solo il diaframma, in **Auto** pochi o nessuno.

## 5. RAW via cavo USB

1. Sulla fotocamera: **MENU → Impostazione → Collegam. USB → Mass Storage**.
2. Collega la fotocamera all'iPhone:
   - iPhone USB-C: basta un cavo da **USB-C a micro-USB**;
   - iPhone Lightning: serve l'**adattatore Apple da Lightning a USB per fotocamere**.
3. Importa da **Foto** (compare "Importa") oppure dall'app **File**.

## 6. Se qualcosa non va

Tocca l'icona **stetoscopio** in alto a destra, poi **Copia log**, e incolla il testo a chi sviluppa l'app.

## 7. Checklist di prova sul campo

- [ ] In "Invia a smartphone" si apre **Importa**; in "Smart Remote" si apre **Remoto**.
- [ ] Le miniature delle foto compaiono.
- [ ] **Scarica nuove** salva i JPEG; in Foto, toccando ⓘ, si vedono obiettivo, ISO e tempo (EXIF intatti) e la risoluzione è 6000×4000.
- [ ] Le foto già importate hanno la spunta, e il pulsante "Scarica nuove" non le conta più.
- [ ] Uno scatto RAW mostra il badge **RAW** e, se lo tocchi, il messaggio "Solo RAW: importa via USB".
- [ ] Con l'accesso a Foto negato (Impostazioni → a6000 → Foto → Nessuno) compare l'avviso e nessuna foto riceve la spunta.
- [ ] Nel remoto l'anteprima è fluida, lo scatto funziona, cambiare diaframma, tempo e ISO funziona, e lo scatto finisce nel Rullino.
- [ ] Uno scatto con tempo lungo (es. 2") funziona senza errori.
- [ ] Se spegni il Wi-Fi della fotocamera a metà di un download, compare il riepilogo degli errori e le foto non scaricate restano senza spunta.

## Sviluppo

- Il progetto è descritto in `project.yml` e generato con XcodeGen in CI.
- Il codice sta in `App/`, i test in `Tests/`.
- Ogni push su GitHub esegue i test e produce `A6000.ipa`.
