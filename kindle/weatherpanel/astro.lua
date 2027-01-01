-- Sunrise, sunset, moon phase, moonrise and moonset. Simplified formulas, accurate to a few minutes.
local sin, cos, tan, asin, atan, pi = math.sin, math.cos, math.tan, math.asin, math.atan2 or math.atan, math.pi
local rad = pi / 180
local e = rad * 23.4397
local M = {}
local function days(t) return t / 86400 - 10957.5 end -- since J2000
local function moon(d)
  local L, m, F = rad * (218.316 + 13.176396 * d), rad * (134.963 + 13.064993 * d), rad * (93.272 + 13.22935 * d)
  local D, s = rad * (297.850 + 12.190749 * d), rad * (357.5291 + 0.98560028 * d)
  return L + rad * (6.289 * sin(m) + 1.274 * sin(2 * D - m) + 0.658 * sin(2 * D) - 0.186 * sin(s)), rad * 5.128 * sin(F)
end
-- 0 = new, 0.5 = full
function M.phase(t)
  local d = days(t)
  local m = rad * (357.5291 + 0.98560028 * d)
  local sun = m + rad * (1.9148 * sin(m) + 0.02 * sin(2 * m) + 0.0003 * sin(3 * m)) + rad * 102.9372 + pi
  return ((moon(d) - sun) / (2 * pi)) % 1
end
local function altitude(t, lat, lon)
  local d = days(t)
  local l, b = moon(d)
  local ra = atan(sin(l) * cos(e) - tan(b) * sin(e), cos(l))
  local dec = asin(sin(b) * cos(e) + cos(b) * sin(e) * sin(l))
  local H = rad * (280.16 + 360.9856235 * d) + rad * lon - ra
  return asin(sin(rad * lat) * sin(dec) + cos(rad * lat) * cos(dec) * cos(H)) / rad
end
-- Next moonrise and next moonset after t
function M.moontimes(t, lat, lon)
  local rise, set
  local p = altitude(t, lat, lon)
  for k = 1, 26 * 30 do
    local n = t + k * 120
    local a = altitude(n, lat, lon)
    if p < -0.1 and a >= -0.1 then rise = rise or n end
    if p >= -0.1 and a < -0.1 then set = set or n end
    p = a
    if rise and set then break end
  end
  return rise, set
end
-- Sunrise and sunset of the day whose noon is t. In polar day or night both are at the ends of the day or at noon.
function M.suntimes(t, lat, lon)
  local west, phi = -lon / 360, rad * lat
  local n = math.floor(days(t) - west + .5)
  local transit = west + n
  local m = rad * (357.5291 + .98560028 * transit)
  local l = m + rad * (1.9148 * sin(m) + .02 * sin(2 * m) + .0003 * sin(3 * m)) + rad * 102.9372 + pi
  local dec = asin(sin(e) * sin(l))
  local noon = transit + .0053 * sin(m) - .0069 * sin(2 * l)
  local h = (sin(-.833 * rad) - sin(phi) * sin(dec)) / (cos(phi) * cos(dec))
  local half = math.acos(math.max(-1, math.min(1, h))) / (2 * pi)
  local function unix(day) return math.floor((day + 10957.5) * 86400 + .5) end
  return unix(noon - half), unix(noon + half)
end
-- Index 1 to 8 into the list of phase names
function M.name(p)
  if p < .02 or p > .98 then return 1 end
  local lim = { .23, .27, .48, .52, .73, .77 }
  for i = 1, 6 do if p < lim[i] then return i + 1 end end
  return 8
end
return M
