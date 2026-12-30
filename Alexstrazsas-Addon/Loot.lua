local _,L=...
local U=L.ui
local width,height,gap,limit,life=308,23,2,5,5
local panel,preview,moving,pausedAt
local rows,active,hooks={},{},{}
local questSections={"QuestObjectiveTracker","CampaignQuestObjectiveTracker","WorldQuestObjectiveTracker",
    "BonusObjectiveTracker","ProfessionsRecipeTracker","AutoQuestPopUpTracker"}
local detached={}
function L.updateQuestDisplay()
    local opts=L.options.tools
    local hide=opts.uiTweaks and opts.hideQuests
    if not hide and not next(detached) then return end
    if InCombatLockdown and InCombatLockdown() then return end
    local tracker=ObjectiveTrackerFrame
    if not tracker or not tracker.HasModule or not tracker.RemoveModule or not tracker.AddModule then return end
    -- Remove only the display sections. Leave the watch list and all other objectives intact.
    for _,name in ipairs(questSections) do
        local section=_G[name]
        if section and hide and tracker:HasModule(section) then
            detached[section]=tracker
            tracker:RemoveModule(section)
            section:Hide()
        elseif section and not hide and detached[section]==tracker then
            detached[section]=nil
            if not section.parentContainer or section.parentContainer==tracker then
                if not tracker:HasModule(section) then tracker:AddModule(section) end
                section:MarkDirty()
            end
        end
    end
end
local function lootEnabled()
    return L.options.tools.uiTweaks and L.options.tools.loot
end
local examples={
    {name="Mark of Honor",icon=132272,color="36aaff",amount=2},
    {name="Venomous Combatant's Heraldry",icon=134400,color="58df82",amount=4},
    {money=true,icon=133784,color="ffcc55",amount=1392461},
}
local function readable(v)
    return not (issecretvalue and issecretvalue(v)) and (not canaccessvalue or canaccessvalue(v))
end
-- Only accept the matching, newly displayed Blizzard dialog. Never queue a
-- click or retry later when the merchant selection or attachment may differ.
local hookedConfirmations
local confirmed=setmetatable({},{__mode="k"})
local function positiveInteger(n)
    return readable(n) and type(n)=="number" and n>=1 and n<math.huge and n==math.floor(n)
end
local function confirmPopup(which,_,_,data)
    local o=L.options.tools
    if not o.uiTweaks or not readable(which) then return end
    local vendor=which=="CONFIRM_PURCHASE_TOKEN_ITEM" and o.confirmVendor
    local mail=which=="CONFIRM_MAIL_ITEM_UNREFUNDABLE" and o.confirmMail
    if not vendor and not mail then return end
    if (IsAltKeyDown and IsAltKeyDown()) or (InCombatLockdown and InCombatLockdown()) then return end
    if not readable(data) or type(data)~="table" or confirmed[data] or not StaticPopup_FindVisible then return end
    if vendor then
        if not MerchantFrame or not MerchantFrame:IsVisible() or not positiveInteger(data.index)
            or not positiveInteger(data.count) or not readable(MerchantFrame.itemIndex)
            or data.index~=MerchantFrame.itemIndex or not readable(MerchantFrame.count)
            or (MerchantFrame.count~=nil and MerchantFrame.count~=data.count) then return end
    else
        if not SendMailFrameLockSendMail or not SendMailFrameLockSendMail:IsVisible()
            or not positiveInteger(data.slot) or data.slot>(ATTACHMENTS_MAX_SEND or 12) then return end
    end
    local dialog=StaticPopup_FindVisible(which,data)
    if not dialog or not readable(dialog.which) or dialog.which~=which or not readable(dialog.data)
        or dialog.data~=data or not dialog:IsVisible() then return end
    local accept=dialog.GetButton1 and dialog:GetButton1() or dialog.button1
    if accept and accept:IsVisible() and accept:IsEnabled() and not accept:IsProtected() then
        confirmed[data]=true
        accept:Click()
    end
end
local function setupConfirmations()
    local o=L.options.tools
    if hookedConfirmations or not o.uiTweaks or not (o.confirmVendor or o.confirmMail) then return end
    if hooksecurefunc and type(StaticPopup_Show)=="function" then
        hooksecurefunc("StaticPopup_Show",L.watch("UI Tweaks",confirmPopup))
        hookedConfirmations=true
    end
end
local function position()
    if not panel or moving then return end
    local o=L.options.tools
    panel:ClearAllPoints()
    panel:SetPoint("TOPLEFT",UIParent,"TOPLEFT",
        (o.lootX or .035)*math.max(0,UIParent:GetWidth()-width),
        -(o.lootY or .32)*math.max(0,UIParent:GetHeight()-panel:GetHeight()))
end
local function resumeRewards()
    if not pausedAt or moving or preview then return end
    local elapsed=GetTime()-pausedAt
    pausedAt=nil
    for _,entry in ipairs(active) do
        if entry.untilTime then entry.untilTime=entry.untilTime+elapsed end
    end
end
local function stop()
    if not moving then return end
    panel:StopMovingOrSizing()
    moving=nil
    resumeRewards()
    local o=L.options.tools
    local w,h=UIParent:GetWidth(),UIParent:GetHeight()
    o.lootX=math.max(0,math.min(1,panel:GetLeft()/math.max(1,w-width)))
    o.lootY=math.max(0,math.min(1,(h-panel:GetTop())/math.max(1,h-panel:GetHeight())))
    position()
end
local function leave(row)
    if GameTooltip:IsOwned(row) then GameTooltip:Hide() end
end
local function coinText(amount)
    local gold=math.floor(amount/10000)
    local silver=math.floor(amount/100)%100
    local copper=amount%100
    local parts={}
    if gold>0 then parts[#parts+1]="|cffffcc55"..gold.."g|r" end
    if silver>0 then parts[#parts+1]="|cffd5e1ef"..silver.."s|r" end
    if copper>0 then parts[#parts+1]="|cffffa56d"..copper.."c|r" end
    return table.concat(parts," ")
end
local function progress(row,left)
    row.line:SetWidth(math.max(1,(width-4)*left/life))
    row:SetAlpha(math.max(0,math.min(1,left/.45)))
end
local function redraw()
    local list=preview and examples or active
    local now=pausedAt or GetTime()
    for i,row in ipairs(rows) do
        local v=list[i]
        if row.entry~=v then leave(row) end
        row.entry=v
        if v then
            if not preview and not v.untilTime then v.untilTime=now+life end
            local c=v.color
            local r,g,b=tonumber(c:sub(1,2),16)/255,tonumber(c:sub(3,4),16)/255,tonumber(c:sub(5,6),16)/255
            row.accent:SetColorTexture(r,g,b,1)
            row.line:SetColorTexture(r,g,b,.65)
            progress(row,preview and life or v.untilTime-now)
            row.icon:SetTexture(v.icon)
            row.title:SetTextColor(r,g,b)
            row.title:SetText(v.money and coinText(v.amount) or v.name)
            row.count:SetText(not v.money and v.amount>1 and ("×"..v.amount) or "")
            row:Show()
        else row:Hide() end
    end
    panel.hint:SetShown(preview==true)
    panel:SetFrameStrata(preview and "DIALOG" or "MEDIUM")
    panel:SetShown(#list>0)
end
local function tick()
    if moving or preview then return end
    local now=GetTime()
    local changed=false
    for i=math.min(#active,limit),1,-1 do
        local left=active[i].untilTime-now
        if left<=0 then table.remove(active,i) changed=true
        else progress(rows[i],left) end
    end
    if changed then redraw() end
end
local function makePanel()
    if panel then return end
    panel=CreateFrame("Frame",nil,UIParent)
    panel:SetSize(width,limit*(height+gap)-gap)
    panel:SetMovable(true)
    panel:SetClampedToScreen(true)
    position()
    panel.hint=panel:CreateFontString(nil,"OVERLAY","GameFontHighlight")
    panel.hint:SetPoint("TOP",0,-#examples*(height+gap)-4)
    panel.hint:SetText("Drag to move   •   Right-click to finish")
    for i=1,limit do
        local row=CreateFrame("Button",nil,panel)
        rows[i]=row
        row:SetSize(width,height)
        row:SetPoint("TOPLEFT",0,-(i-1)*(height+gap))
        local bg=row:CreateTexture(nil,"BACKGROUND")
        bg:SetAllPoints()
        bg:SetColorTexture(.014,.027,.047,.92)
        row.accent=row:CreateTexture(nil,"ARTWORK")
        row.accent:SetPoint("TOPLEFT")
        row.accent:SetSize(3,height)
        row.line=row:CreateTexture(nil,"ARTWORK")
        row.line:SetPoint("BOTTOMLEFT",4,0)
        row.line:SetHeight(1)
        row.icon=row:CreateTexture(nil,"ARTWORK")
        row.icon:SetPoint("LEFT",6,0)
        row.icon:SetSize(19,19)
        row.icon:SetTexCoord(.075,.925,.075,.925)
        row.title=row:CreateFontString(nil,"OVERLAY","GameFontHighlight")
        row.title:SetPoint("LEFT",31,0)
        row.title:SetHeight(height-2)
        row.title:SetJustifyH("LEFT")
        row.title:SetWordWrap(false)
        row.count=row:CreateFontString(nil,"OVERLAY","GameFontNormal")
        row.count:SetPoint("RIGHT",-8,0)
        row.title:SetPoint("RIGHT",row.count,"LEFT",-6,0)
        row.count:SetTextColor(.93,.97,1)
        row:RegisterForDrag("LeftButton")
        row:RegisterForClicks("RightButtonUp")
        L.watchScript(row,"OnDragStart","Loot",function(self)
            leave(self)
            panel:StartMoving()
            moving=true
            pausedAt=pausedAt or GetTime()
        end)
        L.watchScript(row,"OnDragStop","Loot",stop)
        L.watchScript(row,"OnEnter","Loot",function(self)
            local v=self.entry
            if v and v.link and not moving then
                GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
                GameTooltip:SetHyperlink(v.link)
            end
        end)
        L.watchScript(row,"OnLeave","Loot",leave)
        L.watchScript(row,"OnClick","Loot",function()
            stop()
            if preview then preview=nil resumeRewards() else table.remove(active,i) end
            redraw()
        end)
    end
    L.watchScript(panel,"OnUpdate","Loot",tick)
    panel:Hide()
end
local function reward(money,link,n,roll)
    if not readable(link) or not readable(n) or not readable(roll) or roll~=nil then return end
    if money then n=link else n=n or 1 end
    if type(n)~="number" or not (n>0 and n<1e15 and n==math.floor(n)) then return end
    if money then return {money=true,key="money",color="ffcc55",icon=133784,amount=n} end
    if type(link)~="string" then return end
    local name=link:match("|h%[(.-)%]|h")
    local kind,id=link:match("|H(%a+):(%d+)")
    if not name or name=="" or not id then return end
    local icon
    if kind=="item" then
        if C_Item and C_Item.GetItemIconByID then icon=C_Item.GetItemIconByID(tonumber(id)) end
    elseif kind=="currency" then
        local info=C_CurrencyInfo and C_CurrencyInfo.GetCurrencyInfo(tonumber(id))
        icon=info and info.iconFileID
    else return end
    if not readable(icon) then return end
    local quality=tonumber(link:match("|cnIQ(%d+):"))
    local tint=quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
    local color=link:match("|c%x%x(%x%x%x%x%x%x)") or (tint and tint.hex and tint.hex:match("(%x%x%x%x%x%x)$"))
    return {name=name,link=link,key=link,amount=n,icon=icon or 134400,color=color or "e6f3ff"}
end
local function display(frame,value)
    if not lootEnabled() or not frame:IsShown() or frame:IsProtected() then return end
    makePanel()
    local now=pausedAt or GetTime()
    local merged=false
    for i=#active,1,-1 do
        local prev=active[i]
        if prev.untilTime and prev.untilTime<=now then table.remove(active,i)
        elseif prev.key==value.key then
            prev.amount=prev.amount+value.amount
            if prev.untilTime then prev.untilTime=now+life end
            merged=true
        end
    end
    if not merged then
        if #active>=35 then return end
        active[#active+1]=value
    end
    if not preview then redraw() end
    -- During placement, rewards wait for the preview to close.
    if frame.StopAnimating then frame:StopAnimating() end
    frame:Hide()
end
local function attach(system,money)
    if not system or hooks[system] or type(system.setUpFunction)~="function" or type(system.ShowAlert)~="function" then return end
    local pending,value
    hooksecurefunc(system,"setUpFunction",function(frame,...)
        pending,value=nil,nil
        if not lootEnabled() then return end
        local ok,v=pcall(L.diagnosticCall,"Loot",reward,money,...)
        if ok and v then pending,value=frame,v end
    end)
    hooksecurefunc(system,"ShowAlert",function()
        local frame,v=pending,value
        pending,value=nil,nil
        if frame then pcall(L.diagnosticCall,"Loot",display,frame,v) end
    end)
    hooks[system]=true
end
-- Blizzard's action bar numbers in Edit Mode order. Change only opacity so
-- secure buttons, mouse hit areas and keybinds stay intact during combat.
local barNames={"MainActionBar","MultiBarBottomLeft","MultiBarBottomRight","MultiBarRight",
    "MultiBarLeft","MultiBar5","MultiBar6","MultiBar7"}
local watched,driver={},nil
local function refreshBars()
    local editing=L.editMode or (EditModeManagerFrame and EditModeManagerFrame:IsShown())
    for _,entry in pairs(watched) do
        local bar=entry.bar
        local show=editing or (bar:IsVisible() and bar:IsMouseOver())
        local value=show and entry.visibleAlpha or 0
        local current=bar:GetAlpha()
        if readable(current) and current~=value then bar:SetAlpha(value) end
    end
end
local function setupBars()
    local o=L.options.tools
    for i,name in ipairs(barNames) do
        local bar=o.uiTweaks and o["hoverBar"..i] and _G[name]
        local entry=watched[i]
        if entry and entry.bar~=bar then
            entry.bar:SetAlpha(entry.original)
            watched[i]=nil
        end
        if bar and not watched[i] then
            local alpha=bar:GetAlpha()
            if readable(alpha) and type(alpha)=="number" then
                watched[i]={bar=bar,original=alpha,visibleAlpha=alpha>0 and alpha or 1}
            end
        end
    end
    if not next(watched) then
        if driver then driver:Hide() end
        return
    end
    if not driver then
        driver=CreateFrame("Frame")
        local elapsed=0
        L.watchScript(driver,"OnUpdate","UI Tweaks",function(_,dt)
            elapsed=elapsed+dt
            if elapsed<.05 then return end
            elapsed=0
            refreshBars()
        end)
    end
    driver:Show()
    refreshBars()
end
function L.updateLoot()
    setupBars()
    setupConfirmations()
    L.updateQuestDisplay()
    if not lootEnabled() then
        stop()
        preview,pausedAt,active=nil,nil,{}
        if panel then redraw() end
        return
    end
    position()
    if hooksecurefunc then
        attach(LootAlertSystem,false)
        attach(MoneyWonAlertSystem,true)
    end
end
function L.previewLoot(show)
    if show then
        makePanel()
        pausedAt=pausedAt or GetTime()
        preview=true
    elseif preview then
        stop()
        preview=nil
        resumeRewards()
    else return end
    redraw()
end
function L.lootSettings(x,w,switch)
    U.box(x,128,w,178)
    U.label(x+18,138,w-154,32,"Loot alerts",18,nil,L.theme.text)
    switch("loot",x+w-18,143,"loot","Loot alerts")
    U.label(x+18,174,w-36,26,"Drag any alert to move the stack. Right-click to dismiss it.",14)
    U.label(x+18,201,w-36,26,"Show up to five alerts. Repeated rewards share one alert.",14,nil,L.theme.pale)
    U.button(x+18,250,174,34,preview and "Stop preview" or "Preview and move",function()
        L.previewLoot(not preview)
        if preview then U.root:Hide() else L.refresh() end
    end,true,14)
    U.button(x+202,250,156,34,"Reset position",function()
        stop()
        L.options.tools.lootX,L.options.tools.lootY=nil,nil
        position()
    end,false,14)
    U.box(x,318,w,112)
    U.label(x+18,328,w-154,32,"Hide all quests",18,nil,L.theme.text)
    switch("loot",x+w-18,333,"hideQuests","Hide all quests")
    U.label(x+18,364,w-36,26,"Hide quests, campaign, bonus objectives and profession recipes.",14)
    U.label(x+18,391,w-36,26,"Quests stay tracked in your log. Changes apply after combat.",14,nil,L.theme.pale)
    U.box(x,442,w,112)
    U.label(x+18,452,w-154,32,"Auto-confirm purchases",18,nil,L.theme.text)
    switch("loot",x+w-18,457,"confirmVendor","Auto-confirm purchases")
    U.label(x+18,488,w-36,26,"Spend currency or tokens without confirming the purchase.",14,nil,"ff7777")
    U.label(x+18,515,w-36,26,"High-cost and non-refundable purchase warnings stay on.",14,nil,L.theme.pale)
    U.box(x,566,w,112)
    U.label(x+18,576,w-154,32,"Skip mail refund warning",18,nil,L.theme.text)
    switch("loot",x+w-18,581,"confirmMail","Skip mail refund warning")
    U.label(x+18,612,w-36,26,"Mailed items become non-refundable without a warning.",14,nil,"ff7777")
    U.label(x+18,639,w-36,26,"You still choose the recipient and click Send.",14,nil,L.theme.pale)
    U.label(x+18,688,w-36,26,"Hold Alt to confirm manually. Combat always keeps prompts on.",14,nil,L.theme.pale)
    U.box(x,726,w,278)
    U.label(x+18,738,w-36,30,"Show action bars on hover",18,nil,L.theme.text)
    U.label(x+18,772,w-36,26,"Hide selected bars until you mouse over them. Keybinds still work.",14)
    U.label(x+18,799,w-36,26,"Both Edit modes reveal the bars. Enable each bar in WoW first.",14,nil,L.theme.pale)
    local col=(w-36)/2
    for i=1,8 do
        local left=x+18+((i-1)%2)*col
        local top=840+math.floor((i-1)/2)*40
        local label="Action Bar "..i
        U.label(left,top-5,col-104,32,label,15,nil,L.theme.text)
        switch("loot",left+col-10,top,"hoverBar"..i,label)
    end
    U.finish(1020)
end
