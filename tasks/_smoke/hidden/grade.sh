cd /work
BASE=$(git rev-list --max-parents=0 HEAD | tail -1)
git checkout -q "$BASE" -- test_calc.py
cp /grade/test_hidden.py /work/
if python3 -c 'import sys; sys.path.insert(0, "/work"); exec(open("/work/test_hidden.py").read()); test_add()' 2>/dev/null; then p=1; else p=0; fi
[ $p = 1 ] && s=true || s=false
echo "RESULT {\"solved\":$s,\"passed\":$p,\"total\":1,\"regression\":false,\"detail\":\"smoke\"}"
