---
name: skill-library-maintenance
description: "Maintain Hermes skills by pruning and verifying relevance."
version: 1.0.0
author: Hermes Agent
license: MIT
platforms: [linux, macos, windows]
metadata:
  hermes:
    tags: [skills, configuration, maintenance, relevance, disable, verification]
---

# Skill Library Maintenance

Use this skill when a user asks to clean up, prune, disable, enable, or review the Hermes skill library. Treat the installed library as a class-level capability set, not as a flat list to edit casually.

## Workflow

1. Load the Hermes Agent guidance before changing Hermes configuration.
2. Inventory installed skills with `hermes skills list` and identify the current enabled/disabled state.
3. Classify skills against the user's recurring work and explicitly preserve relevant capabilities. For an ML engineer maintaining SageMaker pipelines, APIs, production observability, GitLab/Helm workflows, Obsidian/Jira/Google Workspace, research, and testing are generally relevant.
4. Disable only clearly unrelated skills unless the user requests a more aggressive reduction. Preserve the existing disabled list; do not replace it with a guessed minimal list.
5. Prefer the supported configuration command over hand-editing YAML:
   `hermes config set skills.disabled '<JSON array>'`
6. Include both existing disabled names and newly selected names in the write payload. Use stable, deduplicated names.
7. Verify the write with both:
   - `hermes config get skills.disabled --json`
   - `hermes skills list --enabled-only`
8. Report exactly what changed and the verified enabled count. Mention that existing disabled entries were preserved.

## Relevance Heuristics

Keep skills that support the user's stated job, recurring repositories, preferred tools, or documented workflows. Skills in creative media production, unrelated SaaS integrations, and unrelated platform-specific automation are candidates for disabling, but do not disable a skill merely because it was not used in the current session.

Preserve adjacent capabilities when they plausibly support the user's work: diagrams and Excalidraw may support architecture documentation; research and evaluation skills may support ML engineering; QA and API skills may support HTTP services.

## Pitfalls

- Do not hand-edit `config.yaml`; Hermes configuration writes must use `hermes config set`.
- Do not discard the pre-existing disabled list.
- Do not claim a skill is disabled solely because the config write succeeded; verify the enabled-only listing.
- A config-key warning may occur for `skills.disabled` even though Hermes reads the setting. Treat the subsequent `config get` and `skills list --enabled-only` results as the functional verification.
- Do not disable bundled or user-relevant skills simply to reduce the count.

## Supporting Detail

See `references/skill-disable-verification.md` for the validated command sequence and interpretation of output.
