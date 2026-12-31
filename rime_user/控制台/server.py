# -*- coding: utf-8 -*-
"""小狼毫控制台 本地服务（只监听 127.0.0.1，仅依赖 Python 标准库）

目录约定：
    词库\\控制台\\server.py     本文件
    词库\\控制台\\index.html    界面
    词库\\...                   小狼毫用户目录（配置、词典、短语）
启动：pythonw server.py --open    （由 词库\\启动小狼毫控制台.bat 调用）
"""
import os
import re
import sys
import json
import time
import shutil
import zipfile
import hashlib
import threading
import subprocess
import traceback
import webbrowser
from http.server import ThreadingHTTPServer, BaseHTTPRequestHandler

PORT = int(os.environ.get("WEASEL_CONSOLE_PORT") or "18765")  # 可用环境变量改端口（测试用）
HOST = "127.0.0.1"
CREATE_NO_WINDOW = 0x08000000


def _sys_exe(name):
    """取系统工具的绝对路径，避免 PATH 被精简时找不到 tasklist/taskkill。"""
    root = os.environ.get("SystemRoot") or os.environ.get("WINDIR") or r"C:\Windows"
    p = os.path.join(root, "System32", name)
    return p if os.path.exists(p) else name


TASKLIST = _sys_exe("tasklist.exe")
TASKKILL = _sys_exe("taskkill.exe")

CONSOLE_DIR = os.path.dirname(os.path.abspath(__file__))
USER_DIR = os.path.dirname(CONSOLE_DIR)


def _find_install_dir():
    """定位小狼毫程序目录：注册表（安装时写入）优先，其次相对位置，最后常见安装路径。
    用户目录可以放在任意位置（如 %APPDATA%\\Rime），不再假设它是 安装目录\\词库。"""
    try:
        import winreg
        for root, sub in ((winreg.HKEY_LOCAL_MACHINE, r"SOFTWARE\WOW6432Node\Rime\Weasel"),
                          (winreg.HKEY_LOCAL_MACHINE, r"SOFTWARE\Rime\Weasel"),
                          (winreg.HKEY_CURRENT_USER, r"SOFTWARE\Rime\Weasel")):
            try:
                with winreg.OpenKey(root, sub) as k:
                    for name in ("WeaselRoot", "InstallDir"):
                        try:
                            v, _ = winreg.QueryValueEx(k, name)
                        except OSError:
                            continue
                        if not v or not os.path.isdir(v):
                            continue
                        if os.path.exists(os.path.join(v, "WeaselDeployer.exe")):
                            return v
                        sub2 = os.path.join(v, "weasel-0.18.0")
                        if os.path.exists(os.path.join(sub2, "WeaselDeployer.exe")):
                            return sub2
            except OSError:
                pass
    except Exception:
        pass
    rel = os.path.dirname(USER_DIR)
    if os.path.exists(os.path.join(rel, "WeaselDeployer.exe")):
        return rel
    for base in (os.environ.get("ProgramFiles", r"C:\Program Files"),
                 os.environ.get("ProgramFiles(x86)", r"C:\Program Files (x86)")):
        for sub in ("weasel-0.18.0", ""):
            cand = os.path.join(base, "Rime", sub) if sub else os.path.join(base, "Rime")
            if os.path.exists(os.path.join(cand, "WeaselDeployer.exe")):
                return cand
    return rel


INSTALL_DIR = _find_install_dir()

WEASEL_CUSTOM = os.path.join(USER_DIR, "weasel.custom.yaml")
DEFAULT_CUSTOM = os.path.join(USER_DIR, "default.custom.yaml")
SIMP_CUSTOM = os.path.join(USER_DIR, "luna_pinyin_simp.custom.yaml")
CUSTOM_PHRASE = os.path.join(USER_DIR, "custom_phrase.txt")
SOGOU_PHRASE = os.path.join(USER_DIR, "sogou_phrase.txt")
LAST_PICK = os.path.join(USER_DIR, "last_pick.txt")
BLOCKED = os.path.join(USER_DIR, "blocked_candidates.txt")
SYMBOLS_DICT = os.path.join(USER_DIR, "sogou_symbols.dict.yaml")
USER_DICT = os.path.join(USER_DIR, "sogou_user.dict.yaml")
USERDB_DIR = os.path.join(USER_DIR, "luna_pinyin.userdb")

DEPLOYER_EXE = os.path.join(INSTALL_DIR, "WeaselDeployer.exe")
SERVER_EXE = os.path.join(INSTALL_DIR, "WeaselServer.exe")

# 本机原有备份位置（存在则沿用旧文件名，保持行为不变）；其它电脑自动改用 用户目录\备份
LEGACY_BACKUP_DIR = r"H:\WorkBuddyData\workspace\2026-12-25-10-31-59\小狼毫备份"
LEGACY_BACKUP_NAME = "weasel_rime_backup_20261225.zip"
# 本机原有 OneDrive 目录（存在则沿用）；其它电脑按环境变量 / 用户目录自动探测
LEGACY_ONEDRIVE_DIR = r"E:\OneDrive\临时文件\OneDrive\小狼毫备份"


def _backup_dir():
    if os.path.isdir(LEGACY_BACKUP_DIR):
        return LEGACY_BACKUP_DIR
    return os.path.join(USER_DIR, "备份")


def _onedrive_dir():
    """返回 OneDrive 下用于存放备份的目录（不保证已存在）；检测不到返回空串。"""
    if os.path.isdir(os.path.dirname(LEGACY_ONEDRIVE_DIR)):
        return LEGACY_ONEDRIVE_DIR
    for env in ("OneDrive", "OneDriveConsumer", "OneDriveCommercial"):
        root = os.environ.get(env)
        if root and os.path.isdir(root):
            return os.path.join(root, "小狼毫备份")
    root = os.path.join(os.path.expanduser("~"), "OneDrive")
    if os.path.isdir(root):
        return os.path.join(root, "小狼毫备份")
    return ""


def backup_paths():
    """返回 (备份目录, 备份 zip 路径, OneDrive 目录, OneDrive zip 路径)。"""
    bdir = _backup_dir()
    name = LEGACY_BACKUP_NAME if bdir == LEGACY_BACKUP_DIR else ("weasel_rime_backup_%s.zip" % time.strftime("%Y%m%d"))
    bzip = os.path.join(bdir, name)
    odir = _onedrive_dir()
    ozip = os.path.join(odir, name) if odir else ""
    return bdir, bzip, odir, ozip

INDEX_HTML = os.path.join(CONSOLE_DIR, "index.html")
ERROR_LOG = os.path.join(CONSOLE_DIR, "server_error.log")

# 会打进换机备份包的用户文件（相对 词库 目录）
RIME_FILES = [
    "default.custom.yaml", "weasel.custom.yaml", "luna_pinyin_simp.custom.yaml",
    "luna_pinyin.extended.dict.yaml", "sogou_user.dict.yaml", "sogou_symbols.dict.yaml",
    "custom_phrase.txt", "sogou_phrase.txt", "last_pick.txt", "rime.lua",
    "编辑自定义短语.bat", "启动小狼毫控制台.bat",
]
RIME_DIRS = ["luna_pinyin.userdb", "english.userdb", "blocked_candidates.txt", "state", "控制台"]
CONSOLE_SKIP = {".edge-profile", "__pycache__"}

# ---------------------------------------------------------------- 基础读写

def read_text(path):
    # 统一按 \n 读入：有的配置文件原来是 CRLF，混用会让按行正则匹配失败
    with open(path, "r", encoding="utf-8") as f:
        return f.read().replace("\r\n", "\n")


def write_text(path, text):
    tmp = path + ".tmp"
    with open(tmp, "w", encoding="utf-8", newline="\n") as f:
        f.write(text)
    os.replace(tmp, path)


def _edit(path, fn):
    text = read_text(path)
    new = fn(text)
    if new is not None and new != text:
        write_text(path, new)


# ---------------------------------------------------------------- YAML 文本级修改

def set_scalar(text, key, value):
    """把 `key: 值` 的值替换掉，保留缩进、引号写法与行尾注释。找不到键报错。"""
    # 注意：缩进与尾部只能用 [ \t]，不能用 \s（\s 会吞掉换行把下一行拼进来）
    pat = re.compile(r'^([ \t]*)("?' + re.escape(key) + r'"?)([ \t]*:[ \t]*)([^#\r\n]*?)([ \t]*(?:#[^\r\n]*)?)$', re.M)
    m = pat.search(text)
    if not m:
        raise ValueError("未在配置中找到 " + key)
    return text[:m.start()] + m.group(1) + m.group(2) + m.group(3) + str(value) + m.group(5) + text[m.end():]


def get_scalar(text, key):
    pat = re.compile(r'^[ \t]*"?' + re.escape(key) + r'"?[ \t]*:[ \t]*([^#\r\n]+)', re.M)
    m = pat.search(text)
    return m.group(1).strip() if m else None


def toggle_rule(text, needle, enable, prefix_ok=None):
    """按行启用/停用规则（整行注释与取消注释）。needle 必须唯一命中一行规则。"""
    lines = text.split("\n")
    hit = 0
    for i, ln in enumerate(lines):
        s = ln.strip()
        commented = s.startswith("#")
        body = s[1:].strip() if commented else s
        if not body.startswith("- "):
            continue
        if needle not in body:
            continue
        if prefix_ok and not body.startswith(prefix_ok):
            continue
        hit += 1
        indent = ln[: len(ln) - len(ln.lstrip())]
        lines[i] = (indent + body) if enable else (indent + "# " + body)
    if hit == 0:
        raise ValueError("未找到规则：" + needle)
    if hit > 1:
        raise ValueError("规则不唯一（%d 处）：%s" % (hit, needle))
    return "\n".join(lines)


def get_rule(text, needle, prefix_ok=None):
    for ln in text.split("\n"):
        s = ln.strip()
        commented = s.startswith("#")
        body = s[1:].strip() if commented else s
        if body.startswith("- ") and needle in body and (not prefix_ok or body.startswith(prefix_ok)):
            return not commented
    return None


def set_switch_keys(text, enable):
    pat = re.compile(r'^([ \t]*Shift_[LR][ \t]*:[ \t]*)(\S+)([ \t]*(?:#[^\r\n]*)?)$', re.M)
    val = "commit_code" if enable else "noop"
    n = 0

    def repl(m):
        nonlocal n
        n += 1
        return m.group(1) + val + m.group(3)

    new = pat.sub(repl, text)
    if n == 0:
        raise ValueError("未找到 Shift 切换配置")
    return new


def get_shift_keys(text):
    m = re.search(r'^\s*Shift_L\s*:\s*(\S+)', text, re.M)
    return bool(m and m.group(1) == "commit_code")


# ---------------------------------------------------------------- 规则表

FUZZY_RULES = {
    "zh": ["derive/^([zcs])h/$1/", "derive/^([zcs])([^h])/$1h$2/"],
    "en": ["derive/([ei])n$/$1ng/", "derive/([ei])ng$/$1n/"],
    "an": ["derive/^(.*)an$/$1ang/", "derive/^(.*)ang$/$1an/"],
}
ABBREV_RULES = ["abbrev/^([a-z]).+$/$1/", "abbrev/^([zcs]h).+$/$1/"]
TYPO_RULES = {
    "gn": "derive/([aeiou])ng$/$1gn/correction",
    "mg": "derive/([aeiou])ng$/$1mg/correction",
    "iou": "derive/iu$/iou/correction",
    "uei": "derive/ui$/uei/correction",
    "uen": "derive/un$/uen/correction",
}
THEMES = [
    {"id": "sogou_dark", "name": "搜狗暗色", "desc": "深灰底 · 白字 · 橙色高亮（默认）"},
    {"id": "sogou_light", "name": "搜狗浅色", "desc": "浅白底 · 深字 · 橙色高亮"},
    {"id": "sogou_night", "name": "搜狗深蓝", "desc": "深蓝底 · 浅字 · 橙色高亮"},
]


# ---------------------------------------------------------------- 读取状态

def _deploy_snapshot():
    with _lock:
        last = dict(_deploy["last"]) if _deploy["last"] else None
        return {"running": _deploy["running"], "pending": _deploy["pending"], "last": last}


def read_settings():
    d = read_text(DEFAULT_CUSTOM)
    w = read_text(WEASEL_CUSTOM)
    s = read_text(SIMP_CUSTOM)
    try:
        page_size = int(get_scalar(d, "menu/page_size") or 10)
    except ValueError:
        page_size = 10
    try:
        font_point = int(float(get_scalar(w, "style/font_point") or 15))
    except ValueError:
        font_point = 15
    return {
        "page_size": page_size,
        "shift_toggle": get_shift_keys(d),
        "shift_space": bool(get_rule(d, "accept: Shift+space")),
        "ctrl_period": bool(get_rule(d, "accept: Control+period")),
        "horizontal": (get_scalar(w, "style/horizontal") or "false").lower() == "true",
        "font_point": font_point,
        "theme": get_scalar(w, "style/color_scheme") or "sogou_dark",
        "abbrev": bool(get_rule(s, ABBREV_RULES[0], "- ")),
        "fuzzy": {k: bool(get_rule(s, v[0], "- ")) for k, v in FUZZY_RULES.items()},
        "typo": {k: bool(get_rule(s, v, "- ")) for k, v in TYPO_RULES.items()},
    }


def parse_custom_phrases():
    text = read_text(CUSTOM_PHRASE)
    items, bad = [], []
    for i, ln in enumerate(text.split("\n"), 1):
        s = ln.strip()
        if not s or s.startswith("#"):
            continue
        parts = s.split("\t")
        if len(parts) == 3 and parts[0].strip() and parts[1].strip() and parts[2].strip().isdigit():
            items.append({"line": i, "phrase": parts[0].strip(), "code": parts[1].strip(),
                          "weight": int(parts[2].strip()), "raw": ln})
        else:
            bad.append({"line": i, "raw": ln})
    return items, bad


SOGOU_RE = re.compile(r'^([^,=]+),(\d+)=(.*)$')


def parse_sogou_phrases():
    text = read_text(SOGOU_PHRASE)
    items, bad = [], []
    for i, ln in enumerate(text.split("\n"), 1):
        s = ln.strip()
        if not s or s.startswith(";") or s.startswith("#"):
            continue
        m = SOGOU_RE.match(s)
        if m:
            content = m.group(3)
            items.append({"line": i, "code": m.group(1).strip(), "order": int(m.group(2)),
                          "content": content, "dynamic": content.startswith("#"),
                          "raw": ln})
        else:
            bad.append({"line": i, "raw": ln})
    return items, bad


def parse_last_pick():
    text = read_text(LAST_PICK) if os.path.exists(LAST_PICK) else ""
    items = []
    for i, ln in enumerate(text.split("\n"), 1):
        s = ln.strip()
        if not s or s.startswith("#"):
            continue
        parts = ln.split("\t")
        if len(parts) >= 2 and parts[0].strip():
            items.append({"line": i, "text": parts[0].strip(), "pick": parts[1].strip()})
    return items


def parse_symbols():
    text = read_text(SYMBOLS_DICT)
    items = []
    for ln in text.split("\n"):
        s = ln.strip()
        if not s or s.startswith("#") or s in ("---", "..."):
            continue
        parts = ln.split("\t")
        if len(parts) == 3 and parts[2].strip().isdigit() and not parts[0].strip().endswith(":"):
            items.append({"sym": parts[0].strip(), "code": parts[1].strip(), "weight": int(parts[2].strip())})
    return items


_stat_cache = {}


def _count_dict_rows(path):
    st = os.stat(path)
    key = (path, st.st_mtime_ns, st.st_size)
    if key in _stat_cache:
        return _stat_cache[key]
    n = 0
    with open(path, "r", encoding="utf-8", errors="replace") as f:
        in_header = True
        for ln in f:
            if in_header:
                if ln.strip() == "...":
                    in_header = False
                continue
            s = ln.strip()
            if s and not s.startswith("#") and "\t" in ln:
                n += 1
    _stat_cache[key] = n
    return n


def _dir_size(path):
    total, files = 0, 0
    if os.path.isdir(path):
        for root, _dirs, fns in os.walk(path):
            for fn in fns:
                try:
                    total += os.path.getsize(os.path.join(root, fn))
                    files += 1
                except OSError:
                    pass
    return total, files


def read_sync_dir():
    """读取 installation.yaml 里的 sync_dir（小狼毫「用户资料同步」写入的目录）。"""
    p = os.path.join(USER_DIR, "installation.yaml")
    try:
        with open(p, encoding="utf-8", errors="replace") as f:
            for line in f:
                s = line.strip()
                if s.startswith("sync_dir:"):
                    v = s.split(":", 1)[1].strip().strip('"').strip("'")
                    return v.replace("\\\\", "\\")
    except Exception:
        pass
    return ""


def read_state():
    settings = read_settings()
    custom, custom_bad = parse_custom_phrases()
    sogou, sogou_bad = parse_sogou_phrases()
    last_pick = parse_last_pick()
    symbols = parse_symbols()
    sync_dir = read_sync_dir()
    if not sync_dir:
        sync_dir = os.path.join(USER_DIR, "sync")

    db_size, db_files = _dir_size(USERDB_DIR)
    bdir, bzip, odir, ozip = backup_paths()
    bk = {"path": bzip, "exists": os.path.exists(bzip),
          "size": os.path.getsize(bzip) if os.path.exists(bzip) else 0,
          "mtime": time.strftime("%m-%d %H:%M", time.localtime(os.path.getmtime(bzip))) if os.path.exists(bzip) else "",
          "onedrive": ozip, "onedrive_exists": bool(ozip and os.path.exists(ozip))}

    return {
        "settings": settings,
        "phrases": {"custom": custom, "custom_bad": custom_bad,
                    "sogou": sogou, "sogou_bad": sogou_bad,
                    "raw_custom": read_text(CUSTOM_PHRASE), "raw_sogou": read_text(SOGOU_PHRASE)},
        "last_pick": last_pick,
        "symbols": symbols,
        "themes": THEMES,
        "stats": {
            "user_dict_rows": _count_dict_rows(USER_DICT),
            "symbols": len(symbols),
            "userdb_bytes": db_size,
            "userdb_files": db_files,
            "last_pick": len(last_pick),
            "custom_phrases": len(custom),
            "sogou_phrases": len(sogou),
        },
        "meta": {
            "version": "Weasel 0.18.0 / librime 1.18.0",
            "user_dir": USER_DIR, "install_dir": INSTALL_DIR, "console_dir": CONSOLE_DIR,
            "backup": bk,
            "onedrive_root": odir,
            "onedrive_root_exists": bool(odir) and os.path.isdir(odir),
            "sync_dir": sync_dir, "sync_dir_exists": os.path.isdir(sync_dir),
            "server_running": is_server_running(),
            "deployer_running": is_process_running("WeaselDeployer.exe"),
            "port": PORT,
        },
        "deploy": _deploy_snapshot(),
    }


def is_process_running(name):
    """用系统快照枚举进程，不依赖 PATH 中的 tasklist（pythonw 启动时 PATH 常被精简）。"""
    try:
        import ctypes
        from ctypes import wintypes

        class PROCESSENTRY32W(ctypes.Structure):
            _fields_ = [("dwSize", wintypes.DWORD),
                        ("cntUsage", wintypes.DWORD),
                        ("th32ProcessID", wintypes.DWORD),
                        ("th32DefaultHeapID", ctypes.c_size_t),
                        ("th32ModuleID", wintypes.DWORD),
                        ("cntThreads", wintypes.DWORD),
                        ("th32ParentProcessID", wintypes.DWORD),
                        ("pcPriClassBase", wintypes.LONG),
                        ("dwFlags", wintypes.DWORD),
                        ("szExeFile", wintypes.WCHAR * 260)]

        k32 = ctypes.WinDLL("kernel32", use_last_error=True)
        k32.CreateToolhelp32Snapshot.restype = wintypes.HANDLE
        k32.CreateToolhelp32Snapshot.argtypes = [wintypes.DWORD, wintypes.DWORD]
        k32.Process32FirstW.restype = wintypes.BOOL
        k32.Process32FirstW.argtypes = [wintypes.HANDLE, ctypes.POINTER(PROCESSENTRY32W)]
        k32.Process32NextW.restype = wintypes.BOOL
        k32.Process32NextW.argtypes = [wintypes.HANDLE, ctypes.POINTER(PROCESSENTRY32W)]
        k32.CloseHandle.restype = wintypes.BOOL
        k32.CloseHandle.argtypes = [wintypes.HANDLE]

        snap = k32.CreateToolhelp32Snapshot(0x00000002, 0)
        if not snap or snap == wintypes.HANDLE(-1).value:
            return False
        try:
            entry = PROCESSENTRY32W()
            entry.dwSize = ctypes.sizeof(PROCESSENTRY32W)
            target = name.lower()
            ok = k32.Process32FirstW(snap, ctypes.byref(entry))
            while ok:
                if entry.szExeFile.lower() == target:
                    return True
                ok = k32.Process32NextW(snap, ctypes.byref(entry))
            return False
        finally:
            k32.CloseHandle(snap)
    except Exception:
        try:
            p = subprocess.run([TASKLIST, "/FI", "IMAGENAME eq " + name, "/NH"],
                               capture_output=True, timeout=15, creationflags=CREATE_NO_WINDOW)
            return name.lower() in p.stdout.decode("mbcs", "ignore").lower()
        except Exception:
            return False


def is_server_running():
    return is_process_running("WeaselServer.exe")


# ---------------------------------------------------------------- 部署 / 重启

_lock = threading.Lock()
_deploy = {"running": False, "pending": False, "last": None}


def request_deploy():
    with _lock:
        _deploy["pending"] = True
        if _deploy["running"]:
            return
        _deploy["running"] = True
    threading.Thread(target=_deploy_loop, daemon=True).start()


def _deploy_loop():
    while True:
        with _lock:
            if not _deploy["pending"]:
                _deploy["running"] = False
                return
            _deploy["pending"] = False
        res = do_deploy()
        with _lock:
            _deploy["last"] = res


def do_deploy():
    t0 = time.time()
    res = {"ok": False, "elapsed": 0.0, "msg": "", "time": time.strftime("%H:%M:%S")}
    build_yaml = os.path.join(USER_DIR, "build", "default.yaml")
    try:
        before = os.path.getmtime(build_yaml) if os.path.exists(build_yaml) else 0
        if not os.path.exists(DEPLOYER_EXE):
            raise RuntimeError("找不到 WeaselDeployer.exe")
        p = subprocess.run([DEPLOYER_EXE, "/deploy"], cwd=INSTALL_DIR, timeout=300,
                           stdin=subprocess.DEVNULL, capture_output=True, creationflags=CREATE_NO_WINDOW)
        rc = p.returncode
        if rc != 0:
            # 直接调用失败时，改由全新的短生命周期子进程（deploy_helper.py）再调用一次兜底。
            helper = os.path.join(CONSOLE_DIR, "deploy_helper.py")
            h = subprocess.run([sys.executable, helper], cwd=CONSOLE_DIR, timeout=300,
                               stdin=subprocess.DEVNULL, capture_output=True, creationflags=CREATE_NO_WINDOW)
            if h.returncode == 0:
                rc = 0
            else:
                rc = h.returncode
        after = os.path.getmtime(build_yaml) if os.path.exists(build_yaml) else 0
        ok = (rc == 0) or (after > before)
        res["ok"] = bool(ok)
        res["msg"] = "部署完成" if ok else ("部署返回码 %s" % rc)
        # 重启输入法服务，让 Lua 短语/选词记忆/新配置重新加载
        subprocess.run([TASKKILL, "/IM", "WeaselServer.exe", "/F"], timeout=20,
                       capture_output=True, creationflags=CREATE_NO_WINDOW)
        time.sleep(0.8)
        subprocess.Popen([SERVER_EXE], cwd=INSTALL_DIR,
                         creationflags=0x00000008 | 0x00000200, close_fds=True)
        time.sleep(2.5)
        if is_server_running():
            res["msg"] += "，服务已重启"
        else:
            res["ok"] = False
            res["msg"] += "；警告：服务未检测到"
    except Exception as e:
        res["ok"] = False
        res["msg"] = "部署失败：" + str(e)
    res["elapsed"] = round(time.time() - t0, 1)
    return res


# ---------------------------------------------------------------- 修改设置

def apply_setting(key, value):
    """返回给用户看的提示语；校验不通过抛 ValueError。"""
    if key == "page_size":
        v = int(value)
        if not 1 <= v <= 10:
            raise ValueError("每页候选数量应为 1~10（10 项时第 10 项用 0 键选）")
        _edit(DEFAULT_CUSTOM, lambda t: set_scalar(t, "menu/page_size", v))
        return "每页候选数已设为 %d" % v

    if key == "shift_toggle":
        on = bool(value)
        _edit(DEFAULT_CUSTOM, lambda t: set_switch_keys(t, on))
        return "Shift 切换中英文已" + ("开启" if on else "关闭")

    if key == "shift_space":
        on = bool(value)
        _edit(DEFAULT_CUSTOM, lambda t: toggle_rule(t, "accept: Shift+space", on))
        return "Shift+空格 全/半角已" + ("开启" if on else "关闭")

    if key == "ctrl_period":
        on = bool(value)
        _edit(DEFAULT_CUSTOM, lambda t: toggle_rule(t, "accept: Control+period", on))
        return "Ctrl+. 中英标点已" + ("开启" if on else "关闭")

    if key == "horizontal":
        on = bool(value)
        _edit(WEASEL_CUSTOM, lambda t: set_scalar(t, "style/horizontal", "true" if on else "false"))
        return "候选排列已改为" + ("横排" if on else "竖排")

    if key == "font_point":
        v = int(value)
        if not 12 <= v <= 22:
            raise ValueError("字号范围 12~22")
        def _f(t):
            t = set_scalar(t, "style/font_point", v)
            t = set_scalar(t, "style/label_font_point", v)
            return t
        _edit(WEASEL_CUSTOM, _f)
        return "候选字号已设为 %d" % v

    if key == "theme":
        v = str(value)
        if v not in [t["id"] for t in THEMES]:
            raise ValueError("未知主题")
        def _f(t):
            t = set_scalar(t, "style/color_scheme", v)
            t = set_scalar(t, "style/color_scheme_dark", v)
            return t
        _edit(WEASEL_CUSTOM, _f)
        return "配色已切换为 " + next(t["name"] for t in THEMES if t["id"] == v)

    if key == "abbrev":
        on = bool(value)
        def _f(t):
            for r in ABBREV_RULES:
                t = toggle_rule(t, r, on)
            return t
        _edit(SIMP_CUSTOM, _f)
        return "首字母简拼已" + ("开启" if on else "关闭（单字母输入将不再带出高频字）")

    if key.startswith("fuzzy."):
        g = key.split(".", 1)[1]
        if g not in FUZZY_RULES:
            raise ValueError("未知模糊音分组")
        on = bool(value)
        def _f(t):
            for r in FUZZY_RULES[g]:
                t = toggle_rule(t, r, on)
            return t
        _edit(SIMP_CUSTOM, _f)
        names = {"zh": "平翘舌（zh/ch/sh ↔ z/c/s）", "en": "前后鼻音（en/eng、in/ing）", "an": "an/ang（含 ian/iang、uan/uang）"}
        return "模糊音 " + names[g] + " 已" + ("开启" if on else "关闭")

    if key.startswith("typo."):
        g = key.split(".", 1)[1]
        if g not in TYPO_RULES:
            raise ValueError("未知纠错项")
        on = bool(value)
        _edit(SIMP_CUSTOM, lambda t: toggle_rule(t, TYPO_RULES[g], on))
        return "拼音纠错 %s 已%s" % (g, "开启" if on else "关闭")

    raise ValueError("不支持的设置项：" + str(key))


# ---------------------------------------------------------------- 短语增删改

def _lines_of(path):
    text = read_text(path)
    return text, text.split("\n")


def _join_lines(text, lines):
    # 保持原文件结尾是否有换行
    ended = text.endswith("\n")
    out = "\n".join(lines)
    if ended and not out.endswith("\n"):
        out += "\n"
    return out


def phrase_custom(action, data):
    text, lines = _lines_of(CUSTOM_PHRASE)
    line = int(data.get("line") or 0)
    if action == "add":
        phrase = str(data.get("phrase", "")).strip()
        code = str(data.get("code", "")).strip()
        weight = str(data.get("weight", "100")).strip()
        if not phrase:
            raise ValueError("短语不能为空")
        if "\t" in phrase or "\n" in phrase:
            raise ValueError("短语不能包含 Tab 或换行")
        if not re.match(r'^[a-z]{1,12}$', code):
            raise ValueError("编码只能用小写字母 a~z（1~12 位）")
        if not weight.isdigit():
            raise ValueError("权重必须是数字")
        new_line = "%s\t%s\t%s" % (phrase, code, weight)
        if text and not text.endswith("\n"):
            text += "\n"
        text += new_line + "\n"
        write_text(CUSTOM_PHRASE, text)
        return "已添加固定短语：%s → %s" % (new_line.replace("\t", " / "), code)
    if action == "update":
        if line < 1 or line > len(lines):
            raise ValueError("行号无效，请刷新")
        if str(lines[line - 1]) != str(data.get("raw", lines[line - 1])):
            raise ValueError("该行已被外部修改，请刷新后重试")
        phrase = str(data.get("phrase", "")).strip()
        code = str(data.get("code", "")).strip()
        weight = str(data.get("weight", "100")).strip()
        if not phrase or "\t" in phrase or "\n" in phrase:
            raise ValueError("短语不能为空，且不能含 Tab/换行")
        if not re.match(r'^[a-z]{1,12}$', code):
            raise ValueError("编码只能用小写字母 a~z（1~12 位）")
        if not weight.isdigit():
            raise ValueError("权重必须是数字")
        lines[line - 1] = "%s\t%s\t%s" % (phrase, code, weight)
        write_text(CUSTOM_PHRASE, _join_lines(text, lines))
        return "已修改固定短语（第 %d 行）" % line
    if action == "delete":
        if line < 1 or line > len(lines):
            raise ValueError("行号无效，请刷新")
        if str(lines[line - 1]) != str(data.get("raw", lines[line - 1])):
            raise ValueError("该行已被外部修改，请刷新后重试")
        del lines[line - 1]
        write_text(CUSTOM_PHRASE, _join_lines(text, lines))
        return "已删除固定短语（第 %d 行）" % line
    raise ValueError("未知操作")


def phrase_sogou(action, data):
    text, lines = _lines_of(SOGOU_PHRASE)
    line = int(data.get("line") or 0)
    if action in ("add", "update"):
        code = str(data.get("code", "")).strip()
        order = str(data.get("order", "1")).strip()
        content = str(data.get("content", "")).strip()
        if not re.match(r'^[A-Za-z][A-Za-z0-9]{0,11}$', code):
            raise ValueError("编码只能由英文字母开头（可含数字，共 1~12 位）")
        if not order.isdigit():
            raise ValueError("排序必须是数字（越小越靠前）")
        if not content:
            raise ValueError("内容不能为空")
        if "\n" in content:
            raise ValueError("内容不能含换行")
        new_line = "%s,%s=%s" % (code, order, content)
        if action == "add":
            if text and not text.endswith("\n"):
                text += "\n"
            text += new_line + "\n"
            write_text(SOGOU_PHRASE, text)
            return "已添加搜狗短语：%s" % new_line
        if line < 1 or line > len(lines):
            raise ValueError("行号无效，请刷新")
        if str(lines[line - 1]) != str(data.get("raw", lines[line - 1])):
            raise ValueError("该行已被外部修改，请刷新后重试")
        lines[line - 1] = new_line
        write_text(SOGOU_PHRASE, _join_lines(text, lines))
        return "已修改搜狗短语（第 %d 行）" % line
    if action == "delete":
        if line < 1 or line > len(lines):
            raise ValueError("行号无效，请刷新")
        if str(lines[line - 1]) != str(data.get("raw", lines[line - 1])):
            raise ValueError("该行已被外部修改，请刷新后重试")
        del lines[line - 1]
        write_text(SOGOU_PHRASE, _join_lines(text, lines))
        return "已删除搜狗短语（第 %d 行）" % line
    raise ValueError("未知操作")


def phrase_raw(kind, text):
    """整篇保存两份短语文件的原文（控制台“原文编辑”模式）。"""
    if kind not in ("custom", "sogou"):
        raise ValueError("未知短语类型")
    if not isinstance(text, str):
        raise ValueError("内容格式错误")
    text = text.replace("\r\n", "\n").replace("\r", "\n")
    if "\x00" in text:
        raise ValueError("内容包含非法空字符")
    if len(text.encode("utf-8")) > 2 * 1024 * 1024:
        raise ValueError("内容超过 2 MB，请检查是否粘贴了无关内容")
    if text and not text.endswith("\n"):
        text += "\n"
    write_text(CUSTOM_PHRASE if kind == "custom" else SOGOU_PHRASE, text)
    if kind == "custom":
        items, bad = parse_custom_phrases()
        msg = "已保存固定短语原文并开始生效（有效 %d 条）" % len(items)
        if bad:
            msg += "；注意有 %d 行格式无法识别（第 %s 行），这些行不会生效" % (
                len(bad), "、".join(str(b["line"]) for b in bad[:8]))
    else:
        items, bad = parse_sogou_phrases()
        msg = "已保存搜狗短语原文并开始生效（有效 %d 条）" % len(items)
        if bad:
            msg += "；注意有 %d 行格式无法识别（第 %s 行），这些行不会生效" % (
                len(bad), "、".join(str(b["line"]) for b in bad[:8]))
    return msg


# ---------------------------------------------------------------- 选词记忆

def lastpick_op(action, data):
    if not os.path.exists(LAST_PICK):
        return "暂无选词记忆"
    text = read_text(LAST_PICK)
    lines = text.split("\n")
    if action == "clear":
        comment = [ln for ln in lines if ln.strip().startswith("#")]
        if not comment:
            comment = ["# 小狼毫 最近选词记忆（自动生成）：每行 输入串<Tab>上次选中的候选文字"]
        write_text(LAST_PICK, "\n".join(comment) + "\n")
        return "已清空全部选词记忆"
    if action == "delete":
        line = int(data.get("line") or 0)
        if line < 1 or line > len(lines):
            raise ValueError("行号无效，请刷新")
        del lines[line - 1]
        write_text(LAST_PICK, "\n".join(lines).rstrip("\n") + "\n")
        return "已删除该条记忆"
    raise ValueError("未知操作")


# ---------------------------------------------------------------- 一键恢复初始状态
# 对齐搜狗【属性设置-拼音】→ 基础词库 →「一键恢复初始状态」：
# 官方说明为「将同时清空用户的中文、英文和网址邮箱词库，都恢复到初始状态」。
# 本机对应关系：中文=luna_pinyin.userdb + last_pick.txt（选词记忆），
#              英文=english.userdb（enable_user_dict 开启后生成），
#              网址邮箱=url_email_user.txt。静态初始词库 url_email_static.txt 不动。

RESTORE_UE_HEADER = "# 网址邮箱词库（自动学习；一行一条完整网址/邮箱，可手动清空恢复初始状态）\n"
RESTORE_LP_HEADER = "# 小狼毫 最近选词记忆（自动生成）：每行 输入串<Tab>上次选中的候选文字\n"
RESTORE_BLOCKED_HEADER = "# 右键删词屏蔽表（每行：输入码<Tab>候选文本；控制台可清空恢复初始状态）\n"


def _restore_backup_dir():
    # 本机沿用 H 盘临时区（禁止写 C 盘）；其它电脑退到用户目录\备份
    base = r"H:\WorkBuddyData\Temp"
    if not os.path.isdir(base):
        base = os.path.join(USER_DIR, "备份")
    d = os.path.join(base, "weasel-restore-" + time.strftime("%Y%m%d-%H%M%S"))
    os.makedirs(d, exist_ok=True)
    return d


def restore_initial_state():
    """清空三类用户词库并回到随包分发的初始状态；旧数据先备份、userdb 只重命名可回滚。"""
    import shutil
    ts = time.strftime("%Y%m%d-%H%M%S")
    bk = _restore_backup_dir()
    ue = os.path.join(USER_DIR, "url_email_user.txt")
    for p in (ue, LAST_PICK, BLOCKED):
        if os.path.exists(p):
            shutil.copy2(p, os.path.join(bk, os.path.basename(p)))
    dbs = []
    for name in ("luna_pinyin.userdb", "english.userdb"):
        p = os.path.join(USER_DIR, name)
        if os.path.isdir(p):
            dbs.append((name, p))
            shutil.copytree(p, os.path.join(bk, name))
    # 停服务释放 userdb 句柄；do_deploy() 内部还会再停一次并负责重启
    subprocess.run([TASKKILL, "/IM", "WeaselServer.exe", "/F"], timeout=20,
                   capture_output=True, creationflags=CREATE_NO_WINDOW)
    time.sleep(0.9)
    # 文件型词库：只留注释头
    write_text(ue, RESTORE_UE_HEADER)
    write_text(BLOCKED, RESTORE_BLOCKED_HEADER)
    # 右键删词的诊断/兜底状态一并清空，避免恢复后残留旧请求
    for name in ("rightclick.log", "highlighted.txt"):
        p = os.path.join(USER_DIR, "state", name)
        if os.path.exists(p):
            shutil.copy2(p, os.path.join(bk, "state_" + name))
            try:
                os.remove(p)
            except OSError:
                pass
    if os.path.exists(LAST_PICK):
        lines = read_text(LAST_PICK).split("\n")
        comment = [ln for ln in lines if ln.strip().startswith("#")] or [RESTORE_LP_HEADER.rstrip("\n")]
        write_text(LAST_PICK, "\n".join(comment) + "\n")
    # 用户词典：重命名为 .bak-<时间戳> 保留可回滚，Rime 重启后自动新建空库
    moved = []
    for name, p in dbs:
        try:
            os.rename(p, p + ".bak-" + ts)
            moved.append(name)
        except OSError:
            # 句柄未释放时退化为清空目录内容，保留目录结构
            for fn in os.listdir(p):
                try:
                    os.remove(os.path.join(p, fn))
                except OSError:
                    pass
            moved.append(name + "(内容清空)")
    res = do_deploy()
    tail = "服务已重启" if is_server_running() else "服务未检测到，请手动重启"
    return ("已恢复初始状态：网址邮箱学习库、选词记忆、右键删词屏蔽表、中文/英文用户词典均已重置（%s）；"
            "旧数据备份在 %s；部署%s；%s" %
            ("、".join(moved) if moved else "无用户词典需清理", bk,
             "成功" if res.get("ok") else "未确认", tail))


# ---------------------------------------------------------------- 备份

def do_backup():
    bdir, bzip, odir, ozip = backup_paths()
    os.makedirs(bdir, exist_ok=True)
    was_running = is_server_running()
    if was_running:
        subprocess.run([TASKKILL, "/IM", "WeaselServer.exe", "/F"], timeout=20,
                       capture_output=True, creationflags=CREATE_NO_WINDOW)
        time.sleep(1.0)
    copied = False
    try:
        keep = []
        if os.path.exists(bzip):
            with zipfile.ZipFile(bzip) as z:
                keep = [(i, z.read(i.filename)) for i in z.infolist()
                        if not i.filename.startswith("rime_user/")]
        # 若备份包所在目录放有最新的 README.txt，则用它替换包内说明（包内没有该条目时补进去）
        readme_path = os.path.join(bdir, "README.txt")
        has_readme = any(info.filename == "README.txt" for info, _ in keep)
        if os.path.isfile(readme_path):
            with open(readme_path, "rb") as f:
                readme_data = f.read()
            if has_readme:
                keep = [(info, readme_data if info.filename == "README.txt" else data)
                        for info, data in keep]
            else:
                zi = zipfile.ZipInfo("README.txt", date_time=time.localtime()[:6])
                zi.compress_type = zipfile.ZIP_DEFLATED
                zi.external_attr = 0o644 << 16
                keep.append((zi, readme_data))
        entries = []
        for f in RIME_FILES:
            p = os.path.join(USER_DIR, f)
            if os.path.isfile(p):
                entries.append(("rime_user/" + f, p))
        for d in RIME_DIRS:
            base = os.path.join(USER_DIR, d)
            if not os.path.isdir(base):
                continue
            for root, dirs, files in os.walk(base):
                dirs[:] = sorted(x for x in dirs if x not in CONSOLE_SKIP)
                for fn in sorted(files):
                    if fn in ("server_error.log",):
                        continue
                    full = os.path.join(root, fn)
                    rel = os.path.relpath(full, USER_DIR).replace("\\", "/")
                    entries.append(("rime_user/" + rel, full))
        tmp = bzip + ".tmp"
        with zipfile.ZipFile(tmp, "w", zipfile.ZIP_DEFLATED, compresslevel=6) as z:
            for info, data in keep:
                zi = zipfile.ZipInfo(info.filename, date_time=time.localtime()[:6])
                zi.compress_type = zipfile.ZIP_DEFLATED
                zi.external_attr = info.external_attr
                z.writestr(zi, data)
            for arc, full in entries:
                z.write(full, arc)
        os.replace(tmp, bzip)
        if odir and os.path.isdir(odir):
            try:
                shutil.copyfile(bzip, ozip)
                copied = True
            except OSError:
                copied = False
    finally:
        if was_running:
            subprocess.Popen([SERVER_EXE], cwd=INSTALL_DIR,
                             creationflags=0x00000008 | 0x00000200, close_fds=True)
            time.sleep(2.0)
    with open(bzip, "rb") as f:
        sha = hashlib.sha256(f.read()).hexdigest()
    return {"ok": True, "size": os.path.getsize(bzip), "sha256": sha,
            "files": len(entries), "onedrive": copied,
            "msg": "备份完成：%s 字节，%d 个文件%s" % (os.path.getsize(bzip), len(entries),
                                                 "，已同步 OneDrive" if copied else "（未找到 OneDrive 目录）")}


# ---------------------------------------------------------------- 打开位置

OPEN_TARGETS = {
    "user_dir": lambda: USER_DIR,
    "install_dir": lambda: INSTALL_DIR,
    "console_dir": lambda: CONSOLE_DIR,
    "backup_dir": lambda: backup_paths()[0],
    "onedrive_dir": lambda: backup_paths()[2] or backup_paths()[0],
    "custom_phrase": lambda: CUSTOM_PHRASE,
    "sogou_phrase": lambda: SOGOU_PHRASE,
    "last_pick": lambda: LAST_PICK,
    "symbols": lambda: SYMBOLS_DICT,
    "deploy_log_dir": lambda: os.path.join(os.environ.get("TEMP", USER_DIR), "rime.weasel"),
}


def open_target(target):
    fn = OPEN_TARGETS.get(target)
    if not fn:
        raise ValueError("未知位置")
    path = fn()
    if not os.path.exists(path):
        raise ValueError("目录或文件不存在：" + path)
    os.startfile(path)
    return path


# ---------------------------------------------------------------- 小狼毫工具（开始菜单功能）

def _shell_launch(exe, args=""):
    """用 ShellExecuteW 打开程序，和双击开始菜单快捷方式等效；需要管理员权限时会弹 UAC。"""
    if not os.path.exists(exe):
        raise ValueError("找不到程序：" + exe)
    import ctypes
    r = ctypes.windll.shell32.ShellExecuteW(None, "open", exe, args or None, INSTALL_DIR, 1)
    if r <= 32:
        raise RuntimeError("启动失败（ShellExecute 返回 %s），可尝试从开始菜单打开" % r)


def _restart_server_only():
    """只重启算法服务（不重新部署）。"""
    if is_server_running():
        subprocess.run([TASKKILL, "/IM", "WeaselServer.exe", "/F"], timeout=20,
                       capture_output=True, creationflags=CREATE_NO_WINDOW)
        time.sleep(0.8)
    subprocess.Popen([SERVER_EXE], cwd=INSTALL_DIR,
                     creationflags=0x00000008 | 0x00000200, close_fds=True)
    time.sleep(2.0)
    return is_server_running()


def tool_action(name):
    """对应开始菜单【小狼毫】文件夹里的各个项目。"""
    if name == "server_start":
        if is_server_running():
            return "小狼毫算法服务已经在运行"
        subprocess.Popen([SERVER_EXE], cwd=INSTALL_DIR,
                         creationflags=0x00000008 | 0x00000200, close_fds=True)
        time.sleep(1.8)
        return "小狼毫算法服务已启动" if is_server_running() else "启动命令已发出，请稍后刷新状态"
    if name == "server_stop":
        if not is_server_running():
            return "小狼毫算法服务本来就没有运行"
        subprocess.run([TASKKILL, "/IM", "WeaselServer.exe", "/F"], timeout=20,
                       capture_output=True, creationflags=CREATE_NO_WINDOW)
        time.sleep(1.0)
        return "小狼毫算法服务已停止" if not is_server_running() else "停止失败：服务仍在运行"
    if name == "server_restart":
        ok = _restart_server_only()
        return "小狼毫算法服务已重启" if ok else "重启命令已发出，但暂未检测到服务"
    if name == "setup":
        _shell_launch(os.path.join(INSTALL_DIR, "WeaselSetup.exe"))
        return "已打开【小狼毫】安装选项窗口（如弹出用户账户控制请点允许）"
    if name == "settings":
        _shell_launch(DEPLOYER_EXE)
        return "已打开【小狼毫】输入法设定窗口"
    if name == "check_update":
        _shell_launch(SERVER_EXE, "/update")
        return "已打开【小狼毫】检查新版本"
    if name == "dict":
        _shell_launch(DEPLOYER_EXE, "/dict")
        return "已打开【小狼毫】用户词典管理"
    if name == "sync":
        _shell_launch(DEPLOYER_EXE, "/sync")
        return "已打开【小狼毫】用户资料同步"
    if name == "readme":
        path = os.path.join(INSTALL_DIR, "README.txt")
        if not os.path.exists(path):
            raise ValueError("找不到说明书：" + path)
        os.startfile(path)
        return "已打开【小狼毫】说明书"
    if name in ("user_dir", "install_dir", "onedrive_dir"):
        p = open_target(name)
        return "已打开：" + p
    raise ValueError("未知工具：" + str(name))


# ---------------------------------------------------------------- HTTP

class Handler(BaseHTTPRequestHandler):
    server_version = "WeaselConsole/1.0"

    def log_message(self, fmt, *args):
        pass

    def _send(self, code, body, ctype="application/json; charset=utf-8"):
        data = body if isinstance(body, bytes) else body.encode("utf-8")
        self.send_response(code)
        self.send_header("Content-Type", ctype)
        self.send_header("Content-Length", str(len(data)))
        self.send_header("Cache-Control", "no-store")
        self.end_headers()
        try:
            self.wfile.write(data)
        except (ConnectionAbortedError, ConnectionResetError, BrokenPipeError):
            pass

    def _json(self, obj, code=200):
        self._send(code, json.dumps(obj, ensure_ascii=False))

    def _read_body(self):
        n = int(self.headers.get("Content-Length") or 0)
        if n <= 0:
            return {}
        raw = self.rfile.read(n)
        try:
            return json.loads(raw.decode("utf-8"))
        except Exception:
            return {}

    def do_GET(self):
        try:
            path = self.path.split("?", 1)[0]
            if path in ("/", "/index.html"):
                with open(INDEX_HTML, "rb") as f:
                    self._send(200, f.read(), "text/html; charset=utf-8")
            elif path == "/api/state":
                self._json(read_state())
            elif path == "/api/status":
                self._json({"deploy": _deploy_snapshot(), "server_running": is_server_running()})
            else:
                self._json({"ok": False, "error": "not found"}, 404)
        except Exception as e:
            self._log_exc()
            self._json({"ok": False, "error": str(e)}, 500)

    def do_POST(self):
        path = self.path.split("?", 1)[0]
        try:
            data = self._read_body()
            if path == "/api/settings":
                msg = apply_setting(data.get("key"), data.get("value"))
                request_deploy()
                self._json({"ok": True, "message": msg, "state": read_state()})
            elif path == "/api/deploy":
                request_deploy()
                self._json({"ok": True, "message": "已开始重新部署并重启服务"})
            elif path == "/api/phrase":
                kind = data.get("kind")
                action = data.get("action")
                if kind == "custom":
                    msg = phrase_custom(action, data)
                elif kind == "sogou":
                    msg = phrase_sogou(action, data)
                else:
                    raise ValueError("未知短语类型")
                request_deploy()
                self._json({"ok": True, "message": msg, "state": read_state()})
            elif path == "/api/phrase_raw":
                msg = phrase_raw(data.get("kind"), data.get("text"))
                request_deploy()
                self._json({"ok": True, "message": msg, "state": read_state()})
            elif path == "/api/tool":
                msg = tool_action(data.get("name"))
                self._json({"ok": True, "message": msg, "state": read_state()})
            elif path == "/api/lastpick":
                msg = lastpick_op(data.get("action"), data)
                request_deploy()
                self._json({"ok": True, "message": msg, "state": read_state()})
            elif path == "/api/restore":
                msg = restore_initial_state()
                self._json({"ok": True, "message": msg, "state": read_state()})
            elif path == "/api/backup":
                res = do_backup()
                res["state"] = read_state()
                self._json(res)
            elif path == "/api/open":
                p = open_target(data.get("target"))
                self._json({"ok": True, "message": "已打开：" + p})
            else:
                self._json({"ok": False, "error": "not found"}, 404)
        except ValueError as e:
            self._json({"ok": False, "error": str(e)}, 400)
        except Exception as e:
            self._log_exc()
            self._json({"ok": False, "error": str(e)}, 500)

    def _log_exc(self):
        try:
            with open(ERROR_LOG, "a", encoding="utf-8") as f:
                f.write("\n[%s] %s\n%s\n" % (time.strftime("%Y-%m-%d %H:%M:%S"), self.path,
                                             traceback.format_exc()))
        except Exception:
            pass


def _find_edge():
    pf86 = os.environ.get("ProgramFiles(x86)", r"C:\Program Files (x86)")
    pf = os.environ.get("ProgramFiles", r"C:\Program Files")
    local = os.environ.get("LOCALAPPDATA", "")
    for base in (pf86, pf, local):
        if base:
            p = os.path.join(base, "Microsoft", "Edge", "Application", "msedge.exe")
            if os.path.exists(p):
                return p
    return ""


def open_window():
    url = "http://127.0.0.1:%d/" % PORT
    try:
        exe = _find_edge()
        if exe:
            subprocess.Popen([exe, "--app=" + url.rstrip("/"),
                              "--user-data-dir=" + os.path.join(CONSOLE_DIR, ".edge-profile"),
                              "--window-size=1180,840", "--no-first-run"],
                             close_fds=True, creationflags=0x00000008)
        else:
            webbrowser.open(url)
    except Exception:
        webbrowser.open(url)


class ConsoleServer(ThreadingHTTPServer):
    # 必须允许复用地址：否则服务被结束/崩溃后，端口处于 TIME_WAIT 的 1~2 分钟内
    # 重新启动会绑定失败，脚本会误以为“已有实例”直接退出（表现为点了打不开控制台）。
    # 多开由 main() 里的 connect 探测兜住：已有实例在监听时不会走到 bind。
    allow_reuse_address = True


def main():
    open_now = "--open" in sys.argv
    import socket
    already = False
    try:
        with socket.create_connection((HOST, PORT), timeout=0.8):
            already = True
    except OSError:
        already = False
    if already:
        # 已有实例在运行：只负责把窗口调出来
        if open_now:
            open_window()
        return
    try:
        httpd = ConsoleServer((HOST, PORT), Handler)
    except OSError:
        if open_now:
            open_window()
        return
    if open_now:
        threading.Timer(0.5, open_window).start()
    try:
        httpd.serve_forever()
    except KeyboardInterrupt:
        pass


if __name__ == "__main__":
    main()
