local _,L=...
local names={"Vaelthar","Nyrandis","Elyndor","Frostveil","Ironbark","Dawnshield","Riven","Talon","Lyra","Cinder","Zephyr","Onyx","Rowan","Mira","Fable","Mist","Kestrel","Reef","Echo","Ash","Solar","Briar"}
local classes={"DEMONHUNTER","PRIEST","MAGE","DEATHKNIGHT","DRUID","PALADIN","HUNTER","ROGUE","MONK","WARLOCK","SHAMAN","WARRIOR"}
local specs={"Havoc","Holy","Fire","Frost","Restoration","Retribution","Survival","Subtlety","Mistweaver","Destruction","Elemental","Arms"}
local maps={"Nagrand Arena","Blade's Edge Arena","Ruins of Lordaeron","The Tiger's Peak"}
local bg={"Warsong Gulch","Arathi Basin","Eye of the Storm","Twin Peaks"}
function L.samples()
    if L.demo then return L.demo end
    local season=GetCurrentArenaSeason and GetCurrentArenaSeason()
    if (issecretvalue and issecretvalue(season)) or type(season)~="number" then season=0 end
    local data={}
    for b=1,6 do
        local rating={1840,1780,1720}
        for i=1,90 do
            local c=(i-1)%3+1
            local size=({3,2,3,10,8,2+i%2})[b]
            local m={id="demo"..b.."-"..i,b=b,t=time()-(90-i)*24000,season=season,
                map=(b==4 or b==5) and bg[i%4+1] or maps[i%4+1],char=names[c].."-Sample",spec=specs[c],
                finished=true,seconds=100+i*37%410,players={},rounds={},result=i*7%17<10 and "Win" or "Loss"}
            if b==6 then m.size=size end
            for j=1,size*2 do
                local k=j==1 and c or j+2
                local p={name=names[k].."-Sample",guid="demo"..k,me=j==1,class=classes[(k-1)%12+1],spec=specs[(k-1)%12+1],
                    team=j<=size and 0 or 1,damage=300000+(j*730231+i*412031)%18000000,healing=(j*6173311+i*12341)%14000000,
                    kb=(i+j)%4,hk=4+(i+j)%18,deaths=j%2,stats={}}
                if b==4 or b==5 then
                    local flag=m.map=="Warsong Gulch" or m.map=="Twin Peaks"
                    p.stats={{name=flag and "Flag Captures" or "Bases Assaulted",value=j%4},
                        {name=flag and "Flag Returns" or "Bases Defended",value=(j+1)%3}}
                end
                m.players[j]=p
            end
            if b==1 then
                local w=({4,2,5,3,4,1,3,4,5,2,4,4,2,2,5,1,3,5,4})[1+(i*7+math.floor(i/9))%19]
                m.wins,m.losses=w,6-w
                m.result=w>3 and "Win" or w<3 and "Loss" or "Draw"
                for n,pair in ipairs({{2,4},{3,5},{2,6},{3,4},{2,5},{3,6}}) do
                    local r={result=n<=w and "Win" or "Loss",allies={}}
                    for j,p in ipairs(m.players) do
                        local ally=j==1 or j==pair[1] or j==pair[2]
                        if ally then r.allies[p.guid]=true end
                        p.wins=(p.wins or 0)+(ally==(n<=w) and 1 or 0)
                        p.losses=6-p.wins
                    end
                    m.rounds[n]=r
                end
            end
            if b~=6 then
                local d=m.result=="Win" and 17+i%8 or m.result=="Loss" and -11-i%6 or 0
                m.before,m.cr,m.dc=rating[c],rating[c]+d,d
                m.pre,m.mmr=m.before+82+math.floor(15*math.sin(i-3)),m.cr+82+math.floor(15*math.sin(i))
                m.dm=m.mmr-m.pre
                rating[c]=m.cr
                for j,p in ipairs(m.players) do
                    p.before,p.dc=m.before+j-1,p.team==0 and d or -d
                    p.cr,p.pre=p.before+p.dc,p.before+71+j*3
                    if p.me then p.cr,p.mmr,p.pre,p.dm=m.cr,m.mmr,m.pre,m.dm end
                end
            end
            data[#data+1]=m
        end
    end
    L.demo=data
    return data
end
