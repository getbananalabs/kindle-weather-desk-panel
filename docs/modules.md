# Write a module

A module is a screen in its own folder. Copy the folder to `weatherpanel/modules` on the Kindle, start the panel again and the screen is there. The name of the folder may have only small letters, such as `week`.

| File | What it is |
|---|---|
| `module.lua` | The code. It returns a table with the function `draw` |
| `texts.lua` | The texts in all languages |
| `icon` | 48 × 48 pixels for the button. Draw it as SVG in `TABS` in `tools/assets/icons.mjs` and run `npm run build`. Without it, the button has only its name |
| anything else | Data of the module. Files such as `names-en.txt` and `names-cs.txt` are for one language each |

## An example

`modules/week/texts.lua`:

```lua
return {
  en = { name = "Week of the year", tab = "Week", title = "Week %d" },
  cs = { name = "Týden v roce", tab = "Týden", title = "%d. týden" },
}
```

`name` is for the settings and `tab` for the button, so keep `tab` short. A text that is missing in a language is taken from English.

`modules/week/module.lua`:

```lua
local M = { offline = true }

function M.draw(p)
  local week = tonumber(os.date("!%V", p.now + p.offset))
  p.canvas.text("title", 60, 87, p.own.title:format(week))
  p.canvas.rect(60, 500, 1328 * week / 53, 40, 0)
end

return M
```

## What a module returns

| Field | Meaning |
|---|---|
| `draw(p)` | Draws the screen. It may return a line of text for the bottom of the screen. To show only a message, return `nil` and a table with a title and a text |
| `fetch(context)` | Downloads data of its own, each time the panel downloads the weather. Optional |
| `tap(context, x, y)` | Called after a tap on the screen. Return `true` to draw the screen again, `"next"` if it goes on in the right half like a book, or `false` and the panel downloads new data as usual. Optional |
| `rows(config, store)` | Rows for the settings under **Options**. See `modules/book/module.lua`. Optional |
| `offline` | `true` if the screen makes sense without the weather |
| `full` | `true` if the screen fills everything, like the picture. Then it has a menu instead of the bar |

The panel draws the other screens ahead, so that a tap only shows them. It uses a copy of the state folder and of the settings for that. What `draw` saves there counts only when the page is really shown. After `"next"`, the following page is drawn ahead too.

If a module fails, only its own screen says so. The reason is in `log.txt`.

## What `draw` gets

The screen is 1448 × 1072, or 976 high when the bar is shown; then `p.bar` is `"bar"`. Keep 60 pixels free at the left and right, and the top right corner for the gear.

| Field | Meaning |
|---|---|
| `p.canvas` | Drawing: `text(style, x, y, text, align)`, `rect(x, y, width, height, gray)`, `line`, `disc`, `graph`, `width`, `wrap`, `shorten`. Gray goes from 0, black, to 255. Everything is in `draw.lua`, the styles of text are in `tools/assets/styles.mjs` |
| `p.own` | Texts of the module in the language of the panel |
| `p.texts` | Texts of the panel, with names of days and months |
| `p.now`, `p.offset`, `p.stamp` | The time in seconds since 1970, the difference from UTC in seconds, and the local time such as `2027-05-14T10:12` |
| `p.conf` | The settings |
| `p.state` | A folder in memory where `fetch` leaves its data |
| `p.folder`, `p.in_language("names")` | The folder of the module, and its file for the language, here `names-en.txt` |
| `p.extra` | `lat`, `lon` and other numbers known after the download |

`format.lua` writes times, dates and temperatures the way the user chose.

## What `fetch` gets

| Field | Meaning |
|---|---|
| `context.download(url)` | JSON over plain HTTP. Returns the decoded data and its text |
| `context.secure(url)` | Text over HTTPS. The servers the panel trusts are decided by `assets/certificates.txt` |
| `context.state`, `context.conf`, `context.now`, `context.lat`, `context.lon`, `context.offset` | As above |
| `context.keep(name, text)` | Saves a file that is still there after a restart. Use it for data that is large and seldom changes, because the memory of the Kindle wears out |
| `context.note(text)` | A line in `log.txt` |

Do not download more than you need and never put anything private into an address.

## Try it on a computer

```sh
npm run preview   # the screens of this project
npm test          # checks that texts fit and that all languages are complete
npm run modules   # packs the modules for a release and writes their fingerprints to catalog.lua
```

The Kindle downloads only modules listed in `catalog.lua`, which is a part of the panel. A module copied by hand needs no entry there, and the panel never changes it. A module can do everything the panel can, so copy only those you trust.

If you made something others would like, open a pull request.
