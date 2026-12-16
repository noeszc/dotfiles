# Third-party skills

Copied (not linked) so they can be adapted. To check upstream changes, diff against the repo at a newer commit.

| Skill | Source | Path | Commit | Adapted |
| --- | --- | --- | --- | --- |
| visual-pr | humanlayer/skills | plugins/visual-pr/skills/visual-pr | 653b6411c1f70c275a18e37673b042ff99f67ceb | yes |

MIT unless the row says otherwise. Licenses in this folder.

## Installed outside this repo

pstack skills live in `~/.claude/skills` and are tracked by `~/.agents/.skill-lock.json`, not by this repo. `claude/install-skills.sh` installs them from the bootstrap. To update them, run `npx skills check`, then `npx skills update -g`.

`arena` and `bro` are there because `architect`, `blast-radius` and `ketchup` call them.
