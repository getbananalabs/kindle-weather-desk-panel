-- Kindle Weather & Desk Panel: command line of the Lua part. run.sh calls it.
local USAGE = [[
Usage: lua main.lua fetch                          download new data
       lua main.lua render <image> [battery]       draw the panel into a PGM image
       lua main.lua settings <touch device> <x> <y> <version> [battery]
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
  if not require("weather").fetch(config.conf, state, now) then os.exit(1) end
end

function commands.render(image, battery)
  local canvas = require("draw")
  canvas.load(dir .. "/assets")
  local problem = require("screen").render(canvas, {
    config = config, state = state, now = now, image = image, battery = tonumber(battery or ""),
  })
  if problem then
    io.stderr:write(problem, "\n")
    os.exit(3)
  end
end

function commands.settings(device, x, y, version, battery)
  require("settings").run({
    config = config, dir = dir, state = state,
    device = device, x = tonumber(x), y = tonumber(y),
    version = version, battery = tonumber(battery or ""),
  })
end

function commands.get(key)
  if key == "REFRESH_MINUTES" then print(config.refresh_minutes()) else print(config.conf[key] or "") end
end

local command = commands[arg[1]]
if not command then
  io.stderr:write(USAGE, "\n")
  os.exit(2)
end
command(arg[2], arg[3], arg[4], arg[5], arg[6])
