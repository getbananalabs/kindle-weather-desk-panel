-- Unix time of a stamp such as 2027-01-31T08:00:00Z, 2027-01-31T08:00:00.5+00:00 or 2027-01-31T09:00:00+01:00.
-- Returns nil for anything else.
return function(stamp)
  local y, m, d, hour, minute, second, zone =
    tostring(stamp):match("^(%d+)-(%d+)-(%d+)T(%d+):(%d+):(%d+)%.?%d*(.*)$")
  if not y then return nil end
  local offset = 0
  if zone ~= "Z" then
    local sign, zone_hours, zone_minutes = zone:match("^([+-])(%d%d):?(%d%d)$")
    if not sign then return nil end
    offset = (zone_hours * 60 + zone_minutes) * (sign == "-" and -60 or 60)
  end
  y, m = tonumber(y), tonumber(m)
  if m <= 2 then y, m = y - 1, m + 12 end -- the year begins in March, so a leap day is its last day
  local days = 365 * y + math.floor(y / 4) - math.floor(y / 100) + math.floor(y / 400)
    + math.floor((153 * (m - 3) + 2) / 5) + d - 719469
  return days * 86400 + hour * 3600 + minute * 60 + second - offset
end
