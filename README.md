# Vienna fork

modified Vienna.. removing useless stuff, tweaking here and there.

Forked from [ViennaRSS/vienna-rss](https://github.com/ViennaRSS/vienna-rss) master at `667c69ad`
(after 3.11.0 Beta 5, September 2026).

The list of patches is in [PATCHES.md](PATCHES.md).

## Building

No need to open Xcode (it just has to be installed):

- `make` — release build, in `Build.noindex/Build/Products/Deployment/Vienna.app`
- `make debug` — debug build, in `Build.noindex/Build/Products/Development/Vienna.app`
- `make clean` — removes `Build.noindex/`

Builds are ad-hoc signed, and `Build.noindex/` is ignored by Spotlight.

![vienna1](/screenshots/vienna1.png)

![vienna2](/screenshots/vienna2.png)
