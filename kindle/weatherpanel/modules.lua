-- Screens that are modules: folders in "modules", each with
--   module.lua   returns { draw(p), and if it needs them: fetch(context), tap(p, x, y), rows(ui), offline, full }
--   texts.lua    its texts in every language, name = in the settings, tab = on the button
--   icon         48 x 48 for the button, made by tools/build-assets.mjs
-- See docs/modules.md
local files = require("files")
local M = { HOME = debug.getinfo(1, "S").source:match("^@(.*)/") or "." }

local ORDER = { "weather", "details", "normal", "sky", "picture", "history", "book" } -- others come after them
local found, loaded

local function folder() return os.getenv("PANEL_MODULES") or M.HOME .. "/modules" end
-- Is "modules/<name>" or "books/<name>.txt" here
function M.has(path)
  local name = path:match("^modules/(.*)")
  return files.read(name and folder() .. "/" .. name .. "/module.lua" or M.HOME .. "/" .. path) ~= nil
end
function M.forget() found, loaded = nil, {} end -- something was added or removed
M.forget()

function M.place(name)
  for i, known in ipairs(ORDER) do if known == name then return i end end
  return #ORDER + 1
end

-- Names of all screens there are, the weather first
function M.list()
  if found then return found end
  found = { "weather" }
  local listing = io.popen("ls '" .. folder() .. "' 2>/dev/null")
  for name in listing:lines() do
    if name:match("^%l+$") and name ~= "weather" and files.read(folder() .. "/" .. name .. "/module.lua") then found[#found + 1] = name end
  end
  listing:close()
  table.sort(found, function(a, b)
    if M.place(a) ~= M.place(b) then return M.place(a) < M.place(b) end
    return a < b
  end)
  return found
end

-- Fills in what is missing in a translation
function M.complete(texts, english)
  for key, text in pairs(english) do
    if texts[key] == nil then texts[key] = text
    elseif type(text) == "table" and type(texts[key]) == "table" then M.complete(texts[key], text) end
  end
  return texts
end

-- A module with its folder and texts. One that is broken says so when it is drawn
function M.load(name, language)
  if loaded[name] then return loaded[name] end
  local path = folder() .. "/" .. name
  package.path = package.path .. ";" .. path .. "/?.lua" -- for the other files of the module
  local ok, module = pcall(function()
    local module, texts = assert(loadfile(path .. "/module.lua"))(), assert(loadfile(path .. "/texts.lua"))()
    local english = texts.en or select(2, next(texts))
    assert(type(module.draw) == "function" and type(english.name) == "string", "not a module")
    english.tab = english.tab or english.name
    module.texts = texts[language] and M.complete(texts[language], english) or english
    return module
  end)
  if not ok then
    local problem = module
    module = { texts = { name = name, tab = name }, draw = function() error(problem, 0) end }
  end
  module.folder = path
  -- The file <base>-<language>.txt, or the same in the language that is there
  function module.in_language(base)
    for _, candidate in ipairs({ language, "en", "cs" }) do
      local file = path .. "/" .. base .. "-" .. candidate .. ".txt"
      if files.read(file) then return file end
    end
    error(base .. " is missing")
  end
  loaded[name] = module
  return module
end

return M
