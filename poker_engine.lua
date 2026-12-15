-- Texas Hold'em rules engine. Amounts are non-negative integer chips.
-- POKER_RELEASE=20261215-3
local M = {}
local names = {'High Card','Pair','Two Pair','Three of a Kind','Straight','Flush','Full House','Four of a Kind','Straight Flush'}
local function copy(t) local r={} for i,v in ipairs(t) do r[i]=v end return r end
local function cmp(a,b)
  for i=1,math.max(#a,#b) do local x,y=a[i] or 0,b[i] or 0 if x~=y then return x>y and 1 or -1 end end
  return 0
end
M.compare=cmp
function M.five(cs)
  local count, ranks, flush={}, {}, true
  for _,c in ipairs(cs) do count[c.rank]=(count[c.rank] or 0)+1; if c.suit~=cs[1].suit then flush=false end end
  for r in pairs(count) do ranks[#ranks+1]=r end
  table.sort(ranks,function(a,b) return a>b end)
  local straight
  if #ranks==5 then
    if ranks[1]-ranks[5]==4 then straight=ranks[1]
    elseif ranks[1]==14 and ranks[2]==5 and ranks[3]==4 and ranks[4]==3 and ranks[5]==2 then straight=5 end
  end
  if straight and flush then return {8,straight} end
  local groups={}
  for r,n in pairs(count) do groups[#groups+1]={n,r} end
  table.sort(groups,function(a,b) if a[1]~=b[1] then return a[1]>b[1] end return a[2]>b[2] end)
  if groups[1][1]==4 then return {7,groups[1][2],groups[2][2]} end
  if groups[1][1]==3 and groups[2][1]==2 then return {6,groups[1][2],groups[2][2]} end
  if flush then local v={5}; for _,r in ipairs(ranks) do v[#v+1]=r end; return v end
  if straight then return {4,straight} end
  if groups[1][1]==3 then local v={3,groups[1][2]}; for i=2,#groups do v[#v+1]=groups[i][2] end; return v end
  if groups[1][1]==2 and groups[2][1]==2 then return {2,groups[1][2],groups[2][2],groups[3][2]} end
  if groups[1][1]==2 then local v={1,groups[1][2]}; for i=2,#groups do v[#v+1]=groups[i][2] end; return v end
  local v={0}; for _,r in ipairs(ranks) do v[#v+1]=r end; return v
end
local function bestFive(hand)
  local jokerIndex,used=nil,{}
  for i,c in ipairs(hand) do
    if c.joker then assert(not jokerIndex,'at most one joker'); jokerIndex=i
    else used[c.suit..':'..c.rank]=true end
  end
  if not jokerIndex then return M.five(hand) end
  local best,original=nil,hand[jokerIndex]
  for suit=1,4 do for rank=2,14 do
    if not used[suit..':'..rank] then
      hand[jokerIndex]={rank=rank,suit=suit}
      local score=M.five(hand)
      if not best or cmp(score,best)>0 then best=score end
    end
  end end
  hand[jokerIndex]=original
  return best
end
function M.best(cards)
  assert(#cards>=5 and #cards<=7,'five to seven cards required')
  local best
  for a=1,#cards-4 do for b=a+1,#cards-3 do for c=b+1,#cards-2 do for d=c+1,#cards-1 do for e=d+1,#cards do
    local s=bestFive({cards[a],cards[b],cards[c],cards[d],cards[e]})
    if not best or cmp(s,best)>0 then best=s end
  end end end end end
  return best, names[best[1]+1]
end
local function nextSeat(g,i,pred)
  for n=1,#g.players do local j=(i+n-1)%#g.players+1; if pred(g.players[j]) then return j end end
end
local function live(p) return not p.folded end
local function canAct(p) return not p.folded and p.stack>0 end
local function liveCount(g) local n=0 for _,p in ipairs(g.players) do if live(p) then n=n+1 end end return n end
local function actCount(g) local n=0 for _,p in ipairs(g.players) do if canAct(p) then n=n+1 end end return n end
local function pay(p,n) n=math.min(p.stack,n); p.stack=p.stack-n; p.bet=p.bet+n; p.total=p.total+n end
local function deck(jokers)
  local d={} for s=1,4 do for r=2,14 do d[#d+1]={rank=r,suit=s} end end
  if jokers then d[#d+1]={joker=true} end
  for i=#d,2,-1 do local j=math.random(i); d[i],d[j]=d[j],d[i] end
  return d
end
local function deal(g) return table.remove(g.deck) end
local function pending(g,p)
  if not canAct(p) then return false end
  -- A lone player with no outstanding call must not create an uncontested side pot.
  if actCount(g)==1 then
    local highest=0
    for _,other in ipairs(g.players) do highest=math.max(highest,other.bet) end
    return p.bet<highest
  end
  return not p.acted or p.bet<g.current
end
local function nextPending(g,i) return nextSeat(g,i,function(p) return pending(g,p) end) end
local function beginStreet(g,street)
  g.street=street; g.current=0; g.minRaise=g.bb
  for _,p in ipairs(g.players) do p.bet=0; p.acted=false; p.actedAt=0 end
  deal(g)
  local n=street=='Flop' and 3 or 1
  for i=1,n do g.board[#g.board+1]=deal(g) end
  g.turn=nextPending(g,g.button)
end
local function finish(g)
  local levels={} for _,p in ipairs(g.players) do if p.total>0 then levels[p.total]=true end end
  local sorted={} for x in pairs(levels) do sorted[#sorted+1]=x end table.sort(sorted)
  g.results={}; local prev=0
  for _,level in ipairs(sorted) do
    local n,eligible=0,{}
    for i,p in ipairs(g.players) do if p.total>=level then n=n+1; if live(p) then eligible[#eligible+1]=i end end end
    local amount=(level-prev)*n; prev=level
    assert(#eligible>0,'unclaimed pot')
    local winners,best={},nil
    for _,i in ipairs(eligible) do
      local score
      if #eligible==1 then score={0} else
        local cards=copy(g.board); for _,c in ipairs(g.players[i].cards) do cards[#cards+1]=c end
        score=M.best(cards)
      end
      if not best or cmp(score,best)>0 then best=score; winners={i} elseif cmp(score,best)==0 then winners[#winners+1]=i end
    end
    -- Assign indivisible chips in clockwise order, starting left of the button.
    table.sort(winners,function(a,b) return (a-g.button-1)%#g.players < (b-g.button-1)%#g.players end)
    local share=math.floor(amount/#winners); local remainder=amount%#winners
    for k,i in ipairs(winners) do local gain=share+(k<=remainder and 1 or 0); g.players[i].stack=g.players[i].stack+gain; g.results[#g.results+1]={player=i,amount=gain} end
  end
  g.street='Ende'; g.turn=nil
end
local function advance(g)
  while true do
    if liveCount(g)==1 then finish(g); return end
    if g.turn then return end
    if g.street=='Preflop' then beginStreet(g,'Flop')
    elseif g.street=='Flop' then beginStreet(g,'Turn')
    elseif g.street=='Turn' then beginStreet(g,'River')
    else finish(g); return end
  end
end
function M.new(players,button,sb,bb,fixedDeck,jokers)
  assert(#players>=2 and #players<=4 and sb>=1 and bb>=sb and bb%1==0 and sb%1==0)
  local g={players={},button=button,sb=sb,bb=bb,board={},deck=fixedDeck or deck(jokers),jokerEnabled=not not jokers,street='Preflop',current=bb,minRaise=bb}
  assert(button>=1 and button<=#players)
  for i,p in ipairs(players) do assert(p.stack>0 and p.stack%1==0); g.players[i]={name=p.name,stack=p.stack,cards={},bet=0,total=0,acted=false,actedAt=0,folded=false} end
  local sbSeat=#players==2 and button or nextSeat(g,button,live)
  local bbSeat=nextSeat(g,sbSeat,live)
  g.sbSeat=sbSeat; g.bbSeat=bbSeat
  for k=1,2 do local i=button for n=1,#players do i=nextSeat(g,i,live); g.players[i].cards[k]=deal(g) end end
  pay(g.players[sbSeat],sb); pay(g.players[bbSeat],bb)
  g.turn=nextPending(g,bbSeat); advance(g)
  return g
end
function M.act(g,i,action,target)
  if g.turn~=i then return false,'Not your turn' end
  local p=g.players[i]; local call=math.max(0,g.current-p.bet)
  if action=='fold' then p.folded=true
  elseif action=='call' then pay(p,call)
  elseif action=='raise' then
    target=tonumber(target)
    if actCount(g)==1 then return false,'No opponent can call a raise' end
    if not target or target%1~=0 or target<=g.current or target>p.bet+p.stack then return false,'Invalid total amount' end
    if p.acted and g.current-p.actedAt<g.minRaise then return false,'Raising is not reopened' end
    local raise=target-g.current
    if raise<g.minRaise and target~=p.bet+p.stack then return false,'Minimum raise: '..(g.current+g.minRaise) end
    pay(p,target-p.bet); g.current=target
    if raise>=g.minRaise then g.minRaise=raise end
  else return false,'Unknown action' end
  p.acted=true; p.actedAt=g.current
  g.turn=nextPending(g,i); advance(g)
  return true
end
return M
