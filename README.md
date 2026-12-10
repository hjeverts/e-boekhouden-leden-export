# E-Boekhouden Ledenexport

Desktop-app om snel een leden- of donateurlijst (export vanuit e-Boekhouden) uit te
draaien als PDF, CSV of ODS.

- Laadt een ledenlijst-export (.xlsx) uit de ledenadministratie — zowel een export met
  een echte Excel-tabel als een "kale" e-Boekhouden-export zonder tabelopmaak, waarbij
  de app zelf de header-rij (met "Lidnummer" en "Naam") opzoekt tussen eventuele
  titel-/datumregels erboven.
- Splitst de "Naam"-kolom automatisch in **Voornaam** en **Achternaam**, met correcte
  afhandeling van tussenvoegsels (bv. "Piet van Voorbeeld" → voornaam "Piet",
  achternaam "Voorbeeld, van") en gekoppelde achternamen (bv. "Anna Bakker-Jansen" blijft
  één achternaam, wordt niet op het streepje gesplitst).
- Toont alle rijen in een tabel, gesorteerd op achternaam en daarna voornaam (tussenvoegsels
  tellen niet mee voor de sortering, zoals gebruikelijk in het Nederlands: "van Voorbeeld"
  sorteert onder de V). Boven elke kolom staat een selectievakje dat bepaalt of die kolom
  wordt meegenomen in de export.
- Dropdown om te filteren: alle personen, alleen leden of alleen donateurs. De grens
  tussen lid en donateur is instelbaar via een invulveld ("Donateur vanaf lidnummer",
  standaard **10000**) — lidnummers eronder tellen als lid, erboven (of gelijk) als
  donateur.
- Export naar PDF, CSV (`;`-gescheiden) of ODS (OpenDocument Spreadsheet).
- Gebouwd met [Avalonia UI](https://avaloniaui.net/) (.NET), compileert naar een
  losstaande executable voor zowel Windows als Linux (getest op Ubuntu; werkt ook op
  Debian en CachyOS/Arch, mits de gebruikelijke grafische libraries aanwezig zijn).

## Vereisten

- [.NET SDK 11](https://dotnet.microsoft.com/download) (of nieuwer) om te bouwen.
- Op Linux: een grafische sessie (X11 of Wayland via XWayland) om de app te draaien.

## Project openen / bouwen

```bash
dotnet build
```

## Draaien tijdens ontwikkeling

```bash
dotnet run --project src/EBoekhouden.Ledenexport
```

## Gebruik

1. Klik op **Bestand openen…** en kies de ledenlijst-export (.xlsx).
2. Kies bij **Weergave** of je alle personen, alleen leden, of alleen donateurs wilt zien.
3. Pas zo nodig **Donateur vanaf lidnummer** aan (standaard 10000) — dit bepaalt
   direct de leden/donateurs-telling in de statusbalk en wat de filter hierboven laat zien.
4. Vink boven de gewenste kolommen het selectievakje aan/uit (**Alles aan**/**Alles uit**
   zetten in één keer alle kolommen aan of uit).
5. Klik op **CSV**, **PDF** of **ODS** en kies waar het bestand opgeslagen moet worden.

De export bevat alleen de aangevinkte kolommen, voor de rijen die bij de gekozen
weergave (alle/leden/donateurs) horen.

## Downloaden

Op de [releases-pagina](https://github.com/hjeverts/e-boekhouden-leden-export/releases) staat bij
elke versie een los programmabestand voor Windows (`EBoekhoudenLedenexport-v<versie>-win-x64.exe`)
en Linux (`EBoekhoudenLedenexport-v<versie>-linux-x64`). Ze zijn self-contained: er hoeft geen
.NET geïnstalleerd te zijn, en er hoort niets naast (het PDF-lettertype zit in het programma).

- **Windows**: downloaden en starten. Windows kan waarschuwen dat de uitgever onbekend is: kies
  *Meer informatie* → *Toch uitvoeren*.
- **Linux**: `chmod +x EBoekhoudenLedenexport-v<versie>-linux-x64` en starten, of installeren met
  menu-item en icoon (zie hieronder).

Bij elke release staat `SHA256SUMS`. Zet dat bestand in dezelfde map als je download en controleer
zo dat de download compleet en ongewijzigd is:

```bash
sha256sum -c SHA256SUMS --ignore-missing
```

## Installeren op Linux (CachyOS, Arch, Debian, Ubuntu, …)

`scripts/install-linux.sh` installeert de app voor de huidige gebruiker (zonder root): het
programma als `~/.local/bin/eboekhouden-ledenexport`, een menu-item en het icoon. Daarna vinden
app-launchers (rofi, wofi, fuzzel, walker, het startmenu van KDE/GNOME/XFCE) de app als
"E-Boekhouden Ledenexport", en start `eboekhouden-ledenexport` hem vanuit de terminal.

```bash
scripts/install-linux.sh                                            # bouwen en installeren (.NET SDK 11 nodig)
scripts/install-linux.sh EBoekhoudenLedenexport-v1.4.0-linux-x64    # een gedownloade release installeren
scripts/install-linux.sh --scale=1.5                                # met eigen schaalfactor (zie hieronder)
scripts/install-linux.sh --uninstall                                # weer verwijderen
```

Opnieuw uitvoeren werkt de installatie bij. Zonder bestand bouwt het script zelf, voor de
processor van de machine (x64 of ARM64).

Op Linux zijn voor de GUI de gebruikelijke desktop-libraries nodig (fontconfig, X11 of
Wayland/XWayland); die staan standaard op elke installatie met een desktopomgeving.

**Hyprland met fractional scaling**: gebruik je `xwayland { force_zero_scaling = true }`, dan
tekent de app (via XWayland) zonder schaling en is alles klein. Geef dan dezelfde schaalfactor als
je monitor mee, bv. `scripts/install-linux.sh --scale=1.5`; het menu-item start de app dan met
`AVALONIA_GLOBAL_SCALE_FACTOR=1.5`.

## Een release maken

`scripts/release.sh` bouwt een nieuwe versie voor Windows en Linux (self-contained, één bestand
per platform) en publiceert die als release op GitHub, met release notes en `SHA256SUMS`:

```bash
scripts/release.sh 1.4.0 --dry-run      # alleen bouwen en verpakken in publish/release/, niets publiceren
scripts/release.sh 1.4.0                # release v1.4.0 maken en publiceren
scripts/release.sh 1.4.0 notities.md    # met eigen release notes uit een bestand
```

Het script controleert eerst of alles klaar is (geen openstaande wijzigingen, op `main`, gelijk
met GitHub, tag bestaat nog niet, `gh` ingelogd). Daarna:

1. **Release notes**: zonder bestand stelt het script een concept op uit de commitberichten sinds
   de vorige release en opent dat in `$VISUAL`/`$EDITOR` om af te maken. Een sectie *Downloads*
   (bestandsnamen, hoe te starten, controle met `SHA256SUMS`) komt er altijd onder.
2. Zet `<Version>` in het projectbestand op de nieuwe versie en commit dat.
3. Bouwt voor `win-x64` en `linux-x64` en controleert dat er niets naast het programma nodig is.
4. Vraagt om bevestiging, pusht `main` en maakt de release `v<versie>` aan met de bestanden.

Nodig: de .NET SDK 11 en de [GitHub CLI](https://cli.github.com/) (`gh auth login`). Met `-y`
vraagt het script niets en opent het geen editor.

## Zelf bouwen voor uitlevering

Handmatig hetzelfde bouwen als een release (vervang `<rid>` door `win-x64`, `linux-x64` of
`linux-arm64`):

```bash
dotnet publish src/EBoekhouden.Ledenexport -c Release -r <rid> \
  --self-contained true -p:PublishSingleFile=true \
  -p:IncludeNativeLibrariesForSelfExtract=true -p:EnableCompressionInSingleFile=true \
  -p:DebugType=none -o publish/<rid>
```

Voor de snelste opstarttijd op de machine waar je ook bouwt (bv. CachyOS) kun je
`-p:PublishReadyToRun=true` toevoegen: de code wordt dan vooraf naar native code gecompileerd.
Dat werkt alleen voor hetzelfde platform als waarop je bouwt.

## Projectstructuur

```
src/EBoekhouden.Ledenexport/
  Assets/        Icoon (svg/png/ico) en het PDF-lettertype Lato (Assets/Fonts, met OFL-licentie)
  Models/        Member-model (incl. lid/donateur-indeling) en de voornaam/achternaam-splitser
  Services/      Inlezen van de .xlsx-export (met of zonder Excel-tabel, header-detectie)
  Services/Export/  CSV-, PDF- en ODS-exporters
  ViewModels/    Kolomselectie, filter, donateurgrens en gridstate (MVVM)
  Views/         Het hoofdvenster (grid + toolbar)
scripts/         release.sh (release bouwen en publiceren) en install-linux.sh (installeren op Linux)
data/            Lokale map voor je eigen ledenlijst-export (genegeerd door git, zie hieronder)
```

## Ledenlijst-bestand en privacy

De map `data/` staat in `.gitignore` en wordt nooit gecommit: een ledenlijst-export
bevat persoonsgegevens (naam, adres, e-mail, IBAN, …) en hoort niet in git terecht te
komen, ook niet in een private repository. Zet je eigen export daar lokaal neer (of
kies 'm via **Bestand openen…** ergens anders vandaan) — git negeert de map volledig.

## Licentie

Dit project is MIT-gelicentieerd, zie [LICENSE](LICENSE).

Let op: de PDF-export gebruikt [QuestPDF](https://www.questpdf.com/), dat niet onder
een standaard open-sourcelicentie valt maar onder de QuestPDF Community License —
gratis voor individuen en organisaties met een jaaromzet onder $1M, met een aparte
betaalde licentie daarboven. Dit raakt niet de MIT-licentie van deze app zelf, maar is
relevant als je deze app zelf bouwt/gebruikt binnen een grotere organisatie.

Het lettertype in de PDF's is [Lato](https://www.latofonts.com/), onder de SIL Open Font
License 1.1 (zie `src/EBoekhouden.Ledenexport/Assets/Fonts/OFL.txt`).
