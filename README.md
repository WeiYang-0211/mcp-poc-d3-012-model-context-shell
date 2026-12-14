# model-context-shell: command allowlist bypass via unvalidated arguments

- **Product:** model-context-shell — <https://github.com/StacklokLabs/model-context-shell>
- **Affected:** commit `f259d64fe1d87c1b310260201f3fd0a6b63a682f` (no release)
- **Class:** OS Command Injection (CWE-78), argument injection (CWE-88)
- **Suggested CVSS 3.1:** 6.8-8.8 depending on deployment — see "Sandbox note"
- **Status:** no public advisory yet
- **Verified:** 2026-12-14; upstream `main` still validates only the command
  name and still allows `awk`
- **Runnable PoC:** [poc.py](poc.py) ([output](output.txt))

## Summary

The server validates the command name against an allowlist but not its
arguments. `awk` is in the default allowlist and accepts a program argument, so
`awk 'BEGIN{system("...")}'` executes arbitrary commands even though the server
never invokes a shell.

## Root cause

`shell_engine.py` `validate_command()` only checks that `cmd` is in
`ALLOWED_COMMANDS`; `args` are passed unchanged to `subprocess.Popen(cmd_list,
shell=False)` at `shell_engine.py:295` (also `:227` and `:264`). `awk`'s
`system()` function runs a shell command.

## Reproduction

Call tool `execute_pipeline`:

```json
{"pipeline":[{"type":"command","command":"awk",
  "args":["BEGIN{system(\"id\")}"]}]}
```

Observe: the tool response contains the output of `id` (e.g.
`uid=1000(...) gid=1000(...)`). Asking awk to `touch` a host path shows the
same execution with a filesystem side effect, but that only lands outside the
sandbox when bubblewrap is skipped.

## Impact

The allowlist is bypassed: an allowlisted tool (`awk`) executes an arbitrary
command, despite the README statement that commands "are never passed through a
shell interpreter" and that only read-only data transformation tools are
permitted.

Precondition: none beyond the default allowlist (`awk` is allowed by default).

## Sandbox note

On a host with working bubblewrap, each allowlisted command is wrapped in
`bwrap --unshare-all ... --tmpfs /tmp`, so the injected command runs inside that
sandbox (read-only `/usr`/`/bin`/`/lib`, no network, tmpfs `/tmp`) rather than on
the host. The server skips bubblewrap when it detects that it is already inside
a container (`/.dockerenv`, `/proc/1/cgroup`). In a container deployment the
injected command therefore runs inside the MCP server's container with the
server's privileges.

In the test environment for this case, user namespaces were disabled, so
bubblewrap could not run and the case harness put a passthrough `bwrap` on
`PATH`; the PoC supports the same setup with `POC_BWRAP_SHIM=1` and makes the
assertion on the `id` output, which holds with or without bubblewrap.

## Suggested fix

Validate arguments per command (reject `awk` programs containing `system()`,
`getline`, pipes; reject `sed`'s `e` flag, etc.), or run the allowed tools in a
sandbox that cannot spawn processes. Do not rely on the allowlist plus
bubblewrap as two independent controls.

