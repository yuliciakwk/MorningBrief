# Skim

A small macOS menu bar app (plus a desktop widget) that gives you a short news Skim every
morning for each topic you follow (Tech, Finance, Stocks, Politics): 5 stories, each summarised
in 2–3 sentences, with a "Explain it simply" version, and light gamification (XP, levels and a
weekday streak).

- Lives in the menu bar, with no Dock icon. Click the newspaper icon or press **⌥⌘B** anywhere.
- At 7:00 AM it fetches each enabled topic's feeds, and Claude (`claude-haiku-5-5`) picks and
  summarises the 5 most important stories per topic (Tech, the only topic on at first, uses
  Techmeme and The Verge).
- Works offline from a cache. If an update fails, you see the last Skim with a Retry banner.
- Sample data mode, so everything works before you add an API key.

Skim was called Morning Brief. Only the visible name changed: the bundle ID, App Group, URL
scheme (`morningbrief://`), Keychain service and Xcode target names still use `morningbrief`, so
an existing widget, your progress and your saved API key carry over.

Built with Swift 6 and SwiftUI for macOS 14+. The panel is SwiftUI, hosted in an AppKit
`NSPopover` so the widget and the hotkey can open it.

## Requirements

- macOS 14 or later, Xcode 16 or later (built with Xcode 27)
- [XcodeGen](https://github.com/yonaskolb/XcodeGen): `brew install xcodegen`
- An Anthropic API key for real summaries (optional; without one you get sample data or plain headlines)

## Generate and open the project

The Xcode project is generated from `project.yml`, so it isn't committed.

```sh
xcodegen generate
open MorningBrief.xcodeproj
```

Run `xcodegen generate` again whenever you add or remove files or change `project.yml`.
Make build-setting changes in `project.yml`, not in Xcode: Xcode changes are overwritten the
next time you generate.

### Signing (one-time)

The App Group (shared data between the app and widget) and the widget itself need the app to be
signed with your Apple ID team:

1. Xcode → **Settings → Accounts**: make sure your Apple ID is added.
2. Copy `Config/Signing.local.xcconfig.example` to `Config/Signing.local.xcconfig`
   (git-ignored) and put your **Team ID** in it (Xcode → Settings → Accounts → your team).
3. `xcodegen generate`, then in Xcode select the **MorningBrief** scheme and press **⌘R**.
   If Xcode asks to register the App Group `group.com.yulikwok.morningbrief`, allow it.

Then click the newspaper icon in the menu bar.

## Add your API key

1. Create a key at [console.anthropic.com](https://console.anthropic.com/settings/keys).
2. Open the panel → **gear icon** → paste the key → **Save key**.

The key is stored in your Mac's **Keychain** (service `com.yulikwok.morningbrief`), never in the
source code or any file in this repo. Saving a key turns off sample data and fetches today's
Skim straight away. You can switch sample data back on in Settings at any time.

## Add the widget to your desktop

1. Run the app at least once from Xcode (that installs the widget extension).
2. Right-click the desktop → **Edit Widgets…** (or open Notification Center → Edit Widgets).
3. Search for **Skim** and drag the small, medium or large size onto the desktop.

It comes in small (today's word), medium (lead story) and large (lead story, word, what's next).
Each widget shows one topic: right-click it → **Edit "Skim"** → **Topic**. Add several widgets to
follow several topics.
From 7 PM to 5 AM it switches to **Night Skim**: a lavender accent, the first unread story and
"This morning's word". This uses the cached Skim, so there is no extra API call at night.

What clicking does is listed under "How it works" below. The full design is in `SPEC.md`.

## How it works

The app follows a few simple rules, so it always does what you expect.

**Topics**
- Skim has four topics: **Tech** (yellow), **Finance** (green), **Stocks** (teal) and
  **Politics** (orange). Turn them on and off in **Settings → Topics**. Tech is on at first, and
  at least one topic always stays on.
- Each topic you turn on gets its own Skim every morning: its own five stories, lead story,
  highlights and new word. That's one Claude call per topic per day.
- When more than one topic is on, a switcher at the top of the panel moves between them. The
  highlighter and the "New word" label take that topic's colour.
- **Stocks** is market news only. There are no prices, and it never says what to buy or sell.
- **Politics** has its own regions (Canada, US, World; Canada and World at first). Its stories come
  from outlets across the political spectrum, at least four per region. They're summarised
  neutrally, with each side's view when a story is contested and no opinion pieces. Its word of
  the day is a civics term, like "minority government" or "filibuster". Region changes apply at
  the next update, or right away with **Refresh now**.

**Morning and night**
- From 7:00 PM to 5:00 AM every topic switches to **Night Skim**: a moon icon and a lavender
  accent. It shows the next story you haven't read (in order, 1 → 5), "This morning's word" and
  what's still unread. Nothing new is downloaded at night.

**Moving between stories**
- **Next** always goes to the next story in order: 1 → 2 → 3 → 4 → 5. It never skips a
  story, even one you've already read.
- **Back** always goes to the story before.
- On story 5 the button says **Finish**, and it takes you to the Done screen.

**When a story counts as read**
- A story is marked read once it has been open for **3 seconds** with the panel open.
- Clicking past a story quickly doesn't mark it read.
- Closing the panel stops the clock. When you reopen the panel on that story, the 3 seconds
  start again.
- Reading progress is kept per topic. A day counts toward your streak when you finish any one
  topic.

**Dates**
- A story from the same day the Skim was made says **Today**.
- One from the day before says **Yesterday**.
- Anything older shows a short date, like **Nov 18**.

**The word of the day**
- Tapping the word, in the panel or on the widget, opens the **Word card**. It shows the
  word, what it means, and an example sentence.
- The small **From: …** link at the bottom of the card opens the story the word came from.

**What tapping the widget does**
| You tap | It opens |
| --- | --- |
| The main story | That story, in the widget's topic |
| A "Next up", "Then" or "Still unread" line | That story |
| The word | The Word card |
| Anywhere else | The list of today's stories for that topic |

## Code layout

```
MorningBrief/
  App/            main.swift (entry), AppDelegate (status item, popover, hotkey, URL), Hotkey
  Views/          Overview, Story, Done, Settings, Not ready; Components/ (buttons, pills, ring…)
  ViewModels/     BriefModel: navigation, reading progress, loading/refreshing
  Services/       FeedConfig (feeds, model, refresh hour), RSSParser, AnthropicClient,
                  BriefService (pipeline), Keychain
Shared/           Used by the app and the widget: models, topics (SkimTopic: feeds, AI focus,
                  colours), theme, progress/streak, App Group store, sample data
MorningBriefWidget/  WidgetKit extension (small, medium, large × Morning/Night; topic picked per widget)
```

- **Pipeline:** for each enabled topic (all at once), `BriefService` downloads that topic's feeds in
  parallel, parses them with `XMLParser` (RSS and Atom), drops opinion pieces, mixes the newest
  ~20 headlines (30 for Politics) and sends them to the Messages API with the topic's
  instructions and a JSON schema (structured output). The reply is checked (exactly 5 stories, exactly one "Big story", links
  must come from the feeds). If anything fails it falls back to plain headlines.
- **Cache:** each topic's Skim is saved in its own file in the App Group container (Tech in
  `brief.json`, the others in `brief-finance.json` and so on), then
  `WidgetCenter.shared.reloadAllTimelines()` updates the widget.
- **Refresh:** on launch if the cache is older than today, every day at 7:00 AM, and after the
  Mac wakes. Before 7:00 AM you see "Your Skim arrives at 7:00 AM" with an option to read
  yesterday's Skim.
- **Progress:** one `ProgressState` value (XP, completed days, read stories, resume position) saved
  as JSON in the App Group `UserDefaults`, so the widget can show how many stories you've read.
  +20 XP per story, +40 for the Big story, a new level every 500 XP. The streak counts consecutive
  finished weekdays, and weekends never break it.

To add feeds or change a topic's instructions, edit `Shared/SkimTopic.swift`. To change the refresh
time or the model, edit `MorningBrief/Services/FeedConfig.swift`.

## Keyboard

| Where    | Keys |
|----------|------|
| Anywhere | ⌥⌘B toggles the panel |
| Overview | ↑ ↓ choose · ↵ open · esc close |
| Story    | ← → previous/next · space Summary ↔ Simple · ↵ open the original |
