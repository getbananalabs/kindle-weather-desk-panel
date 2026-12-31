-- Reads and writes whole files.
local M = {}

function M.read(path)
  local file = io.open(path, "rb")
  if not file then return nil end
  local text = file:read("*a")
  file:close()
  return text
end

-- Writes a new file next to the old one first, so a reader never sees half of it.
function M.write(path, text)
  local file = assert(io.open(path .. ".new", "wb"))
  file:write(text)
  file:close()
  os.rename(path .. ".new", path)
end

return M
