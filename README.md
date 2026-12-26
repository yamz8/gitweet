# Gitweet

See what you did on GitHub, and write the post about it.

![Gitweet showing a year of contributions, the work in the last week, and a draft post](share/screenshot.png)

The top of the window is your contribution map. Pick a day or drag across several, and the commits, pull requests, releases, and new repositories from those days are listed below it. Tick what you want to talk about, and Gitweet drafts a post that fits in 280 characters, with a picture of the map to go with it.

Nothing is ever posted for you. *Post on X* opens X's own composer with the text filled in and the picture on the clipboard, so you paste it with Ctrl+V and press Post yourself.

## Setting up

Gitweet reads GitHub through the `gh` command, so sign in once with `gh auth login`. It needs no X account keys.

*Ask Claude* is optional and needs [Claude Code](https://claude.com/claude-code). It sends the titles you ticked, and nothing else, to Claude.

## Private work

Private repositories are left out until you turn on *Private repos*. Even then their work starts unticked and is never linked to. The numbers on the map, and in its picture, are GitHub's own totals, which can count private work.

## Shortcuts

| Key | Action |
| --- | --- |
| Space | Write a draft from what is ticked |
| A | Ask Claude for a draft |
| S | Switch the style of the draft |
| E | Edit the post, and Esc to stop |
| Ctrl+Enter | Open the post in X |
| C | Copy the text |
| I / Shift+I | Copy or save the map picture |
| Ctrl+Z / Ctrl+Shift+Z | Undo and redo |
| 1 / 2 / 3 | Today, last 7 days, last 30 days |
| Arrow keys | Move over the map, with Shift to select more |
| P | Show or hide private repos |
| L / M | Link, or map picture, on or off |
| H | Earlier posts |
| R | Read GitHub again |
| ? | Show the shortcuts |
| Q | Quit |

## Good to know

- GitHub's search finds commits on default branches only, so work on a branch shows up as its pull request.
- The newest 300 commits of a selection are listed.
- The draft, your settings, and earlier posts are kept in `~/.local/share/gitweet/gitweet.json`.

## Building

```bash
bin/build
bin/test
cmake --install build --prefix ~/.local
```
