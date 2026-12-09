local valid = require("lib.format").number
local M = {}; M.__index = M
function M.new(window, minimum)
  return setmetatable({window=window, minimum=minimum, series={}}, M)
end
function M:sample(id, time, value)
  if not valid(time) or not valid(value) or value < 0 then self.series[id]=nil; return end
  local s = self.series[id] or {}
  if #s > 0 and time <= s[#s].time then s={} end
  -- Missing/stalled polling cannot count as a minute of valid observation.
  if #s > 0 and time-s[#s].time > 15 then s={} end
  s[#s+1]={time=time, value=value}
  while #s > 0 and time-s[1].time > self.window do table.remove(s,1) end
  self.series[id]=s
end
function M:trend(id, now)
  local s=self.series[id]
  if not s or #s<2 or not valid(now) or now-s[#s].time>15 then return nil end
  while #s>0 and now-s[1].time>self.window do table.remove(s,1) end
  if #s<2 or s[#s].time-s[1].time<self.minimum then return nil end
  local sx,sy=0,0; local origin=s[1]
  for _,v in ipairs(s) do sx=sx+(v.time-origin.time); sy=sy+(v.value-origin.value) end
  local mx,my=sx/#s,sy/#s; local xx,xy=0,0
  for _,v in ipairs(s) do
    local x=v.time-origin.time-mx
    xx=xx+x*x; xy=xy+x*(v.value-origin.value-my)
  end
  if xx<=0 then return nil end
  local rate=xy/xx
  if math.abs(rate)<1e-9 then rate=0 end
  return rate
end
return M
