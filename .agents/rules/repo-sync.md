# Workspace Sync & Quality Rule

Always perform these steps after any code, UI, security, or architecture update in this repository:

1. **Sync `README.md`:** Update architecture tables, security guarantees, project structure, commands, and roadmap checkboxes in `README.md` so documentation always matches the live codebase.
2. **Sync GitHub Metadata (when capabilities/stack change):** Update the GitHub repository About description or topics via `gh repo edit` if high-level features changed.
3. **Verify Before Pushing:** Run `flutter analyze` (zero errors/warnings) and `flutter test` (all tests passing).
4. **Commit & Push Automatically:** Stage, commit with a clear conventional commit message, push to `origin/main`, and verify `git status` is clean.
