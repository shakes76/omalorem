# Omalorem — Specification

Status: v2.3 · 2026-12-14 · M14, Graphviz and Mermaid diagrams (§4.11, §4.12), on `m14-graphviz`; 0.7.1 is the current release
Upstream: [omacom-io/omawrite](https://github.com/omacom-io/omawrite) (MIT), forked at `8f98892` (Omawrite 0.5.0)

## 1. Purpose

*The name.* Omalorem was released as Omaview 0.1.0 (tag `omaview-v0.1.0`) and renamed
straight after. The name comes from *lorem ipsum*, the standard placeholder text, because
the project is meant as a small extension to Omawrite rather than a new app of its own.

Omalorem is Omawrite plus a live preview. You write Markdown in Omawrite's editor, and a
separate preview window shows it rendered, with LaTeX math typeset by KaTeX. It is meant
for notes, papers and technical writing where you need to check that the equations are
right while you write.

Omalorem keeps Omawrite's character: no toolbars, no sidebars, no settings dialog, a
narrow typographic column, and theme and text size taken from the desktop. Omalorem is
designed for **Omarchy and other tiling window managers only**. The preview is its own
top-level window, and Hyprland tiles it beside the editor, so the window manager handles
the layout rather than the app. Omalorem deliberately has no layout of its own, such as a
docked split view, because supporting other desktops would make the project more complex
than a small extension of Omawrite should be. A docked placement stays on the list of
future features (§11), in case other users want it.

## 2. Principles

1. **The editor is untouched.** Everything Omawrite does (smart return, link paste,
   recovery, external-change detection, search and replace, the wheel physics) keeps
   working exactly as it does upstream. The preview is added beside it. The fork should
   stay easy to rebase onto upstream Omawrite, and the preview easy to port to another
   editor. So changes to upstream files are **additive only**: new blocks, properties,
   signals and files. No existing upstream line is modified, with two exceptions: the
   `Ctrl+?` reference text (§4.2), and the lines that carry the project's name, which
   were renamed at the fork (Omawrite → Omaview) and again at the rename (Omaview →
   Omalorem). Preview behaviour lives in the preview's own files and
   reaches the editor through the hooks those additive blocks expose. From M7 the
   preview may also ask the editor to **open another document** (§4.5). It does that
   through the editor's own `requestOpen()`, so unsaved changes, recovery and file
   watching behave exactly as they do for `Ctrl+O`.
2. **Lightweight at rest.** Chromium (QtWebEngine) loads only the first time the preview
   is shown. If you never open the preview, startup time and memory stay the same as
   Omawrite's.
3. **Offline and sandboxed.** The preview never touches the network. Every asset
   (markdown-it, KaTeX, fonts, CSS) is compiled into the binary through `qrc`.
4. **Native to the desktop.** Let the tiling window manager arrange the windows. Omarchy
   theme colours, light and dark mode, and the text scale apply live to both windows.
5. **Keyboard first.** Every preview feature has a shortcut, and the shortcuts work
   whichever window has focus. The footer gets at most one extra icon.
6. **Simple first.** Where a feature has a simple version and a flexible one (raw HTML,
   remote content), v1 ships the simple, safe version.

## 3. Scope

### In scope (v1)
- A live preview in its **own top-level window**, which the tiling window manager places
  beside the editor. `Ctrl+E` shows or hides it.
- CommonMark and GFM rendering: tables, task lists, strikethrough, autolinks, fenced code.
- Math: `$…$` inline and `$$…$$` display, plus `\(…\)` and `\[…\]`. Inside display math,
  KaTeX environments such as `align`, `aligned`, `cases`, `pmatrix` and `gather` work.
- If an expression has a KaTeX error, only that expression is shown as an error. The rest
  of the document still renders.
- The preview font matches the editor (iA Writer Mono S). You can switch it to the
  proportional iA Writer Quattro S.
- Scroll sync from the editor to the preview.
- Local images, resolved relative to the document's folder.
- Math insertion shortcuts, and math spans highlighted in the editor.
- Export to PDF with the math rendered, and printing through the preview.
- **Following links to other Markdown files** in the document's folder, with back and
  forward through the documents visited (M7, §4.5).
- **Diagrams:** a fence marked `dot` or `graphviz` is drawn by Graphviz, and one marked
  `mermaid` by Mermaid (M14, §4.11 and §4.12).

### Out of scope (v1)
- **Raw HTML.** It is always escaped and shown as text. There is no sanitiser and no
  opt-in.
- **Remote content.** Remote images, web fonts and iframes are always blocked, and there
  is no per-document opt-in.
- Diagram languages other than Graphviz's DOT and Mermaid, and syntax-highlighted code in
  the preview.
- Editing inside the preview.
- A settings UI. Preferences go in `QSettings` and are changed through shortcuts only.
- A dedicated preview-only mode. To read, fullscreen the preview window instead
  (`Super+F` / `F11`).
- **Non-tiling desktops, and any layout managed by the app.** There is no docked or
  split-view placement, and no saved window geometry for the preview. The preview window
  still opens on a floating desktop, but arranging it is left to the user. The docked
  placement is a future feature (§11).
- Windows and macOS. WebView2 is not used. The target is Linux on Wayland with Hyprland,
  as Omarchy ships it. Other tiling compositors, such as Sway, and tiling X11 window
  managers, such as i3, are best effort.

## 4. User experience

### 4.1 The preview window

The preview is always a separate window. Whether it is showing is saved as
`preview/visible`, which defaults to `true`. (Backend also stores `preview/placement`,
added in M1. Only the value `window` is used; the setting stays dormant for the future
docked placement in §11.)

This is the view on Omarchy, with Hyprland tiling the two windows side by side:

```
┌──────────── notes.md - Omalorem ───────────┐┌──────── Preview — notes.md - Omalorem ─────┐
│                                           ││                                           │
│   # Heat equation                         ││   Heat equation                           │
│                                           ││                                           │
│   The solution satisfies                  ││   The solution satisfies                  │
│                                           ││                                           │
│   $$                                      ││            ∂u        2                    │
│   \partial_t u = \alpha \nabla^2 u        ││            ── = α ∇ u                     │
│   $$                                      ││            ∂t                             │
│                                           ││                                           │
│  [save][open][◨] status          42 Words ││                                           │
└───────────────────────────────────────────┘└───────────────────────────────────────────┘
```

- The preview is a separate top-level `Window`. It has **no transient parent**, because
  Hyprland floats transient windows, and tiling is the point. Its title is
  `Preview — <fileName> - Omalorem`, following the editor's title as it changes. Its
  background is `themeBackground` and it has no chrome of its own.
- **Order of opening.** On startup, and whenever `Ctrl+E` shows the preview, the preview
  window opens after the editor window and the editor keeps keyboard focus. The code
  calls `requestActivate()` on the editor after showing the preview. Hyprland may refuse
  that request depending on `misc:focus_on_activate`, so §6.1 also offers an optional
  window rule for users on Omarchy.
- **Closing.** Closing the editor window closes its preview. Closing the preview window
  (Super+W on Omarchy) only hides it and sets `preview/visible = false`. It does not
  affect the document or the unsaved-changes flow.
- **Several documents.** `Ctrl+N` starts a new process, as upstream does. Each editor has
  its own preview window.
- **Geometry.** Omalorem does not save the preview window's size or position. Hyprland
  decides it when tiling. If the user floats the window, the compositor takes over.
- **Shortcuts in the preview.** Every `Qt.ApplicationShortcut` defined in `Main.qml`
  (save, open, print, find, `Ctrl+E`, and so on) already fires while the preview window
  has focus, so `PreviewWindow` does **not** repeat them: a second `ApplicationShortcut`
  with the same sequence makes Qt treat it as ambiguous, and neither fires. Shortcuts
  that edit text (`Ctrl+B`, `Ctrl+Z`, …) do nothing there. Find, when started from the
  preview, focuses the editor window; `PreviewWindow` does this by reacting to the
  editor's `searchOpen`, not by changing the editor's find handlers. One known limit
  follows from that: if find is already open, `Ctrl+F` from the preview opens nothing new,
  `searchOpen` doesn't change, and focus stays in the preview. This is accepted, to keep
  the editor's code untouched. F11 in the preview
  fullscreens the preview, handled inside the preview's own files. On Omarchy,
  Hyprland's own fullscreen (`Super+F`) works on either window.

The footer gets one extra `FooterIconButton` (`iconName: "preview"`) that shows or hides
the preview. The word count stays at the bottom right of the editor window.

### 4.2 Shortcuts (added to Omawrite's)

| Shortcut | Action |
|---|---|
| `Ctrl+E` | Show or hide the preview window |
| `Ctrl+Shift+T` | Switch the preview font between Mono and Quattro |
| `Ctrl+M` | Wrap the selection in inline math `$…$`, or insert `$$` with the cursor inside |
| `Ctrl+Shift+M` | Insert a display math block `$$\n…\n$$` on its own lines |
| `Ctrl+Shift+P` | Export to PDF (portal save dialog, suggests `<name>.pdf`) |
| `Ctrl+P` | Print. Uses the rendered preview, so the math appears |
| `Ctrl+-` / `Ctrl+=` | Omalorem's own text size, 10% a step (M9) |
| `Ctrl+0` | Back to the desktop's text size (M9) |
| `Ctrl+Shift+W` | The wide column on or off: a 24 px gutter and an 80-character measure (M10) |
| `Ctrl+Shift+N` | A new, empty document in this window, asking about unsaved changes first (M12) |
| `Ctrl+Shift+C` | Spell check on or off (M13) |
| `Alt+Left` | Back, to the document visited before this one (M7) |
| `Alt+Right` | Forward again (M7) |

All of these are added to the `Ctrl+?` reference dialog and to the README.

The **editor's** footer keeps its single extra icon, the preview toggle (principle 5), so
the text size (M9) and the wide column (M10) are shortcuts only. Over the preview, the
mouse's back and forward buttons walk the documents, and from M11 the preview window has
back and forward buttons of its own (§4.7) — its own window, with no footer for
principle 5 to ration.

### 4.3 Preview typography
- **The font matches the editor by default.** Prose uses **iA Writer Mono S**, the font
  the editor already bundles.
- **Proportional option.** `Ctrl+Shift+T` switches prose to **iA Writer Quattro S**, the
  proportional version of the same family. It has the same OFL licence, and Omalorem
  bundles Regular, Italic, Bold and BoldItalic as woff2, in the preview plugin only. The
  choice is saved in `preview/font` (`mono` by default, or `quattro`). It applies
  straight away and doesn't touch the editor font. Code spans and fenced code always
  stay in Mono.
- Headings use weight and size only, never colour. Code uses the same font on a faint
  tinted background.
- The column is about 65ch in both fonts, the same measure as the editor, and centred in
  the preview. `#content` itself stays in Mono and only its blocks take the prose font,
  so `65ch` is the same width in both.
- Colours come from CSS custom properties fed by `backend.theme*`: `--bg`, `--fg`,
  `--accent` (links, blockquote rule), `--selection`, and `--muted`.
- The base font size is `20px × textScale`, matching `editorFontPixelSize`. It changes
  live on `textScaleChanged`.
- **Omalorem's own text size (M9).** The desktop's text size is the right place for a
  whole-desktop change, but two windows side by side want less than one window does, and
  that is Omalorem's business alone. `Ctrl+-` and `Ctrl+=` step a factor **on top of**
  the desktop's setting, 10% a step, from 60% to 150%; `Ctrl+0` returns to the desktop's
  size. It is saved as `view/textScale`, and at 1.0 both windows are sized exactly as
  Omawrite is.
  - Both windows and the chrome follow it, because it is applied to the two things the
    desktop's scale already feeds: the application font and `Backend::textScale`. The
    preview gets it through the bridge.
  - It is a factor, not an absolute size, so changing the desktop's setting still moves
    Omalorem with everything else.
  - Printing ignores it: the print stylesheet pins its own size (§5.5).
- KaTeX uses its own bundled fonts and inherits `--fg`. Display math that is too wide
  scrolls horizontally inside its own block, so the page never scrolls sideways.

### 4.4 Behaviour
- **Live update:** the preview re-renders 120 ms after the last keystroke, the same
  interval as the word-count timer. Opening a file or reloading renders immediately.
- **Scroll position** stays put across re-renders. The page is never swapped out.
- **Scroll sync, both ways:** the block at the top of one window lines up with the
  matching block in the other, using `data-source-line`. **Whichever window you last
  scrolled leads**, so reading down the preview brings the editor along, and the passage
  you have just read is the one ready to edit; touching the editor hands the lead back.
  - The editor publishes a fractional `sourceLine`: the line at the top of its view, plus
    the fraction of that line's height scrolled past. It probes at the view's top, which
    is the editor's top margin above where the text begins; the page puts the matching
    point its own top margin below its view's top, so both are at 0 at the start.
  - The page interpolates inside a block by its source lines (`data-source-line` to
    `data-source-line-end`) and across the blank lines between blocks.
  - The preview **follows** the editor until the reader scrolls the preview (wheel,
    keys, pointer) or follows an `#anchor`, and follows again as soon as the editor
    scrolls. While following, renders, resizes and late-loading fonts re-apply the
    sync; otherwise the scroll position stays where the reader put it.
  - **Preview → editor (M8):** while the preview is *not* following, it publishes the
    line at its own top, by the same measure, and the editor scrolls there. The editor
    doesn't publish that move back, so the two never chase each other, and `sourceLine`
    keeps meaning "where the editor is".
  - The editor jumps rather than animating: the reader is already scrolling in the other
    window, and a second animation would lag behind it.
- **Links:** clicking a link calls `backend.openExternalUrl` (http, https and mailto
  only). `#anchor` links scroll within the preview: headings get GitHub-style ids (text
  lower-cased, punctuation dropped, spaces as hyphens, `-1`, `-2` on repeats). A link to
  another Markdown file in the document's folder opens that document instead (§4.5). The
  preview itself never navigates away: the page stays, and the editor changes document.
- **Images (kept simple):**
  - A relative or `file:` `src` inside the document's folder or its subfolders is shown.
  - Anything else shows a small inline placeholder with the alt text. That includes
    remote URLs, paths outside the document's folder, and any image in an unsaved
    document, since it has no folder yet.
  - The placeholder's tooltip says why the image isn't shown.
  - Chromium refuses `file:` URLs to a page loaded from `qrc:`, even when access to local
    files is enabled. So document images are served through a custom URL scheme,
    `omalorem-doc:/<path in folder>`, and the page rewrites relative and in-folder `file:`
    `src`s to it. The plugin registers the scheme as it loads (before any profile
    exists) as a secure, path-syntax scheme. It is not `LocalScheme`, because Chromium
    doesn't count `qrc:` as local and would lock the page out. Its
    `QWebEngineUrlSchemeHandler` is installed on the preview profile only. It serves
    `GET` requests for **image files** (by MIME type) whose path, with symlinks
    resolved, is inside the document's folder, and refuses everything else.
- **Raw HTML (kept simple):** it is escaped (markdown-it `html: false`), so tags appear
  as literal text.
- **Math errors:** KaTeX runs with `throwOnError: false`, so a bad expression is shown as
  source text in `--accent` with the error message as a tooltip.

### 4.5 Following links between documents (M7)

A set of notes is usually more than one file. Clicking a link to another Markdown file
opens it in the editor, and back returns to where you were.

- **Which links are followed.** A link whose target is a `.md` or `.markdown` file that
  exists inside the document's folder or a subfolder, with symlinks resolved. This is the
  rule the images already use (§4.4), for the same reason: what the document's folder
  holds is the document's business, and nothing else is.
  - Everything else behaves as it does now: `http`, `https` and `mailto` open in the
    browser, `#anchor` scrolls, and anything else does nothing.
  - An unsaved document has no folder, so no link can be followed. The status line says
    so.
  - A missing file is not followed; the status line names it.
- **Followable links look different:** a dotted underline instead of a solid one, in the
  same accent colour, so a link that stays inside the notes can be told from one that
  opens the browser.
- **Opening** goes through the editor's own `requestOpen()`, so unsaved changes raise the
  usual dialog. Cancelling changes nothing, history included.
- **Fragments work:** `notes.md#results` opens the document and scrolls the preview to
  that heading once it has rendered.
- **Back and forward** (`Alt+Left`, `Alt+Right`, or the mouse's side buttons over the
  preview) walk the documents visited in this window:
  - opening a document any way (a link, `Ctrl+O`, the footer button) adds to the history;
  - going back restores the caret where it was left in that document, and the preview
    follows as usual;
  - the history holds the last 20 documents, and going back and then somewhere new drops
    what was ahead, as a browser does;
  - at either end, the status line says there is nowhere to go.
- **The preview's context menu is its own:** Copy, Select all, Back and Forward, with
  Back and Forward following the same history. Chromium's menu is suppressed, because its
  Back, Forward, Reload and Save page mean nothing in a view that loads one page and
  never navigates, and they show as permanently greyed out.
- **Not in scope here:** following links in the editor's own text, opening a second
  window for the target, and previewing a document without opening it in the editor.

### 4.6 The column and its margins (M10)

Omawrite centres the editor in a column of about 65 characters — the reading measure it
took from Typora — and reserves a gutter of **20 characters, 10 a side**, that never
shrinks:

```
editorWidth = min(65ch, max(360, width - 20ch))
```

In one wide window the reserve never binds and the column is simply 65ch, centred. Side
by side it is the only term that binds, and it is then a flat cost: anywhere between
about 600 and 1020 logical pixels of window width the gutter stays at 10ch a side,
whatever the window does. Half of a 1536 px screen — about 755 px, at the default 20 px
text — leaves a column of 43 characters with 120 px empty on either side, a third of the
window.

The preview has only half of the problem. `#content` is `max-width: 65ch` with a 24 px
side padding (§4.3), so when the window is too narrow for the measure it keeps a 24 px
gutter and gives the rest to the text — at the default text size the editor carries a
120 px margin beside a preview with 24 px. But the measure binds there too, and when it
does, both windows waste the same space.

Shrinking the text does not help, and this is the part that surprises. Once the text is
small enough for 65 characters to fit, the measure is what binds, and every further
pixel the window has becomes margin. At 749 px and text size 0.7 the column is 546 px
with **101 px of margin a side**, and `Ctrl+-` from there only makes that worse.

- **`Ctrl+Shift+W` turns the wide column on and off.** It changes both terms:

  ```
  editorWidth = min(80ch, max(360, width - 48))
  ```

  The gutter becomes **24 px a side, the preview's own padding**, and the measure
  loosens from 65 characters to **80** — the usual upper bound for technical prose, where
  65 is the ideal for a novel. 24 px is a literal rather than `scaledSize(24)`, because
  the preview's padding is a literal too; if one is ever scaled, both must be.
- **Not uncapped.** 80 characters is a measure, not the window: a maximized 1536 px
  window gives 960 px of text and keeps the rest as margin, rather than running to 124
  characters a line.
- **The preview follows**, so the two columns stay the same width. `#content` is
  `max-width: var(--measure)`, which the page sets from `PreviewBridge::columnCharacters`
  — 65 or 80. Its 24 px padding already matched, so only the measure moves.
- **Both terms move together, so the toggle always does something** above the 360 px
  floor, at every window width and text size. At 749 px: text size 0.7 goes from 65
  characters and 101 px margins to 80 and 38; 0.9 from 49 characters and 108 px margins
  to 65 and 24; 1.0 from 42 and 120 to 58 and 24.
- **It is saved**, as `view/wideColumn`, and it is **off by default**, so Omawrite's
  editor is untouched until it is asked for.
- **The status line reports the change** — "Wide column" or "Normal column" — the way
  the text size reports its percentage. There is no footer icon: principle 5 leaves the
  footer one extra icon and that is the preview toggle, and the nearest sibling feature,
  Omalorem's own text size (M9), is shortcuts only for the same reason.
- **It works in `no_preview` builds**, like the editor math (M4). The column arithmetic
  needs no WebEngine; only the preview's half of it goes over the bridge.

### 4.7 Back and forward in the preview (M11)

Following links between notes (§4.5) is reading, and reading is done with a hand on the
mouse. `Alt+Left` is not on the mouse, and the side buttons that are — which the preview
already honours — are missing from plenty of mice and awkward on a trackpad. The context
menu has Back and Forward, but a right-click to turn a page is a poor way to read.

- **Two icons, back and forward**, at the **bottom left of the preview window**, where
  the editor keeps its own icons.
- **They sit on a small plate in the page colour**, rounded like the editor's find bar,
  so they read as the window's chrome rather than as marks in the text. The page's column
  is centred and its gutter can be as narrow as 24 px (§4.6), so an unbacked icon would
  sometimes land on a paragraph.
- **The plate is there only when there is somewhere to go.** A session that opens one
  document and reads it sees no chrome at all; the plate appears with the first visit and
  stays. Within it each icon greys when its own direction is empty, as the context menu's
  items do.
- **One history, three ways in.** The buttons walk exactly the list that `Alt+Left` /
  `Alt+Right`, the mouse's side buttons and the context menu walk, with the same rules and
  the same caret restoring (§4.5). They add no state and no new backend call.
- **Fixed sizes**, like the context menu's (§4.5), not scaled by Omalorem's text size
  (M9). The preview's chrome is sized for the window, not for the prose.
- **Principle 5 is about the editor's footer**, which holds upstream's save and open and
  the fork's preview toggle. The preview is the fork's own window and has no footer; its
  chrome is already its own. This does reverse what M7 decided for back and forward
  (§9), on the ground that reading between notes is what the preview is for.

### 4.8 The name Save suggests

For an unsaved document, Omawrite offers a file name taken from the first line, in the
folder last saved to. A first line is almost always a Markdown heading, so what it
offered was `# Spherical harmonics.md` — hash, space and all, to be edited out by hand
every time.

- **The markers around the line are dropped**, from both ends: `#`, `>`, `-`, `*`, `+`,
  `_` and the space after them. A closed heading (`## Part two ##`) and a title in
  emphasis (`**Notes**`) both come out clean.
- **Only the ends**, so `C# notes` keeps its hash.
- **A line of nothing but markers leaves nothing**, and Omawrite's own `Untitled` rule
  takes over.
- Omawrite's other rules are untouched: the `.md` suffix, slashes and control characters
  becoming `-`, the 120-character limit, and `Untitled`.
- The rules live in the fork's own `src/documentname.h`. Omawrite's `suggestedFileName()`
  gains one line, which calls it — the one place the name is built, so `Ctrl+S` and the
  fork's PDF export (§5.5) both get it.

### 4.9 A new document here (M12)

`Ctrl+N` starts a second process with a second window. That is right when you want two
notes side by side, and wrong when you simply want to start something new where you are:
one window per note stops scaling after a few, and on a tiling desktop each new window
rearranges the ones already open.

`Ctrl+Shift+N` empties the **current** window instead.

- **Unsaved changes are asked about first**, through the same dialog and the same
  Save / Discard / Cancel behaviour as `Ctrl+O` and closing already use. Save goes to the
  save dialog when the document has no file yet, and the window is emptied only once the
  save succeeds. Cancel leaves everything as it was.
- **What is cleared**: the text, the file name (the window is `Untitled.md` again, so
  `Ctrl+S` opens the save dialog), the modified flag, the undo history, the recovery file
  and the file watch.
- **The visit history is cleared too** (§4.7), so back and forward go quiet. The window
  has started over; the documents it had been reading are no longer where it came from.
  Going back to a document left behind this way would otherwise skip one, because the
  blank document is not itself a place to come back to.
- **The preview is kept**, and empties with the editor. No second process, so no second
  preview window.
- **The window is left ready to type**, with the caret at the first character and the
  editor focused. The unsaved-changes dialog takes focus on its way through and Qt does
  not give it back when it closes, so the emptied window would otherwise show the
  `# Start writing` placeholder and no caret at all until the first keystroke.
- Nothing else in the window changes: the theme, the text size, the wide column and the
  window geometry are the window's, not the document's.

### 4.10 Spell check (M13)

Prose is what this editor is for, so a misspelling should be visible while it is being
written. It belongs in the **editor**, not the preview, for three reasons:

- The preview is read-only. Chromium's own spell checker only marks *editable* content,
  so it would do nothing on a rendered page; and even a hand-rolled one would put the
  squiggle where the word cannot be fixed, leaving the writer to hunt for it in the
  editor.
- The editor already knows where prose *isn't*. `MarkdownHighlighter` tracks fenced code
  across lines, code spans, math spans (§5.6) and link URLs. Spell check needs exactly
  those regions skipped, and they are already computed on every line.
- The editor half works in `no_preview` builds; a preview-side checker would not.

How it behaves:

- **Unknown words get a red wavy underline**, drawn under whatever formatting the word
  already has, so a misspelling inside a heading or in bold keeps its own colour and
  weight.
- **Not checked**: fenced code and code spans, math, link URLs and bare URLs, e-mail
  addresses, words containing digits, and single letters. The link *text* is checked —
  it is prose.
- **Right-clicking an unknown word** offers up to seven suggestions, *Add to dictionary*
  and *Ignore in this document*. Choosing a suggestion replaces the word as one undo
  step. This is the editor's only context menu; it opens on an unknown word and nowhere
  else, so it adds nothing to the chrome that is visible when it is not wanted.
- **`Ctrl+Shift+C` turns it on and off**, saved as `editor/spellCheck`, **on by default**.
- **Added words** go to `~/.local/share/omalorem/personal.dic`, one per line, and are
  known to every window at once.

Dictionaries:

- Hunspell, with the dictionaries the system already has, read from
  `/usr/share/hunspell`, `/usr/share/myspell/dicts` and
  `~/.local/share/hunspell`. Nothing is bundled and nothing is downloaded, so the
  offline rule (§2) holds.
- The language follows the desktop's locale, falling back to another variant of the same
  language, then to any dictionary present. `editor/spellLanguage` overrides it.
- **Turning spell check on names the dictionary** — "Spell check on (en_AU)". The locale
  is not always the writer's dialect: a desktop running `LANG=en_US.UTF-8` picks `en_US`,
  which marks *colour*, *behaviour*, *recognise*, *organise* and *centre* wrong. Saying
  which dictionary is judging turns that from a puzzle into a setting to change.
- **When no dictionary is installed, the editor says so** rather than failing silently:
  the status line names the package to install. A missing dictionary is the normal state
  on a fresh Arch system, so a quiet no-op would read exactly like a broken feature.

Cost (§2), measured on this machine: `libhunspell` adds about **1.4 ms** to start-up,
against the 90 ms that put WebEngine behind a plugin, so it is linked normally. The
dictionary is the real cost — **30–35 ms** to read `en_AU` (850 KB) — so it is read on
the first word checked, during the first highlight of a loaded document, and not at all
when spell check is off. A check after that takes about **8 µs**, and repeats come from
a per-word cache.

### 4.11 Graphviz graphs (M14)

Flow charts, state machines and dependency graphs are written in Graphviz's DOT language,
and the preview draws them. A fenced block whose info string starts with `dot` or
`graphviz` (in any case) becomes an inline SVG; every other fence stays code.

````markdown
```dot
digraph { draft -> review -> done; review -> draft [label="changes"]; }
```
````

- **In the page, offline.** Graphviz runs as WebAssembly through Viz.js, vendored in
  `third_party/viz/` and compiled into the plugin's qrc like KaTeX. Nothing is installed
  on the system and nothing is fetched, so principle 3 holds. The page's CSP gains
  `'wasm-unsafe-eval'`, which lets it compile WebAssembly and nothing else; JavaScript
  `eval` stays refused.
- **Loaded when needed.** Viz.js is 1.3 MB, so the page loads it the first time a document
  has a graph, never at start-up. Until it is ready the fence shows as code, then the
  page re-renders. A document without graphs never pays for it.
- **Themed.** Graphviz draws black on white. The background is dropped (`bgcolor` is
  transparent) and black strokes, fills and text become `currentColor`, so a graph takes
  the theme's text colour live and prints dark on paper. Colours the graph sets itself
  stay. Labels are laid out as Courier and shown in iA Writer Mono S, which has the same
  advance, so they fit their shapes. The size is set in `em` from Graphviz's points, so a
  graph follows the text size; at the default 20 px it is the size Graphviz meant.
- **Nothing in a graph can act.** `URL`, `href` and the like would become SVG links;
  they are unwrapped, and any `href` or `on…` attribute, `<script>`, `<foreignObject>` and
  `<image>` is removed. The page never navigates (§4.4).
- **Errors** are shown the way math errors are: the graph's source in `--accent`, with
  Graphviz's message under it in `--muted`. The rest of the document renders.
- **Wide graphs** scroll sideways inside their own block, like display math. In print
  they shrink to the column, and a graph is not split across pages.
- **Output waits for graphs.** The page does not acknowledge a revision (§5.5) while a
  graph is still showing as code, so a PDF or print made straight after opening a
  document has the graphs drawn.
- **Cost:** drawn graphs are cached by source for one render, like KaTeX output, and a
  graph's block keeps its node when other blocks change (§5.4).
- The editor needs nothing new: a DOT fence is fenced code, so the highlighter and spell
  check already leave it alone.

### 4.12 Mermaid diagrams (M14)

Mermaid is what most Markdown notes use for diagrams, GitHub's included, so a fence marked
`mermaid` is drawn too: flow charts with subgraphs, sequence diagrams and Mermaid's other
kinds. It follows §4.11 wherever it can; what differs:

- **Bigger, so also loaded when needed.** Mermaid is 5.7 MB, vendored in
  `third_party/mermaid/` with a licence file for each library its bundle carries. It
  loads the first time a document has a diagram. It needs no new CSP keyword: it uses no
  `eval`, and its inline styles were already allowed for KaTeX.
- **Drawn asynchronously.** Mermaid lays out in the page with the page's fonts and
  answers through a promise, so a diagram shows as code while it is drawn in the
  background, one at a time; the page renders again once every diagram it wants is
  ready. A diagram typed past before its turn is skipped. Drawn diagrams are cached by
  source while they stay in the document. As with graphs, the page does not acknowledge a
  revision while a diagram is still code, so PDF and print wait for them.
- **Themed through stand-in colours.** Mermaid computes its own colours, so it is given
  greys no diagram is likely to use, and they are swapped for the page's variables:
  text and lines `--fg`, nodes `--code-bg`, borders `--muted`, subgraphs a 4% tint of
  `--fg`, edge-label backgrounds `--bg`, translucent ones keeping their alpha. A diagram
  therefore follows a theme change live, without a redraw, and prints in the light
  palette. Greys are used because Mermaid derives further colours by turning the hue,
  and a grey stays grey.
- **Labels** are laid out and shown in iA Writer Mono S at 16 px, sized in `em` like a
  graph. A `\n` in a label is a line break, and labels are wrapped at 400 px rather than
  Mermaid's 200 px, which is only about 20 characters of a mono font, so a label's own
  breaks decide its shape.
- **The frame is measured.** Mermaid's `viewBox` can miss part of a drawing — a node
  outside a subgraph it links into was cut in half — so each diagram is measured in the
  page, out of sight, and its frame set to what is really drawn.
- **Strict.** Mermaid runs at `securityLevel: "strict"`, so labels are text and `click`
  lines do nothing; links, scripts, handlers and the `clickable` mark are stripped again
  afterwards, as for graphs.
- **Not covered:** charts whose colours come from Mermaid's palette, such as pie charts,
  come out in greys, because the palette is derived from the stand-ins.

## 5. Architecture

### 5.1 Rendering pipeline (decision)

```
TextEdit ──textChanged──▶ Backend (debounce 120ms) ──▶ PreviewBridge.markdown (Q_PROPERTY)
                                                              │ QWebChannel
                                                              ▼
                              qrc:/preview/index.html ── markdown-it + texmath → KaTeX
                                                              │
                                                     DOM patch (per top-level block)
```

**Markdown is parsed in the page with markdown-it**, using a KaTeX math plugin, and all of
it is vendored.

Why markdown-it:
- Its tokens record source line ranges (`token.map`). That gives `data-source-line`
  attributes for scroll sync with no extra work. VS Code's preview uses the same approach.
- The math plugins handle the edge cases around `$` (currency, escaping, code spans) and
  are well tested.
- The only C++ involved is a thin bridge, which keeps the fork's diff against upstream
  small.

Alternative considered: md4c-html (already present as a qt6-base dependency) with
`MD_FLAG_LATEXMATHSPANS`, emitting `<x-equation>` elements that KaTeX then renders. It
was rejected because md4c provides no source-line mapping, which rules out accurate
scroll sync. Keep it in mind if JS parsing ever becomes a bottleneck.

### 5.2 Components

| Unit | Kind | Responsibility |
|---|---|---|
| `PreviewBridge` (`src/previewbridge.{h,cpp}`) | `QObject`, registered on a `QWebChannel` | Properties: `markdown`, `baseUrl` (document folder as `file://…/`), `theme` (`QVariantMap`: bg, fg, accent, selection, muted, dark), `textScale`, `fontFamily` (`mono` or `quattro`), `sourceLine` (a `qreal`: line plus fraction, for sync). Invokables called from the page: `openLink(url)`, `ready()`. Owns the debounce timer. There is **one bridge per editor**, which outlives any view of it. |
| `Backend` | existing | Keeps its current API. Additions: a `previewBridge` property, `previewVisible` and `previewFont` (saved to `QSettings`), a dormant `previewPlacement` (only `window` is used; see §11), `previewLineAt(position)` for scroll sync, and feeding text, theme, scale and font into the bridge. The `editorTextChanged()` path already knows when content has really changed, and that is what triggers the bridge. |
| `PreviewPane.qml` (`src/previewplugin/`) | plugin QML file | Wraps the `WebEngineView`: transparent background, `settings.javascriptCanOpenWindows: false`, `localContentCanAccessFileUrls: false` (images come through `omalorem-doc:`), `localContentCanAccessRemoteUrls: false`, a `WebChannel` with `propertyUpdateInterval: 16` so scroll sync keeps up with the editor, `onNavigationRequested` blocks everything except the initial qrc load, and `onNewWindowRequested` sends the URL to `openLink`. It knows nothing about the window it sits in, so it can be reused, for example by print (M5). |
| `PreviewWindow.qml` (`src/previewplugin/`) | plugin QML file | A top-level `Window` (no `transientParent`) containing a `PreviewPane`. It owns the title, background and close-to-hide behaviour, and moves focus to the editor when find opens. It does not repeat the application-wide `Shortcut`s (see §4.1). It is created by a `Loader` in `Main.qml`, through `src/PreviewHost.qml`, whose `import Omalorem.Preview` is what loads the plugin. |
| `Omalorem.Preview` plugin (`src/previewplugin/`) | QML plugin module (`previewplugin.pro`, `qmldir`, plugin class, qrc) | Holds everything that depends on QtWebEngine. Built by an extra make target in `omalorem.pro` into `build/Omalorem/Preview/`. `main.cpp` adds its import path and turns the preview on only if its `qmldir` exists; without it, Omalorem runs as plain Omawrite. |
| `src/preview/index.html`, `preview.css`, `preview.js` | qrc assets in the plugin | Rendering, DOM patching, theme variables, font switching, scroll sync, link and image interception. |
| `fonts/iAWriterQuattroS-*.woff2` | bundled fonts | Compiled into the preview plugin's qrc only and exposed to the page through `@font-face`. They are not registered with `QFontDatabase`, because the editor never uses them. Provenance is in `third_party/VERSIONS`. |
| `third_party/` | vendored JS, CSS and fonts | `markdown-it`, `markdown-it-texmath`, `katex` (min.js, min.css, woff2 fonts only), `viz` (Viz.js, Graphviz as WebAssembly) and `mermaid`, each loaded only for a document that has one of its diagrams (M14), `qwebchannel.js` (copied from Qt). Exact versions pinned in `third_party/VERSIONS`, with each licence alongside. |
| `PreviewSandbox` and its interceptor (`src/previewplugin/previewsandbox.{h,cpp}`) | QML singleton, `QWebEngineUrlRequestInterceptor` and `QWebEngineUrlSchemeHandler`, in the plugin | `PreviewSandbox.protect()` attaches the interceptor and the `omalorem-doc:` handler to the off-the-record profile that `PreviewPane` builds from a `WebEngineProfilePrototype` with no storage name. The URL policy itself is header-only (`src/previewpolicy.h`), so the plugin needs no symbols from the executable and the WebEngine-free tests can cover it. |
| Interceptor policy (`src/previewpolicy.h`) | header-only C++ | Allows only `qrc:` and `omalorem-doc:` URLs that map inside the document's folder (`previewDocumentPath`), and blocks everything else, `file:` included. This enforces principle 3. |

### 5.3 Startup and lifecycle
- **The `omalorem` binary does not link QtWebEngine.** Just linking `libQt6WebEngineCore`
  costs about 90 ms on every launch, which breaks the startup target below. The preview
  (`PreviewSandbox`, `PreviewPane`, `PreviewWindow` and the request interceptor) is built
  as a QML plugin module that the `Loader` imports only when the preview is first shown,
  so the WebEngine libraries load then. `main.cpp` does not call
  `QtWebEngineQuick::initialize()`, because calling it would link WebEngine. It sets
  `Qt::AA_ShareOpenGLContexts` before `QApplication` is constructed instead, which is
  the requirement `initialize()` exists to meet. `PreviewBridge` stays in the main
  binary, because it has no WebEngine dependency.
- The preview window, and its `PreviewPane`, are created through a `Loader`. It becomes
  active only when `previewVisible` is true, so with the preview hidden, Chromium never
  starts.
- **Hiding the preview** makes its window invisible but leaves the loader active, so
  showing it again is instant.
- **Profile lifetime.** Since M1.1 the profile is built from a `WebEngineProfilePrototype`
  inside `PreviewPane`, so it lives only as long as its pane. The view itself is created by
  a `Loader` after the pane completes, because the prototype returns no profile before
  then, and `setProfile(nullptr)` crashes. That is fine while there is one pane for the
  life of the app. Anything that creates a second pane, such as offscreen printing (M5)
  or a docked placement (§11), must decide whether the profile moves out of the pane, for
  example into `PreviewSandbox`. A `WebEngineView` is never moved between
  `QQuickWindow`s, because moving it across windows breaks its GPU surface.
- The editor window is always the primary window: `rootObjects().first()`, the
  `setParentWindow` target, and the owner of the geometry settings. The preview window
  is secondary and never closes the application.
- Targets:
  - With the preview hidden, cold start is no more than 10% slower than Omawrite's.
  - When the preview starts visible, which is the default, the first render appears
    within 600 ms of the editor window.

### 5.4 DOM update strategy
Each render builds the token stream and renders each top-level block to HTML, keyed by
`hash(block source)`. The page then patches `#content`: unchanged blocks keep their DOM
nodes (and their typeset KaTeX), changed blocks are replaced, and scroll position is kept.
Typing in one paragraph therefore re-typesets only that paragraph.
Budget: under 16 ms per update for a 2,000-line document with 200 equations, measured
on a 2024 laptop CPU.

As built in M2:
- The key is the block's rendered HTML, not its source. It is exact, and it covers things
  a source hash misses, such as a reference definition elsewhere changing a link.
- Source lines are left out of the HTML and set on the nodes after patching, so lines
  added above a block don't re-create it.
- Every new block is parsed in one `<template>`, split by marker comments. Raw HTML is
  escaped, so a document can't forge one.
- Stale nodes are removed before new ones are inserted, so blocks that stay are never
  moved.
- KaTeX output is cached by `(displayMode, tex)`. Entries unused for a whole render are
  dropped.
- Measured offscreen with no GPU: a median of 9.5 ms per update, including layout. The
  first update after load pays once more, when KaTeX's web fonts arrive.

### 5.5 Printing and PDF
- **Export PDF:** `WebEngineView.printToPdf(path, pageSize, orientation)`, with the path
  chosen through the existing portal `FileDialog` (Save mode, `*.pdf`). A print
  stylesheet (`@media print`) forces the light palette, removes the column centring,
  and uses A4 or Letter from the locale. It uses the current preview font.
- **Print (`Ctrl+P`):** replaces Omawrite's `QTextDocument` path, which can't show math.
  It renders a temporary PDF, then sends it to the printer through `QPrintDialog`, using
  `QPdfDocument` (Qt PDF, already pulled in by qt6-webengine) to rasterise pages.
  If the preview is hidden or has never been loaded, print loads it offscreen first.
- These need the preview. In a `no_preview` build `Ctrl+P` is Omawrite's print, and
  `Ctrl+Shift+P` does nothing.

As built in M5:
- **Routing `Ctrl+P`.** Omawrite's `Ctrl+P` shortcut is left alone, because a second
  one with the same sequence would make Qt treat both as ambiguous. Instead, lines added
  at the top of `Backend::printDocument()` emit `previewPrintRequested()` when the preview
  is available, and return. Otherwise Omawrite's print runs as before.
- **One path for both outputs.**
  - `Main.qml`'s preview block owns `Ctrl+Shift+P` and the PDF `FileDialog`. It
    suggests `<document name>.pdf` beside the document, or where Save would suggest.
  - It hands the request to `PreviewWindow.produce()`. If the preview window has never
    been loaded, it loads it first; with the preview hidden, the window stays hidden and
    stays loaded afterwards.
  - Printing from the hidden window's own page means there is only ever one pane, so
    the profile-lifetime question (§5.3) doesn't come up for printing.
- **Waiting for the page.** Output flushes the editor's text past the debounce
  (`previewFlushMarkdown`). It then waits until the page reports, through
  `PreviewBridge::rendered(revision)`, that it shows the current `markdownRevision` with
  its fonts and images loaded (at most 3 s for an image). A 30 s timeout reports a page
  that never settles.
- **Paper.** Letter where the locale uses the US measurement system, otherwise A4, in
  portrait.
- **Margins.** Qt's QML `printToPdf` gives Chromium zero margins, and Chromium then
  ignores an `@page` margin. So the print stylesheet pads the body by 20 mm with
  `box-decoration-break: clone`, which repeats the padding on every page.
- **Print stylesheet.** The light palette (with `!important`, because the theme is
  set inline), 11 pt text in the current preview font, and links as plain text. Headings
  are kept with what follows, and code, tables, formulas and list items aren't split
  across pages. Long code lines wrap.
- **Wide formulas.** `preparePrint(pageWidthMm)` scales any display formula wider than
  the printed column to fit, through a `--print-zoom` property that only print uses.
  This is the simple version; see §11.2.
- **Print, through the desktop's print portal.**
  - When `org.freedesktop.portal.Print` is available (on Omarchy, through
    xdg-desktop-portal-gtk), `Ctrl+P` calls `PreparePrint` first, so the GTK print dialog
    opens at once.
  - Once the dialog is accepted, the page is rendered on the paper and orientation
    chosen there (`paperFromPageSetup`, which maps the size to a `QPageSize` id).
  - The PDF itself goes to `Print` with the returned token, so the output stays vector.
  - Cancelling renders nothing.
  - **Why the portal:** Qt's `QPrintDialog` asks CUPS for its printers several times
    before it opens, and on a system with Avahi each query waited a full second. That
    measured about 10 s with no printers configured. Omawrite's own `Ctrl+P` pays the
    same cost.
- **Print, fallback without the portal.** `PreviewSandbox.printPdf()` shows `QPrintDialog`
  after rendering, owned by the editor window and limited to the PDF's pages. It draws
  each chosen page as an image at up to 300 dpi, fitted to the sheet.
- **Tests.** `printTestTarget` sends the fallback's output to a PDF file without the
  dialog, and `portalService` points the portal path at a mock. The test binary sets
  `OMALOREM_PRINT_PORTAL` to a service that doesn't exist, so no test can open a real
  dialog.

### 5.6 Editor-side additions
- `MarkdownHighlighter` gets a math rule. `$…$`, `$$…$$`, `\(…\)` and `\[…\]` spans are
  drawn in `themeAccent` at reduced opacity, and the delimiters are muted like the other
  Markdown syntax. Math inside fenced code is left alone.
- `smartReturn` treats an open `$$` block like an open code fence: Return inserts a
  single newline, with no list continuation.
- These work in every build, `no_preview` included; none of them needs WebEngine.

As built in M4:
- **One scanner, two users.** `MarkdownHighlighter::mathSpans(line, previousState)`
  finds the spans in one line. It follows the preview's rules (texmath plus the tightened
  inline `$` rule in `preview.js`):
  - no space just inside `$…$`;
  - no digit just before an opening `$` or just after a closing one;
  - `\$` and code spans are never math.
- **Block state.** Display math and fences carry a block state from line to line
  (`MathState`). Upstream never sets one, so every state belongs to this rule.
- **Emphasis markers inside math.** Omawrite hides the markers of `*`/`_` emphasis and
  the caret skips them. Inside math those characters are part of the formula, so any
  emphasis item with a marker inside a formula is dropped. This applies both in
  `highlightInline` and in `Backend::hiddenRangesAt`. Without it, `$x_1 + y_2$` would
  show as `x1 + y2`.
- **Formats.** Math is `themeAccent` at 80% opacity, and the delimiters use the muted
  marker colour.
- **Shortcuts.**
  - The edits are pure functions in `src/EditorMath.js`: `inlineMath` and
    `displayMath`.
  - `Ctrl+M` leaves whitespace at either end of the selection outside the dollars.
  - `Ctrl+Shift+M` puts a blank line on each side of the block when it's missing,
    because a `$$` block can't interrupt a paragraph in the preview's parser.
  - `Backend::replaceTextAsOneEdit` applies each edit in one `QTextCursor` edit block,
    so a single undo reverts it. Omawrite's `Ctrl+B` still takes two undos, because
    `EditorMutations` removes and then inserts.
- **Smart return** asks `Backend::displayMathOpenAt(position)`, which scans the line up
  to the caret from the previous block's state.
- **Known limits:**
  - An inline `$…$` that wraps onto a second source line is not highlighted, though the
    preview renders it.
  - Indented (four-space) code blocks are not excluded, only fences.
  - `Ctrl+Shift+M` on a whitespace-only line replaces that line's indentation.

### 5.6.1 Omalorem's own text size (M9)

`Backend` owns the policy: `viewScale` (saved as `view/textScale`, clamped and rounded to
tenths), `stepViewScale(steps)`, `resetViewScale()`, and `applyViewScale(desktopScale)`,
which is simply the product. `main.cpp` adds lines after upstream's text-scale block that
call `applyInterfaceFont()` and `Backend::setTextScale()` with that product — the same two
calls upstream makes, with the same lambda, so nothing of Omawrite's is edited. They are
connected after upstream's handler, so on a desktop change they have the last word. The
`Ctrl+-`, `Ctrl+=` and `Ctrl+0` shortcuts live in the fork's own block in `Main.qml`.

### 5.6.2 The wide column (M10)

`editorColumnWidth(charWidth, windowWidth, wide)` and `editorColumnCharactersFor(wide)`
are pure functions in a new `src/editorlayout.h`, so the arithmetic is tested in C++
rather than guessed at in QML, and the two measures (65 and 80) have one home that both
windows read.
The header goes in the unconditional `HEADERS` of `omalorem.pro`, not the preview scope
that holds `previewpolicy.h`, because this works in `no_preview` builds too. `Backend`
exposes it as a `Q_INVOKABLE` and owns the setting: `wideColumn`, saved as
`view/wideColumn`, with `toggleWideColumn()`, loaded lazily like the other view
settings.

Upstream's `editorWidth` and the `TextEdit`'s `width: win.editorWidth` are both upstream
lines, so neither may be edited (principle 1). The fork adds a `Binding` beside them
instead:

```qml
Binding {
    target: editor
    property: "width"
    when: backend.wideColumn
    value: backend.editorColumnWidth(writerFontMetrics.averageCharacterWidth,
                                     win.width, true)
}
```

When `when` goes false Qt restores upstream's own binding, so switching the mode off
gives back Omawrite's layout itself rather than a copy of it. `editor.x` centres on
`editorFlick.width - width` and follows on its own. The shortcut lives in the fork's own
block in `Main.qml`, beside `Ctrl+-` and `Ctrl+0`.

The preview's half is one more bridge property. `PreviewBridge::columnCharacters` is
`editorColumnCharactersFor(wideColumn())`, set when the bridge is built and again on
`wideColumnChanged`; `preview.js` writes it to the `--measure` custom property and
`#content` is `max-width: var(--measure, 65ch)`. Nothing is created eagerly: a session
that never shows the preview still builds no bridge, because the connection is made
inside the lazy getter.

### 5.7 Document links and history (M7)

```
page: click on a link ─▶ bridge.openDocument(href)
        │ (only in-folder .md, checked again in C++)
        ▼
PreviewBridge.documentLinkRequested(url, fragment) ──▶ Main.qml preview block
        │                                                    │
        │                                          win.requestOpen(url)   (unsaved dialog if needed)
        ▼                                                    ▼
Backend history: visit / back / forward  ◀── Backend::open succeeds (fileUrlChanged)
```

- **The rule lives with the image rule**, in `src/previewpolicy.h`, as a second header-only
  function beside `previewDocumentPath()`: the target must resolve inside the document's
  folder, exist, be a regular file and end in `.md` or `.markdown`. The page checks a
  cheap version of it to decide how to draw the link; C++ checks it again before acting.
- **`PreviewBridge`** gains `Q_INVOKABLE openDocument(href)`, which resolves the link
  against `baseUrl`, applies the rule and emits `documentLinkRequested(QUrl, QString
  fragment)`; plus `navigateBack()` and `navigateForward()` for the mouse buttons.
- **`Backend`** owns the history, because it outlives the preview and works in
  `no_preview` builds: `previewHistoryBack()`, `previewHistoryForward()`,
  `previewCanGoBack/Forward` properties, and a visit recorded whenever a document
  finishes opening. Each entry holds the file URL and the caret position left behind. The
  last 20 are kept; going somewhere new after going back drops what was ahead.
- **`Main.qml`'s preview block** connects `documentLinkRequested` to `win.requestOpen()`,
  adds the two shortcuts, restores the caret after a back or forward, and hands the
  fragment to the bridge so the page scrolls once the new document has rendered.
- **The page** resolves link targets against `baseUrl` (as it already does for images),
  marks followable ones with a class for the dotted underline, sends their clicks to
  `openDocument`, and sends `auxclick` buttons 3 and 4 to back and forward.
- **Why not have the preview open the file itself:** the editor owns the document, its
  unsaved-changes flow, recovery and file watching. The preview only asks.
- **Preview → editor (M8):** `preview.js`'s `lineAtTop()` is the inverse of
  `positionOfLine()`, measured at the same point (the content's top padding below the
  view's top). It is published at most once a frame through `PreviewBridge::scrolledTo`,
  and only while the page isn't following the editor. `Main.qml` turns the line back into
  a position with `Backend::previewLineBounds(line)` and scrolls the editor there, with
  `applyingPreviewLine` set so `updateSourceLine()` doesn't publish that move back.
- **The context menu** is a `Menu` in `PreviewWindow`, styled from the theme.
  `PreviewPane` accepts Chromium's `contextMenuRequested` and reports the position and
  whether anything is selected; the window shows the menu there.

## 6. Build, packaging and desktop integration

- `omalorem.pro`: the executable does **not** add WebEngine to `QT` (§5.3). New sources
  are added on fresh `SOURCES +=` lines, so upstream lines stay untouched (principle 1).
  An extra make target builds the plugin (`src/previewplugin/previewplugin.pro`), which
  is where `webenginequick webchannel` live, plus `pdf` in M5. The plugin's qrc holds the
  web assets, and the Quattro fonts from M2.
- `PKGBUILD`, as built in M6:
  - `qt6-webengine` and `qt6-webchannel` are appended to `depends` with `+=`, so
    upstream's lines stay untouched;
  - in `package()`, also run `make -C build/preview-plugin install INSTALL_ROOT="$pkgdir"`.
    That installs `/usr/lib/omalorem/qml/Omalorem/Preview/{libomalorempreviewplugin.so,qmldir}`;
    qmake's `PREVIEW_INSTALL_DIR` overrides the path;
  - keep the existing `install -Dm755 build/omalorem …/usr/bin/omalorem`. `main.cpp` finds
    the plugin at `<bindir>/../lib/omalorem/qml` (and first at `build/` for development).
- `bin/build`, `bin/test` and `bin/install` keep their upstream lines (qmake6 + make).
  `bin/test` gains appended lines that build and run the `tests/preview/` target.
  `bin/build-no-preview` is new, and builds the `no_preview` variant into
  `build-no-preview/`.
- The binary, desktop file, icon, `QSettings` app name and recovery directory are all
  named `omalorem`. Omalorem and Omawrite can be installed together without clashing:
  the package holds only `usr/bin/omalorem`, `usr/lib/omalorem/qml/…`, the desktop entry,
  the icon and the licences.
- The icon is Omalorem's own from M6: Omawrite's page with a square root in the accent
  blue. `pkgbuild/` counts as the fork's own directory (§9), because packaging carries
  the app's identity.
- Releases are tagged `omalorem-v<version>`, because upstream's `v…` tags are in this
  repository. 0.2.0 is the first under the new name.
- A qmake scope (`no_preview { … }`, enabled with `qmake6 CONFIG+=no_preview`) builds
  the editor without WebEngine or the plugin, for debugging and for rebasing on upstream.

### 6.1 Omarchy and Hyprland
- On Wayland both windows share the app id `omalorem`, which comes from
  `setDesktopFileName`. Window rules tell them apart by **title**: the preview title
  always starts with `Preview — `.
- Out of the box nothing is configured: Hyprland tiles the preview next to the editor,
  and it keeps Omarchy's gaps, borders and opacity.
- `docs/omarchy.md` documents optional snippets for `~/.config/hypr/`, never applied
  automatically. As written in M6, for Omarchy 4 and Hyprland 0.56:
  - Omarchy configures Hyprland in **Lua**, so the snippets use its `o.window(match,
    rules)` helper rather than `windowrule` lines.
  - The snippets cover `no_initial_focus` for the preview, floating it at a fixed size,
    keeping it out of screen shares, and floating portal dialogs for non-Omarchy
    desktops.
  - Two things need no configuration on Omarchy: it already floats and centres
    `xdg-desktop-portal-gtk` windows (so the print and save dialogs behave), and its
    `misc.focus_on_activate = true` is what lets the editor keep the keyboard when the
    preview opens.
  - It also covers the launcher entry, a keybinding, themes and text size, and what to
    do if the preview misbehaves.
- Test with Omarchy's default dwindle layout and with master layout.

## 7. Testing

- **Existing suite:** all 12 inherited `QtTest` cases must keep passing (`bin/test`,
  offscreen).
- **Bridge and backend unit tests (C++):**
  - debounce coalescing;
  - the theme map's contents after `colors.toml` changes;
  - `baseUrl` for saved and unsaved documents;
  - link filtering (reject `javascript:` and `file:` outside the document folder);
  - defaults and saving for `previewVisible` and `previewFont`, and for the dormant
    `previewPlacement`.
  - `editorColumnWidth` in all three width bands, in both modes: the 65ch cap, the
    gutter that binds between it and the 360 px floor, and the floor itself; that
    the wide column is wider at every width above the floor; the owner's own case
    (749 px at text size 0.7); and the default and saving of `wideColumn` (M10).
  - a new document in this window: the text, the file name, the modified flag and the
    visit history all cleared; the unsaved-changes dialog asked first, and nothing
    cleared when it is cancelled or the save dialog dismissed (M12).
  - spell check: which words a line offers for checking, against a fixture dictionary
    written for the tests rather than whatever the machine has installed — code spans,
    fenced code, math, link URLs, bare URLs, e-mail addresses, words with digits and
    single letters all skipped, and the link text still checked; the underline landing
    on the unknown word and nowhere else; suggestions, Add to dictionary and Ignore;
    and the setting (M13).
- **Render tests:** a `tests/preview/` QtTest target loads `index.html` in an offscreen
  `QQuickWebEngineView` from a fixture corpus (`tests/fixtures/*.md`). It asserts, using
  `runJavaScript`:
  - the number of `.katex` and `.katex-display` nodes;
  - no `.katex-error` in valid fixtures, and error nodes in invalid ones;
  - currency like `$5 and $10` not treated as math;
  - math inside code spans or fences staying literal;
  - raw HTML escaped;
  - remote and out-of-folder images replaced by placeholders;
  - the computed `font-family` following `fontFamily`;
  - `--measure` and the width of `#content` following `columnCharacters` (M10);
  - the preview's back and forward buttons: hidden until there is history, each greyed
    while its own direction is empty, and walking the same list as `Alt+Left` (M11).
  - Graphviz (M14): not loaded before a document has a graph; `dot` and `graphviz`
    fences drawn as SVG and other fences left as code; black turned to the theme's text
    colour and a graph's own colours kept; links and handlers stripped; a broken graph
    shown as an error with the rest rendered; drawn graphs kept across unrelated edits;
    no request leaving qrc; and a PDF exported from a page that had never loaded
    Graphviz showing the graph's labels, not its source.
  - Mermaid (M14): not loaded before a document has a diagram; the revision
    acknowledged only once diagrams are drawn; no scratch element left behind; no
    stand-in colour left, the theme's colours used and followed live without a redraw;
    `\n` as a line break and no extra wrapping; the whole drawing inside its frame; no
    links, handlers or clickable marks; a broken diagram shown as an error; a wide one
    scrolling with its left edge reachable; drawn diagrams kept across unrelated edits;
    and the PDF export from a fresh page.
- **Performance test:** the 2,000-line fixture must meet the budget in 5.4. It is run
  manually and logged, not gated in CI.
- **Manual checklist (Omarchy):**
  - the preview tiles beside the editor on first launch, and focus stays in the editor;
  - Super+W on the preview only hides it;
  - closing the editor closes the preview;
  - fractional scaling at 1.25 and 1.5;
  - changing theme with `omarchy theme set …` and text size with
    `omarchy display text size …` updates both windows live;
  - dark and light toggle;
  - the portal dialogs for PDF export;
  - the wide column in a half-screen window: the editor column matches the preview's, and
    turning it off restores Omawrite's layout exactly (M10).
  - `Ctrl+Shift+N` on a modified document: the dialog's Save, Discard and Cancel each
    behave as they do for `Ctrl+O`, and the preview empties with the editor (M12).
  - that the emptied window has a caret at the first character and takes typing at once,
    by both routes: straight through, and through the unsaved-changes dialog (M12).
  - graphs and Mermaid diagrams in light and dark themes, at text sizes 0.7 and 1.5, and
    in a printout (M14).
  - spell check against a real system dictionary, which the test suite does not use:
    that `hunspell-en_au` is found and sensible for Australian prose, that the underline
    reads clearly in both themes, and that the message naming the package appears when
    no dictionary is installed (M13).

## 8. Milestones

M0 to M6 are done, except M3, which moved to §11, and released as `omalorem-v0.2.0`.
M7 followed as `omalorem-v0.3.0`, M8 and M9 as `omalorem-v0.4.0`, and M10 as
`omalorem-v0.5.0`, and M11, the suggested-name fix and M12 as `omalorem-v0.6.0`.
M13 followed as `omalorem-v0.7.0`, and M12's caret-and-focus fix as
`omalorem-v0.7.1`.

| # | Deliverable | Acceptance |
|---|---|---|
| M0 | Fork and rename *(done)* | Built as `omaview`, 12/12 tests pass, upstream remote kept. Renamed to `omalorem` after the 0.1.0 release |
| M1 | Pop-out preview window *(done)* | The preview opens as a separate tiled window by default and `Ctrl+E` shows and hides it, as does the footer preview button. Markdown and math render from qrc with no network. Theme and scale apply live. Chromium loads only when the preview is shown. Each update re-renders the whole of `#content` and keeps the scroll position; block-keyed patching comes in M2. The `no_preview` qmake scope builds and passes the inherited tests. |
| M1.1 | Lazy WebEngine and an additive-only upstream diff *(done)* | The binary does not link QtWebEngine (`ldd`), and the preview loads as a QML plugin on first show. With the preview hidden, cold start is within 10% of the `no_preview` build. Upstream files differ from the fork point only by added lines (plus the `Ctrl+?` text). The spec in §4.1 and §5.2 matches how shortcuts actually behave. All tests pass. |
| M2 | Fonts, incremental render and scroll sync *(done)* | Mono/Quattro switching (`Ctrl+Shift+T`). Block-keyed DOM patching. The performance budget is met. Editor→preview sync works. Links, images (served through the document-folder scheme) and escaped HTML behave as in 4.4. |
| M3 | ~~Docked placement~~ *(deferred)* | Moved to the future features in §11. Omalorem targets Omarchy and tiling window managers only. The milestone numbers after it are kept. |
| M4 | Editor math support *(done)* | Highlighter rule, `Ctrl+M` / `Ctrl+Shift+M`, and `$$`-aware smart return, each with tests. Working in `no_preview` builds too |
| M5 | PDF export and print *(done)* | `Ctrl+Shift+P` and `Ctrl+P` produce output with the math rendered |
| M6 | Packaging and Omarchy docs *(done)* | PKGBUILD dependencies, desktop file, icon variant, README, `docs/omarchy.md`, `bin/install` works |
| M9 | Omalorem's own text size *(done)* | `Ctrl+-`, `Ctrl+=` and `Ctrl+0` step and reset a factor on the desktop's text size, saved as `view/textScale`, applied to both windows and the chrome without touching Omawrite's own files. Tests for the steps, the clamps, what is saved, and the editor really resizing |
| M8 | Preview → editor scroll sync *(done)* | Scrolling the preview scrolls the editor to the same place, by the same measure as the other direction; whichever window was last scrolled leads; neither publishes the other's moves back. Tests at the page, the bridge and the whole path |
| M7 | Document links and history *(done)* | Clicking a link to a Markdown file in the document's folder opens it, with the unsaved-changes dialog when needed; followable links carry a dotted underline; `notes.md#heading` scrolls there; `Alt+Left` / `Alt+Right` and the mouse's side buttons walk the last 20 documents, restoring the caret; links outside the folder, missing files and unsaved documents are refused with a status message. Tests at each layer (§4.5, §5.7) |
| M11 | Back and forward in the preview | Two icons at the bottom left of the preview window, on a plate in the page colour, shown only while there is history and each greyed when its direction is empty. They walk the same list as `Alt+Left` with the same caret restoring. Tests at the window |
| M10 | The wide column *(done)* | `Ctrl+Shift+W` drops the gutter to 24 px a side and loosens the measure from 65 to 80 characters, in both windows, saved as `view/wideColumn` and off by default. Upstream's own binding is restored when it is switched off. Works in `no_preview` builds. Tests for the width in every band and mode, for the owner's own case, for the page's measure, and for the setting |
| M12 | A new document here *(done)* | `Ctrl+Shift+N` empties the current window: the text, the file name, the modified flag, the undo history, the recovery file and the visit history, with the unsaved-changes dialog asked first through upstream's own pending-action path. The window is left focused with the caret at the first character. Works in `no_preview` builds. Tests for what is cleared, for the dialog's three answers, for the preview emptying, and for the caret and focus by both routes |
| M14 | Diagrams: Graphviz and Mermaid *(done)* | A fence marked `dot` or `graphviz` is drawn by a vendored Viz.js, and one marked `mermaid` by a vendored Mermaid, each loaded the first time a document has one. They follow the theme and the text size, nothing in them can be clicked, a broken one shows its source and message, and PDF and print wait for them to be drawn. Tests at the page and through PDF export (§4.11, §4.12) |
| M13 | Spell check *(done)* | Unknown words get a red wavy underline in the editor, skipping code, math and URLs; right-click offers suggestions, Add to dictionary and Ignore in this document; `Ctrl+Shift+C` toggles it, saved as `editor/spellCheck` and on by default. Hunspell with the system's own dictionaries, loaded on the first word checked; a clear status message when none is installed. Works in `no_preview` builds |

## 9. Decisions log

| Date | Decision |
|---|---|
| 2026-12-14 | M14: Graphviz's DOT comes into scope, at the owner's request; Mermaid and other diagram languages stay out (§3). DOT is the language the request named, and one engine keeps the preview small. *(Superseded below: the owner's notes turned out to be in Mermaid.)* |
| 2026-12-14 | M14: Mermaid comes into scope too. The owner's own notes, which prompted the request, use Mermaid flow charts and not DOT, and it is what GitHub and most Markdown tools draw. Its 5.7 MB is paid only by a document with a diagram, as Graphviz's 1.3 MB is. |
| 2026-12-14 | M14: Mermaid is themed through stand-in colours swapped for CSS variables, rather than by giving it the theme's colours. Mermaid computes colours eagerly, so real theme colours would need a redraw on every theme change and a second drawing for print; variables need neither. |
| 2026-12-14 | M14: a wide diagram scrolls sideways in its block, as a wide formula does, rather than shrinking to the column as GitHub's does. Shrunk to a 65-character column, a three-subgraph flow chart's labels fall to a few pixels. Print shrinks it, because paper can't scroll. |
| 2026-12-14 | M14: Graphviz runs in the page as WebAssembly (Viz.js), not as the system's `dot` binary. The binary would add a package dependency and a process launched from the preview on document content, and would need a path through the bridge; WebAssembly keeps every asset in qrc, needs no C++ change, and costs only a CSP keyword (`'wasm-unsafe-eval'`) that allows no JavaScript `eval`. It loads on the first graph, so documents without graphs pay nothing (principle 2). |
| 2026-12-14 | M14: graphs take the theme's text colour by turning Graphviz's default black into `currentColor`, rather than passing theme colours into Graphviz. The output then needs no re-render on a theme change, and prints dark through the print stylesheet. |
| 2026-11-13 | M13: spell check goes in the **editor**, not the preview. Chromium only marks editable content, so a read-only page cannot show it at all; and the squiggle belongs where the word can be fixed. The editor also already computes the regions to skip — fenced code, code spans, math and link URLs — for the highlighter, and it works in `no_preview` builds. |
| 2026-11-13 | M13: `libhunspell` is linked normally rather than put behind a plugin. Measured, it costs about 1.4 ms of start-up against WebEngine's 90 ms, which is what principle 2's lazy loading was for. The dictionary, which is the real cost, stays lazy: it is read on the first word checked and not at all when spell check is off. |
| 2026-11-13 | M13: dictionaries come from the system, not the package. Bundling one would freeze a language choice into a binary for a user who may want `en_GB` or none, and `third_party` vendoring is for things with no system copy. A missing dictionary is reported in the status line with the package name, because a silent no-op reads as a broken feature. |
| 2026-11-13 | M13: the editor gets its first context menu, but only on an unknown word. Principle 5 rations chrome that is visible when unwanted; a menu that opens nowhere else is not that. Corrections have no sensible keyboard-only form. |
| 2026-11-05 | M12: `Ctrl+Shift+N` empties the current window, beside `Ctrl+N`'s new process. One window per note stops scaling after a few, and on a tiling desktop every new window rearranges the ones already open. |
| 2026-11-05 | M12: the unsaved-changes dialog is reached by adding a `newDocument` case to Main.qml's own `completePendingAction()` — three added lines, no line changed. The alternative, a second set of `Connections` on the dialog and the save dialog driven by a fork-owned flag, would duplicate upstream's Save, Discard, Cancel and save-dialog-dismissed handling and could drift from it. Reusing the one function is what principle 1 is for. |
| 2026-12-02 | M12 fix: emptying the window restores focus to the editor. `Backend::newDocument()` already left the caret at 0, the view at the top and the document empty — proved by a test that reads `cursorPosition`, `cursorRectangle` and the flickable's `contentY`, and by grabbing the rendered frame. What was missing was focus: the unsaved-changes dialog takes it and Qt does not return it, so the window drew the placeholder and no caret until a key was pressed. The restore goes in a fork-owned `newDocumentHere.start()` that both routes call, rather than in `Backend`, because focus is the window's business and not the document's. Upstream's `Ctrl+O` through the same dialog has the same hole and is left as it is. |
| 2026-11-05 | M12: a new document clears the visit history (§4.7). The blank document is not itself a place to come back to, so leaving the history would make the first Back skip the document just left. |
| 2026-09-21 | The preview defaults to its own top-level window, so Hyprland tiles it on Omarchy. Docked split is optional. *(Superseded below: there is no docked split in v1.)* |
| 2026-09-21 | The preview font matches the editor (iA Writer Mono S). It can be switched to the proportional iA Writer Quattro S. |
| 2026-09-21 | Raw HTML is escaped and remote images are blocked, with no opt-ins in v1. |
| 2026-09-21 | Parse Markdown with markdown-it and render math with KaTeX, rather than md4c, to get source-line mapping. |
| 2026-09-21 | Use `markdown-it-texmath` rather than `@vscode/markdown-it-katex`, because only texmath supports the `\(…\)` and `\[…\]` delimiters as well as `$`. |
| 2026-09-21 | M1 ships the footer preview button and the `no_preview` qmake scope, and renders by replacing the whole of `#content`. Block patching stays in M2. |
| 2026-09-21 | M1.1: the binary no longer links QtWebEngine; the preview becomes a QML plugin loaded on first show, replacing the early `QtWebEngineQuick::initialize()` call (a measured +26% cold start with the preview hidden). |
| 2026-09-21 | Changes to upstream files are additive only, so the fork rebases cleanly and the preview can be ported. |
| 2026-09-21 | `PreviewWindow` does not repeat application shortcuts, because Qt treats duplicates as ambiguous. |
| 2026-09-21 | Local images go through a custom document-folder URL scheme in M2, because Chromium blocks `file:` from `qrc:` pages. |
| 2026-09-21 | `Ctrl+F` from the preview while find is already open leaves focus in the preview. Accepted, to keep the editor's find handlers untouched. |
| 2026-09-21 | The preview's QtWebEngine code lives in the `Omalorem.Preview` plugin under `src/previewplugin/`, and the plugin installs to `/usr/lib/omalorem/qml`. |
| 2026-09-21 | M2: Quattro S ships as woff2 in the plugin only, not registered with `QFontDatabase`. |
| 2026-09-21 | M2: the resource policy drops `file:`; document images come only through `omalorem-doc:`, which serves image files inside the folder with symlinks resolved. |
| 2026-09-21 | Released as Omaview 0.1.0 (tag `omaview-v0.1.0`), then renamed Omalorem, after *lorem ipsum* placeholder text: a small extension to Omawrite. Binary, desktop file, icon, settings, recovery directory, QML module (`Omalorem.Preview`), plugin install path (`/usr/lib/omalorem/qml`), logging categories and the `omalorem-doc:` scheme all follow the name. |
| 2026-09-21 | M2: `sourceLine` is fractional, and the preview follows the editor until the reader scrolls the preview. |
| 2026-09-21 | M4: the editor math features work in every build, `no_preview` included. Emphasis markers inside math are neither hidden nor skipped by the caret. `Ctrl+M` and `Ctrl+Shift+M` are one undo step each. |
| 2026-09-21 | M5: `Ctrl+P` reaches the preview through lines added to `Backend::printDocument()`. With the preview hidden, output comes from the hidden preview window, never a second pane. Page margins come from cloned body padding, because Qt's `printToPdf` has none. Wide formulas are scaled to fit for now (§11.2). Output stays simple: no headers, page numbers or link URLs (§11.3). |
| 2026-10-20 | M9: Omalorem gets a text size of its own, as a factor on the desktop's, because two windows side by side need less than one does. It is applied in `main.cpp`'s added lines, to the same two places the desktop's scale feeds, so no Omawrite file changes. `Ctrl+0` returns to the desktop's size rather than to 1.0 in the abstract — at 1.0 they are the same thing. |
| 2026-10-23 | M10: the wide column keeps the 65ch measure and only shrinks the gutter, to the preview's own 24 px, so the two columns line up. *(Superseded below: shrinking the gutter alone does nothing once the measure binds, which is where the owner actually was.)* |
| 2026-10-23 | M10: the wide column moves both terms — a 24 px gutter **and** an 80-character measure, in the editor and the preview alike. Shrinking the gutter alone was no help at text size 0.7, where 65 characters already fitted and the margin was the measure's doing, not the gutter's; and making the text smaller only turned more of the window into margin. 80 is a measure and not the window, so a maximized window still keeps a margin rather than running to 124 characters a line. The preview gets it as `PreviewBridge::columnCharacters`, which is the only thing that had to cross the bridge. |
| 2026-10-23 | M10: no second footer icon. Principle 5 leaves the footer one extra icon and that is the preview toggle, as M7 already found for back and forward; the nearest sibling feature, the text size (M9), is a shortcut with a status line, and the column follows it. |
| 2026-10-20 | M8: scroll sync works both ways, and the window you last scrolled leads. The preview publishes its top line only while it isn't following the editor, and the editor doesn't publish a move the preview asked for; that is what keeps the two from chasing each other. |
| 2026-09-28 | M7: a link to a Markdown file inside the document's folder opens that document in the editor. The folder rule is the images' rule, for the same reason. Links outside it, and links in unsaved documents, are refused with a status message. |
| 2026-09-28 | M7: back and forward are `Alt+Left` / `Alt+Right` and the mouse's side buttons over the preview, not a second footer icon: principle 5 leaves the footer one extra icon, and it is the preview toggle. *(Partly superseded below: the buttons exist, in the preview's own window rather than the editor's footer.)* |
| 2026-11-05 | The name Save suggests drops the Markdown markers around the document's first line (§4.8). The rules are a pure function in the fork's own header, so Omawrite's `suggestedFileName()` gains a single call and keeps every rule of its own. There is no hook between it and the dialog — `suggestedSaveUrl()` hands the finished URL to the QML handler that opens the dialog — so this is the only place a fix can go without the fork owning a second save dialog. |
| 2026-11-05 | M11: the preview window gets back and forward buttons, at the owner's request, after reading across linked notes with a mouse proved the shortcut and the side buttons were not enough. Principle 5 rations the **editor's** footer, where upstream's own icons live; the preview is the fork's window and has no footer, so this is not the icon that principle was keeping back. They are hidden until there is history, so a one-document session still sees a bare window. |
| 2026-09-28 | M7: followable links get a dotted underline, so a link that stays in the notes reads differently from one that opens the browser. |
| 2026-09-25 | M6: `pkgbuild/` counts as the fork's own directory, like `README.md` and `docs/`. A renamed fork's packaging carries its own identity (icon, desktop entry, package name), so it can't stay additive-only against Omawrite's. |
| 2026-09-25 | M6: the first release under the new name is 0.2.0, tagged `omalorem-v0.2.0`. Upstream's `v*` tags are in this repository, so Omalorem's carry the name. |
| 2026-09-21 | M5: print goes through xdg-desktop-portal's Print interface when it's there. Its dialog opens at once, and it prints the PDF as vector output. Qt's `QPrintDialog` is the fallback, because it waited about 10 s on CUPS printer discovery. |
| 2026-09-21 | Omalorem is for Omarchy and other tiling window managers only. The docked placement (old M3) moves to the future features (§11), for other users who may want it, because supporting non-tiling desktops adds complexity the project shouldn't carry. `Ctrl+Shift+E` stays unassigned. |

## 10. Open questions

1. **KaTeX macros:** read a `macros:` block from YAML front matter, or a
   `~/.config/omalorem/macros.tex` file?
2. **Restoring the preview's workspace:** if the user moves the preview to another
   workspace or monitor, should Omalorem try to reopen it there next time? Hyprland has
   no portable way to do this, so the current answer is no.
3. **First-render target (§5.3, 600 ms).** Since M1.1 the WebEngine libraries load on
   first show, and offscreen (no GPU) the first render comes 732 ms after the editor's
   first frame. It needs measuring on Hyprland with the GPU. If it still misses, relax
   the target rather than warm WebEngine up on a background thread, which isn't safe.

## 11. Future features

These are wanted but not planned. They go into a milestone only if users ask for them,
and only if they don't add complexity to the Omarchy experience, which comes first.

### 11.1 Docked placement

A docked split view inside the editor window, for non-tiling desktops or for anyone who
prefers a single window. It was planned as M3 and then deferred (§9). The design is kept
here so that it can be picked up without starting again.

**Settings and shortcut.** Two placements, saved as `preview/placement` with the values
`window` (the default and today's behaviour) and `docked`. `Ctrl+Shift+E` switches
between them, and `Ctrl+E` shows or hides the preview in either one.

**Layout.** For desktops without tiling, or for a single-window workflow:

```
┌─────────────────────────────── Omalorem ───────────────────────────────┐
│   # Heat equation                 │   Heat equation                   │
│   …                               │   …                               │
│  [save][open][◨] status            ┆                         42 Words │
└───────────────────────────────────┴───────────────────────────────────┘
```

- The editor and preview each start at 50% width. The divider is a 1px `mutedColor`
  line with a wider invisible grab area. Dragging it changes the ratio, which is saved
  (`preview/splitRatio`, clamped to 0.25–0.75). Each pane centres its own text column.
  The editor column follows the existing `editorWidth` rule, applied to the pane width
  instead of the window width.
- If the window is narrower than about 900 logical px, the docked preview hides. It comes
  back when the window is wide enough again.

**Switching placement** (`Ctrl+Shift+E`) destroys the current preview view and creates a
new one in the other placement. It then re-renders from the bridge's current
state and restores the scroll position from `sourceLine`.

**Components.** A new additive block in `Main.qml` puts a `SplitView` around the existing
editor `Flickable`, with a `Loader` for a second `PreviewPane`. When not docked, the
`SplitView` contains only the editor, and the editor subtree is unchanged.

**Lifecycle.**
- **Switching placement** deactivates one loader and activates the other. A
  `WebEngineView` is never moved between `QQuickWindow`s, because moving it across
  windows breaks its GPU surface. Once loaded, the WebEngine libraries and Chromium's
  processes stay for the life of the app, which makes recreating the view cheap.
- The profile question in §5.3 applies here: the profile would probably move out of the
  pane, for example into `PreviewSandbox`, so that switching placement reuses it.

**Tests.**
- Saving the split ratio and clamping it, and the narrow-window rule.
- **Placement test:** switching placement twice keeps the rendered content and the
  `sourceLine` scroll anchor, and leaves exactly one live `WebEngineView`.

**What is already in place.**
- Backend's `previewPlacement` property and its `preview/placement` setting, with a test.
- A `PreviewPane` that doesn't depend on its window.
- A bridge that holds the scroll position (`sourceLine`), so a new view lines up as soon
  as it renders.
- A `protect()` that skips a profile which already has the `omalorem-doc:` handler.

**Before building it:** settle the profile-lifetime question in §5.3.

### 11.2 Wide formulas in print

For now, a display formula wider than the printed column is scaled down until it fits
(§5.5). That keeps it whole, but a very long formula can end up too small to read. Proper
handling could:
- break long formulas at relation or operator signs, which KaTeX can do for inline math
  but not for display math;
- let the writer mark a formula for a landscape page or a smaller size;
- set a lower limit on the scale, below which the formula wraps or moves to its own
  landscape page.

### 11.3 Page options for PDF and print

M5 keeps output simple: fixed 20 mm margins, portrait, A4 or Letter from the locale, no
header or footer, no page numbers, and links as plain text. Options that could come
later, set in `QSettings` and changed by shortcut, since there is no settings UI:
- page numbers, and a header or footer with the document's title;
- link targets printed after the link text, or as footnotes;
- margin width, page size and orientation;
- a title page, or front matter taken from YAML.
