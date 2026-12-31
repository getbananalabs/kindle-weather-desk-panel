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

-- sprites.idx lists styles (s), glyphs (g), kerning pairs (k) and images (i); sprites.bin holds their pixels
function M.load(folder)
  pixels = assert(files.read(folder .. "/sprites.bin"), "sprites.bin is missing")
  styles, glyphs, images, kerning = {}, {}, {}, {}
  for line in io.lines(folder .. "/sprites.idx") do
    local f = {}
    for word in line:gmatch("%S+") do f[#f + 1] = tonumber(word) or word end
    if f[1] == "s" then
      styles[f[2]] = { size = f[3], weight = f[4] }
      glyphs[f[2]] = {}
    elseif f[1] == "g" then
      glyphs[f[2]][f[3]] = { w = f[4], h = f[5], offset = f[6], x = f[7], y = f[8], advance = f[9] }
    elseif f[1] == "k" then
      kerning[f[2] .. ":" .. f[3] .. ":" .. f[4]] = f[5]
    elseif f[1] == "i" then
      images[f[2]] = { w = f[3], h = f[4], offset = f[5] }
    end
  end
  M.erase()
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

local function sprite_column(sprite, i)
  return pixels:sub(sprite.offset + i * sprite.h + 1, sprite.offset + (i + 1) * sprite.h)
end
local function put_sprite(sprite, x, y)
  put(x, y, sprite.w, sprite.h, function(i) return sprite_column(sprite, i) end)
end

function M.image(name, x, y) put_sprite(images[name], round(x), round(y)) end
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
        x = x + (kerning[font.weight .. ":" .. previous .. ":" .. code] or 0) * font.size / 1000
      end
      if visit and glyph.w > 0 then visit(glyph, x) end
      x, previous = x + glyph.advance, code
    end
  end
  return x
end

function M.width(style, text) return layout(style, text) end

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
  layout(style, text, function(glyph, dx) put_sprite(glyph, round(x + dx) + glyph.x, y + glyph.y) end)
  return width
end

-- Shapes

function M.rect(x, y, w, h)
  local black = string.rep("\0", h)
  put(x, y, w, h, function() return black end)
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
