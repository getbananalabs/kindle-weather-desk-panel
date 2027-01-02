-- Reads and writes whole files.
local M = {}

function M.read(path)
  local file = io.open(path, "rb")
  if not file then return nil end
  local text = file:read("*a")
  file:close()
  return text
end

-- Writes a new file next to the old one first, so a reader never sees half of it, not even when the space runs out.
function M.write(path, text)
  local file = assert(io.open(path .. ".new", "wb"))
  local written = file:write(text)
  if not (file:close() and written) then
    os.remove(path .. ".new")
    error("no space for " .. path, 0)
  end
  os.rename(path .. ".new", path)
end

return M
