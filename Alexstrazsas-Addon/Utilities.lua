local _,L=...
local U=L.ui
local originals={stats="TrueStatValues",ring="CursorRing",flags="FollowTheFlag",top="TopTarget",roster="BattleGroundEnemiesFixed",objectives="Capping"}
function L.externalRoster()
    local loaded=C_AddOns and C_AddOns.IsAddOnLoaded
    if not loaded then return end
    if loaded(originals.roster) then return originals.roster end
    if loaded("BattleGroundEnemies") then return "BattleGroundEnemies" end
end
local function external(key)
    if key=="roster" then return L.externalRoster() end
    return originals[key] and C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded(originals[key])
end
local function enabled(key)
    return L.options and L.options.tools[key] and not external(key)
end
local function public(v)
    if issecretvalue and issecretvalue(v) or canaccessvalue and not canaccessvalue(v) then return nil end
    if type(v)=="table" and canaccesstable and not canaccesstable(v) then return nil end
    return v
end

-- Level 90 rating points per percent (mastery uses mastery points).
local ratings={
    {"CR_CRIT_SPELL","CRITICAL_STRIKE","CRIT_RATING_SHORT",46},
    {"CR_HASTE_SPELL","HASTE","HASTE_RATING_SHORT",44},
    {"CR_MASTERY","MASTERY","MASTERY_RATING_SHORT",46},
    {"CR_VERSATILITY_DAMAGE_DONE","VERSATILITY","VERSATILITY",54},
    {"CR_LIFESTEAL","LIFESTEAL","LIFESTEAL_RATING_SHORT",69.000985,true},
    {"CR_AVOIDANCE","AVOIDANCE","AVOIDANCE_RATING_SHORT",36.800525,true},
    {"CR_SPEED","SPEED","SPEED_RATING_SHORT",11.500164,true}
}
local secondary={{30,1},{40,.9},{50,.8},{60,.7},{80,.6},{200,.5}}
local tertiary={{10,1},{15,.8},{20,.6},{100,.4}}
function L.effectiveRating(raw,unit,minor)
    local total,base=0,0
    for _,tier in ipairs(minor and tertiary or secondary) do
        local cap=tier[1]*unit
        if raw<cap then
            return total+(raw-base)*tier[2],math.floor(100*(1-tier[2])+.5),math.ceil(cap-raw),base,cap
        end
        total=total+(cap-base)*tier[2]
        base=cap
    end
    return total,100,0,0,base
end
local function safeStats()
    return enabled("stats") and UnitLevel and public(UnitLevel("player"))==90 and
        not (C_Secrets and C_Secrets.ShouldUnitStatsBeSecret and C_Secrets.ShouldUnitStatsBeSecret("player"))
end
local function statInfo(row)
    local id=_G[row[1]]
    if not id or not GetCombatRating then return end
    local raw=public(GetCombatRating(id))
    if type(raw)~="number" then return end
    return raw,L.effectiveRating(raw,row[4],row[5])
end
-- The character sheet colors its titles, sometimes appends a percentage,
-- and uses a specialization spell as the heading for Mastery.
local function plain(text)
    if type(public(text))~="string" then return end
    return (text:gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|cn[%w_]+:",""):gsub("|r","")
        :gsub("^%s+",""):gsub("%s+$",""))
end
local function matches(text,name)
    if not text or not name or name=="" then return false end
    if text==name then return true end
    if text:sub(1,#name)~=name then return false end
    local tail=text:sub(#name+1)
    return tail==":" or tail:match("^:?%s*[%+%-]?%d[%d%., ]*%%$")~=nil
end
local function labelFor(row)
    return _G["STAT_"..row[2]] or row[2]
end
local function sheetRow(tip)
    local owner=tip.GetOwner and public(tip:GetOwner())
    if owner and owner.IsForbidden and owner:IsForbidden() then return end
    -- Mastery can have only the specialization spell name in its title.
    local enter=owner and public(owner.onEnterFunc)
    if enter and enter==Mastery_OnEnter then return ratings[3] end
    if enter and enter==MovementSpeed_OnEnter then return ratings[7] end
    local label=owner and public(owner.Label)
    local text=label and label.GetText and plain(label:GetText())
    for _,row in ipairs(ratings) do
        local name=labelFor(row)
        if matches(text,name) or (text and STAT_FORMAT and text==plain(STAT_FORMAT:format(name))) then
            return row
        end
    end
    local title=GameTooltipTextLeft1 and plain(GameTooltipTextLeft1:GetText())
    for _,row in ipairs(ratings) do
        local name=labelFor(row)
        if matches(title,name) or
           (title and PAPERDOLLFRAME_TOOLTIP_FORMAT and matches(title,plain(PAPERDOLLFRAME_TOOLTIP_FORMAT:format(name)))) then
            return row
        end
    end
    if title and STAT_MASTERY and title:sub(1,#STAT_MASTERY+1)==STAT_MASTERY..":" then return ratings[3] end
end
local function alreadyAdded(tip,heading)
    if not tip.NumLines then return false end
    for i=tip:NumLines(),1,-1 do
        local line=_G["GameTooltipTextLeft"..i]
        if line and public(line:GetText())==heading then return true end
    end
    return false
end
local tierBar
local function hideTier()
    if tierBar then tierBar:Hide() end
end
local function showTier(tip,anchor,caption,progress,r,g,b)
    if not tierBar then
        tierBar=CreateFrame("StatusBar",nil,tip)
        tierBar:EnableMouse(false)
        tierBar:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
        tierBar:SetMinMaxValues(0,1)
        local track=tierBar:CreateTexture(nil,"BACKGROUND")
        track:SetAllPoints()
        track:SetColorTexture(.045,.062,.085,1)
        local label=tierBar:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
        label:SetPoint("CENTER")
        label:SetShadowColor(0,0,0,1)
        label:SetShadowOffset(1,-1)
        tierBar.caption=label
    end
    tierBar:ClearAllPoints()
    tierBar:SetPoint("TOPLEFT",anchor,"TOPLEFT",0,-1)
    tierBar:SetSize(math.max(1,tip:GetWidth()-20),18)
    tierBar:SetStatusBarColor(r*.82,g*.82,b*.82,1)
    tierBar:SetValue(progress)
    tierBar.caption:SetText(caption)
    tierBar:Show()
end
local function ratingText(n)
    return (("%.1f"):format(n):gsub("%.0$",""))
end
local function statTooltip(tip)
    if tip.IsForbidden and tip:IsForbidden() then return end
    if not L.options.tools.sheet or not safeStats() then return end
    local row=sheetRow(tip)
    if not row or alreadyAdded(tip,"True Rating:") then return end
    local raw,value,penalty,left,base,cap=statInfo(row)
    if not raw then return end
    local r,g,b=.25,.72,1
    if penalty>0 then r,g,b=1,.32,.32 end
    local lost=math.max(0,raw-value)
    local progress=math.min(1,(raw-base)/(cap-base))
    local caption=left==0 and "Rating cap  [100% penalty]" or
        ("%d / %d  [%d%% penalty]"):format(raw-math.ceil(base),math.ceil(cap)-math.ceil(base),penalty)
    tip:AddDoubleLine("True Rating:",ratingText(value),r,g,b,r,g,b)
    tip:AddDoubleLine("Lost Rating:",ratingText(lost),r,g,b,r,g,b)
    -- Reserve two lines for the bar without rewriting Blizzard's text.
    tip:AddLine("|c00ffffff"..caption.."|r")
    local anchor=_G["GameTooltipTextLeft"..tip:NumLines()]
    tip:AddLine(" ")
    if penalty>0 then
        tip:AddLine(("%d%% less from additional %s rating"):format(penalty,labelFor(row)),r,g,b,true)
        if lost>0 then
            local percent=lost*100/raw
            local amount=percent<.01 and "<0.01%" or ("%.2f%%"):format(percent)
            tip:AddLine(amount.." of total rating lost",r,g,b)
        end
    end
    if not anchor then tip:AddLine(caption,r,g,b) end
    tip:Show()
    if anchor then showTier(tip,anchor,caption,progress,r,g,b) end
end
-- Some item links have no stat table during the first tooltip pass.
-- Accept only standalone rating lines, never percentages or proc descriptions.
local function displayedRatings(tip)
    local found={}
    if not tip.NumLines then return found end
    for i=2,tip:NumLines() do
        local line=_G["GameTooltipTextLeft"..i]
        local text=line and plain(line:GetText())
        if text then
            local amount,label=text:match("^%+?([%d,]+)%s+(.+)$")
            if amount then found[label]=tonumber((amount:gsub(",",""))) end
        end
    end
    return found
end
local function itemTooltip(tip,data)
    if tip~=GameTooltip or not L.options.tools.items or not safeStats() then return end
    local link=data and public(data.hyperlink)
    if not link and tip.GetItem then link=public(select(2,tip:GetItem())) end
    local stats,equipped
    if link and C_Item then
        if C_Item.GetItemStats then
            local ok,t=pcall(C_Item.GetItemStats,link)
            if ok and type(public(t))=="table" then stats=t end
        end
        if C_Item.IsEquippedItem then
            local ok,v=pcall(C_Item.IsEquippedItem,link)
            if ok then equipped=public(v) end
        end
    end
    local heading=equipped and "Effective rating on this item" or "Effective rating if added"
    if alreadyAdded(tip,heading) then return end
    local shown,header
    for _,row in ipairs(ratings) do
        local label=labelFor(row)
        local key="ITEM_MOD_"..row[2]
        local amount=stats and (public(stats["ITEM_MOD_"..row[3]]) or public(stats[key.."_RATING_SHORT"])
            or public(stats[key.."_SHORT"]) or public(stats[key]))
        if type(amount)~="number" or amount<=0 then
            shown=shown or displayedRatings(tip)
            amount=shown[label]
        end
        if amount and amount>0 then
            local raw=statInfo(row)
            if raw then
                local base=equipped and math.max(0,raw-amount) or raw
                local gain=L.effectiveRating(base+amount,row[4],row[5])-L.effectiveRating(base,row[4],row[5])
                if not header then
                    tip:AddLine(heading,.4,.85,1)
                    header=true
                end
                tip:AddDoubleLine(label,("%.1f / %d"):format(gain,amount),.8,.87,1,1,1,1)
            end
        end
    end
end
local sheetHook,itemHook,updating
local function decorate(fn,tip,data)
    if updating then return end
    updating=true
    local ok=pcall(fn,tip,data)
    updating=false
    if not ok then
        if not L.statHookError then L.trace("Tooltip data unavailable") end
        L.statHookError=true
    end
end
local function setupStats()
    if not enabled("stats") then return end
    if not sheetHook and GameTooltip and GameTooltip.HookScript then
        GameTooltip:HookScript("OnTooltipCleared",hideTier)
        GameTooltip:HookScript("OnHide",hideTier)
        -- AppendInfo can rebuild a visible tooltip without firing OnShow.
        -- The final Show call also runs on refresh. decorate guards our own Show.
        if hooksecurefunc then
            hooksecurefunc(GameTooltip,"Show",function(t)
                if L.options.tools.stats and L.options.tools.sheet and not updating and (not CharacterStatsPane or CharacterStatsPane:IsVisible()) then
                    decorate(statTooltip,t)
                end
            end)
        else
            GameTooltip:HookScript("OnShow",function(t) decorate(statTooltip,t) end)
        end
        sheetHook=true
    end
    if not itemHook and TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
        TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item,function(t,data)
            if L.options.tools.stats and L.options.tools.items then decorate(itemTooltip,t,data) end
        end)
        itemHook=true
    end
end

-- One moving frame. The rim and fill share a center, with a thin dark
-- outline on both sides to keep pale and dark class colors readable.
local ring,lastX,lastY
local function circle(parent,name)
    local mask=parent:CreateMaskTexture()
    mask:SetTexture(L.art..name,"CLAMPTOBLACKADDITIVE","CLAMPTOBLACKADDITIVE")
    mask:SetPoint("CENTER",parent,"CENTER")
    return mask
end
local function rim(parent,layer)
    local t=parent:CreateTexture(nil,layer)
    t:SetTexture(L.art.."CursorDisc")
    t:SetPoint("CENTER",parent,"CENTER")
    local hole=circle(parent,"CursorCutout")
    t:AddMaskTexture(hole)
    return t,hole
end
local function sizeRim(texture,mask,outer,inner)
    local d=outer*128/122
    texture:SetSize(d,d)
    d=inner*256/62
    mask:SetSize(d,d)
end

-- Pick the nearest transparent arc for the inner progress ring.
local widths={10,20,30,40,50,60,68,78,90,105,120,140,165,190,215,250,300}
local function swipeArt(d,weight)
    local target=1000*weight/d
    local best=widths[1]
    for _,width in ipairs(widths) do
        if math.abs(width-target)<math.abs(best-target) then best=width end
    end
    return L.art.."Sweep"..best
end
local function dot(layer,diameter)
    local t=ring:CreateTexture(nil,layer)
    t:SetTexture(L.art.."CursorDisc")
    t:SetPoint("CENTER",ring,"CENTER",0,0)
    t:SetSize(diameter,diameter)
    return t
end
local finishAt,kind,castID
local function clearFill()
    if ring and kind then
        ring.fill:Clear()
        ring.fill:Hide()
    end
    finishAt,kind,castID=nil,nil,nil
end
local function showFill(mode,start,stop,durationFn)
    local bar=ring.fill
    if start and stop and stop>start then
        finishAt=stop/1000
        if finishAt<=GetTime() then finishAt=nil return end
        bar:SetCooldown(start/1000,(stop-start)/1000)
    elseif durationFn and bar.SetCooldownFromDurationObject then
        local ok,duration=pcall(durationFn,"player")
        if not ok or not public(duration) or not pcall(bar.SetCooldownFromDurationObject,bar,duration) then return end
    else return end
    kind=mode
    bar:Show()
end
local function castChanged(event,id)
    local o=L.options.tools
    local succeeded=event=="UNIT_SPELLCAST_SUCCEEDED"
    local prior=kind
    local stopping=event=="UNIT_SPELLCAST_STOP" or event=="UNIT_SPELLCAST_CHANNEL_STOP" or
        event=="UNIT_SPELLCAST_EMPOWER_STOP" or event=="UNIT_SPELLCAST_INTERRUPTED"
    id=public(id)
    -- A queued spell can begin before the previous spell's final event.
    if stopping and prior=="gcd" then return end
    local updating=event=="UNIT_SPELLCAST_DELAYED" or event=="UNIT_SPELLCAST_CHANNEL_UPDATE" or event=="UNIT_SPELLCAST_EMPOWER_UPDATE"
    if (stopping or updating) and castID and id and id~=castID then return end
    if succeeded and prior and prior~="gcd" then return end
    local previousID=castID
    clearFill()
    if not o.casts or stopping then return end
    castID=id or ((not event or updating) and previousID)
    -- Delay events and UI refreshes can still provide a native duration when
    -- the spell name and timestamps are restricted. Keep the known cast mode.
    local continuing=(not event or updating) and prior
    if UnitCastingInfo then
        local name,_,_,start,stop=UnitCastingInfo("player")
        if public(name) or public(start) or event=="UNIT_SPELLCAST_START" or continuing=="cast" then
            showFill("cast",public(start),public(stop),UnitCastingDuration)
            return
        end
    end
    if UnitChannelInfo then
        local name,_,_,start,stop=UnitChannelInfo("player")
        if public(name) or public(start) or event=="UNIT_SPELLCAST_CHANNEL_START" or event=="UNIT_SPELLCAST_EMPOWER_START" or continuing=="channel" then
            showFill("channel",public(start),public(stop),UnitChannelDuration)
            return
        end
    end
    -- Instant abilities have no cast interval. Use only a real, active global cooldown.
    if o.gcd and (prior=="gcd" or succeeded) and C_Spell and C_Spell.GetSpellCooldown then
        local cd=public(C_Spell.GetSpellCooldown(61304))
        local start=cd and public(cd.startTime)
        local length=cd and public(cd.duration)
        if start and length and length>0 and start+length>GetTime() then
            showFill("gcd",start*1000,(start+length)*1000)
        end
    end
end
local function follow(self)
    if finishAt and GetTime()>=finishAt then clearFill() end
    local x,y=GetCursorPosition()
    x,y=public(x),public(y)
    if not x or not y then
        if lastX~=false then self:SetAlpha(0) lastX=false end
        return
    end
    if lastX==false then self:SetAlpha(1) end
    if x~=lastX or y~=lastY then
        local scale=UIParent:GetEffectiveScale()
        -- Replacing the same anchor avoids a second layout pass per frame.
        self:SetPoint("CENTER",UIParent,"BOTTOMLEFT",x/scale,y/scale)
        lastX,lastY=x,y
    end
end
local host
local castEvents={"START","STOP","DELAYED","CHANNEL_START","CHANNEL_UPDATE","CHANNEL_STOP",
    "EMPOWER_START","EMPOWER_UPDATE","EMPOWER_STOP","INTERRUPTED","SUCCEEDED"}
local function setupRing()
    local o=L.options.tools
    local visible=enabled("ring") and (L.editMode or not o.combat or InCombatLockdown())
    local listen=visible and o.casts or false
    if host and host.trackCasts~=listen then
        host.trackCasts=listen
        for _,suffix in ipairs(castEvents) do
            local event="UNIT_SPELLCAST_"..suffix
            if listen then host:RegisterUnitEvent(event,"player") else host:UnregisterEvent(event) end
        end
    end
    if not visible then
        if ring then clearFill() ring:Hide() end
        return
    end
    if not ring then
        ring=CreateFrame("Frame",nil,UIParent)
        ring:SetFrameStrata("TOOLTIP")
        ring:EnableMouse(false)
        ring.edge,ring.edgeMask=rim(ring,"BACKGROUND")
        ring.edge:SetVertexColor(.015,.02,.035,.85)
        ring.rim,ring.hole=rim(ring,"ARTWORK")
        ring.dotEdge=dot("BACKGROUND",5)
        ring.dotEdge:SetVertexColor(.01,.015,.03,.95)
        ring.dot=dot("OVERLAY",3.2)
        local bar=CreateFrame("Cooldown",nil,ring)
        ring.fill=bar
        bar:EnableMouse(false)
        bar:SetPoint("CENTER",ring,"CENTER")
        bar:SetHideCountdownNumbers(true)
        bar:SetDrawEdge(false)
        bar:SetDrawBling(false)
        bar:SetDrawSwipe(true)
        bar:SetReverse(true)
        bar.noCooldownCount=true
        bar:Hide()
        L.watchScript(ring,"OnUpdate","Utilities",follow)
    end
    local class=UnitClass and public(select(2,UnitClass("player")))
    local c=o.classColor and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class] or L.theme
    local d=o.diameter
    local inner=d-2*o.weight
    if ring.radius~=d/2 or ring.weight~=o.weight then
        ring:SetSize(d,d)
        ring.radius,ring.weight=d/2,o.weight
        sizeRim(ring.edge,ring.edgeMask,d+2,inner-2)
        sizeRim(ring.rim,ring.hole,d,inner)
        -- Leave the class-colored rim intact and clear the center dot at small sizes.
        local gap=math.min(2,(inner-6)/4)
        local sweep=inner-2*gap
        local thickness=math.min(2.5,math.max(1,o.weight*.7),(sweep-5.5)/2)
        ring.fill:SetSize(sweep*128/122,sweep*128/122)
        ring.fill:SetSwipeTexture(swipeArt(sweep,thickness))
    end
    ring.rim:SetVertexColor(c.r,c.g,c.b,1)
    ring.dot:SetVertexColor(c.r,c.g,c.b,1)
    ring.fill:SetSwipeColor(.78+.22*c.r,.78+.22*c.g,.78+.22*c.b,1)
    lastX,lastY=nil,nil
    ring:SetAlpha(1)
    castChanged()
    follow(ring)
    ring:Show()
end

-- The colored flag travels to the opposite faction's scoring stand.
local bases={
    [726]={map=206,Alliance={.609,.183},Horde={.483,.850}},
    [2106]={map=1339,Alliance={.489,.114},Horde={.530,.929}}
}
local tokens={[137200]="Alliance",[137218]="Horde"}
local sides={"Alliance","Horde"}
local hud,zone,completed
local flags={}
local function world(map,x,y)
    local _,pos=C_Map.GetWorldPosFromMapPos(map,CreateVector2D(x,y))
    if public(pos) then return public(pos.x),public(pos.y) end
end
local function yards(team,u,v)
    local goal=zone[team]
    if not goal.wx then
        local a,b=world(zone.map,goal[1],goal[2])
        if not a or not b then return end
        goal.wx,goal.wy=a,b
    end
    return math.sqrt((goal.wx-u)^2+(goal.wy-v)^2)
end
local function flagMessage(text)
    local action,slot,name=L.flagAnnouncement(text)
    if not action then return end
    if action=="capture" or action=="reset" then
        local home={home=true,at=GetTime()}
        flags={Alliance=home,Horde=home}
    elseif action=="pickup" then flags[sides[slot]]={carried=true,name=name}
    elseif action=="drop" then flags[sides[slot]]={dropped=true}
    else flags[sides[slot]]={home=true,at=GetTime()} end
    return true
end
-- Anchor only our own text. The scoreboard can load after zone entry or be recycled.
local score
local function anchorDistances()
    local container=UIWidgetTopCenterContainerFrame
    if score and score:IsVisible() and score:GetParent()==container then return end
    local target
    if container and container:IsVisible() then
        for _,child in ipairs({container:GetChildren()}) do
            if child.LeftBar and child.RightBar and child.LeftBar.Icon and child.RightBar.Icon
                and child:IsVisible() then
                target=child
                break
            end
        end
    end
    if target==score then return end
    score=target
    for i=1,2 do
        local label=hud[i]
        local left=i==1
        -- The carried flags sit below the inner ends of the two score bars.
        local bar=score and (left and score.LeftBar or score.RightBar)
        label:ClearAllPoints()
        if bar then
            label:SetPoint(left and "RIGHT" or "LEFT",bar,left and "RIGHT" or "LEFT",left and -39 or 39,-33)
        else
            label:SetPoint(left and "RIGHT" or "LEFT",UIParent,"TOP",left and -44 or 44,-87)
        end
    end
end
-- Compare before rounding so a reading just above a boundary changes state.
local function flagRange(d)
    if not L.options.tools.flagClean then
        return d<=5 and "ON CAP" or math.floor(d+.5).." yd"
    end
    local meters=d*.9144-1e-8 -- absorb floating point noise at exact meter boundaries
    if meters<=10 then return "ON CAP" end
    if meters>350 then return "FAR" end
    return math.ceil(meters).." m"
end
local positions={Alliance={},Horde={}}
local carrierUnits={Alliance="arena1",Horde="arena2"}
local roles={[2]="TANK",[4]="HEALER",[8]="DAMAGER",TANK="TANK",HEALER="HEALER",DAMAGER="DAMAGER"}
local roleUV={TANK={0,.25,.25,.5},HEALER={.25,.5,0,.25},DAMAGER={.25,.5,.25,.5}}
local function roleTexture(icon,role)
    if GetTexCoordsForOldRoleSmallCircle then
        icon:SetTexture("Interface\\LFGFrame\\UI-LFG-ICON-PORTRAITROLES")
        icon:SetTexCoord(GetTexCoordsForOldRoleSmallCircle(role))
    else
        icon:SetTexture("Interface\\LFGFrame\\UI-LFG-ICON-ROLES")
        icon:SetTexCoord(unpack(roleUV[role]))
    end
end
L.roleTexture=roleTexture
local function carrierInfo(unit,full,short)
    local class,role
    local target=L.fullName(full)
    local home=GetNormalizedRealmName and public(GetNormalizedRealmName())
    if not home or home=="" then home=UnitFullName and public(select(2,UnitFullName("player"))) end
    local name=UnitName and public(UnitName(unit))
    if name==short then
        local realm=UnitFullName and public(select(2,UnitFullName(unit)))
        if not realm or realm=="" then realm=home end
        if full==short or (realm and L.fullName(name.."-"..realm)==target) then
            if UnitClass then class=public(select(2,UnitClass(unit))) end
            if UnitGroupRolesAssigned then role=roles[public(UnitGroupRolesAssigned(unit))] end
        end
    end
    if class and role then return class,role end
    -- A pickup can precede the arena unit. Only accept an unambiguous scoreboard match.
    local count=GetNumBattlefieldScores and public(GetNumBattlefieldScores())
    if count and C_PvP and C_PvP.GetScoreInfo then
        local found
        for j=1,math.min(count,80) do
            local row=public(C_PvP.GetScoreInfo(j))
            local n=row and public(row.name)
            if n and n:match("^[^-]+")==short then
                if full~=short and L.fullName(n)==target then found=row break end
                if full==short or (n==short and home and L.fullName(n.."-"..home)==target) then
                    if found then return class,role end
                    found=row
                end
            end
        end
        if found then
            class=class or public(found.classToken)
            role=role or roles[public(found.roleAssigned)]
        end
    end
    return class,role
end
local emptyFlag={}
local function paintFlags()
    anchorDistances()
    positions.Alliance.x,positions.Horde.x=nil,nil
    if C_PvP and C_PvP.GetBattlefieldFlagPosition then
        for i=1,2 do
            local ok,x,y,token=pcall(C_PvP.GetBattlefieldFlagPosition,i,zone.map)
            if ok and public(token) and public(x) and public(y) and tokens[token] and (x~=0 or y~=0) then
                local point=positions[tokens[token]]
                point.x,point.y=x,y
            end
        end
    end
    for i,team in ipairs(sides) do
        local flag=sides[3-i]
        local record=flags[flag] or emptyFlag
        local pos=positions[flag].x and positions[flag]
        -- Ignore stale coordinates after a return. A drop overrides coordinates
        -- until the next pickup, return or reset message.
        if record.home and pos and GetTime()-record.at>2 then
            flags[flag]=nil
            record=emptyFlag
        end
        local label=hud[i]
        local distance
        if record.dropped then
            distance="DROPPED"
        elseif not record.home and (record.carried or pos or
            (UnitExists and public(UnitExists(carrierUnits[flag])))) then
            -- Carrier presence can arrive before map coordinates or after a UI reload.
            distance="FAR"
        end
        if pos and not record.home and not record.dropped and C_Map and C_Map.GetWorldPosFromMapPos and CreateVector2D then
            local ok,x,y=pcall(world,zone.map,pos.x,pos.y)
            if ok and x and y then
                local valid,d=pcall(yards,team,x,y)
                if valid and d then distance=flagRange(d) end
            end
        end
        local o=L.options.tools
        local clean=o.flagClean
        local onCap=distance=="ON CAP"
        local unit=carrierUnits[flag]
        local stale
        if distance and record.name and UnitName then
            local occupant,realm=UnitName(unit)
            occupant,realm=public(occupant),public(realm)
            if occupant and realm and realm~="" and record.name:find("-",1,true) then
                stale=L.fullName(occupant.."-"..realm)~=L.fullName(record.name)
            elseif occupant then
                stale=occupant~=record.name:match("^[^-]+")
            end
        end
        if not distance or stale or record.dropped or not L.showCarrierEffects(label,unit,flag=="Alliance" and 156621 or 156618) then
            label.stacks:SetText("")
        end
        if distance and o.flagHP and not stale and not record.dropped then
            local hp=L.carrierHealth(unit)
            if hp then distance=distance.."  "..hp end
        end
        local name,full,class,role
        if distance and not clean and not record.dropped then
            full=record.name or (UnitName and public(UnitName(unit)))
            name=full and full:match("^[^-]+")
            if name and (o.flagClass or o.flagRole) then
                local now=GetTime()
                if label.identity~=full or label.pickup~=record or now>=label.retryAt then
                    local ok,c,r=pcall(carrierInfo,unit,full,name)
                    label.identity,label.pickup=full,record
                    label.classToken,label.role=ok and c or nil,ok and r or nil
                    label.retryAt=now+((ok and c and r) and 5 or 1)
                end
                if o.flagClass then class=label.classToken end
                if o.flagRole then role=label.role end
            end
        else
            label.identity,label.pickup=nil,nil
        end
        if label.rangeText~=distance or label.clean~=clean or label.nameText~=name
            or label.shownClass~=class or label.shownRole~=role then
            label.shownClass,label.shownRole=class,role
            label.rangeText=distance
            label.clean,label.nameText=clean,name
            label.bg:Hide()
            label.carrierLabel:Hide()
            label.roleIcon:Hide()
            if distance then
                label:SetText(distance)
                if clean then
                    if i==1 then label:SetTextColor(.45,.82,1) else label:SetTextColor(1,.5,.46) end
                else
                    label:SetTextColor(1,1,1)
                    if onCap then label.bg:SetColorTexture(.1,.6,.1,.9)
                    else label.bg:SetColorTexture(.7,.1,.1,.9) end
                    label.bg:Show()
                    if name then
                        local color=class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
                        if color then label.carrierLabel:SetTextColor(color.r,color.g,color.b)
                        else label.carrierLabel:SetTextColor(1,1,1) end
                        label.carrierLabel:SetText(name)
                        label.carrierLabel:Show()
                        if role then
                            roleTexture(label.roleIcon,role)
                            label.roleIcon:Show()
                        end
                    end
                end
                label:Show()
            else
                label:Hide()
            end
        end
    end
end
-- The secure click must be ready before combat. Keep it visible on supported
-- maps rather than changing protected frames when a carrier aura changes.
local dropButton,dropPending
local function flagSpell(id,fallback)
    if C_Spell and C_Spell.GetSpellName then
        local ok,name=pcall(C_Spell.GetSpellName,id)
        name=ok and public(name)
        if type(name)=="string" and name:find("%S") and not name:find("[%c/|]") then return name end
    end
    return fallback
end
local function placeDrop(b)
    local o=L.options.tools
    b:ClearAllPoints()
    if o.dropX and o.dropY then
        b:SetPoint("CENTER",UIParent,"BOTTOMLEFT",o.dropX*UIParent:GetWidth(),o.dropY*UIParent:GetHeight())
    else
        b:SetPoint("TOP",UIParent,"TOP",207,-8)
    end
end
local function styleDrop(b)
    b:SetSize(72,72)
    b:SetClampedToScreen(true)
    placeDrop(b)
    b:SetFrameStrata("MEDIUM")
    local bg=b:CreateTexture(nil,"BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(.02,.055,.09,.94)
    local flag=b:CreateTexture(nil,"ARTWORK")
    flag:SetSize(44,44)
    flag:SetPoint("TOP",0,-4)
    flag:SetTexture(L.art.."Flag")
    local text=b:CreateFontString(nil,"OVERLAY")
    text:SetFont(STANDARD_TEXT_FONT,13,"OUTLINE")
    text:SetPoint("BOTTOM",0,6)
    text:SetText("Drop flag")
end
local function updateDropButton(show)
    if InCombatLockdown() then dropPending=true return end
    dropPending=nil
    if not show then
        if dropButton then dropButton:Hide() end
        return
    end
    if not dropButton then
        local b=CreateFrame("Button",nil,UIParent,"SecureActionButtonTemplate")
        b:Hide()
        styleDrop(b)
        b:RegisterForClicks("LeftButtonDown","LeftButtonUp")
        b:SetAttribute("useOnKeyDown",false)
        b:SetAttribute("type1","macro")
        -- Use only built-in flag spell names, never chat or player data.
        b:SetAttribute("macrotext1","/cancelaura "..flagSpell(156621,"Alliance Flag")
            .."\n/cancelaura "..flagSpell(156618,"Horde Flag")
            .."\n/cancelaura "..flagSpell(34976,"Netherstorm Flag"))
        b:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight","ADD")
        b:SetScript("OnEnter",function(self)
            GameTooltip:SetOwner(self,"ANCHOR_BOTTOM")
            GameTooltip:SetText("Click to drop the flag you are carrying.")
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave",function() GameTooltip:Hide() end)
        dropButton=b
    end
    placeDrop(dropButton)
    dropButton:Show()
end
local function setupFlags(event)
    if event=="PVP_MATCH_ACTIVE" then completed=nil end
    if event~="PVP_MATCH_COMPLETE" and not L.options.tools.flags and not zone and not completed and not host.trackFlags
        and not dropPending and not (dropButton and dropButton:IsShown()) then return end
    local ok,_,kind,_,_,_,_,_,id=pcall(GetInstanceInfo)
    id=ok and public(kind)=="pvp" and public(id)
    local map=bases[id]
    local flagMap=map or ((id==489 or id==566 or id==968) and id or nil)
    -- Completion belongs to the map, independent of the display switch.
    if event=="PVP_MATCH_COMPLETE" then completed=flagMap or zone or completed
    elseif ok and completed and flagMap~=completed then completed=nil end
    if flagMap and not completed and event~="PVP_MATCH_ACTIVE" and C_PvP and C_PvP.IsMatchComplete then
        local valid,finished=pcall(C_PvP.IsMatchComplete)
        if valid and public(finished) then completed=flagMap end
    end
    local active=flagMap and not completed and enabled("flags")
    updateDropButton(active and L.options.tools.flagDrop)
    local nextZone=active and map or nil
    if zone~=nextZone then flags={} zone=nextZone end
    local listen=not not zone
    if host.trackFlags~=listen then
        host.trackFlags=listen
        for _,event in ipairs({"CHAT_MSG_BG_SYSTEM_ALLIANCE","CHAT_MSG_BG_SYSTEM_HORDE","CHAT_MSG_BG_SYSTEM_NEUTRAL"}) do
            if listen then host:RegisterEvent(event) else host:UnregisterEvent(event) end
        end
    end
    if not zone then
        if hud then hud:Hide() end
        host:SetScript("OnUpdate",nil)
        return
    end
    if not hud then
        hud=CreateFrame("Frame",nil,UIParent)
        hud:SetSize(1,1)
        hud:SetPoint("TOP",UIParent,"TOP")
        hud:EnableMouse(false)
        for i=1,2 do
            local t=hud:CreateFontString(nil,"OVERLAY")
            t:SetFont(STANDARD_TEXT_FONT,15,"OUTLINE")
            t:SetShadowOffset(1,-1)
            t:SetShadowColor(0,0,0,1)
            t.bg=hud:CreateTexture(nil,"BACKGROUND")
            t.bg:SetPoint("TOPLEFT",t,"TOPLEFT",-4,3)
            t.bg:SetPoint("BOTTOMRIGHT",t,"BOTTOMRIGHT",4,-3)
            t.bg:Hide()
            t.stacks=hud:CreateFontString(nil,"OVERLAY")
            t.stacks:SetFont(STANDARD_TEXT_FONT,16,"OUTLINE")
            t.stacks:SetTextColor(1,.84,.22)
            t.stacks:SetPoint("TOP",t,"BOTTOM",0,-4)
            t.carrierLabel=hud:CreateFontString(nil,"OVERLAY")
            t.carrierLabel:SetFont(STANDARD_TEXT_FONT,14,"OUTLINE")
            t.carrierLabel:SetTextColor(1,1,1)
            t.carrierLabel:SetPoint(i==1 and "RIGHT" or "LEFT",t,i==1 and "LEFT" or "RIGHT",i==1 and -10 or 10,0)
            t.carrierLabel:Hide()
            t.roleIcon=hud:CreateTexture(nil,"ARTWORK")
            t.roleIcon:SetSize(21,21)
            t.roleIcon:SetPoint(i==1 and "RIGHT" or "LEFT",t.carrierLabel,i==1 and "LEFT" or "RIGHT",i==1 and -4 or 4,0)
            t.roleIcon:Hide()
            t:Hide()
            hud[i]=t
        end
        score=false
    end
    hud:Show()
    paintFlags()
    local elapsed=0
    L.watchScript(host,"OnUpdate","Utilities",function(_,dt)
        elapsed=elapsed+dt
        if elapsed>=.2 then elapsed=0 paintFlags() end
    end)
end
-- Keep preview data separate from live carrier records, events and secure buttons.
local flagPreview
local function finishDropDrag(b)
    if not b.moving then return end
    b:StopMovingOrSizing()
    b.moving=nil
    local x,y=b:GetCenter()
    if x and y then
        local o=L.options.tools
        o.dropX=x/UIParent:GetWidth()
        o.dropY=y/UIParent:GetHeight()
    end
    placeDrop(b)
end
function L.editTools()
    setupRing()
    if not L.editMode or not enabled("flags") or zone then
        if flagPreview then finishDropDrag(flagPreview.drop) flagPreview:Hide() end
        return
    end
    local p=flagPreview
    if not p then
        p=CreateFrame("Frame",nil,UIParent)
        flagPreview=p
        p:SetSize(1,1)
        p:SetPoint("TOP",UIParent,"TOP",0,-87)
        p:EnableMouse(false)
        p.drop=CreateFrame("Frame",nil,p)
        p.drop:EnableMouse(true)
        styleDrop(p.drop)
        p.drop:SetMovable(true)
        p.drop:RegisterForDrag("LeftButton")
        p.drop:SetScript("OnDragStart",function(b)
            if L.editMode and not InCombatLockdown() then b:StartMoving() b.moving=true end
        end)
        p.drop:SetScript("OnDragStop",finishDropDrag)
        p.drop:SetScript("OnMouseUp",function(b,key)
            if key=="RightButton" and L.editMode and not b.moving then
                L.options.tools.dropX,L.options.tools.dropY=nil,nil
                placeDrop(b)
            end
        end)
        p.drop:SetScript("OnEnter",function(b)
            GameTooltip:SetOwner(b,"ANCHOR_BOTTOM")
            GameTooltip:SetText("Drag to move. Right-click to reset position.")
            GameTooltip:Show()
        end)
        p.drop:SetScript("OnLeave",function() GameTooltip:Hide() end)
        for i=1,2 do
            local left=i==1
            local anchor,side=left and "RIGHT" or "LEFT",left and "LEFT" or "RIGHT"
            local direction=left and -1 or 1
            local t=p:CreateFontString(nil,"OVERLAY")
            p[i]=t
            t:SetFont(STANDARD_TEXT_FONT,15,"OUTLINE")
            t:SetPoint(anchor,p,"CENTER",direction*44,0)
            t.bg=p:CreateTexture(nil,"BACKGROUND")
            t.bg:SetPoint("TOPLEFT",t,"TOPLEFT",-4,3)
            t.bg:SetPoint("BOTTOMRIGHT",t,"BOTTOMRIGHT",4,-3)
            t.bg:SetColorTexture(left and .7 or .1,left and .1 or .6,.1,.9)
            local flag=p:CreateTexture(nil,"ARTWORK")
            flag:SetPoint("CENTER",p,"CENTER",direction*21,0)
            flag:SetSize(28,28)
            flag:SetTexture(L.art.."Flag")
            flag:SetVertexColor(left and 1 or .4,left and .4 or .7,left and .4 or 1)
            t.name=p:CreateFontString(nil,"OVERLAY")
            t.name:SetPoint(anchor,t,side,direction*10,0)
            t.name:SetFont(STANDARD_TEXT_FONT,14,"OUTLINE")
            t.name:SetText(left and "Dawnleaf" or "Frostwind")
            t.roleIcon=p:CreateTexture(nil,"ARTWORK")
            t.roleIcon:SetSize(21,21)
            t.roleIcon:SetPoint(anchor,t.name,side,direction*4,0)
            roleTexture(t.roleIcon,left and "HEALER" or "DAMAGER")
        end
    end
    local o=L.options.tools
    if not p.drop.moving then placeDrop(p.drop) end
    p.drop:SetShown(o.flagDrop)
    for i=1,2 do
        local t=p[i]
        t:SetText(flagRange(i==1 and 80 or 3)..(o.flagHP and (i==1 and "  87%" or "  66%") or ""))
        if not o.flagClean then t:SetTextColor(1,1,1)
        elseif i==1 then t:SetTextColor(.45,.82,1) else t:SetTextColor(1,.5,.46) end
        t.bg:SetShown(not o.flagClean)
        t.name:SetShown(not o.flagClean)
        t.roleIcon:SetShown(not o.flagClean and o.flagRole)
        local c=o.flagClass and RAID_CLASS_COLORS and RAID_CLASS_COLORS[i==1 and "DRUID" or "MAGE"]
        if c then t.name:SetTextColor(c.r,c.g,c.b) else t.name:SetTextColor(1,1,1) end
    end
    p:Show()
end
function L.updateTools()
    if not host then
        host=CreateFrame("Frame")
        for _,event in ipairs({"PLAYER_ENTERING_WORLD","ZONE_CHANGED_NEW_AREA","PLAYER_REGEN_DISABLED","PLAYER_REGEN_ENABLED",
            "PVP_MATCH_ACTIVE","PVP_MATCH_COMPLETE"}) do
            host:RegisterEvent(event)
        end
        host:RegisterEvent("ADDON_LOADED")
        host:RegisterEvent("UI_SCALE_CHANGED")
        host:RegisterEvent("DISPLAY_SIZE_CHANGED")
        L.watchScript(host,"OnEvent","Utilities",function(_,event,arg,id)
            if event=="PLAYER_ENTERING_WORLD" or event=="UI_SCALE_CHANGED" or event=="DISPLAY_SIZE_CHANGED"
                or (event=="ADDON_LOADED" and (arg=="Blizzard_FrameXML" or arg=="Blizzard_ActionBar")) then L.updateLoot() end
            if event=="PLAYER_REGEN_ENABLED" or (event=="ADDON_LOADED" and arg=="Blizzard_ObjectiveTracker") then
                L.updateQuestDisplay()
            end
            -- The tracker manager can populate its modules later in the same world-entry event.
            if event=="PLAYER_ENTERING_WORLD" and L.options.tools.uiTweaks and L.options.tools.hideQuests then
                C_Timer.After(0,L.watch("UI Tweaks",L.updateQuestDisplay))
            end
            if event=="UI_SCALE_CHANGED" or event=="DISPLAY_SIZE_CHANGED" then
                if ring and ring:IsShown() then setupRing() end
            elseif event=="ADDON_LOADED" then
                if arg==originals.ring then setupRing()
                elseif arg==originals.top then L.updateTargeting()
                elseif arg==originals.roster or arg=="BattleGroundEnemies" then L.updateRoster()
                elseif arg==originals.flags then setupFlags() end
            elseif event:find("^CHAT_MSG") then
                if zone and flagMessage(arg) then paintFlags() end
            elseif event:find("^UNIT_") then
                if ring and ring:IsShown() and L.options.tools.casts then castChanged(event,id) end
            elseif event:find("^PLAYER_REGEN") then
                if L.options.tools.ring and L.options.tools.combat then setupRing() end
                if event=="PLAYER_REGEN_ENABLED" and dropPending then setupFlags(event) end
            else
                if event=="PLAYER_ENTERING_WORLD" and L.options.tools.ring then setupRing() end
                if event~="ZONE_CHANGED_NEW_AREA" then flags={} end
                setupFlags(event)
            end
        end)
    end
    L.updateLoot()
    setupStats()
    setupRing()
    setupFlags()
    L.updateTargeting()
    L.updateRoster()
    L.updateObjectives()
end

local modules={
    setups={"Character setups","Copy bars, keybinds and macros between characters"},
    news={"What's new","Updates and improvements"},
    loot={"UI Tweaks","Action bars, loot, quests, vendors and mail"},
    objectives={"Battleground objectives","Base timers, win estimates and callouts"},
    performance={"Performance dashboard","Memory, frame rate and saved errors"},
    hud={"MMR overlay","Ratings, time queued and average wait"},
    ring={"Cursor Ring","Highlight your cursor and track casts"},
    stats={"True Stat Values","See how much rating you lose to penalties"},
    flags={"Follow the Flag","See how close each carrier is to scoring"},
    top={"TopTarget","Count teammates on your target or focus"},
    roster={"Battleground Enemies","Team lists, health and crowd control"}
}
local order={"hud","ring","stats","flags","top","roster","objectives","loot"}
function L.editSummary()
    local names={}
    local short={hud="MMR",ring="Cursor",stats="Stat tooltips",flags="Flags",roster="BGE",objectives="Timers"}
    for _,key in ipairs(order) do
        if (key=="hud" and L.options.hud.enabled) or (key=="loot" and L.options.tools.uiTweaks)
            or (key~="hud" and key~="loot" and enabled(key)) then
            names[#names+1]=short[key] or modules[key][1]
        end
    end
    return #names>0 and table.concat(names,"  ·  ") or "No modules enabled. Open Settings to turn them on."
end
function L.openTools(key)
    if key=="performance" and UpdateAddOnMemoryUsage then pcall(UpdateAddOnMemoryUsage) end
    L.f.toolsPage=key
    L.f.confirm=nil
    U.offset=0
    L.refresh()
end
local function update(key)
    if key=="hud" then L.updateOverlay()
    elseif key=="loot" then L.updateLoot()
    elseif key=="stats" then setupStats()
    elseif key=="ring" then setupRing()
    elseif key=="top" then L.updateTargeting()
    elseif key=="roster" then L.updateRoster(false)
    elseif key=="objectives" then L.updateObjectives()
    else setupFlags() end
    L.refresh()
end
local optionHelp={
    loot="Replace standard item, gold and currency alerts with a movable stack. Switch off for Blizzard alerts.",
    hideQuests="Hide quest and recipe entries under All Objectives. Your watch list stays intact.",
    confirmVendor="Spend currency immediately. Hold Alt to review the cost first.",
    confirmMail="Skip the warning about losing refund eligibility. You still click Send.",
    sheet="Hover over a secondary stat on your character sheet to see its rating and any penalty.",
    items="Show estimated stat gains in item tooltips. These estimates do not subtract your equipped item.",
    casts="Track casts and channels inside the ring. This also enables the global cooldown option.",
    classColor="Match the outer ring to your character’s class color.",
    combat="Hide the ring whenever you leave combat.",
    gcd="Show the global cooldown after an instant ability. Requires Cast progress.",
    flagClean="Use meters and hide carrier names and roles. Turn this off for names and yards.",
    flagHP="Show the carrier’s health next to the distance when WoW provides it.",
    flagClass="Use the carrier’s class color for their name. Turn off Compact flags to see names.",
    flagRole="Show a tank, healer or damage icon when the role is known. Requires Compact flags off.",
    flagDrop="Show Drop flag in Warsong Gulch, Twin Peaks and Eye of the Storm. Drag it in Edit mode. Right-click there to reset its position.",
}
for i=1,8 do optionHelp["hoverBar"..i]="Show Action Bar "..i.." only while hovering over it. Keybinds still work." end
local function switch(key,right,y,option,label)
    local o,field=L.options.tools,option or (key=="loot" and "uiTweaks" or key)
    if key=="hud" then o,field=L.options.hud,"enabled" end
    local on=o[field]
    local track,thumb,edge=U.switchColors(on)
    local x=right-46
    U.label(x-46,y-5,36,32,on and "On" or "Off",14,"RIGHT",on and L.theme.text or "b9cddd")
    if L.theme.styled then
        U.rect(x,y,46,22,unpack(edge)):SetDrawLayer("ARTWORK",0)
        U.rect(x+1,y+1,44,20,unpack(track)):SetDrawLayer("ARTWORK",1)
    else U.rect(x,y,46,22,unpack(track)) end
    U.rect(x+(on and 26 or 2),y+2,18,18,unpack(thumb)):SetDrawLayer("ARTWORK",2)
    local help=option and optionHelp[option] or "Turn the entire module on or off. Your preferences stay saved."
    if option and not o.uiTweaks then help="UI Tweaks is off. Turn it on at the top to apply this setting.\n"..help end
    U.button(x-46,y-8,98,38,nil,function()
        o[field]=not o[field]
        update(key)
    end,nil,nil,"Toggle "..(label or modules[key][1]).."\n"..help)
end
-- Each section lists the visible settings followed by common search aliases.
-- Offsets are relative to the settings viewport, including the slim layout.
local sections={
    {"objectives",950,"Win conditions","projected score tap deadline hold next cycle"},
    {"objectives",0,"Battleground objectives","base captures locks live map timers victory forecast comeback bases needed assault score respawn wave temple orb carriers kotmogu minecarts crystal silvershard incoming buttons callout"},
    {"objectives",0,"Timer controls","capping preview stop test timers profile character account battle starts gates deephaul"},
    {"objectives",266,"Timer options","flag match clock return reset warning sound grow upward objective icons lock unlock position"},
    {"objectives",460,"Timer appearance","capping texture flat shaded color width height spacing font opacity icon warning background fill backdrop"},
    {"objectives",705,"Timer appearance and profile","alliance horde neutral urgent color reset this profile"},
    {"performance",435,"Bug log","tracking on off mark issue copy report notes bugs errors"},
    {"performance",0,"Performance dashboard","session snapshot saved matches game frame rate cpu peak recent average memory fps world home latency diagnostics refresh"},
    {"hud",0,"Brackets","rating cr mmr 2v2 3v3 rbg solo shuffle blitz"},
    {"hud",120,"Queue timers and position","brackets queues wait time lock unlock move reset"},
    {"hud",0,"Overlay style","reset colors sample ratings",278},
    {"hud",210,"Font and colors","text size style scale row gap gains losses spacing",488},
    {"hud",350,"Background and outline","backdrop opacity transparent shadow text only edge line border",628},
    {"ring",0,"Cast progress","sweep class color combat only instant gcd global cooldown fill"},
    {"ring",0,"Diameter and line thickness","pointer size width center dot"},
    {"stats",0,"Stat tooltips","character stats sheet items gear"},
    {"stats",170,"Your ratings","mastery haste versatility crit diminishing returns penalty threshold next tier lost effective raw refresh"},
    {"flags",0,"Compact flags","clean layout distance range cap dropped carrier names health hp meters yards on cap far"},
    {"flags",0,"Class colors and role icons","color names by class healer tank dps"},
    {"flags",0,"Drop flag button","drop flag cancel carrier warsong twin peaks eye storm"},
    {"top",0,"Target and focus","arena battlegrounds world pvp"},
    {"top",170,"Nameplate marker","show when solo white zero teammates red yellow corners diamond skull icon size opacity horizontal vertical priority threshold group combat required"},
    {"top",170,"Count only in combat","group combat required"},
    {"top",440,"Group count","show counter percent combat lock position text size opacity center"},
    {"roster",0,"Battleground modes","bge blitz normal random rated bgs 10v10 epic brawls rbg"},
    {"roster",0,"Test BGE","bge sample demo preview"},
    {"roster",210,"Frame positions","bge lock move drag reset"},
    {"roster",305,"Allies and roles","bge ally show allies sort by role healers first tanks dps role icons"},
    {"roster",350,"Health, power and spec","bge hp bars specialization names icons"},
    {"roster",430,"Active crowd control","bge cc active icons countdown stun fear crowd control duration timer"},
    {"roster",470,"Target squares and range","bge targeting fading dim distant players"},
    {"roster",510,"Respawn and objectives","bge estimates carrier icons heals shields prediction"},
    {"roster",590,"Cast bars and markers","bge target counts combat indicators raid markers player levels below max"},
    {"roster",686,"Health text","bge missing hp percent current"},
    {"roster",731,"Size and opacity","bge width row height transparency"},
    {"roster",820,"Row spacing and class color","bge row gap spacing class color intensity opacity transparency bars"},
    {"loot",0,"Loot alerts","money gold currency rewards boxes chest items toast notifications move drag position preview reset position"},
    {"loot",180,"Hide all quests","quest tracker objectives campaign profession recipe world bonus hide disable"},
    {"loot",310,"Auto-confirm purchases","vendor exchanges auto skip purchase buy merchant currency conquest tokens yes"},
    {"loot",435,"Skip mail refund warning","confirm mail attachments auto skip send mailbox item nonrefundable refund warning okay"},
    {"loot",600,"Show action bars on hover","mouseover mouse over hide invisible fade hotbar actionbar action bars 1 2 3 4 5 6 7 8"},
    {false,0,"Addon window","scale reset dimensions size slim wide accent pick color default show hide minimap button explore exit sample data",554},
    {"news",0,"Release notes","changelog updates new features"},
    {"setups",0,"Copy character settings","profile transfer alt load save copy action bars abilities spells keybinds bindings macros layout talents hero pvp mounts pets toys resource bar undo"},
    {false,554,"Account history","gl2 backup back up export import restore delete matches",874}
}
local function settingsSearch(x,y,w)
    local input
    local function search(text,submit)
        U.menu:Hide()
        local words={}
        for word in text:lower():gmatch("%w+") do
            if word~="and" then words[#words+1]=word end
        end
        if #words==0 then return end
        local items,results,seen={},{},{}
        for _,s in ipairs(sections) do
            local key=s[1]
            local title=key and modules[key][1] or "Settings"
            local haystack=(title.." "..s[3].." "..s[4]):lower()
            local lowerTitle=title:lower()
            local titleOnly=true
            local match=true
            for _,word in ipairs(words) do
                if not lowerTitle:find(word,1,true) then titleOnly=false end
                if not haystack:find(word,1,true) or
                    (word=="dr" and not haystack:find("%f[%w]dr%f[%W]")) then match=false break end
            end
            if match and not seen[title] then
                local label=titleOnly and title or title.."  /  "..s[3]
                items[#items+1]=label
                results[label]=titleOnly and {key,0} or s
                seen[title]=true
            end
        end
        local function open(label)
            local s=results[label]
            if not s then input:SetFocus() return end
            input:ClearFocus()
            L.openTools(s[1] or nil)
            U.scroll(U.width-40<1030 and s[5] or s[2])
        end
        if submit and items[1] then return open(items[1]) end
        if #items==0 then items[1]="No matching settings" end
        U.suggestions(x,y,math.max(w,450),items,open)
    end
    input=U.input(x,y,w,"","Search settings",function(text) search(text,true) end,true,search)
end
function L.toolList(x,y,w)
    local right=x+w-16
    U.box(x,y,w,52+61*#order)
    U.label(x+18,y+9,120,34,"Modules",20,nil,L.theme.pale)
    settingsSearch(x+148,y+7,w-164)
    for i,key in ipairs(order) do
        local top=y+46+(i-1)*61
        local title=modules[key][1]
        local waiting=key~="hud" and external(key)
        local enabled=key=="hud" and L.options.hud.enabled or key~="hud" and L.options.tools[key=="loot" and "uiTweaks" or key]
        local active=enabled and not waiting
        U.rect(x+10,top+2,w-20,57,U.tint(active and .075 or .018))
        local conflict=waiting and (key=="roster" and waiting or originals[key])
        if conflict then U.rect(x+12,top+13,3,35,1,.38,.36)
        else
            local rail=select(4,U.switchColors(active))
            U.rect(x+12,top+13,3,35,unpack(rail)):SetDrawLayer("ARTWORK",1)
        end
        U.label(x+26,top+6,w-198,26,title,16,nil,active and "ffffff" or "b9cddd")
        U.label(x+26,top+30,w-198,22,waiting and ("Paused by "..conflict) or modules[key][2],13,nil,waiting and "ff7777" or "b9cddd")
        U.button(x+16,top+3,w-182,55,nil,function() L.openTools(key) end,nil,nil,"Open "..title.." settings"..(conflict and (". Disable "..conflict.." in WoW AddOns and type /reload to resume.") or ""))
        switch(key,right-53,top+19)
        U.rect(right-43,top+19,1,23,U.tint(.32))
        U.image(right-29,top+20,21,21,L.art.."OverlayGear"):SetVertexColor(unpack(L.theme.ink))
        U.button(right-38,top+11,38,39,nil,function() L.openTools(key) end,nil,nil,"Configure "..title)
    end
end
local function ratingPanel(x,w)
    local T=U.label
    local y=292
    local ready=safeStats()
    local message
    if external("stats") then message="The standalone addon is handling your tooltips."
    elseif not L.options.tools.stats then message="Turn on True Stat Values to view your ratings."
    elseif not UnitLevel or public(UnitLevel("player"))~=90 then message="Rating calculations require level 90."
    elseif not ready then message="WoW is restricting stats. Try again outside combat and instances."
    elseif not sheetHook or not itemHook then message="Tooltip support is still loading. Click Refresh to retry."
    elseif L.statHookError then message="A tooltip could not be read. Click Refresh to retry."
    else message="Penalty applies to your next point. Next tier shows points remaining." end
    U.box(x,y,w,ready and 378 or 102)
    T(x+18,y+12,w-158,32,"Your ratings",18,nil,L.theme.text)
    U.button(x+w-123,y+11,105,32,"Refresh",function()
        L.statHookError=nil
        setupStats()
        L.refresh()
    end,false,14)
    T(x+18,y+51,w-36,28,message,14,nil,L.theme.pale)
    if not ready then return y+102 end
    local col=math.floor((w-36)*.14)
    local first=w-36-5*col
    local function line(top,color,name,...)
        T(x+18,top,first-5,32,name,14,nil,color)
        for i=1,5 do
            T(x+18+first+(i-1)*col,top,col-4,32,select(i,...),14,"RIGHT",color)
        end
    end
    line(y+86,L.theme.text,"Stat","Raw","Effective","Lost","Penalty","Next tier")
    for i,row in ipairs(ratings) do
        local top=y+120+(i-1)*35
        if i%2==1 then U.rect(x+12,top,w-24,33,.45,.65,.88,.08) end
        local raw,value,penalty,left=statInfo(row)
        line(top,penalty and penalty>0 and "ff6666" or "ffffff",labelFor(row),raw,value and ("%.1f"):format(value),
            value and ("%.1f"):format(raw-value),penalty and penalty.."%",left==0 and "Cap" or left)
    end
    return y+378
end
local function resetModule(key)
    local options=L.options
    local o=options.tools
    if key=="hud" then options.hud=L.hudOptions({enabled=options.hud.enabled})
    elseif key=="ring" then
        o.casts,o.classColor,o.combat,o.gcd=true,true,false,true
        o.diameter,o.weight=44,3
    elseif key=="flags" then o.flagClean,o.flagHP,o.flagClass,o.flagRole,o.flagDrop=false,true,true,true,true
        o.dropX,o.dropY=nil,nil
    elseif key=="stats" then o.sheet,o.items=true,true
    elseif key=="top" then options.targeting=L.targetOptions({})
    elseif key=="roster" then options.roster=L.rosterOptions({})
    elseif key=="objectives" then L.resetTimerProfile()
    elseif key=="loot" then
        for i=1,8 do o["hoverBar"..i]=false end
        o.loot,o.lootX,o.lootY=true,nil,nil
        o.hideQuests,o.confirmVendor,o.confirmMail=false,false,false
    end
    update(key)
end
local function preview(x,y,w,key,o)
    U.box(x,y,w,132)
    U.label(x+18,y+12,w-166,30,"Preview",18,nil,L.theme.text)
    if key=="ring" then
        local class=UnitClass and public(select(2,UnitClass("player")))
        local c=o.classColor and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class] or L.theme
        local cx,cy=x+w-80,y+66
        local function draw(d,art,r,g,b)
            U.image(cx-d/2,cy-d/2,d,d,L.art..art):SetVertexColor(r,g,b,1)
        end
        local d=o.diameter
        U.image(cx-d/2,cy-d/2,d,d,swipeArt(d,o.weight)):SetVertexColor(c.r,c.g,c.b,1)
        draw(4,"CursorDisc",c.r,c.g,c.b)
        if o.casts then
            local inner=d-2*o.weight
            local sweep=inner-2*math.min(2,(inner-6)/4)
            local thick=math.min(2.5,math.max(1,o.weight*.7),(sweep-5.5)/2)
            local size=sweep*128/122
            U.image(cx-size/2,cy-size/2,size,size,swipeArt(sweep,thick)):SetVertexColor(.78+.22*c.r,.78+.22*c.g,.78+.22*c.b,1)
        end
        U.label(x+18,y+54,w-166,26,o.casts and "End of a cast" or "Cursor only",15)
        U.label(x+18,y+83,w-166,26,o.combat and "Visible in combat only" or "Visible in and out of combat",14,nil,"b9cddd")
    elseif key=="flags" then
        local start=x+18
        if not o.flagClean then
            if o.flagRole then
                roleTexture(U.image(start,y+64,22,22,L.art.."CursorDisc"),"HEALER")
                start=start+28
            end
            U.label(start,y+58,100,34,"Dawnleaf",16,nil,o.flagClass and "ff7d0a" or "ffffff")
            start=start+102
        end
        U.image(start,y+61,28,28,L.art.."Flag")
        U.label(start+36,y+58,230,34,flagRange(80)..(o.flagHP and "    87%" or ""),16)
    else
        local raw,unit=1540,ratings[2][4]
        local value,penalty,_,base,cap=L.effectiveRating(raw,unit)
        if o.sheet then
            U.rect(x+18,y+76,w-36,4,.14,.18,.22)
            U.rect(x+18,y+76,(w-36)*(raw-base)/(cap-base),4,1,.32,.32)
        end
        U.label(x+18,y+48,w-36,28,o.sheet and ("Haste   •   %d rating   •   %d lost   •   %d%% less from extra rating"):format(raw,raw-value,penalty) or "Character sheet tooltips off",15,nil,o.sheet and "ff7777" or "b9cddd")
        U.label(x+18,y+82,w-36,28,o.items and ("Item with +100 Haste    +%.1f effective rating"):format(L.effectiveRating(raw+100,unit)-value) or "Item tooltips off",14,nil,"b9cddd")
    end
    U.finish(y+144)
end
function L.utilitySettings()
    local B,T,o=U.button,U.label,L.options.tools
    local key=L.f.toolsPage
    local w=math.min(key=="hud" and 1240 or 760,U.width-40)
    local x=math.floor((U.width-w)/2)
    local r=x+w
    B(x,80,105,33,"<  Settings",function() L.openTools(nil) end)
    T(x+122,80,w-345,33,modules[key][1],20,nil,L.theme.pale)
    U.rect(x,120,w,1,U.tint(.32))
    if key=="performance" then return L.performanceSettings(x,w) end
    if key=="setups" then return L.setupSettings(x,w) end
    if key=="news" then
        local c=L.theme
        T(r-200,80,200,33,"Version "..L.releaseVersion(),14,"RIGHT",c.text)
        U.box(x,136,w,100,true)
        U.rect(x,136,3,100,U.tint(1))
        T(x+20,146,w-166,32,"Arrange your battleground UI",19,nil,c.text)
        T(x+20,179,w-166,21,"Use the grid to align your panels and buttons.",14,nil,c.pale)
        T(x+20,201,w-166,21,"Preview base, flag and orb timers before you queue.",14,nil,c.pale)
        B(r-130,169,112,34,"Edit mode",function() SlashCmdList.ALEXSTRAZSASADDON("edit") end,true,14,
            "Open Edit mode outside combat and instances.")
        local y=252
        local function note(title,body,button,page,offset)
            local function mark(dx,dy,width,height)
                U.rect(x+18+dx,y+23+dy,width,height,U.tint(.95))
            end
            if page=="loot" then
                for i=0,2 do mark(i*9,8,7,8) end
            elseif page=="objectives" then
                mark(1,4,22,3) mark(1,11,16,3) mark(1,18,10,3)
            elseif page=="roster" then
                mark(9,2,6,20) mark(2,9,7,6) mark(15,9,7,6)
            elseif page=="top" then
                for i=0,1 do
                    for j=0,1 do mark(17*i,21*j,7,3) mark(21*i,17*j,3,7) end
                end
            elseif page=="setups" then
                mark(2,1,15,2) mark(2,3,2,14) mark(7,6,16,2) mark(7,8,2,13)
                mark(21,8,2,13) mark(7,21,16,2)
            else U.image(x+17,y+21,26,26,L.art.."Flag") end
            T(x+58,y+8,w-222,26,title,16,nil,c.text)
            T(x+58,y+36,w-222,23,body,14,nil,c.pale)
            B(r-143,y+18,132,32,button,function()
                L.openTools(page)
                if offset then U.scroll(offset) end
            end,false,14,"Open "..modules[page][1].." settings")
            U.rect(x+12,y+70,w-24,1,U.tint(.22))
            y=y+71
        end
        note("Character setups","Copy bars, macros and keybinds to an alt.","Setups","setups")
        note("Action bars on hover","Choose which bars to hide until you hover.","UI Tweaks","loot",646)
        note("Timers and callouts","Drag INC to move the buttons and timers together.","BG timers","objectives")
        note("Healers first","Group known healers above tanks and damage dealers.","BGE","roster")
        note("Consistent target markers","Nameplate zoom no longer enlarges your brackets.","TopTarget","top")
        note("Movable flag button","Drag Drop flag in Edit mode. Right-click to reset.","Follow the Flag","flags")
        T(x+16,y+10,w-32,26,"Found a bug? Type /bg bugs to copy a report.",14,nil,c.pale)
        U.finish(y+48)
        return
    end
    local confirm="reset:"..key
    local pending=L.f.confirm==confirm
    B(r-213,80,101,33,pending and "|cffff7777Reset now?|r" or "Defaults",function()
        if L.f.confirm==confirm then
            L.f.confirm=nil
            resetModule(key)
        else L.f.confirm=confirm L.refresh() end
    end,false,14,"Reset "..(key=="objectives" and "the selected timer profile" or modules[key][1]).." including positions. The module stays on or off. Go back to cancel.")
    switch(key,r-8,86)
    if key=="loot" then return L.lootSettings(x,w,switch) end
    if key=="objectives" then return L.objectiveSettings(x,w) end
    if key=="top" then return L.targetSettings(x,w) end
    if key=="roster" then return L.rosterSettings(x,w) end
    if key=="hud" then
        local stacked=w<1030
        L.overlaySettings(x,128,stacked and w or (w-14)/2,stacked)
        U.finish(128+(stacked and 852 or 574))
        return
    end
    local function toggle(k,label,left,y,width)
        local control=B(left,y,width,34,label..(o[k] and "  On" or "  Off"),function() o[k]=not o[k] update(key) end,o[k],14,optionHelp[k])
        if k=="gcd" and not o.casts then U.unavailable(control,"Turn on Cast progress first.") end
        if (k=="flagRole" or k=="flagClass") and o.flagClean then U.unavailable(control,"Turn off Compact flags to show carrier names and roles.") end
    end
    local function step(k,label,y,delta,min,max)
        T(x+18,y,w-160,32,label.."   "..o[k],15)
        for i,d in ipairs({-delta,delta}) do
            B(r-122+(i-1)*55,y,50,32,d<0 and "-" or "+",function()
                o[k]=math.max(min,math.min(max,o[k]+d)) update(key)
            end,false,16,(d<0 and "Decrease " or "Increase ")..label)
        end
    end
    local h=key=="ring" and 298 or key=="flags" and 250 or 151
    local half=(w-48)/2
    U.box(x,128,w,h)
    local msg=external(key) and "Disable "..originals[key].." in AddOns, then type /reload to use this module." or
        o[key] and modules[key][2] or "This module is off. Your settings are saved."
    T(x+18,138,w-36,26,msg,14,nil,external(key) and "ff7777" or L.theme.text)
    if key=="stats" then
        T(x+18,168,w-36,28,"Level 90 item estimates ignore the gear you would replace.",15)
        toggle("sheet","Character sheet tooltips",x+18,219,half)
        toggle("items","Item tooltips",r-18-half,219,half)
        preview(x,ratingPanel(x,w)+12,w,key,o)
        return
    elseif key=="ring" then
        T(x+18,168,w-36,28,"The dot marks your cursor. The inner ring shows cast progress.",15)
        toggle("casts","Cast progress",x+18,209,half)
        toggle("classColor","Class color",r-18-half,209,half)
        toggle("combat","Combat only",x+18,253,half)
        toggle("gcd","Global cooldown",r-18-half,253,half)
        U.rect(x+18,303,w-36,1,U.tint(.3))
        step("diameter","Diameter",320,4,20,100)
        step("weight","Line thickness",364,1,1,6)
    else
        T(x+18,168,w-36,28,o.flagClean and "Compact flags hide names and roles. ON CAP means within 10 m." or "Show names and distance in yards. ON CAP means within 5 yd.",15)
        T(x+18,201,w-36,28,o.flagClean and "FAR means over 350 m or unknown. DROPPED means on the ground." or "FAR means distance unknown. Flags at base have no label.",14,nil,"b5cadc")
        toggle("flagClean","Compact flags",x+18,240,half)
        toggle("flagHP","Carrier health",r-18-half,240,half)
        toggle("flagClass","Color names by class",x+18,284,half)
        toggle("flagRole","Role icons",r-18-half,284,half)
        toggle("flagDrop","Drop flag button",x+18,328,half)
    end
    preview(x,140+h,w,key,o)
end
