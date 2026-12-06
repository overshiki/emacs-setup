(setq package-archives '(("gnu" . "https://mirrors.ustc.edu.cn/elpa/gnu/")
                         ("melpa" . "https://mirrors.ustc.edu.cn/elpa/melpa/")
                         ("nongnu" . "https://mirrors.ustc.edu.cn/elpa/nongnu/")))

(package-refresh-contents)

;; Dependencies of tramp-rpc (see its Package-Requires).  tramp-rpc itself is
;; loaded from a git checkout with :ensure nil, so package.el never resolves
;; them.  ELPA tramp >= 2.8.1.4 must shadow the built-in 2.7.x; the version
;; argument keeps `package-installed-p' from accepting the built-in copy.
(unless (package-installed-p 'msgpack)
  (package-install 'msgpack))
;; `package-install' refuses to touch built-in packages (it sees tramp 2.7.x
;; and stops) unless `package-install-upgrade-built-in' is non-nil.
;; `file-name-handler-alist' is bound to nil because tramp's own tarball
;; contains test/resources/foo.iso/, whose name triggers
;; `tramp-archive-autoload-file-name-handler' inside `package-untar-buffer'
;; and makes its sanity check fail ("Package does not untar cleanly").
(let ((package-install-upgrade-built-in t)
      (file-name-handler-alist nil))
  (unless (package-installed-p 'tramp '(2 8 1 4))
    (package-install 'tramp)))

;; Optional dired-sidebar integration: unfold directories in place
;; (click/TAB) instead of navigating into them.
(unless (package-installed-p 'dired-subtree)
  (package-install 'dired-subtree))

;; term-toggle 3.2.1 uses `(defvar-keymap term-toggle-prefix-map :prefix t ...)'.
;; Emacs 31 accepts `:prefix t', but 30.2 requires a symbol there and dies with
;; "setting-constant t" -- inside the generated autoloads, which aborts
;; package-initialize and with it the rest of .emacs.  Drop the unsupported
;; keyword from the checkout before installing.  Idempotent: a no-op once the
;; line is gone (patched checkout or fixed upstream).
(let ((file "deps/emacs-term-toggle/term-toggle.el"))
  (when (file-exists-p file)
    (with-temp-buffer
      (insert-file-contents file)
      (when (re-search-forward "^  :prefix t\n" nil t)
        (replace-match "")
        (write-region nil nil file)
        (message "Patched %s: removed Emacs-31-only `:prefix t'" file)))))

(package-install-file "deps/emacs-term-toggle/term-toggle.el")
