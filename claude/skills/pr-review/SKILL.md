---
name: pr-review
description: Review a teammate's pull request and draft comments for the user. Use only when the user invokes it by name with a PR number.
disable-model-invocation: true
model: sonnet
---

# pr-review

Review someone else's PR like a careful senior reviewer, with every step below run in order. The output is a draft for the user. Never post or submit on your own; section 5 says when. Never resolve threads or push. Never skip a step to save tokens; small diffs take the small path in section 1. If a step cannot run, stop and tell the user.

## 0. Context (no model work)

1. From inside the repo clone, run `${CLAUDE_SKILL_DIR}/pr-review.sh <number> [path ...]`. It prints the context folder, the worktree and the changed line count. Pass along any paths the user gave after the number.
2. Read from the context folder: pr.json, files.txt, tickets.txt, discussion.txt, review-comments.txt, checks.txt, and lenses.path if present. diff.patch is for subagents only.
3. Work only in the printed worktree. Do not edit tracked files there. Scratch files go in the context folder.
4. Do not read diff.patch in the main thread. Only subagents read it. The main thread passes paths and collects results.
5. If the script warns about a large PR, show the user areas.txt (changed lines per folder) and ask which paths to review. Suggest domain and application folders first. Run the script again with those paths; it reuses the worktree.

## 1. Triage (one subagent, model sonnet)

Small path: if changed lines are 400 or fewer, launch one subagent (model sonnet) that does the triage and then every lens its flags call for, reading each lens's SKILL.md as section 2 says. Give it the full path of every lens SKILL.md it may need: ~/.claude/skills/blast-radius/SKILL.md, ~/.claude/skills/principle-type-system-discipline/SKILL.md, ~/.claude/skills/principle-model-the-domain/SKILL.md, ~/.claude/skills/principle-test-behavior-not-implementation/SKILL.md. It must open each one before applying that lens. For each lens it applies, it quotes one rule from that lens's SKILL.md, word for word, with the file path. A lens with no quote counts as not run. It returns the same candidate format. Otherwise run sections 1 and 2 as written.

Give it pr.json, files.txt and diff.patch. It returns, in under 40 lines:
- intent: what the PR says it does, in one sentence, from the title, body and tickets;
- areas: up to 5 risky spots as file:line ranges, each with why;
- flags: state (the PR adds or changes state or view models), concurrency (timers, queues, retries, races, async ordering, subscriptions, workers), formal_model (a .tla, .cfg or statechart file is in the diff or referenced), tests (test files in the diff), project_lenses (lenses.path exists).

Run a lens only when its flag says so.

## 2. Lenses (parallel subagents, model sonnet)

Run the lenses in at most 3 subagents (model sonnet): (1) Promise, Precedent, Readiness; (2) Construction, Tests, Blast radius; (3) Concurrency, Project. Skip a group whose lenses are all off by the triage flags. Do not pass the whole diff.patch to a group. From the main thread, write a slice per group with one command, without reading it: git -C <worktree> diff --merge-base origin/<base> HEAD -- <files of that group's areas> > <context>/slice-<n>.patch. Each group reads its slice and opens other files in the worktree only when following a path. Blast radius may grep the whole worktree but reads only the hits.

Each lens gets the triage output, diff.patch and the worktree path, reads only what it needs, and returns at most 5 candidates as: file:line | claim | when it happens to a user | evidence so far.
Skip lines the PR did not touch, unless the PR makes them worse. Skip style that no repo rule asks for.
For each lens it applies, it quotes one rule from that lens's SKILL.md, word for word, with the file path. A lens with no quote counts as not run.

- Promise (always): does the diff do what the intent says, all of it and nothing unrelated? Check the PR body and tickets. Look for missing pieces, half-done paths and scope creep. Anything the PR body lists as out of scope, follow-up or known limitation is acknowledged: do not raise it as a finding. Mention it in the note for the user only if the PR makes it worse.
- Blast radius (always): read ~/.claude/skills/blast-radius/SKILL.md and follow it on the triage areas.
- Precedent (always): grep the whole worktree for code that already solves what the PR solves (a helper, a store pattern, an async utility). If one exists and the PR builds its own, cite the existing one with file:line. If the PR adds a pattern the repo does not have yet, say other modules will copy it and judge whether it is worth copying. Also flag code the PR does not need for its stated goal. This lens has no SKILL.md: instead of a quote, it cites the existing example or says none was found.
- Readiness (always): if this fails for a doctor in production, how does anyone find out (log, telemetry, visible error)? Is there a way to turn it off (flag) or roll back? Raise it only when the answer is "nobody finds out". Also list what must happen before merge, at most 6: flags, env vars, deploy order, backend PRs or migrations this PR depends on (look for linked PRs in pr.json and discussion.txt).
- Construction (always): read ~/.claude/skills/principle-type-system-discipline/SKILL.md and ~/.claude/skills/principle-model-the-domain/SKILL.md. Look for states the types allow but the domain forbids, booleans that encode state, casts or `any` that launder values, non-exhaustive matches, thrown errors where values are expected, and rules that depend on remembering to call something.
- Tests (if tests): read ~/.claude/skills/principle-test-behavior-not-implementation/SKILL.md. Would each new test fail if the behavior broke? Which risky area has no test?
- Concurrency (if concurrency): ordering, cancellation, stale responses, double submits, cleanup. Everything started is stopped: listeners, timers, observers, workers. If formal_model, read ~/.claude/skills/statechart/SKILL.md, run the model and check that it matches the code. With concurrency and no model, raise it as a question, not a defect.
- Project (if project_lenses): read the file in lenses.path and apply it. Cite the repo doc each rule points to.

## 3. Verify (one subagent, model sonnet)

Launch one subagent (model sonnet) with the candidate list, the worktree path and the context folder. It does everything below and returns the survivors in the candidate format, plus what it dropped and why. Temporary tests go in the worktree and are deleted before it returns; the worktree must be clean. The main thread does not read code in this step.

Read ~/.claude/skills/interrogate/SKILL.md and run it on the candidate list, not on the whole PR. A candidate survives only if a run proves it (a failing test, a script, a reproduction in the worktree) or the code path is quoted end to end with file:line and no step is guessed. Drop the rest. Drop anything already raised in review-comments.txt or discussion.txt. Drop anything the PR body lists as out of scope or follow-up. Keep at most 6.

- The chosen paths limit what is reported, not what is read. Before keeping an open question, grep the whole worktree for the answer (where a flag, config or dependency is loaded, who calls this). If the code answers it, turn it into a finding or drop it.
- Rank by which way it fails for the doctor. Hiding something true (a user who is there, a signature, a newer version) outranks showing something stale. A failure on the safe side is at most a nit.
- Drop anything that starts from a condition no code path produces today ("in case the id arrives late"). Speculation is not a nit.
- Do not report what CI or the repo harness already enforces (lint, format, types, harness rules). Read checks.txt: say whether each red check comes from this PR or not, with the reason.
- Before returning, check every cited file:line exists in the worktree (sed -n '<line>p' <file>). Fix or drop any that do not.
- Flag code comments that narrate the diff ("previously…", "now we…") or carry ticket ids.

## 4. Draft

Write the draft in plain Spanish, keeping code, file paths and identifiers as they are. If the user asks for English, write it in English. Format for GitHub, following the visual-outline conventions of ~/.claude/skills/visual-pr/references/show-me.md when that file exists. No emojis, no # headings. Each ⊥ or ≠ finding is its own comment with this shape: the symbol and a one-line title in bold; "Cómo pasa:" as a numbered list with the exact sequence that breaks it; one sentence on what the doctor sees; a mermaid sequenceDiagram only for races or ordering bugs, at most 8 arrows; the evidence (test, file:line, back code) inside <details><summary>Cómo lo probé</summary>…</details>; then the request as a question ("¿podemos…?", "¿puedes…?"). When the fix is 1 to 5 lines on the anchored line, add a GitHub ```suggestion block. ≈ and ε findings stay one or two plain lines, no structure. In the general comment, "Antes de mergear:" is a GitHub task list (- [ ] …). Keep inline code to identifiers, files and values. When approving, end the verdict line with ∎. Close the general comment with this legend on its own line, exactly: `⊥ bloquea · ≠ no bloquea · ≈ sugerencia · ε detalle`. Then read ~/.claude/skills/unslop/SKILL.md and run it over the whole draft as the last pass. Copy the result to the clipboard with pbcopy, with no AI footer:
- Verdict: approve, approve with comments, or request changes, with one sentence why. Request changes only for a proven defect that reaches the doctor. Otherwise approve with comments.
- One line restating what the PR intends, so the author can confirm we read it the same way.
- One line on what the PR does well.
- Findings, most severe first. Each starts with one symbol: ⊥ (blocking: a proven defect that reaches the doctor), ≠ (non-blocking: breaks a promise of the PR or a repo rule, no harm to the doctor), ≈ (suggestion), ε (nit). Questions start with ?. Then file:line, what goes wrong and for whom, how it was proven, and a direction. Cite evidence: an existing example in the repo, a previous PR or the failing test. Say when something can wait for a later PR.
- At most 5 nits; group the rest as "y N parecidos". If there is no ⊥, say "Sin ⊥." in the verdict line.
- Open questions, phrased as questions.
- If Readiness listed what must happen before merge, put it after the questions as a plain line "Antes de mergear:" (not a markdown heading) followed by the list.
- A short note for the user only, at the end: lenses that ran, lenses skipped and why, and candidates dropped in verification. Which paths were reviewed and which were left out. Confirm that the unslop pass ran. Run log: each step, whether it ran, and every subagent launched with its model. A draft without a complete run log is not done. List each lens with its quote, or say it did not run. Say which model the main thread ran on. Patterns seen here that are worth turning into a repo rule or lint, if any.

## 5. Publish (only on the user's word)

After the draft, write <context>/review.json as {"body": "...", "comments": [{"path": "...", "line": N, "body": "..."}]}. comments holds findings anchored to a line the PR added or changed (path from the repo root, line in the new file). Everything else goes in body: verdict, intent, what is good, findings without an anchor, questions, "Antes de mergear:" and the legend on its last line, without backticks. The note for the user never goes in review.json. Comment bodies keep their markdown (numbered lists, mermaid, details, suggestion blocks) as plain text in the JSON string.
If the user edits the draft in the chat, update review.json to match before posting.
Post only when the user says "publica": run `${CLAUDE_SKILL_DIR}/pr-review.sh --post <number>` and give the URL. It is a pending review: only the user sees it until it is submitted.
Submit only when the user says "aprueba", "comenta" or "pide cambios": run `${CLAUDE_SKILL_DIR}/pr-review.sh --submit <number> approve|comment|changes`. Never choose the event yourself.

Remove the worktree with `${CLAUDE_SKILL_DIR}/pr-review.sh --clean <number>` only when the user asks.
