-- Official weather warnings from MeteoAlarm, which collects them from the weather services of Europe.
-- WARNINGS in config.txt holds the country and the area, for example: czechia, Praha
local files, json, unix_time = require("files"), require("json"), require("dates")
local M = {}

local FEED = "https://feeds.meteoalarm.org/feeds/meteoalarm-legacy-atom-"
local AHEAD = 24 * 3600 -- warnings that start later are not shown yet
local LEVELS = { Yellow = 1, Orange = 2, Red = 3 }
-- Words in the name of a warning and the text for it, the first match counts
local KINDS = {
  { "thunder", "storm" }, { "flood", "flood" }, { "wind", "wind" }, { "snow", "snow" }, { "ice", "snow" },
  { "fog", "fog" }, { "high", "heat" }, { "low", "frost" }, { "coast", "coast" }, { "fire", "fire" },
  { "avalanch", "avalanche" }, { "rain", "rain" },
}

function M.place(conf)
  return (conf.WARNINGS or ""):match("^%s*([%a%-]+)%s*,%s*(.-)%s*$")
end

-- An entry names one area or a list of them. Only the whole name counts: "Jičín" is not "Nový Jičín"
local function has_area(text, area)
  if text == area then return true end
  for part in text:gmatch("[^,;()]+") do
    local name = part:match("^%s*(.-)%s*$")
    if name == area or name == "Hlavní město " .. area then return true end
  end
  return false
end

local function kind_of(name)
  name = name:lower()
  for _, row in ipairs(KINDS) do
    if name:find(row[1], 1, true) then return row[2] end
  end
  return "other"
end

-- All warnings for the area in the text of the feed, the same one only once
function M.parse(feed, area)
  local list, seen = {}, {}
  area = area:gsub("&", "&amp;")
  for entry in feed:gmatch("<entry>(.-)</entry>") do
    local function tag(name) return entry:match("<" .. name .. ">%s*(.-)%s*</" .. name .. ">") or "" end
    local color, name = tag("title"):match("^(%a+) (.-) Warning")
    local from, to = unix_time(tag("cap:onset")) or unix_time(tag("cap:effective")), unix_time(tag("cap:expires"))
    if LEVELS[color] and from and to and tag("cap:status") == "Actual" and tag("cap:message_type") ~= "Cancel"
      and has_area(tag("cap:areaDesc"), area) then
      local warning = { kind = kind_of(name), level = LEVELS[color], from = from, to = to }
      local key = string.format("%s %d %d %d", warning.kind, warning.level, from, to)
      if not seen[key] then list[#list + 1] = warning end
      seen[key] = true
    end
  end
  return list
end

-- Downloads the warnings into the state folder. The last ones stay when it fails, they know when they end.
function M.fetch(conf, state, download, note)
  local country, area = M.place(conf)
  if not country or area == "" or conf.SHOW_WARNINGS == "off" then
    os.remove(state .. "/warnings.json")
    return
  end
  local feed = download(FEED .. country:lower())
  if not (feed and feed:find("<feed", 1, true)) then return note("no weather warnings: the feed did not come") end
  if not feed:find("</feed>", -200, true) then return note("no weather warnings: the feed is not complete") end
  local rows = {}
  for i, w in ipairs(M.parse(feed, area)) do
    rows[i] = string.format('{"kind":"%s","level":%d,"from":%d,"to":%d}', w.kind, w.level, w.from, w.to)
  end
  files.write(state .. "/warnings.json", "[" .. table.concat(rows, ",") .. "]")
end

-- The most serious warning now or in the next 24 hours, and how many there are
function M.current(conf, state, now)
  if conf.SHOW_WARNINGS == "off" or not M.place(conf) then return nil, 0 end
  local top, count = nil, 0
  for _, w in ipairs(json(files.read(state .. "/warnings.json")) or {}) do
    if w.to > now and w.from < now + AHEAD then
      count = count + 1
      if not top or w.level > top.level or w.level == top.level and w.from < top.from then top = w end
    end
  end
  return top, count
end

return M
