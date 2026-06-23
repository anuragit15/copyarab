# copyarab

A [Claude Code](https://claude.com/claude-code) **skill** for using
[Google Copybara](https://github.com/google/copybara) to copy files and folders
between two GitHub repositories — including **private** repos and
**bi-directional** sync.

## What's here

```
.claude/skills/copybara-github-sync/
├── SKILL.md                              # the skill: when to use it + step-by-step workflow
├── reference.md                          # deep reference: fields, modes, auth, bidi caveats
├── templates/
│   ├── copy.bara.sky.oneway              # one-way: source -> destination
│   ├── copy.bara.sky.bidirectional       # two-way: two opposite workflows
│   ├── copy.bara.sky.pr-based            # sync via Pull Requests (review-gated)
│   └── github-actions-sync.yml           # scheduled automation
└── scripts/
    ├── setup-credentials.sh              # configure PAT for private-repo access
    └── run-copybara.sh                   # run via Docker / jar / PATH
```

## Using the skill

In a Claude Code session in this repo, ask things like *"sync the `packages/`
folder from repo A to repo B"* or *"set up bi-directional sync between these two
private repos"*. The `copybara-github-sync` skill activates and walks through
configuration, credentials, and running.

## Quick start (manual)

1. **Credentials** (PAT with access to both repos):
   ```bash
   GITHUB_TOKEN=ghp_xxx .claude/skills/copybara-github-sync/scripts/setup-credentials.sh
   ```
2. **Config**: copy a template to `copy.bara.sky` and fill in repo URLs/branches/globs:
   ```bash
   cp .claude/skills/copybara-github-sync/templates/copy.bara.sky.oneway copy.bara.sky
   ```
3. **Run** (first run needs `--init-history`):
   ```bash
   .claude/skills/copybara-github-sync/scripts/run-copybara.sh copy.bara.sky push_to_destination --init-history
   ```

See `.claude/skills/copybara-github-sync/SKILL.md` and `reference.md` for the
full guide, including bi-directional caveats and GitHub Actions automation.
