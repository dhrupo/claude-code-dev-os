import glob, json, os, re, shlex, subprocess, sys, time

STATE = os.environ.get("DEV_OS_STATE") or os.path.expanduser("~/.claude/state")
REVIEWS = ("ponytail-review", "simplify", "code-review")
WRAPPERS = {"env", "command", "builtin", "exec", "nohup", "sudo", "time", "nice", "timeout", "rtk"}
SHELLS = {"bash", "sh", "zsh", "dash", "eval"}
GH_VALUE_FLAGS = {"-R", "--repo", "--hostname"}


def without_heredoc_bodies(text):
    kept, delimiter = [], None
    for line in text.split("\n"):
        if delimiter:
            delimiter = None if line.strip() == delimiter else delimiter
            continue
        # Not <<< (here-string) and not $((1<<2)): a heredoc word starts with a letter or _.
        match = re.search(r"(?<!<)<<-?\s*([\"']?)([A-Za-z_]\w*)\1(?!<)", line)
        if match:
            delimiter, line = match.group(2), line[:match.start()] + line[match.end():]
        kept.append(line)
    return "\n".join(kept)


def command_segments(text):
    lexer = shlex.shlex(without_heredoc_bodies(text), posix=True, punctuation_chars=";&|()<>`\n")
    lexer.whitespace, lexer.whitespace_split, lexer.commenters = " \t", True, ""
    segments, segment = [], []
    for word in list(lexer):
        if set(word) <= set(";&|()<>`\n"):
            segments.append(segment)
            segment = []
        else:
            segment.append(word)
    return segments + [segment]


def is_pr_create(words):
    if not words or os.path.basename(words[0]) != "gh":
        return False
    rest = words[1:]
    for j in range(len(rest) - 1):
        before = rest[:j]
        flags_only = all(w.startswith("-") or (n and before[n - 1] in GH_VALUE_FLAGS) for n, w in enumerate(before))
        if flags_only and rest[j:j + 2] == ["pr", "create"]:
            return True
    return False


def opens_pr(text, depth=0):
    if depth > 3:
        return False
    for words in command_segments(text):
        while words and (re.match(r"\w+=", words[0]) or os.path.basename(words[0]) in WRAPPERS or words[0].isdigit() or words[0].startswith("-")):
            words = words[1:]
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

def main():
    event = json.load(sys.stdin)
    command = (event.get("tool_input") or {}).get("command", "")
    if event.get("tool_name") != "Bash" or "create" not in command:
        return 0
    try:
        opened = opens_pr(command)
    except ValueError:
        opened = bool(re.search(r"gh\s.*pr\s+create", command))
    if not opened:
        return 0
    cwd = event.get("cwd", ".")
    cd = re.match(r"\s*cd\s+(\S+)\s*&&", command)
    target = cd and os.path.join(cwd, os.path.expandvars(os.path.expanduser(cd.group(1).strip("\"'"))))
    if target and os.path.isdir(target):
        cwd = target
    repo, _, branch = git(cwd, "rev-parse", "--show-toplevel", "--abbrev-ref", "HEAD").partition("\n")
    if not repo:
        return 0
    prs = os.path.join(STATE, "pr-opened.jsonl")
    if event.get("hook_event_name") == "PostToolUse":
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
