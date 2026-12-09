local F=require("lib.format")
local M={}; M.__index=M
local function row(text,color) return {text=text,color=color or colors.white} end
local function wrap(rows,text,color,width)
  -- Hard wrapping guarantees even long IDs/error text is navigable on narrow screens.
  text=tostring(text)
  repeat rows[#rows+1]=row(text:sub(1,width),color);text=text:sub(width+1) until #text==0
end
local function pagesFor(rows,capacity,pages,label,header)
  local step=capacity-(header and 1 or 0)
  if step<1 then step=1;header=nil end
  for i=1,#rows,step do
    local page={label=label,rows={}}
    if header then page.rows[#page.rows+1]=header end
    for j=i,math.min(#rows,i+step-1) do page.rows[#page.rows+1]=rows[j] end
    pages[#pages+1]=page
  end
end
function M.new(target,name,config)
  return setmetatable({target=target,name=name,config=config,page=1},M)
end
function M:scale()
  if not self.name then return end
  if self.config.monitorScale~="auto" then self.target.setTextScale(self.config.monitorScale);return end
  local current=self.target.getTextScale()
  local w,h=self.target.getSize()
  local chosen=0.5
  -- Prefer enough room for the complete dashboard before enlarging text.
  for _,scale in ipairs({0.5,1,1.5,2,2.5}) do
    if w*current/scale>=48 and h*current/scale>=30 then chosen=scale end
  end
  if current~=chosen then self.target.setTextScale(chosen) end
end
function M:build(data,w,h)
  local watchlist={}
  for i,r in ipairs(data.resources) do watchlist[i]=r end
  local order={item=1,fluid=2,chemical=3}
  table.sort(watchlist,function(a,b)
    local at,bt=order[a.type] or 4,order[b.type] or 4
    if at~=bt then return at<bt end
    local av,bv=F.number(a.quantity),F.number(b.quantity)
    if av~=bv then return av end
    if av and a.quantity~=b.quantity then return a.quantity>b.quantity end
    if a.name~=b.name then return a.name<b.name end
    return (a.id or "")<(b.id or "")
  end)
  local pages,rows={},{}
  local online=data.online==true and data.connected==true
  local offline=data.online==false or data.connected==false
  wrap(rows,"ME: "..(online and "ONLINE" or offline and "OFFLINE" or "UNKNOWN"),online and colors.green or offline and colors.red or colors.gray,w)
  wrap(rows,"AE buffer: "..F.utilization(data.energy,data.energyCapacity),data.energy and colors.white or colors.gray,w)
  for _,kind in ipairs({"Item","Fluid","Chemical"}) do
    local s=data.storage[kind] or {}
    wrap(rows,kind.." storage: "..F.utilization(s.used,s.capacity),s.used and colors.white or colors.gray,w)
  end
  wrap(rows,"Active jobs: "..F.compact(data.jobs),data.jobs and colors.white or colors.gray,w)
  wrap(rows,"Allocated: "..F.memory(data.memory),data.memory and colors.white or colors.gray,w)
  wrap(rows,"Reported co-proc sum: "..F.compact(data.coprocessors),data.coprocessors and colors.white or colors.gray,w)
  local overview=rows
  rows={}
  local widths={10,11,11,9};local tableMode=w>=44
  local values={}
  for _,r in ipairs(watchlist) do
    local v={r.name,F.quantity(r.quantity,r.type),
      r.type=="item" and "" or F.rate(r.rate,r.type),
      r.type=="item" and "" or F.duration(r.eta)}
    for i,s in ipairs(v) do if #s>widths[i] then tableMode=false end end
    values[#values+1]=v
  end
  local header
  if tableMode and h>=6 then
    header=row(string.format("%-10s %-11s %-11s %-9s","RESOURCE","STORED","NET/MIN","ETA"),colors.cyan)
    for i,r in ipairs(watchlist) do
      local v=values[i]; local segments={}
      local cs={colors.white,r.quantity and colors.white or colors.gray,
        r.rate and (r.rate>0 and colors.green or r.rate<0 and colors.red or colors.white) or colors.gray,
        r.eta and colors.yellow or colors.gray}
      for j,s in ipairs(v) do segments[#segments+1]={text=s..string.rep(" ",widths[j]-#s)..(j<4 and " " or ""),color=cs[j]} end
      rows[#rows+1]={segments=segments}
    end
  else
    for i,r in ipairs(watchlist) do
      local v=values[i]
      wrap(rows,v[1],colors.cyan,w)
      wrap(rows,"Stored: "..v[2],r.quantity and colors.white or colors.gray,w)
      if r.type~="item" then
      wrap(rows,"Net/min: "..v[3],r.rate and (r.rate>0 and colors.green or r.rate<0 and colors.red or colors.white) or colors.gray,w)
      wrap(rows,"ETA: "..v[4],r.eta and colors.yellow or colors.gray,w)
      end
    end
  end
  local resources=rows
  rows={}
  local keys={};for key in pairs(data.errors) do keys[#keys+1]=key end;table.sort(keys)
  for _,key in ipairs(keys) do wrap(rows,key..": "..tostring(data.errors[key]),colors.yellow,w) end
  -- Sections share a page whenever they fit; page boundaries follow capacity,
  -- not section boundaries. Keep the resource table together when possible.
  local sections={{label="Network",rows=overview},
    {label="Resources",rows=resources,header=header}}
  if #rows>0 then sections[#sections+1]={label="Warnings",rows=rows} end
  pages={}
  local capacity=math.max(1,h-3)
  local current={label="Overview",rows={}}
  local function flush()
    if #current.rows>0 then pages[#pages+1]=current end
    current={label="Overview",rows={}}
  end
  for _,section in ipairs(sections) do
    local required=#section.rows+(section.header and 1 or 0)
    local separator=#current.rows>0 and 1 or 0
    if #current.rows+separator+required<=capacity then
      if separator>0 then current.rows[#current.rows+1]=row("",colors.white) end
      if section.header then current.rows[#current.rows+1]=section.header end
      for _,r in ipairs(section.rows) do current.rows[#current.rows+1]=r end
    else
      flush()
      if required<=capacity then
        current.label=section.label
        if section.header then current.rows[#current.rows+1]=section.header end
        for _,r in ipairs(section.rows) do current.rows[#current.rows+1]=r end
      else
        pagesFor(section.rows,capacity,pages,section.label,section.header)
      end
    end
  end
  flush()
  return pages
end
function M:render(data,delta)
  local t=self.target;local w,h=t.getSize()
  if w<1 or h<1 then return end
  t.setBackgroundColor(colors.black); t.setTextColor(colors.white);t.clear()
  if h<4 then t.setCursorPos(1,1);t.write(("Resize display"):sub(1,w));return end
  local pages=self:build(data,w,h)
  self.page=((self.page-1+(delta or 0))%#pages)+1
  local page=pages[self.page]
  local function write(y,text,color)
    t.setCursorPos(1,y);t.setTextColor(color);t.write(text:sub(1,w))
  end
  write(1,"FACTORY | "..page.label,colors.cyan)
  write(2,"Local ME | "..os.date("!%H:%M:%S",data.time).." UTC",colors.gray)
  for i,r in ipairs(page.rows) do
    if r.segments then
      t.setCursorPos(1,i+2)
      for _,s in ipairs(r.segments) do t.setTextColor(s.color);t.write(s.text) end
    else write(i+2,r.text,r.color) end
  end
  local footer=#pages==1 and "" or string.format("%d/%d  < >",self.page,#pages)
  if #footer>w then footer=string.format("%d/%d",self.page,#pages) end
  write(h,footer,colors.gray)
end
return M
