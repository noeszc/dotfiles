# Third-party skills

Copied (not linked) so they can be adapted. To check upstream changes, diff against the repo at a newer commit.

| Skill | Source | Path | Commit | Adapted |
| --- | --- | --- | --- | --- |
| visual-pr | humanlayer/skills | plugins/visual-pr/skills/visual-pr | 653b6411c1f70c275a18e37673b042ff99f67ceb | yes |
| api-design | skills.kitlangton.com | - | none, copied 2026-12-13 | no; no license stated; personal copy |
| decisions | skills.kitlangton.com | - | none, copied 2026-12-13 | no; no license stated; personal copy |

MIT unless the row says otherwise. Licenses in this folder.

## Installed outside this repo

pstack skills live in `~/.claude/skills` and are tracked by `~/.agents/.skill-lock.json`, not by this repo. Installed on 2026-12-13 with:

```bash
npx skills add backnotprop/pstack -g -a claude-code -y --skill how --skill why --skill blast-radius --skill architect --skill figure-it-out --skill interrogate --skill swarm --skill statechart --skill tdd --skill correct --skill reflect --skill ketchup --skill unslop --skill technical-writing --skill sharpen --skill arena --skill bro
```

`arena` and `bro` are there because `architect`, `blast-radius` and `ketchup` call them.

To update: `npx skills check` lists what changed upstream, `npx skills update` applies it.
