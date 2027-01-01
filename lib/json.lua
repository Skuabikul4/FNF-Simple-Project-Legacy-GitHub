local json = {}
local esc = {['"']='\\"', ['\\']='\\\\', ['\n']='\\n', ['\r']='\\r', ['\t']='\\t'}
local function str(s) return '"' .. s:gsub('[%c"\\]', function(c) return esc[c] or string.format('\\u%04x', c:byte()) end) .. '"' end
local function enc(v, ind)
  local t = type(v)
  if t == "string" then return str(v) end
  if t == "number" then if v ~= v or v == math.huge or v == -math.huge then return "0" end return string.format("%.14g", v) end
  if t == "boolean" then return tostring(v) end
  if t ~= "table" then return "null" end
  local nxt = ind .. " "
  local out = {}
  if #v > 0 or next(v) == nil then
    for i = 1, #v do out[i] = enc(v[i], nxt) end
    if #out == 0 then return "[]" end
    return "[\n" .. nxt .. table.concat(out, ",\n" .. nxt) .. "\n" .. ind .. "]"
  end
  local keys = {}
  for k in pairs(v) do keys[#keys+1] = tostring(k) end
  table.sort(keys)
  for _, k in ipairs(keys) do out[#out+1] = str(k) .. ": " .. enc(v[k], nxt) end
  return "{\n" .. nxt .. table.concat(out, ",\n" .. nxt) .. "\n" .. ind .. "}"
end
function json.encode(v) return enc(v, "") end

function json.decode(s)
  local i = 1
  if s:sub(1,3) == "\239\187\191" then i = 4 end
  local function err(m) error("JSON: " .. m .. " (posición " .. i .. ")", 0) end
  local function ws() i = s:find("[^ \t\r\n]", i) or #s + 1 end
  local value
  local function u8(n)
    if n < 128 then return string.char(n) end
    if n < 2048 then return string.char(192 + math.floor(n/64), 128 + n%64) end
    return string.char(224 + math.floor(n/4096), 128 + math.floor(n/64)%64, 128 + n%64)
  end
  local function pstr()
    i = i + 1
    local b = {}
    while true do
      local j = s:find('["\\]', i)
      if not j then err("texto sin cerrar") end
      b[#b+1] = s:sub(i, j-1)
      if s:sub(j,j) == '"' then i = j + 1 break end
      local c = s:sub(j+1, j+1)
      if c == "u" then b[#b+1] = u8(tonumber(s:sub(j+2, j+5), 16) or 63) i = j + 6
      else b[#b+1] = ({n="\n", t="\t", r="\r", b="\b", f="\f"})[c] or c i = j + 2 end
    end
    return table.concat(b)
  end
  function value()
    ws()
    local c = s:sub(i,i)
    if c == '"' then return pstr() end
    if c == "{" or c == "[" then
      local obj, close = {}, c == "{" and "}" or "]"
      i = i + 1 ws()
      if s:sub(i,i) == close then i = i + 1 return obj end
      while true do
        if c == "{" then
          ws() if s:sub(i,i) ~= '"' then err("se esperaba una clave") end
          local k = pstr() ws()
          if s:sub(i,i) ~= ":" then err("se esperaba ':'") end
          i = i + 1
          obj[k] = value()
        else obj[#obj+1] = value() end
        ws()
        local d = s:sub(i,i) i = i + 1
        if d == close then return obj end
        if d ~= "," then err("se esperaba ','") end
      end
    end
    for word, v in pairs({["true"]=true, ["false"]=false, null=json}) do
      if s:sub(i, i+#word-1) == word then i = i + #word if v == json then return nil end return v end
    end
    local num = s:match("^-?%d+%.?%d*[eE]?[+-]?%d*", i)
    if num then i = i + #num return tonumber(num) end
    err("valor no válido")
  end
  return value()
end
return json
