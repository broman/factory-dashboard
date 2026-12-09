-- Run: factory/verify. Checks live filesystem visibility without changing peripherals.
local h=assert(fs.open("/factory/config.lua","r"));local source=h.readAll();h.close()
local config=assert(load(source,"config","t",{}))()
local methods={"isOnline","isConnected","getItem","getFluid","getChemical","getCraftingCPUs"}
local bridge=peripheral.find("me_bridge")
local report={computerId=os.getComputerID(),version=config.version,hostFilesVisible=true,bridgePresent=bridge~=nil,monitors={},methods={}}
for _,name in ipairs(peripheral.getNames()) do
  if peripheral.hasType(name,"monitor") then
    local m=peripheral.wrap(name); local w,h=m.getSize()
    report.monitors[#report.monitors+1]={name=name,width=w,height=h}
  end
end
for _,name in ipairs(methods) do report.methods[name]=bridge~=nil and type(bridge[name])=="function" end
local out=assert(fs.open("/factory/verification.json","w"));out.write(textutils.serializeJSON(report));out.close()
print(textutils.serialize(report))
print("Host-deployed files are visible; run startup to launch.")
