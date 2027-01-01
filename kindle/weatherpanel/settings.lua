-- The settings window over the weather. Reads the touches itself until it is closed.
-- Leaves one word for run.sh in the file result: close, redraw, refresh or exit.
local canvas, files, light, touch = require("draw"), require("files"), require("light"), require("touch")
local warnings, languages = require("warnings"), require("lang.languages")
local config_screens = require("config").SCREENS
local M = {}

local X, Y, W, H = 244, 64, 960, 944
local PAD, CONTROLS, CONTROLS_WIDTH, GAP = 60, 300, 600, 12
local ROW, RADIUS, LINE = 88, 18, 3
local REFRESH_CHOICES = { 30, 60, 180 } -- minutes, in the order of texts.settings.times
local TOUCH_MARGIN = 6 -- a finger is less exact than a mouse

-- o: config, dir, state, device, x and y of the tap that opened the window, version, battery
function M.run(o)
  local config = o.config
  local flip = config.conf.ROTATE == "left"
  local store = o.dir .. "/brightness"
  local result, buttons, page = "close", {}, nil -- page: nil or "screens"

  local function tell(name, text) files.write(o.dir .. "/" .. name, text .. "\n") end
  local function still_used() tell("active", string.format("%d", os.time())) end

  local function button(x, y, w, h, label, selected, action)
    if not selected then canvas.frame(x, y, w, h, RADIUS, LINE) end
    if label == "close" then
      local iw, ih = canvas.size("close")
      canvas.image("close", x + (w - iw) / 2, y + (h - ih) / 2)
    else
      canvas.text("body", x + w / 2, y + h / 2 + 13, label, "center")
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
    local level, automatic = light.now(store)
    local function step(up)
      return function() config.choose("BRIGHTNESS", light.step(store, up, o.dir)) end
    end
    choice(y, texts.light, { texts.auto, texts.manual }, automatic and 1 or 2, function(i)
      config.choose("BRIGHTNESS", light.set(store, i == 1 and "auto" or level, o.dir))
    end)
    y = y + 104
    button(X + CONTROLS, y, ROW, ROW, "–", false, step(false))
    button(X + CONTROLS + CONTROLS_WIDTH - ROW, y, ROW, ROW, "+", false, step(true))
    for i = 2, #light.LEVELS do -- the first level is off
      local x = X + 408 + (i - 2) * 56
      if level >= light.LEVELS[i] then canvas.invert(x, y + 24, 48, 40, 8)
      else canvas.frame(x, y + 24, 48, 40, 8, LINE) end
    end
  end

  -- What the panel shows, each part on or off
  local function draw_screens(texts)
    local row = 0
    local function switch(label, on, action)
      local y = Y + 152 + row * 80
      row = row + 1
      canvas.text("body", X + PAD, y + 47, label)
      for i, name in ipairs({ texts.on, texts.off }) do
        local selected = (i == 1) == on
        button(X + 600 + (i - 1) * 156, y, 144, 68, name, selected, function()
          if not selected then action(i == 1) end
        end)
      end
    end
    for _, name in ipairs(config_screens) do
      switch(texts.names[name], config.has_screen(name), function(on)
        config.toggle_screen(name)
        if on and (name == "details" or name == "picture") then result = "refresh" -- they need data of their own
        elseif result ~= "refresh" then result = "redraw" end
      end)
    end
    switch(texts.morning, config.conf.SHOW_MORNING ~= "off", function(on)
      config.choose("SHOW_MORNING", on and "on" or "off")
      if result ~= "refresh" then result = "redraw" end
    end)
    if warnings.place(config.conf) then
      switch(texts.warnings, config.conf.SHOW_WARNINGS ~= "off", function(on)
        config.choose("SHOW_WARNINGS", on and "on" or "off")
        if on then result = "refresh" elseif result ~= "refresh" then result = "redraw" end
      end)
    else
      canvas.text("body", X + PAD, Y + 152 + row * 80 + 47, texts.warnings)
      canvas.text("label", X + 600, Y + 152 + row * 80 + 47, texts.in_config)
    end
    canvas.rect(X + PAD, Y + 724, W - 2 * PAD, LINE)
    button(X + PAD, Y + 756, 840, 96, texts.back, false, function() page = nil end)
    canvas.text("label", X + W / 2, Y + 904, texts.swipe, "center")
  end

  local function draw_main(texts)
    brightness(Y + 168, texts)

    local refresh
    for i, minutes in ipairs(REFRESH_CHOICES) do
      if minutes == config.refresh_minutes() then refresh = i end
    end
    choice(Y + 398, texts.every, texts.times, refresh, function(i)
      config.choose("REFRESH_MINUTES", string.format("%d", REFRESH_CHOICES[i]))
      if result ~= "refresh" then result = "redraw" end
    end)

    local names, language = {}, nil
    for i, entry in ipairs(languages) do
      names[i] = entry[2]
      if entry[1] == config.conf.LANGUAGE then language = i end
    end
    choice(Y + 606, texts.language, names, language, function(i)
      config.choose("LANGUAGE", languages[i][1])
      if result ~= "refresh" then result = "redraw" end
    end)

    choice(Y + 502, texts.screens, { texts.choose }, nil, function() page = "screens" end)

    canvas.rect(X + PAD, Y + 724, W - 2 * PAD, LINE)
    button(X + PAD, Y + 756, 408, 96, texts.refresh, false, function() return "refresh" end)
    button(X + W - PAD - 408, Y + 756, 408, 96, texts.exit, false, function() return "exit" end)
    if o.battery then
      canvas.text("label", X + W / 2, Y + 904, texts.info:format(o.battery, o.version or "?"), "center")
    end

  end

  local function draw(first_time)
    local texts = config.texts().settings
    buttons = {}
    canvas.clear(X, Y, W, H)
    canvas.frame(X, Y, W, H, 34, 5)
    canvas.text("title", X + PAD, Y + 92, page and texts.screens or texts.title)
    button(X + W - PAD - ROW, Y + 30, ROW, ROW, "close", false, function() return "close" end)
    canvas.rect(X + PAD, Y + 140, W - 2 * PAD, LINE)
    if page then draw_screens(texts) else draw_main(texts) end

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
    local px, py = next_touch()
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
