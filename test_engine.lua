local E=require('poker_engine')
local function card(r,s) return {rank=r,suit=s} end
local function score(cards,expected) local v=E.best(cards); assert(v[1]==expected, 'wrong hand category '..v[1]..' expected '..expected); return v end
local straightFlush={card(14,1),card(13,1),card(12,1),card(11,1),card(10,1),card(2,2),card(3,3)}
assert(score(straightFlush,8)[2]==14)
local wheel=score({card(14,1),card(2,2),card(3,3),card(4,4),card(5,1)},4)
assert(wheel[2]==5)
local six=score({card(2,1),card(3,2),card(4,3),card(5,4),card(6,1)},4)
assert(E.compare(six,wheel)>0)
score({card(9,1),card(9,2),card(9,3),card(9,4),card(2,1)},7)
local full=score({card(3,1),card(3,2),card(3,3),card(14,1),card(14,2),card(14,3),card(7,4)},6)
assert(full[2]==14 and full[3]==3)
score({card(2,1),card(4,1),card(7,1),card(9,1),card(13,1)},5)
score({card(2,1),card(2,2),card(2,3),card(9,4),card(13,1)},3)
score({card(2,1),card(2,2),card(9,3),card(9,4),card(13,1)},2)
score({card(2,1),card(2,2),card(7,3),card(9,4),card(13,1)},1)
score({card(2,1),card(4,2),card(7,3),card(9,4),card(13,1)},0)
local function players(stacks) local p={} for i,n in ipairs(stacks) do p[i]={name='P'..i,stack=n} end return p end
assert(not pcall(E.new,players({100}),1,5,10))
assert(not pcall(E.new,players({100,100,100,100,100}),1,5,10))
local function act(g,i,a,n) local ok,err=E.act(g,i,a,n); assert(ok,err) end
local g=E.new(players({100,100}),1,5,10)
assert(g.sbSeat==1 and g.bbSeat==2 and g.turn==1)
act(g,1,'call'); assert(g.turn==2); act(g,2,'call'); assert(g.street=='Flop' and g.turn==2)
act(g,2,'call'); act(g,1,'call'); assert(g.street=='Turn' and g.turn==2)
act(g,2,'call'); act(g,1,'call'); act(g,2,'call'); act(g,1,'call')
assert(g.street=='Ende' and g.players[1].stack+g.players[2].stack==200)
-- A short raise does not reopen betting, but cumulative short raises can.
g=E.new(players({500,500,130,200}),1,5,10)
act(g,4,'raise',100); act(g,1,'call'); act(g,2,'call'); act(g,3,'raise',130)
local ok=E.act(g,4,'raise',230); assert(not ok)
act(g,4,'call'); act(g,1,'call'); act(g,2,'call'); assert(g.street=='Flop')
-- Unmatched excess must go back to the sole contributor in side pot.
g=E.new(players({100,40}),1,5,10)
act(g,1,'raise',100); act(g,2,'call'); assert(g.street=='Ende')
assert(g.players[1].stack+g.players[2].stack==140 and g.players[1].stack>=60)
-- Fold awards immediately and conserves chips.
g=E.new(players({100,100,100}),1,5,10)
act(g,1,'fold'); act(g,2,'fold'); assert(g.street=='Ende' and g.players[3].stack==105)
-- Three distinct pots: the shortest stack wins main, second wins side,
-- and the largest unmatched bet is returned to its contributor.
g=E.new(players({100,60,20}),1,5,10)
g.players[1].cards={card(11,1),card(11,2)}
g.players[2].cards={card(12,1),card(12,2)}
g.players[3].cards={card(13,1),card(13,2)}
local popped={card(4,4),card(2,1),card(3,2),card(7,3),card(4,3),card(9,4),card(4,2),card(13,3)}
g.deck={} for i=#popped,1,-1 do g.deck[#g.deck+1]=popped[i] end
act(g,1,'raise',100); act(g,2,'call'); act(g,3,'call')
assert(g.street=='Ende' and g.players[1].stack==40 and g.players[2].stack==80 and g.players[3].stack==60)
-- Shared royal flush: folded small blind supplies an odd chip. The first
-- eligible winner clockwise from the button receives the remainder.
g=E.new(players({100,100,100}),1,1,2)
local common={card(3,4),card(10,1),card(11,1),card(12,1),card(4,4),card(13,1),card(5,4),card(14,1)}
g.deck={} for i=#common,1,-1 do g.deck[#g.deck+1]=common[i] end
act(g,1,'call'); act(g,2,'fold'); act(g,3,'call')
for _=1,3 do act(g,3,'call'); act(g,1,'call') end
assert(g.street=='Ende' and g.players[1].stack==100 and g.players[2].stack==99 and g.players[3].stack==101)
print('OK: hand rankings, heads-up order, short raises, side pots, fold, conservation')
