"""Hook helper for the user's approval of a set of live Spec or Plan runs.

record (UserPromptSubmit, and PostToolUse on Skill): the user's next message ends any
earlier approval; a prompt the harness delivers itself (a finished background task, a
subagent's report) is not the user's message and changes nothing. A typed
`/live-e2e [--plan] <case>... [--repeat <n>] [--no-evaluate]` line, or a live-e2e Skill call the
user confirmed at its prompt, records the runs it names: each case's case-file path and how
many runs of it remain. Without `--plan` the cases are Spec cases (workflow.case.json); with
it they are Plan cases (plan.case.json), and one call names one kind. A case is a path, or a
name equal to one directory name of exactly one case path of that kind, with or without that
directory's `wf-NNN-` prefix. Any argument that doesn't parse, or a second `--repeat`, records
nothing.

consume (from guard-bash.sh): exits 0 and counts one run only for exactly the launcher of the
case's kind, `./scripts/e2e-spec.sh --case <path>` for a Spec case or
`./scripts/e2e-plan.sh --case <path>` for a Plan case, from the repository root, with a run of
that path remaining; otherwise exits 1, and the guard asks.

check (PreToolUse on Skill): denies a live-e2e Skill call whose arguments name no runs, and says
which case forms are valid, so the user is never asked to confirm a call that would record no
approval and leave every launcher run to prompt. A valid call prints nothing: the skill's ask rule
still puts it to the user.

record prints nothing, because UserPromptSubmit output would enter the conversation.
"""
import fcntl
import json
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
APPROVALS = os.path.join(ROOT, ".claude", "live-e2e-approvals")
SPEC_CASE = "workflow.case.json"
PLAN_CASE = "plan.case.json"
# A case file's name says which launcher runs it.
LAUNCHERS = {
    SPEC_CASE: "./scripts/e2e-spec.sh --case ",
    PLAN_CASE: "./scripts/e2e-plan.sh --case ",
}
SESSION = re.compile(r"[A-Za-z0-9-]+")
CASE_PATH = re.compile(r"test/e2e/[A-Za-z0-9_./-]+/(?:" + "|".join(re.escape(n) for n in LAUNCHERS) + ")")
COUNT = re.compile(r"[1-9][0-9]*")
CASE_PREFIX = re.compile(r"wf-[0-9]+-")
# The editor may add a one-line note naming the open file to the prompt; it is removed. A
# selection is never removed, because its text could fake a closing tag, so a selection
# ahead of the command records nothing. Only the command's own line names runs.
IDE_CONTEXT = re.compile(r"<(ide_[a-z_]+)>[^<\n]*</\1>")
TYPED = re.compile(r"/live-e2e(?:[ \t]([^\n]*))?(?:\n.*)?", re.DOTALL)
# A finished background task reaches the conversation as a prompt of its own, once per run. It comes from
# the harness, not the user, so it must not end an approval: a set of runs would otherwise lose its approval
# after the first run. It starts with a harness wrapper and holds a task-notification block.
NOTICE_START = ("<system-reminder>", "<task-notification>", "[SYSTEM NOTIFICATION")
# A subagent's final report reaches the conversation the same way, as a peer message the harness frames
# with the sender's task ID and a fixed first line. It is the subagent's words, not the user's next message,
# so it ends no approval and records none.
HANDBACK = re.compile(r'(?:Another Claude session sent a message:\n)?<agent-message from="[A-Za-z0-9_-]+">\n\[Subagent hand-back\] ')


def harness_notice(prompt):
    text = IDE_CONTEXT.sub("", prompt).strip()
    if HANDBACK.match(text):
        return True
    return text.startswith(NOTICE_START) and "<task-notification>" in text and "</task-notification>" in text


def valid_case(path):
    return (isinstance(path, str) and CASE_PATH.fullmatch(path) is not None
            and ".." not in path and os.path.isfile(os.path.join(ROOT, path)))


def launcher_of(path):
    """The launcher command prefix of a valid case path, by its case file's name."""
    return LAUNCHERS[os.path.basename(path)]


def case_paths(case_file):
    """The paths of every case file of one kind under test/e2e."""
    found = []
    for directory, _, names in os.walk(os.path.join(ROOT, "test", "e2e")):
        if case_file in names:
            found.append(os.path.relpath(os.path.join(directory, case_file), ROOT))
    return found


def names(path):
    """The names a case path answers to: each of its directory names, and each without its
    `wf-NNN-` prefix."""
    found = set()
    for directory in path.split("/")[:-1]:
        found.add(directory)
        found.add(CASE_PREFIX.sub("", directory, count=1))
    return found


def parse(arguments):
    """Return {case path: runs} for a /live-e2e argument string, or None."""
    tokens = arguments.split()
    paths = case_paths(PLAN_CASE if "--plan" in tokens else SPEC_CASE)
    repeat, cases, i = None, [], 0
    while i < len(tokens):
        token = tokens[i]
        if token == "--repeat":
            if repeat is not None or i + 1 == len(tokens) or not COUNT.fullmatch(tokens[i + 1]):
                return None
            repeat, i = int(tokens[i + 1]), i + 2
            continue
        if token not in ("--no-evaluate", "--plan"):
            name = token.removeprefix("./")
            named = [name] if name in paths else [path for path in paths if name in names(path)]
            if len(named) != 1 or not valid_case(named[0]):
                return None
            cases.append(named[0])
        i += 1
    if not cases:
        return None
    runs = {}
    for path in cases:
        runs[path] = runs.get(path, 0) + (repeat or 1)
    return runs


def locked():
    """Hold the store's lock until the returned file closes, so concurrent hooks never
    count the same remaining run twice."""
    os.makedirs(APPROVALS, exist_ok=True)
    lock = open(os.path.join(APPROVALS, ".lock"), "a")
    fcntl.flock(lock, fcntl.LOCK_EX)
    return lock


def save(approval, runs):
    os.makedirs(APPROVALS, exist_ok=True)
    pending = approval + ".pending"
    with open(pending, "w", encoding="utf-8") as out:
        json.dump({"runs": runs}, out)
    os.replace(pending, approval)


def record(hook, approval):
    prompt = hook.get("prompt")
    if hook.get("hook_event_name") == "UserPromptSubmit" and isinstance(prompt, str) and harness_notice(prompt):
        return
    with locked():
        replace(hook, approval)


def replace(hook, approval):
    arguments = None
    if hook.get("hook_event_name") == "UserPromptSubmit":
        try:
            os.remove(approval)
        except FileNotFoundError:
            pass
        except OSError as error:
            # Exit 2 blocks the message, so an approval that can't end never outlives it.
            print(f"Could not end the earlier live-run approval: {error}", file=sys.stderr)
            sys.exit(2)
        prompt = hook.get("prompt")
        typed = TYPED.fullmatch(IDE_CONTEXT.sub("", prompt).strip()) if isinstance(prompt, str) else None
        if typed:
            arguments = typed[1] or ""
    elif hook.get("hook_event_name") == "PostToolUse" and hook.get("tool_name") == "Skill":
        arguments = live_arguments(hook)
    runs = parse(arguments) if isinstance(arguments, str) else None
    if runs:
        save(approval, runs)


def live_arguments(hook):
    """The argument string of a live-e2e Skill call, or None for any other call."""
    tool_input = hook.get("tool_input")
    if isinstance(tool_input, dict) and tool_input.get("skill") == "live-e2e":
        return tool_input.get("args") or ""
    return None


def check(hook):
    arguments = live_arguments(hook)
    if arguments is None or parse(arguments):
        return
    reason = (
        "These /live-e2e arguments name no runs the approval hook can record, so confirming them "
        "would approve nothing and every launcher run would still prompt. Each case is one of the "
        "case-file paths below, or a name equal to one directory name of exactly one of them "
        "(with or without its wf-NNN- prefix), optionally with --repeat <n> and --no-evaluate. "
        "A call names cases of one kind: Spec cases by default, Plan cases when --plan is given. "
        "Invoke the skill again with the case paths. Spec case paths: "
        + ", ".join(sorted(case_paths(SPEC_CASE)))
        + ". Plan case paths: "
        + ", ".join(sorted(case_paths(PLAN_CASE))) + ".")
    print(json.dumps({"hookSpecificOutput": {
        "hookEventName": "PreToolUse",
        "permissionDecision": "deny",
        "permissionDecisionReason": reason}}))


def consume(hook, approval):
    command = (hook.get("tool_input") or {}).get("command")
    cwd = hook.get("cwd")
    if (not isinstance(command, str) or not isinstance(cwd, str)
            or os.path.realpath(cwd) != os.path.realpath(ROOT)):
        return False
    path = next((command[len(launcher):] for launcher in LAUNCHERS.values()
                 if command.startswith(launcher)), None)
    if (path is None or not valid_case(path) or command != launcher_of(path) + path
            or not os.path.isfile(approval)):
        return False
    with locked():
        return count(approval, path)


def count(approval, path):
    try:
        with open(approval, encoding="utf-8") as source:
            runs = json.load(source)["runs"]
    except (OSError, ValueError, KeyError, TypeError):
        return False
    if not isinstance(runs, dict):
        return False
    left = runs.get(path)
    if type(left) is not int or left < 1:
        return False
    runs[path] = left - 1
    runs = {key: value for key, value in runs.items() if value}
    if runs:
        save(approval, runs)
    else:
        os.remove(approval)
    return True


def main():
    mode = sys.argv[1] if len(sys.argv) == 2 else None
    refuse = 1 if mode == "consume" else 0
    try:
        hook = json.load(sys.stdin)
    except ValueError:
        sys.exit(refuse)
    session = hook.get("session_id") if isinstance(hook, dict) else None
    if not isinstance(session, str) or not SESSION.fullmatch(session):
        sys.exit(refuse)
    approval = os.path.join(APPROVALS, session)
    if mode == "record":
        record(hook, approval)
    elif mode == "check":
        check(hook)
    elif mode == "consume":
        sys.exit(0 if consume(hook, approval) else 1)
    else:
        sys.exit(1)


if __name__ == "__main__":
    main()
