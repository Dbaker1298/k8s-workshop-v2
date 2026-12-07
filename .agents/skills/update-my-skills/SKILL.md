---
name: update-my-skills
description: "Update this repo's skills.sh install of Dbaker1298/skills to the latest version, open a PR with the changes, and offer any new skills."
disable-model-invocation: true
---

Bring this repo's install of `Dbaker1298/skills` up to the latest version and land it as a pull request.

## 1. Check the install

- `skills-lock.json` at the repo root lists the installed skills; the ones with `"source": "Dbaker1298/skills"` are in scope. With none, stop: this repo was not installed through skills.sh. A Claude Code plugin install leaves nothing in the repo to commit, so point the user at the **Updating** section of https://github.com/Dbaker1298/skills instead.
- Start from a clean working tree, apart from an install git does not track yet (`skills-lock.json`, `.agents/skills/`, `.claude/skills/`). If `git status` shows any other change, stop and list it.
- If git does not track `skills-lock.json`, ask whether to commit the install for the first time. If the user declines, run steps 2 to 4 and skip the PR.
- An in-scope entry with a `ref` other than `main` is pinned, and the update keeps it on that ref. List the pinned skills and ask whether to move them to `main`; leave out any the user keeps pinned.
- Fetch https://raw.githubusercontent.com/Dbaker1298/skills/main/.claude-plugin/plugin.json. Its `version` is the target version. Its `skills` array is the **promoted** set; every other skill there is beta.

## 2. Update

Branch from the default branch as `update-skills-<version>`. Copy each in-scope skill folder to a temporary **snapshot** directory, then run:

```bash
npx skills@latest update -p -y --source Dbaker1298/skills < /dev/null
```

The empty stdin keeps it from prompting. It names each skill it updated and counts the rest as current. Done when the output ends in its summary with no failed skill; on a failure, stop and show it.

## 3. Read the diff

For each updated skill, write one line on what changed in its behaviour, read from a diff of the snapshot against the new files.

The update replaces each skill's files wholesale, so a deliberate local edit to a skill shows up in that diff as a revert. Find those edits: for a tracked install, in `git log -- <skill folder>` commits other than installs and updates; for an untracked one, by asking the user which skills they edited. Restore each from the snapshot on top of the new version, and note it for the PR.

## 4. Offer new skills

List the skills `Dbaker1298/skills` offers with `npx skills@latest add Dbaker1298/skills --list < /dev/null` and compare against the lockfile:

- **Not installed:** offer each with its one-line description, promoted skills first, the rest marked beta. Install the ones the user picks at project level:

  ```bash
  npx skills@latest add Dbaker1298/skills --skill <name> --agent universal claude-code -y < /dev/null
  ```

  If the repo's existing skills sit under another agent's folder too, name that agent in `--agent` as well. `--agent '*'` writes a stray top-level `agent/` folder.
- **Installed but no longer offered:** offer to remove each with `npx skills@latest remove <name> -y`.

## 5. Commit and open the PR

If nothing changed, report the repo as current at `<version>`, delete the branch, and stop.

Otherwise stage `skills-lock.json` and the skill folders that steps 2 to 4 touched, and nothing else. Commit in this repo's convention, with a subject naming the version (`chore: update Dbaker1298/skills to <version>`). Push, and open a PR against the default branch. If the `pr` skill is installed, call the Skill tool with "pr" to write the body. The body carries the version, the per-skill lines from step 3, any restored local edits, and the skills added or removed.

Done when the PR URL is reported to the user.
