-- Optional SLUS_007.48 Kendo study. Callback PCs are specific to this disc.
-- Leave the game-side volume tables, KON/KOFF, timing and allocator intact.
return function(bp, frame, h, f)
 local mode = os.getenv('KENDO_PASS')
 local function hook(pc,cb)
  table.insert(bp,PCSX.addBreakpoint(0x80000000+pc,'Exec',4,'kendo',function()
   cb(PCSX.getRegisters().GPR.n,frame(),tonumber(PCSX.getCPUCycles()))
   return true
  end))
 end
 local shop=os.getenv("SHOP_LOG")
 if shop=="driver-room" or shop=="street-room" or shop=="driver-work" then return end
 if shop=="driver-profile" then
  hook(0x7d720,function(_,n,c) f:write(string.format("J %d %d\n",n,c)) end)
  return
 end
 if shop=="driver-vector" then
  -- Separate validation pass only. Take the first exception and dispatch.
  local vector,dispatch=-1,-1
  hook(0x80,function(_,n,c)
   if n>=982 and vector~=n then
    vector=n
    f:write(string.format("P %d %d %x\n",n,c,PCSX.getRegisters().CP0.r[14]))
   end
  end)
  hook(0x862f8,function(_,n,c)
   if n>=982 and dispatch~=n then
    dispatch=n
    f:write(string.format("I %d %d\n",n,c))
   end
  end)
  return
 end
 if shop=="driver-score" then
  local ffi=require('ffi')
  local ram=PCSX.getMemPtr()
  table.insert(bp,PCSX.addBreakpoint(0x80079598,'Exec',4,'parts',function()
   local r=PCSX.getRegisters().GPR.n
   local mask=tonumber(r.a2)%65536+65536*(tonumber(r.a3)%256)
   for v=0,23 do
    if bit.band(mask,2^v)~=0 then
     local a=0xcbcd0+v*54
     if mode=="layers" and h(a+16)==0 then
      local vh=tonumber(ffi.cast('uint32_t*',ram+0xd75b4)[0])%0x200000
      assert(vh>0 and vh+52<0x200000)
      f:write(string.format("G %d %d %d %d %d\n",frame(),ram[vh+33],ram[vh+36],ram[vh+49],ram[vh+52]))
     end
     f:write(string.format("N %d %d %d %d %d %d\n",frame(),v,h(a+16),h(a+24),h(a+20),h(a+14)))
    end
   end
   return true
  end))
  return
 end
 if shop=="driver-cpu" then
  -- Extract the actor seed from the resumed machine without sampling its clock.
  table.insert(bp,PCSX.addBreakpoint(0x8005c5e4,'Exec',4,'seed',function()
   if frame()==982 then
    local file=assert(io.open("shop.ram","wb"))
    assert(file:write(require('ffi').string(PCSX.getMemPtr(),0x200000)))
    assert(file:close())
   end
   return true
  end))
  return
 end
 if shop=="shop-seed" or shop=="driver-assist" or shop=="driver-irq" then
  -- One initial room state before the first zombie disengages.
  hook(0x5c5e4,function(_,n)
   if n~=982 then return end
   local file=assert(io.open("shop.ram","wb"))
   assert(file:write(require('ffi').string(PCSX.getMemPtr(),0x200000)))
   assert(file:close())
  end)
  if shop=="shop-seed" then return end
 end
 local dry=shop=="driver-dry"
 if dry or shop=="driver-wet" or shop=="driver-audio" then shop="audio" end
 -- Only time the first game IRQ dispatch after each VBlank. Exit
 -- before installing sound hooks. No reference writes or envelope data.
 if shop=="driver-irq" then
  local seen=-1
  hook(0x862f8,function(_,n,c)
   if n>=480 and n~=seen then
    seen=n
    f:write(string.format("I %d %d\n",n,c))
   end
  end)
  return
 end
 if shop=="driver-control" or shop=="driver-assist" then
  hook(0x5b6f0,function(r,n) f:write(string.format("C %d %x %x\n",n,r.ra,r.a0)) end)
  hook(0x81cc0,function(r,n,c) f:write(string.format("R %d %d %d\n",n,c,bit.band(r.t0,0xffffff))) end)
 end
 if shop=="driver-assist" then
  local ram=PCSX.getMemPtr()
  -- Keep requests, animation state and CPU timing independent of SPU results.
  local ffi=require('ffi')
  local function word(a) return tonumber(ffi.cast('uint32_t*',ram+a)[0]) end
  local clips={}
  hook(0x16028,function(r,n)
   if n<700 then return end
   if not next(clips) then
    for bank,base in ipairs({0x1370c4,0x13c124}) do
     local count=math.floor(word(base)/262144)
     assert(count==8 or count==31)
     for i=0,count-1 do
      local desc=word(base+4*i)
      local start=base+math.floor(desc/65536)
      local size=desc%65536
      for j=0,size-1 do
       local p=start+4*j
       clips[p]={100*(bank-1)+i,j,size}
       local flag=word(p)
       if bit.band(flag,0x08000000)~=0 then
        f:write(string.format("D %d %d %d\n",clips[p][1],j,math.floor(flag/268435456)))
       end
      end
     end
    end
   end
   local b=tonumber(r.a0)%0x200000
   if n>=982 then
    f:write(string.format("E %d %x %x %d %d %d %x %x %x %d %d %x %x %x %x\n",
      n,b,word(b+4),h(b+0x38),h(b+0x40),h(b+0x76),word(b+0x14c),word(b+0x178),
      word(0xce318),h(0xcfc30),h(0xcfc38),word(0xcfbfc),word(b+0x1f0),ram[b+13],h(b+0x21a)%65536))
   end
   local clip=clips[word(b+0x178)%0x200000]
   if clip then f:write(string.format("M %d %d %d %d %d\n",n,b,unpack(clip))) end
  end)
  hook(0x5bd6c,function(r,n)
   f:write(string.format("Z %d %d %d %x\n",n,r.a1%0x200000,r.a0,r.ra))
  end)
  hook(0x15fe8,function(r,n)
   f:write(string.format("G %d %x %d\n",n,r.ra,h(0xce318)%65536))
  end)
  hook(0x5c5e4,function(r,n,c) f:write(string.format("Q %d %d\n",n,c)) end)
  hook(0x81f28,function(r,n,c) f:write(string.format("J %d %d\n",n,c)) end)
  local function slots(r,n,c)
   local a={"A",n,c,tonumber(r.ra),ram[0xdcc3f]}
   for v=0,21 do
    local b=0xcbcd0+54*v
    a[#a+1]=string.format("%d,%d,%d,%d",ram[b+29],h(b+6),h(b+26),h(b+2))
   end
   f:write(table.concat(a," "),"\n")
  end
  -- Log driver state separately from ENVX at every flush for lifetime checks.
  hook(0x79598,function(r,n,c)
   local busy,live=0,0
   for v=0,21 do
    local b=0xcbcd0+54*v
    if ram[b+29]~=0 then busy=busy+2^v end
    if h(b+6)~=0 then live=live+2^v end
   end
   f:write(string.format("L %d %d %d\n",n,busy,live))
  end)
  hook(0x81774,slots)
  hook(0x818f8,function(r,n,c) f:write(string.format("B %d %d %d\n",n,c,r.s0)) end)
 end
 local function volume(r,n,c)
  if shop=="clock" and n==476 then f:write(string.format("M %d %d %d\n",n,c,tonumber(r.v1))) end
  local v=math.floor(bit.band(r.v1,511)/16)
  local base=0xcbcd0+v*54
  local seq,bank=h(base+16),h(base+24)
  if shop and shop~="audio" and bit.band(r.v1,15)==0 then f:write(string.format("V %d %d %d %d %d %d %d\n",n,v,seq,bank,h(base+20),h(base+14),tonumber(r.v0))) end
  local keep=(seq==1 and bank==5 and n>=475) or (mode=='prior' and seq==0 and bank==5)
  if mode=="street-music" then keep=(seq==0 and bank==5) or (seq==1 and bank==6) end
  -- Both stores discard v0 before its next use.
  if mode=='null' or not keep then r.v0=0 end
 end
 hook(0x7f634,volume)
 hook(0x7f714,volume)
 -- CD samples can still reach SDL. The null run identifies these intervals.
 hook(0x7d1e0,function(r) r.v1=bit.band(r.v1,65534) end)
 if mode=='dry' or dry then
  local mask
  hook(0x81cc0,function(r,n) mask=r.t0; if not dry or n>=475 then r.t0=0 end end)
  hook(0x81cd0,function(r) r.t0=mask end)
 end
 if shop=="audio" then return end
 if mode=="mask" or shop then
  hook(0x7966c,function(r,n,c)
   f:write(string.format("F %d %d %d\n",n,c,tonumber(r.a2)+65536*tonumber(r.a3)))
  end)
 end
 hook(0x7f4e4,function(r,n,c)
  f:write(string.format("P %d %d %d %d\n",n,c,tonumber(r.s3),tonumber(r.a0)))
 end)
 hook(0x79598,function(r,n,c)
  f:write(string.format("T %d %d %d\n",n,c,tonumber(r.a2)+65536*tonumber(r.a3)))
 end)
end
