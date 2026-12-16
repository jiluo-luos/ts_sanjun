local S=require "packages.ts_sanjun.series"
local pool={}
for i=1,64 do pool[i]=("g%02d"):format(i) end
local function yes() return true end
assert(not pcall(S.restore,{table.unpack(pool,1,63)}, {},yes,true))
assert(not pcall(S.import,"TS1-invalid",yes))
assert(table.concat(S.pick({"a","b","c"},{"c","c","d"},3))=="cab")
assert(S.minimum("ts_standard")==20 and S.minimum("ts_mode")==24 and S.minimum("ts_bo5")==64)
assert(S.minimum("ts_quick")==28)
local hands=S.quickDeal({table.unpack(pool,1,28)})
assert(#hands[1]==14 and #hands[2]==14 and #S.without(hands[1],hands[2])==14)
assert(not pcall(S.quickDeal,{table.unpack(pool,1,27)}))
local swap={hands[2][1],"invalid",hands[2][1]}
local function allowed(id) return id==hands[2][1] end
assert(S.lineup(hands[1],swap,false,allowed)[1]==hands[1][1])
local changed=S.lineup(hands[1],swap,true,allowed)
assert(changed[1]==hands[2][1] and changed[2]==hands[1][1] and changed[3]==hands[1][2])
assert(S.lineup(hands[2],swap,true,allowed)[1]==changed[1])
local function series(wins,oldFirst)
  local s=S.restore(pool,{},yes,true)
  for i,winner in ipairs(wins) do
    assert(not s.done and s.red==1+(i-1)%2)
    local bans={}
    if not (oldFirst and i==1) then
      local plan=S.banPlan(s.red)
      assert(#plan==3)
      for j,step in ipairs(plan) do
        assert(step[1]==(j==2 and 3-s.red or s.red) and step[2]==(j==2 and 2 or 1))
        for _=1,step[2] do table.insert(bans,table.remove(s.available)) end
      end
    end
    local turn=3-s.red
    local picks={{},{}}
    for _,n in ipairs(S.plan(i==1)) do
      for j=1,n do table.insert(picks[turn],table.remove(s.available)) end
      turn=3-turn
    end
    local h={winner,picks,bans,{}}
    for k=1,2 do
      local team={table.unpack(s.bench[k])}
      for _,g in ipairs(picks[k]) do table.insert(team,g) end
      assert(#team==10)
      if oldFirst and i==1 then h[3][k]={team[1],team[2]} end
      h[4][k]={team[3],team[4],team[5]}
    end
    table.insert(s.history,h)
    local code=S.export(s)
    assert(code:match("^TS2%-[%w%%_.~%-]+$"))
    local legacy="TS1-"..json.encode({s.pool,s.history})
    assert(S.export(S.import(legacy,yes))==code)
    s=S.import(code,yes)
    assert(#s.available==50-i*10+(oldFirst and 4 or 0) and #s.bench[1]==7 and #s.bench[2]==7)
    if oldFirst and i==1 then
      assert(s.bench[1][1]==h[3][1][1])
    else
      for _,id in ipairs(bans) do
        for _,list in ipairs({s.available,s.bench[1],s.bench[2]}) do
          for _,g in ipairs(list) do assert(g~=id) end
        end
      end
      local orig=h[3][1]
      s.history[i][3][1]=picks[1][1]
      assert(not pcall(S.restore,pool,s.history,yes,true))
      s.history[i][3][1]=orig
    end
    assert(code==S.export(s))
  end
  assert(s.done)
  local bad=s.history[1][4][1]
  bad[1]=bad[2]
  assert(not pcall(S.import,S.export(s),yes))
end
series({1,1,1})
series({2,1,2,1,1},true)
series({2,1,2,2})
series({2,1,1,2,1})
assert(loadfile("packages/ts_sanjun/init.lua"))
assert(loadfile("packages/ts_sanjun/rules/match.lua"))
