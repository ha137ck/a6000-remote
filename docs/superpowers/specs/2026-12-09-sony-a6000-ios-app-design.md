# App iPhone per Sony a6000 — Design

Data: 2026-12-09

## Perché

Imaging Edge Mobile con la a6000 è lento, trasferisce solo JPEG e spesso in versione ridotta (2M). Si vuole un'app personale per iPhone che:
- si apra da sola quando l'iPhone si collega al Wi-Fi della fotocamera;
- trasferisca le foto alla qualità originale;
- permetta di controllare la fotocamera a distanza.

Vincoli dell'utente: **nessun Mac, nessuna spesa** (niente Apple Developer Program a pagamento). Sviluppo da Windows.

## Obiettivi

1. **Importa**: vedere le foto presenti sulla fotocamera e scaricarle in JPEG **originale (24 MP)** nel Rullino, con EXIF intatti.
2. **Remoto**: anteprima dal vivo, scatto, regolazione dei parametri di scatto, salvataggio automatico di ogni scatto remoto in originale.
3. **Avvio automatico** all'aggancio al Wi-Fi della fotocamera.
4. Installazione e uso a costo zero.

## Non-obiettivi

- **RAW via Wi-Fi**: impossibile sulla a6000. Il server della fotocamera espone per gli ARW solo anteprime JPEG; chiedere l'originale dà HTTP 406. I RAW si importano via USB (vedi "Fuori dall'app").
- **NFC**: Core NFC non è disponibile con un account Apple gratuito (Personal Team). Escluso.
- Video (trasferimento e registrazione remota), album dedicati, sincronizzazione cloud, Android.

## Anti-obiettivi (sarebbe un fallimento anche se "funziona")

- Foto salvate ricompresse o senza EXIF.
- Riscaricare ogni volta foto già importate, o scaricare in automatico l'intera scheda senza che l'utente lo chieda.
- Errori muti: senza Mac non si può fare debug, quindi ogni errore deve essere leggibile e copiabile.

## Vincoli tecnici

- Build senza Mac: **GitHub Actions** (runner macOS gratuito) produce un `.ipa` non firmato. L'utente lo installa da Windows con **Sideloadly** o **AltStore/AltServer**, firmandolo con il proprio Apple ID gratuito.
- Account gratuito: l'app scade dopo **7 giorni** (AltStore la rinnova da solo se il PC con AltServer è acceso sulla stessa rete). Non sono disponibili entitlement speciali: niente NFC, niente multicast. Quindi **niente scoperta SSDP**: la fotocamera si raggiunge sempre all'IP fisso `192.168.122.1`.
- Nessun test possibile lato sviluppatore con la fotocamera reale: i test sul campo li fa l'utente.
- Sulla a6000 le modalità Wi-Fi sono esclusive: o "Invia a smartphone" (trasferimento) o "Smart Remote incorporato" (remoto). L'app deve capire da sola in quale modalità si trova la fotocamera.

## Approcci considerati

| Approccio | Pro | Contro | Esito |
|---|---|---|---|
| **A. App nativa Swift, build su GitHub Actions, sideload con Apple ID gratuito** | Anteprima dal vivo fluida, salvataggio originale con EXIF, UI vera | Rinnovo ogni 7 giorni; build in cloud (~5 min) e test solo sul campo | **Scelto dall'utente** |
| B. Script in Scriptable | Nessuna scadenza, nessun PC | Niente anteprima dal vivo (Scriptable non gestisce flussi continui); salvataggio originale solo via Comando Rapido; UI spartana | Scartato |
| C. Web app in Safari | Nessuna installazione | Impossibile: niente internet sul Wi-Fi della fotocamera, blocco mixed content HTTPS→HTTP, nessun header CORS dalla fotocamera | Scartato |

## Design

### Struttura

- App SwiftUI, **iOS 16+**, nessuna dipendenza esterna.
- Progetto descritto con **XcodeGen** (`project.yml`). Il `.xcodeproj` non è versionato e viene generato in CI.
- Repository GitHub **pubblico** (minuti macOS illimitati; uno privato ne ha circa 200 al mese). Il codice non contiene segreti.
- Workflow GitHub Actions: genera il progetto → esegue gli unit test sul simulatore → build Release senza firma → impacchetta `Payload/App.app` in `.ipa` → lo carica come artifact scaricabile.

### Rilevamento della modalità

All'avvio, e quando l'app torna in primo piano, legge `http://192.168.122.1:64321/dd.xml`:
- se espone **ContentDirectory** → schermata **Importa**;
- se espone la **Camera Remote API** (ScalarWebAPI) → schermata **Remoto**, con l'endpoint ricavato dal descrittore (di solito `http://192.168.122.1:8080/sony/camera`);
- se non risponde → messaggio "Collegati al Wi-Fi della fotocamera e attiva Invia a smartphone o Smart Remote", con pulsante Riprova.

### Importa

- `Browse` sulla ContentDirectory (SOAP, ricorsivo sui container) → griglia di miniature (rendition `_TN`), dalla più recente.
- Per ogni elemento si scarica la rendition **originale**, cioè l'unica `<res>` con attributo `size`. Per gli elementi solo-RAW (nessun JPEG originale) si mostra "Solo RAW: importa via USB" e non si scaricano.
- Pulsante **"Scarica nuove (N)"**, più selezione multipla manuale. Nessun download automatico all'apertura.
- Salvataggio con `PHAssetCreationRequest.addResource(with: .photo, fileURL:)`: byte originali, EXIF intatti.
- Le foto già importate vengono ricordate in `UserDefaults` (chiave: nome file + data) e mostrate con un segno di spunta.
- Download sequenziali con barra di avanzamento. Se un file fallisce, si prosegue con gli altri e si riepilogano gli errori alla fine.

### Remoto

- JSON-RPC verso l'endpoint `camera`. All'avvio: `startRecMode` se disponibile, poi `getAvailableApiList`.
- **I controlli si mostrano solo se il metodo è disponibile**. Questo evita di cablare l'elenco delle API della a6000:
  - anteprima dal vivo (`startLiveview`);
  - pulsante di scatto (`actTakePicture`) e autofocus a mezza pressione (`actHalfPressShutter` / `cancelHalfPressShutter`) se presenti;
  - diaframma, tempo, ISO, compensazione dell'esposizione, bilanciamento del bianco e autoscatto, ognuno come selettore popolato dai valori `getAvailable…`;
  - zoom (`actZoom`) se l'obiettivo è motorizzato.
- Aggiornamento dello stato tramite `getEvent` in long polling.
- **Anteprima dal vivo**: flusso HTTP continuo letto con `URLSession` in streaming. Formato dei pacchetti:
  - header comune di 8 byte: `0xFF`, tipo di payload (`0x01` = immagine), numero di sequenza (2 byte), timestamp (4 byte);
  - header del payload di 128 byte: start code `24 35 68 79`, dimensione dei dati (3 byte, big endian), dimensione del padding (1 byte);
  - poi i dati JPEG e il padding.

  I pacchetti di tipo diverso dall'immagine si scartano. Ogni JPEG decodificato diventa il frame mostrato.
- **Salvataggio degli scatti remoti**: `setPostviewImageSize("Original")` se disponibile. Dopo `actTakePicture` si scarica l'URL di postview e lo si salva nel Rullino come sopra. È attivo di default, con un interruttore nella schermata.

### Errori e diagnostica

- Ogni errore di rete o di protocollo mostra un messaggio chiaro, con la richiesta e la risposta grezza.
- Una schermata **Diagnostica** raccoglie il log delle ultime chiamate (URL, stato, inizio della risposta, `dd.xml`, elenco delle API disponibili) con il pulsante **"Copia log"**, da incollare allo sviluppatore.

### Permessi (Info.plist)

- `NSLocalNetworkUsageDescription`
- `NSPhotoLibraryAddUsageDescription`
- ATS: `NSAllowsLocalNetworking = YES` (la fotocamera parla in HTTP)

### Test

- Unit test (XCTest, eseguiti in CI) su:
  - parser dei pacchetti dell'anteprima dal vivo (con un pacchetto sintetico);
  - parser DIDL-Lite (scelta della rendition originale, riconoscimento degli elementi solo-RAW);
  - parser di `dd.xml`.
- Test reale: checklist che l'utente esegue con la fotocamera (in `README`).

## Fuori dall'app (documentato nel README)

- **Avvio automatico**: Comandi Rapidi → Automazione → Wi-Fi → rete `DIRECT-xxxx:ILCE-6000` → azione "Apri app" → "Esegui immediatamente".
- **RAW**: sulla fotocamera Menu → Impostazione → Collegam. USB → **Mass Storage**; cavo collegato all'iPhone (USB-C: cavo USB-C↔micro-USB; Lightning: adattatore Apple per fotocamere) → importazione da Foto o File.
- **Qualità**: nessuna impostazione necessaria sulla fotocamera, perché l'app sceglie sempre la rendition originale.
- **Installazione e rinnovo**: istruzioni per Sideloadly e AltStore su Windows; limite dell'account gratuito di 3 app attive.

## Lasciato a chi costruisce

- Layout esatto delle schermate.
- Gestione dei container ContentDirectory: la a6000 potrebbe raggruppare le foto per data.
- Verifica sul campo del percorso esatto di `dd.xml` in modalità remota. Se differisce, va provato prima `:64321/dd.xml`, poi `:61000/scalarwebapi_dd.xml`, e come ultimo fallback si usa direttamente `:8080/sony/camera`.

## Rischi

- I dettagli di protocollo della ContentDirectory vengono da progetti open source per modelli simili (a6000/a6300/a7 III). Le prime build potrebbero richiedere aggiustamenti dopo il primo test, ed è per questo che serve la schermata Diagnostica.
- Il ciclo di sviluppo è lento: ogni correzione richiede una build in cloud e un nuovo sideload.
