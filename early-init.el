;;; early-init.el --- Early initialization: X11 env vars for EAF -*- lexical-binding: t; -*-

;; EAF (Emacs Application Framework) embeds Qt widgets in Emacs through
;; X11 reparenting.  Under a Wayland session this requires:
;;   - Emacs itself to run through XWayland      (GDK_BACKEND=x11)
;;   - EAF's Qt child processes to use X11/xcb   (QT_QPA_PLATFORM=xcb)
;;
;; These variables must be set BEFORE GTK opens the display (Emacs would
;; otherwise connect as a Wayland client) and before EAF spawns its
;; Python/Qt process.  `early-init.el' is loaded before both, so setting
;; them here -- instead of a shell alias in ~/.bashrc -- makes every
;; launch path inherit them: terminals, desktop keyboard shortcuts,
;; .desktop files, emacsclient, xdg-open.  Harmless on pure X11 sessions
;; and in TTY Emacs (nothing reads them without a display/EAF).

(setenv "GDK_BACKEND" "x11")
(setenv "QT_QPA_PLATFORM" "xcb")

;; EAF apps such as markdown-previewer shell out to `node'.  Desktop
;; launches (keyboard shortcuts, .desktop files) get a minimal session
;; PATH without nvm, so `node' falls back to the ancient system
;; /usr/bin/node (v12) and the previewer renders a blank page.  Prepend
;; the newest nvm-installed node to PATH so every launch path behaves
;; like a terminal launch.  (Same setenv-PATH + exec-path pattern as
;; the julia/opam blocks in .emacs.)

(let* ((nvm-dir (expand-file-name "~/.nvm/versions/node"))
       (versions (when (file-directory-p nvm-dir)
                   (directory-files nvm-dir nil "^v[0-9]")))
       (latest (car (last (sort versions #'version<))))
       (node-bin (and latest (expand-file-name "bin" (expand-file-name latest nvm-dir)))))
  (when (and node-bin (file-executable-p (expand-file-name "node" node-bin)))
    (unless (string-match-p (regexp-quote node-bin) (or (getenv "PATH") ""))
      (setenv "PATH" (concat node-bin ":" (getenv "PATH"))))
    (add-to-list 'exec-path node-bin)))

;;; early-init.el ends here
