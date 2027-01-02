-- Modules and books that the panel can download. Their list with fingerprints is a part of the panel (catalog.lua),
-- so nothing else than what was released with it is ever accepted. module.sh does the work.
local files, modules, catalog = require("files"), require("modules"), require("catalog")
local M = {}

local ADDRESS = "https://github.com/getbananalabs/kindle-weather-desk-panel/releases/download/modules/"

-- All books, those in the language first, and every module once: in the language, or in English when it is not translated
function M.items(language)
  local list, best, other = {}, {}, {}
  for _, item in ipairs(catalog) do
    if item.book then
      local books = item.lang == language and list or other
      books[#books + 1] = item
    else
      local rank = item.lang == language and 3 or item.lang == "*" and 2 or item.lang == "en" and 1 or 0
      if not best[item.id] then list[#list + 1] = item end
      if not best[item.id] or rank > best[item.id].rank then best[item.id] = { rank = rank, item = item } end
    end
  end
  for i, item in ipairs(list) do if not item.book then list[i] = best[item.id].item end end
  for _, item in ipairs(other) do list[#list + 1] = item end
  return list
end

local function run(...) -- everything comes from the catalog or from checked names of files
  local words = { "sh '" .. modules.HOME .. "/module.sh'" }
  for _, word in ipairs({ ... }) do words[#words + 1] = "'" .. word:gsub("'", "") .. "'" end
  local result = os.execute(table.concat(words, " ") .. " >/dev/null 2>&1")
  modules.forget()
  return result == true or result == 0
end

function M.add(item)
  return run("add", item.path, (os.getenv("PANEL_MODULES_URL") or ADDRESS) .. item.file, item.sum)
end
function M.remove(path) return run("remove", path) end

-- What the settings name and is not on the Kindle yet, for example after an update from version 1
function M.missing(conf)
  local list, wanted = {}, { ["books/" .. (conf.BOOK or "") .. ".txt"] = true }
  for name in (conf.SCREENS or ""):lower():gmatch("%a+") do wanted["modules/" .. name] = true end
  for _, item in ipairs(M.items(conf.LANGUAGE)) do
    if wanted[item.path] and not modules.has(item.path) then list[#list + 1] = item end
  end
  return list
end

-- Only what can be downloaded again may be removed on the screen
function M.is_released(path)
  for _, item in ipairs(catalog) do if item.path == path then return true end end
  return false
end

-- What was downloaded before this version of the panel, or in another language than the chosen one
function M.outdated(language)
  local list, sums = {}, files.read(modules.HOME .. "/sums") or ""
  for path, sum in sums:gmatch("(%S+) (%x+)\n") do
    for _, item in ipairs(M.items(language)) do
      if item.path == path and item.sum ~= sum and modules.has(path) then list[#list + 1] = item end
    end
  end
  return list
end

return M
