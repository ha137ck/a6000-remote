# a6000 — app iPhone per Sony Alpha 6000

App SwiftUI personale (iOS 16+, nessuna dipendenza esterna). Via Wi-Fi fa due cose:
- **Importa**: scarica i JPEG originali dalla fotocamera nel Rullino, con EXIF intatti;
- **Remoto**: controlla la fotocamera da remoto.

Documenti di riferimento:
- design: `docs/superpowers/specs/2026-12-09-sony-a6000-ios-app-design.md`
- piano: `docs/superpowers/plans/2026-12-09-sony-a6000-ios-app.md`
- uso e checklist di prova: `README.md`

## Vincoli (decisi con l'utente)

- **Niente Mac, niente spese.**
  - Su Windows non c'è un compilatore Swift: si compila e si testa **solo su GitHub Actions** (`.github/workflows/build.yml`, runner `macos-15`, XcodeGen da `project.yml`).
  - L'app si installa con **Sideloadly** e un Apple ID gratuito e scade ogni 7 giorni.
- Repo pubblico: `ha137ck/a6000-remote`. L'artifact `A6000-ipa` contiene `A6000.ipa`.
- `gh` non è nel PATH: usare `"/c/Program Files/GitHub CLI/gh.exe"`.
- Con l'account gratuito non sono disponibili entitlement a pagamento: **niente NFC**, niente multicast/SSDP.
- **RAW via Wi-Fi impossibile** con il firmware di serie: si importano via USB (Mass Storage).

## Come lavorare

- Ogni modifica si verifica con la CI. Seguire il TDD: commit con il test rosso, push, CI rossa; poi commit con l'implementazione, push, CI verde.
- Script di supporto (non versionato): `bash .superpowers/ci.sh "messaggio"`. Fa commit di tutto, push, attende la fine della CI e stampa errori e test eseguiti. Va lanciato in background (circa 5–6 minuti).
- Scaricare l'IPA: `gh run download <run-id> -n A6000-ipa -D build/app-vN`. Usare sempre una cartella nuova, perché `rm -rf` viene negato.
- Messaggi di commit in italiano, senza trailer né riferimenti a Claude/AI.
- Senza la fotocamera il debug passa dalla schermata **Diagnostica** dell'app (icona stetoscopio → "Copia log"): chiedere all'utente il log.

## Struttura

- `App/Camera/`
  - `CameraMode.swift`: rilevamento della modalità, `detectMode()`;
  - `LocalNetwork.swift`: calcola l'indirizzo della fotocamera dal Wi-Fi.
- `App/Transfer/`
  - `ContentDirectory.swift`: UPnP Browse;
  - `DIDL.swift`: parser della risposta;
  - `Importer.swift`: download e registro delle foto importate;
  - `ImportView.swift`: schermata Importa;
  - `PhotoViewer.swift`: foto a schermo intero (versione `LRG_`), con scorrimento, zoom e "Scarica".
- `App/Remote/`
  - `CameraAPI.swift`: JSON-RPC;
  - `EventParser.swift`: lettura di `getEvent`;
  - `CameraSetting.swift`: impostazioni;
  - `LiveviewParser.swift` e `LiveviewStream.swift`: anteprima dal vivo;
  - `RemoteView.swift`: schermata Remoto.
- `App/Diag/`
  - `DiagLog.swift`: log;
  - `HTTP.swift`: ogni chiamata viene registrata nel log;
  - `DiagnosticsView.swift`: schermata Diagnostica.
- `App/Assets.xcassets`: `AccentColor` arancione e `AppIcon` (un solo PNG da 1024).
- `Tests/`: XCTest, 33 test (parser e logica pura).

## Cosa sappiamo della a6000 (verificato sul campo)

- **Smart Remote incorporato** (Remoto): fotocamera a `192.168.122.1`.
  - Descrittore: `:61000/scalarwebapi_dd.xml`.
  - API: `:8080/sony/camera`.
  - Anteprima dal vivo: `:8080/liveview/liveviewstream`.
  - Funzionano anteprima, scatto e salvataggio postview (anche con `awaitTakePicture`).
  - **Diaframma, tempo e ISO non sono modificabili da remoto**: nessun `set*` disponibile, è un limite dell'app incorporata. Servirebbe "Smart Remote Control", ma lo store PlayMemories è chiuso dal 2024.
  - Si possono cambiare solo esposizione, autoscatto e zoom. Gli altri valori arrivano da `getEvent` e l'app li mostra in sola lettura col lucchetto.
  - `getAvailableExposureCompensation` può rispondere 403: per questo le impostazioni si leggono da `getEvent` (merge dei soli cambi).
- **Invia a smartphone** (Importa): la fotocamera è a **`10.0.0.1`**; l'iPhone riceve `10.0.1.1`.
  - Con l'IP sbagliato tutte le richieste vanno in timeout.
  - Descrittore `:64321/DmsDesc.xml` (verificato).
  - Browse su `:64321/upnp/control/ContentDirectory`, ObjectID `PushRoot`, con fallback `PhotoRoot`.
    - `PushRoot` risponde 701 (fault UPnP).
    - `PhotoRoot` → 1 cartella → 5 cartelle (una per cartella DCIM).
    - Massimo 50 voci per pagina anche con RequestedCount 9999; 2–5 s a pagina, elencate dalla più vecchia.
    - La numerazione DSC riparte da 00001 dopo 09999: non ordinare per nome.
  - `<res>` su `:60151`: `TN_…` per le anteprime, `ORG_…` per gli originali, scaricati con 200.
  - Il servizio XPushList non viene chiamato: la a6000 non lo espone.

## Stato al 2026-12-10

- Remoto: **funziona**. È stata aggiunta la visualizzazione in sola lettura (versione v2 e successive).
- Importa, v5: l'utente l'ha confermata "perfetta".
- **v6** (`build/app-v6/A6000.ipa`), **non ancora provata**:
  - tocco su una foto → schermo intero, con scorrimento, pinch e doppio tocco per lo zoom, e pulsante "Scarica";
  - filtro Tutte / Da scaricare e "Tutte" in selezione;
  - schermata iniziale con i passaggi e "Made by ElPuerco" (richiesto dall'utente);
  - Remoto con grafica rinnovata.
- v6 provata, due problemi:
  - il pull-to-refresh dava "cancelled";
  - lo spostamento da ingrandita andava a scatti.
- **v7** (`build/app-v7/A6000.ipa`), **non ancora provata**:
  - `.refreshable` fa girare il caricamento in un `Task` separato, perché SwiftUI annulla il lavoro del gesto se la vista si aggiorna;
  - zoom con `UIScrollView` (`ZoomableImage`) invece dei gesti SwiftUI dentro la TabView.
- **v8** (`build/app-v8/A6000.ipa`), **non ancora provata**:
  - aggiunge l'icona;
  - mostra "Made by ElPuerco" in fondo a ogni schermata: `MadeBy` in `safeAreaInset` del `NavigationStack`, più una riga nel visualizzatore.
  - Provata: la scritta copriva "Scarica nuove", perché `safeAreaInset` non sposta la toolbar in basso.
- **v9** (`build/app-v9/A6000.ipa`), **non ancora provata**: `MadeBy` è in `overlay` sulla striscia dell'indicatore Home, corpo 9 e nessuno sfondo.
- Icona: `App/Assets.xcassets/AppIcon.appiconset/icon.png` (1024), ritaglio di `DSC_0004.jpg`.
  - La foto originale è esclusa da Git perché il repo è pubblico.
  - Ritaglio 830,1630 lato 2600; targa coperta 2110,3140 730×320.
  - La targa è **sempre da coprire**: l'ha chiesto l'utente.
  - Gli script PowerShell li deve lanciare l'utente con `!`: a Claude vengono negati.
- Idea futura proposta, non ancora decisa: [a6000-raw-transfer](https://github.com/zhanghao0730/a6000-raw-transfer), un'app non ufficiale da installare sulla fotocamera per avere i RAW via Wi-Fi. Non verificata.
