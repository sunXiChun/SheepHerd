import subprocess
r = subprocess.run(["xcode-select", "-p"], capture_output=True, text=True)
print(r.returncode, r.stdout, r.stderr)
import os
print(os.path.exists("/Library/Developer/CommandLineTools/usr/bin/swiftc"), os.path.exists("/Applications/Xcode.app"))
