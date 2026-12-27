# Gitweet

See what you did on GitHub, and write the post about it.

![Gitweet showing a year of contributions, the work in the last week, and a draft post](share/screenshot.png)

Pick a day on the contribution map or drag across several. Tick the commits, pull requests, issues, releases and new repositories you want to mention. Press **Space** to draft a post locally. Switch between *Shipped list*, *One thing* and *Numbers*, then edit the result. Gitweet highlights anything beyond its 280-character limit.

**Open in X** opens X's composer in your browser with the text filled in. If the map picture is on, Gitweet copies it to the clipboard. Paste it in X with **Ctrl+V**. Only you press Post.

## Setting up

Gitweet reads GitHub through the GitHub CLI. Run `gh auth login` in a terminal, then click *Refresh*. You don't need X API keys.

To use *Ask Claude* or *Ask Codex*, install a recent version of [Claude Code](https://claude.com/claude-code) or [Codex CLI](https://github.com/openai/codex). Run `claude` or `codex` in a terminal to sign in, then restart Gitweet. Requests use your account with that provider. If you edit the text while an assistant writes, use *Review reply* to see its suggestion without losing your edits. Changing the selection or settings discards the suggestion.

## What you share

- Gitweet sends the chosen assistant up to 60 titles from the ticked work. It adds no separate repository names, dates or URLs to the request. Anything in a title goes with it. Gitweet adds the optional public link locally.
- *Private repos* starts off. Private work starts unticked, and *Tick public* skips it. If you select private work, Gitweet shows the titles for approval before sending them to an assistant. Review the draft for sensitive details before sharing.
- The map and its picture use GitHub's own contribution totals, which can include private work. The checklist counts the items available to draft from.

## Shortcuts

Press Esc to leave the editor and use single-key shortcuts again.

| Key | Action |
| --- | --- |
| 1 / 2 / 3 | Today, last 7 days, last 30 days |
| Arrow keys | Move over the map, with Shift to select more |
| F / Esc | Enter or leave the activity list |
| ↑ / ↓ in the list | Move between items |
| Space / Shift+Space in the list | Toggle an item or its whole repository |
| P | Show or hide private repos |
| Space outside the list | Draft locally from the ticked work |
| A / D | Ask Claude or Codex for a draft |
| S | Switch style and redraft |
| E / Esc | Start or stop editing |
| Ctrl+Z / Ctrl+Shift+Z | Undo or redo |
| L | Toggle the link for the next draft |
| M | Toggle the map picture |
| C | Copy the text |
| I / Shift+I | Copy or save the map picture |
| Ctrl+Enter | Open the draft in X |
| H | Browse earlier posts and press Enter to reuse one |
| R | Refresh GitHub activity |
| ? | Show the shortcuts |
| Q / Ctrl+Q / Ctrl+W | Quit |

## Good to know

- GitHub's commit search covers default branches. Gitweet lists up to the newest 300 commits in a selection and warns when GitHub returns partial results.
- *Earlier posts* records drafts opened in X. Gitweet can't tell whether you published them. Reuse a draft from different dates and Gitweet offers to keep it or redraft for the selected days.
- Gitweet saves drafts, settings and history per GitHub account in `~/.local/share/gitweet/gitweet.json`. After switching accounts in `gh`, refresh Gitweet.

## Building

Use CMake, a C++20 compiler and Qt 6 with Qt Quick and SVG support. The offscreen tests use Python 3 and fake command-line tools.

```bash
bin/build
bin/test
cmake --install build --prefix ~/.local
```
