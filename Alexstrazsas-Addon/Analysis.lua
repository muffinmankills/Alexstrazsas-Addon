local _,L=...
L.f={b=L.defaultBracket,tab=1,chars={},period="This season",cr=true,mmr=true,min=3,search=""}
function L.reset()
    local f=L.f
    f.profileReturn=nil
    for _,k in ipairs({"spec","specClass","map","result","class","enemySpec","enemySpecClass","size","from","to","profile","selected","detail","sort","season","side"}) do f[k]=nil end
    f.search,f.page,f.chars,f.period="",1,{},"This season"
    f.min=3
    f.playerSide,f.playerMinimum,f.playerObjective=nil,1,nil
    f.scope=nil
    f.window,f.byGame,f.changes,f.trendSkip=0,false,false,0
end
L.reset()
function L.selectCharacter(name,spec)
    local f=L.f
    f.chars=name and {[name]=true} or {}
    f.spec,f.specClass=spec,nil
end
function L.resetBracket()
    local chars=L.f.chars
    L.reset()
    L.f.chars=chars
end
function L.setScope(scope)
    local f=L.f
    if f.scope~=scope then
        f.scope,f.map,f.size,f.spec,f.specClass=scope,nil,nil,nil,nil
    end
end
function L.switchTab(tab)
    local f=L.f
    L.setScope(nil)
    f.tab,f.profile,f.search=tab,nil,""
    if tab==1 then f.from,f.to=nil,nil end
end
-- Captured round counters use the original raw key. For cross-match
-- lookups qualify short names with the recorder's realm if no GUID exists.
function L.fullName(name,recordedOn)
    if not name or name=="" then return end
    local short,realm=name:match("^([^-]+)%-(.+)$")
    if not short then
        short=name
        realm=recordedOn and recordedOn:match("^[^-]+%-(.+)$")
    end
    if not realm then return short end
    return short.."-"..realm:gsub("’",""):gsub("[%s'%-]","")
end
function L.key(p,recordedOn)
    if p.guid then return p.guid end
    if recordedOn then return L.fullName(p.name,recordedOn) end
    return p.name
end
-- A scoreboard can lose rows when players leave. Only trust a complete,
-- balanced roster for format-specific statistics and composition records.
local expected={[2]=2,[3]=3,[4]=10,[5]=8}
function L.rosterSize(m)
    local size=#m.players/2
    if m.b==6 then
        if size~=2 and size~=3 then return end
    elseif size~=expected[m.b] then return end
    local seen,counts,recorder={}, {[0]=0,[1]=0},false
    for _,p in ipairs(m.players) do
        if p.me and recorder then return end
        if p.me then recorder=true end
        local key=L.key(p,m.char)
        if not key or seen[key] or not counts[p.team] then return end
        if p.name then
            local name=L.fullName(p.name,m.char)
            if name then
                local alias="name:"..name
                if seen[alias] and (not p.guid or seen[alias]==true) then return end
                seen[alias]=p.guid or true
            end
        end
        seen[key]=true
        counts[p.team]=counts[p.team]+1
    end
    if counts[0]==size and counts[1]==size then return size end
end
function L.roundTeam(players,allies)
    if #players~=6 or type(allies)~="table" then return end
    local seen,side,n,me,recorder={},{},0,false
    local names={}
    for _,p in ipairs(players) do
        if p.name then
            local prior=names[p.name]
            if prior and (not prior.guid or not p.guid or allies[p.name]) then return end
            names[p.name]=p
        end
        if p.me then
            if recorder then return end
            recorder=true
        end
        local key=L.key(p)
        if not key or key=="" or seen[key] then return end
        seen[key]=true
        local token=allies[key] and key or p.name
        if token and allies[token] then
            if side[token] then return end
            side[token]=true
            side[p]=true
            n=n+1
            if p.me then me=true end
        end
    end
    if n==3 and me then
        for key,v in pairs(allies) do if v and not side[key] then return end end
        return side
    end
end
function L.contains(s,q) return (s or ""):lower():find(q:lower(),1,true)~=nil end
function L.validDate(value)
    local year,month,day=value:match("^(%d%d%d%d)%-(%d%d)%-(%d%d)$")
    if not year or year=="0000" then return false end
    year,month,day=tonumber(year),tonumber(month),tonumber(day)
    local leap=year%4==0 and (year%100~=0 or year%400==0)
    local days=({31,leap and 29 or 28,31,30,31,30,31,31,30,31,30,31})[month]
    return days~=nil and day>=1 and day<=days
end
local function nameMatches(p,f,char)
    local q=f.search
    if q=="" then return true end
    if q:find("^%s") or q:find("%s$") then q=q:match("^%s*(.-)%s*$") end
    if L.contains(p.name,q) then return true end
    if not p.name then return false end
    local full=L.fullName(p.name,char)
    if not full then return false end
    if q:find("-",1,true) and L.contains(full,L.fullName(q) or q) then return true end
    -- A realm alone may include punctuation (Azjol-Nerub) or be omitted
    -- from local scoreboard names. Compare only against the realm portion.
    local realm=full:match("^[^-]+%-(.+)$")
    if not realm then return false end
    local token=q:gsub("’",""):gsub("[%s'%-]","")
    return token~="" and L.contains(realm,token)
end
-- A missing scoreboard can leave a specialization without its class. Resolve
-- only names unique across the client's classes, never from the current roster.
local owners
function L.filterClass(class,spec)
    if class and class~="" and class~="UNKNOWN" then return class end
    if not spec or spec=="" then return "" end
    if not owners then
        if not (C_CreatureInfo and C_CreatureInfo.GetClassInfo and C_SpecializationInfo
            and C_SpecializationInfo.GetNumSpecializationsForClassID and GetSpecializationInfoForClassID) then return "" end
        local catalog={}
        for id=1,13 do
            local info=C_CreatureInfo.GetClassInfo(id)
            local token=info and info.classFile
            if token then
                for i=1,C_SpecializationInfo.GetNumSpecializationsForClassID(id) or 0 do
                    for sex=2,3 do
                        local _,name=GetSpecializationInfoForClassID(id,i,sex)
                        if name and name~="" then
                            if catalog[name]==nil then catalog[name]=token
                            elseif catalog[name]~=token then catalog[name]=false end
                        end
                    end
                end
            end
        end
        owners=catalog
    end
    return owners[spec] or ""
end
local function includePlayer(p,f,char)
    if f.tab~=3 then return true end
    local class=L.filterClass(p.class,p.spec)
    return ((not f.class or class==f.class) and
        (not f.enemySpec or (p.spec==f.enemySpec and (not f.enemySpecClass or class==f.enemySpecClass)))
        and nameMatches(p,f,char))
end
function L.recordGames(games)
    local groups={with={},against={}}
    local now,season=time(),L.currentSeason()
    for _,g in ipairs(games) do
        local m,p=g.m,g.p
        if not p.me and m.finished and L.matches(m,L.f,now,season) and includePlayer(p,L.f,m.char) then
            if m.b==1 then
                for i=#m.rounds,1,-1 do
                    local round=m.rounds[i]
                    local allies=L.roundTeam(m.players,round.allies)
                    if allies and round.result then
                        local list=groups[allies[p] and "with" or "against"]
                        list[#list+1]={m=m,p=p,round=round,number=i}
                    end
                end
            elseif g.side and m.result then
                local list=groups[g.side]
                list[#list+1]=g
            end
        end
    end
    return groups
end
function L.category(b)
    return (b==4 or b==5) and "Battlegrounds" or "Arenas"
end
function L.inBracket(b,f)
    if f.scope then return L.category(b)==f.scope end
    return b==f.b
end
function L.recorderClass(m)
    if m.players then
        for _,p in ipairs(m.players) do if p.me then return L.filterClass(p.class,m.spec) end end
    end
    return L.filterClass(nil,m.spec)
end
function L.matches(m,f,now,season)
    if not L.inBracket(m.b,f) or (next(f.chars) and not f.chars[m.char]) or (f.map and L.mapName(m.map)~=f.map)
        or (f.spec and (m.spec~=f.spec or (f.specClass and L.recorderClass(m)~=f.specClass)))
        or (f.size and L.rosterSize(m)~=f.size)
        or (f.result and (m.finished~=false and m.result or "Incomplete")~=f.result) then return false end
    if f.period=="This season" then
        if season and season>0 then
            if m.season~=season then return false end
        elseif not L.sample then return false end
    end
    if (f.period=="Session" or f.period=="Week" or f.period=="Month") and m.t>now then return false end
    if f.period=="Session" and m.t<L.session then return false end
    if f.period=="Week" and m.t<now-604800 or f.period=="Month" and m.t<now-2592000 then return false end
    if f.season and m.season~=f.season then return false end
    if f.from or f.to then
        local d=date("%Y-%m-%d",m.t)
        if f.from and d<f.from or f.to and d>f.to then return false end
    end
    if f.profile or (f.tab~=3 and f.search~="") then
        for _,p in ipairs(m.players) do
            if (not f.profile or L.key(p,m.char)==f.profile) and nameMatches(p,f,m.char) then return true end
        end
        return false
    end
    return true
end
local function bucket(t,k)
    if not t[k] then t[k]={name=k,n=0,w=0,l=0,draw=0,ws=0,ls=0,bw=0,bl=0,rw=0,rl=0} end
    return t[k]
end
local function add(s,k,v)
    if v then
        s[k]=(s[k] or 0)+v
        local count=k.."N"
        s[count]=(s[count] or 0)+1
    end
end
function L.mmrText(m)
    local n=L.mmrValue(m)
    if n and n~=m.mmr then return "Team "..n end
    return n
end
local function ratings(s,m)
    if m.dc then s.dc=(s.dc or 0)+m.dc s.dcN=(s.dcN or 0)+1 end
    if m.dm then s.dm=(s.dm or 0)+m.dm s.dmN=(s.dmN or 0)+1 end
    s.cr,s.mmr=m.cr,L.mmrValue(m)
    s.teamMMR=s.mmr and s.mmr~=m.mmr
    local pre=not s.teamMMR and m.pre
    if m.before or s.cr then s.crPeak=math.max(s.crPeak or 0,m.before or 0,s.cr or 0) end
    if pre or s.mmr then s.mmrPeak=math.max(s.mmrPeak or 0,pre or 0,s.mmr or 0) end
end
local function tally(s,result,m,summary)
    if m then
        if summary then ratings(s,m)
        elseif m.dc then s.dc=(s.dc or 0)+m.dc s.dcN=(s.dcN or 0)+1 end
    end
    if not result then return end
    s.n=s.n+1
    local win,loss=result=="Win",result=="Loss"
    s.w,s.l=s.w+(win and 1 or 0),s.l+(loss and 1 or 0)
    s.ws,s.ls=win and s.ws+1 or 0,loss and s.ls+1 or 0
    if s.ws>s.bw then s.bw=s.ws end
    if s.ls>s.bl then s.bl=s.ls end
    if not m then return end
    if summary then
        add(s,"dc"..result,m.dc)
        add(s,"dm"..result,m.dm)
    end
    if m.seconds then add(s,"duration",m.seconds) end
    if m.b==1 and m.wins and m.losses then
        s.rw,s.rl=s.rw+m.wins,s.rl+m.losses
    end
end
local averages={"dc","dm","dcWin","dmWin","dcLoss","dmLoss","dcDraw","dmDraw","duration","personalMMR","groupMMR"}
-- Percentages are only read after the full filtered history has been tallied.
local function finishRates(s)
    s.draw=s.n-s.w-s.l
    if s.n>0 then s.rate=s.w*100/s.n end
    if s.rw+s.rl>0 then s.rr=s.rw*100/(s.rw+s.rl) end
end
local function finalize(s)
    finishRates(s)
    for _,k in ipairs(averages) do
        if s[k] then s[k.."Avg"]=s[k]/s[k.."N"] end
    end
end
local playerFields={"damage","healing","kb","deaths"}
local function collectPlayerStats(s,p)
    for _,k in ipairs(playerFields) do
        local value=p[k]
        if type(value)=="number" and value>=0 then add(s,k,value+0.0) end
    end
    local counted
    for _,stat in ipairs(p.stats or {}) do
        local name=stat.name
        if name and name~="?" and type(stat.value)=="number" and stat.value>=0
            and not (counted and counted[name]) then
            counted=counted or {}
            counted[name]=true
            s.objectives=s.objectives or {}
            local entry=s.objectives[name] or {}
            s.objectives[name]=entry
            add(entry,"value",stat.value+0.0)
        end
    end
end
local function composition(out,m,r,size,ambiguous,directoryOnly)
    local allies=r and L.roundTeam(m.players,r.allies)
    if r and not allies then return end
    local team,recorder
    for _,p in ipairs(m.players) do
        if p.me then
            if recorder then return end
            recorder,team=true,p.team
        end
    end
    team=team or m.scoreSide or m.assignedSide or m.arenaSide
    if not r and not team then return end
    local counted={}
    local a,b
    if not directoryOnly and (r or (size and recorder)) then a,b={},{} end
    for _,p in ipairs(m.players) do
        if not p.me then
            local key=L.key(p,m.char)
            local side
            if r and key then side=allies[p] and "with" or "against"
            elseif not r and p.team then side=p.team==team and "with" or "against" end
            if side and key and not counted[key] and not (ambiguous and ambiguous[key]) then
                counted[key]=true
                local row=out.players[key]
                local result=m.result
                local credit=m
                if r then result,credit=r.result,nil end
                if row and includePlayer(p,L.f,m.char) then
                    local s=bucket(row,side)
                    tally(s,result,credit)
                    -- Shuffle totals cover both sides of the entire lobby.
                    if L.f.tab==3 and result then
                        s.lastSpec=p.spec or s.lastSpec
                        if not r then collectPlayerStats(s,p) end
                    end
                end
                if a then
                    local t=side=="with" and a or b
                    t[#t+1]=(p.spec or "?").." "..(p.class or "?")
                end
            end
        end
    end
    if not a then return end
    for side,t in pairs({With=a,Against=b}) do
        if #t>0 then
            table.sort(t)
            local s=bucket(out.comps,side.."   "..table.concat(t,"  +  "))
            s.side=side
            if r then tally(s,r.result) else tally(s,m.result,m) end
        end
    end
end
function L.currentSeason()
    if not GetCurrentArenaSeason then return end
    local ok,season=pcall(GetCurrentArenaSeason)
    if ok and (not issecretvalue or not issecretvalue(season)) and (not canaccessvalue or canaccessvalue(season))
        and type(season)=="number" and season>=0 and season<math.huge and season==math.floor(season) then return season end
end
function L.earlierMatch(a,b)
    if a.t==b.t then return (a.id or "")<(b.id or "") end
    return a.t<b.t
end
function L.analyze(data,rosters,directoryOnly)
    local f=L.f
    local out={rows={},players={},maps={},comps={},specs={},series={},sizes={},total=bucket({},"Overall")}
    for _,name in ipairs(L.mapsFor(f.scope and (f.scope=="Arenas" and 1 or 5) or f.b)) do
        if not f.map or f.map==name then bucket(out.maps,name) end
    end
    local now=time()
    local season=L.currentSeason()
    out.season=season
    local earlier=L.earlierMatch
    local last,unordered
    local rolling=f.period=="Week" or f.period=="Month" or f.period=="Session"
    for _,m in ipairs(data) do
        if rolling and m.t>now and (not out.expires or m.t<out.expires) then out.expires=m.t end
        if L.matches(m,f,now,season) then
            if last and not unordered and earlier(m,last) then unordered=true end
            out.rows[#out.rows+1]=m
            last=m
        end
    end
    if unordered then table.sort(out.rows,earlier) end
    local window=f.period=="Week" and 604800 or f.period=="Month" and 2592000
    if window and out.rows[1] then out.expires=math.min(out.expires or math.huge,out.rows[1].t+window+1) end
    local function encounters(m,size)
        local seen,ambiguous={}
        for _,p in ipairs(m.players) do
            local key=L.key(p,m.char)
            local old=seen[key]
            if old then
                if old.team~=p.team or old.class~=p.class or old.spec~=p.spec or old.me~=p.me
                    or L.fullName(old.name,m.char)~=L.fullName(p.name,m.char) then
                    ambiguous=ambiguous or {}
                    ambiguous[key]=true
                    seen[key]=false
                end
            elseif key and old==nil then seen[key]=p end
        end
        for key,p in pairs(seen) do
            if p and not p.me and includePlayer(p,f,m.char) then
                local u=out.players[key]
                if not u then
                    u={name="Unknown",n=0}
                    out.players[key]=u
                    bucket(u,"with")
                    bucket(u,"against")
                end
                u.key,u.class,u.spec=key,p.class or u.class,p.spec or u.spec
                if p.name then u.name,u.recordedOn=p.name,m.char end
                u.first,u.last,u.n=u.first or m.t,m.t,u.n+1
            end
        end
        if m.b==1 then
            if m.finished~=false then
                for _,r in ipairs(m.rounds) do composition(out,m,r,nil,ambiguous,directoryOnly) end
            end
        elseif m.result and m.finished~=false then composition(out,m,nil,size,ambiguous,directoryOnly) end
    end
    for _,m in ipairs(out.rows) do
        local size=m.result and ((rosters~=false and not directoryOnly) or m.b==6) and L.rosterSize(m)
        if rosters~=false then encounters(m,size) end
        if m.result and m.finished~=false then
            tally(out.total,m.result,m,true)
            tally(bucket(out.maps,L.mapName(m.map)),m.result,m)
            tally(bucket(out.specs,m.spec or "Unknown"),m.result,m)
            if m.b==6 and size then tally(bucket(out.sizes,size),m.result,m) end
        elseif m.finished then
            ratings(out.total,m)
        end
        if m.b~=6 and m.finished then
            local value=L.mmrValue(m)
            if value then add(out.total,value==m.mmr and "personalMMR" or "groupMMR",value) end
            local k=m.char..((m.b==1 or m.b==5) and (" / "..(m.spec or "?")) or "")
            if f.scope then k=k.." / "..L.brackets[m.b] end
            local s=bucket(out.series,k)
            s.points=s.points or {}
            s.points[#s.points+1]=m
            tally(s,m.result,m,true)
        end
    end
    finalize(out.total)
    for _,s in pairs(out.series) do finalize(s) end
    for _,group in ipairs({out.specs,out.maps,out.comps,out.sizes}) do
        for _,s in pairs(group) do
            finishRates(s)
            if s.dc then s.dcAvg=s.dc/s.dcN end
            if s.duration then s.durationAvg=s.duration/s.durationN end
        end
    end
    local sides={"with","against"}
    for _,p in pairs(out.players) do
        for _,side in ipairs(sides) do
            local s=p[side]
            finishRates(s)
            p[side.."Rate"]=s.rate
            if s.dc then s.dcAvg=s.dc/s.dcN end
            if f.tab==3 and s.n>0 then
                for _,k in ipairs(playerFields) do
                    if s[k] then s[k.."Avg"]=s[k]/s[k.."N"] end
                end
            end
        end
    end
    return out
end
local tiers={{2300,"Elite"},{2100,"Duelist"},{1950,"Rival II"},{1800,"Rival I"},{1600,"Challenger II"},{1400,"Challenger I"},{1200,"Combatant II"},{1000,"Combatant I"}}
function L.nextRank(cr,rank)
    if not cr then return end
    -- A retained tier can still be active just below its promotion threshold.
    if rank then
        for i,tier in ipairs(tiers) do
            if rank==tier[2] and (i==1 or cr<tiers[i-1][1]) then
                if i==1 then return end
                local target=tiers[i-1][1]
                return tiers[i-1][2],target,math.max(0,math.min(1,(cr-tier[1])/(target-tier[1])))
            end
        end
    end
    local floor=0
    for i=#tiers,1,-1 do
        local target=tiers[i][1]
        if cr<target then return tiers[i][2],target,math.max(0,(cr-floor)/(target-floor)) end
        floor=target
    end
end
function L.rank(cr,m)
    if not cr then return "—" end
    if m and m.tierName and m.tierCR==cr then
        -- Older records can contain the full bracket and tier prefix.
        return m.tierName:match(".* %- (.+)$") or m.tierName
    end
    for _,tier in ipairs(tiers) do if cr>=tier[1] then return tier[2] end end
    return "Unranked"
end
-- PvpTier.RankIcon, Retail 12.1.7.71586. Divisions share a badge.
local badges={["Unranked"]=2023043,["Combatant I"]=2023045,["Combatant II"]=2023045,
    ["Challenger I"]=2023047,["Challenger II"]=2023047,["Rival I"]=2023049,
    ["Rival II"]=2023049,Duelist=2023051,Elite=2023053}
function L.rankIcon(cr,m)
    if not cr then return end
    if m and m.tierCR==cr and m.tierIcon and m.tierIcon>0 then return m.tierIcon end
    local name=L.rank(cr,m)
    return badges[name] or badges[name:match(".* %- (.+)$")] or badges[L.rank(cr)]
end
-- Character achievement criteria span specs and are independent of match filters.
local goals={
    [1]={name="Legend",target=100,[41]=61190,[42]=62932,tint={1,.52,.25}},
    [3]={name="Gladiator",target=50,[41]=61188,[42]=62930},
    [5]={name="Strategist",target=25,[41]=61194,[42]=62950,tint={.55,1,.42}},
}
local function readable(v)
    if not issecretvalue or not issecretvalue(v) then return v end
end
local function readGoal(guid,season,g)
    local id=g[season]
    if not id then return end
    local actual,_,_,_,_,_,_,_,_,icon,_,_,mine=GetAchievementInfo(id)
    if readable(actual)~=id then return end
    local _,_,complete,n,required=GetAchievementCriteriaInfo(id,1)
    if issecretvalue and issecretvalue(required) then return end
    n,icon=readable(n),readable(icon)
    -- Only the criterion supplies the count. Accept corrections including zero.
    if type(n)~="number" or n<0 or n>g.target or n~=math.floor(n)
        or (required and required~=0 and required~=g.target) then return end
    local key=guid..":"..id
    local old=L.db.titleProgress[key]
    local earned=n==g.target
    if earned then
        if readable(mine)==nil or readable(complete)==nil then return end
        if mine~=true or complete~=true then
            -- A shared completion does not establish a personal win count.
            L.db.titleProgress[key]=nil
            return old~=nil
        end
    end
    if type(old)=="table" then
        if type(icon)~="number" then icon=old.icon end
        if old.count==n and old.icon==icon and old.verified==earned then return end
    end
    L.db.titleProgress[key]={count=n,icon=type(icon)=="number" and icon or nil,verified=earned}
    return true
end
function L.syncTitles()
    if not GetAchievementInfo or not GetAchievementCriteriaInfo or not GetCurrentArenaSeason or InCombatLockdown() then return end
    local season=L.currentSeason()
    local ok,guid=pcall(UnitGUID,"player")
    if not ok or not readable(guid) or (canaccessvalue and not canaccessvalue(guid))
        or type(guid)~="string" or not guid:find("%S") or not season then return end
    local changed=false
    for _,g in pairs(goals) do
        local ok,updated=pcall(readGoal,guid,season,g)
        if ok and updated then changed=true end
    end
    return changed
end
function L.titleProgress(m)
    local g=goals[m.b]
    if not g then return end
    local id=g[m.season]
    local record=not L.sample and id and m.guid and L.db.titleProgress[m.guid..":"..id]
    local count
    -- Pre-1.6.10 full counters could be inferred from unrelated titles.
    -- Hide them until a personal criterion replaces them on character login.
    if type(record)=="table" and type(record.count)=="number" and record.count>=0
        and record.count==math.floor(record.count) and (record.count<g.target or
        (record.count==g.target and record.verified==true)) then
        count=record.count
    end
    if L.sample then count=0 end
    local earned=count==g.target
    local label=g.name.." wins"
    local value=(count or "—").."/"..g.target
    local tip=label.."   "..value.."\n"..(m.b==1 and "Elite rounds won" or "Elite matches won").." this season across specs"
    if not count then tip=tip.."\nProgress unavailable. Log in on this character to update." end
    -- Gladiator keeps the crest's original purple. Only Legend and Strategist recolor it.
    return {name=g.name,label=label,value=value,tip=tip,earned=earned,tint=earned and g.tint,
        icon=earned and badges.Elite}
end
function L.newRating(p)
    if p.cr~=nil then return p.cr end
    if p.before and p.dc then return p.before+p.dc end
end
function L.boardRows(m,key,desc)
    local rows,order={},{}
    for i,p in ipairs(m.players) do rows[i],order[p]=p,i end
    if key then
        local objective=key:match("^objective:(.+)")
        local function value(p)
            if key=="cr" then return L.newRating(p) end
            if key=="arenaMMR" then return L.teamMMR(m,p.team) end
            if not objective then return p[key] end
            if not p.stats then return end
            for _,a in ipairs(p.stats) do if a.name==objective then return a.value end end
        end
        table.sort(rows,function(a,b)
            local x,y=value(a),value(b)
            if x==y then return order[a]<order[b] end
            if x==nil then return false end
            if y==nil then return true end
            if desc then return x>y end
            return x<y
        end)
    end
    return rows
end
-- Rating columns repeat heavily. Sort distinct values once, then emit
-- equal ratings newest first. Missing readings always follow real zeroes.
local function ratingOrder(source,key,desc)
    local bins,values,unknown={},{},{}
    local function append(m)
        local value=m[key]
        if key=="mmr" then value=L.mmrValue(m) end
        local group=unknown
        if value~=nil then
            group=bins[value]
            if not group then
                group={}
                bins[value]=group
                values[#values+1]=value
            end
        end
        group[#group+1]=m
    end
    -- Match date sorting, including stable ID order for equal timestamps.
    local last=#source
    while last>0 do
        local first=last
        while first>1 and source[first-1].t==source[last].t do first=first-1 end
        for i=first,last do append(source[i]) end
        last=first-1
    end
    table.sort(values)
    local rows={}
    for i=1,#values do
        local group=bins[values[desc and #values-i+1 or i]]
        for j=1,#group do rows[#rows+1]=group[j] end
    end
    for i=1,#unknown do rows[#rows+1]=unknown[i] end
    return rows
end
-- The analysis owns its sort cache. Replacing it on a filter or data change
-- releases the old lists, and switching sort replaces only that source's order.
function L.playerRecords(out,side,minimum,objective,sort,desc)
    local cache=out.playerRecords
    if cache and cache.side==side and cache.minimum==minimum and cache.objective==objective
        and cache.sort==sort and cache.desc==desc then return cache.rows,cache.names,cache.selected end
    local records,names,seen={},{},{}
    for key,u in pairs(out.players) do
        local s=u[side]
        if s.n>=minimum then
            local row={key=key,name=u.name,class=u.class,spec=s.lastSpec,recordedOn=u.recordedOn,
                n=s.n,rate=s.rate,w=s.w,l=s.l,draw=s.draw,stats=s,recordSide=side}
            for _,k in ipairs(playerFields) do row[k.."Avg"]=s[k.."Avg"] end
            records[key]=row
            for name in pairs(s.objectives or {}) do
                if not seen[name] then names[#names+1]=name seen[name]=true end
            end
        end
    end
    table.sort(names)
    local selected=seen[objective] and objective or names[1]
    if selected then
        for _,row in pairs(records) do
            local entry=row.stats.objectives and row.stats.objectives[selected]
            if entry then row.objectiveAvg=entry.value/entry.valueN end
        end
    end
    local rows=L.list(records,sort or "n",not sort or desc)
    out.playerRecords={side=side,minimum=minimum,objective=objective,sort=sort,desc=desc,
        rows=rows,names=names,selected=selected}
    return rows,names,selected
end
function L.sorted(out,source,key,desc)
    local cache=out.orders or {}
    out.orders=cache
    local entry=cache[source]
    if entry and entry.key==key and entry.desc==desc then return entry.rows end
    local rows
    if source=="rows" and (key=="cr" or key=="dc" or key=="mmr" or key=="dm") then
        rows=ratingOrder(out.rows,key,desc)
    elseif source=="rows" and key=="t" then
        -- Analysis has already ordered these by timestamp and ID. Reverse
        -- timestamp groups for newest first, keeping equal-time IDs stable.
        rows=out.rows
        if desc then
            rows={}
            local i=#out.rows
            while i>0 do
                local j=i
                while j>1 and out.rows[j-1].t==out.rows[i].t do j=j-1 end
                for k=j,i do rows[#rows+1]=out.rows[k] end
                i=j-1
            end
        end
    else
        rows=L.list(out[source],key,desc)
    end
    cache[source]={key=key,desc=desc,rows=rows}
    return rows
end
function L.list(t,key,desc,filter)
    local a={}
    for _,v in pairs(t) do if not filter or filter(v) then a[#a+1]=v end end
    local sizes
    if key=="size" then
        sizes={}
        for _,v in ipairs(a) do sizes[v]=L.rosterSize(v) end
    end
    table.sort(a,function(x,y)
        local i,j=x[key],y[key]
        if key=="result" then
            if x.finished==false then i=nil end
            if y.finished==false then j=nil end
        end
        if key=="mmr" then i,j=L.mmrValue(x),L.mmrValue(y) end
        if sizes then i,j=sizes[x],sizes[y] end
        if i==j then
            local a,b=x.name or x.id,y.name or y.id
            if a==b then return (x.key or "")<(y.key or "") end
            return a<b
        end
        if i==nil then return false elseif j==nil then return true end
        if desc then return i>j end
        return i<j
    end)
    return a
end
