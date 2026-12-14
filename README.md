# TradeSim – Trading-Simulator fürs iPhone

Krypto & Aktien mit **Live-Kursen** handeln – nur mit Spielgeld (Start z. B. mit 10 € oder eigenem Betrag).

- Krypto live per Binance-WebSocket (jede Sekunde): BTC, ETH, SOL, XRP, BNB, ADA, DOGE, AVAX, LINK, DOT, LTC, PEPE
- Aktien über Yahoo Finance (jede Sekunde): Apple, Microsoft, NVIDIA, Tesla, Amazon, Alphabet, Meta, SAP, Siemens, Allianz, Rheinmetall, Telekom
- Alles in Euro
- Kaufen (Spot) oder **Hebel**: Long/Short, 1–100x (Krypto) bzw. 1–20x (Aktien), mit Liquidationspreis und automatischer Liquidation
- Charts (1T/1W/1M/1J) mit Finger-Scrubbing, Portfolio-Verlauf, Trade-Historie, Trefferquote
- Dunkles Design mit grünem Akzent

## Weg A: IPA ohne Mac (GitHub + Sideloadly)

1. Neues **privates** Repo auf GitHub anlegen und den Inhalt dieses Ordners hochladen
   (inkl. des versteckten Ordners `.github`).
2. Tab **Actions** → „Build IPA“ läuft automatisch (ca. 5–10 Min.).
3. Fertigen Lauf öffnen → unten **TradeSim-ipa** herunterladen → entpacken → `TradeSim.ipa`.
4. Mit **Sideloadly** (Windows/Mac) und deiner Apple-ID aufs iPhone signieren und installieren.
   Hält wie gewohnt 7 Tage, danach einfach neu signieren.
5. Auf dem iPhone: Einstellungen → Allgemein → VPN & Geräteverwaltung → Entwickler vertrauen.
   Ggf. Entwicklermodus aktivieren (Einstellungen → Datenschutz & Sicherheit).

## Weg B: Mit dem MacBook (Xcode)

```bash
brew install xcodegen
cd TradeSim
xcodegen generate
open TradeSim.xcodeproj
```

In Xcode: Target **TradeSim** → *Signing & Capabilities* → dein Team (Apple-ID) wählen,
ggf. Bundle-ID ändern (z. B. `de.deinname.tradesim`) → iPhone anschließen → ▶︎ Run.

## Hinweise

- Reine Simulation, kein echtes Geld.
- US-Aktien bewegen sich nur zu US-Börsenzeiten (ca. 15:30–22:00 Uhr), deutsche nur zu Xetra-Zeiten.
- Gebühr pro Trade 0,1 % der Positionsgröße, Liquidation bei 0,5 % Rest-Margin.
