# Add a language

1. Copy `kindle/weatherpanel/lang/en.lua` to a new file named after the language, for example `de.lua`, and translate the texts. Keep `%s` and `%d` where they are; `%%` prints a percent sign.
2. Set `point` to the decimal mark, a comma or a period.
3. Add the language to `kindle/weatherpanel/lang/languages.lua`, so it appears in the settings. The window has room for three.
4. If the language needs letters that English and Czech do not have, add them to `LETTERS` in `tools/assets/styles.mjs` and run `npm run build`. The typeface covers languages written in the Latin alphabet.
5. Translate the texts of the modules too: each has a file `texts.lua` with one section per language. Until you do, they are in English.
6. Add the language to the test that begins with `fits in every language` in `tests/fits-weather.test.mjs` and run `npm test`. It draws the panel all year round and reports texts that do not fit.
7. Look at the result with `npm run preview`.

Two modules have a file with data for every language. The Kindle downloads only the one it needs, and English if there is none for its language.

- `modules/history/events-de.txt` holds the events, one on a line: month and day, year, text, separated by tabs. `tools/build-history.mjs` collects suggestions from Wikipedia and checks the finished selection.
- `modules/picture/captions-de.txt` holds the names of the pictures: month and day, title, author, year and a few words about the work, separated by tabs. The words have to fit on two lines of the screen, `npm test` checks that.

Run `npm run modules` at the end. Books for the language go to `books` and its list `books.json`. Give a book with a long title a `short` one for the settings, `npm test` checks that it fits.

Name days are optional. A language that has them sets `names`, a table of months and days like `names_cs.lua`, and `nameday`, the sentence for today and tomorrow.
