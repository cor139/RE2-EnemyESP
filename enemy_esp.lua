-- enemy_esp.lua  v11
-- 变更：
--  ① 精确死亡过滤：ConditionFlagsField2 的 AUTOPSIED(7)/ELIMINATED(8) 位=死尸（实测死尸 Flag=128，活尸 97/96/32）
--  ② 骨骼用真实骨名（spine_0..2 / neck_0 / head / arm: clavicle→humerus→radius→wrist / leg: femur→tibia→ankle→ball），共 18 段
--  ③ 骨骼按「距离 ≤ skel_dist(默认30m)」绘制并限制最大数量，不再只画最近5个（应对尸潮）
--  ④ 敌人列表只用 ActiveEnemyList + 有效性过滤（无空气模型）
local DATAFILE = "esp_probe.txt"
local buf = {}
local function flush()
  -- 分享版：不向磁盘写探针文件（只在 re.log 留极少日志）
  if #buf > 2000 then buf = {} end
end
local function fl(s)
  s = tostring(s); buf[#buf + 1] = s
  pcall(function() re.log("[ESP] " .. s) end); flush()
end
local function tname(o)
  if o == nil then return "nil" end
  local ok, n = pcall(function() return o:get_type_definition():get_full_name() end)
  return ok and n or "?"
end
local function vshow(v)
  local t = type(v)
  if v == nil then return "nil" end
  if t == "number" then
    if v == math.floor(v) and math.abs(v) < 1e15 then return string.format("%d", v) end
    return string.format("%.3f", v)
  elseif t == "boolean" then return tostring(v)
  elseif t == "string" then return v end
  return tname(v)
end
local function as_list(x)
  if x == nil then return nil end
  local ok, t = pcall(function() return x:get_elements() end)
  if ok and type(t) == "table" and #t > 0 then return t, #t end
  local n
  if pcall(function() n = #x end) and n and n > 0 then
    local tt = {}; for i = 1, n do local o, v = pcall(function() return x[i] end); if o then tt[#tt + 1] = v end end
    if #tt > 0 then return tt, n end
  end
  local cnt
  for _, cm in ipairs({ "get_Count", "get_Size" }) do
    if pcall(function() cnt = x:call(cm) end) and cnt and cnt > 0 then
      local tt = {}; for i = 1, cnt do local o, v = pcall(function() return x:call("get_Item", i - 1) end); if o then tt[#tt + 1] = v end end
      if #tt > 0 then return tt, cnt end
    end
  end
  return nil
end
local function vget(v)
  if v == nil then return nil end
  local x, y, z
  pcall(function() x, y, z = v.x, v.y, v.z end)
  if x == nil then pcall(function() x, y, z = v[1], v[2], v[3] end) end
  if x == nil then return nil end
  return x, y, z
end
local function vstr(v) local x,y,z=vget(v); if not x then return "nil" end; return string.format("(%.1f,%.1f,%.1f)",x,y,z) end

local function thick_line(x1, y1, x2, y2, col, th)
  th = th or 2
  local dx, dy = x2 - x1, y2 - y1
  local len = math.sqrt(dx*dx + dy*dy)
  if len < 0.001 then return end
  local nx, ny = -dy / len, dx / len
  local half = (th - 1) / 2
  local i = -half
  while i <= half + 0.0001 do
    pcall(function() draw.line(x1 + nx*i, y1 + ny*i, x2 + nx*i, y2 + ny*i, col) end)
    i = i + 1
  end
end

local function get_pos(obj)
  if obj == nil then return nil end
  local go
  pcall(function() go = obj:call("get_ContextGameObject") end)
  if not go then pcall(function() go = obj:call("get_GameObject") end) end
  if not go then pcall(function() go = obj:get_field("GameObject") end) end
  if not go then
    local ctx
    pcall(function() ctx = obj:get_field("<Context>k__BackingField") end)
    if ctx then
      pcall(function() go = ctx:call("get_GameObject") end)
      if not go then pcall(function() go = ctx:get_field("GameObject") end) end
      if not go then pcall(function() go = ctx:call("get_ContextGameObject") end) end
    end
  end
  local tr
  if go then pcall(function() tr = go:call("get_Transform") end) end
  if not tr then pcall(function() tr = obj:call("get_Transform") end) end
  local pos
  if tr then
    for _, pm in ipairs({ "get_Position", "get_WorldPosition", "get_WorldPos" }) do
      if pcall(function() pos = tr:call(pm) end) and pos then break end
    end
  end
  if not pos then pcall(function() pos = obj:call("get_Position") end) end
  return pos, go
end

local mgr = nil
local method_used = nil
local function get_enemy_list()
  if not mgr then pcall(function() mgr = sdk.get_managed_singleton("app.ropeway.EnemyManager") end) end
  if not mgr then return {} end
  local ok, r = pcall(function() return mgr:call("get_ActiveEnemyList") end)
  if ok and r then
    local l = as_list(r)
    if l and #l > 0 then method_used = "ActiveEnemyList"; return l end
  end
  local ok2, r2 = pcall(function() return mgr:call("get_EnemyList") end)
  if ok2 and r2 then
    local l2 = as_list(r2)
    if l2 then
      local out = {}
      for _, info in ipairs(l2) do
        local ctl; pcall(function() ctl = info:call("get_Controller") end)
        if ctl then out[#out + 1] = ctl end
      end
      if #out > 0 then method_used = "EnemyList->Controller"; return out end
    end
  end
  return {}
end

local function player_pos()
  if not mgr then return nil end
  local pobj; pcall(function() pobj = mgr:get_field("<CurrentPlayerObject>k__BackingField") end)
  if not pobj then pcall(function() pobj = mgr:get_field("CurrentPlayerObject") end) end
  if pobj then local p = get_pos(pobj); return p end
  return nil
end

local hp_type = nil
local function get_hpc(go)
  if not go then return nil end
  if not hp_type then pcall(function() hp_type = sdk.typeof("app.ropeway.EnemyHitPointController") end) end
  if not hp_type then return nil end
  local hpc; pcall(function() hpc = go:call("getComponent(System.Type)", hp_type) end)
  return hpc
end
local function bfield(obj, nm)
  if not obj then return nil end
  local v; pcall(function() v = obj:get_field(nm) end)
  return v
end

-- 读 BitFlag<T> 结构里的整数位域（字段名 Flag）
local function bitflag_int(bf)
  if not bf then return nil end
  local v; pcall(function() v = bf:get_field("Flag") end)
  if type(v) == "number" then return v end
  local td; pcall(function() td = bf:get_type_definition() end)
  if td then
    local fs; pcall(function() fs = td:get_fields() end)
    if fs then for i = 1, #fs do local nm; pcall(function() nm = fs[i]:get_name() end); local x; pcall(function() x = bf:get_field(nm) end); if type(x) == "number" then return x end end end
  end
  return nil
end
local function bit_test(flag, bit)
  if flag == nil then return false end
  return math.floor(flag / (2 ^ bit)) % 2 == 1
end

-- 死亡位（从枚举动态取 AUTOPSIED / ELIMINATED 的位号；取不到则用 7/8）
local dead_bits = nil
local function build_dead_bits()
  dead_bits = {}
  local td = sdk.find_type_definition("app.ropeway.EnemyDefine.ConditionStateBitFlag2")
  if td then
    local fs; pcall(function() fs = td:get_fields() end)
    if fs then
      for i = 1, #fs do
        local nm; pcall(function() nm = fs[i]:get_name() end)
        local st; pcall(function() st = fs[i]:is_static() end)
        if nm and st then
          local u = string.upper(nm)
          if u == "AUTOPSIED" or u == "ELIMINATED" or u == "DEAD" or u == "DEATH" then
            local v; pcall(function() v = fs[i]:get_data(nil) end)
            if type(v) == "number" then dead_bits[#dead_bits + 1] = v end
          end
        end
      end
    end
  end
  if #dead_bits == 0 then dead_bits = { 7, 8 } end
  local s = {}; for i = 1, #dead_bits do s[i] = tostring(dead_bits[i]) end
  fl("dead bits = " .. table.concat(s, ","))
end
local function is_dead(e)
  local c2 = bfield(e, "<ConditionFlagsField2>k__BackingField")
  local f = bitflag_int(c2)
  if f then
    for _, b in ipairs(dead_bits) do if bit_test(f, b) then return true, f end end
  end
  return false, f
end

local function is_valid_enemy(e, go)
  if not go then return false end
  if tname(e) ~= "app.ropeway.EnemyController" then return false end
  if bfield(e, "<Setupped>k__BackingField") == false then return false end
  if bfield(e, "<Loading>k__BackingField") == true then return false end
  if not get_hpc(go) then return false end
  return true
end

local function estatus(e)
  local function g(nm)
    local v; pcall(function() v = e:get_field(nm) end)
    if type(v) == "boolean" then return v and "T" or "F" end
    return vshow(v)
  end
  return string.format("su=%s ld=%s sb=%s it=%s", g("<Setupped>k__BackingField"), g("<Loading>k__BackingField"),
    g("<IsStandby>k__BackingField"), g("<IsInsideTerritory>k__BackingField"))
end

local function watch_signals(e)
  local parts = {}
  local c1 = bitflag_int(bfield(e, "<ConditionFlagsField>k__BackingField"))
  local c2 = bitflag_int(bfield(e, "<ConditionFlagsField2>k__BackingField"))
  parts[#parts + 1] = "c1=" .. tostring(c1) .. " c2=" .. tostring(c2)
  local rg = bfield(e, "<RagdollController>k__BackingField")
  local rst; pcall(function() rst = rg:call("get_Status") end)
  local rnm; pcall(function() rnm = rg:call("get_RagdollStateName") end)
  parts[#parts + 1] = "rgSt=" .. vshow(rst) .. " rgNm=" .. vshow(rnm)
  parts[#parts + 1] = "pnd=" .. vshow(bfield(e, "<PrevNoDead>k__BackingField"))
  local dead = is_dead(e)
  parts[#parts + 1] = "DEAD=" .. tostring(dead)
  return table.concat(parts, " ")
end

local cfg = { enabled = false, box = true, box3d = true, capsule = false, skeleton = false, skelesp = true, show_name = false, alive_only = true,
              max_dist = 60.0, height = 1.7, color = 0xFF00FF00, skel_color = 0xFF00FFFF, skel_thick = 2, skel_max = 12, skel_dist = 30.0,
              head_circle = true, head_r = 0.0, hotkey = 0x77 }
local last_count = 0
local frame = 0
local diag_done = false

local function draw_box3d(pos)
  local x, y, z = vget(pos)
  if not x then return end
  local w, d, h = 0.35, 0.35, cfg.height
  local c = {
    {x-w,y,z-d},{x+w,y,z-d},{x+w,y,z+d},{x-w,y,z+d},
    {x-w,y+h,z-d},{x+w,y+h,z-d},{x+w,y+h,z+d},{x-w,y+h,z+d}
  }
  local sp = {}
  for i = 1, 8 do
    local V
    if Vector3f and Vector3f.new then pcall(function() V = Vector3f.new(c[i][1], c[i][2], c[i][3]) end) end
    if V then local s; pcall(function() s = draw.world_to_screen(V) end); sp[i] = s end
  end
  local E = {{1,2},{2,3},{3,4},{4,1},{5,6},{6,7},{7,8},{8,5},{1,5},{2,6},{3,7},{4,8}}
  for _, e in ipairs(E) do
    local a, b = sp[e[1]], sp[e[2]]
    if a and b then
      local ax, ay = vget(a); local bx, by = vget(b)
      if ax and bx then thick_line(ax, ay, bx, by, cfg.color, 2) end
    end
  end
end

-- ===== 骨骼：按“每个敌人自己的关节对象”取世界坐标（修复跨敌人索引错位） =====
local BONE_PAIRS = {
  { "hips", "spine_0" }, { "spine_0", "spine_1" }, { "spine_1", "spine_2" }, { "spine_2", "neck_0" }, { "neck_0", "neck_1" }, { "neck_1", "head" },
  { "l_arm_clavicle", "l_arm_humerus" }, { "l_arm_humerus", "l_arm_radius" }, { "l_arm_radius", "l_arm_wrist" },
  { "r_arm_clavicle", "r_arm_humerus" }, { "r_arm_humerus", "r_arm_radius" }, { "r_arm_radius", "r_arm_wrist" },
  { "l_leg_femur", "l_leg_tibia" }, { "l_leg_tibia", "l_leg_ankle" }, { "l_leg_ankle", "l_leg_ball" },
  { "r_leg_femur", "r_leg_tibia" }, { "r_leg_tibia", "r_leg_ankle" }, { "r_leg_ankle", "r_leg_ball" },
}
local skel_maps = {}
local skel_dbg = {}
local function obj_key(o)
  local a; pcall(function() a = o:get_address() end)
  if a ~= nil then return tostring(a) end
  return tostring(o)
end
local function get_joint_map(go, arr)
  local key = obj_key(go)
  local m = skel_maps[key]
  if m then return m end
  m = {}
  for i = 1, #arr do
    local nm; pcall(function() nm = arr[i]:call("get_Name") end)
    if nm then local ln = string.lower(nm); if m[ln] == nil then m[ln] = arr[i] end end
  end
  skel_maps[key] = m
  local n = 0; for _ in pairs(skel_maps) do n = n + 1 end
  if n > 300 then skel_maps = { [key] = m }; skel_dbg = {} end
  if not skel_dbg[key] then
    skel_dbg[key] = true
    local function wp(nm) local j = m[nm]; if not j then return "nil" end; local p; pcall(function() p = j:call("get_Position") end); return vstr(p) end
    local cnt = 0; for i = 1, #BONE_PAIRS do if m[BONE_PAIRS[i][1]] and m[BONE_PAIRS[i][2]] then cnt = cnt + 1 end end
    fl(string.format("SKEL %s joints=%d pairs=%d/%d hips=%s head=%s root=%s", key, #arr, cnt, #BONE_PAIRS, wp("hips"), wp("head"), vstr((get_pos(go)))))
  end
  return m
end
local function draw_skeleton(go)
  local tr; pcall(function() tr = go:call("get_Transform") end)
  if not tr then return end
  local joints; pcall(function() joints = tr:call("get_Joints") end)
  if not joints then return end
  local arr = as_list(joints); if not arr then return end
  local m = get_joint_map(go, arr)
  local col, th = cfg.skel_color, cfg.skel_thick or 2
  local function seg(a, b)
    local ja, jb = m[a], m[b]
    if not (ja and jb) then return end
    local pa; pcall(function() pa = ja:call("get_Position") end)
    local pb; pcall(function() pb = jb:call("get_Position") end)
    if not (pa and pb) then return end
    local sa; pcall(function() sa = draw.world_to_screen(pa) end)
    local sb; pcall(function() sb = draw.world_to_screen(pb) end)
    if not (sa and sb) then return end
    local ax, ay = vget(sa); local bx, by = vget(sb)
    if ax and bx then thick_line(ax, ay, bx, by, col, th) end
  end
  for i = 1, #BONE_PAIRS do seg(BONE_PAIRS[i][1], BONE_PAIRS[i][2]) end
  -- 头部受击范围圈（3D 球自动投影成圆，半径≈头骨长度）
  if cfg.head_circle then
    local hj = m["head"]
    if hj then
      local hp; pcall(function() hp = hj:call("get_Position") end)
      if hp then
        local r = cfg.head_r or 0
        if r <= 0 then
          local nj = m["neck_1"] or m["neck_0"]
          if nj then
            local np; pcall(function() np = nj:call("get_Position") end)
            if np then
              local hx, hy, hz = vget(hp); local nx, ny, nz = vget(np)
              if hx and nx then r = math.sqrt((hx - nx) ^ 2 + (hy - ny) ^ 2 + (hz - nz) ^ 2) * 0.95 end
            end
          end
        end
        if (not r) or r <= 0 then r = 0.16 end
        if r < 0.08 then r = 0.08 elseif r > 0.4 then r = 0.4 end
        local hx, hy, hz = vget(hp)
        if hx then
          local sc; pcall(function() sc = draw.world_to_screen(hp) end)
          if sc then
            local sx, sy = vget(sc)
            local rpx = 4
            if Vector3f and Vector3f.new then
              local ox; pcall(function() ox = Vector3f.new(hx + r, hy, hz) end)
              local oy; pcall(function() oy = Vector3f.new(hx, hy + r, hz) end)
              local sox; if ox then pcall(function() sox = draw.world_to_screen(ox) end) end
              local soy; if oy then pcall(function() soy = draw.world_to_screen(oy) end) end
              local rx, ry = 0, 0
              if sox then local ax, ay = vget(sox); if ax then rx = math.abs(ax - sx) end end
              if soy then local ax, ay = vget(soy); if ay then ry = math.abs(ay - sy) end end
              rpx = math.max(rx, ry)
            end
            if rpx < 3 then rpx = 3 end
            pcall(function() draw.outline_circle(sx, sy, rpx, col, 28) end)
          end
        end
      end
    end
  end
end

local function draw_one(pos)
  local spf; pcall(function() spf = draw.world_to_screen(pos) end)
  if not spf then return end
  local x, y, z = vget(pos)
  local head
  if x and Vector3f and Vector3f.new then pcall(function() head = Vector3f.new(x, y + cfg.height, z) end) end
  local sph; if head then pcall(function() sph = draw.world_to_screen(head) end) end
  if cfg.box3d then
    draw_box3d(pos)
  elseif cfg.box then
    if spf and sph then
      local x1, y1 = vget(spf); local x2, y2 = vget(sph)
      if x1 and x2 then
        local top = math.min(y1, y2); local bot = math.max(y1, y2)
        local hh = bot - top; if hh < 4 then hh = 60 end
        local ww = hh * 0.45; local cx = (x1 + x2) / 2
        pcall(function() draw.outline_rect(cx - ww / 2, top, ww, hh, cfg.color) end)
      end
    else
      pcall(function() draw.outline_rect(spf.x - 20, spf.y - 70, 40, 84, cfg.color) end)
    end
  end
  if cfg.capsule and head then pcall(function() draw.capsule(pos, head, 0.30, cfg.color, true) end) end
  if cfg.show_name and spf then pcall(function() draw.text("enemy", spf.x - 12, spf.y + 2, 0xFFFFFFFF) end) end
end

local hk_prev = false
re.on_frame(function()
  frame = frame + 1
  local down = false
  pcall(function() down = reframework:is_key_down(cfg.hotkey) end)
  if down and not hk_prev then cfg.enabled = not cfg.enabled; fl("hotkey toggle -> " .. tostring(cfg.enabled)) end
  hk_prev = down and true or false

  if cfg.enabled then
    if not dead_bits then build_dead_bits() end
    local list = get_enemy_list()
    local pp = player_pos()
    local px, py, pz = vget(pp)
    local drawlist = {}
    local do_watch = false
    local watch_lines = {}
    for idx, e in ipairs(list) do
      local pos, go = get_pos(e)
      if pos and is_valid_enemy(e, go) then
        local ex, ey, ez = vget(pos)
        local dist = 0
        if px then dist = math.sqrt((ex-px)^2 + (ey-py)^2 + (ez-pz)^2) end
        local dead = is_dead(e)
        if do_watch then
          watch_lines[#watch_lines + 1] = string.format("#%d d=%.1f %s | %s", idx, dist, estatus(e), watch_signals(e))
        end
        local ok_draw = true
        if px and cfg.max_dist > 0 and dist > cfg.max_dist then ok_draw = false end
        if ok_draw and cfg.alive_only and dead then ok_draw = false end
        if ok_draw then drawlist[#drawlist + 1] = { pos = pos, go = go, dist = dist } end
      end
    end
    if do_watch then
      local s = string.format("@f%d watch valid=%d shown=%d method=%s", frame, #watch_lines, #drawlist, tostring(method_used))
      for _, l in ipairs(watch_lines) do s = s .. "\n   " .. l end
      fl(s)
    end
    table.sort(drawlist, function(a, b) return a.dist < b.dist end)
    local skel_n = 0
    for i, d in ipairs(drawlist) do
      draw_one(d.pos)
      if cfg.skelesp and d.dist <= (cfg.skel_dist or 30.0) and skel_n < (cfg.skel_max or 12) then
        draw_skeleton(d.go); skel_n = skel_n + 1
      end
    end
    last_count = #drawlist
    if not diag_done and #list > 0 then
      diag_done = true
      fl("method=" .. tostring(method_used) .. " total=" .. #list .. " playerPos=" .. vstr(pp))
    end
  end
  if false and frame % 900 == 0 and cfg.enabled then
    fl(string.format("@frame %d shown=%d method=%s", frame, last_count, tostring(method_used)))
  end
end)

re.on_draw_ui(function()
  if imgui.tree_node("Enemy ESP (Box / Skeleton)") then
    local _
    _, cfg.enabled = imgui.checkbox("Enable ESP (F8)##esp", cfg.enabled)
    _, cfg.box3d = imgui.checkbox("3D Box##esp", cfg.box3d)
    _, cfg.box = imgui.checkbox("2D Box##esp", cfg.box)
    _, cfg.capsule = imgui.checkbox("Capsule Outline##esp", cfg.capsule)
    _, cfg.skelesp = imgui.checkbox("Skeleton ESP (follows motion)##esp", cfg.skelesp)
    _, cfg.skel_dist = imgui.slider_float("Skeleton Distance (m)##esp", cfg.skel_dist, 5.0, 120.0)
    _, cfg.skel_max = imgui.slider_int("Max Skeletons##esp", cfg.skel_max, 1, 40)
    _, cfg.skel_thick = imgui.slider_int("Skeleton Thickness##esp", cfg.skel_thick, 1, 4)
    _, cfg.alive_only = imgui.checkbox("Alive Only##esp", cfg.alive_only)
    _, cfg.head_circle = imgui.checkbox("Head Hitbox Ring##esp", cfg.head_circle)
    _, cfg.head_r = imgui.slider_float("Head Ring Radius (0=auto)##esp", cfg.head_r, 0.0, 0.40)
    _, cfg.show_name = imgui.checkbox("Show Name##esp", cfg.show_name)
    _, cfg.height = imgui.slider_float("Box Height (m)##esp", cfg.height, 0.8, 3.0)
    _, cfg.max_dist = imgui.slider_float("Max Draw Distance##esp", cfg.max_dist, 5.0, 200.0)
    pcall(function() _, cfg.color = imgui.color_edit("Color##esp", cfg.color, 0) end)
    imgui.text(string.format("Shown: %d   Source: %s", last_count, tostring(method_used)))
    imgui.tree_pop()
  end
end)

fl("enemy_esp.lua v11 (share build) loaded.")
