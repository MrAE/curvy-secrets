#!/bin/sh
# Use the repository's hooks (githooks/) for this clone. Run once after cloning.
cd "$(git rev-parse --show-toplevel)" || exit 1
chmod +x githooks/pre-commit
git config core.hooksPath githooks
echo "pre-commit hook installed (core.hooksPath = githooks)"
