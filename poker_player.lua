-- Pro Spielercomputer: SERVER_ID auf die Computer-ID des Tisches setzen.
-- POKER_RELEASE=20261215-3
local SERVER_ID=6840
local MODEM='back'
local MONITOR=nil -- nil: Computerbildschirm; sonst z.B. 'top' (Advanced Monitor)
local PROTO='texas-poker-v1'
local D=require('poker_draw')
local G=require('poker_guard')
assert(SERVER_ID~=0,'Set SERVER_ID in poker_player.lua')
assert(peripheral.getType(MODEM)=='modem','Modem not found')
rednet.open(MODEM)
local physicalDisplay=MONITOR and assert(peripheral.wrap(MONITOR),'Monitor not found') or term.current()
if MONITOR then physicalDisplay.setTextScale(0.5) end
local display=D.buffer(physicalDisplay)
local w,h=display.getSize(); assert(w>=24 and h>=16,'Screen must be at least 24 x 16 characters')
local view={phase='Connecting',board={}}
local status='Waiting for table'
local raising=false; local amount=''
local adminGuard
local function draw()
  D.clear(display,colors.black)
  D.text(display,2,1,'TEXAS HOLD EM',colors.yellow,colors.black)
  D.text(display,2,2,(view.name or 'Player')..' | '..(view.phase or ''),colors.white,colors.black)
  D.text(display,2,3,'Chips: '..tostring(view.stack or 0)..'  Bet: '..tostring(view.bet or 0),colors.white,colors.black)
  if raising then
    D.text(display,2,4,'Raise TO: '..amount,colors.yellow,colors.black)
    D.text(display,2,5,'Minimum: '..tostring(view.minRaise),colors.white,colors.black)
    local digits={'1','2','3','4','5','6','7','8','9','<','0','OK'}
    for i,k in ipairs(digits) do local x=2+((i-1)%3)*7; local y=7+math.floor((i-1)/3)*2; D.button(display,x,y,5,k,k=='OK' and colors.green or colors.gray) end
    D.button(display,w-7,1,7,'BACK',colors.red)
  else
    if view.cards then D.bigCard(display,2,4,view.cards[1],9,9); D.bigCard(display,12,4,view.cards[2],9,9) end
    D.text(display,22,5,view.cards and D.cardName(view.cards[1]) or '',colors.white,colors.black)
    D.text(display,22,7,view.cards and D.cardName(view.cards[2]) or '',colors.white,colors.black)
  end
  if not raising and view.turn then
    local info='Call: '..tostring(view.call or 0)..' | Min to: '..tostring(view.minRaise)
    local showError=status~='Waiting for next turn' and status~='Waiting for table'
    D.text(display,2,13,(h<17 and showError) and status or info,colors.yellow,colors.black)
    if h>=17 then D.text(display,2,14,status,colors.lightGray,colors.black) end
    D.button(display,2,h-2,7,'FOLD',colors.red)
    D.button(display,10,h-2,8,view.call==0 and 'CHECK' or 'CALL',colors.green)
    D.button(display,19,h-2,8,'RAISE',colors.blue)
    D.text(display,2,h,'F Fold  C Call/Check  R Raise',colors.lightGray,colors.black)
  elseif not raising then
    D.text(display,2,13,view.folded and 'You folded.' or status,colors.lightGray,colors.black)
  end
  display.flush()
  if adminGuard then adminGuard.draw() end
end
local function send(action,target) rednet.send(SERVER_ID,{type='action',action=action,target=target,turnToken=view.turnToken},PROTO) end
local function submit() if tonumber(amount) then send('raise',tonumber(amount)); raising=false; amount='' end end
local function digit(k)
  if k=='OK' then submit() elseif k=='<' then amount=amount:sub(1,-2) elseif #amount<12 then amount=amount..k end
end
local function click(x,y)
  if raising then
    if y==1 and x>=w-7 then raising=false; amount=''; return end
    do
      local row=(y-7)/2; local col=math.floor((x-2)/7)
      if row%1==0 and row>=0 and row<=3 and col>=0 and col<=2 and (x-2)%7<5 then
        local keys={'1','2','3','4','5','6','7','8','9','<','0','OK'}; digit(keys[row*3+col+1])
      end
    end
  elseif view.turn and y==h-2 then
    if x>=2 and x<=8 then send('fold') elseif x>=10 and x<=17 then send('call') elseif x>=19 and x<=26 then raising=true end
  end
end
adminGuard=G.install({onClose=function() display.invalidate(); draw() end})
local function run()
draw(); rednet.send(SERVER_ID,{type='hello'},PROTO)
while true do
  local e={adminGuard.pullEvent()}
  if e[1]=='rednet_message' and e[2]==SERVER_ID and e[4]==PROTO and type(e[3])=='table' then
    if e[3].type=='view' then view=e[3]; if not view.turn then raising=false; amount=''; status='Waiting for next turn' end
    elseif e[3].type=='error' then status=e[3].message; raising=false; amount='' end
  elseif e[1]=='monitor_touch' and MONITOR and e[2]==MONITOR then click(e[3],e[4])
  elseif e[1]=='mouse_click' and not MONITOR then click(e[3],e[4])
  elseif e[1]=='char' then
    if raising and e[2]:match('%d') then digit(e[2]) elseif not raising and view.turn then
      if e[2]=='f' then send('fold') elseif e[2]=='c' then send('call') elseif e[2]=='r' then raising=true end
    end
  elseif e[1]=='key' and raising then
    if e[2]==keys.enter then submit() elseif e[2]==keys.backspace then digit('<') elseif e[2]==keys.escape then raising=false; amount='' end
  end
  draw()
end
end
local ok,err=pcall(run)
if not ok then error(err,0) end
