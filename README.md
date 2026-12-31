# 小狼毫-搜狗版 v1.0.9（Weasel · 搜狗风格改版）

把 [小狼毫（Weasel）0.18.0.2 / Rime 1.19.0](https://github.com/rime/weasel) 调校成接近搜狗拼音使用习惯的一整套配置、词库、Lua 脚本与图形控制台，可直接使用或作为换机恢复包。

> **内核版本说明**：随包安装器为上游 2026-12-24 的 nightly 构建 `weasel-0.18.0.2.3c7b5a5-installer.exe`（基于 Weasel 0.18.0 正式版，内置 librime 1.19.0，并修复了更新检查的 HTTPS 问题）。nightly 属测试通道，稳定性略低于正式版；若追求绝对稳定，可到上游 Release 页换回 0.18.0.0 正式安装器（安装目录相同，配置通用）。

> **换新电脑？** 解压发布包后双击 `一键安装配置.bat`，点「开始一键安装」，程序会自动装好小狼毫并完成全部配置（控制台与齿轮按钮所需的 Python、AutoHotkey 已随包自带，无需另装）。

> 仓库名 `weasel-sogou` 为英文标识（GitHub 仓库名不支持中文），项目中文名即 **小狼毫-搜狗版**。

---

## 特性一览

### 一、输入手感（对齐搜狗）
- **竖排候选**：候选词自上而下排列，候选窗顶部单独一行显示当前拼音与翻页箭头，深灰底色、橙色高亮、微软雅黑 15 号。
- **单字母也能出字**：修复原版单字母输入带不出高频字的问题（`d` 等首字母直接出常用字）。
- **首字母简拼 + 搜狗模糊音**：8 组模糊音（`z/zh`、`c/ch`、`s/sh`、`l/n`、`f/h`、`r/l`、`an/ang`、`en/eng`、`in/ing`、`ian/iang`、`uan/uang` 按需开关）。
- **搜狗 5 项拼音纠错**：常见手误（如 `gn/ng`、`mg` 等派生写法）自动给出正确候选并置顶提示。
- **每页 10 个候选**（`1`~`9`、`0` 选词），`Shift` 切中英文（**CapsLock 大写模式下同样有效**）、`Shift+空格` 全半角、`Ctrl+.` 中英标点。
- **搜狗中文标点一键直上**（12-30 调整）：`,`→`，`、`.`→`。`、`/`→`、`、`\`→`、`、`[`→`「`、`]`→`」`，空态与拼音输入中均直接上屏，不再弹候选窗；移除 `.` 翻下一页与 `,` 翻上一页的默认抢占，候选翻页用 `PageUp`/`PageDown`、`-`/`=`。完整 `punctuator` 表保留其余默认标点与 `symbols` 符号导航。

### 二、词库与符号
- **搜狗用户词库迁移**：`sogou_user.dict.yaml` 收录从搜狗个人词库导出的约 9.6 万条词，带词频权重。
- **搜狗风格符号候选**：`sogou_symbols.dict.yaml` 内置 64 条符号候选（`↑↓←→`、`×÷√π`、`℃ ￥`、`①②③` 等），输入编码即可上屏。
- **用户学习**：保留 `luna_pinyin.userdb` 学习记录，"最近选过的词下次排第 1"由下面的选词记忆保证。

### 三、两种自定义短语（搜狗式）
| 文件 | 风格 | 写法 | 说明 |
|---|---|---|---|
| `custom_phrase.txt` | 固定短语（Rime 原生） | `短语<Tab>编码<Tab>权重` | 行首 `#` 为注释；权重越大越靠前 |
| `sogou_phrase.txt` | 搜狗 PhraseEdit 风格 | `编码,排序=内容` 或 `编码,排序=#表达式` | 行首 `;` 或 `#` 注释；`#` 开头走动态函数 |
| `url_email.txt` | 网址 / 邮箱自动补全（纯字面量） | `编码,序号=文本` | 编码只用小写 `a~z`、首位禁 `#`；同一编码可挂多条 |
| `url_email_static.txt` | 网址邮箱词库（静态初始状态） | 一行一条完整网址 | 随包分发、换机即有内容；行首 `;` / `#` 注释，可自由增删 |
| `url_email_user.txt` | 网址邮箱 / 自定义串词库（自动学习） | 一行一条完整串 | 上屏过的网址/邮箱/自定义串自动记住，最多 500 条；可手动清空 |

内置 **25 个搜狗函数**：`$year` `$month` `$day_dd` `$fullhour` `$minute` `$second` `$week` `$lunar…` 等。已预置编码：`ss`（时间）、`zdydy`（示例）、`rq` / `jintian`（日期）、`sj` / `xianzai`（时间）、`xq` / `xingqi`（星期），以及 `mingtian` / `zuotian`。

### 四、搜狗 V 模式（v + 内容，中文态直接输入）
- **单敲 `v` 弹两页功能菜单**（每页 10 项，按键 `1`~`9`、`0`，每项为功能名 + 灰色注释）：**第 1 页**：`1` 标点符号、`2` 数字序号、`3` 数学单位、`4` 日文平假名、`5` 日文片假名、`6` 希腊拉丁字母、`7` 俄文字母、`8` 拼音注音、`9` 制表符框图、`0` 图形符号，再按对应数字键进入该类符号；**第 2 页**：`1` 打开小狼毫控制台、`2` 方案选择（呼出小狼毫方案菜单）、`3`~`0` 待用（预留快捷功能，按下不响应）。翻页键：`PageDown` / `=` 下一页，`PageUp` / `-` 上一页（`.` 与 `,` 已让位给中文句号/逗号）。菜单页空格/回车不提交说明文字；第 2 页高亮「打开控制台」时按空格/回车同样打开控制台；第 1 页回车可直接上屏 `v`。为同页显示 10 项，`menu/page_size` 由 9 调整为 10。
- **v + 整数**：中文小写/大写数字、逐位读法与罗马数字（≤3999）。`v123` → 一百二十三 / 壹佰贰拾叁 / 一二三 / 壹贰叁 / CXXIII；`v12` → 十二 / XII。
- **v + 小数**：财务大写金额优先，并附小写金额与中文读数。`v34.56` → 叁拾肆元伍角陆分、三十四元五角六分、三十四点五六。
- **v + 日期**：`v2012.1.1`、`v2024-8-23`、`v2012/1/1`、`v20261226` → `2012年1月1日`、`二〇一二年一月一日`、`2012-01-01`、`2012/01/01`、`2012.01.01`、`January 1, 2012`、`星期日`、距今天数。
- **v + 算式与函数**：支持 `+ - * / ^ mod(%)` 与括号，内置 `sqrt abs round floor ceil exp ln log sin cos tan arcsin arccos arctan sum avg var stdev min max`（三角函数按角度制，`log` 为以 10 为底、`ln` 为自然对数）。如 `v2*3+4` → 10、`v2^3` → 8、`vsqrt(4)` → 2、`vavg(1,2,3)` → 2、`v10mod3` → 1、`vsin(30)` → 0.5。
- **v0 ~ v9 十类符号**：`v1` 标点、`v2` 数字序号、`v3` 数学单位、`v4` 平假名、`v5` 片假名、`v6` 希腊/拉丁、`v7` 俄文、`v8` 拼音注音、`v9` 制表符、`v0` 图形符号（★ ♥ ♪ ☀ ✔ ⚡ ☂ ☕ ⚠ ♠♣♦）；输入后翻页选字符。
- **按键接管**：V 模式下数字键继续作为输入（不用于选候选），选候选用 ↑/↓ + 空格或鼠标；由 `rime.lua` 的 `v_mode`（候选生成，含单敲 v 两页菜单）与 `v_mode_processor`（按键接管、翻页交还原生 pager、第 2 页 1 打开控制台）实现，`luna_pinyin_simp.custom.yaml` 用 `recognizer/patterns/v_mode` 切出独立段、`lua_processor@v_mode_processor` 挂在 `ascii_composer` 之前（才能先截到字母/数字/翻页键），不修改输入法本体。控制台动作由 `rime.lua` 写触发文件 `用户目录\state\v_open_console.trigger`，常驻 `小狼毫齿轮.ahk` 每 250ms 检测并拉起 `pythonw server.py --open`；绝不在输入法线程调用 `os.execute` / `io.popen`（会卡死 WeaselServer）。触发文件路径须与齿轮脚本保持一致（已废弃 `open_console.bat`）。

### 五、网址 / 邮箱自动补全、网址邮箱词库与网址输入模式（12-30 新增）
- **形态一（多条候选）**：如 `bd` → `www.baidu.com` / `baidu.com`，按数字键 `1`~`6` 选完整串上屏。
- **形态二（唯一命中）**：如 `mailgmail` → `@gmail.com`，按空格 / 回车 / 小键盘回车直接上屏；多条命中时空格不会乱直上。
- **避让规则**：`v` 模式与 CapsLock 大写态均正确避让；候选 `quality=100` 保证第一页可见；`connect_commit` 拒绝把网址/邮箱候选写进 `last_pick.txt`。
- **编码映射词库**：`url_email.txt` 为纯字面量，每行 `编码,序号=文本`，编码仅小写 `a~z`、首位禁 `#`；已预置 33 个编码 / 55 条（20 家邮箱登录网址与可推导的 `@` 域后缀，不带 `https://`）。`custom_phrase.txt` 另附「十、邮箱界面高频英文」17 条。
- **网址邮箱词库（对齐搜狗「基础词库 → 网址邮箱词库」）**，两套合起来做**前缀补全**：输入 `www.b` 出 `www.baidu.com` / `www.bilibili.com`，`mail.q` 出 `mail.qq.com`，`git` 出 `github.com`，`out` 出两个 Outlook 网址。
  - `url_email_static.txt`：**静态初始状态**，随包分发、换机即有内容（约 38 条，来源为本包已有网址、用户《常用邮箱网址与英文原文清单》20 家官方网址、搜狗官方帮助《网址输入模式》示例），可自由增删。
  - `url_email_user.txt`：**自动学习**，完整上屏的网址/邮箱/自定义串自动记住（最多 500 条，静态库已有的不重复学），可手动清空。
- **网址输入模式（对齐搜狗帮助）**：librime 内建 recognizer 已覆盖 `www.` / `http:` / `ftp:` / `mailto:` / `file:` 与 `@` 邮箱；`url_email_mode_processor` 补齐「非 `www.` 开头的裸域名」——当输入串是词库中某条网址的前缀时，按 `.` 转临时英文态，可直接输入 `abc.example.com`。挂在 `engine/processors` 第一位（`ascii_composer` 会吞掉 ascii 态下的后续按键），且只在词库前缀命中时触发，因此 `nihao` 后按 `.` 仍正常出中文句号。
- **v1.0.4 按官方帮助补齐（12-30 22:35）**：`default.custom.yaml` 整条覆盖 `recognizer/patterns/url`，补上官方《网址输入模式》列举而内建缺失的 `telnet:` 前缀；`english/enable_user_dict: true` 对齐官方「用户词库按内容分中文/英文/网址邮箱三类」；控制台「词库与符号」页新增**一键恢复初始状态**（对齐官方「同时清空中文、英文和网址邮箱词库，都恢复到初始状态」）——同时清 `url_email_user.txt`、`last_pick.txt`、`luna_pinyin.userdb`、`english.userdb`，旧数据先整体备份、userdb 只重命名保留可回滚，静态初始词库与配置/短语不受影响，随后自动部署并重启服务。
- **v1.0.5 修复「输入过一次却不带出来」（12-31 09:55）**：`auto_url_email` 每次翻译**重读** `url_email_user.txt`（原本进程内缓存，学会新串后服务状态一变就可能滞后）；`promote_dynamic` 把注释「网址邮箱」的候选纳入置顶集合（学习库/编码映射优先，静态「网址补全」不参与，避免 `bai`/`git` 这类拼音被网址抢位）；`url_email_mode_processor` 的域名判定扩展到「域名片段前缀」，学会 `lirenyi@outlook.com` 后 `outlook.` 也能转英文态整串输入。实测结论：Lua 候选 `quality` **不影响**排序，靠 filter 重排；输入串本身是完整拼音（如 `lirenyi`）时首候选可能被选词记忆占用，敲更短前缀（`lir`）+ 空格即可上屏完整邮箱。
- 改动 `rime.lua`、任一 YAML 或词库文件后，须重新部署并重启小狼毫服务。

### 六、选词记忆："选过就第一"
- 规则写在 `rime.lua` 的 `promote_dynamic` 过滤器里：**最近选中过的词，下次无论自定义短语权重多高，都排在第一位**；其次才是动态/自定义短语、纠错单字、其他候选。
- 记忆保存在 `last_pick.txt`（每行 `输入串<Tab>候选文字`），删除即清空。

### 七、小狼毫控制台（网页式单窗口设置中心）
双击 `启动小狼毫控制台.bat`，以 Edge `--app` 独立窗口打开（无地址栏），左侧 9 个分类，风格参照搜狗设置界面：

| 分类 | 能做什么 |
|---|---|
| 输入 | 每页候选数（1~10，默认 10）、首字母简拼、拼音纠错 5 项、模糊音 3 组开关 |
| 外观 | 候选窗实时预览、竖排/横排、3 套配色、字号 12~22 |
| 快捷键 | Shift 切换中英文（CapsLock 大写模式下同样有效）、Shift+空格 全半角、Ctrl+. 中英标点 |
| 短语 | **原文编辑 / 表格编辑** 双模式管理上面两份短语文件，可一键"保存并立即生效" |
| 词库与符号 | 词条统计、64 个符号候选搜索浏览 |
| 选词记忆 | 查看 / 删除 / 清空 `last_pick.txt` |
| 维护与备份 | 一键重新部署并重启、一键重打备份包并同步 OneDrive、快捷打开各目录；页内「个人设置同步与账号（备注）」说明：OneDrive 备份依赖本机登录的微软账号、Rime 自带「用户资料同步」只写入 `installation.yaml` 的 `sync_dir` 目录（不绑定账号）、恢复包不是绿色软件 |
| 小狼毫工具 | 开始菜单【小狼毫】全部项目：算法服务 启动/停止/重启、重新部署、输入法设定、用户词典管理、用户资料同步、检查新版本、安装选项、用户文件夹、程序文件夹、说明书、OneDrive 备份目录 |
| 关于 | 版本与目录信息 |

- 任何改动保存后，后台自动执行 `WeaselDeployer.exe /deploy` → 重启 `WeaselServer`（约 4 秒）；右上角「立即生效」可手动触发，并会先自动保存未保存的短语原文。
- 架构：零依赖 Python 标准库（`ThreadingHTTPServer`，监听 `127.0.0.1:18765`，不联网）→ `server.py`；前端单页 → `index.html`；部署兜底 → `deploy_helper.py`；`控制台/runtime/` 内置精简便携 Python 3.13 与 AutoHotkey v1.1，换电脑免安装。

### 八、候选窗齿轮按钮（控制台入口）
- 打字弹出候选窗时，顶行 `拼音 ^ < >` 右端会贴着一个 ⚙ 齿轮，**点击即打开小狼毫控制台**，不抢焦点、随候选窗隐藏。
- 小狼毫 0.18 本身不支持自定义候选窗按钮，因此由 AutoHotkey v1.1 脚本 `控制台/小狼毫齿轮.ahk` 跟随候选窗叠加；已建好「启动」快捷方式开机自启，托盘绿色 H 图标右键可退出。

---

## 目录结构

```
.
├─ README.md                     本文件
├─ 使用说明.txt                  完整说明书（备份说明、一键安装步骤、短语函数表、注意事项）
├─ 一键安装配置.bat              换新电脑一键安装配置（双击运行：自动装小狼毫 + 写配置 + 部署 + 启动）
├─ setup/setup.ps1               安装向导程序（WinForms 界面，由上面的 bat 调用）
├─ installer/weasel-0.18.0.2.3c7b5a5-installer.exe  小狼毫 0.18.0.2 nightly 安装器（内置 librime 1.19.0，一键安装时自动静默调用）
├─ RESTORE.bat                   老的恢复脚本（已装小狼毫时手工恢复用，留作备用）
└─ rime_user/                    小狼毫用户目录（词库\），整个文件夹的副本
   ├─ weasel.custom.yaml          外观：竖排候选、深灰底、橙色高亮、微软雅黑
   ├─ default.custom.yaml         每页 10 候选（1~9、0 选词）、Shift 切换（CapsLock 下仍生效）、方案列表
   ├─ luna_pinyin_simp.custom.yaml 简体拼音方案：简拼、模糊音、纠错、挂载 Lua
   ├─ luna_pinyin.extended.dict.yaml 扩充词典入口（含 sogou_standard / shouxin_extra）
   ├─ sogou_user.dict.yaml        搜狗用户词库（约 9.6 万条）
   ├─ sogou_symbols.dict.yaml     搜狗风格符号候选（64 条）
   ├─ custom_phrase.txt           固定短语（含邮箱界面高频英文 17 条）
   ├─ sogou_phrase.txt            搜狗函数短语
   ├─ url_email.txt               网址/邮箱自动补全词库（纯字面量）
   ├─ url_email_static.txt        网址邮箱词库·静态初始状态（随包分发，一行一条完整网址）
   ├─ url_email_user.txt          网址邮箱 / 自定义串词库·自动学习（上屏过的完整串，可手动清空）
   ├─ english.dict.yaml / english.schema.yaml 中英混输英文词典承载方案
   ├─ sogou_standard.dict.yaml / shouxin_extra.dict.yaml  扩充主词典
   ├─ state/                      V 菜单控制台触发文件目录
   ├─ rime.lua                    动态短语翻译器 + 选词置顶过滤器 + 搜狗 V 模式（v_mode / v_mode_processor）+ CapsLock 大写模式 Shift 切换助手（caps_shift_helper）
   ├─ last_pick.txt               选词记忆
   ├─ luna_pinyin.userdb/         用户学习记录（LevelDB）
   ├─ 启动小狼毫控制台.bat        打开控制台
   ├─ 编辑自定义短语.bat          记事本编辑固定短语并自动部署
   └─ 控制台/
      ├─ server.py               本地服务（设置读写、部署、备份、工具入口；自动适配任意安装路径）
      ├─ index.html              控制台界面（单文件）
      ├─ deploy_helper.py        部署失败时的新进程兜底
      ├─ 小狼毫齿轮.ahk          候选窗齿轮按钮（AutoHotkey v1.1）
      └─ runtime/
         ├─ python/              精简便携 Python 3.13（约 12 MB，不写注册表 / 不改 PATH）
         └─ AutoHotkeyU64.exe    便携 AutoHotkey v1.1
```

---

## 安装与恢复

### 方法一：一键安装配置（推荐，换新电脑就用这个）
1. 到本仓库的 **Releases** 下载 `weasel_rime_backup_20261230.zip`（或直接克隆本仓库），把整个包解压到任意文件夹（任意盘、桌面、U 盘均可）。
2. 双击 **`一键安装配置.bat`**，在用户账户控制（UAC）提示里点「是」（安装输入法需要管理员权限）。
3. 在打开的「小狼毫-搜狗版 · 一键安装配置」小窗口里点 **「开始一键安装」**，等 1~2 分钟跑完即可。

它会自动完成：
- 检测本机是否已装小狼毫；没有就用包内安装器静默安装（安装目录仍为 `weasel-0.18.0`，有 D 盘默认装 `D:\Program Files\Rime\weasel-0.18.0`，否则装 `C:\Program Files\Rime\weasel-0.18.0`），并调用 `WeaselSetup.exe /s` 注册「简体中文 - 小狼毫」输入法；
- 把 `rime_user/` 的配置、搜狗词库、符号、短语、`rime.lua`、选词记忆、控制台及自带运行环境复制到用户目录（默认 `%APPDATA%\Rime`，普通权限可写；已装过则沿用原用户目录）；
- 按本机实际目录修正 `小狼毫齿轮.ahk` 里的控制台路径，创建「启动」自启快捷方式、开始菜单「小狼毫-搜狗版」以及桌面「小狼毫控制台」快捷方式；
- 调用 `WeaselDeployer.exe /deploy` 部署词库、重启 `WeaselServer.exe`，随后启动齿轮按钮与控制台窗口。

完成后按 `Win+空格` 选「小狼毫」，输入 `d` 即可看到候选；打字时点候选窗右上角 ⚙，或双击桌面「小狼毫控制台」就能打开控制台。程序可重复运行（修复 / 重新配置）；过程日志显示在窗口下方并写入 `%TEMP%\weasel-sogou-setup.log`。也可以命令行静默运行（管理员 PowerShell 里）：`powershell -ExecutionPolicy Bypass -File setup\setup.ps1 -Silent`。

> **说明：恢复包仍然不是"绿色软件"** —— 输入法必须装进系统（写注册表、注册 TSF）才能用，不能在压缩包里直接运行；但换电脑原本要手工做的步骤（装小狼毫、注册输入法、写配置、改路径、建快捷方式、部署、启动）现在都由「一键安装配置」自动完成，解压位置任意。

### 方法二：老的 RESTORE.bat 手工恢复（备用）
1. 先自行双击 `installer/weasel-0.18.0.2.3c7b5a5-installer.exe` 安装小狼毫 0.18.0.2（一路下一步）。
2. 双击 `RESTORE.bat`：自动检测用户目录（注册表 `HKCU\Software\Rime\Weasel\RimeUserDir`，未指定则 `%APPDATA%\Rime`）→ 复制配置/词库/脚本/学习记录 → 部署词库（约 1~2 分钟）→ 启动服务。
   它只负责复制与部署，控制台/齿轮的路径适配与快捷方式需自己处理，建议直接用方法一。

### 方法三：手动复制
把小狼毫装好后，将本仓库 `rime_user/` 里的全部内容复制到你的用户目录，再执行"重新部署"（托盘右键或 `WeaselDeployer.exe /deploy`），并重启 `WeaselServer.exe`。

### 运行环境与依赖
- **控制台**：无需另装 Python —— `rime_user/控制台/runtime/python/` 自带精简的便携 Python 3.13（只用标准库，约 12 MB，不写注册表、不改 PATH）；电脑本身装了 Python 3 也能用。窗口优先用系统自带 Edge 的 `--app` 模式（没有 Edge 时退回默认浏览器打开 `http://127.0.0.1:18765/`）。
- **齿轮按钮**：无需另装 AutoHotkey —— `控制台/runtime/AutoHotkeyU64.exe` 自带 v1.1；一键安装会自动创建「启动」快捷方式。
- **系统**：Windows 10 / 11（64 位）；首次安装需要管理员权限。
- **路径自适应**：控制台从注册表 `WeaselRoot` 找到安装目录，用户目录跟随自身位置，因此装在 C 盘、D 盘或 `%APPDATA%\Rime` 任意位置都能用；备份与 OneDrive 目录也会自动探测（找不到 OneDrive 时备份只保存在 `用户目录\备份`）。

---

## 使用提示

- **个人设置同步与账号**：
  - 换机备份走**本机 OneDrive 客户端**（微软账号）自动上传；未登录 OneDrive 或换用别的微软账号时，备份只留在本机不会上云。换机后先登录**同一微软账号**，再从 OneDrive「小狼毫备份」文件夹取回 zip。备份包不含任何账号、密码、密钥。
  - 小狼毫自带的**用户资料同步**（`WeaselDeployer.exe /sync`，控制台「小狼毫工具」页同名按钮）**不绑定账号**，只同步到 `installation.yaml` 里的 `sync_dir`（当前为 `词库\sync`）；想多机同步可把它改成网盘同步目录并让各机登录同一网盘账号。
- **改短语**：打开控制台 →「短语」→ 原文编辑直接改、或表格模式逐条改 → 点「保存并立即生效」（约 4 秒生效）。
- **网址 / 邮箱 / 自定义串自动补全与词库**：中文态直接敲 `bd` 选 `www.baidu.com`、`mailgmail` 空格直上 `@gmail.com`；前缀补全敲 `www.b` / `mail.q` / `git` 出完整网址，词库在 `url_email_static.txt`（静态）与 `url_email_user.txt`（自动学习）；编码映射在 `url_email.txt`，编码只用小写 `a~z`。自定义串（账号/代号/英文串）敲完整串回车上屏一次即被记住，之后敲前缀由「我的词」候选置顶补全，能切分为合法拼音的普通拼音串不会被误学。词库可自由增删，改完重新部署并重启服务。
- **v1.0.6 通用自定义串学习（12-31）**：把「上屏即记住」从网址/邮箱推广到任意 ASCII 字母/数字串。中文态敲完整串按回车上屏 → 写入 `url_email_user.txt`；下次敲前缀，首位出现完整串（注释「我的词」），空格上屏。判据是**能否完整切分为合法拼音音节**（音节表取自系统 `data/luna_pinyin.dict.yaml`，424 个），因此 `nihao`/`ziliao` 这类普通拼音不会被误学；学习库上限 200→500 条，`promote_dynamic` 同时置顶「我的词」。例：`floodingrenyi` 输一次后 `flo`/`flood` + 空格即上屏完整串，`weaseluser`、`solidworks`、`qwertycode` 同类可用。已知限制：中文态数字键用于选候选，含数字的串（`sw2022sp05`）无法整串输入学习；大小写按引擎归一为小写。
- **v1.0.7 修复「学会的串仍排第 2」（12-31 10:45）**：v1.0.6 在隔离探针里全过，但生产现场仍不行——生产 `last_pick.txt` 中已有 `loo→咯哦` 一类选词记忆，`promote_dynamic` 里 `picked_cand`（最近选过的候选）优先级高于 `is_dynamic` 的置顶集合，于是中文候选被钉在第 1，学会的 `loomy [我的词]` 永远排第 2；用户按空格上屏中文候选又会强化一次记忆，形成自锁循环。修法在**规则层**：当 `picked_cand` 是普通候选时，把 `top` 中注释为「我的词」/「网址邮箱」的候选先输出，再输出 `picked_cand`；`picked_cand` 本身是动态候选时保持原语义。对所有学会的串一并生效，不是给某个词开特例。同时把验收基线改为**生产目录快照**（含 `last_pick.txt` / `build` 编译产物），新增 `scripts/verify_learned_priority.py`；在生产快照上复跑全套回归：现场优先级 15/15、通用学习 22/22（含 12/12 标点）、v1.0.5 邮箱 7/7、网址邮箱 14/14、P2 50/50、V 菜单通过。
- **v1.0.8 右键删词（12-31 11:15）**：候选词里不需要的，可以直接**右键点该候选删掉**。Weasel 0.18 候选窗前端（`WeaselUI/WeaselPanel.cpp`）只处理左键/悬停/滚轮，**没有右键消息**，所以链路是：`weasel.custom.yaml` 开 `"style/hover_type": hilite`（悬停自动高亮）→ AHK 在 `WeaselPanel` 窗口上拦右键、发 `Ctrl+Alt+Shift+F12` → `rime.lua` 新增 `delete_candidate_processor`：「我的词」/「网址邮箱」从 `url_email_user.txt` 删行、「短语」从 `sogou_phrase.txt` 删行并置缓存失效；其余候选交还 `key_binder` 转成 `Shift+Delete` 由 Rime 原生删用户词典词条。两类都写入 `blocked_candidates.txt`（每行「输入码<Tab>候选文本」，只在该输入码下屏蔽），`promote_dynamic` 每次翻译重读即时过滤——连码表原有词也能彻底不显示。AHK 片段在 `D:\TotalCMD\Tools\myhotkey.ahk` 末尾（统一维护文件），换机可复制包内 `右键删词_AHK片段.ahk`；控制台「一键恢复初始状态」会一并清空屏蔽表。已知限制：仅在候选窗口上生效（其它位置右键与 WGestures 手势完全不受影响）；删词后当前候选列表在下一次翻译时刷新（实测在 processor 回调里 `ctx:clear()` 会破坏 librime 状态，故不调用）；屏蔽表按输入码精确匹配，不误伤别处同形词。
- **v1.0.9 修复「右键删词点了没反应」（12-31 20:50）**：v1.0.8 的链路在探针里 11/11 通过，但生产现场 `blocked_candidates.txt` 一条记录都没有、学习库也没删行——说明 AHK 发出的键**一次都没进 librime**。核查前端源码 `WeaselTSF/KeyEventSink.cpp` / `KeyEvent.cpp`：`ConvertKeyEvent` 理论上会把 `Ctrl+Alt+Shift+F12` 转给引擎，所以断点在更前面的 Windows 消息层：① AHK 用 `RButton::`（按下时触发）并在右键仍按住时 `Send`，系统进入**菜单模态循环**，键盘消息被吞；② 三修饰组合键容易被远程控制/安全软件等全局钩子拦截。修法：`myhotkey.ahk` 改 `~RButton Up::`（松开时触发，`~` 不吞右键、不影响其它位置右键与鼠标手势），改发**单键 `F12`**；`rime.lua` 的 `delete_candidate_processor` 放宽为 `repr` 含 `F12` 且 `modifier` ∈ {0,13}（旧组合键仍兼容），`default.custom.yaml` 增 `F12 → Shift+Delete`。新增两项无界面可观测：AHK 写 `词库/state/rightclick.log` 记录右键到达与 `f12_missed`；processor 成功删词时写 `词库/state/highlighted.txt`（输入码<Tab>文本<Tab>注释）便于核对删中哪条。**实证否掉的旁路**：曾在 `promote_dynamic` 里加 `apply_blocked_purge()` 想让「直接写屏蔽表」也连根删词库，且试过 `lua_filter@highlight_reporter` 落盘当前高亮候选——结果 filter 阶段 `ctx:get_selected_candidate()` 为 nil（落盘 `loo\t\t`），而旧屏蔽项会在重新写入学习库时误删新词，两条旁路均已移除，屏蔽表恢复纯过滤语义。控制台 `restore_initial_state()` 与 `RIME_DIRS` 纳入 `state`。验收（生产快照）：右键删词 14/14、现场优先级 15/15、通用学习 22/22、邮箱 7/7、网址邮箱 14/14、P2 50/50、V 菜单 24/24；deploy rc=0，服务与 AHK 均后台静默重启；换机仍需把包内 `右键删词_AHK片段.ahk` 合并到 `myhotkey.ahk` 并重启热键脚本。

- **用 V 模式**：中文状态下直接输入 `v` 加内容（数字、小数、日期、算式、`v0`~`v9`）；只敲 `v` 会弹出两页功能菜单（第 1 页 `1`~`9`、`0` 十类符号；按 `PageDown`/`=`/`.` 翻到第 2 页，`1` 打开控制台、`2` 方案选择、`3`~`0` 待用）；控制台「短语」页底部有 V 模式速查卡片。
- **CapsLock 大写模式**：打开 CapsLock 自动进英文打大写；此时单击 `Shift` 仍可切回中文打拼音，再单击回英文；关闭 CapsLock 恢复原中/英状态（`caps_shift_helper`）。
- **换配色后齿轮颜色**：编辑 `控制台/小狼毫齿轮.ahk` 顶部 `BG_COLOR` / `FG_COLOR`，退出托盘图标后重新双击「启动」里的快捷方式。
- **不要再用原版"小狼毫设置"界面改选项**：它保存时会重写 `default.custom.yaml` / `weasel.custom.yaml`，冲掉控制台写的设置；误点后在控制台改回即可。
- **手动部署**：`"C:\Program Files\Rime\weasel-0.18.0\WeaselDeployer.exe" /deploy`，或直接点控制台右上角「立即生效」。
- 详细函数表、字段说明、常见问题见仓库内 [`使用说明.txt`](使用说明.txt)。

---

## 说明与注意

- 本仓库为**公开（Public）** 仓库，内含作者个人搜狗词库（`sogou_user.dict.yaml`）、选词记录（`last_pick.txt`）与用户学习数据（`luna_pinyin.userdb`），仅作配置示例与换机备份之用；若您要基于本仓库再公开分发自己的改版，建议先移除这三处个人数据。
- `build/`、`控制台/.edge-profile/` 等编译产物与运行时缓存不纳入版本管理（见 `.gitignore`），恢复后由小狼毫自动重新生成。
- 外观与字号基于本机 100% 缩放的 1080P 屏调校；若换分辨率/缩放，可在控制台「外观」里微调，齿轮位置可在 `.ahk` 顶部参数微调。
- `RESTORE.bat`、`一键安装配置.bat` 与各启动脚本为批处理 / PowerShell，建议右键「以管理员身份运行」`一键安装配置.bat`（直接双击也会自动请求提权）。
- 控制台自带的便携运行环境：Python 3.13（PSF License，见 `runtime/python/LICENSE.txt`）与 AutoHotkey v1.1（GPLv2），仅用于离线运行控制台与齿轮脚本；如果电脑已装好这些环境，可删除 `runtime/` 目录（启动脚本会自动改用系统 Python）。

## 致谢
- [Rime / librime](https://github.com/rime/librime) 与 [Weasel 小狼毫](https://github.com/rime/weasel)（LGPL）—— 输入法内核与前端
- 搜狗拼音输入法（用户词库与使用习惯来源）
- AutoHotkey 社区（v1.1）
