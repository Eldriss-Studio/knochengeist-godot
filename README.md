<p align="center"><img src="media/banner.png" alt="Knochengeist: a ghost in your Godot editor. Ask it anything about Godot, and it answers, then flies to every click." width="100%"></p>

# Knochengeist for Godot

**Status:** beta, on Mac, Linux and Windows. Free and MIT licensed.

You're in the Godot editor, you can't find where something lives or how to make it, and the docs are in another window. Knochengeist adds Cartridge, the ghost in the toolbar, to the editor. Ask Cartridge in plain words and read the answer as it's written. Then press **Show me**, and Cartridge flies to each thing to click, in order, until you're done.

It answers through an AI tool you already use: Claude Code, Codex or GitHub Copilot. It has no account or server of its own, and it can't change your project: every click is yours.

<p align="center"><img src="media/strip.png" alt="1, Ask: Option+G, or right-click a node, a file or some code. 2, Read: the answer appears as it's written. 3, Follow: Cartridge flies to each thing to click, in order." width="100%"></p>

## Install

1. Download `knochengeist-helper-<version>.zip` from the [latest release](https://github.com/Eldriss-Studio/knochengeist-godot/releases/latest) and unzip it.
2. Copy its `addons/kg_helper` folder into your project's `addons` folder. Make the `addons` folder if your project doesn't have one.
3. In Godot, open **Project > Project Settings > Plugins** and turn on **Knochengeist**.

Cartridge appears in the toolbar and asks which AI tool answers you. Press **Pick…** and choose yours under **AI tool**. Until you pick one, it checks nothing and installs nothing.

You need **Godot 4.6 or newer**. Cartridge speaks your editor's language: Brazilian Portuguese, Spanish or English.

## Pick your AI tool

Each question is one run of the tool you pick, so it counts toward that tool's plan like anything else you ask it.

| You have | Pick | Set it up |
|---|---|---|
| A Claude plan | **Claude Code** | Install it from [claude.com/claude-code](https://claude.com/claude-code), then type `claude` in a terminal and sign in once. |
| A ChatGPT plan | **Codex** | The ChatGPT app for Mac includes it. Otherwise install it with `brew install --cask codex`, then run `codex login` once. |
| Any GitHub Copilot plan, Free included | **Copilot** | Install it with `brew install --cask copilot-cli` or `winget install GitHub.Copilot`, then run `copilot login` once. |
| No plan, but a key or a local model | **OpenRouter**, **DeepSeek**, **Ollama** or **LM Studio** | These run through Claude Code, without a Claude plan: install Claude Code, but don't sign in. OpenRouter and DeepSeek need a key, which Knochengeist keeps in your computer's keychain. Ollama and LM Studio need to be running, and a good model needs about 16 to 24 GB of graphics memory. |

If the tool isn't installed yet, **Install…** in Settings runs its own installer in a terminal window. The window closes by itself when it's done, and Cartridge tells you what's next.

Claude Code answers word by word and shows how much of your plan is left. Codex and Copilot answer all at once and don't report what's left.

## Ask

- Press **Option+G** (Alt+G on Windows and Linux), or click Cartridge and pick **Ask Cartridge**. Type your question and press Enter.
- If the answer involves clicks, press **Show me**. Esc stops it.
- Ask a follow-up in the box under the answer: Cartridge remembers the conversation until you close the card.
- **Right-click** a node, a file, an Inspector property or some code, and choose **Ask Cartridge about this**. In the script editor it asks about the lines you selected. (On Godot 4.6, the Inspector has no right-click entry.)
- When your game hits an error, Cartridge offers to explain it, with the error and the script lines around it. Nothing is sent until you press Ask.
- **Recent questions** in Cartridge's menu shows your last five answers again without asking your AI tool.

The first time you ask in a project, a window says exactly what will be sent and asks you to allow it.

## What it sends

This is the window you'll see, shown here for Claude Code. It names the tool and the company you picked, or says the question stays on your computer when you use a local model.

> To answer, Knochengeist runs the AI tool you picked in Settings, Claude Code, on this computer.
>
> Each question goes to Anthropic, with your account. It sends:
> - your question
> - the open scene's file name and the selected node
> - the names of what's on your screen in Godot: buttons, nodes in the Scene dock, files and folders in lists, Inspector properties, hints in text boxes and the labels beside boxes, the scripts and functions listed in the script editor, and the choices in a menu that is open
> - during Show me, what you clicked and typed in the boxes it pointed at
> - when you ask about something you right-clicked: its name, or the code you selected
> - in a follow-up, your last few questions and answers in that conversation
> - when your question names something in Godot, its reference pages from your own Godot
> - when you ask about an error from your game: its text and the script lines around it
>
> It never sends your password or sign-in, and it sends nothing else.
>
> Separately, once a day it asks GitHub whether a newer version of Knochengeist is out (turn that off in Settings), and once per Godot version it downloads Godot's manual from GitHub.

Your answer is kept for that project, outside its folder, and it asks again if a different tool would run.

It runs your own tool, unmodified and signed in by you, and never reads, stores or sends your login. It starts that tool with its own tools turned off, so it can only answer: it can't change your project or run commands. For Claude Code that's `--tools=` with your settings, plugins and MCP servers left out; for Codex, `codex exec` with its shell and web search off in a read-only sandbox; for Copilot, no tools and a settings folder of its own that holds only your account name. It stops the tool when you close the card or Godot.

It collects no usage data. It keeps your answers, and whether you said they helped, in the project's user data folder, plus a searchable copy of Godot's class reference built from your own Godot. Turning the add-on off deletes both.

## Settings

Click Cartridge, or open **Project > Tools > Knochengeist**. The menu's first line says which tool is answering, or what's wrong with it. With Claude Code, the second line shows your plan and how much of its limit is used. When the limit is nearly used up, that number moves to the first line. The tool's file and the last model are in Settings and in Copy debug info. **Settings…** holds:

- **AI tool**: where answers come from. Picking one checks it at once, with **Install…** or **Sign in…** when it needs it, or a **Key** box for OpenRouter and DeepSeek.
- **Model**: Sonnet, Fable, Opus or Haiku with Claude Code (Fable and Opus use your plan faster), or the service's own list for the others. Codex and Copilot pick their own.
- **Effort**: how long the AI tool thinks before answering. Low is the default and the fastest.
- **Location**: where the tool is installed, found by itself or picked with **Choose file…**.
- **Godot docs**, **Motion** (Reduce motion makes Cartridge appear instead of flying) and **Updates**.

The shortcut is a Godot editor shortcut: change it in **Editor Settings > Shortcuts**, under `knochengeist`.

## When something's wrong

When Cartridge can't answer, it's dimmed, and the first line of its menu says why, with the fix:

| The menu says | What to do |
|---|---|
| Your tool isn't found | **Install…** in the menu runs its installer in a terminal. Come back to Godot afterwards: it checks again. |
| Not signed in | **Sign in…** opens a terminal running the tool's sign-in. Sign in there, then come back to Godot. |
| The tool isn't at the file you chose | In **Settings…**, use **Choose file…** again, or **Find automatically**. |
| The tool won't start | **Show log** shows what it said. |

When you reach your plan's limit, the card says so and when it resets. For anything else, the card says "That didn't work": ask again, and if it keeps happening, open **Show log**.

To report a problem, use **Copy debug info…** in Cartridge's menu and paste it into a new issue in [this repo's Issues](https://github.com/Eldriss-Studio/knochengeist-godot/issues). It has the versions and how your tool is set up, never a token.

## Updating and turning it off

When a newer version is out, Cartridge's menu shows **Update to version…**. Press **Update**, then reload the project when it asks. If anything goes wrong, nothing changes. Cartridge checks once a day and never updates on its own.

To turn it off, untick it in **Project > Project Settings > Plugins**. That removes its shortcut, its log and the files it kept, and forgets that you allowed it to run your AI tool. To remove it completely, also delete the `addons/kg_helper` folder.

## With a Knochengeist course

If you're taking a Knochengeist course and its course page is running on your computer, Cartridge answers through the course page instead, so it knows your lesson and your progress. Through the course page, Cartridge is also told which ideas of the course you already know, so it can use words you have met and explain the new ones.

## Versions

| Version | Godot |
|---|---|
| 51 to 87 | 4.6 and newer |
| 28 to 50 | 4.7 and newer |
| 24 to 27 | 4.6 and newer (tested on 4.7) |

What changed in each version is in [CHANGELOG.md](CHANGELOG.md).

## License and credits

MIT licensed ([LICENSE](LICENSE)). The Godot manual pages it reads are the [Godot Engine documentation](https://docs.godotengine.org) by Juan Linietsky, Ariel Manzur and the Godot community, under [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/). The class reference is part of the Godot Engine (MIT), by the same authors and contributors.

The add-on is plain GDScript in `addons/kg_helper/`, with the prompts it asks with in `addons/kg_helper/prompts/`. It's tested in real headless Godot, on Mac, Linux and Windows, against stand-ins for the AI tools and for the person using it.

**Why "Knochengeist"?** It's German for "bone ghost": you can see its bones through it.
