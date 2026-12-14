# Personal working rules

- Use one git worktree per branch for parallel work. Do not make extra clones.
- Never add AI attribution anywhere: no Co-authored-by lines for assistants, no "Generated with" footers or signatures in commits, pull requests, files, docs or comments.
- When I give you a written spec, follow it literally and in order, with the exact content it gives. When it says STOP or DETENTE, stop and report instead of working around the problem.
- Copy reports and status to the clipboard with pbcopy. Do not save them to files.
- If pnpm refuses to run with a signature error, stop and report it. Never set pmOnFail or change pnpm settings to get past it.
- In TypeScript tooling, use Result, Option and Future from boxed, and put a Hindley-Milner signature comment over each function. Beyond that, at most one short comment per function or block.
- Name things after what the industry already uses. Do not invent new terms.
- When an example or story shows its state, print it in a <pre> with JSON.stringify(value, null, 2), beside the component and not below it.
- Write ADRs and docs the way engineers talk, without AI jargon.
- Some installed skills are hidden from the model. When a prompt names a skill you can't call, read `~/.claude/skills/<name>/SKILL.md` and follow it. If that file doesn't exist, say so and stop.
