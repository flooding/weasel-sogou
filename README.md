# 小狼毫-搜狗版（Weasel · 搜狗风格改版）

把 [小狼毫（Weasel）0.18.0 / Rime 1.18.0](https://github.com/rime/weasel) 调校成接近搜狗拼音使用习惯的一整套配置、词库、Lua 脚本与图形控制台，可直接使用或作为换机恢复包。

> 仓库名 `weasel-sogou` 为英文标识（GitHub 仓库名不支持中文），项目中文名即 **小狼毫-搜狗版**。

---

## 特性一览

### 一、输入手感（对齐搜狗）
- **竖排候选**：候选词自上而下排列，候选窗顶部单独一行显示当前拼音与翻页箭头，深灰底色、橙色高亮、微软雅黑 15 号。
- **单字母也能出字**：修复原版单字母输入带不出高频字的问题（`d` 等首字母直接出常用字）。
- **首字母简拼 + 搜狗模糊音**：8 组模糊音（`z/zh`、`c/ch`、`s/sh`、`l/n`、`f/h`、`r/l`、`an/ang`、`en/eng`、`in/ing`、`ian/iang`、`uan/uang` 按需开关）。
- **搜狗 5 项拼音纠错**：常见手误（如 `gn/ng`、`mg` 等派生写法）自动给出正确候选并置顶提示。
- **每页 9 个候选**，`Shift` 切中英文、`Shift+空格` 全半角、`Ctrl+.` 中英标点。

### 二、词库与符号
- **搜狗用户词库迁移**：`sogou_user.dict.yaml` 收录从搜狗个人词库导出的约 9.6 万条词，带词频权重。
- **搜狗风格符号候选**：`sogou_symbols.dict.yaml` 内置 64 条符号候选（`↑↓←→`、`×÷√π`、`℃ ￥`、`①②③` 等），输入编码即可上屏。
- **用户学习**：保留 `luna_pinyin.userdb` 学习记录，"最近选过的词下次排第 1"由下面的选词记忆保证。

### 三、两种自定义短语（搜狗式）
| 文件 | 风格 | 写法 | 说明 |
|---|---|---|---|
| `custom_phrase.txt` | 固定短语（Rime 原生） | `短语<Tab>编码<Tab>权重` | 行首 `#` 为注释；权重越大越靠前 |
| `sogou_phrase.txt` | 搜狗 PhraseEdit 风格 | `编码,排序=内容` 或 `编码,排序=#表达式` | 行首 `;` 或 `#` 注释；`#` 开头走动态函数 |

内置 **25 个搜狗函数**：`$year` `$month` `$day_dd` `$fullhour` `$minute` `$second` `$week` `$lunar…` 等。已预置编码：`ss`（时间）、`zdydy`（示例）、`rq` / `jintian`（日期）、`sj` / `xianzai`（时间）、`xq` / `xingqi`（星期），以及 `mingtian` / `zuotian`。

### 四、选词记忆："选过就第一"
- 规则写在 `rime.lua` 的 `promote_dynamic` 过滤器里：**最近选中过的词，下次无论自定义短语权重多高，都排在第一位**；其次才是动态/自定义短语、纠错单字、其他候选。
- 记忆保存在 `last_pick.txt`（每行 `输入串<Tab>候选文字`），删除即清空。

### 五、小狼毫控制台（网页式单窗口设置中心）
双击 `启动小狼毫控制台.bat`，以 Edge `--app` 独立窗口打开（无地址栏），左侧 9 个分类，风格参照搜狗设置界面：

| 分类 | 能做什么 |
|---|---|
| 输入 | 每页候选数、首字母简拼、拼音纠错 5 项、模糊音 3 组开关 |
| 外观 | 候选窗实时预览、竖排/横排、3 套配色、字号 12~22 |
| 快捷键 | Shift 切换中英文、Shift+空格 全半角、Ctrl+. 中英标点 |
| 短语 | **原文编辑 / 表格编辑** 双模式管理上面两份短语文件，可一键"保存并立即生效" |
| 词库与符号 | 词条统计、64 个符号候选搜索浏览 |
| 选词记忆 | 查看 / 删除 / 清空 `last_pick.txt` |
| 维护与备份 | 一键重新部署并重启、一键重打备份包并同步 OneDrive、快捷打开各目录；页内「个人设置同步与账号（备注）」说明：OneDrive 备份依赖本机登录的微软账号、Rime 自带「用户资料同步」只写入 `installation.yaml` 的 `sync_dir` 目录（不绑定账号）、恢复包不是绿色软件 |
| 小狼毫工具 | 开始菜单【小狼毫】全部项目：算法服务 启动/停止/重启、重新部署、输入法设定、用户词典管理、用户资料同步、检查新版本、安装选项、用户文件夹、程序文件夹、说明书、OneDrive 备份目录 |
| 关于 | 版本与目录信息 |

- 任何改动保存后，后台自动执行 `WeaselDeployer.exe /deploy` → 重启 `WeaselServer`（约 4 秒）；右上角「立即生效」可手动触发，并会先自动保存未保存的短语原文。
- 架构：零依赖 Python 标准库（`ThreadingHTTPServer`，监听 `127.0.0.1:18765`，不联网）→ `server.py`；前端单页 → `index.html`；部署兜底 → `deploy_helper.py`。

### 六、候选窗齿轮按钮（控制台入口）
- 打字弹出候选窗时，顶行 `拼音 ^ < >` 右端会贴着一个 ⚙ 齿轮，**点击即打开小狼毫控制台**，不抢焦点、随候选窗隐藏。
- 小狼毫 0.18 本身不支持自定义候选窗按钮，因此由 AutoHotkey v1.1 脚本 `控制台/小狼毫齿轮.ahk` 跟随候选窗叠加；已建好「启动」快捷方式开机自启，托盘绿色 H 图标右键可退出。

---

## 目录结构

```
.
├─ README.md                     本文件
├─ 使用说明.txt                  完整说明书（备份说明、恢复步骤、短语函数表、注意事项）
├─ RESTORE.bat                   一键恢复脚本（装好小狼毫后双击）
└─ rime_user/                    小狼毫用户目录（词库\），整个文件夹的副本
   ├─ weasel.custom.yaml          外观：竖排候选、深灰底、橙色高亮、微软雅黑
   ├─ default.custom.yaml         每页 9 候选、Shift 切换、方案列表
   ├─ luna_pinyin_simp.custom.yaml 简体拼音方案：简拼、模糊音、纠错、挂载 Lua
   ├─ luna_pinyin.extended.dict.yaml 扩充词典入口
   ├─ sogou_user.dict.yaml        搜狗用户词库（约 9.6 万条）
   ├─ sogou_symbols.dict.yaml     搜狗风格符号候选（64 条）
   ├─ custom_phrase.txt           固定短语
   ├─ sogou_phrase.txt            搜狗函数短语
   ├─ rime.lua                    动态短语翻译器 + 选词置顶过滤器
   ├─ last_pick.txt               选词记忆
   ├─ luna_pinyin.userdb/         用户学习记录（LevelDB）
   ├─ 启动小狼毫控制台.bat        打开控制台
   ├─ 编辑自定义短语.bat          记事本编辑固定短语并自动部署
   └─ 控制台/
      ├─ server.py               本地服务（设置读写、部署、备份、工具入口）
      ├─ index.html              控制台界面（单文件）
      ├─ deploy_helper.py        部署失败时的新进程兜底
      └─ 小狼毫齿轮.ahk          候选窗齿轮按钮（AutoHotkey v1.1）
```

---

## 安装与恢复

### 方法一：一键恢复包（推荐）
1. 到本仓库的 **Releases** 下载 `weasel_rime_backup_20261225.zip`，解压到任意文件夹（不要在压缩包内直接双击）。
2. 双击 `installer/weasel-0.18.0.0-installer.exe` 安装小狼毫 0.18.0（一路下一步）。
3. 双击 `RESTORE.bat`：自动检测用户目录（注册表 `HKCU\Software\Rime\Weasel\RimeUserDir`，未指定则 `%APPDATA%\Rime`）→ 复制配置/词库/脚本/学习记录 → 部署词库（约 1~2 分钟）→ 启动服务。完成后 `Win+空格` 选"小狼毫"，输入 `d` 即可试用。

> **注意：恢复包不是绿色软件。** zip 可解压到任意位置（任意盘、U 盘、中文或带空格路径均可），但它是备份恢复包而非便携输入法：必须先安装小狼毫（包内附安装器），再由 `RESTORE.bat` 把 `rime_user/` 复制进本机用户目录并重新部署后才生效，不能解压后直接运行。若换机后把小狼毫装在非常见位置（非 `C://` 或 `D://Program Files`），`RESTORE.bat` 可能提示找不到 `WeaselDeployer.exe`，此时手动到安装目录运行一次 `WeaselDeployer.exe /deploy` 即可。

### 方法二：手动复制
把小狼毫装好后，将本仓库 `rime_user/` 里的全部内容复制到你的用户目录（`词库\`），再执行"重新部署"（托盘右键或 `WeaselDeployer.exe /deploy`），并重启 `WeaselServer.exe`。

### 可选组件依赖
- **控制台**：Python 3（`pythonw.exe` 在 PATH 即可；启动 bat 找不到时会自动扫描常见安装目录）+ Edge 浏览器（无 Edge 则退回默认浏览器）。Python 仅用标准库，无需 pip 安装。
- **齿轮按钮**：AutoHotkey v1.1（`C:\Program Files\AutoHotkey\AutoHotkeyU64.exe`）。新机器需自行把 `控制台/小狼毫齿轮.ahk` 建一个快捷方式到「启动」文件夹。

---

## 使用提示

- **个人设置同步与账号**：
  - 换机备份走**本机 OneDrive 客户端**（微软账号）自动上传；未登录 OneDrive 或换用别的微软账号时，备份只留在本机不会上云。换机后先登录**同一微软账号**，再从 OneDrive「小狼毫备份」文件夹取回 zip。备份包不含任何账号、密码、密钥。
  - 小狼毫自带的**用户资料同步**（`WeaselDeployer.exe /sync`，控制台「小狼毫工具」页同名按钮）**不绑定账号**，只同步到 `installation.yaml` 里的 `sync_dir`（当前为 `词库\sync`）；想多机同步可把它改成网盘同步目录并让各机登录同一网盘账号。
- **改短语**：打开控制台 →「短语」→ 原文编辑直接改、或表格模式逐条改 → 点「保存并立即生效」（约 4 秒生效）。
- **换配色后齿轮颜色**：编辑 `控制台/小狼毫齿轮.ahk` 顶部 `BG_COLOR` / `FG_COLOR`，退出托盘图标后重新双击「启动」里的快捷方式。
- **不要再用原版"小狼毫设置"界面改选项**：它保存时会重写 `default.custom.yaml` / `weasel.custom.yaml`，冲掉控制台写的设置；误点后在控制台改回即可。
- **手动部署**：`"C:\Program Files\Rime\weasel-0.18.0\WeaselDeployer.exe" /deploy`，或直接点控制台右上角「立即生效」。
- 详细函数表、字段说明、常见问题见仓库内 [`使用说明.txt`](使用说明.txt)。

---

## 说明与注意

- 本仓库为**公开（Public）** 仓库，内含作者个人搜狗词库（`sogou_user.dict.yaml`）、选词记录（`last_pick.txt`）与用户学习数据（`luna_pinyin.userdb`），仅作配置示例与换机备份之用；若您要基于本仓库再公开分发自己的改版，建议先移除这三处个人数据。
- `build/`、`控制台/.edge-profile/` 等编译产物与运行时缓存不纳入版本管理（见 `.gitignore`），恢复后由小狼毫自动重新生成。
- 外观与字号基于本机 100% 缩放的 1080P 屏调校；若换分辨率/缩放，可在控制台「外观」里微调，齿轮位置可在 `.ahk` 顶部参数微调。
- `RESTORE.bat` 与词库迁移脚本为批处理，不同 Windows 语言版本请以管理员身份运行尝试。

## 致谢
- [Rime / librime](https://github.com/rime/librime) 与 [Weasel 小狼毫](https://github.com/rime/weasel)（LGPL）—— 输入法内核与前端
- 搜狗拼音输入法（用户词库与使用习惯来源）
- AutoHotkey 社区（v1.1）
