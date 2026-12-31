-- rime.lua —— 小狼毫 Lua 扩展（搜狗风格动态短语 / 函数表）
--
-- 由 luna_pinyin_simp.custom.yaml 调用：
--   lua_translator@sogou_phrase  读取 sogou_phrase.txt，支持搜狗式 “编码,排序=#表达式”
--   lua_translator@date_time     内置动态编码（不需要配置，开箱即用）
--   lua_translator@v_mode        搜狗 V 模式（数字/金额/日期/算式/符号）
--   lua_processor@v_mode_processor  V 模式按键接管（须位于 selector 之前）
--   lua_processor@caps_shift_helper CapsLock 大写模式下仍可用 Shift 切中英（须位于 ascii_composer 之前）
--   lua_filter@promote_dynamic   把动态短语候选提到候选栏最前面
--   lua_translator@auto_url_email 网址/邮箱/自定义串自动补全（输入前缀→候选完整串）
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
-- 三·补、网址 / 邮箱自动补全（纯字面量映射，形态一候选可选 + 形态二唯一命中直上）
-- 词库：<用户数据目录>/url_email.txt，格式 编码,排序=完整串，纯字面量不展开 #
-- ============================================================
local url_email_map = nil

local function load_url_email_map()
  local map = {}
  local path = get_user_dir() .. "/url_email.txt"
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
      local code, order, text = s:match("^([^,=]+),%s*(%d+)%s*=(.*)$")
      if code and order then
        code = code:match("^%s*(.-)%s*$")
        text = (text or ""):match("^%s*(.-)%s*$")
        if code ~= "" and text ~= "" then
          seq = seq + 1
          map[code] = map[code] or {}
          table.insert(map[code], { text = text, order = tonumber(order) or 9999, seq = seq })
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

-- ---------- 3·补2、网址邮箱词库（静态初始状态 + 自动学习）----------
-- 静态：<用户数据目录>/url_email_static.txt，随备份包分发，可手动增删；
-- 动态：<用户数据目录>/url_email_user.txt，完整上屏的网址/邮箱自动记住，可手动清空。
-- translator 以「输入串为前缀」给出补全候选（静态在前、动态在后，去重）。
local url_email_static = nil

local function load_url_email_static()
  local list = {}
  local f = io.open(get_user_dir() .. "/url_email_static.txt", "r")
  if not f then return list end
  for line in f:lines() do
    local s = line:gsub("\r$", ""):match("^%s*(.-)%s*$")
    if s ~= "" and s:sub(1, 1) ~= "#" and s:sub(1, 1) ~= ";" then
      table.insert(list, s)
    end
  end
  f:close()
  return list
end

local url_email_user = nil

local function load_url_email_user()
  local list = {}
  local f = io.open(get_user_dir() .. "/url_email_user.txt", "r")
  if not f then return list end
  for line in f:lines() do
    local s = line:gsub("^%s*(.-)%s*$", "%1")
    if s ~= "" and s:sub(1, 1) ~= "#" and s:sub(1, 1) ~= ";" then
      table.insert(list, s)
    end
  end
  f:close()
  return list
end

-- ---------- 3·补3、通用自定义串学习（不限网址邮箱）----------
-- 搜狗「用户词库 → 英文/字符串自学习」：任何一串 ASCII 字母/数字/常见符号，
-- 只要在中文态敲完整串后按回车上屏，就记入 url_email_user.txt，
-- 下次敲前几个字母由 auto_url_email 给出置顶补全候选（注释「我的词」）。
-- 防污染关键：完全能切分为合法拼音音节的串（nihao / ziliao …）视为普通拼音输入，不学。
-- 音节表来源：D:/Program Files/Rime/weasel-0.18.0/data/luna_pinyin.dict.yaml 词典拼音列，
--   424 个标准音节，最长 6 字母；随本文件固定，不依赖运行时读取词典。
local PY_SYLLABLES = {
  "a", "ai", "an", "ang", "ao", "ba", "bai", "ban", "bang", "bao",
  "bei", "ben", "beng", "bi", "bian", "biang", "biao", "bie", "bin", "bing",
  "bo", "bu", "ca", "cai", "can", "cang", "cao", "ce", "cei", "cen",
  "ceng", "cha", "chai", "chan", "chang", "chao", "che", "chen", "cheng", "chi",
  "chong", "chou", "chu", "chua", "chuai", "chuan", "chuang", "chui", "chun", "chuo",
  "ci", "cong", "cou", "cu", "cuan", "cui", "cun", "cuo", "da", "dai",
  "dan", "dang", "dao", "de", "dei", "den", "deng", "di", "dia", "dian",
  "diao", "die", "din", "ding", "diu", "dong", "dou", "du", "duan", "dui",
  "dun", "duo", "e", "eh", "ei", "en", "eng", "er", "fa", "fan",
  "fang", "fei", "fen", "feng", "fiao", "fo", "fong", "fou", "fu", "ga",
  "gai", "gan", "gang", "gao", "ge", "gei", "gen", "geng", "gong", "gou",
  "gu", "gua", "guai", "guan", "guang", "gui", "gun", "guo", "ha", "hai",
  "han", "hang", "hao", "he", "hei", "hen", "heng", "hong", "hou", "hu",
  "hua", "huai", "huan", "huang", "hui", "hun", "huo", "ji", "jia", "jian",
  "jiang", "jiao", "jie", "jin", "jing", "jiong", "jiu", "ju", "juan", "jue",
  "jun", "ka", "kai", "kan", "kang", "kao", "ke", "kei", "ken", "keng",
  "kong", "kou", "ku", "kua", "kuai", "kuan", "kuang", "kui", "kun", "kuo",
  "la", "lai", "lan", "lang", "lao", "le", "lei", "leng", "li", "lia",
  "lian", "liang", "liao", "lie", "lin", "ling", "liu", "lo", "long", "lou",
  "lu", "luan", "lun", "luo", "lv", "lvan", "lve", "ma", "mai", "man",
  "mang", "mao", "me", "mei", "men", "meng", "mi", "mian", "miao", "mie",
  "min", "ming", "miu", "mo", "mou", "mu", "na", "nai", "nan", "nang",
  "nao", "ne", "nei", "nen", "neng", "ni", "nia", "nian", "niang", "niao",
  "nie", "nin", "ning", "niu", "nong", "nou", "nu", "nuan", "nun", "nuo",
  "nv", "nve", "o", "ou", "pa", "pai", "pan", "pang", "pao", "pei",
  "pen", "peng", "pi", "pia", "pian", "piao", "pie", "pin", "ping", "po",
  "pou", "pu", "qi", "qia", "qian", "qiang", "qiao", "qie", "qin", "qing",
  "qiong", "qiu", "qu", "quan", "que", "qun", "ran", "rang", "rao", "re",
  "ren", "reng", "ri", "rong", "rou", "ru", "rua", "ruan", "rui", "run",
  "ruo", "sa", "sai", "san", "sang", "sao", "se", "sei", "sen", "seng",
  "sha", "shai", "shan", "shang", "shao", "she", "shei", "shen", "sheng", "shi",
  "shou", "shu", "shua", "shuai", "shuan", "shuang", "shui", "shun", "shuo", "si",
  "song", "sou", "su", "suan", "sui", "sun", "suo", "ta", "tai", "tan",
  "tang", "tao", "te", "tei", "teng", "ti", "tian", "tiao", "tie", "ting",
  "tong", "tou", "tu", "tuan", "tui", "tun", "tuo", "wa", "wai", "wan",
  "wang", "wei", "wen", "weng", "wo", "wong", "wu", "xi", "xia", "xian",
  "xiang", "xiao", "xie", "xin", "xing", "xiong", "xiu", "xu", "xuan", "xue",
  "xun", "ya", "yai", "yan", "yang", "yao", "ye", "yi", "yin", "ying",
  "yo", "yong", "you", "yu", "yuan", "yue", "yun", "za", "zai", "zan",
  "zang", "zao", "ze", "zei", "zen", "zeng", "zha", "zhai", "zhan", "zhang",
  "zhao", "zhe", "zhei", "zhen", "zheng", "zhi", "zhong", "zhou", "zhu", "zhua",
  "zhuai", "zhuan", "zhuang", "zhui", "zhun", "zhuo", "zi", "zong", "zou", "zu",
  "zuan", "zui", "zun", "zuo",
}
local PY_SYLLABLE_SET = {}
for _, s in ipairs(PY_SYLLABLES) do PY_SYLLABLE_SET[s] = true end

local function is_pinyin_string(s)
  if type(s) ~= "string" or #s == 0 or not s:match("^[a-z]+$") then return false end
  local n = #s
  local ok = { [0] = true }
  for i = 1, n do
    for j = math.max(1, i - 5), i do
      if ok[j - 1] and PY_SYLLABLE_SET[s:sub(j, i)] then
        ok[i] = true
        break
      end
    end
  end
  return ok[n] == true
end

local function is_learnable(s)
  if type(s) ~= "string" then return false end
  if #s < 4 or #s > 200 then return false end
  if s:find("%s") then return false end
  if not s:match("^[A-Za-z0-9._+@:/%-]+$") then return false end
  if is_pinyin_string(s:lower()) then return false end
  return true
end

local function is_url_or_email(s)
  if type(s) ~= "string" or #s < 6 or #s > 200 then return false end
  if s:find("%s") or s:find("。") or s:find("，") then return false end
  if s:match("^[A-Za-z0-9._%%+-]+@[A-Za-z0-9.-]+%.[A-Za-z][A-Za-z]+$") then return true end
  if s:match("^(https?://|ftp://|mailto:|file:|www%.)") then return true end
  if s:match("^[A-Za-z0-9-]+%.[A-Za-z0-9.-]*[A-Za-z][A-Za-z]+$") then return true end
  return false
end

local function add_url_email_user(s)
  if url_email_static == nil then url_email_static = load_url_email_static() end
  for _, v in ipairs(url_email_static) do if v == s then return end end  -- 静态词库已有的不重复学
  if url_email_user == nil then url_email_user = load_url_email_user() end
  for _, v in ipairs(url_email_user) do if v == s then return end end
  table.insert(url_email_user, 1, s)
  while #url_email_user > 500 do table.remove(url_email_user) end
  local f = io.open(get_user_dir() .. "/url_email_user.txt", "w")
  if not f then return end
  f:write("# 网址邮箱 / 自定义串词库（自动学习；每行一条完整串，可手动清空）\n")
  for _, v in ipairs(url_email_user) do f:write(v, "\n") end
  f:close()
end

function auto_url_email(input, seg)
  if url_email_map == nil then url_email_map = load_url_email_map() end
  local list = url_email_map[input]
  if list and #list > 0 then
    for _, item in ipairs(list) do
      local c = Candidate("auto_url_email", seg.start, seg._end, item.text, "网址邮箱")
      pcall(function() c.quality = 100 end)  -- 保证网址/邮箱候选稳定出现在第一页
      yield(c)
    end
  end
  -- 网址邮箱词库（静态初始 + 自动学习）：输入串为完整网址/邮箱的前缀时给出补全候选
  -- 刻意不参与 auto_url_email_processor 的形态二唯一直上判定，避免误顶拼音候选。
  if #input >= 2 and input:match("^[a-z0-9.@_+%:/-]+$") then
    if url_email_static == nil then url_email_static = load_url_email_static() end
    -- 动态学习库由 processor / 其它会话随时写盘，进程内缓存会滞后（换会话、服务状态变化都可能
    -- 让"刚学会的串"不进候选）。文件 ≤200 行，每次翻译重读一次，开销可忽略。
    url_email_user = load_url_email_user()
    local seen = {}
    local n = 0
    for _, src in ipairs({ { url_email_static, "网址补全" }, { url_email_user, "网址邮箱" } }) do
      for _, text in ipairs(src[1]) do
        if not seen[text] and text ~= input and text:sub(1, #input):lower() == input then
          seen[text] = true
          local cm = src[2]
          if cm == "网址邮箱" and not is_url_or_email(text) then cm = "我的词" end
          local c = Candidate("auto_url_email_user", seg.start, seg._end, text, cm)
          -- quality 实测不影响 Lua 候选排序；「网址邮箱」类由 promote_dynamic 置顶
          pcall(function() c.quality = 60 end)
          yield(c)
          n = n + 1
          if n >= 5 then break end
        end
      end
      if n >= 5 then break end
    end
  end
end

function auto_url_email_processor(key, env)
  local ctx = env and env.engine and env.engine.context
  if not ctx then return 2 end
  local inp = ctx.input or ""
  if inp == "" or inp:sub(1, 1) == "v" then return 2 end
  if (tonumber(key.modifier) or 0) >= 4 then return 2 end  -- Shift=1, CapsLock=2, Ctrl=4, Alt=8
  local repr = key:repr()
  if repr ~= "space" and repr ~= "Return" and repr ~= "KP_Enter" then return 2 end
  if url_email_map == nil then url_email_map = load_url_email_map() end
  local list = url_email_map[inp]
  if not list or #list ~= 1 then return 2 end  -- 仅唯一命中直上，多条走形态一
  env.engine:commit_text(list[1].text)
  ctx:clear()
  return 1
end

-- ============================================================
-- 四、搜狗 V 模式（单敲 v 弹功能菜单；v + 数字 / 小数金额 / 日期 / 算式函数 / v1~v9+v0 符号）
--     接入方式：
--       engine/processors 中 lua_processor@v_mode 位于 selector 之前，
--         接管 V 模式下的数字与运算符按键，避免被选候选或标点拦截；
--       recognizer/patterns/v_mode 把整串 v 输入切成 tag=v_mode 的段；
--       engine/translators 中 lua_translator@v_mode 产出候选。
-- ============================================================

local V_CN_S = { "零", "一", "二", "三", "四", "五", "六", "七", "八", "九" }
local V_CN_F = { "零", "壹", "贰", "叁", "肆", "伍", "陆", "柒", "捌", "玖" }
local V_UNIT_S = { "", "十", "百", "千" }
local V_UNIT_F = { "", "拾", "佰", "仟" }
local V_BIG = { "", "万", "亿", "兆" }
local V_MONTH_EN = {
  "January", "February", "March", "April", "May", "June",
  "July", "August", "September", "October", "November", "December",
}

-- 中文整数（小写 / 大写），支持 0 ~ 9999 兆
local function v_cn_int(n, formal)
  if n == 0 then return "零" end
  local digits = formal and V_CN_F or V_CN_S
  local units = formal and V_UNIT_F or V_UNIT_S
  local neg = n < 0
  if neg then n = -n end
  local groups = {}
  while n > 0 do
    groups[#groups + 1] = n % 10000
    n = math.floor(n / 10000)
  end
  local parts = {}
  for gi = #groups, 1, -1 do
    local g = groups[gi]
    if g ~= 0 then
      local s, zero = "", false
      for pos = 4, 1, -1 do
        local d = math.floor(g / (10 ^ (pos - 1))) % 10
        if d == 0 then
          zero = true
        else
          if zero and s ~= "" then s = s .. "零" end
          s = s .. digits[d + 1] .. units[pos]
          zero = false
        end
      end
      if #parts > 0 and g < 1000 then s = "零" .. s end
      -- 最高组 10~19 省略开头的「一」：12 → 十二
      if gi == #groups and g >= 10 and g < 20 then
        s = s:gsub("^一", "", 1)
      end
      parts[#parts + 1] = s .. (V_BIG[gi] or "")
    end
  end
  return (neg and "负" or "") .. table.concat(parts)
end

-- 逐位读法：123 → 一二三 / 壹贰叁
local function v_cn_digits(s, formal)
  local digits = formal and V_CN_F or V_CN_S
  local out = {}
  for i = 1, #s do
    local c = s:sub(i, i)
    if c >= "0" and c <= "9" then out[#out + 1] = digits[tonumber(c) + 1] end
  end
  return table.concat(out)
end

local function v_roman(n)
  if n < 1 or n > 3999 then return nil end
  local vals = { 1000, 900, 500, 400, 100, 90, 50, 40, 10, 9, 5, 4, 1 }
  local syms = { "M", "CM", "D", "CD", "C", "XC", "L", "XL", "X", "IX", "V", "IV", "I" }
  local out = {}
  for i, v in ipairs(vals) do
    while n >= v do
      n = n - v
      out[#out + 1] = syms[i]
    end
  end
  return table.concat(out)
end

-- 金额（大写 / 小写）：自动补角分、四舍五入到分
local function v_money(numstr, formal)
  local neg = numstr:sub(1, 1) == "-"
  local body = neg and numstr:sub(2) or numstr
  local ints, fracs = body:match("^(%d+)%.?(%d*)$")
  if not ints then return nil end
  local n = tonumber(ints)
  if not n or n > 99999999999999 then return nil end
  local digits = formal and V_CN_F or V_CN_S
  local f = fracs or ""
  if #f > 2 then
    local f2 = tonumber(f:sub(1, 2))
    if tonumber(f:sub(3, 3)) >= 5 then f2 = f2 + 1 end
    if f2 >= 100 then
      n = n + 1
      f2 = 0
    end
    f = string.format("%02d", f2)
  else
    f = f .. string.rep("0", 2 - #f)
  end
  local a, b = tonumber(f:sub(1, 1)), tonumber(f:sub(2, 2))
  local tail
  if a == 0 and b == 0 then
    tail = "整"
  elseif a == 0 then
    tail = "零" .. digits[b + 1] .. "分"
  elseif b == 0 then
    tail = digits[a + 1] .. "角整"
  else
    tail = digits[a + 1] .. "角" .. digits[b + 1] .. "分"
  end
  return (neg and "负" or "") .. v_cn_int(n, formal) .. "元" .. tail
end

-- 小数中文读数：34.56 → 三十四点五六
local function v_cn_decimal(numstr)
  local ints, fracs = numstr:match("^%-?(%d+)%.(%d+)$")
  if not ints then return nil end
  local out = { v_cn_int(tonumber(ints), false), "点" }
  for i = 1, #fracs do
    out[#out + 1] = V_CN_S[tonumber(fracs:sub(i, i)) + 1]
  end
  return table.concat(out)
end

-- 浮点结果格式：整数不带 .0，小数去尾零
local function v_fmt(x)
  if x ~= x or x == math.huge or x == -math.huge then return nil end
  if math.abs(x - math.floor(x)) < 1e-9 then
    return string.format("%.0f", x)
  end
  local s = string.format("%.10f", x):gsub("0+$", ""):gsub("%.$", "")
  if s == "" or s == "-0" then return "0" end
  return s
end

-- 算式求值（递归下降）：+ - * / mod % ^ ( ) 与常用函数
local function v_calc(expr)
  local pos, len = 1, #expr
  local parse_expr, parse_term, parse_unary, parse_power, parse_primary, get_args
  local function skip()
    while pos <= len and expr:sub(pos, pos):match("%s") do pos = pos + 1 end
  end
  parse_expr = function()
    local v = assert(parse_term(), "缺少操作数")
    while true do
      skip()
      local c = expr:sub(pos, pos)
      if c == "+" or c == "-" then
        pos = pos + 1
        local r = assert(parse_term(), "缺少操作数")
        v = (c == "+") and (v + r) or (v - r)
      else
        return v
      end
    end
  end
  parse_term = function()
    local v = assert(parse_unary(), "缺少操作数")
    while true do
      skip()
      local c = expr:sub(pos, pos)
      local op = nil
      if c == "*" or c == "/" or c == "%" then
        op = c
        pos = pos + 1
      elseif expr:sub(pos, pos + 2):lower() == "mod"
          and not expr:sub(pos + 3, pos + 3):match("[%a_]") then
        op = "mod"
        pos = pos + 3
      end
      if not op then return v end
      local r = assert(parse_unary(), "缺少操作数")
      if op == "*" then v = v * r
      elseif op == "/" or op == "mod" or op == "%" then
        if r == 0 then error("除数为零") end
        v = (op == "/") and (v / r) or (v % r)
      end
    end
  end
  parse_unary = function()
    skip()
    local c = expr:sub(pos, pos)
    if c == "+" or c == "-" then
      pos = pos + 1
      local v = assert(parse_unary(), "缺少操作数")
      return (c == "+") and v or -v
    end
    return parse_power()
  end
  parse_power = function()
    local v = assert(parse_primary(), "缺少操作数")
    skip()
    if expr:sub(pos, pos) == "^" then
      pos = pos + 1
      local e = assert(parse_unary(), "缺少指数")
      return v ^ e
    end
    return v
  end
  local DEG = math.pi / 180
  local function f_avg(a)
    local s = 0
    for _, v in ipairs(a) do s = s + v end
    return s / #a
  end
  local function f_var(a)
    local m = f_avg(a)
    local s = 0
    for _, v in ipairs(a) do s = s + (v - m) ^ 2 end
    return s / #a
  end
  get_args = function()
    local args = {}
    skip()
    if expr:sub(pos, pos) == ")" then return args end
    while true do
      args[#args + 1] = assert(parse_expr(), "缺少参数")
      skip()
      local c = expr:sub(pos, pos)
      if c == "," then
        pos = pos + 1
      elseif c == ")" then
        pos = pos + 1
        break
      else
        error("函数参数格式错误")
      end
    end
    return args
  end
  local FUNCS = {
    sqrt   = function(a) assert(a[1] >= 0, "负数开方"); return math.sqrt(a[1]) end,
    abs    = function(a) return math.abs(a[1]) end,
    floor  = function(a) return math.floor(a[1]) end,
    ceil   = function(a) return math.ceil(a[1]) end,
    round  = function(a) local p = 10 ^ (a[2] or 0); return math.floor(a[1] * p + 0.5) / p end,
    exp    = function(a) return math.exp(a[1]) end,
    ln     = function(a) assert(a[1] > 0, "对数定义域"); return math.log(a[1]) end,
    log    = function(a) assert(a[1] > 0, "对数定义域"); return math.log(a[1], 10) end,
    sin    = function(a) return math.sin(a[1] * DEG) end,
    cos    = function(a) return math.cos(a[1] * DEG) end,
    tan    = function(a) return math.tan(a[1] * DEG) end,
    arcsin = function(a) assert(a[1] >= -1 and a[1] <= 1, "反三角定义域"); return math.asin(a[1]) / DEG end,
    arccos = function(a) assert(a[1] >= -1 and a[1] <= 1, "反三角定义域"); return math.acos(a[1]) / DEG end,
    arctan = function(a) return math.atan(a[1]) / DEG end,
    sum    = function(a) local s = 0; for _, v in ipairs(a) do s = s + v end; return s end,
    avg    = f_avg,
    var    = f_var,
    stdev  = function(a) return math.sqrt(f_var(a)) end,
    min    = function(a) local m = a[1]; for _, v in ipairs(a) do if v < m then m = v end end; return m end,
    max    = function(a) local m = a[1]; for _, v in ipairs(a) do if v > m then m = v end end; return m end,
  }
  parse_primary = function()
    skip()
    local c = expr:sub(pos, pos)
    if c == "(" then
      pos = pos + 1
      local v = assert(parse_expr(), "括号内容错误")
      skip()
      assert(expr:sub(pos, pos) == ")", "括号不匹配")
      pos = pos + 1
      return v
    end
    if c:match("%d") or (c == "." and expr:sub(pos + 1, pos + 1):match("%d")) then
      local s = expr:match("%d*%.?%d+", pos)
      assert(s, "数字格式错误")
      pos = pos + #s
      return tonumber(s)
    end
    local fname = expr:match("[a-zA-Z_]+", pos)
    if fname then
      local f = FUNCS[fname:lower()]
      assert(f, "未知函数：" .. fname)
      pos = pos + #fname
      skip()
      assert(expr:sub(pos, pos) == "(", "函数后缺少括号")
      pos = pos + 1
      local args = get_args()
      assert(#args > 0, "函数缺少参数")
      return f(args)
    end
    error("无法解析：" .. expr:sub(pos))
  end
  local ok, val = pcall(function()
    local v = parse_expr()
    skip()
    assert(pos > len, "存在多余字符 pos=" .. tostring(pos) .. " len=" .. tostring(len) .. " expr=" .. expr)
    return v
  end)
  if not ok then
    return nil
  end
  return val
end

-- v1 ~ v9 符号分类（与搜狗 V 模式一致）
local V_SYMBOLS = {
  ["1"] = [=[， 。 、 ； ： ？ ！ … — ～ · 「 」 『 』 （ ） 《 》 〈 〉 【 】 〔 〕 ｛ ｝ ［ ］ " ' , . ; : ? ! / \ | @ # $ % ^ & * _ = + < > ~ ` ￥ £ € ¢ ° № ℅ ℉ ℃]=],
  ["2"] = [=[① ② ③ ④ ⑤ ⑥ ⑦ ⑧ ⑨ ⑩ ⑪ ⑫ ⑬ ⑭ ⑮ ⑯ ⑰ ⑱ ⑲ ⑳ ⑴ ⑵ ⑶ ⑷ ⑸ ⑹ ⑺ ⑻ ⑼ ⑽ ⒈ ⒉ ⒊ ⒋ ⒌ ⒍ ⒎ ⒏ ⒐ ⒑ Ⅰ Ⅱ Ⅲ Ⅳ Ⅴ Ⅵ Ⅶ Ⅷ Ⅸ Ⅹ Ⅺ Ⅻ ❶ ❷ ❸ ❹ ❺ ❻ ❼ ❽ ❾ ❿ ⓪ ⓫ ⓬ ⓭ ⓮ ⓯ ⓰ ⓱ ⓲ ⓳ ⓴ 一 二 三 四 五 六 七 八 九 十]=],
  ["3"] = [=[+ − × ÷ = ≠ ≈ ≡ ≌ ∽ ∝ ∞ √ ∫ ∑ ∏ ∂ ∈ ∉ ⊂ ⊃ ⊆ ⊇ ∪ ∩ ∅ ∧ ∨ ¬ ∀ ∃ ∠ ⊥ ∥ △ □ ○ ⊙ ° ′ ″ % ‰ ‱ ㎡ ㎥ ㎏ ㎜ ㎝ ㎞ ㎎ ㎖ ㎗ ㏄ ㏅ ㏆ ㏈ ㏉ ㏊ ㏋ ㏌ ㏎ ㏏ ㏐ ㏑ ㏒ ㏓ ㏔ ㏕ ㏖ ㏗ ¥ ￥ $ € £ ₩ ₽ ₹ ₺ ₴ ₦ ₱ ₲ ₳ ₵ ₸ ₼ ₾ ㏄ ㏅ ㏆ ± ∓ ≮ ≯ ≤ ≥ ≪ ≫ ⊕ ⊗ ⊙ ⊚ ⊛ ⊜ ⊝ ∵ ∴ ♂ ♀]=],
  ["4"] = [=[あ い う え お か き く け こ さ し す せ そ た ち つ て と な に ぬ ね の は ひ ふ へ ほ ま み む め も や ゆ よ ら り る れ ろ わ を ん が ぎ ぐ げ ご ざ じ ず ぜ ぞ だ ぢ づ で ど ば び ぶ べ ぼ ぱ ぴ ぷ ぺ ぽ ぁ ぃ ぅ ぇ ぉ っ ゃ ゅ ょ ー]=],
  ["5"] = [=[ア イ ウ エ オ カ キ ク ケ コ サ シ ス セ ソ タ チ ツ テ ト ナ ニ ヌ ネ ノ ハ ヒ フ ヘ ホ マ ミ ム メ モ ヤ ユ ヨ ラ リ ル レ ロ ワ ヲ ン ガ ギ グ ゲ ゴ ザ ジ ズ ゼ ゾ ダ ヂ ヅ デ ド バ ビ ブ ベ ボ パ ピ プ ペ ポ ァ ィ ゥ ェ ォ ッ ャ ュ ョ ー ヴ ヷ ヸ ヹ ヺ ・ ー ヽ ヾ]=],
  ["6"] = [=[Α Β Γ Δ Ε Ζ Η Θ Ι Κ Λ Μ Ν Ξ Ο Π Ρ Σ Τ Υ Φ Χ Ψ Ω α β γ δ ε ζ η θ ι κ λ μ ν ξ ο π ρ σ ς τ υ φ χ ψ ω À Á Â Ã Ä Å Æ Ç È É Ê Ë Ì Í Î Ï Ð Ñ Ò Ó Ô Õ Ö Ø Ù Ú Û Ü Ý Þ ß à á â ã ä å æ ç è é ê ë ì í î ï ð ñ ò ó ô õ ö ø ù ú û ü ý þÿ]=],
  ["7"] = [=[А Б В Г Д Е Ё Ж З И Й К Л М Н О П Р С Т У Ф Х Ц Ч Ш Щ Ъ Ы Ь Э Ю Я а б в г д е ё ж з и й к л м н о п р с т у ф х ц ч ш щ ъ ы ь э ю я Ґ ґ Є є І і Ї ї Є є]=],
  ["8"] = [=[ā á ǎ à ē é ě è ī í ǐ ì ō ó ǒ ò ū ú ǔ ù ǖ ǘ ǚ ǜ ü ê ㄅ ㄆ ㄇ ㄈ ㄉ ㄊ ㄋ ㄌ ㄍ ㄎ ㄏ ㄐ ㄑ ㄒ ㄓ ㄔ ㄕ ㄖ ㄗ ㄘ ㄙ ㄚ ㄛ ㄜ ㄝ ㄞ ㄟ ㄠ ㄡ ㄢ ㄣ ㄤ ㄥ ㄦ ㄧ ㄨ ㄩ ˉ ˊ ˇ ˋ ˙]=],
  ["9"] = [=[─ ━ │ ┃ ┄ ┅ ┆ ┇ ┈ ┉ ┊ ┋ ┌ ┍ ┎ ┏ ┐ ┑ ┒ ┓ └ ┕ ┖ ┗ ┘ ┙ ┚ ┛ ├ ┝ ┞ ┟ ┠ ┡ ┢ ┣ ┤ ┥ ┦ ┧ ┨ ┩ ┪ ┫ ┬ ┭ ┮ ┯ ┰ ┱ ┲ ┳ ┴ ┵ ┶ ┷ ┸ ┹ ┺ ┻ ┼ ┽ ┾ ┿ ╀ ╁ ╂ ╃ ╄ ╅ ╆ ╇ ╈ ╉ ╊ ╋ ═ ║ ╔ ╗ ╚ ╝ ╠ ╣ ╦ ╩ ╬ ▁ ▂ ▃ ▄ ▅ ▆ ▇ █ ▀ ▌ ▐ ░ ▒ ▓ ■ □ ▲ ▼ ◄ ► ◆ ◇ ● ○ ★ ☆]=],
  -- v0：图形符号（v 菜单第 10 项，键盘 0 键）
  ["0"] = [=[★ ☆ ♥ ♡ ❤ ❥ ♪ ♫ ♬ ♭ ♯ ☀ ☁ ☂ ☃ ☄ ☾ ☽ ☺ ☻ ☹ ☯ ☮ ✈ ✉ ✌ ✍ ✎ ✏ ✒ ✓ ✔ ✕ ✖ ✗ ✘ ☑ ☒ ☐ ☕ ⚡ ⛄ ⚓ ⚔ ⚖ ⚙ ⚠ ♠ ♣ ♦ ♤ ♧ ♢ ✂ ✁ ✃ ✄ ✆ ✇ ✐ ✑ ✦ ✧ ✩ ✪ ✫ ✬ ✭ ✮ ✯ ✰ ❀ ✿ ❁ ❃ ❄ ❅ ❆ ❇ ❈ ❉ ❊ ❋]=],
}

local V_SYMBOL_LABEL = {
  ["0"] = "图形符号",
  ["1"] = "标点", ["2"] = "序号", ["3"] = "数学单位", ["4"] = "平假名",
  ["5"] = "片假名", ["6"] = "希腊拉丁", ["7"] = "俄文", ["8"] = "拼音注音", ["9"] = "制表符",
}

local function v_yield_symbols(yield, seg, which)
  local s = V_SYMBOLS[which]
  if not s then return end
  local tag = "V模式·" .. (V_SYMBOL_LABEL[which] or "符号")
  local seen = {}
  for sym in s:gmatch("%S+") do
    if not seen[sym] then
      seen[sym] = true
      yield(Candidate("v_mode", seg.start, seg._end, sym, tag))
    end
  end
end

-- 单敲 v 时的功能菜单：键盘 1~9、0 共 10 项，对应 v1~v9 与 v0
local V_MENU = {
  { "1", "标点符号", "，。、；：？！…—·「」《》" },
  { "2", "数字序号", "①②③ ⑴⑵⑶ Ⅰ Ⅱ Ⅲ ⒈⒉⒊" },
  { "3", "数学单位", "+ − × ÷ √ ∞ ∠ ℃ ￥ ± ≤ ≥" },
  { "4", "日文平假名", "あいうえお かきくけこ っゃゅょ" },
  { "5", "日文片假名", "アイウエオ カキクケコ ッャュョ" },
  { "6", "希腊拉丁字母", "ΑΒΓΔ αβγδ ÀÁÂÃ ÄÅÆÇ" },
  { "7", "俄文字母", "АБВГД абвгд Ёё" },
  { "8", "拼音注音", "ā á ǎ à ī í ǐ ì ㄅㄆㄇㄈ" },
  { "9", "制表符框图", "─ │ ┌ ┐ └ ┘ ═ ║ ■ □ ▲ ▼ ◆" },
  { "0", "图形符号", "★ ☆ ♥ ♡ ♪ ♫ ☀ ☁ ✔ ⚡ ⛄" },
}

local function v_yield_menu(yield, seg)
  -- 第 1 页：1~9、0 十类符号入口（每项带示例注释）
  for _, it in ipairs(V_MENU) do
    yield(Candidate("v_mode", seg.start, seg._end, it[2], it[3]))
  end
  -- 第 2 页：快捷功能（Page_Down / = / . 翻到下一页，Page_Up / - / , 回上一页）
  yield(Candidate("v_mode", seg.start, seg._end, "打开控制台", "打开小狼毫控制台（设置/说明/维护）"))
  yield(Candidate("v_mode", seg.start, seg._end, "方案选择", "按 2 打开输入方案选单（原 F4）"))
  for i = 1, 8 do
    -- uniquifier 会过滤同文候选：末尾加零宽空格让 8 个「待用」各自占位，显示仍是「待用」
    yield(Candidate("v_mode", seg.start, seg._end,
      "待用" .. string.rep("\u{200B}", i), "预留快捷功能"))
  end
end

-- 打开小狼毫控制台
-- 【重要】绝不能在输入法线程（WeaselServer）里调用 os.execute / io.popen：
--   2026-12-26 实测 os.execute 在 WeaselServer 的 Lua 环境中会无限阻塞，
--   把输入法服务卡死，所有调用输入法的程序都会跟着无响应（表现为整机死机）。
-- 现在改为「触发文件」：这里只写一个空标记文件（纯文件 IO，毫秒级返回），
--   由常驻后台的 AutoHotkey 脚本（控制台\小狼毫齿轮.ahk，WatchVConsole 定时器）
--   检测到后删除标记并启动控制台。
local V_OPEN_LAST = 0

local function v_open_console(ctx)
  local now = os.time()
  -- 2 秒内只允许触发一次，避免按键重复反复写文件
  if now - V_OPEN_LAST >= 2 then
    V_OPEN_LAST = now
    pcall(function()
      -- 先写临时文件再改名，保证 AHK 看到触发文件时内容/时间戳已完整落盘，避免读取竞态
      -- 2026-12-27：改写到 词库/state 子目录。删除/改名/新建文件会改变所在目录的
      -- 修改时间，若直接落在词库根目录，小狼毫下次启动会误判「有改动」而重新部署。
      local dir = get_user_dir() .. "/state"
      local tmp = dir .. "/v_open_console.trigger.tmp"
      local dst = dir .. "/v_open_console.trigger"
      local f = io.open(tmp, "w")
      if f then
        f:write(tostring(now))
        f:close()
        os.remove(dst)
        if not os.rename(tmp, dst) then os.remove(tmp) end
      end
    end)
  end
  if ctx then pcall(function() ctx:clear() end) end
end

-- 打开原生方案选单：清空当前输入后，向引擎注入 Control+grave（grave=0x60，Ctrl 修饰位=4）
local V_SWITCHER_LAST = 0
local function v_open_switcher(ctx, env)
  if ctx then pcall(function() ctx:clear() end) end
  local now = os.time()
  if now - V_SWITCHER_LAST < 2 then return end
  V_SWITCHER_LAST = now
  if env and env.engine then
    local ok = pcall(function() env.engine:process_key(0x60, 4) end)
    if not ok then pcall(function() env.engine:process_key(0x60, 0x0001) end) end
  end
end

-- 日期候选（v2012.1.1 / v2024-8-23 / v2012/1/1 / v20261226）
local function v_date_candidates(yield, seg, body)
  local y, m, d = body:match("^(%d+)[%.%-/](%d+)[%.%-/](%d+)$")
  if not y then
    y, m, d = body:match("^(%d%d%d%d)(%d%d)(%d%d)$")
  end
  if not y then return false end
  local yy, mm, dd = tonumber(y), tonumber(m), tonumber(d)
  if not yy or not mm or not dd or yy < 1 or yy > 9999 or mm < 1 or mm > 12 or dd < 1 or dd > 31 then
    return false
  end
  local t = os.time({ year = yy, month = mm, day = dd, hour = 12, min = 0, sec = 0 })
  local chk = os.date("*t", t)
  if not chk or chk.year ~= yy or chk.month ~= mm or chk.day ~= dd then return false end

  yield(Candidate("v_mode", seg.start, seg._end,
    string.format("%d年%d月%d日", yy, mm, dd), "V模式·日期"))
  yield(Candidate("v_mode", seg.start, seg._end,
    cn_year(yy, 4) .. "年" .. cn_num(mm) .. "月" .. cn_num(dd) .. "日", "V模式·日期"))
  yield(Candidate("v_mode", seg.start, seg._end,
    string.format("%04d-%02d-%02d", yy, mm, dd), "V模式·日期"))
  yield(Candidate("v_mode", seg.start, seg._end,
    string.format("%04d/%02d/%02d", yy, mm, dd), "V模式·日期"))
  yield(Candidate("v_mode", seg.start, seg._end,
    string.format("%04d.%02d.%02d", yy, mm, dd), "V模式·日期"))
  yield(Candidate("v_mode", seg.start, seg._end,
    V_MONTH_EN[mm] .. " " .. dd .. ", " .. yy, "V模式·日期"))
  yield(Candidate("v_mode", seg.start, seg._end,
    "星期" .. WEEKDAY_CN[chk.wday], "V模式·日期"))

  local today = os.time({ year = os.date("%Y"), month = os.date("%m"),
                          day = os.date("%d"), hour = 12, min = 0, sec = 0 })
  local diff = math.floor((t - today) / 86400)
  if diff == 0 then
    yield(Candidate("v_mode", seg.start, seg._end, "今天", "V模式·日期"))
  elseif diff < 0 then
    yield(Candidate("v_mode", seg.start, seg._end, "距今 " .. (-diff) .. " 天", "V模式·日期"))
  else
    yield(Candidate("v_mode", seg.start, seg._end, diff .. " 天后", "V模式·日期"))
  end
  return true
end

local function v_yield_number(yield, seg, body)
  local neg = body:sub(1, 1) == "-"
  local num = neg and body:sub(2) or body
  local dot = num:find("%.")

  -- 小数：财务大写金额优先
  if dot then
    local m_s = v_money(body, true)
    local m_l = v_money(body, false)
    local rd = v_cn_decimal(body)
    if m_s then yield(Candidate("v_mode", seg.start, seg._end, m_s, "V模式·金额")) end
    if m_l then yield(Candidate("v_mode", seg.start, seg._end, m_l, "V模式·金额")) end
    if rd then yield(Candidate("v_mode", seg.start, seg._end, rd, "V模式·金额")) end
    return
  end

  -- 8 位纯数字且是合法日期：附加日期候选
  if #num == 8 and num:sub(1, 2) == "20" then
    v_date_candidates(yield, seg, num)
  end

  local n = tonumber(body)
  if not n then return end
  yield(Candidate("v_mode", seg.start, seg._end, v_cn_int(n, false), "V模式·数字"))
  yield(Candidate("v_mode", seg.start, seg._end, v_cn_int(n, true), "V模式·数字"))
  yield(Candidate("v_mode", seg.start, seg._end, v_cn_digits(num, false), "V模式·数字"))
  yield(Candidate("v_mode", seg.start, seg._end, v_cn_digits(num, true), "V模式·数字"))
  if not neg then
    local r = v_roman(n)
    if r then yield(Candidate("v_mode", seg.start, seg._end, r, "V模式·罗马数字")) end
  end
end

local function v_yield_calc(yield, seg, body)
  local val = v_calc(body)
  if not val then return end
  -- 三角/对数等浮点误差接近整数时归整
  local nearest = math.floor(val + 0.5)
  if math.abs(val - nearest) < 1e-9 then val = nearest end
  local r = v_fmt(val)
  if not r then return end
  yield(Candidate("v_mode", seg.start, seg._end, r, "V模式·计算"))
  yield(Candidate("v_mode", seg.start, seg._end, body .. "=" .. r, "V模式·计算"))
  if val == math.floor(val) and val >= 0 and val <= 999999999999 then
    yield(Candidate("v_mode", seg.start, seg._end, v_cn_int(val, false), "V模式·计算"))
    yield(Candidate("v_mode", seg.start, seg._end, v_cn_int(val, true), "V模式·计算"))
  else
    local money = v_money(r, true)
    if money then yield(Candidate("v_mode", seg.start, seg._end, money, "V模式·计算")) end
  end
end

function v_mode(input, seg)
  if seg and seg.tag and seg.tag ~= "v_mode" then return end
  if type(input) ~= "string" or input:sub(1, 1) ~= "v" then return end
  local body = input:sub(2)
  -- 只输入 v：弹出 1~9、0 十个按键的功能注释菜单
  if body == "" then
    v_yield_menu(yield, seg)
    return
  end

  -- v1 ~ v9 与 v0：十类符号入口
  if body:match("^[0-9]$") then
    v_yield_symbols(yield, seg, body)
    return
  end
  -- 日期格式优先于算式（v2012.1.1 / v2012-1-1 / v2012/1/1 / v20261226）
  if v_date_candidates(yield, seg, body) then return end
  -- 纯数字 / 小数金额
  if body:match("^%-?%d+%.%d+$") or body:match("^%-?%d+$") then
    v_yield_number(yield, seg, body)
    return
  end
  -- 算式与函数
  v_yield_calc(yield, seg, body)
end

-- 按键接管：V 模式下数字键要继续输入而不是选候选，运算符要进入输入串。
-- 须排在 processors 中 selector、speller、punctuator 之前。
local V_REPR = {
  ["0"] = "0", ["1"] = "1", ["2"] = "2", ["3"] = "3", ["4"] = "4",
  ["5"] = "5", ["6"] = "6", ["7"] = "7", ["8"] = "8", ["9"] = "9",
  ["period"] = ".", ["comma"] = ",", ["plus"] = "+", ["minus"] = "-",
  ["asterisk"] = "*", ["slash"] = "/", ["asciicircum"] = "^",
  ["parenleft"] = "(", ["parenright"] = ")", ["percent"] = "%",
  ["equal"] = "=", ["underscore"] = "_",
  -- 兼容以 Shift+ 形式上报的符号键（US 键盘布局）
  ["Shift+9"] = "(", ["Shift+0"] = ")", ["Shift+8"] = "*",
  ["Shift+equal"] = "+", ["Shift+6"] = "^", ["Shift+5"] = "%",
  ["Shift+minus"] = "_",
  -- 兼容直接返回字符的键名
  ["("] = "(", [")"] = ")", ["*"] = "*", ["+"] = "+", ["^"] = "^",
  ["."] = ".", [","] = ",", ["-"] = "-", ["/"] = "/", ["%"] = "%", ["="] = "=",
}
for c = string.byte("a"), string.byte("z") do
  V_REPR[string.char(c)] = string.char(c)
end
for c = string.byte("A"), string.byte("Z") do
  V_REPR[string.char(c)] = string.char(c):lower()
end

local function v_is_active(inp)
  return inp == "v"
      or inp:match("^v[0-9.%+*/^(]") ~= nil
      or inp:match("^v[a-zA-Z_]") ~= nil
end

-- librime 按键结果：kRejected=0 / kAccepted=1 / kNoop=2（返回 2 才放行给后续处理器）
function v_mode_processor(key, env)
  local ctx = env and env.engine and env.engine.context
  if not ctx then return 2 end
  local inp = ctx.input or ""
  if not v_is_active(inp) then return 2 end
  -- librime 修饰位：Shift=1, CapsLock=2, Ctrl=4, Alt=8, Meta=64, Release=256
  -- 只接管普通键与 Shift 组合键，其余组合键交还系统
  if (tonumber(key.modifier) or 0) >= 4 then return 2 end
  local repr = key:repr()
  -- 单敲 v 弹出功能菜单时：分页键交还原生 key_binder / pager；
  -- 回车直接上屏字母 v（修复按 v 再回车被吞、无法输入字母 v 的问题）；
  -- 第 2 页按 1 打开控制台、按 2 打开方案选单；空格不提交菜单说明文字。
  if inp == "v" then
    if repr == "Return" or repr == "KP_Enter" then
      env.engine:commit_text("v")
      ctx:clear()
      return 1
    end
    local sel = nil
    pcall(function() sel = ctx:get_selected_candidate() end)
    local ctext = (sel and sel.text) or ""
    local on_page2 = (ctext == "打开控制台") or (ctext == "方案选择") or (ctext:sub(1, 6) == "待用")
    if repr == "Prior" or repr == "Next" or repr == "Page_Up" or repr == "Page_Down"
        or repr == "equal" or repr == "minus" or repr == "period"
        or (repr == "comma" and on_page2) then
      return 2
    end
    if repr == "comma" then return 1 end
    if on_page2 then
      if repr == "1" then
        v_open_console(ctx)
        return 1
      end
      if repr == "2" then
        v_open_switcher(ctx, env)
        return 1
      end
      if ctext == "打开控制台" and repr == "space" then
        v_open_console(ctx)
        return 1
      end
      if ctext == "方案选择" and repr == "space" then
        v_open_switcher(ctx, env)
        return 1
      end
      if V_REPR[repr] or repr == "space" then
        return 1
      end
    elseif repr == "space" then
      return 1
    end
  end
  local ch = V_REPR[repr]
  if not ch and repr:match("^Shift%+") then
    ch = V_REPR[repr:sub(7)]
  end
  -- Shift+数字在某些接口下只报数字本身，按 US 键盘补回符号
  if not ch and key:shift() then
    local sd = { ["8"] = "*", ["9"] = "(", ["0"] = ")", ["6"] = "^", ["5"] = "%" }
    ch = sd[repr]
  end
  if not ch then return 2 end
  if pcall(function() ctx:push_input(ch) end) then return 1 end
  return 2
end

-- ============================================================
-- 五、候选排序：最近选词 > 动态/自定义短语 > 纠错单字 > 其他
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
  -- 2026-12-27：直接覆盖写已存在的文件（不再先写 .tmp 再删除/改名）。
  -- 新建/删除/改名文件会改变词库根目录的修改时间，小狼毫下次启动会误判
  -- 为「文件有改动」而重新部署（每次开机自动部署的根因）。
  local f = io.open(path, "w")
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
      -- 搜狗「网址邮箱词库」：完整上屏的网址/邮箱自动记住，供前缀补全
      if text and text ~= "" then
        pcall(function()
          local s = text:match("^%s*(.-)%s*$")
          if is_url_or_email(s) or is_learnable(s) then add_url_email_user(s) end
        end)
      end
      local inp = last_raw
      if not inp or inp == "" then
        pcall(function() inp = target.input end)
      end
      -- V 模式（单敲 v 的菜单、v1~v0 符号表）的顺序是固定界面，不参与选词记忆：
      -- 否则记下「v → 打开控制台」后，会把第 1 项顶到最前、把原第 1 项挤到第 2 页。
      if text and text ~= "" and inp and inp ~= "" and inp ~= text
          and inp:match("^[a-z]+$") and not v_is_active(inp) then
        -- 网址/邮箱候选不写入 last_pick.txt（§5.2 第 4 条：避免顶乱普通拼音候选）
        if url_email_map == nil then url_email_map = load_url_email_map() end
        local is_url_cand = false
        for _, item in ipairs(url_email_map[inp] or {}) do
          if item.text == text then is_url_cand = true; break end
        end
        if not is_url_cand then
          load_last_pick()
          if last_pick[inp] ~= text then
            last_pick[inp] = text
            save_last_pick()
          end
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

-- ============================================================
-- 五·补、右键删词（搜狗风格）：候选屏蔽表 + 用户词典原生删词
-- 交互链：weasel.custom.yaml 开 "style/hover_type": hilite（悬停自动高亮）
--   → myhotkey.ahk 在 WeaselPanel 候选窗上拦右键，发 Ctrl+Alt+Shift+F12
--   → delete_candidate_processor：
--       · 本项目文本文件生成的候选（「我的词」/「网址邮箱」/「短语」）→ 从源文件删行
--       · 其余候选 → 交还 key_binder 转成 Shift+Delete，由 Rime 原生删用户词典词条
--   → 两者都记入 blocked_candidates.txt，promote_dynamic 即时过滤（含码表原有词）
-- 屏蔽表每行「输入码<Tab>候选文本」，只在该输入码下屏蔽，避免误伤别处同形词。
-- ============================================================
local BLOCKED_FILE = "blocked_candidates.txt"

local function load_blocked()
  local t = {}
  local f = io.open(get_user_dir() .. "/" .. BLOCKED_FILE, "r")
  if not f then return t end
  for line in f:lines() do
    local s = line:gsub("\r$", ""):gsub("^%s*(.-)%s*$", "%1")
    if s ~= "" and s:sub(1, 1) ~= "#" and s:sub(1, 1) ~= ";" then
      local code, text = s:match("^([^\t]+)\t(.+)$")
      if code and text then t[code .. "\t" .. text] = true end
    end
  end
  f:close()
  return t
end

local function add_blocked(code, text)
  local k = code .. "\t" .. text
  if load_blocked()[k] then return false end
  local f = io.open(get_user_dir() .. "/" .. BLOCKED_FILE, "a")
  if not f then return false end
  f:write(k, "\n")
  f:close()
  return true
end

local function remove_line(path, pred)
  local f = io.open(path, "r")
  if not f then return false end
  local lines, changed = {}, false
  for line in f:lines() do
    local s = line:gsub("\r$", ""):gsub("^%s*(.-)%s*$", "%1")
    if s ~= "" and s:sub(1, 1) ~= "#" and s:sub(1, 1) ~= ";" and pred(s) then
      changed = true
    else
      table.insert(lines, line)
    end
  end
  f:close()
  if not changed then return false end
  local g = io.open(path, "w")
  if not g then return false end
  for _, l in ipairs(lines) do g:write(l, "\n") end
  g:close()
  return true
end

function delete_candidate_processor(key, env)
  local ctx = env and env.engine and env.engine.context
  if not ctx then return 2 end
  local repr = key:repr() or ""
  local mod = tonumber(key.modifier) or 0
  -- 单键 F12（AHK 在 RButton Up 后发送）或旧三修饰组合键都接受；
  -- 组合键的 key:repr() 是 Shift+Control+Alt+F12，不能只比 "F12"。
  if not repr:find("F12", 1, true) then return 2 end
  if mod ~= 0 and mod ~= 13 then return 2 end
  local raw = ctx.input or ""
  if raw == "" then return 2 end
  local sel = nil
  pcall(function() sel = ctx:get_selected_candidate() end)
  if not sel then return 2 end
  local text = sel.text or ""
  if text == "" then return 2 end
  local typ, cm = "", ""
  pcall(function() typ = sel.type or ""; cm = sel.comment or "" end)
  local handled = false
  if typ == "auto_url_email_user" and (cm == "我的词" or cm == "网址邮箱") then
    handled = remove_line(get_user_dir() .. "/url_email_user.txt",
                          function(s) return s == text end)
    url_email_user = nil
  elseif typ == "sogou_phrase" then
    handled = remove_line(get_user_dir() .. "/sogou_phrase.txt", function(s)
      local rest = s:match("^[^,=]+,%s*%d+%s*=(.*)$")
      if not rest then return false end
      rest = rest:gsub("^%s*", ""):gsub("^#%s*", "")
      return rest == text
    end)
    phrase_map = nil
  end
  add_blocked(raw, text)
  -- 诊断留痕：记录本次真正处理的输入码/候选/注释，便于无界面核对右键命中了哪条词。
  -- 注意 filter 阶段 get_selected_candidate() 为 nil，只有 processor 阶段可靠，
  -- 故此前设想的「filter 落盘 + AHK 读文件兜底」不可靠，已废弃。
  -- 屏蔽表只负责「过滤显示」；删源文件一律由本 processor 按键时完成，
  -- 避免旧屏蔽项在重新写入学习库时把新词误删。
  pcall(function()
    local f = io.open(get_user_dir() .. "/state/highlighted.txt", "w")
    if f then f:write(raw, "\t", text, "\t", cm, "\n"); f:close() end
  end)
  if handled then
    -- 不在 processor 回调里 ctx:clear()：实测会破坏 librime 内部 composition 状态导致崩溃。
    -- 屏蔽表已即时落盘，promote_dynamic 每次翻译重读，下一次翻译即不再出现该词。
    return 1
  end
  -- 用户词典 / 码表 / 静态补全：交还 key_binder（Control+Alt+Shift+F12 → Shift+Delete），
  -- 由 Rime 原生删词；屏蔽表保证即使码表原有词也不再显示。
  return 2
end

local function is_dynamic(cand)
  local c = cand.comment or ""
  -- 「网址邮箱」/「我的词」= 自动学习词库 / 编码映射：亲自输入过或主动配过的完整串，
  -- 提到候选最前，使"敲前几个字母 + 空格"就能上屏。静态词库「网址补全」不参与置顶，
  -- 避免 bai/git 这类恰好也是词库前缀的拼音被网址抢位。
  return c == "日期" or c == "时间" or c == "星期" or c == "短语" or c == "网址邮箱" or c == "我的词"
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
  -- 右键删词屏蔽表：文件小，每次翻译重读，删词后即时生效（含控制台清空后）
  local blocked = load_blocked()

  -- 上一次为这个输入选中的候选文字（若有），本次强制排第 1
  -- V 模式菜单/符号表顺序固定，不受选词记忆影响
  local picked_text = nil
  if raw ~= "" and not v_is_active(raw) then
    load_last_pick()
    picked_text = last_pick[raw]
  end
  local picked_cand = nil

  local function keep(cand)
    if seen[cand.text] then return false end
    if blocked[raw .. "\t" .. cand.text] then return false end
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
  -- 1) 用户亲自上屏学会的串（「我的词」/「网址邮箱」）优先于普通选词记忆。
  --    否则 last_pick 里的 loo→咯哦 会把中文候选钉在第 1，学会的 loomy 永远排第 2；
  --    再按空格上屏又强化一次记忆，形成自锁循环。这是规则层修复，对所有学会的串一并生效。
  --    picked_cand 本身是动态候选（用户选过的日期/自定义串）时保持原第 1 语义。
  if picked_cand and not is_dynamic(picked_cand) then
    for _, cand in ipairs(top) do
      local cm = cand.comment or ""
      if (cm == "我的词" or cm == "网址邮箱") and keep(cand) then yield(cand) end
    end
  end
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

-- ============================================================
-- 六、CapsLock 大写模式 + Shift 切换中英（搜狗风格）
--     原生 ascii_composer 的 CapsLock 分支在大写模式下会吞掉所有按键，
--     使 Shift 单击无法切换中英。这里把 Caps_Lock 设为 noop 禁用该分支，
--     由本处理器接管 CapsLock 开/关时的中英切换，并在「大写模式 + 中文态」
--     时把物理大写字母归一成小写拼音；ascii_composer 自带的 Shift 单击
--     切换在大写模式下依然有效。
--     配置：default.custom.yaml 的 ascii_composer/switch_key/Caps_Lock: noop
--           luna_pinyin_simp.custom.yaml 的 engine/processors 首位
-- ============================================================

local CAPS_PREV_ASCII = nil   -- 打开大写模式前的中/英状态，关闭时恢复
local CAPS_IS_ON = false      -- 物理 CapsLock 状态（Weasel 按键掩码推出）

local function v_bit(mod, bit)
  return math.floor(mod / bit) % 2 == 1
end

function caps_shift_helper(key, env)
  local ctx = env and env.engine and env.engine.context
  if not ctx then return 2 end
  local mod = tonumber(key.modifier) or 0
  local kc = tonumber(key.keycode) or -1
  local RELEASE = 1073741824        -- 1 << 30
  local SHIFT, LOCK = 1, 2
  local CTRL, ALT, META, SUPER = 4, 8, 64, 67108864
  local release = v_bit(mod, RELEASE)
  local caps = v_bit(mod, LOCK)

  -- 1) CapsLock 键按下：接管中/英切换
  --    Weasel 在按下 CapsLock 时 LOCK 位是「按后状态再取反」，LOCK=0 即本次为打开
  if kc == 0xffe5 and not release then
    local turning_on = not caps
    if turning_on then
      if CAPS_PREV_ASCII == nil then
        CAPS_PREV_ASCII = ctx:get_option("ascii_mode") and true or false
      end
      CAPS_IS_ON = true
      ctx:set_option("ascii_mode", true)
    else
      CAPS_IS_ON = false
      local prev = CAPS_PREV_ASCII
      CAPS_PREV_ASCII = nil
      ctx:set_option("ascii_mode", prev ~= nil and prev or false)
    end
    return 2
  end

  if release then return 2 end
  if v_bit(mod, CTRL) or v_bit(mod, ALT) or v_bit(mod, META) or v_bit(mod, SUPER) then
    return 2
  end

  -- 2) 会话开始时大写锁定已打开（没收到 CapsLock 事件）：首个带 LOCK 的键补做切换
  if caps and not CAPS_IS_ON then
    CAPS_IS_ON = true
    CAPS_PREV_ASCII = ctx:get_option("ascii_mode") and true or false
    ctx:set_option("ascii_mode", true)
    return 2
  end

  -- 3) 大写模式 + 中文态（已用 Shift 切回中文）：物理大写字母按小写拼音处理
  if caps and CAPS_IS_ON then
    local ascii = ctx:get_option("ascii_mode") and true or false
    if not ascii then
      local is_upper = kc >= 65 and kc <= 90
      local is_lower = kc >= 97 and kc <= 122
      if is_upper and not v_bit(mod, SHIFT) then
        if pcall(function() ctx:push_input(string.char(kc + 32)) end) then
          return 1
        end
      elseif is_lower and v_bit(mod, SHIFT) then
        -- 大写模式下按住 Shift 打字母：保持系统原样上屏，不进入拼音
        return 0
      end
    end
  end
  return 2
end

-- ============================================================
-- 六、搜狗「网址输入模式」补齐：非 www. 开头的裸域名（abc.abc）
--     librime 内建 recognizer/patterns/url 已覆盖 www. / http: / ftp: / mailto: / file:
--     与 @ 邮箱，但半角句点会被 punctuator 抢成中文句号「。」，导致 abc.abc 被打断。
--     这里在「2 位以上纯小写字母前缀 + .」时转入临时英文态，把「前缀.」放回
--     composition，后续字母继续以英文串输入，空格/回车整串上屏。
--     对齐搜狗帮助：输入非 www. 开头的网址可直接输入 abc.abc（前缀不含数字）。
-- ============================================================
local URL_MODE_ON = false

function url_email_mode_processor(key, env)
  local ctx = env and env.engine and env.engine.context
  if not ctx then return 2 end
  -- 保证 commit_notifier 在会话早期连上（ascii 模式无候选时 filter 不会被调用）
  pcall(function() connect_commit(env.engine, ctx) end)
  -- 搜狗「网址邮箱词库」自动学习：英文态下按空格/回车提交完整网址或邮箱时直接记住。
  -- 不能只靠 commit_notifier —— ascii 态无候选时该回调不触发（librime-lua 的 ctx 代理
  -- 每次都是新对象，filter 不调用时 notifier 可能随代理一起被回收），实测已证实。
  local rep = key:repr()
  if (rep == "space" or rep == "Return" or rep == "KP_Enter")
      and (tonumber(key.modifier) or 0) < 4 then
    local cur = ctx.input or ""
    -- 网址/邮箱（>=6 位）与通用自定义串（>=4 位）都记入学习库。
    -- 中文态空格是「选候选上屏」，不宜据拼音串学习；回车 / 英文态才学通用串。
    local learn = false
    if #cur >= 6 and is_url_or_email(cur) then
      learn = true
    elseif #cur >= 4 and is_learnable(cur) then
      local ascii = false
      pcall(function() ascii = ctx:get_option("ascii_mode") end)
      if rep ~= "space" or ascii then learn = true end
    end
    if learn then pcall(function() add_url_email_user(cur) end) end
  end
  -- 英文串上屏/清空后恢复中文态（只恢复本处理器自己开启的临时态）
  if URL_MODE_ON and (ctx.input or "") == "" then
    URL_MODE_ON = false
    pcall(function() ctx:set_option("ascii_mode", false) end)
    return 2
  end
  if (tonumber(key.modifier) or 0) >= 4 then return 2 end
  if rep ~= "period" and rep ~= "." then return 2 end
  local inp = ctx.input or ""
  if #inp < 2 or not inp:match("^[a-z][a-z0-9-]*$") then return 2 end
  -- 只在这串确实是词库里某条网址的前缀时才转英文态：
  -- 否则打拼音 nihao 再按 . 会被误当网址，中文句号就出不来了。
  if url_email_static == nil then url_email_static = load_url_email_static() end
  url_email_user = load_url_email_user()
  -- 除「整条网址的前缀」外，也认「域名片段」的前缀：学会 lirenyi@outlook.com 后，
  -- 输入 outlook. 同样应转英文态；www.baidu.com 也允许直接敲 baidu.com。
  local function domain_of(text)
    local s = text:match("^%a[%w+.-]*://(.-)$") or text:match("^www%.(.-)$")
      or text:match("^[^@]+@(.-)$") or text
    return (s:gsub("/.*$", "")):lower()
  end
  local looks_url = false
  for _, src in ipairs({ url_email_static, url_email_user }) do
    for _, text in ipairs(src) do
      if is_url_or_email(text) then
        local d = domain_of(text)
        if text:sub(1, #inp):lower() == inp or d:sub(1, #inp) == inp then looks_url = true; break end
      end
    end
    if looks_url then break end
  end
  if not looks_url then return 2 end
  local ok = pcall(function()
    ctx:clear()
    ctx:set_option("ascii_mode", true)
    ctx:push_input(inp .. ".")
  end)
  if ok then
    URL_MODE_ON = true
    return 1
  end
  return 2
end

return {
  date_time = date_time,
  sogou_phrase = sogou_phrase,
  auto_url_email = auto_url_email,
  auto_url_email_processor = auto_url_email_processor,
  url_email_mode_processor = url_email_mode_processor,
  v_mode = v_mode,
  v_mode_processor = v_mode_processor,
  caps_shift_helper = caps_shift_helper,
  promote_dynamic = promote_dynamic,
  delete_candidate_processor = delete_candidate_processor,
}
