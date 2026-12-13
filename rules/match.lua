local S=require "packages.ts_sanjun.series"
local rule=fk.CreateSkill{name="#ts_rule&"}
rule:addEffect(fk.DrawNCards,{
  can_refresh=function(_,_,target,p)
    return target==p and p.role=="warm_marshal" and p.room.logic.openingDraw
  end,
  on_refresh=function(_,_,_,p,data)
    data.n=math.max(0,data.n-1)
    p.room.logic.openingDraw=false
  end,
})
rule:addEffect(fk.GameFinished,{
  can_refresh=function(_,_,_,p,data)
    return p and p.room.logic.record~=nil and data.players and #data.players>0
  end,
  on_refresh=function(_,_,_,p,data)
    local r=p.room
    local l=r.logic
    local s,h=l.series,l.record
    l.record=nil
    h[1]=data.players[1].role:sub(1,4)=="warm" and s.red or 3-s.red
    table.insert(s.history,h)
    local nextState=S.restore(s.pool,s.history,function() return true end,true)
    r:setBanner("tsResult",{S.export(nextState),nextState.score[1],nextState.score[2],
      nextState.done or false,nextState.red})
    r:doBroadcastNotify("ShowToast","赛事比分 "..table.concat(nextState.score," : ")..
      (nextState.done and " · 比赛结束" or " · 下局红方为 "..nextState.red.." 号座"))
  end,
})
return rule

