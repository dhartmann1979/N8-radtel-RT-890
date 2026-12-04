#!/usr/bin/env python3
"""Extracts the menu names of app/menu.c (after the preprocessor) for the simulator."""
import re, subprocess, sys
src = open(sys.argv[1]).read()
m = re.search(r'static const char Menu\[\]\[14\] = \{\n(.*?)\n\};', src, re.S)
flags = sys.argv[3:]
out = subprocess.run(["cpp", "-P"] + flags, input=m.group(1), capture_output=True, text=True).stdout
names = re.findall(r'"([^"]*)"', out)
with open(sys.argv[2], "w") as f:
    f.write("static const char MenuNames[][14] = {\n")
    for n in names:
        f.write('\t"%s",\n' % n)
    f.write("};\n")
