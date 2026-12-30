local _, L = ...
local P = C_PvP
local current, pending, queued
local winnerConfirmed
local function safe(v)
    if issecretvalue and issecretvalue(v) or canaccessvalue and not canaccessvalue(v) then return end
    if type(v)=="table" and canaccesstable and not canaccesstable(v) then return end
    return v
end
local function num(v)
    v=safe(v)
    if type(v)=="number" and math.abs(v)<1e13 then return v end
end
local function integer(v)
    local n=num(v)
    if n and n==math.floor(n) then return n end
end
local function str(v)
    v=safe(v)
    if type(v)=="string" and v:find("%S") then return v end
end
local function winningSide(value)
    local n=num(value)
    if n==0 or n==1 or n==2 then return n end
end
local function call(fn,...)
    if not fn then return end
    local ok,value=pcall(fn,...)
    if ok then return safe(value) end
end
local function currentSpec()
    local S=C_SpecializationInfo
    local index=num(call(S and S.GetSpecialization or GetSpecialization))
    local info=S and S.GetSpecializationInfo or GetSpecializationInfo
    if index and index>0 and info then
        local ok,_,name=pcall(info,index)
        if ok then return str(name) end
    end
end
local function bracket()
    if call(P.IsRatedSoloShuffle) then return 1 end
    if call(P.IsRatedSoloRBG) then return 5 end
    if call(IsArenaSkirmish) then return 6 end
    if call(P.IsRatedBattleground) then return 4 end
    if call(P.IsRatedArena) then
        if GetBattlefieldStatus and GetMaxBattlefieldID then
            for i=1,num(call(GetMaxBattlefieldID)) or 0 do
                local ok,status,_,size=pcall(GetBattlefieldStatus,i)
                if ok and str(status)=="active" and (num(size)==2 or num(size)==3) then return size end
            end
        end
        local size=num(call(GetNumGroupMembers))
        if size==2 or size==3 then return size end
    end
end
local function identity()
    local ok,name,realm=pcall(UnitFullName,"player")
    if not ok then return end
    name=str(name)
    realm=str(realm) or str(call(GetNormalizedRealmName))
    if name then return name..(realm and "-"..realm or ""),str(call(UnitGUID,"player")) end
end
local function begin()
    winnerConfirmed=false
    local b=bracket()
    local char,guid=identity()
    if not (b and char) then return end
    local map=str(call(GetInstanceInfo))
    local old=L.index[L.db.pending]
    local season=L.currentSeason()
    if old and L.fullName(old.char)==L.fullName(char) and old.b==b and (not old.guid or not guid or old.guid==guid) and
        (not season or season==0 or not old.season or old.season==0 or old.season==season) and
        (not old.map or not map or L.mapName(old.map)==L.mapName(map)) and old.t<=time() and time()-old.t<7200 and
        (not old.finished or call(P.IsMatchComplete)) then
        old.map,old.guid=old.map or map,old.guid or guid
        if not old.season or old.season==0 then old.season=season or old.season end
        current=old
        winnerConfirmed=old.winner~=nil and not old.provisionalWinner
        L.trace("Resumed pending match")
        L.revision=(L.revision or 0)+1
    else
        local now=time()
        local base=(guid or char)..":"..now..":"..b
        local id,suffix=base,1
        while L.index[id] do
            suffix=suffix+1
            id=base..":"..suffix
        end
        current={id=id,t=now,char=char,guid=guid,b=b,map=map,
            season=season,players={},rounds={}}
        current.spec=currentSpec()
        L.insert(current)
        L.db.pending=current.id
        L.trace("Started match")
    end
    return current
end

local fields={damage="damageDone",healing="healingDone",kb="killingBlows",deaths="deaths",hk="honorableKills",honor="honorGained",team="faction"}
local function player(info,b,victory)
    local p={name=str(info.name),guid=str(info.guid),class=str(info.classToken),spec=str(info.talentSpec),stats={}}
    for k,key in pairs(fields) do
        local value=integer(info[key])
        if value and value>=0 then p[k]=value end
    end
    local role=integer(info.roleAssigned)
    if role and role>=0 then p.role=role end
    if p.team~=0 and p.team~=1 then p.team=nil end
    if b~=6 then
        local cr,dc=integer(info.rating),integer(info.ratingChange)
        if cr and cr<0 then cr,dc=nil,nil end
        if cr and dc and cr+dc<0 then dc=nil end
        if (cr and cr>0) or (dc and dc~=0) or (cr==nil and dc==0) then
            p.before,p.dc=cr,dc
            if cr and dc then p.cr=cr+dc end
        end
        local pre,post,dm=integer(info.prematchMMR),integer(info.postmatchMMR),integer(info.mmrChange)
        if pre and pre>0 then p.pre=pre end
        if post and post>0 then p.mmr=post end
        if dm and dm~=0 then p.dm=dm end
    end
    local stats=safe(info.stats)
    if type(stats)=="table" then
        for i=1,#stats do
            local s=safe(stats[i])
            if type(s)=="table" then
                local id,value=integer(s.pvpStatID),integer(s.pvpStatValue)
                if id and id<0 then id=nil end
                if value then
                    if #p.stats<32 then
                        table.insert(p.stats,{name=L.statName(str(s.name),id) or "?",id=id,value=value})
                    end
                    if b==1 and victory and victory>0 and id==victory and
                        value>=0 and value<=6 and value==math.floor(value) then p.wins=value end
                end
            end
        end
    end
    return p
end

-- Blitz teams are fixed for the match. Retain only our verified scoreboard
-- side in case the instance unloads before the final board is readable.
local function rememberBlitzSide(m)
    if not m or m.b~=5 or m.finished or m.scoreSide~=nil or not m.guid then return end
    local function readSide(info)
        if type(info)=="table" and str(info.guid)==m.guid then
            local team=integer(info.faction)
            if team==0 or team==1 then return team end
        end
    end
    local function side(info)
        local ok,team=pcall(readSide,info)
        if ok then return team end
    end
    m.scoreSide=side(call(P.GetScoreInfoByPlayerGuid,m.guid))
    if m.scoreSide~=nil then return end
    local count=integer(call(GetNumBattlefieldScores))
    if not count or count>80 then return end
    for i=1,count do
        m.scoreSide=side(call(P.GetScoreInfo,i))
        if m.scoreSide~=nil then return end
    end
end

local function scores(m)
    local count=num(call(GetNumBattlefieldScores))
    if not count or count<1 or count>80 then return end
    local victory=num(call(P.GetCustomVictoryStatID))
    local rows,me,seen={},nil,{}
    local candidate,priority,ambiguous=nil,0,false
    local short=m.char:match("^[^-]+")
    for i=1,count do
        local info=call(P.GetScoreInfo,i)
        if type(info)=="table" then
            local p=player(info,m.b,victory)
            -- Score slots can move during a refresh. Retry a torn snapshot
            -- rather than replacing a good roster or counting one player twice.
            if p.guid then
                if seen[p.guid] then return end
                seen[p.guid]=true
            end
            local score=0
            if m.guid and p.guid then
                if p.guid==m.guid then score=3 end
            elseif p.name==short then score=1
            elseif p.name and L.fullName(p.name)==L.fullName(m.char) then score=2 end
            if score>priority then
                candidate,priority,ambiguous=p,score,false
            elseif score>0 and score==priority then
                ambiguous=true
            end
            rows[#rows+1]=p
        end
    end
    if not ambiguous then me=candidate end
    if me then me.me=true me.name=m.char end
    return rows,me
end

-- Only accept an unambiguous round: all six counters, exactly three
-- one-point increments and the same six identities as the previous snapshot.
local function previousRoundPlayer(m,rows,p)
    local name=L.fullName(p.name,m.char)
    if not name then return end
    for _,other in ipairs(rows) do
        if other~=p and L.fullName(other.name,m.char)==name then return end
        if other.guid and other.name then
            for _,old in ipairs(m.players) do
                if old.guid==other.guid and old.name and
                    L.fullName(old.name,m.char)~=L.fullName(other.name,m.char) then return end
            end
        end
    end
    local found
    for _,old in ipairs(m.players) do
        if L.fullName(old.name,m.char)==name then
            if found or (old.guid and p.guid and old.guid~=p.guid)
                or (not old.me)~=(not p.me) then return end
            found=old
        end
    end
    return found
end
local function round(m,rows,me)
    if not me or #rows~=6 then return end
    local aliases,recovered,missed
    local nextWins,winners,total,used,increments={}, {},0,{},0
    for _,p in ipairs(rows) do
        local key=p.guid or p.name
        if not key or not p.wins or nextWins[key] then return end
        local prev=key
        if m.counters and not m.counters[key] then
            -- Match only a unique same-realm identity in both snapshots.
            local old=previousRoundPlayer(m,rows,p)
            if not old then return end
            prev=old.guid or old.name
            if not m.counters[prev] then return end
            if old.guid then
                key=old.guid
                recovered=recovered or {}
                recovered[p]=key
                if nextWins[key] then return end
            elseif key~=prev then
                aliases=aliases or {}
                aliases[prev]=key
            end
        end
        if used[prev] then return end
        used[prev]=true
        nextWins[key]=p.wins
        total=total+p.wins
        local previous=m.counters and m.counters[prev] or 0
        if p.wins==previous+1 then winners[key]=true increments=increments+1
        elseif p.wins>previous then missed=true
        elseif p.wins~=previous then return end
    end
    -- The last round can already have been recorded before the final board
    -- reveals or hides identities. Reconcile the keys without adding a round.
    local repeatBoard=m.finished and m.counters and increments==0 and total==#m.rounds*3
    -- When several rounds went unseen, reconcile identities on the full
    -- final board so older ally keys remain usable. Never infer missing rounds.
    local identityOnly=m.finished and m.counters and total==18 and #m.rounds<5
    if not repeatBoard and not identityOnly and (missed or increments~=3 or total~=(#m.rounds+1)*3 or #m.rounds>=6) then return end
    if recovered then
        for player,guid in pairs(recovered) do player.guid=guid end
    end
    local won=winners[me.guid or me.name]
    if aliases then
        if identityOnly then
            for old,key in pairs(aliases) do
                m.counters[old],m.counters[key]=nil,m.counters[old]
            end
        end
        for _,prior in ipairs(m.rounds) do
            for old,key in pairs(aliases) do
                if prior.allies[old] then prior.allies[old],prior.allies[key]=nil,true end
            end
        end
    end
    if identityOnly then return end
    if repeatBoard then m.counters=nextWins return end
    m.players=rows
    local r={result=won and "Win" or "Loss",allies={}}
    for key in pairs(nextWins) do
        if winners[key]==won then r.allies[key]=true end
    end
    table.insert(m.rounds,r)
    L.trace("Accepted Shuffle round")
    m.counters=nextWins
    L.revision=(L.revision or 0)+1
end

local function fullLobby(rows)
    if #rows~=6 then return false end
    local total,seen=0,{}
    for _,p in ipairs(rows) do
        local key=p.guid or p.name
        if not key or seen[key] or not p.wins then return false end
        seen[key]=true
        total=total+p.wins
    end
    return total==18
end

local function outcome(m,team)
    if m.b==1 then return end
    -- The assigned side can disappear before the authoritative winner arrives.
    if team==0 or team==1 then m.assignedSide=team
    else team=m.assignedSide or m.arenaSide end
    if (team==0 or team==1) and m.winner then
        m.result=m.winner==team and "Win" or (m.winner==0 or m.winner==1) and "Loss" or "Draw"
    end
end

-- Merge observed fields before deriving the missing endpoint. Keeping the
-- provenance prevents an estimate from replacing a later observed value.
local function mergeRating(p,old)
    if old then
        if not p.before and p.dc==0 and old.dc then p.dc=old.dc end
        p.before=p.before or old.before
        p.dc=p.dc or old.dc
        if not p.pre and old.derived~="pre" then p.pre=old.pre end
        if not p.mmr and old.derived~="mmr" then p.mmr=old.mmr end
        p.dm=p.dm or old.dm
    end
    if not p.before and p.dc==0 then p.dc=nil end
    if p.before and p.dc then
        if p.before+p.dc<0 then p.dc=nil else p.cr=p.before+p.dc end
    end
    if p.pre and p.mmr then p.dm=p.mmr-p.pre
    elseif p.pre and p.dm and p.pre+p.dm>0 then p.mmr,p.derived=p.pre+p.dm,"mmr"
    elseif p.mmr and p.dm and p.mmr-p.dm>0 then p.pre,p.derived=p.mmr-p.dm,"pre"
    elseif p.pre or p.mmr then p.dm=nil end
end

local ratingFields={before=true,dc=true,cr=true,pre=true,mmr=true,dm=true,derived=true}
local function statKey(s)
    if s.id and s.id>0 then return s.id end
    if s.name and s.name~="?" and s.name~="" then return s.name end
end
local function mergeStats(p,old,bracket)
    local seen,names,oldNames={},{},{}
    for _,s in ipairs(old.stats) do
        if s.name then oldNames[s.name]=(oldNames[s.name] or 0)+1 end
    end
    for _,s in ipairs(p.stats) do
        local key=statKey(s)
        if key then seen[key]=seen[key] and true or s end
        if s.name then names[s.name]=names[s.name] and true or s end
    end
    for _,s in ipairs(old.stats) do
        local key=statKey(s)
        local current=seen[key]
        if not current and key and oldNames[s.name]==1 and s.name~="?" then
            local other=names[s.name]
            if type(other)=="table" and (not other.id or not s.id) then
                current=other
                current.id=current.id or s.id
            end
        end
        if type(current)=="table" and current.id and current.name==tostring(current.id) then
            current.name=s.name or current.name
        end
        if key and not current and #p.stats<32 then
            p.stats[#p.stats+1]=s
            seen[key]=true
        elseif (bracket==4 or bracket==5) and type(current)=="table" and
            s.value and current.value<s.value then
            -- Late BG snapshots can clear cumulative counters on departure.
            current.value=s.value
        end
    end
end
local personalFields={"spec","before","cr","dc","pre","mmr","dm"}
local function updatePersonal(m,me)
    -- A corrected delta can invalidate a previously calculated endpoint.
    -- Do not leave it on the match after the recorder row has discarded it.
    if me.before and not me.dc then m.cr,m.dc=nil,nil end
    if m.derived and not me[m.derived] and (me.pre or me.mmr) then
        m[m.derived],m.dm=nil,nil
    end
    m.derived=me.derived
    for _,k in ipairs(personalFields) do m[k]=me[k] or m[k] end
end
local function keepTotals(p,old)
    for k in pairs(fields) do
        if k~="team" and old[k] and (not p[k] or old[k]>p[k]) then p[k]=old[k] end
    end
end
local function preserveRoster(m,me,metadataOnly)
    if not me then return end
    local old
    for _,p in ipairs(m.players) do
        if p.me or (me.guid and p.guid==me.guid) then
            if old or (p.guid and me.guid and p.guid~=me.guid) then return end
            old=p
        end
    end
    -- A GUID can arrive after a name-only scoreboard. Never attach a personal
    -- rating to a different known GUID, an ambiguous name or an anonymous row.
    local canAdd=false
    if not old and not metadataOnly and (m.b==4 or m.b==5) then
        canAdd=#m.players<80
        local candidate
        local key=L.fullName(m.char)
        for _,p in ipairs(m.players) do
            if not p.name and not (p.guid and me.guid) then canAdd=false end
            if p.name and L.fullName(p.name,m.char)==key then
                if candidate or (p.guid and me.guid and p.guid~=me.guid) then
                    canAdd,candidate=false,nil
                    break
                end
                candidate=p
            end
        end
        old=candidate
    end
    -- A partial final Shuffle board can still supply CR even when the only
    -- complete roster was an intermediate round. Never infer a lobby result.
    if m.b~=6 then mergeRating(me,old or m) end
    updatePersonal(m,me)
    outcome(m,me.team or (old and old.team))
    if not old then
        if canAdd then m.players[#m.players+1]=me end
        return
    end
    old.me,old.name,old.guid=true,m.char,old.guid or me.guid
    old.team,old.spec,old.role=me.team or old.team,me.spec or old.spec,me.role or old.role
    for k in pairs(fields) do
        if k~="team" and me[k] then old[k]=math.max(old[k] or 0,me[k]) end
    end
    for k in pairs(ratingFields) do old[k]=me[k] end
    if m.b~=1 then
        mergeStats(me,old,m.b)
        old.stats=me.stats
    end
end
-- After a departure, reconcile only uniquely identified remaining players.
-- Never infer a missing player's identity from their old row number.
local function mergeDepartures(m,rows)
    if not rows or m.b==1 then return end
    local byGuid,byName,counts={},{},{}
    for _,p in ipairs(m.players) do
        if p.name then
            local name=L.fullName(p.name,m.char)
            if byName[name]==nil then byName[name]=p else byName[name]=false end
        end
        if p.guid and not p.me then
            if byGuid[p.guid]~=nil then byGuid[p.guid]=false else byGuid[p.guid]=p end
        end
    end
    local unique={}
    for _,p in ipairs(rows) do
        if p.name then
            local name=L.fullName(p.name,m.char)
            counts[name]=(counts[name] or 0)+1
        end
        if p.guid then unique[p.guid]=(unique[p.guid] or 0)+1 end
    end
    for _,p in ipairs(rows) do
        local old=byGuid[p.guid]
        if old==nil and p.name then
            local name=L.fullName(p.name,m.char)
            local candidate=byName[name]
            if counts[name]==1 and candidate and not candidate.me and (not candidate.guid or not p.guid)
                and not (candidate.guid and unique[candidate.guid]) then old=candidate end
        end
        if old and not p.me and (not p.guid or unique[p.guid]==1) and (not p.team or not old.team or p.team==old.team) then
            keepTotals(p,old)
            mergeStats(p,old,m.b)
            if m.b~=6 then mergeRating(p,old) end
            for k,v in pairs(p) do old[k]=v end
            -- pairs() omits fields cleared by mergeRating, including estimates
            -- invalidated by a later update after another player left.
            for k in pairs(ratingFields) do old[k]=p[k] end
        end
    end
end
local function readTier(m)
    if m.b==6 or not P.GetPVPActiveMatchPersonalRatedInfo or not P.GetPvpTierInfo then return end
    local info=call(P.GetPVPActiveMatchPersonalRatedInfo)
    if type(info)~="table" then return end
    local cr,id=integer(info.personalRating),integer(info.tier)
    if not cr or cr<0 or not id or id<=0 then return end
    local tier=call(P.GetPvpTierInfo,id)
    local name=type(tier)=="table" and str(tier.name)
    if name then
        m.tierName,m.tierCR=name:match(".* %- (.+)$") or name,cr
        local icon=integer(tier.tierIconID)
        m.tierIcon=icon and icon>0 and icon or nil
    end
end
-- The client can send the same final scoreboard many times. Compare only
-- sanitized data, before merging the final rows into the persistent roster.
local lastRead
local function same(a,b)
    if a==b then return true end
    if type(a)~="table" or type(b)~="table" then return false end
    for k,v in pairs(a) do if not same(v,b[k]) then return false end end
    for k in pairs(b) do if a[k]==nil then return false end end
    return true
end
local function snapshot(t)
    local copy={}
    for k,v in pairs(t) do copy[k]=type(v)=="table" and snapshot(v) or v end
    return copy
end
local function arenaRating(side)
    if not P.GetTeamInfo then return end
    local ok,info=pcall(P.GetTeamInfo,side)
    if ok and type(safe(info))=="table" then
        local rating=integer(info.ratingMMR)
        if rating and rating>0 then return rating end
    end
end
local function refreshMatch()
    L.revision=(L.revision or 0)+1
    L.updateOverlay()
    if L.refresh and not L.sample and not L.f.settings then L.refresh() end
end
local function readFinal(m)
    if current~=m or InCombatLockdown() or not call(P.IsMatchComplete) then return end
    if not m.seconds then
        local elapsed=num(call(P.GetActiveMatchDuration))
        if elapsed and elapsed>0 then m.seconds=elapsed end
    end
    if not m.map then m.map=str(call(GetInstanceInfo)) end
    if not m.season or m.season==0 then m.season=L.currentSeason() or m.season end
    if not m.guid then m.guid=str(call(UnitGUID,"player")) end
    if not m.spec then m.spec=currentSpec() end
    -- This optional API can be unavailable while the match transitions.
    pcall(readTier,m)
    local rows,me=scores(m)
    -- The personal result can be available before the indexed scoreboard.
    -- Require the recorder's exact GUID and never invent an extra roster slot.
    local direct
    if m.guid and P.GetScoreInfoByPlayerGuid and (not me or (me.guid==m.guid and
        (not me.team or (m.b~=6 and (not me.cr or not me.mmr or not me.pre))))) then
        local info=call(P.GetScoreInfoByPlayerGuid,m.guid)
        if type(info)=="table" and str(info.guid)==m.guid then
            direct=player(info,m.b)
            direct.me,direct.name=true,m.char
            if me then
                -- Fill only compatible gaps. A stale endpoint must not be
                -- combined with a different starting rating or delta.
                me.team=me.team or direct.team
                if not me.before and me.dc==0 and direct.cr then me.dc=direct.dc end
                if (not me.before or not direct.before or me.before==direct.before)
                    and (not me.dc or not direct.dc or me.dc==direct.dc) then
                    me.before,me.dc=me.before or direct.before,me.dc or direct.dc
                end
                if (not me.pre or not direct.pre or me.pre==direct.pre)
                    and (not me.mmr or not direct.mmr or me.mmr==direct.mmr)
                    and (not me.dm or not direct.dm or me.dm==direct.dm) then
                    me.pre,me.mmr,me.dm=me.pre or direct.pre,me.mmr or direct.mmr,me.dm or direct.dm
                end
                direct=nil
            end
        end
    end
    -- A scoreboard can report a provisional winner before the completion
    -- event. Keep retrying that value, but never override the event itself.
    if not winnerConfirmed then
        m.winner=winningSide(call(P.GetActiveMatchWinner)) or m.winner
        if m.winner~=nil then m.provisionalWinner=true end
    end
    -- A late restricted scoreboard can omit the assigned side. Prefer the
    -- previous personal row over a fallback that may disagree in Blitz.
    local fallback=me and me.team or direct and direct.team
    if m.b~=1 and (fallback==0 or fallback==1) then m.scoreSide=fallback end
    fallback=fallback or m.scoreSide
    if fallback==nil and m.b~=1 then
        for _,p in ipairs(m.players) do
            if p.me then fallback=p.team break end
        end
        if fallback==nil then fallback=num(call(GetBattlefieldArenaFaction)) end
    end
    -- Team values can arrive after the personal scoreboard has stopped changing.
    if m.b==2 or m.b==3 then
        m.arena0=arenaRating(0) or m.arena0
        m.arena1=arenaRating(1) or m.arena1
        if fallback==0 or fallback==1 then m.arenaSide=fallback end
    end
    local read={id=m.id,map=m.map,guid=m.guid,spec=m.spec,season=m.season,seconds=m.seconds,winner=m.winner,
        arena0=m.arena0,arena1=m.arena1,arenaSide=m.arenaSide,
        tier=m.tierName,icon=m.tierIcon,cr=m.tierCR,side=fallback,rows=rows,direct=direct}
    if same(read,lastRead) then return end
    if L.diagnostics then L.trace("Final scoreboard rows "..(rows and #rows or 0)) end
    lastRead=snapshot(read)
    if direct then preserveRoster(m,direct,true) end
    local complete=m.b==1 and rows and fullLobby(rows)
    -- A restricted row can keep its slot while losing both identifiers.
    -- Do not replace a better roster or infer identity from slot order.
    local lostIdentity=false
    if m.b==1 and m.counters and rows and not complete and #m.rounds>0 then
        -- A partial board cannot reconcile new identity keys. Keep the last
        -- round roster until the remaining counters arrive, but accept CR.
        for _,p in ipairs(rows) do
            if not m.counters[p.guid or p.name] then lostIdentity=true break end
        end
    end
    if rows and m.finalRoster and #rows>=#m.players and not complete then
        local known=0
        for _,p in ipairs(rows) do if p.guid or p.name then known=known+1 end end
        if known<#m.players then
            for _,p in ipairs(m.players) do if p.guid or p.name then known=known-1 end end
            lostIdentity=lostIdentity or known<0
        end
    end
    if not rows or #rows==0 or #rows<#m.players or lostIdentity or (m.b==1 and m.result and not complete) then
        -- Players may leave before the local rating is published. Keep the
        -- original roster and reconcile confirmed identities.
        preserveRoster(m,me)
        mergeDepartures(m,rows)
        outcome(m,fallback)
        refreshMatch()
        return
    end
    -- A restricted update may still contain fresh team MMR, tier or winner.
    -- Keep the confirmed roster and publish the updated match metadata.
    if not me and m.finalRoster then
        for _,p in ipairs(m.players) do
            if p.me then
                mergeDepartures(m,rows)
                outcome(m,fallback)
                refreshMatch()
                return
            end
        end
    end
    -- Never carry intermediate round counters into a final snapshot.
    local previous,personal,byName,nameCount,duplicates,claimed={},nil,{},{},{},{}
    if m.b~=1 or m.finalRoster then
        for _,p in ipairs(m.players) do
            if p.guid then
                if previous[p.guid] then duplicates[p.guid]=true end
                previous[p.guid]=p
            end
            if p.name then
                local name=L.fullName(p.name,m.char)
                if byName[name]==nil then byName[name]=p else byName[name]=false end
            end
            if p.me then personal=p end
        end
        for _,p in ipairs(rows) do
            if p.guid then claimed[p.guid]=true end
            if p.name then
                local name=L.fullName(p.name,m.char)
                nameCount[name]=(nameCount[name] or 0)+1
            end
        end
    end
    for _,p in ipairs(rows) do
        local old=p.guid and not duplicates[p.guid] and previous[p.guid]
        -- A name is a fallback only when unique in both snapshots. Never
        -- transfer an old player's stats to a different known GUID.
        local name=not old and p.name and L.fullName(p.name,m.char)
        if name and not duplicates[p.guid] and nameCount[name]==1 then
            local candidate=byName[name]
            if candidate and (not candidate.guid or not p.guid and not claimed[candidate.guid]) and
                (not candidate.me)==(not p.me) and
                (m.b==1 or not candidate.team or not p.team or candidate.team==p.team) then
                old=candidate
            end
        end
        if p.me and personal and (not p.guid or not personal.guid or p.guid==personal.guid) then old=personal end
        if m.b~=6 then mergeRating(p,old or (p.me and m)) end
        if old then
            keepTotals(p,old)
            mergeStats(p,old,m.b)
            for k,v in pairs(old) do
                if p[k]==nil and not ratingFields[k] and k~="wins" and k~="losses" and k~="me" then p[k]=v end
            end
        end
    end
    -- Identity matching needs the preceding roster until round reconciliation ends.
    if me and m.b==1 then round(m,rows,me) end
    -- A full Shuffle scoreboard can lose a GUID and supply a name that
    -- was never visible together with it. Preserve observed round identities
    -- until a later snapshot can resolve them without guessing by slot.
    local keepRoster=false
    if m.b==1 and rows~=m.players then
        for _,r in ipairs(m.rounds) do
            if not L.roundTeam(rows,r.allies) then keepRoster=true break end
        end
    end
    if keepRoster then
        preserveRoster(m,me)
    else
        m.finalRoster=true
        m.players=rows
    end
    if m.b==6 then
        m.size=L.rosterSize(m)
    end
    if me then
        if not keepRoster then updatePersonal(m,me) end
        if m.b==1 then
            m.wins=me.wins
            if complete then
                for _,p in ipairs(rows) do p.losses=6-p.wins end
                if keepRoster then
                    for _,old in ipairs(m.players) do
                        for _,p in ipairs(rows) do
                            if (old.guid and old.guid==p.guid) or (old.me and p==me) then
                                old.wins,old.losses=p.wins,p.losses
                                break
                            end
                        end
                    end
                end
                m.losses=me.losses
                m.result=me.wins>3 and "Win" or me.wins<3 and "Loss" or "Draw"
            end
        end
    end
    outcome(m,fallback)
    refreshMatch()
end

local function finish(m)
    return L.diagnosticCall("scoreboard",readFinal,m)
end
local function schedule(m)
    if pending==m then finish(m) return end
    pending=m
    finish(m)
    for _,delay in ipairs({0.25,1,3,7,15}) do C_Timer.After(delay,function() finish(m) end) end
end
function L.capture(event,winner,duration)
    if L.diagnostics then
        if event=="PVP_MATCH_COMPLETE" then
            if not current then L.trace("Completion without active record")
            elseif L.completedTrace and L.completedTrace[current]==L.diagnostics then L.trace("Repeated completion")
            else L.trace("Completion") end
        elseif event=="PVP_MATCH_ACTIVE" then L.trace("Active") end
    end
    if event=="PLAYER_ENTERING_WORLD" then
        local ok,_,kind=pcall(IsInInstance)
        kind=ok and str(kind)
        if not kind then return end
        if kind~="arena" and kind~="pvp" then
            if current and not current.finished then L.trace("Left before completion") end
            current,pending,L.db.pending,lastRead=nil,nil,nil,nil
            return
        end
    end
    if event=="UPDATE_BATTLEFIELD_SCORE" or event=="PLAYER_REGEN_ENABLED" then
        if event=="UPDATE_BATTLEFIELD_SCORE" then rememberBlitzSide(current) end
        -- A final score or combat exit may be the only completion signal.
        if current and not current.finished and call(P.IsMatchComplete) then
            current.finished=true
            L.revision=(L.revision or 0)+1
            schedule(current)
            return
        end
        if current and current.finished and queued~=current then
            local m=current
            queued=m
            -- Read the leading edge before an immediate instance exit. A partial
            -- roster can still be missing the recorder or either rating.
            finish(m)
            C_Timer.After(.15,function()
                if queued==m then queued=nil end
                finish(m)
            end)
        elseif current and current.finished and (event=="PLAYER_REGEN_ENABLED" or
            not current.result or (current.b~=6 and not current.cr) or
            ((current.pre or current.b==1 or current.b==5) and not current.mmr) or
            (num(call(GetNumBattlefieldScores)) or 0)>#current.players) then
            finish(current)
        elseif current and current.b==1 and not current.finished and not InCombatLockdown()
            and num(call(P.GetActiveMatchState))==4 and not call(P.IsMatchComplete) then
            local list,me=scores(current)
            if list then round(current,list,me) end
        end
        return
    end
    local state=num(call(P.GetActiveMatchState))
    if event=="PVP_MATCH_INACTIVE" or (event=="PVP_MATCH_STATE_CHANGED" and state==0) then
        if current and not current.finished then L.trace("Inactive before completion") end
        current,pending,L.db.pending,lastRead=nil,nil,nil,nil
        return
    end
    -- A late completion after teardown cannot identify a new match.
    if not current and event=="PVP_MATCH_COMPLETE" and (not state or state==0) and not call(P.IsMatchComplete) then return end
    if event~="PVP_MATCH_COMPLETE" and (not state or state==0) then return end
    if current and current.finished and state and state>=1 and state<=3 and event~="PVP_MATCH_COMPLETE"
        and not call(P.IsMatchComplete) then
        current,pending,L.db.pending,lastRead=nil,nil,nil,nil
    end
    -- A direct instance transfer may omit the inactive state.
    if current and event=="PLAYER_ENTERING_WORLD" and not current.finished then
        local map=str(call(GetInstanceInfo))
        local nextBracket=bracket()
        if (map and current.map and L.mapName(map)~=L.mapName(current.map)) or
            (nextBracket and current.b~=nextBracket) then
            current,pending,L.db.pending,lastRead=nil,nil,nil,nil
        end
    end
    local m=current or begin()
    if not m then return end
    if event=="PVP_MATCH_COMPLETE" then rememberBlitzSide(m) end
    if event=="PVP_MATCH_COMPLETE" or call(P.IsMatchComplete) then
        if not m.finished then L.revision=(L.revision or 0)+1 end
        m.finished=true
        if event=="PVP_MATCH_COMPLETE" then
            if L.diagnostics then L.completedTrace=setmetatable({[m]=L.diagnostics},{__mode="kv"}) end
            local previous,seconds=m.result,m.seconds
            local final=winningSide(winner)
            if final then m.winner,winnerConfirmed,m.provisionalWinner=final,true,nil end
            local elapsed=num(duration)
            if elapsed and elapsed>0 then m.seconds=elapsed end
            local team=m.scoreSide
            if team==nil then
                for _,p in ipairs(m.players) do if p.me then team=p.team break end end
            end
            outcome(m,team)
            if previous~=m.result or seconds~=m.seconds then L.revision=(L.revision or 0)+1 end
        end
        if not m.seconds then
            local elapsed=num(call(P.GetActiveMatchDuration))
            if elapsed and elapsed>0 then m.seconds=elapsed end
        end
        schedule(m)
    elseif state==4 and m.b==1 and not InCombatLockdown() then
        local rows,me=scores(m)
        if rows then round(m,rows,me) end
    end
end
