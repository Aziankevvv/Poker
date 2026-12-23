-- Scrollable Texas Hold'em guide for one separate Advanced Monitor.
-- POKER_RELEASE=8x6-1
local requested=...
local function isMonitor(name)
  if peripheral.hasType then return peripheral.hasType(name,'monitor') end
  return peripheral.getType(name)=='monitor'
end
local name=requested
if name and name~='' then
  assert(isMonitor(name),'Monitor not found: '..name)
else
  local found={}
  for _,n in ipairs(peripheral.getNames()) do if isMonitor(n) then found[#found+1]=n end end
  table.sort(found)
  assert(#found>0,'No monitor found. Attach an Advanced Monitor.')
  assert(#found==1,'Multiple monitors found: '..table.concat(found,', ')..'. Run: poker_guide <monitor-name>')
  name=found[1]
end
local mon=assert(peripheral.wrap(name),'Could not open monitor: '..name)
local isColor=mon.isColor or mon.isColour
assert(isColor and isColor(),'An Advanced Monitor is required for colour and touch.')
local guard=require('poker_guard').install()
mon.setTextScale(0.5)
local w,h=mon.getSize()
assert(w>=19 and h>=9,'Monitor must be at least 19 x 9 characters at scale 0.5.')

local hex='0123456789abcdef'
local function code(c)
  local i=0
  while c>1 do c=c/2; i=i+1 end
  return hex:sub(i+1,i+1)
end
local bg=colors.black
local document={}
local function append(s,fg,kind)
  document[#document+1]={text=s,fg=fg or colors.white,kind=kind}
end
local function wrap(s,fg,indent)
  indent=indent or ''
  local limit=math.max(1,w-4-#indent)
  local line=''
  for word in s:gmatch('%S+') do
    while #word>limit do
      if #line>0 then append(' '..indent..line,fg); line='' end
      append(' '..indent..word:sub(1,limit),fg); word=word:sub(limit+1)
    end
    if #word>0 then
      if #line==0 then line=word
      elseif #line+1+#word<=limit then line=line..' '..word
      else append(' '..indent..line,fg); line=word end
    end
  end
  if #line>0 then append(' '..indent..line,fg) end
end
local function heading(s)
  if #document>0 then append('') end
  wrap(s,colors.yellow)
end
local function paragraph(s) wrap(s,colors.white) end
local function build()
  document={}
  heading('WELCOME TO TEXAS HOLD EM')
  paragraph('2 to 6 players compete for the pot. Everyone receives two private cards and shares up to five community cards.')
  append('',nil,'cards_top')
  append('',nil,'cards_middle')
  append('',nil,'cards_bottom')
  paragraph('Tap DOWN to read more. Tap UP to go back.')

  heading('1  JOIN THE TABLE')
  paragraph('At the login monitor, insert your bank disk and enter your PIN. Choose a free Table 1 to 6 and enter your buy-in.')
  paragraph('From below the table, seats 1 and 2 are at the bottom, 3 on the right, 5 and 4 at the top and 6 on the left. The hand points at the next player. Use your own computer to act.')
  paragraph('Your buy-in is taken from your bank account and becomes your chips. The minimum buy-in is the big blind.')
  paragraph('Two or more active players are needed. A hand starts automatically after the countdown; START can begin it sooner.')

  heading('2  BLINDS AND DEAL')
  paragraph('The small blind and big blind are forced bets. They move around the table between hands. The table shows their amounts.')
  paragraph('Each player receives two private cards on their own screen. Keep them secret until the showdown.')

  heading('3  YOUR ACTIONS')
  paragraph('FOLD: Give up this hand. Your previous bets stay in the pot.')
  paragraph('CHECK: Pass without betting, only when there is nothing to call.')
  paragraph('CALL: Match the current bet. You pay only the amount still needed.')
  paragraph('RAISE: Increase the current bet. Enter the TOTAL bet for this round, not just the extra amount.')
  paragraph('Example: You already bet 10 and raise TO 30. You add 20 more chips.')

  heading('4  COMMUNITY CARDS')
  paragraph('PREFLOP: Players act after receiving their two private cards.')
  paragraph('FLOP: Three community cards are revealed, followed by a betting round.')
  paragraph('TURN: A fourth card is revealed, followed by another betting round.')
  paragraph('RIVER: The fifth card is revealed, followed by the final betting round.')
  paragraph('A betting round ends after all eligible players have acted and matched the current bet or are all-in.')

  heading('5  SHOWDOWN AND WINNER')
  paragraph('If two or more players remain, their cards are revealed. The best FIVE-card hand wins, using any combination of private and community cards.')
  paragraph('If everyone else folds, the last player wins without showing their cards. Tied winners share the pot.')

  heading('HAND RANKING  BEST FIRST')
  for _,item in ipairs({'1  Straight flush','2  Four of a kind','3  Full house','4  Flush','5  Straight','6  Three of a kind','7  Two pair','8  One pair','9  High card'}) do wrap(item,colors.white) end
  paragraph('A royal flush is an ace-high straight flush, the strongest hand.')
  paragraph('An ace can be high or low in A-2-3-4-5. Suits do not have a ranking.')
  append('','', 'suits')
  paragraph('H = Hearts, D = Diamonds, C = Clubs, S = Spades.')

  heading('ALL-IN')
  paragraph('All-in means betting all your remaining chips. You can call an all-in without risking more than the amount needed to match it.')
  paragraph('If you have fewer chips than the call, calling puts you all-in. Side pots keep the amounts fair when stacks differ.')

  heading('OPTIONAL JOKER')
  paragraph('JOKER ON adds one wild card for the whole table. JOKER OFF uses the normal 52-card deck. Change this only between hands.')
  paragraph('The joker replaces a card in your best five-card hand. Normal hand rankings apply; five of a kind is not allowed.')

  heading('CASH OUT AND LEAVE')
  paragraph('After a hand, choose CASH OUT on the login monitor, insert your bank disk and enter your PIN. Your remaining chips return to your account.')
  paragraph('SIT OUT pauses a seat between hands. ALL OUT frees all seats after confirmation and saves unpaid chips for their owners.')
  paragraph('To collect saved chips later, choose OLD CHIPS, insert the same bank disk and enter your PIN. No cash-out happens during a hand.')
  append('')
  wrap('GOOD LUCK AT THE TABLE!',colors.yellow)
end

local offset=0
local old={}
local function visibleHeight() return h-3 end
local function maxOffset() return math.max(0,#document-visibleHeight()) end
local function draw()
  local rows={}
  for y=1,h do rows[y]={string.rep(' ',w),string.rep(code(colors.white),w),string.rep(code(bg),w)} end
  local function put(x,y,s,fg,back)
    if y<1 or y>h or x>w then return end
    s=tostring(s)
    if x<1 then s=s:sub(2-x); x=1 end
    s=s:sub(1,w-x+1)
    if #s==0 then return end
    local row=rows[y]; local last=x+#s
    row[1]=row[1]:sub(1,x-1)..s..row[1]:sub(last)
    row[2]=row[2]:sub(1,x-1)..string.rep(code(fg),#s)..row[2]:sub(last)
    row[3]=row[3]:sub(1,x-1)..string.rep(code(back),#s)..row[3]:sub(last)
  end
  local function bar(y,back)
    put(1,y,string.rep(' ',w),colors.white,back)
  end
  bar(1,colors.brown)
  local title='TEXAS HOLD EM  |  GUIDE'
  if #title>w-6 then title='POKER GUIDE' end
  put(math.max(3,math.floor((w-#title)/2)+1),1,title,colors.yellow,colors.brown)
  put(1,1,' '..string.char(3)..' ',colors.red,colors.white)
  put(w-2,1,' '..string.char(6)..' ',colors.black,colors.white)
  for row=1,visibleHeight() do
    local item=document[offset+row]
    local y=row+1
    if item then
      if item.kind=='cards_top' or item.kind=='cards_middle' or item.kind=='cards_bottom' then
        local badges={{'A',3,colors.red},{'K',6,colors.black},{'Q',4,colors.red},{'J',5,colors.black}}
        local step=w>=26 and 6 or 4
        for i=1,4 do
          local x=2+(i-1)*step
          put(x,y,'    ',colors.black,colors.white)
          if item.kind=='cards_top' then
            put(x,y,badges[i][1],colors.black,colors.white)
            put(x+1,y,string.char(badges[i][2]),badges[i][3],colors.white)
          elseif item.kind=='cards_middle' then
            put(x+1,y,string.char(badges[i][2]),badges[i][3],colors.white)
          else
            put(x+2,y,string.char(badges[i][2]),badges[i][3],colors.white)
            put(x+3,y,badges[i][1],colors.black,colors.white)
          end
        end
      elseif item.kind=='suits' then
        local suits={{3,colors.red,'H'},{4,colors.red,'D'},{5,colors.black,'C'},{6,colors.black,'S'}}
        for i=1,4 do
          local x=2+(i-1)*4
          put(x,y,string.char(suits[i][1]),suits[i][2],colors.white)
          put(x+1,y,' '..suits[i][3],colors.lightGray,bg)
        end
      else put(1,y,item.text,item.fg,bg) end
    end
  end
  local max=maxOffset()
  local pct=max==0 and 100 or math.floor(offset*100/max+0.5)
  bar(h-1,colors.gray)
  local status='SCROLL  '..pct..'%'
  put(math.max(1,math.floor((w-#status)/2)+1),h-1,status,colors.white,colors.gray)
  local half=math.floor(w/2)
  put(1,h,string.rep(' ',half),colors.white,colors.brown)
  put(half+1,h,string.rep(' ',w-half),colors.white,colors.brown)
  local up='[ ^ UP ]'; local down='[ v DOWN ]'
  put(math.max(1,math.floor((half-#up)/2)+1),h,up,offset>0 and colors.yellow or colors.lightGray,colors.brown)
  put(half+math.floor((w-half-#down)/2)+1,h,down,offset<max and colors.yellow or colors.lightGray,colors.brown)
  for y=1,h do
    local row=rows[y]; local prev=old[y]
    if not prev or row[1]~=prev[1] or row[2]~=prev[2] or row[3]~=prev[3] then
      mon.setCursorPos(1,y); mon.blit(row[1],row[2],row[3]); old[y]=row
    end
  end
end
build(); draw()
while true do
  local event={guard.pullEvent()}
  if event[1]=='monitor_touch' and event[2]==name then
    local x,y=event[3],event[4]
    if y==h and x>=1 and x<=w then
      local oldOffset=offset
      local step=math.max(3,math.floor(visibleHeight()/2))
      offset=math.max(0,math.min(maxOffset(),offset+(x<=math.floor(w/2) and -step or step)))
      if offset~=oldOffset then draw() end
    end
  elseif event[1]=='monitor_resize' and event[2]==name then
    w,h=mon.getSize()
    assert(w>=19 and h>=9,'Monitor became too small.')
    build(); offset=math.min(offset,maxOffset()); old={}; draw()
  end
end
