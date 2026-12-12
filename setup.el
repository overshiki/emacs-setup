#!/usr/bin/env emacs --script
;;; setup.el --- Post-installation setup -*- lexical-binding: t -*-

;; Anchor relative paths (install.el, deps/, .emacs, early-init.el) to this
;; script's directory, not the caller's cwd.
(setq default-directory
      (file-name-directory (or load-file-name default-directory)))

;; Run shell CMD with output streamed to this terminal and return the exit
;; code.  (`shell-command' hides long output in a buffer and its return value
;; is unreliable in batch mode.)
(defun setup--call (cmd)
  (call-process shell-file-name nil '("/dev/stdout" . "/dev/stderr") nil "-c" cmd))

;; Append DIR to ~/.exec-paths (one directory per line) unless already
;; listed.  my/load-exec-paths in .emacs appends each line to exec-path and
;; PATH -- this is how GUI Emacs, launched without a login shell, finds
;; user-installed binaries.
(defun setup--exec-paths-add (dir)
  (let ((exec-paths-file (expand-file-name "~/.exec-paths")))
    (unless (file-exists-p exec-paths-file)
      (write-region "# Extra directories appended to Emacs's exec-path and PATH\n# (see my/load-exec-paths in .emacs). One directory per line.\n"
                    nil exec-paths-file))
    (let ((content (with-temp-buffer
                     (insert-file-contents exec-paths-file)
                     (buffer-string))))
      (unless (string-match-p (regexp-quote dir) content)
        (write-region (concat dir "\n") nil exec-paths-file t)
        (message "Added %s to ~/.exec-paths" dir)))))

;; Install term-toggle
(unless (file-directory-p "deps")
  (make-directory "deps")
  (shell-command "cd deps && git clone https://github.com/amno1/emacs-term-toggle.git"))

;; `load' searches load-path (never the cwd) for relative names, so expand
;; to an absolute path first.
(load (expand-file-name "install.el" default-directory))

;; Setup ~/.emacs.d
(let ((emacs-d-dir (expand-file-name "~/.emacs.d")))
  (if (file-directory-p emacs-d-dir)
      (message "~/.emacs.d already exists.")
    (make-directory emacs-d-dir)
    (message "Created ~/.emacs.d")))

;; Copy .emacs to home directory
(let ((src ".emacs")
      (dst (expand-file-name "~/.emacs")))
  (if (file-exists-p src)
      (progn
        (message "Copying %s to %s..." src dst)
        (copy-file src dst t)
        (message "Copied successfully."))
    (message "Warning: %s source file not found!" src)))

;; Copy early-init.el (EAF X11 env vars) to ~/.emacs.d
(let ((src "early-init.el")
      (dst (expand-file-name "~/.emacs.d/early-init.el")))
  (if (file-exists-p src)
      (progn
        (message "Copying %s to %s..." src dst)
        (copy-file src dst t)
        (message "Copied successfully."))
    (message "Warning: %s source file not found!" src)))

;; Copy .emacs-font (per-machine font height) to home directory, but never
;; overwrite an existing one -- its whole point is per-machine values.
(let ((src ".emacs-font")
      (dst (expand-file-name "~/.emacs-font")))
  (cond
   ((file-exists-p dst)
    (message "~/.emacs-font exists, keeping machine-specific settings."))
   ((file-exists-p src)
    (message "Copying %s to %s..." src dst)
    (copy-file src dst)
    (message "Copied successfully."))
   (t
    (message "Warning: %s source file not found!" src))))

;; Configure git colors for Emacs shell
(message "Configuring git...")
(shell-command "git config --global color.ui always")
(shell-command "git config --global core.pager cat")

;; Install tramp-rpc to ~/lang/elisp
(message "Setting up tramp-rpc...")
(shell-command "mkdir -p ~/lang/elisp")

;; Clone emacs-tramp-rpc (skip when already present, e.g. on reruns)
(let ((tramp-rpc-dir (expand-file-name "~/lang/elisp/emacs-tramp-rpc")))
  (if (and (file-directory-p tramp-rpc-dir)
           (> (length (directory-files tramp-rpc-dir)) 2)) ; more than . and ..
      (message "emacs-tramp-rpc already exists, skipping clone.")
    (shell-command "cd ~/lang/elisp && git clone https://github.com/ArthurHeymans/emacs-tramp-rpc.git")))

;; Build tramp-rpc Rust server (cargo artifacts land in the workspace-root
;; target/, not server/target/).  Skip when the binary is already built.
(let ((binary (expand-file-name "~/lang/elisp/emacs-tramp-rpc/target/release/tramp-rpc-server")))
  (if (file-exists-p binary)
      (message "tramp-rpc-server already built, skipping cargo build.")
    (unless (executable-find "cargo")
      (message "Installing Rust via rustup...")
      (shell-command "curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y"))
    (setup--call ". \"$HOME/.cargo/env\" 2>/dev/null; cd ~/lang/elisp/emacs-tramp-rpc/server && cargo build --release")
    (if (file-exists-p binary)
        (message "Built %s" binary)
      (message "WARNING: tramp-rpc-server binary missing after build. Retry manually: cd ~/lang/elisp/emacs-tramp-rpc/server && cargo build --release"))))

;; Clone emacs-tramp-tunnel (tramp-proxy)
(let ((tunnel-dir (expand-file-name "~/lang/elisp/emacs-tramp-tunnel")))
  (if (and (file-directory-p tunnel-dir)
           (> (length (directory-files tunnel-dir)) 2))
      (message "emacs-tramp-tunnel already exists, skipping clone.")
    (shell-command "cd ~/lang/elisp && git clone https://gitee.com/overshiki/emacs-tramp-tunnel.git")))

;; Clone EAF (apps and dependencies are installed below).
(let ((eaf-dir (expand-file-name "~/.emacs.d/site-lisp/emacs-application-framework")))
  (if (file-directory-p eaf-dir)
      (message "EAF already exists, skipping clone.")
    (message "Cloning EAF...")
    (make-directory (expand-file-name "~/.emacs.d/site-lisp") t)
    (shell-command "git clone --depth=1 -b master https://github.com/emacs-eaf/emacs-application-framework.git ~/.emacs.d/site-lisp/emacs-application-framework")
    (unless (file-directory-p eaf-dir)
      (message "WARNING: EAF clone failed."))))

;; Install EAF apps + Python/Qt dependencies via install-eaf.py.  Asks for
;; your sudo password (Qt system packages).  pip goes through the USTC mirror
;; first (install-eaf.py's internal pip calls honor PIP_INDEX_URL); if that
;; fails, retry with the default PyPI index.
(let* ((eaf-dir (expand-file-name "~/.emacs.d/site-lisp/emacs-application-framework"))
       (apps-installed (file-exists-p
                        (expand-file-name "app/eaf-browser/eaf-browser.el" eaf-dir)))
       (args "--install-core-deps -i browser pdf-viewer markdown-previewer pyqterminal"))
  (cond
   ((not (file-directory-p eaf-dir))
    (message "WARNING: EAF not cloned, skipping app installation."))
   (apps-installed
    (message "EAF apps already installed, skipping install-eaf.py."))
   ((not (executable-find "pip"))
    (message "WARNING: pip not found. Run 'sudo apt install python3-pip', then re-run setup.el."))
   (t
    (message "Running install-eaf.py %s ..." args)
    (unless (eq 0 (setup--call
                   (format "cd %s && PIP_INDEX_URL=https://mirrors.ustc.edu.cn/pypi/simple ./install-eaf.py %s"
                           (shell-quote-argument eaf-dir) args)))
      (message "USTC mirror install failed, retrying with default PyPI index...")
      (unless (eq 0 (setup--call
                     (format "cd %s && ./install-eaf.py %s" (shell-quote-argument eaf-dir) args)))
        (message "WARNING: install-eaf.py failed. Re-run it manually: cd %s && ./install-eaf.py %s"
                 eaf-dir args))))))

;; Python packages for eaf-markdown-previewer and grip-mode (mirror first).
(when (executable-find "pip")
  (unless (eq 0 (setup--call "pip install --user --break-system-packages -i https://mirrors.ustc.edu.cn/pypi/simple markdown grip"))
    (unless (eq 0 (setup--call "pip install --user --break-system-packages markdown grip"))
      (message "WARNING: could not install python packages: markdown grip"))))

;; Python LSP servers for lsp-mode: python-lsp-server (pylsp, primary) and
;; ruff (lint/format add-on).  Installed with --user so the binaries land in
;; ~/.local/bin, which my/load-exec-paths picks up for GUI Emacs as well.
(if (and (executable-find "pylsp") (executable-find "ruff"))
    (message "Python LSP servers (pylsp, ruff) already installed, skipping.")
  (if (not (executable-find "pip"))
      (message "WARNING: pip not found; skipping python-lsp-server and ruff.")
    (setup--exec-paths-add (expand-file-name "~/.local/bin"))
    (unless (eq 0 (setup--call "pip install --user --break-system-packages -i https://mirrors.ustc.edu.cn/pypi/simple python-lsp-server ruff"))
      (unless (eq 0 (setup--call "pip install --user --break-system-packages python-lsp-server ruff"))
        (message "WARNING: could not install python packages: python-lsp-server ruff")))))

;; Install fonts (Iosevka + Symbols Nerd Font for doom-modeline icons).
;; Downloads are cached in download/ and shared with download.el.
(message "Installing fonts...")
(load (expand-file-name "install-fonts.el" default-directory))

;; Refresh the offline installation cache (download/)
(message "Refreshing offline download cache...")
(load (expand-file-name "download.el" default-directory))

;; Tree-sitter grammars, pinned to ABI 14 for Emacs 30 (see the script's
;; header).  install-treesit-grammars.sh re-clones and recompiles whatever it
;; is given, so only pass languages whose .so is missing.
(message "Checking tree-sitter grammars...")
(if (not (fboundp 'treesit-language-available-p))
    (message "Emacs lacks tree-sitter support, skipping grammar install. Rebuild with --with-tree-sitter.")
  (let* (;; keep in sync with the default set in install-treesit-grammars.sh
         (default-langs '("python" "go" "rust" "c" "cpp" "bash" "json" "yaml" "toml"))
         (grammar-dir (expand-file-name "~/.emacs.d/tree-sitter"))
         (missing (seq-remove (lambda (lang)
                                (file-exists-p
                                 (expand-file-name (format "libtree-sitter-%s.so" lang) grammar-dir)))
                              default-langs)))
    (if (null missing)
        (message "All tree-sitter grammars present, skipping.")
      (message "Installing tree-sitter grammars: %s (clones from GitHub, may take a while)..."
               (string-join missing " "))
      (unless (eq 0 (setup--call
                     (format "bash %s %s"
                             (shell-quote-argument
                              (expand-file-name "install-treesit-grammars.sh" default-directory))
                             (string-join missing " "))))
        (message "WARNING: some tree-sitter grammars failed. Retry manually: ./install-treesit-grammars.sh %s"
                 (string-join missing " "))))))

;; Check librime for emacs-rime
(message "Checking librime for rime input method...")
(unless (executable-find "gcc")
  (message "WARNING: gcc not found. rime module cannot be compiled."))
(unless (or (file-exists-p "/usr/include/rime_api.h")
            (file-exists-p "/usr/local/include/rime_api.h"))
  (message "WARNING: librime headers not found. Install librime-dev (Ubuntu) or librime-devel (Rocky) for rime IME."))

;; ~/.local/bin is where pip --user, dune install and manual installs land;
;; GUI Emacs starts with a minimal PATH, so list it in ~/.exec-paths.
(setup--exec-paths-add (expand-file-name "~/.local/bin"))

;; OCaml LSP server (ocamllsp) for tuareg + lsp-mode in .emacs.
;; Requires opam; without it there is no sane way to install the server, so
;; halt here with an actionable message.
(message "Setting up OCaml LSP server...")
(unless (executable-find "opam")
  (error "opam not found -- cannot install the OCaml LSP server. Install it with 'sudo apt install opam', run 'opam init' to create a switch, then re-run setup.el"))

;; Locate the current switch's bin dir (falls back to the default switch).
(let ((opam-bin (string-trim (shell-command-to-string "opam var bin 2>/dev/null"))))
  (when (string-empty-p opam-bin)
    (setq opam-bin (expand-file-name "~/.opam/default/bin")))

  ;; Make GUI Emacs find ocamllsp (my/load-exec-paths reads ~/.exec-paths).
  (setup--exec-paths-add opam-bin)

  ;; Detect the switch's OCaml version.  (`opam var bin' prints a path even
  ;; for nonexistent switches, so a missing ocamlc is the reliable "no usable
  ;; switch" signal.)
  (let ((ocaml-version
         (string-trim
          (shell-command-to-string
           (format "%s -version 2>/dev/null"
                   (shell-quote-argument (expand-file-name "ocamlc" opam-bin)))))))
    (when (string-empty-p ocaml-version)
      (error "opam is installed but the current switch has no OCaml compiler. Run 'opam init' and 'opam switch create default', then re-run setup.el"))

    ;; Install the server itself (skip when ocamllsp is already present).
    ;; NOTE: ocaml-lsp-server <= 1.26 (the series for OCaml < 5.5) calls
    ;; Stdune.Pid.of_int, which dune 3.25 renamed to of_int_exn -- on OCaml
    ;; < 5.5 constrain stdune below 3.25 or the build fails with
    ;; "Unbound value Pid.of_int".  OCaml >= 5.5 gets ocaml-lsp-server 1.28+,
    ;; which builds against current stdune, so no pin there.
    (let ((install-cmd (if (version< ocaml-version "5.5")
                           "opam install -y ocaml-lsp-server 'stdune<3.25'"
                         "opam install -y ocaml-lsp-server")))
      (if (or (executable-find "ocamllsp")
              (file-executable-p (expand-file-name "ocamllsp" opam-bin)))
          (message "ocamllsp already installed, skipping opam install.")
        (message "Installing ocaml-lsp-server for OCaml %s (this compiles, may take a few minutes)..." ocaml-version)
        (unless (eq 0 (setup--call install-cmd))
          (message "WARNING: opam install failed. Retry manually: %s" install-cmd))))))

(message "Setup complete.")
