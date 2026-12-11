# Builds tools/sim/run.luau: every game script + a tiny fake Roblox + one test.
# Usage (from the repo folder): python tools/sim/build.py tools/sim/test_daily.luau  then  luau tools/sim/run.luau
import glob, os, sys
here = os.path.dirname(os.path.abspath(__file__))
root = os.path.abspath(os.path.join(here, '..', '..')) + os.sep
out = ['SOURCES = {}']
for f in sorted(glob.glob(root + 'src/**/*.luau', recursive=True)):
    rel = f[len(root):].replace(os.sep, '/')
    src = open(f, encoding='utf-8').read()
    eq = '=' * 8
    assert ']' + eq + ']' not in src
    out.append('SOURCES["%s"] = [%s[%s]%s]' % (rel, eq, src, eq))
out.append(open(os.path.join(here, 'harness.luau'), encoding='utf-8').read())
out.append(open(sys.argv[1], encoding='utf-8').read())
open(os.path.join(here, 'run.luau'), 'w', encoding='utf-8').write('\n'.join(out))
