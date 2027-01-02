-- Kindle Weather & Desk Panel: command line of the Lua part. run.sh calls it.
local USAGE = [[
Usage: lua main.lua fetch                          download new data
       lua main.lua render <image> [battery]       draw the panel into a PGM image
       lua main.lua settings <touch device> <x> <y> <version> [battery] [build] [date]
       lua main.lua turn next|previous             go to another screen, exit code 1 = there is only one
       lua main.lua tap <x> <y> [open]             what a tap means, see bar.lua. open = the menu is on the screen
       lua main.lua screens                        names of the chosen screens
       lua main.lua list                           names of all screens
       lua main.lua get <SETTING>                  print one setting]]

local dir = arg[0]:match("^(.*)/") or "."
package.path = dir .. "/?.lua;" .. package.path

-- PANEL_STATE, PANEL_CONFIG, PANEL_SETTINGS and PANEL_NOW are set by run.sh or by the tests
local state = os.getenv("PANEL_STATE") or dir .. "/state"
local now = tonumber(os.getenv("PANEL_NOW") or "") or os.time()
local config = require("config").load(
  os.getenv("PANEL_CONFIG") or dir .. "/config.txt",
  os.getenv("PANEL_SETTINGS") or state .. "/settings.txt")

local commands = {}

function commands.fetch()
  if not require("weather").fetch(config, state, now, print, dir .. "/assets") then os.exit(1) end
end

function commands.render(image, battery)
  local canvas = require("draw")
  canvas.load(dir .. "/assets")
  local problem = require("screen").render(canvas, {
    config = config, state = state, now = now, image = image, battery = tonumber(battery or ""),
    assets = dir .. "/assets",
  })
  if problem then
    io.stderr:write(problem, "\n")
    os.exit(3)
  end
end

function commands.settings(device, x, y, version, battery, build, date)
  require("settings").run({
    config = config, dir = dir, state = state,
    device = device, x = tonumber(x), y = tonumber(y),
    version = version, battery = tonumber(battery or ""), build = build, date = date,
  })
end

function commands.turn(direction)
  if not config.turn(state, direction == "previous" and -1 or 1) then os.exit(1) end
end

function commands.tap(px, py, open)
  local x, y = require("touch").landscape(tonumber(px), tonumber(py), config.conf.ROTATE == "left")
  print(require("bar").tap(config, state, x, y, open == "open"))
end

function commands.list() print(table.concat(require("modules").list(), " ")) end

function commands.screens() print(table.concat(config.screens(), " ")) end

function commands.get(key)
  local value = config.conf[key] or ""
  if key == "REFRESH_MINUTES" then value = config.refresh_minutes() end
  if key == "LIGHT_OFF_HOURS" then
    local from, to = config.light_off_minutes()
    value = from and string.format("%d %d", from, to) or ""
  end
  print(value)
end

local command = commands[arg[1]]
if not command then
  io.stderr:write(USAGE, "\n")
  os.exit(2)
end
command(arg[2], arg[3], arg[4], arg[5], arg[6], arg[7], arg[8])
