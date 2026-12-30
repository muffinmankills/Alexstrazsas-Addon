local _,L=...
local U=L.ui
local order={2,3,4,1,5}
local names={"Shuffle","2v2","3v3","RBG","Blitz"}
local panel,ticker,ratings
local function readable(v)
    if issecretvalue and issecretvalue(v) or canaccessvalue and not canaccessvalue(v) then return nil end
    if type(v)=="table" and canaccesstable and not canaccesstable(v) then return nil end
    return v
end
-- A slot can disappear between the status and timing queries.
local function results(ok,...)
    if ok then return ... end
    return nil
end
local function queueRead(fn,...)
    if fn then return results(pcall(fn,...)) end
    return nil
end
local function seconds(v)
    v=readable(v)
    if type(v)=="number" and v>=0 and v<4294967295 then return v end
end
-- Don't let a sentinel queue count turn an overlay refresh into an unbounded scan.
local function queueCount(v)
    v=readable(v)
    if type(v)=="number" and v>=0 and v<=64 and v==math.floor(v) then return v end
    return 0
end
local function clock(v)
    if not v then return "—" end
    v=math.floor(v)
    if v>=3600 then return ("%d:%02d:%02d"):format(math.floor(v/3600),math.floor(v/60)%60,v%60) end
    return ("%02d:%02d"):format(math.floor(v/60),v%60)
end

-- Blizzard reports battlefield times in milliseconds and LFG times in seconds.
-- Always read the queue slot's own wait, including after a UI reload.
function L.overlayQueues()
    local rows={}
    local function add(label,wait,avg,status)
        if type(label)~="string" or not label:find("%S") then label="World PvP" end
        rows[#rows+1]={label=label,wait=status or clock(wait),avg=clock(avg and avg>0 and avg or nil)}
    end
    if GetMaxBattlefieldID and GetBattlefieldStatus then
        local slots=queueCount(queueRead(GetMaxBattlefieldID))
        for i=1,slots do
            local status,map,size,rated,paused,kind,_,_,_,_,_,solo=queueRead(GetBattlefieldStatus,i)
            status=readable(status)
            if status=="queued" or status=="confirm" then
                local label=readable(map)
                if type(label)~="string" or not label:find("%S") then label=nil end
                size=readable(size)
                if label=="Rated Solo Shuffle" or label=="Solo Shuffle" then label="Solo Shuffle"
                elseif label=="Battleground Blitz" or label=="Rated Battleground Blitz" then label="Blitz"
                elseif label=="Random Epic Battleground" then label="Random Epic BG"
                elseif label=="Random Battleground" then label="Random BG"
                elseif label=="Rated Battleground" then label="Rated BG"
                elseif readable(kind)=="ARENASKIRMISH" then label="Skirmish"
                elseif readable(solo) and size==3 then label="Solo Shuffle"
                elseif readable(rated) and (size==2 or size==3) and not readable(solo) then label=size.."v"..size
                end
                local wait=seconds(queueRead(GetBattlefieldTimeWaited,i))
                local avg=seconds(queueRead(GetBattlefieldEstimatedWaitTime,i))
                add(label and label~="" and label or "PvP",wait and wait/1000,avg and avg/1000,
                    status=="confirm" and "Ready" or readable(paused) and "Paused")
            end
        end
    end
    local function finder(category,mode,queue)
        local _,_,_,_,_,_,_,_,_,_,name,avg,_,_,_,_,start,id=queueRead(GetLFGQueueStats,category,queue)
        local label=readable(name)
        id=queue or readable(id)
        if (type(label)~="string" or not label:find("%S")) and id then label=readable(queueRead(GetLFGDungeonInfo,id)) end
        start,avg=seconds(start),seconds(avg)
        add(type(label)=="string" and label:find("%S") and label or (category==LE_LFG_CATEGORY_RF and "Raid Finder" or "Group Finder"),
            start and start>0 and math.max(0,GetTime()-start),avg,
            mode=="proposal" and "Ready")
    end
    if GetLFGMode and GetLFGQueueStats then
        for category=1,queueCount(NUM_LE_LFG_CATEGORYS) do
            local mode=readable(queueRead(GetLFGMode,category))
            if mode=="queued" or mode=="proposal" then
                local list
                if category==LE_LFG_CATEGORY_RF then
                    local buffer={}
                    list=readable(queueRead(GetLFGQueuedList,category,buffer))
                    if type(list)~="table" then list=readable(buffer) end
                end
                local first=#rows
                if type(list)=="table" then
                    for id in pairs(list) do
                        local sub=readable(queueRead(GetLFGMode,category,id))
                        if sub=="queued" or sub=="proposal" then finder(category,sub,id) end
                    end
                end
                if first==#rows then finder(category,mode) end
            end
        end
    end
    if GetWorldPVPQueueStatus then
        for i=1,queueCount(MAX_WORLD_PVP_QUEUES) do
            local status,name,_,_,avg,start,paused=queueRead(GetWorldPVPQueueStatus,i)
            if readable(status)=="confirm" then
                add(readable(name) or "World PvP",nil,nil,"Ready")
            elseif readable(status)=="queued" then
                start,avg=seconds(start),seconds(avg)
                add(readable(name) or "World PvP",start and start>0 and math.max(0,GetTime()-start/1000),
                    avg and avg/1000,readable(paused) and "Paused")
            end
        end
    end
    return rows
end

local function metric(o,b)
    return (b==1 or b==5) and not o["cr"..b] and "MMR" or "Rating"
end
-- Only retain the latest readings for the current character. Imported games
-- need not be in date order, and CR and MMR can arrive on different updates.
local latest
local function latestRatings(matches,season,guid,char,spec)
    if latest and latest.matches==matches and latest.n==#matches and latest.rev==L.revision
        and latest.season==season and latest.guid==guid and latest.char==char and latest.spec==spec then
        return latest
    end
    local cr,mmr={},{}
    -- Imported matches often repeat a realm-qualified name without a GUID.
    local lastName,sameName
    for i=1,#matches do
        local m=matches[i]
        local b=m.b
        local solo=b==1 or b==5
        if m.finished and m.season==season and b and b<=5 and (not solo or (spec and m.spec==spec)) then
            local newerCR=m.cr and (not cr[b] or L.earlierMatch(cr[b],m))
            local newerMMR=solo and m.mmr and m.mmr>0 and (not mmr[b] or L.earlierMatch(mmr[b],m))
            if (newerCR or newerMMR) and (not guid or not m.guid) and m.char~=lastName then
                lastName=m.char
                sameName=char and L.fullName(lastName)==char
            end
            if (newerCR or newerMMR) and ((guid and m.guid and guid==m.guid)
                or (not guid or not m.guid) and sameName) then
                if newerCR then cr[b]=m end
                if newerMMR then mmr[b]=m end
            end
        end
    end
    latest={matches=matches,n=#matches,rev=L.revision,season=season,guid=guid,char=char,spec=spec,Rating=cr,MMR=mmr}
    return latest
end
function L.overlayRatings()
    local o=L.options.hud
    if not (o[1] or o[2] or o[3] or o[4] or o[5]) then return {},false end
    local guid=readable(queueRead(UnitGUID,"player"))
    if type(guid)~="string" or guid=="" then guid=nil end
    local name,realm=queueRead(UnitFullName,"player")
    name,realm=readable(name),readable(realm)
    if not realm or realm=="" then realm=readable(queueRead(GetNormalizedRealmName)) end
    local char=type(name)=="string" and name~="" and type(realm)=="string" and realm~="" and L.fullName(name.."-"..realm) or nil
    local season=L.currentSeason()
    local S=C_SpecializationInfo
    local getIndex=S and S.GetSpecialization or GetSpecialization
    local getInfo=S and S.GetSpecializationInfo or GetSpecializationInfo
    local index=readable(queueRead(getIndex))
    local spec
    if type(index)=="number" and index>0 then
        local _,value=queueRead(getInfo,index)
        value=readable(value)
        if type(value)=="string" and value~="" then spec=value end
    end
    local rows={}
    local waiting=not season or season<=0 or not (guid or char)
    local best=not waiting and latestRatings(L.db.matches,season,guid,char,spec)
    for _,b in ipairs(order) do
        if o[b] then
            local mode=metric(o,b)
            local m=best and best[mode][b]
            local before,after,delta
            if m then
                if mode=="MMR" then before,after,delta=m.pre,m.mmr,m.dm
                else before,after,delta=m.before,m.cr,m.dc end
                if before then delta=after-before
                elseif delta then
                    before=after-delta
                    if before<0 or mode=="MMR" and before==0 then before,delta=nil,nil end
                end
            end
            rows[#rows+1]={label=names[b].." "..mode,before=before,after=after,delta=delta}
        end
    end
    return rows,waiting or (not spec and (o[1] or o[5]))
end

local fonts={
    {"Game default",STANDARD_TEXT_FONT},
    {"Arial","Fonts\\ARIALN.TTF"},
    {"Skurri","Fonts\\skurri.ttf"},
    {"Morpheus","Fonts\\MORPHEUS.TTF"},
}
local function inside()
    local inInstance,kind=queueRead(IsInInstance)
    return readable(inInstance)~=false or readable(kind)~="none"
end
local function hide()
    ratings,latest=nil,nil
    if ticker then ticker:Cancel() ticker=nil end
    if panel then
        if panel.dragging then panel:StopMovingOrSizing() panel.dragging=nil end
        panel:Hide()
    end
end
local function anchor()
    local o=L.options.hud
    panel:ClearAllPoints()
    local screenHeight=UIParent:GetHeight()/panel:GetScale()
    panel:SetPoint("TOPLEFT",UIParent,"BOTTOMLEFT",
        (o.x or .71)*UIParent:GetWidth()/panel:GetScale(),math.min(screenHeight-27,(o.y or .59)*screenHeight))
end
local function makeControls()
    local button=CreateFrame("Button",nil,panel)
    button:SetSize(25,26)
    button:Hide()
    button:EnableMouse(true)
    button:RegisterForClicks("LeftButtonUp")
    local function glyph(locked)
        local icon=button:CreateTexture(nil,"ARTWORK")
        icon:SetSize(16,16)
        icon:SetPoint("CENTER",button,"CENTER",0,0)
        icon:SetTexture(L.art.."Padlock","CLAMP","CLAMP","LINEAR")
        icon:SetTexCoord(locked and 0 or .5,locked and .5 or 1,0,1)
        return icon
    end
    button.closed,button.opened=glyph(true),glyph(false)
    local function hint(self)
        GameTooltip:SetOwner(self,"ANCHOR_TOP")
        GameTooltip:SetText(L.options.hud.locked and "Click to unlock the overlay" or "Drag the overlay to move it. Click here to lock.")
        GameTooltip:Show()
    end
    button:SetScript("OnEnter",hint)
    button:SetScript("OnLeave",function() GameTooltip:Hide() end)
    L.watchScript(button,"OnClick","Overlay",function(self)
        L.options.hud.locked=not L.options.hud.locked
        L.updateOverlay()
        if L.f.settings then L.refresh() end
        hint(self)
    end)
    panel.lockButton=button
    local gear=CreateFrame("Button",nil,panel)
    gear:SetSize(25,26)
    gear:SetPoint("RIGHT",button,"LEFT",0,0)
    gear:EnableMouse(true)
    gear:RegisterForClicks("LeftButtonUp")
    local icon=gear:CreateTexture(nil,"ARTWORK")
    icon:SetSize(16,16)
    icon:SetPoint("CENTER",gear,"CENTER",0,0)
    icon:SetTexture(L.art.."OverlayGear","CLAMP","CLAMP","LINEAR")
    gear:SetScript("OnEnter",function(self)
        icon:SetVertexColor(unpack(L.theme.ink))
        GameTooltip:SetOwner(self,"ANCHOR_TOP")
        GameTooltip:SetText("MMR overlay settings")
        GameTooltip:Show()
    end)
    gear:SetScript("OnLeave",function()
        icon:SetVertexColor(1,1,1)
        GameTooltip:Hide()
    end)
    L.watchScript(gear,"OnClick","Overlay",function()
        GameTooltip:Hide()
        L.openSettings("hud")
    end)
    gear:Hide()
    panel.gearButton=gear
    -- Geometry checks work even with mouse input disabled on the locked panel.
    -- The short delay bridges the trip from a label to the button above it.
    local elapsed,away=0,0
    L.watchScript(panel,"OnUpdate","Overlay",function(self,dt)
        if L.editMode then return end
        elapsed=elapsed+dt
        if elapsed<.04 then return end
        local shown=button:IsShown()
        if self:IsMouseOver() or (shown and (button:IsMouseOver() or gear:IsMouseOver())) then
            away=0
            if not shown then button:Show() gear:Show() end
        elseif shown then
            away=away+elapsed
            if away>=.16 then button:Hide() gear:Hide() end
        end
        elapsed=0
    end)
    panel:SetScript("OnHide",function()
        button:Hide()
        gear:Hide()
        elapsed,away=0,0
    end)
end
local function create()
    panel=CreateFrame("Frame","AlexstrazsasAddonRatings",UIParent)
    panel:SetClampedToScreen(true)
    panel:SetMovable(true)
    panel:RegisterForDrag("LeftButton")
    panel.bg=panel:CreateTexture(nil,"BACKGROUND")
    panel.bg:SetAllPoints()
    panel.line=panel:CreateTexture(nil,"ARTWORK")
    panel.line:SetPoint("TOPLEFT")
    panel.line:SetWidth(2)
    panel.cells={}
    makeControls()
    panel:SetScript("OnDragStart",function(self)
        if L.editMode or not L.options.hud.locked then self.dragging=true self:StartMoving() end
    end)
    panel:SetScript("OnDragStop",function(self)
        if not self.dragging then return end
        self:StopMovingOrSizing()
        self.dragging=nil
        local o=L.options.hud
        local left,top=self:GetLeft(),self:GetTop()
        if left and top then
            o.x=math.min(1,math.max(0,left*self:GetScale()/UIParent:GetWidth()))
            o.y=math.min(1,math.max(0,top*self:GetScale()/UIParent:GetHeight()))
        end
        -- Queue and scoreboard updates defer rendering during a drag.
        L.updateOverlay()
    end)
    L.overlayFrame=panel
end
local muted,white,up,down="bac9dc","f4f9ff","57eda7","ff817b"
local fontNames,faces={},{}
for i,face in ipairs(fonts) do fontNames[i]=face[1] faces[face[1]]=face[2] end
local function style(text,o,size)
    local flags=o.outline and "OUTLINE" or ""
    if not text:SetFont(fonts[o.font][2],size,flags) then text:SetFont(STANDARD_TEXT_FONT,size,flags) end
    text:SetShadowOffset(1,-1)
    text:SetShadowColor(0,0,0,o.shadow and 1 or 0)
end
-- Leave live FontStrings at their natural size. Measure all the cells before
-- positioning them so a wider font or a long queue name moves the next column.
local function colored(value,color)
    return "|cff"..color..value.."|r"
end
local function ratingCells(cell,o,r)
    local normal=o.textColor or muted
    cell(1,r.label,normal,13)
    -- One text run keeps the spaces independent of other rows' digit counts.
    local line=colored(r.after or "—",o.textColor or white)
    if r.before and r.after then
        line=colored(r.before,normal).." "..colored(">",L.theme.text).." "..line
    end
    local d=r.delta
    if d then
        local color=d>0 and (o.gainColor or up) or d<0 and (o.lossColor or down) or normal
        line=line.." "..colored(d>=0 and "+"..d or d,color)
    end
    cell(2,line,nil,14)
end
local function measure(text,size,value)
    local pixels=text:GetUnboundedStringWidth()
    if not pixels or pixels<=0 then pixels=text:GetStringWidth() end
    if not pixels or pixels<=0 then
        local plain=tostring(value or "—"):gsub("|cff%x%x%x%x%x%x",""):gsub("|r","")
        pixels=#plain*size*.64
    end
    return math.ceil(pixels)+4
end
local function columns(widths,ratio)
    local x=0
    local offsets={}
    for i,w in ipairs(widths) do
        if i>1 then x=x+math.ceil((#widths==3 and 10 or 4)*ratio) end
        offsets[i]=x
        x=x+w
    end
    return offsets,x
end
local function draw()
    local o=L.options.hud
    if not o.enabled or (not L.editMode and inside()) then hide() return end
    if panel.dragging then return end
    local queues={}
    if o.queues then
        queues=L.editMode and {{label="Blitz",wait="02:15",avg="05:40"}} or L.overlayQueues()
    end
    if L.editMode or #queues==0 then
        if ticker then ticker:Cancel() ticker=nil end
    elseif not ticker then ticker=C_Timer.NewTicker(1,L.watch("Overlay",draw)) end
    if #queues+#ratings==0 then panel:Hide() return end
    local used,y=0,6
    local ratio=o.size/14
    local height=math.ceil(22*ratio)
    local step=height+o.gap
    local widths={}
    local function cell(col,value,color,size)
        used=used+1
        local text=panel.cells[used]
        if not text then
            text=panel:CreateFontString(nil,"OVERLAY")
            text:SetWordWrap(false)
            panel.cells[used]=text
        end
        size=math.floor(size*ratio+.5)
        if text.fontSize~=size or text.hudFont~=o.font or text.outlined~=o.outline or text.shadowed~=o.shadow then
            style(text,o,size)
            text.fontSize,text.hudFont,text.outlined,text.shadowed=size,o.font,o.outline,o.shadow
            text.hudValue=nil
        end
        local s=color and colored(value or "—",color) or value
        if text.hudValue~=s then
            text:SetText(s)
            text.hudValue=s
            text.naturalWidth=measure(text,size,value)
        end
        widths[col]=math.max(widths[col] or 0,text.naturalWidth)
        if not text:IsShown() then text:Show() end
    end
    local function arrange(first)
        local offsets,total=columns(widths,ratio)
        for i=first,used do
            local col=(i-first)%#widths+1
            local text=panel.cells[i]
            local point=(#widths==2 or col==1) and "LEFT" or "RIGHT"
            local x=10*ratio+offsets[col]+(point=="LEFT" and 0 or widths[col])
            local cy=y+height/2
            if text.hudX~=x or text.hudY~=cy or text.hudPoint~=point then
                text:ClearAllPoints()
                text:SetPoint(point,panel,"TOPLEFT",x,-cy)
                text.hudX,text.hudY,text.hudPoint=x,cy,point
            end
            if col==#widths then y=y+step end
        end
        return total
    end
    for _,r in ipairs(ratings) do ratingCells(cell,o,r) end
    local content=arrange(1)
    -- Keep controls over the scores even when a queue name widens the panel.
    local scoreWidth=content
    if #queues>0 then
        if #ratings>0 then y=y+4 end
        local first=used+1
        widths={}
        cell(1,"QUEUE",L.theme.text,11)
        cell(2,"Waited",o.textColor or muted,12)
        cell(3,"Avg wait",o.textColor or muted,12)
        for _,q in ipairs(queues) do
            cell(1,q.label,o.textColor or white,13)
            cell(2,q.wait,q.wait=="Ready" and (o.gainColor or up) or o.textColor or L.theme.text,14)
            cell(3,q.avg,o.textColor or muted,14)
        end
        content=math.max(content,arrange(first))
    end
    for i=used+1,panel.usedCells or 0 do panel.cells[i]:Hide() end
    panel.usedCells=used
    local w,h=math.ceil(content+20*ratio),y+7
    -- Constrain only the rendered size. Keep the preferred scale so the
    -- tracker returns to it as soon as an unusually long queue disappears.
    local scale=math.min(o.scale/100,(UIParent:GetWidth()-2)/w,(UIParent:GetHeight()-2)/(h+27))
    if scale>0 and panel.renderScale~=scale then
        panel:SetScale(scale)
        panel.renderScale=scale
        panel.reanchor=true
    end
    if panel.layoutW~=w or panel.layoutH~=h then
        panel:SetSize(w,h)
        panel.line:SetHeight(h)
        panel.layoutW,panel.layoutH=w,h
    end
    -- End the hit area at the text edge, excluding measurement padding.
    -- The glyph sits six units inside that edge.
    local lockX=math.max(50,math.floor(10*ratio+(scoreWidth>0 and scoreWidth or content)-4+.5))
    if panel.lockX~=lockX then
        panel.lockButton:ClearAllPoints()
        panel.lockButton:SetPoint("BOTTOMRIGHT",panel,"TOPLEFT",lockX,0)
        panel.lockX=lockX
    end
    if panel.reanchor then anchor() panel.reanchor=nil end
    if not panel:IsShown() then panel:Show() end
end
local waitingForRatings
function L.updateOverlay()
    local o=L.options.hud
    if not o.enabled or (not L.editMode and inside()) then hide() return end
    if not panel then create() end
    if panel.editing~=L.editMode and panel.dragging then
        panel:StopMovingOrSizing()
        panel.dragging=nil
    end
    panel.editing=L.editMode
    if L.editMode then
        panel.lockButton:Hide()
        panel.gearButton:Hide()
        ratings,waitingForRatings={},false
        for _,b in ipairs(order) do
            if o[b] then
                ratings[#ratings+1]={label=names[b].." "..metric(o,b),before=1982,after=2000,delta=18}
            end
        end
    else ratings,waitingForRatings=L.overlayRatings() end
    if not panel.dragging then
        panel:SetFrameStrata(L.editMode and "HIGH" or "MEDIUM")
        panel:EnableMouse(L.editMode or not o.locked)
        local lock=panel.lockButton
        if o.locked then lock.opened:Hide() lock.closed:Show()
        else lock.closed:Hide() lock.opened:Show() end
        panel.bg:SetColorTexture(.014,.034,.065,o.opacity/100)
        if o.plain or o.opacity==0 then panel.bg:Hide() else panel.bg:Show() end
        panel.line:SetColorTexture(L.theme.r,L.theme.g,L.theme.b,.92)
        if o.plain or not o.border then panel.line:Hide() else panel.line:Show() end
        panel.reanchor=true
    end
    draw()
end
function L.overlayQueueChanged()
    if not L.options.hud.enabled then return end
    if panel and ratings then draw() else L.updateOverlay() end
end

-- Instance flags can lag PLAYER_ENTERING_WORLD. Recheck even when the
-- overlay was hidden, since hidden frames receive no OnUpdate callbacks.
local transition=0
function L.overlayWorldChanged()
    transition=transition+1
    local token=transition
    L.updateOverlay()
    if not L.options.hud.enabled then return end
    local function retry()
        if token~=transition or not L.options.hud.enabled then return end
        if L.editMode then return end
        if inside() then hide()
        elseif not ratings or waitingForRatings then L.updateOverlay() end
    end
    C_Timer.After(.4,retry)
    C_Timer.After(2,retry)
    C_Timer.After(5,retry)
end

function L.overlaySettings(x,y,w,stacked)
    local B,T,o=U.button,U.label,L.options.hud
    local left,right=x+18,x+w-18
    local span,half=w-36,(w-50)/2
    local function apply()
        L.updateOverlay()
        L.refresh()
    end
    local function toggle(key)
        return function() o[key]=not o[key] apply() end
    end
    U.box(x,y,w,264)
    T(left,y+12,span,36,"Brackets and queues",18,nil,L.theme.text)
    T(left,y+51,span,24,inside() and "The overlay returns when you leave the instance." or
        "Choose which brackets appear outside instances.",14,nil,L.theme.pale)
    local bw=(span-24)/5
    for i,b in ipairs(order) do
        B(left+(i-1)*(bw+6),y+86,bw,34,names[b],toggle(b),o[b],14,
            (o[b] and "Hide " or "Show ")..L.brackets[b].." on the overlay")
    end
    for i,b in ipairs({1,5}) do
        local start=left+(i-1)*(half+14)
        T(start,y+134,half-147,32,names[b],14)
        B(start+half-145,y+134,66,32,"MMR",function() o["cr"..b]=false apply() end,not o["cr"..b],13,"Show your matchmaking rating for "..names[b]..".")
        B(start+half-75,y+134,75,32,"Rating",function() o["cr"..b]=true apply() end,o["cr"..b],13,"Show your character rating for "..names[b]..".")
    end
    U.rect(left,y+184,span,1,U.tint(.35))
    local third=(span-12)/3
    B(left,y+204,third,34,o.queues and "Queue timers on" or "Queue timers off",toggle("queues"),o.queues,13,"Show time spent in each queue and the average wait when available.")
    B(left+third+6,y+204,third,34,o.locked and "Unlock position" or "Lock position",toggle("locked"),o.locked,13,
        "Hover over the overlay to find the lock. Unlock it, then drag the text to move it.")
    B(right-third,y+204,third,34,"Reset position",function() o.x,o.y=nil,nil apply() end,false,13)

    x,y=x+(stacked and 0 or w+14),y+(stacked and 278 or 0)
    left,right=x+18,x+w-18
    U.box(x,y,w,574)
    T(left,y+12,span-135,36,"Overlay style",18,nil,L.theme.text)
    B(right-123,y+14,123,31,"Reset colors",function()
        o.textColor,o.gainColor,o.lossColor=nil,nil,nil apply()
    end,false,13,"Restore the overlay text, gain and loss colors")
    local sample={{label="Shuffle MMR",before=2446,after=2423,delta=-23},
        {label="Blitz MMR",before=2290,after=2386,delta=96}}
    if not U.hudMeasure then
        U.hudMeasure=U.root:CreateFontString(nil,"OVERLAY")
        U.hudMeasure:Hide()
    end
    local ratio,offsets,total,widths
    for base=o.size,8,-1 do
        ratio=base/14
        widths={}
        local function probe(col,value,_,size)
            size=math.floor(size*ratio+.5)
            style(U.hudMeasure,o,size)
            U.hudMeasure:SetText(tostring(value or "—"))
            widths[col]=math.max(widths[col] or 0,measure(U.hudMeasure,size,value))
        end
        for _,r in ipairs(sample) do ratingCells(probe,o,r) end
        offsets,total=columns(widths,ratio)
        if total<=span-16 then break end
    end
    local line=math.ceil(22*ratio)
    local gap=math.min(o.gap,8)
    local tx=left+(span-total)/2
    local ty=y+106-line-gap/2
    U.rect(left,y+58,span,96,.014,.034,.065,o.plain and 0 or o.opacity/100)
    if o.border and not o.plain then U.rect(left,y+58,2,96,U.tint(.95)) end
    local function preview(col,value,color,size)
        size=math.floor(size*ratio+.5)
        local text=T(tx+offsets[col],ty,widths[col],line,value or "—",size,"LEFT",color)
        style(text,o,size)
    end
    for _,r in ipairs(sample) do
        ratingCells(preview,o,r)
        ty=ty+line+gap
    end
    T(left,y+155,span,23,"Sample ratings",12,"CENTER","9bb2c6")
    T(left,y+188,70,33,"Font",15)
    U.choose(left+64,y+188,span-64,fontNames[o.font],fontNames,function(name)
        for i,v in ipairs(fontNames) do if v==name then o.font=i break end end
        L.updateOverlay()
    end,false,faces)
    local function colorButton(i,key,labelText,default)
        local cx=left+(i-1)*(third+6)
        local hex=o[key] or default
        local button=B(cx,y+235,third,35,labelText,function()
            local original=o[key]
            L.pickColor(hex,function(value)
                if value==hex then o[key]=original else o[key]=value end
                apply()
            end)
        end,false,14,"Choose "..labelText:lower())
        local r,g,b=tonumber(hex:sub(1,2),16),tonumber(hex:sub(3,4),16),tonumber(hex:sub(5,6),16)
        if not button.swatch then
            button.swatch=button:CreateTexture(nil,"OVERLAY")
            button.swatch:SetPoint("LEFT",button,"LEFT",10,0)
            button.swatch:SetSize(13,13)
        end
        button.swatch:SetColorTexture(r/255,g/255,b/255,1)
        button.swatch:Show()
    end
    colorButton(1,"textColor","Text color",white)
    colorButton(2,"gainColor","Gains",up)
    colorButton(3,"lossColor","Losses",down)
    U.rect(left,y+288,span,1,U.tint(.35))
    local function stepper(start,top,title,key,min,max,step,suffix)
        T(start,top,half-82,32,title.."   "..o[key]..(suffix or ""),14)
        for j,d in ipairs({-step,step}) do
            B(start+half-76+(j-1)*40,top,36,32,d<0 and "-" or "+",function()
                o[key]=math.max(min,math.min(max,o[key]+d))
                if key=="opacity" then o.plain=false end
                apply()
            end,false,16,(d<0 and "Decrease " or "Increase ")..title)
        end
    end
    stepper(left,y+305,"Font size","size",11,24,1)
    stepper(right-half,y+305,"Row gap","gap",0,12,1)
    stepper(left,y+350,"Scale","scale",70,160,5,"%")
    stepper(right-half,y+350,"Backdrop","opacity",0,100,5,"%")
    U.rect(left,y+402,span,1,U.tint(.35))
    T(left,y+415,span,29,"Text and background",16,nil,L.theme.text)
    for i,key in ipairs({"plain","border","outline","shadow"}) do
        local title=({"Text only","Border","Text outline","Shadow"})[i]
        local hidden=key=="border" and o.plain
        B(left+(i-1)%2*(half+14),y+454+math.floor((i-1)/2)*44,half,34,
            hidden and "Border hidden" or title.." "..(o[key] and "on" or "off"),
            not hidden and toggle(key) or nil,o[key] and not hidden,14,hidden and "Turn off Text only to change the border." or nil)
    end
end
