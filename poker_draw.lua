-- Shared monitor drawing helpers. ComputerCraft font uses CP437 suit glyphs.
local D={}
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
function D.cardName(c)
  local rank=({[14]='A',[13]='K',[12]='Q',[11]='J'})[c.rank] or tostring(c.rank)
  return rank..' '..suitName[c.suit]
end
function D.button(m,x,y,w,label,color)
  local text=' '..label..' '; text=text:sub(1,w); local left=math.floor((w-#text)/2)
  D.text(m,x,y,string.rep(' ',left)..text..string.rep(' ',w-left-#text),colors.white,color or colors.gray)
end
return D
