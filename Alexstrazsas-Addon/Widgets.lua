local _,L=...
local U={}
L.ui=U
L.art="Interface\\AddOns\\Alexstrazsas-Addon\\"
local white="Interface\\Buttons\\WHITE8X8"
local backdrop={bgFile=white,edgeFile=white,edgeSize=1}
local pool,used={},{}
local function take(kind,create)
    if U.header then kind="header_"..kind end
    used[kind]=(used[kind] or 0)+1
    local i=used[kind]
    pool[kind]=pool[kind] or {}
    local w=pool[kind][i]
    if not w then w=create() pool[kind][i]=w end
    w:ClearAllPoints()
    w:Show()
    return w
end
function U.tint(alpha)
    local c=L.theme.ink
    return c[1],c[2],c[3],alpha
end
function U.clear()
    U.menu:Hide()
    local c=L.theme.ink
    U.root:SetBackdropBorderColor(c[1],c[2],c[3],.48)
    U.menu:SetBackdropBorderColor(c[1],c[2],c[3],.58)
    U.indicator:SetColorTexture(c[1],c[2],c[3],.78)
    -- Pooled frames live for the whole session. Release closures referring
    -- to the previous analysis, including buttons left over from long graphs.
    for k,n in pairs(used) do
        local interactive=k=="button" or k=="header_button" or k=="input"
        for i=1,n do
            local widget=pool[k][i]
            widget:Hide()
            if interactive then widget.action,widget.tip,widget.rightAction=nil,nil,nil end
            if k=="input" then widget.live=nil widget:ClearFocus() end
        end
    end
    for _,item in ipairs(U.menu.rows) do item.action=nil end
    used={}
    U.header,U.anchor,U.layer=true,U.root,U.top
    U.layout=nil
end
-- Map an existing panel into a new column without scaling text or row heights.
function U.region(left,top,width,x,y,w)
    U.layout=left and {left=left,top=top,x=x,y=y,ratio=w/width}
end
local function coords(x,y,w)
    local a=U.layout
    if a then return a.x+(x-a.left)*a.ratio,a.y+y-a.top,w*a.ratio end
    return x,y,w
end
local function place(w,x,y,width,height)
    x,y,width=coords(x,y,width)
    w:SetPoint("TOPLEFT",U.anchor,"TOPLEFT",x,(U.header and 0 or 66)-y)
    w:SetSize(width,height)
    return w
end
function U.box(x,y,w,h,active)
    local p=take("panel",function()
        local a=CreateFrame("Frame",nil,U.anchor,"BackdropTemplate")
        a:SetBackdrop(backdrop)
        a:SetFrameLevel(U.anchor:GetFrameLevel()+1)
        return a
    end)
    p:SetBackdropColor(.018,.049,.095,.40)
    local c=L.theme.ink
    p:SetBackdropBorderColor(c[1],c[2],c[3],active and .70 or .34)
    return place(p,x,y,w,h)
end
local function applyFont(text,font,size)
    if text.addonFace==font and text.addonSize==size then return end
    if text:SetFont(font,size,"") then
        text.addonFace,text.addonSize=font,size
    end
end
local function fitText(text,space,size,font)
    if space<=0 then return end
    local needed=text:GetUnboundedStringWidth()
    if not needed or needed<=space then return end
    size=math.max(9,math.min(size-1,math.floor(size*space/needed)))
    while size>=9 do
        applyFont(text,font or STANDARD_TEXT_FONT,size)
        if text:GetUnboundedStringWidth()<=space then break end
        size=size-1
    end
end
function U.label(x,y,w,h,text,size,align,color,fit)
    local a=take("font",function()
        local t=U.layer:CreateFontString(nil,"OVERLAY")
        t:SetWordWrap(false)
        t:SetShadowOffset(1,-1)
        t:SetShadowColor(0,0,0,1)
        return t
    end)
    applyFont(a,STANDARD_TEXT_FONT,size or 15)
    if a.previewTint then a:SetTextColor(1,1,1,1) a.previewTint=nil end
    a:SetJustifyH(align or "LEFT")
    text=tostring(text or "—")
    a:SetText(color and ("|cff"..color..text.."|r") or text)
    place(a,x,y,w,h)
    if fit or L.f.settings then fitText(a,a:GetWidth()-3,size or 15) end
    return a
end
local function tintArt(t,enabled)
    if enabled and L.theme.custom then
        t:SetDesaturated(true)
        t:SetVertexColor(unpack(L.theme.ink))
    else
        t:SetDesaturated(false)
        t:SetVertexColor(1,1,1)
    end
end
function U.image(x,y,w,h,path)
    local t=take("image",function() return U.layer:CreateTexture(nil,"ARTWORK") end)
    t:SetDrawLayer("ARTWORK",0)
    t:SetTexture(path)
    tintArt(t,path==L.art.."RankFill")
    t:SetTexCoord(0,1,0,1)
    if U.layout then w=w/U.layout.ratio end
    return place(t,x,y,w,h)
end
function U.rect(x,y,w,h,r,g,b,a)
    local t=take("rect",function() return U.layer:CreateTexture(nil,"BACKGROUND") end)
    t:SetDrawLayer("BACKGROUND",0)
    t:SetColorTexture(r,g,b,a or 1)
    return place(t,x,y,w,h)
end
-- Markers use an explicit draw order above the line and grid.
function U.point(x,y,r,c,peak)
    local function square(size,level,red,green,blue)
        local t=take("point"..level,function() return U.layer:CreateTexture(nil,"ARTWORK",nil,level) end)
        t:SetColorTexture(red,green,blue,1)
        place(t,x-size,y-size,2*size,2*size)
    end
    square(r+1,0,.06,.025,.03)
    square(r,1,c[1],c[2],c[3])
    if peak or r>=6 then square(peak and 2.5 or 1.5,2,1,1,.93) end
end
function U.line(x,y,x2,y2,c,bold)
    local t=take("line",function()
        local line=U.layer:CreateLine(nil,"BORDER")
        if line.SetTexture then line:SetTexture(L.art.."Stroke","CLAMP","CLAMP","LINEAR") end
        if line.SetSnapToPixelGrid then line:SetSnapToPixelGrid(false) end
        if line.SetTexelSnappingBias then line:SetTexelSnappingBias(0) end
        return line
    end)
    x,y=coords(x,y,0)
    x2,y2=coords(x2,y2,0)
    t:SetStartPoint("TOPLEFT",U.anchor,x,66-y)
    t:SetEndPoint("TOPLEFT",U.anchor,x2,66-y2)
    if t.SetTexture and t.SetVertexColor then
        t:SetThickness(bold and 5 or 4)
        t:SetVertexColor(c[1],c[2],c[3],c[4] or 1)
    else
        t:SetThickness(bold and 3 or 2)
        t:SetColorTexture(c[1],c[2],c[3],c[4] or 1)
    end
end
local function enter(a)
    if a.glow then a.glow:SetColorTexture(U.tint(.20)) end
    if a.tip then
        GameTooltip:SetOwner(a,"ANCHOR_RIGHT")
        GameTooltip:SetText(a.tip,1,1,1,1,true)
        GameTooltip:Show()
    end
end
local function makeButton(parent)
    local a=CreateFrame("Button",nil,parent,"BackdropTemplate")
    a.skin=a:CreateTexture(nil,"BACKGROUND")
    a.skin:SetAllPoints()
    a.skin:Hide()
    local hl=a:CreateTexture(nil,"HIGHLIGHT")
    hl:SetAllPoints()
    a.glow=hl
    hl:SetColorTexture(U.tint(.20))
    a.text=a:CreateFontString(nil,"OVERLAY","GameFontHighlight")
    a.text:SetPoint("LEFT",6,0)
    a.text:SetPoint("RIGHT",-6,0)
    a.text:SetWordWrap(false)
    a.text:SetShadowOffset(1,-1)
    a:SetScript("OnEnter",enter)
    a:SetScript("OnLeave",function() GameTooltip:Hide() end)
    a:RegisterForClicks("LeftButtonUp")
    L.watchScript(a,"OnClick","UI",function(self,button)
        GameTooltip:Hide()
        U.menu:Hide()
        if button=="RightButton" then
            if self.rightAction then self.rightAction() end
            return
        end
        if self.action then self.action() end
    end)
    return a
end
-- The Home target stays live while the rest of the header is recycled.
function U.home(x,action)
    local a=U.homeButton
    if not a then
        a=makeButton(U.top)
        U.homeButton=a
        a:EnableMouse(true)
        a:RegisterForClicks("LeftButtonUp")
        a:SetFrameLevel(U.top:GetFrameLevel()+2)
        a.skin:SetTexture(L.art.."Tab")
        a.skin:Show()
        local icon=a:CreateTexture(nil,"ARTWORK")
        a.homeIcon=icon
        icon:SetTexture(L.art.."Home")
        icon:SetSize(28,28)
        icon:SetPoint("CENTER")
        a.tip="Home   /   Overview"
        a.action=action
    end
    a:ClearAllPoints()
    tintArt(a.homeIcon,true)
    place(a,x,15,42,40)
end
function U.button(x,y,w,h,text,action,active,size,tip)
    local a=take("button",function() return makeButton(U.layer) end)
    if a.playerClicks then
        a:RegisterForClicks("LeftButtonUp")
        a.playerClicks=nil
    end
    a.rightAction=nil
    a.action,a.tip=action,tip
    if a.muted then
        a.skin:SetAlpha(1)
        a.text:SetAlpha(1)
        a.muted=nil
    end
    if a.previewMarker then a.previewMarker:Hide() end
    if a.indicator then a.indicator:Hide() end
    if L.f.settings and type(text)=="string" and text:match("%sOn$") then
        if not a.indicator then
            a.indicator=a:CreateTexture(nil,"ARTWORK")
            a.indicator:SetPoint("LEFT",4,0)
            a.indicator:SetSize(3,16)
            a.indicator:SetColorTexture(.24,.87,.53,1)
        end
        a.indicator:Show()
    end
    if a.swatch then a.swatch:Hide() end
    if a.chevron then for _,bar in ipairs(a.chevron) do bar:Hide() end end
    a.skin:SetShown(text~=nil)
    if text then
        a.skin:SetTexture(L.art..(active and "Active" or "Tab"))
        tintArt(a.skin,active)
        applyFont(a.text,STANDARD_TEXT_FONT,size or 15)
        a.text:SetText(text)
    else a.text:SetText("") end
    place(a,x,y,w,h)
    if text and L.f.settings then fitText(a.text,a:GetWidth()-16,size or 15) end
    return a
end
function U.unavailable(a,reason)
    a.action,a.tip,a.muted=nil,reason,true
    a.skin:SetAlpha(.35)
    a.text:SetAlpha(.55)
    if a.indicator then a.indicator:Hide() end
end
function U.playerMenu(button,open)
    if L.sample then return end
    button:RegisterForClicks("LeftButtonUp","RightButtonUp")
    button.playerClicks=true
    button.rightAction=function()
        local menu=U.menu
        local x,y=GetCursorPosition()
        local scale=U.root:GetEffectiveScale()
        x=x/scale-(U.root:GetLeft() or 0)
        y=(U.root:GetTop() or U.height)-y/scale
        menu:ClearAllPoints()
        menu:SetPoint("TOPLEFT",U.root,"TOPLEFT",math.max(5,math.min(x,U.width-210)),-math.max(5,math.min(y,U.height-52)))
        menu:SetSize(204,44)
        for _,row in ipairs(menu.rows) do row:Hide() end
        local row=menu.rows[1] or makeButton(menu)
        menu.rows[1]=row
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT",6,-6)
        row:SetSize(192,32)
        applyFont(row.text,STANDARD_TEXT_FONT,15)
        row.text:SetText("Open CheckPvP")
        row.action=open
        row:Show()
        menu:Show()
    end
end
local function choices(x,y,w,items,fn,primary,faces,search)
    local menu=U.menu
    local page=1
    local anchorX,anchorY,anchorW=coords(x,y,w)
    local function draw()
        menu:ClearAllPoints()
        local width=math.max(245,anchorW)
        local limit=math.min(12,math.floor((U.height-115)/30))
        local n=math.min(limit,#items-(page-1)*limit)
        local height=12+30*n+(#items>limit and 30 or 0)
        local top=anchorY+(primary and 42 or 35)-(primary and 0 or U.offset)
        menu:SetPoint("TOPLEFT",U.root,"TOPLEFT",math.min(anchorX,U.width-20-width),-math.min(top,U.height-height-12))
        menu:SetSize(width,height)
        for i,a in ipairs(menu.rows) do a:Hide() end
        local function row(i,txt,cb)
            local a=menu.rows[i] or makeButton(menu)
            menu.rows[i]=a
            a:ClearAllPoints()
            a:SetPoint("TOPLEFT",6,-6-(i-1)*30)
            a:SetSize(width-12,30)
            a.action=cb
            local face=faces and faces[txt]
            applyFont(a.text,face or STANDARD_TEXT_FONT,face and 16 or 15)
            a.text:SetText(txt)
            a:Show()
        end
        for i=1,n do
            local v=items[(page-1)*limit+i]
            row(i,tostring(v),function()
                fn(v)
                if not search then
                    if faces then L.refresh() else L.changed() end
                end
            end)
        end
        if #items>limit then row(n+1,"Next page   >",function() page=page%math.ceil(#items/limit)+1 draw() end) end
        menu:Show()
    end
    return draw,anchorW
end
function U.suggestions(x,y,w,items,fn)
    local draw=choices(x,y,w,items,fn,false,nil,true)
    draw()
end
function U.choose(x,y,w,title,items,fn,primary,faces)
    local draw,anchorW=choices(x,y,w,items,fn,primary,faces)
    local button=U.button(x,y,w,primary and 40 or 33,title,draw,primary,primary and 18 or 15)
    if faces and faces[title] then applyFont(button.text,faces[title],16) end
    fitText(button.text,anchorW-44,faces and 16 or primary and 18 or 15,faces and faces[title])
    if not button.chevron then
        button.chevron={}
        for i=1,5 do
            local bar=button:CreateTexture(nil,"OVERLAY")
            bar:SetColorTexture(.67,.86,1,1)
            bar:SetSize(12-i*2,1)
            bar:SetPoint("RIGHT",button,"RIGHT",-9-i,3-i)
            button.chevron[i]=bar
        end
    end
    for _,bar in ipairs(button.chevron) do bar:Show() end
end
function U.input(x,y,w,value,placeholder,fn,submit,live)
    local a=take("input",function()
        local e=CreateFrame("EditBox",nil,U.layer,"BackdropTemplate")
        e:SetAutoFocus(false)
        e:SetBackdrop(backdrop)
        e:SetBackdropColor(.022,.068,.12,.65)
        e:SetBackdropBorderColor(.33,.65,.9,.48)
        e:SetFontObject(GameFontHighlight)
        e:SetTextInsets(8,5,0,0)
        e.hint=e:CreateFontString(nil,"OVERLAY","GameFontDisable")
        e.hint:SetPoint("LEFT",8,0)
        e:SetScript("OnTextChanged",function(self,user)
            self.hint:SetShown(self:GetText()=="")
            if user and self.live then self.live(self:GetText()) end
        end)
        e:SetScript("OnEnterPressed",function(self)
            self:ClearFocus()
            local submitOnly=self.submitOnly
            self.action(self:GetText())
            if not submitOnly then L.changed() end
        end)
        e:SetScript("OnEscapePressed",function(self)
            if self.live then self:SetText("") U.menu:Hide() end
            self:ClearFocus()
        end)
        return e
    end)
    a.action=fn
    a.submitOnly=submit
    a.live=live
    a:SetText(value or "")
    a.hint:SetText(placeholder)
    a.hint:SetShown(a:GetText()=="")
    return place(a,x,y,w,33)
end
function U.scroll(offset)
    U.offset=math.max(0,math.min(offset,U.overflow or 0))
    U.viewport:SetVerticalScroll(U.offset)
    U.indicator:SetShown(U.overflow>0)
    if U.overflow>0 then
        local track=U.height-105
        local h=track*track/(track+U.overflow)
        U.indicator:SetSize(3,h)
        U.indicator:SetPoint("TOPRIGHT",U.root,"TOPRIGHT",-12,-72-(track-h)*U.offset/U.overflow)
    end
end
function U.body()
    U.header,U.anchor,U.layer=false,U.canvas,U.bodyLayer
    U.layout=nil
end
function U.finish(bottom)
    U.region()
    local visible=U.height-82
    local height=math.max(visible,bottom-62)
    U.canvas:SetSize(U.width,height)
    U.overflow=height-visible
    U.scroll(U.offset or 0)
end
local function dimensions(w,h)
    U.width,U.height=math.floor(w+.5),math.floor(h+.5)
    U.slim=U.width<1000
end
function U.applyScale()
    local o=L.options
    local sw,sh=UIParent:GetWidth()-16,UIParent:GetHeight()-16
    if sw<=0 or sh<=0 then return end
    local w=math.max(600,math.min(1280,o.width or 1280))
    local h=math.max(420,math.min(1100,o.height or 850))
    local base=math.min(1,sw/1280,sh/850)
    local scale=math.min(sw/w,sh/h,math.max(.45,math.min(1.6,(o.scale or base*100)/100)))
    U.root:SetScale(scale)
    U.root:SetResizeBounds(600,420,math.max(600,math.min(1280,sw/scale)),math.max(420,math.min(1100,sh/scale)))
    dimensions(w,h)
    U.root:SetSize(w,h)
end
function U.preset(width,height)
    local o=L.options
    o.width,o.height=width,height
    o.x,o.y=nil,nil
    U.root:ClearAllPoints()
    U.root:SetPoint("CENTER",UIParent,"CENTER",0,0)
    U.applyScale()
    U.offset=0
    L.refresh()
end
function U.init()
    local o=L.options
    local root=CreateFrame("Frame","AlexstrazsasAddonWindow",UIParent,"BackdropTemplate")
    U.root=root
    root:Hide()
    root:SetResizable(true)
    U.applyScale()
    root:SetPoint("CENTER",UIParent,"CENTER",o.x or 0,o.y or 0)
    root:SetBackdrop(backdrop)
    root:SetBackdropColor(.009,.023,.045,.61)
    root:SetBackdropBorderColor(.25,.63,.94,.48)
    root:SetFrameStrata("DIALOG")
    root:SetClampedToScreen(true)
    root:SetMovable(true)
    root:EnableMouse(true)
    root:RegisterForDrag("LeftButton")
    local function center()
        local x,y=root:GetCenter()
        if not x or not y then return end
        return x-UIParent:GetWidth()/2/root:GetScale(),y-UIParent:GetHeight()/2/root:GetScale()
    end
    local function savePosition()
        local x,y=center()
        if x then L.options.x,L.options.y=math.floor(x+.5),math.floor(y+.5) end
    end
    -- Translate the whole frame by physical pixels. A fixed origin avoids
    -- accumulated rounding error and a change of anchor on mouse release.
    local function stopDrag()
        if not U.dragging then return end
        U.dragging=nil
        root:SetScript("OnUpdate",nil)
        savePosition()
        if U.redraw then U.redraw=nil L.refresh() end
    end
    root:SetScript("OnDragStart",function()
        local x,y=center()
        if not x then return end
        local sx,sy=GetCursorPosition()
        local scale=root:GetEffectiveScale()
        local dx,dy=0,0
        U.menu:Hide()
        U.dragging=true
        L.watchScript(root,"OnUpdate","UI",function()
            local mx,my=GetCursorPosition()
            local tx,ty=math.floor(mx-sx+.5),math.floor(my-sy+.5)
            if tx==dx and ty==dy then return end
            dx,dy=tx,ty
            root:SetPoint("CENTER",UIParent,"CENTER",x+dx/scale,y+dy/scale)
        end)
    end)
    root:SetScript("OnDragStop",stopDrag)
    root:SetScript("OnHide",function()
        stopDrag()
        U.menu:Hide()
        L.f.confirm=nil
        if U.transfer then U.transfer:ClearFocus() end
        if U.checkPopup then U.checkPopup.edit:ClearFocus() U.checkPopup:Hide() end
    end)
    root:SetScript("OnMouseDown",function() U.menu:Hide() end)
    if UIFrameFadeIn then root:SetScript("OnShow",function() UIFrameFadeIn(root,.13,.4,1) end) end
    table.insert(UISpecialFrames,"AlexstrazsasAddonWindow")
    U.top=CreateFrame("Frame",nil,root)
    U.top:SetAllPoints()
    U.top:SetFrameLevel(root:GetFrameLevel()+8)
    local viewport=CreateFrame("ScrollFrame",nil,root)
    U.viewport=viewport
    viewport:SetPoint("TOPLEFT",0,-66)
    viewport:SetPoint("BOTTOMRIGHT",0,16)
    U.canvas=CreateFrame("Frame",nil,viewport)
    U.canvas:SetSize(U.width,U.height-82)
    viewport:SetScrollChild(U.canvas)
    U.bodyLayer=CreateFrame("Frame",nil,U.canvas)
    U.bodyLayer:SetAllPoints()
    U.bodyLayer:SetFrameLevel(U.canvas:GetFrameLevel()+3)
    U.indicator=root:CreateTexture(nil,"OVERLAY")
    U.indicator:SetColorTexture(.12,.69,1,.78)
    U.offset,U.overflow=0,0
    root:EnableMouseWheel(true)
    root:SetScript("OnMouseWheel",function(_,delta)
        U.menu:Hide()
        U.scroll(U.offset-delta*68)
    end)
    U.menu=CreateFrame("Frame",nil,root,"BackdropTemplate")
    U.menu:SetFrameLevel(root:GetFrameLevel()+15)
    U.menu:SetBackdrop(backdrop)
    U.menu:SetBackdropColor(.015,.042,.084,.96)
    U.menu:SetBackdropBorderColor(.26,.68,1,.58)
    U.menu:EnableMouse(true)
    U.menu.rows={}
    U.menu:Hide()
    local function resize()
        local w,h=root:GetWidth(),root:GetHeight()
        if w<599 or h<419 then return end
        if math.floor(w+.5)==U.width and math.floor(h+.5)==U.height then return end
        dimensions(w,h)
        L.options.width,L.options.height=U.width,U.height
        if root:IsShown() then L.refresh() end
    end
    local function handle(edge,dx,dy,width,height,tip)
        local grip=CreateFrame("Button",nil,root)
        grip:SetFrameLevel(root:GetFrameLevel()+10)
        grip:SetPoint(edge,dx,dy)
        grip:SetSize(width,height)
        if edge=="BOTTOMRIGHT" then
            grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
        else
            local bar=grip:CreateTexture(nil,"ARTWORK")
            bar:SetPoint("CENTER")
            bar:SetSize(edge=="RIGHT" and 3 or 52,edge=="RIGHT" and 52 or 3)
            bar:SetColorTexture(.27,.72,1,.64)
        end
        grip.tip=tip
        grip:SetScript("OnEnter",enter)
        grip:SetScript("OnLeave",function() GameTooltip:Hide() end)
        grip:SetScript("OnMouseDown",function(self,button)
            if button~="LeftButton" then return end
            GameTooltip:Hide()
            root:StartSizing(edge)
            local elapsed=0
            L.watchScript(self,"OnUpdate","UI",function(_,dt)
                elapsed=elapsed+dt
                if elapsed>=.05 then elapsed=0 resize() end
            end)
        end)
        local function stop(self)
            if not self:GetScript("OnUpdate") then return end
            self:SetScript("OnUpdate",nil)
            root:StopMovingOrSizing()
            root:SetUserPlaced(false)
            local x,y=center()
            if x then
                root:ClearAllPoints()
                root:SetPoint("CENTER",UIParent,"CENTER",x,y)
            end
            savePosition()
            resize()
        end
        grip:SetScript("OnMouseUp",stop)
        grip:SetScript("OnHide",stop)
    end
    handle("RIGHT",-6,0,12,104,"Drag to change width")
    handle("BOTTOM",0,6,104,12,"Drag to change height")
    handle("BOTTOMRIGHT",-6,6,24,24,"Drag to resize")
end
