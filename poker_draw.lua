-- Shared monitor drawing helpers. ComputerCraft font uses CP437 suit glyphs.
-- POKER_RELEASE=20261214-1
local D={}
-- Render into memory and update only changed parts of each physical row.
-- This avoids visibly clearing a monitor on every network or input event.
function D.buffer(target)
  local buf={}
  local digits='0123456789abcdef'
  local function code(color)
    local n=0
    while color>1 and n<15 do color=color/2; n=n+1 end
    return digits:sub(n+1,n+1)
  end
  local width,height,lines,foregrounds,backgrounds,old={0,0,{},{},{},{}}
  local cursorX,cursorY,fg,bg=1,1,colors.white,colors.black
  local function sync()
    local w,h=target.getSize()
    if w~=width or h~=height then
      width,height=w,h; lines={}; foregrounds={}; backgrounds={}; old={}
      for y=1,h do lines[y]=string.rep(' ',w); foregrounds[y]=string.rep(code(fg),w); backgrounds[y]=string.rep(code(bg),w) end
    end
  end
  function buf.getSize() return width,height end
  function buf.setBackgroundColor(c) bg=c end
  function buf.setTextColor(c) fg=c end
  function buf.setCursorPos(x,y) cursorX,cursorY=x,y end
  function buf.clear()
    sync()
    for y=1,height do lines[y]=string.rep(' ',width); foregrounds[y]=string.rep(code(fg),width); backgrounds[y]=string.rep(code(bg),width) end
  end
  function buf.write(value)
    local s=tostring(value); local start=cursorX; cursorX=cursorX+#s
    if cursorY<1 or cursorY>height or start>width then return end
    if start<1 then s=s:sub(2-start); start=1 end
    s=s:sub(1,width-start+1); if #s==0 then return end
    local stop=start+#s-1; local y=cursorY
    lines[y]=lines[y]:sub(1,start-1)..s..lines[y]:sub(stop+1)
    foregrounds[y]=foregrounds[y]:sub(1,start-1)..string.rep(code(fg),#s)..foregrounds[y]:sub(stop+1)
    backgrounds[y]=backgrounds[y]:sub(1,start-1)..string.rep(code(bg),#s)..backgrounds[y]:sub(stop+1)
  end
  function buf.flush()
    sync()
    for y=1,height do
      local oldRow=old[y]; local first,last=1,width
      if oldRow then
        while first<=width and lines[y]:sub(first,first)==oldRow[1]:sub(first,first) and foregrounds[y]:sub(first,first)==oldRow[2]:sub(first,first) and backgrounds[y]:sub(first,first)==oldRow[3]:sub(first,first) do first=first+1 end
        while last>=first and lines[y]:sub(last,last)==oldRow[1]:sub(last,last) and foregrounds[y]:sub(last,last)==oldRow[2]:sub(last,last) and backgrounds[y]:sub(last,last)==oldRow[3]:sub(last,last) do last=last-1 end
      end
      if first<=last then
        target.setCursorPos(first,y)
        target.blit(lines[y]:sub(first,last),foregrounds[y]:sub(first,last),backgrounds[y]:sub(first,last))
        old[y]={lines[y],foregrounds[y],backgrounds[y]}
      end
    end
  end
  sync()
  return buf
end
function D.text(m,x,y,s,fg,bg)
  local w,h=m.getSize(); if y<1 or y>h or x>w then return end
  s=tostring(s); if x<1 then s=s:sub(2-x); x=1 end
  m.setCursorPos(x,y); if fg then m.setTextColor(fg) end; if bg then m.setBackgroundColor(bg) end
  m.write(s:sub(1,w-x+1))
end
function D.clear(m,bg) m.setBackgroundColor(bg or colors.green); m.clear() end
local glyph={string.char(3),string.char(4),string.char(5),string.char(6)}
local suitName={'Herz','Karo','Kreuz','Pik'}
function D.card(m,x,y,c)
  local bg=colors.white
  if not c then
    for row=0,6 do D.text(m,x,y+row,'       ',colors.white,colors.blue) end
    D.text(m,x+1,y+1,':::::',colors.lightBlue,colors.blue); D.text(m,x+1,y+3,' POK ',colors.white,colors.blue); D.text(m,x+1,y+5,':::::',colors.lightBlue,colors.blue)
    return
  end
  local red=(c.suit<=2) and colors.red or colors.black
  for row=0,6 do D.text(m,x,y+row,'       ',red,bg) end
  local rank=({[14]='A',[13]='K',[12]='Q',[11]='J'})[c.rank] or tostring(c.rank)
  D.text(m,x+1,y,rank,red,bg); D.text(m,x+3,y+3,glyph[c.suit],red,bg)
  D.text(m,x+6-#rank,y+6,rank,red,bg)
end
-- Large cards for the shared table. Opposite rank corners face opposite seats.
local font={
  ['0']={'111','101','101','101','111'}, ['1']={'010','110','010','010','111'},
  ['2']={'111','001','111','100','111'}, ['3']={'111','001','111','001','111'},
  ['4']={'101','101','111','001','001'}, ['5']={'111','100','111','001','111'},
  ['6']={'111','100','111','101','111'}, ['7']={'111','001','010','010','010'},
  ['8']={'111','101','111','101','111'}, ['9']={'111','101','111','001','111'},
  A={'010','101','111','101','101'}, K={'101','110','100','110','101'},
  Q={'111','101','101','111','001'}, J={'011','001','001','101','111'},
  T={'111','010','010','010','010'},
}
function D.bigCard(m,x,y,c,w,h)
  if w<9 or h<9 then D.card(m,x,y,c); return end
  if not c then
    for row=0,h-1 do D.text(m,x,y+row,string.rep(' ',w),colors.white,colors.white) end
    for row=1,h-2 do
      D.text(m,x+1,y+row,string.rep(' ',w-2),colors.white,colors.blue)
      for col=1,w-2 do if (row+col)%4==0 then D.text(m,x+col,y+row,' ',colors.white,colors.lightBlue) end end
    end
    local label='POKER'
    D.text(m,x+math.floor((w-#label)/2),y+math.floor(h/2),label,colors.white,colors.blue)
    return
  end
  local ink=c.suit<=2 and colors.red or colors.black
  local rank=({[14]='A',[13]='K',[12]='Q',[11]='J'})[c.rank] or tostring(c.rank)
  for row=0,h-1 do D.text(m,x,y+row,string.rep(' ',w),ink,colors.white) end
  D.text(m,x+1,y,rank..glyph[c.suit],ink,colors.white)
  D.text(m,x+w-#rank-2,y+h-1,glyph[c.suit]..rank,ink,colors.white)
  if c.rank==10 and w>=13 and h>=13 then
    -- A compact, genuinely two-digit 10, mirrored for the opposite seat.
    local ten={'0100111','1100101','0100111'}
    for row=1,3 do for col=1,7 do
      if ten[row]:sub(col,col)=='1' then
        D.text(m,x+col,y+row,' ',ink,ink)
        D.text(m,x+w-1-col,y+h-1-row,' ',ink,ink)
      end
    end end
  else
    -- On smaller cards the pixel T denotes 10; the full 10 is also printed.
    local pattern=font[c.rank==10 and 'T' or rank]
    for row=1,5 do for col=1,3 do
      if pattern[row]:sub(col,col)=='1' then
        D.text(m,x+col,y+row,' ',ink,ink)
        D.text(m,x+w-1-col,y+h-1-row,' ',ink,ink)
      end
    end end
  end
  if h>=11 then
    D.text(m,x+2,y+6,glyph[c.suit],ink,colors.white)
    D.text(m,x+w-3,y+h-7,glyph[c.suit],ink,colors.white)
  end
  local mid=math.floor((w-1)/2)
  local middleY=math.floor((h-1)/2)
  if c.rank==14 and w>=13 and h>=11 then
    local suitShapes={
      {'01010','11111','11111','01110','00100'},
      {'00100','01110','11111','01110','00100'},
      {'01010','11111','01110','00100','01110'},
      {'00100','01110','11111','00100','01110'},
    }
    local shape=suitShapes[c.suit]
    for row=1,5 do for col=1,5 do
      if shape[row]:sub(col,col)=='1' then D.text(m,x+mid-3+col,y+middleY-3+row,' ',ink,ink) end
    end end
  elseif c.rank>=11 and w>=13 and h>=11 then
    local portraits={
      [11]={'01110','11011','01110','11111','01010'},
      [12]={'10101','11111','01110','11011','11111'},
      [13]={'10101','11111','01110','11111','01010'},
    }
    local portrait=portraits[c.rank]
    for row=1,5 do for col=1,5 do
      if portrait[row]:sub(col,col)=='1' then D.text(m,x+mid-3+col,y+middleY-3+row,' ',ink,ink) end
    end end
  elseif c.rank<=10 and w>=11 and h>=11 then
    local ys=(c.rank==10 and h>=13) and {4,5,6,7,8} or {2,math.floor((h-1)*0.35),middleY,math.floor((h-1)*0.65),h-3}
    local patterns={
      [2]={{0,1},{0,5}}, [3]={{0,1},{0,3},{0,5}},
      [4]={{-1,1},{1,1},{-1,5},{1,5}},
      [5]={{-1,1},{1,1},{0,3},{-1,5},{1,5}},
      [6]={{-1,1},{1,1},{-1,3},{1,3},{-1,5},{1,5}},
      [7]={{-1,1},{1,1},{0,2},{-1,3},{1,3},{-1,5},{1,5}},
      [8]={{-1,1},{1,1},{0,2},{-1,3},{1,3},{0,4},{-1,5},{1,5}},
      [9]={{-1,1},{1,1},{-1,2},{1,2},{0,3},{-1,4},{1,4},{-1,5},{1,5}},
      [10]={{-1,1},{1,1},{-1,2},{1,2},{-1,3},{1,3},{-1,4},{1,4},{-1,5},{1,5}},
    }
    for _,p in ipairs(patterns[c.rank]) do D.text(m,x+mid+p[1],y+ys[p[2]],glyph[c.suit],ink,colors.white) end
  else
    D.text(m,x+mid,y+middleY,glyph[c.suit],ink,colors.white)
  end
end
-- A small seat card, rotated as pixels, so ranks face the player on that side.
-- 10 is rendered as T to fit. Suit symbols are repeated in the corners.
function D.seatCard(m,x,y,c,rotation,folded)
  rotation=rotation or 0
  local w,h=(rotation==90 or rotation==270) and 7 or 5,(rotation==90 or rotation==270) and 5 or 7
  local ink=c and (c.suit<=2 and colors.red or colors.black) or colors.white
  local bg=c and colors.white or (folded and colors.lightGray or colors.white)
  for row=0,h-1 do D.text(m,x,y+row,string.rep(' ',w),ink,bg) end
  local function at(cx,cy,s,fg,bgColor)
    local dx,dy
    if rotation==90 then dx,dy=6-cy,cx
    elseif rotation==180 then dx,dy=4-cx,6-cy
    elseif rotation==270 then dx,dy=cy,4-cx
    else dx,dy=cx,cy end
    D.text(m,x+dx,y+dy,s,fg,bgColor)
  end
  if not c then
    for cy=1,5 do for cx=1,3 do
      local shade=folded and colors.gray or ((cx+cy)%2==0 and colors.lightBlue or colors.blue)
      at(cx,cy,' ',colors.white,shade)
    end end
    return
  end
  local rank=({[14]='A',[13]='K',[12]='Q',[11]='J',[10]='T'})[c.rank] or tostring(c.rank)
  local pattern=font[rank]
  for cy=1,5 do for cx=1,3 do
    if pattern[cy]:sub(cx,cx)=='1' then at(cx,cy,' ',ink,ink) end
  end end
  at(0,0,glyph[c.suit],ink,colors.white); at(4,6,glyph[c.suit],ink,colors.white)
end
function D.cardName(c)
  local rank=({[14]='A',[13]='K',[12]='Q',[11]='J'})[c.rank] or tostring(c.rank)
  return rank..' '..suitName[c.suit]
end
function D.button(m,x,y,w,label,color)
  local text=' '..label..' '; text=text:sub(1,w); local left=math.floor((w-#text)/2)
  D.text(m,x,y,string.rep(' ',left)..text..string.rep(' ',w-left-#text),colors.white,color or colors.gray)
end
return D
