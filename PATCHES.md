# Patches

What this fork changes in Vienna, one entry per patch.

## YouTube feeds

- **Show media:thumbnail at top of articles (YouTube feeds)** — Vienna didn't display the video 
  thumbnail provided by YouTube feeds; it's now shown above the article text.
- **No YouTube shorts nor upcoming videos** — shorts never arrive; a scheduled live or premiere only
  arrives once it can be watched, dated from its start.
- **Minimum YouTube video length** — videos shorter than a set length (5 minutes by default) never
  arrive; Preferences > Feeds has it, along with a checkbox for rejecting shorts.
- **Unknown YouTube videos are put to you** — the shorts and minimum-length filters need YouTube to
  describe the video, and its answer sometimes comes back empty (it throttles bursts of requests);
  such a video used to slip through, shorts included. It is now checked again at each refresh, and
  if YouTube still has not described it a day after the first empty answer, Vienna shows its title
  and feed and asks whether to accept it, reject it, or ask again the next day. A video YouTube
  describes is never concerned.

## Reading

- **Allow hiding the preview pane in vertical layout too** — upstream only allowed it in
  horizontal layout.
- **Article list in rows, like Mail** — one row per article in both layouts, the layout only placing
  the preview below or beside the list: unread dot, title with the flag and enclosure icons, then a
  line with the other checked columns (Date Published included), and the summary and link when
  checked. No column headers; Sort By sorts. The selection colors are the system's. View > Preview
  Pane (Bottom, Right) replaces Layout, and View > Show in List replaces Columns.
- **Optional row stripes** — Preferences > Appearance > Alternate row colors turns the alternating
  background of the article list on or off.
- **Unread titles in accent color, read titles dimmed** — read/unread visible at a glance; the
  bold setting now applies to all articles. i like bold.. what can i say..
- **The filter applies at once** — with Unread (or Flagged) on, an article marked read (or
  unflagged) leaves the list right away, and the next one gets selected.
- **No empty selection** — a click in the empty area of the article list keeps the selected article.
- **Single article in the preview pane** — with several articles selected, the preview shows only
  the last one selected instead of stacking them all; commands still apply to the whole selection.
- **Images fit the preview pane** — they shrink when the pane is too narrow or too short, and never
  grow past their own size; the header above them is counted, however many lines the title takes.
- **Remove single-key shortcuts** — every shortcut uses a modifier key, like standard macOS apps;
  arrows expand/collapse folders, Tab cycles panes, an article always stays selected.
- **Menu shortcuts** — ⌘U toggles read/unread, ⇧⌘U next unread,
  ⌥⌘U first unread, ⌘O opens the article.
- **Double-click opens the article like ⌘O** — same behavior as Open Article Page.
- **Double-click acts only on a selected row** — in every list, a double-click in the empty area or
  on a row the first click did not select (as when the window was inactive) does nothing.
- **Mark read when opening in a browser** — a checkbox in Preferences > Articles decides it;
  upstream tied it to the "After a short delay" setting.
- **Toggle Read toolbar button** — available in Customize Toolbar; toggles read/unread on the
  selected articles, like ⌘U.
- **No Enclosure line in the article header** — the preview header shows only From and Date.
- **Publication date in the article header** — the preview header shows the date the article was
  published, the one the article list shows and sorts by, instead of its last update.
- **Tab keeps cycling after a layout change** — switching between the horizontal and vertical
  layouts, or closing the filter bar while it had the focus, now gives the focus back to the article
  list instead of its container, which ignored Tab.
- **Ignore old articles** — Preferences > Feeds sets an age (one week to three months) past which
  new articles never arrive, first subscription included; articles already in the database stay.
- **Tidier preferences** — four tabs (General, Feeds, Articles, Appearance) instead of
  Advanced; settings grouped under right-aligned labels with separator lines, and the window takes
  the size of the selected tab.
- **Activity window sorted by name** — the feeds are listed by name from the start, kept in order
  as they refresh; a click on the Status header sorts by status.
- **Refresh spinner only while refreshing** — selecting a folder no longer shows the spinner on its
  row while its articles load.
- **Roomier subscription sheets** — New Subscription and Edit Subscription are 500 points wide and
  can be resized; their URL field uses the normal text size instead of the small one.

## Removed

- **No Share plugins** — Mastodon, Buffer, Evernote, Facebook, Hootsuite, Instapaper, Pinboard,
  Wallabag and X are gone.
- **No full HTML mode** — the preview always shows the feed's content, never the article's web page.
- **No internal browser** — no tabs, no address bar: the preview is a plain web view, and every link
  opens in the default browser.
- **No JavaScript** — always off for article content; the setting and `script.js` styles are gone.
- **No Unified layout** — the article list always comes with its preview pane, at the bottom or
  on the right.
- **Default style only** — the other styles, the Style menu and the toolbar button are gone.
- **No built-in help** — the Help menu only keeps the link to the web site.
- **No updater** — Sparkle is gone, with the Check for Updates menu item and the Updates preferences;
  the fork never downloads anything from upstream.
- **No manual folder order** — the sidebar is always sorted by name, kept in order as subscriptions
  are added, renamed or moved; View > Order By, the "reset folder sort" AppleScript command and the
  stored manual order are gone (the database drops its columns when upgraded).
- **macOS 26 or later** — the code paths, images and workarounds kept for older systems are gone.
- **No Open Reader sync** — the Syncing preferences, the menu item and the synced folders are gone (the
  database drops them when upgraded).
- **No plugins and no blogging** — the web searches of the search field, the feed-source shortcuts of
  the subscribe sheet, the blog editor and plugin installation are gone.
- **No AppleScript** — the scripting dictionary, the Scripts menu and its folder are gone; feed: links still
  open the subscribe sheet.
- **No cached feed sources** — a refresh no longer writes the raw feed to disk, and the Info panel loses
  its Open Cached File button.
