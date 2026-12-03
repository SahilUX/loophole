# Loophole redesign, 2026

Status: proposed for Sahil's review, 3 December 2026.

This brings Loophole into Sahil's brand, direction H, the same system as sahilsaleem.com. Loophole's accent is amber. It keeps every screen and interaction the app has today, and changes how they look.

**No app code changes and no build start until Sahil agrees this design and says go.** Agreeing this document is not a go. This PR holds the proposal, a clickable prototype at [prototype/index.html](prototype/index.html), and a PNG of each screen in [prototype/screens](prototype/screens). It changes no app behaviour, builds nothing and uploads nothing.

Open the prototype on a phone. Use the Index button to jump to any screen. The controls at the top switch iPhone and Android, light and dark, and the card style. Every decision below is labelled on the screen it affects (D1, D2 and so on). Tap a label to read it.

## What this is based on, and how sure

I read the app's source (`app/lib`, `app/android`, `app/ios`, `app/pubspec.yaml`) and the README. I did not run the app: the machine had no Flutter SDK, and the README says this version has not run on a phone or a ring yet. So:

- The "current" column below comes from reading code, not from a screenshot of a running app. Compare the approved design with screenshots of the real build before implementing.
- The prototype is drawn in a browser with invented data. It proves nothing about Bluetooth, the real screens, a night of sleep, or how Archivo renders in Flutter. Anything that needs a ring or a phone stays untested until someone runs it on a device.
- The recovery score and sleep estimate are experimental and unvalidated. The redesign keeps that said on the screen. It adds no claim about what the ring does.

## Current app

Flutter, one codebase for Android 12 or newer (`minSdk 31`) and iOS 15 or newer. The iOS target family is iPhone and iPad (`TARGETED_DEVICE_FAMILY = "1,2"`). The app is dark only (`ThemeMode.dark`), uses Material 3 widgets on both platforms, and keeps a colour per metric (heart red, HRV teal, temperature orange, sleep purple, steps green) with a red, yellow and green recovery score.

| Screen | Source | What it does today |
| --- | --- | --- |
| Pairing | `screens/pair_screen.dart` | Intro text, a scan for rings sorted by signal strength, a "Use this ring" button on each row, "Scan again", a message if Bluetooth permission is refused or the scan fails. |
| Shell | `screens/shell.dart` | Four tabs: Today, Sleep, Trends, Ring. |
| Today | `screens/today_screen.dart` | Greeting and link chip (Connected, Connecting, Searching, No ring), the app's own error message, a recovery orb that opens Sleep, three small stats, a "learning your baseline" bar for the first three nights, four tiles (heart rate, HRV, skin temperature, steps) that open the day page, a live heart rate dial with Measure and Stop, a battery ring that opens a sheet, Breathwork and Sync buttons, pull to refresh, "Last reading". |
| Day page | `screens/day_screen.dart` | A full page for one day: sleep estimate, heart rate, HRV, skin temperature and steps charts, arrows to move between days. |
| Battery sheet | `ui/battery_sheet.dart` | Already a bottom sheet: estimate, current draw or charge current, voltage, battery temperature, cell capacity. |
| Breathe | `screens/breathe_screen.dart` | A full page: an 11 second breathing circle, live heart rate, 1, 3 or 5 minutes, Start and End session, the last session's heart rate change. |
| Sleep | `screens/sleep_screen.dart` | Night picker with arrows, time asleep, a still and restless timeline, lowest heart rate, HRV, skin temperature and restlessness against "usual", two overnight charts, a bar chart of recent nights that picks a night when tapped, a footnote. An empty state with four steps. |
| Trends | `screens/trends_screen.dart` | 7 d and 30 d switch, charts for lowest heart rate, HRV, skin temperature, sleep, steps and time wearing the ring, and a sentence when there are no nights yet. |
| Ring | `screens/ring_screen.dart` | Ring identity, link chip, firmware, battery ring, battery mode (Turbo, Chill, Critical), switches for SpO2, Health Connect and background running (the last two Android only), the ring activity log page (Simple or All), export, Android widget, Sync now, Licences, Use a different ring (with a confirm), and a privacy line. |
| Android widget | `RingWidgetProvider`, `res/xml/ring_widget_info.xml` | A 4 by 2 home screen widget, drawn by the app as a picture. iPhone has none. |

The redesign changes none of this behaviour. Where a screen moves into a drawer, the same content and the same actions move with it.

## Brand for Loophole

### Accent: amber

Loophole's accent is **amber `#FFB000`**. The approved Loophole icon already carries it: a black tile, a white open ring and one amber dot. The app takes that dot and makes it the one accent for fills, selected states, the main button and the highlighted mark on a chart. Black text goes on amber (10.31:1). Amber is never text on white (1.83:1).

Why not another colour? Lime and pink are the brand's "status" and "authorship" colours elsewhere. Cobalt carries the family's links. Only amber is already in the icon. It is also warm against the black tile, which suits a ring you wear. Meterkat and the Blip CLI also use amber. Loophole's tile is black, so the three icons stay apart. This is decision D1.

### Colours and the job of each

| Colour | Hex | Job in Loophole |
| --- | --- | --- |
| White | `#FFFFFF` | Light ground. Pure white, never cream or off-white. |
| Black | `#111111` | Dark ground, light-mode text, chart lines. |
| Amber | `#FFB000` | The accent: primary stat block, main button, selected state, tab indicator, highlighted chart mark. |
| Lime | `#C6E33A` | The "Connected" chip only. Black text on it. |
| Cobalt | `#1F35C9` | Links and focus on white. On black the focus ring is lime. Also the review labels (D1, D2 ...) in the prototype. |
| Pink | `#FF2E88` | The ring and the "made by Sahil" stamp in About only. Never a warning colour. |

Neutral greys support readability: secondary text `#555555` on white and `#BDBDBD` on black, and a quiet fill `#F0F0F0` or `#1E1E1E` used only if D2 picks filled blocks. The error colour is `#C8102E` on white and `#FF6B7D` on black, always with an icon and words. Meaning never rests on colour alone.

| Pair | Ratio | Decision |
| --- | --- | --- |
| Black on white | 18.88:1 | Body and display text |
| Black on amber | 10.31:1 | Buttons, hero block, tab pill, tag |
| White on amber | 1.83:1 | Rejected |
| Amber on black | 10.31:1 | Amber marks and the selected tab icon in dark mode |
| Amber on white | 1.83:1 | Never text. Fills only, with black on top |
| `#555555` on white | 7.46:1 | Secondary text |
| `#555555` on `#F0F0F0` | 6.54:1 | Secondary text on a filled block |
| `#BDBDBD` on black | 10.05:1 | Secondary text in dark mode |
| `#BDBDBD` on `#1E1E1E` | 8.87:1 | Secondary text on a filled block, dark |
| Black on lime | 12.99:1 | Connected chip |
| Cobalt on white | 8.71:1 | Links on white |
| `#C8102E` on white | 5.88:1 | Error text, light |
| `#FF6B7D` on black | 6.88:1 | Error text, dark |
| Pink on white | 3.50:1 | Decorative ring only, never small text |

These are WCAG relative-luminance ratios for solid colours. They do not cover photographs, translucent layers, disabled states or system tinting, and the table is not a full audit. Aim for 4.5:1 on all meaningful text and 3:1 on chart marks and control edges, and measure the final pairs when built. Amber on white fails the 3:1 mark, so chart lines are ink and amber is the highlight on top of them.

### Type

- **Archivo 900 at width 62%** for headings and the big numbers (recovery, heart rate, steps). Set the font's width axis. Never stretch a regular font.
- **Archivo regular** for everything you read.
- **Gochi Hand** for one small handwritten note on a few empty and first-run screens. Never on a reading, a chart or an error.
- The app has no internet permission in a release build, so the fonts must be bundled as files in the app, with their licences added to the Licences list. No runtime download. Archivo and Gochi Hand are both open fonts (SIL OFL), which I have not rechecked against the files that would be bundled.

| Role | Size |
| --- | --- |
| Screen heading, Archivo 900 / 62 | 36 |
| Section heading, same face | 26 |
| Big number, same face | 34 (92 for the one hero number) |
| Row title, Archivo 700 | 17 |
| Body | 17 |
| Meta | 14 |
| Hand note | 21 |

Sizes are sp and follow the phone's text setting. At the largest sizes stack labels and let blocks grow. The small monospace capital labels the app uses today ("RESTING HR", "TODAY") become sentence-case Archivo (D12).

### Containers

Sahil's rule is "stop adding backgrounds to your cards". So:

- Content gets **no container**. A tile, a chart and a settings row sit straight on the ground. Spacing and type hierarchy group them.
- A **filled block** stays only for a primary stat (the recovery number, the time asleep), an alert (the error message), and a sheet or drawer.
- Nothing has a coloured bar down its edge. Nothing has a thin outline on a rounded box.
- If a box is wanted anyway, the brand's own box is a white card with a 2px black outline and the hard `8px 8px 0` shadow. In dark mode that shadow is black on black, so the card leans on its white outline there.
- Loophole has no photos or album art, so there is no image tile to frame. Every tile is a number, a label and a small chart.

The Cards screen in the prototype shows the same tiles three ways: no container (the default), filled block, and outline with hard shadow. The Cards control at the top switches the whole prototype. This is D2.

### Marks and notes

- The approved icon, unchanged, on the home screen, on the pairing and About screens.
- The app's own ring glyph (the open ring and dot from the icon, without the "S.") on the Ring tab and as a small chip.
- One tag shape, a luggage tag with a punched hole, for "Experimental" on recovery and "Alpha" in About. It is filled, with no outline.
- About only: the hand-drawn colour line, a pink ring round the word Loophole, and a "made by Sahil" stamp. These are stand-ins for Sahil's own drawings.
- No donation link, no payment link and no sponsor link anywhere in the app.
- Ultrahuman's name appears only as plain text where the app already says it ("Close the Ultrahuman app first", "Not affiliated with or endorsed by Ultrahuman"). No Ultrahuman logo, colour or ring photo is used.

### Motion

The existing 11 second breathing circle stays, and stops moving under Reduce Motion (the words change instead). The sync arrow spins while syncing. The connecting chip pulses. The sheet slides up in 300 ms. Nothing else moves, and nothing loops on a screen with readings.

### Light and dark

Today the app is dark only. Both come with the brand: white `#FFFFFF` and black `#111111` grounds, following the phone, with an Appearance row in the Ring tab (System, Light, Dark) to override (D3). Amber stays amber in both.

### Copy

Short and plain, in sentence case. The app's wording stays wherever it already works ("Can't reach your ring. Is it nearby, and not connected to another phone?", "Readings already stored in the app are kept."). New copy follows the same voice. The words "experimental", "estimate" and "not checked on a real night" stay. Nothing suggests a diagnosis or a health decision.

## How Sahil's rules are met

| Rule | How |
| --- | --- |
| Start from the current app | Same four tabs, same order, same blocks in the same order, same sentences. Pairing keeps its list, sorting and tips. |
| No coloured bar down an edge | None used. |
| No thin outline on a rounded box | None used. The only outlined card is the 2px hard-shadow card, shown as D2 option O. |
| Flow buttons pinned at the bottom | "Use this ring" and "Scan again" on every pairing screen, "Start" and "End session" in Breathe, "Done" in every drawer. They never move between screens. |
| Reordering uses a drag handle | Nothing in Loophole is reordered today, so nothing is proposed. If tiles ever become orderable, use a drag handle. The grabber at the top of a drawer is for dragging the drawer, not for reordering. |
| Details open in a drawer | Day detail, Breathe, Ring activity, Licences, the sleep explainer, About and Appearance become drawers over the current screen (D7). The battery sheet already is one. |
| Every chart shown without a tap, a tap opens a drawer | All charts are drawn on Today's day drawer, Sleep and Trends. A tap on a Sleep or Trends chart opens a drawer with a bigger chart you can touch to read a point, the lowest, average and highest, and the days as a list (D8). |

## Screens

Every screen has a PNG in light and dark. The file name is `prototype/screens/<id>-<device>-<theme>.png`, where device is `iphone`, `android` or `ipad`, and theme is `light` or `dark`. A screen drawn on both phones has two sets. There are 45 screens and 102 images.

### Foundations

- **Brand and type (`brand`).** Colours and their jobs, light and dark, type, buttons, chips, tag, switch and segmented control, and the rules. D1, D3, D12.
- **Cards, three ways (`cards`).** The same tiles with no container, as a filled block, and as the outlined card with hard shadow. D2. This sits early on purpose.
- **App icon (`icon`).** The approved icon on a home screen, how Android's round masks treat it, and the ring glyph used inside the app. D13.

### Pairing over Bluetooth

Current: scan list with a button per row, a message if permission is refused. Proposed: the same flow with pinned buttons and short states.

- **Bluetooth permission (`pair-permission`).** The system asks first. iPhone shows the app's own usage text. Android shows its nearby devices prompt.
- **Looking for rings (`pair-scanning`).** The scan runs until a ring is chosen. The tips ("Not showing up?") stay on screen. D5.
- **Rings found (`pair-found`).** Rings listed by signal, strongest first. Tap one to select it, then "Use this ring". Rings read "Ring ending 4F2A", so the full Bluetooth name, which holds the hardware address, is not on screen. D5, D6.
- **No ring found (`pair-none`).** After about 20 seconds with no ring, the tips become a short numbered list and one handwritten note. D10. The 20 second figure is a proposal, since the app today scans without a time limit.
- **Permission refused (`pair-denied`).** The app's message, plus an "Allow Bluetooth" button. The button is new and only re-asks, so it needs no new package: `permission_handler` is already a dependency.
- **Connecting (`pair-connecting`).** The ring is chosen. Both buttons wait.
- **First sync (`first-sync`).** Today, empty, with a spinner and a notice: the first sync reads everything the ring still holds and can take a few minutes. The ring reports no progress count today, so none is drawn.

### Today

- **Today (`today`).** The same order as now. A header with the app icon and greeting, the link chip, then the recovery block in amber (the one big stat), four tiles with no container, the live heart rate dial with Measure and Stop, the battery ring, Breathwork and Sync, and "Last reading". Tap the recovery gauge to open Sleep, a tile for the day drawer, the battery for its drawer, or the small info button for the recovery explainer. Sync and Measure work in the prototype. D4, D9, D15.
- **Learning the baseline (`today-learning`).** A three-segment progress bar and one hand note until three nights are recorded. The score is still shown, as now. D10.
- **No data yet (`today-empty`).** A new ring. Tiles show a dash, never a zero, and no chart. D10.
- **Syncing (`today-syncing`).** A spinner and a disabled Sync button, as now.
- **Live heart rate (`today-live`).** Measure is running and the dial marker follows. Critical battery mode may block it and the app says so.
- **Lost connection (`today-lost`).** The chip says Connecting, the app's message shows in an alert block, the battery ring waits, and Measure, Breathwork and Sync are off. The app retries by itself. Stored readings stay visible. D4.
- **Sync failed (`today-failed`).** The app's own "Sync failed (timeout)." line, named by type only, with no ring name.
- **Recovery (`recovery-info`).** A drawer from the info button: it is experimental, it needs three nights, and it is not for health decisions. D9.
- **Day detail (`day`, `day-empty`).** The full page becomes a tall drawer. Arrows step through days. Charts are all drawn, and touching one reads a value. D7, D8.
- **Battery (`battery`, `battery-wait`).** Same rows as today, as a drawer. With no ring it says "Waiting for the ring…". D15.
- **Breathe (`breathe`, `breathe-run`).** A tall drawer, with Start or End session pinned. D7.

### Sleep

- **Sleep (`sleep`).** The night picker keeps its arrows. Time asleep is the amber stat with the still and restless timeline inside it. Four numbers sit below with their "vs usual" lines. Two overnight charts, the recent nights bar chart (tap a bar to open that night, as now) and the footnote follow. D1, D8.
- **No nights yet (`sleep-empty`).** The same four steps, one hand note. D10.
- **Overnight chart (`sleep-chart`).** Tap a chart and a drawer opens. Touch to read a point. Lowest, average and highest. The dashed "usual" line is explained. D8.
- **All nights (`sleep-nights`).** The recent nights as a list. Tap one to open it.
- **How sleep is estimated (`sleep-how`).** The footnote's full words as a drawer. D7.

### Trends

- **Trends, 7 days and 30 days (`trends`, `trends-30`).** Every chart is drawn, with a tap target to open it. The 7 d and 30 d switch works. D4, D8.
- **No nights yet (`trends-empty`).** The app's sentence, the steps chart (which needs no nights), one hand note. D10.
- **Trend detail (`trend-chart`).** One drawer for every trend chart. D8.

### Ring

- **Ring (`ring`, `ring-lost`).** Same order as now. On iPhone the Android-only rows (Health Connect, background running, widget) are left out, as in the code. Added rows: Appearance and About. D3, D11.
- **Forget this ring (`ring-forget`).** The system dialog with the app's own words.
- **Ring activity (`activity`).** The page becomes a drawer. Simple and All keep working. D7.
- **Appearance (`appearance`).** System, Light or Dark. It applies at once. D3.
- **About (`about`).** The icon, the name with a pink ring, an "Alpha" tag, one line about what Loophole is, the hand-drawn line, the stamp, the version, the not-affiliated line, where your data goes, Licences, and the source address as plain text. The address is text, not a link, because opening a link needs a new package and the README's "Where your data goes" would need updating. D10, D11.
- **Licences (`licences`).** Flutter's page becomes a drawer from About. D7.

### Android widget

- **Widget (`widget`, `widget-empty`).** The 4 by 2 widget in black with an amber recovery number, or in amber. The app draws it as a picture, so it cannot follow the phone's theme. Before the first sync it says so and draws no zero. D14.

### iPad

The app already runs on iPad. Proposed: two columns of the same blocks, centred sheets for drawers, and the same tab bar.

- **iPad Today (`ipad-today`), iPad Sleep (`ipad-sleep`), iPad Day detail (`ipad-day`).** D16.

### Platform conventions

Where the brand and the platform clash, the platform wins:

- **iPhone and iPad.** System status bar, home indicator, sheet grabber and rounded top corners, an alert dialog for Forget, the system Bluetooth prompt, and a bottom tab bar with a plain tint (black in light mode, amber in dark) and a small amber mark under the selected tab. Amber on white would fail, so light mode uses black for the tab itself.
- **Android.** Material 3 navigation bar with an amber pill and black icon, a Material 3 drag handle and 28 dp sheet corners, a Material dialog for Forget, the nearby devices prompt, a Material switch, and the widget.
- The back gesture, the system sheet for share, and the permission prompts all stay the system's.

## Decisions for Sahil

Each is labelled on the screen it affects. My recommendation is first, and what the other choice means follows.

1. **Accent colour (D1).** Amber `#FFB000`, because it is the dot in the approved icon and passes on both grounds. Otherwise lime, pink or cobalt, which are used elsewhere in the family.
2. **Card style (D2).** No container, with a fill only for the primary stat, an alert and a sheet. Otherwise a filled block, or the white card with a 2px outline and hard shadow.
3. **Light and dark (D3).** Ship both, follow the phone, add an Appearance row. Otherwise stay dark only.
4. **One accent for every metric (D4).** Drop the five metric colours and the red, yellow, green score. Icons and words tell metrics apart. Otherwise keep a colour per metric inside the palette, which breaks the one-accent rule.
5. **Pairing buttons (D5).** Tap a ring to select it, then a pinned "Use this ring". Otherwise keep a button on each row.
6. **Ring name on screen (D6).** Show "Ring ending 4F2A" and keep the full Bluetooth name off screen. Otherwise show the full name, as now, which helps tell your ring from a neighbour's but puts a hardware address on screen.
7. **Drawers (D7).** Day detail, Breathe, Ring activity, Licences and the sleep explainer open as drawers. Breathe is a tall one. Otherwise keep them as pages, which breaks the drawer rule.
8. **Chart drawer contents (D8).** A big chart you can touch to read, the lowest, average and highest, and a day list. Otherwise only a bigger chart.
9. **Recovery (D9).** Keep it as the first block, with an "Experimental" tag and an info button. Otherwise move it lower until a real night has checked it, and lead with sleep and heart rate.
10. **Handwriting and marks (D10).** Gochi Hand notes only on empty and first-run states. The pink ring, line and stamp only in About. Otherwise none at all.
11. **About (D11).** A new About drawer, with Licences moving into it. Otherwise keep a bare Licences row.
12. **Type (D12).** Sentence-case Archivo in place of the monospace capitals. Otherwise keep capitals as a label style.
13. **Android icon (D13).** The approved icon as is on iPhone. On Android, adaptive layers with the "S." moved inside the safe area, and a one-colour themed icon without it. Otherwise ship the tile as is and let Android crop the "S." off. The artwork is approved. Only this placement is open.
14. **Android widget (D14).** Black with an amber number. Otherwise amber with black text.
15. **Battery time (D15).** Over 48 hours say "3 d 20 h left". Otherwise "92 h 10 min left", as now.
16. **iPad (D16).** Two columns and centred sheets. Otherwise leave the phone layout stretched.

## What does not change

- The ring protocol, the list of commands the app may send (`is_allowed` in `protocol.dart`, mirrored in `protocol.py`), the decoders and every analysis function. This is a screens-only change.
- Permissions. The app still asks for no internet or location permission in a release build, and no backup of its data. The redesign adds none.
- The README's "Where your data goes". The one possible change: bundling two font files means the Licences list grows. The README's third-party licences paragraph should name them then.
- No new package is proposed. Appearance needs one saved setting, and `shared_preferences` is already a dependency.
- No new network call, no link opener, no account, no sign-in.

## If agreed: phases and effort

Estimates are agent-hours of active work, not calendar time, and exclude Sahil's review and any time waiting on a Flutter machine. The agent that would build this has no Flutter SDK, so every phase needs a machine with Flutter and, for the last one, Sahil's phone and ring.

| Phase | Work | Agent-hours |
| --- | --- | --- |
| 0. Agree | Sahil resolves D1 to D16 and says go. | 1 to 2 |
| 1. Foundations | Tokens, light and dark themes, bundled fonts and licences, the shared blocks, chips, tag, buttons and drawers, the app icon files. | 8 to 12 |
| 2. Pairing and Today | Pairing states, Today with all its states, the drawers for day, battery, Breathe and recovery. | 14 to 20 |
| 3. Sleep and Trends | Both screens, the chart drawer, the night list, the empty states. | 10 to 14 |
| 4. Ring, About, widget | Ring tab, Appearance, About, Licences, the Android widget picture. | 8 to 12 |
| 5. iPad and icons | Two-column layout, centred sheets, Android adaptive and themed icon, iOS icon set. | 6 to 10 |
| 6. Checks | `flutter test` and `flutter analyze`, large text, both themes, Reduce Motion, TalkBack and VoiceOver, then Sahil on his phone and ring. | 8 to 12 |
| Total | | 55 to 82 |

Only Sahil's run on a ring and a phone makes any of it "tested". Until then the README keeps saying the app has not run on a phone or a ring.

## Risks

| Risk | What to do |
| --- | --- |
| Archivo at width 62% may not render the same in Flutter | Bundle a static instance, check numerals at three digits and at large text, and fall back to regular width where it fails. Unproven until built. |
| Charts with no container and no colour per metric may read as flat | The prototype shows them. If they do, D2 option B and a colour per metric are the fallbacks. |
| A thin amber on white fails contrast | Amber is only ever a fill under black text or a highlight behind an ink line. Measure the final pairs. |
| Moving pages into drawers changes back-button behaviour | Android back and the iOS swipe must close a drawer first. Test both. |
| "Ring ending 4F2A" is too little to tell two rings apart | Signal strength helps, and the last four characters differ between rings. If it fails in use, show more characters. |
| The widget picture cannot follow the phone's theme | Pick one look (D14). A theme-following widget would need native layouts, which is a bigger change. |
| iPad layout has had no real device test | Treat it as a first pass and test on an iPad before release. |

The regression set once built: pairing with permission granted, refused and ring not found, first sync, a day with data and without, the baseline learning states, lost connection and recovery from it, Sleep with and without nights, 7 d and 30 d trends, every switch on the Ring tab, forgetting a ring, export, and Reduce Motion.
