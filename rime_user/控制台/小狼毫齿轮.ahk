; ============================================================
; 小狼毫候选窗齿轮按钮（控制台快捷入口）
; 作用：在小狼毫候选窗右上角贴一个齿轮小图标，点击即打开「小狼毫控制台」。
; 原理：小狼毫 0.18 候选窗顶行的 ^ < > 等图标不支持自定义按钮，
;       本脚本用 AutoHotkey 跟随候选窗（WeaselPanel），在其右上角
;       原本空白的边距处叠放一个不抢焦点的齿轮按钮。
; 自启：开始菜单→启动 里的快捷方式「小狼毫控制台齿轮」
; 退出：右键任务栏通知区域的托盘图标（绿色 H）→ 退出齿轮按钮
; ============================================================
#NoEnv
#SingleInstance force
#Persistent
SetBatchLines, -1

CONSOLE_DIR := "D:\Program Files\Rime\weasel-0.18.0\词库"
CONSOLE_BAT := CONSOLE_DIR . "\启动小狼毫控制台.bat"
; V 模式菜单「打开控制台」的触发文件：rime.lua 只负责写这个文件，
; 由本脚本（已在后台常驻）检测后真正启动控制台，避免在输入法进程里调用 os.execute 卡死。
TRIGGER_FILE := CONSOLE_DIR . "\state\v_open_console.trigger"

; ---- 贴合参数（像素，按 100% 缩放实测校准；换机缩放不同时只调这几个数）----
INSET_L := 12        ; 候选窗窗口矩形 -> 可见面板 的左边距（系统透明边框）
INSET_R := 12        ; 右边距
INSET_T := 14        ; 上边距
GEAR_W := 20         ; 齿轮按钮宽
GEAR_H := 22         ; 齿轮按钮高
RIGHT_MARGIN := 2    ; 齿轮右缘距可见面板右缘
TOP_OFF := 22        ; 齿轮上缘距可见面板上缘（与顶行 ^ < > 图标垂直居中）
BG_COLOR := "202020" ; 与小狼毫搜狗暗色候选窗底色一致
FG_COLOR := "E6E6E6" ; 齿轮图标颜色

gearShown := 0
lastGX := ""
lastGY := ""

Gui, Gear:New, -Caption -SysMenu +AlwaysOnTop +ToolWindow +E0x08000000 +E0x00000080 -DPIScale +HwndGearHwnd
Gui, Gear:Color, %BG_COLOR%, %BG_COLOR%
Gui, Gear:Font, s11 c%FG_COLOR%, Segoe MDL2 Assets
Gui, Gear:Add, Text, x0 y0 w%GEAR_W% h%GEAR_H% Center +0x0200 gGearClick, % Chr(0xE713)
; +E0x08000000 = WS_EX_NOACTIVATE 点击不抢焦点；+E0x00000080 = WS_EX_TOOLWINDOW 不占任务栏
; Chr(0xE713) = Windows 系统图标字体里的“齿轮(设置)”字形

Menu, Tray, Tip, 小狼毫齿轮：点候选窗右上角的齿轮即可打开控制台
Menu, Tray, Add, 打开小狼毫控制台, GearClick
Menu, Tray, Add, 退出齿轮按钮, ExitGear

SetTimer, TrackCandidate, 50
SetTimer, WatchVConsole, 250
Gosub, TrackCandidate
return

TrackCandidate:
hw := WinExist("ahk_class WeaselPanel")
if !hw
{
    if (gearShown)
    {
        Gui, Gear:Hide
        gearShown := 0
    }
    return
}
WinGetPos, wx, wy, ww, wh, ahk_id %hw%
if (ww < 40 || wh < 40)
{
    if (gearShown)
    {
        Gui, Gear:Hide
        gearShown := 0
    }
    return
}
pw := ww - INSET_L - INSET_R
gx := wx + INSET_L + pw - RIGHT_MARGIN - GEAR_W
gy := wy + INSET_T + TOP_OFF
if (!gearShown || gx != lastGX || gy != lastGY)
{
    Gui, Gear:Show, x%gx% y%gy% w%GEAR_W% h%GEAR_H% NoActivate
    gearShown := 1
    lastGX := gx
    lastGY := gy
}
; 候选窗和齿轮都是置顶窗口，这里每次都把齿轮提到最上层（不改激活状态）
DllCall("SetWindowPos", "Ptr", GearHwnd, "Ptr", -1, "Int", 0, "Int", 0, "Int", 0, "Int", 0, "UInt", 0x0013)
return

GearClick:
OpenConsole:
; 直接启动内置 pythonw 运行 server.py，不经过 cmd/bat：
; 少一层引号与中文路径的命令行解析，实测比 cmd 方式更稳定。
PYW := CONSOLE_DIR . "\控制台\runtime\python\pythonw.exe"
SRV := CONSOLE_DIR . "\控制台\server.py"
if (FileExist(PYW) && FileExist(SRV))
{
    Run, "%PYW%" "%SRV%" --open, %CONSOLE_DIR%, Hide
    return
}
; 兜底：内置 runtime 缺失时仍走批处理
if !FileExist(CONSOLE_BAT)
    return
Run, %ComSpec% /c ""%CONSOLE_BAT%"", %CONSOLE_DIR%, Hide
return

; V 模式「打开控制台」触发文件检测：只认 5 秒内的新触发，处理完立即删除
WatchVConsole:
if !FileExist(TRIGGER_FILE)
    return
FileGetTime, trigTime, %TRIGGER_FILE%, M
if (trigTime = "")
    return
nowTime := A_Now
FileDelete, %TRIGGER_FILE%
EnvSub, nowTime, %trigTime%, Seconds
if (nowTime > 5)
    return
Gosub, OpenConsole
return

ExitGear:
ExitApp
