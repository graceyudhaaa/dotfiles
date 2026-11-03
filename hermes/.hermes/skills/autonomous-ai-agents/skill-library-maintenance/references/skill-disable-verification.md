# Validated Skill Disable Verification

Use the following sequence after changing the global disabled list:

```bash
hermes config set skills.disabled '<JSON array>'
hermes config get skills.disabled --json
hermes skills list --enabled-only
```

Interpretation:

- `config get` confirms the persisted list.
- `skills list --enabled-only` confirms functional loading state and reports the enabled count.
- Existing disabled names must remain in the JSON array when adding new names.
- A warning that `skills.disabled` is not a recognized config key can be advisory in some Hermes versions; do not treat it as failure without checking both readback and enabled-only output.
