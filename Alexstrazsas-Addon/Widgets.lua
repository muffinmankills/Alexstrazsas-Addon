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
function U.applyOpacity()
    if not U.root then return end
    -- Only the window background fades. Text and controls stay at full opacity.
    local solid=L.options.opaque==true
    local bg=L.theme.bg
    U.root:SetBackdropColor(bg[1],bg[2],bg[3],solid and 1 or .61)
    U.root:SetBackdropBorderColor(U.tint(solid and 1 or .48))
end
function U.clear()
    U.menu:Hide()
    local c=L.theme.ink
    U.applyOpacity()
    local t=L.theme
    if t.styled then U.menu:SetBackdropColor(unpack(t.panel))
    else U.menu:SetBackdropColor(.015,.042,.084,1) end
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
    local t=L.theme
    if t.styled then
        p:SetBackdropColor(t.panel[1],t.panel[2],t.panel[3],t.light and .8 or .68)
    else p:SetBackdropColor(.018,.049,.095,.40) end
    local c=t.trim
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
-- Bright class and result colors need a darker shade on light paper.
local function shade(hex)
    local cache=L.theme.colors
    if not cache[hex] then
        local r,g,b=L.rgb(hex)
        local k=255*math.min(1,.32/math.max(.01,.21*r+.72*g+.07*b))
        cache[hex]=("|cff%02x%02x%02x"):format(math.floor(k*r),math.floor(k*g),math.floor(k*b))
    end
    return cache[hex]
end
local function readable(font,text)
    local t=L.theme
    font:SetTextColor(unpack(t.foreground))
    font:SetShadowOffset(t.light and 0 or 1,t.light and 0 or -1)
    if t.light and type(text)=="string" then
        return (text:gsub("|c[fF][fF](%x%x%x%x%x%x)",shade))
    end
    return text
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
    a:SetText(readable(a,color and ("|cff"..color..text.."|r") or text))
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
function U.image(x,y,w,h,path,thumbnail)
    local t=take(thumbnail and "thumbnail" or "image",function() return U.layer:CreateTexture(nil,"ARTWORK") end)
    t:SetDrawLayer("ARTWORK",0)
    t:SetTexture(path)
    if thumbnail then
        t:SetAlpha(1)
        t:SetDesaturated(false)
        t:SetVertexColor(1,1,1,1)
    else tintArt(t,path==L.art.."RankFill") end
    t:SetTexCoord(0,1,0,1)
    if U.layout then w=w/U.layout.ratio end
    return place(t,x,y,w,h)
end
function U.rect(x,y,w,h,r,g,b,a)
    local t=take("rect",function() return U.layer:CreateTexture(nil,"BACKGROUND") end)
    if t.plotFade then t:SetVertexColor(1,1,1,1) t.plotFade=nil end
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
    -- Sample the straight interior of Tab and Active, excluding corner art.
    a.skin:SetTexCoord(.0625,.9375,.03125,.96875)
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
        local closing=U.menu:IsShown() and U.menu.owner==self
        U.menu:Hide()
        if closing then return end
        if button=="RightButton" then
            if self.rightAction then self.rightAction() end
            return
        end
        if self.action then self.action() end
    end)
    return a
end
-- Shared palette for the module rail, switches and per-module toggle buttons.
local whiteTrack={1,1,1}
local pinkTrack={1,.41,.67}
local roseEdge={.72,.17,.42}
local roseText={.27,.055,.15}
local defaultOff={.23,.29,.36}
local defaultOn={.14,.74,.45}
local defaultMark={.24,.87,.53}
local defaultMuted={.32,.39,.45}
function U.switchColors(on)
    local t=L.theme
    if L.options.style=="Kitty Pop" then
        local track=on and pinkTrack or whiteTrack
        return track,on and whiteTrack or pinkTrack,roseEdge,track
    elseif t.styled then
        return on and t.active or t.tab,on and t.trim or t.foreground,on and t.trim or t.ink,on and t.trim or t.tab
    end
    local mark=on and defaultMark or defaultMuted
    return on and defaultOn or defaultOff,whiteTrack,mark,mark
end
local function skin(a,active)
    local t=L.theme
    if t.styled then
        a.skin:SetDesaturated(false)
        a.skin:SetVertexColor(1,1,1)
        a.skin:SetColorTexture(unpack(active and t.active or t.tab))
        if not a.trim then
            a.trim=a:CreateTexture(nil,"ARTWORK")
            a.trim:SetPoint("BOTTOMLEFT",0,0)
            a.trim:SetPoint("BOTTOMRIGHT",0,0)
            a.trim:SetHeight(2)
        end
        a.trim:SetColorTexture(unpack(t.trim))
        a.trim:SetShown(active==true)
    else
        if a.trim then a.trim:Hide() end
        a.skin:SetTexture(L.art..(active and "Active" or "Tab"))
        tintArt(a.skin,active)
    end
end
-- One reusable pixel kitty, drawn in horizontal runs at two UI pixels per cell.
local function kitty(parent)
    local face=CreateFrame("Frame",nil,parent)
    face:SetSize(36,30)
    face:SetPoint("CENTER")
    local colors={k={.29,.10,.23},w={1,1,1},p={1,.65,.78},b={1,.15,.48}}
    local rows={
        "...kk........kk...",
        "..kwwk......kwwk..",
        "..kpwwkkkkkkwwpk..",
        "..kppwwwwwwbbwbbk.",
        "..kwwwwwwwwbbbbk..",
        ".kwwwwwwwwwbbwbbk.",
        ".kwwwwwwwwwwwwwwk.",
        ".kwwwkkwwwwkkwwwk.",
        "kkwwwkkwwwwkkwwwkk",
        ".kwppwwwbbwwwppwk.",
        "kkwwwwwkwwkwwwwwkk",
        "..kwwwwwwwwwwwwk..",
        "...kkwwwwwwwwkk...",
        ".....kkkkkkkk.....",
    }
    for y,row in ipairs(rows) do
        local x=1
        while x<=#row do
            local ch=row:sub(x,x)
            local stop=x+1
            while row:sub(stop,stop)==ch do stop=stop+1 end
            if colors[ch] then
                local run=face:CreateTexture(nil,"ARTWORK")
                run:SetPoint("TOPLEFT",2*(x-1),1-2*y)
                run:SetSize(2*(stop-x),2)
                run:SetColorTexture(unpack(colors[ch]))
            end
            x=stop
        end
    end
    return face
end
local function homeArt(icon,style)
    local faction=style=="Alliance" or style=="Horde"
    if icon.homeStyle~=style then
        icon.homeStyle=style
        -- The same texture is reused across themes. Undo any atlas or spell crop.
        icon:SetTexCoord(0,1,0,1)
        if faction then
            local atlas="questlog-questtypeicon-"..style:lower()
            if C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(atlas) then
                icon:SetAtlas(atlas,false)
            else
                icon:SetTexture("Interface\\TargetingFrame\\UI-PVP-"..style)
            end
            local size=style=="Alliance" and 36 or 33
            icon:SetSize(size,size)
        elseif style=="Weed" then
            icon:SetTexture(L.art.."Leaf")
            icon:SetSize(36,36)
        elseif style=="Graphite" then
            icon:SetTexture(L.art.."GrayHeart")
            icon:SetSize(30,30)
        else
            icon:SetTexture(L.art.."Home")
            icon:SetSize(28,28)
        end
    end
    tintArt(icon,not faction and style~="Graphite" and style~="Weed")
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
        icon:SetPoint("CENTER")
        a.tip="Home   /   Overview"
        a.action=action
    end
    a:ClearAllPoints()
    skin(a,false)
    local cute=L.options.style=="Kitty Pop"
    if cute and not a.kitty then a.kitty=kitty(a) end
    if a.kitty then a.kitty:SetShown(cute) end
    a.homeIcon:SetShown(not cute)
    homeArt(a.homeIcon,L.options.style)
    place(a,x,15,42,40)
end
function U.button(x,y,w,h,text,action,active,size,tip)
    local a=take("button",function() return makeButton(U.layer) end)
    if a.playerClicks then
        a:RegisterForClicks("LeftButtonUp")
        a.playerClicks=nil
    end
    a.rightAction=nil
    if a.styleBar then a.styleBar:Hide() end
    if a.trim then a.trim:Hide() end
    a.action,a.tip=action,tip
    if a.muted then
        a.skin:SetAlpha(1)
        a.text:SetAlpha(1)
        a.muted=nil
    end
    if a.previewMarker then a.previewMarker:Hide() end
    if a.indicator then a.indicator:Hide() end
    local on,kittyToggle
    if L.f.settings and type(text)=="string" then
        on=text:match("%s[Oo]n$")~=nil
        kittyToggle=L.options.style=="Kitty Pop" and (on or text:match("%s[Oo]ff$"))
    end
    if on then
        if not a.indicator then
            a.indicator=a:CreateTexture(nil,"ARTWORK")
            a.indicator:SetPoint("LEFT",4,0)
            a.indicator:SetSize(3,16)
        end
        local _,_,mark=U.switchColors(true)
        a.indicator:SetColorTexture(unpack(mark))
        a.indicator:Show()
    end
    if a.swatch then a.swatch:Hide() end
    if a.chevron then for _,bar in ipairs(a.chevron) do bar:Hide() end end
    a.skin:SetShown(text~=nil)
    if text then
        skin(a,active)
        applyFont(a.text,STANDARD_TEXT_FONT,size or 15)
        a.text:SetText(readable(a.text,text))
        if kittyToggle then
            -- A custom dark window still has white/pink switches with dark type.
            local track=U.switchColors(on)
            a.skin:SetColorTexture(unpack(track))
            a.text:SetTextColor(unpack(roseText))
            a.text:SetShadowOffset(0,0)
            a.trim:SetColorTexture(unpack(on and roseEdge or pinkTrack))
            a.trim:Show()
        end
    else a.text:SetText("") end
    place(a,x,y,w,h)
    if text and (L.f.settings or U.header or U.slim) then fitText(a.text,a:GetWidth()-16,size or 15) end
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
        row.text:SetText(readable(row.text,"Open CheckPvP"))
        row.action=open
        row:Show()
        menu.owner=nil
        menu:Show()
    end
end
local function choices(x,y,w,items,fn,primary,faces,search,owner)
    local menu=U.menu
    local page=1
    local anchorX,anchorY,anchorW=coords(x,y,w)
    local function draw()
        menu:ClearAllPoints()
        local width=math.min(U.width-24,math.max(245,anchorW))
        -- Page within the available space so the trigger can always close the menu.
        local y0=anchorY-(primary and 0 or U.offset)
        local y1=y0+(primary and 42 or 35)
        local below,above=U.height-y1-12,y0-14
        local up=below<12+30*math.min(13,#items) and above>below
        local rows=math.max(2,math.floor(((up and above or below)-12)/30))
        local limit=math.min(12,#items>rows and rows-1 or rows)
        local n=math.min(limit,#items-(page-1)*limit)
        local height=12+30*n+(#items>limit and 30 or 0)
        local top=up and y0-height-2 or y1
        local left=math.max(12,math.min(anchorX,U.width-width-12))
        top=math.max(12,math.min(top,U.height-height-12))
        menu:SetPoint("TOPLEFT",U.root,"TOPLEFT",left,-top)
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
            a.text:SetText(readable(a.text,txt))
            fitText(a.text,width-28,face and 16 or 15,face)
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
        menu.owner=owner
        menu:Show()
    end
    return draw,anchorW
end
function U.suggestions(x,y,w,items,fn)
    local draw=choices(x,y,w,items,fn,false,nil,true)
    draw()
end
function U.choose(x,y,w,title,items,fn,primary,faces)
    local button=U.button(x,y,w,primary and 40 or 33,title,nil,primary,primary and 18 or 15)
    local draw,anchorW=choices(x,y,w,items,fn,primary,faces,false,button)
    button.action=draw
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
    for _,bar in ipairs(button.chevron) do
        bar:SetColorTexture(unpack(L.theme.foreground))
        bar:Show()
    end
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
        e.hint:SetPoint("RIGHT",-5,0)
        e.hint:SetJustifyH("LEFT")
        e.hint:SetWordWrap(false)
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
    local t=L.theme
    if t.styled then
        a:SetBackdropColor(unpack(t.tab))
        a:SetBackdropBorderColor(U.tint(.55))
    else
        a:SetBackdropColor(.022,.068,.12,.65)
        a:SetBackdropBorderColor(.33,.65,.9,.48)
    end
    a:SetTextColor(unpack(t.foreground))
    if t.light then a.hint:SetTextColor(.34,.19,.3) else a.hint:SetTextColor(.67,.70,.74) end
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
    U.applyOpacity()
    root:SetFrameStrata("DIALOG")
    root:SetFrameLevel(20)
    root:SetClipsChildren(true)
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
    table.insert(UISpecialFrames,"AlexstrazsasAddonWindow")
    U.top=CreateFrame("Frame",nil,root)
    U.top:SetAllPoints()
    U.top:SetFrameLevel(root:GetFrameLevel()+8)
    local viewport=CreateFrame("ScrollFrame",nil,root)
    U.viewport=viewport
    viewport:SetPoint("TOPLEFT",0,-66)
    viewport:SetPoint("BOTTOMRIGHT",0,16)
    viewport:SetClipsChildren(true)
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
    U.menu:SetBackdropColor(.015,.042,.084,1)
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
