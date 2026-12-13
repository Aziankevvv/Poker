-- Integration simulation: peripheral, disk, touchscreen and legacy bank replies.
package.path='./?.lua;'..package.path
colors={white=1,orange=2,magenta=4,lightBlue=8,yellow=16,lime=32,pink=64,gray=128,lightGray=256,cyan=512,purple=1024,blue=2048,brown=4096,green=8192,red=16384,black=32768}
local function clone(x)
  if type(x)~='table' then return x end
  local y={} for k,v in pairs(x) do y[clone(k)]=clone(v) end return y
end
local serial,files,store=0,{},{}
textutils={serialize=function(t) serial=serial+1; store[tostring(serial)]=clone(t); return tostring(serial) end,unserialize=function(s) return clone(store[s]) end}
fs={exists=function(p) return files[p]~=nil end,open=function(p,mode)
  local obj={}; function obj.readAll() return files[p] end; function obj.write(s) obj.data=s end
  function obj.close() if mode=='w' then files[p]=obj.data end end; return obj
end}
local mon={setTextScale=function() end,getSize=function() return 51,19 end,setBackgroundColor=function() end,clear=function() end,setCursorPos=function() end,setTextColor=function() end,write=function() end}
peripheral={wrap=function() return mon end,getType=function(s) return ({top='monitor',right='monitor',left='drive',back='modem'})[s] end}
local inserted
local money={[111]=1000,[222]=1000,[333]=1000,[444]=1000,[555]=1000,[666]=1000}
disk={getID=function() return inserted end,eject=function() end}
local last
local views={}
rednet={open=function() end,send=function(id,msg,proto) if proto=='banking' then assert(id==6829); last=clone(msg) elseif proto=='texas-poker-v1' and msg.type=='view' then views[id]=clone(msg) end end,
receive=function()
  local op,acc=last[1],last[2]; local amt=last[3]
  if op=='bal' then assert(last[3]=='casino_1' and last[4]=='1234'); return 6829,{'balR',true,money[acc]} end
  assert(last[4]=='casino_1' and last[5]=='1234')
  if op=='wit' then money[acc]=money[acc]-amt else money[acc]=money[acc]+amt end
  return 6829,{op..'R',true,money[acc]}
end}
local events={}
local function emit(...) events[#events+1]={...} end
local function touch(x,y) emit('monitor_touch','right',x,y) end
local function number(s)
  local pos={['1']={2,11},['2']={9,11},['3']={16,11},['4']={2,13},['5']={9,13},['6']={16,13},['7']={2,15},['8']={9,15},['9']={16,15},['0']={9,17}}
  for c in s:gmatch('.') do touch(pos[c][1],pos[c][2]) end
  touch(16,17)
end
local function join(id,client)
  emit('disk','left',id); number('1234'); number(tostring(client)); number('100')
end
join(111,10); join(222,20)
touch(2,17)
emit('rednet_message',10,{type='action',action='fold'},'texas-poker-v1')
emit('disk','left',111); number('1234')
join(333,30); join(444,40); join(555,50)
emit('disk','left',666); number('1234')
local index=0
os={getComputerID=function() return 5 end,epoch=function() return 1234567 end,clock=function() return 0 end,pullEvent=function()
  index=index+1; local e=events[index]; if not e then error('TEST_DONE') end
  if e[1]=='disk' then inserted=e[3] end
  if e[1]=='rednet_message' then e[3].turnToken=views[e[2]].turnToken end
  return table.unpack(e)
end}
local ok,err=pcall(dofile,'poker_table.lua'); assert(not ok and tostring(err):find('TEST_DONE',1,true),tostring(err))
local s0=files.poker_state_0 and store[files.poker_state_0]; local s1=files.poker_state_1 and store[files.poker_state_1]
local state=(s0 and s1 and (s0.seq>s1.seq and s0 or s1)) or s0 or s1
assert(#state.players==4 and state.players[1].account==222 and state.players[1].stack==105)
assert(money[111]==995 and money[222]==900 and money[666]==1000 and not state.pending and not state.game)
print('OK: disk, PIN, buy-ins, heads-up fold, bank cash-out and four-player limit')
