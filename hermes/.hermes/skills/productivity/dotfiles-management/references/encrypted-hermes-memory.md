# GPG-encrypted Hermes memory backups

## When to Use

Use when archiving Hermes's built-in memory in Stow-managed dotfiles with GPG while keeping runtime plaintext outside the repository.

Use this workflow when the user wants built-in Hermes memory files versioned in a Stow-managed dotfiles repo without committing plaintext.

## Procedure

1. Resolve the active Hermes home from `$HERMES_HOME`; use `~/.hermes` only when it is unset. The built-in files are under `$HERMES_HOME/memories/` (`MEMORY.md` and `USER.md`). Check whether the user means built-in files or a provider-backed store; this recipe does not export external provider data.
2. Choose a GPG encryption-capable key and record its full fingerprint. A single key can encrypt multiple memory files. Back up the private-key export and its passphrase in the user's password manager; keep both out of Git and notes. Store only the public key in the repository.
3. Put ciphertext in a separate repository path, such as `hermes/.local/share/hermes-memory/`, not under the live `memories/` directory. Stow the backup path only if it cannot become the live memory directory.
4. Encrypt each existing memory file to the fingerprint, export the public key, then verify decryption round-trips exactly before committing:

```bash
HERMES_HOME="${HERMES_HOME:-$HOME/.hermes}"
DOTFILES="$HOME/code/dotfiles"
BACKUP="$DOTFILES/hermes/.local/share/hermes-memory"
FINGERPRINT='FULL_FINGERPRINT'
mkdir -p "$BACKUP"
gpg --armor --export "$FINGERPRINT" > "$BACKUP/hermes-memory-public.asc"

for name in MEMORY.md USER.md; do
  source_file="$HERMES_HOME/memories/$name"
  [ -f "$source_file" ] || continue
  gpg --recipient "$FINGERPRINT" --encrypt --output "$BACKUP/$name.gpg" "$source_file"
  gpg --decrypt "$BACKUP/$name.gpg" | cmp - "$source_file"
done
```

5. Before committing, inspect `git status`, staged diff, and ignore behavior. Commit only `.gpg` snapshots and the public key; exclude plaintext memory, decrypted copies, and private-key exports. Do not stage unrelated existing work.
6. To restore on another device, import the secret-key export from the password manager, then decrypt the `.gpg` files into `$HERMES_HOME/memories/`. Create that directory with mode `700`, set restored files to `600`, and keep the decrypted files local.
7. Re-encrypt after edits that should be backed up. This is a manual snapshot workflow; do not imply Hermes automatically encrypts its writes.

## Pitfalls

- GPG protects the repository snapshots, not the active Hermes files on disk; Hermes needs readable memory at runtime.
- Never Stow ciphertext as the active memory directory: depending on the target collision, Stow may link the directory and cause Hermes to write plaintext into the repository.
- External memory providers have separate storage and export semantics; do not claim their data is included in these file backups.
- Do not overwrite an existing encrypted snapshot without checking it; avoid unconditional overwrite flags in example commands.
