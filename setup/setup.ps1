#requires -Version 5.1
<#
  小狼毫-搜狗版 · 一键安装配置向导（Windows PowerShell 5.1 / WinForms）
  ------------------------------------------------------------------
  作用：在一台新电脑上双击「一键安装配置.bat」后自动完成：
    1. 检测是否已装小狼毫（注册表 / 常见目录）；
    2. 未安装则静默安装包内附带的 Weasel 0.18.0.2 安装器（内置 librime 1.19.0），并注册简体中文输入法；
    3. 把 rime_user 里的配置、搜狗词库、符号、短语、选词记忆、控制台及自带运行环境
       复制到用户目录（默认 %APPDATA%\Rime，普通权限可写）；
    4. 按实际目录修正候选窗齿轮脚本路径；
    5. 创建开机自启（齿轮）与开始菜单 / 桌面快捷方式；
    6. 重新部署并重启小狼毫服务；
    7. 启动候选窗齿轮与控制台。
  命令行（测试 / 无人值守）：
    powershell -NoProfile -ExecutionPolicy Bypass -STA -File setup.ps1 -Silent
    可选参数：-Reconfigure 仅写配置不安装；-InstallDir <目录>；-UserDir <目录>；
              -NoShortcuts；-NoLaunch；-NoDeploy；-NoKillService；-NoElevate
#>
param(
  [switch]$Silent,
  [switch]$Reconfigure,
  [switch]$NoShortcuts,
  [switch]$NoLaunch,
  [switch]$NoDeploy,
  [switch]$NoKillService,
  [switch]$NoElevate,
  [string]$InstallDir = "",
  [string]$UserDir = ""
)

$ErrorActionPreference = "Stop"
$ProgressPreference = "SilentlyContinue"

$Script:Root        = Split-Path -Parent $PSScriptRoot
$Script:SrcRime     = Join-Path $Script:Root "rime_user"
$Script:Installer   = Join-Path $Script:Root "installer\weasel-0.18.0.2.3c7b5a5-installer.exe"
$Script:LogFile     = Join-Path ([IO.Path]::GetTempPath()) "weasel-sogou-setup.log"
$Script:TxtLog      = $null
$Script:LblStatus   = $null
$Script:Bar         = $null
$Script:Form        = $null
$Script:InstallPath = ""
$Script:UserPath    = ""

# ================================================================ 日志 / 界面反馈

function Write-UiLog {
  param([string]$Message, [string]$Level = "info")
  $line = "[{0}] {1}" -f (Get-Date -Format "HH:mm:ss"), $Message
  try { Add-Content -LiteralPath $Script:LogFile -Value $line -Encoding UTF8 } catch {}
  if ($Silent) {
    Write-Host $line
    return
  }
  if ($Script:TxtLog) {
    $color = [System.Drawing.Color]::FromArgb(214, 222, 235)
    if ($Level -eq "ok")   { $color = [System.Drawing.Color]::FromArgb(110, 220, 140) }
    if ($Level -eq "warn") { $color = [System.Drawing.Color]::FromArgb(245, 170, 70) }
    if ($Level -eq "err")  { $color = [System.Drawing.Color]::FromArgb(255, 110, 100) }
    $Script:TxtLog.SelectionStart = $Script:TxtLog.TextLength
    $Script:TxtLog.SelectionLength = 0
    $Script:TxtLog.SelectionColor = $color
    $Script:TxtLog.AppendText($line + "`r`n")
    $Script:TxtLog.ScrollToCaret()
    [System.Windows.Forms.Application]::DoEvents()
  } else {
    Write-Host $line
  }
}

function Set-UiStep {
  param([string]$Text, [int]$Percent)
  if ($Silent -or -not $Script:LblStatus) { return }
  $Script:LblStatus.Text = $Text
  if ($Percent -ge 0 -and $Script:Bar) {
    $v = [Math]::Min(100, [Math]::Max(0, $Percent))
    if ($v -ge $Script:Bar.Minimum -and $v -le $Script:Bar.Maximum) { $Script:Bar.Value = $v }
  }
  [System.Windows.Forms.Application]::DoEvents()
}

function Test-IsAdmin {
  try {
    $id = [Security.Principal.WindowsIdentity]::GetCurrent()
    return (New-Object Security.Principal.WindowsPrincipal($id)).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
  } catch { return $false }
}

# ================================================================ 检测 / 执行外部程序

function Test-WeaselDir {
  param([string]$Dir)
  if (-not $Dir) { return $false }
  return (Test-Path -LiteralPath (Join-Path $Dir "WeaselDeployer.exe"))
}

function Find-Weasel {
  $cands = @()
  foreach ($k in @("HKLM:\SOFTWARE\WOW6432Node\Rime\Weasel", "HKLM:\SOFTWARE\Rime\Weasel", "HKCU:\SOFTWARE\Rime\Weasel")) {
    try {
      $p = Get-ItemProperty -Path $k -ErrorAction Stop
      foreach ($n in @("WeaselRoot", "InstallDir")) {
        $v = [string]$p.$n
        if ($v) { $cands += $v; $cands += (Join-Path $v "weasel-0.18.0") }
      }
    } catch {}
  }
  $pf = [string]$env:ProgramFiles
  $pf86 = [string]${env:ProgramFiles(x86)}
  if ($pf)   { $cands += (Join-Path $pf "Rime\weasel-0.18.0") }
  if ($pf86) { $cands += (Join-Path $pf86 "Rime\weasel-0.18.0") }
  $cands += @("D:\Program Files\Rime\weasel-0.18.0", "C:\Program Files\Rime\weasel-0.18.0", "C:\Program Files (x86)\Rime\weasel-0.18.0", "D:\Rime\weasel-0.18.0")
  foreach ($c in $cands) {
    if (Test-WeaselDir $c) {
      try { return (Resolve-Path -LiteralPath $c).Path.TrimEnd('\') } catch { return $c.TrimEnd('\') }
    }
  }
  return $null
}

function Get-DefaultInstallDir {
  if (Test-Path -LiteralPath "D:\") { return "D:\Program Files\Rime\weasel-0.18.0" }
  return (Join-Path $env:ProgramFiles "Rime\weasel-0.18.0")
}

function Find-AutoHotkey {
  $pf = [string]$env:ProgramFiles
  $pf86 = [string]${env:ProgramFiles(x86)}
  $cands = @()
  if ($pf)   { $cands += @((Join-Path $pf "AutoHotkey\AutoHotkeyU64.exe"), (Join-Path $pf "AutoHotkey\AutoHotkey.exe")) }
  if ($pf86) { $cands += @((Join-Path $pf86 "AutoHotkey\AutoHotkeyU64.exe"), (Join-Path $pf86 "AutoHotkey\AutoHotkey.exe")) }
  $cands += @("C:\Program Files\AutoHotkey\AutoHotkeyU64.exe", "C:\Program Files (x86)\AutoHotkey\AutoHotkeyU64.exe")
  foreach ($c in $cands) { if (Test-Path -LiteralPath $c) { return $c } }
  return $null
}

function Invoke-ExeHidden {
  param([string]$File, [string]$Arguments, [int]$TimeoutSec = 300, [string]$WorkDir = "")
  try {
    $sp = @{ FilePath = $File; ArgumentList = $Arguments; PassThru = $true; WindowStyle = "Hidden" }
    if ($WorkDir) { $sp["WorkingDirectory"] = $WorkDir }
    $p = Start-Process @sp
  } catch {
    Write-UiLog ("无法启动 {0}：{1}" -f (Split-Path -Leaf $File), $_.Exception.Message) "err"
    return -1
  }
  try { $null = $p.Handle } catch {}
  if (-not $p.WaitForExit($TimeoutSec * 1000)) {
    try { $p.Kill() } catch {}
    Write-UiLog ("{0} 执行超时（{1} 秒），已终止" -f (Split-Path -Leaf $File), $TimeoutSec) "warn"
    return -999
  }
  return $p.ExitCode
}

function Stop-WeaselProcesses {
  if ($NoKillService) { return }
  foreach ($n in @("WeaselServer", "WeaselDeployer")) {
    Get-Process -Name $n -ErrorAction SilentlyContinue | ForEach-Object { try { $_.Kill() } catch {} }
  }
  Start-Sleep -Milliseconds 900
}

# ================================================================ 安装 / 写配置

function Install-Weasel {
  param([string]$Dir)
  Write-UiLog ("未检测到已安装的小狼毫，准备静默安装到：{0}" -f $Dir)
  if (-not (Test-Path -LiteralPath $Script:Installer)) { throw ("找不到小狼毫安装器：{0}（请确认压缩包完整解压）" -f $Script:Installer) }
  try { New-Item -ItemType Directory -Force -Path $Dir | Out-Null } catch {}
  Set-UiStep "正在安装小狼毫输入法（静默安装，约 10~30 秒）……" 25
  # NSIS：/S 静默；/D= 必须是最后一个参数且不加引号（路径不要用中文/空格以外的特殊符号）
  $rc = Invoke-ExeHidden -File $Script:Installer -Arguments ("/S /D=" + $Dir) -TimeoutSec 300
  Write-UiLog ("小狼毫安装器返回码：{0}" -f $rc)
  Start-Sleep -Seconds 2
  if (Test-WeaselDir $Dir) { return $Dir }
  $found = Find-Weasel
  if ($found) { return $found }

  Write-UiLog "静默安装未生效，改为显示官方安装向导：请按提示点「下一步 / 安装」，安装选项保持默认即可。" "warn"
  try { Start-Process -FilePath $Script:Installer -Wait } catch { Write-UiLog ("启动安装向导失败：{0}" -f $_.Exception.Message) "err" }
  Start-Sleep -Seconds 2
  $found = Find-Weasel
  if ($found) { return $found }
  throw "未检测到已安装的小狼毫。请确认官方安装向导已完成安装，然后重新运行本程序。"
}

function Register-Weasel {
  param([string]$Dir, [string]$Udir)
  $setup = Join-Path $Dir "WeaselSetup.exe"
  if (-not (Test-Path -LiteralPath $setup)) {
    Write-UiLog "未找到 WeaselSetup.exe，跳过输入法注册（可稍后在开始菜单「小狼毫 → 安装选项」里注册）" "warn"
  } else {
    Set-UiStep "正在把「小狼毫」注册到简体中文输入法列表……" 40
    # /s = 安装小狼毫（简体中文）；/userdir: 设置 Rime 用户目录
    $rc = Invoke-ExeHidden -File $setup -Arguments ('/s /userdir:"{0}"' -f $Udir) -TimeoutSec 180 -WorkDir $Dir
    Write-UiLog ("WeaselSetup 输入法注册返回码：{0}" -f $rc)
    if ($rc -ne 0) { Write-UiLog "输入法注册返回非 0，若任务栏找不到小狼毫，可到开始菜单「小狼毫 → 安装选项」手动注册一次" "warn" }
  }
  try {
    $key = "HKCU:\SOFTWARE\Rime\Weasel"
    if (-not (Test-Path -Path $key)) { New-Item -Path $key -Force | Out-Null }
    Set-ItemProperty -Path $key -Name "RimeUserDir" -Value $Udir -ErrorAction Stop
    Write-UiLog ("已登记用户目录：{0}" -f $Udir)
  } catch {
    Write-UiLog ("登记用户目录失败（可忽略）：{0}" -f $_.Exception.Message) "warn"
  }
}

function Copy-RimeUser {
  param([string]$Src, [string]$Dst)
  if (-not (Test-Path -LiteralPath $Src)) { throw ("找不到配置源目录：{0}" -f $Src) }
  if (-not (Test-Path -LiteralPath $Dst)) { New-Item -ItemType Directory -Force -Path $Dst | Out-Null }
  Stop-WeaselProcesses
  # 旧的学习记录目录先清掉，避免和复制来的 LevelDB 文件混在一起
  $db = Join-Path $Dst "luna_pinyin.userdb"
  if (Test-Path -LiteralPath $db) {
    try { Remove-Item -LiteralPath $db -Recurse -Force } catch { Write-UiLog ("清理旧学习记录目录失败（可忽略）：{0}" -f $_.Exception.Message) "warn" }
  }
  Get-ChildItem -LiteralPath $Src -Force | ForEach-Object {
    Copy-Item -LiteralPath $_.FullName -Destination $Dst -Recurse -Force
  }
  $n = (Get-ChildItem -LiteralPath $Dst -Recurse -File -Force | Measure-Object).Count
  Write-UiLog ("配置、词库与控制台已写入：{0}（目录现有 {1} 个文件）" -f $Dst, $n)
}

function Update-GearScript {
  param([string]$Udir)
  $ahk = Join-Path $Udir "控制台\小狼毫齿轮.ahk"
  if (-not (Test-Path -LiteralPath $ahk)) { return $false }
  $batFwd = ((Join-Path $Udir "启动小狼毫控制台.bat") -replace '\\', '/')
  $dirFwd = ($Udir -replace '\\', '/')
  $text = [IO.File]::ReadAllText($ahk, [Text.Encoding]::UTF8)
  $lines = $text -split "`r`n"
  for ($i = 0; $i -lt $lines.Count; $i++) {
    if ($lines[$i] -match '^\s*CONSOLE_BAT\s*:=') {
      $lines[$i] = 'CONSOLE_BAT := "' + $batFwd + '"'
    } elseif ($lines[$i] -match '^\s*CONSOLE_DIR\s*:=') {
      $lines[$i] = 'CONSOLE_DIR := "' + $dirFwd + '"'
    }
  }
  $text = $lines -join "`r`n"
  [IO.File]::WriteAllText($ahk, $text, (New-Object System.Text.UTF8Encoding($true)))
  return $true
}

# ================================================================ 快捷方式 / 启动

function New-ShortcutFile {
  param([string]$Lnk, [string]$Target, [string]$Arguments = "", [string]$WorkDir = "", [string]$Desc = "", [int]$WindowStyle = 1)
  $ws = New-Object -ComObject WScript.Shell
  $sc = $ws.CreateShortcut($Lnk)
  $sc.TargetPath = $Target
  if ($Arguments) { $sc.Arguments = $Arguments }
  if ($WorkDir) { $sc.WorkingDirectory = $WorkDir }
  if ($Desc) { $sc.Description = $Desc }
  $sc.WindowStyle = $WindowStyle
  $sc.Save()
}

function Create-Shortcuts {
  param([string]$Udir, [string]$AhkExe)
  if ($NoShortcuts) { Write-UiLog "已按参数跳过创建快捷方式"; return $null }
  $consoleDir = Join-Path $Udir "控制台"
  $ahkScript = Join-Path $consoleDir "小狼毫齿轮.ahk"
  $bat = Join-Path $Udir "启动小狼毫控制台.bat"
  $startupLnk = $null

  # 1) 启动文件夹：齿轮随系统登录自动出现
  if ($AhkExe -and (Test-Path -LiteralPath $ahkScript)) {
    $startupDir = [Environment]::GetFolderPath("Startup")
    if (-not (Test-Path -LiteralPath $startupDir)) { New-Item -ItemType Directory -Force -Path $startupDir | Out-Null }
    $startupLnk = Join-Path $startupDir "小狼毫控制台齿轮.lnk"
    New-ShortcutFile -Lnk $startupLnk -Target $AhkExe -Arguments ('"{0}"' -f $ahkScript) -WorkDir $consoleDir -Desc "小狼毫候选窗齿轮按钮：点候选窗右上角齿轮打开小狼毫控制台"
    Write-UiLog ("已创建开机自启快捷方式：{0}" -f $startupLnk)
  }

  # 2) 开始菜单【小狼毫-搜狗版】文件夹
  try {
    $progDir = Join-Path ([Environment]::GetFolderPath("Programs")) "小狼毫-搜狗版"
    if (-not (Test-Path -LiteralPath $progDir)) { New-Item -ItemType Directory -Force -Path $progDir | Out-Null }
    if (Test-Path -LiteralPath $bat) {
      New-ShortcutFile -Lnk (Join-Path $progDir "小狼毫控制台.lnk") -Target $bat -WorkDir $Udir -Desc "打开小狼毫控制台" -WindowStyle 7
    }
    $editBat = Join-Path $Udir "编辑自定义短语.bat"
    if (Test-Path -LiteralPath $editBat) {
      New-ShortcutFile -Lnk (Join-Path $progDir "编辑自定义短语（记事本方式）.lnk") -Target $editBat -WorkDir $Udir -Desc "用记事本编辑固定短语并自动部署" -WindowStyle 1
    }
    Write-UiLog ("已创建开始菜单快捷方式：{0}" -f $progDir)
  } catch { Write-UiLog ("创建开始菜单快捷方式失败（可忽略）：{0}" -f $_.Exception.Message) "warn" }

  # 3) 桌面：小狼毫控制台
  try {
    $desk = [Environment]::GetFolderPath("DesktopDirectory")
    if ($desk -and (Test-Path -LiteralPath $desk) -and (Test-Path -LiteralPath $bat)) {
      New-ShortcutFile -Lnk (Join-Path $desk "小狼毫控制台.lnk") -Target $bat -WorkDir $Udir -Desc "打开小狼毫控制台" -WindowStyle 7
      Write-UiLog ("已创建桌面快捷方式：小狼毫控制台")
    }
  } catch {}
  return $startupLnk
}

function Start-Gear {
  param([string]$AhkExe, [string]$StartupLnk)
  if ($NoLaunch -or -not $AhkExe) { return }
  # 先结束旧的齿轮实例，避免叠出两个齿轮
  if (-not $NoKillService) {
    try {
      Get-CimInstance Win32_Process -Filter "Name like 'AutoHotkey%'" -ErrorAction SilentlyContinue |
        Where-Object { $_.CommandLine -like "*小狼毫齿轮.ahk*" } |
        ForEach-Object { try { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue } catch {} }
    } catch {}
    Start-Sleep -Milliseconds 500
  }
  # 借 explorer 启动，不继承管理员权限
  try {
    if ($StartupLnk -and (Test-Path -LiteralPath $StartupLnk)) {
      Start-Process -FilePath "explorer.exe" -ArgumentList ('"' + $StartupLnk + '"')
    } else {
      Start-Process -FilePath "explorer.exe" -ArgumentList ('"' + $AhkExe + '"')
    }
    Start-Sleep -Seconds 1
    Write-UiLog "候选窗齿轮按钮已启动（打字时会出现在候选窗右上角）"
  } catch {
    Write-UiLog ("启动候选窗齿轮失败（不影响打字）：{0}" -f $_.Exception.Message) "warn"
  }
}

function Invoke-Deploy {
  param([string]$Dir, [string]$Udir)
  $dep = Join-Path $Dir "WeaselDeployer.exe"
  $buildYaml = Join-Path $Udir "build\default.yaml"
  $before = [datetime]::MinValue
  if (Test-Path -LiteralPath $buildYaml) { try { $before = (Get-Item -LiteralPath $buildYaml).LastWriteTimeUtc } catch {} }
  $rc = Invoke-ExeHidden -File $dep -Arguments "/deploy" -TimeoutSec 420 -WorkDir $Dir
  $after = [datetime]::MinValue
  if (Test-Path -LiteralPath $buildYaml) { try { $after = (Get-Item -LiteralPath $buildYaml).LastWriteTimeUtc } catch {} }
  $ok = ($rc -eq 0) -or ($after -gt $before)
  $txt = "已生成/更新编译配置"
  if (-not $ok) { $txt = "未确认成功" }
  Write-UiLog ("部署结果：返回码 {0}，{1}" -f $rc, $txt)
  return $ok
}

function Restart-WeaselServer {
  param([string]$Dir)
  if ($NoKillService) { return }
  Get-Process -Name "WeaselServer" -ErrorAction SilentlyContinue | ForEach-Object { try { $_.Kill() } catch {} }
  Start-Sleep -Milliseconds 800
  $exe = Join-Path $Dir "WeaselServer.exe"
  if (Test-Path -LiteralPath $exe) {
    try { Start-Process -FilePath $exe -WorkingDirectory $Dir } catch { Write-UiLog ("启动算法服务失败：{0}" -f $_.Exception.Message) "warn" }
    Start-Sleep -Seconds 2
  }
}

function Start-ConsoleApp {
  param([string]$Udir)
  $bat = Join-Path $Udir "启动小狼毫控制台.bat"
  if (-not (Test-Path -LiteralPath $bat)) { return $false }
  try {
    Start-Process -FilePath "explorer.exe" -ArgumentList ('"' + $bat + '"')
  } catch {
    try { Start-Process -FilePath $bat -WorkingDirectory $Udir -WindowStyle Hidden } catch { return $false }
  }
  for ($i = 0; $i -lt 6; $i++) {
    Start-Sleep -Milliseconds 800
    try {
      $r = Invoke-WebRequest -Uri "http://127.0.0.1:18765/api/status" -UseBasicParsing -TimeoutSec 2
      if ($r.StatusCode -eq 200) { return $true }
    } catch {}
  }
  return $false
}

# ================================================================ 主流程

function Invoke-InstallAll {
  param([string]$InstallDirIn, [string]$UserDirIn)
  $existing = Find-Weasel

  # ---- 1. 环境检查 ----
  Set-UiStep "正在检查本机环境……" 5
  Write-UiLog "===== 小狼毫-搜狗版 · 一键安装配置 ====="
  Write-UiLog ("程序包位置：{0}" -f $Script:Root)
  Write-UiLog ("日志文件：{0}" -f $Script:LogFile)
  if (-not (Test-Path -LiteralPath (Join-Path $Script:SrcRime "控制台\server.py"))) {
    throw "程序包不完整：找不到 rime_user 文件夹。请把压缩包完整解压到某个文件夹后再运行「一键安装配置.bat」。"
  }

  if (-not $InstallDirIn) {
    if ($existing) { $InstallDirIn = $existing } else { $InstallDirIn = Get-DefaultInstallDir }
  }
  if (-not $UserDirIn) {
    $regUser = ""
    try { $regUser = [string](Get-ItemProperty -Path "HKCU:\SOFTWARE\Rime\Weasel" -ErrorAction Stop).RimeUserDir } catch {}
    if ($existing -and $regUser) { $UserDirIn = $regUser } else { $UserDirIn = Join-Path $env:APPDATA "Rime" }
  }
  $InstallDirIn = $InstallDirIn.Trim().TrimEnd('\')
  $UserDirIn = $UserDirIn.Trim().TrimEnd('\')
  $Script:InstallPath = $InstallDirIn
  $Script:UserPath = $UserDirIn
  Write-UiLog ("安装目录：{0}" -f $InstallDirIn)
  Write-UiLog ("用户目录：{0}" -f $UserDirIn)
  if ($existing) { Write-UiLog ("检测到已安装的小狼毫：{0}" -f $existing) "ok" }
  else { Write-UiLog "未检测到已安装的小狼毫，将自动安装" }

  # ---- 2. 安装小狼毫 ----
  $fresh = $false
  if (-not (Test-WeaselDir $InstallDirIn)) {
    if ($Reconfigure) { throw ("未在 {0} 找到已安装的小狼毫（WeaselDeployer.exe）。请去掉 -Reconfigure 以执行完整安装。" -f $InstallDirIn) }
    $InstallDirIn = Install-Weasel -Dir $InstallDirIn
    $InstallDirIn = $InstallDirIn.TrimEnd('\')
    $Script:InstallPath = $InstallDirIn
    $fresh = $true
    Write-UiLog ("小狼毫已安装到：{0}" -f $InstallDirIn) "ok"
  } else {
    Write-UiLog ("小狼毫程序已就绪：{0}" -f $InstallDirIn) "ok"
  }

  # ---- 3. 注册输入法（仅全新安装） ----
  if ($fresh) {
    Register-Weasel -Dir $InstallDirIn -Udir $UserDirIn
  } else {
    Set-UiStep "小狼毫已存在，跳过安装与输入法注册" 40
  }

  # ---- 4. 写入配置、词库与控制台 ----
  Set-UiStep "正在写入配置、词库与控制台……" 55
  Copy-RimeUser -Src $Script:SrcRime -Dst $UserDirIn
  Write-UiLog "配置、词库、短语、选词记忆与控制台程序已复制完成" "ok"

  # ---- 5. 齿轮、运行环境与快捷方式 ----
  Set-UiStep "正在配置候选窗齿轮与快捷方式……" 70
  $ahkExe = ""
  $bundledAhk = Join-Path $UserDirIn "控制台\runtime\AutoHotkeyU64.exe"
  if (Test-Path -LiteralPath $bundledAhk) { $ahkExe = $bundledAhk }
  else {
    $foundAhk = Find-AutoHotkey
    if ($foundAhk) { $ahkExe = $foundAhk }
  }
  if ($ahkExe) {
    [void](Update-GearScript -Udir $UserDirIn)
    Write-UiLog ("候选窗齿轮脚本路径已按本机目录修正（AutoHotkey：{0}）" -f $ahkExe)
  } else {
    Write-UiLog "未找到可用的 AutoHotkey，候选窗齿轮按钮将不可用（打字与控制台不受影响）" "warn"
  }
  $startupLnk = Create-Shortcuts -Udir $UserDirIn -AhkExe $ahkExe

  $py = Join-Path $UserDirIn "控制台\runtime\python\pythonw.exe"
  if (Test-Path -LiteralPath $py) { Write-UiLog "控制台自带运行环境已就位，无需另装 Python" "ok" }
  else { Write-UiLog "未找到自带 Python 运行环境，控制台将尝试使用系统 Python 3" "warn" }

  # ---- 6. 重新部署并重启算法服务 ----
  if ($NoDeploy) {
    Set-UiStep "已跳过部署（测试模式）" 85
    Write-UiLog "已按参数跳过重新部署" "warn"
  } else {
    Set-UiStep "正在重新部署（首次部署词库较大，约 10 秒~2 分钟）……" 80
    Write-UiLog "正在重新部署（首次会编译搜狗词库，可能要 1~2 分钟，请耐心等待）……"
    $ok = Invoke-Deploy -Dir $InstallDirIn -Udir $UserDirIn
    if (-not $ok) {
      Write-UiLog "第一次部署未确认成功，等待 2 秒后重试一次……" "warn"
      Start-Sleep -Seconds 2
      $ok = Invoke-Deploy -Dir $InstallDirIn -Udir $UserDirIn
    }
    if ($ok) { Write-UiLog "部署完成，配置与词库已生效" "ok" }
    else { Write-UiLog "部署未确认成功：首次打字时小狼毫会自动再部署一次，稍等片刻即可（也可打开控制台点「立即生效」）" "warn" }
    Restart-WeaselServer -Dir $InstallDirIn
  }

  # ---- 7. 启动齿轮与控制台 ----
  Set-UiStep "正在启动候选窗齿轮与控制台……" 92
  if (-not $NoLaunch) {
    Start-Gear -AhkExe $ahkExe -StartupLnk $startupLnk
    $consoleOk = Start-ConsoleApp -Udir $UserDirIn
    if ($consoleOk) { Write-UiLog "小狼毫控制台已启动" "ok" }
    else { Write-UiLog "控制台未能在几秒内就绪：可稍后双击桌面「小狼毫控制台」或「启动小狼毫控制台.bat」打开" "warn" }
  } else {
    Write-UiLog "已按参数跳过启动程序" "warn"
  }

  Set-UiStep "全部完成" 100
  Write-UiLog "===== 安装配置完成：按 Win+空格 选择「小狼毫」即可打字；点候选窗右上角齿轮打开控制台 =====" "ok"
}

# ================================================================ 图形界面

function Start-Gui {
  Add-Type -AssemblyName System.Windows.Forms
  Add-Type -AssemblyName System.Drawing
  [System.Windows.Forms.Application]::EnableVisualStyles()

  $form = New-Object System.Windows.Forms.Form
  $form.Text = "小狼毫-搜狗版 · 一键安装配置"
  $form.ClientSize = New-Object System.Drawing.Size(780, 664)
  $form.FormBorderStyle = [System.Windows.Forms.FormBorderStyle]::FixedSingle
  $form.MaximizeBox = $false
  $form.StartPosition = [System.Windows.Forms.FormStartPosition]::CenterScreen
  $form.BackColor = [System.Drawing.Color]::FromArgb(244, 246, 249)
  $form.Font = New-Object System.Drawing.Font("Microsoft YaHei UI", 9)

  $head = New-Object System.Windows.Forms.Panel
  $head.Location = New-Object System.Drawing.Point(0, 0)
  $head.Size = New-Object System.Drawing.Size(780, 84)
  $head.BackColor = [System.Drawing.Color]::FromArgb(34, 48, 74)
  $form.Controls.Add($head)

  $t1 = New-Object System.Windows.Forms.Label
  $t1.Text = "小狼毫-搜狗版 · 一键安装配置"
  $t1.ForeColor = [System.Drawing.Color]::White
  $t1.Font = New-Object System.Drawing.Font("Microsoft YaHei UI", 16, [System.Drawing.FontStyle]::Bold)
  $t1.AutoSize = $true
  $t1.Location = New-Object System.Drawing.Point(28, 16)
  $head.Controls.Add($t1)

  $t2 = New-Object System.Windows.Forms.Label
  $t2.Text = "Weasel 0.18.0.2 / Rime 1.19.0 搜狗风格改版 —— 换电脑一次装好：输入法 + 词库 + 控制台 + 候选窗齿轮"
  $t2.ForeColor = [System.Drawing.Color]::FromArgb(184, 196, 217)
  $t2.AutoSize = $true
  $t2.Location = New-Object System.Drawing.Point(30, 52)
  $head.Controls.Add($t2)

  $l1 = New-Object System.Windows.Forms.Label
  $l1.Text = "小狼毫程序安装目录（不存在会自动安装；已安装则沿用）"
  $l1.AutoSize = $true
  $l1.Location = New-Object System.Drawing.Point(30, 100)
  $form.Controls.Add($l1)

  $txtInstall = New-Object System.Windows.Forms.TextBox
  $txtInstall.Location = New-Object System.Drawing.Point(30, 122)
  $txtInstall.Size = New-Object System.Drawing.Size(720, 24)
  $form.Controls.Add($txtInstall)

  $l2 = New-Object System.Windows.Forms.Label
  $l2.Text = "用户目录（配置、词库、控制台放在这里；默认在 %APPDATA%\Rime，普通权限可读写）"
  $l2.AutoSize = $true
  $l2.Location = New-Object System.Drawing.Point(30, 158)
  $form.Controls.Add($l2)

  $txtUser = New-Object System.Windows.Forms.TextBox
  $txtUser.Location = New-Object System.Drawing.Point(30, 180)
  $txtUser.Size = New-Object System.Drawing.Size(720, 24)
  $form.Controls.Add($txtUser)

  $hint = New-Object System.Windows.Forms.Label
  $hint.Text = "提示：点一次「开始一键安装」即可全部自动完成，无需手工步骤；日志会显示在下方并保存到 %TEMP%\weasel-sogou-setup.log。"
  $hint.ForeColor = [System.Drawing.Color]::FromArgb(110, 118, 130)
  $hint.AutoSize = $true
  $hint.Location = New-Object System.Drawing.Point(30, 212)
  $form.Controls.Add($hint)

  $btnStart = New-Object System.Windows.Forms.Button
  $btnStart.Text = "开始一键安装"
  $btnStart.Location = New-Object System.Drawing.Point(30, 242)
  $btnStart.Size = New-Object System.Drawing.Size(200, 42)
  $btnStart.BackColor = [System.Drawing.Color]::FromArgb(47, 107, 255)
  $btnStart.ForeColor = [System.Drawing.Color]::White
  $btnStart.FlatStyle = [System.Windows.Forms.FlatStyle]::Flat
  $btnStart.FlatAppearance.BorderSize = 0
  $btnStart.Font = New-Object System.Drawing.Font("Microsoft YaHei UI", 11, [System.Drawing.FontStyle]::Bold)
  $btnStart.Cursor = [System.Windows.Forms.Cursors]::Hand
  $form.Controls.Add($btnStart)

  $lblStatus = New-Object System.Windows.Forms.Label
  $lblStatus.Text = "准备就绪，点击「开始一键安装」"
  $lblStatus.AutoEllipsis = $true
  $lblStatus.Location = New-Object System.Drawing.Point(248, 254)
  $lblStatus.Size = New-Object System.Drawing.Size(502, 22)
  $lblStatus.ForeColor = [System.Drawing.Color]::FromArgb(60, 68, 82)
  $form.Controls.Add($lblStatus)

  $bar = New-Object System.Windows.Forms.ProgressBar
  $bar.Location = New-Object System.Drawing.Point(30, 296)
  $bar.Size = New-Object System.Drawing.Size(720, 14)
  $bar.Minimum = 0
  $bar.Maximum = 100
  $bar.Value = 0
  $form.Controls.Add($bar)

  $txtLog = New-Object System.Windows.Forms.RichTextBox
  $txtLog.Location = New-Object System.Drawing.Point(30, 322)
  $txtLog.Size = New-Object System.Drawing.Size(720, 296)
  $txtLog.ReadOnly = $true
  $txtLog.BackColor = [System.Drawing.Color]::FromArgb(30, 32, 40)
  $txtLog.ForeColor = [System.Drawing.Color]::FromArgb(214, 222, 235)
  $txtLog.Font = New-Object System.Drawing.Font("Consolas", 9)
  $txtLog.BorderStyle = [System.Windows.Forms.BorderStyle]::FixedSingle
  $txtLog.DetectUrls = $false
  $txtLog.WordWrap = $true
  $form.Controls.Add($txtLog)

  $foot = New-Object System.Windows.Forms.Label
  $foot.Text = "开源地址 github.com/flooding/weasel-sogou · 本程序只读写本机文件，不联网上传任何内容"
  $foot.ForeColor = [System.Drawing.Color]::FromArgb(140, 146, 156)
  $foot.AutoSize = $true
  $foot.Location = New-Object System.Drawing.Point(30, 630)
  $form.Controls.Add($foot)

  $Script:Form = $form
  $Script:TxtLog = $txtLog
  $Script:LblStatus = $lblStatus
  $Script:Bar = $bar

  # ---- 初始值 ----
  $existing = Find-Weasel
  if ($existing) { $txtInstall.Text = $existing } else { $txtInstall.Text = Get-DefaultInstallDir }
  $regUser = ""
  try { $regUser = [string](Get-ItemProperty -Path "HKCU:\SOFTWARE\Rime\Weasel" -ErrorAction SilentlyContinue).RimeUserDir } catch {}
  if ($existing -and $regUser) { $txtUser.Text = $regUser } else { $txtUser.Text = (Join-Path $env:APPDATA "Rime") }

  Write-UiLog ("程序包位置：{0}" -f $Script:Root)
  if ($existing) { Write-UiLog ("检测到本机已安装小狼毫：{0}（将直接写入配置并完成设置）" -f $existing) "ok" }
  else { Write-UiLog "未检测到已安装的小狼毫：点击「开始一键安装」后会先静默安装，再完成全部配置" }
  Write-UiLog "需要管理员权限（用于安装输入法）；若弹出用户账户控制提示，请点「是」。"

  $btnStart.Add_Click({
    $btnStart.Enabled = $false
    $btnStart.Text = "正在安装，请稍候…"
    try {
      Invoke-InstallAll -InstallDirIn $txtInstall.Text.Trim() -UserDirIn $txtUser.Text.Trim()
      $btnStart.Text = "已安装完成（可再次点击修复）"
      [void][System.Windows.Forms.MessageBox]::Show(
        "全部配置完成！`r`n`r`n· 按 Win+空格 切换到「小狼毫」即可打字`r`n· 打字时点候选窗右上角齿轮，或双击桌面「小狼毫控制台」`r`n· 改完短语点「保存并立即生效」即可",
        "小狼毫-搜狗版 · 安装完成",
        [System.Windows.Forms.MessageBoxButtons]::OK,
        [System.Windows.Forms.MessageBoxIcon]::Information)
    } catch {
      $msg = $_.Exception.Message
      Write-UiLog ("安装中断：{0}" -f $msg) "err"
      $btnStart.Text = "重试一键安装"
      [void][System.Windows.Forms.MessageBox]::Show(
        ("安装未完成：`r`n{0}`r`n`r`n详细日志：{1}" -f $msg, $Script:LogFile),
        "小狼毫-搜狗版",
        [System.Windows.Forms.MessageBoxButtons]::OK,
        [System.Windows.Forms.MessageBoxIcon]::Error)
    } finally {
      $btnStart.Enabled = $true
    }
  })

  [void]$form.ShowDialog()
  $form.Dispose()
}

# ================================================================ 入口

if (-not $Silent -and -not $NoElevate -and -not (Test-IsAdmin)) {
  # 非管理员：弹出 UAC 以管理员身份重新启动自己（需要安装输入法）
  try {
    Start-Process -FilePath "powershell.exe" -Verb RunAs -ArgumentList ('-NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File "{0}"' -f $PSCommandPath)
  } catch {
    try {
      Add-Type -AssemblyName System.Windows.Forms
      [void][System.Windows.Forms.MessageBox]::Show("安装小狼毫输入法需要管理员权限。请重新运行并在弹出的提示中点「是」。", "小狼毫-搜狗版", [System.Windows.Forms.MessageBoxButtons]::OK, [System.Windows.Forms.MessageBoxIcon]::Warning)
    } catch {}
  }
  exit
}

if ($Silent) {
  $code = 0
  try { Invoke-InstallAll -InstallDirIn $InstallDir -UserDirIn $UserDir }
  catch { Write-UiLog ("失败：{0}" -f $_.Exception.Message) "err"; $code = 1 }
  exit $code
} else {
  Start-Gui
}
