-- The two drawings that change all the time: the moon and the path of the sun.
local unpack = table.unpack or unpack
local cos, sqrt, abs, max, min, pi = math.cos, math.sqrt, math.abs, math.max, math.min, math.pi
local M = {}

-- The dark plains on the moon as ellipses: center x, y, half width, half height
local MARIA = {
  { -17, -17, 15, 12 }, { -26, 4, 11, 17 }, { 8, -20, 11, 9 }, { 20, -8, 11, 9 },
  { 28, 4, 7, 9 }, { -12, 22, 12, 7 }, { 35, -16, 4, 6 },
}
local MOON_RADIUS, MOON_EDGE = 48, .7
-- Grays outside, at the edge, on the dark side, in the plains and on the lit side
local ON_PAPER = { 255, 0, 51, 204, 244 }
M.ON_SKY = { 255, 190, 205, 70, 8 } -- for a picture whose black and white will be swapped

-- phase: 0 = new, 0.5 = full
function M.moon(canvas, x, y, size, phase, grays)
  local OUTSIDE, EDGE, DARK_SIDE, MARE, LIT = unpack(grays or ON_PAPER)
  local scale = size / 100
  local lit_side = phase > .5 and -1 or 1
  local terminator = cos(2 * pi * min(phase, 1 - phase))

  local function shade(u, v)
    local r = sqrt(u * u + v * v)
    if r > MOON_RADIUS + MOON_EDGE then return OUTSIDE elseif r > MOON_RADIUS - MOON_EDGE then return EDGE end
    if u * lit_side <= terminator * sqrt(max(0, MOON_RADIUS * MOON_RADIUS - v * v)) then return DARK_SIDE end
    for _, m in ipairs(MARIA) do
      local a, b = (u - m[1]) / m[3], (v - m[2]) / m[4]
      if a * a + b * b < 1 then return MARE end
    end
    return LIT
  end

  canvas.shade(x, y, size, size, function(px, py) -- average of 3 x 3 points for a smooth edge
    local sum = 0
    for a = -1, 1 do
      for b = -1, 1 do sum = sum + shade((px + a / 3) / scale - 50, (py + b / 3) / scale - 50) end
    end
    return sum / 9
  end)
end

local DAY = 1440
local PAD = 18 -- room for the sun itself around the path
local DOT_STEP, DOT_GRAY, SKY_GRAY = 9, 119, 221

-- The path over the whole day. sunrise, sunset and now are minutes after midnight.
function M.sun_path(canvas, x, y, w, h, sunrise, sunset, now)
  local noon = (sunrise + sunset) / 2
  local function height(minute) return cos((minute - noon) / DAY * 2 * pi) end
  local horizon = height(sunrise)
  local function path(px) return h / 2 - (height(px / w * DAY) - horizon) * h * .3 end
  local x_rise, x_set, x_now = sunrise / DAY * w, sunset / DAY * w, now / DAY * w
  local y_now, is_up = path(x_now), now > sunrise and now < sunset

  -- How much of a pixel is covered, by its distance from the edge of a shape
  local function cover(distance) return max(0, min(1, 1 - distance)) end

  canvas.shade(x - PAD, y - PAD, w + 2 * PAD, h + 2 * PAD, function(px, py)
    px, py = px - PAD, py - PAD
    local gray, curve = 255, path(px)
    if px > x_rise and px < x_set and py > curve and py < h / 2 then gray = SKY_GRAY end
    if px >= x_rise and px <= x_set then -- a full line during the day
      local slope = path(px + 1) - curve
      gray = gray * (1 - cover(abs(py - curve) / sqrt(1 + slope * slope) - 2.2))
    else -- dots at night
      local dot = math.floor((px - 1) / DOT_STEP + .5) * DOT_STEP + 1
      if dot >= 0 and dot <= w and (dot < x_rise - 3 or dot > x_set + 3) then
        local part = cover(sqrt((px - dot) ^ 2 + (py - path(dot)) ^ 2) - 1.2)
        gray = gray * (1 - part) + DOT_GRAY * part
      end
    end
    if px >= 0 and px <= w then gray = gray * (1 - cover(abs(py - h / 2) - .8)) end
    local r = sqrt((px - x_now) ^ 2 + (py - y_now) ^ 2)
    if r < PAD then -- the sun: full when it is up, a ring when it is not
      local outer, inner = cover(r - 16.5), is_up and 0 or 255 * cover(r - 11.5)
      gray = gray * (1 - outer) + inner * outer
    end
    return max(0, min(255, gray))
  end)
end

return M
