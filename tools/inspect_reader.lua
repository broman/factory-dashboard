-- Read-only Block Reader probe for a computer above an MI SV storage unit.
local name
for _,candidate in ipairs(peripheral.getNames()) do
  if peripheral.hasType(candidate,"block_reader") then name=candidate;break end
end
assert(name,"No block_reader peripheral found")
local reader=peripheral.wrap(name)
local function call(method)
  if type(reader[method])~="function" then return {error="Unavailable method"} end
  local ok,result=pcall(reader[method])
  if not ok then return {error=tostring(result)} end
  return result
end
local report={computerId=os.getComputerID(),peripheral=name,
  methods=peripheral.getMethods(name),blockName=call("getBlockName"),
  blockStates=call(type(reader.getBlockState)=="function" and "getBlockState" or "getBlockStates"),samples={}}
local entityMethod=type(reader.hasBlockEntity)=="function" and "hasBlockEntity" or "isTileEntity"
report.hasBlockEntity=call(entityMethod)
print("Target: "..tostring(report.blockName))
local path="/reader-inspection.json"
local function save()
  local out=assert(fs.open(path,"w"))
  out.write(textutils.serializeJSON(report));out.close()
end
for i=1,12 do
  local data=call("getBlockData")
  report.samples[#report.samples+1]={timeUTC=os.epoch("utc")/1000,data=data}
  print(string.format("%02d storedEu: %s",i,tostring(type(data)=="table" and data.storedEu or "N/A")))
  save()
  if i<12 then sleep(1) end
end
print("Saved "..path)
