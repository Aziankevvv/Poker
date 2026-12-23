-- Einstellungen: Peripherienamen mit "peripherals" bzw. probeweise ablesen.
-- POKER_RELEASE=8x6-1
local CFG={bank=6829, atm='casino_1', modem='back', tableMonitor='top', inputMonitor='monitor_236', drive='drive_80', smallBlind=5, bigBlind=10}
-- Zweites Modem fuer das Netzwerk der Spielercomputer.
local PLAYER_MODEM='bottom'
-- Initial player IDs. 'poker_table setup' teaches or changes all six seats.
local PLAYER_COMPUTERS={6841,6842,6843,6844}
local SEATS=6
local PROTO='texas-poker-v1'
local F=require('poker_felt')
local setupRequested=(...)=='setup'
local E=require('poker_engine')
local D=require('poker_draw')
local G=require('poker_guard')
assert(CFG.tableMonitor~=CFG.inputMonitor,'Monitors must be different')
local STATE='poker_state_'
local function readSlot(n)
  if not fs.exists(STATE..n) then return nil end
  local f=fs.open(STATE..n,'r'); if not f then return nil end
  local str=f.readAll(); f.close(); local ok,t=pcall(textutils.unserialize,str)
  if ok and type(t)=='table' and type(t.seq)=='number' and type(t.players)=='table' then return t end
end
local a,b=readSlot(0),readSlot(1)
if not a and not b and (fs.exists(STATE..'0') or fs.exists(STATE..'1')) then
  error('Save corrupted. Do not start over; back up and inspect files.')
end
local state=(a and b and (a.seq>b.seq and a or b)) or a or b or {seq=0,players={},buttonAccount=nil}
if state.pending then error('PENDING BANK TRANSACTION. DO NOT RETRY. See README recovery.') end
local adminGuard=G.install({canExit=function() return state.pending==nil end})

-- During server startup the computer, monitors and wired network can load
-- in different ticks. Retry hardware setup only, never gameplay or banking.
local tableMon,tableCanvas,inputCanvas,tw,th,iw,ih,wideTable,felt
local savedPalette={}
local function applyPalette()
  if not (tableMon.getPaletteColor and tableMon.setPaletteColor) then return end
  for i=1,16 do
    local key=2^(i-1)
    if felt or key==colors.lime then
      local ok,r,g,b=pcall(tableMon.getPaletteColor,key)
      if ok and type(r)=='number' and type(g)=='number' and type(b)=='number' then
        savedPalette[key]=savedPalette[key] or {r,g,b}
        if felt then
          local rgb=F.palette[i]
          pcall(tableMon.setPaletteColor,key,math.floor(rgb/65536)/255,math.floor(rgb/256)%256/255,rgb%256/255)
        else pcall(tableMon.setPaletteColor,key,0.27,0.55,0.27) end
      end
    end
  end
end
local function hasType(name,kind)
  if peripheral.hasType then return peripheral.hasType(name,kind) end
  return peripheral.getType(name)==kind
end
local function setupHardware()
  tableMon=hasType(CFG.tableMonitor,'monitor') and peripheral.wrap(CFG.tableMonitor)
  if not tableMon then return 'table monitor ('..CFG.tableMonitor..')' end
  local input=hasType(CFG.inputMonitor,'monitor') and peripheral.wrap(CFG.inputMonitor)
  if not input then return 'input monitor ('..CFG.inputMonitor..')' end
  if not hasType(CFG.drive,'drive') then return 'disk drive ('..CFG.drive..')' end
  if not hasType(CFG.modem,'modem') then return 'bank modem ('..CFG.modem..')' end
  if not hasType(PLAYER_MODEM,'modem') then return 'player modem ('..PLAYER_MODEM..')' end

  tableMon.setTextScale(0.5)
  tw,th=tableMon.getSize()
  if tw<39 or th<19 then return 'table monitor ('..CFG.tableMonitor..') >= 39 x 19' end
  input.setTextScale(0.5)
  iw,ih=input.getSize()
  if iw<24 or ih<16 then return 'input monitor ('..CFG.inputMonitor..') >= 24 x 16' end
  -- The 8 x 6 monitor uses all six subpixels of each character.
  wideTable=tw>=90 and th>=33
  if not wideTable then
    tableMon.setTextScale(1); tw,th=tableMon.getSize()
    if tw<39 or th<19 then tableMon.setTextScale(0.5); tw,th=tableMon.getSize() end
  end
  -- Keep one text scale for every input screen: switching scales clears a monitor.
  input.setTextScale(1)
  iw,ih=input.getSize()
  if iw<19 or ih<9 then input.setTextScale(0.5); iw,ih=input.getSize() end
  tableCanvas,inputCanvas=D.buffer(tableMon),D.buffer(input)
  rednet.open(CFG.modem)
  if PLAYER_MODEM~=CFG.modem then rednet.open(PLAYER_MODEM) end
  felt=F.new(tw,th)
  applyPalette()
end
local lastStatus
while true do
  local ok,reason=pcall(setupHardware)
  if ok and not reason then break end
  local status=ok and ('Waiting for '..reason) or ('Retrying hardware setup: '..tostring(reason))
  if status~=lastStatus then
    print(status)
    adminGuard.draw()
    lastStatus=status
  end
  local retry=os.startTimer(1)
  repeat
    local _,id=adminGuard.pullEvent('timer')
  until id==retry
end
if lastStatus then print('Poker table ready.'); adminGuard.draw() end

state.parked=state.parked or {}
local function save()
  state.seq=state.seq+1
  local f=assert(fs.open(STATE..(state.seq%2),'w'),'Could not save game state')
  f.write(textutils.serialize(state)); f.close()
end
local function removePlayer(index)
  if state.buttonIndex and index<=state.buttonIndex then state.buttonIndex=state.buttonIndex-1 end
  table.remove(state.players,index)
end
-- CASINO_LIMIT_WINDOWS_V1: saved per-account hand counts and UTC deadlines.
state.roundLimits=state.roundLimits or {}
local limitTimer
local function pokerStatus(account)
  local entry=state.roundLimits[tostring(account)] or {}
  local count,deadline=entry.count or 0,entry.deadline or 0
  local time=os.epoch('utc')
  if deadline>0 and time>=deadline then return 0,0,0 end
  if count>=30 then return count,deadline,math.max(1,math.ceil((deadline-time)/1000)) end
  return count,deadline,0
end
local function pokerCooldown(account)
  local _,_,seconds=pokerStatus(account)
  return seconds
end
-- Journal the learned devices together with the chips, independent of updates.
if not state.links then
  state.links={}
  for n=1,SEATS do state.links[n]={id=PLAYER_COMPUTERS[n]} end
end
local function useLinks()
  local seen={}
  for n=1,SEATS do
    local id=state.links[n].id
    assert(not id or (id~=CFG.bank and id~=os.getComputerID() and not seen[id]),'Duplicate or reserved player ID')
    if id then seen[id]=true end
    PLAYER_COMPUTERS[n]=id
  end
end
useLinks()
local function tableNumber(client)
  if client then for n=1,SEATS do if client==PLAYER_COMPUTERS[n] then return n end end end
end
local function active()
  local r={}
  for _,n in ipairs(F.order) do
    for i,p in ipairs(state.players) do
      if p.client==PLAYER_COMPUTERS[n] and p.stack>0 and not p.sittingOut and pokerCooldown(p.account)==0 then
        r[#r+1]=i
      end
    end
  end
  return r
end
local function nextButton(seats)
  local last=state.buttonSeat
  if not last then
    for _,p in ipairs(state.players) do if p.account==state.buttonAccount then last=tableNumber(p.client) end end
  end
  local index={}
  for i,si in ipairs(seats) do index[tableNumber(state.players[si].client)]=i end
  for k,n in ipairs(F.order) do if n==last then
    for d=1,SEATS do
      local i=index[F.order[(k+d-1)%SEATS+1]]
      if i then return i end
    end
  end end
  -- Start a fresh table at the lowest occupied number.
  for n=1,SEATS do if index[n] then return index[n] end end
end
local function playerName(p)
  local n=tableNumber(p.client)
  return n and ('Table '..n) or p.name
end
local function occupied(n)
  for _,p in ipairs(state.players) do if p.client==PLAYER_COMPUTERS[n] then return true end end
  return false
end
local function applyPending()
  local p=state.pending
  if p.kind=='wit' then state.players[#state.players+1]={account=p.account,client=p.client,stack=p.amount,name=p.name or 'S'..p.account}
  elseif p.kind=='dep' then
    if p.parked then
      local old=assert(state.parked[p.index],'Saved balance not found')
      assert(old.account==p.account and old.stack==p.amount,'Saved balance does not match')
      table.remove(state.parked,p.index)
    else removePlayer(p.index) end
  else error('Unknown transaction type') end
  state.game=nil; state.pending=nil; save()
end
local function request(kind,account,amount,pin,metadata)
  local msg=kind=='bal' and {'bal',account,CFG.atm,pin} or {kind,account,amount,CFG.atm,pin}
  if kind~='bal' then
    state.pending={kind=kind,account=account,amount=amount,index=metadata.index,client=metadata.client,name=metadata.name,parked=metadata.parked}; save()
  end
  rednet.send(CFG.bank,msg,'banking')
  local timer=os.startTimer(8)
  while true do
    local event={adminGuard.pullEvent()}
    if event[1]=='timer' and event[2]==limitTimer then limitTimer=os.startTimer(1) end
    local sender,res=event[2],event[3]
    if event[1]=='rednet_message' and event[4]=='banking' and sender==CFG.bank and type(res)=='table' and res[1]==kind..'R' and type(res[2])=='boolean' then
      if os.cancelTimer then os.cancelTimer(timer) end
      if kind~='bal' then if res[2] then applyPending() else state.pending=nil; save() end end
      return res[2],res[3]
    end
    if event[1]=='timer' and event[2]==timer then break end
  end
  if kind~='bal' then error('BANK RESPONSE UNKNOWN. DO NOT RETRY. See README recovery.') end
  return false,'Bank unavailable'
end
local g=state.game
local reveal=nil
local flip=nil
local deal,show,pointTimer
local previousTurn,focus,moveStart
local function busy() return deal or flip or reveal or show end
local function finished() return g and g.street=='Ende' and not busy() end
local function now() return os.epoch('utc') end
local function turnSeat()
  if not g or not g.turn or busy() then return nil end
  return tableNumber(state.players[g.seatMap[g.turn]].client)
end
local function displayStreet()
  if deal then return 'Dealing' end
  if show then return 'Showdown' end
  if not reveal then return not g and 'WAITING' or (g.street=='Ende' and 'Finished' or g.street) end
  return ({[3]='Flop',[4]='Turn',[5]='River'})[reveal.steps[reveal.index]]
end
local function visibleBoard()
  if not g then return {} end
  if deal then return {} end
  local count=reveal and reveal.steps[reveal.index] or #g.board
  if flip then count=math.min(count,flip.current-1+((flip.u and flip.u>=0.725 or not flip.u and flip.frame>=4) and 1 or 0)) end
  local cards={} for i=1,count do cards[i]=g.board[i] end
  return cards
end
local function visibleStack(p,i)
  local value=p.stack
  if busy() and g.results then for _,r in ipairs(g.results) do if r.player==i then value=value-r.amount end end end
  return value
end
local screen={mode='idle',value='',notice='Insert disk'}
local autoStart=nil
local AUTO_DELAY=15
if setupRequested and #state.players==0 and (not g or g.street=='Ende') then
  screen={mode='pair',notice='Choose a table'}
elseif setupRequested then
  print('Cash out or use ALL OUT before setup.')
end
local function reset(notice) screen={mode='idle',value='',notice=notice or 'Insert disk'} end
local function syncAutoStart()
  local ready=screen.mode=='idle' and not busy() and (not g or g.street=='Ende') and #active()>=2
  if not ready then
    if autoStart then autoStart=nil; return true end
  elseif not autoStart then
    autoStart={remaining=AUTO_DELAY,timer=os.startTimer(1)}
    return true
  end
  return false
end
local function text(x,y,s,fg,bg) D.text(inputCanvas,x,y,s,fg or colors.white,bg or colors.black) end
local function keypadLayout()
  local step=ih>=16 and 2 or 1
  return math.floor((iw-19)/2)+1, math.max(4,math.floor((ih-(3*step+1))/2)+1), step
end
local function inputButtons()
  if ih>=16 then return ih-4,ih-2 end
  return ih-3,ih-1
end
local function menuColumns()
  local width=math.floor((iw-3)/2)
  return 2,3+width,width
end
local function tableChoice(n)
  local width=ih>=16 and 10 or math.min(10,math.floor((iw-3)/2))
  local firstY=ih>=16 and 7 or 4
  return 2+((n-1)%2)*(width+1),firstY+math.floor((n-1)/2)*(ih>=16 and 2 or 1),width
end
local function jokerRow(inSelection)
  if inSelection then return ih>=16 and 13 or 7 end
  return ih>=16 and 9 or 5
end
local function jokerButton()
  local width=math.min(17,iw-2)
  D.button(inputCanvas,2,jokerRow(screen.mode=='table'),width,state.jokerEnabled and 'JOKER: ON' or 'JOKER: OFF',state.jokerEnabled and colors.orange or colors.gray)
end
-- Setup is entered from the admin shell, with an empty table. An offer never
-- contains cards or banking data. A tap proposes a sender; LINK commits it.
local function tellSeat(id)
  local n=tableNumber(id)
  local link=n and state.links[n]
  rednet.send(id,{type='seat',seat=n,monitor=link and link.monitor},PROTO)
end
local function offer()
  if screen.ticket then
    rednet.broadcast({type='offer',seat=screen.target,ticket=screen.ticket},PROTO)
  end
end
local function selectLink(n)
  if screen.candidate then return end
  screen.target=n
  screen.unlink=nil
  screen.ticket=tostring(now())..'-'..n..'-'..math.random(999999)
  screen.notice='Tap player PC '..n
  offer()
end
local function propose(sender,msg)
  if not screen.ticket or msg.ticket~=screen.ticket or screen.candidate or screen.unlink then return end
  if sender==CFG.bank or sender==os.getComputerID() then return end
  local m=msg.monitor
  if m~=false then
    if type(m)~='string' or not m:match('^[%w_:%-]+$') or #m>64 then return end
    if m:match('^monitor_') then
      if m==CFG.tableMonitor or m==CFG.inputMonitor then screen.notice='Public monitor'; return end
      for n,link in ipairs(state.links) do
        if n~=screen.target and link.id~=sender and link.monitor==m then screen.notice='Screen in use'; return end
      end
    end
  end
  screen.candidate={id=sender,monitor=m}
  screen.notice='T'..screen.target..'  PC '..sender
end
local function endOffer()
  rednet.broadcast({type='close_offer',ticket=screen.ticket},PROTO)
  screen.ticket,screen.target,screen.candidate,screen.unlink=nil,nil,nil,nil
end
local function pairTouch(x,y)
  local left,right,width=menuColumns()
  if y==ih-1 then
    if x>=right and x<right+width then
      if screen.target then endOffer(); screen.notice='Choose a table'
      else reset() end
    elseif x>=left and x<left+width and screen.candidate then
      local n,link=screen.target,screen.candidate
      local old=PLAYER_COMPUTERS[n]
      local previous=tableNumber(link.id)
      if previous then state.links[previous]={} end
      state.links[n]=link
      useLinks()
      save()
      endOffer()
      if old and old~=link.id then tellSeat(old) end
      tellSeat(link.id)
      screen.notice='Table '..n..' linked'
    elseif x>=left and x<left+width and screen.target and PLAYER_COMPUTERS[screen.target] then
      if screen.unlink then
        local n=screen.target
        local old=PLAYER_COMPUTERS[n]
        state.links[n]={}
        useLinks(); save(); endOffer(); tellSeat(old)
        screen.notice='Table '..n..' cleared'
      else
        screen.unlink=true
        screen.notice='Unlink Table '..screen.target..'?'
      end
    end
  elseif not screen.candidate then
    for n=1,SEATS do
      local bx=(n%2==1) and left or right
      if y==2+math.floor((n-1)/2) and x>=bx and x<bx+width then selectLink(n); break end
    end
  end
end
local function drawPair()
  local left,right,width=menuColumns()
  text(2,1,'LINK PLAYER SEATS',colors.yellow)
  for n=1,SEATS do
    local id=PLAYER_COMPUTERS[n]
    D.button(inputCanvas,n%2==1 and left or right,2+math.floor((n-1)/2),width,
      'T'..n..' '..(id or '--'),screen.target==n and colors.orange or id and colors.blue or colors.gray)
  end
  text(2,5,screen.notice,colors.white)
  if screen.candidate then
    text(2,6,screen.candidate.monitor or 'Computer screen',colors.lightBlue)
    local old=tableNumber(screen.candidate.id)
    if old and old~=screen.target then text(2,7,'Move from T'..old,colors.orange) end
    D.button(inputCanvas,left,ih-1,width,'LINK',colors.green)
  elseif screen.target then
    text(2,6,screen.unlink and 'Remove link only' or 'Then confirm here',colors.lightGray)
    if PLAYER_COMPUTERS[screen.target] then
      D.button(inputCanvas,left,ih-1,width,screen.unlink and 'REMOVE' or 'UNLINK',colors.red)
    end
  end
  D.button(inputCanvas,right,ih-1,width,screen.target and 'CANCEL' or 'DONE',colors.red)
end
local function drawInput()
  D.clear(inputCanvas,colors.black)
  if screen.mode=='pair' then drawPair(); return end
  if g and (g.street~='Ende' or busy()) then
    text(2,1,'TEXAS HOLD EM',colors.yellow)
    text(2,3,'GAME IN PROGRESS',colors.yellow)
    text(2,4,'Round: '..displayStreet(),colors.white)
    local pot=0 for _,p in ipairs(g.players) do pot=pot+p.total end
    text(2,5,'Pot: '..pot,colors.white)
    text(2,7,'Use player screens',colors.lightGray)
    text(2,8,'Menu after hand',colors.lightGray)
    return
  end
  if screen.mode=='pin' or screen.mode=='buyin' then
    local title=screen.mode=='pin' and 'PIN MAX 5' or ('T'..screen.tableNumber..' BUY-IN')
    text(2,1,title,colors.yellow)
    D.button(inputCanvas,iw-5,1,6,'X',colors.red)
    local value=screen.mode=='pin' and string.rep('*',#screen.value) or screen.value
    text(math.max(1,math.floor((iw-#value)/2)+1),2,value,colors.yellow)
    if screen.message then text(2,3,screen.message,colors.red) end
    local x0,y0,step=keypadLayout()
    local digits={'1','2','3','4','5','6','7','8','9','<','0','OK'}
    for i,v in ipairs(digits) do D.button(inputCanvas,x0+((i-1)%3)*7,y0+math.floor((i-1)/3)*step,5,v,v=='OK' and colors.green or colors.gray) end
    return
  end
  text(2,1,ih>=16 and 'TEXAS HOLD EM' or 'POKER',colors.yellow)
  if screen.mode=='idle' then
    if autoStart then text(2,2,'Next hand: '..autoStart.remaining..'s',colors.yellow) end
    text(2,3,screen.notice,colors.lightGray)
    jokerButton()
    text(2,ih>=16 and 7 or 4,'Players: '..#state.players..' / 6')
    local cashRow,startRow=inputButtons()
    local left,right,width=menuColumns()
    D.button(inputCanvas,left,cashRow,width,width<11 and 'CASH' or 'CASH OUT',colors.blue)
    D.button(inputCanvas,right,cashRow,width,width<11 and 'OLD' or 'OLD CHIPS',colors.blue)
    D.button(inputCanvas,left,cashRow+1,width,width<11 and 'PAUSE' or 'SIT OUT',colors.gray)
    D.button(inputCanvas,right,cashRow+1,width,'RESET',colors.red)
    D.button(inputCanvas,left,startRow,width,'START',colors.green)
    D.button(inputCanvas,right,startRow,width,width<11 and 'LOGOUT' or 'ALL OUT',colors.red)
    return
  end
  if screen.mode=='leave_wait' then
    if #state.parked>0 then
      local pages=math.ceil(#state.parked/3)
      local page=math.max(1,math.min(screen.page or 1,pages))
      text(2,2,'Pending: '..#state.parked..'  S'..page..'/'..pages,colors.yellow)
      for i=1,3 do
        local p=state.parked[(page-1)*3+i]
        if p then text(2,i+2,(p.seat and ('Table '..p.seat) or 'Disk')..' #'..tostring(p.account),colors.white) end
      end
      text(2,6,'Insert disk')
      text(2,7,'Enter PIN')
      if pages>1 then
        D.button(inputCanvas,2,8,5,'<',colors.gray)
        D.button(inputCanvas,8,8,5,'>',colors.gray)
      end
    else
      text(2,3,screen.intent=='parked' and 'OLD BALANCE' or 'CASH OUT / LEAVE',colors.yellow)
      text(2,5,'Insert bank disk')
      text(2,7,'Enter PIN')
      text(2,9,'Chips go to account',colors.lightGray)
    end
    D.button(inputCanvas,iw-7,1,7,'BACK',colors.red)
    return
  end
  if screen.mode=='reset_confirm' then
    text(2,3,screen.intent=='logout' and 'LOG OUT ALL?' or 'RESET ALL SEATS?',colors.yellow)
    text(2,4,'Chips remain saved',colors.white)
    local left,right,width=menuColumns()
    local cashRow=inputButtons()
    D.button(inputCanvas,left,cashRow,width,'YES',colors.red)
    D.button(inputCanvas,right,cashRow,width,'BACK',colors.gray)
    return
  end
  if screen.mode=='pause' then
    text(2,3,'Select seat to toggle:',colors.yellow)
    for n=1,SEATS do
      local x,y,width=tableChoice(n)
      local person
      for _,p in ipairs(state.players) do if p.client==PLAYER_COMPUTERS[n] then person=p end end
      D.button(inputCanvas,x,y,width,width<9 and ('T'..n) or ('Table '..n),not person and colors.gray or (person.sittingOut and colors.orange or colors.green))
    end
    D.button(inputCanvas,iw-7,1,7,'BACK',colors.red)
    return
  end
  if screen.mode=='table' then
    text(2,3,'Choose a table:',colors.yellow)
    if screen.message then text(2,ih>=16 and 5 or 8,screen.message,colors.red) end
    for n=1,SEATS do
      local x,y,width=tableChoice(n)
      D.button(inputCanvas,x,y,width,width<9 and ('T'..n) or ('Table '..n),(occupied(n) or not PLAYER_COMPUTERS[n]) and colors.gray or colors.green)
    end
    jokerButton()
    if not screen.message then text(2,ih>=16 and 15 or 8,'Gray = unavailable',colors.lightGray) end
    D.button(inputCanvas,iw-7,1,7,'BACK',colors.red)
    return
  end
end
local function totalPot() local n=0 if g then for _,p in ipairs(g.players) do n=n+p.total end end return n end
local function tableButtonGeometry()
  local width,height=11,2
  local edge,sideHeight=wideTable and 3 or 2,7
  return math.floor((tw-width)/2)+1,width,height,edge,math.floor((th-sideHeight)/2)+1,sideHeight
end
local function tableButtons(m)
  local enabled=screen.mode=='idle' and not reveal and (not g or g.street=='Ende')
  local color=enabled and colors.green or colors.gray
  local x,width,height,edge,sy,sideHeight=tableButtonGeometry()
  D.rotatedButton(m,x,1,width,height,'START',180,color)
  D.rotatedButton(m,x,th-height+1,width,height,'START',0,color)
  if wideTable then
    D.rotatedButton(m,1,sy,edge,sideHeight,'START',90,color)
    D.rotatedButton(m,tw-edge+1,sy,edge,sideHeight,'START',270,color)
  else
    D.text(m,1,sy,string.rep(' ',edge),colors.white,color); D.text(m,tw-edge+1,sy,string.rep(' ',edge),colors.white,color)
    for i=1,5 do
      local label=' '..('START'):sub(i,i)
      D.text(m,1,sy+i,label,colors.white,color)
      D.text(m,tw-edge+1,sy+i,label,colors.white,color)
    end
    D.text(m,1,sy+6,string.rep(' ',edge),colors.white,color); D.text(m,tw-edge+1,sy+6,string.rep(' ',edge),colors.white,color)
  end
end
local function seatLabel(m,seat,stack,turn,flag,win)
  local stackText=string.format('%.0f',stack)
  if seat~=3 and seat~=6 then
    local width=math.floor(tw/2)-5
    local x=(seat==1 or seat==5) and 4 or tw-width-2
    local middleY=seat>=4 and 11 or th-11
    local rotation=seat>=4 and 180 or 0
    local maxLength=math.floor((width*2+1)/4)
    local prefix=turn and '>' or ''
    local label=prefix..'TABLE '..seat..' $'..stackText
    if #label>maxLength then label=prefix..'T'..seat..' $'..stackText end
    local winnings=win>0 and (' +'..string.format('%.0f',win)) or ''
    for _,extra in ipairs({flag or '',winnings}) do
      if extra~='' and #label+#extra<=maxLength then label=label..extra end
    end
    D.rotatedText(m,x,middleY,width,2,label,rotation,turn and colors.yellow or colors.white,colors.green)
    return
  end
  local x,y,w,h,rotation
  if seat==3 then x,y,w,h,rotation=tw-5,4,3,th-6,270
  else x,y,w,h,rotation=4,4,3,th-6,90 end
  local pixelsAvailable=(rotation==90 or rotation==270) and h*3 or w*2
  local maxLength=math.floor((pixelsAvailable+1)/4)
  local prefix=turn and '>' or ''
  local label=prefix..'TABLE '..seat..' $'..stackText
  if #label>maxLength then label=prefix..'T'..seat..' $'..stackText end
  for _,extra in ipairs({flag or '',win>0 and (' +'..string.format('%.0f',win)) or ''}) do
    if extra~='' and #label+#extra<=maxLength then label=label..extra end
  end
  D.rotatedText(m,x,y,w,h,label,rotation,turn and colors.yellow or colors.white,colors.green)
end
local function tableBackground(m)
  D.clear(m,colors.green)
  -- Dotted diamond-shaped seams on the felt.
  if wideTable then
    D.diamondTiles(m,3,3,tw-4,th-4)
  end
  -- A wooden rail with a narrow gold inlay frames the green felt.
  local horizontal=string.rep(string.char(131),tw)
  D.text(m,1,1,horizontal,colors.yellow,colors.brown)
  D.text(m,1,th,horizontal,colors.yellow,colors.brown)
  D.text(m,1,2,horizontal,colors.orange,colors.brown)
  D.text(m,1,th-1,horizontal,colors.orange,colors.brown)
  for y=3,th-2 do
    D.text(m,1,y,string.char(149),colors.yellow,colors.brown)
    D.text(m,2,y,' ',colors.yellow,colors.brown)
    D.text(m,tw-1,y,' ',colors.yellow,colors.brown)
    D.text(m,tw,y,string.char(149),colors.yellow,colors.brown)
  end
  if wideTable then
    -- Four ornaments stay clear of all cards, seats and touch buttons.
    local positions={{8,5,1},{tw-19,5,2},{8,th-9,3},{tw-19,th-9,4}}
    for _,v in ipairs(positions) do
      D.tableOrnament(m,v[1],v[2],v[3])
    end
  end
end
local function liveCount()
  local count=0
  if g then for _,p in ipairs(g.players) do if not p.folded then count=count+1 end end end
  return count
end
local function drawFelt()
  local time=now()
  local turn=turnSeat()
  if turn~=focus then
    if turn then
      previousTurn=focus or previousTurn
      moveStart=time
    elseif focus then
      previousTurn=focus
      if pointTimer and os.cancelTimer then os.cancelTimer(pointTimer) end
      pointTimer=nil
    end
    focus=turn
  end
  if turn and not pointTimer then
    pointTimer=os.startTimer(time-moveStart<450 and 0.05 or 0.12)
  end
  local setup=screen.mode=='pair'
  local v={now=time,stage=displayStreet():upper(),board=visibleBoard(),pot=g and totalPot(),
    blinds=CFG.smallBlind..'/'..CFG.bigBlind,joker=state.jokerEnabled,count=#state.players,
    start=screen.mode=='idle' and not busy() and (not g or finished()),seats={},
    remaining=autoStart and autoStart.remaining,turn=turn,previous=previousTurn,
    move=math.min(1,(time-(moveStart or time))/430)}
  local key=table.concat({state.seq,screen.mode,screen.target or 0,v.remaining or 0,
    #v.board,deal and deal.step or 0,flip and flip.current or 0,show and 1 or 0,v.stage},'/')
  v.key=key
  for n=1,SEATS do v.seats[n]={disabled=not PLAYER_COMPUTERS[n]} end
  for _,p in ipairs(state.players) do
    local n=tableNumber(p.client)
    if n then v.seats[n]={stack=p.stack,sit=p.sittingOut} end
  end
  if g then
    local expose=(finished() or show) and liveCount()>1
    for i,si in ipairs(g.seatMap) do
      local n=tableNumber(state.players[si].client)
      local r,p=v.seats[n],g.players[i]
      r.playing=true; r.stack=visibleStack(p,i); r.bet=p.bet; r.total=p.total
      r.dealer=i==g.button; r.sb=i==g.sbSeat; r.bb=i==g.bbSeat
      r.folded=p.folded; r.allin=r.stack==0
      if expose and not p.folded then r.cards=p.cards; r.turning=show~=nil end
      if deal then
        local first=(i-g.button-1)%#g.players+1
        r.count=deal.step<=first and 0 or deal.step<=first+#g.players and 1 or 2
        if n==deal.seat then v.deal=deal end
      end
      if finished() then
        local win=0
        for _,entry in ipairs(g.results) do if entry.player==i then win=win+entry.amount end end
        r.win=win-p.total
      end
    end
    if finished() then
      local winners={}
      for n,r in ipairs(v.seats) do if r.win and r.win>0 then winners[#winners+1]=n end end
      v.result=#winners==1 and ('TABLE '..winners[1]..' WINS') or 'SPLIT POT'
    end
  end
  if setup then
    v.result=screen.target and ('LINK TABLE '..screen.target) or 'SELECT SEAT'
    v.setup=true; v.turn=screen.target; v.previous=nil
  end
  if deal then v.dealing=true end
  if flip then v.flip={index=flip.current,card=g.board[flip.current],u=flip.u or (flip.frame-1)/4} end
  if show then v.show=show.u end
  F.draw(felt,tableCanvas,v)
end
local function drawTable()
  if felt then drawFelt(); return end
  local tableMon=tableCanvas
  tableBackground(tableMon)
  D.text(tableMon,2,1,'TEXAS '..displayStreet()..(state.jokerEnabled and ' JOKER' or ''),colors.yellow,colors.brown)
  if g then
    local pot='Pot: '..totalPot()..'  Blinds: '..CFG.smallBlind..'/'..CFG.bigBlind
    if wideTable then pot=pot:sub(1,math.max(1,math.floor(tw/2)-9)) end
    D.text(tableMon,2,3,pot,colors.white,colors.green)
    local available=wideTable and tw-40 or tw-10
    local cw=math.min(13,math.floor((available-4)/5))
    if cw<9 then cw=7 end
    local ch=cw>=9 and (wideTable and math.min(13,th-24) or math.min(11,th-9)) or 7
    local gap=wideTable and 1 or (tw>=5*cw+14 and 1 or 0)
    local boardWidth=5*cw+4*gap
    local x=math.floor((tw-boardWidth)/2)+1
    local y=math.floor((th-ch)/2)+1
    local board=visibleBoard()
    for i=1,5 do
      local cardX=x+(i-1)*(cw+gap)
      if flip and i==flip.current then D.flipCard(tableMon,cardX,y,g.board[i],cw,ch,flip.frame)
      else D.bigCard(tableMon,cardX,y,board[i],cw,ch) end
    end
    local live=0 for _,v in ipairs(g.players) do if not v.folded then live=live+1 end end
    for i,p in ipairs(g.players) do
      local stack=visibleStack(p,i)
      local flag=(i==g.button and 'D ' or '')..(p.folded and 'FOLD' or (stack==0 and 'ALL-IN' or ''))
      local marker=g.turn==i and '>' or ' '
      local showCards=g.street=='Ende' and not reveal and not p.folded and live>1
      local revealed=''
      local si=g.seatMap and g.seatMap[i]
      local person=si and state.players[si]
      local name=person and playerName(person) or p.name
      local seat=person and tableNumber(person.client)
      if wideTable and seat then
        local cx=math.floor(tw*((seat==1 or seat==5) and 0.25 or 0.75))-6
        local sideY=math.floor((th-9)/2)+1
        local cardX,cardY,rotation
        if seat==1 or seat==2 then cardX,cardY,rotation=cx,th-9,0
        elseif seat==3 then cardX,cardY,rotation=tw-17,sideY,270
        elseif seat==4 or seat==5 then cardX,cardY,rotation=cx,3,180
        else cardX,cardY,rotation=7,sideY,90 end
        for n=1,2 do
          local side=seat==3 or seat==6
          local dx=not side and (n-1)*7 or 0
          local dy=side and (n-1)*5 or 0
          D.seatCard(tableMon,cardX+dx,cardY+dy,showCards and p.cards[n] or nil,rotation,p.folded)
        end
        local win=0
        if g.street=='Ende' and not reveal then for _,r in ipairs(g.results) do if r.player==i then win=win+r.amount end end end
        local status=(i==g.button and ' D' or '')..(p.folded and ' FOLD' or (stack==0 and ' ALLIN' or ''))..(person and person.sittingOut and ' SIT' or '')
        seatLabel(tableMon,seat,stack,g.turn==i,status,win)
      else
        if showCards then
          local function short(c)
            if c.joker then return 'JOKER' end
            local r=({[14]='A',[13]='K',[12]='Q',[11]='J'})[c.rank] or tostring(c.rank)
            return r..string.char(c.suit+2)
          end
          revealed=' '..short(p.cards[1])..' '..short(p.cards[2])
        end
        local win=0
        if g.street=='Ende' and not reveal then for _,r in ipairs(g.results) do if r.player==i then win=win+r.amount end end end
        D.text(tableMon,2,th-#g.players+i-2,marker..name..' $'..stack..' BET:'..p.bet..' '..flag..revealed..(win>0 and (' +'..win) or ''),colors.white,colors.green)
      end
    end
    -- Seats sitting out are not in the current hand but remain reserved.
    if wideTable then
      local playing={}
      for _,si in ipairs(g.seatMap or {}) do playing[si]=true end
      for si,p in ipairs(state.players) do
        local seat=tableNumber(p.client)
        if not playing[si] and seat then seatLabel(tableMon,seat,p.stack,false,p.sittingOut and ' SIT' or '',0) end
      end
    end
  else
    D.text(tableMon,2,4,'Register 2 to 6 players',colors.white,colors.green)
    for i,p in ipairs(state.players) do
      local seat=tableNumber(p.client)
      if wideTable and seat then seatLabel(tableMon,seat,p.stack,false,p.sittingOut and ' SIT' or '',0)
      else D.text(tableMon,2,5+i,playerName(p)..'   Chips '..p.stack,colors.white,colors.green) end
    end
  end
  if autoStart then D.text(tableMon,2,2,'Next hand: '..autoStart.remaining..'s',colors.yellow,colors.green)
  elseif screen.notice and screen.notice~='Insert disk' then D.text(tableMon,2,2,screen.notice,colors.lightGray,colors.green) end
  tableButtons(tableMon)
end
local function playAction(action,callAmount)
  -- The speaker is attached to the right of the table computer and is optional.
  pcall(function()
    local found=peripheral.hasType and peripheral.hasType('right','speaker') or peripheral.getType('right')=='speaker'
    if not found then return end
    local speaker=peripheral.wrap('right')
    if not speaker or not speaker.playNote then return end
    local instrument,pitch
    if action=='fold' then instrument,pitch='bass',7
    elseif action=='raise' then instrument,pitch='pling',16
    elseif action=='call' and callAmount==0 then instrument,pitch='hat',14
    elseif action=='call' then instrument,pitch='harp',12 end
    if instrument then speaker.playNote(instrument,1,pitch) end
  end)
end
local function notifyLeft(p)
  rednet.send(p.client,{type='view',name=playerName(p),phase='Logged out',board={},turn=false},PROTO)
end
local function sendViews()
  for si,p in ipairs(state.players) do
    local seconds=pokerCooldown(p.account)
    local phase=seconds>0 and string.format('Cooldown %02d:%02d',math.floor(seconds/60),seconds%60)
      or (p.sittingOut and 'Sitting out' or (g and displayStreet() or 'Lobby'))
    local n=tableNumber(p.client)
    local payload={type='view',seat=n,monitor=n and state.links[n].monitor,name=playerName(p),stack=p.stack,phase=phase,board=visibleBoard(),turn=false}
    if g then
      for i,mapping in ipairs(g.seatMap) do if mapping==si then
        local gp=g.players[i]; if not deal then payload.cards=gp.cards end; payload.stack=visibleStack(gp,i); payload.turn=not busy() and g.turn==i; payload.turnToken=tostring(state.seq)..':'..i; payload.bet=gp.bet; payload.call=math.max(0,g.current-gp.bet); payload.minRaise=g.current+g.minRaise; payload.current=g.current; payload.folded=gp.folded
        if finished() then payload.results=g.results end
      end end
    end
    rednet.send(p.client,payload,PROTO)
  end
end
local function redraw(sendPlayers,renderTable)
  while true do
    local ok,err=pcall(function()
      if renderTable~=false then drawTable(); tableCanvas.flush() end
      drawInput(); inputCanvas.flush()
    end)
    if ok then break end
    if not tostring(err):find('POKER_MONITOR_UNAVAILABLE:',1,true) then error(err,0) end
    print('Monitor unavailable. Waiting for the wired network...')
    while true do
      local retry=os.startTimer(1)
      repeat local _,id=adminGuard.pullEvent('timer') until id==retry
      local ready,reason=pcall(setupHardware)
      if ready and not reason then break end
    end
    -- Waiting may consume timer events; resume all active clocks without replaying actions.
    if limitTimer then limitTimer=os.startTimer(1) end
    if autoStart then autoStart.timer=os.startTimer(1) end
    if reveal and reveal.timer and not flip then reveal.timer=os.startTimer(2) end
    if flip then flip.timer=os.startTimer(felt and 0.05 or 0.15) end
    if deal then deal.timer=os.startTimer(0.05) end
    if show then show.timer=os.startTimer(0.05) end
    pointTimer=nil
    renderTable=true -- both newly attached buffers need a complete repaint
  end
  if sendPlayers then sendViews() end
end
local function settle()
  if g and g.street=='Ende' and not g.settled then
    for i,si in ipairs(g.seatMap) do
      local p=state.players[si]
      p.stack=g.players[i].stack
      local entry=state.roundLimits[tostring(p.account)]
      if entry and entry.count>=30 then entry.deadline=os.epoch('utc')+900000 end
    end
    state.buttonAccount=state.players[g.seatMap[g.button]].account
    state.buttonIndex=g.seatMap[g.button]
    state.buttonSeat=tableNumber(state.players[state.buttonIndex].client)
    g.settled=true
  end
  state.game=g; save()
end
local function motion(ms)
  return {start=now(),duration=ms,u=0,timer=os.startTimer(0.05)}
end
local function tick(a)
  local u=math.max(a.u,math.min(1,(now()-a.start)/a.duration))
  a.u=math.min(a.u+0.24,u)
  if a.u>=1 then return true end
  a.timer=os.startTimer(0.05)
end
local function beginFlip(before,after)
  if after<=before then return end
  flip=felt and motion(670) or {timer=os.startTimer(0.15)}
  flip.current,flip.last,flip.frame=before+1,after,1
end
local function dealStep(step)
  local n=#g.players
  local i=(g.button+step-1)%n+1
  deal=motion(330)
  deal.step=step; deal.index=step<=n and 1 or 2
  deal.seat=tableNumber(state.players[g.seatMap[i]].client)
end
local function beginShowdown()
  if felt and g.street=='Ende' and liveCount()>1 then show=motion(870) end
end
local function beginReveal(before)
  if g.street~='Ende' or #g.board<=before then return end
  local steps={} for _,n in ipairs({3,4,5}) do if n>before and n<=#g.board then steps[#steps+1]=n end end
  if #steps>0 then reveal={steps=steps,index=1}; beginFlip(before,steps[1]) end
end
local function startHand()
  if busy() then reset('Dealing cards'); return end
  if g and g.street~='Ende' then reset('Hand in progress'); return end
  local seats=active(); if #seats<2 then reset('Need 2 players with chips'); return end
  if #seats>SEATS then reset('Maximum 6 players'); return end
  local button=nextButton(seats)
  local ps={} for _,si in ipairs(seats) do ps[#ps+1]={name=playerName(state.players[si]),stack=state.players[si].stack} end
  for _,si in ipairs(seats) do
    local account=state.players[si].account
    local count,deadline,seconds=pokerStatus(account)
    assert(seconds==0,'Player is on cooldown')
    if count==0 then deadline=os.epoch('utc')+3600000 end
    count=count+1
    if count>=30 then deadline=os.epoch('utc')+900000 end
    state.roundLimits[tostring(account)]={count=count,deadline=deadline}
  end
  g=E.new(ps,button,CFG.smallBlind,CFG.bigBlind,nil,state.jokerEnabled); g.seatMap=seats
  settle()
  previousTurn,focus=nil,nil
  if felt then dealStep(1) else beginReveal(0) end
  reset(busy() and 'Dealing cards' or (g.street=='Ende' and 'Hand finished' or 'Hand started'))
end
local function authenticate(pin)
  local ok,res=request('bal',screen.account,nil,pin,{})
  if not ok then reset('PIN/Bank: '..tostring(res)); return end
  local index
  for i,p in ipairs(state.players) do if p.account==screen.account then index=i end end
  local parkedIndex
  for i,p in ipairs(state.parked) do if p.account==screen.account then parkedIndex=i end end
  assert(not (index and parkedIndex),'Account exists in both table and saved balances')
  if screen.intent=='parked' and not parkedIndex then reset('No saved balance'); return end
  if parkedIndex then
    if g and g.street~='Ende' then reset('Cash out after hand'); return end
    local old=state.parked[parkedIndex]
    if old.stack==0 then table.remove(state.parked,parkedIndex); save(); reset('Saved balance is empty'); return end
    local worked,why=request('dep',old.account,old.stack,pin,{index=parkedIndex,parked=true})
    if worked then state.game=nil; g=nil; save(); reset('Saved chips paid out') else reset('Bank: '..tostring(why)) end
    return
  end
  if index then
    if g and g.street~='Ende' then reset('Cash out after hand'); return end
    local p=state.players[index]
    if p.stack==0 then removePlayer(index); state.game=nil; g=nil; save(); notifyLeft(p); reset('Player logged out'); return end
    local worked,why=request('dep',p.account,p.stack,pin,{index=index})
    if worked then state.game=nil; g=nil; save(); notifyLeft(p); reset('Cash out complete') else reset('Bank: '..tostring(why)) end
  else
    if screen.intent=='leave' then reset(iw<23 and 'Not registered' or 'Account not registered'); return end
    if g and g.street~='Ende' then reset('Register after hand'); return end
    if #state.players>=SEATS then reset('Table is full'); return end
    screen.mode='table'; screen.value=''; screen.pin=pin; screen.balance=tonumber(res)
  end
end
local function confirm()
  local v=screen.value; screen.value=''
  if screen.mode=='pin' then if #v==0 then screen.message='Enter PIN' else authenticate(v) end
  elseif screen.mode=='buyin' then
    local n=tonumber(v)
    if not n or n%1~=0 or n<CFG.bigBlind or (screen.balance and n>screen.balance) then screen.message='Check amount (min BB)'; return end
    local ok,res=request('wit',screen.account,n,screen.pin,{client=screen.client,name='Table '..screen.tableNumber})
    if ok then state.game=nil; g=nil; save(); reset('Player registered') else reset('Bank: '..tostring(res)) end
  end
end
local function inputTouch(x,y)
  if screen.mode=='pair' then pairTouch(x,y); return end
  if g and (g.street~='Ende' or busy()) then return end
  if screen.mode=='idle' then
    local cashRow,startRow=inputButtons()
    local left,right,width=menuColumns()
    local isLeft=x>=left and x<left+width
    local isRight=x>=right and x<right+width
    if y==jokerRow(false) and x>=2 and x<=math.min(18,iw-1) then
      if busy() or (g and g.street~='Ende') then reset('Change joker after hand')
      else state.jokerEnabled=not state.jokerEnabled; save(); reset(state.jokerEnabled and 'Joker enabled' or 'Joker disabled') end
      return
    end
    if y==startRow and isLeft then startHand(); return end
    if y==startRow and isRight then
      if busy() or (g and g.street~='Ende') then reset('Wait until hand ends')
      else screen={mode='reset_confirm',value='',intent='logout'} end
      return
    end
    if (y==cashRow or y==cashRow+1) and (isLeft or isRight) then
      if busy() or (g and g.street~='Ende') then reset(y==cashRow and 'Cash out after hand' or 'Wait until hand ends'); return end
      if y==cashRow then screen={mode='leave_wait',value='',intent=isRight and 'parked' or 'leave'}
      elseif isLeft then screen={mode='pause',value=''}
      else screen={mode='reset_confirm',value=''} end
    end
    return
  end
  if screen.mode=='reset_confirm' then
    local row=inputButtons()
    local left,right,width=menuColumns()
    if y==row and x>=right and x<right+width then reset('Cancelled'); return end
    if y==row and x>=left and x<left+width then
      -- No bank transaction occurs: retain each account's chips until it authenticates.
      local seen={}
      for _,p in ipairs(state.parked) do assert(not seen[p.account],'Duplicate saved balance'); seen[p.account]=true end
      for _,p in ipairs(state.players) do assert(not seen[p.account],'Account already has saved balance'); seen[p.account]=true end
      local previous=state.players
      for _,p in ipairs(previous) do if p.stack>0 then state.parked[#state.parked+1]={account=p.account,stack=p.stack,seat=tableNumber(p.client)} end end
      state.players={}; state.game=nil; g=nil; state.buttonAccount=nil; state.buttonIndex=nil; state.buttonSeat=nil
      save()
      for _,p in ipairs(previous) do notifyLeft(p) end
      reset('Seats free; chips saved')
    end
    return
  end
  if screen.mode=='leave_wait' then
    if y==1 and x>=iw-7 then reset('Cancelled'); return end
    local pages=math.max(1,math.ceil(#state.parked/3))
    if y==8 and pages>1 then
      if x>=2 and x<=6 then screen.page=math.max(1,(screen.page or 1)-1)
      elseif x>=8 and x<=12 then screen.page=math.min(pages,(screen.page or 1)+1) end
    end
    return
  end
  if screen.mode=='pause' then
    if y==1 and x>=iw-7 then reset('Cancelled'); return end
    for n=1,SEATS do
      local bx,by,width=tableChoice(n)
      if y==by and x>=bx and x<bx+width then
        for _,p in ipairs(state.players) do if p.client==PLAYER_COMPUTERS[n] then
          p.sittingOut=not p.sittingOut; save(); reset(p.sittingOut and 'Player sitting out' or 'Player active'); return
        end end
        screen.message='Seat is empty'; return
      end
    end
    return
  end
  if screen.mode=='pin' or screen.mode=='buyin' then
    if y==1 and x>=iw-5 then reset('Cancelled'); return end
    local x0,y0,step=keypadLayout()
    local row=(y-y0)/step; local col=math.floor((x-x0)/7)
    if row%1~=0 or row<0 or row>3 or col<0 or col>2 or (x-x0)%7>=5 then return end
    local keys={'1','2','3','4','5','6','7','8','9','<','0','OK'}; local k=keys[row*3+col+1]
    local limit=screen.mode=='pin' and 5 or 12
    if k=='OK' then confirm() elseif k=='<' then screen.value=screen.value:sub(1,-2) elseif #screen.value<limit then screen.value=screen.value..k end
    return
  end
  if y==1 and x>=iw-7 then reset('Cancelled'); return end
  if screen.mode=='table' then
    if y==jokerRow(true) and x>=2 and x<=math.min(18,iw-1) then
      state.jokerEnabled=not state.jokerEnabled; save(); return
    end
    for n=1,SEATS do
      local bx,by,width=tableChoice(n)
      if y==by and x>=bx and x<bx+width then
        if not PLAYER_COMPUTERS[n] then screen.message='Link Table '..n..' first'
        elseif occupied(n) then screen.message='Table '..n..' is occupied'
        else screen.client=PLAYER_COMPUTERS[n]; screen.tableNumber=n; screen.mode='buyin'; screen.value=''; screen.message=nil end
        return
      end
    end
    return
  end
end
local function run()
math.randomseed((os.epoch and os.epoch('utc') or os.time()*1000)+os.getComputerID())
syncAutoStart()
limitTimer=os.startTimer(1)
for _,link in ipairs(state.links) do if link.id then tellSeat(link.id) end end
redraw(true)
while true do
  local ev={adminGuard.pullEvent()}
  local dirty,sendPlayers,renderTable=false,false,true
  if ev[1]=='disk' and ev[2]==CFG.drive and (screen.mode=='idle' or screen.mode=='leave_wait') then
    dirty=true
    local intent=screen.mode=='leave_wait' and screen.intent or nil
    local account=disk.getID(CFG.drive); disk.eject(CFG.drive)
    if busy() or (g and g.street~='Ende') then reset('Wait until hand ends')
    elseif account then screen={mode='pin',account=account,value='',intent=intent} else reset('Invalid bank disk') end
  elseif ev[1]=='monitor_touch' and ev[2]==CFG.inputMonitor then
    local oldSeq,oldMode,oldNotice=state.seq,screen.mode,screen.notice
    inputTouch(ev[3],ev[4]); dirty=true; sendPlayers=state.seq~=oldSeq
    renderTable=sendPlayers or oldMode~=screen.mode or oldNotice~=screen.notice
  elseif ev[1]=='monitor_touch' and ev[2]==CFG.tableMonitor then
    local x,y=ev[3],ev[4]
    if screen.mode=='pair' and felt then
      local n=F.seatAt(felt,x,y)
      if n then selectLink(n); dirty=true end
    elseif screen.mode=='idle' and not busy() and (not g or finished()) then
      local startX,startWidth,startHeight,edge,startY,sideHeight=tableButtonGeometry()
      local horizontal=(y<=startHeight or y>=th-startHeight+1) and x>=startX and x<startX+startWidth
      local vertical=(x<=edge or x>=tw-edge+1) and y>=startY and y<startY+sideHeight
      if (felt and F.startHit(felt,x,y)) or (not felt and (horizontal or vertical)) then
        local oldSeq=state.seq
        startHand(); dirty=true; sendPlayers=state.seq~=oldSeq
      end
    end
  elseif ev[1]=='rednet_message' and ev[4]==PROTO and type(ev[3])=='table' then
    local sender,msg=ev[2],ev[3]
    if msg.type=='hello' then
      tellSeat(sender); sendPlayers=tableNumber(sender)~=nil
      if screen.mode=='pair' then offer() end
    elseif screen.mode=='pair' and msg.type=='link' then propose(sender,msg); dirty=true end
    if msg.type=='action' and g and g.turn and g.street~='Ende' and not busy() then
      local seat=g.turn; local p=state.players[g.seatMap[seat]]
      if p.client==sender and msg.turnToken==tostring(state.seq)..':'..seat then
        local before=#g.board
        local callAmount=math.max(0,g.current-g.players[seat].bet)
        local ok,err=E.act(g,seat,msg.action,msg.target)
        if ok then
          playAction(msg.action,callAmount)
          settle()
          beginReveal(before)
          if not reveal and #g.board>before then beginFlip(before,#g.board) end
          if not busy() then beginShowdown() end
          reset(busy() and 'Dealing cards' or (g.street=='Ende' and 'Hand finished' or 'Insert disk'))
          dirty=true; sendPlayers=true
        else rednet.send(sender,{type='error',message=err},PROTO) end
      end
    end
  elseif ev[1]=='timer' and pointTimer and ev[2]==pointTimer then
    pointTimer=nil
    dirty=turnSeat()~=nil
  elseif ev[1]=='timer' and deal and ev[2]==deal.timer then
    if tick(deal) then
      if deal.step==#g.players*2 then
        deal=nil; beginReveal(0); sendPlayers=true
        if not reveal then reset('Insert disk') end
      else dealStep(deal.step+1) end
    end
    dirty=true
  elseif ev[1]=='timer' and show and ev[2]==show.timer then
    if tick(show) then show=nil; reset('Hand finished'); sendPlayers=true end
    dirty=true
  elseif ev[1]=='timer' and flip and ev[2]==flip.timer then
    local done
    if flip.u then done=tick(flip)
    else
      flip.frame=flip.frame+1; done=flip.frame>5
      if not done then flip.timer=os.startTimer(0.15) end
    end
    if done then
      if flip.current<flip.last then beginFlip(flip.current,flip.last)
      else flip=nil; if reveal then reveal.timer=os.startTimer(2) else reset('Insert disk') end end
      sendPlayers=true
    end
    dirty=true
  elseif ev[1]=='timer' and reveal and ev[2]==reveal.timer then
    local before=reveal.steps[reveal.index]
    reveal.index=reveal.index+1
    if reveal.index>#reveal.steps then reveal=nil; beginShowdown(); reset('Hand finished')
    else beginFlip(before,reveal.steps[reveal.index]) end
    dirty=true; sendPlayers=true
  elseif ev[1]=='timer' and ev[2]==limitTimer then
    limitTimer=os.startTimer(1); dirty=true; sendPlayers=true
    if screen.mode=='pair' then offer() end
  elseif ev[1]=='timer' and autoStart and ev[2]==autoStart.timer then
    autoStart.remaining=autoStart.remaining-1
    if autoStart.remaining<=0 then
      autoStart=nil
      local oldSeq=state.seq
      startHand(); sendPlayers=state.seq~=oldSeq
    else autoStart.timer=os.startTimer(1) end
    dirty=true
  end
  if syncAutoStart() then dirty=true; renderTable=true end
  if dirty then redraw(sendPlayers,renderTable) elseif sendPlayers then sendViews() end
end
end
local ok,err=pcall(run)
for key,rgb in pairs(savedPalette) do pcall(tableMon.setPaletteColor,key,rgb[1],rgb[2],rgb[3]) end
if not ok then error(err,0) end
