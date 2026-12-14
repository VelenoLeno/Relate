# Relate

Relate è un’app SwiftUI per iOS 26 e Mac Catalyst che collega promemoria e date importanti alle persone della rubrica. I dati di Relate vengono salvati localmente sul dispositivo.

## Funzioni principali

- Promemoria legati a una persona con notifica locale dedicata.
- Date importanti associate ai singoli contatti.
- Badge del serbatoio emotivo su ogni avatar, impostato manualmente con uno slider continuo rosso–giallo–verde nella scheda della persona e reimpostabile su grigio.
- Home fissa con preferiti su una sola fila orizzontale e anteprime di promemoria e date adattate allo spazio disponibile. Con testo molto grande la Home mostra gli accessi compatti agli elenchi completi.
- Selezione delle date con rotelle native: data e ora per i promemoria, solo giorno e mese per le date importanti.
- Ricerca nativa nella rubrica tramite il pulsante separato nella barra inferiore.
- Creazione dai dettagli del contatto e modifica diretta degli elementi dalla Home.
- Navigazione principale con Home e Impostazioni.
- Interfaccia bianca basata sui componenti Apple e feedback aptico unificato.

Apri `Relate.xcodeproj` con Xcode 26. Per un dispositivo reale seleziona il tuo Development Team.

Per verificare la compatibilità e il salvataggio del serbatoio emotivo, esegui `bash Scripts/check-emotional-tank.sh`. I controlli usano preferenze isolate dai dati dell’app.
