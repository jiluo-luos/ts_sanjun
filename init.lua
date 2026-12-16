-- utility registers global target modifiers separately from its mark constants.
if FileIO.exists("packages/utility/utility.lua") then require "packages.utility.utility" end
local pack=Package:new("ts_sanjun",Package.SpecialPack)
local W=require "ui_emu.preferences"
local S=require "packages.ts_sanjun.series"
pack:loadSkillSkelsByPath("./packages/ts_sanjun/rules")

local function red(p) return p.role:sub(1,4)=="warm" end
local function marshal(p) return p.role=="warm_marshal" or p.role=="cool_marshal" end

local function setup(room)
  local event=room:getSettings("gameMode")=="ts_bo5"
  local code=room:getSettings("tsCode") or ""
  local function usable(id) return Fk:canUseGeneral(id) end
  local s
  if event and code:find("%S") then
    local ok,state=pcall(S.import,code:match("^%s*(.-)%s*$"),usable)
    if not ok then return nil,"进程码无效，或存档武将未安装、被禁用" end
    if state.done then return nil,"该赛事已有一方获得三分" end
    local needed=(5-#state.history)*S.poolSize("ts_bo5",false)
    if #state.available<needed then
      return nil,"旧赛事剩余 "..#state.available.." 将，按新规则需要 "..needed.." 将才能打满五局"
    end
    s=state
  else
    local pool={}
    for id in pairs(Fk.generals) do if usable(id) then pool[#pool+1]=id end end
    table.sort(pool)
    local min=S.minimum(room:getSettings("gameMode"))
    if #pool<min then return nil,"可用武将不足，需要至少 "..min.." 名" end
    s=S.restore(pool,{},usable,event)
  end
  room.settings._game.luckTime=0
  room.settings._game.disableSameConvert=true
  room.settings._game.enableDeputy=false
  room:shuffleTable(s.available)
  room.general_pile=s.available
  return s
end

local function team(room,leader,color)
  local group={leader}
  for i=2,3 do
    group[i]=room:summonPlayer(leader,leader,{skip_preparation=true,send_log=false})
  end
  for i,p in ipairs(group) do
    for _,q in ipairs(group) do if p~=q then p:addBuddy(q) end end
    p.role=color..(i==1 and "_marshal" or "_vanguard")
    room:setPlayerProperty(p,"role_shown",true)
    room:broadcastProperty(p,"role")
  end
  return group
end

local function logic()
  local L=GameLogic:subclass("TsSanjunLogic")
  function L:run()
    local r=self.room
    local s,err=setup(r)
    if not s then
      r:arrangeSeats()
      r:setCurrent(r.players[1])
      r:doBroadcastNotify("ShowToast",err)
      r:sendLog{type="#ts_error",arg=err}
      r:gameOver("")
      return
    end
    self.series=s
    self:prepareGlobalSkills()
    -- Slot one starts red. Draw the initial slot, then restore by slot on resume.
    local host=r.room:getOwner():getId()
    local slot
    if #s.history==0 then
      slot=r:random(1,2)
    else
      slot=r:getSettings("tsHost")=="ts_second" and 2 or 1
    end
    local players={}
    for _,p in ipairs(r.players) do players[p.id==host and slot or 3-slot]=p end
    local a,b=players[s.red],players[3-s.red]
    local w=team(r,a,"warm")
    local c=team(r,b,"cool")
    r:arrangeSeats({a,w[3],c[2],b,c[3],w[2]})
    r:setCurrent(a)
    self.teams={[s.red]=w,[3-s.red]=c}
    self:chooseGenerals()
    self:buildPlayerCircle()
    self:broadcastGeneral()
    self:prepareDrawPile()
    self:attachSkillToPlayers()
    self:prepareForStart()
    self:action()
  end

  function L:chooseGenerals()
    local r,s=self.room,self.series
    local leaders={self.teams[1][1],self.teams[2][1]}
    local first=#s.history==0
    local mode=r:getSettings("gameMode")
    local quick=mode=="ts_quick"
    local free=quick and r:getSettings("enableFreeAssign")==true
    local public,new,bans,lines={},{{},{}},{},{}
    local pools={table.simpleClone(s.bench[1]),table.simpleClone(s.bench[2])}
    for i=1,S.poolSize(mode,first) do public[i]=table.remove(r.general_pile) end
    local display=table.simpleClone(public)
    local function request(slots,kind,n,options)
      local users={}
      for _,k in ipairs(slots) do users[#users+1]=leaders[k] end
      local req=Request:new(users,"CustomDialog")
      req.focus_text="ts_mode"
      req.timeout=r:getSettings("generalTimeout") or 30
      req.receive_decode=false
      for _,k in ipairs(slots) do
        req:setData(leaders[k],{component={url="packages/ts_sanjun/Request.qml",
          prop={quick=quick,freeAssign=free,display=kind=="deploy" and options[k] or display,banned=bans,stage=kind,amount=n,candidates=options[k],ours=pools[k],theirs=quick and {} or pools[3-k],
            slot=k,isRed=k==s.red,matchNo=#s.history+1,score=s.score}}})
      end
      req:ask()
      local result={}
      for _,k in ipairs(slots) do
        local reply=req:getResult(leaders[k])
        local ids=type(reply)=="table" and reply.picks
        if quick then
          result[k]=S.lineup(options[k],ids,free,function(id) return Fk:canUseGeneral(id) end)
        else
          result[k]=S.pick(options[k],ids,n)
        end
      end
      return result
    end
    r:setBanner("tsSeats",{s.red,s.score[1],s.score[2]})
    if quick then
      pools=S.quickDeal(public)
    else
      if mode~="ts_standard" then
        for _,step in ipairs(S.banPlan(s.red)) do
          local actor,n=step[1],step[2]
          r:setBanner("@&ts_public",public)
          local ids=request({actor},"ban",n,{public,public})[actor]
          for _,id in ipairs(ids) do table.insert(bans,id) end
          public=S.without(public,ids)
          r:setBanner("@&ts_banned",table.simpleClone(bans))
        end
      end
      local k=3-s.red
      for _,n in ipairs(S.plan(first)) do
        r:setBanner("@&ts_public",public)
        local ids=request({k},"pick",n,{public,public})[k]
        for _,id in ipairs(ids) do
          table.insert(pools[k],id)
          table.insert(new[k],id)
        end
        public=S.without(public,ids)
        r:setBanner(k==s.red and "@&ts_red" or "@&ts_blue",pools[k])
        k=3-k
      end
      r:setBanner("@&ts_public",0)
    end
    lines=request({1,2},"deploy",3,pools)
    if free then
      for _,teamIds in ipairs(lines) do r.general_pile=S.without(r.general_pile,teamIds) end
    end
    for i=1,2 do
      for j,p in ipairs(self.teams[i]) do r:setPlayerGeneral(p,lines[i][j],true,true) end
    end
    r:setBanner("@&ts_banned",0)
    r:setBanner("@&ts_red",0)
    r:setBanner("@&ts_blue",0)
    if r:getSettings("gameMode")=="ts_bo5" then
      self.record={0,new,bans,lines}
    end
  end

  local Round=GameEvent.Round:subclass("TsSanjunRound")
  function Round:action()
    local r=self.room
    local leaders={r.logic.teams[r.logic.series.red][1],r.logic.teams[3-r.logic.series.red][1]}
    local function turn(p)
      r:setCurrent(p)
      r:setPlayerMark(p,"@@ts_done-round",1)
      GameEvent.Turn:create(TurnData:new(p)):exec()
      if not r.game_finished then r:actExtraTurn() end
    end
    local function unit(a,opening)
      local function ready(p) return a:isFriend(p) and p:getMark("@@ts_done-round")==0 end
      local list=table.filter(r.alive_players,ready)
      if #list==0 then return false end
      local p=list[1]
      if opening then p=a
      elseif #list>1 then
        p=r:askToChoosePlayers(a,{min_num=1,max_num=1,targets=list,skill_name="ts_mode",
          prompt="#ts_move",cancelable=false})[1]
      end
      r.logic.openingDraw=opening
      turn(p)
      r.logic.openingDraw=false
      if p~=a and not r.game_finished then
        local mate=table.find(r.alive_players,function(q) return q~=a and ready(q) end)
        if mate then turn(mate) end
      end
      return true
    end
    local opening=r:getBanner("RoundCount")==1
    while not r.game_finished do
      local moved=unit(leaders[1],opening)
      opening=false
      if r.game_finished then break end
      if not unit(leaders[2],false) and not moved then break end
    end
  end
  function L:action()
    self:trigger(fk.GamePrepared)
    GameEvent.DrawInitial:create():exec()
    while not self.room.game_finished do Round:create():exec() end
  end
  return L
end

for _,name in ipairs({"ts_mode","ts_standard","ts_bo5","ts_quick"}) do
local mode=fk.CreateGameMode{
  name=name,playerNums={2},logic=logic,rule="#ts_rule&",
  friend_enemy_judge=function(_,a,b) return red(a)==red(b) end,
  winner_getter=function(_,p)
    if p.surrendered or marshal(p) and p.rest==0 then return p:getEnemies(true) end
    return ""
  end,
  get_adjusted=function(_,p)
    if marshal(p) then return {hp=p.hp+1,maxHp=p.maxHp+1,draw_init=red(p) and 0 or 1} end
    return {}
  end,
  reward_punish=function(_,p,k)
    if k and not k.dead and not marshal(p) and red(k)~=red(p) then k:drawCards(2,"kill") end
  end,
}
if name=="ts_bo5" then
mode.ui_settings={W.PreferenceGroup{
  title="ts_settings",
  W.ComboRow{_settingsKey="tsHost",title="续局房主座位",model={"ts_first","ts_second"},
    visible=function(cfg) return ((cfg._mode or {}).tsCode or ""):find("%S")~=nil end},
  {title="ts_code",_settingsKey="tsCode",_qml={url="packages/ts_sanjun/Progress.qml"},_children={}},
}}
end
pack:addGameMode(mode)
end
Fk:loadTranslationTable{
  ts_sanjun="统帅三军",ts_mode="BP统帅",ts_settings="首局随机分边，导入进程码后请选择房主在上局的赛事座号。",
  ts_quick="快速战统率",
  [":ts_quick"]="双方随机分边，各发 14 将，直接选主帅、左先锋、右先锋。房主开启自由选将后可点将。",
  ts_standard="标准统帅",ts_bo5="赛事统帅 · BO5",
  ts_first="一号座",ts_second="二号座",ts_code="赛事进程码（新赛事请清空）",["#ts_rule&"]="统帅三军",
  [":ts_standard"]="20 将轮选，不禁将。随机分边，蓝先选，红主帅先动。",
  [":ts_bo5"]="五局三胜，最少 64 将。首局 24 将，续局 10 将。公共池红禁 1、蓝禁 2、红禁 1，再由蓝方先选。续局继承预备将并换色。",
  [":ts_mode"]="两人各控三将。蓝先选，红主帅先动。每轮红方先选，先锋依次联动。主帅阵亡即负。24 将公共池红禁 1、蓝禁 2、红禁 1，余下 20 将轮选。随机分边。",
  ["@@ts_done-round"]="已行动",
  ["#ts_move"]="选择主帅或先行动的先锋，另一名先锋将接续行动",
  ["#ts_error"]="统帅三军无法开局：%arg",
  ["@&ts_banned"]="已禁",["@&ts_red"]="红方",["@&ts_blue"]="蓝方",["@&ts_public"]="待选",

}
return pack
