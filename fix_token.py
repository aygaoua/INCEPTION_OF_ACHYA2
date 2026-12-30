import re, sys
TOKEN = sys.argv[1]
f = '/etc/systemd/system/k3s-agent.service'
d = open(f).read()
d = re.sub(r"'--token'\n\s*'[^']+'", f"'--token'\n\t'{TOKEN}'", d)
open(f, 'w').write(d)
print("Token updated in service file")
