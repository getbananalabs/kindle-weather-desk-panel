-- The settings window over the weather. Reads the touches itself until it is closed.
-- Leaves one word for run.sh in the file result: close, redraw, refresh or exit.
local canvas, files, light, touch = require("draw"), require("files"), require("light"), require("touch")
local warnings, languages = require("warnings"), require("lang.languages")
local modules, store = require("modules"), require("store")
local M = {}

local X, Y, W, H = 164, 18, 1120, 944 -- ends above the bar with the screens
local PAD, CONTROLS, CONTROLS_WIDTH, GAP = 60, 360, 700, 12
local SWITCH = W - PAD - 300 -- where the buttons in a list begin
local ROW, RADIUS, LINE = 88, 18, 3
local ADDRESS = "github.com/getbananalabs/kindle-weather-desk-panel"
local REFRESH_CHOICES = { 30, 60, 180 } -- minutes, in the order of texts.settings.times
local HALF = (W - 2 * PAD - 24) / 2 -- one of two buttons at the bottom
local ROWS = 7 -- in a list, more of them on the next page
local TOUCH_MARGIN = 6 -- a finger is less exact than a mouse

-- o: config, dir, state, device, x and y of the tap that opened the window, version, battery, build, date of the version
function M.run(o)
  local config = o.config
  local flip = config.conf.ROTATE == "left"
  local light_file = o.dir .. "/brightness"
  local result, buttons, page, skip = "close", {}, nil, 0 -- page: nil, "screens", "options" or the name of a module
  local busy, failed = nil, {} -- paths of what is being downloaded and what did not come
  local ready = 0 -- touches from before this time belong to what was on the screen then
  local draw
  local function go(to) page, skip = to, 0 end

  local function tell(name, text) files.write(o.dir .. "/" .. name, text .. "\n") end
  local function still_used() tell("active", string.format("%d", os.time())) end

  local function button(x, y, w, h, label, selected, action, style)
    if not selected then canvas.frame(x, y, w, h, RADIUS, LINE) end
    if label == "close" then
      local iw, ih = canvas.size("close")
      canvas.image("close", x + (w - iw) / 2, y + (h - ih) / 2)
    else
      canvas.text(style or "body", x + w / 2, y + h / 2 + 13, label, "center")
    end
    if selected then canvas.invert(x, y, w, h, RADIUS) end
    buttons[#buttons + 1] = { x = x, y = y, w = w, h = h, action = action }
  end

  -- A label and a row of buttons, one of them selected
  local function choice(y, label, names, selected, action)
    canvas.text("body", X + PAD, y + 57, label)
    local width = math.floor((CONTROLS_WIDTH - GAP * (#names - 1)) / #names)
    for i, name in ipairs(names) do
      button(X + CONTROLS + (i - 1) * (width + GAP), y, width, ROW, name, i == selected, function() action(i) end)
    end
  end

  local function brightness(y, texts)
    local level, automatic = light.now(light_file)
    local function step(up)
      return function() config.choose("BRIGHTNESS", light.step(light_file, up, o.dir)) end
    end
    choice(y, texts.light, { texts.auto, texts.manual }, automatic and 1 or 2, function(i)
      config.choose("BRIGHTNESS", light.set(light_file, i == 1 and "auto" or level, o.dir))
    end)
    y = y + 104
    button(X + CONTROLS, y, ROW, ROW, "–", false, step(false))
    button(X + CONTROLS + CONTROLS_WIDTH - ROW, y, ROW, ROW, "+", false, step(true))
    for i = 2, #light.LEVELS do -- the first level is off
      local x = X + CONTROLS + 108 + (i - 2) * 70
      if level >= light.LEVELS[i] then canvas.invert(x, y + 24, 64, 40, 8)
      else canvas.frame(x, y + 24, 64, 40, 8, LINE) end
    end
  end

  local function need(what) if result ~= "refresh" then result = what end end -- refresh is more than redraw

  -- Downloads a module or a book, the button says so meanwhile
  local function download(item, added)
    return function()
      busy, failed[item.path] = item.path, nil
      draw(false)
      still_used()
      if store.add(item) then added() else failed[item.path] = true end
      still_used()
      busy, ready = nil, os.time()
    end
  end

  local function module_rows(texts)
    local rows, language, here = {}, config.conf.LANGUAGE, {}
    for _, name in ipairs(modules.list()) do
      local module = name ~= "weather" and modules.load(name, language)
      here[name] = true
      rows[#rows + 1] = { place = modules.place(name), label = module and module.texts.name or texts.weather,
        path = module and "modules/" .. name, on = config.has_screen(name),
        switch = function(on)
          config.toggle_screen(name)
          need(on and module and module.fetch and "refresh" or "redraw") -- some need data of their own
        end }
    end
    for _, item in ipairs(store.items(language)) do
      if not item.book and not here[item.id] then
        rows[#rows + 1] = { place = modules.place(item.id), label = item.name[language] or item.name.en, item = item, added = function()
          if not config.has_screen(item.id) then config.toggle_screen(item.id) end
          need("refresh")
        end }
      end
    end
    table.sort(rows, function(a, b)
      if a.place ~= b.place then return a.place < b.place end
      return a.label < b.label
    end)
    return rows
  end

  local function option_rows(texts)
    local function option(key, label)
      return { label = label, on = config.conf[key] ~= "off", switch = function(on)
        config.choose(key, on and "on" or "off")
        need(key == "SHOW_WARNINGS" and on and "refresh" or "redraw")
      end }
    end
    local rows = { option("BAR", texts.bar), option("SHOW_MORNING", texts.morning) }
    rows[3] = warnings.place(config.conf) and option("SHOW_WARNINGS", texts.warnings) or { label = texts.warnings, note = texts.in_config }
    for _, name in ipairs(modules.list()) do
      local module = name ~= "weather" and modules.load(name, config.conf.LANGUAGE)
      if module and module.rows then
        rows[#rows + 1] = { label = module.texts.choose, button = texts.choose, action = function() go(name) end }
      end
    end
    return rows
  end

  -- A list of things that are on or off, chosen or not, here or to be downloaded
  local function draw_rows(rows, texts)
    if skip >= #rows then skip = 0 end -- the last one on a page was removed
    for i = 1, ROWS do
      local row = rows[skip + i]
      if not row then break end
      local y = Y + 152 + (i - 1) * 80
      local function two(names, selected, actions)
        for k = 1, 2 do button(X + SWITCH + (k - 1) * 156, y, 144, 68, names[k], k == selected, actions[k]) end
      end
      local function one(name, selected, action, style) button(X + SWITCH, y, 300, 68, name, selected, action, style) end -- as wide as two
      local removable = row.path and not row.on and store.is_released(row.path) -- what is not used
      local room = SWITCH - PAD - (removable and 100 or 20)
      local style = canvas.fit(room, row.label, "body", "label")
      canvas.text(style, X + PAD, y + 47, canvas.shorten(style, row.label, room))
      if row.note then canvas.text("label", X + SWITCH, y + 47, row.note)
      elseif row.item then
        local size = texts.size:format(math.ceil(row.item.size / 1000))
        one(busy == row.item.path and texts.downloading or failed[row.item.path] and texts.failed or texts.download:format(size),
          busy == row.item.path, download(row.item, row.added), "label")
      elseif row.button then one(row.button, false, row.action)
      elseif row.choose then
        one(row.on and texts.chosen or texts.use, row.on, function()
          if not row.on then row.choose() need("redraw") end
        end)
      else
        two({ texts.on, texts.off }, row.on and 1 or 2, {
          function() if not row.on then row.switch(true) end end, function() if row.on then row.switch(false) end end })
      end
      if removable then
        button(X + SWITCH - 84, y, 68, 68, "close", false, function() store.remove(row.path) end)
      end
    end
    canvas.rect(X + PAD, Y + 718, W - 2 * PAD, LINE)
    local more = #rows > ROWS
    button(X + PAD, Y + 740, more and HALF or W - 2 * PAD, 84, texts.back, false, function() go(nil) end)
    if more then
      button(X + W - PAD - HALF, Y + 740, HALF, 84, texts.more, false, function() skip = skip + ROWS < #rows and skip + ROWS or 0 end)
    end
    if page == "screens" then canvas.text("label", X + W / 2, Y + 880, texts.swipe, "center") end
    if page == "options" and config.conf.FOOTER ~= "off" then canvas.text("label", X + W / 2, Y + 880, ADDRESS, "center") end
  end

  local function draw_main(texts)
    brightness(Y + 160, texts)

    local refresh
    for i, minutes in ipairs(REFRESH_CHOICES) do
      if minutes == config.refresh_minutes() then refresh = i end
    end
    choice(Y + 368, texts.every, texts.times, refresh, function(i)
      config.choose("REFRESH_MINUTES", string.format("%d", REFRESH_CHOICES[i]))
      need("redraw")
    end)

    local names, language = {}, nil
    for i, entry in ipairs(languages) do
      names[i] = entry[2]
      if entry[1] == config.conf.LANGUAGE then language = i end
    end
    choice(Y + 576, texts.language, names, language, function(i)
      config.choose("LANGUAGE", languages[i][1])
      modules.forget()
      need(#store.outdated(config.conf.LANGUAGE) > 0 and "refresh" or "redraw") -- some modules have a file for each language
    end)

    choice(Y + 472, texts.show, { texts.screens, texts.options }, nil, function(i) go(i == 1 and "screens" or "options") end)

    canvas.rect(X + PAD, Y + 682, W - 2 * PAD, LINE)
    button(X + PAD, Y + 700, HALF, 80, texts.refresh, false, function() return "refresh" end)
    button(X + W - PAD - HALF, Y + 700, HALF, 80, texts.exit, false, function() return "exit" end)
    if o.battery then
      local version = o.version or "?"
      if o.build and o.build ~= "0" then version = version .. " (" .. o.build .. ")" end
      local year, month, day = (o.date or ""):match("^(%d+)%-(%d+)%-(%d+)$")
      if year then version = version .. ", " .. texts.date:format(config.texts().date(tonumber(day), tonumber(month)), year) end
      canvas.text("label", X + W / 2, Y + 838, texts.info:format(o.battery, version), "center")
    end
    if config.conf.FOOTER ~= "off" then
      canvas.text("label", X + W / 2, Y + 892, "BananaHouseHold. by Banana Labs.", "center")
    end
  end

  draw = function(first_time)
    local texts = config.texts().settings
    texts.weather = config.texts().tab
    local module = page and page ~= "screens" and page ~= "options" and modules.load(page, config.conf.LANGUAGE)
    buttons = {}
    canvas.clear(X, Y, W, H)
    canvas.frame(X, Y, W, H, 34, 5)
    canvas.text("title", X + PAD, Y + 92, module and module.texts.name or page and texts[page] or texts.title)
    button(X + W - PAD - ROW, Y + 30, ROW, ROW, "close", false, function() return "close" end)
    canvas.rect(X + PAD, Y + 140, W - 2 * PAD, LINE)
    if module then draw_rows(module.rows(config, store), texts)
    elseif page then draw_rows((page == "screens" and module_rows or option_rows)(texts), texts)
    else draw_main(texts) end

    local image = o.state .. "/modal.pgm"
    local position = canvas.save_area(image, X, Y, W, H, flip)
    os.execute(string.format("%s/fbink -q -g file=%s,%s%s -W GC16 >/dev/null 2>&1",
      o.dir, image, position, first_time and " -f" or ""))
  end

  local function pressed(x, y)
    for _, b in ipairs(buttons) do
      if x >= b.x - TOUCH_MARGIN and x <= b.x + b.w + TOUCH_MARGIN
        and y >= b.y - TOUCH_MARGIN and y <= b.y + b.h + TOUCH_MARGIN then return b end
    end
  end

  tell("result", result)
  still_used()
  canvas.load(o.dir .. "/assets")
  local next_touch = touch.touches(o.device, o.x, o.y)
  draw(true)
  while next_touch do
    local px, py, began, _
    repeat px, py, _, _, _, began = next_touch() until not px or began == 0 or began >= ready
    if not px then return end
    still_used()
    local x, y = touch.landscape(px, py, flip)
    if x < X or x > X + W or y < Y or y > Y + H then return end -- a tap outside closes it
    local target = pressed(x, y)
    if target then
      local finished = target.action()
      if finished and finished ~= "close" then tell("result", finished) end
      if finished then return end
      tell("result", result)
      draw(false)
    end
  end
end

return M
