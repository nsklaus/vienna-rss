# Vienna fork

modified Vienna.. removing useless stuff, tweaking here and there.

Forked from [ViennaRSS/vienna-rss](https://github.com/ViennaRSS/vienna-rss) master at `667c69ad`
(after 3.11.0 Beta 5, September 2026).

## Patches:

- **Show media:thumbnail at top of articles (YouTube feeds)** — Vienna didn't display the video 
  thumbnail provided by YouTube feeds; it's now shown above the article text. 
- **No YouTube shorts nor upcoming videos** — shorts never arrive; a scheduled live or premiere only
  arrives once it can be watched, dated from its start.
- **Allow hiding the preview pane in vertical layout too** — upstream only allowed it in
  horizontal layout.
- **Every visible column in vertical layout** — the second line of each article shows all the
  checked columns (Date Published included), not only folder, last update and author.
- **Unread titles in accent color, read titles dimmed** — read/unread visible at a glance; the
  bold setting now applies to all articles. i like bold.. what can i say.. Selected articles
  stay readable when the contextual menu is open.
- **Remove single-key shortcuts** — every shortcut uses a modifier key, like standard macOS apps;
  arrows expand/collapse folders, Tab cycles panes, an article always stays selected.
- **Menu shortcuts** — ⌘U toggles read/unread, ⇧⌘U next unread,
  ⌥⌘U first unread, ⌘O opens the article.
- **Double-click opens the article like ⌘O** — same behavior as Open Article Page.
- **Mark read when opening in a browser** — a checkbox in Preferences > Advanced decides it;
  upstream tied it to the "After a short delay" setting.
- **The filter applies at once** — with Unread (or Flagged) on, an article marked read (or
  unflagged) leaves the list right away, and the next one gets selected.
- **Toggle Read toolbar button** — available in Customize Toolbar; toggles read/unread on the
  selected articles, like ⌘U.
- **Folder order no longer gets scrambled** — upstream issue #1824: when the stored manual order
  was found inconsistent at launch, Vienna fell back to a random order and saved it. Order
  changes are now written in a single transaction, and an inconsistent order is repaired
  (valid part kept, missing folders appended) instead of being thrown away.
- **Single article in the preview pane** — with several articles selected, the preview shows only
  the last one selected instead of stacking them all; commands still apply to the whole selection.
- **No empty selection** — a click in the empty area of the article list keeps the selected article.
- **No Share plugins** — Mastodon, Buffer, Evernote, Facebook, Hootsuite, Instapaper, Pinboard,
  Wallabag and X are gone.
- **No full HTML mode** — the preview always shows the feed's content, never the article's web page.
- **No internal browser** — no tabs, no address bar: the preview is a plain web view, and every link
  opens in the default browser.
- **No JavaScript** — always off for article content; the setting and `script.js` styles are gone.
- **No Unified layout** — only the Horizontal and Vertical layouts remain.
- **Default style only** — the other styles, the Style menu and the toolbar button are gone.
- **Images fit the preview pane** — they shrink when the pane is too narrow or too short, and never
  grow past their own size.
- **No built-in help** — the Help menu only keeps the link to the web site.
- **No updater** — Sparkle is gone, with the Check for Updates menu item and the Updates preferences;
  the fork never downloads anything from upstream.

## Building

No need to open Xcode (it just has to be installed):

- `make` — release build, in `Build.noindex/Build/Products/Deployment/Vienna.app`
- `make debug` — debug build, in `Build.noindex/Build/Products/Development/Vienna.app`
- `make clean` — removes `Build.noindex/`

Builds are ad-hoc signed, and `Build.noindex/` is ignored by Spotlight.

![vienna1](/screenshots/vienna1.png)

![vienna2](/screenshots/vienna2.png)
