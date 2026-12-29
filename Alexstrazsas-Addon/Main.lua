local addon,L=...
local upgrading
local U,f=L.ui,L.f
local events=CreateFrame("Frame")
local mini
local function tintMinimap()
    local crest=mini and mini:GetNormalTexture()
    if crest then
        crest:SetDesaturated(true)
        crest:SetVertexColor(unpack(L.theme.ink))
    end
end
local function applyAccent(hex)
    if hex==L.options.accent then return end
    L.setAccent(hex)
    L.updateTools()
    L.updateOverlay()
    tintMinimap()
    L.refresh()
end
function L.pickColor(previous,apply)
    local picker=ColorPickerFrame
    if not picker or not picker.SetupColorPickerAndShow then
        print(L.title..": WoW's color picker is unavailable.")
        return
    end
    if picker:IsShown() then return end
    local function channel(i) return tonumber(previous:sub(i,i+1),16)/255 end
    local function byte(v) return math.max(0,math.min(255,math.floor(v*255+.5))) end
    picker:SetupColorPickerAndShow({
        r=channel(1),g=channel(3),b=channel(5),hasOpacity=false,
        swatchFunc=function()
            local r,g,b=picker:GetColorRGB()
            apply(("%02x%02x%02x"):format(byte(r),byte(g),byte(b)))
        end,
        cancelFunc=function() apply(previous) end,
    })
end
local function pickAccent()
    L.pickColor(L.options.accent,applyAccent)
end
local function position()
    local angle=math.rad(L.options.angle or 315)
    mini:ClearAllPoints()
    mini:SetPoint("CENTER",Minimap,"CENTER",math.cos(angle)*Minimap:GetWidth()/2,math.sin(angle)*Minimap:GetHeight()/2)
    mini:SetShown(not L.options.hidden)
end
local function command(msg,page)
    local key=msg:lower():match("^%s*(%S+)") or ""
    if key=="bug" or key=="bugs" then
        local rest=msg:match("^%s*%S+%s*(.-)%s*$")
        if key=="bug" then L.bugCommand(nil,rest) else L.bugCommand(rest:lower()) end
        return
    end
    if key=="debug" then
        local arg,rest=msg:lower():match("^%s*debug%s+(%S+)%s*(.-)%s*$")
        if rest and rest~="" and arg~="limit" then
            print("Use /bg debug on, report, clear, off or limit 16-256")
            return
        end
        L.debugCommand(arg,rest)
        return
    end
    if key=="move" then
        local hud=L.options.hud
        hud.enabled,hud.locked=true,false
        L.updateOverlay()
        if f.settings then L.refresh() end
        print(L.title..": The MMR overlay is unlocked. Drag it outside instances, then click the lock.")
        return
    end
    if key=="hud" then
        local o=L.options.hud
        o.enabled=not o.enabled
        L.updateOverlay()
        if f.settings then L.refresh() end
        print(L.title..(o.enabled and ": MMR overlay on. Type /bg settings and open MMR overlay." or ": MMR overlay off."))
        return
    end
    if not U.root then U.init() end
    local root=U.root
    if key=="" and root:IsShown() then root:Hide() return end
    L.syncTitles()
    root:Show()
    if key=="" then
        f.b,f.scope=L.defaultBracket,nil
        L.home()
        return
    end
    if key=="sample" then f.tab=1 L.toggleSample() return end
    f.toolsPage=key=="settings" and page=="hud" and "hud" or nil
    f.settings=key=="settings"
    L.switchTab(({stats=1,history=2,players=3,maps=5,comps=4})[key] or 1)
    L.changed()
end
function L.openSettings(page)
    command("settings",page)
end
local function minimap()
    mini=CreateFrame("Button",nil,Minimap)
    mini:SetSize(42,42)
    mini:SetFrameStrata("MEDIUM")
    mini:SetFrameLevel(Minimap:GetFrameLevel()+10)
    mini:SetNormalTexture(L.art.."Crest")
    tintMinimap()
    mini:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
    mini:RegisterForDrag("LeftButton")
    mini:SetScript("OnDragStart",function(self)
        self:SetScript("OnUpdate",function()
            local x,y=GetCursorPosition()
            local cx,cy=Minimap:GetCenter()
            if not cx or not cy then return end
            local s=Minimap:GetEffectiveScale()
            L.options.angle=math.floor(math.deg(math.atan2(y/s-cy,x/s-cx)))
            position()
        end)
    end)
    mini:SetScript("OnDragStop",function(self) self:SetScript("OnUpdate",nil) end)
    mini:SetScript("OnClick",function() command("") end)
    mini:SetScript("OnEnter",function(self)
        GameTooltip:SetOwner(self,"ANCHOR_LEFT")
        GameTooltip:SetText(L.title,unpack(L.theme.ink))
        GameTooltip:AddLine("Click to open or close the addon. Drag to move this button.",1,1,1)
        GameTooltip:Show()
    end)
    mini:SetScript("OnLeave",function() GameTooltip:Hide() end)
    position()
end
function L.settings()
    if f.toolsPage then return L.utilitySettings() end
    local B,T,o=U.button,U.label,L.options
    local width=U.width-40
    local stacked=width<1030
    local w=stacked and width or (width-14)/2
    L.toolList(20,80,w)
    local y=stacked and 634 or 80
    local x=stacked and 20 or 34+w
    local left,right=x+18,x+w-18
    local half=(w-46)/2
    local t=L.theme
    U.box(x,y,w,310)
    T(left,y+12,w-186,36,"Addon window",20,nil,t.pale)
    B(right-134,y+12,134,32,"What's new",function() L.openTools("news") end,false,14)
    U.rect(left,y+50,w-36,1,U.tint(.25))
    T(left,y+58,215,34,"Window scale   "..math.floor(U.root:GetScale()*100+.5).."%",15)
    for i,d in ipairs({-5,5}) do
        B(right-214+(i-1)*54,y+58,48,34,d<0 and "-" or "+",function()
            o.scale=math.floor(U.root:GetScale()*100+d+.5)
            U.applyScale() L.refresh()
        end)
    end
    B(right-106,y+58,106,34,"Reset",function() o.scale=nil U.preset(1280,850) end,false,14,"Restore the original window size and position")
    T(left,y+104,220,34,"Dimensions    "..U.width.." x "..U.height,15)
    B(right-214,y+104,104,34,"Slim",function() U.preset(680,800) end,U.width==680)
    B(right-104,y+104,104,34,"Wide",function() U.preset(1280,850) end,U.width==1280)
    T(left,y+150,111,34,"Accent color",15)
    U.rect(left+109,y+158,18,18,t.r,t.g,t.b)
    T(left+136,y+150,85,34,"#"..o.accent:upper(),13,nil,t.text)
    B(left+104,y+150,117,34,nil,pickAccent,nil,nil,"Choose accent color")
    B(right-214,y+150,112,34,"Pick color",pickAccent,false,14)
    B(right-96,y+150,96,34,"Default",function() applyAccent(L.defaultAccent) end,false,14,"Restore electric blue")
    U.rect(left,y+205,w-36,1,U.tint(.35))
    B(left,y+226,half,36,o.hidden and "Show minimap button" or "Hide minimap button",function()
        o.hidden=not o.hidden position() L.refresh()
    end,false,14)
    B(right-half,y+226,half,36,L.sample and "Exit sample data" or "Explore sample data",L.toggleSample,L.sample,14)
    B(left,y+270,w-36,33,"Performance dashboard",function() L.openTools("performance") end,false,14)
    local top=y+(stacked and 320 or 554)
    left=38
    U.box(20,top,width,L.sample and 88 or 299)
    if L.sample then
        T(left,top+13,width-36,28,"Sample data",18,nil,t.text)
        T(left,top+42,width-36,28,"Exit sample mode to manage your saved matches and backups.",14)
        U.finish(top+102)
        return
    end
    T(left,top+12,220,36,"Account history",20,nil,t.pale)
    T(left+225,top+12,width-261,36,#L.db.matches.." saved    /    "..#L.db.quarantine.." in recovery",14,"RIGHT",t.pale)
    T(left,top+54,width-36,25,"Exports include player names and IDs. Paste a backup here to import.",14,nil,"b9cddd")
    local shift=top-392
    if not U.transfer then
        local e=CreateFrame("EditBox",nil,U.layer,"InputBoxTemplate")
        e:SetAutoFocus(false)
        e:SetMaxLetters(0)
        e:SetScript("OnEscapePressed",function(self) self:ClearFocus() end)
        U.transfer=e
    end
    local e=U.transfer
    e:ClearAllPoints()
    e:SetPoint("TOPLEFT",U.canvas,"TOPLEFT",48,-423-shift)
    e:SetSize(width-56,38)
    e:Show()
    U.region(48,536,801,left,536+shift,width-36)
    B(48,536,191,38,"Export",function()
        local text,reason=L.export()
        if not text then e:SetText("") print(L.title..": "..reason) return end
        e:SetText(text) e:SetFocus() e:HighlightText()
        if #e:GetText()~=#text then print("Export too large. Back up SavedVariables instead.") end
    end,false,14,"Select your match history as text. Press Ctrl+C and save it somewhere safe.")
    B(251,536,191,38,"Import",function()
        f.confirm=nil
        print(L.title..": "..L.import(e:GetText()))
        e:ClearFocus()
        L.refresh()
    end,false,14,"Paste a GL2 backup above, then import it to add matches to your history.")
    B(455,536,191,38,f.confirm=="backup" and "Replace backup?" or "Back up history",function()
        if L.db.backup and f.confirm~="backup" then f.confirm="backup" L.refresh() return end
        f.confirm=nil
        print(L.title..": "..L.backup())
        L.refresh()
    end,false,14,"Save one local copy of your matches. A new backup replaces the previous copy.")
    B(658,536,191,38,"Restore backup",function()
        if not L.db.backup then print(L.title..": no local backup.") return end
        f.confirm=nil
        print(L.title..": "..L.import(L.db.backup)) L.refresh()
    end,false,14,"Merge the local backup into your current match history. Newer matches stay saved.")
    U.region(48,623,width,left,top+212,width)
    B(48,623,298,40,f.confirm==true and "|cffff6969Confirm delete all matches|r" or "Delete account history",function()
        if f.confirm~=true then f.confirm=true L.refresh() return end
        if L.db.pending and L.index[L.db.pending] then print("Leave the match before deleting history.") return end
        L.db.matches,L.index={},{}
        L.updateOverlay()
        L.db.titleProgress={}
        L.revision=(L.revision or 0)+1
        e:SetText("")
        L.reset() L.changed()
    end)
    if f.confirm then B(357,623,112,40,"Cancel",L.changed) end
    T(48,665,width-36,30,"Deletes all characters’ matches. Keeps your local backup.",14,nil,"b5cadc")
    U.finish(top+313)
end
local queued,deferred
local function updateTitles(delay)
    if queued or not GetAchievementInfo then return end
    if InCombatLockdown() then deferred=true return end
    deferred=nil
    queued=true
    C_Timer.After(delay or .5,function()
        queued=nil
        if InCombatLockdown() then deferred=true return end
        if L.syncTitles() and U.root and U.root:IsShown() and not L.sample and f.tab==1
            and not f.detail and not f.settings and not f.performance then L.refresh() end
    end)
end
events:RegisterEvent("ADDON_LOADED")
local function dispatch(self,event,...)
    if event=="ADDON_LOADED" then
        if ...~=addon then return end
        self:UnregisterEvent(event)
        upgrading=type(AlexstrazsasAddonDB)=="table" and type(AlexstrazsasAddonDB.options)=="table"
        if not L.init() then return end
        SLASH_ALEXSTRAZSASADDON1="/bg"
        SLASH_ALEXSTRAZSASADDON2="/alexstrazsas"
        SlashCmdList.ALEXSTRAZSASADDON=function(msg)
            return L.diagnosticCall("command",command,msg)
        end
        for _,name in ipairs({"PLAYER_LOGIN","PLAYER_ENTERING_WORLD","PVP_MATCH_ACTIVE","PVP_MATCH_COMPLETE",
            "PVP_MATCH_STATE_CHANGED","PVP_MATCH_INACTIVE","UPDATE_BATTLEFIELD_SCORE","PLAYER_REGEN_ENABLED"}) do self:RegisterEvent(name) end
        self:RegisterEvent("ACHIEVEMENT_EARNED")
        self:RegisterEvent("CRITERIA_UPDATE")
        self:RegisterEvent("PLAYER_LOGOUT")
        for _,name in ipairs({"PLAYER_SPECIALIZATION_CHANGED","UPDATE_BATTLEFIELD_STATUS","LFG_UPDATE",
            "LFG_QUEUE_STATUS_UPDATE","LFG_PROPOSAL_SHOW","LFG_PROPOSAL_FAILED","LFG_PROPOSAL_SUCCEEDED",
            "ZONE_CHANGED_NEW_AREA","ZONE_CHANGED","DISPLAY_SIZE_CHANGED","UI_SCALE_CHANGED"}) do self:RegisterEvent(name) end
    elseif event=="PLAYER_LOGIN" then minimap() updateTitles() L.updateOverlay() L.updateTools()
        local version=L.releaseVersion()
        if version~="unknown" and L.db.lastNewsVersion~=version then
            L.db.lastNewsVersion=version
            if upgrading then
                print("|cff46baffAlexstrazsas-Addon|r "..version.."  Use /bg or /alexstrazsas. See /bg settings > What's new.")
            end
        end
    elseif event=="PLAYER_SPECIALIZATION_CHANGED" or event=="DISPLAY_SIZE_CHANGED" or event=="UI_SCALE_CHANGED" then
        if event~="PLAYER_SPECIALIZATION_CHANGED" and U.root then
            U.applyScale()
            if U.root:IsShown() then L.refresh() end
        end
        if event~="PLAYER_SPECIALIZATION_CHANGED" or ...=="player" then L.updateOverlay() end
    elseif event=="ZONE_CHANGED_NEW_AREA" then L.overlayWorldChanged()
    elseif event=="UPDATE_BATTLEFIELD_STATUS" or event=="ZONE_CHANGED" or event:match("^LFG_") then
        L.overlayQueueChanged()
    elseif event=="ACHIEVEMENT_EARNED" then updateTitles()
    elseif event=="CRITERIA_UPDATE" then
        -- Coalesce frequent criteria changes, including delayed credit on alts.
        updateTitles(U.root and U.root:IsShown() and .5 or 3)
    elseif event=="PLAYER_LOGOUT" then
        if queued or deferred then L.syncTitles() end
    else
        if event=="PLAYER_ENTERING_WORLD" then L.overlayWorldChanged() end
        L.capture(event,...)
        if event=="PVP_MATCH_COMPLETE" or event=="PLAYER_ENTERING_WORLD" or
            (event=="PLAYER_REGEN_ENABLED" and (deferred or L.db.pending)) then updateTitles() end
    end
end
events:SetScript("OnEvent",function(self,event,...)
    return L.diagnosticCall(event,dispatch,self,event,...)
end)
