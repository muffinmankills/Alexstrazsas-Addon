local _, L = ...
L.title="Alexstrazsas-Addon"
L.defaultBracket=5 -- Blitz
L.brackets = {"Solo Shuffle","2v2","3v3","RBG","Blitz","Skirmish"}
L.tabs = {"Overview","Match History","Players","Compositions","Maps"}
L.session = time()
L.defaultAccent="14b8ff"
-- Only fixed labels and timestamps cross the SavedVariables boundary.
local reportBox,summary
local labels={
    ["Started match"]=1,["Resumed pending match"]=1,["Accepted Shuffle round"]=1,
    ["Completion"]=1,["Active"]=1,["Other event"]=1,["UI loaded"]=1,
    ["Duplicate ID skipped"]=2,["Duplicate ID in import"]=2,["Inactive before completion"]=2,
    ["Left before completion"]=2,["Completion without active record"]=2,["Repeated completion"]=2,
    ["Tooltip data unavailable"]=2,["Timer exceeds duration"]=2,["Invalid gate timer"]=2,
    ["Objective clock reversed"]=2,["Lua error in command"]=3,["Lua error in scoreboard"]=3
}
for scope in ("PLAYER_LOGIN PLAYER_ENTERING_WORLD PVP_MATCH_ACTIVE PVP_MATCH_COMPLETE PVP_MATCH_STATE_CHANGED PVP_MATCH_INACTIVE UPDATE_BATTLEFIELD_SCORE PLAYER_REGEN_ENABLED ACHIEVEMENT_EARNED CRITERIA_UPDATE PLAYER_LOGOUT PLAYER_SPECIALIZATION_CHANGED UPDATE_BATTLEFIELD_STATUS LFG_UPDATE LFG_QUEUE_STATUS_UPDATE LFG_PROPOSAL_SHOW LFG_PROPOSAL_FAILED LFG_PROPOSAL_SUCCEEDED ZONE_CHANGED_NEW_AREA ZONE_CHANGED DISPLAY_SIZE_CHANGED UI_SCALE_CHANGED"):gmatch("%S+") do
    labels["Lua error in "..scope]=3
end
local function severity(label)
    if labels[label] then return labels[label] end
    local count=label:match("^Final scoreboard rows (%d%d?)$")
    if count then return count=="0" and 2 or 1 end
end
local function validLimit(n)
    return type(n)=="number" and n>=16 and n<=256 and n==math.floor(n)
end
-- Saved arrays can have holes. Retain only the best valid indices, without
-- allocating a copy of an oversized log or iterating up to a sparse key.
local function selectIndex(indices,key,limit,before)
    local lo,hi=1,#indices+1
    while lo<hi do
        local mid=math.floor((lo+hi)/2)
        if before(key,indices[mid]) then hi=mid else lo=mid+1 end
    end
    if lo<=limit then
        table.insert(indices,lo,key)
        indices[limit+1]=nil
    end
end
local function validIndex(i)
    return type(i)=="number" and i>=1 and i<math.huge and i==math.floor(i)
end
local function laterIndex(a,b) return a>b end
local function restoreLog(db)
    local old=db.betaLog
    L.diagnostics=nil
    if type(old)~="table" then db.betaLog=nil return end
    local log={limit=validLimit(old.limit) and old.limit or 48,enabled=old.enabled==true,entries={}}
    db.betaLog=log
    if not log.enabled then return end
    local entries=type(old.entries)=="table" and old.entries or {}
    local indices={}
    for i,line in pairs(entries) do
        if validIndex(i) and type(line)=="string" and #line<=72 then
            local stamp,label=line:match("^(%d+)  (.+)$")
            if label and #stamp<=10 and tonumber(stamp)<4102444800 and severity(label) then
                selectIndex(indices,i,log.limit-1,laterIndex)
            end
        end
    end
    for j=#indices,1,-1 do log.entries[#log.entries+1]=entries[indices[j]] end
    L.diagnostics=log.entries
    L.trace("UI loaded")
end
function L.trace(event)
    local trace=L.diagnostics
    if not trace then return end
    if #trace>=L.db.betaLog.limit then table.remove(trace,1) end
    trace[#trace+1]=time().."  "..(severity(event) and event or "Other event")
end
-- Local incident history is separate from the optional high-volume beta trace.
-- Persist only recognized file locations, categories and user-entered notes.
local bugLimit=40
local sources,contexts,types={},{},{}
for file in ("Store LocalArena Maps Capture Analysis Sample Widgets Chart Profiles Inspector Views Overlay Targeting Loot Utilities Objectives Roster Setups Main"):gmatch("%S+") do
    sources[file]=true
end
for _,scope in ipairs({"UI","BGE","Objectives","Overlay","TopTarget","Utilities","Inspector","command","scoreboard","Loot","UI Tweaks","ADDON_LOADED"}) do
    contexts[scope]=true
    labels["Lua error in "..scope]=3
end
local errorKinds={"secret value","protected","nil value","attempt to index","attempt to call","arithmetic","compare","bad argument","stack overflow","out of bounds","division by zero"}
for _,k in ipairs(errorKinds) do types[k]=true end
types["Lua error"],types.Note=true,true
local function version()
    local fn=C_AddOns and C_AddOns.GetAddOnMetadata
    if fn then
        local ok,v=pcall(fn,"Alexstrazsas-Addon","Version")
        if ok and not (issecretvalue and issecretvalue(v)) and (not canaccessvalue or canaccessvalue(v))
            and type(v)=="string" and #v<=32 and v:match("^[%w%.%-]+$") then return v end
    end
    return "unknown"
end
L.releaseVersion=version
local function validNumber(n,max)
    return type(n)=="number" and n>=0 and n<=max and n==math.floor(n)
end
local function context(s)
    if contexts[s] or type(s)=="string" and labels["Lua error in "..s] then return s end
    return "UI"
end
local function cleanNote(s)
    if type(s)~="string" then return "" end
    return (s:gsub("[|%c]"," "):gsub("%s+"," "):match("^%s*(.-)%s*$"))
end
local function restoreBugs(db)
    L.bugTracking=db.bugTracking~=false
    local saved=db.bugs
    db.bugs=nil
    if type(saved)~="table" then return end
    local list,indices={},{}
    local function newest(a,b)
        if saved[a].last==saved[b].last then return a<b end
        return saved[a].last>saved[b].last
    end
    for i,e in pairs(saved) do
        if validIndex(i) and type(e)=="table" and types[e.kind] and validNumber(e.last,4102444799)
            and validNumber(e.first,e.last) and validNumber(e.count,999999) and e.count>0 then
            selectIndex(indices,i,bugLimit,newest)
        end
    end
    for _,i in ipairs(indices) do
        local e=saved[i]
        local file=sources[e.file] and e.file or nil
        local note=e.kind=="Note" and type(e.note)=="string" and #e.note<=160 and cleanNote(e.note) or nil
        local v=e.version
        list[#list+1]={kind=e.kind,scope=context(e.scope),first=e.first,last=e.last,count=e.count,
            version=type(v)=="string" and #v<=32 and v:match("^[%w%.%-]+$") and v or "unknown",
            file=file,line=file and validNumber(e.line,999999) and e.line or nil,note=note}
    end
    if #list>0 then db.bugs=list end
end
local function placeIncident(list,e)
    local i=1
    while list[i] and list[i].last>e.last do i=i+1 end
    table.insert(list,i,e)
    if #list>bugLimit then table.remove(list) end
end
local function recordBug(scope,err,note)
    local list=L.db.bugs or {}
    local file,line,kind=nil,nil,"Lua error"
    if note then kind="Note"
    elseif not (issecretvalue and issecretvalue(err)) and (not canaccessvalue or canaccessvalue(err)) and type(err)=="string" then
        local message=err:sub(1,512)
        file,line=message:match("([%a]+)%.lua[\"%]]*:(%d+):")
        if not sources[file] or #line>6 then file,line=nil,nil else line=tonumber(line) end
        message=message:lower()
        for _,k in ipairs(errorKinds) do if message:find(k,1,true) then kind=k break end end
    end
    local now,v=time(),version()
    scope=context(scope)
    if not note then
        for i,e in ipairs(list) do
            if e.file==file and e.line==line and e.kind==kind and e.scope==scope and e.version==v then
                e.count=math.min(999999,e.count+1)
                e.last=math.max(now,e.last)
                if i>1 then table.remove(list,i) placeIncident(list,e) end
                return
            end
        end
    end
    placeIncident(list,{kind=kind,file=file,line=line,scope=scope,version=v,first=now,last=now,count=1,note=note})
    L.db.bugs=list
end
local function describe(e)
    local location=e.file and e.line and (" "..e.file..".lua:"..e.line) or ""
    local detail=e.note and ("Note - "..e.note) or (e.scope..location.." - "..e.kind)
    return date("%Y-%m-%d %H:%M:%S",e.last).."  "..detail..(e.count>1 and (" x"..e.count) or "")
end
function L.bugReport()
    local lines={"Alexstrazsas-Addon "..version().." / newest first"}
    for _,e in ipairs(L.db.bugs or {}) do
        local first=e.count>1 and (" first "..date("%Y-%m-%d %H:%M:%S",e.first)) or ""
        lines[#lines+1]="["..e.version.."] "..describe(e)..first
    end
    if #lines==1 then lines[2]="No incidents saved" end
    return table.concat(lines," / ")
end
-- Preserve WoW error reporting. Nested handlers report the failure once.
local handling
local function finishCall(scope,ok,...)
    handling=nil
    if ok then return ... end
    local err=...
    if L.bugTracking and L.db then pcall(recordBug,scope,err) end
    if L.diagnostics then L.trace("Lua error in "..scope) end
    error(err,0)
end
function L.diagnosticCall(scope,fn,...)
    if handling or not (L.diagnostics or L.bugTracking) then return fn(...) end
    handling=true
    return finishCall(scope,pcall(fn,...))
end
function L.watch(scope,fn)
    return function(...) return L.diagnosticCall(scope,fn,...) end
end
function L.watchScript(frame,script,scope,fn)
    frame:SetScript(script,L.watch(scope,fn))
end
function L.diagnosticReport()
    if not L.diagnostics then return end
    local duplicate,pending,incomplete,empty,noSelf,noCR,noMMR=0,0,0,0,0,0,0
    for _,m in ipairs(L.db.matches) do
        if L.index[m.id]~=m then duplicate=duplicate+1 end
        if m.id==L.db.pending and not m.finished then
            pending=pending+1
        else
            if not m.finished or not m.result then incomplete=incomplete+1 end
            if #m.players==0 then empty=empty+1
            else
                local found=false
                for _,p in ipairs(m.players) do if p.me then found=true break end end
                if not found then noSelf=noSelf+1 end
            end
            if m.b~=6 then
                if not m.cr then noCR=noCR+1 end
                if not L.mmrValue(m) then noMMR=noMMR+1 end
            end
        end
    end
    local overlap=0
    for _,raw in ipairs(L.db.quarantine) do
        if type(raw)=="table" and type(raw.id)=="string" and L.index[raw.id] then overlap=overlap+1 end
    end
    local version=version()
    local errors,warnings,lines=0,0,{}
    local levels={"INFO","WARN","ERROR"}
    for i,line in ipairs(L.diagnostics) do
        local stamp,label=line:match("^(%d+)  (.+)$")
        local level=severity(label)
        if level==3 then errors=errors+1 elseif level==2 then warnings=warnings+1 end
        lines[i]=date("%Y-%m-%d %H:%M:%S",tonumber(stamp)).." "..levels[level].." "..label
    end
    local headline=("Confirmed Lua errors %d    Suspicious events %d    Log %d/%d"):format(errors,warnings,#lines,L.db.betaLog.limit)
    local data=("History checks (may overlap) records=%d pending=%d duplicateIDs=%d recovery=%d recoveryIDOverlap=%d incomplete=%d emptyScore=%d missingSelf=%d missingCR=%d missingMMR=%d"):format(
        #L.db.matches,pending,duplicate,#L.db.quarantine,overlap,incomplete,empty,noSelf,noCR,noMMR)
    return ("Alexstrazsas-Addon %s / %s / %s / %s"):format(version or "unknown",headline,data,table.concat(lines," / ")),headline
end
local function closeReport()
    if reportBox then reportBox:ClearFocus() reportBox:SetText("") reportBox:GetParent():Hide() end
end
local function showReport(bugs)
    if not reportBox then
        local panel=CreateFrame("Frame",nil,UIParent)
        panel:SetSize(530,112)
        panel:SetPoint("CENTER")
        panel:SetFrameStrata("FULLSCREEN_DIALOG")
        panel:EnableMouse(true)
        local bg=panel:CreateTexture(nil,"BACKGROUND")
        bg:SetAllPoints()
        bg:SetColorTexture(.02,.05,.08,.98)
        local label=panel:CreateFontString(nil,"OVERLAY","GameFontNormal")
        label:SetPoint("TOP",0,-12)
        label:SetText("Diagnostics    Ctrl+C to copy all    Esc to close")
        summary=panel:CreateFontString(nil,"OVERLAY","GameFontHighlight")
        summary:SetPoint("TOP",0,-40)
        reportBox=CreateFrame("EditBox",nil,panel,"InputBoxTemplate")
        reportBox:SetSize(490,26)
        reportBox:SetPoint("BOTTOM",0,12)
        reportBox:SetMaxLetters(0)
        reportBox:SetMaxBytes(0)
        reportBox:SetAutoFocus(false)
        reportBox:SetScript("OnEscapePressed",closeReport)
        reportBox:SetScript("OnEnterPressed",closeReport)
        local close=CreateFrame("Button",nil,panel,"UIPanelCloseButton")
        close:SetPoint("TOPRIGHT")
        close:SetScript("OnClick",closeReport)
    end
    reportBox:GetParent():Show()
    local report,headline
    if bugs then
        report=L.bugReport()
        headline=("Bug log    %d/%d saved    Includes your own notes"):format(#(L.db.bugs or {}),bugLimit)
    else report,headline=L.diagnosticReport() end
    summary:SetText(headline)
    reportBox:SetText(report)
    reportBox:SetFocus()
    reportBox:HighlightText()
end
function L.bugCommand(arg,note)
    if note~=nil then
        note=cleanNote(note)
        if #note>160 then print("Bug note too long. Use up to 160 bytes.") return end
        recordBug("UI",nil,note~="" and note or "Issue marked")
        print("Issue saved locally. Use /bg bugs to copy the report.")
    elseif arg=="on" or arg=="off" then
        L.bugTracking=arg=="on"
        L.db.bugTracking=L.bugTracking
        print("Automatic bug tracking is "..arg..". Your saved reports are unchanged.")
    elseif arg=="clear confirm" then
        closeReport()
        L.db.bugs=nil
        print("Bug log cleared.")
    elseif arg=="clear" then
        print("Type /bg bugs clear confirm to erase all saved errors and notes.")
    elseif arg=="" or arg=="report" then
        showReport(true)
    else
        print("Use /bg bugs, /bg bugs on, off or clear. Add a note with /bg bug <description>.")
    end
    if L.f.toolsPage=="performance" and L.ui.root and L.ui.root:IsShown() then L.refresh() end
end
function L.bugSettings(x,w)
    local U,list=L.ui,L.db.bugs or {}
    U.box(x,536,w,260)
    U.label(x+18,546,190,32,"Bug log    "..#list.."/"..bugLimit,17,nil,L.theme.text)
    U.button(x+w-395,546,138,32,L.bugTracking and "Tracking on" or "Tracking off",function()
        L.bugCommand(L.bugTracking and "off" or "on")
    end,L.bugTracking,14,"Save addon errors locally for troubleshooting.")
    U.button(x+w-250,546,105,32,"Mark issue",function() L.bugCommand(nil,"") end,false,14,"Save a timestamp so you can find this moment in the bug log.")
    U.button(x+w-138,546,120,32,"Copy report",function() showReport(true) end,false,14,"Open the report and press Ctrl+C to copy it. Nothing is sent automatically.")
    U.label(x+18,585,w-36,24,"Add a note with /bg bug <description>. Clear the log with /bg bugs clear.",13)
    if #list==0 then U.label(x+18,620,w-36,30,"No errors or notes saved.",15) end
    for i=1,math.min(5,#list) do
        local y=613+(i-1)*34
        U.rect(x+18,y,w-36,1,U.tint(.18))
        U.label(x+18,y,w-36,33,describe(list[i]),13,nil,list[i].note and "91d8ff" or "ffad85")
    end
    U.finish(810)
end
function L.debugCommand(arg,value)
    local log=L.db.betaLog or {limit=48,entries={},enabled=false}
    if arg=="on" then
        closeReport()
        log.enabled=true
        L.db.betaLog,L.diagnostics=log,log.entries
    elseif arg=="limit" then
        local n=tonumber(value)
        if not validLimit(n) then print("Use /bg debug limit 16-256") return end
        closeReport()
        log.limit=n
        while #log.entries>n do table.remove(log.entries,1) end
        L.db.betaLog=log
    elseif arg=="off" or arg=="clear" then
        closeReport()
        log.entries={}
        if arg=="off" then log.enabled=false end
        L.db.betaLog=log
        L.diagnostics=log.enabled and log.entries or nil
    elseif L.diagnostics and arg=="report" then showReport() return
    elseif L.diagnostics then
        for _,entry in ipairs(L.diagnostics) do print(entry) end
    end
    print(L.title.." log limit "..log.limit..(L.diagnostics and " • diagnostics on. /bg debug report to copy, /bg debug off to clear." or " • diagnostics off. /bg debug on to start."))
end
L.styles={"Classic","Kitty Pop","Alliance","Horde","Graphite","Weed"}
-- Window, accent and secondary trim. Keep the saved key independent of list order.
L.palettes={
    Classic={"02060b",L.defaultAccent,"14b8ff"},
    ["Kitty Pop"]={"fffafd","ff68ab","ff98c6"},
    Alliance={"081a3b","378aff","ffcd60"},
    Horde={"20090d","e23938","edab62"},
    Graphite={"0b0b0c","bcbec2","d3d4d6"},
    Weed={"04110e","63ff70","bd8bff"},
}
-- CR and MMR need two distinct hues even when the window accent is red.
local plotColors={
    ["Kitty Pop"]={"c40960","552190","ff75b0","be99ff"},
    Alliance={"945000","1047a2","ffcd60","5fabff"},
    Horde={"ac131c","744400","ff595d","ffcb78"},
    Graphite={"25262a","84383f","fafafa","ed9298"},
    Weed={"09613a","6421af","82ff59","ce9aff"},
}
local function validHex(v)
    return type(v)=="string" and #v==6 and v:match("^%x+$")
end
function L.rgb(hex)
    return tonumber(hex:sub(1,2),16)/255,tonumber(hex:sub(3,4),16)/255,tonumber(hex:sub(5),16)/255
end
function L.setAccent(hex)
    local o=L.options
    local palette=L.palettes[o.style] or L.palettes.Classic
    if not validHex(hex) then hex=palette[2] end
    hex=hex:lower()
    L.options.accent=hex
    local r,g,b=L.rgb(hex)
    -- Keep labels legible even with a very dark custom swatch.
    local lift=math.max(.16,.62-(.21*r+.72*g+.07*b)*.68)
    local function tint(v) return v+(1-v)*lift end
    local function byte(v) return math.floor(255*v+.5) end
    local x,y,z=tint(r),tint(g),tint(b)
    L.theme={r=r,g=g,b=b,custom=hex~=L.defaultAccent,
        ink={x,y,z},text=("%02x%02x%02x"):format(byte(x),byte(y),byte(z)),
        pale=("%02x%02x%02x"):format(byte(.6+.4*r),byte(.6+.4*g),byte(.6+.4*b))}
    local t=L.theme
    t.bg={L.rgb(o.background or palette[1])}
    local function mix(a,c,k)
        return {a[1]*(1-k)+c[1]*k,a[2]*(1-k)+c[2]*k,a[3]*(1-k)+c[3]*k}
    end
    local base=t.bg
    t.light=.21*base[1]+.72*base[2]+.07*base[3]>.56
    local pair=plotColors[o.style]
    local i=t.light and 1 or 3
    t.crHex=pair and pair[i] or (t.light and "ab084a" or "ff8273")
    t.mmrHex=pair and pair[i+1] or (t.light and "0554ab" or t.text)
    t.styled=o.style~="Classic" or o.background~=nil
    t.trim=o.style=="Classic" and t.ink or {L.rgb(palette[3])}
    if o.style~="Classic" then t.pale=palette[3] end
    local paper=t.light and {1,1,1} or {.013,.018,.037}
    t.panel=mix(base,paper,t.light and .75 or .48)
    t.tab=mix(t.panel,{r,g,b},t.light and .16 or .15)
    local brightness=.21*r+.72*g+.07*b
    local strength=t.light and math.max(.12,(.64-brightness)/math.max(.01,1-brightness))
        or math.max(.46,1-.34/math.max(.01,brightness))
    t.active=mix({r,g,b},paper,strength)
    t.foreground=t.light and {.22,.075,.16} or {1,1,1}
    t.colors={}
end

-- Accept only known fields, including when importing a backup from chat.
local fieldLists={}
local function keys(fields)
    if not fieldLists[fields] then
        local list={}
        for name in fields:gmatch("%S+") do list[#list+1]=name end
        fieldLists[fields]=list
    end
    return fieldLists[fields]
end
local function clean(src, strings, numbers)
    local out = {}
    if type(src) ~= "table" then return out end
    local names=keys(strings)
    for i=1,#names do
        local k=names[i]
        local v = src[k]
        if type(v)=="string" and #v<=256 and v:find("%S") and not v:find("[|%c]") then out[k] = v end
    end
    names=keys(numbers)
    for i=1,#names do
        local k=names[i]
        local v = src[k]
        if v and type(v) == "number" and v > -1e13 and v < 1e13 and v == math.floor(v) then out[k] = v end
    end
    return out
end

local ratings = "before cr dc pre mmr dm"
local matchFields="b t season size seconds wins losses winner tierCR tierIcon arena0 arena1 arenaSide "..ratings
local playerFields="role team damage healing kb deaths hk honor wins losses "..ratings
-- Blizzard uses |n in scoreboard headings. Keep labels on one line, without
-- allowing imported chat markup to reach a FontString or tooltip.
function L.statName(name,id)
    if type(name)=="string" and #name<=256 then
        name=name:gsub("|n"," "):gsub("[\r\n]+"," ")
        if name:find("%S") and not name:find("[|%c]") then return name end
    end
    if id then return tostring(id) end
end
function L.teamMMR(m,side)
    if m.b~=2 and m.b~=3 then return end
    local n
    if side==0 then n=m.arena0 elseif side==1 then n=m.arena1 end
    if n and n>0 then return n end
end
function L.mmrValue(m)
    if m.mmr and m.mmr>0 then return m.mmr end
    return L.teamMMR(m,m.arenaSide) or nil
end
local validArrays
local function validShuffle(v)
    local w,l=v.wins,v.losses
    if w==nil then w=0 end
    if l==nil then l=0 end
    return type(w)=="number" and type(l)=="number" and w>=0 and l>=0
        and w+l<=6 and w==math.floor(w) and l==math.floor(l)
end
local function normalizeRating(v,importing)
    if v.before and v.dc and not v.cr then
        local final=v.before+v.dc
        if v.before>=0 and final>=0 and final<1e13 then v.cr=final
        elseif importing then return false end
    end
    return not importing or ((not v.before or v.before>=0) and (not v.cr or v.cr>=0))
end
-- Transfers are atomic. Do not silently discard malformed fields that
-- would change an outcome, rating, identity or resumed match.
local function intact(src,out,fields)
    for _,k in ipairs(keys(fields)) do
        if src[k]~=nil and out[k]==nil then return false end
    end
    return true
end
local function side(v) return v==nil or v==0 or v==1 end
local function flags(src,fields)
    for _,k in ipairs(keys(fields)) do
        if src[k]~=nil and type(src[k])~="boolean" then return false end
    end
    return true
end
local function validReadings(v)
    if (v.before or 0)<0 or (v.cr or 0)<0 then return false end
    if v.derived~=nil and v.derived~="pre" and v.derived~="mmr" then return false end
    if v.derived and not v[v.derived] then return false end
    if v.cr and v.dc and v.cr<v.dc then return false end
    if v.dm and ((v.pre and v.pre+v.dm<0) or (v.mmr and v.mmr<v.dm)) then return false end
    if v.pre and v.pre<0 or v.mmr and v.mmr<0 then return false end
    if v.cr and v.before and v.dc and v.before+v.dc~=v.cr then return false end
    if v.mmr and v.pre and v.dm and v.pre+v.dm~=v.mmr then return false end
    return true
end
local function validate(src,importing)
    if not validArrays(src) then return end
    local m = clean(src,"id char spec map result guid tierName",matchFields)
    if not (m.id and m.char and m.t and m.t > 0 and m.t < 4102444800 and L.brackets[m.b]) then return end
    if importing and (m.b==2 or m.b==3) and
        (not intact(src,m,"arena0 arena1") or (m.arena0 or 0)<0 or (m.arena1 or 0)<0) then return end
    if m.b~=2 and m.b~=3 then
        m.arena0,m.arena1,m.arenaSide=nil,nil,nil
    else
        if m.arena0 and m.arena0<=0 then m.arena0=nil end
        if m.arena1 and m.arena1<=0 then m.arena1=nil end
        if m.arenaSide~=0 and m.arenaSide~=1 then m.arenaSide=nil end
    end
    if m.result ~= "Win" and m.result ~= "Loss" and m.result ~= "Draw" then m.result = nil end
    if type(src.seconds)=="number" and src.seconds>-1e13 and src.seconds<1e13 then m.seconds=math.floor(src.seconds) end
    if importing then
        if not intact(src,m,"season seconds size wins losses winner tierCR tierIcon "..ratings) or not intact(src,m,"guid map result spec tierName")
            or (m.size or 0)<0 or (m.tierCR or 0)<0 or (m.tierIcon or 0)<0
            or (m.wins or 0)<0 or (m.losses or 0)<0 or (src.provisionalWinner and m.winner==nil)
            or not flags(src,"finished provisionalWinner finalRoster")
            or not m.id:find("%S") or not m.char:find("%S")
            or not side(src.scoreSide) or not side(src.assignedSide)
            or not side(src.arenaSide)
            -- Legacy scoreboards saved the signed or unsigned unknown-winner
            -- sentinel. Keep the historical record intact on a round trip.
            or (not side(m.winner) and m.winner~=2 and m.winner~=-1 and m.winner~=4294967295)
            or (m.season or 0)<0 or not validReadings(src) then return end
        if m.b==1 and src.counters~=nil and type(src.counters)~="table" then return end
    end
    if m.seconds and m.seconds<0 then return end
    if m.b==1 and not validShuffle(src) then return end
    if m.b~=6 and not normalizeRating(m,importing) then return end
    m.finished = src.finished == true
    if m.b~=1 and (src.assignedSide==0 or src.assignedSide==1) then m.assignedSide=src.assignedSide end
    if m.b~=1 and (src.scoreSide==0 or src.scoreSide==1) then m.scoreSide=src.scoreSide end
    if m.winner~=nil and src.provisionalWinner==true then m.provisionalWinner=true end
    m.finalRoster = src.finalRoster == true
    if src.derived=="pre" or src.derived=="mmr" then m.derived=src.derived end
    m.players, m.rounds = {}, {}
    local foundMe,guids=false,{}
    if type(src.players) == "table" then
        for i=1,math.min(80,#src.players) do
            local v = src.players[i]
            if type(v) == "table" then
                local p = clean(v,"guid name class spec",playerFields)
                if importing then
                    if not intact(v,p,playerFields) or not intact(v,p,"guid name class spec")
                        or not side(v.team) or not flags(v,"me") or not validReadings(v)
                        or v.me and m.guid and p.guid and m.guid~=p.guid
                        or v.me==false and m.guid and p.guid==m.guid then return end
                    for _,field in ipairs(keys("damage healing kb deaths hk honor role wins losses")) do
                        if (p[field] or 0)<0 then return end
                    end
                end
                if importing and p.guid then
                    if guids[p.guid] then return end
                    guids[p.guid]=true
                end
                if m.b==1 and not validShuffle(v) then
                    if importing then return end
                    p.wins,p.losses=nil,nil
                end
                if m.b~=6 and not normalizeRating(p,importing) then return end
                -- Older exports may omit the self flag. Keep an exact recorder
                -- GUID stable through normalization and subsequent exports.
                p.me = v.me == true or (m.guid~=nil and p.guid==m.guid)
                if p.team~=0 and p.team~=1 then p.team=nil end
                if p.me and (m.b==2 or m.b==3) and p.team then m.arenaSide=p.team end
                if p.me and foundMe then return end
                foundMe=foundMe or p.me
                if v.derived=="pre" or v.derived=="mmr" then p.derived=v.derived end
                p.stats = {}
                if type(v.stats) == "table" then
                    for j=1,math.min(32,#v.stats) do
                        local s = clean(v.stats[j],"","value id")
                        if importing and v.stats[j].id~=nil and (not s.id or s.id<0) then return end
                        s.name=L.statName(v.stats[j].name,s.id)
                        if not s.name or s.value==nil then return end
                        table.insert(p.stats,s)
                    end
                end
                table.insert(m.players,p)
            end
        end
    end
    if m.b==2 or m.b==3 then
        m.arenaSide=m.arenaSide or m.scoreSide or m.assignedSide
    end
    if m.b == 6 then
        m.derived=nil
        for _,p in ipairs(m.players) do p.derived=nil end
        for k in ratings:gmatch("%S+") do
            m[k] = nil
            for _,p in ipairs(m.players) do p[k] = nil end
        end
    end
    if m.b == 1 then
        for i=1,src.rounds and #src.rounds or 0 do
            local r = src.rounds[i]
            if type(r)=="table" and (r.result=="Win" or r.result=="Loss" or r.result=="Draw") and type(r.allies)=="table" then
                local a = {}
                if importing then
                    local count=0
                    for key,value in pairs(r.allies) do
                        if type(key)~="string" or type(value)~="boolean" then return end
                        if value then count=count+1 end
                    end
                    if count>3 then return end
                end
                for _,p in ipairs(m.players) do
                    local key = p.guid or p.name
                    if key and r.allies[key]==true then a[key] = true
                    elseif p.name and r.allies[p.name]==true then a[p.name]=true end
                end
                if importing then
                    for key,value in pairs(r.allies) do if value and not a[key] then return end end
                end
                table.insert(m.rounds,{result=r.result,allies=a})
            else return end
        end
        if type(src.counters)=="table" then
            m.counters={}
            local n=0
            for key,value in pairs(src.counters) do
                n=n+1
                if importing and n>6 then return end
                if type(key)=="string" and #key<=256 and key:find("%S") and not key:find("[|%c]") and type(value)=="number"
                    and value>=0 and value<=6 and value==math.floor(value) then
                    m.counters[key]=value
                elseif importing then return end
            end
        end
    end
    return m
end

local migrations = {
    function(db) db.matches = db.matches or db.history or {} end,
    function(db) db.options = db.options or {} end,
    -- A legacy history is retained as the recovery source. Never replace a
    -- populated current list or re-import old data after an intentional clear.
    function(db)
        if db.matches==nil and type(db.history)=="table" then db.matches=db.history end
    end,
}
local function quality(m)
    -- A provisional outcome on an unfinished record cannot supersede a
    -- completed record with the same ID, even if its outcome is unknown.
    return (m.finished and 100000 or 0)+(m.result and 10000 or 0)+#m.players*10+#m.rounds+
        (m.cr and 1 or 0)+(m.mmr and 1 or 0)
end
function L.hudOptions(hud)
    if type(hud)~="table" then hud={} end
    local out={enabled=hud.enabled==true,plain=hud.plain==true,locked=hud.locked==true,
        cr1=hud.cr1==true,cr5=hud.cr5==true,queues=hud.queues~=false,scale=100}
    for b=1,5 do
        out[b]=hud[b]==true or (hud[b]==nil and (b==1 or b==3 or b==5))
    end
    if type(hud.scale)=="number" and hud.scale>=70 and hud.scale<=160 then out.scale=math.floor(hud.scale) end
    local function setting(k,default,low,high)
        local v=hud[k]
        out[k]=type(v)=="number" and v>=low and v<=high and math.floor(v) or default
    end
    setting("font",1,1,4)
    setting("size",14,11,24)
    setting("gap",1,0,12)
    setting("opacity",75,0,100)
    out.border=hud.border~=false
    out.outline=hud.outline==true or (hud.outline==nil and out.plain)
    out.shadow=hud.shadow~=false
    for _,key in ipairs({"textColor","gainColor","lossColor"}) do
        local hex=hud[key]
        if type(hex)=="string" and hex:match("^%x%x%x%x%x%x$") then out[key]=hex end
    end
    for _,k in ipairs({"x","y"}) do
        if type(hud[k])=="number" and hud[k]>=0 and hud[k]<=1 then out[k]=hud[k] end
    end
    return out
end
function L.init()
    local db = AlexstrazsasAddonDB
    if db == nil then db = {} end
    if type(db)~="table" then db = {recovery=db} end
    local v = tonumber(db.version) or 0
    if v~=v then v=0 end
    if v > #migrations then print(L.title.." requires an updated addon for this database.") return end
    for i=math.max(1,math.floor(v)+1),#migrations do migrations[i](db) end
    local o = clean(db.options,"","scale angle x y width height")
    local tools=type(db.options)=="table" and db.options.tools
    if type(tools)~="table" then tools={} end
    o.tools={}
    o.tools.loot=tools.loot~=false
    o.tools.uiTweaks=tools.uiTweaks~=false
    for i=1,8 do o.tools["hoverBar"..i]=tools["hoverBar"..i]==true end
    o.tools.hideQuests=tools.hideQuests==true
    o.tools.confirmVendor=tools.confirmVendor==true
    o.tools.confirmMail=tools.confirmMail==true
    for _,field in ipairs({"lootX","lootY"}) do
        local v=tools[field]
        if type(v)=="number" and v>=0 and v<=1 then o.tools[field]=v end
    end
    for _,k in ipairs({"stats","items","sheet","ring","casts","flags","top","roster"}) do
        o.tools[k]=tools[k]~=false
    end
    o.targeting=L.targetOptions(type(db.options)=="table" and db.options.targeting)
    o.roster=L.rosterOptions(type(db.options)=="table" and db.options.roster)
    -- Older versions saved false even for players who never chose a color.
    o.tools.cursorVersion=2
    o.tools.flagClean=tools.flagClean==true
    L.initTimers(o.tools,tools)
    for _,k in ipairs({"objectives","flagHP"}) do
        o.tools[k]=tools[k]~=false
    end
    o.tools.flagClass=tools.flagClass~=false
    o.tools.flagRole=tools.flagRole~=false
    o.tools.flagDrop=tools.flagDrop~=false
    local dx,dy=tools.dropX,tools.dropY
    if type(dx)=="number" and dx>=0 and dx<=1 and type(dy)=="number" and dy>=0 and dy<=1 then
        o.tools.dropX,o.tools.dropY=dx,dy
    end
    o.tools.classColor=tools.cursorVersion~=2 or tools.classColor~=false
    o.tools.gcd=tools.gcd~=false
    o.tools.combat=tools.combat==true
    for k,range in pairs({diameter={20,100,44},weight={1,6,3}}) do
        local n=tools[k]
        o.tools[k]=type(n)=="number" and n>=range[1] and n<=range[2] and math.floor(n) or range[3]
    end
    o.hidden = type(db.options)=="table" and db.options.hidden==true
    o.opaque = not (type(db.options)=="table" and db.options.opaque==false)
    local hud=type(db.options)=="table" and db.options.hud
    o.hud=L.hudOptions(hud)
    L.db, L.options, L.index = db, o, {}
    local saved=type(db.options)=="table" and db.options or {}
    local style,accent=saved.style,saved.accent
    if style=="Void Bloom" then
        style="Graphite"
        if accent=="b676ff" then accent=nil end
    elseif style=="Fel Fire" then
        style="Weed"
        if accent=="83ef50" then accent=nil end
    end
    o.style=type(style)=="string" and L.palettes[style] and style or "Classic"
    o.background=validHex(saved.background) and saved.background:lower() or nil
    L.setAccent(accent)
    local old = db.matches
    local matches,sources,quarantine={},{},{}
    if type(db.quarantine)=="table" then
        for _,raw in pairs(db.quarantine) do quarantine[#quarantine+1]=raw end
    elseif db.quarantine~=nil then quarantine[1]=db.quarantine end
    local recovered=#quarantine
    if type(db.titleProgress)~="table" then db.titleProgress={} end
    for source,raw in pairs(type(old)=="table" and old or {old}) do
        local m = validate(raw)
        local prior=m and L.index[m.id]
        if m and (not prior or quality(m)>quality(prior)) then
            if L.restoreArena then L.restoreArena(m) end
            if prior then
                table.insert(quarantine,old[sources[m.id]])
                -- The index and list refer to the same staged table.
                for k in pairs(prior) do prior[k]=nil end
                for k,v in pairs(m) do prior[k]=v end
            else
                matches[#matches+1]=m
                L.index[m.id]=m
            end
            sources[m.id]=source
        else
            -- A duplicate ID may carry different data. Keep the original for recovery.
            table.insert(quarantine,raw)
        end
    end
    db.options,db.version,db.matches,db.quarantine=o,#migrations,matches,quarantine
    if #quarantine>recovered then
        print(L.title.." has "..#db.quarantine.." entries in recovery. See Settings > Account history.")
    end
    L.cached=nil
    AlexstrazsasAddonDB = db
    restoreBugs(db)
    restoreLog(db)
    return true
end

function L.insert(m)
    if L.index[m.id] then L.trace("Duplicate ID skipped") return false end
    L.revision=(L.revision or 0)+1
    L.index[m.id]=m
    table.insert(L.db.matches,m)
    return true
end

local E = C_EncodingUtil
local transferLimit=16000000
function L.export()
    -- The clipboard and local backup use the same import format. Validate
    -- before either presents a GL2 string that Restore would reject.
    local seen,count={},0
    for i,raw in ipairs(L.db.matches) do
        local m=validate(raw,true)
        if not m or seen[m.id] then
            return nil,"Transfer cancelled at match "..i..". Existing backup unchanged. Back up SavedVariables."
        end
        seen[m.id],count=true,i
    end
    for k in pairs(L.db.matches) do
        if type(k)~="number" or k<1 or k>count or k~=math.floor(k) then
            return nil,"Transfer cancelled. Incomplete history list. Existing backup unchanged. Back up SavedVariables."
        end
    end
    local ok,payload=pcall(function()
        local bytes=E.SerializeCBOR(L.db.matches)
        if bytes then return E.EncodeBase64(bytes) end
    end)
    if not ok or type(payload)~="string" or payload=="" then
        return nil,"Could not encode history. Use a SavedVariables file backup."
    end
    if #payload+4>transferLimit then
        return nil,"History exceeds the transfer limit. Use a SavedVariables file backup."
    end
    return "GL2."..payload
end
function L.backup()
    local text,reason=L.export()
    if not text then return reason end
    L.db.backup=text
    return "Local backup saved."
end
-- Validate nested arrays before sanitizing fields so imports never silently
-- drop rows after a hole or truncate an oversized roster.
local function array(t,limit)
    if t==nil then return true end
    if type(t)~="table" then return false end
    if not next(t) then return true end
    local count,last=0,0
    for k,v in pairs(t) do
        if type(k)~="number" or k<1 or k>limit or k~=math.floor(k) or type(v)~="table" then return false end
        count,last=count+1,math.max(last,k)
    end
    return count==last
end
validArrays=function(row)
    if type(row)~="table" or not array(row.players,80) or not array(row.rounds,6) then return false end
    if row.b~=1 and row.rounds and next(row.rounds) then return false end
    if not row.players then return true end
    for _,p in ipairs(row.players) do
        if not array(p.stats,32) then return false end
    end
    return true
end
function L.import(str)
    if type(str)~="string" or str:sub(1,4)~="GL2." or #str>transferLimit then return "Invalid or oversized export" end
    local ok, rows = pcall(function() return E.DeserializeCBOR(E.DecodeBase64(str:sub(5))) end)
    if not ok or type(rows)~="table" then return "Invalid backup" end
    local count=0
    for k in pairs(rows) do
        if type(k)~="number" or k<1 or k~=math.floor(k) then return "Invalid backup" end
        count=count+1
    end
    local batch,seen = {},{}
    for i=1,count do if rows[i]==nil then return "Invalid backup" end end
    for i,row in ipairs(rows) do
        batch[i] = validate(row,true)
        if not batch[i] then return "Invalid match "..i end
        if seen[batch[i].id] then L.trace("Duplicate ID in import") return "Duplicate match ID at "..i end
        seen[batch[i].id]=true
    end
    local n = 0
    for _,m in ipairs(batch) do if L.insert(m) then n=n+1 end end
    if n>0 then L.updateOverlay() end
    return n.." matches added"
end
