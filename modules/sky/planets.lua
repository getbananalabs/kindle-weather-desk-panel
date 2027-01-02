-- Where the sun, the moon, the planets and the stars are, and when the next eclipse comes.
-- Planets from the approximate elements of JPL for 1800 to 2050, the moon from the largest terms of Meeus,
-- Astronomical Algorithms. Good to a few hundredths of a degree, far more than the drawing needs.
local sin, cos, asin, atan2, sqrt, floor = math.sin, math.cos, math.asin, math.atan2 or math.atan, math.sqrt, math.floor
local RAD = math.pi / 180
local M = {}

-- At J2000 and the change in a century: semi-major axis, eccentricity, inclination, mean longitude,
-- longitude of perihelion, longitude of the ascending node
local ELEMENTS = {
  mercury = { { .38709927, .20563593, 7.00497902, 252.25032350, 77.45779628, 48.33076593 }, { .00000037, .00001906, -.00594749, 149472.67411175, .16047689, -.12534081 } },
  venus = { { .72333566, .00677672, 3.39467605, 181.97909950, 131.60246718, 76.67984255 }, { .00000390, -.00004107, -.00078890, 58517.81538729, .00268329, -.27769418 } },
  earth = { { 1.00000261, .01671123, -.00001531, 100.46457166, 102.93768193, 0 }, { .00000562, -.00004392, -.01294668, 35999.37244981, .32327364, 0 } },
  mars = { { 1.52371034, .09339410, 1.84969142, -4.55343205, -23.94362959, 49.55953891 }, { .00001847, .00007882, -.00813131, 19140.30268499, .44441088, -.29257343 } },
  jupiter = { { 5.20288700, .04838624, 1.30439695, 34.39644051, 14.72847983, 100.47390909 }, { -.00011607, -.00013253, -.00183714, 3034.74612775, .21252668, .20469106 } },
  saturn = { { 9.53667594, .05386179, 2.48599187, 49.95424423, 92.59887831, 113.66242448 }, { -.00125060, -.00050991, .00193609, 1222.49362201, -.41897216, -.28867794 } },
}
M.PLANETS = { "mercury", "venus", "mars", "jupiter", "saturn" }

-- The moon: multiples of D, M, M', F, then the longitude in millionths and the distance in thousandths
local MOON = {
  { 0, 0, 1, 0, 6288774, -20905355 }, { 2, 0, -1, 0, 1274027, -3699111 }, { 2, 0, 0, 0, 658314, -2955968 },
  { 0, 0, 2, 0, 213618, -569925 }, { 0, 1, 0, 0, -185116, 48888 }, { 0, 0, 0, 2, -114332, -3149 },
  { 2, 0, -2, 0, 58793, 246158 }, { 2, -1, -1, 0, 57066, -152138 }, { 2, 0, 1, 0, 53322, -170733 },
  { 2, -1, 0, 0, 45758, -204586 }, { 0, 1, -1, 0, -40923, -129620 }, { 1, 0, 0, 0, -34720, 108743 },
  { 0, 1, 1, 0, -30383, 104755 }, { 2, 0, 0, -2, 15327, 10321 }, { 0, 0, 1, 2, -12528, 0 }, { 0, 0, 1, -2, 10980, 79661 },
  { 4, 0, -1, 0, 10675, -34782 }, { 0, 0, 3, 0, 10034, -23210 }, { 4, 0, -2, 0, 8548, -21636 },
  { 2, 1, -1, 0, -7888, 24208 }, { 2, 1, 0, 0, -6766, 30824 }, { 1, 0, -1, 0, -5163, -8379 }, { 1, 1, 0, 0, 4987, -16675 },
  { 2, -1, 1, 0, 4036, -12831 }, { 2, 0, 2, 0, 3994, -10445 }, { 4, 0, 0, 0, 3861, -11650 }, { 2, 0, -3, 0, 3665, 14403 },
}
local MOON_LATITUDE = {
  { 0, 0, 0, 1, 5128122 }, { 0, 0, 1, 1, 280602 }, { 0, 0, 1, -1, 277693 }, { 2, 0, 0, -1, 173237 }, { 2, 0, -1, 1, 55413 },
  { 2, 0, -1, -1, 46271 }, { 2, 0, 0, 1, 32573 }, { 0, 0, 2, 1, 17198 }, { 2, 0, 1, -1, 9266 }, { 0, 0, 2, -1, 8822 },
  { 2, -1, 0, -1, 8216 }, { 2, 0, -2, -1, 4324 }, { 2, 0, 1, 1, 4200 },
}

local EARTH_RADIUS, MOON_RADIUS = 6378.14, 1737.4 -- km
local AU = 149597870.7
local SUN_SIZE = .2666 -- half of its width in degrees, from 1 au

local function centuries(time) return (time / 86400 - 10957.5) / 36525 end

-- Around the sun, in the plane of the ecliptic of J2000
local function around_sun(name, t)
  local at, change, v = ELEMENTS[name][1], ELEMENTS[name][2], {}
  for i = 1, 6 do v[i] = at[i] + change[i] * t end
  local a, e, incl, node, peri = v[1], v[2], v[3] * RAD, v[6] * RAD, (v[5] - v[6]) * RAD
  local m = ((v[4] - v[5]) % 360) * RAD
  local E = m + e * sin(m)
  for _ = 1, 6 do E = E - (E - e * sin(E) - m) / (1 - e * cos(E)) end
  local x, y = a * (cos(E) - e), a * sqrt(1 - e * e) * sin(E)
  local cw, sw, cn, sn, ci, si = cos(peri), sin(peri), cos(node), sin(node), cos(incl), sin(incl)
  return (cw * cn - sw * sn * ci) * x + (-sw * cn - cw * sn * ci) * y,
    (cw * sn + sw * cn * ci) * x + (-sw * sn + cw * cn * ci) * y, sw * si * x + cw * si * y
end

-- Ecliptic longitude and latitude of today, in radians, and the distance: au, for the moon km
local function ecliptic(name, time)
  local t = centuries(time)
  if name == "moon" then
    local D, m = (297.8501921 + 445267.1114034 * t) * RAD, (357.5291092 + 35999.0502909 * t) * RAD
    local m2, F = (134.9633964 + 477198.8675055 * t) * RAD, (93.2720950 + 483202.0175233 * t) * RAD
    local lon, lat, distance, e = 0, 0, 0, 1 - .002516 * t
    for _, r in ipairs(MOON) do
      local angle, weaker = r[1] * D + r[2] * m + r[3] * m2 + r[4] * F, r[2] ~= 0 and e or 1
      lon, distance = lon + r[5] * weaker * sin(angle), distance + r[6] * weaker * cos(angle)
    end
    for _, r in ipairs(MOON_LATITUDE) do
      lat = lat + r[5] * (r[2] ~= 0 and e or 1) * sin(r[1] * D + r[2] * m + r[3] * m2 + r[4] * F)
    end
    return (218.3164477 + 481267.88123421 * t + lon / 1e6) * RAD, lat / 1e6 * RAD, 385000.56 + distance / 1000
  end
  local ex, ey, ez = around_sun("earth", t)
  local x, y, z = -ex, -ey, -ez
  if name ~= "sun" then
    local light = 0 -- the planet is seen where it was when the light left
    for _ = 1, 2 do
      local px, py, pz = around_sun(name, t - light)
      x, y, z = px - ex, py - ey, pz - ez
      light = sqrt(x * x + y * y + z * z) * .0057755 / 36525
    end
  end
  local distance = sqrt(x * x + y * y + z * z)
  return atan2(y, x) + 1.396971 * t * RAD, asin(z / distance), distance
end

-- Of the sun or the moon, in degrees from the spring equinox
function M.longitude(name, time) return ecliptic(name, time) / RAD % 360 end
-- The same from the equinox of 2000, which tables of meteor showers use
function M.longitude_2000(name, time) return (ecliptic(name, time) / RAD - 1.396971 * centuries(time)) % 360 end

local function equatorial(lon, lat, t)
  local e = (23.439291 - .0130042 * t) * RAD
  return atan2(sin(lon) * cos(e) - math.tan(lat) * sin(e), cos(lon)), asin(sin(lat) * cos(e) + cos(lat) * sin(e) * sin(lon))
end

-- Azimuth (0 = north, 90 = east) and altitude in degrees
local function horizontal(ra, dec, time, lat, lon)
  local turned = (280.46061837 + 360.98564736629 * (time / 86400 - 10957.5) + lon) * RAD
  local hour, phi = turned - ra, lat * RAD
  local altitude = asin(sin(phi) * sin(dec) + cos(phi) * cos(dec) * cos(hour))
  local azimuth = atan2(sin(hour), cos(hour) * sin(phi) - math.tan(dec) * cos(phi))
  return (azimuth / RAD + 180) % 360, altitude / RAD
end

-- Azimuth, altitude without refraction, and the distance of the sun, the moon or a planet
function M.where(name, time, lat, lon)
  local l, b, distance = ecliptic(name, time)
  local ra, dec = equatorial(l, b, centuries(time))
  local azimuth, altitude = horizontal(ra, dec, time, lat, lon)
  if name == "moon" then altitude = altitude - asin(EARTH_RADIUS / distance * cos(altitude * RAD)) / RAD end
  return azimuth, altitude, distance
end

-- A star, from its position in J2000 in degrees
function M.star(ra, dec, time, lat, lon)
  local t = centuries(time)
  local a, d = ra * RAD, dec * RAD
  local m, n = 1.2812 * t * RAD, .5567 * t * RAD
  return horizontal(a + m + n * sin(a) * math.tan(d), d + n * cos(a), time, lat, lon)
end

local function wrap(angle) return (angle + math.pi) % (2 * math.pi) - math.pi end

-- The next time the moon is this far from the sun. angle: 0 = new moon, 180 = full moon
function M.next_phase(time, angle)
  local function ahead(at)
    local moon, sun = ecliptic("moon", at), ecliptic("sun", at)
    return moon - sun - angle * RAD
  end
  local at = time + (-ahead(time) % (2 * math.pi)) / (2 * math.pi) * 29.530589 * 86400
  for _ = 1, 6 do at = at - wrap(ahead(at)) / (2 * math.pi) * 29.530589 * 86400 end
  if at < time then return M.next_phase(at + 20 * 86400, angle) end
  return at
end

local function apart(a1, h1, a2, h2) -- between two points of the sky, in degrees
  local c = sin(h1 * RAD) * sin(h2 * RAD) + cos(h1 * RAD) * cos(h2 * RAD) * cos((a1 - a2) * RAD)
  return math.acos(math.max(-1, math.min(1, c))) / RAD
end

-- The eclipse of the sun around a new moon as seen from this place, or nil: time of the maximum and the part
-- of the width of the sun that is covered
local function solar(new_moon, lat, lon)
  local best, when, annular
  for time = new_moon - 4 * 3600, new_moon + 4 * 3600, 240 do
    local sa, sh, sd = M.where("sun", time, lat, lon)
    if sh > 0 then
      local ma, mh, md = M.where("moon", time, lat, lon)
      local sun, moon = SUN_SIZE / sd, asin(MOON_RADIUS / (md - EARTH_RADIUS * sin(mh * RAD))) / RAD
      local distance = apart(sa, sh, ma, mh)
      local covered = (sun + moon - distance) / (2 * sun)
      if covered > (best or .01) then best, when, annular = covered, time, distance < sun - moon end
    end
  end
  return when, best, annular
end

-- The eclipse of the moon around a full moon, or nil: time of the maximum and the part of the moon in the full shadow
local function lunar(full_moon, lat, lon)
  local best, when
  for time = full_moon - 2 * 3600, full_moon + 2 * 3600, 240 do
    local ml, mb, md = ecliptic("moon", time)
    local sl, _, sd = ecliptic("sun", time)
    local offset = sqrt(wrap(ml - sl - math.pi) ^ 2 * cos(mb) ^ 2 + mb * mb) / RAD
    local moon = asin(MOON_RADIUS / md) / RAD
    local shadow = 1.02 * (asin(EARTH_RADIUS / md) / RAD + .00244 - SUN_SIZE / sd)
    local covered = (shadow + moon - offset) / (2 * moon)
    if covered > (best or .01) then best, when = covered, time end
  end
  if when then
    local half = 6300 * sqrt(math.min(1, best)) -- of the time it lasts
    for time = when - half, when + half, half / 6 do -- the moon has to be up at least for a part of it
      local _, altitude = M.where("moon", time, lat, lon)
      if altitude > 1 then return when, best end
    end
  end
  return nil
end

-- The next eclipse that can be seen from here, or the one that is just going on: "sun", "annular" or "moon",
-- its time and how large it is (1 and more = total).
-- months = how far to look
function M.next_eclipse(time, lat, lon, months)
  local at = time - 6 * 3600
  for _ = 1, months * 2 do
    local new, full = M.next_phase(at, 0), M.next_phase(at, 180)
    local sooner = math.min(new, full)
    local _, latitude = ecliptic("moon", sooner)
    if math.abs(latitude / RAD) < 1.7 then
      local when, covered, annular = (new < full and solar or lunar)(sooner, lat, lon)
      if when and when > time - 5400 then return annular and "annular" or new < full and "sun" or "moon", when, covered end
    end
    at = sooner + 86400
  end
end

return M
