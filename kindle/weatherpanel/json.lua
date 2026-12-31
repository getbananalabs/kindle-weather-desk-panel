-- Small JSON reader. Returns nil when the text is not valid JSON.
local esc = { b = "\b", f = "\f", n = "\n", r = "\r", t = "\t" }
local function utf8c(n)
  local f = math.floor
  if n < 128 then return string.char(n) end
  if n < 2048 then return string.char(192 + f(n / 64), 128 + n % 64) end
  return string.char(224 + f(n / 4096), 128 + f(n / 64) % 64, 128 + n % 64)
end
local value
local function ws(s, i) return s:find("%S", i) or #s + 1 end
local function str(s, i)
  local out, j = {}, i + 1
  while true do
    local k = s:find('["\\]', j) or error("string")
    out[#out + 1] = s:sub(j, k - 1)
    if s:sub(k, k) == '"' then return table.concat(out), k + 1 end
    local e = s:sub(k + 1, k + 1)
    if e == "u" then out[#out + 1] = utf8c(tonumber(s:sub(k + 2, k + 5), 16)); j = k + 6
    else out[#out + 1] = esc[e] or e; j = k + 2 end
  end
end
value = function(s, i)
  i = ws(s, i)
  local c = s:sub(i, i)
  if c == '"' then return str(s, i) end
  if c == "{" or c == "[" then
    local t, n, close = {}, 0, c == "{" and "}" or "]"
    i = ws(s, i + 1)
    if s:sub(i, i) == close then return t, i + 1 end
    while true do
      local k, v
      if c == "{" then k, i = str(s, ws(s, i)); i = ws(s, i); assert(s:sub(i, i) == ":"); i = i + 1 end
      v, i = value(s, i)
      n = n + 1
      if k then t[k] = v else t[n] = v end
      i = ws(s, i)
      local d = s:sub(i, i)
      if d == close then return t, i + 1 end
      assert(d == ","); i = i + 1
    end
  end
  for w, v in pairs({ ["true"] = true, ["false"] = false }) do if s:sub(i, i + #w - 1) == w then return v, i + #w end end
  if s:sub(i, i + 3) == "null" then return nil, i + 4 end
  local n = s:match("^-?[%d%.eE+-]+", i)
  return assert(tonumber(n)), i + #n
end
return function(s)
  local ok, v = pcall(value, s or "", 1)
  if ok then return v end
end
