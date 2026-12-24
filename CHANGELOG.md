# Changelog

The helper's versions, newest first. The version is the one in `addons/kg_helper/plugin.cfg`.

## Version 88

- **Two things with one name:** When two buttons, rows or boxes on your screen share a name, Show me can now ring the one a step means. The Inspector's "Sprite2D" button is no longer mistaken for the 2D toolbar's "Sprite2D" menu, and each plugin's row in Project Settings > Plugins is found by its plugin's name instead of the "On" every row shares.
- **Which one?** When a step names a button that appears twice in the same place, Cartridge asks your AI tool which one the step means before ringing it. If no answer comes within 10 seconds, the walk goes on as before.
- **Show me can set sound and image files:** Show me can now walk you through putting a sound file on Stream or an image file on Texture. If the property is still empty at the end, Cartridge says so instead of saying you are done.

## Version 87

- **Hints first with a course page too:** When a Knochengeist course page is running, Cartridge's answers now start with a hint, as they already do without the course page. Press "Another hint" for a sharper one, or "Tell me" for the full answer. The "Hints first" switch in Settings turns it off.

## Version 86

- **Thinking lines:** While Cartridge thinks, the card now shows every thinking line in order. A slow screen frame no longer makes it skip from "Thinking…" to "Almost have it…".

## Version 85

- **Cartridge now draws a box around the node it talks about.** When an answer points at a node of your scene, a red box with the node's name shows around it in the 2D or 3D view. It goes away when you close the card or press "Show me". Nothing new is sent to the AI.

## Version 84

- **The hint card and the thinking card are quieter.** On a hint, only "Another hint" and "Show me" have an outline, and "Tell me" and "Close" are plain text. While Cartridge thinks, the card shows your question, and "Stop" is plain text. Quiet grey text is easier to read.

## Version 83

- **Cartridge gives a hint first.** Cartridge now shows a small hint before the full answer. Press "Tell me" to get the full answer, or turn hints off in Settings > Options.

## Version 82

- **OpenRouter now starts with the Free Models Router.** If you use OpenRouter and have not picked a model, Cartridge now uses OpenRouter's "Free Models Router". It picks a free model for each question, so the old failure about "the model set in Settings" should not come back. If OpenRouter refuses a model, the card now has a "Settings…" button that opens the list.

## Version 81

- **The ghost in the toolbar is now called Cartridge.** The ghost in the toolbar is now called Cartridge in every menu and message, and the product is called Knochengeist. The Settings list is now headed "AI tool". Nothing else changed in what it does or sends.

## Version 80

- **The answer card keeps your earlier questions and answers.** The answer card now shows your question above the answer, and it keeps the earlier questions and answers when you ask a follow-up. Scroll up to read them. After a Show me, the card comes back when the steps end, with your question, the answer, and the ghost's last words, so you can ask the next thing without starting again.

## Version 79

- **The ghost shows when the AI tool can't answer.** When the AI tool can't answer, the ghost now shows a small amber "!" mark, and asking opens a card with one button that fixes the problem instead of the ask box. Settings can now recheck a local app with "Try again" and check your Copilot sign-in with "Check sign-in now". Once you sign in and come back to Godot, the mark goes away and the card closes by itself.

## Version 78

- **Settings keeps one size.** The window has the same width whichever AI you pick, and it no longer leaves an empty band above Cancel and Save. A long location of the AI tool shows its file name, and the sign-in line wraps. With the keyboard, Settings opens on the AI list, and Tab ends on Cancel, then Save. The box under an answer is now named "Follow-up question" for screen readers.

## Version 77

- **Settings now explains itself in plain words.** Two grey lines sit under the AI list and under Effort. They say who answers and what Effort does. Under OpenRouter and DeepSeek you now see a key label, like "OpenRouter key", and a link, like "Get an OpenRouter key", that opens the page where you make one. OpenRouter's Model list shows each model's readable name. The model is still saved by its id. The line under the AI list says who answers, like "OpenRouter answers. Claude Code, a program on this computer, carries the question." Godot's class reference is now called "built-in help". In a short editor, Settings scrolls, so Save and Cancel stay in view.

## Version 76

- **Knochengeist's home on GitHub has a new name and address: github.com/Eldriss-Studio/knochengeist-godot.** The links in the ghost's menu (the guide, the list of versions, report a problem), the update check and the manual download now use the new address, and the download file keeps its name. Older versions keep working, because GitHub sends the old address on to the new one, so they still find updates.

## Version 75

- **The ghost's menu is shorter, and Copy debug info shows more.** The menu now has at most two grey rows. The first says "Using Claude Code". The second shows your plan and the limit in use, like "Claude Max 20x · Weekly limit: 2% used, resets in 6 days". When the limit is nearly used up (the ring shows, from 80%), the number moves to the first row: "Using Claude Code · Weekly limit: 86% used, resets in 6 days". With an API key, the cost of your last question is shown in cents, like "Last question cost about 1.2¢". Copy debug info now lists the plan, the usage and the last model, and it writes your home folder as "~" on every system. The tool's file and the last model are still in Settings. When you tick "Include my last 5 answers that didn't help", the box grows so the added text shows without scrolling.
- **A Show me label no longer covers a small dialog.** When the thing to click is in a small dialog, like the "Please Confirm..." box that asks which scene is the main one, the label used to sit inside the dialog. It was cut off at the top and hid the dialog's own message. Now, when the dialog has no room, the label is drawn next to it: above when there is room, else below, else to a side. The ring and the ghost stay on the button.
- **The permission window now keeps Allow and Don't allow in view.** After you pressed **What it sends**, the window could grow past the bottom of the editor and hide both buttons. The list now scrolls when it is taller than half the editor, and the window is centred again. The same list under About > "What Knochengeist sends" scrolls the same way.
- **Asking a question now works on Windows when your AI tool is in a folder Windows has to put in quotes, like one with a space in its name.** A user name like "Ana Maria" could make every question fail with "That didn't work. Try again, or open Show log in the ghost's menu to see why.", even though Settings said the tool was ready. Building the Godot reference pages had the same problem, and that is fixed too.
- **The ghost now tells you when the course page and the helper are different versions, even before you pick an AI tool.** The message says "The course page and Knochengeist are different versions. Choose Project > Reload Current Project." The card that asks you to pick a tool could replace it, so you never saw it. Now the card shows the message too.

## Version 74

- **"Did this help?" now has real buttons, and the note box says what it is for.** "Yes" and "No" are small outlined buttons instead of flat words. After you press No, the label "What was wrong? (optional)" stays above the note box while you type. A line under the box says "Kept only on this computer". The warning about a name the helper could not find in your Godot is now drawn in full-strength letters, so you can read it.

## Version 73

- **The ghost's question now shows in full, and it is easier to read and to find.** When the helper writes a question for you, the card shows the whole question above the box if it does not fit on one line. That line goes away when you type your own question. Selected text in the ask box is now dark letters on a soft red highlight, so it is easy to read. "Ask the ghost about this" is now the first row of Godot's right-click menus, with a line under it.

## Version 72

- **The card is calmer while it waits, and the permission window says where your question goes.** While the permission window is open, the card no longer looks busy. The first line is a plain "Thinking…", and "Almost have it…" shows only after a long wait. A line also shows while Show me is getting its clicks ready. The permission window now starts with one bold line about where the question goes, and the full list is behind a **What it sends** button.

## Version 71

- **The hello now rings the ghost, and you can replay it.** The ghost flies to its button and rings it, and the hello is the label beside it. A click on the words closes it. A click on the ghost closes it and opens the menu. It also closes when you open a menu or the update window. The ghost's menu has a new **Getting started** entry that shows the hello again. The problem hello now says "Click the ghost to fix it."

## Version 70

- **The hello, a note, the card and a step label no longer cover each other.** The hello leaves before anything else speaks. A note that comes while the card is open is a quiet line under the answer, and an error offer waits until you close the card. You can drag the card by its edge, and a double-click on the edge puts it back. A Show me step label now shows all its words at once, and it stays off the ringed thing and the list beside it when there is room.
- **A Show me step can now name an Inspector section.** The ghost rings the header of a section, like Transform, and a click on it opens or folds the section. With only the keyboard, Enter does the same.

## Version 69

- **You can now do a tab step in a Show me walk with only the keyboard.** When a walk rings a tab, like the Signals tab of the Node dock, press Enter to open it and the walk goes on. Before, nothing had the keyboard and the walk was stuck.
- **A Show me walk now says so when it loses track.** If your AI tool names something the ghost cannot find on screen, the card says "I lost track of where we were. Ask me again with Option+G." Before, it showed the AI tool's sentence as if the walk had gone well.
- **A Show me step that asks for a value a number box or slider already holds now ends.** Before, the walk waited for a change that never came and then gave up. Now the step ends after you leave the box alone for 2.5 seconds, as it does for a text box that already holds its text.
- **A Show me walk can now point at an item inside a submenu of Godot's top menu bar.** The ghost rings the menu, then the submenu, then the item, like Editor > Editor Layout > Save Layout.... Your AI tool can now name these items in its steps.
- **A Show me step can now ring the right toolbar button when several have the same hint.** The Move, Rotate and Scale buttons of the 3D toolbar, and the Select, Move and Rotate buttons of the 2D toolbar, are now called by the name Godot shows, like `Rotate Mode`. Before, they all had the name of their key hint, so only the first one could be rung.

## Version 68

- **Show me can now point at a number box or a slider outside an Inspector property.** It finds them by name, for example by their tooltip. Typing a value or moving the slider completes the step. A text box with no hint is found by the label beside it. When a slider and a number box share a name, the ghost rings the number box. No new kind of data is sent, because these are names Godot gives its own controls, so you are not asked for consent again.

## Version 67

- **The first time, it asks which AI tool you use.** Until you pick one, the ghost checks nothing and installs nothing. Its card says "Pick the AI tool that answers you", and **Pick…** opens Settings at the AI list, where **Save** waits for your choice. It used to assume Claude Code. If you used the ghost before, it asks you once.
- **Install closes its terminal window by itself.** The installer runs in a terminal you can watch, with a line under the ghost that counts the time. When it ends, the window closes and the ghost says what's next: sign in, or ask away. If it fails, the card says so, and Show log has the installer's last lines.
- **Signing in to Codex or Copilot closes its window the same way.** Claude Code's sign-in still opens in its own window, which you close yourself.

## Version 66

- **It's listed as Knochengeist in Project Settings > Plugins.** It was "Knochengeist helper". The pages on your Mac now tell you to tick Knochengeist, so the name you look for is the name Godot shows.
- **A Show me walk now reads Godot's message boxes, and it no longer says it finished when Godot refused the last click.** Long walks also no longer stop at click 15.
- **The consent text has a new line, and you are asked once more.** The new line says that the ghost may send the text of a Godot message box to your AI tool.
- **A click on a dock tab in a Show me walk is now told to your AI tool by its name.** A tab that is a step, like the Signals tab of the Node dock, is listed as `the "Signals" tab`. Before, its line in the list of clicks was empty.
- **A node with "|" in its name can now be a step in a Show me walk.** The ghost finds the row, its icons, and rows in lists, and the ring lands on the real row.

## Version 65

- **Show me can point into the script editor.** It rings a script in the list of open scripts, a function in the list of functions, and a line in the code itself. A line is found by its number, or as the line where a function starts. The editor scrolls to that line. The step is done when your caret is on it, by a click or the arrow keys.
- **Show me can go into the colour picker and other pop-ups that take the keyboard.** The ghost rings the picker's buttons and its boxes. Typing in a ringed box does the step. A tooltip never gets in the ghost's way.
- **Show me can name a box that has no name of its own.** The ghost calls it by the label beside it. In the colour picker, that gives you the R, G, B and A number boxes. In dialogs, it gives you boxes like "Path" and "File".
- **You can read what your AI tool is sent before you allow it.** Two more kinds of names are sent, and no code: the scripts and functions listed in the script editor, and the labels beside boxes. The window that asks before your first question says so. If you already pressed Allow, you are not asked again.
- **You can ask the ghost with its shortcut while your caret is in a script.** On Windows and Linux, Alt+G did nothing there, because the code editor kept the key press for itself. The helper now hears its shortcut before the box in focus does. Inside the ghost's own card, the keys stay yours to type.

## Version 64

- **Show me can ring the small icons on a row of a list.** In the Scene dock these are the eye that hides or shows a node, the script icon that opens its script, and the warning icon. A step like "click the eye to hide the player" now rings the eye, not the whole row. With only a keyboard, Enter on the ringed icon presses it. Your AI tool is told the icon by what it is, like "Open Script", never by the script's file path or the warning's text.
- **Show me can ring a button that shows only an icon.** Many editor buttons have no words and no tooltip, like Use Snap in the 3D toolbar, Zoom In and Zoom Out in the 2D view, Clear Log in the Output panel, or Select File and Use Template in the Attach Node Script dialog. The ghost now calls each one by the name Godot gives it for screen readers, so a step can name it. Nothing new is sent to your AI tool: it is still the name of a button on your screen.

## Version 63

- **Show me can add a second node in one walk.** When a walk opens Create New Node a second time, the search box is now cleared for the new name. Before, it still held the first node's name, so the second name found nothing and the ghost got stuck.
- **Show me now rings the Signals tab in Godot 4.7.** A step that names the Node dock works in Godot 4.7, where that dock is the Signals tab. If the tab is hidden because its dock is too narrow, it is scrolled into view before the ghost rings it.
- **A long walk now asks before it stops.** After 25 clicks, the ghost's card asks "That's 25 clicks so far. Want me to keep going?" with the buttons "Keep going" and "I'm done". Keep going gives you 10 more clicks, then it asks again. If a Godot dialog is open at that moment, the card waits until you close it. The card is in English, Portuguese (Brazil) and Spanish. Before, a walk that went off its planned steps ended after 15 clicks with "That was a long one. Ask me again if there's more to do."
- **The AI tool now knows which buttons are greyed out.** When a step needs a button that can't be pressed yet, like Connect in the Connect a Signal to a Method dialog before any node has a script, the AI tool can give you the click that makes it pressable first, here attaching a script. Greyed-out buttons are still never ringed. The helper sends button names only, as before.

## Version 62

- **Show me now picks a choice from an open dropdown or right-click menu.** When a step is a choice in a list that is open, like a shape in the Mesh property's list (CapsuleMesh, for one), the ghost rings the open list and lights that choice. Picking it does the step, by click or Enter, and the walk goes on. If you close the list without picking, the ghost goes back to the property that opens it. When the next step is planned with a list open, the names of its choices are among what the helper sends to the AI tool, so the next step can name one. The window that asks before your first question lists this in English, Portuguese and Spanish. If you already allowed, you are not asked again. Before, the ghost said "I can't find CapsuleMesh on your screen. I'll look for another way.", asked again, rang the Mesh property again, and gave up after three rounds with the slot still empty.
- **With only a keyboard, Enter now presses a ringed property's button.** In a Show me walk, when the ghost rings an Inspector property that is a button, like Mesh, Enter presses it, so the list opens and the walk goes on to its choices. Before, in Godot 4.7, Enter on a ringed property did nothing, and a walk by keyboard stopped there.
- **Settings and the ghost tell you when the key or address is missing.** With OpenRouter or DeepSeek picked and no key saved, or Another address picked and no address typed, Settings shows a warning with "Add your OpenRouter key to finish" or "Add the address to finish" instead of a green check, and the line changes as you type. Save shows a note under the button: "No OpenRouter key saved. Questions won't be answered until you add it." The ghost is dimmed, and the first row of its menu and its tooltip say "No OpenRouter key saved" or "No address saved". Remove key dims the ghost at once, without Save. Before, Settings showed a green check, the ghost stayed lit, and the first question failed.
- **Godot's Output stays free of red errors.** Asking a question, closing a note or the hello, picking Copilot in Settings, or checking Copilot before you sign in no longer prints errors from the helper, so the Output tab no longer gets a red dot.

- **Claude now always means your own Claude plan.** With Claude Code picked in the **AI** list, each question now goes out without ANTHROPIC_BASE_URL, ANTHROPIC_AUTH_TOKEN and the ANTHROPIC_DEFAULT_SONNET_MODEL, ANTHROPIC_DEFAULT_HAIKU_MODEL and ANTHROPIC_DEFAULT_OPUS_MODEL settings, so Claude Code answers from your Claude sign-in and shows your plan's limits: the usage line in the menu, the near-limit warning and the ring on the ghost. An ANTHROPIC_API_KEY you set yourself is left alone. OpenRouter, DeepSeek, Ollama, LM Studio and Another address work as before. Before, Claude Code took those settings from the terminal Godot was started from, so if you had set them for OpenRouter somewhere else, "Claude" quietly answered from OpenRouter and your plan's limits disappeared.

## Version 60

- **You pick where answers come from in one list.** In Settings, a single list, **AI**, replaces the two lists. Its items sit under group headings: Your plan (Claude Code (Claude plan), Codex (ChatGPT plan), Copilot (GitHub Copilot plan)), Online, with a key (OpenRouter, DeepSeek), On this computer (Ollama (on this computer), LM Studio (on this computer)) and Somewhere else (Another address). Under OpenRouter, DeepSeek, Ollama, LM Studio and Another address, a quiet line says: "This runs through Claude Code on this computer. You don't need a Claude plan." For those, the Model list now offers models instead of a plain box: OpenRouter's free models, read from OpenRouter's public model list, with the tested default, baidu/ernie-5.5-flash-preview:free, first; the models Ollama has downloaded; the models LM Studio serves; and DeepSeek's deepseek-flash and deepseek-v4-pro. The last item, **Another model…**, shows a box to type any model name. While the list loads it says "Looking for models…". If Ollama or LM Studio doesn't answer, it says: "<Ollama> isn't answering at <address>. Make sure it's running, then open Settings again." The choice you saved in version 59 still works: if you picked OpenRouter, you see OpenRouter in the list, and your key still works. The ghost's menu and its tooltip say "Using OpenRouter" (or the other service's name) when that is your pick, and "Using Claude Code" otherwise. The message for Another address with no address now says to type it under Another address. Before, Settings had two lists: **AI tool**, then **Answers from**, which showed only with Claude Code, and OpenRouter was not a choice of its own.

## Version 59

- **You can use the helper without a Claude plan.** In Settings, with Claude Code picked as the AI tool, a new list, **Answers from**, picks where Claude Code sends its questions: Claude (your Claude plan, the default), OpenRouter, DeepSeek, Ollama (on this computer), LM Studio (on this computer) or Another address. You still need Claude Code installed, but no Claude plan or Claude sign-in. OpenRouter and DeepSeek need a key: paste it into the Key box. It is kept in your computer's own keychain (macOS Keychain, Windows Credential Manager or Linux Secret Service), never in Godot's settings, the log or a file. The box never shows a saved key. It says a key is saved, and **Remove key** removes it. Another address takes an address and an optional key. With a source other than Claude, the Model list becomes a Model box that takes any model name. It starts with baidu/ernie-5.5-flash-preview:free for OpenRouter (a free model), deepseek-flash for DeepSeek, qwen3-coder:30b for Ollama and qwen/qwen3-coder-30b for LM Studio. Effort still applies. Ollama and LM Studio show a note that a good model needs about 16 to 24 GB of graphics memory. A model on your computer answers Godot questions, but it is weaker than Claude at the click walks. The window that asks before your first question in a project now says where questions go. For OpenRouter: "Each question goes to OpenRouter, with your key, and on to the model's maker, Baidu." For Ollama or LM Studio: "Each question stays on this computer: Ollama answers it." For another address: "Each question goes to <its host>." Changing where answers come from asks again. Picking Claude again keeps the consent you already gave Claude Code. When a source refuses, the card now says why: no key saved, no address typed, a wrong key, no credit left, a busy model, an unknown model, or nothing running at the address. Each message names the service and says what to do. Copy debug info has a new "Answers from:" line with the source's name, address and model, never the key. The helper also notes in each answer's record, on your machine, where the answer came from. Before, Claude Code always answered from your Claude plan. A wrong key read as "not signed in", and the other refusals read as "That didn't work".

## Version 58

- **Show me now leads you to things that aren't on screen yet.** For a step in one of Godot's menus, like Scene > New Scene, the ghost rings the menu ("First: Open the Scene menu."). You open it, then the ghost lights up the item and rings the open menu. Picking the item does the step, by click or Enter. This works in Godot's own menu bar (Windows and Linux). On a Mac, Godot's menus are in the Mac's menu bar at the top of the screen, outside Godot's window, where the ghost can't draw. There it says "Choose Scene > New Scene in the menu bar at the top of the screen." and goes on once you pick the item. For a step on a tab that isn't open, like the Output tab at the bottom or Signals next to the Inspector, the ghost rings the tab first, then the thing once it shows. For a step in a folded Inspector section, like Position in Transform, the ghost rings the section's header first, then the property. A section or property below the Inspector's visible part is scrolled into view before it is rung. You always open the menu, tab or section yourself, and the helper never opens them. When a planned step's thing can't be found anywhere, the ghost now says "I can't find <name> on your screen. I'll look for another way." while it asks the AI for another way. The helper counts steps it led you to through a menu, tab or section, on your machine, next to the answer's thumbs. Before, a step whose thing wasn't on screen never matched. After a few seconds the walk dropped its plan and asked the AI for the next click, and it asked silently.

## Version 57

- **The ghost now works with only a keyboard or a screen reader.** The ghost button in the editor's top bar takes keyboard focus and has a name a screen reader reads, "Knochengeist menu". Enter or Space opens its menu, and the arrows and Enter pick from it. Godot's own Tab never goes into the editor's top bar, but Shift+Tab does: from the Scene dock, Shift+Tab reaches the ghost. The Ask shortcut still opens the card directly. On the ask card and the answer card, every button, the question box and the answer text take focus. Tab and Shift+Tab go round them in the order they show on screen and never leave the card. On the answer card the order is the answer, Show me, Close, Yes, No, then the follow-up box. Esc closes the card, and the keyboard goes back to where it was before the card opened. Every control has a name a screen reader reads, such as "Yes, this helped" and "No, this didn't help" on the rating buttons. Settings' three lists are named AI tool, Model and Effort. A screen reader stays quiet while an answer streams in, where the answer is named "Answer still coming", then reads the whole answer once when it is done. Each walk step's text is read as it shows. In a Show me walk, the keyboard moves onto what the ghost rings. Enter or Space presses it the normal way, and the walk counts that as the click. For a row in a list, like a node in Create New Node, the row is picked and Enter does that step only, so it doesn't make the node before the walk's own Create step. Typing in a ringed text box works as before, and Esc still ends a walk. The helper counts walk steps done with a key, on your machine, next to the answer's thumbs. Before, the ghost button couldn't take focus and had no name, the cards' buttons couldn't be reached with Tab, and the answer text wasn't set to be announced, so a screen reader didn't read it unless the person moved to it, and nothing could reach it with Tab. A walk could only be followed with the mouse.

## Version 56

- **You can now select and copy the ghost's answers.** Drag to select text, press Cmd+C (Ctrl+C outside a Mac), or right-click for a small menu with "Copy" and "Select all". Right-click Copy copies your selection, or the whole answer if nothing is selected. Code blocks now show apart from the text, on a light shade in the editor's code font, with a "Copy" link above each one that copies just that code. Web links in an answer now open in your browser, and bold text now shows bold. A long answer no longer pushes the card off the bottom of the screen: the answer scrolls inside the card, and the follow-up box and buttons stay in view. Before, an answer's text couldn't be selected, copied or clicked, and code blocks showed up as plain lines between three backticks.

## Version 55

- **The ghost can now be stopped while it works.** While the ghost thinks or writes an answer, the card now shows a Stop button. Before, the card showed no way out while it worked. Close was hidden, and the only way out was Esc, which closed the card and lost your question. Stop ends the question, both when the AI tool runs on this computer and when the course page answers. The card goes back to the question box with your question still in it, so you can fix it or ask again. Nothing from the stopped answer shows up later. Esc still closes the card.

## Version 54

- **Walk-throughs no longer wait between clicks.** Two cases made the ghost wait. After Show me in Godot on the course page, the ghost asked the AI what comes next after every click. Each wait took about 5 to 7 seconds. Now the page's answer plans every click up front, as asking inside Godot already did, so each next click shows at once. When a walk meets a screen its plan didn't expect, the ghost asked one click at a time for the rest of the walk. Now one question brings every click left, and the rest needs no more questions.

## Version 53

- **Settings fits a laptop screen.** The window was about 1,000 px tall, so on a laptop the Save button fell off the screen. Now it is about 350 to 530 px tall. Each explanation moved into the tooltip of its choice, shown when you hover. Model and Effort sit side by side. "Reduce motion" and "Check for updates" share one line under a new "Options" heading. The window shrinks when a tool has fewer choices, such as Copilot. The Godot docs line wraps instead of widening the window.

## Version 52

- **No more stutter while the course page is running.** The editor used to hitch once a second, because each look at the screen took about 36 ms. A look now takes under half a millisecond.

## Version 51

- **Works on Godot 4.6.** Versions 28 to 50 did not load at all on 4.6. They used the Inspector's right-click spot, which only exists from Godot 4.7. Version 51 loads on 4.6 and leaves that one spot out. Right-click in the Scene dock, the FileSystem dock and the script editor works there as before. On 4.7 all four spots work. Each release is now checked to load with no errors or warnings on 4.7 and 4.6.

## Version 50

- **Walk-throughs work in single-window mode.** With Godot set to draw its dialogs inside the editor window, clicking what the ghost pointed at in a dialog (Create New Node, for one) wasn't noticed, so the walk-through stalled there. Now it goes on to the next step.
- **Settings fully in your language.** The "Getting the manual for Godot…" line was still in English. Now it follows the editor's language like the rest.

## Version 49

- **Answers come sooner, and you choose how hard the AI thinks.** Settings has a new **Effort** choice for Claude Code and Codex: Low (the default), Medium or High. At Low, Claude Code's whole answer with Show me is ready in about 4.3 seconds instead of 5.8 (median of ten real runs), and the answer evals pass the same. Pick High when you'd rather it think longer. Copilot decides this itself, so it has no choice to make.
- **Fully in your language, whichever AI tool you use.** The ghost's card, the walk-through labels and right-click questions are now translated too. The Allow screen names the tool you picked and its company, instead of always Claude Code and Anthropic.

## Version 48

- **In your editor's language.** The menu, the ghost's cards, Settings and every message now follow the language you set for the Godot editor: Brazilian Portuguese and Spanish to start, English otherwise. The ghost already answered in your language; now everything around it does too. Your game's own translations aren't touched.

## Version 47

- **Install from the helper.** "Install Claude Code…", "Install Codex…" and "Install Copilot…" in the ghost's menu, and Install… in Settings, run that tool's own installer in a terminal you can watch. None of them needs Node. Back in Godot, the helper looks for it again.
- **Clearer Settings.** Plainer words throughout: "Choose file…" instead of "Change…", what to do when something's missing, and the dropdown names the plan each tool runs on.

## Version 46

- **Settings checks the AI tool you pick right away.** No more "Save to check": pick Codex or Copilot and Settings says at once whether it's there and signed in, and its Sign in button signs in to that tool.
- **Copilot uses the sign-in you already have.** Version 45 asked you to sign in again inside the helper. Now it finds your own `copilot login` through your account name (never your token), while its questions still stay out of your Copilot history and aren't synced to your GitHub account.
- The helper's main file is split into its three jobs (the course app link, reading the screen, and the walk-through), with no change to what it does.

## Version 45

- **Copilot, for GitHub Copilot plans (Free included).** Pick it under **AI tool** in Settings. The helper answers through `copilot` with every tool off and your own instructions and MCP servers ignored, so only your question is sent, to GitHub. It runs Copilot with its own settings folder, so these questions stay out of your Copilot history. Copilot can't be checked for sign-in without spending a request, so your first question finds out, and the menu then offers **Sign in to Copilot…**.
- When any AI tool turns out to be signed out mid-question, the menu now says so and offers Sign in right away.

## Version 44

- **Codex, for ChatGPT plans.** Pick **AI tool** in Settings: Claude Code or Codex. With Codex, the helper answers through `codex exec` with its shell and web search turned off, so only your question is sent, to OpenAI. Show me, follow-ups and the name check work the same. Codex answers all at once, and doesn't report your plan's usage, so the ring stays hidden.
- The helper finds the Codex that comes with the ChatGPT app, so with the app installed and signed in there's nothing else to set up.
- Settings follows the tool you pick before you save: its model, its location, and whether it's signed in ("Signed in to Codex", or Sign in…).

## Version 43

- **Works on Windows.** The helper finds Claude Code (`claude.exe` under your profile, npm's `claude.cmd`, or the PATH), answers, stops when you close the card, and opens a console to sign in. Its tests now run on Windows, Linux and macOS.
- Claude Code now starts the same way on every computer, and empty flags like "no tools" can't swallow the next one anymore.
- A Claude Code that fails without saying it's signed out is shown as one that won't start, so the menu points at the real problem.

## Version 42

- **Works on Linux.** Sign in to Claude Code opens your default terminal (or GNOME Terminal, Konsole or xterm), and the helper's whole test set now runs on Linux too. Windows is next.

## Version 41

- **The ghost shows when your plan is nearly used up.** Past 80% of your Claude plan's limit, the toolbar ghost wears a ring filled to how much is used, red from 95%, and its tooltip says when the limit resets.

## Version 40

- **The ghost reads Godot's manual for your version.** Most questions are how-tos, and the manual answers those, so a question now comes with the matching manual pages for your Godot, with their links. The helper downloads the manual from GitHub once per Godot version and checks it. Settings says when a newer Godot's manual isn't out yet. With the manual, the full answer eval passes 110 of 114 tries.
- The name check no longer mistakes `@GlobalScope` for a made-up name.

## Version 39

- **"Your game hit an error."** When a run of your game prints an error, the ghost offers to explain it, once per run. Click it, or pick **Explain the last error** in its menu, and the card opens with the question ready, the error and the lines of your script around it. Nothing is sent until you press Ask.

## Version 38

- **The ghost checks its Godot names against your Godot.** If an answer names a class or method your Godot doesn't have, like a made-up node or a Godot 3 method, the ghost asks Claude Code again with the real reference pages, and shows the fixed answer. If a name still isn't there, the answer says to check that name.
- **Questions that name something in Godot come with its reference pages,** from your own Godot, so newer features aren't guessed from memory.
- Settings says what Godot docs does: "Ready for Godot 4.7.2", and that the ghost checks its names against it.

## Version 37

- **Answers in your editor's language.** With Godot set to Portuguese, the ghost answers in Portuguese, and Show me's steps are in Portuguese too, naming the buttons as your editor shows them. On the ten "add a node" questions with the editor in Portuguese, 29 of 30 tries pass.
- Show me no longer skips "Create" and makes the wrong node. When a planned click wasn't on screen, it could jump ahead to the next search box, which is the same box as before, and pick the next node instead.

## Version 36

- **Follow-up questions.** After an answer, the box at the bottom of the card takes a follow-up, and the ghost knows what you asked before, so "and how do I make it brighter?" works. Closing the card starts a new conversation.
- **Recent questions** in the ghost's menu lists your last five questions in this project. Picking one shows its answer again, straight away, without asking Claude Code.

## Version 35

- Under each finished answer, a quiet **Did this help? Yes / No**. After No, you can say what was wrong. Your marks stay on your computer, in the project's user data folder. When you report a problem, **Copy debug info…** can include your last five answers that didn't help, shown to you before anything is copied.

## Version 34

- Show me no longer gets stuck on a search box it already had you type in. While it waited for the next click, it counted your typing again every second, until the walk gave up as "a long one". Now each typing counts once, and pointing back at a box that already holds what you typed moves on. On Haiku, the "add a node" walks now pass 28 of 30 tries (from 16).

## Version 33

- Settings reads in the order you'd use it: your account, then the model (each one says what it's for), then the Godot docs and where Claude Code is, then motion and updates. Every hint sits under its control.

## Version 32

- When Show me walks you through adding a node, the answer now also says what you'll set or use on it next, like a Timer's timeout signal or a sound's Stream property. In the answer evals, every "add a node" question now passes all three tries.

## Version 31

- The helper keeps a searchable copy of Godot's class reference, built from your own Godot the first time it starts (about 2 seconds, without making the editor wait), so it always matches your version. Settings says when it's ready. Nothing is downloaded. The ghost starts using it in its answers in the next version.

## Version 30

- Show me no longer skips the step where you type in a search box or pick an item. When the ghost can't find that box under the name it planned, it finds the one that matches, or asks for the next click. Before, it could jump ahead to Create and add the wrong node.

## Version 29

- The helper updates itself from its menu: when a newer version is out, **Update to version…** shows what's new and installs it in one click. It checks GitHub once a day; turn that off in Settings.

## Version 28

- Right-click a node, a file, an Inspector property or selected code and choose **Ask the ghost about this**: the card opens with a question about it, and the question carries what you picked.

## Version 27

- About is short, with a "What it sends" link.
- The card, hello and notes keep clear of the Inspector when there's room.
- The menu shows Ask's keys in its own shortcut column.
- Less motion in Settings: the ghost appears where it points instead of flying, and doesn't bob while it thinks.
- A planned walk-through says which step of how many ("Step 1 of 3").
- Settings shows which Claude Code is used and whether it was found automatically, with Change… and Find automatically, instead of an empty box.
- Every message, menu entry and window was reworded in one plain voice, like Godot's own editor.

## Version 26

From a UI review with real screenshots.

- Fable is a model choice. The menu and Settings say which model answered, and every usage window Claude Code reports.
- A Claude Code that's there but won't start is no longer called ready; the menu says so.
- The menu stays narrow: long Claude Code paths are shortened.
- The Allow window lists what each question sends instead of one long paragraph.
- Settings shows your plan once, a visible usage bar, and has Cancel; the path box shows the path's end.
- A failed question offers Ask again and points to Show logs. The card says Enter asks and Esc closes.

## Version 25

- The ghost's menu and Settings show your Claude plan, whether you're signed in, and how much of its limit is used, with when it resets. With an API key, they say questions are billed to it and what the last one cost.
- At the limit, the card says when it resets. Close to it, the ghost says so once.
- The Settings window fits its content instead of filling the editor's height.

## Version 24

The first version meant for anyone to install.

- Answers your Godot questions through your own Claude Code, with no course page needed, and walks you through the clicks with Show me.
- The ghost's menu (also under Project > Tools > Knochengeist): where answers come from, Ask, Settings, Show logs, Copy debug info, About.
- Checks that Claude Code is installed and signed in when it starts, and shows the fix in the menu.
- Asks once per project before running Claude Code, and says exactly what each question sends. Password fields are never sent.
- Its keys (Option+G, Alt+G off a Mac) are a Godot editor shortcut you can change.
- Plain messages for a used-up plan, a billing problem, a Claude Code that skips your sign-in, or one that answers in a way this version doesn't understand.
- Turning it off removes its shortcut and files; your Claude Code path and model stay.
- Needs Godot 4.6 or newer, and a Mac for now.
