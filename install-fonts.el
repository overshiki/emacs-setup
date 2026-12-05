#!/usr/bin/env emacs --script
;;; install-fonts.el --- Install Nerd Font fonts -*- lexical-binding: t -*-

(require 'url)

(defvar install-fonts--urls
  '(;; Iosevka no longer needed; kept for reference.
    ;; "https://github.com/be5invis/Iosevka/releases/download/v33.3.6/PkgTTC-SGr-Iosevka-33.3.6.zip"
    ;; "https://github.com/be5invis/Iosevka/releases/download/v33.3.6/PkgTTC-SGr-IosevkaTerm-33.3.6.zip"
    ;; Symbols Nerd Font: icon glyphs used by doom-modeline via nerd-icons
    "https://github.com/ryanoasis/nerd-fonts/releases/download/v3.4.0/NerdFontsSymbolsOnly.zip")
  "Font zip archives to download and install.")

;; Downloads are cached in download/ so download.el (offline bundle) and
;; install-offline.el reuse them instead of downloading twice.
(defvar install-fonts--cache-dir (expand-file-name "download")
  "Directory holding downloaded font archives.")

(defvar install-fonts--font-dir (expand-file-name "~/.local/share/fonts")
  "Directory where font files are installed.")

(defun install-fonts--zip-ok-p (zip)
  "Non-nil if ZIP exists and passes an integrity test."
  (and (file-exists-p zip)
       (eq 0 (call-process "unzip" nil nil nil "-t" zip))))

(make-directory install-fonts--cache-dir t)
(make-directory install-fonts--font-dir t)

(dolist (url install-fonts--urls)
  (let ((zip (expand-file-name (file-name-nondirectory url) install-fonts--cache-dir)))
    ;; A corrupt cached zip (e.g. from an interrupted download) must not be
    ;; kept forever by the skip check below.
    (when (and (file-exists-p zip) (not (install-fonts--zip-ok-p zip)))
      (message "Cached %s failed integrity test, deleting..." (file-name-nondirectory zip))
      (delete-file zip))
    (unless (file-exists-p zip)
      (message "Downloading %s..." (file-name-nondirectory zip))
      (condition-case err
          (url-copy-file url zip)
        (error (message "WARNING: download of %s failed: %s"
                        (file-name-nondirectory zip) (error-message-string err)))))
    (cond
     ((not (install-fonts--zip-ok-p zip))
      (message "WARNING: %s is not a valid zip; font NOT installed." zip))
     ((not (eq 0 (call-process "unzip" nil nil nil "-o" zip "-d" install-fonts--cache-dir)))
      (message "WARNING: failed to extract %s" (file-name-nondirectory zip)))
     (t
      (message "Extracted %s." (file-name-nondirectory zip))))))

(let ((installed 0))
  (dolist (pattern '("\\.ttc$" "\\.ttf$"))
    (dolist (font (directory-files install-fonts--cache-dir t pattern))
      (message "Installing %s..." (file-name-nondirectory font))
      (copy-file font (expand-file-name (file-name-nondirectory font)
                                        install-fonts--font-dir)
                 t)
      (setq installed (1+ installed))))
  (if (zerop installed)
      (message "WARNING: no font files found to install.")
    (message "Rebuilding font cache...")
    (call-process "fc-cache" nil nil nil "-fv")
    (message "%d font file(s) installed." installed)))
