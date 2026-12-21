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
 if shop=="driver-audio" then shop="audio" end
 if shop=="driver-control" or shop=="driver-assist" then
  hook(0x5b6f0,function(r,n) f:write(string.format("C %d %x %x\n",n,r.ra,r.a0)) end)
  hook(0x81cc0,function(r,n,c) f:write(string.format("R %d %d %d\n",n,c,bit.band(r.t0,0xffffff))) end)
 end
 if shop=="driver-assist" then
  local ram=PCSX.getMemPtr()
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
  -- Both stores discard v0 before its next use.
  if mode=='null' or not keep then r.v0=0 end
 end
 hook(0x7f634,volume)
 hook(0x7f714,volume)
 -- CD samples can still reach SDL. The null run identifies these intervals.
 hook(0x7d1e0,function(r) r.v1=bit.band(r.v1,65534) end)
 if shop=="audio" then return end
 if mode=='dry' then
  local mask
  hook(0x81cc0,function(r) mask=r.t0; r.t0=0 end)
  hook(0x81cd0,function(r) r.t0=mask end)
 end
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
