<p align="center">
  <img src="docs/icon.png" width="128" alt="Deckcode icon: two playing cards on green felt, a spade with a prompt arrow">
</p>

<h1 align="center">Deckcode</h1>

<p align="center">
  <b>Repeatable, verified workflows for any coding agent.</b><br>
  A macOS app for Claude Code, Codex, Gemini and any agent that speaks the Agent Client Protocol.
</p>

<p align="center">
  <img src="docs/screenshots/table.png" alt="A workflow of Git Diff, Find Bugs and Patch Bug. The table says it sends two requests and that nothing checks the change yet.">
</p>

You ask a coding agent for the same things in the same order: look at the diff, find the bug, fix it, run the tests. Deckcode saves that order as a workflow. It sends each step to your agent, stops when something needs you, and shows what the agent did to back up its answer.

## How it works

1. **Pick up to four cards.** Each card is a prompt. Context cards, such as *Git Diff*, are shared by every step. Every other card is one request.
2. **Preview.** Read the exact requests before they go out (**⌘⇧P**). If a change has no check after it, the table offers to add one.
3. **Send.** Steps run one after another. A fix is told to work on what the review before it found. If the agent asks a question, a check fails or a test step shows no passing test, the remaining steps wait for you. They also wait if you stop, quit or the agent fails.
4. **Save it.** Load the workflow in any project and with any agent. Export it as a `.deck.json` file to share it.

The same project always shows the same cards in the same places. Up to three suggestions come first, based on what is in the repository: a failed command, a merge conflict, changes without tests.

## What counts as verified

Deckcode reads the agent's reported tool calls, not its summary.

- **A check passes** when a test, lint or analyzer command it recognizes succeeds. Commands that can hide their result, such as `flutter test | tail` or `flutter test || true`, don't count.
- **An edit cancels earlier results.** That includes common shell edits such as `sed -i` and `git checkout`.
- **A failed check stays failed** until the same command passes.
- **A review counts** when the agent names a file that it opened, or that appeared in a diff it ran, since the last edit. Otherwise the result says *Review not confirmed*. To complete a goal, the file must also be part of your change.

This is evidence, not proof. Deckcode relies on what the agent reports and recognizes commands by their text. It can miss an unusual test command or an edit made inside a script, and it can't tell whether a review was any good. Keep your CI.

<p align="center">
  <img src="docs/screenshots/results.png" alt="The checkout demo with three cart totals and a result that reads 1 edit, checks passed">
</p>

## Try it

[Download the latest release](https://github.com/bernaferrari/deckcode/releases/latest) for Apple silicon or Intel, or [watch the 20-second demo](https://bernaferrari.github.io/deckcode/). Current builds aren't notarized, so macOS may block the first launch. The release includes a SHA-256 checksum.

**Run the demo** works without an account, an API key or a project. It is a simulation and changes no files. For real work, press **⌘O**, choose a folder and pick an agent. Its command-line tool has to be installed; **Settings → Agents** shows which ones are.

<details>
<summary><b>More features</b></summary>

- **Your own cards.** Press **F** to write one. Cards made from skills in your project are in **All cards** (**B**).
- **House rules** are standing instructions added to every request, such as *Minimal Diff* or *Strict TDD*.
- **Goals**, such as *Review, check and commit*, keep a real agent going until every check is met. A goal pauses on a failure, a question or after eight turns.
- **Queue or interrupt.** Type while the agent works to queue a request, or press **⌘⏎** to interrupt. Queued work waits for the Git branch it was written on.
- **Context.** Type `@` to attach a file. `@git`, `@git:staged`, `@git:status` and `@git:log` attach Git output from the selected folder.
- **Terminal.** Press the backtick key. **Prepare fix** turns a failed command into a card.
- **Sharing.** Exported files include the full text of your own cards, so check them for private details. Importing never sends anything.
- **Your data** stays on this Mac, in SQLite under Application Support. Your agent handles requests under its own terms.

| Key | Does |
|---|---|
| **1** to **6** | Pick a card |
| **⌘1** to **⌘9** | Load a saved workflow |
| **Space** | Select the suggested cards |
| **⌘⇧P** / **⏎** | Preview / send |
| **⌘P** or **B** | Search all cards |
| **D** / **R** | Put a card away / bring them all back |
| **Y** / **N** | Allow / decline a permission request |

</details>

## Build it

You need macOS and a recent Flutter from the main channel (3.47 or newer).

```bash
git clone https://github.com/bernaferrari/deckcode.git
cd deckcode/packages/deckcode
flutter pub get
flutter run -d macos
```

Run `flutter test` in `packages/deckcode` and `packages/acp_client`. `tool/package_macos.sh` builds the disk image, and its header explains signing and notarization. To redraw the images above, run `RENDER_DIR=/tmp/renders flutter test test/render`.

`packages/deckcode` is the app and `packages/acp_client` is the [Agent Client Protocol](https://agentclientprotocol.com) client. In `lib/card_mode`, `card_deck.dart` builds the requests, `play_queue.dart` runs them and `turn_report.dart` decides what counts as evidence.

## License

[MIT](LICENSE). The bundled IBM Plex and Libre Caslon fonts use the SIL Open Font License.
