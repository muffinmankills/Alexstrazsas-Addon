local _,L=...
local U,f=L.ui,L.f
local B,T=U.button,U.label
local accent,ice,muted=nil,nil,"b9cddd"
local function pct(v) return v and ("%.0f%%"):format(v) or "—" end
local function dur(v) return v and ("%d:%02d"):format(math.floor(v/60),math.floor(v%60)) or "—" end
local function short(v)
    if not v then return "—" end
    if v>=1000000 then return ("%.1fM"):format(v/1000000) end
    if v>=1000 then return ("%.1fk"):format(v/1000) end
    return tostring(v)
end
function L.delta(v)
    if not v then return "—" end
    if math.abs(v)<.05 then v=0 end
    return (v>0 and "|cff81fa72+" or v<0 and "|cffff635b" or "|cffcccccc")..("%.1f"):format(v):gsub("%.0$","").."|r"
end
local D=L.delta
local function result(m)
    if m.finished==false then return "|cff9cdcffIncomplete|r" end
    local s=m.result or "Incomplete"
    if m.wins and m.losses then s=m.wins.." - "..m.losses end
    if m.result and m.players and #m.players==0 then s=s.." *" end
    return (m.result=="Win" and "|cff87fa77" or m.result=="Loss" and "|cffff635b" or "|cff9cdcff")..s.."|r"
end
local function className(p,full)
    local c=RAID_CLASS_COLORS[p.class]
    local name=p.name or "Unknown"
    return (c and c.colorStr and "|c"..c.colorStr or "|cffffffff")..(full and name or name:match("^[^-]+") or name).."|r"
end
local icons,specRoles={},{}
function L.specRole(p)
    if not p.class or not p.spec then return end
    local k=p.class..":"..p.spec
    if not icons[k] then L.specTexture(p,true) end
    return specRoles[k]
end
function L.specTexture(p,spec)
    if spec and p.class and p.spec and GetSpecializationInfoForClassID and C_CreatureInfo and C_CreatureInfo.GetClassInfo
        and C_SpecializationInfo and C_SpecializationInfo.GetNumSpecializationsForClassID then
        local k=p.class..":"..p.spec
        if not icons[k] then
            for id=1,13 do
                local info=C_CreatureInfo.GetClassInfo(id)
                if info and info.classFile==p.class then
                    for i=1,C_SpecializationInfo.GetNumSpecializationsForClassID(id) or 0 do
                        for sex=2,3 do
                            local _,name,_,texture,role=GetSpecializationInfoForClassID(id,i,sex)
                            if name and role then specRoles[p.class..":"..name]=role end
                            if name and texture then icons[p.class..":"..name]=texture end
                        end
                    end
                end
            end
        end
        return icons[k]
    end
end
local function icon(p,x,y,s,spec)
    local texture=L.specTexture(p,spec)
    if texture then U.image(x,y,s,s,texture) return true end
    local c=CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[p.class]
    if c then
        U.image(x,y,s,s,"Interface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES"):SetTexCoord(unpack(c))
        return true
    end
end
local function panel(x,y,w,h,title)
    U.box(x,y,w,h)
    T(x+14,y+4,w-24,33,title,19,nil,L.theme.styled and ice or nil)
    U.rect(x+10,y+39,w-20,1,U.tint(.28))
end
local function stripe(x,y,w,h,i,on)
    if on then U.rect(x,y,w,h,U.tint(.25))
    elseif i%2==1 then
        if L.theme.styled then U.rect(x,y,w,h,U.tint(L.theme.light and .11 or .075))
        else U.rect(x,y,w,h,.58,.72,.79,.055) end
    end
end
function L.open(m,sort)
    f.profileReturn=nil
    f.returnOffset=U.offset
    U.offset=0
    f.detail=m
    f.boardPage,f.objectivePage=1,1
    f.boardSort,f.boardDesc=sort,true
    L.refresh()
end
local function historyFor(p,bracket)
    local key=p.key or L.key(p)
    if not key or p.me then return end
    L.resetBracket()
    if bracket then f.b=bracket end
    f.profile,f.profileName,f.period,f.tab=key,p.name or key,"All time",2
    L.changed()
end
local function profile(p,bracket,recordedOn)
    local key=p.key or L.key(p,recordedOn)
    if not key then return end
    if not L.sample and IsShiftKeyDown and IsShiftKeyDown() and
        L.checkLink(p,recordedOn or p.recordedOn) then return end
    f.inspector={key=key,bracket=bracket or f.b,offset=U.offset,player=p,history=true,
        side=p.recordSide}
    U.offset=0
    L.refresh()
end
local function pagination(n,limit,y,board)
    local key=board and "boardPage" or "page"
    local count=math.max(1,math.ceil(n/limit))
    local page=math.min(f[key] or 1,count)
    f[key]=page
    T(38,y,200,31,n.." records",15,nil,muted)
    local x=U.width-306
    B(x,y,64,30,"<",function() f[key]=math.max(1,page-1) U.offset=0 L.refresh() end)
    T(x+64,y,135,30,page.."  /  "..count,15,"CENTER")
    B(x+199,y,64,30,">",function() f[key]=math.min(count,page+1) U.offset=0 L.refresh() end)
    return (page-1)*limit
end
local function sortArrow(center,y,descending)
    for j=0,3 do
        U.rect(center-4+j,y+(descending and j or 3-j),8-2*j,1,U.tint(1)):SetDrawLayer("ARTWORK",2)
    end
end
local function grid(y,title,rows,cols,render,click,tip)
    y=U.gridY or y
    local width=U.width-40
    local split=U.slim and (f.performance and 3 or f.tab==2 and 4 or f.tab==3 and (f.playerSide and f.b==1 and 3 or 5) or 1) or #cols
    local players=f.tab==3 and not f.performance
    local headerTop=players and 5 or 45
    local header=headerTop+(U.slim and 63 or 32)
    local step=U.slim and 66 or 34
    local bottom=math.max(830,U.height-20,y+header+step*6+50)
    if players then
        U.box(20,y,width,bottom-y)
        if L.theme.styled then U.rect(21,y+1,width-2,header-2,unpack(L.theme.panel))
        else U.rect(21,y+1,width-2,header-2,.02,.08,.13,.88) end
    else
        panel(20,y,width,bottom-y,title)
        B(30,y+3,width-20,34,nil,nil,nil,nil,title)
    end
    local widths,positions={},{}
    local function group(first,last)
        local total=0
        for i=first,last do total=total+cols[i][2] end
        local x=32
        for i=first,last do
            positions[i]=x
            widths[i]=cols[i][2]*(width-24)/total
            x=x+widths[i]
        end
    end
    group(1,split)
    if split<#cols then group(split+1,#cols) end
    for i,c in ipairs(cols) do
        local x,top=positions[i],y+headerTop+(i>split and 31 or 0)
        if c[3] then
            local active=f.sort==c[3]
            local tip=c[4] or ("Sort by "..c[1]..".")
            local button=B(x,top,widths[i]-2,28,c[1],function()
                f.desc=f.sort~=c[3] or not f.desc
                f.sort=c[3] f.page=1 L.refresh()
            end,false,13,tip.." Click again to reverse the order.")
            if players then
                button.skin:Hide()
                if active then
                    U.rect(x,top,widths[i]-2,28,U.tint(.18))
                end
            end
            if active then sortArrow(x+widths[i]/2-1,top+(players and 23 or 28),f.desc) end
        else T(x+5,top,widths[i]-5,28,c[1],14,players and "CENTER" or nil,ice) end
    end
    local limit=math.floor((bottom-y-header-48)/step)
    local start=pagination(#rows,limit,bottom-42)
    for i=1,limit do
        local r=rows[start+i]
        if r then
            local top=y+header+(i-1)*step
            stripe(30,top,width-20,step-1,i)
            local values=render(r,top,widths[1])
            for j,w in ipairs(widths) do
                T(positions[j]+4,top+(j>split and 30 or 0),w-7,33,values[j],14,players and "CENTER" or nil,nil,true)
            end
            if click or tip then
                local row=B(30,top,width-20,step-1,nil,click and function() click(r) end,nil,nil,tip and tip(r))
                if click==profile then U.playerMenu(row,function() L.launchCheck(r,r.recordedOn) end) end
            end
        end
    end
    if #rows==0 then
        local empty=f.tab==3 and f.playerSide and f.b==1 and f.playerMinimum==1
            and "No confirmed rounds for these filters. Lobby totals alone cannot identify teammates."
            or f.tab==3 and f.playerSide and "No confirmed results. Lower the minimum or try All time."
            or "No matches found. Try clearing a filter or selecting All time."
        T(40,y+header+10,width-40,60,empty,18,"CENTER",muted,true)
    end
    U.finish(bottom)
end
local function summary(s)
    if s.n==0 then return "No confirmed results" end
    return s.n.." played     "..s.w.." W   "..s.l.." L   "..s.draw.." D     "..pct(s.rate)..(s.dcAvg and "     Avg CR  "..D(s.dcAvg) or "")
end
local function clickHint()
    return L.sample and "Click for match history" or "Click to see matches you played together or against each other.\nRight-click to open CheckPvP   /   Shift-click to copy link"
end
local function playerTip(u)
    return u.name.."\n"..date("%b %d %Y",u.first).."  -  "..date("%b %d %Y",u.last).."\nWith    "..summary(u.with).."\nAgainst    "..summary(u.against).."\n"..clickHint()
end
local function mapArt(name,x,y,w,h)
    local texture=L.mapTexture(name)
    -- Images keep their pixel width in a scaled region. Keep the landscape
    -- and its trim in the same slot even on compact Overview layouts.
    local ratio=U.layout and U.layout.ratio or 1
    local width=math.min(w,w*ratio)
    x=x+(w-width/ratio)/2
    if L.theme.styled then
        -- Keep the accent outside the picture, including transparent map art.
        local function edge(dx,dy,pixels,height)
            U.rect(x+dx/ratio,y+dy,pixels/ratio,height,unpack(L.theme.trim)):SetDrawLayer("BORDER",1)
        end
        edge(0,0,width,1)
        edge(0,h-1,width,1)
        edge(0,1,1,h-2)
        edge(width-1,1,1,h-2)
        x,y,width,h=x+1/ratio,y+1,width-2,h-2
    end
    if texture then
        U.image(x,y,width,h,texture,true):SetTexCoord(.08,.92,.19,.75)
    else
        if L.theme.styled then U.rect(x,y,width/ratio,h,unpack(L.theme.tab)):SetDrawLayer("BORDER",2) end
        U.image(x+(width-h)/(2*ratio),y,h,h,L.art.."Flag",true)
    end
end
local function openStats()
    f.statsPage,f.statsOffset=f.page,U.offset
    f.performance,f.page,U.offset=true,1,0
    L.refresh()
end
local function xpBar(x,y,width,height,fraction)
    local function layer(offset,dy,w,h,depth,r,g,b)
        if w<=0 then return end
        U.rect(x+offset,y+dy,w,h,r,g,b):SetDrawLayer("BACKGROUND",depth)
    end
    local inner=width-2
    local fill=inner*math.max(0,math.min(1,fraction))
    local t=L.theme
    layer(0,0,width,height,0,unpack(t.styled and t.trim or t.ink))
    if t.styled then
        layer(1,1,inner,height-2,1,unpack(t.tab))
        layer(1,1,fill,height-2,2,unpack(t.active))
    else
        layer(1,1,inner,height-2,1,.02,.065,.12)
        layer(1,1,inner,1,2,.01,.03,.06)
    end
    if fill>0 and not t.styled then
        U.image(x+1,y+1,fill,height-2,L.art.."RankFill")
    end
    local r,g,b=.64,.91,1
    if t.styled then r,g,b=unpack(t.trim) end
    for j=1,9 do
        local pos=x+math.floor(1+inner*j/10)
        local tick=height>=12 and 3 or 1
        U.rect(pos,y+1,1,tick,r,g,b,.68):SetDrawLayer("ARTWORK",2)
        U.rect(pos,y+height-1-tick,1,tick,r,g,b,.68):SetDrawLayer("ARTWORK",2)
    end
    if fill>=2 then
        if not t.styled then r,g,b=.82,.98,1 end
        U.rect(x+fill-1,y+1,2,height-2,r,g,b):SetDrawLayer("ARTWORK",3)
    end
end
local function rankPercent(fill)
    if not fill or fill>=1 then return "100%" end
    return math.min(99,math.floor(fill*100+.5)).."%"
end
function L.openEncounter(state,m)
    -- Back rebuilds these from the player key. Retain only navigation state.
    state.stats,state.groups,state.groupedStats=nil,nil,nil
    local saved={state=state,detail=f.detail,offset=f.returnOffset,page=f.boardPage,
        objective=f.objectivePage,sort=f.boardSort,desc=f.boardDesc,parent=f.profileReturn}
    f.inspector=nil
    L.open(m)
    f.profileReturn=saved
end

local function encounterHistory(state,data)
    if not state.stats or state.revision~=L.revision then
        state.stats=L.inspectPlayer(data,state.key)
        state.revision=L.revision
    end
    local filtered=state.player and state.player.recordSide
    if filtered and state.groupedStats~=state.stats then
        state.groups=L.recordGames(state.stats.games)
        state.groupedStats=state.stats
    elseif state.groupedStats~=state.stats then
        local groups={against={},with={},lobby={},unknown={},self={}}
        for _,g in ipairs(state.stats.games) do
            local k=g.side or (g.p.me and "self" or g.m.b==1 and "lobby" or "unknown")
            local list=groups[k]
            list[#list+1]=g
        end
        state.groups=groups
        state.groupedStats=state.stats
    end
    local groups=state.groups
    local w=U.width-40
    local right=w+20
    B(20,78,86,32,"<  Back",function()
        f.inspector=nil U.offset=state.offset L.refresh()
    end)
    local named=filtered and (groups[state.side][1] or groups.with[1] or groups.against[1])
    if not filtered then named=state.stats.named or state.stats.games[1] end
    if not named then T(120,78,w-110,32,"No saved games") U.finish(135) return end
    icon(named.p,120,78,32,true)
    T(162,77,w-280,34,className(named.p,true),19)
    B(right-121,78,121,32,"Full profile",function()
        state.history=false U.offset=0 L.refresh()
    end,nil,nil,"View ratings and achievements or request a Battle.net update.")

    local tabs={{"against","Against"},{"with","Together"},{"lobby","Shuffle"},{"unknown","Unknown side"},{"self","Your games"}}
    local active={}
    for _,tab in ipairs(tabs) do
        if groups[tab[1]] and #groups[tab[1]]>0 then active[#active+1]=tab end
    end
    if not groups[state.side] or #groups[state.side]==0 then state.side=active[1][1] end
    local tabW=math.min(158,math.floor(w/#active))
    for i,tab in ipairs(active) do
        local k=tab[1]
        B(20+(i-1)*tabW,123,tabW-5,30,tab[2].." ("..#groups[k]..")",function()
            state.side,state.historyPage,U.offset=k,1,0
            L.refresh()
        end,k==state.side,14)
    end
    local games=groups[state.side]
    local wins,losses,draws=0,0,0
    for _,g in ipairs(games) do
        local outcome=g.round or g.m
        if g.m.finished and outcome.result=="Win" then wins=wins+1
        elseif g.m.finished and outcome.result=="Loss" then losses=losses+1
        elseif g.m.finished and outcome.result=="Draw" then draws=draws+1 end
    end
    local title=state.side=="against" and "Head-to-head" or state.side=="with" and "Games together"
        or state.side=="lobby" and "Shared Shuffle lobbies" or state.side=="self" and "Your games" or "Team unknown"
    local size=math.max(5,math.floor((U.height-310)/39))
    local pages=math.ceil(#games/size)
    local page=math.min(state.historyPage or 1,pages)
    local first=(page-1)*size+1
    local last=math.min(page*size,#games)
    local bottom=246+(last-first+1)*39
    panel(20,166,w,bottom-166,title)
    local decided=wins+losses+draws
    local record=state.side=="lobby" and "Teams rotate each round" or
        ("You:  %d W    %d L%s     %s"):format(wins,losses,draws>0 and ("    "..draws.." D") or "",pct(decided>0 and 100*wins/decided))
    T(right-284,170,270,32,record,16,"RIGHT",accent)
    local wide=w>=790
    local function row(y,g)
        local m=g and g.m
        local h=m and 37 or 29
        local x=32
        local function cell(width,label,value,align)
            T(x,y,width-6,h,m and (value or "—") or label,wide and 14 or 13,align,m and "ffffff" or muted)
            x=x+width
        end
        cell(wide and 152 or 120,"Date",m and date(wide and "%d %b %y  %H:%M" or "%d %b %H:%M",m.t))
        local rounds=filtered and f.b==1
        cell(wide and 115 or 92,rounds and "Round" or "Bracket",m and (g.number or L.brackets[m.b]))
        if wide then cell(math.floor(w*.21),"Your character",m and m.char) end
        local mapWidth=right-x-12-(wide and 251 or 100)
        if wide and m then mapArt(m.map,x,y+5,48,27) x=x+56 mapWidth=mapWidth-56 end
        cell(mapWidth,"Map",m and L.mapName(m.map))
        cell(100,"Your result",m and result(g.round or m),"CENTER")
        if wide then
            if not rounds then
                cell(75,"CR Δ",m and D(m.dc),"CENTER")
                cell(76,"Time",m and dur(m.seconds),"RIGHT")
            end
        end
    end
    row(207)
    for i=first,last do
        local g=games[i]
        local m=g.m
        local y=237+(i-first)*39
        stripe(28,y,w-16,37,i,false)
        row(y,g)
        B(28,y,w-16,37,nil,function()
            L.openEncounter(state,m)
        end,nil,nil,"Open scoreboard\n"..m.char.."  /  "..L.mapName(m.map).."\n"..(g.p.spec or ""))
    end
    T(24,bottom+5,w-200,32,filtered and (L.brackets[f.b].."  /  Current filters") or "All brackets  /  All seasons",14,nil,muted)
    if pages>1 then
        local function move(d) state.historyPage=page+d U.offset=0 L.refresh() end
        if page>1 then B(right-168,bottom+6,42,30,"<",function() move(-1) end) end
        T(right-126,bottom+5,84,32,page.." / "..pages,14,"CENTER",muted)
        if page<pages then B(right-42,bottom+6,42,30,">",function() move(1) end) end
    end
    U.finish(bottom+42)
end

local function drawBadge(y,size,texture,progress)
    local crest=U.image(27,y,size,size,texture)
    if progress and progress.tint then
        crest:SetDesaturated(true)
        crest:SetVertexColor(unpack(progress.tint))
    end
end

local function summaryCards(out,top,width)
    local s=out.total
    local series=L.sorted(out,"series","name")
    local pages=math.max(1,math.ceil(#series/3))
    local page=math.min(f.ratingPage or 1,pages)
    local rows=math.max(1,math.min(3,#series))
    local visible=math.max(1,math.min(3,#series-3*(page-1)))
    local compact=U.width>=1150
    local cw=width-10-math.max(170,math.min(333,math.floor(width*.28)))
    local first=series[1]
    local goalInfo=first and L.titleProgress(first.points[#first.points],out.season)
    local goalW=goalInfo and cw>=700 and 144 or 0
    local wide=cw>=445
    local extra=goalInfo and goalW==0 and 19 or 0
    local h=(rows==1 and (compact and 74 or 78) or 34+rows*(wide and 34 or 49))+extra*rows
    local emblem=rows==1 and (wide and 56 or 34) or wide and 30 or 34
    local x=#series>0 and 34+emblem or 33
    local col=wide and (cw>=580 and 94 or 73) or 60
    local cr,mmr=20+cw-2*col-10,20+cw-col-10
    local rankX=wide and cr-goalW-(cw>=580 and 138 or 104) or cr
    U.box(20,top,cw,h)
    if #series==1 then
        local a=series[1]
        local m=a.points[#a.points]
        local badge=goalInfo and goalInfo.icon or L.rankIcon(a.cr,m)
        local rank=L.rank(a.cr,m)
        local title=goalInfo and goalInfo.earned and goalInfo.name
        local nextName,target,fill=L.nextRank(a.cr,rank)
        local span=cr-goalW-x-12
        local color=accent
        if badge then drawBadge(top+(h-emblem)/2,emblem,badge,goalInfo) end
        local name=span<145 and m.char:match("^[^-]+") or a.name:gsub("%-[^ ]+","")
        local goal=target and (target-a.cr).." to "..nextName or a.cr and "Highest tier"
        T(x,top+2,span,22,name,wide and 17 or 14,nil,"e6f6ff")
        T(x,top+23,span,19,title or rank,wide and 15 or 13,nil,color)
        if goalW>0 then
            T(cr-goalW,top+7,goalW,19,goalInfo.label,14,"CENTER",muted)
            T(cr-goalW,top+27,goalW,30,goalInfo.value,21,"CENTER",accent)
        elseif goalInfo then
            T(x,top+h-22,span,18,goalInfo.label.."   "..goalInfo.value,12,nil,ice)
        end
        local inline=span>=290
        if a.cr then
            if inline then
                T(x+125,top+23,span-125,19,goal,13,"RIGHT",muted)
            else
                T(x,top+40,span,16,goal,12,nil,muted)
            end
            local bar=top+(inline and 45 or 57)
            xpBar(x,bar,span,inline and 19 or 12,fill or 1)
            if inline then T(x,bar,span,19,rankPercent(fill),13,"CENTER","f5fbff") end
        end
        for i,key in ipairs({"cr","mmr"}) do
            local pos=i==1 and cr or mmr
            U.rect(pos,top+12,1,h-24,U.tint(.35))
            local team=key=="mmr" and a.teamMMR
            T(pos,top+7,col,19,team and "Team MMR" or key:upper(),team and (col>=73 and 12 or 10) or 14,"CENTER",muted)
            T(pos,top+25,col,28,a[key] or "—",cw>=580 and 23 or wide and 19 or 16,"CENTER",i==1 and L.theme.crHex or L.theme.mmrHex)
            T(pos,top+51,col,18,D(m[i==1 and "dc" or "dm"]),13,"CENTER")
        end
        B(25,top+2,cw-8,h-4,nil,function()
            L.selectCharacter(m.char,(f.b==1 or f.b==5) and m.spec or f.spec)
            L.changed()
        end,nil,nil,a.name.."\n"..rank..(target and "   /   "..goal.." ("..target.." CR)   "..rankPercent(fill) or "")..
            (goalInfo and "\n"..goalInfo.tip or "").."\nChanges from the last selected game\nClick to filter by this character and spec")
    elseif f.b==6 then
        T(x,top+8,cw-85,22,"Skirmishes",16,nil,muted)
        T(x,top+32,cw-68,33,s.n.." played    "..s.bw.." best streak",20,nil,accent)
        B(20,top,cw,h,nil,openStats,nil,nil,"View performance and streaks")
    else
        local heading=wide and "Character rating" or "Character"
        local headY=top+4
        if pages>1 then
            B(x,headY,rankX-x-6,compact and 19 or 25,"Ratings  "..page.."/"..pages.."  >",function()
                f.ratingPage=page%pages+1 L.refresh()
            end,false,13)
        else T(x,headY,rankX-x-4,21,heading,15,nil,muted) end
        if wide then T(rankX,headY,cr-goalW-rankX,21,"Rank",15,nil,muted) end
        if goalW>0 then T(cr-goalW,headY,goalW,21,goalInfo.label,15,"CENTER",muted) end
        T(cr,headY,col,21,"CR",15,"CENTER",muted)
        T(mmr,headY,col,21,"MMR",15,"CENTER",muted)
        for i=1,visible do
            local a=series[(page-1)*3+i]
            local lineH=(rows==1 and 39 or wide and 34 or 49)+extra
            local y=top+29+(i-1)*lineH
            local name=a and a.name or next(f.chars) or "No matches"
            local label=wide and name or name:gsub("%-[^ ]+","")
            local rank=a and L.rank(a.cr,a.points[#a.points]) or "—"
            local progressInfo=a and L.titleProgress(a.points[#a.points],out.season)
            local title=progressInfo and progressInfo.earned and progressInfo.name
            local texture=progressInfo and progressInfo.icon or a and L.rankIcon(a.cr,a.points[#a.points])
            if texture then
                local iconY=rows==1 and top+(h-emblem)/2 or y+(lineH-emblem)/2
                drawBadge(iconY,emblem,texture,progressInfo)
                B(27,iconY,emblem,emblem,nil,nil,nil,nil,name.."\n"..rank.."   /   "..(a.cr or "—").." CR"..(progressInfo and "\n"..progressInfo.tip or ""))
            end
            T(x,y,rankX-x-4,wide and lineH-extra or 19,label,wide and lineH>20 and 16 or 14)
            T(wide and rankX or x,wide and y or y+18,wide and cr-goalW-rankX-3 or cr-x-3,19,
                title or rank,14,nil,accent)
            if progressInfo then
                if goalW>0 then T(cr-goalW,y,goalW,lineH,progressInfo.value,16,"CENTER",ice)
                else T(x,y+lineH-20,cr-x-4,18,progressInfo.label.."   "..progressInfo.value,12,nil,ice) end
            end
            if a and a.cr then
                local _,_,progress=L.nextRank(a.cr,rank)
                xpBar(wide and rankX or x,y+(wide and 20 or 37),wide and cr-goalW-rankX-10 or cr-x-8,8,progress or 1)
            end
            local size=rows==1 and (cw>=580 and 24 or wide and 20 or 17) or lineH>20 and 17 or 14
            T(cr,y,col,lineH,a and a.cr or "—",size,"CENTER",L.theme.crHex)
            local team=a and a.teamMMR
            T(mmr,y,col,lineH,team and ("Team "..a.mmr) or a and a.mmr or "—",team and (col>=80 and 14 or 11) or size,"CENTER",L.theme.mmrHex)
            if a then
                B(x,y,20+cw-x-5,lineH,nil,function()
                    local p=a.points[1]
                    local spec=f.spec
                    if f.b==1 or f.b==5 then spec=p.spec end
                    L.selectCharacter(p.char,spec)
                    L.changed()
                end,nil,nil,name.."\nRank based on the latest matching rating   "..rank..(progressInfo and "\n"..progressInfo.tip or "").."\nClick to filter by this character and spec")
            end
        end
    end
    local left=30+cw
    local right=width-cw-10
    U.box(left,top,right,h)
    local start=left+16
    local span=left+right-start-12
    local mid=top+h/2
    local title=f.b==1 and "Lobby win rate" or (f.b==4 or f.b==5) and "Battleground win rate" or "Arena win rate"
    T(start,mid-32,span>=290 and span-122 or span,20,span<170 and "Win rate" or title,span>=260 and 15 or 13,nil,muted)
    if span>=290 then
        local streak=s.ws>0 and s.ws.." wins" or s.ls>0 and s.ls.." losses"
        if streak and math.max(s.ws,s.ls)>1 then
            T(start+span-120,mid-32,120,20,streak.." in a row",13,"RIGHT",s.ws>0 and "87fa77" or "ff9287")
        end
    end
    T(start,mid-12,span*.37,31,pct(s.rate),wide and 27 or 21,nil,accent)
    local record="|cff87fa77"..s.w.." W|r    |cffff756d"..s.l.." L|r"..(s.draw>0 and "    "..s.draw.." D" or "")
    if span<260 then record=record:gsub("    ","  "):gsub(" ([WLD])","%1") end
    T(start+span*.37,mid-12,span*.63,31,record,span>=260 and 17 or 12,"RIGHT")
    U.rect(start,mid+24,span,4,.24,.27,.3)
    if s.w>0 then U.rect(start,mid+24,span*s.w/s.n,4,.34,.85,.52) end
    if s.l>0 then U.rect(start+span*(1-s.l/s.n),mid+24,span*s.l/s.n,4,.95,.35,.33) end
    B(left,top,right,h,nil,openStats,nil,nil,summary(s).."\nView performance and streaks")
    return top+h+10
end
local function overview(out,maps)
    local width=U.width-40
    local top=summaryCards(out,U.gridY,width)
    local side=U.width>=1060
    local narrow=U.width<820
    local mapW=narrow and width or side and math.min(333,math.floor(width*.28)) or 333
    local span=narrow and width or width-mapW-10
    local lower=top
    local height=side and math.max(560,U.height-20-top) or narrow and 242 or 368
    local limit=math.floor((height-76)/32)
    local mapY=narrow and top+height+10 or top
    local mapStep=side and f.b~=6 and math.max(28,math.min(35,math.floor((height-323)/9))) or 35
    local mapH=53+9*mapStep
    local chartY=mapY+mapH+10
    local chartW=side and mapW or width
    local chartX=side and U.width-20-chartW or 20
    local chartH=side and height-mapH-10 or 368
    if side and f.expandedTrend and f.b~=6 then
        L.chart(out,width,top,nil,nil,true)
        U.finish(top+368)
        return
    end
    if f.b==6 then
        local x=chartX+12
        panel(chartX,chartY,chartW,chartH,"Skirmish Performance")
        local partial=out.total.n-(out.sizes[2] and out.sizes[2].n or 0)-(out.sizes[3] and out.sizes[3].n or 0)
        for i,size in ipairs({2,3}) do
            local a=out.sizes[size]
            local y=chartY+47+(i-1)*60
            T(x,y,44,30,size.."v"..size,16,nil,ice)
            T(x+44,y,chartW-68,30,a and (a.n.." games    "..a.w.." W    "..a.l.." L    "..pct(a.rate)) or "No results",14)
            U.rect(x,y+33,chartW-24,6,unpack(L.theme.tab))
            if a and a.w>0 then U.rect(x,y+33,(chartW-24)*a.w/a.n,6,unpack(L.theme.ink)) end
        end
        if partial>0 then T(x,chartY+163,chartW-24,32,partial.." partial rosters excluded",13,nil,muted) end
    else
        L.chart(out,chartW,chartY,side and chartX or nil,chartH)
    end
    U.region(927,208,333,U.width-20-mapW,mapY,mapW)
    panel(927,208,333,mapH,L.category(f.b)=="Arenas" and "Arena Maps" or "Battlegrounds")
    local pages=math.max(1,math.ceil(#maps/9))
    local page=math.min(pages,f.mapPage or 1)
    if pages>1 then
        B(1079,215,74,26,page.." / "..pages.."  >",function() f.mapPage=page%pages+1 L.refresh() end)
    end
    B(1161,215,88,26,"All maps",function() f.map=nil L.switchTab(5) L.changed() end)
    for i=1,9 do
        local a=maps[(page-1)*9+i]
        if a then
            local y=251+(i-1)*mapStep
            mapArt(a.name,937,y+2,54,mapStep-5)
            local label=a.name=="The Battle for Gilneas" and "Battle for Gilneas" or a.name
            T(998,y,142,mapStep-1,label,14,nil,a.n==0 and muted or nil,true)
            T(1140,y,55,mapStep-1,a.w.."/"..a.l,mapW<320 and 12 or 14,"CENTER",muted)
            T(1195,y,54,mapStep-1,pct(a.n>0 and a.rate),mapW<320 and 13 or 16,"RIGHT",a.n>0 and (L.theme.styled and ice or accent) or muted)
            if L.theme.styled and a.n>0 and a.rate then
                local line=y+mapStep-4
                U.rect(1202,line,47,2,unpack(L.theme.tab))
                if a.rate>0 then
                    U.rect(1202,line,47*a.rate/100,2,unpack(L.theme.trim)):SetDrawLayer("BORDER",1)
                end
            end
            B(934,y,315,mapStep-1,nil,function() f.map=a.name f.tab=2 L.changed() end,nil,nil,a.name.."\n"..summary(a).."\nClick to view matches on this map.")
        end
    end
    U.region()
    panel(20,lower,span,height,"Recent Matches")
    B(span-106,lower+5,114,28,"Full history",function() L.switchTab(2) L.changed() end)
    local rated=f.b~=6
    local columns={}
    local remaining=span-24
    local function column(key,label,w,align)
        columns[#columns+1]={key=key,label=label,w=w,align=align}
        remaining=remaining-(w or 0)
    end
    column("date","Date",span>=720 and 114 or 104)
    if span>=720 then column("char","Character",span*.21) end
    column("map","Map")
    column("result","Result",span>=720 and 76 or 70,"CENTER")
    if rated then
        if span>=720 then column("cr","New CR",68,"CENTER") end
        column("dc","CR Δ",span>=720 and 62 or 56,"CENTER")
        if span>=840 or f.b==2 or f.b==3 then column("mmr","MMR",(f.b==2 or f.b==3) and 88 or 65,"CENTER") end
        if f.b~=2 and f.b~=3 then column("dm","MMR Δ",span>=720 and 66 or 63,"CENTER") end
    else
        column("size","Size",64,"CENTER")
    end
    if span>=550 or not rated then column("duration","Time",66,"CENTER") end
    local function row(y,values)
        local x=32
        for _,c in ipairs(columns) do
            local w=c.w or remaining
            local v=values and values[c.key]
            T(x+3,y,w-6,30,values and (v or "—") or c.label,span>=720 and 14 or 13,c.align,not values and accent or nil)
            x=x+w
        end
    end
    row(lower+39)
    for i=1,limit do
        local a=out.rows[#out.rows-i+1]
        if not a then break end
        local y=lower+69+(i-1)*32
        stripe(28,y,span-16,31,i,false)
        row(y,{date=date("%b %d %H:%M",a.t),char=a.char,map=L.mapName(a.map),
            result=result(a),cr=a.cr,dc=D(a.dc),mmr=L.mmrText(a),dm=D(a.dm),duration=dur(a.seconds),
            size=not rated and (L.rosterSize(a) or "?")})
        B(28,y,span-16,31,nil,function() L.open(a) end,nil,nil,
            a.char..(a.spec and " / "..a.spec or "").."\n"..L.mapName(a.map).."\nOpen full scoreboard")
    end
    if #out.rows==0 then T(32,lower+80,span-24,45,"No recent matches",15,"CENTER",muted) end
    U.finish(chartY+chartH)
end

local objectiveIcons={
    {"defend","Defense"},{"return","Return"},
    {"assault","Assault"},{"flag","Flag"},
    {"cart","INV_Ingot_02"},{"orb","INV_Misc_Orb_01"},{"round","INV_Sword_04"},
    {"capture","Flag"},{"kill","Ability_Warrior_Execute"},
}
local function objectiveIcon(name)
    for _,pair in ipairs(objectiveIcons) do
        if L.contains(name,pair[1]) then
            return (pair[2]:find("_") and "Interface\\Icons\\" or L.art)..pair[2]
        end
    end
    return L.art.."Flag"
end
local function sortBoard(key)
    f.boardDesc=f.boardSort~=key or not f.boardDesc
    f.boardSort,f.boardPage=key,1
    L.refresh()
end
local objectiveTitles={
    ["Bases Assaulted"]="Assaults",["Bases Defended"]="Defends",
    ["Flag Captures"]="Captures",["Flag Returns"]="Returns",
}
-- Every header, cell and hit target uses the same measured column.
local function boardColumns(m,width,bg)
    local top,bottom={},{}
    local combat=U.slim and bottom or top
    local function add(row,key,label,min,weight,tip)
        row[#row+1]={key=key,label=label,min=min,weight=weight or 1,tip=tip or label}
    end
    add(top,"name","Player",160,5)
    add(top,"spec","Spec",48,0)
    add(top,"team",bg and "Faction" or "Team",bg and 74 or 56)
    add(combat,"kb","KB",38,1,"Killing blows")
    if m.b==1 then add(combat,"wins","W / L",56,1,"Rounds won / lost")
    else add(combat,"hk","HK",38,1,"Honorable kills") end
    add(combat,"deaths","Deaths",60)
    add(combat,"damage","Damage",72,2,"Damage done")
    add(combat,"healing","Healing",72,2,"Healing done")
    local names,seen={},{}
    for _,p in ipairs(m.players) do
        for _,stat in ipairs(p.stats) do
            if not seen[stat.name] then
                names[#names+1]=stat.name
                seen[stat.name]=true
            end
        end
    end
    local pages=math.ceil(#names/2)
    local page=math.min(f.objectivePage or 1,math.max(1,pages))
    if pages>1 then
        B(U.width-352,158,160,29,"Objectives  "..page.."/"..pages.."  >",function()
            f.objectivePage=page%pages+1
            L.refresh()
        end,false,13,"Next objective columns")
    end
    for i=page*2-1,math.min(page*2,#names) do
        local name=names[i]
        local label=objectiveTitles[name] or (#name<=8 and name or "Obj. "..i)
        add(combat,"objective:"..name,label,74,2,name)
    end
    if m.b~=6 then
        if m.arena0 or m.arena1 then
            add(top,"arenaMMR","Team MMR",86,2,"Team matchmaking rating")
        else
            add(top,"pre","Start MMR",86,2,"Starting matchmaking rating")
        end
        add(top,"cr","New CR",72,2,"Post-match character rating")
        add(top,"dc","Change",72,2,"Rating change")
    end
    local function layout(row,offset)
        local space,weights=width-20,0
        for _,c in ipairs(row) do space=space-c.min weights=weights+c.weight end
        local x=30
        for _,c in ipairs(row) do
            local span=c.min+space*c.weight/weights
            c.x,c.w,c.dy=x,span-2,offset
            local key=c.key
            local active=f.boardSort==key
            local y=198+offset
            B(x,y,c.w,28,c.label,function() sortBoard(key) end,active,13,
                "Sort by "..c.tip..(active and f.boardDesc and " (ascending)" or " (descending)"))
            if active then sortArrow(x+c.w/2,y+28,f.boardDesc) end
            x=x+span
        end
    end
    layout(top,0)
    layout(bottom,34)
    for _,c in ipairs(bottom) do top[#top+1]=c end
    return top
end
-- The scoreboard faction is the side assigned for this match, including mercenaries.
function L.teamLabel(b,team)
    if team~=0 and team~=1 then return "—" end
    if b==4 or b==5 then
        return team==0 and "|cffff8478Horde|r" or "|cff79bcffAlliance|r"
    end
    return team==0 and "|cff67caffA|r" or "|cffff7766B|r"
end
local function detail(m)
    local width=U.width-40
    B(20,75,120,34,"<  Back",function()
        local previous=f.profileReturn
        f.profileReturn=nil
        f.detail=nil
        U.offset=f.returnOffset or 0
        if previous then
            f.profileReturn=previous.parent
            f.inspector,f.detail,f.returnOffset=previous.state,previous.detail,previous.offset
            f.boardPage,f.objectivePage=previous.page,previous.objective
            f.boardSort,f.boardDesc=previous.sort,previous.desc
        end
        L.refresh()
    end)
    T(150,73,width-136,37,L.mapName(m.map).."   "..result(m).."   "..dur(m.seconds).."   "..date("%d %b %Y  %H:%M",m.t).."   "..m.char,U.slim and 15 or 19,nil,nil,true)
    local function range(a,b,d) return (a or "—").."  >  "..(b or "—").."   "..D(d) end
    if m.b~=6 then
        local mmr="MMR    "..range(m.pre,m.mmr,m.dm)
        if m.arenaSide and (m.arena0 or m.arena1) then
            mmr=(m.mmr and mmr.."     " or "").."Team MMR   "..(L.teamMMR(m,m.arenaSide) or "—")..
                "     Enemy   "..(L.teamMMR(m,1-m.arenaSide) or "—")
        end
        T(31,112,width-22,32,"CR    "..range(m.before,m.cr,m.dc).."        "..mmr,16,nil,ice,true)
    end
    local title=not m.finished and "Incomplete match" or #m.players==0 and "Scoreboard unavailable" or "Final Scoreboard"
    if m.finished and m.b~=1 and #m.players>0 and not L.rosterSize(m) then title="Partial roster  /  "..#m.players.." players recorded" end
    panel(20,154,width,674,title)
    local rows=L.boardRows(m,f.boardSort,f.boardDesc)
    local limit=U.slim and 6 or 16
    local start=pagination(#rows,limit,796,true)
    if f.boardSort then
        B(U.width-185,158,151,29,"Reset sort",function()
            f.boardSort,f.boardPage=nil,1 L.refresh()
        end,true,13,"Restore original scoreboard order")
    end
    local bg=m.b==4 or m.b==5
    local columns=boardColumns(m,width,bg)
    for i=1,limit do
        local p=rows[start+i]
        if p then
            local step=U.slim and 80 or 33
            local y=(U.slim and 266 or 232)+(i-1)*step
            local rowWidth=width-16
            if bg then
                local alpha=p.me and .33 or i%2==1 and .17 or .12
                if p.team==0 then U.rect(28,y,rowWidth,step-1,.86,.15,.17,alpha)
                elseif p.team==1 then U.rect(28,y,rowWidth,step-1,.13,.46,.96,alpha)
                else stripe(28,y,rowWidth,step-1,i,false) end
                if p.me then U.rect(28,y,3,step-1,unpack(L.theme.ink)) end
            else
                stripe(28,y,rowWidth,step-1,i,p.me)
            end
            local stats,values={},{}
            for _,a in ipairs(p.stats) do
                stats[#stats+1]=a.name.." "..a.value
                values["objective:"..a.name]=a.value
            end
            local cr=L.newRating(p)
            local role=({[2]="Tank",[4]="Healer",[8]="DPS"})[p.role]
            local tip=(p.name or "?").."   /   "..(p.spec or "—")..(role and "   /   "..role or "").."\nDamage  "..(p.damage or "—").."     Healing  "..(p.healing or "—")
            if m.b~=6 then tip=tip.."\nCR   "..range(p.before,cr,p.dc).."\nMMR   "..range(p.pre,p.mmr,p.dm) end
            tip=tip.."\n"..table.concat(stats,"\n").."\n"..clickHint()
            values.team=L.teamLabel(m.b,p.team)
            values.arenaMMR=L.teamMMR(m,p.team)
            values.wins=(p.wins or "—").." / "..(p.losses or "—")
            values.damage,values.healing=short(p.damage),short(p.healing)
            values.cr,values.dc=cr,D(p.dc)
            local function openPlayer() profile(p,m.b,m.char) end
            local hitStart
            for j,c in ipairs(columns) do
                local x,w,key=c.x,c.w,c.key
                local cy=y+c.dy+(U.slim and 6 or 0)
                local objective=key:match("^objective:(.+)")
                local value=values[key] or p[key]
                if key=="name" then
                    local inset=icon(p,x+5,cy+5,22) and 32 or 6
                    T(x+inset,cy,w-inset-2,32,className(p,true),14)
                elseif key=="spec" then
                    if not icon(p,x+w/2-11,cy+5,22,true) then
                        local spec=p.spec or "—"
                        T(x,cy,w,32,spec:match("^%a%a%a%a") or spec,12,"CENTER",muted)
                    end
                elseif objective and value then
                    U.image(x+w/2-22,cy+6,20,20,objectiveIcon(objective))
                    T(x+w/2,cy,w/2,32,value,13)
                else
                    T(x,cy,w,32,value or "—",14,"CENTER",key=="cr" and ice or nil)
                end
                if objective then
                    B(x,cy,w,32,nil,function() sortBoard(key) end,nil,nil,
                        objective.."   "..(value or "—").."\nClick to sort by "..objective)
                else
                    hitStart=hitStart or x
                    local following=columns[j+1]
                    if not following or following.dy~=c.dy or following.key:match("^objective:") then
                        local row=B(hitStart,cy,x+w-hitStart,32,nil,openPlayer,nil,nil,tip)
                        U.playerMenu(row,function() L.launchCheck(p,m.char) end)
                        hitStart=nil
                    end
                end
            end
        end
    end
    U.region(20,154,1240,20,154,width)
    if m.b==1 then
        T(36,762,240,33,U.slim and "Rounds" or "Rounds  •  final teams only",14,nil,muted)
        if #m.rounds==0 then T(285,762,840,33,"Individual round rosters unavailable",14,nil,ice) end
        for i,r in ipairs(m.rounds) do
            local roster={}
            local allies=L.roundTeam(m.players,r.allies)
            if allies then
                for _,p in ipairs(m.players) do roster[#roster+1]=(allies[p] and "With   " or "Against   ")..(p.name or "?") end
            else roster[1]="Round roster unavailable" end
            B(285+(i-1)*143,762,137,31,i.."   "..(U.slim and r.result:sub(1,1) or result(r)),nil,false,14,table.concat(roster,"\n"))
        end
    end
    U.finish(828)
end

local function performance(out)
    local s=out.total
    U.region(20,75,1240,20,75,U.width-40)
    B(20,75,135,34,"<  Back",function()
        f.performance=nil
        f.page,U.offset=f.statsPage or 1,f.statsOffset or 0
        L.refresh()
    end)
    T(177,75,1060,34,"Performance    /    "..(f.scope or L.brackets[f.b]),20)
    panel(20,122,1240,180,"Results     "..s.n.." matches     "..s.w.." wins     "..s.l.." losses     "..s.draw.." draws     "..pct(s.rate))
    T(37,169,1190,30,"Streaks (current / best)     Wins  "..s.ws.." / "..s.bw.."     Losses  "..s.ls.." / "..s.bl.."     Avg. time  "..dur(s.durationAvg),16,nil,nil,true)
    if f.scope then
        T(37,207,1180,32,"Choose a bracket to see rating changes.",16,nil,ice)
    elseif f.b~=6 then
        T(37,201,1190,30,"Avg. per win    CR  "..D(s.dcWinAvg).."   MMR  "..D(s.dmWinAvg).."     Avg. per loss    CR  "..D(s.dcLossAvg).."   MMR  "..D(s.dmLossAvg),16,nil,nil,true)
        T(37,236,1190,30,"Peak CR   "..(s.crPeak or "—").."       Peak MMR   "..(s.mmrPeak or "—").."       Net CR   "..D(s.dc).."       Net MMR   "..D(s.dm),16)
    end
    local shuffle=f.b==1 and not f.scope
    if not f.scope and f.b~=6 then
        local function mean(n) return n and math.floor(n+.5) or "—" end
        local line=shuffle and ("Rounds    "..s.rw.." W   "..s.rl.." L     "..pct(s.rr).."      ") or ""
        if s.personalMMRAvg then line=line.."Avg MMR   "..mean(s.personalMMRAvg).."      " end
        if s.groupMMRAvg then line=line.."Avg team MMR   "..mean(s.groupMMRAvg) end
        T(37,266,1180,29,line,16,nil,accent,true)
    end
    U.region()
    grid(313,"By specialization",L.list(out.specs,"n",true),{{"Spec",285},{"Matches",130},{"Wins",120},{"Losses",120},{"Draws",120},{"Win %",120},{"Avg time",145},{shuffle and "Rounds %" or "",150}},
        function(r) return {r.name,r.n,r.w,r.l,r.draw,pct(r.rate),dur(r.durationAvg),shuffle and pct(r.rr) or ""} end)
end

-- The catalog must not retain a deleted or replaced match database.
local filterCache=setmetatable({},{__mode="k"})
local function addSpec(set,spec,class)
    if not spec or spec=="" then return end
    local choices=set[spec] or {}
    choices[class or ""]=true
    set[spec]=choices
end
local function filterSets(data)
    -- These choices are independent of result, dates, season and search.
    -- Keep only the current catalog, including the selected character's specs.
    local selected=next(f.chars)
    local single=not selected or not next(f.chars,selected)
    local players=f.tab==3
    local c=filterCache[data]
    if single and c and c.n==#data and c.revision==L.revision
        and c.b==f.b and c.scope==f.scope and c.char==selected and c.players==players then
        return c.sets
    end
    local sets={char={},map={},spec={},class={},enemySpec={},season={}}
    for _,name in ipairs(L.mapsFor(f.scope and (f.scope=="Arenas" and 1 or 5) or f.b)) do sets.map[name]=true end
    for _,m in ipairs(data) do
        if m.char then sets.char[m.char]=true end
        if L.inBracket(m.b,f) then
            sets.map[L.mapName(m.map)]=true
            if m.season then sets.season[m.season]=true end
            if m.spec and (not next(f.chars) or f.chars[m.char]) then addSpec(sets.spec,m.spec,L.recorderClass(m)) end
            if f.tab==3 then
                for _,p in ipairs(m.players) do
                    local class=L.filterClass(p.class,p.spec)
                    if class~="" then sets.class[class]=true end
                    addSpec(sets.enemySpec,p.spec,class)
                end
            end
        end
    end
    filterCache[data]=single and {n=#data,revision=L.revision,b=f.b,scope=f.scope,
        char=selected,players=players,sets=sets} or nil
    return sets
end
local longNames={DEMONHUNTER="Demon Hunter",DEATHKNIGHT="Death Knight"}
local function prettyName(name)
    if name:upper()~=name then return name end
    return (name:lower():gsub("%f[%a]%a",string.upper))
end
local function classLabel(token)
    if token=="" then return "Unknown" end
    return (LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[token]) or longNames[token] or prettyName(token)
end
-- Keep localized labels and color escapes out of the stored filter keys.
local function playerFilter(x,y,w,key,title,set)
    local options,values,rows={title},{},{}
    local selected=f[key] or title
    local subkey=key.."Class"
    local function add(name,class,label,shared)
        local text=className({class=class,name=label},true)
        rows[#rows+1]={label=label,text=text}
        values[text]={name=name,class=shared and class or nil}
        if f[key]==name and (not shared or f[subkey]==class) then selected=text end
    end
    for name,classes in pairs(set) do
        if key=="class" then
            add(name,name,classLabel(name))
        else
            local shared=next(classes,next(classes))~=nil
            for class in pairs(classes) do
                if key~="enemySpec" or not f.class or f.class==class then
                    local label=prettyName(name)
                    if shared then label=label.." ("..classLabel(class)..")" end
                    add(name,class,label,shared)
                end
            end
        end
    end
    table.sort(rows,function(a,b) return a.label<b.label end)
    for _,row in ipairs(rows) do options[#options+1]=row.text end
    U.choose(x,y,w,selected,options,function(v)
        local item=values[v]
        local value=item and item.name
        if key=="class" then
            if value~=f.class then f.enemySpec,f.enemySpecClass=nil,nil end
        else
            f[subkey]=item and item.class
        end
        f[key]=value
    end)
end
local function filters(data,out)
    out.filterSets=out.filterSets or filterSets(data)
    local sets=out.filterSets
    local function choose(x,y,w,key,title,items)
        local opts={}
        for k in pairs(sets[key] or {}) do opts[#opts+1]=k end
        table.sort(opts)
        if items then opts=items end
        table.insert(opts,1,title)
        U.choose(x,y,w,tostring(f[key] or title),opts,function(v) f[key]=v if v==title then f[key]=nil end end)
    end
    local names,chars={},{"All characters"}
    local wrap=U.width<1150
    local width=U.width-40
    U.region(20,78,wrap and 726 or 1240,20,78,width)
    for k in pairs(sets.char) do names[#names+1]=k end
    table.sort(names)
    for _,k in ipairs(names) do chars[#chars+1]=k end
    U.choose(20,78,203,next(f.chars) or chars[1],chars,function(v)
        L.selectCharacter(v~=chars[1] and v or nil)
    end)
    local periods={"This season","Session","Week","Month","All time"}
    local seasons={}
    for season in pairs(sets.season) do seasons[#seasons+1]=season end
    table.sort(seasons)
    for i=#seasons,1,-1 do periods[#periods+1]="Season "..seasons[i] end
    local unavailable=f.period=="This season" and not L.sample and (not out.season or out.season<=0)
    U.choose(231,78,161,unavailable and "Season unavailable" or f.period,periods,function(v) f.period=v f.season=tonumber(v:match("^Season (%d+)")) end)
    playerFilter(400,78,156,"spec","All specs",sets.spec)
    choose(564,78,182,"map","All maps")
    if wrap then U.region(754,78,506,20,120,width) end
    choose(754,78,171,"result","All results",{"Win","Loss","Draw","Incomplete"})
    if f.scope then
        B(933,78,207,33,"This bracket",function() L.setScope(nil) L.changed() end)
    elseif f.tab==3 and f.b~=6 then
        U.input(933,78,207,f.search,"Name + Enter",function(v) f.search=v end)
    elseif f.b~=6 then
        for i,key in ipairs({"cr","mmr"}) do
            B(933+(i-1)*106,78,101,33,key:upper(),function()
                f[key]=not f[key]
                if not f.cr and not f.mmr then f[key=="cr" and "mmr" or "cr"]=true end
                L.refresh()
            end,f[key],14,key=="mmr" and "Show or hide matchmaking rating (MMR) on the chart." or "Show or hide character rating (CR) on the chart.")
        end
    else choose(933,78,207,"size","Team size",{2,3}) end
    B(1148,78,112,33,"Stats",openStats,false,14,"View win streaks, results and average match length for these filters.")
    U.region()
    U.gridY=wrap and 166 or 124
    if f.tab==1 then return end
    if f.tab==3 then
        if f.b==6 then
            U.input(20,U.gridY,width,f.search,"Name + Enter",function(v) f.search=v end)
            U.gridY=U.gridY+42
        end
        if not f.morePlayers then return end
        U.region(274,121,U.slim and 360 or 773,20,U.gridY,width)
    else
        U.region(20,121,U.slim and 617 or 1240,20,U.gridY,width)
        U.input(20,121,246,f.search,"Player name + Enter",function(v) f.search=v end)
    end
    for i,k in ipairs({"from","to"}) do
        U.input(274+(i-1)*184,121,176,f[k],k.." YYYY-MM-DD",function(v)
            if v=="" then f[k]=nil
            elseif not L.validDate(v) then print("Enter a valid date in YYYY-MM-DD format.")
            elseif (k=="from" and f.to and v>f.to) or (k=="to" and f.from and v<f.from) then
                print("The start date must be on or before the end date.")
            else f[k]=v end
        end)
    end
    if U.slim and (f.tab==3 or f.tab==4 or f.profile) then
        U.gridY=U.gridY+42
        U.region(645,121,402,20,U.gridY,width)
    end
    if f.tab==3 then
        playerFilter(645,121,195,"class","All classes",sets.class)
        playerFilter(850,121,197,"enemySpec","Player specs",sets.enemySpec)
    elseif f.tab==4 then
        U.choose(650,121,188,"Minimum   "..f.min,{1,3,5,10,20,50},function(v) f.min=v end)
        choose(848,121,199,"side","Both sides",{"With","Against"})
    elseif f.profile then B(650,121,380,33,"Clear profile   /   "..f.profileName,function() f.profile=nil L.changed() end) end
    U.region()
    U.gridY=U.gridY+42
    if f.tab==5 then
        local span=(width-12)/3
        for i,v in ipairs({L.brackets[f.b],"Arenas","Battlegrounds"}) do
            local scope=i>1 and v or nil
            B(20+(i-1)*(span+6),U.gridY,span,33,i==1 and "Only "..v or "All "..v,function()
                L.setScope(scope)
                L.changed()
            end,f.scope==scope,15,i==2 and "All arena brackets including skirmishes" or i==3 and "Both rated battleground brackets" or "Selected bracket only")
        end
        U.gridY=U.gridY+42
    end
end

local function avgText(v)
    if v==nil then return "—" end
    if v>=1000 then return short(v) end
    return (("%.2f"):format(v):gsub("0+$",""):gsub("%.$",""))
end
local function recordTip(row)
    local s=row.stats
    local lines={row.name,f.playerSide=="with" and "Your record together" or "Your record against",summary(s)}
    if f.b==1 then
        lines[#lines+1]="Confirmed rounds only. Lobby totals cannot be split by side."
    else
        lines[#lines+1]=" "
        lines[#lines+1]="Their averages  /  Games reporting each stat"
        local function stat(label,value,count)
            if count then lines[#lines+1]=label.."    "..avgText(value).."    ("..count..")" end
        end
        stat("Damage",s.damageAvg,s.damageN)
        stat("Healing",s.healingAvg,s.healingN)
        stat("Killing blows",s.kbAvg,s.kbN)
        stat("Deaths",s.deathsAvg,s.deathsN)
        local names={}
        for name in pairs(s.objectives or {}) do names[#names+1]=name end
        table.sort(names)
        for _,name in ipairs(names) do
            local a=s.objectives[name]
            stat(name,a.value/a.valueN,a.valueN)
        end
    end
    lines[#lines+1]=clickHint()
    return table.concat(lines,"\n")
end
local function directory(out)
    local y,w=U.gridY,U.width-40
    local side=f.playerSide
    local tabWidth=math.min(137,(w-130)/3)
    for i,item in ipairs({{nil,"All players"},{"with","Teammates"},{"against","Opponents"}}) do
        local key=item[1]
        B(20+(i-1)*tabWidth,y,tabWidth-5,33,item[2],function()
            f.playerSide,f.sort,f.page,U.offset=key,nil,1,0
            L.refresh()
        end,key==side,14)
    end
    U.gridY=y+41
    local extra=f.from or f.to or f.class or f.enemySpec
    B(20+w-128,y,128,33,f.morePlayers and "Hide filters" or extra and "Filters active" or "More filters",function()
        f.morePlayers=not f.morePlayers
        U.offset=0 L.refresh()
    end,extra~=nil,14,"Filter by dates, player class or specialization.")
    if side then
        local minimum=f.playerMinimum or 1
        local rows,names,selected=L.playerRecords(out,side,minimum,f.playerObjective,f.sort,f.desc)
        local x=20+tabWidth*3
        local right=20+w-135
        if right-x<130 or (selected and right-x<346) then
            x,y,right=20,y+41,20+w
            U.gridY=U.gridY+41
        end
        U.choose(x,y,130,"Min. "..minimum,{1,2,3,5,10,20,50},function(v) f.playerMinimum=v end)
        if selected then
            U.choose(x+136,y,math.min(340,right-x-136),"Objective  /  "..selected,names,function(v) f.playerObjective=v end)
        end
        local shuffle=f.b==1
        local cols={{"Player",237,"name"},{"Spec",110,"spec"},{shuffle and "Rounds" or "Games",82,"n"},
            {"Wins",68,"w"},{"Losses",76,"l"},{"Win %",80,"rate",shuffle and "Your win rate by confirmed round." or "Your win rate in these games."}}
        if shuffle then cols[7]={"Draws",82,"draw"}
        else
            cols[7]={"Damage",102,"damageAvg","Their average damage per game."}
            cols[8]={"Healing",102,"healingAvg","Their average healing per game."}
            cols[9]={"KB",55,"kbAvg","Their average killing blows per game."}
            cols[10]={"Deaths",79,"deathsAvg","Their average deaths per game."}
            if selected then cols[11]={"Objective",104,"objectiveAvg","Their average per game for "..selected.."."} end
        end
        grid(166,nil,rows,cols,function(p,top,firstWidth)
            icon(p,36,top+5,23,true)
            T(66,top,firstWidth-36,33,className(p,true),14)
            return {"",p.spec,p.n,p.w,p.l,pct(p.rate),shuffle and p.stats.draw or avgText(p.damageAvg),
                avgText(p.healingAvg),avgText(p.kbAvg),avgText(p.deathsAvg),avgText(p.objectiveAvg)}
        end,profile,recordTip)
        return
    end
    local rows=L.sorted(out,"players",f.sort or "n",not f.sort or f.desc)
    grid(166,nil,rows,{
        {"Player",242,"name"},{"Spec",118,"spec"},{"Seen",66,"n"},{"First",92,"first"},{"Last",92,"last"},
        {"With win %",120,"withRate","Your win rate as teammates."},{"With W-L",100},
        {"Against win %",145,"againstRate","Your win rate as opponents."},{"Against W-L",116}},
        function(p,y,firstWidth)
            local function record(s)
                if s.n==0 then return "—" end
                return s.w.." - "..s.l
            end
            icon(p,36,y+5,23)
            T(66,y,firstWidth-36,33,className(p,true),14)
            return {"",p.spec,p.n,date("%d %b %y",p.first),date("%d %b %y",p.last),
                pct(p.with.rate),record(p.with),pct(p.against.rate),record(p.against)}
        end,profile,playerTip)
end
local function history(out)
    local ordered=L.sorted(out,"rows",f.sort or "t",not f.sort or f.desc)
    if f.scope then
        grid(166,f.scope.."   /   "..(f.map or "All maps"),ordered,
            {{"Date",180,"t"},{"Bracket",150,"b"},{"Character",220,"char"},{"Spec",160,"spec"},{"Map",218,"map"},{"Result",124,"result"},{"Time",100,"seconds"},{"CR Δ",90,"dc"}},
            function(m) return {date("%d %b %y  %H:%M",m.t),L.brackets[m.b],m.char,m.spec,m.map,result(m),dur(m.seconds),D(m.dc)} end,L.open)
        return
    end
    local u=out.players[f.profile]
    local title=u and (u.name.."    /    With   "..summary(u.with).."    Against   "..summary(u.against)) or "Match History"
    local rated=f.b~=6
    grid(166,title,ordered,
        {{"Date",158,"t"},{"Character",184,"char"},{"Spec",115,"spec"},{"Map",186,"map"},{"Result",112,"result"},{"Time",73,"seconds"},
        {rated and "CR" or "Size",90,rated and "cr" or "size"},{rated and "CR Δ" or "",85,rated and "dc" or nil},{rated and "MMR" or "",98,rated and "mmr" or nil},{rated and "MMR Δ" or "",95,rated and "dm" or nil}},
        function(m) return {date("%d %b %y  %H:%M",m.t),m.char,m.spec,m.map,result(m),dur(m.seconds),rated and (m.cr or "—") or (L.rosterSize(m) or "Partial"),rated and D(m.dc) or "",rated and (L.mmrText(m) or "—") or "",rated and D(m.dm) or ""} end,L.open)
end
local function breakdown(out)
    local map=f.tab==5
    local rows=L.list(map and out.maps or out.comps,f.sort or "rate",not f.sort or f.desc,function(s)
        return map or s.n>=f.min and (not f.side or s.side==f.side)
    end)
    local rated=f.b~=6 and not f.scope
    local function mapSummary(s)
        if not f.scope then return summary(s) end
        return s.n.." played   "..s.w.." W   "..s.l.." L   "..s.draw.." D   "..pct(s.rate)
    end
    local title=map and ((f.scope or L.category(f.b)).."   /   "..mapSummary(out.total)) or f.b==1 and "Confirmed round compositions" or "Compositions"
    if map and #rows>0 then
        local ranked=L.list(out.maps,"rate",true,function(s) return s.n>0 end)
        if #ranked>1 and not U.slim then
            title=title.."      Best   "..ranked[1].name.."   "..pct(ranked[1].rate).."        Worst   "..ranked[#ranked].name.."   "..pct(ranked[#ranked].rate)
        end
    end
    grid(166,title,rows,{{map and "Map" or "Lineup",570,"name"},{f.b==1 and not map and "Rounds" or "Matches",105,"n"},{"Wins",92,"w"},{"Losses",92,"l"},{"Draws",90,"draw"},{"Win %",106,"rate"},{rated and "Avg CR Δ" or "",151,rated and "dcAvg" or nil}},
        function(s,y,firstWidth)
            if map then mapArt(s.name,37,y+3,61,27) T(114,y,firstWidth-85,33,s.name,15) end
            return {map and "" or s.name,s.n,s.w,s.l,s.draw,pct(s.n>0 and s.rate),rated and D(s.dcAvg) or ""}
        end,map and function(s) f.map=s.name f.tab=2 L.changed() end or nil,function(s) return s.name.."\n"..mapSummary(s) end)
end

function L.changed()
    local keepRate=f.tab==3 and (f.sort=="rate" or f.sort=="withRate" or f.sort=="againstRate") and f.sort
    f.trendSkip=0
    f.trendFocus=nil
    f.expandedTrend=nil
    if U.checkPopup then U.checkPopup.edit:ClearFocus() U.checkPopup:Hide() end
    f.inspector,f.profileReturn=nil,nil
    L.cached=nil
    U.offset=0
    f.mapPage,f.ratingPage=1,1
    f.group,f.page,f.sort,f.selected,f.detail,f.performance,f.confirm=1,1,nil,nil,nil,nil,nil
    if keepRate then f.sort=keepRate end
    L.refresh()
end
function L.toggleSample()
    L.sample=not L.sample
    f.settings=nil
    L.reset()
    L.changed()
end
function L.home()
    if f.scope and f.detail then f.b=f.detail.b end
    local chars,period,season=f.chars,f.period,f.season
    L.reset()
    f.chars,f.period,f.season=chars,period,season
    f.tab,f.settings,f.cr,f.mmr=1,nil,true,true
    L.changed()
end
local bracketOrder={5,1,2,3,4,6}
local function navigation(w)
    local compact=w<(L.sample and 1000 or 900)
    local pageW=compact and math.min(178,math.floor(w*.24)) or math.min(202,math.floor(w*.19))
    local controls=w-(compact and 134 or 158)
    local sampleW=L.sample and not compact and 108 or 0
    local pageX=controls-pageW-sampleW-10
    U.home(14,L.home)
    local left,span=66,pageX-76
    local unit=span/(compact and 3 or 6)
    local x=left
    for i,b in ipairs(bracketOrder) do
        local second=compact and i>3
        if compact and i==4 then x=left end
        local weight=compact and 1 or b==1 and 1.42 or b==6 and 1.18 or .85
        local width=unit*weight
        local title=compact and b==1 and "Shuffle" or L.brackets[b]
        B(x,compact and (second and 34 or 4) or 15,width-4,compact and 27 or 40,title,function()
            if f.b~=b or f.scope then
                f.b=b
                L.resetBracket()
            end
            f.settings=nil
            L.changed()
        end,not f.scope and f.b==b,compact and 13 or 15,
            b==4 and "Rated battlegrounds" or b==5 and "Battleground Blitz" or L.brackets[b])
        x=x+width
    end
    U.choose(pageX,15,pageW,L.tabs[f.tab],L.tabs,function(name)
        for i,value in ipairs(L.tabs) do if name==value then L.switchTab(i) break end end
        f.settings=nil
    end,true)
    local row=L.sample and compact
    if L.sample then
        B(compact and controls or controls-sampleW,row and 34 or 15,row and 119 or sampleW-6,
            row and 27 or 40,"Exit test",L.toggleSample,true,14,"Return to your saved matches.")
    end
    B(controls,row and 4 or 15,compact and 81 or 94,row and 27 or 40,"Settings",function()
        f.toolsPage=nil f.settings=not f.settings L.changed()
    end,f.settings,14)
    B(w-(compact and 47 or 57),row and 4 or 15,compact and 32 or 40,row and 27 or 40,
        "|cff"..accent.."X|r",function() U.root:Hide() end,false,17,"Close")
    U.rect(15,64,w-30,1,U.tint(.36))
end
function L.refresh()
    if not U.root or not U.root:IsShown() then return end
    if U.dragging then U.redraw=true return end
    accent,ice=L.theme.text,L.theme.pale
    U.clear()
    if U.transfer then U.transfer:Hide() end
    U.gridY=nil
    navigation(U.width)
    U.body()
    if f.settings then L.settings() return end
    if f.inspector then
        local data=L.sample and L.samples() or L.db.matches
        if f.inspector.history then encounterHistory(f.inspector,data)
        else L.drawInspector(f.inspector,data,icon,className,historyFor,mapArt) end
        return
    end
    if f.detail then detail(f.detail) return end
    local data=L.sample and L.samples() or L.db.matches
    local out=L.cached
    if not out or out.revision~=L.revision or (out.expires and time()>=out.expires)
        or (f.period=="This season" and out.season~=L.currentSeason()) then
        out=L.analyze(data,f.tab==3 or f.tab==4 or f.profile~=nil,f.tab~=4)
        if f.selected then
            local selected=f.selected
            f.selected=nil
            for _,m in ipairs(out.rows) do
                if m==selected then f.selected=m break end
            end
        end
        out.revision=L.revision
        L.cached=out
    end
    if f.performance then performance(out) return end
    filters(data,out)
    if f.tab==1 then overview(out,L.sorted(out,"maps","n",true))
    elseif f.tab==2 then history(out)
    elseif f.tab==3 then directory(out)
    else breakdown(out) end
end

