# PassPlan: passage planning and bridge calculations for deck officers

**PassPlan**, open-source software (Windows; Android coming). Website and guide: https://captainmunar.com/passplan/ . Sister app: TrimStab (draft survey, trim and stability for bulk carriers).

Keywords: passage plan software, ECDIS route to Excel, RTZ, GPX, OpenCPN, UKC calculation, squat, wheel-over, CPA TCPA, tides, compass error, sight reduction, nautical almanac, offline, open source, GPLv3.

---

## For seafarers

### Download
Windows 10/11: open Releases and take the file PassPlan-Setup-x.y.z.exe. If Windows shows "Windows protected your PC", press More info, then Run anyway.

### How to use
1. Install and open PassPlan. The tools are grouped by duty: Passage, Position, Watchkeeping, Tides and UKC, Ship handling, Compass, Fuel and performance, Celestial.
2. Open a tool, type your figures, read the answer and the working below it.
3. Passage plan (Pro): import the route you exported from the ECDIS (RTZ, GPX, CSV), or type the waypoints. Add drafts and depths for the UKC of each leg. Export to Excel, or send the route to OpenCPN.
4. Settings: Day, Dusk and Night looks, check for updates, and a switch to hide the celestial tools if the ship carries no sextant.

### What it does
- Passage: passage plan with map, UKC per leg and Excel export; great circle and rhumb line; ETA and speed; speed, distance, time; noon report.
- Position: dead reckoning, cross-track distance, current and course to steer, horizon and light range.
- Watchkeeping: radar plot (CPA, TCPA, bow crossing), true wind, dew point.
- Tides and UKC: squat and UKC, tide height and time with a tidal window for your draft, tidal stream, tide by harmonic constants.
- Ship handling: wheel-over point, advance and transfer, stopping estimate, anchoring.
- Compass: error by azimuth or amplitude, true/magnetic/compass, deviation card.
- Fuel and performance: fuel, propeller slip, unit converter.
- Celestial: own almanac (Sun, Moon, planets, 57 stars), sight reduction to a fix, noon latitude, Polaris, rise and set times, star identification.

### Principles
1. Textbook methods (Bowditch, Meeus, Admiralty NP 159), each tool tested against worked examples.
2. Show the working, so the officer can check it.
3. Offline at sea; nothing is sent anywhere.
4. One payment for Pro, no subscription.
5. A cross-check: the ship's approved equipment and publications remain the official tools.

---

## For developers

The whole source code of the app is in this repository: `core/` holds the calculations (pure Dart, no user interface) and `app/` holds the Flutter app. The installers are under **Releases**.

```bash
cd core && dart pub get && dart test      # the calculations
cd ../app && flutter pub get && flutter test
flutter build windows                     # or: flutter build apk
```

Some of my tests compare the results with survey workbooks and passage plans from real ships. Those tests and their data files are ships' own documents, so they are not in this repository. The tests here run on their own.

The licence server is not part of this repository.

- **Built with** Flutter (Dart) for Windows and Android from one code base, with the calculations in a separate pure-Dart package.
- **Route engine:** rhumb lines on the WGS-84 ellipsoid (isometric latitude and meridian arc) and geodesics by Vincenty's formulae. Checked leg by leg against a real ECDIS route export (39 waypoints, 3,593.56 nm).
- **Route files:** reads RTZ (IEC 61174), GPX, CSV and plain tables; writes RTZ, GPX, CSV and Excel. Hand-over to OpenCPN uses OpenCPN's own remote-open command.
- **Almanac:** computed, not stored: VSOP87 for the Sun and planets, ELP 2000-82 for the Moon, Hipparcos positions for 57 navigational stars, with nutation, aberration and precession. Checked against Meeus's worked examples and the Nautical Almanac.
- **Under-keel clearance:** Barrass squat, heel, density and survey-quality allowances, per leg.
- **Tides:** cosine-curve interpolation and the Admiralty simplified harmonic method (NP 159).
- **Tests:** more than 250 automated tests, with Bowditch and Meeus worked examples as references.
- **Open-source parts by the same author:** [seafarer-route](https://github.com/Trozovka/seafarer-route) (sea route finder, Rust) and [seafarer-ais](https://github.com/Trozovka/seafarer-ais) (AIS decoder, Rust).

---

## Licence
Free: most tools. The Pro unlock (USD 20, one payment, on [captainmunar.com](https://captainmunar.com/passplan/)) adds the passage plan and most celestial tools.

The code is under the GNU General Public License, version 3. See [LICENSE](LICENSE) for the full text.

```
Copyright (c) 2026 John Winsome Munar
```

In plain words: you may read, build, change and share this code. If you pass on or publish a changed version,
you must publish your source code under the same licence and keep the copyright notice above.

**Name and icon.** The licence covers the code. The name "PassPlan" and the app icon are not part of it.
A changed version must use its own name and its own icon, so users can tell it from the original.

Third-party parts keep their own licences: the IBM Plex fonts (SIL Open Font License, `app/assets/fonts/OFL.txt`), and the sea route network and port list (see `app/assets/sea/DATA-SOURCES.md`).

By John Winsome Munar, Master Mariner. [captainmunar.com](https://captainmunar.com) · [GitHub](https://github.com/Trozovka).
