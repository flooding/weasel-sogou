-- rime.lua —— 小狼毫 Lua 扩展（搜狗风格动态短语 / 函数表）
--
-- 由 luna_pinyin_simp.custom.yaml 调用：
--   lua_translator@sogou_phrase  读取 sogou_phrase.txt，支持搜狗式 “编码,排序=#表达式”
--   lua_translator@date_time     内置动态编码（不需要配置，开箱即用）
--   lua_filter@promote_dynamic   把动态短语候选提到候选栏最前面
--
-- 内置动态编码：
--   rq / jintian   今天日期        2026-12-25、2026年12月25日
--   mingtian       明天日期
--   zuotian        昨天日期
--   sj / xianzai   当前时间        14:20、14:20:30
--   xq / xingqi    星期            星期五、周五

-- ============================================================
-- 一、内置动态编码
-- ============================================================

local function date_candidates(seg, offset)
  local t = os.time() + offset
  yield(Candidate("date", seg.start, seg._end, os.date("%Y-%m-%d", t), "日期"))
  yield(Candidate("date", seg.start, seg._end, os.date("%Y年%m月%d日", t), "日期"))
end

function date_time(input, seg)
  if input == "rq" or input == "jintian" then
    date_candidates(seg, 0)
  elseif input == "mingtian" then
    date_candidates(seg, 86400)
  elseif input == "zuotian" then
    date_candidates(seg, -86400)
  elseif input == "sj" or input == "xianzai" then
    yield(Candidate("time", seg.start, seg._end, os.date("%H:%M"), "时间"))
    yield(Candidate("time", seg.start, seg._end, os.date("%H:%M:%S"), "时间"))
  elseif input == "xq" or input == "xingqi" then
    local w = { "日", "一", "二", "三", "四", "五", "六" }
    local wd = w[tonumber(os.date("%w")) + 1]
    yield(Candidate("week", seg.start, seg._end, "星期" .. wd, "星期"))
    yield(Candidate("week", seg.start, seg._end, "周" .. wd, "星期"))
  end
end

-- ============================================================
-- 二、搜狗式函数表（$year、$month、$day_dd …）
-- ============================================================

local WEEKDAY_CN = { "日", "一", "二", "三", "四", "五", "六" }
local YEAR_DIGIT = { "〇", "一", "二", "三", "四", "五", "六", "七", "八", "九" }
local DIGIT = { "零", "一", "二", "三", "四", "五", "六", "七", "八", "九" }
local WEEKDAY_EN = { "Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat" }

local function pad2(n)
  return string.format("%02d", n)
end

-- 1~99 的中文数字：3→三、13→十三、22→二十二、30→三十
local function cn_num(n)
  if n == 0 then return "零" end
  if n < 10 then return DIGIT[n + 1] end
  local tens, ones = math.floor(n / 10), n % 10
  if tens == 1 then
    return "十" .. (ones == 0 and "" or DIGIT[ones + 1])
  end
  return DIGIT[tens + 1] .. "十" .. (ones == 0 and "" or DIGIT[ones + 1])
end

-- 两位的中文数字（分、秒）：02→零二、08→零八、15→十五、28→二十八
local function cn_two(n)
  local tens, ones = math.floor(n / 10), n % 10
  if tens == 0 then return "零" .. DIGIT[ones + 1] end
  if tens == 1 then return "十" .. (ones == 0 and "" or DIGIT[ones + 1]) end
  return DIGIT[tens + 1] .. "十" .. (ones == 0 and "" or DIGIT[ones + 1])
end

-- 年份逐位转中文：2026→二〇二六
local function cn_year(y, digits)
  local s = tostring(y)
  if #s < digits then s = string.rep("0", digits - #s) .. s end
  local out = {}
  for i = 1, #s do
    out[#out + 1] = YEAR_DIGIT[tonumber(s:sub(i, i)) + 1]
  end
  return table.concat(out)
end

local function half_hour(h)
  local x = h % 12
  if x == 0 then x = 12 end
  return x
end

-- 函数名 → 取值函数（与搜狗 PhraseEdit.txt 函数表一致）
local FUNCS = {
  year         = function(t) return tostring(t.year) end,
  year_yy      = function(t) return pad2(t.year % 100) end,
  month        = function(t) return tostring(t.month) end,
  month_mm     = function(t) return pad2(t.month) end,
  day          = function(t) return tostring(t.day) end,
  day_dd       = function(t) return pad2(t.day) end,
  weekday      = function(t) return tostring(t.wday - 1) end,
  fullhour     = function(t) return tostring(t.hour) end,
  fullhour_hh  = function(t) return pad2(t.hour) end,
  halfhour     = function(t) return tostring(half_hour(t.hour)) end,
  halfhour_hh  = function(t) return pad2(half_hour(t.hour)) end,
  ampm         = function(t) return t.hour < 12 and "AM" or "PM" end,
  minute       = function(t) return pad2(t.min) end,
  second       = function(t) return pad2(t.sec) end,

  year_cn      = function(t) return cn_year(t.year, 4) end,
  year_yy_cn   = function(t) return cn_year(t.year % 100, 2) end,
  month_cn     = function(t) return cn_num(t.month) end,
  day_cn       = function(t) return cn_num(t.day) end,
  weekday_cn   = function(t) return WEEKDAY_CN[t.wday] end,
  fullhour_cn  = function(t) return cn_num(t.hour) end,
  halfhour_cn  = function(t) return cn_num(half_hour(t.hour)) end,
  ampm_cn      = function(t) return t.hour < 12 and "上午" or "下午" end,
  minute_cn    = function(t) return cn_two(t.min) end,
  second_cn    = function(t) return cn_two(t.sec) end,

  -- 额外补充（搜狗没有，常用）
  weekday_en   = function(t) return WEEKDAY_EN[t.wday] end,
}

local function expand(expr, t)
  return (expr:gsub("%$([%a_]+)", function(name)
    local f = FUNCS[name]
    if f then return f(t) end
    return "$" .. name
  end))
end

-- ============================================================
-- 三、读取 sogou_phrase.txt（搜狗 PhraseEdit.txt 风格）
--    格式：编码,排序=短语        静态短语
--         编码,排序=#表达式     动态短语（# 开头，内含 $函数）
--    以 ; 或 # 开头的行是注释
-- ============================================================

local phrase_map = nil

local function get_user_dir()
  local ok, dir = pcall(function() return rime_api.get_user_data_dir() end)
  if ok and type(dir) == "string" and #dir > 0 then return dir end
  return "."
end

local function load_phrase_map()
  local map = {}
  local path = get_user_dir() .. "/sogou_phrase.txt"
  local f = io.open(path, "r")
  if not f then return map end
  local content = f:read("a") or ""
  f:close()
  content = content:gsub("^\239\187\191", "")

  local seq = 0
  for line in (content .. "\n"):gmatch("(.-)\n") do
    line = line:gsub("\r$", "")
    local s = line:match("^%s*(.-)%s*$")
    if s ~= "" and s:sub(1, 1) ~= ";" and s:sub(1, 1) ~= "#" then
      local code, order, rest = s:match("^([^,=]+),%s*(%d+)%s*=(.*)$")
      if code and order and rest then
        code = code:match("^%s*(.-)%s*$")
        rest = rest:match("^%s*(.-)%s*$")
        local dynamic = false
        if rest:sub(1, 1) == "#" then
          dynamic = true
          rest = rest:sub(2):match("^%s*(.-)%s*$")
        end
        if rest ~= "" then
          seq = seq + 1
          map[code] = map[code] or {}
          table.insert(map[code], {
            order = tonumber(order) or 0,
            text = rest,
            dynamic = dynamic,
            seq = seq,
          })
        end
      end
    end
  end

  for _, list in pairs(map) do
    table.sort(list, function(a, b)
      if a.order ~= b.order then return a.order < b.order end
      return a.seq < b.seq
    end)
  end
  return map
end

function sogou_phrase(input, seg)
  if phrase_map == nil then phrase_map = load_phrase_map() end
  local list = phrase_map[input]
  if not list then return end
  local t = os.date("*t")
  for _, p in ipairs(list) do
    local text = p.text
    if p.dynamic then text = expand(text, t) end
    if text ~= "" then
      yield(Candidate("sogou_phrase", seg.start, seg._end, text, "短语"))
    end
  end
end

-- ============================================================
-- 四、候选排序：最近选词 > 动态/自定义短语 > 纠错单字 > 其他
--     并记住每个输入串上一次选中的候选，下次把它排到第 1 位
-- ============================================================

-- ---------- 4.1 最近选词记忆（last_pick.txt）----------
-- 文件位于用户目录（词库/last_pick.txt），每行：输入串<Tab>上次选中的候选文字
-- 自动生成，可随时删除该文件来清空记忆
local last_pick = {}
local last_pick_loaded = false
local last_raw = ""            -- 当前正在输入的原始串（每次过滤器被调用时更新）
local connected_engines = {}   -- 已连接过上屏通知的引擎（每个会话只连一次）

local function load_last_pick()
  if last_pick_loaded then return end
  last_pick_loaded = true
  local f = io.open(get_user_dir() .. "/last_pick.txt", "r")
  if not f then return end
  for line in f:lines() do
    line = line:gsub("\r$", "")
    if line ~= "" and not line:match("^[;#]") then
      local k, v = line:match("^([^\t]+)\t(.+)$")
      if k and v then last_pick[k] = v end
    end
  end
  f:close()
end

local function save_last_pick()
  local path = get_user_dir() .. "/last_pick.txt"
  local tmp = path .. ".tmp"
  local f = io.open(tmp, "w")
  if not f then return end
  f:write("# 小狼毫 最近选词记忆（自动生成）：每行 输入串<Tab>上次选中的候选文字\n")
  f:write("# 删除本文件即可清空记忆；想重置某个输入，删掉对应那行即可\n")
  local keys = {}
  for k in pairs(last_pick) do keys[#keys + 1] = k end
  table.sort(keys)
  for _, k in ipairs(keys) do
    f:write(k .. "\t" .. last_pick[k] .. "\n")
  end
  f:close()
  os.remove(path)
  os.rename(tmp, path)
end

-- 监听“上屏”事件：记录某个输入串最后上屏的候选文字
-- 注意：librime-lua 里 env.engine.context 每次取到的都是不同的代理对象，
--       不能拿它当“已连接”的判据；env.engine 在同一会话内稳定，所以按引擎只连一次。
--       当前输入串用模块级 last_raw（过滤器每次调用都会更新）。
local function connect_commit(eng, ctx)
  if not eng or not ctx or connected_engines[eng] then return end
  connected_engines[eng] = true
  pcall(function()
    ctx.commit_notifier:connect(function(c)
      local text = nil
      local target = c or ctx
      pcall(function() text = target:get_commit_text() end)
      local inp = last_raw
      if not inp or inp == "" then
        pcall(function() inp = target.input end)
      end
      if text and text ~= "" and inp and inp ~= "" and inp ~= text and inp:match("^[a-z]+$") then
        load_last_pick()
        if last_pick[inp] ~= text then
          last_pick[inp] = text
          save_last_pick()
        end
      end
    end)
  end)
end

-- ---------- 4.2 搜狗式纠错判断 ----------
-- 至少 3 个字母，避免把两字母简拼（如 mg=美国、gn=国内）误当手误
local function is_typo_input(input)
  if type(input) ~= "string" or #input < 3 then return false end
  if not input:match("^[a-z]+$") then return false end
  return input:match("gn$") or input:match("mg$") or input:match("iou$")
      or input:match("uei$") or input:match("uen$")
end

-- 按字符个数计数（中文一个汉字算 1 个字符，而不是 3 个字节）
local function utf8_len(s)
  if type(s) ~= "string" then return 0 end
  local _, n = s:gsub("[^\128-\191]", "")
  return n
end

local function is_dynamic(cand)
  local c = cand.comment or ""
  return c == "日期" or c == "时间" or c == "星期" or c == "短语"
end

function promote_dynamic(input, env)
  local top, singles, rest, seen = {}, {}, {}, {}
  -- 注意：过滤器的第一个参数 input 是候选流（Translation 对象），不是字符串；
  -- 原始输入串要从引擎上下文里取。
  local raw = ""
  local eng = env and env.engine or nil
  local ctx = eng and eng.context or nil
  if ctx then
    raw = ctx.input or ""
    last_raw = raw
    connect_commit(eng, ctx)
  end
  local typo = is_typo_input(raw)

  -- 上一次为这个输入选中的候选文字（若有），本次强制排第 1
  local picked_text = nil
  if raw ~= "" then
    load_last_pick()
    picked_text = last_pick[raw]
  end
  local picked_cand = nil

  local function keep(cand)
    if seen[cand.text] then return false end
    seen[cand.text] = true
    return true
  end

  for cand in input:iter() do
    if picked_text and not picked_cand and cand.text == picked_text then
      picked_cand = cand
    end
    if is_dynamic(cand) then
      table.insert(top, cand)
    elseif typo and utf8_len(cand.text) == 1 then
      -- 手误输入（如 lign/homg/qiou/tuei/kuen）时，纠正后的单字候选提到简拼词组前面
      table.insert(singles, cand)
    else
      table.insert(rest, cand)
    end
  end
  -- 1) 最近选过的候选永远第 1（哪怕是普通词、自定义短语或动态日期）
  if picked_cand and keep(picked_cand) then yield(picked_cand) end
  -- 2) 其余按：动态/自定义短语 → 纠错单字 → 原顺序
  for _, cand in ipairs(top) do
    if keep(cand) then yield(cand) end
  end
  for _, cand in ipairs(singles) do
    if keep(cand) then yield(cand) end
  end
  for _, cand in ipairs(rest) do
    if keep(cand) then yield(cand) end
  end
end

return {
  date_time = date_time,
  sogou_phrase = sogou_phrase,
  promote_dynamic = promote_dynamic,
}
