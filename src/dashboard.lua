local config=require("config")
local History=require("lib.history")
local ME=require("lib.me")
local Display=require("lib.display")
local Telemetry=require("lib.telemetry")
local M={}
local function writeJson(path,value)
  local ok,err=pcall(function()
    local handle=assert(fs.open(path,"w"))
    handle.write(textutils.serializeJSON(value));handle.close()
  end)
  return ok,err
end
function M.run()
  local history=History.new(config.historySeconds,config.minHistorySeconds)
  local me=ME.new(config,history)
  local outputs={Display.new(term.native(),nil,config)}
  local function discover()
    local old={};for _,d in ipairs(outputs) do if d.name then old[d.name]=d end end
    outputs={outputs[1]}
    local ok,names=pcall(peripheral.getNames)
    if ok then for _,name in ipairs(names) do
      local good,isMonitor=pcall(peripheral.hasType,name,"monitor")
      if good and isMonitor then
        local wrapped,monitor=pcall(peripheral.wrap,name)
        if wrapped and monitor then
          local d=old[name] or Display.new(monitor,name,config)
          d.target=monitor
          local scaled=pcall(function() d:scale() end)
          if scaled then outputs[#outputs+1]=d end
        end
      end
    end end
  end
  local data
  local function render(delta,only)
    for _,d in ipairs(outputs) do
      if not only or d.name==only then
        local ok=pcall(function() d:render(data,delta) end)
        if not ok and d.name then os.queueEvent("factory_monitor_lost",d.name) end
      end
    end
  end
  local function collect()
    local began=os.epoch("utc")/1000
    data=me:collect()
    local snapshot=Telemetry.localSnapshot(data)
    snapshot.appVersion=config.version
    snapshot.computerId=os.getComputerID()
    writeJson("/factory/runtime.json",snapshot)
    discover();render(0)
    return math.max(0.05, config.pollSeconds-(os.epoch("utc")/1000-began))
  end
  local poll=os.startTimer(collect())
  local page=os.startTimer(config.pageSeconds)
  while true do
    local event,a,b=os.pullEvent()
    if event=="timer" and a==poll then poll=os.startTimer(collect())
    elseif event=="timer" and a==page then render(1);page=os.startTimer(config.pageSeconds)
    elseif event=="monitor_touch" then render(1,a)
    elseif event=="key" and (a==keys.right or a==keys.pageDown) then render(1)
    elseif event=="key" and (a==keys.left or a==keys.pageUp) then render(-1)
    elseif event=="mouse_click" then render(1)
    elseif event=="term_resize" or event=="monitor_resize" or event=="peripheral" or event=="peripheral_detach" then discover();render(0)
    end
  end
end
return M
