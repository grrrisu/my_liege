---
name: ui
description: 'My Liege UI conventions: when to use daisyUI and when to write components by hand, the allowed colour classes and their meanings, mana colours, fonts, the paper grain, Tailwind pitfalls, and how to check a UI change in the browser. Use when: changing any template, LiveView markup, layout or component; editing app.css, colours, fonts or the daisyUI theme; adding a colour, font or component style; reviewing a UI change.'
---

# My Liege UI

The look is a manuscript on parchment: warm paper, ink, heraldic colours, a blackletter
display face. Everything below serves that look and keeps it consistent.

The living reference is the **/theme** page (`lib/my_liege_web/live/theme_live.ex`). Open
it to see every colour, font and component style. When you add a colour, font or
component style, add it there too.

## daisyUI and hand-written components

daisyUI provides the theme (`myliege`, the only one) and its basic building blocks:
`btn`, `badge`, `alert`, `card`, `checkbox`, `range`, `input` and similar. Use them.
Anything specific to the game (the map, worker tokens, manameter, panels) is written by
hand with Tailwind, using the theme colours below.

There is no dark mode and no theme switcher; `<html data-theme="myliege">` is fixed in
`root.html.heex`. Don't add `dark:` classes.

## Colours

Never use Tailwind palette colours (`red-600`, `zinc-900`, `green-100`, ...). Use:

- **Theme roles**: `primary` (royal purple, the main action), `secondary`, `accent` (gilt;
  fills only, too faint for text on parchment), `neutral` (ink), `info`, `success`,
  `warning`, `error`, `base-50` (page), `base-100/200/300`, `base-content`. Each has a
  `-content` colour for text on it: `bg-primary text-primary-content`.
- **Custom colours** from `@theme` in `assets/css/app.css`: `parchment`, `vellum`,
  `aged-paper`, `paper-light`, `ink`, `ink-soft`, `gold`, `gold-dark`, `terracotta`,
  `olive`, `heraldic-blue`, `wine`, `royal-plum`.

Meanings in the game UI:

| Meaning | Class |
|---|---|
| shortfall, loss, danger, game over | `text-error` |
| gain, met, safe | `text-success` |
| chosen / selected (toggle buttons, workers) | `bg-neutral text-neutral-content`, `ring-neutral`, `outline-neutral` |
| hover on a bordered button | `hover:bg-base-200` |
| secondary text | `text-ink-soft` or `opacity-60` |
| the one main action on a screen | `bg-primary text-primary-content` |

### Mana colours

The five game colours (`:red`, `:blue`, `:green`, `:yellow`, `:violet`) are the
`--color-mana-*` tokens in `app.css`, each pointing at a palette colour (red → `wine`,
blue → `heraldic-blue`, green → `olive`, yellow → `gold`, violet → `royal-plum`).

In Elixir, **always** get the class from `mana_bg/1`
(`lib/my_liege_web/components/mana_components.ex`, imported everywhere):
`class={["h-3 w-3 rounded-sm", mana_bg(colour)]}`. `mana_bg(nil)` gives faded ink.
Never build `"bg-mana-#{colour}"`: Tailwind only generates classes it finds written out
in full in the source.

To change a mana colour, edit its line in the `@theme inline` block; nothing else.

### Adding a custom colour

Add it in **both** places in `app.css`: the `daisyui-theme` block (the theme's value)
and the `@theme { ... }` block (which creates `bg-x`, `text-x`, ...). Then add a swatch
to `@custom_swatches` in `theme_live.ex`.

## Type

- **Grenze Gotisch** (`font-gothic`): `h1` and `h2` get it automatically; also the site
  name. Display text only, never paragraphs or tables.
- **Alegreya** (`font-body`): the page default; no class needed.
- Numbers are already even and equal-width on the whole page (`lnum` + `tnum` on
  `body`), so tables line up. Tailwind's `tabular-nums` etc. still work on top.

Fonts are `.woff2` files in `priv/static/fonts/`, declared with `@font-face` in
`app.css`. Keep the OFL licence file next to the Alegreya fonts.

## Paper grain

- Page background: `body` carries ink-fleck grain (`--paper-grain`) over `base-50`.
  Strength is the `opacity='0.2'` inside that SVG.
- Any surface with its own background: add `paper-grain`, e.g. `bg-base-200 paper-grain`.
- Alerts, badges, checkboxes and filled buttons get daisyUI's own grain from
  `--noise: 1` in the theme. `--noise: 0` turns all grain off.

## Tailwind and daisyUI pitfalls

- **Write class names out in full** in the source, never assemble them from strings.
  Keep lookups in a map or function of literal strings (see `mana_bg/1`).
- **One background per state.** Don't put two `hover:bg-*` (or two `bg-*`) on the same
  element and hope the right one wins; the CSS order decides, not the class order. Use
  `if(@selected, do: "bg-neutral ... hover:bg-ink-soft", else: "hover:bg-base-200")`.
- daisyUI sets the `background` shorthand on `:root`, which wipes any image there. The
  page background is changed through `--root-bg`; grain goes on `body`.
- VS Code's CSS linter flags `@theme`, `@utility`, `@plugin`: those warnings are
  harmless. Check the real result with `mix tailwind my_liege`.

## Checking a UI change

Tests prove elements exist, not that they look right. Before calling UI work done, take a
screenshot of each changed page and look at it. With the dev server on port 4000:

```sh
OUT="$(mktemp -d)"
( "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome" --headless=new \
    --disable-gpu --hide-scrollbars --user-data-dir="$OUT/profile" \
    --window-size=1300,900 --timeout=4000 \
    --screenshot="$OUT/page.png" http://localhost:4000/game >/dev/null 2>&1 & )
for i in $(seq 1 30); do [ -s "$OUT/page.png" ] && break; sleep 1; done
pkill -f "$OUT/profile"
echo "$OUT/page.png"
```

Then read the PNG. Use `--timeout` (real time), **not** `--virtual-time-budget`: virtual
time stalls while network requests are open, and LiveView pages always hold a websocket
(plus the dev live-reload socket), so Chrome often never takes the screenshot. The
background run, own profile and polling loop keep a stuck Chrome from blocking you.

Finish with `mix precommit`.
