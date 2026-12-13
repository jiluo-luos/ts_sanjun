-- The only persistent state is a sorted set of IDs and completed drafts.
local M = {}
local function array(t,n)
  assert(type(t)=="table" and #t==n)
  for k in pairs(t) do assert(math.type(k)=="integer" and k>=1 and k<=n) end
end

function M.without(list, excluded)
  local omit, out = {}, {}
  for _,id in ipairs(excluded) do omit[id]=true end
  for _,id in ipairs(list) do if not omit[id] then out[#out+1]=id end end
  return out
end

function M.pick(pool, reply, n)
  local out, allowed = {}, {}
  for _,id in ipairs(pool) do allowed[id]=true end
  local function add(id)
    if allowed[id] and #out<n then
      out[#out+1]=id
      allowed[id]=nil
    end
  end
  if type(reply)=="table" then
    for i=1,n do add(reply[i]) end
  end
  for _,id in ipairs(pool) do add(id) end
  assert(#out==n)
  return out
end

function M.plan(first)
  if not first then return {1,2,2,1} end
  return {1,2,2,2,2,2,2,2,2,2,1}
end

-- Each match stores {winning slot, {slot1 picks, slot2 picks},
-- {banned from slot1, banned from slot2}, {slot1 lineup, slot2 lineup}}.
function M.restore(pool, history, usable, tournament)
  array(pool,#pool)
  array(history,#history)
  assert(#history<=5 and #pool>=(tournament and 44 or 20))
  local left={}
  for i,id in ipairs(pool) do
    assert(type(id)=="string" and usable(id) and (i==1 or id>pool[i-1]))
    left[id]=true
  end
  local s={pool=pool,history=history,score={0,0},bench={{},{}},red=1}
  for i,h in ipairs(history) do
    assert(not s.done)
    array(h,4)
    local win,new,ban,line=table.unpack(h)
    assert(win==1 or win==2)
    array(new,2) array(ban,2) array(line,2)
    for k=1,2 do
      array(new[k],i==1 and 10 or 3)
      array(ban[k],2) array(line[k],3)
      local team=s.bench[k]
      for _,id in ipairs(new[k]) do
        assert(left[id])
        left[id]=nil
        team[#team+1]=id
      end
      local eligible=M.without(team,ban[k])
      assert(#eligible==8 and #M.without(eligible,line[k])==5)
      s.bench[k]=M.without(team,line[k])
    end
    s.score[win]=s.score[win]+1
    s.done=s.score[win]==3
    s.red=3-s.red
  end
  s.available={}
  for _,id in ipairs(pool) do if left[id] then s.available[#s.available+1]=id end end
  return s
end

function M.export(s)
  -- Lua.fn wraps settings JSON inside a Lua string. Keep quotes and
  -- backslashes out of that transport, including IDs containing punctuation.
  local raw=json.encode({s.pool,s.history})
  return "TS2-"..raw:gsub("[^%w_.~%-]",function(c)
    return ("%%%02X"):format(c:byte())
  end)
end

function M.import(code,usable)
  assert(type(code)=="string" and #code<=1000000)
  local raw=code:sub(5)
  if code:sub(1,4)=="TS2-" then
    raw=raw:gsub("%%(%x%x)",function(hex) return string.char(tonumber(hex,16)) end)
  else
    assert(code:sub(1,4)=="TS1-")
  end
  local t=json.decode(raw)
  array(t,2)
  return M.restore(t[1],t[2],usable,true)
end
return M
