local _,L=...
local U=L.ui
local sides={"enemy","ally"}
local home
local panels,driver,preview={},nil,false
local dirty,elapsed,retry=true,0,0
local external=L.externalRoster
local modes={
    {"blitz","Blitz"},{"rated","Rated BGs (10v10)"},
    {"normal","Normal BGs"},{"epic","Epic BGs"},
    {"brawl","PvP Brawls"}
}
function L.rosterOptions(raw)
    local v=type(raw)=="table" and raw or {}
    local o={}
    local saved=type(v.modes)=="table" and v.modes or {}
    o.modes={}
    for _,mode in ipairs(modes) do o.modes[mode[1]]=saved[mode[1]]~=false end
    for k,r in pairs({width={156,300,226},height={24,48,41},opacity={40,100,100},
        rowGap={0,10,2},classOpacity={20,100,78},
        enemyX={0,1,.78},allyX={0,1,.22},enemyY={0,1,.76},allyY={0,1,.76}}) do
        local n=v[k]
        o[k]=type(n)=="number" and n>=r[1] and n<=r[2] and n or r[3]
    end
    for _,k in ipairs({"ally","roles","spec","healers","health","icons","power","cc","squares",
        "range","respawn","objectives","prediction"}) do o[k]=v[k]~=false end
    -- Previous releases saved the automatic lock even on untouched profiles.
    for _,k in ipairs({"casts","combat","raidMarks","levels","counts"}) do o[k]=v[k]~=false end
    o.hpMode=(v.hpMode=="Percent" or v.hpMode=="Missing") and v.hpMode or "Current"
    o.headerDrag=true
    o.locked=v.headerDrag==true and v.locked==true
    return o
end
local function read(value)
    if issecretvalue and issecretvalue(value) then return nil end
    if canaccessvalue and not canaccessvalue(value) then return nil end
    if type(value)=="table" and canaccesstable and not canaccesstable(value) then return nil end
    return value
end
local function query(fn,...)
    local ok,value=pcall(fn,...)
    if ok then return read(value) end
    return nil
end
local function currentMode(zone)
    if zone~="pvp" then return end
    local ok,_,_,_,_,capacity,_,_,instance=pcall(GetInstanceInfo)
    if not ok then return end
    instance=read(instance)
    return L.bgMode(instance,read(capacity)),instance
end
local function identity(unit)
    local ok,name,realm=pcall(UnitName or UnitFullName,unit)
    if not ok or (issecretvalue and issecretvalue(realm)) then return end
    name,realm=read(name),read(realm)
    if type(name)=="string" and name~="" and name~=UNKNOWNOBJECT then
        if name:find("-",1,true) then return L.fullName(name) end
        return L.fullName(name..(realm and realm~="" and "-"..realm or ""),home)
    end
end
local roles={[2]="TANK",[4]="HEALER",[8]="DAMAGER",HEALER="HEALER",TANK="TANK",DAMAGER="DAMAGER"}
-- The scoreboard can supply a readable spec before role metadata is available.
-- Match only complete class/spec pairs. Never infer a role from class alone.
local fallbackRoles={
    EVOKER={Preservation="HEALER"},MONK={Mistweaver="HEALER",Brewmaster="TANK"},
    DRUID={Restoration="HEALER",Guardian="TANK"},SHAMAN={Restoration="HEALER"},
    PRIEST={Discipline="HEALER",Holy="HEALER"},PALADIN={Holy="HEALER",Protection="TANK"},
    WARRIOR={Protection="TANK"},DEATHKNIGHT={Blood="TANK"},DEMONHUNTER={Vengeance="TANK"},
}
local function resolveRole(p,assigned)
    local byClass=fallbackRoles[p.class]
    return roles[L.specRole(p)] or assigned or (byClass and byClass[p.spec])
end
local priority={HEALER=1,TANK=2,DAMAGER=3}
local function sorted(groups,o)
    local function order(a,b)
        local ra,rb=priority[a.role] or 3,priority[b.role] or 3
        if o.healers and ra~=rb then return ra<rb end
        return a.key<b.key
    end
    for _,group in pairs(groups) do table.sort(group,order) end
    return groups
end
local knownSpecs,healthHistory={},{}
-- Keep display-only scoreboard names out of Lua comparisons. Look for a
-- readable spec on the same player, never by row order or class alone.
local enemyIcons={}
local function enemyIcon(p,unit,now)
    local cached=enemyIcons[p.key]
    if not cached or cached.id~=p.id or cached.class~=p.class then
        cached={id=p.id,class=p.class}
        enemyIcons[p.key]=cached
    end
    if cached.icon and unit then return cached.icon end
    if (not unit or cached.unit==unit) and cached.retry and now<cached.retry then return cached.icon end
    cached.unit,cached.retry=unit,now+2
    if p.id and C_PvP and C_PvP.GetScoreInfoByPlayerGuid then
        local score=query(C_PvP.GetScoreInfoByPlayerGuid,p.id)
        if type(score)=="table" and read(score.guid)==p.id and read(score.classToken)==p.class then
            local name=read(score.talentSpec)
            cached.role=roles[read(score.roleAssigned)] or cached.role
            if type(name)=="string" and name:find("%S") then
                local spec={class=p.class,spec=name:match("^%s*(.-)%s*$")}
                cached.icon=L.specTexture(spec,true)
                cached.role=resolveRole(spec,roles[read(score.roleAssigned)]) or
                    (cached.spec==spec.spec and cached.role or nil)
                cached.spec=spec.spec
            end
        end
    end
    if cached.icon or not unit then return cached.icon end
    local slot=tonumber(unit:match("^arena(%d+)$"))
    local api=C_SpecializationInfo or {}
    local id=slot and GetArenaOpponentSpec and query(GetArenaOpponentSpec,slot)
    if type(id)~="number" or id<=0 then
        local inspect=api.GetInspectSpecialization or GetInspectSpecialization
        if inspect then id=query(inspect,unit) end
    end
    if type(id)~="number" or id<=0 then return end
    local lookup=GetSpecializationInfoByID or api.GetSpecializationInfoByID
    if not lookup then return end
    local ok,actual,name,_,icon,role,class=pcall(lookup,id)
    if ok and read(actual)==id and read(class)==p.class and type(read(icon))=="number" and icon>0 then
        cached.icon=icon
        cached.role=roles[read(role)]
        if not cached.role and type(read(name))=="string" then
            cached.role=resolveRole({class=p.class,spec=name})
        end
    elseif ok and read(actual)==id and not read(class) and type(read(name))=="string" then
        local spec={class=p.class,spec=name}
        cached.icon=L.specTexture(spec,true)
        if cached.icon then cached.role=resolveRole(spec,roles[read(role)]) end
    end
    return cached.icon
end
local function friendlySpec(unit)
    local api=C_SpecializationInfo
    if not api then return end
    local fn,index
    if unit=="player" or query(UnitIsUnit,unit,"player") then
        fn,index=api.GetSpecializationInfo,query(api.GetSpecialization)
    else
        -- Only use information already available. Do not interrupt an inspect.
        fn=GetSpecializationInfoByID or api.GetSpecializationInfoByID
        index=query(api.GetInspectSpecialization or GetInspectSpecialization,unit)
    end
    if fn and type(index)=="number" and index>0 then
        local ok,_,name=pcall(fn,index)
        if ok and type(read(name))=="string" and name~="" then return name end
    end
end
local function groupCount(...)
    local n=query(GetNumGroupMembers,...)
    if type(n)=="number" and n>=0 and n<=40 and n==math.floor(n) then return n end
end
local function scores()
    local list,team={},nil
    local guid=query(UnitGUID,"player")
    local me=identity("player")
    local seen,partial={},false
    local count=query(GetNumBattlefieldScores)
    if type(count)~="number" or count~=count or count==math.huge then count=0 end
    for i=1,math.min(count,80) do
        local s=query(C_PvP and C_PvP.GetScoreInfo,i)
        if type(s)~="table" then s=nil end
        local name=s and read(s.name)
        local faction=s and read(s.faction)
        if type(name)=="string" and name:match("^[^%s%-]") and not name:find("[%c%[%]/;|]") and (faction==0 or faction==1) then
            local key=L.fullName(name,home)
            local id=read(s.guid)
            if guid and id==guid then team=faction
            elseif team==nil and not (guid and id) and me and key==me then team=faction end
            if not seen[key] and not seen[id] then
                seen[key]=true
                if id then seen[id]=true end
                local spec=read(s.talentSpec)
                local class=read(s.classToken)
                local previous=knownSpecs[key]
                local same=previous and previous.id==id and previous.class==class
                if type(spec)=="string" then spec=spec:match("^%s*(.-)%s*$") end
                if type(spec)=="string" and spec~="" then
                    knownSpecs[key]={spec=spec,id=id,class=class}
                elseif same then
                    spec=previous.spec
                else spec=nil end
                -- Only pass restricted text directly to a FontString. Never use it for searches or lookups.
                local entry={name=name,key=key,id=id,team=faction,class=class,
                    spec=spec,role=roles[read(s.roleAssigned)]}
                if same and previous.spec==spec then entry.priorRole=previous.role end
                if not spec and issecretvalue and issecretvalue(s.talentSpec) then
                    entry.displayOnly=true
                    entry.caption=s.talentSpec
                end
                list[#list+1]=entry
            end
        else partial=true end
    end
    if team==nil then return end
    local friendly={}
    if me then friendly[me]="player" end
    local raid=query(IsInRaid)
    for i=1,math.min(groupCount() or 0,raid and 40 or 4) do
        local unit=(raid and "raid" or "party")..i
        if query(UnitExists,unit) then
            local key=identity(unit)
            if key and not friendly[key] then friendly[key]=unit end
        end
    end
    local groups={enemy={},ally={}}
    for _,p in ipairs(list) do
        local unit=p.team==team and friendly[p.key]
        if unit then
            local id=query(UnitGUID,unit)
            if not (id and p.id and id~=p.id) then
                p.role=p.role or roles[query(UnitGroupRolesAssigned,unit)]
                local spec=friendlySpec(unit)
                if spec and (unit=="player" or not p.spec) then
                    p.spec,p.displayOnly,p.caption=spec,nil,nil
                    knownSpecs[p.key]={spec=spec,id=p.id,class=p.class}
                end
            end
        end
        -- Resolve the GUID fallback before sorting, including when the user
        -- hides icons. Use the same identity checks and retry cache as icons.
        if p.team~=team and p.id and p.class and not p.spec and not p.role and
            C_PvP and C_PvP.GetScoreInfoByPlayerGuid and (L.options.roster.healers or L.options.roster.roles) then
            enemyIcon(p,nil,GetTime and GetTime() or 0)
        end
        local cached=enemyIcons[p.key]
        if cached and cached.id==p.id and cached.class==p.class and not p.spec then
            p.role=p.role or cached.role
            -- The scoreboard's display-only spec is nil across GUID spec
            -- changes, so a nil-to-nil match cannot validate a stale role.
            if cached.spec then p.priorRole=nil p.guidSpec=cached.spec end
        end
        p.role=resolveRole(p,p.role) or p.priorRole
        if p.role then knownSpecs[p.key]={spec=p.spec,id=p.id,class=p.class,role=p.role} end
        local group=p.team==team and groups.ally or groups.enemy
        group[#group+1]=p
    end
    return groups,partial
end
local function sample()
    local rows={}
    for i,s in ipairs({{"Dawn","PRIEST","Discipline","HEALER"},{"Brook","DRUID","Restoration","HEALER"},
        {"Ash","MAGE","Frost"},{"Storm","SHAMAN","Elemental"},{"Raven","ROGUE","Subtlety"},
        {"Veil","DEMONHUNTER","Havoc"},{"Ember","WARLOCK","Destruction"},{"Oak","WARRIOR","Protection","TANK"}}) do
        rows[i]={name=s[1],key=s[1],class=s[2],spec=s[3],role=s[4] or "DAMAGER"}
    end
    return {ally=rows,enemy=rows}
end
local function text(parent,point,x,y)
    local t=parent:CreateFontString(nil,"OVERLAY")
    t:SetPoint(point,parent,point,x,y)
    t:SetFont(STANDARD_TEXT_FONT,13,"OUTLINE")
    t:SetJustifyH(point:find("RIGHT") and "RIGHT" or "LEFT")
    t:SetWordWrap(false)
    return t
end
local function shade(parent,r,g,b,a)
    local bg=parent:CreateTexture(nil,"BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(r,g,b,a)
end
local function tintRow(b)
    local alpha=(b.baseAlpha or 1)*(b.far and .62 or 1)
    if alpha~=b.appliedAlpha then
        b.bar:SetAlpha(alpha)
        b.appliedAlpha=alpha
    end
end
local function panel(side)
    local f=CreateFrame("Frame",nil,UIParent)
    panels[side]=f
    f.rows={}
    f:SetMovable(true)
    f:SetClampedToScreen(true)
    local h=CreateFrame("Button",nil,f)
    f.header=h
    h:SetPoint("TOPLEFT")
    h:SetPoint("TOPRIGHT")
    h:SetHeight(23)
    f.title=text(h,"LEFT",0,0)
    h:RegisterForDrag("LeftButton")
    h:RegisterForClicks("RightButtonUp")
    h:SetScript("OnEnter",function()
        GameTooltip:SetOwner(h,"ANCHOR_TOP")
        GameTooltip:SetText(preview and "Drag to move. Right-click to close." or
            L.options.roster.locked and "Right-click to unlock both panels." or "Drag outside combat. Right-click to lock both panels.")
        GameTooltip:Show()
    end)
    h:SetScript("OnLeave",function() GameTooltip:Hide() end)
    L.watchScript(h,"OnClick","BGE",function()
        if InCombatLockdown() then return end
        GameTooltip:Hide()
        if preview then L.updateRoster(false) L.refresh()
        else L.options.roster.locked=not L.options.roster.locked end
    end)
    h:SetScript("OnDragStart",function()
        if not InCombatLockdown() and (preview or not L.options.roster.locked) then
            GameTooltip:Hide()
            f.moving=true f:StartMoving()
        end
    end)
    h:SetScript("OnDragStop",function()
        if not f.moving or InCombatLockdown() then return end
        f:StopMovingOrSizing()
        f.moving=nil
        local o=L.options.roster
        local x,y=f:GetCenter(),f:GetTop()
        if x and y then
            o[side.."X"]=math.max(0,math.min(1,x*f:GetScale()/UIParent:GetWidth()))
            o[side.."Y"]=math.max(0,math.min(1,y*f:GetScale()/UIParent:GetHeight()))
        end
    end)
    return f
end
local function strip(bar,r,g,b)
    local s=CreateFrame("StatusBar",nil,bar)
    s:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
    s:SetStatusBarColor(r,g,b,.95)
    s:SetHeight(2)
    s:SetPoint("TOPLEFT")
    s:SetPoint("TOPRIGHT")
    s:Hide()
    return s
end
local function shieldBar(bar)
    -- Clip only the absorb fill. The spec and objective icons extend outside HP.
    local clip=CreateFrame("Frame",nil,bar)
    clip:SetAllPoints(bar)
    clip:SetClipsChildren(true)
    local s=CreateFrame("StatusBar",nil,clip)
    s:SetStatusBarTexture("Interface\\RaidFrame\\Shield-Fill")
    s:SetStatusBarColor(.46,.89,1,.95)
    local edge=bar:GetStatusBarTexture()
    s:SetPoint("LEFT",edge,"RIGHT",0,0)
    local pattern=s:CreateTexture(nil,"OVERLAY")
    pattern:SetTexture("Interface\\RaidFrame\\Shield-Overlay","REPEAT","REPEAT")
    pattern:SetHorizTile(true)
    pattern:SetVertTile(true)
    pattern:SetAllPoints(s:GetStatusBarTexture())
    s.glow=s:CreateTexture(nil,"OVERLAY",nil,1)
    s.glow:SetTexture("Interface\\RaidFrame\\Shield-Overshield")
    s.glow:SetBlendMode("ADD")
    s.glow:SetPoint("TOPRIGHT",bar,"TOPRIGHT",7,0)
    s.glow:SetPoint("BOTTOMRIGHT",bar,"BOTTOMRIGHT",7,0)
    s.glow:SetWidth(16)
    s.glow:SetAlpha(0)
    s:Hide()
    return s
end
local function newRow(f)
    local b=CreateFrame("Button",nil,f,"SecureActionButtonTemplate")
    b:RegisterForClicks("AnyUp","AnyDown")
    b:SetAttribute("type1","macro")
    b:SetAttribute("useOnKeyDown",false)
    shade(b,.02,.035,.055,.63)
    local bar=CreateFrame("StatusBar",nil,b)
    b.bar=bar
    b.colors,b.squares,b.attackers={},{},{}
    b.count,b.drawn=0,0
    b.indicators=CreateFrame("Frame",nil,b)
    b.indicators:SetAllPoints(bar)
    b.indicators:SetFrameLevel(bar:GetFrameLevel()+3)
    b.indicators:EnableMouse(false)
    bar:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
    b.shields=shieldBar(bar)
    b.heals=strip(bar,.2,1,.5)
    b.heals:SetFrameLevel(bar:GetFrameLevel()+3)
    b.objective=b.indicators:CreateTexture(nil,"OVERLAY")
    b.objective:Hide()
    b.stacks=b.indicators:CreateFontString(nil,"OVERLAY")
    b.stacks:SetPoint("BOTTOMRIGHT",b.objective,"BOTTOMRIGHT",-1,1)
    b.stacks:SetFont(STANDARD_TEXT_FONT,15,"OUTLINE")
    b.bonus=b.indicators:CreateFontString(nil,"OVERLAY")
    b.bonus:SetPoint("TOP",b.objective,"TOP",0,0)
    b.bonus:SetTextColor(1,.84,.64)
    b.unknown=bar:CreateTexture(nil,"BACKGROUND")
    b.unknown:SetAllPoints()
    b.icon=bar:CreateTexture(nil,"ARTWORK")
    b.number=text(b.indicators,"RIGHT",0,0)
    b.corner=CreateFrame("Frame",nil,b.indicators)
    b.number:SetTextColor(1,.84,.35)
    b.level=text(b.indicators,"LEFT",0,0)
    b.level:SetFont(STANDARD_TEXT_FONT,10,"OUTLINE")
    b.fight=b.indicators:CreateTexture(nil,"OVERLAY")
    b.fight:SetTexture("Interface\\Icons\\Ability_DualWield")
    b.fight:SetSize(12,12)
    b.raidMark=b.indicators:CreateTexture(nil,"OVERLAY")
    b.raidMark:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcons")
    b.raidMark:SetSize(14,14)
    b.cast=CreateFrame("StatusBar",nil,bar)
    b.cast:SetFrameLevel(bar:GetFrameLevel()+4)
    b.cast:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
    b.cast:SetStatusBarColor(1,.72,.18,1)
    b.cast:SetPoint("BOTTOMLEFT")
    b.cast:SetPoint("BOTTOMRIGHT")
    b.cast:SetHeight(4)
    shade(b.cast,.05,.04,.02,.92)
    b.castIcon=b.cast:CreateTexture(nil,"OVERLAY")
    b.castIcon:SetSize(16,16)
    b.power=CreateFrame("StatusBar",nil,bar)
    b.power:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
    b.power:SetPoint("BOTTOMLEFT")
    b.power:SetPoint("BOTTOMRIGHT")
    b.power:SetHeight(4)
    shade(b.power,.02,.02,.04,.7)
    b.power:SetFrameLevel(bar:GetFrameLevel()+3)
    local labels=CreateFrame("Frame",nil,bar)
    labels:SetAllPoints(bar)
    labels:SetFrameLevel(bar:GetFrameLevel()+3)
    b.role=labels:CreateTexture(nil,"OVERLAY")
    b.role:SetPoint("LEFT",4,0)
    b.role:SetSize(13,13)
    b.name=text(labels,"LEFT",0,0)
    b.spec=text(labels,"LEFT",0,0)
    b.spec:SetTextColor(.93,.97,1)
    b.state=text(labels,"RIGHT",-6,0)
    b.mark=labels:CreateTexture(nil,"OVERLAY")
    b.mark:SetPoint("TOPLEFT")
    b.mark:SetPoint("BOTTOMLEFT")
    b.mark:SetWidth(3)
    b.mark:SetColorTexture(1,.86,.18,1)
    b:SetHighlightTexture("Interface\\Buttons\\WHITE8X8","ADD")
    local glow=b:GetHighlightTexture()
    if glow then glow:SetVertexColor(1,1,1,.17) end
    return b
end
-- Reuse the two texture layers of each marker. Keep them outside the
-- health bar's alpha so a faded health estimate never dims a live target.
local function drawSquares(b)
    local opts=L.options.roster
    local n=opts.squares and b.count or 0
    b.number:SetText(opts.counts and b.count>0 and tostring(b.count) or "")
    local width=b.bar:GetWidth()-8
    local step=math.min(9,math.floor(width/math.max(1,n)))
    for i=1,n do
        local s=b.squares[i]
        if not s then
            s=b.indicators:CreateTexture(nil,"OVERLAY",nil,6)
            s.fill=b.indicators:CreateTexture(nil,"OVERLAY",nil,7)
            s:SetColorTexture(.015,.02,.03,1)
            b.squares[i]=s
        end
        if s.step~=step or s.total~=n or s.width~=width then
            s.step,s.total,s.width=step,n,width
            s:ClearAllPoints()
            s:SetPoint("TOP",b.bar,"TOP",(i-(n+1)/2)*step,3)
            s:SetSize(step,math.min(step,8)*1.4)
            s.fill:ClearAllPoints()
            s.fill:SetPoint("TOP",s,"TOP",0,-1)
            s.fill:SetSize(math.max(1,step-1),math.min(step-1,6)*1.4)
        end
        local c=b.colors[i]
        if s.color~=c then s.fill:SetColorTexture(c.r,c.g,c.b,1) s.color=c end
        if i>b.drawn then s:Show() s.fill:Show() end
    end
    for i=n+1,b.drawn do
        b.squares[i]:Hide()
        b.squares[i].fill:Hide()
    end
    b.drawn=n
    b.hadCount=b.count>0
end
local ccEvents={"UNIT_AURA","LOSS_OF_CONTROL_ADDED","LOSS_OF_CONTROL_UPDATE"}
local auraUpdates={}
local function stopCountdown(box)
    box:SetScript("OnUpdate",nil)
    box.durationObject,box.expires,box.demoPeriod=nil,nil,nil
    box.overlay:Hide()
end
local function tickCountdown(box,elapsed)
    box.elapsed=box.elapsed+elapsed
    if box.elapsed<.05 then return end
    box.elapsed=0
    local remaining
    if box.demoPeriod then
        remaining=box.demoPeriod-(GetTime and GetTime() or 0)%box.demoPeriod
    elseif box.durationObject and box.durationObject.GetRemainingDuration then
        local ok,value=pcall(box.durationObject.GetRemainingDuration,box.durationObject)
        if ok then
            remaining=read(value)
            -- Let the native font widget format restricted seconds when allowed.
            if remaining==nil and issecretvalue and issecretvalue(value)
                and pcall(box.seconds.SetFormattedText,box.seconds,"%.1f",value) then return end
        end
    end
    if not remaining and box.expires then remaining=box.expires-GetTime() end
    if type(remaining)~="number" then
        stopCountdown(box)
        box.cd:SetHideCountdownNumbers(false)
        return
    end
    if remaining<=0 then
        stopCountdown(box)
        box:Hide()
        return
    end
    local tenths=math.max(1,math.ceil(remaining*10-1e-6))
    if tenths~=box.lastTenths then
        box.lastTenths=tenths
        box.seconds:SetTextColor(1,tenths<=10 and .54 or 1,tenths<=10 and .42 or 1)
        box.seconds:SetText(tenths>=100 and tostring(math.ceil(tenths/10)) or string.format("%.1f",tenths/10))
    end
end
local function startCountdown(box,timer,expires,duration,demoPeriod)
    stopCountdown(box)
    local timed=timer and box.cd.SetCooldownFromDurationObject and pcall(box.cd.SetCooldownFromDurationObject,box.cd,timer)
    if not timed then
        if expires and duration and duration>0 then box.cd:SetCooldown(expires-duration,duration)
        else box.cd:Clear() end
    end
    box:Show()
    if timer or (expires and expires>0) or demoPeriod then
        box.durationObject,box.expires,box.demoPeriod=timer,expires,demoPeriod
        box.lastTenths,box.elapsed=nil,0
        box.seconds:SetTextColor(1,1,1)
        box.cd:SetHideCountdownNumbers(true)
        box.overlay:Show()
        L.watchScript(box,"OnUpdate","BGE",tickCountdown)
        tickCountdown(box,.05)
    end
end
local function badge(b,index)
    local box=CreateFrame("Frame",nil,b)
    box:EnableMouse(false)
    box.icon=box:CreateTexture(nil,"ARTWORK")
    box.icon:SetAllPoints()
    box.icon:SetTexCoord(.07,.93,.07,.93)
    box.edge=box:CreateTexture(nil,"BACKGROUND")
    box.edge:SetPoint("TOPLEFT",-1,1)
    box.edge:SetPoint("BOTTOMRIGHT",1,-1)
    box.cd=CreateFrame("Cooldown",nil,box,"CooldownFrameTemplate")
    box.cd:SetAllPoints()
    box.cd:EnableMouse(false)
    box.cd:SetDrawEdge(false)
    box.cd.noCooldownCount=true
    box.overlay=CreateFrame("Frame",nil,box)
    box.overlay:SetAllPoints()
    box.overlay:SetFrameLevel(box.cd:GetFrameLevel()+1)
    box.overlay:EnableMouse(false)
    box.seconds=box.overlay:CreateFontString(nil,"OVERLAY")
    box.seconds:SetPoint("CENTER")
    box.seconds:SetTextColor(1,1,1)
    box.seconds:SetShadowColor(0,0,0,1)
    box.seconds:SetShadowOffset(1,-1)
    box.overlay:Hide()
    box.edge:SetColorTexture(.38,.79,1,1)
    box.cd:SetScript("OnCooldownDone",function()
        stopCountdown(box)
        box:Hide()
    end)
    box:Hide()
    b.badges[index]=box
    return box
end
local function clearCC(b,keep)
    for i=keep+1,#b.badges do
        local box=b.badges[i]
        if box:IsShown() then stopCountdown(box) box.cd:Clear() box:Hide() end
    end
end
local function positionBadges(b,side,o)
    b.badges=b.badges or {}
    clearCC(b,0)
    b.ccUnit=nil
    if not o.cc then return end
    local enemy=side=="enemy"
    local size=o.height
    local point=enemy and "RIGHT" or "LEFT"
    local edge=enemy and "LEFT" or "RIGHT"
    for i=1,3 do
        local box=b.badges[i] or badge(b,i)
        local offset=3+(i-1)*(size+2)
        box:ClearAllPoints()
        box:SetSize(size,size)
        box.seconds:SetFont(STANDARD_TEXT_FONT,math.floor(size*.49),"OUTLINE")
        box:SetPoint(point,b,edge,enemy and -offset or offset,0)
    end
end
-- Compare only readable values from this scan. Never equate two unknown effects.
local function addCC(b,n,id,spell,icon,source,timer,expires,duration)
    local texture=read(icon)
    local deadline=expires
    if timer and timer.GetRemainingDuration then
        local left=query(timer.GetRemainingDuration,timer)
        if type(left)=="number" then
            if left<=0 then return n end
            deadline=GetTime()+left
        end
    end
    if deadline and deadline>0 and deadline<=GetTime() then return n end
    for i=1,n do
        local prev=b.badges[i]
        if id and id==prev.auraID then return n end
        local same=spell and prev.spellID and spell==prev.spellID
        if not spell or not prev.spellID then same=texture and texture==prev.ccTexture end
        if same and deadline and deadline>0 and prev.deadline and math.abs(deadline-prev.deadline)<.05
            and (not duration or not prev.ccDuration or math.abs(duration-prev.ccDuration)<.05)
            and (not source or not prev.ccSource or source==prev.ccSource) then
            return n
        end
    end
    local box=b.badges[n+1]
    box.auraID,box.spellID,box.ccTexture=id,spell,texture
    box.deadline,box.ccDuration,box.ccSource=deadline,duration,source
    box.icon:SetTexture(icon)
    startCountdown(box,timer,expires,duration)
    return n+1
end
-- Bound lookups even if a feed repeats entries. Fill three distinct slots.
local function updateCC(b,unit)
    local aura,loc=C_UnitAuras,C_LossOfControl
    local n=0
    if aura and aura.GetAuraDataByIndex then
        for i=1,12 do
            local data=query(aura.GetAuraDataByIndex,unit,i,"HARMFUL|CROWD_CONTROL")
            if type(data)~="table" then break end
            local timer
            if aura.GetAuraDuration then timer=query(aura.GetAuraDuration,unit,data.auraInstanceID) end
            n=addCC(b,n,read(data.auraInstanceID),read(data.spellId),data.icon,read(data.sourceUnit),
                timer,read(data.expirationTime),read(data.duration))
            if n==3 then break end
        end
    end
    -- The loss-of-control feed can cover units whose aura list is unavailable.
    -- Only use one feed per row to avoid displaying the same effect twice.
    if n==0 and loc and loc.GetActiveLossOfControlDataByUnit and loc.GetActiveLossOfControlDataCountByUnit then
        local count=query(loc.GetActiveLossOfControlDataCountByUnit,unit)
        if type(count)=="number" then
            for i=1,math.min(12,count) do
                local data=query(loc.GetActiveLossOfControlDataByUnit,unit,i)
                if type(data)~="table" then break end
                local timer=loc.GetActiveLossOfControlDuration and query(loc.GetActiveLossOfControlDuration,unit,i)
                local start,duration=read(data.startTime),read(data.duration)
                n=addCC(b,n,nil,read(data.spellID),data.iconTexture,nil,timer,start and duration and start+duration,duration)
                if n==3 then break end
            end
        end
    end
    clearCC(b,n)
    return n
end
local resolve
local function refreshCC(b,unit)
    if not b.badges or not b.badges[1] then return end
    if not unit then
        if b.ccUnit then clearCC(b,0) end
    else
        local ok,n=pcall(updateCC,b,unit)
        if not ok or n==0 then
            -- Target and nameplate tokens can expose different aura feeds.
            -- Re-check the owner before consulting a cached alternate token.
            local other=unit==b.auraSource and b.source or b.auraSource
            if other and other~=unit and resolve(other)==b then
                ok=pcall(updateCC,b,other)
            end
            if not ok then clearCC(b,0) end
        end
    end
    b.ccUnit=unit
end
local function caption(b,p)
    if not L.options.roster.spec then b.spec:SetText("") return end
    if p.displayOnly and pcall(b.spec.SetText,b.spec,p.caption) then return end
    b.spec:SetText(p.spec or "")
end
local function fitLabel(label,size,width,restricted)
    label:SetWidth(width)
    label:SetFont(STANDARD_TEXT_FONT,size,"OUTLINE")
    label:SetShadowOffset(1,-1)
    label:SetShadowColor(0,0,0,.85)
    if not restricted and label.GetUnboundedStringWidth then
        local measured=read(label:GetUnboundedStringWidth())
        if measured and measured>width then
            label:SetFont(STANDARD_TEXT_FONT,math.max(9,math.floor(size*width/measured)),"OUTLINE")
        end
    end
end
local function rowLabels(b,p,o)
    b.needsSpec=nil
    if o.icons then
        local texture=L.specTexture(p,true)
        if p.spec and p.key then enemyIcons[p.key]=nil end
        if not texture and p.class and not p.spec then b.needsSpec=true end
        local uv=CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[p.class]
        if texture or not uv then
            b.icon:SetTexture(texture or 134400)
            b.icon:SetTexCoord(.06,.94,.06,.94)
        else
            b.icon:SetTexture("Interface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES")
            b.icon:SetTexCoord(unpack(uv))
        end
    end
    b.icon:SetShown(o.icons)
    local role=o.roles and p.role
    local x=role and 22 or 7
    if role then L.roleTexture(b.role,p.role) b.role:Show() else b.role:Hide() end
    local spec=o.spec and (p.spec or p.displayOnly)
    local height=o.height-(o.power and 4 or 0)
    local small=height<26
    local shift=o.power and 2 or 0
    local gap=small and 5 or height<32 and 6 or 7
    local available=o.width-(o.icons and o.height or 0)-x
    local compact=available<124
    local width=available-(o.health and (compact and 42 or 56) or 6)
    b.state:ClearAllPoints()
    b.state:SetPoint("RIGHT",b.bar,"RIGHT",-6,shift)
    b.state:SetFont(STANDARD_TEXT_FONT,compact and 10 or small and 11 or 14,"OUTLINE")
    b.state:SetWidth(compact and 34 or 46)
    b.state:SetShown(o.health)
    b.name:ClearAllPoints()
    b.name:SetPoint("LEFT",b.bar,"LEFT",x,shift+(spec and gap or 0))
    b.name:SetText(p.name:match("^[^-]+"))
    fitLabel(b.name,small and 10 or height<32 and 12 or 13,width)
    b.spec:ClearAllPoints()
    b.spec:SetPoint("LEFT",b.bar,"LEFT",x,shift-gap)
    caption(b,p)
    fitLabel(b.spec,small and 9 or height<32 and 10 or 11,width,p.displayOnly)
end
local function classTint(b,p)
    local c=RAID_CLASS_COLORS[p.class] or {r=.48,g=.6,b=.75}
    local strength=L.options.roster.classOpacity/100
    b.bar:SetStatusBarColor(c.r,c.g,c.b,strength)
    b.unknown:SetColorTexture(c.r,c.g,c.b,strength*35/78)
end
local function castUpdate(b,unit)
    local channel=false
    local name,_,icon=UnitCastingInfo(unit)
    if not (issecretvalue and issecretvalue(name)) and name==nil then
        channel=true
        name,_,icon=UnitChannelInfo(unit)
        if not (issecretvalue and issecretvalue(name)) and name==nil then return end
    end
    local duration=(channel and UnitChannelDuration or UnitCastingDuration)(unit)
    if not duration then return end
    local direction=Enum.StatusBarTimerDirection
    b.cast:SetTimerDuration(duration,Enum.StatusBarInterpolation.Immediate,
        channel and direction.RemainingTime or direction.ElapsedTime)
    b.castIcon:SetTexture(icon)
    return true
end
local maxLevel=GetMaxPlayerLevel and query(GetMaxPlayerLevel)
if type(maxLevel)~="number" or maxLevel<=0 then maxLevel=90 end
local function extraInfo(b,unit,o,demo)
    local level,mark,fight
    if demo then
        if o.levels then level=maxLevel end
        if o.raidMarks and demo==1 then mark=8 end
        fight=o.combat and demo<=3
    elseif unit then
        if o.levels and UnitLevel then level=query(UnitLevel,unit) end
        if o.raidMarks and GetRaidTargetIndex then mark=query(GetRaidTargetIndex,unit) end
        if o.combat and UnitAffectingCombat then fight=query(UnitAffectingCombat,unit) end
    end
    b.level:SetText(type(level)=="number" and level>0 and level<maxLevel and tostring(level) or "")
    b.fight:SetShown(fight==true)
    if mark and SetRaidTargetIconTexture then SetRaidTargetIconTexture(b.raidMark,mark) b.raidMark:Show()
    else b.raidMark:Hide() end
    if o.casts and demo==3 then
        b.cast:SetMinMaxValues(0,100)
        b.cast:SetValue(63)
        b.castIcon:SetTexture(135812)
        b.cast:Show()
    elseif o.casts and unit and UnitCastingInfo and UnitCastingDuration then
        local ok,active=pcall(castUpdate,b,unit)
        b.cast:SetShown(ok and active==true)
    else b.cast:Hide() end
end
local function layout(side,data,o)
    local f=panels[side] or panel(side)
    if not preview and f:IsShown() and f.n==#data then
        local changed=false
        for i,p in ipairs(data) do
            local old=f.rows[i] and f.rows[i].player
            if not old or old.unit~=p.unit or old.team~=p.team or old.name~=p.name or old.id~=p.id or old.spec~=p.spec or old.role~=p.role or old.class~=p.class or old.displayOnly~=p.displayOnly then changed=true break end
            if p.displayOnly then caption(f.rows[i],p) end
        end
        if not changed then return end
    end
    f.n=#data
    local n=math.min(#data,40)
    local step=o.height+o.rowGap
    local height=24+n*step
    f:SetFrameStrata(preview and "FULLSCREEN_DIALOG" or "MEDIUM")
    f:SetSize(o.width,height)
    f:SetScale(math.min(1,UIParent:GetHeight()*.94/height))
    if not f.moving then
        f:ClearAllPoints()
        f:SetPoint("TOP",UIParent,"BOTTOMLEFT",UIParent:GetWidth()*o[side.."X"]/f:GetScale(),
            UIParent:GetHeight()*o[side.."Y"]/f:GetScale())
    end
    f:SetAlpha(o.opacity/100)
    f.header:EnableMouse(true)
    local team=data[1] and data[1].team
    local title=team==0 and "Horde" or team==1 and "Alliance" or side=="enemy" and "Enemies" or "Allies"
    if preview then title=side=="enemy" and "Horde" or "Alliance" end
    local inset=o.icons and o.height or 0
    local offset=side=="enemy" and inset or 0
    f.title:ClearAllPoints()
    local compact=o.width<210
    f.title:SetPoint("LEFT",f.header,"LEFT",0,0)
    f.title:SetWidth(o.width-4)
    f.title:SetFont(STANDARD_TEXT_FONT,preview and o.width<240 and 11 or 13,"OUTLINE")
    if not preview and team~=0 and team~=1 then
        if n==1 then title=side=="enemy" and "Enemy" or "Ally" end
    elseif not compact then
        title=title..(n==1 and " Player" or " Players")
    end
    f.title:SetText(n.." "..title..(preview and not compact and "  ·  Demo" or ""))
    for i=1,n do
        local p=data[i]
        local b=f.rows[i] or newRow(f)
        f.rows[i]=b
        b.enemy=side=="enemy"
        b.player=p
        b.faded,b.empty=nil,nil
        positionBadges(b,side,o)
        if preview and o.cc and i<=2 then
            local box=b.badges[1]
            box.icon:SetTexture(i==1 and 135963 or 136183)
            startCountdown(box,nil,nil,nil,i==1 and 5 or 7)
        end
        b:SetSize(o.width,o.height)
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT",f,"TOPLEFT",0,-24-(i-1)*step)
        b:SetAttribute("type1",p.unit and "target" or "macro")
        b:SetAttribute("unit",p.unit)
        b:SetAttribute("macrotext1",(preview or p.unit) and "" or "/targetexact "..p.name)
        b:EnableMouse(not preview)
        b.bar:ClearAllPoints()
        b.bar:SetPoint("TOPLEFT",b,"TOPLEFT",offset,0)
        b.bar:SetSize(o.width-inset,o.height)
        b.shields:SetSize(o.width-inset,o.height)
        classTint(b,p)
        b.unknown:Hide()
        b.icon:ClearAllPoints()
        b.icon:SetPoint(side=="enemy" and "LEFT" or "RIGHT",b,side=="enemy" and "LEFT" or "RIGHT",0,0)
        b.icon:SetSize(o.height,o.height)
        b.corner:ClearAllPoints()
        b.corner:SetSize(math.max(o.height,36),o.height)
        local outer=side=="enemy" and "RIGHT" or "LEFT"
        b.corner:SetPoint(side=="enemy" and "LEFT" or "RIGHT",b,outer,side=="enemy" and 2 or -2,0)
        local anchor=o.icons and o.height>=36 and b.icon or b.corner
        local function attach(widget,corner,dx,dy)
            widget:ClearAllPoints()
            widget:SetPoint(corner,anchor,corner,dx,dy)
        end
        attach(b.level,"BOTTOMLEFT",1,1)
        attach(b.number,"BOTTOMRIGHT",-1,1)
        attach(b.raidMark,"TOPLEFT",0,0)
        attach(b.fight,"TOPRIGHT",0,0)
        b.castIcon:ClearAllPoints()
        b.castIcon:SetPoint("CENTER",anchor,"CENTER",0,0)
        extraInfo(b,nil,o,preview and i)
        rowLabels(b,p,o)
        b.far=nil
        b.heals:Hide()
        b.shields:Hide()
        b.objective:Hide()
        b.objective:ClearAllPoints()
        local edge=side=="enemy" and "RIGHT" or "LEFT"
        b.objective:SetPoint(edge=="RIGHT" and "LEFT" or "RIGHT",anchor==b.corner and b.corner or b,edge,edge=="RIGHT" and 3 or -3,0)
        b.objective:SetSize(o.height,o.height)
        b.bonus:SetFont(STANDARD_TEXT_FONT,math.min(13,math.floor(o.height*.34)),"OUTLINE")
        b.stacks:SetText("")
        b.bonus:SetText("")
        if preview and o.objectives and i==1 then
            b.objective:SetTexture((C_Spell and query(C_Spell.GetSpellTexture,side=="enemy" and 156621 or 156618)) or 132486)
            b.objective:Show()
            b.stacks:SetText("4")
            b.bonus:SetText("+40%")
        end
        if preview and o.health and o.prediction and (i==2 or i==4) then
            if i==2 then b.heals:SetMinMaxValues(0,100) b.heals:SetValue(27) b.heals:Show() end
            b.shields:SetMinMaxValues(0,100)
            b.shields:SetValue(18)
            b.shields.glow:SetAlpha(i==2 and 1 or 0)
            b.shields:Show()
        end
        b.rangeUnit=nil
        b.bar:SetMinMaxValues(0,100)
        b.bar:SetValue(not o.health and 100 or preview and 100-i*6 or 0)
        b.count=0
        if preview and (o.squares or o.counts) and i<=3 then
            for j=1,4-i do
                local color=RAID_CLASS_COLORS[data[j].class]
                if color then b.count=b.count+1 b.colors[b.count]=color end
            end
        end
        drawSquares(b)
        local example=o.hpMode=="Percent" and (100-i*6).."%" or o.hpMode=="Missing" and ("-%dK"):format(i*84) or ("%.1fM"):format(1.4-i*.06)
        b.state:SetText(preview and o.health and example or "")
        b.power.lastLimit,b.power.lastAmount=nil,nil
        b.power:SetMinMaxValues(0,100)
        b.power:SetStatusBarColor(.15,.38,1)
        b.power:SetValue(preview and 100-i*4 or 0)
        b.power:SetShown(preview and o.power)
        b.baseAlpha=preview and side=="enemy" and i>3 and .4 or 1
        tintRow(b)
        b.mark:SetShown(preview and i==3)
        b:Show()
    end
    for i=n+1,#f.rows do
        local b=f.rows[i]
        if b.player then
            b:Hide()
            b:SetAttribute("macrotext1","")
            b.player=nil
        end
    end
    f:Show()
end
-- Resolve each token again at the time of the read. A nameplate can be
-- reassigned between two health events, even before the next roster scan.
local byID,byName,extraPlates={},{},{}
local function plateToken(plate)
    if plate.IsForbidden and plate:IsForbidden() then return end
    if plate.GetUnit then return plate:GetUnit() end
    return plate.namePlateUnitToken
end
local function seedPlates()
    if not C_NamePlate or not C_NamePlate.GetNamePlates then return end
    local visible=query(C_NamePlate.GetNamePlates)
    if type(visible)~="table" then return end
    for _,plate in ipairs(visible) do
        local unit=query(plateToken,plate)
        if type(unit)=="string" and (tonumber(unit:match("^nameplate(%d+)$")) or 0)>40 then
            extraPlates[unit]=true
        end
    end
end
resolve=function(unit)
    if not query(UnitExists,unit) or (UnitIsPlayer and query(UnitIsPlayer,unit)==false) then return end
    local id=query(UnitGUID,unit)
    local row=byID[id]
    if row then return row end
    row=byName[identity(unit)]
    if row and not (id and row.player.id) then return row end
end
local function missing(value)
    if issecretvalue and issecretvalue(value) then return false end
    return value==nil
end
local function power(bar,unit)
    local max,value=UnitPowerMax(unit),UnitPower(unit)
    if missing(max) or missing(value) then return false end
    local limit,amount=read(max),read(value)
    if limit==0 then return false end
    local _,token=UnitPowerType(unit)
    local color=PowerBarColor and PowerBarColor[read(token)]
    if color then bar:SetStatusBarColor(color.r,color.g,color.b) else bar:SetStatusBarColor(.15,.38,1) end
    -- Only compare public numbers. A range change may clamp the previous value.
    local changed=limit==nil or bar.lastLimit~=limit
    if changed then bar:SetMinMaxValues(0,max) end
    if changed or amount==nil or bar.lastAmount~=amount then bar:SetValue(value) end
    bar.lastLimit,bar.lastAmount=limit,amount
    return true
end
-- Match-local only. Retain raw values for native widget setters, including
-- values that cannot be compared or formatted by addon code.
local deaths={}
local function matchingHistory(p)
    local h=healthHistory[p.key]
    if not h then return end
    if h.team~=p.team or (h.id and p.id and h.id~=p.id) or (h.class and p.class and h.class~=p.class) then
        healthHistory[p.key]=nil
        return
    end
    h.id,h.class=p.id or h.id,p.class or h.class
    return h
end
local function remember(b,value,maximum,percent,zero,display)
    local p=b.player
    b.faded,b.empty=nil,nil
    if zero then healthHistory[p.key]=nil return end
    deaths[p.key]=nil
    local h=matchingHistory(p) or {id=p.id,team=p.team,class=p.class}
    h.value,h.maximum,h.percent=value,maximum,percent
    h.display,h.mode=display,L.options.roster.hpMode
    healthHistory[p.key]=h
end
local function setHPText(b,hp,percent,max,unit,snapshot)
    if not b.state:IsShown() then return end
    local mode=L.options.roster.hpMode
    if not percent and mode=="Percent" then
        if read(hp) and read(max) and max>0 then hp,percent=hp*100/max,true
        else
            local value=snapshot
            if unit and UnitHealthPercent and CurveConstants then
                value=UnitHealthPercent(unit,true,CurveConstants.ScaleTo100)
            end
            if missing(value) then b.state:SetText("—") return end
            b.state:SetFormattedText("%.0f%%",value)
            return value
        end
    elseif not percent and mode=="Missing" then
        if read(max) and read(hp) then hp=math.max(0,max-hp)
        elseif unit and UnitHealthMissing then hp=UnitHealthMissing(unit)
        else hp=snapshot end
        if missing(hp) then b.state:SetText("—") return end
        b.state:SetFormattedText("-%s",AbbreviateNumbers(hp))
        return hp
    end
    if percent then b.state:SetFormattedText("%.0f%%",hp) return end
    local ok,value=pcall(AbbreviateNumbers,hp)
    if ok then b.state:SetText(value) else b.state:SetText(hp) end
end
local function restoreHP(b,h)
    b.bar:SetMinMaxValues(0,h.maximum)
    b.bar:SetValue(h.value)
    local display
    if h.mode==L.options.roster.hpMode then display=h.display end
    setHPText(b,h.value,h.percent,h.maximum,nil,display)
end
local function prediction(s,fn,unit,max)
    if fn then
        local ok,value=pcall(fn,unit)
        if ok and not missing(value) then
            s:SetMinMaxValues(0,max)
            s:SetValue(value)
            s:Show()
            return
        end
    end
    s:Hide()
end
local function absorb(s,unit,max,hp)
    local amount
    if UnitGetTotalAbsorbs then
        local ok,value=pcall(UnitGetTotalAbsorbs,unit)
        if ok then amount=value end
    end
    local overflow
    if not missing(amount) and read(amount) and read(max) and read(hp) then
        if amount<=0 then s:Hide() return end
        overflow=amount>max-hp
    elseif UnitGetDetailedHealPrediction and CreateUnitHealPredictionCalculator then
        -- Native calculation keeps restricted combat values inside WoW widgets.
        s.calc=s.calc or CreateUnitHealPredictionCalculator()
        UnitGetDetailedHealPrediction(unit,"player",s.calc)
        amount,overflow=s.calc:GetDamageAbsorbs()
    end
    if missing(amount) then s:Hide() return end
    s:SetMinMaxValues(0,max)
    s:SetValue(amount)
    if s.glow.SetAlphaFromBoolean and not missing(overflow) then
        s.glow:SetAlphaFromBoolean(overflow,1,0)
    else
        s.glow:SetAlpha(read(overflow) and 1 or 0)
    end
    s:Show()
end
local function predict(b,unit,max,hp)
    if not L.options.roster.prediction then return end
    if not pcall(prediction,b.heals,UnitGetIncomingHeals,unit,max) then b.heals:Hide() end
    if not pcall(absorb,b.shields,unit,max,hp) then b.shields:Hide() end
end
local function confirmDeath(b)
    b.heals:Hide()
    b.shields:Hide()
    b.state:SetText("Dead")
    if driver.zone~="pvp" or not L.options.roster.respawn then return end
    local p=b.player
    local old=deaths[p.key]
    if old and old.id==p.id and old.team==p.team then return end
    local special=driver.mode=="brawl" or driver.mode=="epic"
    local blitz=driver.mode=="blitz" and driver.instance~=2656
    deaths[p.key]={id=p.id,team=p.team,at=not special and (GetTime()+(blitz and 16 or 26)) or nil}
end
local function showRespawn(b)
    local p=b.player
    local d=deaths[p.key]
    if not d or d.id~=p.id or d.team~=p.team or not L.options.roster.respawn then return end
    local selfRow=b.healthUnit=="player" or b.source=="player" or (p.id and p.id==query(UnitGUID,"player"))
    local wave=selfRow and query(GetAreaSpiritHealerTime)
    local exact=type(wave)=="number" and wave>0 and wave<4294967295
    if not exact and not d.at then return end
    if exact then d.at=GetTime()+wave end
    local remaining=math.ceil(exact and wave or d.at-GetTime())
    b.empty=nil
    b.unknown:Hide()
    b.heals:Hide()
    b.shields:Hide()
    if remaining>0 then
        b.bar:SetValue(0)
        b.state:SetText((exact and "" or "~")..remaining.."s")
    elseif not b.healthUnit and b.source and query(UnitIsDeadOrGhost,b.source) then
        -- This timer began with confirmed zero HP. If HP has since become
        -- unavailable, a continuing death flag still rules out predicting full HP.
        b.bar:SetValue(0)
        b.state:SetText("—")
        b.unknown:Show()
    elseif not b.healthUnit then
        -- A timed estimate never enters the live HP history.
        b.bar:SetMinMaxValues(0,100)
        b.bar:SetValue(100)
        b.state:SetText("~100%")
        b.baseAlpha=.46
        tintRow(b)
    end
end
local function readHealth(b,unit,deferZero)
    local bar=b.bar
    local hp=UnitHealth(unit,true)
    local max=UnitHealthMax(unit)
    if missing(hp) or missing(max) then return false end
    -- Validate only public numbers. Restricted readings pass directly to
    -- native widgets and must never be compared or used in arithmetic.
    local current,limit=read(hp),read(max)
    if limit~=nil and not (type(limit)=="number" and limit>0 and limit<math.huge) then return false end
    if current~=nil and not (type(current)=="number" and current>=0 and current<math.huge
        and (not limit or current<=limit)) then return false end
    local zero=current==0
    if zero and unit~="target" and unit:sub(-6)=="target" then return false end
    if zero and deferZero then return "zero" end
    if zero and not query(UnitIsDeadOrGhost,unit) then return false end
    -- A new token, a changed maximum or UNIT_MAXHEALTH invalidates the range.
    if limit==nil or b.rangeUnit~=unit or b.limit~=limit then
        bar:SetMinMaxValues(0,max)
        b.rangeUnit,b.limit=unit,limit
    end
    bar:SetValue(hp)
    local display
    if zero then
        confirmDeath(b)
    else
        display=setHPText(b,hp,false,max,unit)
        predict(b,unit,max,hp)
    end
    remember(b,hp,max,false,zero,display)
    return true
end
local function percentHealth(b,unit,deferZero)
    local pct=UnitHealthPercent(unit,true,CurveConstants.ScaleTo100)
    if missing(pct) then return false end
    local value=read(pct)
    if value~=nil and not (type(value)=="number" and value>=0 and value<=100) then return false end
    local zero=value==0
    if zero and unit~="target" and unit:sub(-6)=="target" then return false end
    if zero and deferZero then return "zero" end
    if zero and not query(UnitIsDeadOrGhost,unit) then return false end
    b.rangeUnit=nil
    b.bar:SetMinMaxValues(0,100)
    b.bar:SetValue(pct)
    b.heals:Hide()
    b.shields:Hide()
    if zero then confirmDeath(b) else setHPText(b,pct,true) end
    remember(b,pct,100,true,zero)
    return true
end
local function updateHealth(b,unit,deferZero)
    local ok,live=pcall(readHealth,b,unit,deferZero)
    if not (ok and live) and UnitHealthPercent and CurveConstants and CurveConstants.ScaleTo100 then
        ok,live=pcall(percentHealth,b,unit,deferZero)
    end
    if ok and live=="zero" then return "zero" end
    if ok and live then
        b.baseAlpha=1
        b.healthUnit=unit
        b.unknown:Hide()
        tintRow(b)
        return true
    end
end
local function track(unit,expected)
    local b=resolve(unit)
    if not b or (expected and b~=expected) then return end
    b.source=b.source or unit
    if not b.auraSource and (unit:match("^raid%d+$") or unit:match("^party%d+$") or unit:match("^nameplate%d+$")) then
        b.auraSource=unit
    end
    if L.options.roster.health then
        b.sources=b.sources or {}
        b.sources[#b.sources+1]=unit
    end
    if L.options.roster.health and not b.healthUnit and updateHealth(b,unit,true)=="zero" then
        b.zeroUnit=b.zeroUnit or unit
    end
    return b
end
local function rangeFade(b,unit)
    if not unit or not L.options.roster.range or unit=="player" then return false end
    if UnitIsVisible and query(UnitIsVisible,unit)==false then return true end
    if not b.enemy and UnitInRange then
        local ok,near,checked=pcall(UnitInRange,unit)
        if ok and read(checked)==true and read(near)==false then return true end
    end
    if UnitDistanceSquared and not InCombatLockdown() then
        local ok,distance,checked=pcall(UnitDistanceSquared,unit)
        if ok and read(checked)==true and type(read(distance))=="number" then return distance>1600 end
    end
    return false
end
local marked={}
local function markTarget(unit,dest,group,changed)
    if not dest and not changed then return end
    local src=resolve(unit)
    local key,class
    if src then
        if dest and src.player.team==dest.player.team then dest=nil end
        key,class=src.player.key,src.player.class
    elseif group and query(UnitExists,unit) then
        -- Ally frames can be disabled independently of the enemy panel.
        if dest and not dest.enemy then dest=nil end
        key=identity(unit) or query(UnitGUID,unit)
    end
    if not key then return end
    local old=marked[key]
    if old then
        if not changed or old==dest then return end
        for i=1,old.count do
            if old.attackers[i]==key then
                for j=i,old.count-1 do
                    old.attackers[j],old.colors[j]=old.attackers[j+1],old.colors[j+1]
                end
                old.count=old.count-1
                drawSquares(old)
                break
            end
        end
        marked[key]=nil
    end
    if not dest or dest.count>=40 or query(UnitIsConnected,unit)==false or query(UnitIsDeadOrGhost,unit) then return end
    if not class and UnitClass then
        local ok,_,token=pcall(UnitClass,unit)
        if ok then class=read(token) end
    end
    local color=RAID_CLASS_COLORS[class]
    if not color then return end
    marked[key]=dest
    dest.count=dest.count+1
    dest.attackers[dest.count]=key
    dest.colors[dest.count]=color
    if changed then drawSquares(dest) end
end
local function targetOf(unit,group,squares)
    local dest=track(unit.."target")
    if squares and dest then markTarget(unit,dest,group) end
end
local flags={156621,156618}
local objectiveSpells={
    [2106]=flags,[726]=flags,[489]=flags,
    [998]=L.orbSpells,
    [968]={34976,34976},[566]={34976,34976},[2656]={434339,434339}
}
local carriers={}
local function objectiveMessage(message)
    if driver.instance==998 then
        local index,owner=L.orbAnnouncement(message)
        if index then carriers[index]=owner end
        return
    end
    local action,slot,name=L.flagAnnouncement(message)
    if action=="reset" or action=="capture" then carriers={[1]=false,[2]=false}
    elseif slot then carriers[slot]=name or false end
end
local function showEffects(b,unit,spell)
    if not unit then return false end
    local stacks,bonus,id=L.carrierEffects(unit,spell)
    if bonus and b.bonus then b.bonus:SetText(bonus) end
    if stacks then b.stacks:SetText(stacks) return true end
    local display=C_UnitAuras and C_UnitAuras.GetAuraApplicationDisplayCount
    if id and display then
        local ok,value=pcall(display,unit,id,1)
        -- A restricted count can be displayed directly, never parsed or used in math.
        if ok and ((issecretvalue and issecretvalue(value)) or
            (type(read(value))=="string" and value~="")) then
            return pcall(b.stacks.SetText,b.stacks,value)
        end
    end
    return false
end
local carrierAliases={"player","target","focus"}
function L.showCarrierEffects(b,unit,spell)
    if showEffects(b,unit,spell) then return true end
    for _,alias in ipairs(carrierAliases) do
        if alias~=unit and query(UnitIsUnit,unit,alias) and showEffects(b,alias,spell) then return true end
    end
    return false
end
local function paintObjectives(spells)
    for i,spell in ipairs(spells) do
        local carrier=carriers[i]
        local unit="arena"..i
        local b=resolve(unit)
        if driver.instance==998 or spells==flags then
            carrier=L.orbOwner(carriers,i,b and b.player.key,b or query(UnitExists,unit))
            -- Never read the old occupant's auras for a new pickup.
            if carrier then b=nil end
        end
        if not b then unit=nil end
        if carrier==false then
            -- Suppress a lingering old token only until the slot clears.
            if not b and driver.instance~=998 and spells~=flags then carriers[i]=nil end
            b=nil
        end
        if not b and carrier then
            if carrier:find("-",1,true) then b=byName[L.fullName(carrier,home)]
            else
                for _,row in pairs(byName) do
                    if row.player.name:match("^[^-]+")==carrier then
                        if b then b=nil break end
                        b=row
                    end
                end
            end
        end
        if b and not deaths[b.player.key] then
            local texture=C_Spell and query(C_Spell.GetSpellTexture,spell)
            if texture then
                b.objective:SetTexture(texture)
                b.objective:Show()
                local source,alternate=b.source,b.auraSource
                local shown=showEffects(b,unit,spell)
                if not shown and source~=unit then shown=showEffects(b,source,spell) end
                if not shown and alternate and alternate~=source then shown=showEffects(b,alternate,spell) end
                if not shown and source~="focus" and resolve("focus")==b then showEffects(b,"focus",spell) end
            end
        end
    end
end
-- Reuse unit tokens across sweeps, but always resolve the current occupant.
local function tokens(prefix,count,suffix)
    local list={}
    for i=1,count do list[i]=prefix..i..(suffix or "") end
    return list
end
local raidUnits,partyUnits=tokens("raid",40),tokens("party",4)
local raidPets,partyPets=tokens("raidpet",40,"target"),tokens("partypet",4,"target")
local plates,arenaUnits=tokens("nameplate",40),tokens("arena",5)
local function paint()
    local opts=L.options.roster
    local now
    local squares=(opts.squares or opts.counts) and driver.zone=="pvp"
    local spells=opts.objectives and driver.zone=="pvp" and objectiveSpells[driver.instance]
    for k in pairs(marked) do marked[k]=nil end
    for k in pairs(byID) do byID[k]=nil end
    for k in pairs(byName) do byName[k]=nil end
    for _,f in pairs(panels) do
        if f:IsShown() then
            for _,b in ipairs(f.rows) do
                local p=b.player
                if p then
                    if spells and b.objective:IsShown() then
                        b.objective:Hide()
                        b.stacks:SetText("")
                        b.bonus:SetText("")
                    end
                    b.count,b.enemy=0,f==panels.enemy
                    b.source,b.healthUnit,b.zeroUnit,b.arenaSpecUnit,b.auraSource=nil,nil,nil,nil,nil
                    if b.sources then
                        for i=#b.sources,1,-1 do b.sources[i]=nil end
                    end
                    if p.id then byID[p.id]=b end
                    byName[p.key]=b
                end
            end
        end
    end
    local target=track("target")
    if squares then markTarget("player",target,true) end
    local range=opts.range and (UnitIsVisible or UnitInRange or UnitDistanceSquared)
    if spells or squares or opts.health or range or opts.power or opts.casts or opts.levels or opts.combat or opts.raidMarks or (opts.cc and (C_UnitAuras or C_LossOfControl)) then
        track("player")
        track("focus")
        for i=1,5 do
            local b=track(arenaUnits[i])
            if b then b.arenaSpecUnit=arenaUnits[i] end
        end
        local n=groupCount() or 0
        local raid=IsInRaid and query(IsInRaid)
        if LE_PARTY_CATEGORY_INSTANCE and IsInGroup and query(IsInGroup,LE_PARTY_CATEGORY_INSTANCE) then
            n=math.max(n,groupCount(LE_PARTY_CATEGORY_INSTANCE) or 0)
            raid=query(IsInRaid,LE_PARTY_CATEGORY_INSTANCE) or raid
        end
        local raids=(raid~=false or n>5 or query(UnitExists,"raid1")) and n or 0
        local parties=raid and 0 or math.min(n,4)
        for i=1,raids do track(raidUnits[i]) end
        for i=1,parties do track(partyUnits[i]) end
        for i=1,40 do track(plates[i]) end
        for u in pairs(extraPlates) do track(u) end
        track("softenemy")
        track("mouseover")
        for i=1,raids do targetOf(raidUnits[i],true,squares) end
        for i=1,parties do targetOf(partyUnits[i],true,squares) end
        if opts.health or squares then
            targetOf("target",false,squares)
            targetOf("focus",false,squares)
            for i=1,5 do targetOf(arenaUnits[i],false,squares) end
            for i=1,40 do targetOf(plates[i],false,squares) end
            for u in pairs(extraPlates) do targetOf(u,false,squares) end
        end
        if opts.health then
            track("pettarget")
            for i=1,raids do track(raidPets[i]) end
            for i=1,parties do track(partyPets[i]) end
        end
    end
    for _,b in pairs(byName) do
        if b.count>0 or b.hadCount then drawSquares(b) end
        if opts.health and b.enemy and not b.healthUnit and b.player.id and UnitTokenFromGUID then
            local token=query(UnitTokenFromGUID,b.player.id)
            if type(token)=="string" and token~="" then track(token,b) end
        end
        if not b.healthUnit and b.zeroUnit then updateHealth(b,b.zeroUnit) end
        local unit=b.healthUnit or b.source
        if b.enemy and b.needsSpec then
            now=now or (GetTime and GetTime() or 0)
            local icon=enemyIcon(b.player,b.arenaSpecUnit or unit,now)
            if icon then
                b.icon:SetTexture(icon)
                b.icon:SetTexCoord(.06,.94,.06,.94)
                b.needsSpec=nil
            end
        end
        extraInfo(b,unit,opts)
        if opts.cc then refreshCC(b,b.source or unit) end
        b.mark:SetShown(target==b)
        local powered,valid
        if unit and opts.power then powered,valid=pcall(power,b.power,unit) end
        b.power:SetShown(powered==true and valid==true)
        b.far=rangeFade(b,unit)
        if not b.healthUnit then
            b.heals:Hide()
            b.shields:Hide()
            b.rangeUnit=nil
            local p=b.player
            local h=opts.health and matchingHistory(p)
            if h and not b.faded then b.faded=pcall(restoreHP,b,h) end
            if (not h or not b.faded) and not b.empty then
                b.faded=nil
                b.bar:SetMinMaxValues(0,100)
                b.bar:SetValue(opts.health and 0 or 100)
                b.state:SetText(opts.health and "—" or "")
                b.empty=true
            end
            b.baseAlpha=b.faded and .58 or opts.health and .78 or 1
            b.unknown:SetShown(opts.health and not b.faded)
        end
        tintRow(b)
        if opts.health then showRespawn(b) end
    end
    if spells then paintObjectives(spells) end
end
-- Preserve Blizzard's own visibility state. Only detach group containers while
-- replacement rows are visible, and restore the exact previous parents.
local parking,parents=nil,{}
local carrierParent,carrierFrame
local function defaultCarriers(replaced)
    if InCombatLockdown() then return end
    local frame=_G.CompactArenaFrame
    -- Edit Mode may reattach the container mid-match. Remember its new
    -- parent on the next safe layout, so leaving the BG restores it there.
    if carrierFrame and carrierFrame:GetParent()~=parking then
        carrierFrame,carrierParent=nil,nil
    end
    if carrierFrame and (not replaced or carrierFrame~=frame) then
        if pcall(carrierFrame.SetParent,carrierFrame,carrierParent) then
            carrierFrame,carrierParent=nil,nil
        end
    end
    if not replaced or carrierFrame or not frame or (frame.IsForbidden and frame:IsForbidden()) then return end
    local parent=frame:GetParent()
    if not parent then return end
    if not parking then parking=CreateFrame("Frame",nil,UIParent) parking:Hide() end
    if pcall(frame.SetParent,frame,parking) then carrierFrame,carrierParent=frame,parent end
end
local function defaultGroups(replaced)
    if InCombatLockdown() then return end
    if not replaced then
        for frame,parent in pairs(parents) do
            if frame:GetParent()~=parking or pcall(frame.SetParent,frame,parent) then parents[frame]=nil end
        end
        return
    end
    for _,name in ipairs({"CompactRaidFrameContainer","PartyFrame","CompactPartyFrame"}) do
        local frame=_G[name]
        if frame and not (frame.IsForbidden and frame:IsForbidden()) then
            local parent=frame:GetParent()
            -- Edit Mode may reattach a group container to a new parent.
            if parent~=parking then parents[frame]=nil end
            if parent and parent~=parking and not parents[parent] then
                if not parking then parking=CreateFrame("Frame",nil,UIParent) parking:Hide() end
                if pcall(frame.SetParent,frame,parking) then parents[frame]=parent end
            end
        end
    end
end
local function hide()
    defaultCarriers(false)
    defaultGroups(false)
    for _,f in pairs(panels) do
        if f.moving then f.header:GetScript("OnDragStop")() end
        f:Hide()
    end
end
local requested,lastRoster,grace=0,nil,nil
-- Scoreboard specs often arrive after the secure rows have been locked.
-- Only repaint presentation for an exact match, leaving order and clicks intact.
local function refreshSpecs()
    local data=scores()
    if not data then return end
    for _,side in ipairs(sides) do
        local f=panels[side]
        if f and f:IsShown() then
            for _,p in ipairs(data[side]) do
                local b=byName[p.key]
                local old=b and b.player
                if old and old.key==p.key and old.team==p.team and
                    (not old.class or not p.class or old.class==p.class) and
                    (not old.id or not p.id or old.id==p.id) then
                    local changed=false
                    if not old.id and p.id then old.id=p.id end
                    if not old.class and p.class then
                        old.class=p.class
                        classTint(b,old)
                        changed=true
                    end
                    -- A confirmed spec change invalidates the previous role even
                    -- when the new role isn't available yet.
                    if p.role~=old.role and (p.role or p.guidSpec or (p.spec and p.spec~=old.spec)) then
                        old.role=p.role
                        changed=true
                    end
                    if p.spec and p.spec~=old.spec then
                        old.spec,old.caption,old.displayOnly=p.spec,nil,nil
                        changed=true
                    elseif p.displayOnly and not old.spec then
                        changed=changed or not old.displayOnly
                        old.caption,old.displayOnly=p.caption,true
                        if not changed then caption(b,old) end
                    end
                    if changed then
                        rowLabels(b,old,L.options.roster)
                    end
                end
            end
        end
    end
end
local function tick(_,dt)
    elapsed=elapsed+dt
    -- A dispel can change several auras in one frame. Resolve the current
    -- owner at draw time so recycled nameplates cannot update an old row.
    for unit in pairs(auraUpdates) do
        auraUpdates[unit]=nil
        local row=resolve(unit)
        if row and row.player and L.options.roster.cc then refreshCC(row,unit) end
    end
    local combat=InCombatLockdown()
    if driver.specDelay>0 then driver.specDelay=math.max(0,driver.specDelay-dt) end
    if driver.scoreDelay>0 then driver.scoreDelay=math.max(0,driver.scoreDelay-dt) end
    retry=retry-dt
    requested=requested-dt
    if grace then grace=math.max(0,grace-dt) end
    -- A burst of plates can span many frames. Bound the extra sweeps without
    -- delaying individual HP events or the player's target/focus changes.
    local plateDue=driver.platesDirty and elapsed>=.15
    local scoreDue=dirty and not combat and driver.scoreDelay==0
    if not driver.urgent and not plateDue and not scoreDue and elapsed<(combat and .3 or .6) then return end
    driver.urgent=false
    driver.platesDirty=false
    elapsed=0
    if combat then
        if lastRoster and driver.specDirty and driver.specDelay==0 then
            driver.specDirty=nil
            driver.specDelay=1
            refreshSpecs()
        end
    elseif scoreDue or retry<=0 then
        driver.specDirty=nil
        for _,f in pairs(panels) do
            if f.moving then
                driver.scoreDelay=.2
                retry=.2
                if lastRoster then paint() end
                return
            end
        end
        dirty=false
        local data,partial=scores()
        driver.scoreDelay=lastRoster and .5 or .15
        retry=(partial or not data) and 1 or 5
        -- Give incomplete updates a short grace period, then drop stale click targets.
        local shrinking=partial and lastRoster and #data.enemy+#data.ally<#lastRoster.enemy+#lastRoster.ally
        if lastRoster and (not data or shrinking) then grace=grace or 2 else grace=nil end
        if data and (not shrinking or grace==0) then
            lastRoster=data
        elseif not data and grace==0 and lastRoster then
            lastRoster=nil
            hide()
        end
        local primary=panels.enemy
        if lastRoster and (data==lastRoster or not primary or not primary:IsShown()) then
            data=sorted(lastRoster,L.options.roster)
            for _,side in ipairs(sides) do
                if (side=="enemy" and driver.zone=="pvp") or (side=="ally" and L.options.roster.ally) then
                    layout(side,data[side],L.options.roster)
                end
            end
            local count=groupCount()
            defaultGroups(L.options.roster.ally and count and #data.ally>=math.max(2,count))
            defaultCarriers(driver.zone=="pvp" and objectiveSpells[driver.instance] and
                L.options.roster.objectives and L.options.roster.ally and #data.ally>0 and #data.enemy>0)
        end
        if driver.zone=="pvp" and requested<=0 and RequestBattlefieldScoreData then
            requested=5
            pcall(RequestBattlefieldScoreData)
        end
    end
    if lastRoster then paint() end
end
local pending
local function priority(unit)
    if unit=="target" or unit=="player" then return 1 end
    if unit=="focus" then return 2 end
    if unit:sub(-6)=="target" then return 6 end
    if unit:match("^arena%d+$") then return 3 end
    if unit=="mouseover" or unit=="softenemy" then return 5 end
    return 4
end
-- A plate or teammate target may be gone before the next full scan.
local function sampleContact(b,unit)
    if not b or not L.options.roster.health then return end
    local prior=b.healthUnit
    if prior and priority(prior)<=priority(unit) and resolve(prior)==b then return end
    updateHealth(b,unit,true)
end
local quickEvents={"PLAYER_TARGET_CHANGED","PLAYER_FOCUS_CHANGED","UNIT_TARGET","ARENA_OPPONENT_UPDATE","UPDATE_MOUSEOVER_UNIT"}
local predictionEvents={"UNIT_HEAL_PREDICTION","UNIT_ABSORB_AMOUNT_CHANGED"}
local castEvents={"UNIT_SPELLCAST_START","UNIT_SPELLCAST_STOP","UNIT_SPELLCAST_CHANNEL_START",
    "UNIT_SPELLCAST_CHANNEL_STOP","UNIT_SPELLCAST_CHANNEL_UPDATE","UNIT_SPELLCAST_INTERRUPTED","UNIT_SPELLCAST_DELAYED"}
local chatEvents={"CHAT_MSG_BG_SYSTEM_ALLIANCE","CHAT_MSG_BG_SYSTEM_HORDE","CHAT_MSG_BG_SYSTEM_NEUTRAL"}
local function event(_,e,unit,info)
    if not L.options.tools.roster and not preview and not pending and not driver:GetScript("OnUpdate") then return end
    if e=="UNIT_AURA" or e=="LOSS_OF_CONTROL_ADDED" or e=="LOSS_OF_CONTROL_UPDATE" then
        if not preview and L.options.roster.cc and driver:GetScript("OnUpdate") and type(read(unit))=="string" then
            if e=="UNIT_AURA" then auraUpdates[unit]=true return end
            auraUpdates[unit]=nil
            local b=resolve(unit)
            if b and b.player then refreshCC(b,unit) end
        end
        return
    end
    if e:find("^UNIT_SPELLCAST_") then
        if type(read(unit))=="string" and not preview and driver:GetScript("OnUpdate") then
            local row=resolve(unit)
            if row then extraInfo(row,unit,L.options.roster) end
        end
        return
    end
    if e=="PVP_MATCH_ACTIVE" or e=="PVP_MATCH_STATE_CHANGED" or e=="UPDATE_BATTLEFIELD_STATUS" then
        -- Match metadata can arrive after the loading screen. A filtered-out
        -- roster still needs these events, but never a polling loop.
        if L.options.tools.roster and not query(C_PvP and C_PvP.IsMatchComplete) then
            local _,zone=IsInInstance()
            if zone and zone~=driver.zone and (zone=="pvp" or driver.zone=="pvp") then
                L.updateRoster(false)
            elseif zone=="pvp" then
                local mode,id=currentMode(zone)
                if mode~=driver.mode or (id and id~=driver.instance) then L.updateRoster(false) end
            end
        end
        return
    end
    if e=="UPDATE_MOUSEOVER_UNIT" then
        if lastRoster and L.options.roster.health then sampleContact(resolve("mouseover"),"mouseover") end
        return
    end
    if e=="UNIT_TARGET" then
        unit=read(unit)
        local opts=L.options.roster
        if driver.zone=="pvp" and lastRoster and (opts.squares or opts.counts or opts.health) and type(unit)=="string" then
            local group=unit=="player" or unit:match("^raid%d+$") or unit:match("^party%d+$")
            local token=unit=="player" and "target" or unit.."target"
            local dest=resolve(token)
            sampleContact(dest,token)
            if opts.squares or opts.counts then markTarget(unit,dest,group,true) end
        end
        return
    end
    if e=="PLAYER_TARGET_CHANGED" or e=="PLAYER_FOCUS_CHANGED" or e=="ARENA_OPPONENT_UPDATE" then
        if e=="ARENA_OPPONENT_UPDATE" and type(read(unit))=="string" then
            local slot=tonumber(unit:match("^arena(%d+)$"))
            if slot and (read(info)=="cleared" or read(info)=="seen") then
                if carriers[slot]==false then carriers[slot]=nil end
                if carriers.last then carriers.last[slot]=nil end
            end
        end
        -- Coalesce event bursts into one refresh at the next rendered frame.
        driver.urgent=true
        return
    end
    if e:find("^CHAT_MSG_BG_SYSTEM") then
        objectiveMessage(unit)
        driver.urgent=true
        return
    end
    if e=="UNIT_HEALTH" or e=="UNIT_MAXHEALTH" or e=="UNIT_HEAL_PREDICTION" or e=="UNIT_ABSORB_AMOUNT_CHANGED" then
        unit=read(unit)
        if type(unit)~="string" or not L.options.roster.health or not driver:GetScript("OnUpdate") then return end
        local b=resolve(unit)
        if b and b.player and b:IsVisible()~=false then
            if e=="UNIT_MAXHEALTH" then b.rangeUnit=nil end
            -- Even the current token can report a stale zero. Revalidate
            -- alternatives first because a plate may now belong to someone else.
            local prior=b.healthUnit
            local rank=priority(unit)
            -- A temporary fallback must yield when a higher priority source
            -- becomes readable again, even if only the fallback fires an event.
            local priorChecked=false
            if rank>1 and b.sources and (not prior or priority(prior)>1) then
                for _,other in ipairs(b.sources) do
                    if priority(other)<rank and resolve(other)==b then
                        if other==prior then priorChecked=true end
                        if updateHealth(b,other,true)==true then return end
                    end
                end
            end
            if not priorChecked and prior and prior~=unit and priority(prior)<=rank and resolve(prior)==b then
                priorChecked=true
                if updateHealth(b,prior,true)==true then return end
            end
            if updateHealth(b,unit,true)=="zero" then
                if not priorChecked and prior and prior~=unit and resolve(prior)==b and updateHealth(b,prior,true)==true then return end
                if b.sources then
                    for _,other in ipairs(b.sources) do
                        if other~=unit and other~=prior and resolve(other)==b and updateHealth(b,other,true)==true then return end
                    end
                end
                updateHealth(b,unit)
            end
        end
        return
    end
    if e=="NAME_PLATE_UNIT_ADDED" or e=="NAME_PLATE_UNIT_REMOVED" then
        driver.platesDirty=true
        unit=read(unit)
        if e=="NAME_PLATE_UNIT_ADDED" and lastRoster and type(unit)=="string" and L.options.roster.health then
            sampleContact(resolve(unit),unit)
        end
        if type(unit)=="string" and (tonumber(unit:match("^nameplate(%d+)$")) or 0)>40 then
            extraPlates[unit]=e=="NAME_PLATE_UNIT_ADDED" or nil
        end
        return
    end
    if e=="UPDATE_BATTLEFIELD_SCORE" or e=="GROUP_ROSTER_UPDATE" or e=="PLAYER_SPECIALIZATION_CHANGED" or e=="INSPECT_READY" then
        if e~="UPDATE_BATTLEFIELD_SCORE" then
            driver.scoreDelay=0
            driver.urgent=true
        end
        dirty=true
        driver.specDirty=true
        return
    end
    if e=="PLAYER_ENTERING_WORLD" then
        knownSpecs,extraPlates,healthHistory,deaths,carriers,enemyIcons={},{},{},{},{},{}
        lastRoster,requested,grace=nil,0,nil
        -- Stop reading the previous instance even if secure frames must wait for combat to end.
        driver:SetScript("OnUpdate",nil)
        driver:UnregisterEvent("UPDATE_BATTLEFIELD_SCORE")
    end
    if e=="UI_SCALE_CHANGED" or e=="DISPLAY_SIZE_CHANGED" then
        if preview or driver:GetScript("OnUpdate") then L.updateRoster() end
        return
    end
    if e=="ZONE_CHANGED_NEW_AREA" and not preview and not pending and select(2,IsInInstance())==driver.zone then
        local mode,id=currentMode(driver.zone)
        if mode==driver.mode and id==driver.instance then return end
    end
    if e=="PLAYER_REGEN_ENABLED" then
        for _,f in pairs(panels) do if f.moving then f.header:GetScript("OnDragStop")() end end
        if not pending and not preview then
            if driver:GetScript("OnUpdate") then dirty=true driver.scoreDelay=0 driver.urgent=true tick(driver,.2) end
            return
        end
    end
    -- The test belongs to the world overlay, independent of the settings window.
    L.updateRoster()
end
function L.updateRoster(demo)
    for unit in pairs(auraUpdates) do auraUpdates[unit]=nil end
    if not driver then
        driver=CreateFrame("Frame")
        L.watchScript(driver,"OnEvent","BGE",event)
        driver:RegisterEvent("PLAYER_ENTERING_WORLD")
        driver:RegisterEvent("PLAYER_REGEN_ENABLED")
        driver:RegisterEvent("ZONE_CHANGED_NEW_AREA")
        driver:RegisterEvent("PVP_MATCH_ACTIVE")
        driver:RegisterEvent("PVP_MATCH_STATE_CHANGED")
        driver:RegisterEvent("UPDATE_BATTLEFIELD_STATUS")
        driver:RegisterEvent("UI_SCALE_CHANGED")
        driver:RegisterEvent("DISPLAY_SIZE_CHANGED")
    end
    local _,zone=IsInInstance()
    pending=InCombatLockdown()
    if pending then
        -- Remember an instance entry even if secure rows must wait to change.
        if zone~="none" or demo==false then preview=false end
        return
    end
    local mode,instance=currentMode(zone)
    if mode~=driver.mode then deaths={} end
    driver.mode=mode
    local active=mode and L.options.tools.roster and L.options.roster.modes[mode] and not external()
    if zone~=driver.zone or driver.instance~=instance or not active then
        lastRoster,grace,healthHistory,deaths,carriers=nil,nil,{},{},{}
        knownSpecs,extraPlates,enemyIcons={},{},{}
        driver.specDirty,driver.specDelay=nil,0
    end
    if not L.options.roster.health or not L.options.roster.respawn then deaths={} end
    if not L.options.roster.objectives then carriers={} end
    driver.instance=instance
    driver.zone=zone
    preview=(demo==true or demo==nil and preview) and zone=="none"
    driver:SetScript("OnUpdate",nil)
    driver:UnregisterEvent("GROUP_ROSTER_UPDATE")
    driver:UnregisterEvent("UNIT_HEALTH")
    driver:UnregisterEvent("UNIT_MAXHEALTH")
    driver:UnregisterEvent("UPDATE_BATTLEFIELD_SCORE")
    driver:UnregisterEvent("NAME_PLATE_UNIT_ADDED")
    driver:UnregisterEvent("NAME_PLATE_UNIT_REMOVED")
    for _,list in ipairs({quickEvents,predictionEvents,chatEvents,castEvents,ccEvents}) do
        for _,name in ipairs(list) do driver:UnregisterEvent(name) end
    end
    driver:UnregisterEvent("PLAYER_SPECIALIZATION_CHANGED")
    driver:UnregisterEvent("INSPECT_READY")
    hide()
    if preview then
        local data=sorted(sample(),L.options.roster)
        layout("enemy",data.enemy,L.options.roster)
        if L.options.roster.ally then layout("ally",data.ally,L.options.roster) end
    elseif active then
        local ok,_,realm=pcall(UnitFullName,"player")
        realm=ok and read(realm)
        if not realm or realm=="" then realm=query(GetNormalizedRealmName) end
        home=realm and "Player-"..realm or nil
        dirty,elapsed,retry=true,0,0
        driver.scoreDelay,driver.specDelay=0,0
        driver.urgent=true
        driver:RegisterEvent("PLAYER_SPECIALIZATION_CHANGED")
        driver:RegisterEvent("INSPECT_READY")
        for _,name in ipairs(quickEvents) do driver:RegisterEvent(name) end
        if L.options.roster.casts then
            for _,name in ipairs(castEvents) do driver:RegisterEvent(name) end
        end
        if L.options.roster.objectives and objectiveSpells[instance] then
            for _,name in ipairs(chatEvents) do driver:RegisterEvent(name) end
        end
        if L.options.roster.health and L.options.roster.prediction then
            for _,name in ipairs(predictionEvents) do driver:RegisterEvent(name) end
        end
        driver:RegisterEvent("UPDATE_BATTLEFIELD_SCORE")
        driver:RegisterEvent("GROUP_ROSTER_UPDATE")
        if L.options.roster.health then
            driver:RegisterEvent("UNIT_HEALTH")
            driver:RegisterEvent("UNIT_MAXHEALTH")
        end
        driver:RegisterEvent("NAME_PLATE_UNIT_ADDED")
        driver:RegisterEvent("NAME_PLATE_UNIT_REMOVED")
        seedPlates()
        if L.options.roster.cc then
            for _,name in ipairs(ccEvents) do driver:RegisterEvent(name) end
        end
        L.watchScript(driver,"OnUpdate","BGE",tick)
        tick(driver,.2)
    end
end

local notice
local rosterHelp={
    ally="Show your team alongside the enemy roster in enabled battlegrounds.",
    locked="Keep both panels in place. Unlock to drag their headers outside combat.",
    roles="Mark tanks, healers and damage dealers when their roles are known.",
    healers="List healers first, then tanks, then damage dealers. Turn off to sort by name.",
    health="Show health bars when health data is available. Dim rows may show an earlier reading.",
    spec="Show the specialization under each name when known.",
    icons="Use the specialization icon when available, otherwise show the class icon.",
    power="Show a thin bar for mana, energy or other resources.",
    cc="Show active crowd control such as stuns and fears. A countdown appears when timing is available.",
    squares="Each square represents a player targeting this row. Its color indicates that player’s class.",
    range="Dim rows when players are out of range or live information is unavailable.",
    respawn="Show an estimated time until the player returns. A ~ marks an estimate.",
    objectives="Mark players carrying flags, orbs or the crystal. Show stacks when available.",
    prediction="Green shows incoming healing. Blue shows damage absorption.",
    counts="Show the number of players known to be targeting this player.",
    casts="Show a player’s current cast or channel when available.",
    combat="Mark players who are in combat.",
    raidMarks="Show assigned raid markers such as skull and star.",
    levels="Show levels only for players below the level cap.",
}
function L.rosterSettings(x,w)
    local o=L.options.roster
    local B,T=U.button,U.label
    local y,left,half=128,x+16,(w-42)/2
    local right=left+half+10
    local function apply() L.updateRoster() L.refresh() end
    local other=external()
    if other then
        U.box(x,y,w,94)
        T(left,y+6,w-32,32,notice or other.." is active. Live frames are paused.",14,nil,"ff7777")
        B(left,y+45,w-32,33,"Use built-in frames on this character",function()
            local who=read(UnitName("player"))
            if who and not InCombatLockdown() and C_AddOns.DisableAddOn and
                pcall(C_AddOns.DisableAddOn,other,who) then
                L.options.tools.roster=true
                notice="Type /reload to finish switching."
            else notice="Disable "..other.." in the AddOns menu and reload." end
            L.refresh()
        end,false,14,"Disable "..other.." for this character after /reload")
        y=y+106
    end
    U.box(x,y,w,175)
    T(left,y+6,half,30,"Battleground modes",18,nil,L.theme.text)
    B(right,y+5,half,30,preview and "Stop test" or "Test",function()
        if InCombatLockdown() or select(2,IsInInstance())~="none" then
            print("Leave combat and exit the instance to preview the team lists.")
            return
        end
        L.updateRoster(not preview)
        L.refresh()
    end,true,15,"Close settings to position the sample teams. Drag a header to move it. Right-click a header or enter an instance to end the preview.")
    for i,mode in ipairs(modes) do
        local key,label=mode[1],mode[2]
        B(i%2==1 and left or right,y+41+math.floor((i-1)/2)*43,half,34,
            label..(o.modes[key] and "   On" or "   Off"),function()
                o.modes[key]=not o.modes[key]
                apply()
            end,o.modes[key],14,
                "Show the roster in this mode. Changes made in combat apply when combat ends.")
    end
    y=y+187
    U.box(x,y,w,892)
    T(left,y+7,w-32,32,"Battleground roster",18,nil,L.theme.text)
    T(left,y+41,w-32,25,"Dimmed rows may show the last known health. Hover for details.",14,nil,"b9cddd")
    T(left,y+78,half,34,preview and "Drag headers to move" or "Frame positions",15)
    B(right,y+78,half,34,"Reset positions",function()
        o.enemyX,o.enemyY,o.allyX,o.allyY=.78,.76,.22,.76
        apply()
    end,false,14)
    for i,pair in ipairs({{"ally","Show allies"},{"locked","Lock positions"},{"roles","Role icons"},
        {"healers","Sort by role"},{"health","Health bars"},{"spec","Spec names"},{"icons","Spec icons"},{"power","Power bars"},
        {"cc","Active crowd control"},{"squares","Target squares"},
        {"range","Dim distant players"},{"respawn","Respawn estimates"},{"objectives","Carrier icons"},
        {"prediction","Heals and shields"},{"counts","Target counts"},{"casts","Cast bars"},
        {"combat","Combat indicators"},{"raidMarks","Raid markers"},{"levels","Levels below max"}}) do
        local k=pair[1]
        local control=B(i%2==1 and left or right,y+122+math.floor((i-1)/2)*42,half,33,
            pair[2]..(o[k] and "   On" or "   Off"),function() o[k]=not o[k] apply() end,o[k],14,rosterHelp[k])
        if not o.health and (k=="prediction" or k=="respawn") then U.unavailable(control,"Turn on Health bars first.") end
    end
    local hpText=B(left,y+542,half,33,"Health text   "..o.hpMode,function()
        o.hpMode=({Current="Percent",Percent="Missing",Missing="Current"})[o.hpMode]
        apply()
    end,false,14,"Cycle current HP, percentage or missing HP")
    if not o.health then U.unavailable(hpText,"Turn on Health bars first.") end
    T(right,y+542,half,33,o.healers and "Healers > Tanks > DPS" or "Sorted by name",13,nil,"b9cddd")
    y=y+126
    for i,a in ipairs({{"width","Width",12,156,300},{"height","Row height",2,24,48},{"opacity","Frame opacity",5,40,100},
        {"rowGap","Row spacing",1,0,10},{"classOpacity","Class color opacity",2,20,100}}) do
        local k,top=a[1],y+460+(i-1)*40
        local percent=k=="opacity" or k=="classOpacity"
        T(left,top,w-245,32,a[2],15)
        T(x+w-211,top,78,32,o[k]..(percent and "%" or " px"),15,"RIGHT",L.theme.text)
        for j,d in ipairs({-a[3],a[3]}) do
            B(x+w-118+(j-1)*54,top,47,32,d<0 and "-" or "+",function()
                o[k]=math.max(a[4],math.min(a[5],o[k]+d)) apply()
            end,false,16,(d<0 and "Decrease " or "Increase ")..a[2])
        end
    end
    y=y+80
    T(left,y+578,w-32,23,"Green shows incoming heals. Blue shows shields.",13,nil,"b9cddd")
    T(left,y+602,w-32,23,"~ marks estimated health or respawn time.",13,nil,"b9cddd")
    T(left,y+626,w-32,23,"Blue icons show active crowd control. Timers appear when available.",13,nil,"b9cddd")
    T(left,y+650,w-32,23,"Drag headers outside combat. Right-click a live header to lock or unlock.",13,nil,"b9cddd")
    U.finish(y+698)
end
