-- The screen with a book: every day the next page. A tap on the right half turns a page, on the left half goes back.
-- Books are in the folder "books" of the panel: the first line is the title, the second one the author, "# " begins
-- a chapter, every other line is a paragraph and "* * *" a break. Any text file works, without chapters too.
local files, modules = require("files"), require("modules")
local M = { offline = true }

local LEFT, RIGHT, GAP = 60, 1388, 72
local WIDTH = (RIGHT - LEFT - GAP) / 2
local TOP, LINE, INDENT = 196, 48, 36
local LEAST = .7 -- a page may end this early to finish a sentence
local LONGEST = 2000000 -- bytes of a book

-- Files that are not in UTF-8 are taken as Windows-1250, usual for older Czech texts. Letters from byte 128 on
local WINDOWS = "€ ‚ „…†‡ ‰Š‹ŚŤŽŹ ‘’“”•–— ™š›śťžź ˇ˘Ł¤Ą¦§¨©Ş«¬ ®Ż°±˛ł´µ¶·¸ąş»Ľ˝ľżŔÁÂĂÄĹĆÇČÉĘËĚÍÎĎĐŃŇÓÔŐÖ×ŘŮÚŰÜÝŢßŕáâăäĺćçčéęëěíîďđńňóôőö÷řůúűüýţ˙"
local function decode(text)
  local rest = text:sub(1, 20000):gsub("[\128-\255]+$", "") -- a letter may be cut there
  rest = rest:gsub("[\194-\223][\128-\191]", ""):gsub("[\224-\239][\128-\191][\128-\191]", ""):gsub("\240[\128-\191][\128-\191][\128-\191]", "")
  if not rest:find("[\128-\255]") then return text end
  local letters, code = {}, 128
  for letter in WINDOWS:gmatch("[^\128-\191][\128-\191]*") do letters[string.char(code)], code = letter, code + 1 end
  return (text:gsub("[\128-\255]", letters))
end

local function folder() return (os.getenv("PANEL_BOOKS") or modules.HOME .. "/books") .. "/" end

-- All books there are: { id, title, author }
local function shelf()
  local list, listing = {}, io.popen("ls '" .. folder() .. "' 2>/dev/null")
  for name in listing:lines() do
    local id = name:match("^([%w%-_]+)%.txt$") -- other names could not be stored in the settings
    local file = id and io.open(folder() .. name)
    if file then
      local title, author = file:read("*l"), file:read("*l")
      file:close()
      title, author = decode((title or id) .. "\n" .. (author or "")):gsub("^\239\187\191", ""):gsub("\r", ""):match("^(.-)\n(.*)$")
      list[#list + 1] = { id = id, title = title, author = author }
    end
  end
  listing:close()
  return list
end

-- Places in all books: id > { byte, day when the page was turned }
local function places(conf)
  local all = {}
  for id, at, day in (conf.BOOK_PLACES or ""):gmatch("([%w%-_]+):(%d+):(%d+)") do all[id] = { at = tonumber(at), day = day } end
  return all
end
local function save_place(config, id, at, day)
  local all, list = places(config.conf), {}
  all[id] = { at = at, day = day }
  for name, place in pairs(all) do list[#list + 1] = string.format("%s:%d:%s", name, place.at, place.day) end
  table.sort(list)
  config.choose("BOOK_PLACES", table.concat(list, " "))
end

-- The chosen book, or the first one when nothing was chosen
local function chosen(conf)
  local books = shelf()
  for _, book in ipairs(books) do if book.id == conf.BOOK then return book end end
  return books[1]
end

-- The text, where its third line begins, and whether it is wrapped: in files from elsewhere lines are often cut
-- at 70 characters and an empty line divides the paragraphs. Otherwise each line is a paragraph
local function read(book)
  local text = decode((files.read(folder() .. book.id .. ".txt") or ""):sub(1, LONGEST)):gsub("\r\n?", "\n")
  local _, start = text:find("^[^\n]*\n[^\n]*\n")
  start = (start or 0) + 1
  local lines, joined, longest, before = 0, 0, 0, false
  local sample = text:sub(start, start + 20000)
  for line in sample:gmatch("([^\n]*)\n?") do
    local full = line:find("%S") ~= nil
    if full then lines, longest = lines + 1, math.max(longest, #line) end
    if full and before then joined = joined + 1 end
    before = full
  end
  return text, start, sample:find("\n%s*\n%s*%S") and longest < 200 and joined > lines / 4
end

-- The paragraph that begins at a byte or is cut by it: kind, where its words begin, where it ends, the next one
local function paragraph(text, at, wrapped)
  at = text:find("%S", at)
  if not at then return nil end
  local function end_of_line(from) return (text:find("\n", from, true) or #text + 1) - 1 end
  local kind = text:find("^# ", at) and "chapter" or text:find("^%* ?%* ?%*", at) and "break" or "text"
  local last = end_of_line(at)
  while wrapped and kind == "text" and last < #text and not text:find("^\n[^%S\n]*\n", last) and not text:find("^\n# ", last)
    and text:find("%S", last + 1) do
    last = end_of_line(last + 2)
  end
  return kind, kind == "chapter" and at + 2 or at, last, last + 1
end

-- Words with their places. A Czech preposition of one letter stays on the line with the next word,
-- and a word wider than the column is divided, after a hyphen if it has one
local function words(text, measure)
  local at = 1
  return function()
    local from, last = text:find("%S+", at)
    local first = last
    while last and text:find("^[^%w%s]*[KkSsVvZzOoUu]%s", from) and last - from < 4 do
      local _, further = text:find("^%s+%S+", last + 1)
      if not further then break end
      last = further
    end
    if not from then return nil end
    local word = text:sub(from, last):gsub("%s+", " ")
    if measure(word) > WIDTH then
      word, last = text:sub(from, first), first
      if measure(word) > WIDTH then
        local cut, letter = 0, 0
        for part in word:gmatch("[^\128-\191][\128-\191]*") do
          if letter > 0 and measure(word:sub(1, letter + #part)) > WIDTH then break end
          letter = letter + #part
          if part == "-" then cut = letter end
        end
        last = from + math.max(1, cut > 0 and cut or letter) - 1
        word = text:sub(from, last)
      end
    end
    at = last + 1
    return from, word, at
  end
end

-- One page from a byte: lines { column, y, x, text, style } and the byte where the next page begins.
-- measure gives the width of a word, with a memory
local function compose(text, start, bottom, measure, wrapped)
  local rows = math.floor((bottom - TOP) / LINE)
  local lines, ends, row, at = {}, nil, 0, start
  local total = rows * 2
  local space, first = measure(" "), select(2, text:find("^[^\n]*\n[^\n]*\n%s*%S")) -- where the book begins
  while true do
    local kind, from, last, following = paragraph(text, at, wrapped)
    if not kind then return lines, nil, row end
    if kind == "chapter" then
      if at ~= start and row > 0 then return lines, from - 2, row end
      at = following -- its name is in the header
    elseif kind == "break" then
      if row > 0 and row % rows ~= 0 and row < total then
        lines[#lines + 1] = { row = row, x = WIDTH / 2, text = "* * *", center = true }
        row = row + 1
      end
      at = following
    else
      local x, line = (from == 1 or text:sub(math.max(1, from - 40), from - 1):find(wrapped and "\n%s*\n%s*$" or "\n%s*$") or from == first) and INDENT or 0, {}
      local line_x, words_from = x, from
      local function finish(next_word)
        if #line > 0 then
          lines[#lines + 1] = { row = row, x = line_x, text = table.concat(line, " ") }
          row, line, line_x, x = row + 1, {}, 0, 0
        end
        if row >= total then return next_word end
      end
      for word_at, word, after in words(text:sub(from, last), measure) do
        local w = measure(word)
        if #line > 0 and x + w > WIDTH then
          if finish() or row >= total then
            words_from = from + word_at - 1
            -- better the end of a sentence than the middle of it
            if ends and ends.row >= total * LEAST then
              for i = #lines, 1, -1 do if lines[i].row > ends.row then lines[i] = nil end end
              lines[#lines].text = ends.text
              return lines, ends.next, ends.row + 1
            end
            return lines, words_from, row
          end
        end
        line[#line + 1] = word
        x = x + w + space
        if word:find("[%.%?!]$") or word:find("[%.%?!][\"'%)]$") or word:find("[%.%?!]\226\128[\148\153\156\157]$") then
          ends = { row = row, text = table.concat(line, " "), next = from + after - 1 }
        end
      end
      finish()
      ends = { row = row - 1, text = lines[#lines].text, next = following }
      if row >= total then return lines, following, row end
      at = following
    end
  end
end

-- The name of the chapter in which a byte is, and where the chapter begins
local function chapter(text, start, at)
  local name, from, search = nil, start, 1
  while true do
    local a, b, title = text:find("\n# ([^\n]*)", search)
    if not a or a >= at then
      if a and a + 1 <= at then name, from = title, a + 1 end
      return name, from
    end
    name, from, search = title, a + 1, b
  end
end


local function measurer(canvas)
  local known = {}
  return function(word)
    known[word] = known[word] or canvas.width("body", word)
    return known[word]
  end
end

-- Where the page before the one at a byte begins: pages of the chapter from its beginning
local function previous(text, start, at, bottom, measure, wrapped)
  local _, from = chapter(text, start, at - 1)
  local page = from
  while true do
    local _, following = compose(text, page, bottom, measure, wrapped)
    if not following or following >= at then return page end
    page = following
  end
end

function M.draw(p)
  local canvas, texts, config = p.canvas, p.own, p.config
  local book = chosen(p.conf)
  if not book then return nil, texts.missing end
  local text, start, wrapped = read(book)
  local bottom, measure = p.bar and 916 or 1000, measurer(canvas)
  local place, day = places(p.conf)[book.id], p.stamp:sub(1, 10):gsub("-", "")
  local at = place and place.at <= #text and math.max(start, place.at) or start -- a shorter file may have replaced it
  local turn = tonumber(files.read(p.state .. "/book_turn") or "") or 0 -- a tap asked for it
  os.remove(p.state .. "/book_turn")
  if place and place.day < day and turn == 0 then turn = 1 end

  local lines, following
  if turn < 0 and at > start then at = previous(text, start, at, bottom, measure, wrapped) end
  lines, following = compose(text, at, bottom, measure, wrapped)
  if turn > 0 and following then
    at = following
    lines, following = compose(text, at, bottom, measure, wrapped)
  end
  if p.conf.BOOK ~= book.id then config.choose("BOOK", book.id) end -- another file must not change it
  if not place or place.at ~= at or place.day ~= day then save_place(config, book.id, at, day) end

  local name = chapter(text, start, at + 1) or book.title
  canvas.text(canvas.fit(1240, name, "title", "value", "value2"), LEFT, 87, canvas.shorten("value2", name, 1240))
  canvas.text("label", LEFT, 127, canvas.shorten("label", name == book.title and book.author or book.author .. ", " .. book.title, 1240))
  local rows = math.floor((bottom - TOP) / LINE)
  for _, line in ipairs(lines) do
    local x = LEFT + math.floor(line.row / rows) * (WIDTH + GAP) + line.x
    canvas.text("body", x, TOP + (line.row % rows) * LINE + 20, line.text, line.center and "center" or nil)
  end
  canvas.rect(LEFT + WIDTH + GAP / 2, TOP - 14, 2, rows * LINE - 4, 170)
  if not following then return texts.finished end
  if at == start then return texts.begin end
  return texts.progress:format(math.floor(at / #text * 100))
end

function M.tap(context, x, y)
  if y < 170 then return false end
  files.write(context.state .. "/book_turn", x >= 724 and "1" or "-1")
  return x >= 724 and "next" or true -- the next page is drawn ahead, see pages.sh
end

-- Rows for the settings window: what can be read and what can be downloaded
-- Own books first, then the released ones, always in the same order whether they are here or not
function M.rows(config, store)
  local rows, here, released, current = {}, {}, {}, chosen(config.conf)
  local items = store.items(config.conf.LANGUAGE)
  for _, item in ipairs(items) do if item.book then released[item.id] = true end end
  local function add(book, name)
    rows[#rows + 1] = {
      label = name or book.title, path = "books/" .. book.id .. ".txt", on = current and book.id == current.id,
      choose = function() config.choose("BOOK", book.id) end,
    }
  end
  for _, book in ipairs(shelf()) do
    here[book.id] = book
    if not released[book.id] then add(book) end
  end
  for _, item in ipairs(items) do
    if item.book and here[item.id] then add(here[item.id], item.name)
    elseif item.book then
      rows[#rows + 1] = { label = item.name, item = item, added = function()
        if not current then config.choose("BOOK", item.id) end
      end }
    end
  end
  return rows
end

return M
