# Running the review in CI

In a pipeline the review runs unattended, on text its author controls, next to a model credential. The design goal is that the agent can read and do nothing else, so that nothing written in a pull request can make it act.

## Setup

1. **Trigger on an event that gives forks no secrets.** On GitHub that is `pull_request`. Do not use `pull_request_target` with a checkout of the PR's head: that runs untrusted content in a privileged context. For pull requests from forks, run the review only where the platform withholds secrets, or after a maintainer approves the run.
2. **Check out with full history and without persisting credentials.** The review needs the merge base, and the job must not leave a write token in the checkout.
3. **Take this skill from a pinned commit**, or from the base branch, never from the PR's head. A change must not be able to rewrite its own reviewer. The same goes for project policy files: read them from the base branch.
4. **Prepare the inputs in ordinary steps, before the agent starts**, and write them where the agent can read them:
   - the diff: `git diff --no-ext-diff --no-textconv origin/<base>...HEAD`;
   - the scan output, from both `scan_diff.sh origin/<base>` and `scan_diff.sh --commits origin/<base>`;
   - the PR title and description;
   - the base-branch copies of the project's policy files, for example `git show origin/<base>:SECURITY.md`.
5. **Run the agent with file read and search tools only.** No shell, no write, no network, no other skills or extensions. The model credential is the only secret in its environment: no deploy keys, no registry tokens, no token that can write to the repository. Tell it to follow `SKILL.md` at the pinned path, with the prepared files taking the place of steps 1 and 3, and to end with the verdict line.
6. **Decide from the last line of the reply:** `VERDICT: PASS`, `VERDICT: NEEDS_APPROVAL`, `VERDICT: BLOCK` or `VERDICT: INCOMPLETE`.
7. **Fail closed.** A reply with no verdict line, a malformed one, an agent that crashed, or a job that timed out means the review did not run. It never means there were no findings. Set a job timeout.
8. **Post the report from a separate job** that can comment on the pull request and has no model credential. It reads the report as data. Post a new comment for each run instead of editing an earlier one, so the history of verdicts stays visible.

## Policy

- **BLOCK and INCOMPLETE fail the check.** NEEDS APPROVAL is yours to map: fail the check until the security owner has approved the pull request, or pass it and request their review.
- **Start in report-only mode.** Run it for a week or two without failing anything and read the reports. Where the owners decide a kind of finding is acceptable, write that into the project's policy on the base branch. Then make the check required.
- **Run it on every update**, not only before merge. A check that only runs at the end finds the problem when it is most expensive to fix.
- **Use the strongest model the pipeline's time and cost allow**, and one pass. If wrong blocks are a problem, add a second read-only session that checks the blocking findings against the code and can only remove a block. If that session fails or returns nothing usable, every finding stands.
- **Split large changes.** A change too large to read in full gets INCOMPLETE, which fails the check.

## Limits

- One pass finds part of what repeated passes or a full audit would find. A PASS is not proof that a change is safe.
- No code is executed, so a finding is a claim about the source with a path through it, not a reproduced result.
- The reviewer sees the diff and what it reads around it. A defect that depends on a distant part of the system is found only when the project's own policy or threat model states the property that must hold.
