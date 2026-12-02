<p align="center">
  <img src="docs/icon.png" width="128" alt="Deckcode icon: two playing cards on green felt, a spade with a prompt arrow">
</p>

<h1 align="center">Deckcode</h1>

<p align="center">
  <b>Play your coding agent like a hand of cards.</b><br>
  A macOS app for Claude Code, Codex, Gemini and any agent that speaks the Agent Client Protocol.
</p>

<p align="center">
  <img src="docs/screenshots/session.png" alt="A Deckcode session: the hand played as a plan in the top bar, the agent's answer with a diff and its score, and the next hand resting on the input">
</p>

---

Most of what you ask a coding agent is the same dozen requests: look at the diff, fix the bug, add tests, review it, commit. Deckcode turns those into cards. You pick a few, the table tells you what they make, and you play the hand. The agent does the work; you watch it, steer it, and keep going.

There's still a plain text box. Cards are a faster way to say the usual things, not the only way to say anything.

## The table

<p align="center">
  <img src="docs/screenshots/table.png" alt="The opening table: Git Diff, Patch Bug and Review my change in three slots, read as a Safe Ship ×4.5, with the rest of the hand below and the deck on the left">
</p>

Every card is a prompt, and its suit says what kind of move it is:

| Suit | Role | Examples |
|---|---|---|
| ♣ Clubs | **Context**: what to look at | Git Diff, Staged Diff, Recent Log |
| ♠ Spades | **Code**: what to change | Patch Bug, Clean Refactor, Harden Errors |
| ♦ Diamonds | **Verify**: how to check it | Add Tests, Find Bugs, Staff Review |
| ♥ Hearts | **Craft**: the finishing touches | Polish UI, Draft PR Note |

Cards on the table are read left to right as one plan. Above, *Git Diff → Patch Bug → Review my change* is a **Safe Ship**: the diff is shared with every step, the bug gets fixed, and the fix gets reviewed. The line under the slots says what the hand makes and which card would make it better.

Tap cards, or press their numbers, and they line up in the order the work happens: look, find, fix, test, review, write it up. Pick *Patch Bug* before *Find Bugs* and Find Bugs still goes first. To choose the order yourself, drag a card to the slot you want; drop it on a taken slot and the two swap. An empty table suggests where to start, and after that the next open slot names the suit that would improve the hand.

Good combinations make named hands: Full House, Safe Ship, Build & Check, Look First and more. The table keeps count of the ones you've found.

The hand is dealt from your repo, too. Cards marked **YOUR REPO** come from what's there: the files you changed, the file that grew too big, the TODO you just added. Agent skills found in the project or your home folder join the deck as well.

## Every hand scores

The input previews the hand before you play it: *Safe Ship ×4.5*. When the turn ends, it's scored from what the agent actually did:

- **Chips** for the work: the hand itself, each file edited, each check run. A tool that fails costs chips.
- **Mult** for playing it well: the hand's combo, each house rule in play, and a bonus when the agent changed something and verified it without a failure.

Small turns note their chips on the "Worked for" line, as `+140`. Big ones get a line of their own, written as a sum: `190 × 5.5 = 1045`, or `≈` when the payout is rounded. Click the chip count in the top bar to see every hand of the session.

The scoring rewards good engineering, not volume: a small change that's tested beats a big one that isn't.

## Drag, discard, draw

<p align="center">
  <img src="docs/screenshots/drag.png" alt="Dragging Add Tests after a run: the table steps back to four numbered slots and a Discard spot, slot 2 lit under the card, and its prompt spelled out below">
</p>

Click a card to add it to the input, or drag it. While a card is up, the table steps back and shows where it can go. The slot it would land in is lit, and the card's prompt and the hand it would make are spelled out. Let go anywhere else and it returns to the hand.

**Discard** (**D**) throws away the card under the pointer and draws a new one. The deck sits on the left with the starter deck you're playing under it: Balanced, Bug Hunt, PR Rescue or Flutter Craft. Open it (**B**) to search every card and pull one directly. Hover a card to read its whole prompt beside the grid.

<p align="center">
  <img src="docs/screenshots/deck.png" alt="The deck: cards grouped by suit with search and filters, and Patch Bug's full prompt in a reading pane on the right">
</p>

## House rules

<p align="center">
  <img src="docs/screenshots/house-rules.png" alt="The House rules panel: Strict TDD, Minimal Diff, Staff Rigor, Zero New Deps and Auto-Verify, each with a switch">
</p>

House rules are standing instructions added to every prompt while they're on: *Minimal Diff*, *Staff Rigor*, *Strict TDD*, *Zero New Deps*, *Auto-Verify*. Switch them from the top bar.

You don't pick them from a menu, you earn them. Clearing a goal wins one. The table also notices what you keep asking for ("you keep asking for tests") and offers a matching rule. New rules arrive switched off, so nothing changes your prompts without your say. If the project has an `AGENTS.md`, `CLAUDE.md` or `.cursorrules`, that's offered as a house rule too.

## Goals

The input suggests a goal from the state of the repo, such as *Review, check and commit*. Hover it to see its checks. Start it, and the agent keeps working turn after turn until every check clears or you pause it. A running goal docks above the input with its progress and time.

## Settings

<p align="center">
  <img src="docs/screenshots/settings.jpg" width="49%" alt="Settings, Agents: each agent with whether its command is installed and a switch">
  <img src="docs/screenshots/appearance.jpg" width="49%" alt="Settings, Appearance: a table cloth preview with eight felts, three card backs and the sidebar style">
</p>

- **Any ACP agent.** Claude Code, Codex, Gemini, GitHub Copilot, Cursor, OpenCode, goose and Qwen Code are built in, each marked installed or not. Add others from the ACP registry or by command. The **Demo agent** runs a simulated session with no API key, so you can try everything first.
- **Table cloths.** Eight felts (Baize, Midnight, Claret, Teal, Slate, Plum, Tobacco, Ink) that recolour the whole app.
- **Card backs.** Lattice, Harbour or Deco, on every deck, dealt card and house rule.
- **Sidebar.** Icons only, or with your sessions listed (**⌘B**).

## The rest of the app

- **Pick the model** from the input: the agent on the left, its models in a searchable list, and reasoning effort beside them.
- **Sessions by project** in the sidebar, each with the project's own icon when it has one. The top bar shows where you are, *project / session*. A session is only kept once you send something.
- **Steer or queue.** Type while the agent works to queue a follow-up; **⌘⏎** interrupts it with your message instead.
- **Permission requests** appear inline: **Y** to allow, **N** to decline.
- **A terminal** beside the table (**`**). Start a prompt with `!` or `$` to run it as a shell command.
- **Your repo in the top bar**: branch, lines changed and the changed files. From there you can ask the agent to commit or review, or switch branches.

## Keyboard

| Key | Does |
|---|---|
| **1** to **6** | Pick a card from the hand |
| **D** | Discard the card under the pointer |
| **R** / **S** | Redraw the hand / sort it by suit |
| **B** | Open the deck |
| **F** | Forge a card of your own |
| **⏎** | Play the hand, or send what you typed |
| **⌘⏎** | Steer: interrupt the agent with this |
| **`** | Terminal |
| **⌘N** | New session |
| **⌘B** | Sidebar: icons or full |
| **Y** / **N** | Allow / decline a permission request |

## Running it

Deckcode is a Flutter desktop app, built and tested on macOS. It uses the `material_ui` package, so it needs a recent Flutter (3.47 or newer; the main channel today).

```bash
git clone https://github.com/bernaferrari/deckcode.git
cd deckcode/packages/deckcode
flutter pub get
flutter run -d macos
```

To use a real agent, install its CLI (Claude Code or Codex, for example) and switch it on in **Settings → Agents**. Until then, the Demo agent works out of the box.

Run the tests from the same folder:

```bash
flutter test
```

The screenshots above come from the real app, driven from inside by an integration test against a small demo repo. It runs on in-memory settings, so yours are left alone:

```bash
tool/make_demo_repo.sh /tmp/shots
swiftc -O tool/window_id.swift -o /tmp/shots/window_id
flutter test integration_test/readme_shots_test.dart -d macos \
  --dart-define=SHOTS_DIR=/tmp/shots \
  --dart-define=SHOTS_REPO=/tmp/shots/pocket-ledger \
  --dart-define=SHOTS_WINDOW_TOOL=/tmp/shots/window_id
```

## How it's put together

```
packages/
  deckcode/          the app
    lib/card_mode/   the table: hand, deck, combos, scoring, goals, house rules
    lib/terminal/    sessions, the agent conversation, markdown replies
    lib/theme/       type, the hand-drawn icon set, agent marks
  acp_client/        Agent Client Protocol client, agent registry, demo agent
```

Agents are spoken to over the [Agent Client Protocol](https://agentclientprotocol.com). Deckcode starts the agent's command, and everything (prompts, plans, tool calls, permission requests) goes over that one connection. Combos and prompts are compiled in `card_deck.dart`; a turn's score is worked out in `turn_state.dart`.
