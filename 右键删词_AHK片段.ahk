; ============================================================
; 【小狼毫右键删词】AHK 片段（v1.0.8）
; 用法：把本文件全部内容追加到 D:\TotalCMD\Tools\myhotkey.ahk 末尾，重启热键脚本。
; 依赖：weasel.custom.yaml 里 "style/hover_type": hilite（悬停自动高亮）；
;       rime.lua 的 delete_candidate_processor 与 key_binder 的
;       Control+Alt+Shift+F12 → Shift+Delete 映射。
; 仅在 WeaselPanel 候选窗口上生效；其它位置右键与 WGestures 手势不受影响。
; ============================================================
#If WeaselPanelUnderCursor()
RButton::
    Sleep, 80                 ; 等悬停高亮落到鼠标所指候选
    Send, ^+!{F12}
return
#If

WeaselPanelUnderCursor()
{
    MouseGetPos, , , hWndUnderCursor
    WinGetClass, clsUnderCursor, ahk_id %hWndUnderCursor%
    return (clsUnderCursor = "WeaselPanel")
}
