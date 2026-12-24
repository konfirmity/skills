# Contributing

Skills in this repository help agents do security and compliance work correctly. A skill that is confidently wrong about a control or a regulation is worse than no skill, so accuracy matters more than coverage.

## Adding a skill

1. Create `skills/<name>/SKILL.md`. The directory name must match the `name` field, using lowercase letters, numbers, and single hyphens.
2. Start the file with YAML frontmatter:

   ```yaml
   ---
   name: skill-name
   description: What the skill does and when an agent should use it.
   license: Apache-2.0
   ---
   ```

   The description is the only part an agent sees before deciding to load the skill, so name the tasks and keywords that should trigger it.

3. Write the instructions in the Markdown body. Keep `SKILL.md` under 500 lines and move detail into `references/`, runnable code into `scripts/`, and templates into `assets/`. Reference those files with paths relative to the skill directory.
4. List the skill in the Skills section of [README.md](README.md) with one line on when to use it.
5. Validate before opening a pull request:

   ```sh
   gh skill publish --dry-run
   ```

The full format is in the [Agent Skills specification](https://agentskills.io/specification).

## Guidelines

- **Stay agent-agnostic.** Describe what to do, not which agent-specific tool to call. If a skill needs particular software, network access, or a specific agent, say so in the `compatibility` frontmatter field.
- **Cite the source.** When a skill makes a claim about a framework, control, or regulation, name the document and version it comes from, such as ISO/IEC 27001:2022 or the 2017 Trust Services Criteria with 2022 points of focus, and link to the authoritative text where it is public. Do not restate requirements from memory.
- **Default to read-only.** A skill that inspects an environment should not change it. If a skill does make changes, it must tell the agent to show the user what will change and get confirmation first.
- **Ask for least privilege.** Document the minimum permissions a skill needs, and prefer read-only credentials and scoped roles over administrative access.
- **Keep data local.** Scripts must not send repository contents, findings, or credentials to any third-party service. Never commit secrets, real customer data, or real audit evidence, including in examples.
- **Keep scripts auditable.** Bundled scripts should be short, readable, and free of unpinned or unnecessary dependencies. Users run them in sensitive environments and need to be able to review them.

## Commits and pull requests

Use [Conventional Commits](https://www.conventionalcommits.org) for commit messages and pull request titles, for example `feat(skills): add access-review skill`.

## Reporting a problem

Open an issue for incorrect or outdated guidance and include the source that contradicts it.
