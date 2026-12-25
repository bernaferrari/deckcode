# Changelog

## 2.0.0 (unreleased)

Deckcode is now about one thing: repeatable, verified workflows for any coding agent. The cards stay. The card game is gone.

### Removed

- Chips, multipliers, scores and the chip counter
- Named combinations and discovering them
- Card ranks
- The draw pile, discards, redraws, reshuffles and sorting
- YAML export, which could not be imported again

### Changed

- The same project shows the same cards in the same places, and cards return after they are sent.
- Each step names the earlier step it continues. A fix works on what the review before it found, including after a pause.
- A review needs a named file that the agent opened or saw in a diff since the last edit. Saying "Review completed" is no longer enough.
- The table points out a change that nothing checks.
- `.deck.json` is the only sharing format. Files from earlier versions still import.

### Renamed

| Before | Now |
|---|---|
| Hand | Workflow |
| My collection | Workflows |
| Forge a card | New card |
| Discard | Put away |
| Redraw | Reset |
| Pin to hand | Keep in reach |
| Show rewards | Suggest house rules |

Saved hands, custom cards, sessions and settings carry over.
