-- POKER_RELEASE=8x6-1
-- Six-seat Advanced Monitor. Coordinates here are 2 x 3 subpixels per text cell.
-- Cards, palette, timing and pointing glove adapted from Aziankevvv's Blackjack-8x6.
-- Adapted for six-player Hold'em in December 2026. See LICENSE-Blackjack.txt (GPLv3).
-- The main computer owns all state. This module only paints a public view.
local F={}
local floor,ceil,min,max,abs=math.floor,math.ceil,math.min,math.max,math.abs
local function round(x) return floor(x+0.5) end
local function ease(t) return t*t*(3-2*t) end
local function mix(a,b,u) return round(a+(b-a)*u) end
local function amount(n) return string.format('%.0f',n) end
-- Palette codes are the hexadecimal digits used by monitor.blit.
local ivory,gold,skin,sky,cream,mint,rose,slate,muted,teal,navy,blue,wood,felt,red,ink =
    "0","1","2","3","4","5","6","7","8","9","a","b","c","d","e","f"
local palette={0xfff9ea,0xe5ae51,0xe89c62,0x89d7ee,0xffe6a3,0x70e2ae,0xffc98d,0x20444a,
    0x92b7b0,0x105e52,0x0a2329,0x2556a5,0x845137,0x084f45,0xc93241,0x08151b}
F.palette=palette
local unpackRow=table.unpack or unpack
local function pixels(w,h,bg,src)
    local p={w=w,h=h,data={}}
    for y=1,h do
        local r=src and {unpackRow(src.data[y])} or {}
        if bg then for x=1,w do r[x]=bg end end
        p.data[y]=r
    end
    function p.set(x,y,c)
        if x>=0 and x<w and y>=0 and y<h then p.data[y+1][x+1]=c end
    end
    function p.rect(x,y,rw,rh,c)
        for j=y,y+rh-1 do for i=x,x+rw-1 do p.set(i,j,c) end end
    end
    return p
end
local function shape(p,pattern,x,y,c,k,flip)
    local h,w=#pattern,#pattern[1]
    for j=0,h-1 do
        local line=pattern[flip and h-j or j+1]
        for i=0,w-1 do
            local col=flip and w-i or i+1
            if line:sub(col,col)=="1" then p.rect(x+i*k,y+j*k,k,k,c) end
        end
    end
end

local font={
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
font.G={"01110","10001","10000","10111","10001","10001","01110"}
font.J={"00111","00010","00010","00010","00010","10010","01100"}
font.K={"10001","10010","10100","11000","10100","10010","10001"}
font.M={"10001","11011","10101","10101","10001","10001","10001"}
font.P={"11110","10001","10001","11110","10000","10000","10000"}
font.Q={"01110","10001","10001","10001","10101","10010","01101"}
font.U={"10001","10001","10001","10001","10001","10001","01110"}
font.V={"10001","10001","10001","10001","10001","01010","00100"}
font.W={"10001","10001","10001","10101","10101","10101","01010"}
font.X={"10001","10001","01010","00100","01010","10001","10001"}
font.Y={"10001","10001","01010","00100","00100","00100","00100"}
font.Z={"11111","00001","00010","00100","01000","10000","11111"}
font["<"]={"00001","00010","00100","01000","00100","00010","00001"}
-- Hearts, diamonds, clubs and spades with opposite indices and mirrored courts.
local suits={
  {"01010","11111","11111","01110","00100"},
  {"00100","01110","11111","01110","00100"},
  {"00100","01110","10101","11111","00100","01110"},
  {"00100","01110","11111","11111","10101","00100","01110"},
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
local courtColors={B=blue,R=red,Y=gold,K=ink,W=ivory,P=skin}
local portraits={
    [11]={
        "....BBBBBB....","...BBBBBBBB.Y.","...YYYYYYYY.W.","...KKWWWWKK.W.",
        "...KKWKWWKK.W.","...KKWWWWKK.W.","...KKWRRWKK.W.","....KPPPPK..W.",
        "...BBRWWRBB.W.","..BBYBRRBYBBY.",".BBYBRYYRBYBBB","RBYBRYBBYRBYYR",
        "YBRYBYRRYBYRBY","BRYBBYBBYBBYRB",
    },
    [12]={
        "...Y..YY..Y...","...YYRYYRYY...","...YYYYYYYY...","..RRWWWWWWRR..",
        "..RYWKKWKKYR..","..RYWWWWWWYR..","..RYWWRRWWYR..","..RYYWWWWYYR..",
        "...YYBBBBYY...","..BBYRRRRYBB..",".BBRBYRRYBRBB.","YRRRBBYYBBRRRY",
        "YRYRRBWWBRRYRY","YYBYYRBBRYYBYY",
    },
    [13]={
        "..Y...YY...Y..","..YY.YRRY.YY..","..YYYYYYYYYY..","..YBBYRRYBBY..",
        "...KWWWWWWK...","..KKWKKWKKKK..","..KKWWWWWWKK..","..KKWKKKKWKK..",
        "...KKKWWKKK...","....KKKKKK....",".RRRYRKKRYRRR.","RBBRRYRRYRRBBR",
        "YBYYRBRRBRYYBY","RYBBYYBBYYBBYR",
    },
}
local function portrait(p,rank)
    local art=portraits[rank]
    local left=floor((p.w-28)/2)
    local half=floor((p.h-4)/2)
    for j=0,half-1 do
        local row=art[floor(j*#art/half)+1]
        for i=1,#row do
            local color=courtColors[row:sub(i,i)]
            if color then
                local x,y=left+2*(i-1),2+j
                if (y>17 or x>=7) and (y>17 or x<=p.w-8) then
                    p.rect(x,y,2,1,color)
                    p.rect(p.w-x-2,p.h-y-1,2,1,color)
                end
            end
        end
    end
end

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

local smallPips={
    {"101","111","111","010"}, {"010","111","111","010"},
    {"010","111","101","010","111"}, {"010","111","111","101","010"},
}
local function joker(p)
    local cx,cy=floor(p.w/2),floor(p.h/2)
    if p.w<24 then
        shape(p,font.J,cx-3,2,red,1)
        shape(p,{"10001","10101","11111","01110","00100"},cx-3,cy-2,blue,1)
        shape(p,font.J,cx-3,p.h-9,red,1,true)
        return
    end
    for i=1,5 do
        local ch=("JOKER"):sub(i,i)
        shape(p,font[ch],2,2+(i-1)*8,red,1)
        shape(p,font[ch],p.w-7,p.h-9-(i-1)*8,red,1,true)
    end
    local art={"......Y......",".....RRR.....","..BBB.R.YYY..",".BBBBBRYYYYY.","Y.BBBRRRYYY.Y",
        "...RRRYYYY...","...KKKKKKK...","..YKWKWKWKY..","...KWWWWWK...","..BRKWRWKRY..",
        ".BBBRKKKRYYY.","Y.YYYBRBYYY.Y","...YRRBRRY...","....YBBBY....","......Y......"}
    for y,row in ipairs(art) do
        for x=1,#row do
            local c=courtColors[row:sub(x,x)]
            if c then p.rect(cx-12+(x-1)*2,cy-15+(y-1)*2,2,2,c) end
        end
    end
end
-- Single-dot contours keep the large aces distinct at the table's native pitch.
local function ace(p,suit,colour)
    local cx,cy=floor(p.w/2),floor(p.h/2)
    local scale=min(1,(p.w-12)/23,(p.h-12)/26)
    local function disk(x,y,r,u,v) return (x-u)^2+(y-v)^2<=r*r end
    for j=-13,13 do for i=-12,12 do
        local x,y=abs(i)/scale,j/scale
        local paint
        if suit==1 then
            paint=disk(x,y,6,5,-4) or (y>=-3 and y<12 and x<=(12-y)*0.77)
        elseif suit==2 then
            paint=x*1.35+abs(y)<=13
        else
            local stem=y>0 and y<=11 and x<=math.max(1,(y-6)*0.92)
            if suit==3 then paint=stem or disk(x,y,5,0,-6) or disk(x,y,5,6,1)
            else paint=stem or disk(x,y,5.6,5,2) or (y<3 and x<=(y+12)*0.77) end
        end
        if paint then p.set(cx+i,cy+j,colour) end
    end end
end
local function face(c,w,h)
    local p=pixels(w,h,ivory)
    if not c then
        p.rect(1,1,w-2,h-2,blue)
        for y=3,h-4 do for x=3,w-4 do
            if (x+y)%8==0 or (x-y)%8==0 then p.set(x,y,sky) end
        end end
        local cx,cy=floor(w/2),floor(h/2)
        for j=-5,5 do
            local r=5-abs(j)
            p.rect(cx-r,cy+j,r*2+1,1,gold)
            if r>0 then p.rect(cx-r+1,cy+j,2*r-1,1,navy) end
        end
        shape(p,suits[2],cx-2,cy-2,cream,1)
    else
        if c.joker then joker(p); return p end
        local colour=c.suit<=2 and red or ink
        local rank=({[14]="A",[13]="K",[12]="Q",[11]="J"})[c.rank] or tostring(c.rank)
        local sym=suits[c.suit]
        if h<=29 or w<18 then
            local symbol=h>=18 and sym or smallPips[c.suit]
            local start=floor((w-5)/2)
            shape(p,cornerRanks[rank],start,1,colour,1)
            if h<24 then
                shape(p,symbol,floor((w-#symbol[1])/2),floor((h-#symbol+8)/2),colour,1)
            else
                shape(p,sym,start,floor((h-#sym)/2),colour,1)
                shape(p,cornerRanks[rank],start,h-8,colour,1,true)
            end
            return p
        end
        shape(p,font[rank] or cornerRanks[rank],1,2,colour,1)
        shape(p,font[rank] or cornerRanks[rank],w-6,h-9,colour,1,true)
        shape(p,sym,1,10,colour,1)
        shape(p,sym,w-6,h-10-#sym,colour,1,true)
        if c.rank==14 then
            ace(p,c.suit,colour)
        elseif c.rank>=11 and w>=38 and h>=45 then
            portrait(p,c.rank)
        elseif c.rank>=11 then
            local art=court[c.rank]
            local scale=max(1,min(floor((w-10)/9),floor((h-4)/24)))
            local left=floor((w-9*scale)/2)
            for row,pattern in ipairs(art) do
                for i=1,#pattern do
                    local col=courtColors[pattern:sub(i,i)]
                    if col then
                        local x=left+(i-1)*scale
                        local y=floor(h/2)+(row-1-#art)*scale
                        p.rect(x,y,scale,scale,col)
                        p.rect(w-x-scale,h-y-scale,scale,scale,col)
                    end
                end
            end
        else
            local pip=sym
            if w<24 or (c.rank>=7 and h<47) then pip=smallPips[c.suit] end
            local side=min(7,max(2,floor((w-13-#pip[1])/2)))
            local mid=floor((w-#pip[1])/2)
            for _,pos in ipairs(pipLayouts[c.rank]) do
                local level=(pos[2]-1)/4
                if c.rank==10 then level=({[1]=0,[1.5]=0.2,[2]=0.4,[4]=0.6,[4.5]=0.8,[5]=1})[pos[2]] end
                local pad=h>=44 and 6 or 3
                local py=round(pad+(h-2*pad-#pip)*level)
                local px=mid+pos[1]*side
                if w<24 and pos[1]~=0 then
                    if level<0.5 then px=pos[1]<0 and 7 or w-5
                    elseif level>0.5 then px=pos[1]<0 and 2 or w-10 end
                end
                shape(p,pip,px,py,colour,1,level>0.5)
            end
        end
    end
    for _,x in ipairs({0,w-1}) do p.set(x,0,felt); p.set(x,h-1,felt) end
    return p
end
-- The extended index finger is centred over the active hand.
local glove={
    "      ###########     ",
    "      #bbbbbbbbb#     ",
    "      #bbbbbbbyb#     ",
    "      #bbbbbbbbb#     ",
    "     #############    ",
    "     #wwwwwwwwwww#    ",
    "     #yyyyyyyyyyy#    ",
    "     #############    ",
    "    #ppppppppppppa#   ",
    "   #pwwppppppppppa#   ",
    "  #pwwppppppppppppa#  ",
    " #pwwpppppppppppppa#  ",
    "#pwpappappppppppppa#  ",
    "#ppa#ppa#ppappppppa#  ",
    "#ppa#ppa#ppa#pppppa#  ",
    " #aa#ppa#ppa#ppa##a#  ",
    "  ###paa#ppa#ppa# #a# ",
    "     ### #aa#ppa#  ## ",
    "          ###ppa#     ",
    "            #ppa#     ",
    "            #ppa#     ",
    "            #ppa#     ",
    "            #ppa#     ",
    "            #paa#     ",
    "             ###      ",
}
local gloveColors={["#"]=ink,b=blue,y=gold,w=ivory,p=rose,a=skin}
local small={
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

font["'"]={"00100","00100","01000","00000","00000","00000","00000"}
font["/"]={"00001","00001","00010","00100","01000","10000","10000"}
font["-"]={"00000","00000","00000","11111","00000","00000","00000"}
small.M={"101","111","111","101","101"}
small.U={"101","101","101","101","111"}
small.P={"111","101","111","100","100"}
small.G={"111","100","101","101","111"}
small.Y={"101","101","010","010","010"}
small.W={"101","101","111","111","101"}
small.X={"101","101","010","101","101"}
small.V={"101","101","101","101","010"}
small["/"]={"001","001","010","100","100"}
small["-"]={"000","000","111","000","000"}
local function label(p,cx,y,s,color,maxWidth,tiny)
    local thin=tiny or (maxWidth and #s*6-1>maxWidth)
    local family,step=thin and small or font,thin and 4 or 6
    local x=floor(cx-(#s*step-1)/2)
    for i=1,#s do
        local pattern=assert(family[s:sub(i,i)],"Unknown letter in "..s)
        shape(p,pattern,x+(i-1)*step,y+(thin and 1 or 0),color,1)
    end
end
local function panel(p,x,y,w,h,cut,c)
    for j=0,h-1 do
        local trim=max(0,cut-min(j,h-1-j))
        p.rect(x+trim,y+j,w-trim*2,1,c)
    end
end
local function diamond(p,x,y,r,c)
    for j=-r,r do
        local d=r-abs(j)
        p.rect(x-d,y+j,2*d+1,1,c)
    end
end
local function chip(p,x,y,c)
    for j=-6,6 do for i=-6,6 do
        local r=i*i+j*j
        if r<=42 then
            local edge=abs(j)<=1 or abs(i)<=1 or abs(abs(i)-abs(j))==0
            p.set(x+i,y+j,r<=10 and c or r<=18 and ink or edge and cream or c)
        end
    end end
end
local function paste(p,im,x,y)
    for j=1,im.h do
        local dest=p.data[y+j]
        if dest then
            local src=im.data[j]
            for i=max(1,1-x),min(im.w,p.w-x) do
                if src[i] then dest[x+i]=src[i] end
            end
        end
    end
end
-- Rotation in screen coordinates. A seat is authored from its owner's viewpoint.
local function rotate(im,q)
    if q==0 then return im end
    local w,h=im.w,im.h
    local out=pixels(q==2 and w or h,q==2 and h or w)
    for j=1,h do for i=1,w do
        local c=im.data[j][i]
        if q==1 then out.data[i][h+1-j]=c
        elseif q==2 then out.data[h+1-j][w+1-i]=c
        else out.data[w+1-i][j]=c end
    end end
    return out
end
-- CC's sixth dot is always the background. Choose a representative foreground
-- for the other five dots, retaining single-pixel strokes and transparent edges.
local function cell(a,b,c,d,e,bg)
    if a==bg and b==bg and c==bg and d==bg and e==bg then return " ",bg,bg end
    local bits=(a~=bg and 1 or 0)+(b~=bg and 2 or 0)+(c~=bg and 4 or 0)
              +(d~=bg and 8 or 0)+(e~=bg and 16 or 0)
    local fg=a~=bg and a or b~=bg and b or c~=bg and c or d~=bg and d or e
    if b~=bg and (b==c or b==d or b==e) then fg=b
    elseif c~=bg and (c==d or c==e) then fg=c
    elseif d~=bg and d==e then fg=d end
    return string.char(128+bits),fg,bg
end
local function compile(p)
    local rows={}
    for y=1,p.h,3 do
        local a,b,c=p.data[y],p.data[y+1],p.data[y+2]
        local t,fg,bg={},{},{}
        for x=1,p.w,2 do
            local i=(x+1)/2
            t[i],fg[i],bg[i]=cell(a[x],a[x+1],b[x],b[x+1],c[x],c[x+1])
        end
        rows[#rows+1]={table.concat(t),table.concat(fg),table.concat(bg)}
    end
    return rows
end
local function paint(m,rows,x,y)
    for n,r in ipairs(rows) do m.setCursorPos(x,y+n-1); m.blit(r[1],r[2],r[3]) end
end
-- Compose only the moving sprite's rectangle on top of the cached table.
local function overlay(m,base,im,x,y)
    local x0,y0=x-x%2,y-y%3
    local patch=pixels(ceil((im.w+x-x0)/2)*2,ceil((im.h+y-y0)/3)*3)
    for j=1,patch.h do
        local src=base.data[j+y0]
        for i=1,patch.w do patch.data[j][i]=src and src[i+x0] or felt end
    end
    paste(patch,im,x-x0,y-y0)
    paint(m,compile(patch),x0/2+1,y0/3+1)
end

local function backdrop(w,h,cw,ch)
    local p=pixels(w,h,ink)
    local cx,cy=floor(w/2),floor(h/2)
    panel(p,1,1,w-2,h-2,10,wood)
    panel(p,2,2,w-4,h-4,9,gold)
    panel(p,3,3,w-6,h-6,9,navy)
    panel(p,6,6,w-12,h-12,9,gold)
    panel(p,7,7,w-14,h-14,9,felt)
    for y=8,h-9 do for x=8,w-9 do
        local a,b=abs(x-cx),abs(y-cy)
        if p.data[y+1][x+1]==felt then
            if (a+b)%24==0 or (a-b)%24==0 then p.set(x,y,teal) end
            if a%24==0 and b%24==0 then p.set(x,y,muted) end
        end
    end end
    -- Double stitched rail, corner suit medallions and a five-card recess.
    for i=16,w-17,4 do p.set(i,4,wood); p.set(i,h-5,wood) end
    for i=16,h-17,4 do p.set(4,i,wood); p.set(w-5,i,wood) end
    for n,v in ipairs({{14,14},{w-15,14},{14,h-15},{w-15,h-15}}) do
        diamond(p,v[1],v[2],11,gold); diamond(p,v[1],v[2],10,navy)
        shape(p,suits[n],v[1]-5,v[2]-#suits[n],n<=2 and rose or cream,2)
    end
    local bw=5*cw+16
    panel(p,cx-bw/2-4,cy-floor(ch/2)-5,bw+8,ch+11,5,teal)
    panel(p,cx-bw/2-3,cy-floor(ch/2)-4,bw+6,ch+9,4,navy)
    local span=round(w*0.625)-86
    local titleY=h>=213 and 16 or 10
    -- Leave clear fields for the one-dot type.
    panel(p,cx-floor(span/2)+1,titleY-5,span-2,36,6,felt)
    panel(p,cx-floor(span/2)+1,h-46,span-2,36,6,felt)
    label(p,cx,titleY,'TEXAS',cream)
    for _,side in ipairs({-1,1}) do
        local len=floor(span/2)-24
        if len>0 then
            p.rect(side<0 and cx-20-len or cx+20,titleY+3,len,1,gold)
            diamond(p,cx+side*(20+len),titleY+3,2,gold)
        end
    end
    if span>=91 then
        local word="HOLD'EM"
        for i=1,#word do shape(p,font[word:sub(i,i)],cx-41+(i-1)*12,titleY+12,ivory,2) end
    else label(p,cx,titleY+12,"HOLD'EM",ivory) end
    return p
end
local function cardKey(c) return not c and "back" or c.joker and "joker" or c.suit..":"..c.rank end
local function artwork(self,c,w,h)
    local key=cardKey(c).."/"..w.."/"..h
    if not self.art[key] then self.art[key]=face(c,w,h) end
    return self.art[key]
end
-- Blackjack's perspective squeeze, edge glint and slight lift at half-turn.
local function turning(self,c,w,h,u)
    local back=u<0.5
    local src=artwork(self,not back and c or nil,w,h)
    if abs(u-0.5)<0.065 then u=0.5 end
    local angle=math.pi*u
    local width=max(1,round(abs(math.cos(angle))*w))
    local start=floor((w-width)/2)
    local p=pixels(w,h)
    for i=0,width-1 do
        local t=(i+0.5)/width
        local trim=round(math.sin(angle)*(1+(back and t or 1-t)*2))
        for j=trim,h-trim-1 do
            local sy=floor((j-trim)*h/(h-2*trim))
            p.set(start+i,j,width<=2 and cream or src.data[sy+1][floor(t*w)+1])
        end
    end
    return p
end
local hand=pixels(22,25)
for y,row in ipairs(glove) do
    for x=1,#row do hand.set(x-1,y-1,gloveColors[row:sub(x,x)]) end
end
local hands={}
for q=0,3 do hands[q]=rotate(hand,q) end

-- Clockwise from bottom left. The two pairs sit at 1.5 and 6.5 blocks.
F.order={1,6,5,4,3,2}
function F.new(cols,rows)
    local w,h=cols*2,rows*3
    if w<252 or h<180 then return nil end
    local cw=2*floor(min((w-126)/5,h*0.18)/2)
    local ch=cw*3/2
    local cx,cy=floor(w/2),floor(h/2)
    local self={w=w,h=h,cw=cw,ch=ch,art={},seats={},cx=cx,cy=cy,
        bx=cx-(5*cw+16)/2,by=cy-floor(ch/2),back=backdrop(w,h,cw,ch)}
    local left=round(w*1.5/8)
    local function add(index,x,y,q)
        local sw,sh=q%2==0 and 82 or 51,q%2==0 and 51 or 82
        self.seats[F.order[index]]={x=x,y=y,q=q,w=sw,h=sh}
    end
    add(1,left-41,h-52,0)
    add(2,1,cy-41,1)
    add(3,left-41,1,2)
    add(4,w-left-41,1,2)
    add(5,w-52,cy-41,3)
    add(6,w-left-41,h-52,0)
    return self
end
function F.seatAt(self,x,y)
    local px,py=x*2-1,y*3-2
    for n,s in ipairs(self.seats) do
        if px>=s.x and px<s.x+s.w and py>=s.y and py<s.y+s.h then return n end
    end
end
function F.startHit(self,x,y)
    local px,py=x*2-1,y*3-2
    for _,s in ipairs(self.seats) do
        if px>=s.x-1 and px<s.x+s.w+1 and py>=s.y-1 and py<s.y+s.h+1 then
            local q=s.q
            if (q==0 and py>=s.y+33) or (q==2 and py<s.y+18)
                or (q==1 and px<s.x+18) or (q==3 and px>=s.x+33) then return true end
        end
    end
    return false
end
local function slot(s,i)
    local x,y=5+(i-1)*20,4
    if s.q==0 then return s.x+x,s.y+y end
    if s.q==1 then return s.x+51-y-27,s.y+x end
    if s.q==2 then return s.x+82-x-18,s.y+51-y-27 end
    return s.x+y,s.y+82-x-18
end
local function cashText(p,cx,y,text,color)
    if #text<=8 then label(p,cx,y,text,color,34)
    else
        local first=#text-6
        label(p,cx,y-3,text:sub(1,first),color,34,true)
        label(p,cx,y+3,text:sub(first+1),color,34,true)
    end
end
local function plaque(self,n,v,active,start)
    local p=pixels(82,51)
    local winner=v.win and v.win>0
    local edge=active and cream or winner and mint or v.stack and gold or teal
    panel(p,0,0,82,51,6,ink)
    panel(p,1,1,80,49,5,edge)
    panel(p,2,2,78,47,5,navy)
    panel(p,3,34,76,14,3,active and gold or winner and mint or slate)
    if v.playing then
        for i=1,2 do
            local x=5+(i-1)*20
            panel(p,x,4,18,27,1,ink)
            if i<=(v.count or 2) and not v.turning then
                if v.folded then
                    panel(p,x+1,5,16,25,1,slate)
                    for k=-4,4 do p.set(x+9+k,17+k,muted); p.set(x+9+k,17-k,muted) end
                else
                    local faceUp=v.cards and v.cards[i]
                    paste(p,artwork(self,faceUp,18,27),x,4)
                end
            end
        end
    else
        chip(p,14,16,v.stack and mint or blue)
        chip(p,24,20,v.stack and gold or teal)
        chip(p,34,15,v.stack and red or blue)
    end
    if v.stack then
        cashText(p,61,7,'$'..amount(v.stack),ivory)
        p.rect(46,17,30,1,slate)
        local status=v.sit and 'PAUSED' or v.folded and 'FOLD' or winner and '+'..amount(v.win)
            or v.win and (v.win==0 and 'EVEN' or amount(v.win))
            or v.allin and 'ALL IN' or v.playing and (v.total>0 and 'IN '..amount(v.total) or 'IN 0') or 'READY'
        if #status>8 and v.total and status:sub(1,3)=='IN ' then status='$'..amount(v.total) end
        cashText(p,61,21,status,winner and mint or v.folded and muted or cream)
    else
        label(p,61,14,v.disabled and 'SETUP' or 'OPEN',v.disabled and muted or mint,34)
    end
    if start then
        label(p,23,37,'TABLE '..n,winner and ink or ivory,37)
        panel(p,41,35,36,12,2,winner and navy or mint)
        label(p,59,37,'START',winner and ivory or ink)
    else
        label(p,35,37,'TABLE '..n,(active or winner) and ink or ivory)
        local role=v.dealer and "D" or v.sb and "SB" or v.bb and "BB"
        if role then
            panel(p,59,35,17,12,3,v.dealer and cream or navy)
            label(p,68,37,role,v.dealer and ink or cream)
        end
    end
    return rotate(p,self.seats[n].q)
end
local function ribbon(p,x,y,text,fg)
    local w=max(78,min(124,#text*6+19))
    panel(p,x-floor(w/2),y,w,17,6,gold)
    panel(p,x-floor(w/2)+1,y+1,w-2,15,6,navy)
    label(p,x,y+5,text,fg,w-14)
    diamond(p,x-floor(w/2)+5,y+8,1,gold)
    diamond(p,x+floor(w/2)-6,y+8,1,gold)
end
local function baseFrame(self,v)
    local w,h,cx,cy=self.w,self.h,self.cx,self.cy
    local p=pixels(w,h,nil,self.back)
    local top=self.by
    local bottom=top+self.ch
    local stage=v.dealing and 'DEALING' or v.stage
    local head=v.pot and stage..'  POT $'..amount(v.pot) or 'TEXAS POKER'
    if not v.pot then head=v.count..' / 6 SEATED' end
    ribbon(p,cx,top-27,head,cream)
    local status=v.setup and v.result or v.remaining and (v.result or 'NEXT HAND')..'  '..v.remaining..'S' or
        v.dealing and 'DEALING' or v.flip and 'REVEALING' or
        v.turn and ('TABLE '..v.turn..' TO ACT') or v.result or (v.count<2 and 'JOIN TO PLAY' or 'READY')
    ribbon(p,cx,bottom+10,status,v.turn and cream or mint)
    -- Shoe, blind levels and wild-card setting stay visible from the lobby onward.
    local sy=h-42
    local span=round(w*0.625)-84
    local dx=floor(span/4)+6
    label(p,cx-dx,sy+4,'BLINDS',muted,span/2-14)
    label(p,cx-dx,sy+16,v.blinds,ivory,span/2-14)
    label(p,cx+dx,sy+4,'JOKER',muted,span/2-14)
    label(p,cx+dx,sy+16,v.joker and 'ON' or 'OFF',v.joker and mint or cream)
    for k=2,0,-1 do paste(p,artwork(self,nil,16,24),cx-9+k*2,sy+k*2) end
    for n,s in ipairs(self.seats) do
        paste(p,plaque(self,n,v.seats[n],v.turn==n,v.start),s.x,s.y)
    end
    for i=1,5 do
        local x=self.bx+(i-1)*(self.cw+4)
        panel(p,x+2,top+2,self.cw,self.ch,2,ink)
        if not v.flip or i~=v.flip.index then
            paste(p,artwork(self,v.board[i],self.cw,self.ch),x,top)
        else panel(p,x,top,self.cw,self.ch,2,felt) end
    end
    return p
end
local function flight(self,m,x,y,w,h,q,t)
    local u=ease(t)
    local px=mix(self.cx-9,x,u)
    local py=mix(self.h-42,y,u)-round(9*math.sin(math.pi*t))
    local src=artwork(self,nil,w,h)
    local pw,ph=mix(16,w,u),mix(24,h,u)
    local card=pixels(pw,ph)
    for j=0,ph-1 do for i=0,pw-1 do
        card.set(i,j,src.data[floor(j*h/ph)+1][floor(i*w/pw)+1])
    end end
    overlay(m,self.base,rotate(card,q),px,py)
end
local function point(self,m,n,from,t,clock)
    local s=self.seats[n]
    local function target(slot)
        local q=slot.q
        if q==0 then return slot.x+7,slot.y-27 end
        if q==2 then return slot.x+53,slot.y+53 end
        -- At the ends of the table use the corners, keeping all five ranks readable.
        if q==1 then return slot.x+52,slot.y-11 end
        return slot.x-26,slot.y+slot.h-11
    end
    local x,y=target(s)
    local bob=round(1.5+1.5*math.sin(clock/185))
    if from and from~=n and t<1 then
        local ox,oy=target(self.seats[from])
        local u=ease(t)
        x=mix(ox,x,u); y=mix(oy,y,u)-round(5*math.sin(math.pi*t))
        bob=0
    end
    local q=s.q
    if q==1 then x=x+bob elseif q==3 then x=x-bob
    else y=y+(q==0 and -bob or bob) end
    overlay(m,self.base,hands[q],x,y)
end
function F.draw(self,m,v)
    -- Reuse the static scene during motion. Only the moving rectangle is rasterised.
    if v.key~=self.key then
        self.base=baseFrame(self,v)
        self.rows=compile(self.base)
        self.key=v.key
    end
    paint(m,self.rows,1,1)
    if v.deal then
        local s=self.seats[v.deal.seat]
        local x,y=slot(s,v.deal.index)
        flight(self,m,x,y,18,27,s.q,v.deal.u)
    elseif v.flip then
        local x=self.bx+(v.flip.index-1)*(self.cw+4)
        local t=v.flip.u
        if t<0.45 then flight(self,m,x,self.by,self.cw,self.ch,0,t/0.45)
        else overlay(m,self.base,turning(self,v.flip.card,self.cw,self.ch,(t-0.45)/0.55),x,self.by) end
    elseif v.show then
        for n,r in ipairs(v.seats) do if r.turning then
            local s=self.seats[n]
            for i,c in ipairs(r.cards) do
                local x,y=slot(s,i)
                overlay(m,self.base,rotate(turning(self,c,18,27,v.show),s.q),x,y)
            end
        end end
    elseif v.turn then point(self,m,v.turn,v.previous,v.move,v.now) end
end
return F
