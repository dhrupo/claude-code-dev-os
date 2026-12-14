import glob, json, os, re, shlex, subprocess, sys, time

STATE = os.environ.get("DEV_OS_STATE") or os.path.expanduser("~/.claude/state")
REVIEWS = ("ponytail-review", "simplify", "code-review")
WRAPPERS = {"env", "command", "builtin", "exec", "nohup", "sudo", "time", "nice", "timeout", "rtk"}
KEYWORDS = {"if", "then", "else", "elif", "do", "while", "until", "!", "{", "coproc"}
COMMAND_PREFIXES = WRAPPERS | KEYWORDS
PR_VERBS = ("create", "new")
PR_COMMAND = re.compile(r"\bgh\b.*?\bpr\s+(" + "|".join(PR_VERBS) + r")\b", re.S)
PR_VERB = re.compile(r"\bpr\s+(" + "|".join(PR_VERBS) + r")\b")
CD = re.compile(r"(?:^|[;&|({\n])\s*(?:(?:if|then|do|else)\s+)?(popd|(?:cd|pushd)\s+(?:-[LPe@]+\s+|--\s+)*(\"[^\"]*\"|'[^']*'|\S+))(?=(?:\s+(?:\d?[<>]{1,2}|&>>?)&?\s*[^\s<>&;|]+)*\s*(?:&&|\|\||;|\n))")
REPO_FLAGS = {"-R", "--repo"}
GH_PR_CALL = re.compile(r"\bgh\b[^;&|\n]*?\bpr\s+(?:" + "|".join(PR_VERBS) + r")\b[^;&|\n]*")
REPO_FLAG = re.compile(r"(?:^|\s)(?:" + "|".join(REPO_FLAGS) + r")(?:=|\s)")
SHELLS = {"bash", "sh", "zsh", "dash", "eval"}
WRAPPER_VALUE_FLAGS = {"-u", "-g", "-a", "-s", "-k", "-C"}
GH_VALUE_FLAGS = REPO_FLAGS | {"--hostname"}


HEREDOC = re.compile(r"(?<!<)<<-?\s*([\"']?)([A-Za-z_][^\s\"';&|<>()]*)\1")
FEEDS_SHELL = re.compile(r"(^|[|;&(]\s*)(\S*/)?(bash|sh|zsh|dash)(\s|$)")


def mask_quotes_and_arithmetic(line):
    # Same length, so match positions still fit the line; a quoted heredoc word right after << is kept.
    return re.sub(r"(<<-?\s*)?('[^']*'|\"[^\"]*\"|\$\(\(.*?\)\))",
                  lambda m: m.group(0) if m.group(1) else " " * len(m.group(0)), line)


def without_heredoc_bodies(text, blank=False):
    # blank=True keeps the length, so match positions still fit the original text.
    kept, delimiter = [], None
    for line in text.split("\n"):
        if delimiter:
            delimiter = None if line.strip() == delimiter else delimiter
            if blank:
                kept.append(" " * len(line))
            continue
        masked = mask_quotes_and_arithmetic(line)
        match = HEREDOC.search(masked)
        if match:
            if not FEEDS_SHELL.search(masked):
                delimiter = match.group(2)
            line = line[:match.start()] + (" " * (match.end() - match.start()) if blank else "") + line[match.end():]
        kept.append(line)
    return "\n".join(kept)


PUNCT = ";&|()<>`\n"
PUNCT_SET = frozenset(PUNCT)
OPERATOR = re.compile(r"&&|\|\||&>>?|[<>]+[&|]?|[;&|()`\n]")


# A redirect (>x, 2>/dev/null) is dropped with its target, so ">x gh pr create" still reads as gh.
def command_segments(text):
    lexer = shlex.shlex(without_heredoc_bodies(text), posix=True, punctuation_chars=PUNCT)
    lexer.whitespace, lexer.whitespace_split, lexer.commenters = " \t", True, ""
    segments, segment, skip_target = [], [], False
    for word in list(lexer):
        if not set(word) <= PUNCT_SET:
            if not skip_target:
                segment.append(word)
            skip_target = False
            continue
        for op in OPERATOR.findall(word):
            skip_target = "<" in op or ">" in op
            if skip_target and segment and segment[-1].isdigit():
                segment.pop()
            elif not skip_target:
                segments.append(segment)
                segment = []
    return segments + [segment]


def is_pr_create(words):
    if not words or os.path.basename(words[0]) != "gh":
        return False
    rest = words[1:]
    for j in range(len(rest) - 1):
        before = rest[:j]
        flags_only = all(w.startswith("-") or (n and before[n - 1] in GH_VALUE_FLAGS) for n, w in enumerate(before))
        if flags_only and rest[j] == "pr" and rest[j + 1] in PR_VERBS:
            return True
    return False


def without_wrappers(words):
    while words:
        if os.path.basename(words[0]) == "command" and words[1:2] in (["-v"], ["-V"]):
            return []
        if words[0] == "function":
            words = words[2:]
        elif re.match(r"\w+=", words[0]) or os.path.basename(words[0]) in COMMAND_PREFIXES or re.fullmatch(r"\d+(\.\d+)?[smhd]?", words[0]):
            words = words[1:]
        elif words[0].startswith("-"):
            takes_value = words[0] in WRAPPER_VALUE_FLAGS and len(words) > 1 and os.path.basename(words[1]) != "gh"
            words = words[2:] if takes_value else words[1:]
        else:
            break
    return words


def opens_pr(text, depth=0):
    if depth > 3:
        return False
    for words in command_segments(text):
        words = without_wrappers(words)
        if is_pr_create(words):
            return True
        if words and os.path.basename(words[0]) in SHELLS:
            if any(opens_pr(w, depth + 1) for w in words[1:] if not w.startswith("-")):
                return True
    return False


def git(at, *args):
    try:
        return subprocess.run(["git", "-C", at, *args], capture_output=True, text=True, timeout=5).stdout.strip()
    except (OSError, subprocess.SubprocessError):
        return ""


def log_rows(name):
    try:
        with open(os.path.join(STATE, name)) as f:
            for line in f:
                try:
                    yield json.loads(line)
                except ValueError:
                    pass
    except OSError:
        return


# The rulebook runs ponytail-review only "if installed", so the gate must not demand a skill the user lacks.
def ponytail_review_installed(repo):
    config = os.environ.get("CLAUDE_CONFIG_DIR") or os.path.expanduser("~/.claude")
    patterns = [os.path.join(config, "skills"), os.path.join(config, "plugins", "cache", "*", "*", "*", "skills"),
                os.path.join(repo, ".claude", "skills")]
    return any(glob.glob(os.path.join(p, "ponytail-review", "SKILL.md")) for p in patterns)

def subshell_closes_before_gh(masked, start, end):
    depth = 0
    for char in masked[:start]:
        depth = max(0, depth + (char == "(") - (char == ")"))
    if not depth:
        return False
    level = depth
    for char in masked[start:end]:
        level += (char == "(") - (char == ")")
        if level < depth:
            return True
    return False


def folder_gh_runs_in(cwd, command, masked, end):
    pushed = []
    for m in CD.finditer(command[:end]):
        if masked[m.start(1)] == " " or subshell_closes_before_gh(masked, m.start(1), end):
            continue
        if m.group(1) == "popd":
            cwd = pushed.pop() if pushed else cwd
            continue
        folder = os.path.join(cwd, os.path.expandvars(os.path.expanduser(m.group(2).strip("\"'"))))
        if not os.path.isdir(folder):
            continue
        if m.group(1).startswith("pushd"):
            pushed.append(cwd)
        cwd = folder
    return cwd


def main():
    event = json.load(sys.stdin)
    command = (event.get("tool_input") or {}).get("command", "")
    if event.get("tool_name") != "Bash" or not any(v in command for v in PR_VERBS):
        return 0
    try:
        opened = opens_pr(command)
    except ValueError:
        opened = bool(PR_COMMAND.search(command))
    if not opened:
        return 0
    cwd = event.get("cwd", ".")
    scanned = without_heredoc_bodies(command, blank=True)
    masked = mask_quotes_and_arithmetic(scanned)
    verb = PR_VERB.search(masked)
    end = verb.start() if verb else len(command)
    cwd = folder_gh_runs_in(cwd, scanned, masked, end)
    repo, _, branch = git(cwd, "rev-parse", "--show-toplevel", "--abbrev-ref", "HEAD").partition("\n")
    post = event.get("hook_event_name") == "PostToolUse"
    if not repo:
        if post:
            return 0
        gh_call = GH_PR_CALL.search(masked)
        if gh_call and REPO_FLAG.search(gh_call.group()):
            sys.stderr.write("PR gate: -R/--repo names the repo, but this folder has no local checkout of it, so the reviews cannot be checked. Run the PR command from the repo's checkout.\n")
            return 2
        sys.stderr.write("PR gate: no git repo here, so the reviews cannot be checked. cd into the repo first, then open the PR.\n")
        return 2
    prs = os.path.join(STATE, "pr-opened.jsonl")
    if post:
        if "/pull/" in json.dumps(event.get("tool_response", "")):
            os.umask(0o077)
            os.makedirs(STATE, exist_ok=True)
            with open(prs, "a") as f:
                f.write(json.dumps({"time": int(time.time() * 1000), "repo": repo, "branch": branch}) + "\n")
        return 0
    here = lambda row: row.get("repo") == repo and row.get("branch") == branch
    last_pr = max((r.get("time", 0) for r in log_rows("pr-opened.jsonl") if here(r)), default=0)
    seen = {re.sub(r"^[^:]+:", "", r.get("skill", "")) for r in log_rows("skill-usage.jsonl") if here(r) and r.get("time", 0) > last_pr}
    required = [s for s in REVIEWS if s != "ponytail-review" or ponytail_review_installed(repo)]
    missing = ["/" + s for s in required if s not in seen]
    if missing:
        sys.stderr.write("PR gate: this branch has no " + " + ".join(missing)
                         + " yet. Run each once on the whole branch diff, fix the valid findings, re-run the tests, then open the PR.\n")
        return 2
    return 0


sys.exit(main())
