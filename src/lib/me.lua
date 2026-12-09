local F = require("lib.format")
local M = {}; M.__index=M
local methods={item="getItem", fluid="getFluid", chemical="getChemical"}
function M.new(config, history)
  return setmetatable({config=config, history=history},M)
end
function M:call(method, ...)
  if not self.bridge then return nil,"ME Bridge unavailable" end
  local ok, fn=pcall(function() return self.bridge[method] end)
  if not ok or type(fn)~="function" then return nil,"Method unavailable: "..method end
  local success, value, reason=pcall(fn,...)
  if not success then return nil,tostring(value) end
  if value==nil then return nil,tostring(reason or "No measurement") end
  return value
end
function M:collect()
  local ok, bridge=pcall(peripheral.find,"me_bridge")
  self.bridge=ok and bridge or nil
  local d={time=os.epoch("utc")/1000, errors={}, resources={}, storage={}}
  d.online=self:call("isOnline"); d.connected=self:call("isConnected")
  local ready=self.bridge and d.online~=false and d.connected~=false
  local function measure(name)
    if not ready then return nil end
    local value,err=self:call(name)
    if not F.number(value) or value<0 then d.errors[name]=err or "Invalid numeric measurement"; return nil end
    return value
  end
  d.energy=measure("getStoredEnergy"); d.energyCapacity=measure("getEnergyCapacity")
  for _,kind in ipairs({"Item","Fluid","Chemical"}) do
    d.storage[kind]={used=measure("getUsed"..kind.."Storage"), capacity=measure("getMax"..kind.."Storage")}
  end
  local cpus,err
  if ready then cpus,err=self:call("getCraftingCPUs") end
  if type(cpus)=="table" then
    d.jobs,d.memory,d.coprocessors=0,0,0
    for _,cpu in pairs(cpus) do
      if type(cpu)~="table" or type(cpu.isBusy)~="boolean" then
        d.jobs,d.memory,d.coprocessors=nil,nil,nil; d.errors.cpus="Unexpected CPU schema"; break
      end
      if cpu.isBusy then
        d.jobs=d.jobs+1
        if F.number(cpu.storage) and cpu.storage>=0 and d.memory then d.memory=d.memory+cpu.storage else d.memory=nil end
        if F.number(cpu.coProcessors) and cpu.coProcessors>=0 and d.coprocessors then
          d.coprocessors=d.coprocessors+cpu.coProcessors
        else d.coprocessors=nil end
      end
    end
  elseif ready then d.errors.cpus=err or "Unexpected CPU response" end
  for _,resource in ipairs(self.config.resources) do
    local raw,reason
    if ready then raw,reason=self:call(methods[resource.type],{name=resource.id}) end
    local quantity,field
    if type(raw)=="table" then
      field=F.number(raw.count) and "count" or (resource.type~="item" and F.number(raw.amount) and "amount" or nil)
      if field and raw[field]>=0 then quantity=raw[field] end
    end
    -- nil or an empty response is unavailable, never silently zero.
    local time=os.epoch("utc")/1000
    self.history:sample(resource.id,time,quantity)
    local rate=quantity and self.history:trend(resource.id,time) or nil
    d.resources[#d.resources+1]={name=resource.name,id=resource.id,type=resource.type,
      quantity=quantity,rate=rate,eta=rate and rate<0 and quantity/-rate or nil,field=field}
    if quantity==nil then d.errors[resource.name]=reason or "Quantity unavailable" end
  end
  d.time=os.epoch("utc")/1000
  return d
end
return M
