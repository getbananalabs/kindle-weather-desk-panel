-- The screen with a picture for every day of the year: prints, drawings and paintings from the open collection
-- of the Cleveland Museum of Art. They are too large to be in the panel, so it downloads one a day.
local files, format = require("files"), require("format")
local M = { offline = true, full = true } -- full = the buttons come only after a tap

local PICTURES = "https://github.com/getbananalabs/kindle-weather-desk-panel/releases/download/pictures/%s.pgm.gz"
local LEFT, RIGHT = 60, 1388

-- Keeps the last picture until there is a new one
function M.fetch(context)
  local state, note, day = context.state, context.note, os.date("!%m%d", context.now + context.offset)
  if files.read(state .. "/picture_day") == day and files.read(state .. "/picture.pgm") then return end
  local packed = context.secure((os.getenv("PANEL_PICTURES") or PICTURES):format(day))
  if not packed then return note("no picture for " .. day) end
  local new = state .. "/picture.new"
  files.write(new .. ".gz", packed)
  os.execute(string.format("gzip -dc '%s.gz' > '%s' 2>/dev/null", new, new))
  os.remove(new .. ".gz")
  if not require("draw").is_picture(files.read(new)) then
    os.remove(new)
    return note("the picture for " .. day .. " is damaged")
  end
  os.rename(new, state .. "/picture.pgm")
  files.write(state .. "/picture_day", day)
end

-- Title, then author and year, then a few words about the work
local function caption(p, day)
  for line in io.lines(p.in_language("captions")) do
    local date, title, author, year, words = line:match("^(%d+)\t([^\t]*)\t([^\t]*)\t([^\t]*)\t?(.*)$")
    if date == day then return title, author ~= "" and year ~= "" and author .. ", " .. year or author .. year, words end
  end
end

function M.draw(p)
  local canvas, day = p.canvas, files.read(p.state .. "/picture_day")
  if not day or not canvas.picture(p.state .. "/picture.pgm") then return nil, p.own.missing end
  p.dots()
  p.box_y = 838 -- low battery is the only thing written over the picture
  local title, about, words = caption(p, day)
  if title then
    local room = RIGHT - LEFT - canvas.width("label", about) - 40
    local style = canvas.fit(room, title, "value2", "hour", "label")
    canvas.text(style, LEFT, 968, canvas.shorten(style, title, room))
    canvas.text("label", RIGHT, 968, about, "right")
    for i, line in ipairs(canvas.wrap("label", words, RIGHT - LEFT)) do
      if i <= 2 then canvas.text("label", LEFT, 968 + i * 34, line) end
    end
  end
end

return M
