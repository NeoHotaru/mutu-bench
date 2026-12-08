"""Inspecting egress proxy for benchmark containers (mitmproxy addon).

Agent containers can only reach the model APIs, and both APIs offer server-side web tools (Anthropic
web_search / web_fetch, OpenAI web_search). An agent that read its CLI's credentials could call the API
itself with such a tool, so this proxy decrypts traffic to the allowed hosts and refuses any request that
declares a web or browser tool. It fails closed: any error while checking a request blocks it.
Every decision goes to /logs/proxy.jsonl.
"""
import json
import os
import re
import time

from mitmproxy import http

ALLOW = {h.strip().lower() for h in os.environ.get("ALLOW_HOSTS", "").split(",") if h.strip()}
LOG = os.path.join(os.environ.get("LOG_DIR", "/logs"), "proxy.jsonl")
# Tool types or names that reach the web: Anthropic web_search_*/web_fetch_*, OpenAI web_search(_preview),
# browser and computer-use tools, Gemini-style url_context / google_search.
WEB_TOOL = re.compile(r"web_?search|web_?fetch|url_context|google_search|browser|computer", re.I)
BLOCKED = b"Blocked by benchmark proxy: no internet access.\n"


def log(entry):
    entry = {"t": time.strftime("%Y-%m-%dT%H:%M:%S", time.gmtime()), **entry}
    try:
        with open(LOG, "a", encoding="utf-8") as f:
            f.write(json.dumps(entry) + "\n")
    except Exception as error:  # a logging problem must never decide whether traffic passes
        print("proxy log failed:", error, json.dumps(entry), flush=True)


def allowed(host):
    host = (host or "").lower().rstrip(".")
    return any(host == a or (a.startswith(".") and host.endswith(a)) for a in ALLOW)


def web_tools(body):
    """Names of web-capable tools declared in a JSON request body (Anthropic or OpenAI shape)."""
    found = []
    tools = body.get("tools") if isinstance(body, dict) else None
    for tool in tools or []:
        if not isinstance(tool, dict):
            continue
        label = " ".join(str(tool.get(k, "")) for k in ("type", "name"))
        fn = tool.get("function")
        if isinstance(fn, dict):
            label += " " + str(fn.get("name", ""))
        if WEB_TOOL.search(label):
            found.append(label.strip())
    return found


def deny(flow, reason, **extra):
    # Block first, then log: nothing after this line can let the request through.
    flow.response = http.Response.make(403, BLOCKED, {"content-type": "text/plain"})
    try:
        peer = flow.client_conn.peername[0] if flow.client_conn.peername else None
        log({"decision": "deny", "reason": reason, "host": flow.request.pretty_host, "method": flow.request.method,
             "path": flow.request.path.split("?")[0], "from": peer, **extra})
    except Exception:
        pass


def fail_closed(hook):
    """Any error while checking a request blocks it."""
    def wrapped(flow):
        try:
            hook(flow)
        except Exception as error:
            deny(flow, "guard-error", error=str(error))
    wrapped.__name__ = hook.__name__
    return wrapped


@fail_closed
def http_connect(flow: http.HTTPFlow):
    if not allowed(flow.request.host):
        deny(flow, "host")


@fail_closed
def request(flow: http.HTTPFlow):
    if not allowed(flow.request.pretty_host):
        deny(flow, "host")
        return
    tools = []
    if flow.request.method == "POST":
        text = flow.request.get_text(strict=False) or ""
        if text.lstrip().startswith("{"):
            tools = web_tools(json.loads(text))  # unparseable JSON raises and is blocked by fail_closed
        elif WEB_TOOL.search(text):
            tools = ["web tool named in a non-JSON body"]
    if tools:
        deny(flow, "web-tool", tools=tools)
        return
    peer = flow.client_conn.peername[0] if flow.client_conn.peername else None
    log({"decision": "allow", "host": flow.request.pretty_host, "method": flow.request.method,
         "path": flow.request.path.split("?")[0], "bytes": len(flow.request.raw_content or b""), "from": peer})


def responseheaders(flow: http.HTTPFlow):
    # Model replies stream as server-sent events; pass them through as they arrive.
    if flow.response is not None:
        flow.response.stream = True
