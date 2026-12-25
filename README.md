# PassPlan: passage planning and bridge calculations for deck officers

**PassPlan**, Windows software for deck officers. Website and guide: https://captainmunar.com/passplan/ . Sister app: TrimStab (draft survey, trim and stability for bulk carriers).

This repository is the download page: the installers are under **Releases**.

**Newest version: 1.12.1** (December 2026).

By John Winsome Munar, Master Mariner. [captainmunar.com](https://captainmunar.com) · [GitHub](https://github.com/Trozovka).

Keywords: passage plan software, ECDIS route to Excel, RTZ, GPX, OpenCPN, UKC calculation, squat, wheel-over, CPA TCPA, tides, compass error, sight reduction, nautical almanac, ECA, emission control area, PSSA, fuel changeover, deviation card, offline.

---

## For seafarers

### Download and install
Windows 10/11: open **Releases** and take `PassPlan-Setup-1.12.1.exe`. If Windows shows "Windows protected your PC", press More info, then Run anyway.

Install it over your old version. Your plans, settings and Pro stay; nothing to enter again. The file `SHA256.txt` next to the installer lets you check the download.

Questions: hello@captainmunar.com

### How to use
1. Install and open PassPlan. The tools are grouped by duty: Passage, Position, Watchkeeping, Tides and UKC, Ship handling, Compass, Fuel and performance, Celestial.
2. Open a tool, type your figures, read the answer and the working below it.
3. Passage plan (Pro): import the route you exported from the ECDIS (RTZ, GPX, CSV), or type the waypoints. Add drafts and depths for the UKC of each leg. Export to Excel, or send the route to OpenCPN.
4. Settings: Day and Night screens, check for updates, and a switch to hide the celestial tools if the ship carries no sextant.

### What it does
- Passage: passage plan with map, UKC per leg and Excel export; ECA, PSSA and special areas with the fuel rules along the route and the fuel changeover; great circle and rhumb line; ETA and speed; speed, distance, time; noon report.
- Position: dead reckoning, cross-track distance, current and course to steer, horizon and light range.
- Watchkeeping: radar plot (CPA, TCPA, bow crossing), true wind, dew point.
- Tides and UKC: squat and UKC, tide height and time with a tidal window for your draft, tidal stream, tide by harmonic constants.
- Ship handling: wheel-over point, advance and transfer, stopping estimate, anchoring.
- Compass: error by azimuth or amplitude, true/magnetic/compass, deviation card on screen with a "Course to steer" working; the card printed on one A4 page (Pro).
- Fuel and performance: fuel, propeller slip, unit converter.
- Celestial: own almanac (Sun, Moon, planets, 57 stars), sight reduction to a fix, noon latitude, Polaris, rise and set times, star identification.
- Printed records: Save as PDF or Print on compass error, sights and fix, noon latitude and Polaris.

Free: most tools. Pro adds the passage plan, the ECA, PSSA and special areas tool and most celestial tools.

### Principles
1. Textbook methods (Bowditch, Meeus, Admiralty NP 159), each tool tested against worked examples.
2. Show the working, so the officer can check it.
3. Offline at sea. No ship data, route or position is sent anywhere. When online, PassPlan makes only the daily licence check (see New in 1.7.0) and, once a day, asks whether a newer version is available (see New in 1.9.1; switch in Settings), and with Pro fetches newer area data (see New in 1.10.0).
4. One payment for Pro, no subscription.
5. A cross-check: the ship's approved equipment and publications remain the official tools.

### New in 1.12.1
- **Mediterranean ECA with its own limits.** Cape Trafalgar to Cape Spartel in the west, the Dardanelles in the east. Three coast areas left out before are now inside.
- **Port to port distance keeps off land** where the lanes allow it. A leg still over land is named.
- Reverse keeps each leg's type, speed and cross-track limit. Great circle with a limiting latitude follows the composite track. True, magnetic, compass waits for both Variation and Deviation.

### New in 1.12.0
- **Maps: islands are now drawn.** Jamaica, Cuba, Hispaniola, Puerto Rico, Sicily, Crete, Gotland, Great Britain, Japan and the others were missing from the maps of earlier versions. The shade of an ECA or special area lies on the sea only.
- **Printing the deviation card (Print and Save as PDF) is now part of Pro.** The card on screen, with the course to steer, stays free.
- Sight reduction plot: the names of the bodies and "Fix" no longer lie over each other.

### New in 1.10.0
- **ECA, PSSA and special areas (Pro).** Emission control areas, PSSAs and MARPOL special areas on a map, with a page for each area and links to the official pages. At a position you read the fuel answer: VLSFO OK, 0.10% fuel, Distillate 0.10% only, or Ask agent. Route: where your route enters and leaves each area, the fuel changeover with its distance from departure, a second route to compare, and the rules of the plan's ports. Rules that come later show their date.
- **Check for area updates.** A copy of the area data is inside the program, so the tool works offline. With internet, the button brings newer data from the website; with Pro it also looks once a day at start. Confirm the latest rules with your agent before arrival.
- **Deviation card.** Type the deviations from the swing. PassPlan shows the card on screen and, with Pro since 1.12.0, prints it on one A4 page: table every 15 degrees, position of correctors, call sign, flag, standard or steering compass, and signature boxes for the compass adjuster and the Master. A "Course to steer" working is on screen.
- **Printed records.** Save as PDF or Print on compass error, sight reduction and fix, noon latitude and Latitude by Polaris: half an A4 page each, two to a sheet, with signature lines.
- **Compass error.** A warning on a gyro error over 3 degrees or a deviation over 10 degrees.
- **Zone time:** E and W buttons beside the longitude. **ETA:** arrival and departure marked LT; Now gives the port's local time.
- **Dates** read "22 Feb 2027 0746 UTC" everywhere.
- Tool icons, date and value boxes are easier to read by day and at night.

### New in 1.9.1
- **New version notice.** Once a day at start, PassPlan looks whether a newer version is out and tells you in one line. With no internet it stays quiet. It sends nothing but the question. You can switch it off in Settings.
- **Move Pro when the old computer is lost.** Type your key on the new computer. If the key is still on another computer, PassPlan offers to move it and sends a 6-digit code to the email address you bought with. Type the code and Pro moves. The code is good for 24 hours. Not in your inbox? Look under Updates, Promotions or Spam. With the old computer at hand, Settings, Licence, Move to another computer still works without any code.
- **Computer clock set back.** If the computer's date is set back more than 48 hours, Pro pauses with a plain message. Set the date right and start again; if the date is right, go online once and PassPlan puts it right by itself.

No calculation was changed.

### New in 1.9.0
- **Port codes (UN/LOCODE).** Find a port by name, country or code, from the World Port Index list inside the program. You can also add the official UN/LOCODE list from a file you download yourself.
- **AIS destination.** Pick the last port and the next port. PassPlan writes the destination line for the AIS, for example `SG KEP>NL RTM`, at most 20 characters, as IMO SN.1/Circ.244/Rev.1 recommends.
- **Stops in Port to port.** Add ports between the two ends. Each leg and the total distance are shown.
- **My port notes.** Your own notes for each port (berth, pilot, agent, VHF, remarks). They stay on your computer and go into Backup everything.
- **Interpolation in a table, two ways in.** Four corner values give the value between them; a point outside the table is marked.
- **Also new since 1.7.0:** a new look, Sun along the plan, weather tables, apparent wind with its triangle, GPX export, Backup everything and Restore.
- New program icon.

### New in 1.7.0
- **One computer per key.** To move Pro to a new computer, enter your key on the new computer; PassPlan asks before it moves it. You can do this yourself up to 3 times in 12 months, at least 30 days apart. "Move to another computer" on the old computer (Settings, Licence) still works. Keys bought before this version keep their two computers.
- **12 months offline.** Pro works without internet for 12 months. From 60 days before the end, Settings, Licence shows a quiet reminder to go online once.
- **Lost your key?** A line under the key box opens the website page that sends your key again by email.
- **Printouts carry the licence number, no name.** The Excel passage plan shows the program, version and licence number only. No name and no email.
- When online, PassPlan checks once a day that the licence is still active. It sends only the key and a scrambled code made from the computer's ID. It never stops your work.

No calculation was changed.

---

## Source code and licence

The source code of PassPlan **up to version 1.6.1** is in this repository (the `app/`, `core/` and `installer/` folders and their history) under the GNU General Public License, version 3. That stays so: you may still read, build, change and share that code under the GPLv3. A changed version must use its own name and its own icon. The name "PassPlan" and the app icon are not part of the licence.

**From version 1.7.0, PassPlan is not open source.** The installers are free to download; the Pro unlock is sold on [captainmunar.com](https://captainmunar.com/passplan/). The folders here are the 1.6.1 source, not the source of the newest installer.

```
Copyright (c) 2026 John Winsome Munar
```

Third-party parts keep their own licences: the IBM Plex fonts (SIL Open Font License); the sea lane network from Eurostat SeaRoute (EUPL-1.2), the coastline from Natural Earth and the port list from the NGA World Port Index (both public domain), each described in `app/assets/sea/DATA-SOURCES.md` and shipped inside the program with the EUPL text; and the open-source packages listed inside the program (Settings, About, View licenses). The sea route engine and its data converter are open source: [seafarer-route](https://github.com/Trozovka/seafarer-route).
