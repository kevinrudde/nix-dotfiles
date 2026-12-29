import json
import os
import re
import shlex
import sys
import tempfile

RM_WORD = re.compile(r"(^|[\s;&|(`\"'])rm(\s|$)")
HEREDOC = re.compile(r"<<(-?)\s*(['\"]?)(\w+)\2")
ASSIGNMENT = re.compile(r"^[A-Za-z_]\w*=")
SHELLS = {"sh", "bash", "zsh", "dash", "fish", "eval"}
WRAPPERS = SHELLS | {
    "sudo", "doas", "env", "xargs", "exec", "nice", "time", "timeout",
    "nohup", "command", "builtin", "find", "parallel", "watch", "su",
}
HARMLESS = {"true", "false", ":"}
DIRECTORY_CHANGERS = {"cd", "pushd", "popd", "chdir"}
RM_PATHS = {"rm", "/bin/rm", "/usr/bin/rm"}
SHORT_FLAGS = re.compile(r"^-[rRfvd]+$")
LONG_FLAGS = {"--recursive", "--force", "--verbose", "--dir"}
VARIABLE = re.compile(r"\$(?:(\w+)|\{(\w+)\})")
STATIC_VALUE = re.compile(r"[\w./+@%:,-]+")
COMPOUND = {"if", "then", "else", "elif", "while", "until", "for", "case", "select", "function", "{", "!"}
OPAQUE_ASSIGNERS = {"source", ".", "eval"}


class Ask(Exception):
    pass


def respond(decision, reason):
    json.dump(
        {
            "hookSpecificOutput": {
                "hookEventName": "PreToolUse",
                "permissionDecision": decision,
                "permissionDecisionReason": reason,
            }
        },
        sys.stdout,
    )
    sys.exit(0)


def strip_heredoc_bodies(command):
    kept, pending, stripped = [], [], False
    for line in command.split("\n"):
        if pending:
            strip_tabs, delimiter = pending[0]
            candidate = line.lstrip("\t") if strip_tabs else line
            if candidate == delimiter:
                pending.pop(0)
            stripped = True
            continue
        kept.append(line)
        if not any(word in SHELLS for word in re.findall(r"[\w-]+", line)):
            pending = [(m[0] == "-", m[2]) for m in HEREDOC.findall(line)]
    return "\n".join(kept), stripped


def substitution_bodies(command):
    bodies = command.split("`")[1::2]
    for match in re.finditer(r"\$\(", command):
        depth, end = 1, match.end()
        while end < len(command) and depth:
            depth += {"(": 1, ")": -1}.get(command[end], 0)
            end += 1
        bodies.append(command[match.end():end if depth else end - 1])
    return bodies


def split_segments(command):
    lexer = shlex.shlex(command, posix=True, punctuation_chars=";&|()<>\n")
    lexer.whitespace = " \t\r"
    lexer.whitespace_split = True
    lexer.commenters = ""
    try:
        tokens = list(lexer)
    except ValueError as error:
        raise Ask(f"unparsable command ({error})")

    segments, current, before = [], [], ""
    for token in tokens:
        is_redirect = "<" in token or ">" in token
        if not is_redirect and token and set(token) <= set(";&|()\n"):
            if current:
                segments.append((before, current, token))
                current, before = [], token
            else:
                before += token
        else:
            current.append((token, is_redirect))
    if current:
        segments.append((before, current, ""))
    return segments


def count_writes(name, command):
    return len(re.findall(rf"(?:^|[\s;&|()'\"]){name}(?=$|[\s;&|()+=\[\"'])", command))


def expand(word, variables):
    if "HOME" in variables and (word == "~" or word.startswith("~/")):
        word = variables["HOME"] + word[1:]
    return VARIABLE.sub(lambda match: variables.get(match[1] or match[2], match[0]), word)


def environment_variables(command):
    return {
        name: os.environ[name]
        for name in ("HOME", "TMPDIR")
        if os.environ.get(name) and not count_writes(name, command)
    }


def runs_unconditionally(before, after):
    return set(before) <= set(";\n") and (set(after) <= set(";\n") or after.strip("\n") == "&&")


def learn_assignments(words, command, variables):
    if words[:1] == ["export"]:
        words = words[1:]
    if not all(ASSIGNMENT.match(word) for word in words):
        return
    for word in words:
        name, value = word.split("=", 1)
        value = expand(value, variables)
        if STATIC_VALUE.fullmatch(value) and count_writes(name, command) == 1:
            variables[name] = value


def split_redirects(segment):
    words, harmless_only, index = [], True, 0
    while index < len(segment):
        token, is_redirect = segment[index]
        if not is_redirect:
            words.append(token)
            index += 1
            continue
        if words and words[-1].isdigit():
            words.pop()
        target = segment[index + 1][0] if index + 1 < len(segment) else ""
        duplicates_fd = token in (">&", "<&") and (target.isdigit() or target == "-")
        if target != "/dev/null" and not duplicates_fd:
            harmless_only = False
        index += 2
    return words, harmless_only


def allowed_roots(cwd):
    home = os.path.realpath(os.path.expanduser("~"))
    roots = []
    if cwd not in ("/", home):
        roots.append(cwd)
    for temp in {"/tmp", tempfile.gettempdir(), os.environ.get("TMPDIR", "")}:
        if temp:
            roots.append(os.path.realpath(temp))
    return roots


def inside(path, root):
    return path != root and path.startswith(root.rstrip("/") + "/")


def check_rm(args, cwd, roots, directory_changed, variables):
    targets, options_done = [], False
    for arg in args:
        if not options_done and arg == "--":
            options_done = True
        elif not options_done and arg.startswith("-") and arg != "-":
            if arg not in LONG_FLAGS and not SHORT_FLAGS.match(arg):
                raise Ask(f"unsupported option {arg}")
        else:
            targets.append(arg)
    if not targets:
        raise Ask("no targets")

    for raw_target in targets:
        target = expand(raw_target, variables)
        if any(char in target for char in "$`{}") or target.startswith("~"):
            raise Ask(f"{raw_target} depends on shell expansion")
        has_glob = any(char in target for char in "*?[")
        if has_glob and ".." in target.split("/"):
            raise Ask(f"{target} mixes a glob with ..")
        if directory_changed and not target.startswith("/"):
            raise Ask(f"{target} is relative after a directory change")
        resolved = os.path.realpath(os.path.join(cwd, target))
        if not any(inside(resolved, root) for root in roots):
            raise Ask(f"{target} is outside the working directory and /tmp")
        if resolved == os.path.join(cwd, ".git") or resolved.startswith(os.path.join(cwd, ".git") + "/"):
            raise Ask(f"{target} is inside .git")


def evaluate(command, cwd):
    if not RM_WORD.search(command):
        return None
    if not cwd:
        raise Ask("no working directory in hook input")
    cwd = os.path.realpath(cwd)
    roots = allowed_roots(cwd)

    command, heredocs_stripped = strip_heredoc_bodies(command)
    if any(RM_WORD.search(body) for body in substitution_bodies(command)):
        raise Ask("rm inside a command substitution")

    only_rm, saw_rm, directory_changed = True, False, False
    variables = environment_variables(command)
    in_straight_line_code = "IFS=" not in command
    for before, segment, after in split_segments(command):
        words, harmless_redirects = split_redirects(segment)
        if words[:1] == ["rtk"]:
            words = words[1:]
        if not words:
            continue
        head = words[0]
        if head in OPAQUE_ASSIGNERS:
            variables = {}
        if head in COMPOUND or "(" in before:
            in_straight_line_code = False
        if in_straight_line_code and runs_unconditionally(before, after):
            learn_assignments(words, command, variables)

        if head in RM_PATHS:
            saw_rm = True
            if not harmless_redirects:
                only_rm = False
            check_rm(words[1:], cwd, roots, directory_changed, variables)
            continue

        only_rm = False if head not in HARMLESS else only_rm
        if ASSIGNMENT.match(head) and any(w in RM_PATHS for w in words[1:]):
            raise Ask("rm behind an environment assignment")
        if head in DIRECTORY_CHANGERS:
            directory_changed = True
        if head in WRAPPERS and any(RM_WORD.search(word) or word in RM_PATHS for word in words[1:]):
            raise Ask(f"rm invoked through {head}")

    if saw_rm and only_rm and not heredocs_stripped:
        return "every rm target is inside the working directory or /tmp"
    return None


def main():
    data = json.load(sys.stdin)
    command = data.get("tool_input", {}).get("command", "")
    try:
        allow_reason = evaluate(command, data.get("cwd", ""))
    except Ask as ask:
        respond("ask", f"rm: {ask}")
    if allow_reason:
        respond("allow", allow_reason)


main()
