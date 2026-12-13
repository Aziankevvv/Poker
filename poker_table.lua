-- Einstellungen: Peripherienamen mit "peripherals" bzw. probeweise ablesen.
local CFG={bank=6829, atm='casino_1', modem='back', tableMonitor='top', inputMonitor='right', drive='left', smallBlind=5, bigBlind=10}
-- Tischnummer 1 bis 4 -> Computer-ID des jeweiligen Spielercomputers.
local PLAYER_COMPUTERS={6841,6842,6843,6844}
local E=require('poker_engine')
local D=require('poker_draw')
local tableMon=assert(peripheral.wrap(CFG.tableMonitor),'Tischmonitor nicht gefunden')
local input=assert(peripheral.wrap(CFG.inputMonitor),'Eingabemonitor nicht gefunden')
assert(peripheral.getType(CFG.tableMonitor)=='monitor' and peripheral.getType(CFG.inputMonitor)=='monitor','Zwei Monitore erforderlich')
assert(CFG.tableMonitor~=CFG.inputMonitor,'Monitore muessen verschieden sein')
assert(peripheral.getType(CFG.drive)=='drive','Diskettenlaufwerk nicht gefunden')
assert(peripheral.getType(CFG.modem)=='modem','Modem nicht gefunden')
rednet.open(CFG.modem)
tableMon.setTextScale(0.5); input.setTextScale(0.5)
local tw,th=tableMon.getSize(); local iw,ih=input.getSize()
assert(tw>=39 and th>=19,'Tischmonitor mindestens 39 x 19 Zeichen bei Textskalierung 0.5 erforderlich')
assert(iw>=24 and ih>=16,'Eingabemonitor mindestens 24 x 16 Zeichen bei Textskalierung 0.5 erforderlich')
-- Use larger text for the PIN when the monitor can still fit the keypad.
input.setTextScale(1)
local pinW,pinH=input.getSize()
local pinScale=(pinW>=19 and pinH>=9) and 1 or 0.5
input.setTextScale(0.5)
local inputScale=0.5
local STATE='poker_state_'
local function readSlot(n)
  if not fs.exists(STATE..n) then return nil end
  local f=fs.open(STATE..n,'r'); if not f then return nil end
  local str=f.readAll(); f.close(); local ok,t=pcall(textutils.unserialize,str)
  if ok and type(t)=='table' and type(t.seq)=='number' and type(t.players)=='table' then return t end
end
local a,b=readSlot(0),readSlot(1)
if not a and not b and (fs.exists(STATE..'0') or fs.exists(STATE..'1')) then
  error('Spielstand beschaedigt. Nicht neu beginnen; Dateien sichern und untersuchen.')
end
local state=(a and b and (a.seq>b.seq and a or b)) or a or b or {seq=0,players={},buttonAccount=nil}
local function save()
  state.seq=state.seq+1
  local f=assert(fs.open(STATE..(state.seq%2),'w'),'Spielstand kann nicht gespeichert werden')
  f.write(textutils.serialize(state)); f.close()
end
local function removePlayer(index)
  if state.buttonIndex and index<=state.buttonIndex then state.buttonIndex=state.buttonIndex-1 end
  table.remove(state.players,index)
end
local function active() local r={} for i,p in ipairs(state.players) do if p.stack>0 then r[#r+1]=i end end return r end
local function tableNumber(client)
  for i,id in ipairs(PLAYER_COMPUTERS) do if id==client then return i end end
end
local function playerName(p)
  local n=tableNumber(p.client)
  return n and ('Tisch '..n) or p.name
end
local function occupied(n)
  for _,p in ipairs(state.players) do if p.client==PLAYER_COMPUTERS[n] then return true end end
  return false
end
local function applyPending()
  local p=state.pending
  if p.kind=='wit' then state.players[#state.players+1]={account=p.account,client=p.client,stack=p.amount,name=p.name or 'S'..p.account}
  elseif p.kind=='dep' then removePlayer(p.index)
  else error('Unbekannter Buchungstyp') end
  state.game=nil; state.pending=nil; save()
end
local function request(kind,account,amount,pin,metadata)
  local msg=kind=='bal' and {'bal',account,CFG.atm,pin} or {kind,account,amount,CFG.atm,pin}
  if kind~='bal' then
    state.pending={kind=kind,account=account,amount=amount,index=metadata.index,client=metadata.client,name=metadata.name}; save()
  end
  rednet.send(CFG.bank,msg,'banking')
  local deadline=os.clock()+8
  while os.clock()<deadline do
    local sender,res=rednet.receive('banking',math.max(0,deadline-os.clock()))
    if sender==CFG.bank and type(res)=='table' and res[1]==kind..'R' and type(res[2])=='boolean' then
      if kind~='bal' then if res[2] then applyPending() else state.pending=nil; save() end end
      return res[2],res[3]
    end
    if not sender then break end
  end
  if kind~='bal' then error('BANKANTWORT UNKLAR. NICHT WIEDERHOLEN. Siehe README Wiederherstellung.') end
  return false,'Bank nicht erreichbar'
end
if state.pending then error('OFFENE BANKBUCHUNG. NICHT WIEDERHOLEN. Siehe README Wiederherstellung.') end
local g=state.game
local screen={mode='idle',value='',notice='Diskette einlegen'}
local function reset(notice) screen={mode='idle',value='',notice=notice or 'Diskette einlegen'} end
local function text(x,y,s,fg,bg) D.text(input,x,y,s,fg or colors.white,bg or colors.black) end
local function pinKeyLayout()
  local step=ih>=16 and 2 or 1
  return math.floor((iw-19)/2)+1, math.max(4,math.floor((ih-(3*step+1))/2)+1), step
end
local function drawInput()
  D.clear(input,colors.black)
  if screen.mode=='pin' then
    text(2,1,'PIN EINGEBEN',colors.yellow)
    D.button(input,iw-5,1,6,'X',colors.red)
    local masked=string.rep('*',#screen.value)
    text(math.max(1,math.floor((iw-#masked)/2)+1),2,masked,colors.yellow)
    if screen.message then text(2,3,screen.message,colors.red) end
    local x0,y0,step=pinKeyLayout()
    local digits={'1','2','3','4','5','6','7','8','9','<','0','OK'}
    for i,v in ipairs(digits) do D.button(input,x0+((i-1)%3)*7,y0+math.floor((i-1)/3)*step,5,v,v=='OK' and colors.green or colors.gray) end
    return
  end
  text(2,1,'TEXAS HOLD EM',colors.yellow)
  if screen.mode=='idle' then
    text(2,3,screen.notice,colors.lightGray)
    text(2,5,'Diskette: Anmelden / Auszahlen')
    text(2,7,'Angemeldet: '..#state.players..' / 4')
    D.button(input,2,ih-2,math.min(18,iw-2),'HAND STARTEN',colors.green)
    return
  end
  if screen.mode=='table' then
    text(2,3,'Tisch auswaehlen:',colors.yellow)
    if screen.message then text(2,5,screen.message,colors.red) end
    for n=1,4 do
      local x=2+((n-1)%2)*11; local y=7+math.floor((n-1)/2)*2
      D.button(input,x,y,10,'Tisch '..n,occupied(n) and colors.gray or colors.green)
    end
    text(2,11,'Grau = belegt',colors.lightGray)
    D.button(input,iw-7,1,7,'ABBR',colors.red)
    return
  end
  local labels={buyin='Buy-in Tisch '..tostring(screen.tableNumber or '')}
  text(2,3,labels[screen.mode] or 'Eingabe')
  text(2,4,screen.mode=='pin' and string.rep('*',#screen.value) or screen.value,colors.yellow)
  if screen.message then text(2,6,screen.message,colors.red) end
  local labels2={'1','2','3','4','5','6','7','8','9','<','0','OK'}
  for i,v in ipairs(labels2) do local x=2+((i-1)%3)*7; local y=ih-8+math.floor((i-1)/3)*2; D.button(input,x,y,5,v,v=='OK' and colors.green or colors.gray) end
  D.button(input,iw-7,1,7,'ABBR',colors.red)
end
local function totalPot() local n=0 if g then for _,p in ipairs(g.players) do n=n+p.total end end return n end
local function drawTable()
  D.clear(tableMon,colors.green)
  D.text(tableMon,2,1,'TEXAS HOLD EM  |  '..(g and g.street or 'WARTEN'),colors.yellow,colors.green)
  if g then
    D.text(tableMon,2,3,'Pot: '..totalPot()..'   Blinds: '..CFG.smallBlind..'/'..CFG.bigBlind,colors.white,colors.green)
    local x=math.floor((tw-39)/2)+1
    for i=1,5 do D.card(tableMon,x+(i-1)*8,5,g.board[i]) end
    for i,p in ipairs(g.players) do
      local flag=(i==g.button and 'D ' or '')..(p.folded and 'FOLD' or (p.stack==0 and 'ALL-IN' or ''))
      local marker=g.turn==i and '>' or ' '
      local revealed=''
      if g.street=='Ende' and not p.folded then
        local live=0 for _,v in ipairs(g.players) do if not v.folded then live=live+1 end end
        if live>1 then
          local function short(c)
            local r=({[14]='A',[13]='K',[12]='Q',[11]='J'})[c.rank] or tostring(c.rank)
            return r..string.char(c.suit+2)
          end
          revealed=' '..short(p.cards[1])..' '..short(p.cards[2])
        end
      end
      local si=g.seatMap and g.seatMap[i]
      local name=si and state.players[si] and playerName(state.players[si]) or p.name
      D.text(tableMon,2,12+i,marker..name..' $'..p.stack..' E:'..p.bet..' '..flag..revealed,colors.white,colors.green)
    end
    if g.street=='Ende' then
      local lines={} for _,r in ipairs(g.results) do local si=g.seatMap and g.seatMap[r.player]; local p=si and state.players[si]; lines[#lines+1]=(p and playerName(p) or g.players[r.player].name)..' +'..r.amount end
      D.text(tableMon,2,th,table.concat(lines,'  '),colors.yellow,colors.green)
    end
  else
    D.text(tableMon,2,4,'2 bis 4 Spieler anmelden',colors.white,colors.green)
    for i,p in ipairs(state.players) do D.text(tableMon,2,5+i,playerName(p)..'   Chips '..p.stack,colors.white,colors.green) end
  end
end
local PROTO='texas-poker-v1'
local function sendViews()
  for si,p in ipairs(state.players) do
    local payload={type='view',name=playerName(p),stack=p.stack,phase=g and g.street or 'Lobby',board=g and g.board or {},turn=false}
    if g then
      for i,mapping in ipairs(g.seatMap) do if mapping==si then
        local gp=g.players[i]; payload.cards=gp.cards; payload.stack=gp.stack; payload.turn=g.turn==i; payload.turnToken=tostring(state.seq)..':'..i; payload.bet=gp.bet; payload.call=math.max(0,g.current-gp.bet); payload.minRaise=g.current+g.minRaise; payload.current=g.current; payload.folded=gp.folded
        if g.street=='Ende' then payload.results=g.results end
      end end
    end
    rednet.send(p.client,payload,PROTO)
  end
end
local function redraw()
  local desired=screen.mode=='pin' and pinScale or 0.5
  if inputScale~=desired then input.setTextScale(desired); inputScale=desired; iw,ih=input.getSize() end
  drawTable(); drawInput(); sendViews()
end
local function settle()
  if g and g.street=='Ende' and not g.settled then
    for i,si in ipairs(g.seatMap) do state.players[si].stack=g.players[i].stack end
    state.buttonAccount=state.players[g.seatMap[g.button]].account
    state.buttonIndex=g.seatMap[g.button]
    g.settled=true
  end
  state.game=g; save()
end
local function startHand()
  if g and g.street~='Ende' then reset('Hand laeuft bereits'); return end
  local seats=active(); if #seats<2 then reset('Mindestens 2 Spieler mit Chips'); return end
  if #seats>4 then reset('Maximal 4 Spieler mit Chips'); return end
  local button=1
  if state.buttonAccount then
    local prev
    for i,si in ipairs(seats) do if state.players[si].account==state.buttonAccount then prev=i end end
    if prev then button=prev%#seats+1 else
      -- Continue clockwise after the previous seat if that player busted.
      local old=state.buttonIndex or 0
      for i,si in ipairs(seats) do if si>old then button=i; break end end
    end
  end
  local ps={} for _,si in ipairs(seats) do ps[#ps+1]={name=playerName(state.players[si]),stack=state.players[si].stack} end
  g=E.new(ps,button,CFG.smallBlind,CFG.bigBlind); g.seatMap=seats
  settle(); reset('Hand gestartet')
end
local function authenticate(pin)
  local ok,res=request('bal',screen.account,nil,pin,{})
  if not ok then reset('PIN/Bank: '..tostring(res)); return end
  local index
  for i,p in ipairs(state.players) do if p.account==screen.account then index=i end end
  if index then
    if g and g.street~='Ende' then reset('Auszahlung erst nach der Hand'); return end
    local p=state.players[index]
    if p.stack==0 then removePlayer(index); state.game=nil; g=nil; save(); reset('Spieler abgemeldet'); return end
    local worked,why=request('dep',p.account,p.stack,pin,{index=index})
    if worked then state.game=nil; g=nil; save(); reset('Auszahlung erfolgt') else reset('Bank: '..tostring(why)) end
  else
    if g and g.street~='Ende' then reset('Anmeldung erst nach der Hand'); return end
    if #state.players>=4 then reset('Tisch ist voll'); return end
    screen.mode='table'; screen.value=''; screen.pin=pin; screen.balance=tonumber(res)
  end
end
local function confirm()
  local v=screen.value; screen.value=''
  if screen.mode=='pin' then if #v==0 then screen.message='PIN fehlt' else authenticate(v) end
  elseif screen.mode=='buyin' then
    local n=tonumber(v)
    if not n or n%1~=0 or n<CFG.bigBlind or (screen.balance and n>screen.balance) then screen.message='Betrag pruefen (mind. BB)'; return end
    local ok,res=request('wit',screen.account,n,screen.pin,{client=screen.client,name='Tisch '..screen.tableNumber})
    if ok then state.game=nil; g=nil; save(); reset('Spieler angemeldet') else reset('Bank: '..tostring(res)) end
  end
end
local function inputTouch(x,y)
  if screen.mode=='idle' then if y==ih-2 and x>=2 and x<=19 then startHand() end; return end
  if screen.mode=='pin' then
    if y==1 and x>=iw-5 then reset('Abgebrochen'); return end
    local x0,y0,step=pinKeyLayout()
    local row=(y-y0)/step; local col=math.floor((x-x0)/7)
    if row%1~=0 or row<0 or row>3 or col<0 or col>2 or (x-x0)%7>=5 then return end
    local keys={'1','2','3','4','5','6','7','8','9','<','0','OK'}; local k=keys[row*3+col+1]
    if k=='OK' then confirm() elseif k=='<' then screen.value=screen.value:sub(1,-2) elseif #screen.value<12 then screen.value=screen.value..k end
    return
  end
  if y==1 and x>=iw-7 then reset('Abgebrochen'); return end
  if screen.mode=='table' then
    for n=1,4 do
      local bx=2+((n-1)%2)*11; local by=7+math.floor((n-1)/2)*2
      if y==by and x>=bx and x<bx+10 then
        if occupied(n) then screen.message='Tisch '..n..' ist belegt'
        else screen.client=PLAYER_COMPUTERS[n]; screen.tableNumber=n; screen.mode='buyin'; screen.value=''; screen.message=nil end
        return
      end
    end
    return
  end
  local row=(y-(ih-8))/2
  if row%1~=0 or row<0 or row>3 then return end
  local col=math.floor((x-2)/7); if col<0 or col>2 or (x-2)%7>=5 then return end
  local keys={'1','2','3','4','5','6','7','8','9','<','0','OK'}; local k=keys[row*3+col+1]
  if k=='OK' then confirm() elseif k=='<' then screen.value=screen.value:sub(1,-2) elseif #screen.value<12 then screen.value=screen.value..k end
end
math.randomseed((os.epoch and os.epoch('utc') or os.time()*1000)+os.getComputerID())
redraw()
while true do
  local ev={os.pullEvent()}
  if ev[1]=='disk' and ev[2]==CFG.drive and screen.mode=='idle' then
    local account=disk.getID(CFG.drive); disk.eject(CFG.drive)
    if g and g.street~='Ende' then reset('Bitte Ende der Hand abwarten')
    elseif account then screen={mode='pin',account=account,value=''} else reset('Keine gueltige Bankdiskette') end
  elseif ev[1]=='monitor_touch' and ev[2]==CFG.inputMonitor then inputTouch(ev[3],ev[4])
  elseif ev[1]=='rednet_message' and ev[4]==PROTO and type(ev[3])=='table' then
    local sender,msg=ev[2],ev[3]
    if msg.type=='action' and g and g.turn and g.street~='Ende' then
      local seat=g.turn; local p=state.players[g.seatMap[seat]]
      if p.client==sender and msg.turnToken==tostring(state.seq)..':'..seat then
        local ok,err=E.act(g,seat,msg.action,msg.target)
        if ok then settle() else rednet.send(sender,{type='error',message=err},PROTO) end
      end
    end
  end
  redraw()
end
