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
local function applyAccent(hex,force)
    if not force and hex==L.options.accent then return end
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
local function background(hex)
    local o=L.options
    if hex==L.palettes[o.style][1] then hex=nil end
    o.background=hex
    L.setAccent(o.accent)
    L.refresh()
end
local function position()
    local angle=math.rad(L.options.angle or 315)
    mini:ClearAllPoints()
    mini:SetPoint("CENTER",Minimap,"CENTER",math.cos(angle)*Minimap:GetWidth()/2,math.sin(angle)*Minimap:GetHeight()/2)
    mini:SetShown(not L.options.hidden)
end
-- Edit sessions never change module enable/lock settings. Let each module
-- handle its own coordinates, scale and transitions back to live data.
local editor
local function editMode(on,restore)
    if on and (InCombatLockdown() or IsInInstance()) then
        print(L.title.." • Use Edit mode outside instances and combat.")
        return
    end
    if not editor then
        editor=CreateFrame("Frame","AlexstrazsasAddonEditor",UIParent)
        editor:Hide()
        editor:SetSize(434,122)
        editor:SetPoint("BOTTOM",UIParent,"BOTTOM",0,110)
        editor:SetFrameStrata("FULLSCREEN_DIALOG")
        editor:SetFrameLevel(200)
        editor:SetClampedToScreen(true)
        editor:SetMovable(true)
        editor:EnableMouse(true)
        editor:RegisterForDrag("LeftButton")
        editor:SetScript("OnDragStart",function(self) self:StartMoving() end)
        editor:SetScript("OnDragStop",function(self) self:StopMovingOrSizing() end)
        local bg=editor:CreateTexture(nil,"BACKGROUND")
        bg:SetAllPoints()
        bg:SetColorTexture(.024,.029,.051,.97)
        local title=editor:CreateFontString(nil,"OVERLAY","GameFontHighlight")
        title:SetPoint("TOPLEFT",12,-9)
        title:SetText("Edit mode    •    Positions save as you drag")
        local hint=editor:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
        hint:SetPoint("TOPLEFT",12,-29)
        hint:SetText("Drag panels or their headers. Esc to finish.")
        editor.summary=editor:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
        editor.summary:SetPoint("TOPLEFT",12,-49)
        editor.summary:SetWidth(410)
        editor.summary:SetJustifyH("LEFT")
        editor.summary:SetTextColor(.79,.84,.93)
        local done=CreateFrame("Button",nil,editor)
        done:SetPoint("TOPRIGHT",-9,-7)
        done:SetSize(84,36)
        editor.fill=done:CreateTexture(nil,"BACKGROUND")
        editor.fill:SetAllPoints()
        local label=done:CreateFontString(nil,"OVERLAY","GameFontHighlight")
        label:SetPoint("CENTER")
        label:SetText("Done")
        done:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight","ADD")
        L.watchScript(done,"OnClick","UI",function() editMode(false,true) end)
        local function tool(x,label,action)
            local b=CreateFrame("Button",nil,editor)
            b:SetPoint("BOTTOMLEFT",x,9)
            b:SetSize(98,28)
            b.fill=b:CreateTexture(nil,"BACKGROUND")
            b.fill:SetAllPoints()
            b.caption=b:CreateFontString(nil,"OVERLAY","GameFontHighlight")
            b.caption:SetPoint("CENTER")
            b.caption:SetText(label)
            b:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight","ADD")
            L.watchScript(b,"OnClick","UI",action)
            return b
        end
        local grid=CreateFrame("Frame",nil,editor)
        grid:SetAllPoints(UIParent)
        grid:SetFrameStrata("BACKGROUND")
        grid:EnableMouse(false)
        grid:Hide()
        editor.grid=grid
        local lines={}
        local function drawGrid()
            local n=0
            for _,vertical in ipairs({true,false}) do
                local w,h=UIParent:GetWidth(),UIParent:GetHeight()
                local count=math.min(80,math.floor((vertical and w or h)/100))
                for i=-count,count do
                    n=n+1
                    local line=lines[n] or grid:CreateTexture(nil,"BACKGROUND")
                    lines[n]=line
                    line:ClearAllPoints()
                    line:SetPoint("CENTER",grid,"CENTER",vertical and i*50 or 0,vertical and 0 or i*50)
                    line:SetSize(vertical and 1 or w,vertical and h or 1)
                    line:SetColorTexture(.6,.9,1,i==0 and .75 or .22)
                    line:Show()
                end
            end
            for i=n+1,#lines do lines[i]:Hide() end
        end
        L.watchScript(grid,"OnSizeChanged","UI",function()
            if grid:IsShown() then drawGrid() end
        end)
        editor.gridButton=tool(12,"Grid",function(b)
            if grid:IsShown() then grid:Hide() b.caption:SetText("Grid") return end
            drawGrid()
            grid:Show()
            b.caption:SetText("Hide grid")
        end)
        editor.maps={}
        function editor:selectMap(id)
            L.editMap=id
            for key,b in pairs(self.maps) do
                b:SetShown(L.options.tools.objectives)
                b.fill:SetColorTexture(.04,.32,.49,key==id and 1 or .32)
            end
        end
        local function map(x,id,label)
            editor.maps[id]=tool(x,label,function()
                editor:selectMap(id)
                L.updateObjectives(true)
            end)
        end
        map(116,761,"Timers")
        map(220,2106,"Flag timers")
        map(324,998,"Orb timers")
        L.watchScript(editor,"OnHide","UI",function()
            if L.editMode then editMode(false,false) end
        end)
        L.watchScript(editor,"OnEvent","UI",function(_,event)
            if event~="ZONE_CHANGED_NEW_AREA" or IsInInstance() then editMode(false,false) end
        end)
        table.insert(UISpecialFrames,"AlexstrazsasAddonEditor")
    end
    L.editMode=on
    editor.grid:Hide()
    editor.gridButton.caption:SetText("Grid")
    editor.gridButton.fill:SetColorTexture(.04,.19,.28,1)
    editor:selectMap(on and 761 or nil)
    if on then
        if U.root then U.root:Hide() end
        editor.summary:SetText(L.editSummary())
        editor.fill:SetColorTexture(L.theme.r*.46,L.theme.g*.46,L.theme.b*.46,1)
        editor:Show()
        editor:RegisterEvent("PLAYER_REGEN_DISABLED")
        editor:RegisterEvent("PLAYER_LEAVING_WORLD")
        editor:RegisterEvent("PLAYER_ENTERING_WORLD")
        editor:RegisterEvent("ZONE_CHANGED_NEW_AREA")
    else
        editor:UnregisterAllEvents()
        editor:StopMovingOrSizing()
        editor:Hide()
    end
    local tools=L.options.tools
    L.diagnosticCall("Loot",L.previewLoot,on and tools.uiTweaks and tools.loot or false)
    L.diagnosticCall("Objectives",L.updateObjectives,on)
    L.diagnosticCall("BGE",L.updateRoster,on and tools.roster and not L.externalRoster() or false)
    L.diagnosticCall("UI",L.editTools)
    L.diagnosticCall("TopTarget",L.updateTargeting)
    L.diagnosticCall("Overlay",L.updateOverlay)
    if restore then L.openSettings() end
end
local function command(msg,page)
    local key=msg:lower():match("^%s*(%S+)") or ""
    if key=="edit" then editMode(not L.editMode,false) return end
    if L.editMode then editMode(false,false) end
    if key=="resource" then L.resourceCommand(msg:lower():match("^%s*%S+%s+(%S+)%s*$")) return end
    if key=="setup" then L.openSettings() L.openTools("setups") return end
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
    U.box(x,y,w,474)
    B(left,y+12,w-290,32,"Character setups",function() L.openTools("setups") end,true,14,
        "Save your bars, keybinds, macros and settings for another character.   /bg setup")
    B(right-244,y+12,102,32,"Edit mode",function() editMode(true,false) end,true,14,
        "Preview enabled panels and drag them outside combat and instances.   /bg edit")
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
    T(left,y+104,220,34,"Window size    "..U.width.." x "..U.height,15)
    B(right-214,y+104,104,34,"Slim",function() U.preset(680,800) end,U.width==680)
    B(right-104,y+104,104,34,"Wide",function() U.preset(1280,850) end,U.width==1280)
    T(left,y+150,111,34,"Accent color",15)
    local function swatch(top,r,g,b)
        U.rect(left+108,top-1,20,20,unpack(t.foreground)):SetDrawLayer("ARTWORK",0)
        U.rect(left+109,top,18,18,r,g,b):SetDrawLayer("ARTWORK",1)
    end
    swatch(y+158,t.r,t.g,t.b)
    T(left+136,y+150,85,34,"#"..o.accent:upper(),13,nil,t.text)
    B(left+104,y+150,117,34,nil,pickAccent,nil,nil,"Choose accent color")
    B(right-96,y+150,96,34,"Default",function() applyAccent(L.palettes[o.style][2]) end,false,14,"Restore this theme's accent")
    local bg=o.background or L.palettes[o.style][1]
    local function pickBackground() L.pickColor(bg,background) end
    T(left,y+194,111,34,"Background",15)
    swatch(y+202,L.rgb(bg))
    T(left+136,y+194,85,34,"#"..bg:upper(),13,nil,t.text)
    B(left+104,y+194,117,34,nil,pickBackground,nil,nil,"Choose background color")
    B(right-96,y+194,96,34,"Reset color",function() background(nil) end,false,14,"Restore this theme's background")
    T(left,y+235,w-36,26,"Themes",16,nil,t.pale)
    local cell=(w-52)/3
    for i,name in ipairs(L.styles) do
        local px,py=left+((i-1)%3)*(cell+8),y+266+math.floor((i-1)/3)*42
        local palette=L.palettes[name]
        local a=B(px,py,cell,36,name,function()
            o.style,o.background=name,nil
            applyAccent(palette[2],true)
        end,o.style==name,14,"Apply "..name.." and reset both colors.")
        if not a.styleBar then
            a.styleBar=a:CreateTexture(nil,"ARTWORK")
            a.styleBar:SetPoint("TOPLEFT",0,0)
            a.styleBar:SetPoint("BOTTOMLEFT",0,0)
            a.styleBar:SetWidth(5)
        end
        a.styleBar:SetColorTexture(L.rgb(palette[2]))
        a.styleBar:Show()
    end
    U.rect(left,y+361,w-36,1,U.tint(.35))
    B(left,y+390,half,36,o.hidden and "Show minimap button" or "Hide minimap button",function()
        o.hidden=not o.hidden position() L.refresh()
    end,false,14)
    B(right-half,y+390,half,36,L.sample and "Exit sample data" or "Explore sample data",L.toggleSample,L.sample,14)
    B(left,y+434,half,33,o.opaque and "Transparency Off" or "Transparency On",function()
        o.opaque=not o.opaque
        U.applyOpacity()
        L.refresh()
    end,not o.opaque,14,"Turn off transparency to hide the game behind this window.")
    B(right-half,y+434,half,33,"Performance dashboard",function() L.openTools("performance") end,false,14)
    local top=y+(stacked and 484 or 554)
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
    T(left,top+54,width-36,25,"Paste a backup to import. Exports include player names and IDs.",14,nil,"b9cddd",true)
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
    T(48,665,width-36,30,"Deletes matches for all characters. Your backup stays saved.",14,nil,"b5cadc",true)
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
