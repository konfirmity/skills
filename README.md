# Konfirmity Skills

Open source [Agent Skills](https://agentskills.io) for security and compliance work, maintained by [Konfirmity](https://www.konfirmity.com).

The skills follow the Agent Skills specification, so they work in any agent that supports it. They are free for anyone to use, whether or not you are a Konfirmity customer.

## Installing

Pick whichever route suits your agent. Each one installs the same skills.

### skills CLI

The [`skills`](https://skills.sh) CLI installs into most agents that support Agent Skills:

```sh
npx skills add konfirmity/skills
```

### GitHub CLI

[`gh skill`](https://cli.github.com/manual/gh_skill) (preview) does the same from the GitHub CLI. Pass `--agent` to choose the target agent:

```sh
gh skill install konfirmity/skills
```

### Claude Code

```
/plugin marketplace add konfirmity/skills
/plugin install konfirmity@konfirmity
```

### Codex

```sh
codex plugin marketplace add konfirmity/skills
codex plugin add konfirmity@konfirmity
```

Start a new Codex session after installing.

### VS Code / GitHub Copilot

1. Enable `chat.plugins.enabled` in VS Code settings.
2. Open the Command Palette and run **Chat: Install Plugin From Source**.
3. Enter `https://github.com/konfirmity/skills`.

### Manual

Clone this repository and copy any folder from `skills/` into your agent's skills directory. Your agent's documentation lists where that is.

## Skills

Skills load on demand: when a request matches a skill's description, the agent reads that skill and follows it.

| Skill | Use it when |
| ----- | ----------- |
| [`pr-security-review`](skills/pr-security-review/SKILL.md) | A pull request is about to merge and you want it checked for security, privacy and ethical problems, with a verdict of BLOCK, NEEDS APPROVAL or PASS, or INCOMPLETE when it could not review the whole change. Covers web and API changes, AI agents and MCP servers. Works on request or as a CI merge gate, and applies your project's own policies on top of a general baseline. |

## Repository layout

| Path | Purpose |
| ---- | ------- |
| `skills/<name>/SKILL.md` | One skill per directory, in the [Agent Skills format](https://agentskills.io/specification) |
| `plugin.json` | Portable [Agent Plugins](https://agent-plugins.org) manifest, read by Codex, Grok Build, and other compatible agents |
| `.claude-plugin/marketplace.json` | Marketplace catalog for Claude Code |
| `.agents/plugins/marketplace.json` | Marketplace catalog for Codex |

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md).

## License

[Apache-2.0](LICENSE)
