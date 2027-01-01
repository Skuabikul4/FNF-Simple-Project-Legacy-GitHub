-- PyLua: intérprete (traductor a Lua) de un subconjunto de Python, sin instalar nada.
local M = {}

---------------------------------------------------------------- runtime
local List, Dict = {}, {}
local py = {}
local function list(t, n) t.n = n or #t return setmetatable(t, List) end
List.__index = function(t, k) return nil end
local function isList(v) return getmetatable(v) == List end
local function isDict(v) return getmetatable(v) == Dict end
py.list = function(...) return list({...}, select("#", ...)) end
py.dict = function(...)
  local d = setmetatable({keys = list({}, 0), map = {}}, Dict)
  local a = {...}
  for i = 1, select("#", ...), 2 do py.set(d, a[i], a[i+1]) end
  return d
end
function py.truth(v)
  if v == nil or v == false or v == 0 or v == "" then return false end
  if isList(v) then return v.n > 0 end
  if isDict(v) then return v.keys.n > 0 end
  return true
end
local function idx(n, i) if i < 0 then i = i + n end return i + 1 end
function py.get(o, k)
  if isList(o) then
    local i = idx(o.n, k)
    if i < 1 or i > o.n then error("índice fuera de rango", 2) end
    return rawget(o, i)
  elseif isDict(o) then
    local v = o.map[k]
    if v == nil then error("clave no encontrada: " .. tostring(k), 2) end
    return v
  elseif type(o) == "string" then local i = idx(#o, k) return o:sub(i, i)
  end
  return o[k]
end
function py.set(o, k, v)
  if isList(o) then
    local i = idx(o.n, k)
    if i < 1 or i > o.n then error("índice fuera de rango", 2) end
    rawset(o, i, v)
  elseif isDict(o) then
    if o.map[k] == nil then o.keys.n = o.keys.n + 1 rawset(o.keys, o.keys.n, k) end
    o.map[k] = v
  else o[k] = v end
end
function py.str(v)
  if v == nil then return "None" elseif v == true then return "True" elseif v == false then return "False" end
  if type(v) == "number" then if v == math.floor(v) and math.abs(v) < 1e15 then return string.format("%d", v) end return tostring(v) end
  local function r(x) if type(x) == "string" then return "'" .. x .. "'" end return py.str(x) end
  if isList(v) then local o = {} for i = 1, v.n do o[i] = r(rawget(v, i)) end return "[" .. table.concat(o, ", ") .. "]" end
  if isDict(v) then local o = {} for i = 1, v.keys.n do local k = rawget(v.keys, i) o[i] = r(k) .. ": " .. r(v.map[k]) end return "{" .. table.concat(o, ", ") .. "}" end
  return tostring(v)
end
function py.add(a, b)
  if type(a) == "string" then
    if type(b) ~= "string" then error("no se puede sumar texto y " .. type(b) .. " (usa str())", 2) end
    return a .. b
  end
  if isList(a) then
    local r = list({}, 0)
    for _, l in ipairs({a, b}) do for i = 1, l.n do r.n = r.n + 1 rawset(r, r.n, rawget(l, i)) end end
    return r
  end
  return a + b
end
function py.mul(a, b)
  if type(a) == "string" then return a:rep(math.min(b, 10000)) end
  if isList(a) then
    if a.n * b > 100000 then error("lista demasiado grande", 2) end
    local r = list({}, 0)
    for _ = 1, b do for i = 1, a.n do r.n = r.n + 1 rawset(r, r.n, rawget(a, i)) end end
    return r
  end
  return a * b
end
function py.mod(a, b)
  if type(a) == "string" then
    local args = isList(b) and b or py.list(b)
    local i = 0
    return (a:gsub("%%([-+ 0-9.]*)([sdifr%%])", function(f, c)
      if c == "%" then return "%" end
      i = i + 1
      local v = rawget(args, i)
      if c == "s" or c == "r" then return py.str(v) end
      if c == "i" then c = "d" end
      if c == "d" then v = math.floor(v) end
      return string.format("%" .. f .. c, v)
    end))
  end
  return a % b
end
function py.eq(a, b)
  if a == b then return true end
  if isList(a) and isList(b) then
    if a.n ~= b.n then return false end
    for i = 1, a.n do if not py.eq(rawget(a, i), rawget(b, i)) then return false end end
    return true
  end
  return false
end
function py.contains(c, v)
  if type(c) == "string" then return c:find(v, 1, true) ~= nil end
  if isDict(c) then return c.map[v] ~= nil end
  if isList(c) then for i = 1, c.n do if py.eq(rawget(c, i), v) then return true end end return false end
  return c[v] ~= nil
end
function py.And(a, f) if py.truth(a) then return f() end return a end
function py.Or(a, f) if py.truth(a) then return a end return f() end
function py.len(v)
  if type(v) == "string" then return #v end
  if isList(v) then return v.n end
  if isDict(v) then return v.keys.n end
  return #v
end
function py.seq(v)
  if isList(v) then return v end
  if isDict(v) then return v.keys end
  local r = list({}, 0)
  if type(v) == "string" then for c in v:gmatch("[%z\1-\127\194-\244][\128-\191]*") do r.n = r.n + 1 rawset(r, r.n, c) end return r end
  if type(v) == "table" then for i = 1, #v do r.n = i rawset(r, i, v[i]) end return r end
  error("el objeto no se puede recorrer", 2)
end
function py.slice(o, a, b, step)
  local n = py.len(o)
  step = step or 1
  local function clamp(x, d) if x == nil then return d end if x < 0 then x = x + n end return math.max(step < 0 and -1 or 0, math.min(x, step < 0 and n-1 or n)) end
  a = clamp(a, step < 0 and n-1 or 0)
  b = clamp(b, step < 0 and -1 or n)
  local r = {}
  for i = a, b - (step < 0 and -1 or 1), step do r[#r+1] = py.get(o, i) end
  if type(o) == "string" then return table.concat(r) end
  return list(r, #r)
end
function py.range(a, b, s)
  if b == nil then a, b = 0, a end
  s = s or 1
  if s == 0 then error("range() con paso 0", 2) end
  local r, n = {}, 0
  for i = a, b - (s > 0 and 1 or -1), s do n = n + 1 r[n] = i if n > 1000000 then error("range demasiado grande", 2) end end
  return list(r, n)
end
local function sortL(l, key, rev)
  local t = {}
  for i = 1, l.n do t[i] = rawget(l, i) end
  table.sort(t, function(x, y) if key then x, y = key(x), key(y) end if rev then return y < x end return x < y end)
  for i = 1, l.n do rawset(l, i, t[i]) end
end
local listM = {
  append = function(l, v) l.n = l.n + 1 rawset(l, l.n, v) end,
  pop = function(l, i)
    if l.n == 0 then error("pop de una lista vacía", 2) end
    i = idx(l.n, i or l.n - 1)
    local v = rawget(l, i)
    for j = i, l.n do rawset(l, j, rawget(l, j+1)) end
    l.n = l.n - 1
    return v
  end,
  insert = function(l, i, v)
    i = math.max(1, math.min(idx(l.n, i), l.n + 1))
    for j = l.n, i, -1 do rawset(l, j+1, rawget(l, j)) end
    rawset(l, i, v) l.n = l.n + 1
  end,
  index = function(l, v) for i = 1, l.n do if py.eq(rawget(l, i), v) then return i - 1 end end error("valor no encontrado", 2) end,
  count = function(l, v) local c = 0 for i = 1, l.n do if py.eq(rawget(l, i), v) then c = c + 1 end end return c end,
  clear = function(l) for i = 1, l.n do rawset(l, i, nil) end l.n = 0 end,
  sort = function(l) sortL(l) end,
  reverse = function(l) for i = 1, math.floor(l.n/2) do local j = l.n - i + 1 local a, b = rawget(l, i), rawget(l, j) rawset(l, i, b) rawset(l, j, a) end end,
}
listM.remove = function(l, v) listM.pop(l, listM.index(l, v)) end
listM.extend = function(l, o) o = py.seq(o) for i = 1, o.n do listM.append(l, rawget(o, i)) end end
local dictM = {
  get = function(d, k, def) local v = d.map[k] if v == nil then return def end return v end,
  keys = function(d) return d.keys end,
  values = function(d) local r = list({}, 0) for i = 1, d.keys.n do listM.append(r, d.map[rawget(d.keys, i)]) end return r end,
  items = function(d) local r = list({}, 0) for i = 1, d.keys.n do local k = rawget(d.keys, i) listM.append(r, py.list(k, d.map[k])) end return r end,
  pop = function(d, k, def) local v = d.map[k] if v == nil then return def end d.map[k] = nil for i = 1, d.keys.n do if rawget(d.keys, i) == k then listM.pop(d.keys, i-1) break end end return v end,
}
local strM = {
  upper = string.upper, lower = string.lower,
  strip = function(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end,
  startswith = function(s, p) return s:sub(1, #p) == p end,
  endswith = function(s, p) return p == "" or s:sub(-#p) == p end,
  replace = function(s, a, b) return (s:gsub(a:gsub("%p", "%%%0"), (b:gsub("%%", "%%%%")))) end,
  find = function(s, p) return (s:find(p, 1, true) or 0) - 1 end,
  join = function(s, l) l = py.seq(l) local t = {} for i = 1, l.n do t[i] = rawget(l, i) end return table.concat(t, s) end,
  split = function(s, sep)
    local r = list({}, 0)
    if not sep then for w in s:gmatch("%S+") do listM.append(r, w) end return r end
    local i = 1
    while true do
      local a, b = s:find(sep, i, true)
      if not a then listM.append(r, s:sub(i)) return r end
      listM.append(r, s:sub(i, a-1)) i = b + 1
    end
  end,
}
function py.method(o, name, ...)
  local m
  if type(o) == "string" then m = strM[name]
  elseif isList(o) then m = listM[name]
  elseif isDict(o) then m = dictM[name]
  elseif type(o) == "table" then
    local own = rawget(o, name)
    if own ~= nil then return own(...) end
    local mt = getmetatable(o)
    if mt and mt.__pyclass then
      local f = mt.__index[name]
      if f then return f(o, ...) end
    end
  end
  if not m then error("no existe el método '" .. name .. "'", 2) end
  return m(o, ...)
end
function py.attr(o, name)
  if type(o) ~= "table" then return function(...) return py.method(o, name, ...) end end
  local v = o[name]
  local mt = getmetatable(o)
  if type(v) == "function" and mt and mt.__pyclass and rawget(o, name) == nil then return function(...) return v(o, ...) end end
  return v
end
function py.class(base, body)
  local c = {}
  if base then setmetatable(c, {__index = base.__dict}) end
  body(c)
  local mt = {__index = c, __pyclass = true}
  local cls = setmetatable({__dict = c}, {
    __call = function(_, ...)
      local o = setmetatable({}, mt)
      if c.__init__ then c.__init__(o, ...) end
      return o
    end,
    __index = c })
  return cls
end
function py.fmt(v, spec) if spec == "" then return py.str(v) end local c = spec:match("[dfs]$") local f = spec:gsub("[dfs]$", "") if c == "d" then v = math.floor(v) end return string.format("%" .. f .. (c or "s"), v) end

function M.builtins(env)
  env.py = py
  env.len = py.len
  env.range = py.range
  env.str = py.str
  env.int = function(v) v = tonumber(v) or (v == true and 1) or (v == false and 0) if not v then error("int(): valor no válido", 2) end return v < 0 and math.ceil(v) or math.floor(v) end
  env.float = function(v) return tonumber(v) end
  env.bool = py.truth
  env.abs = math.abs
  env.round = function(v, n) local m = 10 ^ (n or 0) return math.floor(v * m + 0.5) / m end
  local function pick(cmp, a, ...)
    local l = select("#", ...) == 0 and py.seq(a) or py.list(a, ...)
    local r = rawget(l, 1)
    for i = 2, l.n do local v = rawget(l, i) if cmp(v, r) then r = v end end
    return r
  end
  env.min = function(...) return pick(function(a, b) return a < b end, ...) end
  env.max = function(...) return pick(function(a, b) return a > b end, ...) end
  env.sum = function(l) l = py.seq(l) local s = 0 for i = 1, l.n do s = s + rawget(l, i) end return s end
  env.sorted = function(l, key, rev) local r = py.slice(py.seq(l), nil, nil) sortL(r, key, rev) return r end
  env.list = function(v) if v == nil then return list({}, 0) end return py.slice(py.seq(v), nil, nil) end
  env.dict = function() return py.dict() end
  env.enumerate = function(v) v = py.seq(v) local r = list({}, 0) for i = 1, v.n do listM.append(r, py.list(i-1, rawget(v, i))) end return r end
  env.zip = function(a, b) a, b = py.seq(a), py.seq(b) local r = list({}, 0) for i = 1, math.min(a.n, b.n) do listM.append(r, py.list(rawget(a, i), rawget(b, i))) end return r end
  env.print = function(...)
    local t = {}
    for i = 1, select("#", ...) do t[i] = py.str((select(i, ...))) end
    if env.debugPrint then env.debugPrint(table.concat(t, " ")) end
  end
  local mm = {pi = math.pi, sin = math.sin, cos = math.cos, tan = math.tan, sqrt = math.sqrt, floor = math.floor, ceil = math.ceil,
    atan2 = math.atan2, exp = math.exp, log = math.log, pow = math.pow, fabs = math.abs, inf = math.huge}
  local rnd = {
    random = function() return love.math.random() end,
    randint = function(a, b) return love.math.random(a, b) end,
    uniform = function(a, b) return a + love.math.random() * (b - a) end,
    choice = function(l) l = py.seq(l) return rawget(l, love.math.random(1, l.n)) end,
  }
  env.__modules = {math = mm, random = rnd}
end

---------------------------------------------------------------- lexer
local ops = {"**=", "//=", "==", "!=", "<=", ">=", "+=", "-=", "*=", "/=", "%=", "**", "//", "->",
  "+", "-", "*", "/", "%", "<", ">", "=", "(", ")", "[", "]", "{", "}", ",", ":", ".", ";"}
local function lex(src)
  local toks, indents, depth, line, i = {}, {0}, 0, 1, 1
  src = src:gsub("\r", "") .. "\n"
  local n = #src
  local function push(t, v) toks[#toks+1] = {t = t, v = v, line = line} end
  local bol = true
  while i <= n do
    if bol and depth == 0 then
      local sp = src:match("^[ \t]*", i)
      local w = 0
      for c in sp:gmatch(".") do w = c == "\t" and (math.floor(w/4)+1)*4 or w + 1 end
      i = i + #sp
      local c = src:sub(i, i)
      if c == "\n" then line = line + 1 i = i + 1
      elseif c == "#" then i = src:find("\n", i) or n + 1
      else
        bol = false
        if w > indents[#indents] then indents[#indents+1] = w push("indent") end
        while w < indents[#indents] do table.remove(indents) push("dedent") end
        if w ~= indents[#indents] then error("línea " .. line .. ": sangría incorrecta", 0) end
      end
    else
      local c = src:sub(i, i)
      if c == "\n" then
        if depth == 0 then push("newline") bol = true end
        line = line + 1 i = i + 1
      elseif c == " " or c == "\t" or c == "\\" then i = i + 1
      elseif c == "#" then i = src:find("\n", i) or n + 1
      else
        local prefix = src:match("^[fFrR]?[\"']", i)
        if prefix then
          local f = prefix:lower():sub(1,1) == "f"
          local raw = prefix:lower():sub(1,1) == "r"
          i = i + #prefix - 1
          local q = src:sub(i, i)
          local triple = src:sub(i, i+2) == q:rep(3)
          if triple then q = q:rep(3) end
          i = i + #q
          local b = {}
          while true do
            if i > n then error("línea " .. line .. ": texto sin cerrar", 0) end
            if src:sub(i, i+#q-1) == q then i = i + #q break end
            local ch = src:sub(i, i)
            if ch == "\n" then if not triple then error("línea " .. line .. ": texto sin cerrar", 0) end line = line + 1 end
            if ch == "\\" and not raw then
              local e = src:sub(i+1, i+1)
              b[#b+1] = ({n="\n", t="\t", ["\\"]="\\", ["'"]="'", ['"']='"'})[e] or ("\\" .. e)
              i = i + 2
            else b[#b+1] = ch i = i + 1 end
          end
          push(f and "fstr" or "str", table.concat(b))
        elseif c:match("%d") or (c == "." and src:sub(i+1, i+1):match("%d")) then
          local num = src:match("^0[xX]%x+", i) or src:match("^%d*%.?%d*[eE][+-]?%d+", i) or src:match("^%d*%.?%d*", i)
          push("num", num) i = i + #num
        elseif c:match("[%a_\128-\255]") then
          local w = src:match("^[%w_\128-\255]+", i)
          push("name", w) i = i + #w
        else
          local found
          for _, o in ipairs(ops) do if src:sub(i, i+#o-1) == o then found = o break end end
          if not found then error("línea " .. line .. ": carácter inesperado '" .. c .. "'", 0) end
          if found == "(" or found == "[" or found == "{" then depth = depth + 1 end
          if found == ")" or found == "]" or found == "}" then depth = depth - 1 end
          push("op", found) i = i + #found
        end
      end
    end
  end
  while #indents > 1 do table.remove(indents) push("dedent") end
  push("eof")
  return toks
end

---------------------------------------------------------------- parser + generador
local luakw = {["end"]=1, ["local"]=1, ["repeat"]=1, ["until"]=1, ["then"]=1, ["nil"]=1, ["function"]=1, ["elseif"]=1, ["do"]=1, ["goto"]=1, ["py"]=1}
local function id(name)
  if name:match("[\128-\255]") then name = name:gsub("[\128-\255]", function(c) return "x" .. c:byte() end) end
  if luakw[name] then return name .. "_py" end
  return name
end
local function q(s) return (string.format("%q", s):gsub("\\\n", "\\n")) end

local compile
local function parser(toks)
  local p, P = 1, {}
  local function peek(o) return toks[p + (o or 0)] end
  local function is(v, o) local t = peek(o) return (t.t == "op" or t.t == "name") and t.v == v end
  local function fail(m) error("línea " .. peek().line .. ": " .. m, 0) end
  local function nextt() local t = toks[p] p = p + 1 return t end
  local function accept(v) if is(v) then p = p + 1 return true end return false end
  local function expect(v) if not accept(v) then fail("se esperaba '" .. v .. "'") end end
  local function name() if peek().t ~= "name" then fail("se esperaba un nombre") end return id(nextt().v) end
  local expr, orexpr

  local function exprlist(close)
    local out = {}
    while not is(close) do
      out[#out+1] = expr()
      if not accept(",") then break end
    end
    expect(close)
    return out
  end
  local function comprehension(elem, close, dictv)
    expect("for")
    local vars = {name()}
    while accept(",") do vars[#vars+1] = name() end
    expect("in")
    local it = orexpr()
    local cond
    if accept("if") then cond = orexpr() end
    expect(close)
    local loopv = #vars == 1 and vars[1] or "_t"
    local unpackv = ""
    if #vars > 1 then
      local parts = {}
      for i = 1, #vars do parts[i] = "py.get(_t," .. (i-1) .. ")" end
      unpackv = "local " .. table.concat(vars, ",") .. "=" .. table.concat(parts, ",") .. " "
    end
    local add = dictv and ("py.set(_r," .. elem .. "," .. dictv .. ")") or ("py.method(_r,'append'," .. elem .. ")")
    if cond then add = "if py.truth(" .. cond .. ") then " .. add .. " end" end
    return "(function() local _r=" .. (dictv and "py.dict()" or "py.list()") .. " local _s=py.seq(" .. it .. ") for _i=1,_s.n do local " .. loopv .. "=rawget(_s,_i) " .. unpackv .. add .. " end return _r end)()"
  end

  local function atom()
    local t = nextt()
    if t.t == "num" then return t.v, "const" end
    if t.t == "str" then
      local s = t.v
      while peek().t == "str" do s = s .. nextt().v end
      return q(s), "const"
    end
    if t.t == "fstr" then
      local parts, s, i = {}, t.v, 1
      local buf = ""
      while i <= #s do
        local c = s:sub(i, i)
        if (c == "{" or c == "}") and s:sub(i+1, i+1) == c then buf = buf .. c i = i + 2
        elseif c == "{" then
          local j = s:find("}", i, true)
          if not j then fail("f-string sin '}'") end
          local inner = s:sub(i+1, j-1)
          local code, spec = inner:match("^(.-):([%d%.%-%+]*[dfs]?)$")
          code, spec = code or inner, spec or ""
          local sub = parser(lex(code))
          if buf ~= "" then parts[#parts+1] = q(buf) buf = "" end
          parts[#parts+1] = "py.fmt(" .. sub.expr() .. "," .. q(spec) .. ")"
          i = j + 1
        else buf = buf .. c i = i + 1 end
      end
      if buf ~= "" or #parts == 0 then parts[#parts+1] = q(buf) end
      return "(" .. table.concat(parts, "..") .. ")", "const"
    end
    if t.t == "name" then
      if t.v == "True" then return "true", "const" end
      if t.v == "False" then return "false", "const" end
      if t.v == "None" then return "nil", "const" end
      if t.v == "lambda" then
        local args = {}
        while not is(":") do args[#args+1] = name() accept(",") end
        expect(":")
        return "(function(" .. table.concat(args, ",") .. ") return " .. expr() .. " end)", "paren"
      end
      return id(t.v), "name"
    end
    if t.v == "(" then
      if accept(")") then return "py.list()", "paren" end
      local e = expr()
      if accept(",") then
        local items = exprlist(")")
        table.insert(items, 1, e)
        return "py.list(" .. table.concat(items, ",") .. ")", "paren"
      end
      expect(")")
      return "(" .. e .. ")", "paren"
    end
    if t.v == "[" then
      if accept("]") then return "py.list()", "paren" end
      local e = expr()
      if is("for") then return comprehension(e, "]"), "paren" end
      local items = {}
      if accept(",") then items = exprlist("]") else expect("]") end
      table.insert(items, 1, e)
      return "py.list(" .. table.concat(items, ",") .. ")", "paren"
    end
    if t.v == "{" then
      local out = {}
      while not is("}") do
        local k = expr() expect(":")
        local v = expr()
        if #out == 0 and is("for") then return comprehension(k, "}", v), "paren" end
        out[#out+1] = k out[#out+1] = v
        if not accept(",") then break end
      end
      expect("}")
      return "py.dict(" .. table.concat(out, ",") .. ")", "paren"
    end
    p = p - 1
    fail("expresión no válida cerca de '" .. tostring(t.v or t.t) .. "'")
  end

  -- devuelve código, tipo y (objeto, clave) para poder asignar
  local function postfix()
    local code, kind = atom()
    local obj, key
    while true do
      if is("(") then
        p = p + 1
        local args = {}
        while not is(")") do
          if peek().t == "name" and is("=", 1) then fail("los argumentos con nombre no están soportados; pásalos por posición") end
          args[#args+1] = expr()
          if not accept(",") then break end
        end
        expect(")")
        local a = table.concat(args, ",")
        if kind == "attr" then code = "py.method(" .. obj .. "," .. key .. (a ~= "" and "," .. a or "") .. ")"
        else
          if kind == "const" then code = "(" .. code .. ")" end
          code = code .. "(" .. a .. ")"
        end
        kind = "call"
      elseif accept("[") then
        local a, b, c
        if not is(":") then a = expr() end
        if accept(":") then
          if not is("]") and not is(":") then b = expr() end
          if accept(":") and not is("]") then c = expr() end
          expect("]")
          code = "py.slice(" .. code .. "," .. (a or "nil") .. "," .. (b or "nil") .. "," .. (c or "nil") .. ")"
          kind = "call"
        else
          expect("]")
          obj, key = code, a
          code = "py.get(" .. obj .. "," .. key .. ")"
          kind = "index"
        end
      elseif accept(".") then
        local n = name()
        obj, key = code, q(n)
        code = "py.attr(" .. obj .. "," .. key .. ")"
        kind = "attr"
      else break end
    end
    return code, kind, obj, key
  end

  local function power()
    local a = postfix()
    if accept("**") then
      local b
      if accept("-") then b = "(-" .. power() .. ")" else b = power() end
      return "(" .. a .. "^" .. b .. ")"
    end
    return a
  end
  local function unary() if accept("-") then return "(-" .. unary() .. ")" end accept("+") return power() end
  local function term()
    local a = unary()
    while true do
      if accept("*") then a = "py.mul(" .. a .. "," .. unary() .. ")"
      elseif accept("//") then a = "math.floor(" .. a .. "/" .. unary() .. ")"
      elseif accept("/") then a = "(" .. a .. "/" .. unary() .. ")"
      elseif accept("%") then a = "py.mod(" .. a .. "," .. unary() .. ")"
      else return a end
    end
  end
  local function arith()
    local a = term()
    while true do
      if accept("+") then a = "py.add(" .. a .. "," .. term() .. ")"
      elseif accept("-") then a = "(" .. a .. "-" .. term() .. ")"
      else return a end
    end
  end
  local function comparison()
    local a = arith()
    local chain, left = {}, a
    while true do
      local op
      if is("==") or is("!=") or is("<") or is(">") or is("<=") or is(">=") then op = nextt().v
      elseif is("in") then p = p + 1 op = "in"
      elseif is("not") and is("in", 1) then p = p + 2 op = "notin"
      elseif is("is") then p = p + 1 op = accept("not") and "isnot" or "is"
      else break end
      local b = arith()
      local c
      if op == "==" then c = "py.eq(" .. left .. "," .. b .. ")"
      elseif op == "!=" then c = "(not py.eq(" .. left .. "," .. b .. "))"
      elseif op == "in" then c = "py.contains(" .. b .. "," .. left .. ")"
      elseif op == "notin" then c = "(not py.contains(" .. b .. "," .. left .. "))"
      elseif op == "is" then c = "(" .. left .. "==" .. b .. ")"
      elseif op == "isnot" then c = "(" .. left .. "~=" .. b .. ")"
      else c = "(" .. left .. op .. b .. ")" end
      chain[#chain+1] = c
      left = b
    end
    if #chain == 0 then return a end
    return "(" .. table.concat(chain, " and ") .. ")"
  end
  local function notexpr() if accept("not") then return "(not py.truth(" .. notexpr() .. "))" end return comparison() end
  local function andexpr() local a = notexpr() while accept("and") do a = "py.And(" .. a .. ",function() return " .. notexpr() .. " end)" end return a end
  function orexpr() local a = andexpr() while accept("or") do a = "py.Or(" .. a .. ",function() return " .. andexpr() .. " end)" end return a end
  function expr()
    local a = orexpr()
    if accept("if") then
      local c = orexpr() expect("else")
      local b = expr()
      return "(function() if py.truth(" .. c .. ") then return " .. a .. " else return " .. b .. " end end)()"
    end
    return a
  end
  P.expr = expr

  -------- sentencias
  local scopes = {}
  local loopn = 0
  local loops = {}
  local block

  local function assignTarget(kind, code, obj, key, value)
    if kind == "name" then
      local s = scopes[#scopes]
      if s and not s.globals[code] then s.locals[code] = true end
      return code .. "=" .. value
    elseif kind == "index" then return "py.set(" .. obj .. "," .. key .. "," .. value .. ")"
    elseif kind == "attr" then return obj .. "[" .. key .. "]=" .. value
    end
    fail("no se puede asignar a esa expresión")
  end

  local function simple()
    if accept("pass") then return "" end
    if accept("break") then return "do break end" end
    if accept("continue") then
      local l = loops[#loops]
      if not l then fail("continue fuera de un bucle") end
      l.cont = true
      return "goto cont" .. l.n
    end
    if accept("return") then
      if peek().t == "newline" or peek().t == "eof" then return "do return end" end
      local e = expr()
      if accept(",") then
        local t = {e}
        repeat t[#t+1] = expr() until not accept(",")
        e = "py.list(" .. table.concat(t, ",") .. ")"
      end
      return "do return " .. e .. " end"
    end
    if accept("global") or accept("nonlocal") then
      repeat
        local n = name()
        local s = scopes[#scopes]
        if s then s.globals[n] = true s.locals[n] = nil end
      until not accept(",")
      return ""
    end
    if accept("import") then
      local n = name()
      local as = accept("as") and name() or n
      local s = scopes[#scopes] if s then s.locals[as] = true end
      if n ~= "math" and n ~= "random" then fail("solo se puede importar math y random") end
      return as .. "=__modules." .. n
    end
    if accept("from") then
      local n = name() expect("import")
      if n ~= "math" and n ~= "random" then fail("solo se puede importar de math y random") end
      local out = {}
      repeat local f = name() out[#out+1] = f .. "=__modules." .. n .. "." .. f until not accept(",")
      return table.concat(out, " ")
    end
    for _, kw in ipairs({"try", "with", "raise", "yield", "del", "assert", "async", "await"}) do
      if is(kw) then fail("'" .. kw .. "' no está soportado en PyLua") end
    end
    local targets = {}
    repeat
      local save = p
      local code, kind, obj, key = postfix()
      if not (is("=") or is(",") or is("+=") or is("-=") or is("*=") or is("/=") or is("//=") or is("%=") or is("**=")) then
        p = save
        local e = expr()
        if kind == "call" and e == code then return e end
        return "local _=" .. e
      end
      targets[#targets+1] = {code, kind, obj, key}
    until not accept(",")
    local t = targets[1]
    for _, o in ipairs({"+=", "-=", "*=", "/=", "//=", "%=", "**="}) do
      if accept(o) then
        local e = expr()
        local c = t[1]
        local v
        if o == "+=" then v = "py.add(" .. c .. "," .. e .. ")"
        elseif o == "-=" then v = c .. "-(" .. e .. ")"
        elseif o == "*=" then v = "py.mul(" .. c .. "," .. e .. ")"
        elseif o == "/=" then v = c .. "/(" .. e .. ")"
        elseif o == "//=" then v = "math.floor(" .. c .. "/(" .. e .. "))"
        elseif o == "%=" then v = "py.mod(" .. c .. "," .. e .. ")"
        else v = c .. "^(" .. e .. ")" end
        return assignTarget(t[2], t[1], t[3], t[4], v)
      end
    end
    expect("=")
    local values = {expr()}
    while accept(",") do values[#values+1] = expr() end
    if #targets == 1 then
      local v = #values == 1 and values[1] or "py.list(" .. table.concat(values, ",") .. ")"
      return assignTarget(t[2], t[1], t[3], t[4], v)
    end
    local out = {"do local _v=" .. (#values == 1 and "py.seq(" .. values[1] .. ")" or "py.list(" .. table.concat(values, ",") .. ")")}
    for i, tg in ipairs(targets) do out[#out+1] = assignTarget(tg[2], tg[1], tg[3], tg[4], "py.get(_v," .. (i-1) .. ")") end
    out[#out+1] = "end"
    return table.concat(out, " ")
  end

  local out, outline = {}, 1
  local function emit(s, line)
    if line then while outline < line do out[#out+1] = "\n" outline = outline + 1 end end
    out[#out+1] = s .. " "
  end

  local function funcbody(selfless)
    expect("(")
    local params, defaults = {}, {}
    while not is(")") do
      if is("*") or is("**") then fail("*args no está soportado") end
      local n = name()
      params[#params+1] = n
      if accept(":") then expr() end
      if accept("=") then defaults[#defaults+1] = {n, expr()} end
      if not accept(",") then break end
    end
    expect(")")
    if accept("->") then expr() end
    expect(":")
    emit("function(" .. table.concat(params, ",") .. ")")
    local decl = #out + 1
    out[decl] = ""
    for _, d in ipairs(defaults) do emit("if " .. d[1] .. "==nil then " .. d[1] .. "=" .. d[2] .. " end") end
    scopes[#scopes+1] = {locals = {}, globals = {}}
    local saved = loops loops = {}
    block()
    loops = saved
    local s = table.remove(scopes)
    local names = {}
    for _, pn in ipairs(params) do s.locals[pn] = nil end
    for n in pairs(s.locals) do if not s.globals[n] then names[#names+1] = n end end
    table.sort(names)
    if #names > 0 then out[decl] = "local " .. table.concat(names, ",") .. " " end
    emit("end")
  end

  local function statement()
    local line = peek().line
    if peek().t == "indent" then fail("sangría inesperada") end
    if accept("if") then
      emit("if py.truth(" .. expr() .. ") then", line) expect(":") block()
      while is("elif") do
        local l = nextt().line
        emit("elseif py.truth(" .. expr() .. ") then", l) expect(":") block()
      end
      if accept("else") then expect(":") emit("else") block() end
      emit("end")
    elseif is("while") or is("for") then
      local kw = nextt().v
      loopn = loopn + 1
      local l = {n = loopn}
      if kw == "while" then
        emit("while py.truth(" .. expr() .. ") do __tick()", line) expect(":")
      else
        local vars = {name()}
        while accept(",") do vars[#vars+1] = name() end
        expect("in")
        local it = expr() expect(":")
        local s = scopes[#scopes]
        if s then for _, v in ipairs(vars) do if not s.globals[v] then s.locals[v] = true end end end
        emit("do local _s=py.seq(" .. it .. ") for _i=1,_s.n do __tick()", line)
        if #vars == 1 then emit(vars[1] .. "=rawget(_s,_i)")
        else for i, v in ipairs(vars) do emit(v .. "=py.get(rawget(_s,_i)," .. (i-1) .. ")") end end
      end
      loops[#loops+1] = l
      emit("do") block() emit("end")
      table.remove(loops)
      if l.cont then emit("::cont" .. l.n .. "::") end
      emit(kw == "for" and "end end" or "end")
    elseif accept("def") then
      local n = name()
      local s = scopes[#scopes]
      if s and not s.globals[n] then s.locals[n] = true end
      emit(n .. "=", line) funcbody()
    elseif accept("class") then
      local n = name()
      local base = "nil"
      if accept("(") then if not is(")") then base = expr() end expect(")") end
      expect(":")
      local s = scopes[#scopes] if s then s.locals[n] = true end
      emit(n .. "=py.class(" .. base .. ",function(_c)", line)
      if peek().t ~= "newline" then fail("la clase necesita un bloque") end
      nextt()
      if peek().t ~= "indent" then fail("se esperaba un bloque con sangría") end
      nextt()
      while peek().t ~= "dedent" and peek().t ~= "eof" do
        if peek().t == "newline" then nextt()
        elseif accept("pass") then
        elseif accept("def") then local m = name() emit("_c." .. m .. "=", peek().line) funcbody()
        elseif peek().t == "str" then nextt()
        else
          local a = name() expect("=")
          emit("_c." .. a .. "=" .. expr(), peek().line)
        end
      end
      accept("")
      if peek().t == "dedent" then nextt() end
      emit("end)")
    elseif accept("elif") or accept("else") then fail("'elif/else' sin 'if'")
    else
      emit(simple(), line)
      while accept(";") do if peek().t == "newline" then break end emit(simple()) end
      if peek().t == "newline" then nextt() elseif peek().t ~= "eof" and peek().t ~= "dedent" then fail("sintaxis no válida") end
    end
  end

  function block()
    if peek().t ~= "newline" then
      emit(simple(), peek().line)
      while accept(";") do emit(simple()) end
      if peek().t == "newline" then nextt() end
      return
    end
    nextt()
    if peek().t ~= "indent" then fail("se esperaba un bloque con sangría") end
    nextt()
    while peek().t ~= "dedent" and peek().t ~= "eof" do
      if peek().t == "newline" then nextt() else statement() end
    end
    if peek().t == "dedent" then nextt() end
  end

  function P.program()
    while peek().t ~= "eof" do
      if peek().t == "newline" or peek().t == "dedent" then nextt() else statement() end
    end
    return table.concat(out)
  end
  return P
end

function M.translate(src)
  return parser(lex(src)).program()
end
return M
