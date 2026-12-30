local _,L=...
local U=L.ui
local keys={"target","focus"}
local styles={"Corners","Diamond","Skull"}
local white,yellow,red={1,1,1},{1,.89,.02},{1,.19,.04}
local function number(n,min,max,default)
    if type(n)=="number" and n>=min and n<=max then return n end
    return default
end
function L.targetOptions(source)
    local s=type(source)=="table" and source or {}
    local o={arena=s.arena~=false,pvp=s.pvp~=false,none=s.none~=false,plateLayoutVersion=1}
    for _,key in ipairs(keys) do
        local t=type(s[key])=="table" and s[key] or {}
        -- Match the visible corner span in the arena reference. Upgrade only
        -- the old centered preset, once, so later manual sizes survive reload.
        local size=number(t.size,32,260,198)
        if not s.plateLayoutVersion and size==160 and t.style==1 and t.x==0 and t.y==0 then size=198 end
        o[key]={icon=t.icon~=false,untargeted=t.untargeted~=false,solo=t.solo~=false,
            counter=t.counter==true,locked=t.locked==true,combat=t.combat==true,percent=t.percent==true,
            style=styles[t.style] and t.style or 1,threshold=math.floor(number(t.threshold,1,39,2)),
            size=size,alpha=number(t.alpha,10,100,100),
            x=number(t.x,-250,250,0),y=number(t.y,-250,250,0),
            font=number(t.font,14,64,30),opacity=number(t.opacity,10,100,100),
            cx=number(t.cx,0,1,.5),cy=number(t.cy,0,1,key=="target" and .54 or .46)}
    end
    return o
end

-- Only public comparisons are counted. Unknown is distinct from a negative match.
local function readable(v)
    return not (issecretvalue and issecretvalue(v)) and (not canaccessvalue or canaccessvalue(v))
end
local function check(fn,...)
    if not fn then return nil end
    local ok,v=pcall(fn,...)
    if not ok or not readable(v) then return nil end
    return not not v
end
local function enemy(unit)
    return check(UnitIsPlayer,unit) and check(UnitCanAttack,"player",unit) and check(UnitIsDeadOrGhost,unit)==false
end
-- The group slot's target may be missing even though the named unit resolves.
-- Keep both references local to this scan so a roster change cannot reuse a vote.
local function namedTarget(member)
    if not UnitName then return end
    local ok,name,realm=pcall(UnitName,member)
    if not ok or not readable(name) or not readable(realm) or not name or name=="" then return end
    if realm and realm~="" then name=name.."-"..realm end
    return name.."-target"
end
local function countMember(row,unit,alternate,combat)
    if not row.valid then return end
    local matches=check(UnitIsUnit,unit,row.key)
    if matches==nil and alternate then matches=check(UnitIsUnit,alternate,row.key) end
    if matches==nil then row.partial=true
    elseif matches then
        row.total=row.total+1
        if combat then row.fighting=row.fighting+1
        elseif combat==nil and (row.opts.combat or row.opts.percent) then row.partial=true end
    end
end
local function scan(a,b)
    local needCombat=(a.valid and (a.opts.combat or a.opts.percent)) or
        (b.valid and (b.opts.combat or b.opts.percent))
    local category=LE_PARTY_CATEGORY_INSTANCE
    if not category or not check(IsInGroup,category) then category=nil end
    local raid=IsInRaid and check(IsInRaid,category)
    local subgroup=not raid and GetNumSubgroupMembers
    local ok,n=pcall(subgroup or GetNumGroupMembers,category)
    if (IsInRaid and raid==nil) or not ok or not readable(n) or type(n)~="number"
        or not (n>=0 and n<=40) or n~=math.floor(n) then
        a.partial,b.partial=true,true
        return false
    end
    if not raid and not subgroup then n=math.max(0,n-1) end
    for i=1,n do
        local member=(raid and "raid" or "party")..i
        local self=false
        if raid then self=check(UnitIsUnit,member,"player") end
        if self==nil or (self==false and not check(UnitExists,member)) then
            a.partial,b.partial=true,true
        elseif not self then
            local dead=check(UnitIsDeadOrGhost,member)
            local connected=not UnitIsConnected or check(UnitIsConnected,member)
            if dead==nil or connected==nil then
                a.partial,b.partial=true,true
            elseif not dead and connected then
                local slot=member.."target"
                local named=namedTarget(member)
                local bySlot=check(UnitExists,slot)
                local byName=named and check(UnitExists,named)
                if byName or bySlot then
                    local unit=bySlot and slot or named
                    local alternate=byName and bySlot and named or nil
                    local combat
                    if needCombat then combat=check(UnitAffectingCombat,member) end
                    countMember(a,unit,alternate,combat)
                    countMember(b,unit,alternate,combat)
                elseif bySlot==nil or (named and byName==nil) then
                    a.partial,b.partial=true,true
                end
            end
        end
    end
    return n>0
end

-- Arena and Edit mode share UIParent sizing. The plate supplies position only.
local function marker()
    local frame=CreateFrame("Frame",nil,UIParent)
    frame:EnableMouse(false)
    frame:SetFrameStrata("HIGH")
    frame.parts={}
    for _,corner in ipairs({"TOPLEFT","TOPRIGHT","BOTTOMLEFT","BOTTOMRIGHT"}) do
        for axis=1,2 do
            local t=frame:CreateTexture(nil,"ARTWORK")
            t:SetPoint(corner,frame,corner)
            frame.parts[#frame.parts+1]=t
        end
    end
    local symbol=frame:CreateTexture(nil,"ARTWORK")
    symbol:SetPoint("CENTER")
    frame:Hide()
    function frame:apply(plate,o,color)
        if self.plate~=plate or self.dx~=o.x or self.dy~=o.y then
            self:ClearAllPoints()
            self:SetPoint("CENTER",plate,"CENTER",o.x,o.y)
            self.plate,self.dx,self.dy=plate,o.x,o.y
        end
        if self.tint~=color or self.style~=o.style or self.size~=o.size or self.alpha~=o.alpha then
            local size=o.size
            self:SetSize(size,size)
            self:SetAlpha(o.alpha/100)
            for i,t in ipairs(self.parts) do
                if o.style==1 then
                    local horizontal=i%2==1
                    local long,thin=math.floor(size*.18+.5),math.max(2,math.floor(size*.07+.5))
                    t:SetSize(horizontal and long or thin,horizontal and thin or long)
                    t:SetColorTexture(color[1],color[2],color[3],1)
                    t:Show()
                else t:Hide() end
            end
            if o.style==1 then symbol:Hide()
            else
                local diamond=o.style==2
                local side=size*(diamond and .18 or .36)
                symbol:SetSize(side,side)
                symbol:SetTexture(diamond and "Interface\\Buttons\\WHITE8X8" or "Interface\\TargetingFrame\\UI-RaidTargetingIcon_8")
                symbol:SetRotation(diamond and math.pi/4 or 0)
                symbol:SetDesaturated(not diamond)
                symbol:SetVertexColor(unpack(color))
                symbol:Show()
            end
            self.tint,self.style,self.size,self.alpha=color,o.style,size,o.alpha
        end
        if not self:IsShown() then self:Show() end
    end
    return frame
end
local rows,host,refresh
local function position(frame,o)
    frame:ClearAllPoints()
    frame:SetPoint("CENTER",UIParent,"BOTTOMLEFT",UIParent:GetWidth()*o.cx,UIParent:GetHeight()*o.cy)
end
local function stopDrag(frame)
    if not frame.moving then return end
    frame:StopMovingOrSizing()
    frame.moving=nil
    local x,y=frame:GetCenter()
    local o=frame.row.opts
    if x and y then
        o.cx,o.cy=x/UIParent:GetWidth(),y/UIParent:GetHeight()
        position(frame,o)
    end
end
local function createRow(key)
    local row={key=key,marker=marker()}
    local f=CreateFrame("Frame",nil,UIParent)
    row.frame=f
    f.row=row
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart",function(self)
        if L.editMode or not row.opts.locked then self.moving=true self:StartMoving() end
    end)
    f:SetScript("OnDragStop",stopDrag)
    f:SetScript("OnHide",stopDrag)
    f:SetScript("OnMouseDown",function(_,button)
        if button=="RightButton" and row.demo and not L.editMode then row.demo=nil refresh() end
    end)
    f.label=f:CreateFontString(nil,"OVERLAY")
    f.label:SetPoint("CENTER")
    f:Hide()
    return row
end
local function render(row,grouped,blocked,same)
    local o,icon,f=row.opts,row.marker,row.frame
    local preview=row.demo and not L.editMode
    local strata=preview and "TOOLTIP" or "MEDIUM"
    if f.lastStrata~=strata then
        f:SetFrameStrata(strata)
        f.lastStrata=strata
    end
    local count=o.combat and row.fighting or row.total
    local color=count>=o.threshold and red or count>0 and yellow or white
    local plate
    if row.valid and not same and (o.icon or L.editMode) and (L.editMode or count>0 or (o.untargeted and (grouped or o.solo))) and
        C_NamePlate and C_NamePlate.GetNamePlateForUnit then
        local ok,p=pcall(C_NamePlate.GetNamePlateForUnit,row.key)
        if ok and readable(p) and p and p~=blocked and (not p.IsForbidden or check(p.IsForbidden,p)==false) and
            (not p.IsVisible or check(p.IsVisible,p)) then plate=p end
    end
    if plate and o.icon then icon:apply(plate,o,color)
    elseif icon.plate then
        icon:Hide()
        icon:ClearAllPoints()
        icon.plate=nil
    end
    if o.counter and (row.valid or preview) and (not L.editMode or plate) then
        local value=tostring(count)
        if o.percent then value=value.."  "..(row.total>0 and math.floor(100*row.fighting/row.total) or 0).."%" end
        if row.partial then value=value.."  E" end
        if preview then
            value=(row.key=="target" and "Target" or "Focus").."  "..o.threshold..(o.percent and "  100%" or "")
            color=red
        end
        if f.last~=value or f.color~=color or f.fontSize~=o.font then
            if f.fontSize~=o.font then f.label:SetFont(STANDARD_TEXT_FONT,o.font,"OUTLINE") end
            f.label:SetText(value)
            f.label:SetTextColor(unpack(color))
            f:SetSize(math.max(44,(f.label:GetStringWidth() or #value*o.font*.57)+12),o.font+10)
            f.last,f.color,f.fontSize=value,color,o.font
        end
        if not f:IsShown() then f:Show() end
    elseif f:IsShown() then f:Hide() end
    return plate
end
local function standalone()
    return C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("TopTarget")
end
local function resetRow(row,valid)
    row.valid=valid and (row.opts.icon or row.opts.counter)
    row.total,row.fighting,row.partial=0,0,false
end
refresh=function()
    local kind=select(2,IsInInstance()) or "none"
    -- A retained focus must not keep the HUD or the group scan running.
    -- Check the target even if only the focus display is enabled.
    -- Edit mode uses the real selected player's plate, including friendly
    -- players for positioning in town. Never synthesize a target or focus.
    local active
    if L.editMode then
        active=check(UnitExists,"target") and check(UnitIsPlayer,"target")
            and check(UnitIsDeadOrGhost,"target")==false
    else
        active=L.options.targeting[kind]==true and enemy("target")
    end
    host.hasEnemy=active
    local a,b=rows.target,rows.focus
    resetRow(a,active)
    resetRow(b,not L.editMode and active and (b.opts.icon or b.opts.counter) and enemy("focus"))
    local grouped=false
    if a.valid or b.valid then grouped=scan(a,b) end
    local plate=render(a,grouped)
    -- Hide only the duplicate marker. Both counters remain independent.
    render(b,grouped,plate,plate and b.valid and check(UnitIsUnit,"target","focus"))
    -- No polling without a live enemy. Unit and zone events wake the tracker.
    if a.valid or b.valid then host:Show() else host:Hide() end
end
function L.updateTargeting(demo)
    if not L.options.tools.top or standalone() then
        if host then
            host:UnregisterAllEvents()
            host.listening=nil
            host:Hide()
            for _,row in pairs(rows) do
                row.demo=nil
                row.marker:Hide()
                row.frame:Hide()
            end
        end
        return
    end
    if not host then
        host=CreateFrame("Frame")
        host.targetTracker=true
        rows={target=createRow("target"),focus=createRow("focus")}
        local elapsed=0
        L.watchScript(host,"OnUpdate","TopTarget",function(_,dt)
            elapsed=elapsed+dt
            if elapsed>=.2 then elapsed=0 refresh() end
        end)
        L.watchScript(host,"OnEvent","TopTarget",function(_,event,unit)
            -- Wake on a revive without scanning the raid on every hit.
            if event=="UNIT_HEALTH" then
                if not readable(unit) then return end
                local row=rows[unit]
                if not row or row.valid then return end
                if unit=="focus" and (L.editMode or not host.hasEnemy or not (row.opts.icon or row.opts.counter)) then return end
                if unit=="target" and host.hasEnemy then return end
                if not L.editMode and not enemy(unit) then return end
            end
            if event=="DISPLAY_SIZE_CHANGED" or event=="UI_SCALE_CHANGED" then
                L.updateTargeting()
            else
                if event=="PLAYER_ENTERING_WORLD" or event=="PLAYER_REGEN_DISABLED" or event=="PLAYER_TARGET_CHANGED" then
                    rows.target.demo,rows.focus.demo=nil,nil
                end
                refresh()
            end
        end)
    end
    if not host.listening then
        for _,event in ipairs({"PLAYER_TARGET_CHANGED","PLAYER_FOCUS_CHANGED","PLAYER_ENTERING_WORLD",
            "PLAYER_REGEN_DISABLED","GROUP_ROSTER_UPDATE","DISPLAY_SIZE_CHANGED","UI_SCALE_CHANGED"}) do
            host:RegisterEvent(event)
        end
        for _,event in ipairs({"UNIT_FLAGS","UNIT_HEALTH","UNIT_FACTION"}) do
            host:RegisterUnitEvent(event,"target","focus")
        end
        host.listening=true
    end
    for _,row in pairs(rows) do
        local f,o=row.frame,L.options.targeting[row.key]
        row.opts=o
        if L.editMode or not o.counter or o.locked then row.demo=nil
        elseif demo==row.key then row.demo=true end
        if f.editing~=L.editMode and f.moving then stopDrag(f) end
        f.editing=L.editMode
        if o.locked and not L.editMode then stopDrag(f) end
        f:EnableMouse(L.editMode or not o.locked)
        f:SetAlpha(o.opacity/100)
        if not f.moving then position(f,o) end
    end
    refresh()
end

local selected="target"
local notice
local targetHelp={
    arena="Use TopTarget in arenas and skirmishes.",
    pvp="Use TopTarget in battlegrounds.",
    none="Use TopTarget against enemy players in the open world.",
    icon="Yellow means teammates are targeting this player. Red means the count reached your priority threshold.",
    untargeted="Show a white marker when no teammates are targeting this enemy.",
    solo="Allow the white marker when you’re alone. Requires White at zero.",
    combat="Count only teammates in combat. You are always excluded.",
    counter="Show how many teammates are targeting this enemy. E means the count may be incomplete.",
    percent="Of the teammates targeting this player, show the percentage in combat.",
    locked="Prevent dragging this counter. Target and focus have separate positions.",
}
function L.targetSettings(x,w)
    local settings=L.options.targeting
    local o=settings[selected]
    local left,right=x+16,x+w-16
    local half,third=(w-42)/2,(w-52)/3
    local B,T=U.button,U.label
    local function change(demo)
        L.updateTargeting(demo)
        L.refresh()
    end
    local function toggle(t,k,label,X,y,width)
        local control=B(X,y,width,32,label..(t[k] and "  On" or "  Off"),function()
            t[k]=not t[k]
            change()
        end,t[k],14,targetHelp[k])
        if (k=="solo" or k=="untargeted") and not o.icon then U.unavailable(control,"Turn on Show marker first.")
        elseif k=="solo" and not o.untargeted then U.unavailable(control,"Turn on White at zero first.")
        elseif (k=="percent" or k=="locked") and not o.counter then U.unavailable(control,"Turn on Show count first.") end
    end
    local function step(k,label,X,y,delta,min,max,unit)
        T(X,y,half-78,31,label.."  "..o[k]..(unit or ""),14)
        for i,d in ipairs({-delta,delta}) do
            B(X+half-74+(i-1)*39,y,35,31,d<0 and "-" or "+",function()
                o[k]=math.max(min,math.min(max,o[k]+d))
                change()
            end,false,16,(d<0 and "Decrease " or "Increase ")..label)
        end
    end
    local y=128
    if standalone() then
        U.box(x,y,w,90)
        T(left,y+6,w-32,32,notice or "Standalone TopTarget is active. The built-in module is paused.",15,nil,"ff7777")
        B(left,y+44,w-32,32,"Disable standalone TopTarget for this character",function()
            local who=UnitName and UnitName("player")
            if who and C_AddOns.DisableAddOn and not InCombatLockdown() and pcall(C_AddOns.DisableAddOn,"TopTarget",who) then
                notice="Type /reload to finish switching to the built-in module."
                L.options.tools.top=true
            else notice="Disable TopTarget in WoW's AddOns menu, then reload." end
            L.refresh()
        end)
        y=y+100
    end
    U.box(x,y,w,92)
    T(left,y+5,w-32,32,"Enemy player nameplates must be enabled in WoW.",15,nil,L.theme.text)
    for i,k in ipairs({"arena","pvp","none"}) do
        toggle(settings,k,({"Arena","Battlegrounds","World PvP"})[i],left+(i-1)*(third+10),y+45,third)
    end
    y=y+104
    for i,key in ipairs(keys) do
        B(left+(i-1)*(half+10),y,half,36,key=="target" and "Target" or "Focus",function()
            selected=key L.refresh()
        end,key==selected,17,"Edit the marker and counter for your "..key..". Location settings above apply to both.")
    end
    y=y+46
    U.box(x,y,w,264)
    T(left,y+5,w-32,31,"Nameplate marker",18,nil,L.theme.text)
    toggle(o,"icon","Show marker",left,y+40,third)
    toggle(o,"untargeted","White at zero",left+third+10,y+40,third)
    toggle(o,"solo","Show when solo",right-third,y+40,third)
    for i,title in ipairs(styles) do
        B(left+(i-1)*(third+10),y+82,third,32,title,function() o.style=i change() end,o.style==i,14)
    end
    step("size","Icon size",left,y+125,4,32,260)
    step("alpha","Opacity",right-half,y+125,5,10,100,"%")
    step("x","Horizontal",left,y+168,5,-250,250)
    step("y","Vertical",right-half,y+168,5,-250,250)
    step("threshold","Priority threshold",left,y+211,1,1,39)
    toggle(o,"combat","Count only in combat",right-half,y+211,half)
    y=y+276
    U.box(x,y,w,220)
    T(left,y+5,w-32,31,"Group count",18,nil,L.theme.text)
    toggle(o,"counter","Show count",left,y+41,third)
    toggle(o,"percent","Combat %",left+third+10,y+41,third)
    toggle(o,"locked","Lock position",right-third,y+41,third)
    step("font","Text size",left,y+84,2,14,64)
    step("opacity","Opacity",right-half,y+84,5,10,100,"%")
    B(left,y+126,half,32,"Position counter",function()
        o.counter,o.locked=true,false
        change(selected)
    end)
    B(right-half,y+126,half,32,"Center counter",function()
        o.cx,o.cy=.5,selected=="target" and .54 or .46
        change()
    end)
    T(left,y+164,w-32,24,"Drag the counter. Right-click to end the preview. E means incomplete data.",13,nil,"b9cddd")
    T(left,y+188,w-32,24,"Yellow means a teammate is targeting this player. Red means priority.",13,nil,"b9cddd")
    y=y+232
    U.box(x,y,w,150)
    T(left,y+12,w-190,30,"Preview",18,nil,L.theme.text)
    local count=o.combat and 1 or 2
    local color=count>=o.threshold and red or yellow
    T(left,y+48,w-190,28,"Two teammates targeting this "..selected..", one in combat",14,nil,"b9cddd")
    if o.counter then
        local label=T(left,y+78,w-190,66,tostring(count)..(o.percent and "   50%" or ""),o.font)
        label.previewTint=true
        label:SetTextColor(color[1],color[2],color[3],o.opacity/100)
    end
    if o.icon then
        local anchor=B(right-130,y+10,130,130,nil,nil,false,14,"Marker at half size. Live offsets apply on enemy nameplates.")
        if not anchor.previewMarker then
            anchor.previewMarker=marker()
            anchor.previewMarker:SetParent(anchor)
            anchor.previewMarker:SetFrameStrata(anchor:GetFrameStrata())
        end
        anchor.previewMarker:apply(anchor,{x=0,y=0,size=o.size/2,alpha=o.alpha,style=o.style},color)
    end
    U.finish(y+162)
end
