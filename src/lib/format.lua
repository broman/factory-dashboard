local M = {}
function M.number(v)
  return type(v) == "number" and v == v and v ~= math.huge and v ~= -math.huge
end
function M.compact(v)
  if not M.number(v) then return "N/A" end
  for _, u in ipairs({{1e12,"T"},{1e9,"G"},{1e6,"M"},{1e3,"K"}}) do
    if math.abs(v) >= u[1] then return string.format("%.2f%s", v/u[1], u[2]) end
  end
  if v == math.floor(v) then return string.format("%.0f", v) end
  return string.format("%.2f", v)
end
function M.quantity(v, kind)
  if not M.number(v) then return "N/A" end
  if kind ~= "item" then
    local s=M.compact(v/1000)
    if s:match("[KMGT]$") then return (s:gsub("([KMGT])$", " %1B")) end
    return s .. " B"
  end
  return M.compact(v)
end
function M.rate(v, kind)
  if not M.number(v) then return "--" end
  return (v > 0 and "+" or "") .. M.quantity(v*60, kind)
end
function M.memory(v)
  if not M.number(v) then return "N/A" end
  return M.compact(v) .. " bytes"
end
function M.duration(v)
  if not M.number(v) or v < 0 then return "--" end
  if v >= 86400 then return math.floor(v/86400).."d "..math.floor(v/3600)%24 .."h" end
  if v >= 3600 then return math.floor(v/3600).."h "..math.floor(v/60)%60 .."m" end
  if v >= 60 then return math.floor(v/60).."m "..math.floor(v)%60 .."s" end
  return math.floor(v).."s"
end
function M.utilization(used, capacity)
  if not M.number(used) or not M.number(capacity) or capacity <= 0 then return "N/A" end
  return string.format("%.1f%%",used/capacity*100)
end
return M
