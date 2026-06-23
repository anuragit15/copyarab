# Copybara reference

Deeper detail behind `SKILL.md`. Read the relevant section when configuring a
non-trivial sync.

## copy.bara.sky field reference

### `core.workflow(...)`
| field | purpose |
|-------|---------|
| `name` | workflow name passed on the CLI (`migrate <config> <name>`). |
| `origin` | where to read from (`git.origin`, `git.github_origin`, `git.github_pr_origin`). |
| `destination` | where to write (`git.destination`, `git.github_destination`, `git.github_pr_destination`). |
| `origin_files` | `glob(...)` of paths read from the origin. Defaults to all. |
| `destination_files` | `glob(...)` of paths copybara may write/delete at the destination. **Anything matched but not provided by the origin is deleted.** |
| `authoring` | author handling: `authoring.pass_thru("Name <email>")`, `authoring.overwrite(...)`, or `authoring.allowed(...)`. |
| `mode` | `SQUASH` (default), `ITERATIVE`, `CHANGE_REQUEST`, `CHANGE_REQUEST_FROM_SOT`. |
| `transformations` | ordered list of `core.move/replace/remove/...` applied origin→destination. |

### Origins / destinations
- `git.origin(url, ref)` — generic git source.
- `git.github_origin(url, ref)` — GitHub source (enables GitHub-specific features).
- `git.destination(url, push, fetch)` — push directly to a branch.
- `git.github_destination(url, push, fetch)` — like above, GitHub-aware.
- `git.github_pr_origin(url, branch)` — read from incoming PRs (CHANGE_REQUEST).
- `git.github_pr_destination(url, destination_ref, pr_branch, title, body)` —
  open/update a PR at the destination.

## Modes in detail
- **SQUASH** — every run produces one destination commit folding all pending
  origin changes. Idempotent; simplest; no per-commit history. Best default for
  mirroring/vendoring.
- **ITERATIVE** — replays each origin commit individually, preserving history.
  Needs `--init-history` on first run. Best when commit-by-commit history matters.
- **CHANGE_REQUEST** — imports an incoming PR (via `git.github_pr_origin`) into a
  destination PR. Used for review-gated import flows.
- **CHANGE_REQUEST_FROM_SOT** — destination is the source of truth; opens PRs back
  to it. Useful as the "reverse" leg of a controlled two-way setup.

## Transformations (common)
- `core.move("from/path", "to/path")` — relocate files/folders.
- `core.copy("from", "to")` — copy without removing the original.
- `core.replace(before, after, paths = glob([...]))` — text substitution.
- `core.remove(glob([...]))` — drop paths before writing (e.g. secrets).
- `core.transform([...], reversal = [...])` — group + define reverse transforms,
  which matters for bi-directional setups so each direction can invert the other.
- `metadata.*` — manipulate commit messages/labels.

## Authentication for private repos
Copybara shells out to `git`, which uses the credential store, AND uses the same
store for GitHub API calls. So one PAT in `~/.git-credentials` covers both:

```
https://x-access-token:<PAT>@github.com
```

with `git config --global credential.helper store`. `scripts/setup-credentials.sh`
does this. Token scopes:
- Classic PAT: `repo`.
- Fine-grained PAT: `Contents` read+write, plus `Pull requests` read+write for PR
  modes — granted on **both** repos.

SSH instead of HTTPS also works: use `git@github.com:ORG/REPO.git` URLs and mount
`~/.ssh` / forward the agent (the README's Docker example shows the volume mounts).

## Bi-directional sync — caveats & patterns
Copybara has no native two-way mode. You define two opposite workflows and run
both. Loop prevention relies on:
1. The `GitOrigin-RevId` label copybara stamps on each destination commit, so it
   knows which origin revisions are already synced and won't re-import them.
2. No-op detection: when a change is pushed back to the side it came from, the
   content already matches, so copybara reports an empty/no-op change. Run with
   `--ignore-noop` so this doesn't abort the run.

Risks and how to keep it sane:
- **Concurrent edits to the same file on both sides** create a real conflict.
  Copybara does not merge; one direction's run fails until a human resolves it.
- **Safest two-way pattern:** give each repo ownership of **disjoint folders**
  (A owns `dirA/**`, B owns `dirB/**`) and scope each workflow's
  `origin_files`/`destination_files` accordingly — then there is never a conflict.
- **Reviewed two-way pattern:** pick one repo as source of truth, push directly
  one way, and use `CHANGE_REQUEST_FROM_SOT` / a PR-based workflow for the reverse
  direction so changes are reviewed before landing.
- Run the two directions **sequentially**, not in parallel, to avoid racing the
  same branch. The provided GitHub Actions template uses a `concurrency` group.

## CLI subcommands & useful flags
- `copybara migrate <config> <workflow> [SOURCE_REF]` — run a sync.
- `copybara validate <config> <workflow>` — check the config parses/validates.
- `copybara info <config> <workflow>` — show pending changes / state.
- Flags: `--init-history` (first run, no prior label), `--force` (override safety
  checks, e.g. unrelated histories), `--ignore-noop` (don't fail on empty
  changes — needed for bi-directional), `--dry-run`, `--squash`/`--iterative`.

## Troubleshooting
- *"Could not find any change to migrate" / no `GitOrigin-RevId`* → first run;
  add `--init-history`.
- *"Unrelated histories" / refuses to push* → destination branch has independent
  history; use `--force` once (understand it may overwrite), or align histories.
- *Auth failures (403/permission denied)* → token missing scope on one repo, or
  `~/.git-credentials` not mounted into the Docker container.
- *Empty change errors on the reverse leg of bi-directional sync* → expected; add
  `--ignore-noop`.
- *Files unexpectedly deleted at destination* → `destination_files` is too broad;
  it deletes anything it covers that the origin doesn't supply. Narrow the glob.

## Links
- Copybara: https://github.com/google/copybara
- Examples: https://github.com/google/copybara/blob/master/docs/examples.md
- Reference docs: https://github.com/google/copybara/blob/master/docs/reference.md
