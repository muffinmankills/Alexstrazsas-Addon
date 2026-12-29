-- Optional local combat-log readings. The distribution ships without match data.
local _,L=...
local readings={
    -- LOCAL_READINGS
}
if next(readings) then
    function L.restoreArena(m)
        if m.b~=3 or not m.finished or m.arena0 or m.arena1 then return end
        for t=m.t-2,m.t+2 do
            local r=readings[t]
            if r and m.map==r[1] and m.season==r[2] and m.seconds==r[3] and m.winner==r[4] then
                for _,p in ipairs(m.players) do
                    if p.me and p.team and p.team~=r[5] then return end
                end
                m.arenaSide,m.arena0,m.arena1=r[5],r[6],r[7]
                return
            end
        end
    end
end
