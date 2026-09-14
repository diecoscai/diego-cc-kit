#!/bin/bash
# Config-drift warning — SessionStart. Tells Diego when ~/.claude has
# drifted from the dotfiles (chezmoi) source, so he knows to run
# /sync-dotfiles. Informational only: always exits 0.
command -v chezmoi >/dev/null 2>&1 || exit 0

drift=$(timeout 5 chezmoi status 2>/dev/null | grep -c '\.claude' || true)

if [ "${drift:-0}" -gt 0 ]; then
  echo "~/.claude differs from dotfiles in $drift files — run /sync-dotfiles" >&2
fi

exit 0
