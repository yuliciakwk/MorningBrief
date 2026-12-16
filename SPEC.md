# Skim: design spec

This file records design decisions that the code must follow. The original v1 spec (menu bar
app, popover screens, gamification, data pipeline) is summarised in README.md; sections below
take precedence where they differ.

## Name

The app is called **Skim** (renamed from "Morning Brief"). Its two editions are "Morning Skim"
(5:00 AM – 7:00 PM: `sunrise` symbol, yellow #FFD43B) and "Night Skim" (7:00 PM – 5:00 AM: `moon`
symbol, lavender #B197FC). User-facing copy calls each day's set of stories a "Skim"
("Next Skim: tomorrow at 7:00 AM", "New Skim at 7:00 AM").
The rename touches only what users see. These stay as they were so the installed widget, saved
progress and the stored API key keep working: bundle IDs `com.yulikwok.morningbrief(.widget)`,
App Group `group.com.yulikwok.morningbrief`, URL scheme `morningbrief://`, Keychain service
`com.yulikwok.morningbrief`, Xcode target/scheme names and the `brief.json` cache file.

## Night edition (popover)

From 7:00 PM to 5:00 AM the popover switches to "Night Skim" (moon SF Symbol, accent
#B197FC, panel background rgba(24,22,36,0.88)). Night content: the first unread story,
"This morning's word" (same term as the morning), the next unread story and
"Tomorrow · New Skim at 7:00 AM". No extra API call at night: everything comes from today's
cached brief. WidgetKit timeline entries at 7 PM and 5 AM make the widget switch on its own.

# Topics (Tech, Finance, Stocks, Politics)

Skim covers up to four topics. Each enabled topic gets its own daily Skim: five stories, one
lead ("Big story"), a highlight per story and its own new word. There is no "Mix" topic.

## Topic model (`Shared/SkimTopic.swift`)
Each topic has a name, an RSS feed list, an AI prompt focus, a word-of-the-day domain, its
story categories and an accent colour:

| Topic | Accent | Feeds | Categories | Word of the day |
| --- | --- | --- | --- | --- |
| Tech | #FFD43B yellow | Techmeme, The Verge | AI, Robotics, Apple, Security, Big Tech | a technical term ("supply chain attack") |
| Finance | #69DB7C green | CNBC Economy, BBC Business, CBC Business, WSJ Economy, The Guardian Business, NPR Economy | Economy, Banking, Business, Jobs, Housing, Trade | a finance or economics term ("yield curve") |
| Stocks | #3BC9DB teal | WSJ Markets, CNBC Markets, MarketWatch Top Stories, Investing.com Stock Market News, The Globe and Mail Markets | Markets, Earnings, Deals, Central banks, Companies | a stock market term ("short interest") |
| Politics | #FFA94D orange | by region, below | Canada, US, World | a civics term ("minority government", "filibuster") |

- **Stocks** is market news only. No price data or tickers in the UI, and never buy/sell/hold
  advice, price targets or predictions. Summaries explain what happened and why it matters.
- **Politics** uses orange on purpose: not party red or blue. Region toggles in Settings:
  Canada, US, World (Canada and World on by default; at least one stays on). Sources are a
  balanced mix of reputable outlets from across the spectrum, at least 4 per region:
  - Canada: CBC Politics, Toronto Star Politics, Global News Politics, The Globe and Mail
    Politics, Toronto Sun Politics.
  - US: NPR Politics, Politico, The Hill, PBS NewsHour Politics, WSJ Politics, Fox News
    Politics, Washington Examiner.
  - World: BBC World, The Guardian World, WSJ World, Al Jazeera, DW, France 24.
  The Politics prompt must: summarise neutrally; when a story is contested, say what each
  side says; never give opinions or recommendations; skip opinion and editorial pieces. As a
  second guard, links whose path contains /opinion, /columnists, /columns/, /editorial,
  /commentary, /letters or /op-ed are dropped before the AI sees them (all topics), and so are
  columns titled with the writer's surname in capitals ("MANDEL: …"; "BREAKING:" etc. are kept).
- Feeds were checked on 2026-12-16. Yahoo Finance, CTV, The Telegraph and the National Post
  politics feed did not return items and are not used.

## Daily update
- At 7:00 AM (and on launch/wake when stale) each ENABLED topic is fetched and summarised
  once: one Claude API call per topic, run in parallel. Turning a topic on fetches it right
  away if it has no Skim for today.
- Each topic is cached separately in the App Group: Tech keeps `brief.json` (so existing data
  carries over); the others use `brief-finance.json`, `brief-stocks.json`, `brief-politics.json`
  (and `-previous` copies for "Read yesterday's Skim").
- Each brief stores its topic. Progress is stored per brief: Tech keeps its old IDs
  (`2026-12-16`), the others use `finance-2026-12-16` etc. A day counts toward the streak
  when you finish any one topic.
- Changing the Politics regions applies at the next update ("Refresh now" applies it at once).

## Settings
- A "Topics" card: one switch per topic (Tech on by default; the last enabled topic can't be
  turned off), and under Politics the region switches.
- "Today's Skim" shows one status line per enabled topic.
- Enabled topics and regions are saved in the App Group so the widget can read them.

## Popover
- Topic tabs at the top list only the enabled topics (the row is hidden when only one is on).
  The choice is remembered between launches. They are custom "underline" tabs, not the native
  segmented control:
  - A row of plain text buttons, 20pt apart, left-aligned, with a 1pt divider (#2C2C2E) under
    the whole row.
  - Unselected: 14pt regular, #8E8E93; on hover #C7C7CC. Pointing-hand cursor.
  - Selected: 14pt semibold, #F5F5F7, with a 2pt underline in that topic's accent (Tech
    #FFD43B, Finance #69DB7C, Stocks #3BC9DB, Politics #FFA94D) sitting on top of the divider.
    The underline stays in the topic's colour at night too.
  - The underline slides between tabs (`matchedGeometryEffect`, ~0.2s ease-out); with Reduce
    Motion it fades instead.
  - No system blue, background pill, separators or focus ring, except the app's own focus mark
    when a tab is reached with the keyboard.
  - ⌘1–⌘4 pick the 1st–4th visible tab.
- By day the accent (icon, highlighter, "New word" label, progress dashes, streak squares) is
  the selected topic's colour. The header still says "Morning Skim" / "Night Skim", and in the
  popover that label is in the accent too (topic colour by day, lavender #B197FC at night).
  The widget header label stays #98989D.
- Widget links carry the topic (`morningbrief://story/{id}?topic=finance`,
  `morningbrief://word?topic=…`, `morningbrief://open?topic=…`) and switch the popover to it.
- The menu bar dot shows when any enabled topic has an unseen, unfinished Skim for today.

## Widget
- One topic per widget, chosen with a `WidgetConfigurationIntent` (right-click → Edit "Skim"
  → Topic; default Tech). The kind stays `MorningBriefWidget`, so placed widgets keep working
  and show Tech.
- Header: icon + "Skim · {Topic}" by day ("Night Skim · {Topic}" after 7 PM), with the topic
  name in the accent colour. Same layouts, real sizes and rules as before.
- If the chosen topic is turned off in Settings, the widget says "Turn on {Topic} in Skim".
- Gallery description: "Today's top stories, explained in plain words, plus a new word a day."

## Night (all topics)
After 7 PM every topic switches to Night Skim (moon icon) and the accent becomes lavender
#B197FC for all topics. Night content follows the same rules per topic: the next unread
story in order, "This morning's word" (that topic's word), "Still unread", and the arrival line.

# Widget redesign: "Morning Skim / Night Skim" (replaces the earlier widget design)

## Design principles (follow these strictly)
- Clean and minimal, in Apple's style, but NOT a copy of Apple News.
- One focal point per widget size. **Only the most important text is bold**
  (the headline in large/medium, the term in small), in semibold. Everything else is regular or
  medium weight in grey. No borders, cards, dividers or coloured topic labels,
  except the single hairline noted below.
- The signature detail is a **highlighter mark** on the one key fact in each story.

## Visual tokens
- Widget background: `.containerBackground` with a dark material, tinted
  rgba(28,28,30,0.84) in the morning and rgba(24,22,36,0.88) at night.
- Text: primary #F5F5F7, body #AEAEB2, secondary #8E8E93, header label #98989D.
- Accent: morning = the topic's accent (Tech #FFD43B yellow; see "Topics"), night #B197FC
  (lavender) for every topic. The accent is used ONLY for
  the icon, the highlighter, the "New word" label and the progress dashes.
- Headline font: SF Pro **semibold** (not rounded), slightly tightened:
  `.font(.system(size: X, weight: .semibold))` + `.tracking(-0.2)`. Body text: SF Pro regular.
  (Overview list titles use SF Pro medium with the same tracking, so each screen keeps one
  semibold focal point.)
- Highlighter: the key phrase in primary colour, with an accent-coloured marker behind
  the bottom ~48% of the text (accent at 38% opacity morning, 42% night).
  Build it as an AttributedString or Text concatenation with a background shape;
  it must wrap correctly across lines.
- Progress: 5 small dashes in the header (widget 9×3 pt; popover 14×5 pt), filled with the
  accent for stories read, white at 18% opacity for unread.

## Real widget sizes
The prototype was drawn at ~1.6× scale. These are the real point sizes (they replace the
prototype sizes in the sections below; the popover keeps its own larger sizes):
- Header ("Skim · {Topic}" / "Night Skim · {Topic}"): 11pt medium; icon 12pt; progress dashes 9×3pt.
- Small: label 11pt; term 17pt semibold (max 2 lines); definition 11pt (max 3 lines).
- Medium: headline 15pt semibold (max 2 lines); sentence (`widgetShort`) 12pt (max 2 lines).
- Large: label 11pt; headline 19pt semibold (max 2 lines); summary 13pt (max 3 lines);
  "New word" 10pt / term 13pt medium / definition 11pt; "Next up"/"Then" lines 11pt.
- Padding 16pt; spacing between sections 10–14pt.

## Content changes (AI output)
Extend the brief JSON so each story has:
- `highlight`: an exact substring of `summary` (max ~45 characters) holding the key fact.
- `widgetSummary`: 1–2 plain-English sentences (max ~140 characters) that contain the
  same `highlight` text. Used in the large widget.
- `widgetShort`: ONE sentence, max 80 characters, that contains the full `highlight`.
  Used in the medium widget.
Add one per brief:
- `term`: `{ word, definition (max ~70 characters, plain English), storyId }`,
  a technical term from one of today's stories.
Validate that `highlight` really appears in the text; if not, show no highlight.
**The highlight is never truncated.** If the text would be cut inside or before the end of
the highlight, drop the words after it; if even that doesn't fit, show the sentence
without the highlight.

## Morning edition (5:00 AM – 7:00 PM)
Header: sunrise SF Symbol (`sunrise`) in the accent + "Morning Skim" (15pt, medium, #98989D)
on the left; progress dashes on the right.

- **Large**
  1. Label: "{Topic} · {Weekday}" (14pt regular, #8E8E93)
  2. Lead story headline (the `isBig` story): semibold 29pt, max 2 lines
  3. `widgetSummary` with the highlighted key fact (17pt, #AEAEB2)
  4. (extra space) "New word" (13pt, accent) / term (17pt medium, primary) /
     definition (15pt, #8E8E93)
  5. Pinned to the bottom, after one hairline (white at 8% opacity):
     "Next up · {headline}" and "Then · {headline}" (15pt regular, labels in #8E8E93),
     single line each, truncated
- **Medium**: header, then the lead headline (semibold 24pt, max 2 lines), then
  `widgetShort` with the highlight (17pt).
- **Small**: "New word" (13pt accent), the term (semibold 25pt), the definition (15pt #8E8E93).
  No header.

## Night edition (7:00 PM – 5:00 AM)
Same layout and rules, with: moon SF Symbol (`moon`), "Night Skim", lavender accent,
night background tint. Content:
- Large/Medium lead = the first UNREAD story of today (if all are read, show the lead
  story again with "You read everything today" as the label).
- The word section is labelled "This morning's word" (same term; no new API call).
- Bottom lines: "Still unread · {headline}" (or hide it if none) and "Tomorrow · New Skim at 7:00 AM".
- Small: "This morning's word" + the term + definition.
No extra API calls at night: everything comes from today's cached brief.

## Gallery
- Name: "Skim". Description: "Today's top stories, explained in plain words,
  plus a new word a day." Families: small, medium, large. Configurable topic (see "Topics").

## Behaviour
- Timeline entries at 5:00 AM, 7:00 AM (new brief) and 7:00 PM, plus a reload when stories
  are marked read in the app.
- Tapping the lead story deep-links to it (`morningbrief://story/{id}`); tapping "Next up",
  "Then" or "Still unread" opens that story; tapping the term opens the Word card
  (`morningbrief://word`); tapping elsewhere opens the overview.
- Progress dashes are lit by position: one dash per story in reading order, lit if that story
  is read (reading only story 3 lights the third dash). Same in the popover header.
- The widget and the popover pick the brief with one rule (`SharedStore.briefToShow`): fresh
  sample stories in sample mode, otherwise the saved real brief. The app always saves its
  sample-mode choice to the App Group so the widget follows it.
- From 5:00 AM, if the saved brief is from an earlier day, the widget shows a message instead of
  yesterday's stories: "Your Skim arrives at 7:00 AM" (before 7) or "Today's Skim is on its way"
  (after 7, until the app saves the new one), with no progress dashes. Night (7 PM – 5 AM) still
  shows the day's brief on purpose.
- The arrival line says "Today · New Skim at 7:00 AM" from midnight to 7:00 AM and "Tomorrow · …"
  otherwise, in the widget and the Night popover.

## App behaviour (keep it predictable)
- Next/Back always move one story in order (1→2→3→4→5), never skipping read stories.
  On the last story, Next goes to the Done screen.
- A story is marked read after it has been open for 3 seconds (with the panel open).
- Dates show "Today" or "Yesterday" relative to when the brief was made; older stories
  show a short date ("Nov 18"). Sample stories are dated today.
- Word card: the term (bold), its definition, one plain-English example sentence
  (`term.example` in the AI JSON) and a secondary link "From: {story headline}".
- Remove from the old widget: level, streak, progress bar, coloured topic labels,
  the 4-row headline list.

## Popover consistency
Apply the same tokens to the popover: SF Pro semibold headlines (tracking -0.2), the highlighter on the
key fact in the story view, accent colours by time of day (yellow/lavender), the
sunrise/moon icon and the name in the header, and the same "only one bold thing" rule.

## Quality checks before committing
- Xcode previews for small, medium and large × Morning and Night (6 previews),
  using the sample stories, checked at real widget size.
- Check that text never clips: long headlines truncate at 2 lines, the summary at 3 lines.
- VoiceOver: the dashes read as "N of 5 stories read"; the highlight is read normally.
- Contrast: all text at least 4.5:1 against the background.
- Commit with a clear message. **I'm the only author; no Co-Authored-By or AI
  attribution lines.**
