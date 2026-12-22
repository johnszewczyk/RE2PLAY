-- See capture.py. All timestamps are resumed VSync counts.
jit.off()
local ffi=require('ffi')
local n=-30
local function save(name,bytes)
 local f=assert(io.open(name,'wb')); f:write(bytes); f:close()
end
local f=assert(io.open('frames','w'))
f:setvbuf('line')
local ram=PCSX.getMemPtr()
local function h(i) return tonumber(ffi.cast('int16_t*',ram+i)[0]) end
local function w(i) return tonumber(ffi.cast('uint32_t*',ram+i)[0]) end
local limit=tonumber(os.getenv('LIMIT'))
local events=assert(loadfile('events.lua'))()
local listener
local bp={}
local experiment=os.getenv("SHOP_LOG") or ""
local cpu
local snapshots={}
for tick in string.gmatch(os.getenv('KENDO_SNAPSHOTS') or '', '%d+') do snapshots[tonumber(tick)]=true end
listener=PCSX.Events.createEventListener('GPU::Vsync',function()
 n=n+1
 if n<0 then return end
 if n==0 then
  local file=assert(io.open(os.getenv('STATE'),'rb')); local bytes=file:read('*a');file:close()
  local slice=Support.File.createEmptySlice();slice:resize(#bytes);ffi.copy(slice.mutable,bytes,#bytes)
  PCSX.loadSaveState(slice)
  ram=PCSX.getMemPtr()
  if os.getenv('KENDO_PASS') then
   dofile(os.getenv('KENDO_SCRIPT'))(bp,function() return n end,h,f)
  elseif os.getenv('DEBUG')=='1' then
   local function write(addr)
    local regs=PCSX.getRegisters()
    local pc=tonumber(regs.pc)
    local op=w(pc%0x200000)
    local val=bit.band(regs.GPR.r[bit.band(bit.rshift(op,16),31)],65535)
    local off=bit.band(addr,65535)-0x1c00
    local v=math.floor(off/16)
    local a=0xcbcd0+v*54
    f:write(string.format('W %d %x %d %x %d %d %d %d\n',n,off,val,pc,h(a+16),h(a+20),h(a+14),h(a+24)))
    return true
   end
   for i=0,23 do
    for _,reg in ipairs({0,2,4,6}) do
     table.insert(bp,PCSX.addBreakpoint(0x1f801c00+16*i+reg,'Write',2,'spu',write))
    end
   end
   for reg=0x188,0x18e,2 do
    table.insert(bp,PCSX.addBreakpoint(0x1f801c00+reg,'Write',2,'keys',write))
   end
   for _,pc in ipairs({0x80082754,0x80057e20,0x80082920}) do
    table.insert(bp,PCSX.addBreakpoint(pc,'Exec',4,'trace',function()
     local r=PCSX.getRegisters().GPR.n
     f:write(string.format('@ %d %x %x %x %x %x %x %x\n',n,pc,r.a0,r.a1,r.a2,r.a3,r.v0,ram[0xdcc3a]))
     return true
    end))
   end
  end
 end
 if experiment=="driver-vector" and n>=982 and n<7920 then
  f:write(string.format("V %d %d %x\n",n,tonumber(PCSX.getCPUCycles()),PCSX.getRegisters().pc))
 end
 if (experiment=="driver-room" and n==981) or (experiment=="street-room" and n==535) then
  save("room.pb",tostring(PCSX.createSaveState()))
 elseif experiment=="driver-cpu" or experiment=="driver-score" or experiment=="driver-work" then
  -- Stream untimed instructions. The clock persists across all batches.
  if n==0 then
   if experiment=="driver-cpu" then n=981 end
   ffi.cdef[[int beginScore(); int beginClock(double,double,unsigned,unsigned);
             int countOps(const void*,int); int beginWork(unsigned,unsigned); int addWork(const void*,int);]]
   cpu=ffi.load("../vblank.dylib")
   local args={}
   for v in os.getenv("CPU_CLOCK"):gmatch("%d+") do args[#args+1]=tonumber(v) end
   if experiment=="driver-work" then assert(cpu.beginWork(args[3],args[4])==1)
   else assert(cpu.beginClock(unpack(args))==1) end
   if experiment=="driver-score" then assert(cpu.beginScore()==1) end
   PCSX.CPU.Trace.enable()
  else
   local ops,count=PCSX.CPU.Trace.read()
   local process=experiment=="driver-work" and cpu.addWork or cpu.countOps
   if count==0 or process(ops,count)~=1 then
    listener:remove(); f:close(); PCSX.quit(1); return
   end
   PCSX.CPU.Trace.clear()
  end
 end
 if events[n] then
  save('event'..n,tostring(events[n]))
  repeat local ack=io.open('ack'..n,'r'); if ack then ack:close();break end until false
 end
 if os.getenv('KENDO_PASS') then
  if experiment:match("^driver%-") then
   f:write(string.format("H %d %d %d %d\n",n,h(0xcfd4e),ram[0xd75c0],ram[0xd75c8]))
   -- Isolated experiment only. Keep the player alive without changing enemy flags.
   if experiment~="driver-control" and n>=3350 then
    ffi.cast("int16_t*",ram+0xcfd4e)[0]=200
   end
  end
  if snapshots[n] then save(n..'.pb',tostring(PCSX.createSaveState())) end
  if n>=limit then listener:remove();f:close();PCSX.quit(0) end
  return
 end
 local vh=w(0xd75b4)%0x200000
 if vh>0x1fff00 then vh=0 end
 -- Diagnostic fade branch only. Mark four shop enemies defeated.
 if os.getenv('FLAGS') and n==tonumber(os.getenv('FLAGS')) then
  ram[0xd4880]=bit.bor(ram[0xd4880],3)
  ram[0xd4887]=bit.bor(ram[0xd4887],192)
 end
 local line={n,ram[0xd481e],ram[0xd4820],h(0xcfc3c),h(0xcfc40),h(0xcfc50),h(0xcfd4e),ram[0xd75c0],ram[0xd75c8],vh,ram[vh+24],ram[vh+33],ram[vh+36],ram[vh+49],w(0xe8820)%0x200000,w(0xe8824)%0x200000,ram[0xe8846],ram[0xcfbd9],ram[0xcfbda],ram[0xd4880],ram[0xd4887],ram[0xd4877],h(0xe8830),h(0xe8832)}
 f:write(table.concat(line,' '),'\n')
 local mode=os.getenv('CHECKPOINTS')
 if mode=='mirror' and (n==604 or n==726 or n==738 or n==800 or n==936) then
  save(n..'.pb',tostring(PCSX.createSaveState()))
 elseif mode=='1' and (n==604 or n==936) then
  save(n..'.pb',tostring(PCSX.createSaveState()))
  save(n..'.ram',ffi.string(ram,0x200000))
 end
 if n>=limit then listener:remove();f:close();PCSX.quit(0) end
end)
