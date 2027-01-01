-- The screen "This day in history". The events of the whole year come with the panel, see tools/build-history.mjs
local format = require("format")
local M = {}

local LEFT, RIGHT, TEXT_X = 60, 1388, 230
local TOP, BOTTOM = 176, 950
local LINE, LEAST_GAP, MOST_GAP = 46, 36, 62

local function events(p, day)
  local file = io.open(p.assets .. "/history-" .. p.texts.history.file .. ".txt")
    or assert(io.open(p.assets .. "/history-en.txt"))
  local list = {}
  for line in file:lines() do
    if line:sub(1, 4) == day then
      local year, text = line:match("^%d+\t(%d+)\t(.+)$")
      list[#list + 1] = { year = year, lines = p.canvas.wrap("body", text, RIGHT - TEXT_X) }
    elseif #list > 0 then break end
  end
  file:close()
  return list
end

function M.draw(p)
  local canvas, texts = p.canvas, p.texts.history
  local bold, light = texts.title(format.date(p, p.stamp))
  local width = canvas.text("title", LEFT, 87, bold)
  canvas.text("titlel", LEFT + width + 14, 87, light)
  canvas.text("label", LEFT, 127, texts.subtitle)

  local list = events(p, p.stamp:sub(6, 7) .. p.stamp:sub(9, 10))
  -- When there are too many, one is left out, every year a different one
  local year, count = tonumber(p.stamp:sub(1, 4)), 0
  for _, event in ipairs(list) do count = count + #event.lines end
  while #list > 1 and count * LINE + (#list - 1) * LEAST_GAP > BOTTOM - TOP do
    count = count - #table.remove(list, year % #list + 1).lines
  end

  local gap = math.min(MOST_GAP, (BOTTOM - TOP - count * LINE) / math.max(1, #list - 1))
  local y = TOP
  for i, event in ipairs(list) do
    local baseline = math.floor(y + .5) + 36
    canvas.text("title", LEFT, baseline + 2, event.year)
    for k, line in ipairs(event.lines) do canvas.text("body", TEXT_X, baseline + (k - 1) * LINE, line) end
    y = y + #event.lines * LINE + gap
    if i < #list then canvas.rect(TEXT_X, math.floor(y - gap / 2) + 2, RIGHT - TEXT_X, 2, 170) end
  end
  return texts.source
end

return M
