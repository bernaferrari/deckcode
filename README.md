<p align="center">
  <img src="docs/icon.png" width="128" alt="Deckcode icon: two playing cards on green felt, a spade with a prompt arrow">
</p>

<h1 align="center">Deckcode</h1>

<p align="center">
  <b>Play your coding agent like a hand of cards.</b><br>
  A macOS app for Claude Code, Codex, Gemini and any agent that speaks the Agent Client Protocol.
</p>

<p align="center">
  <img src="docs/screenshots/checkout.png" alt="The practice hand for a checkout bug with Git Diff, Patch Bug and Add Tests">
</p>

---

Most of what you ask a coding agent is the same dozen requests: look at the diff, fix the bug, add tests, review it, commit. Deckcode turns those into cards. You pick a few, the table tells you what they make, and you play the hand. The agent does the work; you watch it, steer it, and keep going.

You can also type a request or add a note to a hand.

## Try it on macOS

[Download Deckcode](https://github.com/bernaferrari/deckcode/releases/latest/download/Deckcode.dmg) for Apple silicon or Intel, or [watch a 20-second hand](https://bernaferrari.github.io/deckcode/). Open the disk image and drag Deckcode to Applications. This build has no Developer ID signature or notarization. macOS may block it. The [release page](https://github.com/bernaferrari/deckcode/releases/latest) includes a SHA-256 checksum. You can also [build from source](#running-it).

Choose **Preview requests** to inspect the two steps, or **Play checkout demo** to see why a $50 cart still pays for delivery. The simulated agent fixes the comparison and reports three sample checks. The practice hand runs locally without a CLI or API key. Demo checks never count toward project goals, and Demo messages stay out of the history sent to real agents. **Skip demo** goes straight to the table. To replay it, choose the Demo agent and open the starter deck menu.

Choose **Open folder** in the toolbar or press **⌘O** to pick a folder and an agent. If you select a coding agent first, Deckcode asks for a folder before starting it. New sessions in the same folder remember your choice while its conversations are open. Inspect a finished card by clicking its result under the answer. You'll see the tool output the agent reported and can copy its response.

In **Settings → Updates**, you can opt into automatic downloads. Deckcode checks GitHub at launch up to once a day and compares the disk image with the SHA-256 digest from the release. You decide when to install it.

## A quick review

Open a project with staged changes. When the table suggests **Review staged changes**, press **Space** to select *Staged Diff → Staff Review*. Inspect the cards, add a note if you like, then press **Enter** to send. **Esc** clears the selection. These shortcuts work when the table has focus. In the text box, Space types a space.

The suggestion changes with the project. Mixed changes get both diffs. A failed command or merge conflict takes priority. On a clean branch, Deckcode can offer the last saved hand you played successfully in that folder or help you catch up on recent commits.

## The table

<p align="center">
  <img src="docs/screenshots/table.png" alt="Git Diff shared across Find Bugs and Patch Bug, with two requests ready to send">
</p>

Every card is a prompt, and its suit says what kind of move it is:

| Suit | Role | Examples |
|---|---|---|
| ♣ Clubs | **Context**: what to look at | Git Diff, Staged Diff, Recent Log |
| ♠ Spades | **Code**: what to change | Patch Bug, Clean Refactor, Harden Errors |
| ♦ Diamonds | **Verify**: how to check it | Add Tests, Find Bugs, Staff Review |
| ♥ Hearts | **Craft**: the finishing touches | Polish UI, Draft PR Note |

Read the plan from left to right. In the example above, *Git Diff → Find Bugs → Patch Bug* makes **Hunt & Fix**. The agent gets two requests. It inspects the diff for bugs first, then works on a fix. Choose *Add Tests* to check the patch.

Tap cards, or press their numbers, and they line up in the order the work happens: look, find, fix, test, review, write it up. Pick *Patch Bug* before *Find Bugs* and Find Bugs still goes first. To choose the order yourself, drag a card to the slot you want; drop it on a taken slot and the two swap. An empty table suggests where to start, and after that the next open slot names the suit that would improve the hand.

Good combinations make named hands: Full House, Safe Ship, Build & Check, Look First and more. The table keeps count of the ones you've found.

The hand is dealt from your repo, too. Cards marked **YOUR REPO** come from what's there: the files you changed, the file that grew too big, the TODO you just added. Agent skills found in the project or your home folder join the deck as well.

## Preview and reuse a hand

![Previewing two simulated requests with Minimal Diff](docs/screenshots/preview.png)

The send button shows the request count. Click **Preview** or press **⌘⇧P** to inspect the requests in order. You can read the prompts and see how many requests the hand will send. With a real agent you can also inspect attached files and Git context. File mentions stay inside the selected folder. Git cards and `@git`, `@git:staged`, `@git:status` and `@git:log` also use that folder. To include the whole repository, type `@git:repo`, `@git:repo:staged`, `@git:repo:status` or `@git:repo:log`. Mentions in backticks and terminal output are treated as literal text. Each action gets a fresh copy of the shared context when it runs. A hand made up entirely of context cards sends one inspection request.

- **Pin to hand** keeps up to two deck cards available across plays, redraws and deck changes. Unpin a card in Preview before discarding it.
- **Save hand** remembers the order of deck and forged cards. Open the starter deck menu to load it again, then add a note or change the house rules. Loading a hand never sends it. Open Preview again to update or forget it.
- Repo cards, follow-ups and skills depend on the current workspace and stay out of saved hands.

## My collection

Click the cards icon beside House rules to see discovered combinations, verified hands and completed goals. Hover over a combination for its recipe. Turn off **Show rewards** to hide scores, chip animations and card offers. Check results and goal completions stay visible, progress still counts, and new rules are available under House rules. Switch on **Table sounds** here for quiet cues when picking, discarding and completing cards.

- Star saved hands to put them within reach above the table. Deckcode remembers the starter deck you select for each project folder.
- Press **F** to forge a card with a suit, illustration and prompt. It stays in the deck across launches. Repeat a typed request in a session and the table offers to turn it into a card.
- Check the hands you want to share, then choose **Export selected**. The resulting `.deck.json` file contains built-in card IDs and the full prompts of custom cards. Review custom prompts for private information before sharing. **Import deck** lets you inspect the prompts first. It keeps both copies when names collide and never sends a request.
- The dealer looks for changes to access-related files, declarations and large diffs. It can suggest finding callers, checking edge cases or planning smaller commits. A restored agent session idle for eight hours can offer a recap.

## What earns chips

A hand describes the plan. For example, *Find Bugs → Patch Bug* is **Hunt & Fix**. Add shared context and a check after the patch to make **Safe Ship**. A **Full House** also needs a craft step.

A reported review earns 20 chips. Passing checks earn 20 more. Each can count once per turn. The final request in a combination can multiply those chips.

Deckcode recognizes checks run from subfolders, such as `cd packages/deckcode && flutter test`. The directory is part of the command, so passing the same check in another folder won’t clear a failure.

An edit invalidates earlier passes. A failed check stays open for the rest of the turn until that command passes, even if a different command succeeds. Interrupted turns, unanswered questions and turns with outstanding check failures earn zero.

Click the chip count for the session breakdown. Hover over a bar to see what earned the chips.

<p align="center">
  <img src="docs/screenshots/results.png" alt="The checkout demo shows three cart totals, passing checks and the receipt for Add Tests">
</p>

## Drag, discard, draw

<p align="center">
  <img src="docs/screenshots/drag.png" alt="Dragging Add Tests after a run: the table steps back to four numbered slots and a Discard spot, slot 2 lit under the card, and its prompt spelled out below">
</p>

Click a card to add it to the input, or drag it. While a card is up, the table steps back and shows where it can go. The slot it would land in is lit, and the card's prompt and the hand it would make are spelled out. Let go anywhere else and it returns to the hand.

**Discard** (**D**) throws away the card under the pointer and draws a new one. The deck sits on the left with the starter deck you're playing under it: Balanced, Bug Hunt, PR Rescue or Flutter Craft. Refills follow the chosen deck order. Skills stay available through search. Press **⌘P** to search by title, role or prompt. Use **↑** and **↓** to read matching prompts and **Enter** to select a card. When all four slots are full, drag onto a specific slot to replace its card.

<p align="center">
  <img src="docs/screenshots/card-search.png" alt="Searching for review highlights Staff Review and shows its prompt on the right">
</p>

## House rules

<p align="center">
  <img src="docs/screenshots/house-rules.png" alt="The House rules panel: Strict TDD, Minimal Diff, Staff Rigor, Zero New Deps and Auto-Verify, each with a switch">
</p>

House rules are standing instructions added to every prompt while they're on: *Minimal Diff*, *Staff Rigor*, *Strict TDD*, *Zero New Deps*, *Auto-Verify*. Switch them from the top bar.

All five rules are available immediately. Minimal Diff starts on for a new user. Deckcode can suggest a rule based on repeated requests or a project file such as `AGENTS.md`, `CLAUDE.md` or `.cursorrules`. Suggestions stay off until you enable them.

## Goals

After you work with a coding agent in a Git repository, the input can suggest a goal such as *Review, check and commit*. Hover to see the checks. A running goal shows progress and elapsed time above the input. It pauses on a failed turn, a detected question or after eight turns. Resuming gives the goal another eight turns and preserves elapsed time.

Deckcode uses reported tool activity, review receipts and local Git state as evidence. Edits reopen verification. A failed check needs a successful rerun. A review requires a reported finding or result, and a push needs the original branch tip to be caught up with its tracked upstream. Agents that omit tool details may leave checks open.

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
- **Sessions by project** in the sidebar, each with the project's own icon when it has one. The top bar shows where you are, *project / session*. A draft, a name or a first prompt keeps the session. When you open your first folder, Deckcode copies the draft and selected cards into the new session. After a restart, it restores your draft and card order. Hands containing terminal output stay in memory only. Deckcode stores messages in SQLite under Application Support. On first launch it imports previous sessions and retains the old preferences as a recovery copy.
- **Steer or queue.** Type while the agent works to queue a follow-up. **⌘⏎** interrupts it with your message. If Deckcode detects a question or an unresolved failed check halfway through a hand, the remaining cards wait at the front of the queue. Reply normally, then choose **Resume queue** when ready. Each queued request shows its agent and, when available, its Git branch. Switch back to that branch before resuming. After a restart, saved requests wait for **Resume queue**. Automatic goal steps and requests containing terminal cards stay out of the saved queue. Closing a session discards its pending work after confirmation.
- **Permission requests** appear inline: **Y** to allow, **N** to decline.
- **A terminal** beside the table (press the backtick key outside a text field). Type local commands in the terminal. Messages starting with `!` or `$` stay in the agent composer. **Prepare fix** adds the failed command and its output to your hand for review before sending. Use the history icon to keep the last 20 completed commands and their output on this Mac. This setting is off by default for each session. Clearing history removes its saved copy.
- **Your repo in the top bar**: branch, lines changed and the changed files. With a real agent you can request a commit or review, or switch branches. Branch switching waits until agents and terminal commands in that worktree are idle. The Demo branch list is read-only.

## Keyboard

| Key | Does |
|---|---|
| **1** to **6** | Pick a card from the hand |
| **⌘1** to **⌘9** | Load a saved hand in deck menu order |
| **D** | Discard the card under the pointer |
| **R** / **S** | Redraw the hand / sort it by suit |
| **⌘O** | Open a project folder and choose an agent |
| **⌘P** / **B** | Search cards / browse the deck |
| **Space** | Select the suggested hand while the table has focus |
| **⌘⇧P** | Preview the selected requests |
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

To use a real agent, install its CLI (Claude Code or Codex, for example) and switch it on in **Settings → Agents**. Presets that use the Node launcher also need <code>npx</code> on your PATH. Settings flags a missing launcher. The Demo agent works out of the box.

Run the tests from the same folder:

```bash
flutter test
```

Use `tool/package_macos.sh` from the app package after fetching dependencies to build and verify a disk image in `build/distribution`. To capture the practice hand video, set `FILM_DIR` and `RENDER_DIR` to empty directories when running `flutter test test/render/checkout_test.dart`. Encode the numbered PNGs in `FILM_DIR` at 20 frames per second.

The preview comes from the widget render suite. The other screenshots come from the real app, driven from inside by an integration test against a small demo repo. It runs on in-memory settings, so yours are left alone:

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

Agents are spoken to over the [Agent Client Protocol](https://agentclientprotocol.com). Deckcode starts the agent's command, and everything (prompts, plans, tool calls, permission requests) goes over that one connection. The hand compiler lives in `card_deck.dart`. `play_queue.dart` handles turn execution, cancellation and retries. `table_goals.dart` schedules follow-ups and tracks goal runs. The score, follow-up cards and goal engine share the activity recorded in `turn_report.dart`.
