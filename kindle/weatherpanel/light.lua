-- Front light levels. The file `store` holds a level from 0 to 24, or "auto", which can be shifted: "auto+3".
local M = {}

M.LEVELS = { 0, 1, 3, 6, 10, 15, 20, 24 } -- steps that look about even to the eye

local function probe(property)
  local pipe = io.popen("lipc-get-prop com.lab126.powerd " .. property .. " 2>/dev/null")
  local value = pipe and tonumber(pipe:read("*l") or "")
  if pipe then pipe:close() end
  return value
end

-- Returns the level, and the shift when it is automatic
function M.now(store)
  local file = io.open(store)
  local text = file and file:read("*l") or ""
  if file then file:close() end
  local level = tonumber(text)
  if level then return level, nil end
  return probe("flIntensity") or 0, tonumber(text:match("^auto([+-]%d+)$")) or 0
end

-- level is a number or "auto". dir is the folder with light.sh. Returns what is in the store now.
-- shift = levels to add to the automatic light, start = the level to begin with
function M.set(store, level, dir, shift, start)
  local text = level == "auto" and level or string.format("%d", level)
  if shift and shift ~= 0 then text = text .. string.format("%+d", shift) end
  local file = io.open(store, "w")
  if file then
    file:write(text, "\n")
    file:close()
  end
  os.execute("sh '" .. dir .. "/light.sh' " .. text .. (start and string.format(" %d", start) or "") .. " >/dev/null")
  return text
end

-- One step up or down. Automatic light stays automatic and remembers the difference.
function M.step(store, up, dir)
  local now, shift = M.now(store)
  local highest = M.LEVELS[#M.LEVELS]
  local new = up and highest or 0
  if up then
    for i = #M.LEVELS, 1, -1 do
      if M.LEVELS[i] > now then new = M.LEVELS[i] end
    end
  else
    for _, level in ipairs(M.LEVELS) do
      if level < now then new = level end
    end
  end
  if shift and probe("alsLux") then
    return M.set(store, "auto", dir, math.max(-highest, math.min(highest, shift + new - now)), new)
  end
  return M.set(store, new, dir)
end

return M
