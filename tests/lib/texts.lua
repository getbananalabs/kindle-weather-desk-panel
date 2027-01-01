-- Draws the panel and prints every text with its position: style, left, right, baseline, text
local dir, image, battery = arg[1], arg[2], tonumber(arg[3])
package.path = dir .. "/?.lua;" .. package.path
local canvas = require("draw")
local text = canvas.text
canvas.text = function(style, x, y, s, align)
  local width = text(style, x, y, s, align)
  local left = align == "center" and x - width / 2 or align == "right" and x - width or x
  print(string.format("%s\t%.1f\t%.1f\t%d\t%s", style, left, left + width, math.floor(y + .5), s))
  return width
end
canvas.load(dir .. "/assets")
local state = os.getenv("PANEL_STATE")
require("screen").render(canvas, {
  config = require("config").load(os.getenv("PANEL_CONFIG"), os.getenv("PANEL_SETTINGS")),
  state = state, now = tonumber(os.getenv("PANEL_NOW")), image = image, battery = battery, assets = dir .. "/assets",
})
