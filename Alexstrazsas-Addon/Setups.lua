local _,L=...
local U=L.ui
local function public(v)
    if issecretvalue and issecretvalue(v) or canaccessvalue and not canaccessvalue(v) then error("restricted") end
    return v
end
local function identity()
    local id=UnitGUID("player")
    local name,realm=UnitFullName("player")
    local _,class=UnitClass("player")
    local api=C_SpecializationInfo or {}
    local spec=(api.GetSpecialization or GetSpecialization)()
    if not id or not name or not class or not spec then return end
    local sid,label=(api.GetSpecializationInfo or GetSpecializationInfo)(spec)
    if not sid or not label then return end
    return id..":"..sid,name.."-"..(realm or GetNormalizedRealmName()).." / "..label,id,class
end
local function storage()
    if not L.db.setups then L.db.setups={saved={},undo={}} end
    local db=L.db.setups
    if not db.saved then db.saved={} end
    if not db.undo then db.undo={} end
    return L.db.setups
end
local function copy(t)
    local out={}
    for k,v in pairs(t) do if type(v)~="table" then out[k]=v end end
    return out
end
local function timerSettings(guid)
    local tools=L.options.tools
    local profile=tools.timerProfiles[guid]
    if profile and profile.active then return copy(profile) end
    local t={}
    L.initTimers(t,tools)
    return copy(t)
end
local function macros()
    local list={}
    local common,personal=GetNumMacros()
    local split=MAX_ACCOUNT_MACROS or (Constants and Constants.MacroConsts and Constants.MacroConsts.MAX_ACCOUNT_MACROS) or 120
    for i=1,common+personal do
        local index=i<=common and i or split+i-common
        local name,icon,body=GetMacroInfo(index)
        body=body or (GetMacroBody and GetMacroBody(index))
        assert(public(name) and public(icon) and type(public(body))=="string")
        list[index]={name=name,icon=icon,body=body,personal=i>common}
    end
    return list
end
local function slotInfo(i,list)
    local action=GetActionInfo or (C_ActionBar and C_ActionBar.GetActionInfo)
    local kind,id,sub=action(i)
    if public(kind)=="spell" and public(sub)=="assistedcombat" then
        return {kind="spell",sub=sub,id=public(C_AssistedCombat and C_AssistedCombat.GetActionSpell())}
    end
    if public(kind)=="macro" then
        -- Retail can return the displayed spell/item (or zero) instead of the macro index.
        local text=C_ActionBar and C_ActionBar.GetActionText or GetActionText
        local ok,label=pcall(text,i)
        local index
        if ok and public(label) and label~="" then
            for n,m in pairs(list or {}) do
                if m.name==label then
                    if index then return {kind="macro"} end
                    index=n
                end
            end
        elseif (not text or ok and not label) and (not public(sub) or sub=="") and list and list[public(id)] then
            index=id
        end
        return {kind="macro",id=index}
    end
    if public(kind) then return {kind=kind,id=public(id),sub=public(sub)} end
    local has=HasAction or (C_ActionBar and C_ActionBar.HasAction)
    if has and public(has(i)) then return {kind="unknown"} end
    return false
end
local function bars(_,list)
    local t={}
    -- Include the second page, stance pages and bars 6–8. Skip vehicle and override pages.
    for i=1,180 do
        if i<=120 or i>=145 then t[i]=slotInfo(i,list) end
    end
    return t
end
local function bindingContext(cmd)
    local get=C_KeyBindings and C_KeyBindings.GetBindingContextForAction
    return get and public(get(cmd)) or 0
end
local function bindings()
    -- Housing editor and normal gameplay can both own the same key.
    local b={keys={},commands={},contexts={},order={},set=GetCurrentBindingSet()}
    local n=GetNumBindings()
    assert(n>0 and (b.set==1 or b.set==2))
    for i=1,n do
        local values={GetBinding(i)}
        local cmd=public(values[1])
        if cmd and cmd~="" and not cmd:match("^HEADER") then
            b.commands[cmd]=true
            local context=bindingContext(cmd)
            local group=b
            if context~=0 then
                group=b.contexts[context] or {keys={},order={}}
                b.contexts[context]=group
            end
            for j=3,#values do
                local key=public(values[j])
                if key and key~="" then
                    if not group.keys[key] then group.order[#group.order+1]=key end
                    group.keys[key]=cmd
                end
            end
        end
    end
    assert(next(b.commands))
    return b
end
local function characterVar(name)
    local value,_,account,character,locked,secure,readonly=C_CVar.GetCVarInfo(name)
    -- This local per-character preference isn't necessarily stored on the server.
    if public(value) and (character or name:lower()=="nameplateshowself") and not account and not locked and not secure and not readonly then
        return value
    end
end
local function resourceValue()
    local get=C_CVar and C_CVar.GetCVar or GetCVar
    if get then
        local ok,v=pcall(get,"nameplateShowSelf")
        if ok and (v=="1" or v=="0") then return v end
    end
    local ok,v=pcall(characterVar,"nameplateShowSelf")
    if ok then return v end
end
function L.resourceCommand(arg)
    if InCombatLockdown() then print(L.title.." • Leave combat first.") return end
    local value=arg=="off" and "0" or arg=="on" and "1"
    if not value then print("Use /bg resource off or /bg resource on") return end
    local ok=pcall(C_CVar and C_CVar.SetCVar or SetCVar,"nameplateShowSelf",value)
    if ok and resourceValue()==value then
        print(L.title.." • Personal resource display "..arg)
    else
        print(L.title.." • Open WoW Edit Mode, select Personal Resource Display and hide the health and power bars.")
    end
    L.refresh()
end
local function variables()
    local vars={}
    vars.nameplateShowSelf=resourceValue()
    local commands=ConsoleGetAllCommands or C_Console.GetAllCommands
    for _,entry in ipairs(commands()) do
        local name=entry.command
        if type(name)=="string" and (not Enum or not Enum.ConsoleCommandType or entry.commandType==Enum.ConsoleCommandType.Cvar) then
            local ok,v=pcall(characterVar,name)
            if ok and v and name:lower()~="nameplateshowself" then vars[name]=v end
        end
    end
    assert(next(vars))
    return vars
end
local function layout()
    local m=EditModeManagerFrame
    if m.overrideLayoutInfo then return end
    local active=m:GetActiveLayoutInfo()
    local result={name=active.layoutName,kind=active.layoutType,index=m.layoutInfo.activeLayout}
    if result.kind~=Enum.EditModeLayoutType.Preset then
        result.data=C_EditMode.ConvertLayoutInfoToString(active)
    end
    return result
end
local groups={
    {"macros","Macros",macros},{"bindings","Keybinds",bindings},
    {"layout","WoW layout",layout},{"vars","Character settings",variables},{"timers","BG timer profile",timerSettings},
    {"bars","Action bars",bars}
}
local selected,notice,details
local function sameSpec(a,b)
    local id=type(a)=="string" and a:match(":(%d+)$")
    return id and type(b)=="string" and id==b:match(":(%d+)$")
end
local enabled={}
local function pvpSlots()
    local get=C_SpecializationInfo and C_SpecializationInfo.GetPvpTalentSlotInfo or GetPvpTalentSlotInfo
    if not get then return end
    local t={}
    for i=1,3 do
        local slot=get(i)
        if slot and slot.enabled then t[i]=public(slot.selectedTalentID) or false end
    end
    if next(t) then return t end
end
local function snapshot()
    local key,name,guid,class=identity()
    if not key then return end
    local p={key=key,name=name,class=class,stamp=time(),guid=guid,barVersion=2,level=UnitLevel and UnitLevel("player")}
    local old=L.options.tools.timerProfiles[guid]
    if old then p.previousTimers=copy(old) end
    if C_Traits and C_Traits.GenerateImportString and C_ClassTalents and C_ClassTalents.GetActiveConfigID then
        local ok,v=pcall(function()
            return public(C_Traits.GenerateImportString(C_ClassTalents.GetActiveConfigID()))
        end)
        if ok and type(v)=="string" and #v>0 then p.talents=v end
    end
    local missing={}
    local readable,pvp=pcall(pvpSlots)
    if readable then p.pvp=pvp end
    for _,g in ipairs(groups) do
        local ok,v=pcall(g[3],guid,p.macros)
        if ok and v then p[g[1]]=v else missing[#missing+1]=g[2] end
    end
    return p,table.concat(missing,", ")
end
local function matchMacro(list,m,forSlot)
    if not m then return end
    local found,conflict
    for id,v in pairs(list) do
        if v.name==m.name then
            -- A duplicate label cannot be verified with GetActionText after placement.
            if forSlot and (found or v.body~=m.body) then return nil,true end
            if v.body==m.body then found=id else conflict=true end
        end
    end
    return found,conflict
end
local function restoreMacros(src,dst)
    local skipped=0
    local current=dst.macros
    for _,m in pairs(src.macros) do
        local found,conflict=matchMacro(current,m)
        if not found then
            if m.personal and not conflict and #m.body<=255 and CreateMacro then
                pcall(CreateMacro,m.name,m.icon,m.body,true)
                -- Creating a macro can renumber the entire character list.
                current=macros()
            end
            if not matchMacro(current,m) then skipped=skipped+1 end
        end
    end
    return skipped
end
local function pickupMount(id,journal)
    -- Pickup takes a filtered display index. GetActionInfo stores a mount ID.
    local api=C_MountJournal
    if not journal.scanned then
        for index=1,api.GetNumDisplayedMounts() do
            local _,_,_,_,_,_,_,_,_,hidden,collected,mount=api.GetDisplayedMountInfo(index)
            if mount and collected and not hidden then journal[mount]=index end
        end
        journal.scanned=true
    end
    local index=journal[id]
    if not index then return false end
    local _,_,_,_,_,_,_,_,_,hidden,collected,mount=api.GetDisplayedMountInfo(index)
    if mount~=id or not collected or hidden then return false end
    api.Pickup(index)
    return true
end
local function pickup(a,id,journal)
    if a.kind=="spell" then
        local known=C_SpellBook and C_SpellBook.IsSpellKnownOrOverridesKnown or IsSpellKnownOrOverridesKnown
        if a.sub~="assistedcombat" and known and not public(known(id)) then return false end
        local fn=C_Spell and C_Spell.PickupSpell or PickupSpell
        fn(id)
    elseif a.kind=="macro" then PickupMacro(id)
    elseif a.kind=="item" then
        if PlayerHasToy and C_ToyBox and C_ToyBox.PickupToyBoxItem and PlayerHasToy(id) then
            C_ToyBox.PickupToyBoxItem(id)
        else
            local fn=C_Item and C_Item.PickupItem or PickupItem
            fn(id)
        end
    elseif a.kind=="flyout" then
        local book,bank=C_SpellBook,Enum.SpellBookSpellBank.Player
        for line=1,book.GetNumSpellBookSkillLines() do
            local info=book.GetSpellBookSkillLineInfo(line)
            for i=info.itemIndexOffset+1,info.itemIndexOffset+info.numSpellBookItems do
                local item=book.GetSpellBookItemInfo(i,bank)
                if item and item.itemType==Enum.SpellBookItemType.Flyout and item.actionID==id then
                    book.PickupSpellBookItem(i,bank)
                    return true
                end
            end
        end
        return false
    elseif a.kind=="summonmount" then return pickupMount(id,journal)
    elseif a.kind=="summonpet" then C_PetJournal.PickupPet(id)
    else return false end
    return true
end
local function supported(a)
    return not a or a.kind=="spell" or a.kind=="macro" or a.kind=="item" or
        a.kind=="summonmount" or a.kind=="summonpet" or a.kind=="flyout"
end
local function setSlot(i,a,src,list,journal,record)
    local current=slotInfo(i,list)
    if current and not current.id then return false end
    if not a then
        if not current then return true end
        if not supported(current) then return false end
        PickupAction(i)
        if GetCursorInfo() and record then record[i]=true end
        return not slotInfo(i,list)
    end
    local id=a.id
    if a.kind=="spell" and a.sub=="assistedcombat" then
        if src.barVersion~=2 then return false end
        id=C_AssistedCombat.GetActionSpell()
    end
    if a.kind=="macro" then
        id=matchMacro(list,src.macros and src.macros[id],true)
    end
    if not id then return false end
    local function matches(v)
        return v and v.kind==a.kind and v.id==id and (v.sub=="assistedcombat")== (a.sub=="assistedcombat")
    end
    if matches(current) then return true end
    if not supported(current) or not supported(a) then return false end
    if not pickup(a,id,journal) or not GetCursorInfo() then return false end
    PlaceAction(i)
    -- Retain the undo entry even if WoW cannot read the replacement back.
    if record then record[i]=true end
    local placed=slotInfo(i,list)
    return matches(placed)
end
local function restoreBars(src,dst,undo)
    local list=dst.macros and macros() or {}
    local skipped=0
    local missed,journal={},{}
    for i=1,180 do
        local before=skipped
        local a=src.bars[i]
        local wanted=undo and src.changed[i] or (not undo and (a or
            (dst.clearExtras and a==false and dst.bars[i] and src.class==dst.class)))
        if wanted then
            if InCombatLockdown() or GetCursorInfo() then error("busy") end
            local old=dst.bars[i]
            if (a and a.kind=="macro" and src.barVersion~=2) or
                (old and old.kind=="macro" and (not dst.macros or not dst.macros[old.id])) or
                (i>=73 and i<=120 and src.class~=dst.class) then
                skipped=skipped+1
            else
                local ok,placed=pcall(setSlot,i,a,src,list,journal,not undo and dst.changed)
                if GetCursorInfo() then ClearCursor() end
                if not ok or not placed then skipped=skipped+1 end
            end
            if skipped>before then missed[#missed+1]=i end
        end
    end
    if skipped>0 then print(L.title.." • Skipped action slots "..table.concat(missed,", ")) end
    return skipped
end
local function restoreBindings(src,dst,undo)
    local from,to=src.bindings,dst.bindings
    if not SaveBindings or not SetBinding then return 1 end
    if undo and from.set==1 then
        -- Re-select the account's current set without re-writing its keys.
        if to.set~=1 then
            if not LoadBindings then return 1 end
            if LoadBindings(1)==false then return 1 end
            SaveBindings(1)
        end
        return GetCurrentBindingSet()==1 and 0 or 1
    end
    if not from.contexts and C_KeyBindings and C_KeyBindings.GetBindingContextForAction then
        -- Old snapshots discarded overlapping keys. Never apply them to normal gameplay.
        print(L.title.." • Save again on the original character to copy keybinds safely.")
        return 1
    end
    local skipped,changed=0,false
    local function transfer(context,source,target)
        local keys=target and target.keys or {}
        local failed=false
        local function bind(key,cmd)
            local ok,bound=pcall(SetBinding,key,cmd,context~=0 and context or nil)
            if ok and bound then changed=true else failed=true skipped=skipped+1 end
        end
        local function assign(key)
            local cmd=source.keys[key]
            if not to.commands[cmd] or bindingContext(cmd)~=context then
                skipped=skipped+1
            elseif keys[key]~=cmd then bind(key,cmd) end
        end
        if source.order then
            for _,key in ipairs(source.order) do assign(key) end
        else
            for key in pairs(source.keys) do assign(key) end
        end
        -- Keep working destination shortcuts if the replacement failed.
        if not failed then
            for key,cmd in pairs(keys) do
                if not source.keys[key] and from.commands[cmd] then bind(key,nil) end
            end
        end
    end
    transfer(0,from,to)
    for context,group in pairs(from.contexts or {}) do transfer(context,group,to.contexts[context]) end
    if changed then
        SaveBindings(2)
        if GetCurrentBindingSet()~=2 then error("bindings") end
        local saved=bindings()
        local function verify(source,actual)
            for key,cmd in pairs(source.keys) do
                if to.commands[cmd] and (not actual or actual.keys[key]~=cmd) then return false end
            end
            for key,cmd in pairs(actual and actual.keys or {}) do
                if not source.keys[key] and from.commands[cmd] then return false end
            end
            return true
        end
        if skipped==0 then
            if not verify(from,saved) then return 1 end
            for context,group in pairs(from.contexts or {}) do
                if not verify(group,saved.contexts[context]) then return 1 end
            end
        end
    end
    return skipped
end
local function restoreLayout(src)
    local m=EditModeManagerFrame
    local saved=src.layout
    local function find()
        local matching
        for i,v in ipairs(m.layoutInfo.layouts) do
            if saved.kind==Enum.EditModeLayoutType.Preset then
                if v.layoutType==saved.kind and saved.index==i then return i end
            elseif saved.data and v.layoutType~=Enum.EditModeLayoutType.Preset and
                C_EditMode.ConvertLayoutInfoToString(v)==saved.data then
                if saved.name==v.layoutName and saved.kind==v.layoutType then return i end
                matching=matching or i
            end
        end
        return matching
    end
    local id=find()
    if not id and saved.data then
        local kind=Enum.EditModeLayoutType.Character
        if m:AreLayoutsOfTypeMaxed(kind) then return 1 end
        local info=C_EditMode.ConvertStringToLayoutInfo(saved.data)
        if not info then return 1 end
        local used={}
        for _,v in ipairs(m.layoutInfo.layouts) do used[v.layoutName]=true end
        local label="Setup "..src.name:match("^[^-]+")
        local name=label
        for i=2,40 do
            if not used[name] then break end
            name=label.." "..i
        end
        if used[name] or not C_EditMode.IsValidLayoutName(name) then return 1 end
        m:ImportLayout(info,kind,name)
        id=find()
    end
    if not id then return 1 end
    if m.layoutInfo.activeLayout~=id then C_EditMode.SetActiveLayout(id) end
    return C_EditMode.GetLayouts().activeLayout==id and 0 or 1
end
local function restoreVars(src,dst)
    local skipped=0
    for name,value in pairs(src.vars) do
        if name:lower()=="nameplateshowself" then
            if not dst.vars.nameplateShowSelf or (value~="0" and value~="1") then
                skipped=skipped+1
            elseif resourceValue()~=value then
                local ok=pcall(C_CVar and C_CVar.SetCVar or SetCVar,"nameplateShowSelf",value)
                if not ok or resourceValue()~=value then skipped=skipped+1 end
            end
        elseif dst.vars[name]==nil then skipped=skipped+1
        else
            local ok,applied=pcall(function()
                -- Edit Mode can change these values after the initial backup.
                local current=characterVar(name)
                if not current then return false end
                if current==value then return true end
                C_CVar.SetCVar(name,value)
                return characterVar(name)==value
            end)
            if not ok or not applied then skipped=skipped+1 end
        end
    end
    return skipped
end
local function restoreTimers(src,dst,undo)
    local t
    if undo then
        if src.previousTimers then t=copy(src.previousTimers) end
    else
        t=copy(src.timers)
        t.active=true
    end
    L.options.tools.timerProfiles[dst.guid]=t
    L.updateObjectives()
    return 0
end
local apply={macros=restoreMacros,bars=restoreBars,bindings=restoreBindings,
    layout=restoreLayout,vars=restoreVars,timers=restoreTimers}
local pending,run
local function startBuild(src,dst)
    local api=C_ClassTalents
    local active=api.GetActiveConfigID()
    if not C_Timer or not C_Timer.After or C_Traits.ConfigHasStagedChanges(active) then return false end
    local spec=tonumber(dst.key:match(":(%d+)$"))
    local used,match={}
    for _,id in ipairs(api.GetConfigIDsBySpecID(spec)) do
        -- The UI can list a saved config before its details are available.
        local info=C_Traits.GetConfigInfo(id)
        if info and info.name then used[info.name]=true end
        local ok,code=pcall(C_Traits.GenerateImportString,id)
        if ok and code==src.talents then match=id break end
    end
    PlayerSpellsUtil.OpenToClassTalentsTab()
    local frame=PlayerSpellsFrame.TalentsFrame
    if frame:GetConfigID()~=active or frame:IsInspecting() then return false end
    if (frame.IsCommitInProgress and frame:IsCommitInProgress()) or
        (frame.IsSpecActivationInProgress and frame:IsSpecActivationInProgress()) then return false end
    if match then
        -- Blizzard's selector returns immediately if the selection hasn't changed.
        if frame.LoadSystem and frame.LoadSystem:GetSelectionID()==match then
            return frame:LoadConfigInternal(match,true,true)
        end
        frame:SetSelectedSavedConfigID(match,true)
        return true
    end
    for n=1,50 do
        local label="Setup "..n
        if not used[label] then return frame:ImportLoadout(src.talents,label) end
    end
    return false
end
local function waitForBuild(job)
    pending=job
    local tries,stable=0,0
    local function tick()
        if pending~=job then return end
        tries=tries+1
        local ok,ready=pcall(function()
            if InCombatLockdown() or identity()~=job.dst.key then error("interrupted") end
            if job.requested then
                local now=pvpSlots()
                for i,id in pairs(job.requested) do
                    if not now or now[i]~=id then return false end
                end
                return true
            end
            local active=C_ClassTalents.GetActiveConfigID()
            local frame=PlayerSpellsFrame.TalentsFrame
            if frame.IsCommitInProgress and frame:IsCommitInProgress() then return false end
            return active and not C_Traits.ConfigHasStagedChanges(active) and C_Traits.GenerateImportString(active)==job.src.talents
        end)
        stable=ready and stable+1 or 0
        if ok and stable<2 and tries<48 then C_Timer.After(.25,tick) return end
        pending=nil
        run(ok and stable>=2 and "resume" or "timeout",job)
    end
    C_Timer.After(.25,tick)
end
local function restorePvp(src,undo,changed,requested)
    local get=C_SpecializationInfo and C_SpecializationInfo.GetPvpTalentSlotInfo or GetPvpTalentSlotInfo
    local function wanted(i)
        if undo then return src.pvp[i]~=nil and (not src.pvpChanged or src.pvpChanged[i]) end
        return src.pvp[i]
    end
    local before=pvpSlots()
    if not before then return false end
    for i=1,3 do
        local id=src.pvp[i]
        local slot=get(i)
        if wanted(i) and id and slot and slot.enabled and id~=slot.selectedTalentID then
            for _,available in ipairs(slot.availableTalentIDs) do
                if available==id then
                    -- Selecting a talent removes it from its previous slot. Protect
                    -- slots outside this transfer and include displaced slots in Undo.
                    local other
                    for n,v in pairs(before) do if n~=i and v==id then other=n break end end
                    if other and not wanted(other) then break end
                    local ok,accepted=pcall(LearnPvpTalent,id,i)
                    if ok and accepted~=false then
                        requested[i]=id
                        if not undo then
                            changed[i]=true
                            if other then changed[other]=true end
                        end
                    end
                    break
                end
            end
        end
    end
    local now=pvpSlots()
    local done,waiting=true,false
    for i,id in pairs(src.pvp) do
        if wanted(i) and (not now or now[i]~=id) then
            if requested[i] then waiting=true else done=false end
        end
    end
    return done,waiting
end
local function operate(mode,job)
    if pending then return "Waiting for WoW to apply talents." end
    if mode=="timeout" then return "WoW didn't confirm the talent change.","Check your Talents window. The remaining steps were skipped." end
    if L.sample then return "Exit sample mode first." end
    if InCombatLockdown() or L.editMode or (EditModeManagerFrame and EditModeManagerFrame:IsShown()) then
        return "Leave combat and close Edit mode first."
    end
    if not GetCursorInfo or GetCursorInfo() then return "Clear your cursor first." end
    if (UnitHasVehicleUI and UnitHasVehicleUI("player")) or
        (HasOverrideActionBar and HasOverrideActionBar()) or (HasVehicleActionBar and HasVehicleActionBar()) then
        return "Leave the vehicle or special action bar first."
    end
    local store=storage()
    local dst,missing=snapshot()
    if not dst then return "Wait for your character and specialization to load." end
    if mode=="save" then
        if C_Traits and C_Traits.ConfigHasStagedChanges and C_ClassTalents and C_ClassTalents.GetActiveConfigID then
            local id=C_ClassTalents.GetActiveConfigID()
            if id and C_Traits.ConfigHasStagedChanges(id) then return "Apply or discard your talent edits before saving." end
        end
        if not dst.bars or not dst.macros or not dst.bindings then
            return "Could not save. Unavailable data",missing
        end
        local unresolved={}
        if dst.vars and not dst.vars.nameplateShowSelf then
            missing=missing..(missing~="" and ", " or "").."personal resource display"
        end
        for i=1,180 do
            local a=dst.bars[i]
            if a and a.kind=="macro" and not a.id then unresolved[#unresolved+1]=i end
        end
        if #unresolved>0 then
            print(L.title.." • Unknown or duplicate macro names in slots "..table.concat(unresolved,", "))
            missing=missing..(missing~="" and ", " or "")..#unresolved.." macro slots"
        end
        store.saved[dst.key]=dst
        store.latest=dst.key
        selected=dst.key
        return "Saved "..dst.name,missing~="" and "Unavailable • "..missing or "Log into another character and choose this setup."
    end
    if job and (job.dst.key~=dst.key or job.expectedTalents~=dst.talents) then return "Build changed. Load again." end
    local undo=mode=="undo" or (job and job.undo)
    local src=job and job.src or undo and store.undo[dst.key] or (not undo and store.saved[selected])
    if not src then return "Choose a saved setup first." end
    local use={}
    for _,g in ipairs(groups) do
        local k=g[1]
        if (job and job.use[k]) or (not job and ((undo and src.used[k]) or (not undo and enabled[k]~=false and src[k]))) then
            if not dst[k] then return "Can't back up "..g[2]..". Nothing changed." end
            use[k]=true
        end
    end
    local issues=job and job.issues or {}
    if not undo and not job and use.vars and not src.vars.nameplateShowSelf then
        issues[#issues+1]="Save again on your main to include the resource display"
    end
    local same=src.class==dst.class and sameSpec(src.key,dst.key)
    for _,k in ipairs({"talents","pvp"}) do
        if job and job.use[k] or not job and (undo and src.used[k] or not undo and same and enabled[k] and src[k]) then
            if same and dst[k] then use[k]=true
            elseif undo then return "Can't undo yet. Check your specialization and talents."
            else issues[#issues+1]=(k=="pvp" and "PvP talents" or "Talents")..(same and " unavailable" or " need the same spec") end
        end
    end
    if not next(use) then return issues[1] or "Select at least one available category." end
    if use.bars and not dst.macros then return "Can't back up macros. Nothing changed." end
    if use.bars and not undo and src.barVersion~=2 then
        return "Save this setup again on the original character.","The old format cannot identify macros reliably."
    end
    if use.bars and (not PlaceAction or not ClearCursor or not PickupAction) then
        return "Action editing is unavailable. Nothing changed."
    end
    if job and not undo then
        -- Keep the original undo data, but compare against the newly active bars.
        dst.used,dst.changed,dst.clearExtras=job.dst.used,job.dst.changed,job.dst.clearExtras
    elseif not undo then
        dst.used,dst.changed,dst.clearExtras={},{},enabled.clear
    end
    local function markUsed(k)
        if undo then return end
        dst.used[k]=true
        store.undo[dst.key]=job and job.dst or dst
    end
    if use.talents and C_Traits.ConfigHasStagedChanges and C_Traits.ConfigHasStagedChanges(C_ClassTalents.GetActiveConfigID()) then
        return "Apply or discard your pending talent edits first."
    end
    if use.talents and not job and src.talents~=dst.talents then
        if src.level and dst.level and src.level>dst.level then
            if undo then return "Your previous build needs level "..src.level..". Undo paused." end
            issues[#issues+1]="Talents require level "..src.level.." for auto-load"
        else
            local ok,started=pcall(startBuild,src,dst)
            if ok and started then
                markUsed("talents")
                waitForBuild({src=src,dst=dst,undo=undo,use=use,issues=issues,expectedTalents=src.talents})
                return "Waiting for WoW to apply talents."
            end
            if undo then return "Restore your previous talent build before retrying Undo." end
            issues[#issues+1]="Talents skipped • use import code"
        end
    end
    if undo and use.talents and src.talents==dst.talents then src.used.talents=nil end
    if use.pvp and job and job.requested then
        if undo and job.pvpComplete then src.used.pvp=nil end
    elseif use.pvp then
        local changed,requested={},{}
        local ok,done,waiting=pcall(restorePvp,src,undo,changed,requested)
        if next(changed) then
            markUsed("pvp")
            store.undo[dst.key].pvpChanged=changed
        end
        if not ok or not done then issues[#issues+1]="Check PvP talents" end
        if ok and waiting and C_Timer and C_Timer.After then
            waitForBuild({src=src,dst=job and job.dst or dst,undo=undo,use=use,issues=issues,
                requested=requested,pvpComplete=done,expectedTalents=dst.talents})
            return "Waiting for WoW to apply PvP talents."
        elseif waiting and done then issues[#issues+1]="Check PvP talents"
        elseif ok and done and undo then src.used.pvp=nil end
    end
    for _,g in ipairs(groups) do
        local k=g[1]
        if use[k] then
            markUsed(k)
            local ok,n=pcall(apply[k],src,dst,undo)
            if not ok or n~=0 then
                issues[#issues+1]=g[2]..(ok and " ("..n..")" or " failed")
            elseif undo then
                -- Retrying a partial undo must not reapply categories already restored.
                src.used[k]=nil
            end
        end
    end
    if #issues>0 then return (undo and "Undo incomplete. Check chat." or "Some changes need review. Check chat."),table.concat(issues,"  •  ") end
    if undo then store.undo[dst.key]=nil end
    return undo and "Previous setup restored." or "Loaded "..src.name,
        undo and "Added macros, builds and layouts remain available." or "Use Undo last load to restore your previous setup."
end
run=function(mode,job)
    local ok,msg,info=pcall(operate,mode,job)
    notice=ok and msg or "Setup interrupted. Check your settings before retrying."
    details=ok and info or nil
    print(L.title.." • "..notice..(details and "  "..details or ""))
    L.refresh()
end
local function count(t)
    local n=0
    for _,v in pairs(t) do if v then n=n+1 end end
    return n
end
function L.setupSettings(x,w)
    local B,T,c=U.button,U.label,L.theme
    local ok,key,name,_,class=pcall(identity)
    if not ok or not key then
        T(x+16,150,w-32,32,"Waiting for character and specialization information.",16)
        U.finish(208)
        return
    end
    local store=storage()
    local names,keys,labels={},{},{}
    for id,p in pairs(store.saved) do
        if type(p)=="table" and type(p.name)=="string" and type(id)=="string" then
            local label=p.name
            local n=1
            while keys[label] do n=n+1 label=p.name.." ("..n..")" end
            names[#names+1]=label
            keys[label],labels[id]=id,label
        end
    end
    table.sort(names)
    if not labels[selected] then selected=labels[store.latest] and store.latest or keys[names[1]] end
    local src=store.saved[selected]
    local left,right=x+16,x+w-16
    local half=(w-42)/2
    local function control(...)
        local b=B(...)
        if pending then U.unavailable(b,"Wait for WoW to finish changing talents.") end
        return b
    end
    U.box(x,136,w,90)
    T(left,144,w-202,30,name,17,nil,c.text)
    control(right-146,143,146,33,"Save setup",function() run("save") end,true,15,
        "Replace the saved setup for this character and specialization. Saves all available categories.")
    T(left,181,w-32,30,"Save on your main. Load on your alt.",14,nil,c.pale)

    U.box(x,236,w,354,true)
    T(left,248,92,33,"Copy from",15,nil,c.text)
    if not src then T(left+100,248,w-144,33,"Save a setup first.",14,nil,c.pale)
    elseif pending then T(left+100,248,w-144,33,labels[selected],14,nil,c.text)
    else
        U.choose(left+100,248,w-132,labels[selected],names,function(label)
            selected=keys[label]
            notice,details=nil,nil
        end)
    end
    local compatible=src and src.class==class and sameSpec(src.key,key)
    local options={
        {"bars","Action bars","Place abilities, macros, items, mounts, pets and flyouts in their saved slots."},
        {"bindings","Keybinds","Save the copied keybinds on this character. Account keybinds stay unchanged."},
        {"macros","Macros","Add missing character macros. Existing macros keep their text."},
        {"layout","WoW layout","Use the saved Edit Mode layout or create a character layout."},
        {"vars","Character settings","Copy character preferences, including the personal resource display."},
        {"timers","BG timers","Copy battleground timer settings and position to this character."},
        {"talents","Copy talents","Use or import a matching build. WoW can switch bars with a build."},
        {"pvp","Copy PvP talents","Learn available PvP talents in their saved slots."}
    }
    local function available(k)
        return src and (k~="talents" and k~="pvp" or compatible) and src[k]
    end
    local function chosen(k)
        if k=="talents" or k=="pvp" then return enabled[k]==true end
        return enabled[k]~=false
    end
    local total,on=0,0
    for _,o in ipairs(options) do
        if available(o[1]) then
            total=total+1
            if chosen(o[1]) then on=on+1 end
        end
    end
    T(left,290,w-190,30,src and ("What to copy   •   "..on.." of "..total.." selected") or "What to copy",15,nil,c.text)
    if total>0 then
        control(right-138,290,138,29,on==total and "Deselect all" or "Select all",function()
            for _,o in ipairs(options) do
                if available(o[1]) then enabled[o[1]]=on~=total end
            end
            L.refresh()
        end,false,13,"Select all available categories, including compatible talents. Clearing extra slots is separate.")
    end
    for i,o in ipairs(options) do
        local k,label=o[1],o[2]
        local data=available(k)
        local active=chosen(k)
        local extra=""
        if data and (k=="bars" or k=="macros" or k=="bindings") then
            local n=count(k=="bindings" and data.keys or data)
            if k=="bindings" then
                for _,context in pairs(data.contexts or {}) do n=n+count(context.keys) end
            end
            extra=" ("..n..")"
        end
        local why=src and src[k] and "Same spec only" or "Unavailable"
        local state=data and (active and "On" or "Off") or why
        local b=control(left+((i-1)%2)*(half+10),328+math.floor((i-1)/2)*40,half,33,
            label..extra.."   "..state,function() enabled[k]=not active L.refresh() end,data and active,14,o[3])
        if not data then U.unavailable(b,why=="Same spec only" and "Switch to the saved specialization first." or "No saved data for this category.") end
    end
    local clear=control(left,494,198,32,enabled.clear and "Clear extra slots   On" or "Clear extra slots   Off",function()
        enabled.clear=not enabled.clear
        L.refresh()
    end,enabled.clear,14,"Also remove actions from slots left blank on the source character. Same class only.")
    if not available("bars") or not chosen("bars") or src.class~=class then
        U.unavailable(clear,"Requires Action bars and the same class.")
    end
    T(left+208,494,w-240,32,"Off keeps buttons in unused slots.",13,nil,c.pale)
    local hint="Occupied slots can change. Unavailable actions are skipped."
    if src and src.barVersion~=2 and chosen("bars") then hint="Save again on the source character to update its action bars."
    elseif available("bindings") and chosen("bindings") and not src.bindings.contexts and C_KeyBindings and C_KeyBindings.GetBindingContextForAction then
        hint="Save again on your main to include all keybinds."
    elseif available("talents") and chosen("talents") then hint="WoW may switch builds and bars. Wait for confirmation."
    elseif src and not compatible then hint="Different spec. Check your abilities after loading." end
    T(left,537,w-192,36,hint,13,nil,c.pale)
    local load=control(right-146,537,146,36,"Load setup",function() run("load") end,true,15,"Apply selected settings and replace this spec’s last undo backup.")
    if on==0 then U.unavailable(load,"Choose at least one category.") end

    U.box(x,600,w,104)
    local prev=store.undo[key]
    T(left,607,w-32,26,notice or "Each load backs up your current settings.",15,nil,c.text)
    T(left,635,w-32,22,details or "Check chat for skipped action slots.",13,nil,c.pale)
    local back=control(left,663,146,31,"Undo last load",function() run("undo") end,false,14)
    if not prev then U.unavailable(back,"No backup for this character and specialization.") end
    T(left+158,663,w-190,31,"Keeps added macros, layouts and builds.",13,nil,c.pale)
    if src and src.talents then
        T(left,716,w-32,24,"Manual talent import   •   Select the code and press Ctrl+C.",14,nil,c.text)
        local box=U.input(left,746,w-194,src.talents,"",function() end,true)
        B(right-146,746,146,33,"Select code",function()
            box:SetText(src.talents) box:SetFocus() box:HighlightText()
        end,false,14,"Paste into Import in WoW’s Talents window.")
    end
    U.finish(src and src.talents and 796 or 720)
end
