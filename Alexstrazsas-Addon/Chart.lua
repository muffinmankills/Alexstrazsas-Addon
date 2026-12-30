local _,L=...
local U,f=L.ui,L.f
local colors={{1,.32,.26},{.78,.45,1},{.08,.72,1},{1,.47,.78},{.44,.88,.78},{.58,.94,.39}}
local muted="a9bfd2"
local lightColors={{.67,.03,.29},{.31,.13,.67},{.02,.33,.67},{.65,.23,.04},{.02,.40,.34},{.34,.39,.01}}
-- Texture, focal point and opacity on dark panels.
local scenes={
    Classic={"ClassicPlot",.50,.35,.46},
    Alliance={"AlliancePlot",.70,.42,.39},
    Horde={"HordePlot",.30,.42,.40},
    Graphite={"GraphitePlot",.61,.24,.32},
    Weed={"WeedPlot",.50,.50,.42},
}
local function plotBackground(x,y,w,h)
    local t=L.theme
    if w<=0 or h<=0 then return end
    if t.styled then U.rect(x,y,w,h,t.r,t.g,t.b,t.light and .07 or .045):SetDrawLayer("BACKGROUND",-8) end
    local scene=scenes[L.options.style]
    if scene then
        local du,dv=math.min(1,w/(2*h)),math.min(1,2*h/w)
        local u=math.max(0,math.min(1-du,scene[2]-du/2))
        local v=math.max(0,math.min(1-dv,scene[3]-dv/2))
        local photo=U.image(x,y,w,h,L.art..scene[1])
        photo:SetDrawLayer("BACKGROUND",L.options.style=="Weed" and -8 or -7)
        photo:SetTexCoord(u,u+du,v,v+dv)
        photo:SetVertexColor(1,1,1,t.light and .18 or scene[4])
    end
    if L.options.style=="Weed" then
        local size=math.min(w,h)*.95
        local leaf=U.image(x+(w-size)/2,y+(h-size)/2,size,size,L.art.."Leaf")
        leaf:SetDrawLayer("BACKGROUND",-7)
        leaf:SetVertexColor(1,1,1,t.light and .28 or .22)
        return
    end
    if L.options.style~="Kitty Pop" then return end
    -- Keep the portrait's headroom and aspect ratio at both graph sizes.
    local width=math.min(w,h*1.5)
    local scale=math.max(width/375,h/467)
    local u=(375-width/scale)*.5
    local left=x+(w-width)*.5
    local photo=U.image(left,y,width,h,L.art.."KittyPlot")
    photo:SetDrawLayer("BACKGROUND",-7)
    photo:SetTexCoord((u+.5)/512,(u+width/scale-.5)/512,.5/512,(h/scale-.5)/512)
    photo:SetVertexColor(1,.87,.96,t.light and .32 or .26)
    if width<w and CreateColor then
        local r,g,b=unpack(t.panel)
        for i=1,2 do
            local edge=U.rect(i==1 and left or left+width*.8,y,width*.2,h,1,1,1)
            edge:SetDrawLayer("BACKGROUND",-6)
            edge:SetGradient("HORIZONTAL",CreateColor(r,g,b,2-i),CreateColor(r,g,b,i-1))
            edge.plotFade=true
        end
    end
end

-- Keep just the last display mode and the points that can actually be drawn.
-- Window dimensions affect placement only, so resizing can reuse the data.
local function curve(s,key,changes,budget,multi)
    local cache=s.chart or {}
    s.chart=cache
    local old=cache[key]
    local skip=f.trendSkip or 0
    if old and old.skip==skip and old.multi==multi and old.byGame==f.byGame and old.window==f.window and old.changes==changes and old.budget==budget then
        return old
    end
    local finish=#s.points-skip
    local first=(f.window or 0)>0 and math.max(1,finish-f.window+1) or 1
    local low,high,t0,t1
    local a={}
    -- Count readable points first only for large windows. Keep the same
    -- chronological extrema without allocating a table per discarded point.
    local n=0
    if finish-first+1>budget then
        local field=changes and (key=="cr" and "dc" or "dm") or key
        for i=first,finish do
            local m=s.points[i]
            if (field=="mmr" and L.mmrValue(m)) or (field~="mmr" and m[field]) then n=n+1 end
        end
    end
    local step=n>budget and math.ceil((n-2)/math.floor((budget-2)/2))
    local count,lo,hi=0
    local last,segment,net,openingPeak=nil,0,nil,nil
    local hasTeam,hasPersonal=false,false
    for j=first,finish do
        local m=s.points[j]
        local v=m[key]
        local delta=m[key=="cr" and "dc" or "dm"]
        local before=m[key=="cr" and "before" or "pre"]
        if key=="mmr" and not changes then
            v=L.mmrValue(m)
            if v and v~=m.mmr then hasTeam=true elseif v then hasPersonal=true end
            if v~=m.mmr then before=nil end
            if last and v and (v~=m.mmr)~=(L.mmrValue(last)~=last.mmr) then last=nil end
        end
        if not changes and before then openingPeak=math.max(openingPeak or before,before) end
        if changes then v=delta end
        if delta then net=(net or 0)+delta end
        if v then
            if not last or last.season~=m.season then segment=segment+1 end
            local t=f.byGame and j-#s.points or m.t
            low,high=math.min(low or v,v),math.max(high or v,v)
            t0,t1=math.min(t0 or t,t),math.max(t1 or t,t)
            count=count+1
            if not step or count==1 or count==n then
                a[#a+1]={m=m,v=v,t=t,segment=segment,latest=j==finish}
            else
                if not lo then lo,hi={},{} end
                if not lo.v or v<lo.v then lo.v,lo.m,lo.t,lo.segment,lo.i=v,m,t,segment,j end
                if not hi.v or v>hi.v then hi.v,hi.m,hi.t,hi.segment,hi.i=v,m,t,segment,j end
                if (count-1)%step==0 or count==n-1 then
                    if lo.i>hi.i then lo,hi=hi,lo end
                    a[#a+1]=lo
                    if lo.i~=hi.i then a[#a+1]=hi end
                    lo,hi=nil,nil
                end
            end
        end
        -- Bridge missing arena team readings without making new points. A
        -- season boundary, personal MMR or a changes chart still breaks the line.
        if v then last=m
        elseif changes or key~="mmr" or not last or last.season~=m.season or
            last.b~=m.b or L.mmrValue(last)==last.mmr then last=nil end
    end
    for _,p in ipairs(a) do if not a.peak or p.v>a.peak.v then a.peak=p end end
    local peak=a.peak and a.peak.v
    if openingPeak then peak=math.max(peak or openingPeak,openingPeak) end
    if not changes and not multi and #s.points==1 and #a==1 then
        a.start=a[1].m[key=="cr" and "before" or "pre"]
        if key=="mmr" and a[1].v~=a[1].m.mmr then a.start=nil end
        if a.start then
            low,high=math.min(low,a.start),math.max(high,a.start)
            peak=math.max(peak,a.start)
        end
    end
    local result={key=key,multi=multi,changes=changes,byGame=f.byGame,window=f.window,skip=skip,budget=budget,
        low=low,high=high,t0=t0,t1=t1,points=a,count=count,peak=a.peak,start=a.start,
        peakValue=peak,net=net,hasTeam=hasTeam,hasPersonal=hasPersonal}
    cache[key]=result
    return result
end

local function marker(x,y,a,p,single,compact,hideDot)
    local c,m,key=a.c,p.m,a.key
    local current=p.latest
    local peak=p==a.peak and a.count>1
    local r=single and 6 or (current or m==f.selected) and 5 or peak and 4 or compact and 2 or 2.5
    if current or m==f.selected then
        U.rect(x-r-3,y-r-3,2*r+6,2*r+6,c[1],c[2],c[3],.18)
    end
    if not hideDot then U.point(x,y,r,c,peak) end
    r=math.max(4,r) -- Keep tooltip and scoreboard targets easy to hit.
    if single then U.label(x+14,y-13,112,26,key:upper().."   "..(a.changes and L.delta(p.v) or p.v),16) end
    if p.tip then
        U.button(x-r-3,y-r-3,2*r+6,2*r+6,nil,p.open,nil,nil,p.tip)
        return
    end
    local function stat(k,delta)
        if k=="mmr" and L.mmrValue(m)~=m.mmr then return "Team MMR  "..(L.mmrValue(m) or "—") end
        return k:upper().."  "..(m[k] or "—").."    "..L.delta(m[delta])
    end
    local tip=m.char..(m.spec and " / "..m.spec or "").."\n"..date("%b %d %Y  %H:%M",m.t).."   "..(m.map or "?")..
        "\n"..(m.result or "Incomplete")..(m.wins and m.losses and ("   "..m.wins.." - "..m.losses) or "")..
        "\n"..stat("cr","dc").."\n"..stat("mmr","dm")..(peak and "\nHighest plotted "..key:upper()..(a.changes and " change" or "") or "").."\nClick to open this match’s scoreboard"
    p.tip,p.open=tip,function() L.open(m) end
    U.button(x-r-3,y-r-3,2*r+6,2*r+6,nil,p.open,nil,nil,tip)
end

-- Count matches before sampling so zoom can recover every original point.
local function navigation(series,page,right,compact,switcher)
    local total=0
    for i=(page-1)*6+1,math.min(page*6,#series) do
        total=math.max(total,#series[i].points)
    end
    local size=math.min(total,(f.window or 0)>0 and f.window or total)
    local limit=total-size
    local skip=math.min(limit,f.trendSkip or 0)
    f.trendSkip=skip
    if total<=2 then return 0 end
    local function show(n,offset)
        f.window=n>=total and 0 or n
        f.trendSkip=math.max(0,math.min(total-n,offset))
        L.refresh()
    end
    local function zoom(delta)
        if delta>0 and size>2 then show(math.max(2,math.ceil(size/2)),skip)
        elseif delta<0 and limit>0 then show(math.min(total,size*2),skip) end
    end
    local y=compact and 215 or 255
    local x=compact and right-139 or right-58
    U.button(x,y,27,28,"-",function() zoom(-1) end,false,17,"Zoom out")
    U.button(x+31,y,27,28,"+",function() zoom(1) end,false,17,"Zoom in")
    if limit==0 then return 64 end
    local start=compact and (switcher and 61 or 31) or x-135
    local width=x-start-5
    local stride=math.ceil(size/2)
    local range=(limit-skip+1).."–"..(total-skip).." of "..total.." games per series"
    U.button(start,y,24,28,"<",function() if skip<limit then show(size,skip+stride) end end,false,14,"Older games")
    U.button(start+27,y,width-54,28,tostring(size),function() show(total,0) end,true,12,range.."\nClick to show all games")
    U.button(start+width-24,y,24,28,">",function() if skip>0 then show(size,skip-stride) end end,false,14,"Newer games")
    return 199
end

function L.chart(out,w,top,left,height,expanded)
    w=w or 895
    local compact=left~=nil
    U.region(20,208,w,left or 20,top or 208,w)
    local panel=U.box(20,208,w,height or 368)
    local theme=L.theme
    local crHex,mmrHex=theme.crHex,theme.mmrHex
    local cr,mmr=colors[1],theme.ink
    local seriesColors=theme.light and lightColors or colors
    if theme.styled then
        panel:SetBackdropColor(theme.panel[1],theme.panel[2],theme.panel[3],.94)
        if L.options.style~="Classic" or theme.light then
            cr,mmr={L.rgb(crHex)},{L.rgb(mmrHex)}
        end
    else panel:SetBackdropColor(.012,.032,.056,.94) end
    if not f.cr and not f.mmr then f.cr=true end
    local series=L.sorted(out,"series","name")
    -- Keep the small plot to one pair of lines without filtering the match list.
    local switcher=compact and #series>1
    local cycle,focusPage
    if switcher then
        local all,index=series,1
        for i,s in ipairs(all) do
            if s.name==f.trendFocus then index=i break end
            local best=all[index].points
            if s.points[#s.points].t>best[#best].t then index=i end
        end
        local focus=all[index]
        focusPage=math.ceil(index/6)
        series={focus}
        cycle=function()
            f.trendFocus=all[index%#all+1].name
            f.trendSkip=0
            L.refresh()
        end
    end
    local pages=math.max(1,math.ceil(#series/6))
    local page=math.min(f.group or 1,pages)
    local multi=#series>1
    local changes=not multi and not switcher and f.changes
    local right=20+w-14
    local legend=multi and (w<700 and 155 or 198) or 0
    local nav=navigation(series,page,right-legend,compact,switcher)
    if switcher then
        local title=series[1].name
        local label=nav<=64 and title:gsub("%-[^ ]+","").."  >" or ">"
        U.button(31,215,nav<=64 and w-115-nav or 26,28,label,cycle,false,13,title.."\nClick for the next character or spec. Expand to compare them.")
    elseif not compact or nav<=64 then
        U.label(34,214,compact and w-115-nav or 140,30,changes and "Per Game" or "Rating Trend",compact and 15 or 18)
    end
    if compact or expanded then
        U.button(compact and right-77 or 288,215,77,28,compact and "Expand" or "Collapse",function()
            if focusPage then f.group=focusPage end
            f.expandedTrend=compact
            U.offset=0
            L.refresh()
        end,false,13)
    end
    if not compact then
        if #series==1 then
            U.button(175,215,94,28,changes and "Ratings" or "Changes",function()
                f.changes=not f.changes
                L.refresh()
            end,false,14,changes and "Show recorded ratings" or "Show how much rating you gained or lost in each match")
        end
        if pages>1 then
            U.button(182,215,92,28,page.." / "..pages.."  >",function()
                f.group=page%pages+1
                f.trendFocus=series[(f.group-1)*6+1].name
                f.trendSkip=0
                L.refresh()
            end,nil,13,"Next group of characters")
        end
        U.button(right-286,215,99,28,f.byGame and "By game" or "By time",function()
            f.byGame=not f.byGame L.refresh()
        end,true,14,"By game spaces matches evenly. By time shows the gaps between matches.")
        for i,n in ipairs({10,30,0}) do
            U.button(right-180+(i-1)*61,215,58,28,n==0 and "All" or tostring(n),function()
                f.window=n f.trendSkip=0 L.refresh()
            end,(f.window or 0)==n,14,n==0 and "All filtered games" or "Last "..n.." filtered games per character and spec")
        end
    end
    U.rect(31,249,w-22,1,U.tint(.17))
    local low,high,t0,t1
    local curves={}
    local shown=math.min(6,#series-(page-1)*6)
    local budget=math.floor(420/math.max(1,shown*(f.cr and f.mmr and 2 or 1)))
    local x0,x1=80,right-legend-28
    local y0,y1=300,533
    if compact then x0,x1,y0,y1=75,right-5,305,208+height-32 end
    for i=1,6 do
        local s=series[(page-1)*6+i]
        if s then
            local c=multi and seriesColors[i] or cr
            local name=s.name -- Keep realms visible when characters share a name.
            if multi then
                local x,y=right-legend+8,261+(i-1)*49
                U.rect(x,y+7,13,3,c[1],c[2],c[3])
                U.label(x+18,y,legend-26,18,name,14,nil,nil,true)
                local last=s.points[#s.points-f.trendSkip]
                local mmr=last and L.mmrValue(last)
                U.label(x,y+19,legend-6,18,(f.cr and "CR "..(last and last.cr or "—").."   " or "")..(f.mmr and (mmr and mmr~=last.mmr and "Team " or "MMR ")..(mmr or "—") or ""),13,nil,muted)
                U.button(x,y,legend-8,40,nil,function()
                    local spec=f.spec
                    if f.b==1 or f.b==5 then spec=s.points[1].spec end
                    L.selectCharacter(s.points[1].char,spec)
                    L.changed()
                end,nil,nil,s.name.."\nFull selection\nPeak CR   "..(s.crPeak or "—").."    Net   "..L.delta(s.dc)..
                    "\nPeak MMR   "..(s.mmrPeak or "—").."    Net   "..L.delta(s.dm).."\nClick to isolate")
            end
            for _,key in ipairs({"cr","mmr"}) do
                if f[key] then
                    local ink=c
                    if key=="mmr" then
                        if not multi then ink=mmr
                        elseif f.cr and theme.light then ink={.19+.81*c[1],.19+.81*c[2],.19+.81*c[3]}
                        elseif f.cr then ink={.55+.45*c[1],.55+.45*c[2],.55+.45*c[3],.78} end
                    end
                    local a=curve(s,key,changes,budget,multi)
                    a.c=ink
                    local peak,net=a.peakValue,a.net
                    if a.low then
                        low,high=math.min(low or a.low,a.low),math.max(high or a.high,a.high)
                        t0,t1=math.min(t0 or a.t0,a.t0),math.max(t1 or a.t1,a.t1)
                    end
                    if not multi then
                        local span=(w-28-(compact and 0 or nav))/(f.cr and f.mmr and 2 or 1)
                        local x=34+#curves*span
                        local title=a.hasTeam and (a.hasPersonal and "Mixed MMR" or "Team MMR") or key:upper()
                        local color=key=="cr" and crHex or mmrHex
                        local stats=changes and ("Best  "..L.delta(peak)) or ("Peak  "..(peak or "—"))
                        if compact then
                            local last=a.points[#a.points]
                            local value=last and last.latest and last.v or "—"
                            if changes and type(value)=="number" then value=L.delta(value) end
                            U.rect(x,264,10,3,ink[1],ink[2],ink[3])
                            U.label(x+15,254,span-18,21,title.."  "..value,a.hasTeam and 12 or 15,nil,color)
                            U.label(x+15,275,span-18,16,stats,12,nil,muted)
                        else
                            U.rect(x,267,14,3,ink[1],ink[2],ink[3])
                            local label=title.."   "..stats
                            if not a.hasTeam and span>=248 then label=label.."    Net  "..L.delta(net) end
                            U.label(x+20,255,span-22,28,label,a.hasTeam and span<170 and 11 or w<700 and 13 or 15,nil,color)
                        end
                    end
                    curves[#curves+1]=a
                end
            end
        end
    end
    if multi then
        U.rect(right-legend-3,260,1,298,.47,.52,.55,.27)
        local space=w-legend-32-nav
        U.label(36,254,space,28,f.cr and f.mmr and ("CR   /   MMR (lighter)"..(space>340 and "     ·     Click a name to focus" or "")) or "Click a name to focus",13,nil,muted)
    end
    if not low then
        plotBackground(x0,y0,x1-x0,y1-y0)
        local mid=20+(w-legend)/2
        local center=(y0+y1)/2
        U.label(32,center-40,w-legend-24,48,#out.rows==0 and "No matches in this view" or changes and "No rating changes recorded" or "No ratings in this range",compact and 14 or 17,"CENTER",muted)
        if #out.rows>0 and not (f.cr and f.mmr) then
            U.button(mid-108,center+9,216,36,"Show CR and MMR",function() f.cr,f.mmr=true,true L.refresh() end)
        elseif #out.rows==0 and not L.sample then U.button(mid-108,center+9,216,36,"Explore sample data",L.toggleSample) end
        return
    end
    if f.byGame then t1=-f.trendSkip end
    local single=t0==t1
    if changes then low,high=math.min(low,0),math.max(high,0) end
    local ends=not compact and not single and not multi
    if ends then x1=right-73 end
    plotBackground(x0,y0,x1-x0,y1-y0)
    local compare=single and (curves[1].start or (curves[2] and curves[2].start))
    local startX,endX=x0+(x1-x0)*.2,x0+(x1-x0)*.68
    local margin=math.max(8,(high-low)*.08)
    local intervals=math.max(2,math.min(5,math.floor((y1-y0)/32)))
    local target=(high-low+2*margin)/intervals
    local base=1
    while target>10*base do base=base*10 end
    local step=base*(target<=2*base and 2 or base>=10 and target<=2.5*base and 2.5 or target<=5*base and 5 or 10)
    local rounding=compact and step%2==0 and step/2 or step
    low=math.floor((low-margin)/rounding)*rounding
    high=math.ceil((high+margin)/rounding)*rounding
    local ticks=(high-low)/step
    if compact then
        ticks=math.ceil(ticks)
        high=low+ticks*step
    end
    for i=0,ticks do
        local y=y0+i*(y1-y0)/ticks
        local value=math.floor(high-i*step)
        if changes and value==0 then U.rect(x0,y,x1-x0,2,U.tint(.65))
        elseif theme.styled then U.rect(x0,y,x1-x0,1,U.tint(.26))
        else U.rect(x0,y,x1-x0,1,.47,.64,.79,.16) end
        U.label(21,y-10,45,20,changes and value>0 and "+"..value or value,compact and 12 or 13,"RIGHT",muted)
    end
    local count=single and 0 or math.max(1,math.floor((x1-x0)/(t1-t0>=86400 and 124 or 96)))
    count=math.min(count,t1-t0)
    if compare then
        U.label(startX-45,y1+9,90,22,"Before",13,"CENTER",muted)
        U.label(endX-45,y1+9,90,22,"After",13,"CENTER",muted)
        if not compact then U.label(startX+50,542,endX-startX-100,22,date("%b %d  %H:%M",series[1].points[1].t),13,"CENTER",muted) end
    end
    for i=0,compare and -1 or count do
        local t=single and t0 or math.floor(t0+(t1-t0)*i/count+.5)
        local x=single and (x0+x1)/2 or x0+(x1-x0)*(t-t0)/(t1-t0)
        if not compact and i>0 and i<count then U.rect(x,y0,1,y1-y0,.45,.54,.59,.09) end
        local label
        if f.byGame then label=t==0 and "Latest" or -t.." ago"
        else
            local fmt=single and "%b %d  %H:%M" or t1-t0<300 and "%H:%M:%S" or t1-t0<86400 and "%H:%M" or t1-t0<604800 and "%d %b %H:%M" or t1-t0>31536000 and "%b %Y" or "%b %d"
            label=date(fmt,t)
        end
        local width=single and 220 or 90
        local edge=not single and not ends and i==count
        U.label(math.min(x-width/2,right-legend-width),y1+7,width,22,label,compact and 12 or 13,edge and "RIGHT" or "CENTER",muted)
    end
    local labels={}
    local guide
    for curveIndex,a in ipairs(curves) do
        local px,py,segment,lastMarker
        for index,p in ipairs(a.points) do
            local x=single and (x0+x1)/2 or x0+(x1-x0)*(p.t-t0)/(t1-t0)
            local y=y0+(y1-y0)*(high-p.v)/(high-low)
            if compare then
                local mmr=L.mmrValue(p.m)
                local closeEnd=#curves==2 and p.m.cr and mmr and math.abs(p.m.cr-mmr)*(y1-y0)/(high-low)<28
                x=endX+(closeEnd and (a.key=="cr" and (compact and -14 or -88) or 24) or 0)
                if a.start then
                    local sy=y0+(y1-y0)*(high-a.start)/(high-low)
                    U.line(startX,sy,x,y,a.c)
                    U.point(startX,sy,5,a.c,false)
                    local close=#curves==2 and curves[1].start and curves[2].start and math.abs(curves[1].start-curves[2].start)*(y1-y0)/(high-low)<22
                    if not compact then U.label(startX-92,sy-11+(close and (a.key=="cr" and -11 or 11) or 0),82,22,a.start,15,"RIGHT",a.key=="cr" and crHex or mmrHex) end
                end
            end
            if single and multi then
                -- Aligned one-game histories otherwise stack all hit targets.
                x=x+(curveIndex-(#curves+1)/2)*20
            elseif single and not compare and #curves==2 and curves[1].points[1] and curves[2].points[1] and math.abs(curves[1].points[1].v-curves[2].points[1].v)*(y1-y0)/(high-low)<28 then
                x=x+(a.key=="cr" and -85 or 55)
            end
            if px and segment==p.segment and (x~=px or y~=py) then U.line(px,py,x,y,a.c) end
            if ends and f.selected==p.m and not guide then
                U.rect(x,y0,1,y1-y0,U.tint(.6))
                guide=true
            end
            if ends and p.latest then labels[#labels+1]={y=y,p=p,a=a} end
            local following=a.points[index+1]
            local hideDot=segment==p.segment and following and following.segment==p.segment
                and not p.latest and p~=a.peak and p.m~=f.selected
                and (x-lastMarker<22 or a.count>(x1-x0)/16)
            marker(x,y,a,p,single and not multi and not compact,compact,hideDot)
            if not hideDot then lastMarker=x end
            px,py,segment=x,y,p.segment
        end
    end
    table.sort(labels,function(a,b) return a.y<b.y end)
    if #labels==2 and labels[2].y-labels[1].y<26 then
        local mid=(labels[1].y+labels[2].y)/2
        labels[1].y,labels[2].y=mid-13,mid+13
    end
    for _,item in ipairs(labels) do
        local c,v=item.a.c,item.p.v
        local label=changes and v>0 and "+"..v or tostring(v)
        U.rect(x1+12,item.y-11,60,22,c[1],c[2],c[3],.15)
        U.label(x1+12,item.y-11,60,22,label,15,"CENTER",item.a.key=="cr" and crHex or mmrHex)
        U.button(x1+12,item.y-11,60,22,nil,function() L.open(item.p.m) end,nil,nil,(f.trendSkip>0 and "Last visible " or "Latest ")..item.a.key:upper().."\nOpen scoreboard")
    end
end
