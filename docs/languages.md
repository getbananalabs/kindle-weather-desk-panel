# Add a language

1. Copy `kindle/weatherpanel/lang/en.lua` to a new file named after the language, for example `de.lua`, and translate the texts. Keep `%s` and `%d` where they are; `%%` prints a percent sign.
2. Set `point` to the decimal mark, a comma or a period.
3. Add the language to `kindle/weatherpanel/lang/languages.lua`, so it appears in the settings. The window has room for three.
4. If the language needs letters that English and Czech do not have, add them to `LETTERS` in `tools/assets/styles.mjs` and run `npm run build`. The typeface covers languages written in the Latin alphabet.
5. Add the language to the test that begins with `fits in every language` in `tests/screen.test.mjs` and run `npm test`. It draws the panel all year round and reports texts that do not fit.
6. Look at the result with `npm run preview`.

The screen with history needs its own file with events, `assets/history-de.txt`, one event on a line: month and day, year, text, separated by tabs. Set `file` in the section `history` of your language to `de`. Until the file exists, the panel shows the events in English. `tools/build-history.mjs` collects suggestions from Wikipedia and checks the finished selection.

The names of the pictures of the day are in `assets/pictures-en.txt`: month and day, title, author, year and a few words about the work, separated by tabs. The words have to fit on two lines of the screen, `npm test` checks that. Translate a copy of it and set `file` in the section `picture` of your language to its name.

Name days are optional. A language that has them sets `names`, a table of months and days like `names_cs.lua`, and `nameday`, the sentence for today and tomorrow.
