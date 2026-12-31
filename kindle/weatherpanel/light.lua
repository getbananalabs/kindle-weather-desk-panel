-- Front light levels. The file `store` holds "auto" or a level from 0 to 24.
local M = {}

M.LEVELS = { 0, 1, 3, 6, 10, 15, 20, 24 } -- steps that look about even to the eye

-- Returns the level and whether it is automatic
function M.now(store)
  local file = io.open(store)
  local level = file and tonumber(file:read("*l") or "")
  if file then file:close() end
  if level then return level, false end
  local probe = io.popen("lipc-get-prop com.lab126.powerd flIntensity 2>/dev/null")
  if probe then
    level = tonumber(probe:read("*l") or "")
    probe:close()
  end
  return level or 0, true
end

-- level is a number or "auto". dir is the folder with light.sh. Returns the level as text.
function M.set(store, level, dir)
  local text = level == "auto" and level or string.format("%d", level)
  local file = io.open(store, "w")
  if file then
    file:write(text, "\n")
    file:close()
  end
  os.execute("sh '" .. dir .. "/light.sh' " .. text)
  return text
end

-- One step up or down
function M.step(store, up, dir)
  local now, highest = M.now(store), M.LEVELS[#M.LEVELS]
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
  return M.set(store, new, dir)
end

return M
