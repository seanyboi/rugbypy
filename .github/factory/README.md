# The factory

Open an issue, get a reviewed pull request, merge it. Everything happens in GitHub.

```text
issue ─▶ intake ─▶ plan ─▶ attempt 1 ─▶ (attempt 2) ─▶ deliver ─▶ you merge
           │         │      build                         │
        who may   asks you  verify                     opens the PR,
        start it  if unsure review                     or says why not
```

| Station | Model? | Job | Can write to GitHub? |
| --- | --- | --- | --- |
| Intake | No | Checks who is asking, freezes the task text | Comments and labels |
| Plan | Yes, read-only | Posts a plan, or stops and asks you | No |
| Build | Yes | Makes the change and runs the gate | No, it hands back a patch |
| Verify | No | Repeats `scripts/check.sh` and `policy.sh` on a clean machine | No |
| Review | Yes, read-only | Looks for problems, without seeing the builder's reasoning | No |
| Deliver | No | Applies the patch, pushes, opens the PR | Yes |

If verify or review fails, attempt 2 gets the reasons. If that fails too, you get a draft PR and the
`factory:needs-human` label. There is no third attempt.

## Using it

| To | Do this |
| --- | --- |
| Build something | Open an issue. Yours start by themselves |
| Build someone else's issue | Read it, then add the `factory` label. That is your approval |
| Answer a question or retry | Comment `/factory` plus anything you want to add on the issue |
| Change a factory PR | Comment `/factory` plus what you want on the PR |
| Open an issue without starting | Add `factory:hold` while creating it |
| Stop one run | Cancel it in the Actions tab |
| Stop everything | `gh variable set FACTORY_ENABLED --body false` |

Only people with write access can start it. The clearer "done" is in the issue, the better the result.

If a factory PR shows "workflows awaiting approval", that is GitHub's duplicate of a check the factory has
already started itself. Approving it is optional.

## Setup

1. Merge these files to `main`. Issue workflows only run from the default branch.
2. Run `.github/factory/setup.sh` as an admin. It creates three labels, lets Actions open
   pull requests, and locks the repository down as described under Security. Repeat it every six months.
3. Add one secret: `gh secret set ANTHROPIC_API_KEY`, ideally a key with its own spend limit, or
   `gh secret set CLAUDE_CODE_OAUTH_TOKEN` with the output of `claude setup-token`.

Optional: `gh variable set FACTORY_MODEL --body <model-id>`. The default is `claude-opus-5-6`.

## Limits

- Spend caps per station are in `run-agent.sh`: plan $2, build $5, review $2. The worst case for one run is
  $16. A trial run on issue #10 cost $1.39.
- Ten runs in 24 hours. Change it with `gh variable set FACTORY_DAILY_LIMIT --body <n>`.
- At most 1,000 changed lines, no binaries or symlinks, and none of the paths in `policy.sh`.
- Every run keeps its prompts, patch and transcripts as artifacts. The repository is public, so
  those are too.

## Security

Anyone can write an issue here, so issue text is treated as hostile.

**Who can start a run.** Only people with write access. Strangers' issues and comments start nothing and
cost nothing, whatever they contain.

**What an agent can be tricked into.**

- The text is frozen when you approve it. Later edits, hidden HTML comments and strangers' comments are left
  out. A stranger's issue edited in the last ten minutes is refused, so nobody can swap it under you.
- The jobs that read it hold no GitHub write token, and the job that writes never runs a model or the new code.
- Agents cannot change workflows, their own instructions, the gate, dependencies or test isolation.
- The builder's commands run in a sandbox (`sandbox.json`) with no network, no credential and no writes outside the
  project. If the sandbox is not working, the build refuses to start.
- Output containing the model credential is destroyed before it is uploaded.

**What protects the repository.** Merging to `main` needs your review, and a bot's does not count. Only GitHub's own
actions can run, pinned to exact commits. Nothing uses a shared cache. Outsiders' pull requests run no
workflows until you approve them, and never see secrets.

**What is left to you.** Read a stranger's issue before labelling it, and read the diff before merging. No sandbox
is perfect.

### If something goes wrong

| Problem | Do this |
| --- | --- |
| Spam issues or comments | `gh api -X PUT repos/seanyboi/rugbypy/interaction-limits -f limit=collaborators_only -f expiry=one_week` |
| A run you do not trust | Cancel it, then `gh variable set FACTORY_ENABLED --body false` |
| The credential may have leaked | Revoke it in your Claude account, then set a new secret |

## Improving it

When a PR disappoints, fix the cause rather than the PR: add the missing fact to `AGENTS.md`, a missing
check to `scripts/check.sh`, or sharpen a prompt in `prompts/`. Those edits are yours to make. The
factory cannot touch them.

`smoke.yml` checks the live data after each merge and every Monday, and opens an issue when it breaks.

## Where the ideas came from

- [LaunchDarkly](https://launchdarkly.com/blog/build-a-software-factory-small-enough-to-understand/): the
  stations, intake form, protected files and saved transcripts.
- [Ona](https://ona.com/stories/software-factory-what-we-learned): `AGENTS.md` as the control surface, a needs-human
  label, never failing silently.
- [Mastra](https://mastra.ai/blog/software-factory): one job per agent, and structured output checked at each handoff.
- [Stripe](https://stripe.dev/blog/minions-stripes-one-shot-end-to-end-coding-agents-part-2): two rounds, then a
  person. Plain scripts wherever judgement is not needed.
- [GitHub Agentic Workflows](https://github.blog/ai-and-ml/generative-ai/under-the-hood-security-architecture-of-github-agentic-workflows/):
  agents propose, a separate job writes.
- [OpenAI](https://openai.com/index/harness-engineering/): a short `AGENTS.md`, and check failures that say how to fix them.
