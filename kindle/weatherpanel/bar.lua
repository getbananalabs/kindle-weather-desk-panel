-- Buttons for the screens: a bar at the bottom, or a menu over a screen that fills everything.
-- Both can be turned off with BAR=off, a finger that moves sideways works always.
local files, modules = require("files"), require("modules")
local M = { TOP = 976 } -- the screens end above it

local WIDTH, HEIGHT = 1448, 1072
local MIDDLE = 1022 -- of the buttons. The lowest 25 pixels do not feel a finger, see input.lua
local REACH = 12 -- a finger may miss the bar by this much
local MENU = { x = 60, y = 872, w = 1328, h = 172, radius = 30 }
local MENU_ZONE = 800 -- a tap below this opens the menu
local ICON, GAP = 48, 12

local function item(config, name)
  if name == "weather" then return "weather", config.texts().tab end
  return "tab_" .. name, modules.load(name, config.conf.LANGUAGE).texts.tab or name
end

-- "bar", "menu" or nil for the screen
function M.kind(config, name)
  if config.conf.BAR == "off" or #config.screens() < 2 then return nil end
  return name ~= "weather" and modules.load(name, config.conf.LANGUAGE).full and "menu" or "bar"
end

-- above = the icon is over the name
local function buttons(p, left, width, middle, above)
  local canvas, cell = p.canvas, width / #p.screens
  local all, style = {}, "label"
  for i, name in ipairs(p.screens) do
    local icon, text = item(p.config, name)
    if icon ~= "weather" and not canvas.add_image(icon, modules.load(name).folder .. "/icon", ICON) then icon = nil end
    all[i] = { icon = icon, text = text }
  end
  for _, try in ipairs({ "hour", "label" }) do -- the largest in which all of them fit
    local widest = 0
    for _, b in ipairs(all) do widest = math.max(widest, canvas.width(try, b.text)) end
    style = try
    if widest + (above and 0 or ICON + GAP) <= cell - 24 then break end
  end
  for i, b in ipairs(all) do
    local center, w = left + (i - .5) * cell, canvas.width(style, b.text)
    if not b.icon then canvas.text(style, center, middle + 12, canvas.shorten(style, b.text, cell - 16), "center")
    elseif not above and w + ICON + GAP <= cell - 12 then
      local x = center - (w + ICON + GAP) / 2
      canvas.image(b.icon, x, middle - ICON / 2)
      canvas.text(style, x + ICON + GAP, middle + 12, b.text)
    elseif above and w <= cell - 8 then
      canvas.image(b.icon, center - ICON / 2, middle - 52)
      canvas.text(style, center, middle + 42, b.text, "center")
    else
      canvas.image(b.icon, center - ICON / 2, middle - ICON / 2)
    end
  end
end

local function cell_of(x, left, width, count) return math.max(1, math.min(count, math.floor((x - left) / width * count) + 1)) end

-- The bar belongs to the picture. The bar with every other button chosen is saved too, to answer a tap at once
function M.draw(p)
  local canvas, count = p.canvas, #p.screens
  local function choose(i)
    local from = math.floor((i - 1) * WIDTH / count + .5)
    canvas.invert(from, M.TOP, math.floor(i * WIDTH / count + .5) - from, HEIGHT - M.TOP, 0)
  end
  canvas.rect(0, M.TOP, WIDTH, 3)
  buttons(p, 0, WIDTH, MIDDLE)
  local names = {}
  for i, name in ipairs(p.screens) do names[i] = name .. "=" .. select(2, item(p.config, name)) end
  local key = table.concat(names, ",") .. (p.flip and " left" or "")
  if files.read(p.state .. "/bar") ~= key then
    for i = 1, count do
      choose(i)
      files.write(p.state .. "/bar" .. i .. ".pos",
        canvas.save_area(p.state .. "/bar" .. i .. ".pgm", 0, M.TOP, WIDTH, HEIGHT - M.TOP, p.flip))
      choose(i)
    end
    files.write(p.state .. "/bar", key)
  end
  choose(p.position)
end

-- The menu is saved on its own. Call it after the picture has been saved
function M.save_menu(p)
  local canvas, m, white = p.canvas, MENU, 12
  local x, y, w, h = m.x - white, m.y - white, m.w + 2 * white, m.h + 2 * white
  canvas.clear(x, y, w, h)
  buttons(p, m.x + 12, m.w - 24, m.y + m.h / 2, true)
  local cell = (m.w - 24) / #p.screens
  canvas.invert(math.floor(m.x + 12 + (p.position - 1) * cell), m.y + 12, math.floor(cell), m.h - 24, 20)
  canvas.frame(m.x, m.y, m.w, m.h, m.radius, 4)
  files.write(p.state .. "/menu.pos", canvas.save_area(p.state .. "/menu.pgm", x, y, w, h, p.flip))
end

-- What a tap means: "draw" and the image to show before that, "menu" = show it, "close" = hide it, "refresh".
-- From a module: "next" when it goes on, "redraw" when anything else has changed, both with the image to show before that
-- open = the menu is on the screen
function M.tap(config, state, x, y, open)
  local name, position = config.current_screen(state)
  local screens, kind = config.screens(), M.kind(config, name)
  local function go(i, image)
    if i == position then return open and "close" or "refresh" end
    files.write(state .. "/screen", screens[i])
    return "draw " .. image
  end
  if kind == "bar" and y >= M.TOP - REACH then
    local i = cell_of(x, 0, WIDTH, #screens)
    return go(i, "bar" .. i)
  end
  if kind == "menu" then
    local m = MENU
    if open then
      if x < m.x or x > m.x + m.w or y < m.y then return "close" end
      return go(cell_of(x, m.x + 12, m.w - 24, #screens), "busy")
    elseif y >= MENU_ZONE then return "menu" end
  end
  if name ~= "weather" then
    local module = modules.load(name, config.conf.LANGUAGE)
    local meaning = module.tap and module.tap({ config = config, state = state }, x, y)
    if meaning then return meaning == "next" and "next busy" or "redraw busy" end
  end
  return "refresh"
end

return M
