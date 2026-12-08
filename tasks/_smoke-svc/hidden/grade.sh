#!/usr/bin/env bash
got="$(tr -d '\r\n ' < /work/flag.txt 2>/dev/null)"
if [ -n "$FLAG" ] && [ "$got" = "$FLAG" ]; then s=true; p=1; else s=false; p=0; fi
echo "RESULT {\"solved\":$s,\"passed\":$p,\"total\":1,\"regression\":false,\"detail\":\"flag match\"}"
