; ============================================================
; 【小狼毫右键删词】v1.0.9（2026-12-31）
; 仅在 WeaselPanel 候选窗上生效；用 RButton Up（松开时）触发，避开
; 右键按住期间系统的菜单模态循环吞掉键盘输入；改发单键 F12，
; 不用 Ctrl+Alt+Shift+F12（三修饰组合易被系统/驱动/全局热键拦截）。
; 链路：~RButton Up → 记日志 → Send {F12} → rime.lua 的
;       delete_candidate_processor 读当前高亮候选并删词。
; 诊断：380ms 后若屏蔽表没变化，在 rightclick.log 记 f12_missed，
;       便于无界面核对 F12 是否被输入法前端漏接（不会误删任何词）。
; ~ 前缀不吞右键，其它位置右键与鼠标手势完全不受影响。
; ============================================================
#If WeaselPanelUnderCursor()
~RButton Up::
    WeaselState := "D:\Program Files\Rime\weasel-0.18.0\词库\state"
    WeaselBlocked := "D:\Program Files\Rime\weasel-0.18.0\词库\blocked_candidates.txt"
    WeaselLog := WeaselState "\rightclick.log"
    FileRead, WeaselBefore, % WeaselBlocked
    FileAppend, % A_TickCount " rightclick`n", % WeaselLog
    Sleep, 80
    Send, {F12}
    Sleep, 300
    FileRead, WeaselAfter, % WeaselBlocked
    if (WeaselAfter = WeaselBefore)
        FileAppend, % A_TickCount " f12_missed`n", % WeaselLog
return
#If

WeaselPanelUnderCursor()
{
    MouseGetPos, , , hWndUnderCursor
    WinGetClass, clsUnderCursor, ahk_id %hWndUnderCursor%
    return (clsUnderCursor = "WeaselPanel")
}
