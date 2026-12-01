# Hulk

Hulk is an agent skill for taking a bug from report to a tested patch.
It gives the fix its own Git worktree and keeps a record until the owner
applies or closes it.

Install this repository as a `hulk` folder in your agent's skill directory.
Read [SKILL.md](SKILL.md) for the workflow and [INTENT.md](references/INTENT.md)
for the role and voice. The four optional shell tools and their dependencies
are described in [Tool setup](references/tools.md). They default to review
delivery and local audit output.

Keep project names, reports, patch backups, and local routing in a private
state directory outside the skill. Local state paths are ignored here as a
second line of protection. Review tracked files before pushing.

Run `nix flake check` to test the standalone tools against disposable
repositories without using a real mailbox or terminal session.
