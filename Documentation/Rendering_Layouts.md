# Rendering & Layouts

## Layouts

The main window shows the folder list, the article list and a preview pane. The preview pane sits either below the
article list or to its right (Bottom and Right, in the View menu); the two layouts differ only in the orientation of
that split.

## WebKit Integration & Content Conversion

Articles are shown in a `WKWebView`, in one of two ways:

1.  **Article Converter:** builds the page from the feed data, not from the site's HTML: the article's fields (defined
    by `Article+Tags`) fill a custom HTML template styled with CSS, the article style chosen in the preferences.
2.  **Browser Original Mode:** loads the article's own web page in the `WKWebView`, exactly as the site renders it.
