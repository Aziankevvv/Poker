-- Einstellungen: Peripherienamen mit "peripherals" bzw. probeweise ablesen.
-- POKER_RELEASE=20261215-5
local CFG={bank=6829, atm='casino_1', modem='back', tableMonitor='top', inputMonitor='monitor_236', drive='drive_80', smallBlind=5, bigBlind=10}
-- Zweites Modem fuer das Netzwerk der Spielercomputer.
local PLAYER_MODEM='bottom'
-- Tischnummer 1 bis 4 -> Computer-ID des jeweiligen Spielercomputers.
local PLAYER_COMPUTERS={6841,6842,6843,6844}
local E=require('poker_engine')
local D=require('poker_draw')
local tableMon=assert(peripheral.wrap(CFG.tableMonitor),'Tischmonitor nicht gefunden')
local input=assert(peripheral.wrap(CFG.inputMonitor),'Eingabemonitor nicht gefunden')
assert(peripheral.getType(CFG.tableMonitor)=='monitor' and peripheral.getType(CFG.inputMonitor)=='monitor','Zwei Monitore erforderlich')
assert(CFG.tableMonitor~=CFG.inputMonitor,'Monitore muessen verschieden sein')
assert(peripheral.getType(CFG.drive)=='drive','Diskettenlaufwerk nicht gefunden')
local function isModem(name)
  if peripheral.hasType then return peripheral.hasType(name,'modem') end
  return peripheral.getType(name)=='modem'
end
assert(isModem(CFG.modem),'Bank-Modem nicht gefunden')
assert(isModem(PLAYER_MODEM),'Spieler-Modem nicht gefunden')
rednet.open(CFG.modem)
if PLAYER_MODEM~=CFG.modem then rednet.open(PLAYER_MODEM) end
-- Reserve space around the board for all four seats when possible.
tableMon.setTextScale(0.5)
local tw,th=tableMon.getSize()
local wideTable=tw>=90 and th>=33
if not wideTable then
  tableMon.setTextScale(1); tw,th=tableMon.getSize()
  if tw<39 or th<19 then tableMon.setTextScale(0.5); tw,th=tableMon.getSize() end
end
input.setTextScale(0.5)
local iw,ih=input.getSize()
assert(tw>=39 and th>=19,'Tischmonitor mindestens 39 x 19 Zeichen bei Textskalierung 0.5 erforderlich')
assert(iw>=24 and ih>=16,'Eingabemonitor mindestens 24 x 16 Zeichen bei Textskalierung 0.5 erforderlich')
-- Keep one text scale for every input screen: switching scales clears a monitor.
input.setTextScale(1)
local pinW,pinH=input.getSize()
if pinW>=19 and pinH>=9 then iw,ih=pinW,pinH
else input.setTextScale(0.5); iw,ih=input.getSize() end
local tableCanvas,inputCanvas=D.buffer(tableMon),D.buffer(input)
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
state.parked=state.parked or {}
local function save()
  state.seq=state.seq+1
  local f=assert(fs.open(STATE..(state.seq%2),'w'),'Spielstand kann nicht gespeichert werden')
  f.write(textutils.serialize(state)); f.close()
end
local function removePlayer(index)
  if state.buttonIndex and index<=state.buttonIndex then state.buttonIndex=state.buttonIndex-1 end
  table.remove(state.players,index)
end
local function active() local r={} for i,p in ipairs(state.players) do if p.stack>0 and not p.sittingOut then r[#r+1]=i end end return r end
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
  elseif p.kind=='dep' then
    if p.parked then
      local old=assert(state.parked[p.index],'Altes Guthaben nicht gefunden')
      assert(old.account==p.account and old.stack==p.amount,'Altes Guthaben stimmt nicht')
      table.remove(state.parked,p.index)
    else removePlayer(p.index) end
  else error('Unbekannter Buchungstyp') end
  state.game=nil; state.pending=nil; save()
end
local function request(kind,account,amount,pin,metadata)
  local msg=kind=='bal' and {'bal',account,CFG.atm,pin} or {kind,account,amount,CFG.atm,pin}
  if kind~='bal' then
    state.pending={kind=kind,account=account,amount=amount,index=metadata.index,client=metadata.client,name=metadata.name,parked=metadata.parked}; save()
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
local reveal=nil
local flip=nil
local function displayStreet()
  if not reveal then return g and g.street or 'WARTEN' end
  return ({[3]='Flop',[4]='Turn',[5]='River'})[reveal.steps[reveal.index]]
end
local function visibleBoard()
  if not g then return {} end
  local count=reveal and reveal.steps[reveal.index] or #g.board
  if flip then count=math.min(count,flip.current-1+(flip.frame>=4 and 1 or 0)) end
  local cards={} for i=1,count do cards[i]=g.board[i] end
  return cards
end
local function visibleStack(p,i)
  local value=p.stack
  if reveal then for _,r in ipairs(g.results) do if r.player==i then value=value-r.amount end end end
  return value
end
local screen={mode='idle',value='',notice='Diskette einlegen'}
local autoStart=nil
local AUTO_DELAY=15
local function reset(notice) screen={mode='idle',value='',notice=notice or 'Diskette einlegen'} end
local function syncAutoStart()
  local ready=screen.mode=='idle' and not reveal and not flip and (not g or g.street=='Ende') and #active()>=2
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
  return 2+((n-1)%2)*(width+1),firstY+math.floor((n-1)/2)*2,width
end
local function jokerRow(inSelection)
  if inSelection then return ih>=16 and 12 or 7 end
  return ih>=16 and 9 or 5
end
local function jokerButton()
  local width=math.min(17,iw-2)
  D.button(inputCanvas,2,jokerRow(screen.mode=='table'),width,state.jokerEnabled and 'JOKER: EIN' or 'JOKER: AUS',state.jokerEnabled and colors.orange or colors.gray)
end
local function drawInput()
  D.clear(inputCanvas,colors.black)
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
    if autoStart then text(2,2,'Naechste Hand: '..autoStart.remaining..'s',colors.yellow) end
    text(2,3,screen.notice,colors.lightGray)
    jokerButton()
    text(2,ih>=16 and 7 or 4,'Angemeldet: '..#state.players..' / 4')
    local cashRow,startRow=inputButtons()
    local left,right,width=menuColumns()
    D.button(inputCanvas,left,cashRow,width,width<11 and 'AUSZAHL' or 'AUSZAHLEN',colors.blue)
    D.button(inputCanvas,right,cashRow,width,width<11 and 'ALT-GUT' or 'ALTE CHIPS',colors.blue)
    D.button(inputCanvas,left,cashRow+1,width,width<11 and 'PAUSE' or 'AUSSETZEN',colors.gray)
    D.button(inputCanvas,right,cashRow+1,width,'RESET',colors.red)
    D.button(inputCanvas,left,startRow,width,'START',colors.green)
    D.button(inputCanvas,right,startRow,width,width<11 and 'ALLE' or 'ALLE RAUS',colors.red)
    return
  end
  if screen.mode=='leave_wait' then
    if #state.parked>0 then
      local pages=math.ceil(#state.parked/3)
      local page=math.max(1,math.min(screen.page or 1,pages))
      text(2,2,'Offen: '..#state.parked..'  S'..page..'/'..pages,colors.yellow)
      for i=1,3 do
        local p=state.parked[(page-1)*3+i]
        if p then text(2,i+2,(p.seat and ('Tisch '..p.seat) or 'Karte')..' #'..tostring(p.account),colors.white) end
      end
      text(2,6,'Diskette einlegen')
      text(2,7,'Dann PIN eingeben')
      if pages>1 then
        D.button(inputCanvas,2,8,5,'<',colors.gray)
        D.button(inputCanvas,8,8,5,'>',colors.gray)
      end
    else
      text(2,3,screen.intent=='parked' and 'ALTE CHIPS AUSZAHLEN' or 'AUSZAHLEN / VERLASSEN',colors.yellow)
      text(2,5,'Bankdiskette einlegen')
      text(2,7,'Dann PIN eingeben')
      text(2,9,'Chips gehen aufs Konto',colors.lightGray)
    end
    D.button(inputCanvas,iw-7,1,7,'ABBR',colors.red)
    return
  end
  if screen.mode=='reset_confirm' then
    text(2,3,screen.intent=='logout' and 'ALLE ABMELDEN?' or 'ALLE PLAETZE FREIGEBEN?',colors.yellow)
    text(2,4,'Chips bleiben gespeichert',colors.white)
    local left,right,width=menuColumns()
    local cashRow=inputButtons()
    D.button(inputCanvas,left,cashRow,width,'RESET JA',colors.red)
    D.button(inputCanvas,right,cashRow,width,'ABBR',colors.gray)
    return
  end
  if screen.mode=='pause' then
    text(2,3,'Tisch aussetzen / aktiv:',colors.yellow)
    for n=1,4 do
      local x,y,width=tableChoice(n)
      local person
      for _,p in ipairs(state.players) do if p.client==PLAYER_COMPUTERS[n] then person=p end end
      D.button(inputCanvas,x,y,width,'Tisch '..n,not person and colors.gray or (person.sittingOut and colors.orange or colors.green))
    end
    D.button(inputCanvas,iw-7,1,7,'ABBR',colors.red)
    return
  end
  if screen.mode=='table' then
    text(2,3,'Tisch auswaehlen:',colors.yellow)
    if screen.message then text(2,ih>=16 and 5 or 8,screen.message,colors.red) end
    for n=1,4 do
      local x,y,width=tableChoice(n)
      D.button(inputCanvas,x,y,width,'Tisch '..n,occupied(n) and colors.gray or colors.green)
    end
    jokerButton()
    if ih>=16 then text(2,11,'Grau = belegt',colors.lightGray)
    elseif not screen.message then text(2,8,'Grau = belegt',colors.lightGray) end
    D.button(inputCanvas,iw-7,1,7,'ABBR',colors.red)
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
  if seat==1 or seat==3 then
    -- Place the label between the seat's cards and the community cards.
    local width=tw-12
    local x=math.floor((tw-width)/2)+1
    local middleY=seat==3 and 11 or th-11
    local rotation=seat==3 and 180 or 0
    local maxLength=math.floor((width*2+1)/4)
    local prefix=turn and '>' or ''
    local label=prefix..'TISCH '..seat..' $'..stackText
    if #label>maxLength then label=prefix..'T'..seat..' $'..stackText end
    local winnings=win>0 and (' +'..string.format('%.0f',win)) or ''
    for _,extra in ipairs({flag or '',winnings}) do
      if extra~='' and #label+#extra<=maxLength then label=label..extra end
    end
    D.rotatedText(m,x,middleY,width,2,label,rotation,turn and colors.yellow or colors.white,colors.green)
    return
  end
  local x,y,w,h,rotation
  if seat==2 then x,y,w,h,rotation=tw-5,4,3,th-6,270
  else x,y,w,h,rotation=4,4,3,th-6,90 end
  local pixelsAvailable=(rotation==90 or rotation==270) and h*3 or w*2
  local maxLength=math.floor((pixelsAvailable+1)/4)
  local prefix=turn and '>' or ''
  local label=prefix..'TISCH '..seat..' $'..stackText
  if #label>maxLength then label=prefix..'T'..seat..' $'..stackText end
  for _,extra in ipairs({flag or '',win>0 and (' +'..string.format('%.0f',win)) or ''}) do
    if extra~='' and #label+#extra<=maxLength then label=label..extra end
  end
  D.rotatedText(m,x,y,w,h,label,rotation,turn and colors.yellow or colors.white,colors.green)
end
local function tableBackground(m)
  D.clear(m,colors.green)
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
local function drawTable()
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
        local cx=math.floor((tw-13)/2)+1
        local sideY=math.floor((th-9)/2)+1
        local cardX,cardY,rotation
        if seat==1 then cardX,cardY,rotation=cx,th-9,0
        elseif seat==2 then cardX,cardY,rotation=tw-17,sideY,270
        elseif seat==3 then cardX,cardY,rotation=cx,3,180
        else cardX,cardY,rotation=7,sideY,90 end
        for n=1,2 do
          local dx=(seat==1 or seat==3) and (n-1)*7 or 0
          local dy=(seat==2 or seat==4) and (n-1)*5 or 0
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
        D.text(tableMon,2,th-#g.players+i-2,marker..name..' $'..stack..' E:'..p.bet..' '..flag..revealed..(win>0 and (' +'..win) or ''),colors.white,colors.green)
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
    D.text(tableMon,2,4,'2 bis 4 Spieler anmelden',colors.white,colors.green)
    for i,p in ipairs(state.players) do
      local seat=tableNumber(p.client)
      if wideTable and seat then seatLabel(tableMon,seat,p.stack,false,p.sittingOut and ' SIT' or '',0)
      else D.text(tableMon,2,5+i,playerName(p)..'   Chips '..p.stack,colors.white,colors.green) end
    end
  end
  if autoStart then D.text(tableMon,2,2,'Naechste Hand: '..autoStart.remaining..'s',colors.yellow,colors.green)
  elseif screen.notice and screen.notice~='Diskette einlegen' then D.text(tableMon,2,2,screen.notice,colors.lightGray,colors.green) end
  tableButtons(tableMon)
end
local PROTO='texas-poker-v1'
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
  rednet.send(p.client,{type='view',name=playerName(p),phase='Abgemeldet',board={},turn=false},PROTO)
end
local function sendViews()
  for si,p in ipairs(state.players) do
    local payload={type='view',name=playerName(p),stack=p.stack,phase=p.sittingOut and 'Pausiert' or (g and displayStreet() or 'Lobby'),board=visibleBoard(),turn=false}
    if g then
      for i,mapping in ipairs(g.seatMap) do if mapping==si then
        local gp=g.players[i]; payload.cards=gp.cards; payload.stack=visibleStack(gp,i); payload.turn=not reveal and not flip and g.turn==i; payload.turnToken=tostring(state.seq)..':'..i; payload.bet=gp.bet; payload.call=math.max(0,g.current-gp.bet); payload.minRaise=g.current+g.minRaise; payload.current=g.current; payload.folded=gp.folded
        if g.street=='Ende' and not reveal then payload.results=g.results end
      end end
    end
    rednet.send(p.client,payload,PROTO)
  end
end
local function redraw(sendPlayers,renderTable)
  if renderTable~=false then drawTable(); tableCanvas.flush() end
  drawInput(); inputCanvas.flush()
  if sendPlayers then sendViews() end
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
local function beginFlip(before,after)
  if after>before then flip={current=before+1,last=after,frame=1,timer=os.startTimer(0.15)} end
end
local function beginReveal(before)
  if g.street~='Ende' or #g.board<=before then return end
  local steps={} for _,n in ipairs({3,4,5}) do if n>before and n<=#g.board then steps[#steps+1]=n end end
  if #steps>0 then reveal={steps=steps,index=1}; beginFlip(before,steps[1]) end
end
local function startHand()
  if reveal or flip then reset('Karten werden aufgedeckt'); return end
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
  g=E.new(ps,button,CFG.smallBlind,CFG.bigBlind,nil,state.jokerEnabled); g.seatMap=seats
  settle(); beginReveal(0); reset(reveal and 'Karten werden aufgedeckt' or (g.street=='Ende' and 'Hand beendet' or 'Hand gestartet'))
end
local function authenticate(pin)
  local ok,res=request('bal',screen.account,nil,pin,{})
  if not ok then reset('PIN/Bank: '..tostring(res)); return end
  local index
  for i,p in ipairs(state.players) do if p.account==screen.account then index=i end end
  local parkedIndex
  for i,p in ipairs(state.parked) do if p.account==screen.account then parkedIndex=i end end
  assert(not (index and parkedIndex),'Konto gleichzeitig am Tisch und im alten Guthaben')
  if screen.intent=='parked' and not parkedIndex then reset('Kein altes Guthaben'); return end
  if parkedIndex then
    if g and g.street~='Ende' then reset('Auszahlung erst nach der Hand'); return end
    local old=state.parked[parkedIndex]
    if old.stack==0 then table.remove(state.parked,parkedIndex); save(); reset('Altes Guthaben ist leer'); return end
    local worked,why=request('dep',old.account,old.stack,pin,{index=parkedIndex,parked=true})
    if worked then state.game=nil; g=nil; save(); reset('Alte Chips ausgezahlt') else reset('Bank: '..tostring(why)) end
    return
  end
  if index then
    if g and g.street~='Ende' then reset('Auszahlung erst nach der Hand'); return end
    local p=state.players[index]
    if p.stack==0 then removePlayer(index); state.game=nil; g=nil; save(); notifyLeft(p); reset('Spieler abgemeldet'); return end
    local worked,why=request('dep',p.account,p.stack,pin,{index=index})
    if worked then state.game=nil; g=nil; save(); notifyLeft(p); reset('Auszahlung erfolgt') else reset('Bank: '..tostring(why)) end
  else
    if screen.intent=='leave' then reset('Konto nicht angemeldet'); return end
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
  if screen.mode=='idle' then
    local cashRow,startRow=inputButtons()
    local left,right,width=menuColumns()
    local isLeft=x>=left and x<left+width
    local isRight=x>=right and x<right+width
    if y==jokerRow(false) and x>=2 and x<=math.min(18,iw-1) then
      if reveal or (g and g.street~='Ende') then reset('Joker erst nach der Hand')
      else state.jokerEnabled=not state.jokerEnabled; save(); reset(state.jokerEnabled and 'Joker eingeschaltet' or 'Joker ausgeschaltet') end
      return
    end
    if y==startRow and isLeft then startHand(); return end
    if y==startRow and isRight then
      if reveal or (g and g.street~='Ende') then reset('Bitte Ende der Hand abwarten')
      else screen={mode='reset_confirm',value='',intent='logout'} end
      return
    end
    if (y==cashRow or y==cashRow+1) and (isLeft or isRight) then
      if reveal or (g and g.street~='Ende') then reset(y==cashRow and 'Auszahlung erst nach der Hand' or 'Bitte Ende der Hand abwarten'); return end
      if y==cashRow then screen={mode='leave_wait',value='',intent=isRight and 'parked' or 'leave'}
      elseif isLeft then screen={mode='pause',value=''}
      else screen={mode='reset_confirm',value=''} end
    end
    return
  end
  if screen.mode=='reset_confirm' then
    local row=inputButtons()
    local left,right,width=menuColumns()
    if y==row and x>=right and x<right+width then reset('Abgebrochen'); return end
    if y==row and x>=left and x<left+width then
      -- No bank transaction occurs: retain each account's chips until it authenticates.
      local seen={}
      for _,p in ipairs(state.parked) do assert(not seen[p.account],'Doppeltes altes Guthaben'); seen[p.account]=true end
      for _,p in ipairs(state.players) do assert(not seen[p.account],'Konto bereits im alten Guthaben'); seen[p.account]=true end
      local previous=state.players
      for _,p in ipairs(previous) do if p.stack>0 then state.parked[#state.parked+1]={account=p.account,stack=p.stack,seat=tableNumber(p.client)} end end
      state.players={}; state.game=nil; g=nil; state.buttonAccount=nil; state.buttonIndex=nil
      save()
      for _,p in ipairs(previous) do notifyLeft(p) end
      reset('Plaetze frei; Chips gesichert')
    end
    return
  end
  if screen.mode=='leave_wait' then
    if y==1 and x>=iw-7 then reset('Abgebrochen'); return end
    local pages=math.max(1,math.ceil(#state.parked/3))
    if y==8 and pages>1 then
      if x>=2 and x<=6 then screen.page=math.max(1,(screen.page or 1)-1)
      elseif x>=8 and x<=12 then screen.page=math.min(pages,(screen.page or 1)+1) end
    end
    return
  end
  if screen.mode=='pause' then
    if y==1 and x>=iw-7 then reset('Abgebrochen'); return end
    for n=1,4 do
      local bx,by,width=tableChoice(n)
      if y==by and x>=bx and x<bx+width then
        for _,p in ipairs(state.players) do if p.client==PLAYER_COMPUTERS[n] then
          p.sittingOut=not p.sittingOut; save(); reset(p.sittingOut and 'Tisch setzt aus' or 'Tisch spielt wieder'); return
        end end
        screen.message='Tisch ist frei'; return
      end
    end
    return
  end
  if screen.mode=='pin' or screen.mode=='buyin' then
    if y==1 and x>=iw-5 then reset('Abgebrochen'); return end
    local x0,y0,step=keypadLayout()
    local row=(y-y0)/step; local col=math.floor((x-x0)/7)
    if row%1~=0 or row<0 or row>3 or col<0 or col>2 or (x-x0)%7>=5 then return end
    local keys={'1','2','3','4','5','6','7','8','9','<','0','OK'}; local k=keys[row*3+col+1]
    local limit=screen.mode=='pin' and 5 or 12
    if k=='OK' then confirm() elseif k=='<' then screen.value=screen.value:sub(1,-2) elseif #screen.value<limit then screen.value=screen.value..k end
    return
  end
  if y==1 and x>=iw-7 then reset('Abgebrochen'); return end
  if screen.mode=='table' then
    if y==jokerRow(true) and x>=2 and x<=math.min(18,iw-1) then
      state.jokerEnabled=not state.jokerEnabled; save(); return
    end
    for n=1,4 do
      local bx,by,width=tableChoice(n)
      if y==by and x>=bx and x<bx+width then
        if occupied(n) then screen.message='Tisch '..n..' ist belegt'
        else screen.client=PLAYER_COMPUTERS[n]; screen.tableNumber=n; screen.mode='buyin'; screen.value=''; screen.message=nil end
        return
      end
    end
    return
  end
end
math.randomseed((os.epoch and os.epoch('utc') or os.time()*1000)+os.getComputerID())
syncAutoStart()
redraw(true)
while true do
  local ev={os.pullEvent()}
  local dirty,sendPlayers,renderTable=false,false,true
  if ev[1]=='disk' and ev[2]==CFG.drive and (screen.mode=='idle' or screen.mode=='leave_wait') then
    dirty=true
    local intent=screen.mode=='leave_wait' and screen.intent or nil
    local account=disk.getID(CFG.drive); disk.eject(CFG.drive)
    if reveal or (g and g.street~='Ende') then reset('Bitte Ende der Hand abwarten')
    elseif account then screen={mode='pin',account=account,value='',intent=intent} else reset('Keine gueltige Bankdiskette') end
  elseif ev[1]=='monitor_touch' and ev[2]==CFG.inputMonitor then
    local oldSeq,oldMode,oldNotice=state.seq,screen.mode,screen.notice
    inputTouch(ev[3],ev[4]); dirty=true; sendPlayers=state.seq~=oldSeq
    renderTable=sendPlayers or oldMode~=screen.mode or oldNotice~=screen.notice
  elseif ev[1]=='monitor_touch' and ev[2]==CFG.tableMonitor then
    local x,y=ev[3],ev[4]
    local startX,startWidth,startHeight,edge,startY,sideHeight=tableButtonGeometry()
    local horizontal=(y<=startHeight or y>=th-startHeight+1) and x>=startX and x<startX+startWidth
    local vertical=(x<=edge or x>=tw-edge+1) and y>=startY and y<startY+sideHeight
    if (horizontal or vertical) and screen.mode=='idle' then
      local oldSeq=state.seq
      startHand(); dirty=true; sendPlayers=state.seq~=oldSeq
    end
  elseif ev[1]=='rednet_message' and ev[4]==PROTO and type(ev[3])=='table' then
    local sender,msg=ev[2],ev[3]
    if msg.type=='hello' then sendPlayers=true end
    if msg.type=='action' and g and g.turn and g.street~='Ende' and not flip and not reveal then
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
          reset((reveal or flip) and 'Karten werden aufgedeckt' or (g.street=='Ende' and 'Hand beendet' or 'Diskette einlegen'))
          dirty=true; sendPlayers=true
        else rednet.send(sender,{type='error',message=err},PROTO) end
      end
    end
  elseif ev[1]=='timer' and flip and ev[2]==flip.timer then
    flip.frame=flip.frame+1
    if flip.frame>5 then
      if flip.current<flip.last then flip.current=flip.current+1; flip.frame=1
      else flip=nil; if reveal then reveal.timer=os.startTimer(2) else reset('Diskette einlegen') end end
    end
    if flip then flip.timer=os.startTimer(0.15) end
    dirty=true; sendPlayers=true
  elseif ev[1]=='timer' and reveal and ev[2]==reveal.timer then
    local before=reveal.steps[reveal.index]
    reveal.index=reveal.index+1
    if reveal.index>#reveal.steps then reveal=nil; reset('Hand beendet')
    else beginFlip(before,reveal.steps[reveal.index]) end
    dirty=true; sendPlayers=true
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
