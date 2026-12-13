local S=require "packages.ts_sanjun.series"
local pool={}
for i=1,44 do pool[i]=("g%02d"):format(i) end
local function yes() return true end
assert(not pcall(S.restore,{table.unpack(pool,1,43)}, {},yes,true))
assert(not pcall(S.import,"TS1-invalid",yes))
assert(table.concat(S.pick({"a","b","c"},{"c","c","d"},3))=="cab")
local function series(wins)
  local s=S.restore(pool,{},yes,true)
  for i,winner in ipairs(wins) do
    assert(not s.done and s.red==1+(i-1)%2)
    local turn=3-s.red
    local picks={{},{}}
    for _,n in ipairs(S.plan(i==1)) do
      for j=1,n do table.insert(picks[turn],table.remove(s.available)) end
      turn=3-turn
    end
    local h={winner,picks,{},{}}
    for k=1,2 do
      local team={table.unpack(s.bench[k])}
      for _,g in ipairs(picks[k]) do table.insert(team,g) end
      assert(#team==10)
      h[3][k]={team[1],team[2]}
      h[4][k]={team[3],team[4],team[5]}
    end
    table.insert(s.history,h)
    local code=S.export(s)
    assert(code:match("^TS2%-[%w%%_.~%-]+$"))
    local legacy="TS1-"..json.encode({s.pool,s.history})
    assert(S.export(S.import(legacy,yes))==code)
    s=S.import(code,yes)
    assert(#s.available==30-i*6 and #s.bench[1]==7 and #s.bench[2]==7)
    assert(s.bench[1][1]==h[3][1][1])
    assert(code==S.export(s))
  end
  assert(s.done)
  local bad=s.history[1][4][1]
  bad[1]=bad[2]
  assert(not pcall(S.import,S.export(s),yes))
end
series({1,1,1})
series({2,1,2,2})
series({2,1,1,2,1})
assert(loadfile("packages/ts_sanjun/init.lua"))
assert(loadfile("packages/ts_sanjun/rules/match.lua"))
