-- Shared monitor drawing helpers. ComputerCraft font uses CP437 suit glyphs.
-- POKER_RELEASE=8x6-1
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
  local width,height=0,0
  local lines,foregrounds,backgrounds,old={},{},{},{}
  local cursorX,cursorY,fg,bg=1,1,colors.white,colors.black
  local function sync()
    local ok,w,h=pcall(target.getSize)
    if not ok or type(w)~='number' or type(h)~='number' or w<1 or h<1 or w%1~=0 or h%1~=0 then
      error('POKER_MONITOR_UNAVAILABLE: invalid monitor size',0)
    end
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
  function buf.blit(value,fgText,bgText)
    local s=tostring(value); assert(#s==#fgText and #s==#bgText,'blit strings must have equal lengths')
    local start=cursorX; cursorX=cursorX+#s
    if cursorY<1 or cursorY>height or start>width then return end
    if start==1 and #s==width then
      lines[cursorY],foregrounds[cursorY],backgrounds[cursorY]=s,fgText,bgText
      return
    end
    if start<1 then local offset=2-start; s=s:sub(offset); fgText=fgText:sub(offset); bgText=bgText:sub(offset); start=1 end
    local length=width-start+1
    s=s:sub(1,length); fgText=fgText:sub(1,length); bgText=bgText:sub(1,length)
    if #s==0 then return end
    local stop=start+#s-1; local y=cursorY
    lines[y]=lines[y]:sub(1,start-1)..s..lines[y]:sub(stop+1)
    foregrounds[y]=foregrounds[y]:sub(1,start-1)..fgText..foregrounds[y]:sub(stop+1)
    backgrounds[y]=backgrounds[y]:sub(1,start-1)..bgText..backgrounds[y]:sub(stop+1)
  end
  function buf.write(value) local s=tostring(value); buf.blit(s,string.rep(code(fg),#s),string.rep(code(bg),#s)) end
  function buf.invalidate() old={} end
  function buf.flush()
    sync()
    for y=1,height do
      local oldRow=old[y]; local first,last=1,width
      if oldRow and lines[y]==oldRow[1] and foregrounds[y]==oldRow[2] and backgrounds[y]==oldRow[3] then
        last=0
      elseif oldRow then
        while first<=width and lines[y]:sub(first,first)==oldRow[1]:sub(first,first) and foregrounds[y]:sub(first,first)==oldRow[2]:sub(first,first) and backgrounds[y]:sub(first,first)==oldRow[3]:sub(first,first) do first=first+1 end
        while last>=first and lines[y]:sub(last,last)==oldRow[1]:sub(last,last) and foregrounds[y]:sub(last,last)==oldRow[2]:sub(last,last) and backgrounds[y]:sub(last,last)==oldRow[3]:sub(last,last) do last=last-1 end
      end
      if first<=last then
        local ok,err=pcall(target.setCursorPos,first,y)
        if not ok then error('POKER_MONITOR_UNAVAILABLE: '..tostring(err),0) end
        ok,err=pcall(target.blit,lines[y]:sub(first,last),foregrounds[y]:sub(first,last),backgrounds[y]:sub(first,last))
        if not ok then error('POKER_MONITOR_UNAVAILABLE: '..tostring(err),0) end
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
local tileCache={}
function D.diamondTiles(m,x,y,w,h)
  local key=w..':'..h
  local rows=tileCache[key]
  if not rows then
    rows={}
    local weights={1,2,4,8,16}
    for cy=0,h-1 do
      local chars,fgs,bgs={},{},{}
      for cx=0,w-1 do
        local dots={}
        for dy=0,2 do for dx=0,1 do
          local px,py=cx*2+dx,cy*3+dy
          local ax,ay=math.abs((px%32)-16),math.abs((py%24)-12)
          local dist=ax*24+ay*32
          dots[#dots+1]=math.abs(dist-384)<=20
        end end
        local base=dots[6]
        local mask=0
        for i=1,5 do if dots[i]~=base then mask=mask+weights[i] end end
        chars[#chars+1]=mask==0 and ' ' or string.char(128+mask)
        fgs[#fgs+1]=base and 'd' or '5'
        bgs[#bgs+1]=base and '5' or 'd'
      end
      rows[cy+1]={table.concat(chars),table.concat(fgs),table.concat(bgs)}
    end
    tileCache[key]=rows
  end
  for row=1,h do
    m.setCursorPos(x,y+row-1)
    m.blit(rows[row][1],rows[row][2],rows[row][3])
  end
end
local glyph={string.char(3),string.char(4),string.char(5),string.char(6)}
local suitName={'Hearts','Diamonds','Clubs','Spades'}
function D.card(m,x,y,c)
  local bg=colors.white
  if not c then
    for row=0,6 do D.text(m,x,y+row,'       ',colors.white,colors.blue) end
    D.text(m,x+1,y+1,':::::',colors.lightBlue,colors.blue); D.text(m,x+1,y+3,' POK ',colors.white,colors.blue); D.text(m,x+1,y+5,':::::',colors.lightBlue,colors.blue)
    return
  end
  if c.joker then
    for row=0,6 do D.text(m,x,y+row,'       ',colors.red,bg) end
    D.text(m,x+1,y,'JOKER',colors.red,bg)
    D.text(m,x+3,y+3,'*',colors.blue,bg)
    D.text(m,x+1,y+6,'JOKER',colors.red,bg)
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
  B={'110','101','110','101','110'}, E={'111','100','110','100','111'},
  Q={'111','101','101','111','001'}, J={'011','001','001','101','111'},
  T={'111','010','010','010','010'},
  S={'111','100','111','001','111'}, R={'110','101','110','101','101'},
  C={'111','100','100','100','111'}, D={'110','101','101','101','110'},
  F={'111','100','110','100','100'}, H={'101','101','111','101','101'},
  I={'111','010','010','010','111'}, L={'100','100','100','100','111'},
  N={'101','111','111','111','101'}, O={'111','101','101','101','111'},
  ['$']={'011','110','010','011','110'}, ['+']={'000','010','111','010','000'},
  ['>']={'100','010','001','010','100'}, [' ']={'000','000','000','000','000'},
}
-- A finer 4x7 font is used whenever the available space permits it.
local fineFont={
  ['0']={'0110','1001','1011','1101','1001','1001','0110'},
  ['1']={'0010','0110','0010','0010','0010','0010','0111'},
  ['2']={'1110','0001','0001','0110','1000','1000','1111'},
  ['3']={'1110','0001','0001','0110','0001','0001','1110'},
  ['4']={'1001','1001','1001','1111','0001','0001','0001'},
  ['5']={'1111','1000','1000','1110','0001','0001','1110'},
  ['6']={'0111','1000','1000','1110','1001','1001','0110'},
  ['7']={'1111','0001','0010','0010','0100','0100','0100'},
  ['8']={'0110','1001','1001','0110','1001','1001','0110'},
  ['9']={'0110','1001','1001','0111','0001','0001','1110'},
  A={'0110','1001','1001','1111','1001','1001','1001'},
  B={'1110','1001','1001','1110','1001','1001','1110'},
  E={'1111','1000','1000','1110','1000','1000','1111'},
  C={'0111','1000','1000','1000','1000','1000','0111'},
  D={'1110','1001','1001','1001','1001','1001','1110'},
  F={'1111','1000','1000','1110','1000','1000','1000'},
  H={'1001','1001','1001','1111','1001','1001','1001'},
  I={'1111','0110','0110','0110','0110','0110','1111'},
  L={'1000','1000','1000','1000','1000','1000','1111'},
  N={'1001','1101','1101','1011','1011','1001','1001'},
  O={'0110','1001','1001','1001','1001','1001','0110'},
  R={'1110','1001','1001','1110','1010','1001','1001'},
  S={'0111','1000','1000','0110','0001','0001','1110'},
  T={'1111','0110','0110','0110','0110','0110','0110'},
  ['$']={'0110','1111','1100','0110','0011','1111','0110'},
  ['+']={'0000','0110','0110','1111','0110','0110','0000'},
  ['>']={'1000','0100','0010','0001','0010','0100','1000'},
  [' ']={'0000','0000','0000','0000','0000','0000','0000'},
}
-- Thin 5x7 pixel strokes retain more letter detail than the compact font.
local detailFont={
  ['0']={'01110','10001','10011','10101','11001','10001','01110'},
  ['1']={'00100','01100','00100','00100','00100','00100','01110'},
  ['2']={'01110','10001','00001','00110','01000','10000','11111'},
  ['3']={'11110','00001','00001','01110','00001','00001','11110'},
  ['4']={'00010','00110','01010','10010','11111','00010','00010'},
  ['5']={'11111','10000','10000','11110','00001','00001','11110'},
  ['6']={'01110','10000','10000','11110','10001','10001','01110'},
  ['7']={'11111','00001','00010','00100','01000','01000','01000'},
  ['8']={'01110','10001','10001','01110','10001','10001','01110'},
  ['9']={'01110','10001','10001','01111','00001','00001','01110'},
  A={'01110','10001','10001','11111','10001','10001','10001'},
  B={'11110','10001','10001','11110','10001','10001','11110'},
  E={'11111','10000','10000','11110','10000','10000','11111'},
  C={'01111','10000','10000','10000','10000','10000','01111'},
  D={'11110','10001','10001','10001','10001','10001','11110'},
  F={'11111','10000','10000','11110','10000','10000','10000'},
  H={'10001','10001','10001','11111','10001','10001','10001'},
  I={'11111','00100','00100','00100','00100','00100','11111'},
  L={'10000','10000','10000','10000','10000','10000','11111'},
  N={'10001','11001','11001','10101','10011','10011','10001'},
  O={'01110','10001','10001','10001','10001','10001','01110'},
  R={'11110','10001','10001','11110','10100','10010','10001'},
  S={'01111','10000','10000','01110','00001','00001','11110'},
  T={'11111','00100','00100','00100','00100','00100','00100'},
  ['$']={'00100','01111','10100','01110','00101','11110','00100'},
  ['+']={'00000','00100','00100','11111','00100','00100','00000'},
  ['>']={'10000','01000','00100','00010','00100','01000','10000'},
  [' ']={'00000','00000','00000','00000','00000','00000','00000'},
}
-- CC:Tweaked's 128-159 glyphs hold a 2x3 pixel pattern per text cell.
-- Pick two palette colours per cell and use the lower-right pixel as the
-- background, which permits every 2-colour pattern without bit operations.
local rgb={
  [colors.white]={240,240,240},[colors.black]={17,17,17},[colors.gray]={76,76,76},
  [colors.lightGray]={153,153,153},[colors.red]={204,76,76},[colors.blue]={51,102,204},
  [colors.lightBlue]={153,178,242},[colors.yellow]={222,216,125},[colors.orange]={242,178,51},
  [colors.green]={87,166,78},[colors.lime]={127,204,25},
}
local hexColors={}
for i=0,15 do hexColors[2^i]=('0123456789abcdef'):sub(i+1,i+1) end
local function hexColor(color) return hexColors[color] end
local function distance(a,b)
  local x,y=rgb[a] or rgb[colors.black],rgb[b] or rgb[colors.black]
  return (x[1]-y[1])^2+(x[2]-y[2])^2+(x[3]-y[3])^2
end
local function pixels(w,h,bg)
  local p={w=w,h=h,data={}}
  for y=1,h do p.data[y]={} for x=1,w do p.data[y][x]=bg end end
  function p.set(x,y,col) if x>=0 and x<w and y>=0 and y<h then p.data[y+1][x+1]=col end end
  function p.rect(x,y,rw,rh,col) for yy=y,y+rh-1 do for xx=x,x+rw-1 do p.set(xx,yy,col) end end end
  return p
end
local function paintPixels(m,x,y,image)
  local cw,ch=math.ceil(image.w/2),math.ceil(image.h/3)
  local weights={1,2,4,8,16}
  for row=0,ch-1 do
    local chars,fgs,bgs={},{},{}
    for col=0,cw-1 do
      local cell={}
      for dy=0,2 do for dx=0,1 do
        local px,py=col*2+dx,row*3+dy
        cell[#cell+1]=(image.data[py+1] and image.data[py+1][px+1]) or colors.white
      end end
      local bg=cell[6]; local counts={}; local fg=bg; local best=0
      for i=1,5 do local colr=cell[i]; if colr~=bg then counts[colr]=(counts[colr] or 0)+1; if counts[colr]>best then fg,best=colr,counts[colr] end end end
      local mask=0
      if fg~=bg then for i=1,5 do
        if cell[i]==fg or (cell[i]~=bg and distance(cell[i],fg)<distance(cell[i],bg)) then mask=mask+weights[i] end
      end end
      chars[#chars+1]=fg==bg and ' ' or string.char(128+mask)
      fgs[#fgs+1]=hexColor(fg); bgs[#bgs+1]=hexColor(bg)
    end
    m.setCursorPos(x,y+row); m.blit(table.concat(chars),table.concat(fgs),table.concat(bgs))
  end
end
function D.rotatedText(m,x,y,w,h,label,rotation,fg,bg)
  local image=pixels(w*2,h*3,bg)
  label=tostring(label):upper()
  local selected,glyphW,baseH=detailFont,5,7
  local function fits(gw,gh)
    local bw=#label*(gw+1)-1
    local ow=(rotation==90 or rotation==270) and gh or bw
    local oh=(rotation==90 or rotation==270) and bw or gh
    return ow<=image.w and oh<=image.h
  end
  if not fits(glyphW,baseH) then selected,glyphW,baseH=fineFont,4,7 end
  if not fits(glyphW,baseH) then selected,glyphW,baseH=font,3,5 end
  if not fits(glyphW,baseH) then return false end
  local baseW=#label*(glyphW+1)-1
  local outW=(rotation==90 or rotation==270) and baseH or baseW
  local outH=(rotation==90 or rotation==270) and baseW or baseH
  local ox=math.floor((image.w-outW)/2); local oy=math.floor((image.h-outH)/2)
  for i=1,#label do
    local shape=selected[label:sub(i,i)]
    assert(shape,'Missing button glyph')
    for row=0,baseH-1 do for col=0,glyphW-1 do if shape[row+1]:sub(col+1,col+1)=='1' then
      local px,py=(i-1)*(glyphW+1)+col,row; local rx,ry
      if rotation==90 then rx,ry=baseH-1-py,px
      elseif rotation==180 then rx,ry=baseW-1-px,baseH-1-py
      elseif rotation==270 then rx,ry=py,baseW-1-px
      else rx,ry=px,py end
      image.set(ox+rx,oy+ry,fg)
    end end end
  end
  paintPixels(m,x,y,image)
  return true
end
function D.rotatedButton(m,x,y,w,h,label,rotation,bg)
  return D.rotatedText(m,x,y,w,h,label,rotation,colors.white,bg)
end
local suits={
  {'01010','11111','11111','01110','00100'},
  {'00100','01110','11111','01110','00100'},
  {'00100','01110','11111','00100','01110'},
  {'00100','01110','11111','10101','01110'},
}
local tinySuits={
  {'101','111','010'}, {'010','111','010'},
  {'010','111','010'}, {'010','111','111'},
}
local pipLayouts={
  [2]={{0,1},{0,5}}, [3]={{0,1},{0,3},{0,5}},
  [4]={{-1,1},{1,1},{-1,5},{1,5}}, [5]={{-1,1},{1,1},{0,3},{-1,5},{1,5}},
  [6]={{-1,1},{1,1},{-1,3},{1,3},{-1,5},{1,5}},
  [7]={{-1,1},{1,1},{0,2},{-1,3},{1,3},{-1,5},{1,5}},
  [8]={{-1,1},{1,1},{0,2},{-1,3},{1,3},{0,4},{-1,5},{1,5}},
  [9]={{-1,1},{1,1},{-1,2},{1,2},{0,3},{-1,4},{1,4},{-1,5},{1,5}},
  [10]={{-1,1},{1,1},{0,1.5},{-1,2},{1,2},{-1,4},{1,4},{0,4.5},{-1,5},{1,5}},
}
-- Stylised double-headed court figures, using classic playing-card colours.
local court={
  [11]={'..BBBBB..','.BBYYYBB.','..KYYYK..','..KWWWK..','..KWKWK..','..KWWWK..','...KKK...','.RRYBYRR.','RBBBYBBBR','RBYBYBYBR','.BRRYRRB.','..BBYBB..'},
  [12]={'.Y.Y.Y.Y.','..YYYYY..','.RYYYYYR.','..KWWWK..','..KWKWK..','..KWWWK..','...KKK...','.BBYRYBB.','BBRRYRRBB','RBYBYBYBR','.RRBYBRR.','..BBYBB..'},
  [13]={'.Y.Y.Y.Y.','.YYYYYYY.','.KYYKYYK.','..KWWWK..','..KWKWK..','..KWWWK..','...KKK...','.RRRBRRR.','RBBBYBBBR','RBYBYBYBR','.RRBYBRR.','..BBYBB..'},
}
local courtColors={B=colors.blue,R=colors.red,Y=colors.yellow,K=colors.black,W=colors.white}
local cornerRanks={
  ['2']={'01110','11011','00011','00110','01100','11000','11111'},
  ['3']={'11110','00011','00011','01110','00011','00011','11110'},
  ['4']={'00011','00111','01111','11011','11111','00011','00011'},
  ['5']={'11111','11000','11000','11110','00011','00011','11110'},
  ['6']={'01110','11000','11000','11110','11011','11011','01110'},
  ['7']={'11111','00011','00110','00110','01100','01100','01100'},
  ['8']={'01110','11011','11011','01110','11011','11011','01110'},
  ['9']={'01110','11011','11011','01111','00011','00011','01110'},
  ['10']={'10111','10101','10101','10101','10101','10101','10111'},
  A={'01110','11011','11011','11111','11011','11011','11011'},
  J={'01111','00011','00011','00011','11011','11011','01110'},
  Q={'01110','11011','11011','11011','11111','01110','00011'},
  K={'11011','11110','11100','11100','11110','11011','11011'},
}
local function drawShape(image,shape,x,y,color,scale,invert)
  local sh,sw=#shape,#shape[1]
  for row=0,sh-1 do for col=0,sw-1 do
    local sx=invert and (sw-col) or (col+1)
    local sy=invert and (sh-row) or (row+1)
    if shape[sy]:sub(sx,sx)=='1' then image.rect(x+col*scale,y+row*scale,scale,scale,color) end
  end end
end
function D.tableOrnament(m,x,y,suit)
  local image=pixels(24,18,colors.green)
  local function line(x1,y1,x2,y2,color)
    local dx,dy=math.abs(x2-x1),math.abs(y2-y1)
    local sx,sy=x1<x2 and 1 or -1,y1<y2 and 1 or -1
    local err=dx-dy
    while true do
      image.set(x1,y1,color)
      if x1==x2 and y1==y2 then break end
      local e=2*err
      if e>-dy then err=err-dy; x1=x1+sx end
      if e<dx then err=err+dx; y1=y1+sy end
    end
  end
  -- Gold diamond, curved flourishes and an inset playing-card suit.
  local gold,highlight=colors.yellow,colors.orange
  line(12,1,22,8,gold); line(22,8,12,16,gold)
  line(12,16,1,8,gold); line(1,8,12,1,gold)
  for _,p in ipairs({{0,2},{1,1},{2,1},{3,2},{0,15},{1,16},{2,16},{3,15},
                      {20,2},{21,1},{22,1},{23,2},{20,15},{21,16},{22,16},{23,15},
                      {5,3},{18,3},{5,14},{18,14}}) do image.set(p[1],p[2],highlight) end
  drawShape(image,suits[suit],9,6,suit<=2 and colors.red or colors.black,1,false)
  paintPixels(m,x,y,image)
end
local function cardImage(card,w,h,folded,compact)
  local image=pixels(w,h,colors.white)
  if not card then
    local base=folded and colors.gray or colors.blue
    local accent=folded and colors.lightGray or colors.lightBlue
    image.rect(1,1,w-2,h-2,base)
    for y=2,h-3 do for x=2,w-3 do
      if (x+y)%6==0 or (x-y)%6==0 then image.set(x,y,accent) end
    end end
    return image
  end
  if card.joker then
    local star={'10101','01110','11111','01110','10101'}
    drawShape(image,cornerRanks.J,1,2,colors.red,1,false)
    drawShape(image,cornerRanks.J,w-6,h-9,colors.red,1,true)
    drawShape(image,star,1,10,colors.blue,1,false)
    drawShape(image,star,w-6,h-15,colors.blue,1,true)
    if not compact and w>=20 and h>=26 then
      local letters={J=font.J,O=font.O,K=font.K,E={'111','100','110','100','111'},R=font.R}
      local label='JOKER'; local x=math.floor((w-19)/2); local y=math.floor((h-5)/2)
      for i=1,#label do drawShape(image,letters[label:sub(i,i)],x+(i-1)*4,y,i%2==0 and colors.blue or colors.red,1,false) end
    end
    return image
  end
  local ink=card.suit<=2 and colors.red or colors.black
  local rank=({[14]='A',[13]='K',[12]='Q',[11]='J'})[card.rank] or tostring(card.rank)
  local scale=(w>=22 and h>=33) and 2 or 1
  if cornerRanks[rank] then scale=1 end
  local rankShape=cornerRanks[rank] or font[rank]
  local rankW=#rankShape[1]*scale
  local rankH=#rankShape*scale
  local topX,topY=1,2
  drawShape(image,rankShape,topX,topY,ink,scale,false)
  drawShape(image,rankShape,w-topX-rankW,h-topY-rankH,ink,scale,true)
  local cornerSuit=(w>=22 and h>=33) and suits[card.suit] or tinySuits[card.suit]
  local suitW=#cornerSuit[1]
  local suitY=topY+rankH+1
  drawShape(image,cornerSuit,topX,suitY,ink,1,false)
  drawShape(image,cornerSuit,w-topX-suitW,h-suitY-#cornerSuit,ink,1,true)
  -- The small seat cards have room for the two corner indices, but not a
  -- full central pip layout without obscuring those indices.
  if compact then return image end
  if card.rank==14 then
    local suitScale=(w>=18 and h>=27) and 2 or 1
    local size=5*suitScale
    drawShape(image,suits[card.suit],math.floor((w-size)/2),math.floor((h-size)/2),ink,suitScale,false)
  elseif card.rank>=11 then
    local art=court[card.rank]; local artWidth=#art[1]; local left=math.floor((w-artWidth)/2)
    local half=math.min(#art,math.floor((h-7)/2)); local top=math.floor(h/2)-half
    for row=0,half-1 do
      local src=math.floor(row*#art/half)+1
      for col=0,artWidth-1 do
        local color=courtColors[art[src]:sub(col+1,col+1)]
        if color then
          image.set(left+col,top+row,color)
          image.set(w-1-(left+col),h-1-(top+row),color)
        end
      end
    end
  else
    -- Dense cards use smaller individual pips so neighbouring symbols do not merge.
    local shape=(w>=22 and h>=33 and card.rank<=6) and suits[card.suit] or tinySuits[card.suit]
    local size=#shape
    local top=math.max(3,math.floor(h*0.18)); local bottom=h-size-top
    local ys={} for i=1,5 do ys[i]=math.floor(top+(bottom-top)*(i-1)/4+0.5) end
    local middle=math.floor((w-size)/2)
    local side=math.max(2,math.ceil(size/2))
    if card.rank==10 and h>=33 then
      -- Four paired rows and two centre pips, with a gap between every pip.
      for _,py in ipairs({5,13,h-16,h-8}) do
        drawShape(image,shape,middle-side,py,ink,1,py>math.floor(h/2))
        drawShape(image,shape,middle+side,py,ink,1,py>math.floor(h/2))
      end
      for _,py in ipairs({9,h-12}) do drawShape(image,shape,middle,py,ink,1,py>math.floor(h/2)) end
    else
      for _,pip in ipairs(pipLayouts[card.rank]) do
        local index=pip[2]
        local py=index%1==0 and ys[index] or math.floor((ys[math.floor(index)]+ys[math.ceil(index)])/2)
        drawShape(image,shape,middle+pip[1]*side,py,ink,1,py>math.floor(h/2))
      end
    end
  end
  return image
end
function D.bigCard(m,x,y,c,w,h)
  if w<9 or h<9 then D.card(m,x,y,c); return end
  paintPixels(m,x,y,cardImage(c,w*2,h*3,false))
end
-- A turn in five frames: back, narrow back, edge, narrow face, face.
function D.flipCard(m,x,y,c,w,h,frame)
  if w<9 or h<9 then D.card(m,x,y,frame>=4 and c or nil); return end
  local fullWidth,fullHeight=w*2,h*3
  local widths={fullWidth,math.max(1,math.floor(fullWidth*0.55)),1,math.max(1,math.floor(fullWidth*0.55)),fullWidth}
  local shown=math.max(1,math.min(5,frame))
  local source=cardImage(shown>=4 and c or nil,fullWidth,fullHeight,false)
  local image=pixels(fullWidth,fullHeight,colors.green)
  local narrow=widths[shown]; local left=math.floor((fullWidth-narrow)/2)
  for py=0,fullHeight-1 do for px=0,narrow-1 do
    local from=math.floor(px*fullWidth/narrow)
    image.set(left+px,py,source.data[py+1][from+1])
  end end
  paintPixels(m,x,y,image)
end
-- Rotate the actual square subpixels, rather than rotating character cells.
function D.seatCard(m,x,y,c,rotation,folded)
  rotation=rotation or 0
  local source=cardImage(c,12,24,folded,true)
  local rw,rh=(rotation==90 or rotation==270) and source.h or source.w,(rotation==90 or rotation==270) and source.w or source.h
  local result=pixels(math.ceil(rw/2)*2,math.ceil(rh/3)*3,colors.green)
  for sy=0,source.h-1 do for sx=0,source.w-1 do
    local dx,dy
    if rotation==90 then dx,dy=source.h-1-sy,sx
    elseif rotation==180 then dx,dy=source.w-1-sx,source.h-1-sy
    elseif rotation==270 then dx,dy=sy,source.w-1-sx
    else dx,dy=sx,sy end
    result.set(dx,dy,source.data[sy+1][sx+1])
  end end
  paintPixels(m,x,y,result)
end
function D.cardName(c)
  if c.joker then return 'Joker' end
  local rank=({[14]='A',[13]='K',[12]='Q',[11]='J'})[c.rank] or tostring(c.rank)
  return rank..' '..suitName[c.suit]
end
function D.button(m,x,y,w,label,color)
  local bg=color or colors.gray
  if w<3 then D.text(m,x,y,tostring(label):sub(1,w),colors.white,bg); return end
  local inner=w-2
  local caption=tostring(label):sub(1,inner)
  local left=math.floor((inner-#caption)/2)
  local frame=bg==colors.gray and colors.lightGray or colors.yellow
  D.text(m,x,y,'[',frame,bg)
  D.text(m,x+1,y,string.rep(' ',left)..caption..string.rep(' ',inner-left-#caption),colors.white,bg)
  D.text(m,x+w-1,y,']',frame,bg)
end
return D
