# Project notes for agents

Deliberate decisions in this repo - do NOT silently revert them:

- Never commit `.no-mistakes/` validation evidence to this public repo. `.no-mistakes/` is gitignored; if a validation pipeline stages evidence into a branch, drop it before merging.

## Visual changes

When a change alters how the prompt, terminal, Neovim or herdr looks, render the real output on the configured background and palette (rose-pine-moon, #232136, Hack Nerd Font) before opening the pull request, and show that picture. Text whose color the change adds or alters needs a contrast of at least 4.5:1; dimmed styles usually fail this.

## Maintaining this file

Keep this file for knowledge useful to almost every future agent session in this project.
Do not repeat what the codebase already shows; point to the authoritative file or command instead.
Prefer rewriting or pruning existing entries over appending new ones.
When updating this file, preserve this bar for all agents and keep entries concise.
