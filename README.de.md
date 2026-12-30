<p align="center"><img src="docs/img/logo-256.png" width="112" alt=""></p>
<h1 align="center">Dock Twin 356</h1>
<p align="center">Dein Mac-Dock auf jedem Bildschirm.</p>
<p align="center">
  <a href="https://github.com/docktwin356/DockTwin/releases/latest/download/DockTwin.zip"><img src="assets/download-de.svg" height="48" alt="Kostenlos laden"></a>
</p>
<p align="center">
  <a href="https://docktwin356.github.io/DockTwin/de/">Website</a> · <a href="#install">Installation</a> · <a href="#funktionen">Funktionen</a> · <a href="#questions">Fragen</a> · <a href="README.md">English</a>
</p>

<a href="https://docktwin356.github.io/DockTwin/de/#trailer">
  <picture>
    <source media="(prefers-reduced-motion: reduce)" srcset="docs/img/trailer.webp">
    <img src="assets/trailer.webp" width="100%" alt="Nur das MacBook hat ein Dock. Es hebt ab und teilt sich. Eine Kopie landet auf dem externen Monitor, und am Ende zeigt jeder Bildschirm dasselbe Dock.">
  </picture>
</a>
<p align="center"><a href="https://docktwin356.github.io/DockTwin/de/#trailer">Trailer mit Ton ansehen</a> (44 Sekunden)</p>

<p align="center">
  <a href="https://github.com/docktwin356/DockTwin/releases/latest"><img alt="Version" src="https://img.shields.io/github/v/release/docktwin356/DockTwin?label=version&color=a9baff"></a>
  <img alt="macOS 14+" src="https://img.shields.io/badge/macOS-14%2B-22243d">
  <img alt="Apple silicon und Intel" src="https://img.shields.io/badge/Apple%20silicon%20%2B%20Intel-universal-393a58">
  <a href="LICENSE"><img alt="MIT-Lizenz" src="https://img.shields.io/badge/license-MIT-675999"></a>
  <a href="https://github.com/docktwin356/DockTwin/releases"><img alt="Downloads" src="https://img.shields.io/github/downloads/docktwin356/DockTwin/total?color=f5becd"></a>
</p>

Dein Zeiger ist auf dem großen Bildschirm, aber das Dock liegt auf dem MacBook. macOS zeigt immer nur eins. Mit DockTwin bekommst du ein [zweites Dock am Mac](https://docktwin356.github.io/DockTwin/de/zweites-dock-am-mac.html), genau da, wo du gerade arbeitest. Verschiebst du eine App im Original, zieht sie in der Kopie mit.

<a id="install"></a>

## Installation

**Terminal**
```bash
curl -fsSL https://raw.githubusercontent.com/docktwin356/DockTwin/main/install.sh | bash
```

**Homebrew**
```bash
brew trust --cask docktwin356/tap/docktwin
brew install --cask docktwin356/tap/docktwin
```

**Von Hand**

Lade `DockTwin.zip` aus dem [neuesten Release](https://github.com/docktwin356/DockTwin/releases/latest) herunter. Entpacke die Datei und ziehe **DockTwin** in den Ordner *Programme*. Falls macOS beim ersten Öffnen meldet, dass es die App nicht überprüfen kann, klicke unter *Systemeinstellungen → Datenschutz & Sicherheit* auf **Trotzdem öffnen**.

### Nach der Installation

1. Öffne DockTwin, falls die App noch nicht läuft. Klicke im Willkommensfenster auf **Zugriff erlauben …** oder wähle im DockTwin-Menü **Bedienungshilfen erlauben …** aus.
2. Schalte DockTwin unter *Systemeinstellungen → Datenschutz & Sicherheit → Bedienungshilfen* ein.
3. Schließe einen zweiten Bildschirm an. Über das DockTwin-Symbol in der Menüleiste kannst du unter **Dock anzeigen auf** einen anderen Bildschirm wählen.

Falls macOS nach einem Update erneut nach dem Zugriff fragt, schalte DockTwin unter *Bedienungshilfen* aus und wieder ein.

## Funktionen

<img src="assets/magnification.webp" width="100%" alt="Das kopierte Dock auf einem Monitor, ganz nah. Die Symbole wachsen unter dem Zeiger, Mail trägt ein rotes Kennzeichen, und ein Punkt zeigt, dass der Finder läuft.">

- **Dein Dock auf beiden Bildschirmen.** Apps und Ordner erscheinen zusammen mit Dateien und Trennlinien in derselben Reihenfolge wie im Original. Auch die Punkte unter laufenden Apps, rote Kennzeichen und minimierte Fenster siehst du auf beiden Bildschirmen. Am Papierkorb erkennst du, ob er leer ist.
- **Darstellung.** DockTwin übernimmt die Größe und Vergrößerung der Symbole sowie deine Einstellungen für laufende und ausgeblendete Apps. Es folgt dem hellen oder dunklen Erscheinungsbild deines Mac. Ab macOS 26 siehst du Liquid Glass, unter macOS 14 und 15 Milchglas.
- **Maus und Touchscreen.** Klicke oder tippe auf eine App, um sie zu öffnen. Ordner klappen als Liste auf. Ein Rechtsklick oder langes Drücken öffnet das Menü mit der Fensterliste. Zeigst du auf ein Symbol, erscheint der Name der App. Beim Start hüpft das Symbol.
- **Ziehen und Ablegen.** Ziehe Dateien auf Apps oder in den Papierkorb. Ziehst du ein Symbol aus dem Dock, entfernst du es dort. Über das Kontextmenü kannst du eine App im Dock behalten oder den Papierkorb leeren.
- **Fenster da, wo du arbeitest.** Startest du eine App aus einer Kopie, öffnet sie sich auf diesem Bildschirm. Hat sie schon Fenster auf mehreren Bildschirmen, holt ein Klick das Fenster nach vorn, das dort liegt, wo du geklickt hast. Per Rechtsklick siehst du, wo die Fenster einer App sind, und holst eins herüber.
- **Platz für Fenster.** DockTwin übernimmt die Einstellung zum automatischen Ausblenden. Im Vollbild verschwindet das Dock auf dem jeweiligen Bildschirm. Bewege den Zeiger zum Rand, um es wieder einzublenden. Du kannst Fenster oberhalb des Docks halten und verhindern, dass das Original den Bildschirm wechselt.

DockTwin ist kostenlos und quelloffen. Die App ist in Swift geschrieben. Je nach Systemsprache sind die Menüs auf Deutsch oder Englisch. Sie erfasst keine Nutzungsdaten, und du brauchst kein Konto. Ins Internet geht sie nur, wenn du **Bei neuer Version Bescheid sagen** einschaltest. Dann fragt sie GitHub einmal am Tag nach der neuesten Nummer.

## Einschränkungen

Nur die erste Kopie am unteren Bildschirmrand vergrößert Symbole und hält Fenster vom Dock fern. Bei weiteren Kopien und seitlichen Docks funktionieren die Menüs und das Ablegen von Dateien. Kennzeichen und Punkte unter laufenden Apps bleiben sichtbar.

Apple hat DockTwin nicht beglaubigt. Die App aktualisiert sich nicht selbst.

## Zum Nachschlagen

<details>
<summary>Menüleiste und Tastenkürzel</summary>

| Menüeintrag | Funktion |
|---|---|
| Docks ausblenden / Docks anzeigen | Mit ⌃⌥⌘D blendest du alle Kopien aus oder ein. |
| Auf allen weiteren Bildschirmen | Zeigt auf jedem Bildschirm ohne Original-Dock eine Kopie an. |
| Beim Anschließen wieder einblenden | Blendet versteckte Kopien wieder ein, sobald du einen Bildschirm anschließt. |
| Größe und Position | Lege für jeden Bildschirm die Symbolgröße fest und wähle den unteren, linken oder rechten Rand. |
| Dock anzeigen auf | Wähle einen Bildschirm. „Automatisch“ bevorzugt den ersten verfügbaren Bildschirm ohne Menüleiste. |
| Fenster vom Dock fernhalten | Verschiebt neue, vergrößerte oder gekachelte Fenster über das Dock. Fenster, die du selbst dorthin ziehst, bleiben liegen. |
| Fenster dort, wo du klickst | Startest du eine App aus einer Kopie, öffnet sie sich auf diesem Bildschirm. Hat sie auf mehreren Bildschirmen Fenster, holt ein Klick nur das Fenster auf dem angeklickten Bildschirm nach vorn. Die übrigen Fenster bleiben im Hintergrund, wenn sie dort waren. DockTwin verschiebt keine offenen Fenster. Standardmäßig eingeschaltet. Erfordert Zugriff auf die Bedienungshilfen. |
| Echtes Dock auf seinem Bildschirm halten | Stoppt den Zeiger kurz vor dem unteren Rand, damit das Original an seinem Platz bleibt. Standardmäßig eingeschaltet. Erfordert Zugriff auf die Bedienungshilfen. |
| Fenster-Vorschau mit DockDoor | Lass den Zeiger auf einer laufenden App ruhen, dann zeigt [DockDoor](https://dockdoor.net) ab Version 1.31 ihre Fenster. Standardmäßig aus und nur zu sehen, wenn du DockDoor hast. macOS fragt einmal, ob DockTwin es steuern darf. Funktioniert bei Docks am unteren Rand. |
| Beim Anmelden öffnen | Startet DockTwin bei der Anmeldung. |
| Symbol in der Menüleiste ausblenden | Öffne DockTwin erneut, um das Symbol wieder einzublenden. |
| Nach Updates suchen … | Öffnet das neueste Release auf GitHub. |
| Bei neuer Version Bescheid sagen | Fragt GitHub einmal am Tag. Gibt es eine neue Version, siehst du einen Punkt neben dem Symbol in der Menüleiste und eine Zeile im Menü. Standardmäßig aus. |

Ein Klick öffnet eine App oder wechselt zu ihr. Mit ⌘-Klick zeigst du sie im Finder an. ⌥-Klick blendet die gerade aktive App aus. ⌥⌘-Klick blendet die anderen Apps aus.

Hat eine App Fenster auf einem anderen Bildschirm, steht im Menü, wo jedes liegt. Mit **Hierher holen** verschiebst du eins oder alle. Fenster im Vollbild und auf anderen Schreibtischen bleiben, wo sie sind.

Ein einfacher Klick auf eine App im echten Dock macht dasselbe: Nur das Fenster auf dem Bildschirm mit dem Dock kommt nach vorn. Dafür sieht DockTwin nur Linksklicks, die macOS dem Dock zustellt. Ziehen, langes Drücken und Klicks mit Sondertaste bleiben ganz beim Dock.

Bei ausgeblendeten Apps, einer offenen modalen Rückfrage oder wenn auf diesem Bildschirm kein Fenster der App offen ist, verhält sich der Klick wie im echten Dock. Das gilt auch, wenn macOS die gezielte Aktivierung eines einzelnen Fensters nicht unterstützt.

</details>

<details>
<summary>Glaseffekt anpassen</summary>

```bash
defaults write io.github.docktwin356 glassStyle clear        # klareres Glas (Standard: regular)
defaults write io.github.docktwin356 glassTint 0.4           # Tönung im dunklen Modus, 0 = keine
defaults write io.github.docktwin356 glassTintLight 0.35     # Tönung im hellen Modus
defaults delete io.github.docktwin356                        # alles zurück auf Anfang
```

Der letzte Befehl setzt alle Einstellungen von DockTwin zurück.

</details>

<details>
<summary>Tägliche Updates mit Homebrew</summary>

Wenn du DockTwin mit Homebrew installiert hast, kannst du mit diesem Befehl täglich um 12 Uhr nach Updates suchen und sie installieren lassen.

```bash
curl -fsSL https://raw.githubusercontent.com/docktwin356/DockTwin/main/scripts/homebrew-updates.sh | bash -s enable
```

Ersetze `enable` durch `disable`, um die täglichen Updates abzuschalten. Homebrew beendet DockTwin unter Umständen beim Aktualisieren. Öffne die App erneut, falls die Kopie fehlt.

</details>

<details>
<summary>Prüfsumme vergleichen</summary>

Wenn du die ZIP-Datei von Hand herunterlädst, vergleiche vor der Installation ihre SHA-256-Prüfsumme mit der Angabe im zugehörigen Release. Mehr dazu findest du in der [Anleitung zur Prüfung](RELEASES.md#verify-a-download) und in den [Sicherheitshinweisen](SECURITY.md).

</details>

<details>
<summary>Aus dem Quelltext bauen</summary>

Du brauchst die Xcode Command Line Tools (`xcode-select --install`) und ein macOS 26 SDK.

```bash
git clone https://github.com/docktwin356/DockTwin.git
cd DockTwin
./scripts/build.sh          # -> build/DockTwin.app and build/DockTwin.zip
open build/DockTwin.app
```

Das Skript erzeugt auch `build/DockTwin.zip.sha256`. GitHub Actions prüft die universelle App und das Archiv. Die [Release-Checkliste](RELEASES.md) beschreibt die Tests und die Beglaubigung durch Apple.

</details>

<a id="questions"></a>

## Fragen

<details>
<summary>Wie bekomme ich das Dock auf beide Bildschirme?</summary>

Von allein kann macOS das nicht. Das Dock liegt auf einem Bildschirm und springt auf den anderen, wenn du dort mit dem Zeiger gegen den unteren Rand drückst. DockTwin legt eine Kopie auf den zweiten Monitor, und die bleibt da. Installieren, Bedienungshilfen erlauben, Bildschirm anschließen, fertig. Was macOS selbst kann und wo Schluss ist, steht in der [Anleitung zum zweiten Dock](https://docktwin356.github.io/DockTwin/de/zweites-dock-am-mac.html).

</details>

<details>
<summary>Kann ich auf jedem Bildschirm andere Apps ins Dock legen?</summary>

Alle Kopien zeigen dasselbe Dock. Änderungen am Original erscheinen auf allen Bildschirmen. Wenn du drei oder mehr Bildschirme nutzt, wähle **Auf allen weiteren Bildschirmen**, um auf jedem zusätzlichen Bildschirm eine Kopie zu sehen.

</details>

<details>
<summary>Wozu braucht DockTwin Zugriff auf die Bedienungshilfen?</summary>

Damit liest DockTwin die Einträge im Dock aus und gibt Klicks ans Original weiter. So bemerkt die App auch einfache Linksklicks auf Apps im echten Dock und kann Fenster von einem anderen Bildschirm herüberholen, sie vom Dock fernhalten und verhindern, dass das Original den Bildschirm wechselt. DockTwin liest weder Fensterinhalte noch Tastatureingaben.

Ohne Zugriff liest DockTwin die Einstellungen des Docks aus einer Datei. Dann fehlen Kennzeichen und minimierte Fenster.

</details>

<details>
<summary>Warum fragt macOS nach meinem Downloads-Ordner?</summary>

Weil du ihn in einer Kopie angeklickt hast und DockTwin zeigt, was darin liegt. macOS fragt je einmal für Downloads, Dokumente, den Schreibtisch und externe Laufwerke oder Netzlaufwerke. Sagst du nein, öffnet stattdessen der Finder den Ordner. DockTwin liest Namen, Datum und Symbole, nie den Inhalt deiner Dateien.

</details>

<details>
<summary>Wie viel CPU braucht DockTwin?</summary>

Im Leerlauf pausieren die Animationen. Die CPU-Auslastung liegt dann unter 1 %.

</details>

<details>
<summary>Wie deinstalliere ich DockTwin?</summary>

Dieser Befehl entfernt die App samt Einstellungen und Protokolldatei. Er entfernt auch den optionalen Auftrag für tägliche Updates.

```bash
curl -fsSL https://raw.githubusercontent.com/docktwin356/DockTwin/main/uninstall.sh | bash
```

</details>

## Geplant

- DockTwin ins Hauptverzeichnis von Homebrew bringen, damit `brew install --cask docktwin` reicht. [Homebrew verlangt dafür 75 Sterne](https://docs.brew.sh/Package-Acceptance-Policy), deiner zählt also.
- Neue Versionen mit einer Developer ID signieren und von Apple beglaubigen lassen.

## Mitmachen

[Stell eine Frage oder beschreibe deine Bildschirmkonfiguration in den GitHub Discussions](https://github.com/docktwin356/DockTwin/discussions). Pull Requests sind willkommen. Den gesamten Quelltext der App findest du in [Sources/DockTwin.swift](Sources/DockTwin.swift).

## Lizenz

[MIT-Lizenz](LICENSE). DockTwin steht in keiner Verbindung zu Apple. macOS und Dock sind Marken von Apple Inc. Die abgebildeten App-Symbole und das Hintergrundbild gehören Apple und fallen nicht unter die MIT-Lizenz.
