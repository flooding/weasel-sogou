# -*- coding: utf-8 -*-
"""在全新的短生命周期进程里调用 WeaselDeployer.exe /deploy，退出码原样返回。
用法：python(w) deploy_helper.py    （由控制台 server.py 的 do_deploy 在直接调用失败时兜底）
"""
import os
import subprocess
import sys

CONSOLE_DIR = os.path.dirname(os.path.abspath(__file__))
INSTALL_DIR = os.path.dirname(os.path.dirname(CONSOLE_DIR))
DEPLOYER_EXE = os.path.join(INSTALL_DIR, "WeaselDeployer.exe")
CREATE_NO_WINDOW = 0x08000000

if __name__ == "__main__":
    if not os.path.exists(DEPLOYER_EXE):
        sys.exit(127)
    p = subprocess.run([DEPLOYER_EXE, "/deploy"], cwd=INSTALL_DIR, timeout=300,
                       stdin=subprocess.DEVNULL, capture_output=True, creationflags=CREATE_NO_WINDOW)
    sys.exit(p.returncode)
