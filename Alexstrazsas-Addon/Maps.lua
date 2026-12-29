local _,L=...
-- 12.1.7.71586 Map -> LoadingScreens. File IDs refer to the local game client.
-- BattlemasterListXMap 100 and 1101 share the nine rated battlegrounds.
local battlegrounds={
    {2107,"Arathi Basin",2820825},
    {2656,"Deephaul Ravine",5828239},
    {2245,"Deepwind Gorge",875627},
    {968,"Eye of the Storm",131855,"Rated Eye of the Storm"},
    {727,"Silvershard Mines",633155},
    {998,"Temple of Kotmogu",633158},
    {761,"The Battle for Gilneas",427941,"Battle for Gilneas"},
    {726,"Twin Peaks",407226},
    {2106,"Warsong Gulch",2827086},
}
-- Include arena venues across rotations, including legacy history.
local arenas={
    {1552,"Ashamane's Fall",1472862},
    {1504,"Black Rook Hold Arena",1451468},
    {1672,"Blade's Edge Arena",1568178},
    {2759,"Cage of Carnage",6647403},
    {617,"Dalaran Sewers",236059},
    {2373,"Empyrean Domain",3622958},
    {2547,"Enigma Crucible",4391867},
    {1825,"Hook Point",2033044},
    {2509,"Maldraxxus Coliseum",4370747},
    {1911,"Mugambala",2103695},
    {1505,"Nagrand Arena",1536931},
    {2563,"Nokhudon Proving Grounds",4731628},
    {572,"Ruins of Lordaeron",131867},
    {2167,"The Robodrome",2999376,"Robodrome"},
    {1134,"The Tiger's Peak",851882,"Tiger's Peak"},
    {980,"Tol'Viron Arena",633157,"Tol'viron Arena"},
}
local names,art={},{}
local function canonical(name)
    return (name:lower():gsub("’","'"):gsub("%s+"," "):gsub("^ ",""):gsub(" $",""))
end
local function catalog(entries)
    local list={}
    for _,entry in ipairs(entries) do
        local id,en,texture,alias=unpack(entry)
        local name=GetRealZoneText and GetRealZoneText(id)
        if type(name)~="string" or name=="" or name==alias then name=en end
        names[name],names[en],art[name]=name,name,texture
        names[canonical(name)],names[canonical(en)]=name,name
        if alias then names[alias],names[canonical(alias)]=name,name end
        list[#list+1]=name
    end
    return list
end
local bg,arena=catalog(battlegrounds),catalog(arenas)
art["Seething Shore"]=1864572
function L.mapsFor(b) return (b==4 or b==5) and bg or arena end
function L.mapName(name)
    return names[name] or (type(name)=="string" and names[canonical(name)]) or name or "Unknown"
end
function L.mapTexture(name) return art[L.mapName(name)] end
