import glob, json, os, subprocess, sys
from fnmatch import fnmatch

root = os.path.realpath(os.environ.get("DEV_OS_LANES") or os.path.expanduser("~/.dev-os/lanes"))
try:
    ev = json.load(sys.stdin)
except Exception:
    sys.exit(0)
inp = ev.get("tool_input") or {}
path = inp.get("file_path") or inp.get("notebook_path")
if not path:
    sys.exit(0)
path = os.path.realpath(os.path.join(ev.get("cwd") or os.getcwd(), path))

lanes = {}
for j in glob.glob(os.path.join(root, "*", "lane.json")):
    try:
        lane = json.load(open(j))
    except Exception:
        continue
    if lane.get("status") == "active":
        lanes[lane.get("id")] = lane
if not lanes:
    sys.exit(0)


def block(msg):
    print(msg, file=sys.stderr)
    sys.exit(2)


own_lane = None
if path.startswith(root + os.sep):
    own_lane, _, inside = path[len(root) + 1:].partition(os.sep)
    if own_lane in lanes and inside.split(os.sep, 1)[0] == "base":
        block(f"{path} is in lane {own_lane}'s frozen base: it is the before picture and must not change. "
              f"Edit the lane worktree under {os.path.join(root, own_lane)} instead.")

base = os.path.dirname(path)
while base and not os.path.isdir(base):
    base = os.path.dirname(base)


def git(*args):
    r = subprocess.run(["git", "-C", base, *args], capture_output=True, text=True)
    return r.stdout.strip() if r.returncode == 0 else ""


top, common = git("rev-parse", "--show-toplevel"), git("rev-parse", "--git-common-dir")
if not top or not common:
    sys.exit(0)
common = os.path.realpath(os.path.join(base, common))
rel = os.path.relpath(path, os.path.realpath(top))


# A linked worktree's .git is a one-line "gitdir: <path>" file; the scope pointer lives in that folder.
def claim_of(worktree):
    try:
        dot_git = os.path.join(worktree, ".git")
        gitdir = dot_git if os.path.isdir(dot_git) else open(dot_git).read().split("gitdir:", 1)[1].strip()
        scope = open(os.path.join(gitdir, "dev-os-scope")).read().strip()
        return scope, [l.strip() for l in open(scope) if l.strip() and not l.lstrip().startswith("#")]
    except (OSError, IndexError):
        return "", []


for lane_id, lane in lanes.items():
    if lane_id == own_lane or os.path.realpath(lane.get("common", "")) != common:
        continue
    scope, patterns = claim_of(lane.get("branch_path", ""))
    if any(fnmatch(rel, pat) for pat in patterns):
        block(f"lane {lane_id} owns {rel} (claimed in {scope}). Stop: two lanes must not change the same file. "
              f"Hand it over or wait until lane {lane_id} is finished (lane done {lane_id}).")
sys.exit(0)
