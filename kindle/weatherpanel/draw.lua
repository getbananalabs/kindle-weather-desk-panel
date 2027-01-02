-- Canvas. Everything is drawn in landscape (1448 x 1072) into a portrait gray image (1072 x 1448).
-- One landscape column is one row of the portrait image, stored from the bottom up. Sprites are stored
-- the same way, so text and icons are copied as whole strings and even an old Kindle draws fast.
local floor, sqrt = math.floor, math.sqrt
local files = require("files")
local M = { W = 1448, H = 1072 }

local WHITE = string.rep("\255", M.H)
local INVERTED = {}
for i = 0, 255 do INVERTED[string.char(i)] = string.char(255 - i) end

local columns = {}
local pixels, styles, glyphs, images, kerning

local function round(n) return floor(n + .5) end

-- sprites.idx describes what is in sprites.bin, in the same order. Lines:
--   s name size weight                       a text style, its glyphs follow
--   g character w h length x y advance       a glyph, length = bytes in sprites.bin
--   i name w h length                        an image
--   k weight character next value ...        kerning after a character, in thousandths of the size
function M.load(folder)
  pixels = assert(files.read(folder .. "/sprites.bin"), "sprites.bin is missing")
  styles, glyphs, images, kerning = {}, {}, {}, {}
  local offset, style = 0, nil
  for line in io.lines(folder .. "/sprites.idx") do
    local kind, name, rest = line:match("^(%a) (%S+) (.*)$")
    if kind == "k" then
      local character, pairs_after = rest:match("^(%d+)(.*)$")
      kerning[name .. ":" .. character] = pairs_after -- read when it is needed
    else
      local a, b, length, x, y, advance = rest:match("^(%S+) (%S+) ?(%S*) ?(%S*) ?(%S*) ?(%S*)$")
      if kind == "s" then
        style = {}
        styles[name], glyphs[name] = { size = tonumber(a), weight = b }, style
      else
        local sprite = { w = tonumber(a), h = tonumber(b), from = offset + 1, to = offset + tonumber(length) }
        offset = sprite.to
        if kind == "i" then images[name] = sprite
        else
          sprite.x, sprite.y, sprite.advance = tonumber(x), tonumber(y), tonumber(advance)
          style[tonumber(name)] = sprite
        end
      end
    end
  end
  M.erase()
end

local function kern(weight, character, next_one)
  local key = weight .. ":" .. character
  local after = kerning[key]
  if type(after) ~= "table" then
    local values = {}
    for code, value in (after or ""):gmatch("(%d+) (%S+)") do values[tonumber(code)] = tonumber(value) end
    kerning[key], after = values, values
  end
  return after[next_one] or 0
end

function M.erase()
  for i = 1, M.W do columns[i] = WHITE end
end

-- column(i) returns h bytes from the bottom up. Over existing pixels, the darker one stays.
local function put(x, y, w, h, column)
  local below = M.H - (y + h)
  if below < 0 or y < 0 then return end
  for i = 0, w - 1 do
    local old = columns[x + i + 1]
    if old then
      local new, under = column(i), old:sub(below + 1, below + h)
      if under ~= WHITE:sub(1, h) then
        local mixed = {}
        for k = 1, h do mixed[k] = string.char(math.min(under:byte(k), new:byte(k))) end
        new = table.concat(mixed)
      end
      columns[x + i + 1] = old:sub(1, below) .. new .. old:sub(below + h + 1)
    end
  end
end

-- The screen has 16 grays, so a byte holds the gray in its upper half and the count of such pixels less one in the lower.
-- A sprite is unpacked when it is drawn for the first time.
local RUNS = {}
for i = 0, 255 do RUNS[string.char(i)] = string.rep(string.char(floor(i / 16) * 17), i % 16 + 1) end
local function sprite_column(sprite, i)
  if not sprite.pixels then
    sprite.pixels = (sprite.packed or pixels:sub(sprite.from, sprite.to)):gsub(".", RUNS)
  end
  return sprite.pixels:sub(i * sprite.h + 1, (i + 1) * sprite.h)
end
local function put_sprite(sprite, x, y)
  put(x, y, sprite.w, sprite.h, function(i) return sprite_column(sprite, i) end)
end

function M.image(name, x, y) put_sprite(images[name], round(x), round(y)) end
-- An image in a file of its own, as large as the others of its kind
function M.add_image(name, path, size)
  local packed = files.read(path)
  local pixels_there = 0
  for i = 1, packed and #packed or 0 do pixels_there = pixels_there + packed:byte(i) % 16 + 1 end
  if pixels_there ~= size * size then return false end -- damaged, it would spoil the whole screen
  images[name] = { w = size, h = size, packed = packed }
  return true
end
function M.size(name) return images[name].w, images[name].h end

-- Text

local function codepoints(text)
  local list = {}
  for char in text:gmatch("[\1-\127\194-\244][\128-\191]*") do
    local a, b, c = char:byte(1, 3)
    if #char == 1 then list[#list + 1] = a
    elseif #char == 2 then list[#list + 1] = (a - 192) * 64 + b - 128
    else list[#list + 1] = (a - 224) * 4096 + (b - 128) * 64 + c - 128 end
  end
  return list
end

local function layout(style, text, visit)
  local font, x, previous = styles[style], 0, nil
  for _, code in ipairs(codepoints(text)) do
    local glyph = glyphs[style][code] or glyphs[style][63] -- a question mark for unknown characters
    if glyph then
      if previous then
        x = x + kern(font.weight, previous, code) * font.size / 1000
      end
      if visit and glyph.w > 0 then visit(glyph, x) end
      x, previous = x + glyph.advance, code
    end
  end
  return x
end

function M.width(style, text) return layout(style, text) end

-- Splits a text into lines that fit
function M.wrap(style, text, max)
  local lines, line = {}, nil
  for word in text:gmatch("%S+") do
    local longer = line and line .. " " .. word or word
    if line and M.width(style, longer) > max then
      lines[#lines + 1] = line
      longer = word
    end
    line = longer
  end
  lines[#lines + 1] = line
  return lines
end

-- The first of the styles in which the text fits, or the last one
function M.fit(max, text, ...)
  local style
  for _, candidate in ipairs({ ... }) do
    style = candidate
    if M.width(style, text) <= max then break end
  end
  return style
end

-- y is the baseline. align: nil = starts at x, "center" = centered on x, "right" = ends at x
function M.text(style, x, y, text, align)
  local width = layout(style, text)
  if align == "center" then x = x - width / 2 elseif align == "right" then x = x - width end
  layout(style, text, function(glyph, dx) put_sprite(glyph, round(x + dx) + glyph.x, round(y) + glyph.y) end)
  return width
end

-- Cuts a text that is too long
function M.shorten(style, text, max)
  if M.width(style, text) <= max then return text end
  local low, high = 0, #text -- bytes that fit and that do not
  while high - low > 1 do
    local middle = floor((low + high) / 2)
    if M.width(style, text:sub(1, middle) .. "...") <= max then low = middle else high = middle end
  end
  while low > 0 and text:find("^[\128-\191]", low + 1) do low = low - 1 end -- not in the middle of a letter
  text = text:sub(1, low)
  return (text:gsub("[ ,]+$", "")) .. "..."
end

-- A finished picture for the whole screen

local HEADER = "P5\n" .. M.H .. " " .. M.W .. "\n255\n"
function M.is_picture(data)
  return data and data:sub(1, #HEADER) == HEADER and #data == #HEADER + M.W * M.H
end

-- Replaces everything that has been drawn. Returns false when there is no such picture
function M.picture(path)
  local data = files.read(path)
  if not M.is_picture(data) then return false end
  for i = 1, M.W do columns[i] = data:sub(#HEADER + (i - 1) * M.H + 1, #HEADER + i * M.H) end
  return true
end

-- Shapes

-- gray: 0 = black, which is the default
function M.rect(x, y, w, h, gray)
  local pixels_of_column = string.rep(string.char(gray or 0), h)
  put(x, y, w, h, function() return pixels_of_column end)
end

-- A curve over a gray area. tops = the y of the curve in every column, bottom = the y where the area ends
function M.graph(x, tops, bottom, gray, line)
  for i = 1, #tops do
    local slope = ((tops[i + 1] or tops[i]) - (tops[i - 1] or tops[i])) / 2
    local half = line / 2 * sqrt(1 + slope * slope)
    local top, last = floor(tops[i] - half), nil
    local column = {}
    for y = bottom - 1, top, -1 do
      local above, below = y + 1 - (tops[i] - half), tops[i] + half - y -- how much of the pixel is in the line
      if below <= 0 then last = y
      else
        local cover = math.max(0, math.min(1, above, below))
        local under = y + .5 > tops[i] and gray or 255
        column[#column + 1] = string.char(round(under * (1 - cover)))
      end
    end
    local area = last and string.rep(string.char(gray), bottom - last) or ""
    local pixels_of_column = area .. table.concat(column)
    put(x + i - 1, top, 1, #pixels_of_column, function() return pixels_of_column end)
  end
end

-- A straight line, width in pixels
function M.line(x1, y1, x2, y2, width, gray)
  if x2 < x1 then x1, y1, x2, y2 = x2, y2, x1, y1 end
  local length = sqrt((x2 - x1) ^ 2 + (y2 - y1) ^ 2)
  if length == 0 then return end
  local ux, uy = (x2 - x1) / length, (y2 - y1) / length
  local reach = width / 2 + 1
  for x = floor(x1 - reach), floor(x2 + reach) do
    -- the part of the line in this column
    local from, to = y1, y2
    if ux > .001 then
      from = y1 + (math.max(x1, math.min(x2, x - reach)) - x1) / ux * uy
      to = y1 + (math.max(x1, math.min(x2, x + 1 + reach)) - x1) / ux * uy
    end
    local top, bottom = floor(math.min(from, to) - reach), floor(math.max(from, to) + reach)
    M.shade(x, top, 1, bottom - top + 1, function(_, py)
      local dx, dy = x + .5 - x1, top + py - y1
      local along = math.max(0, math.min(length, dx * ux + dy * uy))
      local distance = sqrt((dx - along * ux) ^ 2 + (dy - along * uy) ^ 2)
      return 255 - (255 - (gray or 0)) * math.max(0, math.min(1, width / 2 + .5 - distance))
    end)
  end
end

function M.disc(x, y, radius, gray)
  local left, top, size = floor(x - radius - 1), floor(y - radius - 1), math.ceil(2 * radius) + 3
  M.shade(left, top, size, size, function(px, py)
    local distance = sqrt((left + px - x) ^ 2 + (top + py - y) ^ 2)
    return 255 - (255 - (gray or 0)) * math.max(0, math.min(1, radius + .5 - distance))
  end)
end

-- shade(px, py) returns 0 (black) to 255 (white) for the center of each pixel
function M.shade(x, y, w, h, shade)
  put(x, y, w, h, function(i)
    local column = {}
    for j = 1, h do column[j] = string.char(round(shade(i + .5, h - j + .5))) end
    return table.concat(column)
  end)
end

function M.clear(x, y, w, h)
  local below, blank = M.H - y - h, WHITE:sub(1, h)
  for i = x + 1, x + w do
    columns[i] = columns[i]:sub(1, below) .. blank .. columns[i]:sub(below + h + 1)
  end
end

-- Swaps black and white inside a box with rounded corners
function M.invert(x, y, w, h, radius)
  for i = 0, w - 1 do
    local into, inset = math.max(radius - i - .5, i + .5 - (w - radius)), 0
    if into > 0 then inset = round(radius - sqrt(math.max(0, radius * radius - into * into))) end
    local from, length, column = M.H - y - h + inset, h - 2 * inset, columns[x + i + 1]
    columns[x + i + 1] = column:sub(1, from)
      .. column:sub(from + 1, from + length):gsub(".", INVERTED)
      .. column:sub(from + length + 1)
  end
end

function M.frame(x, y, w, h, radius, line)
  M.invert(x, y, w, h, radius)
  M.invert(x + line, y + line, w - 2 * line, h - 2 * line, radius - line)
end

-- Saving as PGM. flip = the panel is turned to the left instead of to the right.

local function save(path, list, h, flip)
  if flip then
    local turned = {}
    for i = 1, #list do turned[i] = list[#list + 1 - i]:reverse() end
    list = turned
  end
  local file = assert(io.open(path, "wb"))
  file:write("P5\n" .. h .. " " .. #list .. "\n255\n")
  file:write(table.concat(list))
  file:close()
end

-- Where a landscape rectangle is on the portrait screen, as fbink wants it
local function position(x, y, w, h, flip)
  if flip then return string.format("x=%d,y=%d", y, M.W - x - w) end
  return string.format("x=%d,y=%d", M.H - y - h, x)
end

function M.save(path, flip) save(path, columns, M.H, flip) end

-- Saves only a part of the picture, returns its position on the screen
function M.save_area(path, x, y, w, h, flip)
  local list, below = {}, M.H - y - h
  for i = 1, w do list[i] = columns[x + i]:sub(below + 1, below + h) end
  save(path, list, h, flip)
  return position(x, y, w, h, flip)
end

-- Saves an image on its own, for a quick change of one spot. Returns its position on the screen
function M.save_image(name, path, x, y, flip)
  local image, list = images[name], {}
  for i = 1, image.w do list[i] = sprite_column(image, i - 1) end
  save(path, list, image.h, flip)
  return position(x, y, image.w, image.h, flip)
end

return M
