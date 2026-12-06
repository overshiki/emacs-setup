
My personal setup scripts for Emacs configuration and dependencies.

## Overview

A collection of scripts to install Emacs, configure fonts, and set up post-installation requirements.

## Files

| File | Description |
|------|-------------|
| `build-emacs.sh` | Main script to install Emacs (bash), current emacs version is emacs-30.2 |
| `install-fonts.el` | Installs Symbols Nerd Font (modeline icons); caches downloads in `download/`. Iosevka entries kept but commented out |
| `install.el` | Emacs Lisp dependencies (used by `setup.el`, no need to run directly); also patches `deps/emacs-term-toggle` for Emacs 30.2 (`:prefix t` is Emacs 31-only) |
| `setup.el` | Post-installation setup script (Emacs Lisp) |
| `install-treesit-grammars.sh` | Installs tree-sitter grammars pinned to ABI 14 (Emacs 30 compatible); called by `setup.el` for missing languages, can also be run manually |
| `.emacs` | Emacs configuration file |
| `.emacs-font` | Per-machine font settings sexp `(height N)`; `setup.el` copies it to `~/` if absent, edit the copy per machine |
| `early-init.el` | Early init: X11 env vars EAF needs, installed to `~/.emacs.d/` by `setup.el` |
| `markdown-preview-mode/` | Markdown preview mode files |

## Usage

1. **Build Emacs**:
   ```bash
   ./build-emacs.sh
   ```

2. **Install fonts** (optional):
   ```bash
   emacs --script install-fonts.el
   ```

3. **Run post-installation setup**:
   ```bash
   emacs --script setup.el
   ```

## What `setup.el` Does

- Installs ELPA packages via `install.el`: `term-toggle` (from `deps/`), plus
  tramp-rpc's dependencies `msgpack` and `tramp` >= 2.8.1.4 (ELPA tramp shadows
  the older built-in)
- Creates `~/.emacs.d` directory if it doesn't exist
- Copies `.emacs` to `~/.emacs`
- Copies `.emacs-font` to `~/` (only when absent — per-machine font height)
- Copies `early-init.el` to `~/.emacs.d/early-init.el` (EAF X11 env vars)
- Clones and builds the `emacs-tramp-rpc` Rust server (skips clone/build when already present)
- Clones `emacs-tramp-tunnel` to `~/lang/elisp/`
- Clones EAF to `~/.emacs.d/site-lisp/` and installs the apps and Python/Qt
  dependencies via `install-eaf.py` (USTC pip mirror first, PyPI fallback)
- Maintains `~/.exec-paths` (`~/.local/bin`, opam bin dir) so GUI Emacs finds
  user-installed binaries (`.emacs`'s `my/load-exec-paths` reads that file)
- Installs the OCaml LSP server (`ocamllsp`) via opam. Errors out if opam is
  missing or the switch has no compiler. On OCaml < 5.5 it pins
  `'stdune<3.25'` (works around `Pid.of_int` being removed in dune 3.25);
  OCaml >= 5.5 installs unpinned (ocaml-lsp-server 1.28+ handles current
  stdune)
- Installs tree-sitter grammars via `install-treesit-grammars.sh` (ABI 14 pins
  for Emacs 30), only for languages missing from `~/.emacs.d/tree-sitter/`
- Installs fonts via `install-fonts.el` (Symbols Nerd Font for doom-modeline icons; Iosevka commented out)
- Refreshes the offline installation cache via `download.el` (elpa snapshot, git repos, fonts)

## EAF (Emacs Application Framework)

`.emacs` loads EAF from `~/.emacs.d/site-lisp/emacs-application-framework` and enables
the browser, PDF viewer, markdown previewer (`*.md` files open with
`eaf-markdown-previewer-mode`), and pyqterminal (FiraCode, size 28).

`setup.el` clones EAF to `~/.emacs.d/site-lisp/` and installs the apps and
dependencies for you:

```bash
./install-eaf.py --install-core-deps -i browser pdf-viewer markdown-previewer pyqterminal
pip install --user --break-system-packages markdown grip
```

It will ask for your sudo password (Qt system packages). pip goes through the
USTC mirror first and falls back to the default PyPI index on failure.
Prerequisite: `sudo apt install python3-pip`.

If the automatic step failed, rerun `emacs --script setup.el`, or finish
manually with the two commands above from
`~/.emacs.d/site-lisp/emacs-application-framework`.

EAF embeds Qt widgets in Emacs through X11, so Emacs must not run on Wayland.

`early-init.el` (installed to `~/.emacs.d/` by `setup.el`) sets `GDK_BACKEND=x11`
and `QT_QPA_PLATFORM=xcb` before GTK opens the display, so EAF works no matter
how Emacs is launched — terminal, desktop keyboard shortcuts, `.desktop` files,
`emacsclient`. No shell alias needed; if you added
`alias emacs='GDK_BACKEND=x11 QT_QPA_PLATFORM=xcb emacs'` to your shell
startup files, you can remove it (keeping it is harmless).

## Note

- `install.el` is a dependency loaded by `setup.el` during installation
- Do not run `install.el` directly


## reference

Keybindings & usage

 Key / Command          Action
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
 C-x g                  Open Magit status with staged/unstaged diffs
 C-x M-g                Open Magit dispatch menu
 M-x git-timemachine    Step through history of current file


Common Magit keys in the status buffer
 Key   Action
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
 s     Stage file/hunk at point
 u     Unstage file/hunk at point
 S     Stage all changes
 U     Unstage all changes
 TAB   Expand/collapse diff for file at point
 RET   Jump to source from a diff hunk
 c c   Commit staged changes
 d d   Diff arbitrary refs/branches
 k     Discard changes (destructive — use carefully)
 ?     Show all available keys
