package.path="src/?.lua;"..package.path
local checks=0
local function eq(a,b) checks=checks+1;assert(a==b,tostring(a).." ~= "..tostring(b)) end
local function near(a,b) checks=checks+1;assert(a and math.abs(a-b)<1e-7,tostring(a).." ~= "..tostring(b)) end
local F=require("lib.format")
eq(F.quantity(500000,"fluid"),"500 B")
eq(F.quantity(82400000,"fluid"),"82.40 KB")
eq(F.quantity(14280000000,"chemical"),"14.28 MB")
eq(F.quantity(nil,"item"),"N/A");eq(F.quantity(0,"item"),"0")
eq(F.compact(1e12),"1.00T");eq(F.rate(-2000,"fluid"),"-120 B")
eq(F.duration(7200),"2h 0m");eq(F.duration(6*86400+11*3600),"6d 11h")
eq(F.memory(9027464),"9.03M bytes");eq(F.utilization(0,100),"0.0%")
eq(F.utilization(0,0),"N/A");eq(F.compact(0/0),"N/A")
local H=require("lib.history")
local h=H.new(300,60)
for _,t in ipairs({0,4,11,15,21,26,30,36,41,45,51,56}) do h:sample("iron",1e9+t,1e12-2*t) end
eq(h:trend("iron",1e9+56),nil)
h:sample("iron",1e9+61,1e12-122);near(h:trend("iron",1e9+61),-2)
near((1e12-122)/-h:trend("iron",1e9+61),(1e12-122)/2)
h:sample("iron",1e9+66,nil);eq(h:trend("iron",1e9+66),nil)
h:sample("iron",1e9+71,0);eq(h:trend("iron",1e9+71),nil)
for t=0,365,5 do h:sample("rolling",t,t<=60 and 1e6 or 1000+3*t) end
near(h:trend("rolling",365),3)
eq(h:trend("rolling",400),nil)
h:sample("rolling",401,1);eq(h:trend("rolling",401),nil)
h:sample("rolling",400,1);eq(h:trend("rolling",400),nil)
local config=require("config")
local now=0;os.epoch=function() return now*1000 end
local calls={}; local bridge={}
bridge.isOnline=function() return true end;bridge.isConnected=function() return true end
bridge.getStoredEnergy=function() return 50 end;bridge.getEnergyCapacity=function() return 100 end
bridge.getCraftingCPUs=function() return {
 {isBusy=true,storage=9027464,coProcessors=3872},
 {isBusy=true,storage=128,coProcessors=3872},
 {isBusy=false,storage=999999,coProcessors=3872}} end
for _,kind in ipairs({"Item","Fluid","Chemical"}) do
 bridge["getUsed"..kind.."Storage"]=function() return 10 end
 bridge["getMax"..kind.."Storage"]=function() return 100 end
end
bridge.getItem=function(filter) calls[filter.name]=true;return {count=10000-now} end
bridge.getFluid=function(filter) calls[filter.name]=true;return {amount=82400000} end
bridge.getChemical=function(filter) calls[filter.name]=true;return {count=14280000000} end
setmetatable(bridge,{__index=function(_,key) error("Unexpected method: "..key) end})
peripheral={find=function() return bridge end}
local me=require("lib.me").new(config,H.new(300,60));local data
for t=0,65,5 do now=t;data=me:collect() end
eq(data.jobs,2);eq(data.memory,9027592);eq(data.coprocessors,7744)
near(data.resources[1].rate,-1);eq(data.resources[8].field,"amount")
eq(data.resources[9].field,"count");eq(data.resources[8].quantity,82400000)
for _,r in ipairs(config.resources) do eq(calls[r.id],true) end
bridge.getItem=function() error("Java exception") end
now=70;data=me:collect();eq(data.resources[1].quantity,nil);eq(data.resources[1].rate,nil)
eq(data.jobs,2);eq(data.resources[8].quantity,82400000)
bridge.isOnline=function() return false end
now=75;data=me:collect();eq(data.energy,nil);eq(data.jobs,nil);eq(data.resources[8].quantity,nil)
bridge.isOnline=function() return true end
bridge.getItem=function() return {count=0} end
now=80;data=me:collect();eq(data.resources[1].quantity,0);eq(data.resources[1].rate,nil)
bridge.getItem=function() return {} end
now=85;data=me:collect();eq(data.resources[1].quantity,nil)
-- Check actual renderer pagination at narrow and short monitor sizes. Reject overflow.
colors={black=1,white=2,cyan=3,green=4,red=5,yellow=6,gray=7}
local Display=require("lib.display")
for _,size in ipairs({{51,19},{50,9},{20,6},{42,8},{10,5}}) do
 local w,height=size[1],size[2];local x,y=1,1;local seen="";local scaleChanges=0
 local t={getSize=function() return w,height end,getTextScale=function() return .5 end,
 setTextScale=function() scaleChanges=scaleChanges+1 end,
 setBackgroundColor=function() end,setTextColor=function() end,clear=function() end,
 setCursorPos=function(a,b) assert(a>=1 and a<=w and b>=1 and b<=height);x,y=a,b end,
 write=function(s) assert(x+#s-1<=w,"clipping at "..w.."x"..height);x=x+#s;seen=seen..s.."\n" end}
 local d=Display.new(t,"monitor_0",config);d:scale();d:scale();eq(scaleChanges,0)
 local pages=d:build(data,w,height)
 for i=1,#pages do d.page=i;d:render(data,0) end
 for _,r in ipairs(config.resources) do checks=checks+1;assert(seen:find(r.name,1,true),"Hidden resource "..r.name) end
end
-- A healthy 3x3 monitor must show overview, all resources and notes together.
data.errors={}
local full=Display.new({},"left",config):build(data,57,38)
eq(#full,1)
local fullText=""
for _,r in ipairs(full[1].rows) do
  fullText=fullText..(r.text or "")
  for _,part in ipairs(r.segments or {}) do fullText=fullText..part.text end
end
for _,r in ipairs(config.resources) do checks=checks+1;assert(fullText:find(r.name,1,true)) end
checks=checks+1;assert(fullText:find("Active jobs",1,true))
local scale=1;local changes=0
local adaptive=Display.new({getTextScale=function() return scale end,
 getSize=function() return math.floor(57*.5/scale),math.floor(38*.5/scale) end,
 setTextScale=function(s) scale=s;changes=changes+1 end},"left",config)
adaptive:scale();adaptive:scale()
eq(scale,.5);eq(changes,1)
local sortData={online=true,connected=true,storage={},errors={},time=0,resources={
 {name="Gas",type="chemical",quantity=999999},
 {name="Small",type="item",quantity=5},
 {name="Water",type="fluid",quantity=100},
 {name="Missing",type="item"},
 {name="Large",type="item",quantity=100},
 {name="Zero",type="item",quantity=0},
 {name="Steam",type="fluid",quantity=200}}}
local sortedPages=Display.new({},"left",config):build(sortData,57,38)
local names={}
for _,page in ipairs(sortedPages) do for _,r in ipairs(page.rows) do
 if r.segments then names[#names+1]=r.segments[1].text:match("^%S+") end
end end
eq(table.concat(names,","),"Large,Small,Zero,Missing,Steam,Water,Gas")
eq(sortData.resources[1].name,"Gas")
print("PASS: "..checks.." checks; regression, units, partial failure, offline/zero handling, crafting totals, pagination and clipping")
