-- Pro Spielercomputer: SERVER_ID auf die Computer-ID des Tisches setzen.
-- POKER_RELEASE=8x6-1
local SERVER_ID=6840
local MODEM='bottom'
local MONITOR=nil -- nil: Computerbildschirm; sonst z.B. 'top' (Advanced Monitor)
local PROTO='texas-poker-v1'
local D=require('poker_draw')
local G=require('poker_guard')
assert(SERVER_ID~=0,'Set SERVER_ID in poker_player.lua')
local adminGuard
local modem
local function connect()
  for _,side in ipairs({MODEM,'bottom','back','left','right','top','front'}) do
    if (peripheral.hasType and peripheral.hasType(side,'modem')) or peripheral.getType(side)=='modem' then
      if side~=modem or (rednet.isOpen and not rednet.isOpen(side)) then rednet.open(side) end
      modem=side
      return true
    end
  end
  modem=nil
end
local display,w,h,current,compact
local function useScreen(name)
  if display and current==name then return true end
  local target=name and peripheral.wrap(name) or nil
  if name and (not target or not target.setTextScale) then return false end
  if target then target.setTextScale(0.5) else target=term.current() end
  local width,height=target.getSize()
  if width<15 or height<10 then return false end
  compact=width<26 or height<16
  if display then pcall(function() D.clear(display,colors.black); display.flush() end) end
  current,w,h=name,width,height
  display=D.buffer(target)
  return true
end
local assigned,offer,offerTimer,chooseMonitor,linkMessage,helloTimer
local desired=MONITOR
local function hello()
  if connect() then rednet.send(SERVER_ID,{type='hello'},PROTO) end
  if os.startTimer then helloTimer=os.startTimer(5) end
end
local view={phase='Connecting',board={}}
local status='Waiting for table'
local raising=false; local amount=''
local keysOnPad={'1','2','3','4','5','6','7','8','9','<','0','OK'}
-- A single Advanced Monitor at 0.5 can fit a private two-card hand.
local function miniCard(x,c)
  local rank=c.joker and 'JOKER' or ({[11]='J',[12]='Q',[13]='K',[14]='A'})[c.rank] or tostring(c.rank)
  local color=(c.joker or c.suit<=2) and colors.red or colors.black
  local icon=c.joker and '*' or string.char(c.suit+2)
  for y=2,5 do D.text(display,x,y,'       ',color,colors.white) end
  D.text(display,x+1,2,rank,color,colors.white)
  D.text(display,x+3,3,icon,c.joker and colors.blue or color,colors.white)
  D.text(display,x+6-#rank,5,rank,color,colors.white)
end
local function smallScreen()
  local function line(y,s,color) D.text(display,1,y,s,color or colors.white,colors.black) end
  if raising then
    line(1,'RAISE TO',colors.yellow)
    line(2,'$'..amount)
    line(3,'Min '..view.minRaise,colors.lightBlue)
    line(4,'Max '..(view.stack+view.bet),colors.lightGray)
    for i,k in ipairs(keysOnPad) do
      D.button(display,1+((i-1)%3)*5,5+math.floor((i-1)/3),5,k,k=='OK' and colors.green or colors.gray)
    end
    D.button(display,1,h,w,'BACK',colors.red)
    return
  end
  line(1,'T'..(assigned or '?')..' $'..(view.stack or 0),colors.yellow)
  if view.cards then miniCard(1,view.cards[1]);miniCard(w-6,view.cards[2]) end
  line(6,'Bet '..(view.bet or 0),colors.lightBlue)
  if view.turn then
    if status~='Waiting for next turn' and status~='Waiting for table' then line(7,status,colors.orange) end
    D.button(display,1,h-2,w,view.call==0 and 'CHECK' or 'CALL '..math.min(view.call,view.stack),colors.green)
    local half=math.floor((w-1)/2)
    D.button(display,1,h,half,'FOLD',colors.red)
    D.button(display,w-half+1,h,half,'RAISE',colors.blue)
  else
    line(8,view.phase or 'Ready',colors.lightGray)
    if view.cards then line(h,view.folded and 'Folded' or 'Wait',colors.lightGray) end
  end
end
local function draw()
  D.clear(display,colors.black)
  if offer then
    D.text(display,2,2,'LINK TABLE '..offer.seat,colors.yellow)
    D.text(display,2,4,'Player PC '..os.getComputerID(),colors.lightBlue)
    D.button(display,2,7,w-2,'USE COMPUTER',colors.green)
    D.button(display,2,10,w-2,'LINK MONITOR',colors.blue)
    D.text(display,2,13,linkMessage or 'Choose private screen',colors.white)
    display.flush(); adminGuard.draw(); return
  end
  if desired and current~=desired then
    D.text(display,2,3,'Waiting for '..desired,colors.yellow)
    display.flush(); adminGuard.draw(); return
  end
  if compact then smallScreen();display.flush();adminGuard.draw();return end
  D.text(display,2,1,'TEXAS HOLD EM',colors.yellow,colors.black)
  D.text(display,2,2,(view.name or (assigned and 'Table '..assigned) or 'Player')..' | '..(view.phase or ''),colors.white,colors.black)
  D.text(display,2,3,'Chips: '..tostring(view.stack or 0)..'  Bet: '..tostring(view.bet or 0),colors.white,colors.black)
  if raising then
    D.text(display,2,4,'Raise TO: '..amount,colors.yellow,colors.black)
    D.text(display,2,5,'Minimum: '..tostring(view.minRaise),colors.white,colors.black)
    for i,k in ipairs(keysOnPad) do local x=2+((i-1)%3)*7; local y=7+math.floor((i-1)/3)*2; D.button(display,x,y,5,k,k=='OK' and colors.green or colors.gray) end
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
  if compact then
    if raising then
      if y==h then raising=false; amount=''
      elseif x>=1 and x<=15 and y>=5 and y<=8 then digit(keysOnPad[(y-5)*3+math.ceil(x/5)]) end
    elseif view.turn then
      local half=math.floor((w-1)/2)
      if y==h-2 then send('call')
      elseif y==h and x<=half then send('fold')
      elseif y==h and x>w-half then raising=true end
    end
    return
  end
  if raising then
    if y==1 and x>=w-7 then raising=false; amount=''; return end
    do
      local row=(y-7)/2; local col=math.floor((x-2)/7)
      if row%1==0 and row>=0 and row<=3 and col>=0 and col<=2 and (x-2)%7<5 then
        digit(keysOnPad[row*3+col+1])
      end
    end
  elseif view.turn and y==h-2 then
    if x>=2 and x<=8 then send('fold') elseif x>=10 and x<=17 then send('call') elseif x>=19 and x<=26 then raising=true end
  end
end
local function requestLink(name)
  if name then
    local mon=peripheral.wrap(name)
    if not mon or not mon.getSize then return end
    if mon.getTextScale then
      local x,y=mon.getSize()
      local k=mon.getTextScale()*2
      if x*k<14 or y*k<9 then linkMessage='Monitor too small'; return end
    end
  end
  rednet.send(SERVER_ID,{type='link',ticket=offer.ticket,monitor=name or false},PROTO)
  linkMessage='Confirm at login'
  chooseMonitor=false
end
local function applySeat(msg)
  assigned=msg.seat
  if msg.monitor==nil then desired=MONITOR
  else desired=msg.monitor or nil end
  if not offer then useScreen(desired) end
end
local function closeOffer()
  offer,offerTimer,chooseMonitor,linkMessage=nil,nil,nil,nil
  useScreen(desired)
end
adminGuard=G.install({onClose=function() if display then display.invalidate(); draw() end end})
local function run()
assert(useScreen(desired) or useScreen(nil),'Screen must be at least 15 x 10 characters')
draw(); hello()
while true do
  local e={adminGuard.pullEvent()}
  if e[1]=='rednet_message' and e[2]==SERVER_ID and e[4]==PROTO and type(e[3])=='table' then
    local msg=e[3]
    if msg.type=='view' then
      if offer then closeOffer() end
      if msg.seat then applySeat(msg) end
      view=msg
      if not view.turn then raising=false; amount=''; status='Waiting for next turn' end
    elseif msg.type=='error' then status=msg.message; raising=false; amount=''
    elseif msg.type=='seat' then
      applySeat(msg)
      if not msg.seat then view={phase='Unlinked',board={}}; raising=false
      elseif not view.cards then view={phase='Ready',board={}} end
    elseif msg.type=='offer' and msg.ticket and msg.seat then
      if not offer or offer.ticket~=msg.ticket then
        offer=msg; chooseMonitor=false; linkMessage=nil
        view={phase='Ready',board={}}; raising=false
        useScreen(nil)
      end
      offerTimer=os.startTimer(5)
    elseif msg.type=='close_offer' and offer and msg.ticket==offer.ticket then closeOffer() end
  elseif e[1]=='timer' and offerTimer and e[2]==offerTimer then closeOffer()
  elseif e[1]=='timer' and helloTimer and e[2]==helloTimer then
    if not assigned or not modem then hello() else helloTimer=nil end
  elseif e[1]=='peripheral_detach' and e[2]==modem then modem=nil; assigned=nil; hello()
  elseif e[1]=='peripheral_detach' and current and e[2]==current then
    display=nil; useScreen(nil)
  elseif e[1]=='monitor_resize' and current and e[2]==current then
    display=nil; if not useScreen(desired) then useScreen(nil) end
  elseif e[1]=='peripheral' then
    if not modem then hello() end
    if e[2]==desired and not offer then useScreen(desired) end
  elseif offer then
    if e[1]=='mouse_click' and e[4]>=6 and e[4]<=8 then requestLink(nil)
    elseif e[1]=='mouse_click' and e[4]>=9 and e[4]<=11 then
      chooseMonitor=true; linkMessage='Tap private monitor'
    elseif chooseMonitor and e[1]=='monitor_touch' then requestLink(e[2]) end
  elseif desired and current~=desired then
    -- Do not show or act on a private hand until its own display is back.
  elseif e[1]=='monitor_touch' and current and e[2]==current then click(e[3],e[4])
  elseif e[1]=='mouse_click' and not current then click(e[3],e[4])
  elseif e[1]=='char' then
    if raising and e[2]:match('%d') then digit(e[2]) elseif not raising and view.turn then
      if e[2]=='f' then send('fold') elseif e[2]=='c' then send('call') elseif e[2]=='r' then raising=true end
    end
  elseif e[1]=='key' and raising then
    if e[2]==keys.enter then submit() elseif e[2]==keys.backspace then digit('<') elseif e[2]==keys.escape then raising=false; amount='' end
  end
  local ok,err=pcall(draw)
  if not ok then
    if not current or not tostring(err):find('POKER_MONITOR_UNAVAILABLE:',1,true) then error(err,0) end
    -- A cable can go down one event before the detach notification arrives.
    display=nil; useScreen(nil); draw()
  end
end
end
local ok,err=pcall(run)
if not ok then error(err,0) end
