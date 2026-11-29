"""PreToolUse (Bash) helper for guard-bash.sh: approve Python that makes no external calls.

guard-bash.sh pipes the hook input here, after its own checks, for a command that runs
python or python3. Only the shape CLAUDE.md gives is judged:

    python[3] [-bBdEIOPqRsSuvx ...] SCRIPT [ARGS]

It is approved when Python can parse SCRIPT, every module it imports is on OFFLINE or is a
readable local module, and none of it starts another program, loads code dynamically, or
names .env.e2e, the live-e2e approval records or the Claude Code settings and hooks. Python
found doing any of those, or importing a module off the list, is put to the user, with the
reason. Every other command, and code this check can't read, gets no decision here, so the
session's permission mode decides it.

This catches mistakes. It is not a sandbox: code can still reach a module or a file by a
route this check doesn't follow.
"""
import ast
import json
import os
import re
import shlex
import sys
import warnings

# Standard-library modules that neither reach the network, start programs nor load code.
OFFLINE = frozenset({
    "__future__", "abc", "argparse", "ast", "base64", "bisect", "collections", "contextlib",
    "copy", "csv", "dataclasses", "datetime", "decimal", "difflib", "enum", "fnmatch",
    "fractions", "functools", "glob", "hashlib", "heapq", "io", "itertools", "json", "math",
    "operator", "os", "pathlib", "pprint", "random", "re", "shlex", "shutil", "statistics",
    "string", "sys", "tempfile", "textwrap", "time", "typing", "unicodedata", "warnings",
})
DYNAMIC = frozenset({"__import__", "compile", "eval", "exec", "getattr"})
# A module file Python can load that this check can't read.
COMPILED = (".so", ".pyd", ".pyc")
FLAGS = frozenset("bBdEIOPqRsSuvx")
SHELL = re.compile(r"[\n;&|<>()$`\\*?\[\]{}~!#]")
NAMED = (
    (re.compile(r"\.env\.e2e(?![.\w-])"), "it names .env.e2e, which holds live provider credentials"),
    (re.compile(r"live-e2e-approvals"), "it names the live-e2e approval records, which only the hooks write"),
    (re.compile(r"\.claude/(?:settings|hooks)"), "it names the Claude Code settings or hooks, which only the user changes"),
)


def script_path(command, cwd):
    """Return the script a `python[3] [flags] SCRIPT [ARGS]` command runs, or None for any
    other shape, so `-c`, `-m`, a here-document, a pipe and `cd` are all left to the user."""
    if SHELL.search(command):
        return None
    try:
        words = shlex.split(command)
    except ValueError:
        return None
    if not words or words[0] not in ("python", "python3"):
        return None
    i = 1
    while i < len(words) and words[i].startswith("-") and words[i] != "-":
        if not FLAGS.issuperset(words[i][1:]):
            return None
        i += 1
    if i == len(words):
        return None
    path = os.path.join(cwd, words[i])
    return path if os.path.isfile(path) else None


def starts_program(name):
    """Whether a dotted name is an os function that starts another program."""
    owner, _, function = name.rpartition(".")
    return owner == "os" and (
        function in ("popen", "startfile", "system")
        or function.startswith(("exec", "fork", "posix_spawn", "spawn")))


def external(source, directory, seen, unread):
    """Return why the Python source may reach outside the machine, or None. What this check
    can't read is added to `unread`."""
    for pattern, reason in NAMED:
        if pattern.search(source):
            return reason
    try:
        with warnings.catch_warnings():
            warnings.simplefilter("ignore", SyntaxWarning)
            tree = ast.parse(source)
    except (SyntaxError, ValueError):
        # The command's interpreter may parse what this one can't.
        unread.append("code this Python can't parse")
        return None
    nodes = list(ast.walk(tree))
    aliases = {"os"} | {
        alias.asname for node in nodes if isinstance(node, ast.Import)
        for alias in node.names if alias.name == "os" and alias.asname}
    for node in nodes:
        if isinstance(node, ast.Import):
            modules = [alias.name for alias in node.names]
        elif isinstance(node, ast.ImportFrom) and not node.level:
            if any(alias.name == "*" for alias in node.names):
                return f"it star-imports {node.module}"
            modules = [node.module] + [f"{node.module}.{alias.name}" for alias in node.names]
        elif isinstance(node, ast.Call):
            function = node.func
            if isinstance(function, ast.Name) and function.id in DYNAMIC:
                return f"it calls {function.id}()"
            if (isinstance(function, ast.Attribute) and isinstance(function.value, ast.Name)
                    and function.value.id in aliases and starts_program(f"os.{function.attr}")):
                return f"it calls os.{function.attr}()"
            continue
        else:
            continue
        for module in modules:
            reason = imported(module, directory, seen, unread)
            if reason:
                return reason
    return None


def imported(module, directory, seen, unread):
    """Return why importing a module may reach outside the machine, or None. What this
    check can't read is added to `unread`."""
    name = module.split(".")[0]
    if starts_program(module):
        return f"it imports {module}"
    # A local module shadows the standard library, so it is read first.
    local = os.path.join(directory, name)
    try:
        entries = os.listdir(directory)
    except OSError:
        entries = []
    if os.path.isdir(local) or any(e.startswith(name + ".") and e.endswith(COMPILED) for e in entries):
        unread.append(f"{name} is a local package or compiled module")
        return None
    path = local + ".py"
    if not os.path.isfile(path):
        return None if name in OFFLINE else f"it imports {module}, which is not on the offline list"
    if path in seen:
        return None
    seen.add(path)
    try:
        with open(path, encoding="utf-8") as local_module:
            reason = external(local_module.read(), directory, seen, unread)
    except (OSError, UnicodeDecodeError):
        unread.append(f"{path} can't be read")
        return None
    return f"{reason} (in {os.path.relpath(path, directory)})" if reason else None


def decide(decision, reason):
    json.dump({"hookSpecificOutput": {
        "hookEventName": "PreToolUse",
        "permissionDecision": decision,
        "permissionDecisionReason": reason,
    }}, sys.stdout)


def main():
    hook = json.load(sys.stdin)
    command = hook.get("tool_input", {}).get("command", "").strip()
    script = script_path(command, hook.get("cwd") or os.getcwd())
    if script is None:
        return
    try:
        with open(script, encoding="utf-8") as program:
            source = program.read()
    except (OSError, UnicodeDecodeError):
        return
    unread = []
    reason = external(source, os.path.dirname(script), set(), unread)
    if reason:
        decide("ask", f"This Python may make external calls: {reason}. "
               "Approve it only if it stays on this machine.")
    elif not unread:
        decide("allow", "Offline Python: listed standard-library or readable local modules "
               "only, no network, process or dynamic-import use.")


if __name__ == "__main__":
    main()
