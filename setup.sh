#!/usr/bin/env bash
# D3-012: model-context-shell at commit f259d64 (needs fastmcp 2.12.4 + mcp<2)
set -euo pipefail
cd "$(dirname "$0")"
python3 -m venv .venv 2>/dev/null || true
. .venv/bin/activate
[ -d src ] || git clone -q https://github.com/StacklokLabs/model-context-shell.git src
git -C src checkout -q f259d64fe1d87c1b310260201f3fd0a6b63a682f
pip install -q "fastmcp==2.12.4" "mcp<2" "headson==0.17.1"
echo "ready: . .venv/bin/activate && python poc.py"
echo "note: if user namespaces are disabled, run with POC_BWRAP_SHIM=1 (see ../D3-012.md)"
