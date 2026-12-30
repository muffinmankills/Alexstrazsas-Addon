local addon,L=...
local U=L.ui
local function public(v)
    if issecretvalue and issecretvalue(v) or canaccessvalue and not canaccessvalue(v) then return nil end
    if type(v)=="table" and canaccesstable and not canaccesstable(v) then return nil end
    return v
end
local function get(fn,...)
    if fn then
        local ok,v=pcall(fn,...)
        if ok then return public(v) end
    end
    return nil
end
local function instanceInfo()
    local ok,_,kind,_,_,capacity,_,_,id=pcall(GetInstanceInfo)
    if ok then return public(kind),public(capacity),public(id) end
end
local function clock(n)
    -- Subtracting fractional GetTime readings can leave 64.00000000003.
    n=math.ceil(math.max(0,n-1e-6))
    return string.format("%d:%02d",math.floor(n/60),n%60)
end
function L.carrierHealth(unit)
    if not get(UnitExists,unit) then return end
    local hp,max=get(UnitHealth,unit),get(UnitHealthMax,unit)
    if hp and max and max>0 and hp>0 then return math.min(100,math.ceil(100*hp/max)).."%" end
    if UnitHealthPercent and CurveConstants and CurveConstants.ScaleTo100 then
        local n=get(UnitHealthPercent,unit,true,CurveConstants.ScaleTo100)
        if type(n)=="number" and n>0 then return math.min(100,math.ceil(n)).."%" end
    end
end

-- Read the total damage-taken modifier from the effect itself. Other percentages
-- on orbs can describe outgoing damage or healing, and stacks vary by mode.
local function penalty(tip,count)
    if not tip or not public(tip.lines) then return end
    for _,line in ipairs(tip.lines) do
        local s=public(line.leftText)
        if type(s)=="string" then
            s=s:lower():gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|r","")
                :gsub("(%d),(%d+%%)","%1.%2"):gsub("%s+%%","%%")
                :gsub("damage you take ","damage taken "):gsub("your damage taken","damage taken")
                :gsub("increasing damage taken","increases damage taken")
                :gsub("by%s*\n%s*(%d)","by %1"):gsub("%%,%s+per ","%% per ")
            -- Keep multipliers local to the damage clause, including decimal percentages.
            for clause in s:gsub("%.%s+", ";"):gsub(" and ",";"):gmatch("[^;,\n]+") do
                local n=clause:match("damage taken%s+increased by%s+([%d%.]+)%%")
                    or clause:match("damage taken is increased by%s+([%d%.]+)%%")
                    or clause:match("damage taken%s*%+([%d%.]+)%%")
                    or clause:match("increases damage taken by%s+([%d%.]+)%%")
                    or clause:match("increases all damage taken by%s+([%d%.]+)%%")
                    or clause:match("takes? an additional ([%d%.]+)%% damage")
                    or clause:match("takes?%s+([%d%.]+)%%%s+more damage")
                if n and tonumber(n) and tonumber(n)>0 and not clause:find("no longer",1,true)
                    and not clause:find("%f[%a]never%f[%A]") then
                    if clause:find("per stack",1,true) or clause:find("per application",1,true)
                        or clause:find("each stack",1,true) or clause:find("every stack",1,true) then
                        if count and count>0 then return string.format("+%g%%",tonumber(n)*count) end
                    else return "+"..n.."%" end
                end
            end
        end
    end
end
local filters={"HARMFUL","HELPFUL"}
local orbSpells={121164,121175,121176,121177}
L.orbSpells=orbSpells
local function assault(unit,id,flag)
    local aura=get(C_UnitAuras.GetUnitAuraBySpellID,unit,id)
    if aura or not flag or not C_UnitAuras.GetAuraDataBySpellName then return aura end
    local name=get(C_Spell and C_Spell.GetSpellName,id)
    if name then return get(C_UnitAuras.GetAuraDataBySpellName,unit,name,"HARMFUL") end
end
function L.carrierEffects(unit,spell)
    if not unit or not C_UnitAuras then return end
    local lookup=C_UnitAuras.GetUnitAuraBySpellID
    local count,bonus,preferred,instance
    local orb=spell==121164 or spell==121175 or spell==121176 or spell==121177
    -- The CTF pickup is a separate buff and never measures Assault.
    local flag=spell==156621 or spell==156618
    if flag then spell=nil end
    if lookup or orb or flag then
        local aura=not orb and assault(unit,46393,flag)
        if aura then preferred=3
        else
            aura=not orb and assault(unit,46392,flag)
            if aura then preferred=2 else aura=spell and get(lookup,unit,spell) end
        end
        if not aura and orb and C_UnitAuras.GetAuraDataBySpellName then
            local name=get(C_Spell and C_Spell.GetSpellName,spell)
            if name then
                aura=get(C_UnitAuras.GetAuraDataBySpellName,unit,name,"HARMFUL")
                    or get(C_UnitAuras.GetAuraDataBySpellName,unit,name,"HELPFUL")
            end
        end
        if aura then
            preferred=preferred or 1
            local n=public(aura.applications)
            local id=public(aura.auraInstanceID)
            instance=id
            local tip=id and C_TooltipInfo and get(C_TooltipInfo.GetUnitAuraByAuraInstanceID,unit,id)
            count=n and n>0 and tostring(n) or nil
            bonus=penalty(tip,n)
            if (count and (flag or tip or not C_TooltipInfo)) or (tip and not flag and not orb) then
                return count,bonus,instance
            end
        end
    end
    if not C_UnitAuras.GetAuraDataByIndex then return count,bonus,instance end
    local rank=preferred and preferred-1 or 0
    for _,filter in ipairs(filters) do
        for i=1,((flag or orb) and 80 or 40) do
            local a=get(C_UnitAuras.GetAuraDataByIndex,unit,i,filter)
            if not a then break end
            local id=public(a.spellId)
            local priority=not orb and id==46393 and 3 or not orb and id==46392 and 2 or (spell and id==spell) and 1 or 0
            if priority>rank then
                rank=priority
                instance=public(a.auraInstanceID) or (rank==preferred and instance or nil)
                local n=public(a.applications)
                count=n and n>0 and tostring(n) or (rank==preferred and count or nil)
                bonus=penalty(C_TooltipInfo and get(C_TooltipInfo.GetUnitAura,unit,i,filter),n)
                    or (rank==preferred and bonus or nil)
                if rank==3 then return count,bonus,instance end
            end
        end
        if flag then break end
    end
    return count,bonus,instance
end

local ab={"Stables","Blacksmith","Farm","Gold Mine","Lumber Mill"}
local eye={"Mage Tower","Fel Reaver Ruins","Draenei Ruins","Blood Elf Tower","Mid"}
local nodes={[2107]=ab,[529]=ab,[2245]={"Market","Farm","Quarry","Shrine","Ruins"},
    [761]={"Lighthouse","Waterworks","Mines"},[968]=eye,[566]=eye}
local gulch={"Flag room","Tunnel","Ramp","Mid"}
local calls={[2106]=gulch,[489]=gulch,[726]={"Flag room","Water","Ramp","Bridge"},
    [998]={"Blue orb","Purple orb","Green orb","Orange orb","Mid"},
    [727]={"Lava cart","Mid cart","Top cart","central cart spawn"},
    [2656]={"Crystal","Top cart","Bottom cart","Mid"}}
local short={["Lava cart"]="Lava",["Mid cart"]="Mid",["Top cart"]="Top",["Bottom cart"]="Bottom",
    ["central cart spawn"]="Center",["Blue orb"]="Blue",["Purple orb"]="Purple",["Green orb"]="Green",["Orange orb"]="Orange",
    ["Blacksmith"]="BS",["Lumber Mill"]="LM",["Gold Mine"]="GM",["Waterworks"]="WW",
    ["Fel Reaver Ruins"]="FR",["Blood Elf Tower"]="BE",["Draenei Ruins"]="DR",["Mage Tower"]="MT",["Flag room"]="Flag",
    ["Lighthouse"]="LH",["Stables"]="ST"}
local orbNames={"Blue","Purple","Green","Orange"}
local aliases={["Fel Reaver Ruins"]="fel reaver",["Blood Elf Tower"]="blood elf",
    ["Gold Mine"]="mine",["Lumber Mill"]="lumbermill",Mines="mine"}
local function matchesNode(s,node)
    if node=="Mid" then return false end
    local alt=aliases[node]
    return s:find("%f[%a]"..node:lower().."%f[%A]") or (alt and s:find("%f[%a]"..alt.."%f[%A]"))
end
local orbColors={"60bbff","cb9bff","63eba2","ffad63"}
local blue,red,ice="69ccff","ff8479","dcebf8"
nodes[1681],nodes[2177]=ab,ab
local flags={[2106]=true,[726]=true,[489]=true}
local S,driver,hud,done,preview
local prefs
local categories={"caps","forecast","comeback","planScore","planTap","waves","orbs","carts","calls","gates","flagTimes","mapTimes","matchClock"}
local ranges={width={240,480,280,20},height={24,44,28,2},gap={0,10,2,1},size={11,19,14,1},
    iconSize={12,32,20,2},background={0,100,75,5},opacity={0,100,90,5},warning={0,15,5,1},face={1,4,1},texture={1,2,1}}
local palette={alliance=blue,horde=red,neutral=ice,urgent="ff795f"}
local function configure(o,src)
    for _,k in ipairs(categories) do o[k]=src[k]~=false end
    for k,r in pairs(ranges) do
        local n=src[k]
        o[k]=type(n)=="number" and n>=r[1] and n<=r[2] and math.floor(n) or r[3]
    end
    for k,v in pairs(palette) do
        o[k]=type(src[k])=="string" and src[k]:match("^%x%x%x%x%x%x$") or v
    end
    for _,k in ipairs({"timerX","timerY"}) do
        local n=src[k]
        o[k]=type(n)=="number" and n>=0 and n<=1 and n or nil
    end
    o.timerLocked,o.up,o.chime=src.timerLocked==true,src.up==true,src.chime==true
    o.icons=src.icons~=false
    return o
end
function L.initTimers(tools,old)
    configure(tools,old)
    tools.timerProfiles={}
    if type(old.timerProfiles)=="table" then
        for id,profile in pairs(old.timerProfiles) do
            if type(id)=="string" and type(profile)=="table" then
                local p=configure({},profile)
                p.active=profile.active==true
                tools.timerProfiles[id]=p
            end
        end
    end
end
local function profile()
    local o=L.options.tools
    local id=get(UnitGUID,"player")
    local p=id and o.timerProfiles[id]
    return p and p.active and p or o,id
end
function L.resetTimerProfile()
    configure(profile(),{})
end
local function standalone()
    return get(C_AddOns and C_AddOns.IsAddOnLoaded,"Capping")
end
local function complete()
    return get(C_PvP and C_PvP.IsMatchComplete) or get(C_PvP and C_PvP.GetActiveMatchState)==5
end
local epicMaps={[2799]=true,[30]=true,[628]=true,[2118]=true,[1191]=true,[2582]=true}
-- Shared by the HUD and roster. Never infer Blitz from a partial team.
function L.bgMode(instance,capacity)
    local p=C_PvP or {}
    if get(p.IsRatedSoloRBG) then return "blitz" end
    if get(p.IsBrawlSoloRBG) then return "brawl",true end
    if get(p.IsInBrawl) or instance==2197 or instance==1280 or instance==1681 or instance==2177 or instance==1105 then return "brawl" end
    if get(p.IsRatedBattleground) then return "rated" end
    if epicMaps[instance] or (type(capacity)=="number" and capacity>=40) then return "epic" end
    return "normal"
end
-- All three flag displays must interpret the same announcement identically.
function L.flagAnnouncement(msg)
    if type(public(msg))~="string" then return end
    msg=msg:gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|r",""):gsub("%s+"," "):gsub("^ ",""):gsub("[!%. ]+$","")
    local s=msg:lower()
    if s:find("flags are now",1,true) then return "reset" end
    local first,last,faction=s:find("%f[%a](%a+) flag%f[%A]")
    local slot=faction=="alliance" and 1 or faction=="horde" and 2
    if not slot then return end
    local before,after=s:sub(1,first-1),s:sub(last+1)
    if before:find("captured the $") or after:find("^ was captured%f[%A]") then return "capture",slot end
    local at=after:match("^ was picked up by ()") or after:match("^ was taken by ()")
    if at and last+at<=#msg then return "pickup",slot,msg:sub(last+at) end
    local cut=before:find(" has taken the $") or before:find(" has picked up the $")
    if cut and cut>1 then return "pickup",slot,msg:sub(1,cut-1) end
    local verb=after:match("^ was (%a+)") or after:match("^ has been (%a+)") or after:match("^ (%a+)")
    if verb=="dropped" or before:find("dropped the $") then return "drop",slot end
    if verb=="returned" or before:find("returned the $") then return "return",slot end
end
function L.orbAnnouncement(msg)
    if type(public(msg))~="string" then return end
    msg=msg:gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|r",""):gsub("%s+"," "):gsub("^ ","")
    local s=msg:lower()
    for i,name in ipairs(orbNames) do
        local color=name:lower()
        if s:find("%f[%a]"..color.." orb%f[%A]") or s:find("%f[%a]orb of "..color.."%f[%A]") then
            local at=s:match("picked up by ()") or s:match("taken by ()")
            if at then
                local name=msg:sub(at):match("^([^!%.,?]+)")
                if name and not name:find("-",1,true) then name=name:match("^%S+") end
                if name then return i,name end
            elseif not s:find(" picked up by%f[%A]") then
                local cut=s:find(" has taken ") or s:find(" has picked up ") or s:find(" picked up ")
                if cut then
                    local owner=msg:sub(1,cut-1)
                    if not owner:find("%s") or owner:find("-",1,true) then return i,owner end
                end
            end
            if s:find(" lost%f[%A]") or s:find(" dropped%f[%A]") or s:find("^dropped ")
                or (s:find(" returned%f[%A]") and not s:find(" returned from ")) then
                return i,false
            end
        end
    end
end
-- A return can precede the disappearance of the old arena unit. Ignore
-- just that occupant, even when the next pickup has no "seen" event.
function L.orbOwner(slots,i,name,exists)
    local last=slots.last
    if not last then last={} slots.last=last end
    local announced=slots[i]
    if announced==false then
        if not exists or (name and last[i] and name~=last[i]) then
            slots[i],announced=nil,nil
        end
    elseif announced and name then
        local matches=L.fullName(announced)==L.fullName(name)
        if not matches and (not announced:find("-",1,true) or not name:find("-",1,true)) then
            matches=announced:match("^[^-]+")==name:match("^[^-]+")
        end
        if matches then slots[i],announced=nil,nil end
    end
    if name then last[i]=name elseif not exists then last[i]=nil end
    return announced
end
local function startCapture(i,now,color,duration)
    if not duration and not S.duration then return end
    local old=S.bars[i]
    if old and old.locked and now-old.at<old.duration then return end
    if old and not old.locked and now-old.at<(old.duration or S.duration)
        and (old.color==color or old.color==ice or color==ice) then
        if color~=ice then old.color=color end
        if duration and not old.duration then old.duration=duration end
        return
    end
    S.bars[i]={at=now,color=color,duration=duration}
end
local function message(msg,now,event)
    if type(public(msg))~="string" then return end
    msg=msg:gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|r",""):gsub("[!%.]+$","")
    local s=msg:lower()
    if flags[S.id] and S.mode~="brawl" then
        local action,slot=L.flagAnnouncement(msg)
        local faction=slot==1 and "alliance" or "horde"
        if action=="reset" then S.respawn=nil S.drops={}
        elseif action=="capture" then
            S.drops={}
            S.respawn=S.respawn or now+11
        elseif action=="drop" then
            S.respawn=nil
            S.drops[faction]=S.drops[faction] or now+12
        elseif action then
            S.respawn=nil S.drops[faction]=nil
        end
    elseif S.id==998 then
        local slot,carrier=L.orbAnnouncement(msg)
        if slot then S.orbs[slot]=carrier end
    elseif nodes[S.id] then
        -- Player names can contain a node name, a color or an action verb.
        s=s:gsub("^%S+%s+has%s+","has "):gsub("^%S+%s+claims%s+","claims ")
        for i,name in ipairs(nodes[S.id]) do
            if matchesNode(s,name) then
                -- An assault can invalidate a tap deadline between polls.
                S.nextRead=0
                local color=event=="CHAT_MSG_BG_SYSTEM_HORDE" and red or event=="CHAT_MSG_BG_SYSTEM_ALLIANCE" and blue
                    or s:find("horde") and red or s:find("alliance") and blue or ice
                if s:find("defended") or s:find("neutral") then
                    S.bars[i]=nil
                elseif s:find("has taken") or (s:find("captured") and not s:find("will be captured")) then
                    local old=S.bars[i]
                    if S.rotating then
                        if not old or not old.locked or now-old.at>=50 then
                            S.bars[i]={at=now,color=color,duration=50,locked=true}
                        end
                    else S.bars[i]=nil end
                elseif s:find("assault") or s:find("claims") or s:find("contested") or s:find("claimed") then
                    local minutes=tonumber(s:match("in (%d+) minutes?"))
                    local duration=minutes and minutes*60+(tonumber(s:match("minutes?%s+(%d+) seconds?")) or 0)
                        or tonumber(s:match("in (%d+) seconds?"))
                    startCapture(i,now,color,duration and duration>0 and duration<=600 and duration or nil)
                end
                break
            end
        end
    end
end

local function held(list)
    if type(public(list))~="table" then return end
    local n=0
    for _,icon in ipairs(list) do
        local state=type(public(icon))=="table" and public(icon.iconState)
        if type(state)~="number" then return nil end
        if state==(S.id==2656 and 1 or 2) then n=n+1 end
    end
    return n
end
local scoreWidgets={[2107]=1671,[761]=1671,[2245]=2074,[566]=1671,[968]=1671,[998]=1689,[2656]=5153}
local baseWidgets={[2107]=1645,[761]=1670,[2245]=2339,[566]=1672,[968]=1672}
local function widgetPair(id)
    local data=get(C_UIWidgetManager and C_UIWidgetManager.GetDoubleStateIconRowVisualizationInfo,id)
    if type(data)=="table" and public(data.shownState)==1 then return held(data.leftIcons),held(data.rightIcons) end
end
local function scorePair(id)
    local data=get(C_UIWidgetManager and C_UIWidgetManager.GetDoubleStatusBarWidgetVisualizationInfo,id)
    if type(data)~="table" or public(data.shownState)~=1 then return end
    local a,h=public(data.leftBarValue),public(data.rightBarValue)
    local cap,other=public(data.leftBarMax),public(data.rightBarMax)
    if type(cap)~="number" or not (cap>=100 and cap<math.huge) or (other~=nil and other~=cap)
        or type(a)~="number" or type(h)~="number" or not (a>=0 and h>=0 and a<=cap and h<=cap) then return end
    return a,h,cap
end
-- Deephaul awards large deliveries alongside small periodic resource ticks.
-- A slope over the last few seconds cannot forecast the next delivery.
local function deephaul(now)
    local a,h,cap=scorePair(5153)
    S.lead,S.cartA,S.cartH=nil,nil,nil
    if not a or not h or not cap or a<0 or h<0 or a>=cap or h>=cap or a+h==0 then
        S.snapshot,S.crystal,S.cartSpawn=nil,nil,nil
        return
    end
    if a+h>0 then S.lead=a-h end
    local x,y=widgetPair(5385)
    local ca,ch=widgetPair(6154)
    if not x or not y or x+y>2 then S.snapshot,S.cartSpawn,S.crystal=nil,nil,nil return end
    S.cartA,S.cartH=x,y
    if x+y>0 then S.cartSpawn=nil end
    if not ca or not ch or ca+ch>0 then S.crystal=nil end
    local prev=S.snapshot
    if S.mode~="brawl" and prev and now-prev.time<=2 and a>=prev.a and h>=prev.h then
        if x+y==0 and prev.x+prev.y>0 and (a-prev.a>=100 or h-prev.h>=100) then S.cartSpawn=now+15.8 end
        if ca==0 and ch==0 and x==prev.x and y==prev.y and
            ((prev.ca==1 and a-prev.a>=100) or (prev.ch==1 and h-prev.h>=100)) then S.crystal=now+31 end
    end
    prev=prev or {}
    prev.time,prev.a,prev.h,prev.x,prev.y,prev.ca,prev.ch=now,a,h,x,y,ca,ch
    S.snapshot=prev
end
local function scores()
    local id=scoreWidgets[S.id]
    if not id then return end
    local a,h,cap=scorePair(id)
    if not cap then return end
    local ac,hc
    if S.total and baseWidgets[S.id] then ac,hc=widgetPair(baseWidgets[S.id]) end
    return a,h,cap,ac,hc
end

-- Points per two seconds for domination maps. Prefer observed rates for
-- stable ownership. Unseen base splits are projections, not match results.
local function rate(n)
    if n==0 then return 0 end
    return S.measured[n] or S.rates[n]/2
end
-- A capture starts paying after its boundary. A lock stops on its boundary.
-- Keep the forecast-only HUD and win planner on identical tick boundaries.
local function changeTick(at,stamp,d)
    local phase=(at-stamp)/2
    return math.max(1,d>0 and math.floor(phase+1e-7)+1 or math.ceil(phase-1e-7))
end
-- Integrate piecewise scoring only across known changes. Do not extrapolate
-- a rotating base beyond its scoring window. No simulated re-captures.
local function finish(now,stamp,owned,color,needed)
    local changes=S.changes
    for k in pairs(changes) do changes[k]=nil end
    local function change(at,d)
        local tick=changeTick(at,stamp,d)
        changes[tick]=(changes[tick] or 0)+d
    end
    local known=0
    for _,bar in pairs(S.bars) do
        if bar.color==color then
            if bar.locked then
                local stop=bar.at+45
                if stop>now then change(stop,-1) known=known+1 end
            else
                local at=bar.at+(bar.duration or S.duration)
                if at>now then
                    change(at,1)
                    if S.rotating then change(at+45,-1) end
                end
            end
        end
    end
    if S.rotating and known~=owned then return nil end
    local cursor=1
    while true do
        local boundary=math.huge
        for at in pairs(changes) do boundary=math.min(boundary,at) end
        local r=rate(owned)*2
        if r>0 then
            local tick=cursor+math.ceil(needed/r)-1
            if tick<boundary then return stamp+2*tick end
        end
        if boundary==math.huge then return math.huge end
        needed=needed-(boundary-cursor)*r
        owned=owned+changes[boundary]
        if owned<0 or owned>S.total then return nil end
        changes[boundary]=nil
        cursor=boundary
    end
end
-- The planner works in whole two-second score ticks, never rounded DPS.
-- Index 1 is always the player's assigned team. A tie is not a win.
local function ticksLeft(points,step)
    if points<=0 then return 0 end
    return step>0 and math.ceil(points/step) or math.huge
end
local function splitWin(p,own,other)
    local u=ticksLeft(p.left,p.rates[own] or 0)
    local v=ticksLeft(p.enemyLeft,p.rates[other] or 0)
    return u<v,u,v
end
-- Steal n enemy bases just before tick wait+1. They stop scoring immediately.
-- Give no credit on the capture boundary. All other flags stay unchanged.
local function steal(p,n,wait)
    local r,a,b=p.rates,p.own,p.other
    local left=p.left-wait*(r[a] or 0)
    local enemy=p.enemyLeft-wait*r[b]
    if enemy<=0 then return false end
    local denied=r[b-n] or 0
    local u=ticksLeft(left,r[a] or 0)
    local v=ticksLeft(enemy,denied)
    if math.min(u,v)<=p.delay then return u<v end
    u=ticksLeft(left-p.delay*(r[a] or 0),r[a+n])
    v=ticksLeft(enemy-p.delay*denied,denied)
    return u<v
end
local function finishScore(p,ticks,own,other)
    p.finish=ticks
    p.endUs=math.min(p.cap,p.cap-p.left+ticks*(p.rates[own] or 0))
    p.endThem=math.min(p.cap,p.cap-p.enemyLeft+ticks*(p.rates[other] or 0))
end
-- Constant ownership only. Find the last winning tick by monotone search.
-- A simultaneous multi-base steal is a scenario, never an individual order.
function L.winPlan(p)
    p.hold,p.need,p.take,p.before,p.after=nil,nil,nil,nil,nil
    p.finish,p.endUs,p.endThem=nil,nil,nil
    local win,u,v=splitWin(p,p.own,p.other)
    if math.min(u,v)==math.huge then return end
    finishScore(p,math.min(u,v),p.own,p.other)
    for n=1,p.total do
        if splitWin(p,n,p.total-n) then p.need=n break end
    end
    if win then
        p.hold=p.own
        return
    end
    if u==v then return end
    for n=1,p.other do
        if steal(p,n,0) then
            local lo,hi=0,v
            while hi-lo>1 do
                local mid=math.floor((lo+hi)/2)
                if steal(p,n,mid) then lo=mid else hi=mid end
            end
            p.take,p.before=n,hi
            -- Time holding the new split if the tap lands now. Some wins
            -- only need denial and finish before the base flips.
            local remaining=p.left-p.delay*(p.rates[p.own] or 0)
            p.after=ticksLeft(remaining,p.rates[p.own+n])*2
            return
        end
    end
end

-- Pending assaults and expiring Blitz locks are finite scoring windows.
-- Use only visible, faction-attributed events. No assumed future recaps.
local function cyclePlan(p,now)
    local events,lockedA,lockedH,pending={},0,0,0
    local last=0
    local function change(at,team,d)
        -- No new income on the capture boundary, matching steal(). A lock
        -- ending on a tick stops paying on that tick.
        local tick=changeTick(at,p.stamp,d)
        local e=events[tick] or {0,0}
        events[tick]=e
        e[team]=e[team]+d
        last=math.max(last,tick)
    end
    for _,bar in pairs(S.bars) do
        local team=bar.color==p.color and 1 or (bar.color==red or bar.color==blue) and 2
        if not team then return end
        if bar.locked then
            if bar.at+45>now then
                if team==1 then lockedA=lockedA+1 else lockedH=lockedH+1 end
                change(bar.at+45,team,-1)
            end
        else
            local at=bar.at+(bar.duration or S.duration)
            if at<=now then return end
            pending=pending+1
            change(at,team,1)
            if S.rotating then change(at+45,team,-1) end
        end
    end
    if S.rotating and (lockedA~=p.own or lockedH~=p.other) then return end
    if p.own+p.other+pending>p.total or last>330 then return end
    local a,b=p.own,p.other
    local us,them=p.cap-p.left,p.cap-p.enemyLeft
    for tick=1,last do
        local e=events[tick]
        if e then a,b=a+e[1],b+e[2] end
        if a<0 or b<0 or a+b>p.total then return end
        us,them=us+(p.rates[a] or 0),them+(p.rates[b] or 0)
        if math.max(us,them)>=p.cap then
            p.finish,p.endUs,p.endThem=tick,math.min(us,p.cap),math.min(them,p.cap)
            return true
        end
    end
    if S.rotating then
        p.gap=p.cap-us
        -- Separate hypothetical next cycle. At most 22 full two-second
        -- intervals fit in 45s. Require a strict lead over the other split.
        for n=1,p.total do
            local u=ticksLeft(p.gap,p.rates[n])
            local v=ticksLeft(p.cap-them,p.rates[p.total-n] or 0)
            if u<=22 and u<v then p.nextBases=n p.nextTime=u*2 break end
        end
    else
        local n=math.min(ticksLeft(p.cap-us,p.rates[a] or 0),ticksLeft(p.cap-them,p.rates[b] or 0))
        if n==math.huge then return end
        p.finish=last+n
        p.endUs,p.endThem=us+n*(p.rates[a] or 0),them+n*(p.rates[b] or 0)
        p.endUs,p.endThem=math.min(p.cap,p.endUs),math.min(p.cap,p.endThem)
    end
    return true
end

-- Require consecutive matching score changes before trusting tick phase.
-- Reset on missing readings, unexpected awards or ownership changes.
local function observeTicks(now,a,h,ac,hc,cap)
    local t=S.ticks
    if not t or ac~=t.ac or hc~=t.hc or cap~=t.cap then
        S.ticks={at=now,a=a,h=h,ac=ac,hc=hc,cap=cap,count=0}
        return
    end
    if now-t.at>3.4 then
        t.blocked=t.blocked or t.count>=2
        t.at,t.a,t.h,t.count=now,a,h,0
        return
    end
    if a~=t.a or h~=t.h then
        local valid=a-t.a==(S.rates[ac] or 0) and h-t.h==(S.rates[hc] or 0)
        local interval=now-t.at
        if valid and (t.count==0 or interval>=1.4 and interval<=2.6) then
            t.count=t.count+1
        else
            t.blocked=t.blocked or t.count>=2
            t.count=0
        end
        t.at,t.a,t.h=now,a,h
    end
    if t.count>=2 then
        t.blocked=now-t.at>=2
        if not t.blocked then return t.at end
    end
end
local function plan(now,side,a,h,ac,hc,cap)
    local stamp=observeTicks(now,a,h,ac,hc,cap)
    if not stamp or (side~=1 and side~=0) then return end
    local ally=side==1
    local p={stamp=stamp,cap=cap,total=S.total,rates=S.rates,delay=S.duration/2,
        own=ally and ac or hc,other=ally and hc or ac,color=ally and blue or red,
        left=cap-(ally and a or h),enemyLeft=cap-(ally and h or a)}
    if S.rotating or next(S.bars) or ac+hc<S.total then
        if not cyclePlan(p,now) then return false end
        p.conditional=true
    else
        L.winPlan(p)
    end
    if p.finish then
        local eta=stamp+p.finish*2
        if eta<=now or eta-now>900 then return end
        local even=p.endUs==p.endThem
        local ahead=p.endUs>p.endThem
        S.eta=eta
        S.win=even and "Even pace" or ahead==ally and "Alliance" or "Horde"
        S.color=even and ice or ahead==ally and blue or red
        p.score=p.endUs.." / "..p.endThem
        -- Allow a second for polling delay. Never round an action window up.
        if p.before then p.by=stamp+2*p.before-1 end
    end
    S.plan=p
end
local function projection(now)
    local a,h,cap,ac,hc=scores()
    S.win,S.need,S.lead,S.plan=nil,nil,nil,nil
    if not prefs.comeback or not a or not h or not cap or not ac or not hc or not S.total
        or ac+hc>S.total or a<0 or h<0 or a>=cap or h>=cap or a+h==0 or ac+hc==0 then S.ticks=nil end
    -- Missing widget reads must not turn unchanged scores into new ticks.
    if not a or not h or not cap or a<0 or h<0 then return end
    if a>=cap or h>=cap or a+h==0 then S.sample=nil return end
    if not S.total then S.lead=a-h return end
    local old=S.sample
    -- Contradictory ownership cannot be used as a score-only sample.
    if ac and hc and ac+hc>S.total then return end
    if not ac or not hc then
        -- Preserve the last known ownership through brief widget outages.
        -- If no base row is available, fall back to observed score changes.
        if old and old.ac and now-old.at<10 then return end
        ac,hc=nil,nil
    end
    local reset=not old or old.ac~=ac or old.hc~=hc or old.cap~=cap or a<S.lastA or h<S.lastH
        or now-old.at>16 and (a~=S.lastA or h~=S.lastH)
    -- Advance each deadline only from a real score tick. Polling an unchanged
    -- widget must not push the finish time forward, even if the other team scores.
    if reset or S.lastA~=a then S.atA=now end
    if reset or S.lastH~=h then S.atH=now end
    S.lastA,S.lastH=a,h
    if reset then
        if old and old.ac==ac and old.hc==hc then S.measured={} end
        S.sample={a=a,h=h,at=now,ac=ac,hc=hc,cap=cap}
        S.ra,S.rh=nil,nil
    elseif now-old.at>=10 and (a~=old.a or h~=old.h) then
        local elapsed=now-old.at
        S.ra,S.rh=(a-old.a)/elapsed,(h-old.h)/elapsed
        if S.list~=eye then
            local function learn(n,v)
                if n and n>0 and n<=S.total and v>0 then
                    local prev=rate(n)
                    if v>=prev*.7 and v<=prev*1.3 and math.abs(v-prev)>prev*.08 then S.measured[n]=prev*.65+v*.35 end
                end
            end
            learn(ac,S.ra)
            learn(hc,S.rh)
        end
        S.sample={a=a,h=h,at=now,ac=ac,hc=hc,cap=cap}
    end
    local ra,rh=S.ra,S.rh
    local knownBases=ac and hc
    local side
    if knownBases then
        if ac+hc==0 then return end
        -- Chat and ownership widgets can arrive in different frames. Even
        -- the fallback forecast must reject physically impossible totals.
        do
            local accounted=ac+hc
            for _,bar in pairs(S.bars) do
                if not bar.locked and bar.at+(bar.duration or S.duration)>now then
                    if bar.color~=blue and bar.color~=red then S.ticks=nil return end
                    accounted=accounted+1
                end
            end
            if accounted>S.total then S.ticks=nil return end
        end
        ra,rh=rate(ac),rate(hc)
        if C_PvP then
            local me=get(C_PvP.GetScoreInfoByPlayerGuid,get(UnitGUID,"player"))
            if type(me)=="table" then side=public(me.faction) end
        end
        if side==nil then side=get(GetBattlefieldArenaFaction) end
        if prefs.comeback and (side==0 or side==1) and not S.rotating and S.list~=eye and not next(S.bars) then
            local us,them=side==1 and a or h,side==1 and h or a
            for n=1,S.total do
                if ticksLeft(cap-us,S.rates[n])<ticksLeft(cap-them,S.rates[S.total-n] or 0) then
                    S.need=n.." / "..S.total
                    break
                end
            end
        end
    end
    if not ra or not rh or ra+rh==0 then return end
    if not knownBases and (S.list==eye or ra<=0 or rh<=0) then return end
    local stale=knownBases and 7 or 15
    if now-math.max(S.atA,S.atH)>stale then S.need=nil return end
    -- A base-holding team with stale data has an unknown pace, not zero.
    if (ra>0 and now-S.atA>stale) or (rh>0 and now-S.atH>stale) then S.need=nil return end
    if knownBases and S.list~=eye and prefs.comeback then
        local valid=plan(now,side,a,h,ac,hc,cap)
        -- Late lock details invalidate the scenario, not the observed pace.
        if valid==false or S.ticks.blocked then S.need=nil return end
        if S.plan then return end
    end
    local ta=ra>0 and now-S.atA<=stale and S.atA+(cap-a)/ra or math.huge
    local tb=rh>0 and now-S.atH<=stale and S.atH+(cap-h)/rh or math.huge
    if knownBases and next(S.bars) and S.list then
        ta=finish(now,S.atA,ac,blue,cap-a)
        tb=finish(now,S.atH,hc,red,cap-h)
        if not ta or not tb then return end
    elseif knownBases then
        -- Keep the initial and forecast-only estimates on the same scoring
        -- boundaries as the planner, including the last partial award.
        ta=S.atA+2*ticksLeft(cap-a,ra*2)
        tb=S.atH+2*ticksLeft(cap-h,rh*2)
    end
    if S.rotating and math.min(ta,tb)>now+45 and not next(S.bars) then return end
    if math.min(ta,tb)-now>900 or math.min(ta,tb)<=now then return end
    S.win=math.abs(ta-tb)<1 and "Even pace" or ta<tb and "Alliance" or "Horde"
    S.color=S.win=="Alliance" and blue or S.win=="Horde" and red or ice
    S.eta=math.min(ta,tb)
end

-- A map POI can already be contested when entering mid-match. Only start a
-- timer on an observed transition or a matching system announcement.
-- IDs associate localized POIs with their actual faction countdown widgets.
local resetIDs={
    [2107]={{6080,5295,5300},{6079,5297,5304},{6077,5296,5303},{6076,5299,5302},{6078,5298,5301}},
    [2245]={{6544,5305,5313},{6546,5306,5314},{6543,5307,5311},{6545,5308,5310},{6547,5309,5312}},
}
local contested={[9]=blue,[12]=red,[17]=blue,[19]=red,[22]=blue,[24]=red,[27]=blue,[29]=red,
    [32]=blue,[34]=red,[37]=blue,[39]=red,[208]=blue,[209]=red,[213]=blue,[214]=red,[218]=blue,[219]=red}
local function readBase(id,name,k,now)
    local config=resetIDs[S.id]
    local lower,matched=name:lower()
    for i,node in ipairs(S.list) do
        if matchesNode(lower,node) then matched=i break end
    end
    for i,node in ipairs(S.list) do
        local pair=config and config[i]
        if matched==i or (not matched and pair and pair[1]==id) then
            S.names[i]=matched and node or name
            local old=S.poi[i]
            if k and contested[k] then
                if old and k~=old then
                    if S.bars[i] and S.bars[i].locked then S.bars[i]=nil end
                    startCapture(i,now,contested[k])
                end
            elseif k then
                local bar=S.bars[i]
                -- A widget can lag its POI after any ownership change.
                if S.rotating and pair and old~=k then S.restore[i]=now+6 end
                if S.restore[i] and now<=S.restore[i] and (not bar or not bar.locked) then
                    for f=2,3 do
                        local data=get(C_UIWidgetManager and C_UIWidgetManager.GetStatusBarWidgetVisualizationInfo,pair[f])
                        if data and public(data.shownState)==1 then
                            local v,m=public(data.barValue),public(data.barMax)
                            if type(v)=="number" and (m==45 or m==50) and v>0 and v<=m then
                                S.restore[i]=nil
                                S.bars[i]={at=now-(m-v),duration=50,locked=true,exact=m==50,color=f==2 and blue or red}
                                break
                            end
                        end
                    end
                end
                if old and old~=k and S.bars[i]==bar and bar and now-bar.at>2 then S.bars[i]=nil end
            end
            if k then S.poi[i]=k end
            return node
        end
    end
    return name
end
-- Only start estimated epic assaults after a witnessed change. An initial
-- contested point has no known start, so it needs a server countdown.
local epicFaction={}
local function identify(color,...)
    for i=1,select("#",...) do epicFaction[select(i,...)]=color end
end
identify(blue,6423,6426,6446,6454,6444,6467,6471,6431,6460,6463,6457,6452,6440,6434,6437,
    2347,2353,2356,2364,2369,2385,2390)
identify(red,6424,6427,6447,6455,6443,6466,6470,6432,6461,6464,6458,6451,6441,6435,6438,
    2348,2354,2359,2365,2368,2386,2391)
local epicTimes={[30]=241,[628]=61,[2799]=60}
local function epicPoint(id,poi,name,now)
    local atlas=public(poi.atlasName)
    local color=epicFaction[id]
    if S.id==2799 and type(atlas)=="string" then
        color=atlas:find("assaulted%-alliance") and blue or atlas:find("assaulted%-horde") and red or nil
    end
    local state=color or ice
    local old=S.epic[name]
    if not old then old={} S.epic[name]=old
    elseif old.color~=state then
        old.at=color and now+epicTimes[S.id] or nil
    end
    old.color,old.scan=state,S.scan
end
-- Silvershard map 423. Community timing and map measurements from
-- Trigzy SSM Timers and Blitz Toolkit. Durations are estimates from spawn.
local shortTrip={Top=181,Mid=129,Lava=97}
local longTrip={Top=234,Lava=153}
local function cartRoute(x,y)
    local east=y+2.126*x>1.68449
    local south=y+.555*x>.64673
    if east and south then return "Lava" end
    if y+.513*x<.76476 then return "Top" end
    if south then return "Mid" end
end
local function cartSample(c,x,y,now)
    local near=(x-.5687)^2+(y-.4712)^2
    if not c.x then
        if near<=.04^2 then c.start=now end
        c.moved=now
    elseif (x-c.x)^2+(y-c.y)^2>1e-8 then
        if not c.rolling and c.start then c.start=c.seen end
        c.rolling,c.moved=true,now
    end
    c.x,c.y,c.seen=x,y,now
    if near>.03^2 then
        local route=cartRoute(x,y)
        c.route=c.route or route
        -- Only commit to the diversion after repeated readings on the
        -- long side. A later lever change cannot reroute this cart.
        if route and route==c.route and longTrip[route] and y<.952*x-.12176 then
            if c.turn and now-c.turn>=.5 then c.long=true end
            c.turn=c.turn or now
        else c.turn=nil end
    end
    c.eta=nil
    if c.route then
        c.title=c.route.." cart"..(c.long and "  ·  Long" or "")
        c.duration=(c.long and longTrip or shortTrip)[c.route]
        if c.start and c.rolling and now-c.moved<2 and (S.mode~="brawl" or S.soloBrawl) then
            c.eta=c.start+c.duration
        end
    end
end

local cartMaps={[727]=423,[2656]=2345}
local function cartOwner(atlas)
    if type(atlas)~="string" then return end
    local a=atlas:lower()
    if not a:find("cart",1,true) then return end
    if a:find("blue") or a:find("alliance") then return "Alliance" end
    if a:find("red") or a:find("horde") then return "Horde" end
    if a:match("minecart$") or a:find("neutral") then return "Neutral" end
end
local function observeCart(c,s,now)
    c.owner=s.owner
    -- A stop after departure invalidates the original trip clock. Missing
    -- observations and carts waiting to depart do not establish a stop.
    if c.start and (c.rolling or S.id==2656) then
        if now-c.seen>1.6 then c.resume=now end
        if now-math.max(c.moved,c.resume or 0)>=2 and (s.x-c.x)^2+(s.y-c.y)^2<=1e-8 then
            c.start,c.duration=nil,nil
        end
    end
    if S.id==727 then cartSample(c,s.x,s.y,now) return end
    -- Deephaul carts start at opposite corners and exchange ends.
    -- Only time a departure we actually see. Never start a clock mid-route.
    local x,y=s.x,s.y
    if not c.x then
        c.originY,c.moved=y,now
        if S.previousScan and now-S.previousScan<=1.6 and S.spawnWindow and now<=S.spawnWindow then
            if x<.4 and y<.4 then c.route="Bottom"
            elseif x>.6 and y>.6 then c.route="Top" end
            if c.route then c.duration=S.firstWave and 140 or 160 end
        end
    elseif (x-c.x)^2+(y-c.y)^2>1e-8 then
        c.moved=now
        if not c.route and math.abs(y-c.originY)>.045 then c.route=y<c.originY and "Top" or "Bottom" end
        if c.duration and not c.start then c.start=c.seen end
    end
    c.x,c.y,c.seen=x,y,now
    c.title=c.route and c.route.." cart"
    c.eta=nil
    if c.start and now-c.moved<2 and (S.mode~="brawl" or S.soloBrawl) then c.eta=c.start+c.duration end
end
local function readCarts(now)
    local map=cartMaps[S.id]
    local cars=get(C_PvP.GetBattlefieldVehicles,map)
    -- A failed query isn't an observed capture. Hide missing readings and
    -- keep only recent positions for the next proximity match.
    if type(cars)~="table" then cars=nil end
    local samples=S.used
    local available=cars~=nil
    for i=1,(S.id==727 and 3 or 2) do
        local v
        if cars then v=public(cars[i]) else v=get(C_PvP.GetBattlefieldVehicleInfo,i,map) end
        local s=samples[i] or {}
        samples[i]=s
        s.x,s.y=nil,nil
        if type(v)=="table" and not public(v.isPlayer) and public(v.isAlive)~=false then
            local x,y=public(v.x),public(v.y)
            if type(x)=="number" and type(y)=="number" and x>0 and y>0 and x<=1 and y<=1 then
                s.x,s.y=x,y
                s.owner=cartOwner(public(v.atlas))
                available=true
            end
        end
    end
    S.cartsMissing=not available
    if not available then
        S.previousScan=nil
        for i,c in pairs(S.cars) do if now-c.seen>3 then S.cars[i]=nil end end
        return
    end
    -- Match closest pairs first. Vehicle index order can change at a cap.
    local fresh={}
    for n=1,3 do
        local best,slot,point=.06^2
        for i,c in pairs(S.cars) do
            if not fresh[i] and now-c.seen<=3 then
                for _,s in ipairs(samples) do
                    if s.x then
                        local d=(s.x-c.x)^2+(s.y-c.y)^2
                        if d<best then best,slot,point=d,i,s end
                    end
                end
            end
        end
        if not slot then break end
        fresh[slot]=S.cars[slot]
        observeCart(fresh[slot],point,now)
        point.x=nil
    end
    for _,s in ipairs(samples) do
        if s.x then
            local i=1
            while fresh[i] do i=i+1 end
            fresh[i]={}
            observeCart(fresh[i],s,now)
        end
    end
    if next(S.cars) and not next(fresh) then
        S.firstWave=false
        S.spawnWindow=nil
    end
    if S.id==2656 and S.firstWave and S.cars[1] and S.cars[1].start and now-S.cars[1].start>30 then
        S.firstWave=false
        S.spawnWindow=nil
    end
    if not next(fresh) and (S.firstWave or S.cartSpawn and math.abs(S.cartSpawn-now)<4) then
        S.spawnWindow=now+12
    end
    S.previousScan=now
    S.cars=fresh
end
local widgetSets={"GetTopCenterWidgetSetID","GetPowerBarWidgetSetID","GetBelowMinimapWidgetSetID","GetObjectiveTrackerWidgetSetID"}
local function noticeBar(info)
    local kind=Enum and Enum.UIWidgetVisualizationType and Enum.UIWidgetVisualizationType.CaptureBar
    if kind and type(public(info))=="table" and public(info.widgetType)==kind then
        local id=public(info.widgetID)
        if type(id)=="number" then S.captureIDs[id]=true end
    end
end
local function nearbyCart()
    if S.cartsMissing then return end
    local pos=get(C_Map and C_Map.GetPlayerMapPosition,cartMaps[S.id],"player")
    if not pos then return end
    local x,y=public(pos.x),public(pos.y)
    if type(x)~="number" or type(y)~="number" or x<=0 or y<=0 or x>1 or y>1 then return end
    local closest,best,other=nil,math.huge,math.huge
    for _,c in pairs(S.cars) do
        local d=((x-c.x)*1.5)^2+(y-c.y)^2
        if d<best then closest,other,best=c,best,d elseif d<other then other=d end
    end
    if best<.065^2 and math.sqrt(other)-math.sqrt(best)>.012 then return closest end
end
-- Project the first observed-size tick that would change control. A tick
-- may cross the entire neutral band. With no band, reaching center wins.
local function nextControl(p,delta,dt,now)
    local x,lo,hi=p.x,p.lo,p.hi
    if delta<0 then x,lo,hi=1-x,1-hi,1-lo end
    local eps=1e-7
    local steps
    if x<lo-eps then
        steps=math.ceil((lo-x)/math.abs(delta)-eps)
    elseif hi>lo and x<=hi+eps then
        steps=math.floor((hi-x)/math.abs(delta)+eps)+1
    else return end
    if steps<1 or steps*dt>15 or hi>=1 then return end
    local landing=x+steps*math.abs(delta)
    p.to=hi>lo and landing<=hi+eps and "Neutral" or delta>0 and "Horde" or "Alliance"
    p.eta=now+steps*dt
end
local function updateControl(now)
    local w=C_UIWidgetManager
    if not w or not w.GetCaptureBarWidgetVisualizationInfo then S.control=nil return end
    if now>=(S.nextDiscover or 0) then
        S.nextDiscover=now+4
        for _,fn in ipairs(widgetSets) do
            local set=get(w[fn])
            local list=set and get(w.GetAllWidgetsBySetID,set)
            if type(list)=="table" then for _,info in ipairs(list) do noticeBar(info) end end
        end
    end
    local v,id
    for key in pairs(S.captureIDs) do
        local bar=get(w.GetCaptureBarWidgetVisualizationInfo,key)
        if bar and public(bar.shownState)==1 then
            if v then S.control=nil return end -- overlapping objectives
            v,id=bar,key
        end
    end
    local p=S.control
    S.control=nil
    if not v then return end
    local a,b,x=public(v.barMinValue),public(v.barMaxValue),public(v.barValue)
    local center,size=public(v.neutralZoneCenter),public(v.neutralZoneSize)
    if type(a)~="number" or type(b)~="number" or type(x)~="number" or type(center)~="number"
        or type(size)~="number" or b<=a or x<a or x>b or size<0 then return end
    x,center,size=(x-a)/(b-a),(center-a)/(b-a),size/(b-a)
    local lo,hi=center-size/2,center+size/2
    if not (lo>=0 and hi<=1 and x>=0 and x<=1) then return end
    local c=nearbyCart()
    local owner=c and c.owner
    -- Calibrate against the map icon instead of assuming the native slider's
    -- left side is Alliance. Never infer an enemy headcount from slider speed.
    local reverse=S.reverse[id]
    local colored=(owner=="Alliance" or owner=="Horde") and (x<lo-.01 or x>hi+.01)
    if colored then
        reverse=(x<lo)~=(owner=="Alliance")
        -- An old icon can linger across multiple ticks. A disagreement
        -- cannot safely establish a new axis for an already known widget.
        if S.reverse[id]~=nil and S.reverse[id]~=reverse then return end
        if S.reverse[id]==nil then
            -- Preview this orientation, but only trust it for predictions
            -- after two independent map snapshots agree.
            if p and p.id==id and p.cart==c and p.reverse==reverse and p.sample~=c.seen
                and now-p.seen<=1.6 and p.colored then
                S.reverse[id]=reverse
            end
        end
    end
    if reverse then x,lo,hi=1-x,1-hi,1-lo end
    if math.abs(x-lo)<1e-7 then x=lo elseif math.abs(x-hi)<1e-7 then x=hi end
    if not p or p.id~=id or p.cart~=c or p.reverse~=reverse or p.lo~=lo or p.hi~=hi or now-p.seen>1.6
        or (not owner and p.hasOwner) then
        p={id=id,cart=c,reverse=reverse,lo=lo,hi=hi,x=x,changed=now}
    end
    S.control,p.seen,p.hasOwner=p,now,owner~=nil
    p.sample,p.colored=c and c.seen,colored
    if p.eta and (not owner or p.eta<=now) then p.eta,p.to=nil,nil end
    if x~=p.x then
        local delta,dt=x-p.x,now-p.changed
        p.eta,p.to=nil,nil
        local consistent=p.delta and delta*p.delta>0 and math.abs(delta/p.delta-1)<.24 and dt>=.15 and dt<=2.5
        p.x=x
        if consistent and p.dt and math.abs(dt/p.dt-1)<.4 and S.reverse[id]~=nil and owner then
            nextControl(p,delta,(dt+p.dt)/2,now)
        end
        p.dt=consistent and dt or nil
        p.delta,p.changed=delta,now
    elseif now-p.changed>(p.dt and math.min(2.6,math.max(.55,p.dt*1.45)) or 2.5) then
        p.delta,p.dt,p.eta,p.to=nil,nil,nil,nil
    end
end
local function mapData(now)
    S.scan=S.scan+1
    for k in pairs(S.timed) do S.timed[k]=nil end
    if cartMaps[S.id] and C_PvP and prefs.carts then readCarts(now) end
    local map=C_Map and get(C_Map.GetBestMapForUnit,"player")
    if not map then
        if next(S.epic) then S.epic={} end
        return
    end
    local pois=C_AreaPoiInfo and get(C_AreaPoiInfo.GetAreaPOIForMap,map)
    if type(pois)~="table" then pois=nil end
    for _,id in ipairs(pois or {}) do
        local poi=public(id) and get(C_AreaPoiInfo.GetAreaPOIInfo,map,id)
        if type(poi)~="table" then poi=nil end
        local name=poi and public(poi.name)
        if type(name)=="string" and S.mode=="epic" and epicTimes[S.id] then epicPoint(id,poi,name,now) end
        local title=name
        if type(name)=="string" and S.list then title=readBase(id,name,public(poi.textureIndex),now) end
        if type(name)=="string" and name~="" and prefs.mapTimes and C_AreaPoiInfo.GetAreaPOISecondsLeft
            and (not C_AreaPoiInfo.IsAreaPOITimed or get(C_AreaPoiInfo.IsAreaPOITimed,id)) then
            local left=get(C_AreaPoiInfo.GetAreaPOISecondsLeft,id)
            if type(left)=="number" and left>0 and left<=3600 then
                S.timed[title]=now+left
            end
        end
    end
    for name,p in pairs(S.epic) do if p.scan~=S.scan then S.epic[name]=nil end end
end

local function font(parent,size)
    local f=parent:CreateFontString(nil,"OVERLAY")
    f:SetFont(STANDARD_TEXT_FONT,size,"OUTLINE")
    f:SetShadowOffset(1,-1)
    f:SetWordWrap(false)
    return f
end
-- Keep secure actions independent so timer rows can resize during combat.
local function deferCalls()
    if InCombatLockdown() then
        driver:RegisterEvent("PLAYER_REGEN_ENABLED")
        return true
    end
end
local function alignCalls()
    if preview or not hud.handle:IsShown() or deferCalls() then return end
    local x=hud:GetLeft()
    if not x and hud:GetCenter() then x=hud:GetCenter()-prefs.width/2 end
    local y=prefs.up and hud:GetBottom() or hud:GetTop()
    if not x or not y then return end
    x,y=x+33,y+(prefs.up and -2 or 24)
    for _,btn in ipairs(hud.buttons) do
        if btn.location then
            if btn:GetScale()~=hud:GetScale() then btn:SetScale(hud:GetScale()) end
            btn:ClearAllPoints()
            btn:SetPoint("TOPLEFT",UIParent,"BOTTOMLEFT",x+btn.offset,y)
        end
    end
end
local function placeTimer()
    if not hud or hud.moving then return end
    local o=prefs
    local w,h=UIParent:GetWidth()/hud:GetScale(),UIParent:GetHeight()/hud:GetScale()
    hud:ClearAllPoints()
    hud:SetPoint(o.up and "BOTTOM" or "TOP",UIParent,"BOTTOMLEFT",(o.timerX or .5)*w,o.timerY and o.timerY*h or (o.up and h*.68 or h-141))
    alignCalls()
end
local function stopTimerDrag()
    if not hud.moving then return end
    hud.handle:SetScript("OnUpdate",nil)
    hud:StopMovingOrSizing()
    hud.moving=nil
    local x,y=hud:GetCenter(),prefs.up and hud:GetBottom() or hud:GetTop()
    if x and y then
        local o=prefs
        o.timerX=math.max(0,math.min(1,x*hud:GetScale()/UIParent:GetWidth()))
        o.timerY=math.max(0,math.min(1,y*hud:GetScale()/UIParent:GetHeight()))
    end
    placeTimer()
end
local function followDrag()
    if InCombatLockdown() then stopTimerDrag() return end
    alignCalls()
end
local function startTimerDrag(source)
    if hud.handle:IsShown() and InCombatLockdown() then return end
    if (preview or not prefs.timerLocked) and not hud.moving then
        if source and source~=hud then GameTooltip:Hide() end
        hud.moving=true
        hud:StartMoving()
        if not preview and hud.handle:IsShown() then
            hud.handle:SetScript("OnUpdate",followDrag)
        end
    end
end
local function bindDrag(frame)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart",startTimerDrag)
    frame:SetScript("OnDragStop",stopTimerDrag)
    frame:SetScript("OnHide",stopTimerDrag)
end
local faces={STANDARD_TEXT_FONT,"Fonts\\ARIALN.TTF","Fonts\\skurri.ttf","Fonts\\MORPHEUS.TTF"}
local faceNames={"Game default","Arial","Skurri","Morpheus"}
local function rgb(hex,alpha)
    return tonumber(hex:sub(1,2),16)/255,tonumber(hex:sub(3,4),16)/255,tonumber(hex:sub(5,6),16)/255,alpha or 1
end
local style=0
local function fit(label,size,width)
    label:SetWidth(0)
    local face=faces[prefs.face]
    local flags=prefs.background<50 and "OUTLINE" or ""
    if not label:SetFont(face,size,flags) then face=STANDARD_TEXT_FONT label:SetFont(face,size,flags) end
    local measured=label:GetStringWidth() or 0
    if measured>width then
        label:SetFont(face,math.max(9,math.floor(size*width/measured)),flags)
        measured=label:GetStringWidth() or width
    end
    label:SetWidth(width)
    return math.min(measured,width)
end
local function line(title,value,color,progress,urgent,icon,isMeter)
    S.n=S.n+1
    local row=hud.rows[S.n]
    if not row then
        row=CreateFrame("Frame",nil,hud)
        row.bg=row:CreateTexture(nil,"BACKGROUND")
        row.bg:SetAllPoints()
        row.accent=row:CreateTexture(nil,"ARTWORK")
        row.accent:SetPoint("LEFT")
        row.fill=row:CreateTexture(nil,"ARTWORK")
        row.fill:SetPoint("BOTTOMLEFT")
        row.icon=row:CreateTexture(nil,"ARTWORK")
        row.icon:SetPoint("LEFT",9,1)
        row.icon:SetTexCoord(.07,.93,.07,.93)
        row.title=font(row,13)
        row.title:SetJustifyH("LEFT")
        row.value=font(row,16)
        row.value:SetPoint("RIGHT",-10,1)
        row.value:SetJustifyH("RIGHT")
        hud.rows[S.n]=row
    end
    local o=prefs
    if row.style~=style or row.isMeter~=isMeter then
        row.isMeter=isMeter
        row.style=style
        local size=math.min(o.iconSize,o.height-6)
        row.pad=o.icons and not isMeter and size+18 or 11
        row.icon:SetSize(size,size)
        row.icon:SetShown(o.icons and not isMeter)
        row.title:ClearAllPoints()
        row.title:SetPoint("LEFT",row.pad,isMeter and 3 or 1)
        row.value:ClearAllPoints()
        row.value:SetPoint("RIGHT",-10,isMeter and 3 or 1)
        row:ClearAllPoints()
        local offset=(S.n-1)*(o.height+o.gap)
        local point=o.up and "BOTTOM" or "TOP"
        row:SetPoint(point,hud,point,0,o.up and offset or -offset)
        row:SetSize(o.width,o.height)
        row.bg:SetColorTexture(.015,.028,.052,o.background/100)
        row.accent:SetSize(2,o.height)
        if not row.track then
            row.track=row:CreateTexture(nil,"BORDER")
            row.track:SetPoint("BOTTOMLEFT")
            row.track:SetColorTexture(1,1,1,.12)
        end
        row.track:SetSize(o.width,2)
        row.fill:SetTexture(o.texture==1 and "Interface\\Buttons\\WHITE8X8" or "Interface\\TargetingFrame\\UI-StatusBar")
        row.lastColor,row.lastValue,row.lastTitle=nil,nil,nil
    end
    icon=icon or 134376
    if o.icons and row.art~=icon then row.art=icon row.icon:SetTexture(icon) end
    color=color==blue and o.alliance or color==red and o.horde or color==ice and o.neutral or color
    if row.lastColor~=color or row.urgent~=urgent then
        row.accent:SetColorTexture(rgb(color))
        row.fill:SetVertexColor(rgb(urgent and o.urgent or color,o.opacity/100))
        row.title:SetTextColor(rgb(color))
        row.value:SetTextColor(rgb(urgent and o.urgent or "ffffff"))
        row.lastColor,row.urgent=color,urgent
    end
    if row.lastTitle~=title or row.lastValue~=value then
        row.value:SetText(value)
        local time=value:match("^~?%d+:%d%d$")
        if not time or not row.isTime or row.lastTitle~=title then
            local limit=math.floor(o.width*.43)
            local size=math.min(o.height-(isMeter and 10 or 6),o.size+1)
            local w=fit(row.value,size,limit)
            if time then w=math.min(limit,size*4) end
            row.value:SetWidth(w+4)
            row.title:SetText(title)
            fit(row.title,isMeter and math.min(o.size-1,o.height-10) or o.size-1,o.width-row.pad-22-w)
        end
        row.isTime,row.lastTitle,row.lastValue=time,title,value
    end
    row.track:SetShown(progress~=nil and progress~=false)
    if progress then
        row.fill:SetSize(math.max(1,o.width*math.min(1,progress)),2)
        row.fill:Show()
    else row.fill:Hide() end
    if row.meter and not isMeter then row.meter:Hide() end
    if row.stacks then row.stacks:Hide() end
    row:Show()
end

local function carrierCount(unit,spell,owner)
    if not prefs.icons or preview then return end
    local row=hud.rows[S.n]
    if not row.stacks then
        row.stacks=font(row,13)
        row.stacks:SetPoint("BOTTOMRIGHT",row.icon,"BOTTOMRIGHT",1,-1)
        row.stacks:SetTextColor(1,.84,.22)
    end
    if not owner or row.stackOwner~=owner or row.stackSpell~=spell or S.now>=(row.stackRefresh or 0) then
        row.stackOwner,row.stackSpell,row.stackRefresh=owner,spell,S.now+.25
        if not L.showCarrierEffects(row,unit,spell) then row.stacks:SetText("") end
    end
    row.stacks:Show()
end

local function controlRow(p)
    local known=p.reverse~=nil
    local title=not p.cart and "Nearby cart" or not known and "Cart control"
        or not p.delta and (p.hi>p.lo and p.x>=p.lo and p.x<=p.hi and "Neutral" or "Holding")
        or p.delta>0 and "Horde gaining" or "Alliance gaining"
    local depot=p.cart and p.cart.eta
    local value=p.eta and p.eta>S.now and (not depot or p.eta<depot)
        and (p.to.." ~"..math.max(1,math.ceil(p.eta-S.now-1e-6)).."s") or ""
    line(title,value,p.delta and known and "ffcf76" or ice,nil,nil,651946,true)
    local row=hud.rows[S.n]
    if not row.meter then
        local m=CreateFrame("Frame",nil,row)
        row.meter=m
        m:SetPoint("BOTTOMLEFT",row,5,1)
        for i=1,4 do m[i]=m:CreateTexture(nil,i==4 and "OVERLAY" or "ARTWORK") end
    end
    local m,w=row.meter,prefs.width-10
    if m.version~=style or m.lo~=p.lo or m.hi~=p.hi or m.known~=known then
        m.version,m.lo,m.hi,m.known=style,p.lo,p.hi,known
        m:SetSize(w,4)
        local function segment(i,x,len,color)
            local t=m[i]
            t:ClearAllPoints()
            t:SetPoint("LEFT",m,"LEFT",w*x,0)
            t:SetSize(math.max(1,w*len),4)
            t:SetColorTexture(rgb(color))
        end
        segment(1,0,p.lo,known and prefs.alliance or "526879")
        segment(2,p.lo,p.hi-p.lo,"9ca7b0")
        m[2]:SetShown(p.hi>p.lo)
        segment(3,p.hi,1-p.hi,known and prefs.horde or "526879")
        m[4]:SetColorTexture(1,1,1,1)
        m[4]:SetSize(3,8)
        m.x=nil
    end
    if m.x~=p.x then
        m.x=p.x
        m[4]:ClearAllPoints()
        m[4]:SetPoint("CENTER",m,"LEFT",w*p.x,0)
    end
    m:Show()
end
local function cartRow(c,i)
    local color=c.owner=="Alliance" and blue or c.owner=="Horde" and red or ice
    local name=c.title or "Cart "..i
    if c.owner then
        if prefs.width<310 then name=name:gsub(" cart",""):gsub("  ·  Long"," (L)") end
        name=name.."  ·  "..c.owner
    end
    local left=c.eta and c.eta-S.now
    if left and left>0 then
        line(name,"~"..clock(left),color,left/c.duration,left<=prefs.warning,651946)
    else line(name,"Tracking",color,nil,nil,651946) end
    if S.control and S.control.cart==c then controlRow(S.control) end
end

-- Reuse records across frames. Rank only live timers, with a stable tie-break.
local pool,ordered={},{}
local function deadline(name,at,duration,color,icon,estimate,cart,flagSlot)
    if not at or at<=S.now then return end
    if L.diagnostics and not preview and duration and at-S.now>duration+1 and S.warnedDeadline~=at then
        S.warnedDeadline=at
        L.trace("Timer exceeds duration")
    end
    local n=#ordered+1
    local item=pool[n] or {}
    pool[n],ordered[n]=item,item
    item.name,item.at,item.duration,item.color,item.icon,item.estimate=name,at,duration,color,icon,estimate
    item.cart,item.flagSlot=cart,flagSlot
end
local function earlier(a,b)
    if a.at==b.at then return a.name<b.name end
    return a.at<b.at
end
local function renderTimes()
    table.sort(ordered,earlier)
    for _,item in ipairs(ordered) do
        local left=item.at-S.now
        local urgent=left<=prefs.warning
        if urgent and prefs.chime and not preview and (S.alerts[item.name] or 0)<S.now then
            S.alerts[item.name]=item.at+1
            if not S.lastChime or S.now-S.lastChime>1 then
                if SOUNDKIT and SOUNDKIT.RAID_WARNING then get(PlaySound,SOUNDKIT.RAID_WARNING) end
                S.lastChime=S.now
            end
        end
        if item.cart then cartRow(item.cart)
        else line(item.name,(item.estimate and "~" or "")..clock(left),item.color,
            item.duration and left/item.duration,urgent,item.icon) end
        if item.flagSlot then carrierCount("arena"..item.flagSlot,item.flagSlot==1 and 156621 or 156618) end
    end
end
local function hideCalls()
    if not hud then return end
    for _,btn in ipairs(hud.samples) do btn:Hide() end
    if deferCalls() then return end
    hud.handle:Hide()
    for _,btn in ipairs(hud.buttons) do
        btn:Hide()
        btn:SetAttribute("macrotext1",nil)
        btn.location=nil
    end
end
local function callButtons()
    if deferCalls() then return end
    hideCalls()
    local map=preview and (L.editMap or 761) or S.id
    local list=preview and (nodes[map] or calls[map]) or S.list or calls[S.id]
    if not list or not prefs.calls then return end
    hud.caption:SetText(map==998 and "ORB" or "INC")
    hud.caption:SetTextColor(.55,.86,1)
    hud.handle:ClearAllPoints()
    hud.handle:SetPoint("TOPLEFT",hud,prefs.up and "BOTTOMLEFT" or "TOPLEFT",0,prefs.up and -2 or 24)
    hud.handle:Show()
    local span=prefs.width-33
    -- Preview buttons follow the drag handle and never receive a chat macro.
    local pool=preview and hud.samples or hud.buttons
    for i,name in ipairs(list) do
        local btn=pool[i]
        if not btn then
            if preview then
                btn=CreateFrame("Button",nil,hud.handle)
                bindDrag(btn)
            else
                btn=CreateFrame("Button",nil,UIParent,"SecureActionButtonTemplate")
                btn:SetFrameStrata("MEDIUM")
                btn:SetFrameLevel(hud:GetFrameLevel()+5)
                btn:RegisterForClicks("LeftButtonDown","LeftButtonUp")
                btn:SetAttribute("useOnKeyDown",false)
                btn:SetAttribute("type1","macro")
            end
            btn.bg=btn:CreateTexture(nil,"BACKGROUND")
            btn.bg:SetAllPoints()
            btn.bg:SetColorTexture(.023,.060,.105,.94)
            btn:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight","ADD")
            btn.label=font(btn,11)
            btn.label:SetPoint("CENTER")
            btn.label:SetJustifyH("CENTER")
            btn:SetScript("OnEnter",function(self)
                GameTooltip:SetOwner(self,"ANCHOR_TOP")
                GameTooltip:SetText(preview and "Preview only • Drag to move" or "Left-click to send to instance chat")
                GameTooltip:AddLine(self.callText)
                GameTooltip:Show()
            end)
            btn:SetScript("OnLeave",function() GameTooltip:Hide() end)
            pool[i]=btn
        end
        btn.location=name
        -- Distribute the remainder so the last button ends flush with the timers.
        btn.offset=math.floor((i-1)*(span+2)/#list)
        local width=math.floor(i*(span+2)/#list)-btn.offset-2
        btn.label:SetText(short[name] or name)
        btn.label:SetTextColor(rgb(map==998 and orbColors[i] or "e6f1ff"))
        fit(btn.label,12,width-4)
        btn:SetSize(width,22)
        -- Only fixed map labels enter the macro. WoW handles the physical click.
        btn.callText=map==998 and name:match(" orb$") and (name.." is available!") or ("Incoming at "..name.."!")
        if preview then
            btn:ClearAllPoints()
            btn:SetPoint("TOPLEFT",hud.handle,"TOPLEFT",33+btn.offset,0)
        else
            btn:SetAttribute("macrotext1","/i "..btn.callText)
        end
        btn:Show()
    end
end
local function carrierClocks(now)
    local lookup=C_UnitAuras and C_UnitAuras.GetUnitAuraBySpellID
    for i=1,2 do
        local unit="arena"..i
        local aura=lookup and get(UnitExists,unit) and (get(lookup,unit,46393) or get(lookup,unit,46392))
        local at=aura and public(aura.expirationTime)
        local duration=aura and public(aura.duration)
        if type(at)=="number" and type(duration)=="number" and duration>0 and at>now and at<=now+duration then
            local item=S.effects[i] or {}
            item.at,item.duration,item.icon=at,duration,public(aura.icon)
            S.effects[i]=item
        else S.effects[i]=nil end
    end
end
local function readClock(now)
    if not flags[S.id] or not prefs.matchClock then return end
    local data=get(C_UIWidgetManager and C_UIWidgetManager.GetIconAndTextWidgetVisualizationInfo,6)
    local text=type(data)=="table" and public(data.shownState)==1 and public(data.text)
    if type(text)~="string" then S.match=nil return end
    local m,t=text:match("(%d+):(%d%d)")
    if m and tonumber(t)<60 then
        local n=tonumber(m)*60+tonumber(t)
        if n~=S.clockSeconds or not S.match then S.match=now+n S.clockSeconds=n end
    else S.match=nil end
end
local function showPlan(p,now,o)
    if p.gap then
        if o.planScore then line("After locks end","~"..p.gap.." left",ice,nil,nil,L.art.."Flag") end
        if p.nextBases then
            line("Next cycle  ·  "..p.nextBases..(p.nextBases==1 and " base" or " bases"),"~"..clock(p.nextTime),"63cdfb",nil,nil,L.art.."Defense")
        end
        return
    end
    if S.eta<=now then return end
    local winning=p.endUs>p.endThem
    local tint=winning and "63edbf" or p.endUs==p.endThem and ice or "ff967e"
    if o.planScore then
        local title=o.forecast and (p.endUs==p.endThem and "Even pace" or (winning and "Win  ~" or "Loss  ~")..clock(S.eta-now)) or "Est.  ·  Us / Them"
        line(title,p.score,tint,nil,nil,L.art.."Flag")
    end
    if p.hold then
        line("Hold "..p.hold..(p.hold==1 and " base" or " bases"),"~"..clock(S.eta-now),tint,nil,nil,L.art.."Defense")
    elseif p.endUs==p.endThem then
        line("Same tick","Too close",ice,nil,nil,L.art.."Defense")
    elseif p.conditional then
        line(winning and "Protect the lead" or "Break their lead","~"..clock(S.eta-now),tint,nil,nil,L.art.."Defense")
    elseif p.take and o.planTap then
        local left=math.floor(p.by-now)
        local label=p.take==1 and "Finish enemy tap" or "Land "..p.take.." taps at once"
        line(label,left>0 and "~"..clock(left) or "Closing",tint,
            math.max(0,left)/math.max(1,p.by-p.stamp),left<=o.warning,L.art.."Assault")
        if p.after and p.after>0 then
            local n=p.own+p.take
            line("Then hold "..n..(n==1 and " base" or " bases"),"~"..clock(p.after),"63cdfb",nil,nil,L.art.."Defense")
        end
    elseif p.need then
        line("Bases needed",p.need.." / "..p.total,ice,nil,nil,L.art.."Flag")
    end
end
local function paint(now)
    local o=prefs
    S.n,S.now=0,now
    for i=#ordered,1,-1 do ordered[i]=nil end
    if preview and L.editMap==998 then
        line("Preview","Kotmogu",ice)
        if o.forecast then line("Horde lead","+106",red) end
        if o.orbs then
            for i,name in ipairs(orbNames) do
                line(name.." orb",S.demoNames[i],orbColors[i],nil,nil,S.orbArt[i])
            end
        end
    elseif preview and L.editMap==2106 then
        local elapsed=(now-S.demo)%30
        if o.matchClock then deadline("Time left",now+300-elapsed,nil,ice,134376) end
        if o.flagTimes then deadline("Alliance return",now+12-elapsed%12,12,blue,132486) end
        if o.waves then deadline("Next rez",now+15-elapsed%15,15,"7cf1bf",135955) end
        renderTimes()
        line("Preview","Warsong Gulch",ice)
    elseif preview then
        local elapsed=(now-S.demo)%30
        if o.caps then
            deadline("Lighthouse",now+30-elapsed,30,blue,132486)
            deadline("Waterworks",now+30-(elapsed+12)%30,30,red,132485)
        end
        if o.waves then deadline("Next rez",now+15-elapsed%15,15,"7cf1bf",135955) end
        renderTimes()
        line("Preview","Gilneas",ice)
        if o.carts then
            S.demoCart=S.demoCart or {title="Lava cart",owner="Alliance",duration=97}
            S.control=S.control or {cart=S.demoCart,lo=.45,hi=.55,reverse=false,delta=.05,to="Neutral"}
            local remaining=7-elapsed%7
            S.demoCart.eta=now+remaining+5
            S.control.x,S.control.eta=.45-remaining*.05,now+remaining
            cartRow(S.demoCart,1)
        end
        if o.comeback then
            if not S.example then
                local p={rates={4,10,60},delay=15,total=3,own=1,other=2,cap=1500,left=392,enemyLeft=280}
                L.winPlan(p)
                p.score=p.endUs.." / "..p.endThem
                S.example=p
            end
            local p=S.example
            p.stamp=now-(now-S.demo)%math.min(30,2*p.before-1)
            S.eta,p.by=p.stamp+2*p.finish,p.stamp+2*p.before-1
            showPlan(p,now,o)
        end
    else
        if now>=S.nextRead then
            S.nextRead=now+1
            if cartMaps[S.id] and o.carts or S.list and (o.caps or o.forecast or o.comeback)
                or o.mapTimes and C_AreaPoiInfo and (epicTimes[S.id] or C_AreaPoiInfo.GetAreaPOISecondsLeft) then mapData(now) end
            if S.id==2656 and (o.forecast or o.carts) then deephaul(now) end
            if o.forecast and (S.total or S.list or S.id==998)
                or o.comeback and S.total then projection(now) end
            readClock(now)
            if flags[S.id] and o.flagTimes then carrierClocks(now) end
        end
        if S.id==2656 and o.carts then
            deadline("Crystal respawn",S.crystal,31,ice,L.art.."Flag",true)
            deadline("Carts respawn",S.cartSpawn,15.8,ice,651946,true)
        end
        if o.gates then deadline("Battle begins",S.gate,S.gateMax,ice,618859) end
        if o.matchClock then deadline("Time left",S.match,nil,ice,134376) end
        if S.respawn and S.respawn<=now then S.respawn=nil end
        if o.flagTimes then
            deadline("Flags respawn",S.respawn,11,ice,L.art.."Flag",true)
            for i,effect in pairs(S.effects) do
                deadline(i==1 and "Alliance flag debuff" or "Horde flag debuff",effect.at,effect.duration,
                    i==1 and blue or red,effect.icon,nil,nil,i)
            end
        end
        for faction,at in pairs(S.drops) do
            if at<=now then S.drops[faction]=nil
            elseif o.flagTimes then
                local a=faction=="alliance"
                deadline(a and "Alliance return" or "Horde return",at,12,a and blue or red,a and 132486 or 132485,true)
            end
        end
        if o.mapTimes then
            for name,at in pairs(S.timed) do deadline(name,at,nil,ice) end
            for name,p in pairs(S.epic) do
                if p.scan==S.scan and not S.timed[name] then
                    deadline(name,p.at,epicTimes[S.id],p.color,L.art.."Assault",true)
                end
            end
        end
        if S.list then
            for i,bar in pairs(S.bars) do
                local duration=bar.duration or S.duration
                local at=bar.at+duration
                if at<=now then S.bars[i]=nil
                elseif o.caps and not (o.mapTimes and S.timed[S.list[i]]) then
                    local label=S.names[i] or S.list[i]
                    deadline(label..(bar.locked and "  ·  Reopens" or ""),at,duration,bar.color,
                    bar.locked and L.art.."Defense" or bar.color==blue and 132486 or bar.color==red and 132485 or L.art.."Assault",
                    bar.locked and not bar.exact)
                end
            end
        end
        if o.waves and now>=S.nextWave then
            S.nextWave=now+.25
            local t=get(GetAreaSpiritHealerTime)
            S.wave=type(t)=="number" and t>0 and t<4294967295 and now+t or nil
        end
        if o.waves then deadline("Next rez",S.wave,nil,"7cf1bf",135955) end
        if cartMaps[S.id] and o.carts then
            updateControl(now)
            if not S.cartsMissing then
                for i,c in pairs(S.cars) do
                    if c.eta and c.eta>now then deadline(c.title,c.eta,c.duration,ice,651946,true,c) end
                end
            end
        end
        renderTimes()
        if o.forecast and S.lead then
            local n=S.lead
            line(n==0 and "Tied" or n>0 and "Alliance lead" or "Horde lead",n==0 and "0" or "+"..math.abs(n),
                n==0 and ice or n>0 and blue or red,nil,nil,n>0 and 132486 or n<0 and 132485 or nil)
        end
        if o.carts and S.cartA and (S.cartsMissing or not (S.cars[1] and S.cars[2] and S.cars[1].owner and S.cars[2].owner)) then
            line("Carts   A / H",S.cartA.." / "..S.cartH,ice,nil,nil,651946)
        end
        if o.forecast and S.win and S.eta>now and not (o.comeback and S.plan and o.planScore) then
            line(S.win=="Even pace" and S.win or S.win.." win","~"..clock(S.eta-now),S.color,nil,nil,S.color==blue and 132486 or S.color==red and 132485 or nil)
        end
        if o.comeback and S.plan then showPlan(S.plan,now,o)
        elseif o.comeback and S.need then line("Bases needed",S.need,ice,nil,nil,L.art.."Flag") end
        if S.id==998 and o.orbs then
            for i,name in ipairs(orbNames) do
                local u="arena"..i
                local exists=get(UnitExists,u)
                local nameNow=exists and get(UnitName,u)
                local who=L.orbOwner(S.orbs,i,nameNow,exists)
                if who~=false and (exists or who) then
                    local player=who or nameNow or S.orbs.last[i]
                    line(name.." orb",player and player:match("^[^-]+") or "Carried",orbColors[i],nil,nil,S.orbArt[i])
                    if exists and not who then carrierCount(u,orbSpells[i],nameNow) end
                end
            end
        elseif cartMaps[S.id] and o.carts then
            if S.control and not S.control.cart then controlRow(S.control) end
            for i=1,3 do
                local c=not S.cartsMissing and S.cars[i]
                if c and not (c.eta and c.eta>now) then cartRow(c,i) end
            end
        end
    end
    for i=S.n+1,#hud.rows do hud.rows[i]:Hide() end
    if hud.count~=S.n then
        hud.count=S.n
        local height=math.max(1,S.n*(o.height+o.gap)-o.gap)
        hud:SetHeight(height)
        hud:SetScale(math.min(1,UIParent:GetWidth()/o.width,UIParent:GetHeight()/(height+28)))
        hud:EnableMouse((S.n>0 or hud.handle:IsShown()) and (preview or not o.timerLocked))
        placeTimer()
    end
end

local function tick(_,dt)
    if not S then return end
    S.elapsed=S.elapsed+dt
    if S.elapsed<(S.n>0 and .1 or .25) then return end
    S.elapsed=0
    local now=GetTime()
    if preview then paint(now) return end
    if L.diagnostics and S.now and now<S.now then L.trace("Objective clock reversed") end
    if now>=S.nextRead and complete() then
        done=S.id
        L.updateObjectives()
        return
    end
    if now>=S.nextRead and S.mode~="blitz" and not S.soloBrawl then
        local mode,soloBrawl=L.bgMode(S.id,S.capacity)
        if (mode~=S.mode and mode~="normal") or soloBrawl then
            L.updateObjectives()
            return
        end
    end
    paint(now)
end
local listen
local function event(_,key,msg,info,total)
    if not L.options.tools.objectives and not S and not preview and key~="PLAYER_REGEN_ENABLED" then
        -- A new match can reuse the last map while the module is switched off.
        if key=="PLAYER_LEAVING_WORLD" or key=="PVP_MATCH_ACTIVE" then done=nil end
        return
    end
    if key=="UPDATE_UI_WIDGET" then
        if S and cartMaps[S.id] and prefs.carts then noticeBar(msg) end
        return
    end
    if key=="PLAYER_REGEN_ENABLED" then
        driver:UnregisterEvent(key)
        L.updateObjectives()
        return
    end
    if key=="START_TIMER" then
        if S and not preview and public(msg)==0 and (not S.active or get(C_PvP and C_PvP.GetActiveMatchState)==2) and type(public(info))=="number" then
            local now=GetTime()
            total=public(total)
            local validTotal=type(total)=="number" and total>0 and total<4294967295
            if not (info>=0 and info<4294967295) or (validTotal and info>total+1) then
                if L.diagnostics then L.trace("Invalid gate timer") end
                return
            end
            -- Duplicate whole-second snapshots must not extend the countdown.
            if S.gate and S.gateSeconds==info and now+info-S.gate<1 then return end
            S.gateSeconds=info
            S.gate=info>0 and now+info or nil
            S.gateMax=math.max(1,info,validTotal and total or 0)
            paint(now)
        end
        return
    end
    if key=="PLAYER_LEAVING_WORLD" then
        driver:UnregisterEvent("UPDATE_UI_WIDGET")
        listen(false)
        S,done,preview=nil,nil,nil
        hideCalls()
        if hud then stopTimerDrag() hud:SetScript("OnUpdate",nil) hud:Hide() end
        return
    end
    if key=="ADDON_LOADED" and public(msg)~="Capping" then return end
    if key=="ARENA_OPPONENT_UPDATE" then
        if S and S.id==998 and type(public(msg))=="string" then
            local i=tonumber(msg:match("^arena([1-4])$"))
            -- A slot reset can trail the next pickup. Keep the announced owner until it matches.
            if i and (public(info)=="cleared" or public(info)=="seen") then
                if S.orbs[i]==false then S.orbs[i]=nil end
                if S.orbs.last then S.orbs.last[i]=nil end
            end
        end
        return
    end
    if key:find("^CHAT_MSG") then
        if S then
            local now=GetTime()
            message(msg,now,key)
            S.elapsed=.25
        end
        return
    end
    if key=="PVP_MATCH_COMPLETE" then done=S and S.id or done
    elseif key=="PVP_MATCH_ACTIVE" then
        -- Silvershard carts can already be moving before the gates open.
        if done or not S or (not S.active and not cartMaps[S.id]) then S=nil end
        if S then S.gate=nil end
        done=nil
    end
    L.updateObjectives()
    if S and key=="PVP_MATCH_ACTIVE" then S.active=true S.gate=nil end
end
local normal={2,3,4,7,60}
local blitz={7,10,15,50,65}
local liveEvents={"ARENA_OPPONENT_UPDATE","START_TIMER","CHAT_MSG_BG_SYSTEM_ALLIANCE",
    "CHAT_MSG_BG_SYSTEM_HORDE","CHAT_MSG_BG_SYSTEM_NEUTRAL"}
function listen(live)
    if driver.live==live then return end
    driver.live=live
    for _,key in ipairs(liveEvents) do
        if live then driver:RegisterEvent(key) else driver:UnregisterEvent(key) end
    end
end
function L.updateObjectives(test)
    if not driver then
        driver=CreateFrame("Frame")
        L.watchScript(driver,"OnEvent","Objectives",event)
        for _,key in ipairs({"PLAYER_ENTERING_WORLD","PLAYER_LEAVING_WORLD","ZONE_CHANGED_NEW_AREA","PVP_MATCH_ACTIVE",
            "PVP_MATCH_COMPLETE","ADDON_LOADED","UI_SCALE_CHANGED","DISPLAY_SIZE_CHANGED"}) do driver:RegisterEvent(key) end
    end
    if hud and hud.moving then stopTimerDrag() end
    prefs=profile()
    style=style+1
    local kind,capacity,id=instanceInfo()
    local enabled=L.options.tools.objectives and not standalone()
    if kind~="none" or not enabled then preview=nil
    elseif test~=nil then preview=test end
    if kind~="pvp" or done and done~=id then done=nil end
    local live=enabled and kind=="pvp" and id and not done and GetTime and not complete()
    listen(live and true or false)
    if live and cartMaps[id] and prefs.carts then driver:RegisterEvent("UPDATE_UI_WIDGET")
    else driver:UnregisterEvent("UPDATE_UI_WIDGET") end
    if not live and not preview then
        S=nil
        hideCalls()
        if hud then hud:Hide() hud:SetScript("OnUpdate",nil) end
        return
    end
    if preview then id=-1 end
    if not hud then
        hud=CreateFrame("Frame",nil,UIParent)
        hud:SetSize(280,1)
        hud:SetMovable(true)
        hud:SetClampedToScreen(true)
        hud:SetClampRectInsets(0,0,26,0)
        bindDrag(hud)
        hud:SetScript("OnMouseUp",function(_,button)
            if preview and button=="RightButton" then L.updateObjectives(false) L.refresh() end
        end)
        hud.handle=CreateFrame("Frame",nil,hud)
        hud.handle:SetSize(31,22)
        hud.handle.bg=hud.handle:CreateTexture(nil,"BACKGROUND")
        hud.handle.bg:SetAllPoints()
        hud.handle.bg:SetColorTexture(.025,.15,.24,.97)
        bindDrag(hud.handle)
        hud.handle:SetScript("OnEnter",function(self)
            GameTooltip:SetOwner(self,"ANCHOR_TOP")
            GameTooltip:SetText(preview and "Incoming preview • No messages sent" or (S.id==998 and "Click a color to announce an available orb" or "Click a location to call incoming"))
            GameTooltip:AddLine(InCombatLockdown() and "Move after combat" or
                not preview and prefs.timerLocked and "Locked in Battleground objectives" or "Drag to move timers and callouts")
            GameTooltip:Show()
        end)
        hud.handle:SetScript("OnLeave",function() GameTooltip:Hide() end)
        hud.caption=font(hud.handle,12)
        hud.caption:SetPoint("CENTER")
        hud.rows,hud.buttons,hud.samples={},{},{}
        hud.handle:Hide()
    end
    hud:SetFrameStrata(preview and "FULLSCREEN_DIALOG" or "MEDIUM")
    hud:SetWidth(prefs.width)
    hud:SetClampRectInsets(0,0,prefs.up and 0 or 26,prefs.up and -26 or 0)
    local mode,soloBrawl=L.bgMode(id,capacity)
    if S and S.id==id and mode=="normal" then mode,soloBrawl=S.mode,S.soloBrawl end
    local solo=mode=="blitz" or soloBrawl
    local special=not solo and (mode=="brawl" or mode=="epic")
    if not S or S.id~=id or S.mode~=mode or S.soloBrawl~=soloBrawl then
        local prior=S and S.id==id and S
        local list=nodes[id]
        local total
    -- Midnight restored all four Eye bases in Blitz. Mid is a flag callout.
    if list and not special then total=list==eye and 4 or #list end
        local rates=solo and blitz or normal
        if id==761 then rates=solo and {4,10,60} or {2,6,60}
        elseif list==eye then rates=id==968 and solo and {3,6,10,20} or {2,3,4,12} end
        local duration
        if not special and (list~=eye or id==968) then duration=solo and list~=eye and 30 or 60 end
        S={id=id,mode=mode,capacity=capacity,soloBrawl=soloBrawl,
            list=list,total=total,rates=rates,duration=duration,elapsed=0,nextRead=0,
            rotating=solo and resetIDs[id]~=nil,restore={},scan=0,epic={},timed={},changes={},names={},drops={},alerts={},
            bars={},poi={},measured={},orbs={},cars={},effects={},used={},nextWave=0,
            captureIDs={},reverse={},firstWave=get(C_PvP and C_PvP.GetActiveMatchState)==2}
        if prior then
            S.bars,S.poi=prior.bars,prior.poi
            S.names,S.gate,S.match,S.drops=prior.names,prior.gate,prior.match,prior.drops
            S.active,S.gateMax=prior.active,prior.gateMax
            S.gateSeconds=prior.gateSeconds
            if not duration then
                for i,bar in pairs(S.bars) do if not bar.duration then S.bars[i]=nil end end
            end
            S.orbs,S.cars=prior.orbs,prior.cars
            S.firstWave,S.previousScan,S.spawnWindow=prior.firstWave,prior.previousScan,prior.spawnWindow
        end
    end
    S.nextRead,S.nextWave=0,0
    if cartMaps[id] and get(C_PvP and C_PvP.GetActiveMatchState)==2 then S.firstWave=true end
    if not prefs.carts then
        S.control,S.previousScan,S.cars,S.spawnWindow=nil,nil,{},nil
    end
    if preview then S.demo=S.demo or GetTime() end
    if preview and L.editMap==998 then S.demoNames={"Brook","Dawn","Oak","Ash"} end
    if (id==998 or (preview and L.editMap==998)) and not S.orbArt then
        S.orbArt={}
        for i,spell in ipairs(orbSpells) do S.orbArt[i]=get(C_Spell and C_Spell.GetSpellTexture,spell) end
    end
    hud.count=nil
    callButtons()
    paint(GetTime())
    L.watchScript(hud,"OnUpdate","Objectives",tick)
    hud:Show()
end

local timerHelp={
    caps="Track contested bases and how long they stay locked after capture.",
    mapTimes="Show objective countdowns supplied by the battleground map.",
    forecast="Show the score lead and estimate when the leading team could win if scoring stays steady.",
    comeback="Estimate how many bases your team needs to hold to win. See Win conditions below for more options.",
    waves="Show the next resurrection wave when timing is available.",
    gates="Count down to the start of the battleground.",
    orbs="Show who holds each orb in Temple of Kotmogu.",
    carts="Track minecart progress and the Deephaul crystal when data is available.",
    flagTimes="Count down until a dropped flag returns or flags reset after a capture.",
    matchClock="Show how much match time remains on flag maps.",
    calls="Click a location to send a team callout. On Temple of Kotmogu, a color announces an available orb.",
    chime="Play a sound when a timer reaches the warning time.",
    icons="Show an icon next to each timer.",
    up="Stack new timers above the anchor instead of below it.",
    planScore="Estimate the final score at the current scoring rate. Your team appears first.",
    planTap="Show the time left to finish claiming a base. Travel and cast time count against this deadline.",
}
local preferences={
    {"caps","Base captures and locks"},{"mapTimes","Live map timers"},
    {"forecast","Victory and score"},{"comeback","Win conditions"},
    {"waves","Respawn wave"},{"gates","Battle starts"},
    {"orbs","Temple orb carriers"},{"carts","Minecarts and crystal"},
    {"flagTimes","Flag return and reset"},{"matchClock","Flag match clock"},
    {"calls","Incoming buttons"},{"chime","Warning sound"},
    {"icons","Objective icons"},{"up","Grow upward"}
}
function L.objectiveSettings(x,w)
    local o,id=profile()
    local account=L.options.tools
    local half=(w-48)/2
    local function refresh() L.updateObjectives() L.refresh() end
    local function button(i,y,label,fn,on,tip)
        return U.button(x+18+i*(half+12),y,half,33,label,fn,on,14,tip)
    end
    U.box(x,128,w,432)
    U.label(x+18,137,w-36,28,"Battleground timers",18,nil,L.theme.text)
    button(0,174,o==account and "Profile   Account" or "Profile   Character",function()
        if not id then return end
        L.f.confirm=nil
        local p=account.timerProfiles[id] or configure({},account)
        account.timerProfiles[id]=p
        p.active=o==account
        refresh()
    end,o~=account,"Switch between shared account settings and a separate timer layout for this character.")
    button(1,174,preview and "Stop preview" or "Test timers",function()
        if not account.objectives or standalone() or instanceInfo()~="none" then
            print("To preview timers, leave the instance, enable Battleground objectives and disable standalone Capping.")
            return
        end
        L.updateObjectives(not preview)
        L.refresh()
    end,preview,"Preview outside instances. Drag INC to move the panel, even when locked.")
    for i,pair in ipairs(preferences) do
        local k=pair[1]
        button((i-1)%2,216+math.floor((i-1)/2)*40,pair[2]..(o[k] and "   On" or "   Off"),function()
            o[k]=not o[k] refresh()
        end,o[k],timerHelp[k])
    end
    button(0,500,o.timerLocked and "Unlock timer" or "Lock timer",function() o.timerLocked=not o.timerLocked refresh() end,o.timerLocked)
    button(1,500,"Reset timer position",function() o.timerX,o.timerY=nil,nil refresh() end)
    U.box(x,572,w,446)
    U.label(x+18,582,w-36,28,"Appearance",18,nil,L.theme.text)
    U.choose(x+18,622,half,faceNames[o.face],faceNames,function(v)
        for i,name in ipairs(faceNames) do if name==v or i==v then o.face=i break end end
        refresh()
    end,false,{["Game default"]=faces[1],Arial=faces[2],Skurri=faces[3],Morpheus=faces[4]})
    button(1,622,o.texture==1 and "Texture   Flat" or "Texture   Shaded",function() o.texture=3-o.texture refresh() end)
    for i,pair in ipairs({{"width","Width"},{"height","Height"},{"size","Font"},{"gap","Spacing"},
        {"iconSize","Icon"},{"warning","Warning","s"},{"opacity","Fill","%"},{"background","Backdrop","%"}}) do
        local k=pair[1]
        local r=ranges[k]
        local left=x+18+(i-1)%2*(half+12)
        local y=666+math.floor((i-1)/2)*40
        U.label(left+33,y,half-66,32,pair[2].."  "..o[k]..(pair[3] or ""),14,"CENTER",ice)
        local function adjust(delta)
            o[k]=math.min(r[2],math.max(r[1],o[k]+delta*r[4]))
            refresh()
        end
        U.button(left,y,32,32,"-",function() adjust(-1) end)
        U.button(left+half-32,y,32,32,"+",function() adjust(1) end)
    end
    for i,k in ipairs({"alliance","horde","neutral","urgent"}) do
        button((i-1)%2,830+math.floor((i-1)/2)*40,"|cff"..o[k]..k:sub(1,1):upper()..k:sub(2).."|r",function()
            L.pickColor(o[k],function(hex) o[k]=hex refresh() end)
        end)
    end
    button(0,912,"Flag health and distance",function() L.openTools("flags") end)
    button(1,912,L.f.confirm=="reset:objectives" and "|cffff7777Reset now?|r" or "Reset this profile",function()
        if L.f.confirm=="reset:objectives" then
            L.f.confirm=nil
            L.resetTimerProfile()
            refresh()
        else L.f.confirm="reset:objectives" L.refresh() end
    end,false,"Restore default timer settings for the selected profile. Go back to cancel.")
    U.label(x+18,955,w-36,24,standalone() and "Capping is running. Disable it and reload to use these timers." or
        "Click a location to alert your team. Drag INC when unlocked and out of combat.",13,nil,ice)
    U.label(x+18,979,w-36,24,"Predictions assume scoring stays steady. Your score appears first.",13,nil,ice)
    U.box(x,1028,w,146)
    U.label(x+18,1036,w-36,28,"Win conditions",18,nil,L.theme.text)
    for i,pair in ipairs({{"planScore","Projected score"},{"planTap","Tap deadline"}}) do
        local k=pair[1]
        local control=button(i-1,1070,pair[2]..(o[k] and "   On" or "   Off"),function()
            o[k]=not o[k] refresh()
        end,o[k],timerHelp[k])
        if not o.comeback then U.unavailable(control,"Turn on Win conditions first.") end
    end
    U.label(x+18,1110,w-36,24,"Capture before the timer ends. Allow time to travel and cast.",13,nil,ice)
    U.label(x+18,1134,w-36,24,"Hold assumes you claim now. Next cycle assumes bases lock together.",13,nil,ice)
    U.finish(1190)
end

function L.performanceSettings(x,w)
    local memory=get(GetAddOnMemoryUsage,addon)
    local fps=get(GetFramerate)
    local home,world
    if GetNetStats then
        local ok,_,_,h,v=pcall(GetNetStats)
        if ok then home,world=public(h),public(v) end
    end
    local function value(v,fmt) return type(v)=="number" and string.format(fmt,v) or "Unavailable" end
    local function metric(key)
        local id=Enum and Enum.AddOnProfilerMetric and Enum.AddOnProfilerMetric[key]
        return id and C_AddOnProfiler and get(C_AddOnProfiler.GetAddOnMetric,addon,id)
    end
    local items={
        {"Addon memory",value(type(memory)=="number" and memory/1024,"%.2f MB")},
        {"Saved matches",tostring(#L.db.matches)},
        {"Game frame rate",value(fps,"%.0f FPS")},
        {"World latency",value(world,"%.0f ms")},
        {"Home latency",value(home,"%.0f ms")},
        {"Addon CPU  ·  session peak",value(metric("PeakTime"),"%.3f ms")},
        {"Addon CPU  ·  recent average",value(metric("RecentAverageTime"),"%.3f ms")}
    }
    U.box(x,128,w,400)
    U.label(x+18,138,w-170,35,"Session snapshot",18,nil,L.theme.text)
    U.button(x+w-130,140,112,33,"Refresh",function()
        get(UpdateAddOnMemoryUsage)
        L.refresh()
    end,false,14)
    for i,entry in ipairs(items) do
        local y=185+(i-1)*40
        U.rect(x+18,y,w-36,1,U.tint(.18))
        U.label(x+18,y,w-220,38,entry[1],15)
        U.label(x+w-193,y,175,38,entry[2],16,"RIGHT",L.theme.text)
    end
    U.label(x+18,474,w-36,22,"Refresh updates memory use. CPU times appear when WoW provides them.",13,nil,ice)
    L.bugSettings(x,w)
end
