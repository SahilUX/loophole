# Loophole redesign, 2026

> **A steer, not a spec.** This is a direction for the project lead. On each decision (D1 to D18), take the recommended default unless there is a reason not to, and polish beyond what the prototype draws. Where the prototype and good judgement disagree, judgement wins.

Status: proposed for Sahil's review, 3 December 2026. Revised 4 December 2026 after his round 3 rules (no eyebrow text, no handwritten type, no white on amber or lime, ink primary buttons, a standard About).

**Built 11 December 2026** on the recommended pick for every decision (D18 as decided in PR #6). The app follows the page rules in section 1e of sahilsaleem.com's `design.md`; see [Page rules (1e)](#page-rules-1e) for how each page meets them and where the build departs from this proposal. Screenshots of the app before and after, from a simulator and an emulator in demo mode, are in [redesign-2026/screens](redesign-2026/screens/index.html).

**Native navigation, 12 December 2026.** The custom tab bar and page titles were replaced by each platform's own navigation, and every page now uses the standard components in section 1f of `design.md`. See [Native navigation and standard components (1f)](#native-navigation-and-standard-components-1f). Before and after screenshots of every page are in [redesign-2026/navbar-screens](redesign-2026/navbar-screens/index.html).

This brings Loophole into Sahil's brand, direction H, the same system as sahilsaleem.com. Loophole's accent is amber. It keeps every screen and interaction the app has today, and changes how they look.

This document was written before the build (Sahil said go on 10 December 2026). Its PR held the proposal, a clickable prototype at [prototype/index.html](prototype/index.html), and a PNG of each screen in [prototype/screens](prototype/screens). That PR changed no app behaviour.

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

Loophole's accent is **amber `#FFB000`**. The approved Loophole icon already carries it: a black tile, a white open ring and one amber dot. The app takes that dot and makes it the one accent for the primary stat block, selected states, the tab marker, the icon chips and the highlighted mark on a chart. #111 text goes on amber (10.31:1). White text never goes on amber or lime (1.83:1 on amber, 1.45:1 on lime), and amber is never text on white. Primary buttons are not amber: they are ink, with white text.

Why not another colour? Lime and pink are the brand's "status" and "authorship" colours elsewhere. Cobalt carries the family's links. Only amber is already in the icon. It is also warm against the black tile, which suits a ring you wear. Meterkat and the Blip CLI also use amber. Loophole's tile is black, so the three icons stay apart. This is decision D1.

### Colours and the job of each

| Colour | Hex | Job in Loophole |
| --- | --- | --- |
| White | `#FFFFFF` | Light ground. Pure white, never cream or off-white. |
| Black | `#111111` | Dark ground, light-mode text, chart lines, and the primary button (white text on it; on the black ground the button flips to white with black text). |
| Amber | `#FFB000` | The accent: primary stat block, selected state, tab marker, icon chips, highlighted chart mark. #111 on top, never white. |
| Lime | `#C6E33A` | The "Connected" chip only. #111 text on it, never white. |
| Cobalt | `#1F35C9` | Links and focus on white. On black the focus ring is lime. Also the review labels (D1, D2 ...) in the prototype. |
| Pink | `#FF2E88` | Small hand-drawn marks only: the ring round the name in About. Never a fill behind text, never a warning colour. |

Neutral greys support readability: secondary text `#555555` on white and `#BDBDBD` on black, and a quiet fill `#F0F0F0` or `#1E1E1E` used only if D2 picks filled blocks. The error colour is `#C8102E` on white and `#FF6B7D` on black, always with an icon and words. Meaning never rests on colour alone.

| Pair | Ratio | Decision |
| --- | --- | --- |
| Black on white | 18.88:1 | Body and display text |
| Black on amber | 10.31:1 | Hero block, tab pill, selected rows, chips |
| White on `#111111` | 18.88:1 | Primary button, light mode |
| `#111111` on white | 18.88:1 | Primary button, dark mode (it flips) |
| White on amber | 1.83:1 | Rejected, never used |
| White on lime | 1.45:1 | Rejected, never used |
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
- **No handwritten typeface.** Words are always Archivo. Hand-drawn character comes only from strokes drawn as SVG: an underline, a scribble, a ring.
- **No eyebrow text.** No small label sits above a heading or a section. A heading stands alone. A label that carries real information sits under the number it describes ("Time asleep" under 7 h 12 min) or in the heading.
- The app has no internet permission in a release build, so the fonts must be bundled as files in the app, with their licences added to the Licences list. No runtime download. Archivo is an open font (SIL OFL), which I have not rechecked against the file that would be bundled. Only Archivo is bundled. The "S." in the approved icon is part of the icon artwork, not text, and needs no font.

| Role | Size |
| --- | --- |
| Screen heading, Archivo 900 / 62 | 36 |
| Section heading, same face | 26 |
| Big number, same face | 34 (92 for the one hero number) |
| Row title, Archivo 700 | 17 |
| Body | 17 |
| Meta | 14 |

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

- The approved icon, unchanged, on the home screen and on the pairing and About screens.
- The app's own ring glyph (the open ring and dot from the icon, without the "S.") on the Ring tab and as a small chip.
- One tag shape, a luggage tag with a punched hole, for "Experimental" on recovery and "Alpha" in About. It is filled, with no outline.
- Hand-drawn strokes instead of handwriting: a short underline under the heading on a few empty and first-run states (Learning the baseline, No data yet, No nights yet, No ring found), and in About the colour line under the maker's name and a pink ring round Loophole. They are stand-ins for Sahil's own drawings.
- One "Support my work" link in About, on Android only (decided 2026-12-23). No other donation, payment or sponsor link.
- Ultrahuman's name appears only as plain text where the app already says it ("Close the Ultrahuman app first", "Not affiliated with or endorsed by Ultrahuman"). No Ultrahuman logo, colour or ring photo is used.

### Motion

The existing 11 second breathing circle stays, and stops moving under Reduce Motion (the words change instead). The sync arrow spins while syncing. The hand-drawn strokes are still. The connecting chip pulses. The sheet slides up in 300 ms. Nothing else moves, and nothing loops on a screen with readings.

### Light and dark

Today the app is dark only. Both come with the brand: white `#FFFFFF` and black `#111111` grounds, following the phone, with an Appearance row in the Ring tab (System, Light, Dark) to override (D3). Amber stays amber in both.

### Copy

Short and plain, in sentence case. The app's wording stays wherever it already works ("Can't reach your ring. Is it nearby, and not connected to another phone?", "Readings already stored in the app are kept."). New copy follows the same voice. The words "experimental", "estimate" and "not checked on a real night" stay. Nothing suggests a diagnosis or a health decision.

## How Sahil's rules are met

| Rule | How |
| --- | --- |
| No eyebrow text | Removed the app name above the Today greeting. Labels such as "Time asleep", "Lowest HR" and "Heart rate" sit under their numbers. Chart helper text sits under the chart. |
| No handwritten type | Gochi Hand is gone. Hand-drawn strokes only. |
| No white on amber or lime | #111 on both everywhere. The black "Experimental" tag on the amber block carries its own white text on black. |
| Primary buttons ink, one per screen | Each screen has one filled ink button with white text (it flips to white with black text on the black ground): Use this ring or Allow Bluetooth when pairing, Sync on Today, Start or End session in Breathe, Done in a drawer. Every other action is a plain text button, visibly weaker. Never two filled buttons side by side. Labels stay on one line, and the primary takes the full width. |
| Standard About | Added in the standard order. See the About entry under Ring. |
| Start from the current app | Same four tabs, same order, same blocks in the same order, same sentences. Pairing keeps its list, sorting and tips. |
| No coloured bar down an edge | None used. |
| No thin outline on a rounded box | None used. The only outlined card is the 2px hard-shadow card, shown as D2 option O. |
| Primary action pinned, Back at the top left | Only the forward or primary action is pinned at the bottom, in the same place on every step: "Use this ring" on the pairing screens, "Start" and "End session" in Breathe, "Done" in every drawer. "Scan again" is a plain text button under it. Back is never a bottom button. It sits at the top left as a chevron and "Back", on the Open-source licences drawer that opens from About. The day arrows in the day drawer move through days, so they sit by the title, not at the top left. |
| Reordering uses a drag handle | Nothing in Loophole is reordered today, so nothing is proposed. If tiles ever become orderable, use a drag handle. The grabber at the top of a drawer is for dragging the drawer, not for reordering. |
| Details open in a drawer | Day detail, Breathe, Ring activity, Licences, the sleep explainer, About and Appearance become drawers over the current screen (D7). The battery sheet already is one. |
| Every chart shown without a tap, a tap opens a drawer | All charts are drawn on Today's day drawer, Sleep and Trends. A tap on a Sleep or Trends chart opens a drawer with a bigger chart you can touch to read a point, the lowest, average and highest, and the days as a list (D8). |

## Page rules (1e)

The app follows section 1e of the brand's `design.md` (sahilsaleem.com, "Page rules: hierarchy, lists, actions"). In short:

1. **One CTA.** A flow or form pins one filled ink button at the bottom, above any tab bar. Other pages pin none.
2. **Hierarchy.** One hero element or number and a large title. Main content at full weight. Secondary things smaller, muted or one level deeper.
3. **Lists.** Roomy rows of name, status and one line. Details and actions open on the item's page or a sheet. Adding is a + at the top right.
4. **Actions by kind.** Edit is an icon beside what it changes. Destructive is alone at the bottom, a filled red button with a trash icon, then a confirm. Neutral is plain text. Never a row of same-looking buttons.
5. **No "system colours".** Appearance is System, Light or Dark, all in brand colours. System follows the phone's light or dark setting, never its colours, and is selected until you choose. (Until 2026-12-24 there were only Light and Dark, with no way back to following the phone.)

Where this proposal and 1e disagree, 1e wins. The build changes three things from the proposal above:

- **Sync is an icon at the top right of Today, not a pinned button.** Today is a dashboard, not a flow, so 1e gives it no pinned CTA. The icon spins while syncing.
- **The recovery gauge is gone.** The amber block already has the number as its hero, and the gauge said the same thing twice.
- **Appearance is a System/Light/Dark control on the Ring page, not a drawer.** System was added on 2026-12-24.

| Page | Hero and title | Pinned CTA | Lists | Actions |
| --- | --- | --- | --- | --- |
| Pairing (scanning, found, none, Bluetooth off) | "Find your ring" (or "Allow Bluetooth") as the large title, rings as roomy rows | "Use this ring" or "Allow Bluetooth", pinned | One row per ring: "Ring ending 4F2A", signal | "Scan again" is plain text under the CTA |
| Today | "Today" as the large title, amber recovery block is the hero | None (dashboard) | Tiles open the Day page | Sync is the bar's action. Measure and Stop are plain text. Breathwork is a row that opens its page |
| Day page | "Day", the date with arrows under it, sleep summary as hero | None | — | Day arrows under the title |
| Breathwork page | Breathing circle | "Start", then "End session", pinned | — | Length is a segmented control |
| Battery sheet | Battery ring and estimate | — | Detail rows | — |
| Sleep | "Sleep", the night with arrows under it, amber block with time asleep | None | "All nights" opens a page of roomy rows | "All nights" and "How sleep is estimated" are rows |
| Chart page | Chart name, Lowest/Average/Highest | — | Rows of days when 31 or fewer | — |
| Trends | "Trends", 7 d / 30 d control under it, average sleep as hero | None | — | — |
| Ring (settings, the one entry point) | Battery ring as hero | None | Rows: Ring activity, Export my data, Add the widget (Android), About Loophole | Switch rows for settings. "Forget this ring" alone at the end: filled red with an unlink icon, then a confirm |
| Ring activity page | Title, Simple/All control | — | One row per event | — |
| About page | Icon, name, version and Alpha chip | — | Rows: Made by Sahil Saleem, Privacy policy, Send feedback, Open-source licences, GitHub | — |
| Licences page | One row per package, each opening its text | — | — | — |

Nothing in Loophole is a list you add to, so no page has a +.

## Native navigation and standard components (1f)

Since 12 December 2026 the app follows section 1f of sahilsaleem.com's `design.md` ("Standard components") as well as 1e. Only the accent (amber) differs from Sahil's other apps.

**Navigation is the platform's own** (1f.1, 1f.3):

- **iPhone, iPad and iPhone Duo:** the Cupertino tab bar, translucent, with the selected tab in ink in both light and dark (amber on white fails contrast, and one treatment keeps every tab the same). Every page has a large title that folds into the bar as you scroll, with the iOS back button and swipe back. Pages slide in from the right.
- **Android:** the Material 3 navigation bar with the amber pill, or a navigation rail on windows 840 wide or more. Every page has the Material large app bar, which also folds its title into the bar, and the back arrow. The system back gesture goes back within a tab first.
- **One title per page.** The title is in the bar only. Controls that sat beside the old titles (the night arrows, the day arrows, 7 d / 30 d, the link chip) moved into the content under the title, because the bar holds one action.
- **Each tab keeps its own stack**, so the tab bar stays while a detail page is open. Tapping the open tab goes back to its first page.
- **Details are pages, explanations are sheets** (1e.3). Day, Breathwork, a chart, All nights, Ring activity, About and the licences are pages. Battery, "About the recovery score" and "How sleep is estimated" stay sheets, with a grabber, the title and Done.

**Standard components** (`app/lib/ui/components.dart`, `app/lib/ui/page.dart`):

- Rows (1f.8): 56 tall, or 72 with a detail line, and taller when the detail wraps to a second line. No boxes or dividers. A surface fill shows while pressed. A chevron means it opens a page, and an arrow means it leaves the app.
- Buttons (1f.5 to 1f.7): one pinned ink capsule per flow, plain-text secondary actions, and a filled red destructive button alone at the end of the content, always followed by a confirm dialog with stacked buttons.
- Switch rows, the segmented control, section headings, status chips, empty states, skeleton rows while loading, a progress bar for the first sync and the error box all follow 1f.9 to 1f.14.
- Focus ring (1f.4): 3 wide, 2 outside the shape, shown for keyboard focus only.
- About (1f.15): icon, name, version with the Alpha chip, one sentence, then Made by, Privacy policy, Send feedback, Open-source licences (now brand rows instead of Flutter's licence page), GitHub and, on Android only, Support my work, then the legal line. There is no "Use system colours" option.

**Exceptions, decided by the lead (Sahil, 12 December 2026: "go with ur recommendations. ill decide if i want it changed when i use it"):**

1. Flutter can't draw the real iOS 26 tab bar (Liquid Glass) or the iPad sidebar. The Cupertino tab bar and large-title bar are the closest match. iPad and the open iPhone Duo keep the bottom tab bar.
2. Sheets are Material bottom sheets styled to 1f.11 on both platforms, not the iOS page sheet.
3. Icons stay Material on iOS, so no new dependency (`cupertino_icons`) is needed.
4. Today's title is "Today", not the greeting, so the folded bar and the tab label agree.
5. The link chip is a status chip under the title: Connected in amber, Connecting and Searching neutral, No ring in red.
6. "Forget this ring" uses an unlink icon, not a trash can, because readings are kept.
7. The baseline segments under the recovery block use amber, not ink.
8. Android's large app bar keeps Material's 16 dp title inset, not the 20 used by the content.
9. In landscape, and on the open iPhone Duo, the iOS bar shows the small title only. That is how iOS treats large titles in landscape, and Flutter's bar follows it.

## Screens

Every screen has a PNG in light and dark. The file name is `prototype/screens/<id>-<device>-<theme>.png`, where device is `iphone`, `android` or `ipad`, and theme is `light` or `dark`. A screen drawn on both phones has two sets. There are 46 screens and 104 images.

### Foundations

- **Brand and type (`brand`).** Colours and their jobs, light and dark, type, buttons, chips, tag, switch and segmented control, and the rules. D1, D3, D12.
- **Cards, three ways (`cards`).** The same tiles with no container, as a filled block, and as the outlined card with hard shadow. D2. This sits early on purpose.
- **App icon (`icon`).** The approved icon on a home screen, how Android's round masks treat it, and the ring glyph used inside the app. D13.

### Pairing over Bluetooth

Current: scan list with a button per row, a message if permission is refused. Proposed: the same flow with one pinned primary button, a text "Scan again" under it, and short states.

- **Bluetooth permission (`pair-permission`).** The system asks first. iPhone shows the app's own usage text. Android shows its nearby devices prompt.
- **Looking for rings (`pair-scanning`).** The scan runs until a ring is chosen. The tips ("Not showing up?") stay on screen. D5.
- **Rings found (`pair-found`).** Rings listed by signal, strongest first. Tap one to select it, then "Use this ring". Rings read "Ring ending 4F2A", so the full Bluetooth name, which holds the hardware address, is not on screen. D5, D6.
- **No ring found (`pair-none`).** After about 20 seconds with no ring, the tips become a short numbered list under a heading with a short underline. D10. The 20 second figure is a proposal, since the app today scans without a time limit.
- **Permission refused (`pair-denied`).** The app's message, and "Allow Bluetooth" as the pinned primary. The button is new and only re-asks, so it needs no new package: `permission_handler` is already a dependency.
- **Connecting (`pair-connecting`).** The ring is chosen. Both buttons wait.
- **First sync (`first-sync`).** Today, empty, with a spinner and a notice: the first sync reads everything the ring still holds and can take a few minutes. The ring reports no progress count today, so none is drawn.

### Today

- **Today (`today`).** The same order as now. The greeting and the link chip, then the recovery block in amber (the one big stat), four tiles with no container, the live heart rate dial with Measure and Stop as a text button, the battery ring, Sync as the one primary button with Breathwork under it as a text button, and "Last reading". Tap the recovery gauge to open Sleep, a tile for the day drawer, the battery for its drawer, or the small info button for the recovery explainer. Sync and Measure work in the prototype. D4, D9, D15.
- **Learning the baseline (`today-learning`).** A three-segment progress bar, "One more night to go." and a short underline until three nights are recorded. The score is still shown, as now. D10.
- **No data yet (`today-empty`).** A new ring. Tiles show a dash, never a zero, and no chart. D10.
- **Syncing (`today-syncing`).** A spinner and a disabled Sync button, as now.
- **Live heart rate (`today-live`).** Measure is running and the dial marker follows. Critical battery mode may block it and the app says so.
- **Lost connection (`today-lost`).** The chip says Connecting, the app's message shows in an alert block, the battery ring waits, and Measure, Sync and Breathwork are off. The app retries by itself. Stored readings stay visible. D4.
- **Sync failed (`today-failed`).** The app's own "Sync failed (timeout)." line, named by type only, with no ring name.
- **Recovery (`recovery-info`).** A drawer from the info button: it is experimental, it needs three nights, and it is not for health decisions. D9.
- **Day detail (`day`, `day-empty`).** The full page becomes a tall drawer. Arrows step through days. Charts are all drawn, and touching one reads a value. D7, D8.
- **Battery (`battery`, `battery-wait`).** Same rows as today, as a drawer. With no ring it says "Waiting for the ring…". D15.
- **Breathe (`breathe`, `breathe-run`).** A tall drawer, with Start or End session pinned. D7.

### Sleep

- **Sleep (`sleep`).** The night picker keeps its arrows. The amber stat shows the duration with "Time asleep" under it, and the still and restless timeline inside it. Four numbers sit below, each with its label under it and its "vs usual" line. Two overnight charts, the recent nights bar chart (tap a bar to open that night, as now) and the footnote follow. D1, D8.
- **No nights yet (`sleep-empty`).** The same four steps and a short underline. D10.
- **Overnight chart (`sleep-chart`).** Tap a chart and a drawer opens. Touch to read a point. Lowest, average and highest. The dashed "usual" line is explained. D8.
- **All nights (`sleep-nights`).** The recent nights as a list. Tap one to open it.
- **How sleep is estimated (`sleep-how`).** The footnote's full words as a drawer. D7.

### Trends

- **Trends, 7 days and 30 days (`trends`, `trends-30`).** Every chart is drawn, with a tap target to open it. The 7 d and 30 d switch works. D4, D8.
- **No nights yet (`trends-empty`).** The app's sentence, the steps chart (which needs no nights), a short underline. D10.
- **Trend detail (`trend-chart`).** One drawer for every trend chart. D8.

### Ring

- **Ring (`ring`, `ring-lost`).** Same order as now. On iPhone the Android-only rows (Health Connect, background running, widget) are left out, as in the code. Added rows: Appearance and "About Loophole". The Ring tab is Loophole's settings, since the app has no separate Settings screen. D3, D11.
- **Forget this ring (`ring-forget`).** The system dialog with the app's own words.
- **Ring activity (`activity`).** The page becomes a drawer. Simple and All keep working. D7.
- **Appearance (`appearance`).** System, Light or Dark. It applies at once. D3.
- **About (`about`).** The standard About, in the standard order: the icon and the name (with a pink ring round it), the version and build with an "Alpha" tag, one plain sentence ("Use your Ring AIR without the vendor app or an account."), "Made by Sahil Saleem" linking to https://sahilsaleem.com with the colour line under it, Privacy policy (an external link, with a ↗, to https://sahilsaleem.com/apps/loophole/privacy), Send feedback (its subtitle shows support@sahilsaleem.com and it opens a mail message), Open-source licences, and GitHub with the mark and a ↗ (the repo is public). A small line says it is not affiliated with Ultrahuman and not a medical device. On Android only, a last row, Support my work, opens https://pay.ziina.com/sahil and unlocks nothing (decided 2026-12-23). It is never shown on iOS. Opening the website, GitHub or the mail app needs a link opener the app does not have today. D10, D11, D17, D18. <!-- public-ok: the owner's published support address (D18), not a private one -->
- **Privacy policy.** No longer an in-app screen (D18, decided 2026-12-05). The row in About opens the web page in the browser, so each app's policy can change on its own, and the `privacy` drawer is removed from the prototype. Opening the page is the browser opening a link, not a network call from the app. The wording belongs on that page and should restate the README's "Where your data goes"; the page is outside this repo and was not checked here. The app change that adds the link must also update the README's "Where your data goes".
- **Open-source licences (`licences`).** Flutter's licence page becomes a drawer from About. It lists Archivo too, once added. D7.

### Android widget

- **Widget (`widget`, `widget-empty`).** The 4 by 2 widget in black with an amber recovery number, or in amber. The app draws it as a picture, so it cannot follow the phone's theme. Before the first sync it says so and draws no zero. D14.

### iPad

The app already runs on iPad. Proposed: two columns of the same blocks, centred sheets for drawers, and the same tab bar.

- **iPad Today (`ipad-today`), iPad Sleep (`ipad-sleep`), iPad Day detail (`ipad-day`).** D16.

### Platform conventions

Where the brand and the platform clash, the platform wins:

- **iPhone and iPad.** System status bar, home indicator, the Cupertino tab bar with the selected tab in ink, large titles that fold into the bar, the back button and swipe back, sheet grabber and rounded top corners, a confirm dialog for Forget and the system Bluetooth prompt. Amber on white would fail, so light mode uses black for the tab itself.
- **Android.** Material 3 navigation bar (a rail on wide windows) with an amber pill and black icon, the large app bar with the back arrow, a drag handle and 28 dp sheet corners, a confirm dialog for Forget, the nearby devices prompt, a Material switch, and the widget.
- The back gesture, the system sheet for share, and the permission prompts all stay the system's.

## Decisions for Sahil

Each is labelled on the screen it affects. My recommendation is first, and what the other choice means follows.

1. **Accent colour (D1).** Amber `#FFB000` with #111 on it, because it is the dot in the approved icon and passes on both grounds. Primary buttons are ink. Otherwise lime, pink or cobalt, which are used elsewhere in the family.
2. **Card style (D2).** No container, with a fill only for the primary stat, an alert and a sheet. Otherwise a filled block, or the white card with a 2px outline and hard shadow.
3. **Light and dark (D3).** Ship both, follow the phone, add an Appearance row. Otherwise stay dark only.
4. **One accent for every metric (D4).** Drop the five metric colours and the red, yellow, green score. Icons and words tell metrics apart. Otherwise keep a colour per metric inside the palette, which breaks the one-accent rule.
5. **Pairing buttons (D5).** Tap a ring to select it, then a pinned "Use this ring" with "Scan again" as a text button under it. Otherwise keep a button on each row.
6. **Ring name on screen (D6).** Show "Ring ending 4F2A" and keep the full Bluetooth name off screen. Otherwise show the full name, as now, which helps tell your ring from a neighbour's but puts a hardware address on screen.
7. **Drawers (D7).** Day detail, Breathe, Ring activity, Licences and the sleep explainer open as drawers. Breathe is a tall one. Otherwise keep them as pages, which breaks the drawer rule.
8. **Chart drawer contents (D8).** A big chart you can touch to read, the lowest, average and highest, and a day list. Otherwise only a bigger chart.
9. **Recovery (D9).** Keep it as the first block, with an "Experimental" tag and an info button. Otherwise move it lower until a real night has checked it, and lead with sleep and heart rate.
10. **Hand-drawn marks (D10).** No handwritten type anywhere. A few hand-drawn strokes (an underline on empty states, the colour line and a pink ring in About). Otherwise none at all.
11. **About (D11).** The standard About as a drawer, opened from an "About Loophole" row on the Ring tab, with Licences moving into it. Otherwise add a Settings tab or a gear and put About there, which is more change for no extra content.
12. **Type (D12).** Sentence-case Archivo in place of the monospace capitals. Otherwise keep capitals as a label style.
13. **Android icon (D13).** The approved icon as is on iPhone. On Android, adaptive layers with the "S." moved inside the safe area, and a one-colour themed icon without it. Otherwise ship the tile as is and let Android crop the "S." off. The artwork is approved. Only this placement is open. Superseded on 2026-12-11 by the family rule (sahilsaleem.com design.md 1f.16): the "S." never moves on its own, so Android scales the whole artwork into the safe zone and the themed icon keeps the "S.". See `docs/app-icon/`.
14. **Android widget (D14).** Black with an amber number. Otherwise amber with black text.
15. **Battery time (D15).** Over 48 hours say "3 d 20 h left". Otherwise "92 h 10 min left", as now.
16. **iPad (D16).** Two columns and centred sheets. Otherwise leave the phone layout stretched.
17. **Opening links (D17).** Add `url_launcher` so the website, GitHub and the mail app can open, and add a line to the README's "Where your data goes" (the app still makes no network call itself, and a release build still needs no internet permission). Otherwise show the addresses as plain text to copy, and nothing in About is a link.
18. **Privacy policy and feedback (D18).** **Decided 2026-12-05.** Send feedback opens a mail message to support@sahilsaleem.com, shown on the row's subtitle. Privacy policy opens https://sahilsaleem.com/apps/loophole/privacy in the browser, an external link with a ↗ (`target="_blank" rel="noopener"` in the prototype), so each app's policy can change on its own. The in-app policy drawer is dropped. Opening the page is the browser opening a link, not a network call from the app, and the README's "Where your data goes" must say so, and does. It needs the link opener from D17. No phone number. (The Ziina link ruled out here came to the Android app on 2026-12-23.) <!-- public-ok: the owner's published support address (D18), not a private one -->

## What does not change

- The ring protocol, the list of commands the app may send (`is_allowed` in `protocol.dart`, mirrored in `protocol.py`), the decoders and every analysis function. This is a screens-only change.
- Permissions. The app still asks for no internet or location permission in a release build, and no backup of its data. The redesign adds none.
- The README's "Where your data goes". The possible changes: bundling Archivo means the Licences list grows, and a link opener (D17) needs a line about hand-off to the browser or mail app. The README's third-party licences paragraph should name them then.
- One new package is proposed, `url_launcher`, for the links in About (D17). It is a dependency, so it needs the stated reason and the README line. Appearance needs one saved setting, and `shared_preferences` is already a dependency.
- No network call, no account, no sign-in. A tap on a link hands off to the browser or mail app. The app itself sends nothing.

## If agreed: phases and effort

Estimates are agent-hours of active work, not calendar time, and exclude Sahil's review and any time waiting on a Flutter machine. The agent that would build this has no Flutter SDK, so every phase needs a machine with Flutter and, for the last one, Sahil's phone and ring.

| Phase | Work | Agent-hours |
| --- | --- | --- |
| 0. Agree | Sahil resolves D1 to D16 and says go. | 1 to 2 |
| 1. Foundations | Tokens, light and dark themes, bundled fonts and licences, the shared blocks, chips, tag, buttons and drawers, the app icon files. | 8 to 12 |
| 2. Pairing and Today | Pairing states, Today with all its states, the drawers for day, battery, Breathe and recovery. | 14 to 20 |
| 3. Sleep and Trends | Both screens, the chart drawer, the night list, the empty states. | 10 to 14 |
| 4. Ring, About, widget | Ring tab, Appearance, About, Licences, links (website, GitHub, mail, privacy page), the Android widget picture. | 10 to 14 |
| 5. iPad and icons | Two-column layout, centred sheets, Android adaptive and themed icon, iOS icon set. | 6 to 10 |
| 6. Checks | `flutter test` and `flutter analyze`, large text, both themes, Reduce Motion, TalkBack and VoiceOver, then Sahil on his phone and ring. | 8 to 12 |
| Total | | 57 to 84 |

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
