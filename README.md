<p align="center">
  <img src="docs/icon.png" width="128" alt="Deckcode icon: two playing cards on green felt, a spade with a prompt arrow">
</p>

<h1 align="center">Deckcode</h1>

<p align="center">
  <b>Play your coding agent like a hand of cards.</b><br>
  A macOS app for Claude Code, Codex, Gemini and any agent that speaks the Agent Client Protocol.
</p>

<p align="center">
  <img src="docs/screenshots/session.jpg" alt="A Deckcode session: the project and session in the top bar, the agent's answer with highlighted code and its score, and the hand of cards resting on the input">
</p>

---

Most of what you ask a coding agent is the same dozen requests: look at the diff, fix the bug, add tests, review it, commit. Deckcode turns those into cards. You pick a few, the table tells you what they make, and you play the hand. The agent does the work; you watch it happen, steer it, and keep going.

It still has a plain text box. Cards are a faster way to say the usual things, not the only way to say anything.

## The table

<p align="center">
  <img src="docs/screenshots/table.jpg" alt="The opening table: Git Diff, Patch Bug and Review my change in three numbered slots, read as a Safe Ship ×4.5, with the deck and its name on the left">
</p>

Every card is a prompt with a suit that says what kind of move it is:

| Suit | Role | Examples |
|---|---|---|
| ♣ Clubs | **Context**: what the agent should look at | Git Diff, Staged Diff, Recent Log |
| ♠ Spades | **Code**: what to change | Patch Bug, Clean Refactor, Harden Errors |
| ♦ Diamonds | **Verify**: how to check it | Add Tests, Find Bugs, Staff Review |
| ♥ Hearts | **Craft**: the finishing touches | Polish UI, Draft PR Note |

Lay cards in the slots and they're read left to right as one plan: context first, then each step in order. Above, *Git Diff → Patch Bug → Review my change* is a **Safe Ship**: the diff is shared with every step, the bug gets fixed, and the fix gets reviewed.

Tap cards (or press their numbers) and they line up in the order the work happens: look, find, fix, test, review, write it up. Pick *Patch Bug* and then *Find Bugs*, and Find Bugs still goes first. To set the order yourself, drag a card to the slot you want; drop it on a taken slot and the two swap.

Good combinations make named hands: Full House, Safe Ship, Build & Check, Look First and more. The table counts how many you've found.

The hand is dealt from your repo, too. Cards marked **YOUR REPO** come from what's actually there: the files you've changed, the file that grew too big, the TODO you just added. Agent skills found in the project or your home folder show up as foil cards.

## Every hand scores

The composer previews the hand before you play it: *Safe Ship ×4.5*. When the turn ends, it's scored from what the agent actually did:

- **Chips** for the work: the hand itself, each file edited, each check run. A tool that fails costs chips.
- **Mult** for playing it well: the hand's combo, each house rule in play, and a bonus when the agent both changed something and verified it without a failure.

Small hands just note their chips on the turn's "Worked for" line. Big ones (200 and up) get their own line, written out as a sum, `175 × 6.0 = 1050`. Click the chip in the header to see every hand this session as a bar.

The scoring rewards good engineering, not volume: a small change that's tested beats a big one that isn't.

## Drag, drop, discard

<p align="center">
  <img src="docs/screenshots/drag.jpg" alt="Dragging Add Tests: the table blurs back, four numbered slots and a Discard slot appear, and the card's full prompt shows at the bottom">
</p>

Click a card to add it to the input, or drag it. While you're dragging, the table steps back: four numbered places to play the card, a Discard slot, and the card spelled out at the bottom, with what it tells the agent and the hand it would make. Let go anywhere else and it goes back.

Drop a card on Discard, to the right, and it burns up and a new one is drawn in its place. The deck sits to the left, with the starter deck you're playing under it: Ship-Safe, Bug Hunt, PR Rescue or Flutter Craft. Open the deck (**B**) to pull any card directly.

<p align="center">
  <img src="docs/screenshots/deck.jpg" alt="The deck: every card grouped by suit, with search and filters">
</p>

## House rules

<p align="center">
  <img src="docs/screenshots/house-rules.jpg" alt="The House rules panel: Strict TDD, Minimal Diff, Staff Rigor, Zero New Deps and Auto-Verify, each with a switch">
</p>

House rules are standing instructions added to every prompt while they're on: *Minimal Diff*, *Staff Rigor*, *Strict TDD*, *Zero New Deps*, *Auto-Verify*. Turn them on and off from the header.

You don't buy them, you earn them. Clearing a goal wins one, and the table notices what you keep asking for ("you keep asking for tests") and offers a matching rule. New rules arrive switched off, so nothing changes your prompts without your say. If your project has an `AGENTS.md`, `CLAUDE.md` or `.cursorrules`, that's offered as a house rule too.

## Goals

The bar above the input suggests a goal from the state of the repo, like *Land this change*, with its checks: reviewed, checks pass, committed. Start it, and the agent keeps working turn after turn until every check clears, or until you pause it.

## The rest of the app

<p align="center">
  <img src="docs/screenshots/settings.jpg" width="49%" alt="Settings: the list of agents with on/off switches">
  <img src="docs/screenshots/appearance.jpg" width="49%" alt="Appearance: five table cloths, Baize, Midnight, Claret, Teal and Slate">
</p>

- **Any ACP agent.** Claude Code, Codex, Gemini, GitHub Copilot, Cursor, OpenCode, goose and Qwen Code are built in. Add others from the ACP registry or by command. The **Demo agent** runs a simulated session with no API key, so you can try everything first.
- **Pick the model** from the composer: the agent on the left, its models in a searchable list, and reasoning effort beside them.
- **Sessions by project**, in the sidebar, each with the project's own icon when it has one. The top bar shows where you are, *project / session*; click the project to start a new session there. A session is only kept once you send something.
- **Steer or queue.** Type while the agent works to queue a follow-up; **⌘⏎** interrupts it with your message instead.
- **Permission requests** appear inline: **Y** to allow, **N** to decline.
- **A terminal** beside the table (**`** to open). Start a prompt with `!` (or `$`) to run it as a shell command.
- **Your repo in the header**: branch, lines changed, the changed files. From there you can ask the agent to commit or review, or switch branches.
- **Table cloths.** Five felts that recolor the whole app.

## Keyboard

| Key | Does |
|---|---|
| **1** to **6** | Pick a card from the hand |
| **R** / **S** | Redraw the hand / sort it by suit |
| **B** | Open the deck |
| **F** | Forge a card of your own |
| **⏎** | Play the hand (or send what you typed) |
| **⌘⏎** | Steer: interrupt the agent with this |
| **`** | Terminal |
| **⌘N** | New session |
| **Y** / **N** | Allow / decline a permission request |

## Running it

Deckcode is a Flutter desktop app. It's built and tested on macOS.

```bash
git clone <this repo>
cd deckcode/packages/deckcode
flutter pub get
flutter run -d macos
```

You need Flutter with Dart 3.8 or newer. To use a real agent, install its CLI (for example Claude Code or Codex) and switch it on in **Settings → Agents**. Until then, the Demo agent works out of the box.

Run the tests from the same folder:

```bash
flutter test
```

## How it's put together

```
packages/
  deckcode/          the app
    lib/card_mode/   the table: hand, deck, combos, scoring, goals, house rules
    lib/terminal/    sessions and the agent conversation
    lib/theme/       type, the hand-drawn icon set, agent marks
  acp_client/        Agent Client Protocol client, agent registry, demo agent
```

Agents are spoken to over the [Agent Client Protocol](https://agentclientprotocol.com): Deckcode starts the agent's command, and everything (prompts, plans, tool calls, permission requests) goes over that one connection. Combos and prompts are compiled in `card_deck.dart`; the score for a turn is in `turn_state.dart`.
