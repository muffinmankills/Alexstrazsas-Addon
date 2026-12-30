local _,L=...
local U,f=L.ui,L.f
local T,B=U.label,U.button
local muted,green,red="a5b4c9","66df9e","ff7479"
local order={2,3,4}
local regions={[1]="us",[2]="kr",[3]="eu",[4]="tw",[5]="cn"}
-- Scoreboards omit spaces, but Check-PvP paths use realm display names.
-- US/EU realm spelling reference: github.com/okwinza/seramate-addon/blob/HEAD/Data/realms.lua
local realmNames={}
local function realmToken(s)
    -- Patterns in Lua operate on bytes. Remove a curly apostrophe as a
    -- complete UTF-8 sequence so accented realm names stay intact.
    return (s:gsub("’",""):gsub("[%s'%-]",""):lower())
end
for _,display in ipairs({
    "Ahn'Qiraj","Al'Akir","Aman'Thul","Anub'arak","Arak-arahm","Azjol-Nerub",
    "C'Thun","Cho'gall","Dath'Remar","Drak'Tharon","Drak'thul","Drek'Thar","Eldre'Thalas",
    "Gul'dan","Jubei'Thos","Kael'thas","Kel'Thuzad","Khaz'goroth","Kil'jaeden","Kor'gall",
    "Krag'jin","Mal'Ganis","Mok'Nathal","Mug'thol","Nera'thor","Ner'zhul","Quel'Thalas",
    "Quel'dorei","Sen'jin","Shen'dralar","Shu'halo","Throk'Feroth","Un'Goro","Vek'lor",
    "Vek'nilash","Vol'jin","Zul'jin",
    "Aerie Peak","Altar of Storms","Alterac Mountains","Area 52","Argent Dawn",
    "Black Dragonflight","Blackwater Raiders","Blackwing Lair","Blade's Edge",
    "Bleeding Hollow","Blood Furnace","Booty Bay","Borean Tundra","Bronze Dragonflight",
    "Burning Blade","Burning Legion","Burning Steppes","Cenarion Circle","Chamber of Aspects",
    "Chants éternels","Colinas Pardas","Confrérie du Thorium","Conseil des Ombres",
    "Culte de la Rive noire","Dark Iron","Darkmoon Faire","Das Konsortium","Das Syndikat",
    "Defias Brotherhood","Demon Soul","Der Mithrilorden","Der Rat von Dalaran",
    "Der abyssische Rat","Die Aldor","Die Arguswacht","Die Nachtwache","Die Silberne Hand",
    "Die Todeskrallen","Die ewige Wacht","Dun Modr","Dun Morogh","Earthen Ring","Echo Isles",
    "Emerald Dream","Festung der Stürme","Grim Batol","Grizzly Hills","Howling Fjord",
    "Khaz Modan","Kirin Tor","Kul Tiras","Kult der Verdammten","La Croisade écarlate",
    "Laughing Skull","Les Clairvoyants","Les Sentinelles","Lich King","Lightning's Blade",
    "Los Errantes","Marécage de Zangar","Moon Guard","Pozzo dell'Eternità","Scarlet Crusade",
    "Scarshield Legion","Shadow Council","Shattered Halls","Shattered Hand","Silver Hand",
    "Sisters of Elune","Steamwheedle Cartel","Tarren Mill","Temple noir","The Forgotten Coast",
    "The Maelstrom","The Scryers","The Sha'tar","The Underbog","The Venture Co",
    "Thorium Brotherhood","Tol Barad","Twilight's Hammer","Twisting Nether","Wyrmrest Accord",
    "Zirkel des Cenarius",
}) do realmNames[realmToken(display)]=display end
local function displayRealm(realm,region)
    local token=realmToken(realm)
    if (region=="us" or region=="eu") and realmNames[token] then return realmNames[token] end
    local ok,home=pcall(GetRealmName)
    if ok and not (issecretvalue and issecretvalue(home)) and (not canaccessvalue or canaccessvalue(home)) and type(home)=="string" and
        home:find(" ",1,true) and realmToken(home)==token then return home end
    return realm
end
local function encode(s)
    return (s:gsub("[^%w%-._~]",function(c) return ("%%%02X"):format(c:byte()) end))
end
local function identity(p,m)
    if not p.name or p.name=="Unknown" and p.key and not p.recordedOn or p.name==p.guid or p.name==p.key and p.key:match("^Player%-%d+%-") then return end
    local name,realm=(p.name or ""):match("^([^-]+)%-(.+)$")
    if not name then name=p.name realm=(m.char or ""):match("^[^-]+%-(.+)$") end
    if not name or not realm or name=="" or name:find("-",1,true) then return end
    if p.name:match("^Player%-%d+%-") or name:find("[%s%p]") or realm:find("^%-") or realmToken(realm)=="" then return end
    if not realm:find("%S") or not name:find("%S") or (name..realm):find("[|%c/\\%.]") then return end
    local ok,id=pcall(GetCurrentRegion)
    local region=ok and (not issecretvalue or not issecretvalue(id)) and (not canaccessvalue or canaccessvalue(id)) and regions[id] or nil
    local key=region and (region.."/"..realm:gsub("’",""):gsub("[%s']","").."/"..name)
    realm=displayRealm(realm,region)
    return key,realm,region and ("https://check-pvp.fr/"..region.."/"..encode(realm).."/"..encode(name))
end
-- A short-lived visual code for the local tray helper. Only character identity
-- is sent. The receiver constructs a fixed-host URL after verifying the frame.
local signal,serial=nil,0
function L.launchCheck(p,recordedOn,syncKey)
    local _,realm,url=identity(p,{char=recordedOn})
    if L.sample then return end
    if not url then print(L.title..": No character name, realm or region for this player.") return end
    local payload=url:match("^https://check%-pvp%.fr/(%a+)/").."/"..realm.."/"..p.name:match("^[^-]+")
    if syncKey then
        payload="sync/"..syncKey
        if #payload>112 then return end
    elseif #payload>112 then return L.checkLink(p,recordedOn) end
    serial=(serial+1)%256
    local bytes=string.char(170,85,71,76,#payload,serial)..payload
    local sum=0
    for i=1,#bytes do sum=(sum*31+bytes:byte(i))%65536 end
    bytes=bytes..string.char(math.floor(sum/256),sum%256)
    if not signal then
        signal=CreateFrame("Frame",nil,UIParent)
        signal:SetFrameStrata("TOOLTIP")
        signal:SetFrameLevel(500)
        signal:EnableMouse(false)
        local bg=signal:CreateTexture(nil,"BACKGROUND")
        bg:SetAllPoints()
        bg:SetColorTexture(0,0,0,1)
        signal.cells={}
        L.watchScript(signal,"OnUpdate","Inspector",function(self,elapsed)
            self.remaining=self.remaining-elapsed
            if self.remaining<=0 then self:Hide() end
        end)
    end
    signal:SetScale(1/UIParent:GetEffectiveScale())
    signal:SetPoint("TOPLEFT",UIParent,"TOPLEFT",0,0)
    signal:SetSize(208,16+4*math.ceil(#bytes/6))
    for _,cell in ipairs(signal.cells) do cell:Hide() end
    local used=0
    for i=1,#bytes do
        local value=bytes:byte(i)
        for bit=7,0,-1 do
            if math.floor(value/2^bit)%2==1 then
                used=used+1
                local cell=signal.cells[used]
                if not cell then
                    cell=signal:CreateTexture(nil,"ARTWORK")
                    cell:SetColorTexture(1,1,1,1)
                    cell:SetSize(4,4)
                    signal.cells[used]=cell
                end
                cell:ClearAllPoints()
                cell:SetPoint("TOPLEFT",signal,"TOPLEFT",8+4*((i-1)%6*8+7-bit),-8-4*math.floor((i-1)/6))
                cell:Show()
            end
        end
    end
    signal.remaining=1.2
    signal:Show()
    return signal
end
function L.checkLink(p,recordedOn)
    local _,_,url=identity(p,{char=recordedOn})
    if not url then return false end
    local box=U.checkPopup
    if not box then
        box=CreateFrame("Frame",nil,U.root,"BackdropTemplate")
        U.checkPopup=box
        box:SetSize(520,118)
        box:SetPoint("CENTER",U.root,"CENTER",0,0)
        box:SetFrameLevel(U.root:GetFrameLevel()+60)
        box:EnableMouse(true)
        local white="Interface\\Buttons\\WHITE8X8"
        box:SetBackdrop({bgFile=white,edgeFile=white,edgeSize=1})
        box:SetBackdropColor(.015,.033,.06,.99)
        local title=box:CreateFontString(nil,"OVERLAY","GameFontNormalLarge")
        title:SetPoint("TOPLEFT",18,-13)
        title:SetText("Check-PvP")
        local hint=box:CreateFontString(nil,"OVERLAY","GameFontHighlight")
        hint:SetPoint("BOTTOM",0,14)
        hint:SetText("Ctrl+C to copy    ·    Paste in your browser    ·    Esc to close")
        local edit=CreateFrame("EditBox",nil,box,"InputBoxTemplate")
        box.edit=edit
        edit:SetAutoFocus(false)
        edit:SetSize(474,32)
        edit:SetPoint("CENTER",box,"CENTER",0,0)
        local function close() edit:ClearFocus() box:Hide() end
        edit:SetScript("OnEscapePressed",close)
        edit:SetScript("OnEnterPressed",close)
        local x=CreateFrame("Button",nil,box,"UIPanelCloseButton")
        x:SetPoint("TOPRIGHT",0,0)
        L.watchScript(x,"OnClick","Inspector",close)
    end
    box:SetBackdropBorderColor(U.tint(.9))
    box:Show()
    box.edit:SetText(url)
    box.edit:SetFocus()
    box.edit:HighlightText()
    return true
end
-- Only saved local characters have a confirmed account relationship.
local function accountRows(data,selected)
    local rows,index={},{}
    for _,m in ipairs(data) do
        if m.finished and m.char~=selected and (m.cr or m.before) and m.b<=3 then
            local r=index[m.char]
            if not r then
                r={name=m.char,shuffle={},arena={}}
                index[m.char]=r
                rows[#rows+1]=r
            end
            for _,v in ipairs(m.players) do if v.me then r.class=v.class or r.class break end end
            local s=m.b==1 and r.shuffle or r.arena
            s.peak=math.max(s.peak or 0,m.cr or 0,m.before or 0)
            if m.cr and (not s.t or L.earlierMatch(s,m)) then s.t,s.id,s.cr=m.t,m.id,m.cr end
        end
    end
    table.sort(rows,function(a,b) return a.name<b.name end)
    return rows
end
local function recordPlayer(s,m,p,side,cr)
    s.n=s.n+1
    if cr and (not s.t or L.earlierMatch(s,m)) then
        s.cr,s.t,s.id,s.spec=cr,m.t,m.id,p.spec or (p.me and m.spec or nil)
    end
    local before=p.before or (p.me and m.before)
    if cr or before then s.peak=math.max(s.peak or 0,cr or 0,before or 0) end
    if m.b==1 then
        local wins,losses=p.wins,p.losses
        if p.me and (not wins or not losses) then wins,losses=m.wins,m.losses end
        if wins and losses then s.w,s.l=s.w+wins,s.l+losses end
    elseif m.result=="Draw" then
        s.draw=(s.draw or 0)+1
    elseif (p.team==0 or p.team==1) and (m.winner==0 or m.winner==1) then
        if p.team==m.winner then s.w=s.w+1 else s.l=s.l+1 end
    elseif (p.me or side) and (m.result=="Win" or m.result=="Loss") then
        if (p.me or side=="with")==(m.result=="Win") then s.w=s.w+1 else s.l=s.l+1 end
    end
end
-- Repeated scoreboard snapshots sometimes supply the exact same row twice.
-- Accept it once only if every field used by the profile agrees.
local profileFields={"team","class","spec","me","damage","healing","cr","before","dc","wins","losses"}
local function sameProfileRow(a,b,char)
    if L.fullName(a.name,char)~=L.fullName(b.name,char) then return false end
    for _,k in ipairs(profileFields) do if a[k]~=b[k] then return false end end
    return true
end
-- Index only the selected identity. GUIDs stay distinct even for identical names.
function L.inspectPlayer(data,key)
    local a={seasons={},years={},games={},with=0,against=0}
    if not key or key=="" then return a end
    for _,m in ipairs(data) do
        local target,me,duplicate,conflict
        for _,p in ipairs(m.players) do
            if p.me then
                if me then conflict=true end
                me=p
            end
            if L.key(p,m.char)==key then
                if target and not sameProfileRow(target,p,m.char) then duplicate=true end
                target=target or p
            end
        end
        if target and not duplicate then
            local p=target
            if m.finished then
                for _,k in ipairs({"damage","healing"}) do
                    if p[k] then
                        a[k]=(a[k] or 0.0)+p[k]
                        a[k.."Count"]=(a[k.."Count"] or 0)+1
                    end
                end
            end
            local cr=L.newRating(p) or (p.me and L.newRating(m) or nil)
            local g={m=m,p=p,cr=cr}
            if p.name and (not a.named or L.earlierMatch(a.named.m,m)) then a.named=g end
            local team=me and me.team or m.scoreSide or m.assignedSide or m.arenaSide
            if not conflict and not p.me and m.b~=1 and team and p.team then
                g.side=team==p.team and "with" or "against"
                a[g.side]=a[g.side]+1
            end
            a.games[#a.games+1]=g
            if m.b~=6 and m.finished then
                local season=m.season or 0
                if not a.seasons[season] then
                    a.seasons[season]={}
                    table.insert(a.years,season)
                end
                local row=a.seasons[season]
                if m.b==1 or m.b==5 then
                    local spec=p.spec or (p.me and m.spec or nil)
                    local k=m.b.."/"..(spec or "Unknown")
                    row[k]=row[k] or {n=0,w=0,l=0,spec=spec,b=m.b}
                    recordPlayer(row[k],m,p,g.side,cr)
                end
                local s=row[m.b] or {n=0,w=0,l=0}
                row[m.b]=s
                recordPlayer(s,m,p,g.side,cr)
            end
        end
    end
    table.sort(a.years,function(x,y) return x>y end)
    table.sort(a.games,function(x,y)
        return L.earlierMatch(y.m,x.m)
    end)
    return a
end
local cyan="00d2ff"
local function dark(x,y,w,h)
    if L.theme.styled then return U.rect(x,y,w,h,unpack(L.theme.tab)) end
    U.rect(x,y,w,h,0,0,0,.62)
end
local function blue(x,y,w,title,fn,tip)
    if L.theme.styled then return B(x,y,w,30,title,fn,true,13,tip) end
    U.rect(x,y,w,30,.04,.54,.96,.97)
    local b=B(x,y,w,30,title,fn,false,13,tip)
    b.skin:Hide()
end
local function expansion(n)
    if n>=41 then return "Midnight",n-40 end
    if n>=38 then return "The War Within",n-37 end
    if n>=34 then return "Dragonflight",n-33 end
    if n>=30 then return "Shadowlands",n-29 end
    if n>=26 then return "Battle for Azeroth",n-25 end
    if n>=19 then return "Legion",n-18 end
    if n>=16 then return "Warlords of Draenor",n-15 end
    return "Earlier seasons",n
end
local function selectPlayer(state,data,query)
    local q=L.fullName((query:gsub("^%s+",""):gsub("%s+$","")))
    if not q then return end
    q=q:lower()
    local qualified=q:find("-",1,true)
    local chosen
    for _,m in ipairs(data) do
        for _,p in ipairs(m.players) do
            local full=L.fullName(p.name,m.char)
            if full and (qualified and full or full:match("^[^-]+") or ""):lower()==q then
                local key=L.key(p,m.char)
                if chosen and chosen~=key then
                    state.message="Several players share that name. Enter Name-Realm." L.refresh() return
                end
                chosen=key
            end
        end
    end
    if chosen then
        f.inspector={key=chosen,bracket=state.bracket,offset=state.offset}
        U.offset=0
    else state.message="No player with that name appears in saved matches." end
    L.refresh()
end
-- A saved scoreboard does not include earned achievements. Only accept
-- completions from the selected GUID or a matching Battle.net snapshot.
local catalog,listener,pending
local function pvpCatalog()
    if catalog then return catalog end
    if not (GetCategoryList and GetCategoryInfo and GetCategoryNumAchievements and GetAchievementInfo) then return end
    local root=GetCategoryInfo(95)
    if not root then return end
    local ids,seen={},{}
    local function add(id)
        while id and id>0 and not seen[id] do
            seen[id]=true
            ids[#ids+1]=id
            id=GetNextAchievement and GetNextAchievement(id)
        end
    end
    for _,cat in ipairs(GetCategoryList()) do
        local name,parent=GetCategoryInfo(cat)
        if cat==95 or parent==95 or name==root then
            for i=1,GetCategoryNumAchievements(cat) do
                local id=GetAchievementInfo(cat,i)
                if id then
                    add(id)
                    while GetPreviousAchievement do
                        id=GetPreviousAchievement(id)
                        if not id or seen[id] then break end
                        add(id)
                    end
                end
            end
        end
    end
    if #ids>0 then catalog=ids end
    return catalog
end
local function guidOf(unit)
    local guid=UnitGUID(unit)
    if not (issecretvalue and issecretvalue(guid)) then return guid end
end
local function readEarned(ids,comparison)
    local earned={}
    for _,id in ipairs(ids) do
        local done
        if comparison then done=GetAchievementComparisonInfo(id)
        else done=select(4,GetAchievementInfo(id)) end
        if done then earned[#earned+1]=id end
    end
    return earned
end
local function readProfile(state,p,remote)
    if state.checked or L.sample then return end
    state.checked=true
    local ids=pvpCatalog()
    if remote and (remote.achievements or remote.completed) then
        local include,seen={},{}
        for _,id in ipairs(ids or {}) do include[id]=true end
        for _,id in ipairs(remote.achievements or {}) do include[id]=true end
        state.earned,state.source={},"Battle.net"
        for _,id in ipairs(remote.completed or remote.achievements) do
            if include[id] and not seen[id] then
                state.earned[#state.earned+1]=id
                seen[id]=true
            end
        end
    end
    if not ids or not p.guid then return end
    if p.guid==guidOf("player") then
        state.earned,state.source=readEarned(ids,false),"Your account"
        return
    end
    if state.earned or not (SetAchievementComparisonUnit and GetAchievementComparisonInfo and CanInspect)
        or (InCombatLockdown and InCombatLockdown()) or (AchievementFrame and AchievementFrame:IsShown()) then return end
    local unit
    for i=0,44 do
        local token=i==0 and "target" or i<=4 and "party"..i or "raid"..(i-4)
        if guidOf(token)==p.guid then
            local ok,allowed=pcall(CanInspect,token)
            if ok and not (issecretvalue and issecretvalue(allowed)) and allowed then unit=token break end
        end
    end
    if not unit then return end
    if not listener then
        listener=CreateFrame("Frame")
        L.watchScript(listener,"OnEvent","Inspector",function(_,_,guid)
            if not pending or (issecretvalue and issecretvalue(guid)) or guid~=pending.key then return end
            local s=pending
            pending=nil
            listener:UnregisterEvent("INSPECT_ACHIEVEMENT_READY")
            if f.inspector~=s then return end
            s.earned,s.source=readEarned(catalog,true),"WoW comparison"
            L.refresh()
        end)
    end
    pending=state
    listener:RegisterEvent("INSPECT_ACHIEVEMENT_READY")
    local ok,started=pcall(SetAchievementComparisonUnit,unit)
    local function stop(silent)
        if pending~=state then return end
        pending=nil
        listener:UnregisterEvent("INSPECT_ACHIEVEMENT_READY")
        if not silent and f.inspector==state then L.refresh() end
    end
    if not ok or started==false then stop(true) else C_Timer.After(6,stop) end
end

function L.drawInspector(state,data,icon,className,historyFor,mapArt)
    if not state.stats or state.revision~=L.revision then
        state.stats=L.inspectPlayer(data,state.key)
        state.revision=L.revision
    end
    local a=state.stats
    local w=math.min(990,U.width-40)
    local x=math.floor((U.width-w)/2)
    local narrow=w<720
    local right=x+w
    local latest=a.games[1]
    local function back()
        if state.history==false then
            state.history=true
            U.offset=0
            L.refresh()
            return
        end
        f.inspector=nil U.offset=state.offset L.refresh()
    end
    B(x,79,84,33,"<  Back",back)
    if not latest then T(x+94,79,w-94,32,"No shared matches") U.finish(140) return end
    local named=a.named or latest
    local p,m=named.p,latest.m
    local key,realm,url=identity(p,named.m)
    local remote=not L.sample and key and L.profiles[key]
    if remote and (type(remote)~="table" or type(remote.updated)~="number" or
        type(remote.season)~="number" or type(remote.ratings)~="table" or
        remote.updated>time()+300 or time()-remote.updated>86400) then remote=nil end
    local season=math.max(remote and remote.season or 0,a.years[1] or 0)
    local rows=a.seasons[season] or {}
    local synced=remote and remote.season==season
    local function matches(b) historyFor({key=state.key,name=p.name},b) end
    state.closed=state.closed or {}
    local closed=state.closed
    local function toggle(title)
        closed[title]=not closed[title]
        L.refresh()
    end
    local start=x+96
    if not narrow then T(start,79,140,33,"Find a player",16) start=start+141 end
    local input=U.input(start,79,right-109-start,p.name,"Player-Realm",function(q) selectPlayer(state,data,q) end,true)
    blue(right-98,80,98,"Search",function() selectPlayer(state,data,input:GetText()) end,"Search saved matches by player name. Include the realm to narrow the results.")
    -- A game loading screen behind dark translucent panels keeps text readable.
    local bg=U.image(x,124,w,802,1472862)
    bg:SetDrawLayer("BACKGROUND",-7)
    bg:SetVertexColor(.3,.49,.42,.94)
    bg:SetTexCoord(.14,.86,.04,.93)
    if not L.theme.styled then U.rect(x,124,w,802,.005,.055,.045,.28) end
    local class=RAID_CLASS_COLORS[p.class]
    U.rect(x+18,142,84,84,class and class.r or .9,class and class.g or .5,class and class.b or .1,1)
    if not icon(p,x+21,145,78,true) then U.image(x+21,145,78,78,134400) end
    T(x+117,139,w-280,29,className(p,true),18,nil,nil,true)
    T(x+117,168,w-280,26,state.message or (remote and remote.description or p.spec or "Unknown spec"),14,nil,"d5d7dc",true)
    T(x+117,195,w-270,25,remote and ("Item level   "..(remote.ilvl or "—")) or "Last seen   "..date("%d %b %Y",m.t),14,nil,"dbdce1")
    T(right-154,137,137,22,remote and "Last updated" or "Shared matches",13,"RIGHT",muted)
    T(right-154,159,137,23,remote and date("%d %b  %H:%M",remote.updated) or #a.games,14,"RIGHT")
    local canSync=url and not L.sample and not key:match("^cn/")
    if canSync then
        blue(right-142,191,125,state.syncSent and "Retry sync" or "Sync now",function()
            state.syncSent=L.launchCheck(p,named.m.char,key)~=nil
            if state.syncSent then L.db.profileRequest=key end
            L.refresh()
        end,"Send this character to the Windows tray helper.\nFirst use requires a Battle.net developer client ID and secret.\nWait for the helper to confirm success, then /reload.")
    end
    local left=x+10
    local width=w-20
    dark(left,240,width,43)
    T(left+10,240,86,43,"Character",15)
    icon(p,left+100,248,27)
    icon(p,left+136,248,27,true)
    blue(left+175,247,122,"Bracket history",function() matches(state.bracket) end)
    if url and not L.sample then
        blue(left+304,247,101,"Check-PvP",function() state.link=not state.link L.refresh() end,"Show the profile link, then press Ctrl+C to copy it.")
    end
    local y=291
    if state.syncSent~=nil then
        dark(left,y,width,60)
        T(left+10,y+3,width-20,25,state.syncSent and "Check sync progress in the Windows system tray." or "Could not send this character to the helper.",14)
        T(left+10,y+29,width-20,25,"Start Alexstrazsas-Addon Helper.exe to retry. Type /reload after sync.",narrow and 12 or 14,nil,muted,true)
        y=y+66
    end
    local controls=narrow and y or 247
    local base=narrow and left or left+412
    if remote then
        blue(base,controls,73,"Gear",function() state.gear=not state.gear L.refresh() end)
        blue(base+80,controls,86,"Talents",function() state.build=not state.build L.refresh() end)
        if narrow then y=y+38 end
    end
    if not remote or narrow or w>=750 then
        T(right-125,remote and controls or 247,104,30,season>0 and "Season "..season or "Unrated",13,"RIGHT",muted)
    end
    if remote and state.gear then
        local gear=remote.gear or {}
        if #gear==0 then T(left+8,y,width-16,32,"No gear returned",14) y=y+36 end
        for i,item in ipairs(gear) do
            local tx=left+((i-1)%2)*width/2
            local ty=y+math.floor((i-1)/2)*31
            dark(tx,ty,width/2-2,29)
            T(tx+8,ty,width/2-72,29,item.slot.."   "..item.name,13,nil,"c68bff",true)
            T(tx+width/2-57,ty,44,29,item.level,13,"RIGHT")
            B(tx,ty,width/2-2,29,nil,nil,nil,nil,item.slot.."   "..item.name)
        end
        y=y+math.ceil(#gear/2)*31+6
    end
    if remote and state.build then
        if remote.build then
            local code=U.input(left,y,width,remote.build,"",function() state.build=nil L.refresh() end,true)
            code:SetFocus() code:HighlightText()
        else T(left+8,y,width-16,33,"No talent code is available for this player.",14) end
        y=y+41
    end
    if state.link then
        local link=U.input(left,y,width,url,"",function() state.link=nil L.refresh() end,true)
        link:SetFocus() link:HighlightText()
        y=y+41
    end
    local function section(title,extra)
        dark(left,y,width,35)
        local paged=title=="PvP achievements" or title=="Shared matches"
        T(left+12,y,width-(paged and 178 or 53),35,title..(extra or ""),16,nil,"c9c9cf",true)
        T(right-34,y,21,35,closed[title] and "+" or "–",20,"CENTER")
        B(left,y,paged and width-159 or width,35,nil,function() toggle(title) end,nil,nil,"Toggle "..title)
        if paged then B(right-32,y,22,35,nil,function() toggle(title) end) end
        y=y+42
        return not closed[title]
    end
    local function page(field,total,size)
        local label=field=="matchPage" and "shared matches" or "PvP achievements"
        local pages=math.max(1,math.ceil(total/size))
        local n=math.min(state[field] or 1,pages)
        if pages>1 then
            local function move(d) state[field]=n+d L.refresh() end
            if n>1 then B(right-167,y-39,33,29,"<",function() move(-1) end,nil,nil,"Previous "..label) end
            T(right-134,y-39,68,29,n.." / "..pages,13,"CENTER",muted)
            if n<pages then B(right-66,y-39,33,29,">",function() move(1) end,nil,nil,"Next "..label) end
        end
        return (n-1)*size+1,math.min(n*size,total)
    end
    readProfile(state,p,remote)
    local earned=state.earned
    if section("PvP achievements",earned and ("   "..#earned.."   /   "..state.source) or "") then
        if not earned or #earned==0 then
            dark(left,y,width,42)
            local msg=earned and "No PvP achievements found in this snapshot." or
                pending==state and "Reading PvP achievements…" or
                canSync and "Start the Windows helper, then click Sync now to load Battle.net achievements." or "Achievements unavailable for this player."
            T(left+10,y,width-20,42,msg,narrow and 12 or 14,nil,muted)
            y=y+49
        else
            local cols=narrow and 1 or 2
            local span=width/cols
            local first,last=page("achievementPage",#earned,cols*2)
            for i=first,last do
                local _,title,_,_,_,_,_,desc,_,texture=GetAchievementInfo(earned[i])
                title=title or ("Achievement #"..earned[i])
                local tx=left+(i-first)%cols*span
                local ty=y+math.floor((i-first)/cols)*59
                dark(tx,ty,span-2,56)
                if texture then U.image(tx+7,ty+6,44,44,texture) end
                T(tx+61,ty+3,span-73,24,title,15)
                T(tx+61,ty+27,span-73,23,desc or "",12,nil,muted)
                B(tx,ty,span-2,56,nil,nil,nil,nil,title.."\n"..(desc or ""))
            end
            y=y+math.ceil((last-first+1)/cols)*59+7
        end
    end
    if section("Shared matches","   "..#a.games.."   /   All brackets") then
        local first,last=page("matchPage",#a.games,8)
        local mapX=left+(narrow and 8 or 66)
        local modeX=right-(narrow and 372 or 445)
        local sideX=right-(narrow and 270 or 325)
        local resultX=right-(narrow and 207 or 248)
        local dateX=right-(narrow and 129 or 155)
        local function line(map,mode,side,outcome,stamp,color,header)
            local h=header and 24 or 37
            local size=narrow and 12 or 14
            T(mapX,y,modeX-mapX-6,h,map,size,nil,header and muted or nil,true)
            T(modeX,y,sideX-modeX-4,h,mode,size,nil,muted,true)
            T(sideX,y,resultX-sideX-4,h,side,size,nil,header and muted or nil)
            T(resultX,y,dateX-resultX-4,h,outcome,size,nil,color,true)
            T(dateX,y,right-dateX-17,h,stamp,size,"RIGHT",muted,true)
        end
        line("Map","Bracket","Side","Your result","Date",muted,true)
        y=y+25
        for i=first,last do
            local g=a.games[i]
            local game=g.m
            dark(left,y,width,37)
            if not narrow then mapArt(game.map,left+5,y+5,53,27) end
            local side=g.side=="with" and "Ally" or g.side=="against" and "Enemy" or g.p.me and "You" or game.b==1 and "Lobby" or "—"
            local result=game.finished and game.result or "Incomplete"
            line(L.mapName(game.map),L.brackets[game.b],side,result,date("%d %b %y  %H:%M",game.t),
                result=="Win" and green or result=="Loss" and red or muted)
            B(left,y,width,37,nil,function()
                L.openEncounter(state,game)
            end,nil,nil,"Open scoreboard\n"..game.char.."   /   "..L.mapName(game.map))
            y=y+39
        end
        y=y+7
    end
    local cw=(width-16)/3
    local function card(i,b,k,s,live,spec)
        local cx=left+(i-1)%3*(cw+8)
        local cy=y+math.floor((i-1)/3)*189
        local v=live or s or {}
        local peak,last,record
        for n,r in pairs(a.seasons) do
            local z=r[k]
            if z and z.peak then
                if n==season then peak=z.peak elseif n==season-1 then last=z.peak end
                record=math.max(record or 0,z.peak)
            end
        end
        dark(cx,cy,cw,107)
        if spec then icon({class=p.class,spec=spec},cx+8,cy+7,23,true) end
        T(cx+(spec and 32 or 3),cy+3,cw-(spec and 37 or 6),29,spec or L.brackets[b].." Rating",15,"CENTER",spec and class and class.colorStr:sub(3) or "c6c7cb")
        T(cx,cy+29,cw,35,v.cr or "—",24,"CENTER",cyan)
        local draws=v.draw or 0
        local games=(v.w or 0)+(v.l or 0)+draws
        if games>0 then
            local extra=draws>0 and ("  "..draws.." D") or ""
            T(cx,cy+66,cw,23,"|cff"..green..v.w.." W|r    |cff"..red..v.l.." L|r"..extra.."    "..("%.0f%%"):format(v.w*100/games),13,"CENTER",nil,true)
            local len=cw*.6
            if v.w>0 then U.rect(cx+cw*.2,cy+94,len*v.w/games,3,.26,.89,.55,1) end
            if v.l>0 then U.rect(cx+cw*.2+len*v.w/games,cy+94,len*v.l/games,3,.95,.3,.36,1) end
        else T(cx,cy+67,cw,25,v.cr and L.rank(v.cr) or "No data",13,"CENTER",muted) end
        dark(cx,cy+111,cw,70)
        local function metric(line,label,value)
            T(cx+14,cy+113+line*21,cw-82,22,label,13,nil,"c6c7cb")
            T(cx+cw-70,cy+113+line*21,54,22,value or "—",14,"RIGHT")
        end
        metric(0,"Season",peak)
        metric(1,"Last season",last)
        metric(2,"Record",record)
        B(cx,cy,cw,181,nil,function() matches(b) end,nil,nil,
            (live and "Blizzard rating" or "Last rating seen").."\nSeason and record are peaks from saved games.\nClick for shared history")
    end
    for i,b in ipairs(order) do card(i,b,b,rows[b],synced and remote.ratings[b]) end
    y=y+196
    if section("Check PvP",synced and "     /     Blizzard + saved games" or "     /     Saved games") then
        dark(left,y,width,65)
        local function metric(i,label,value,color)
            local col=width/4
            T(left+i*col,y+4,col,24,label,13,"CENTER",muted)
            T(left+i*col,y+27,col,30,value,17,"CENTER",color)
        end
        metric(0,"Together",a.with,"ae8aff")
        metric(1,"Against",a.against,cyan)
        metric(2,"Avg damage",a.damage and ("%.1fM"):format(a.damage/a.damageCount/1e6) or "—")
        metric(3,"Avg healing",a.healing and ("%.1fM"):format(a.healing/a.healingCount/1e6) or "—")
        y=y+78
    end
    for _,b in ipairs({1,5}) do
        if section(b==1 and "Shuffle" or "Blitz") then
            local specs,seen={},{}
            local function include(k)
                if not seen[k] then specs[#specs+1]=k seen[k]=true end
            end
            for _,r in pairs(a.seasons) do for k,s in pairs(r) do if s.b==b then include(k) end end end
            local live=synced and remote.specs or {}
            for k,v in pairs(live) do if v.b==b then include(k) end end
            table.sort(specs)
            for i,k in ipairs(specs) do card(i,b,k,rows[k],live[k],k:match("/(.+)")) end
            if #specs==0 then
                dark(left,y,width,40)
                T(left+14,y,width-30,40,"No recorded specializations",14,nil,muted)
                y=y+51
            else y=y+math.ceil(#specs/3)*189+5 end
        end
    end
    local prior,show
    for _,n in ipairs(a.years) do
        local title,num=expansion(n)
        if title~=prior then prior=title show=section(title) end
        if show then
            local best,bracket
            for b=1,5 do
                local z=a.seasons[n][b]
                if z and z.peak and (not best or z.peak>best) then best,bracket=z.peak,b end
            end
            dark(left,y,width,62)
            local badge=L.rankIcon(best)
            if badge then U.image(left+10,y+5,52,52,badge) end
            T(left+76,y+4,width-95,26,(best and L.rank(best) or "Unrated").."   /   Season "..num,16)
            T(left+76,y+30,width-95,25,best and (L.brackets[bracket].."    ·    Highest recorded rating   "..best) or "No recorded rating",14,nil,muted)
            y=y+67
        end
    end
    if p.me then
        a.alts=a.alts or accountRows(data,m.char)
        if section("Alts","   ("..#a.alts..")") then
            local span=math.min(86,(width-200)/4)
            local start=right-10-4*span
            dark(left,y,width,50)
            T(left+10,y,start-left-15,50,"Saved characters",14,nil,muted)
            T(start,y,2*span,25,"Shuffle",14,"CENTER")
            T(start+2*span,y,2*span,25,"Arena",14,"CENTER")
            for j=0,3 do T(start+j*span,y+25,span,25,j%2==0 and "Peak" or "Latest",13,"CENTER",muted,true) end
            y=y+51
            for _,alt in ipairs(a.alts) do
                dark(left,y,width,36)
                icon(alt,left+6,y+5,26)
                T(left+40,y,start-left-44,36,className(alt,true),14,nil,nil,true)
                for j,s in ipairs({alt.shuffle,alt.arena}) do
                    local sx=start+(j-1)*2*span
                    U.rect(sx,y,span,36,.4,.34,.82,.16)
                    U.rect(sx+span,y,span,36,.85,.55,.18,.1)
                    T(sx,y,span,36,s.peak,14,"CENTER","a9a8ff")
                    T(sx+span,y,span,36,s.cr,14,"CENTER","efbd60")
                end
                B(left,y,width,36,nil,nil,nil,nil,"Peak and latest ratings use saved matches. Arena includes 2v2 and 3v3.")
                y=y+38
            end
            y=y+8
        end
    end
    U.finish(y+12)
end
