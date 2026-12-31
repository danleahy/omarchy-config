;;; init.el --- Personal Emacs Configuration (Omarchy 4.6 Compatible) -*- lexical-binding: t; -*-

;;; ============================================================================
;;; 1. CORE STARTUP, PATHS & CUSTOM FILE
;;; ============================================================================

;; Disable splash screen (Hyprland handles window tiling automatically)
(setq inhibit-splash-screen t)

;; Keep Custom auto-generated clutter out of init.el (create dynamically if missing)
(setq custom-file (expand-file-name "custom.el" user-emacs-directory))
(unless (file-exists-p custom-file)
  (make-directory (file-name-directory custom-file) t)
  (with-temp-file custom-file
    (insert ";;; custom.el --- Emacs Custom auto-generated settings -*- lexical-binding: t; -*-\n")))
(load custom-file)

;; Local paths (anchored to ~/.config/emacs/)
;; (add-to-list 'custom-theme-load-path (expand-file-name "themes/" user-emacs-directory))
;; (let ((local-lisp (expand-file-name "~/lisp/library")))
;;   (when (file-directory-p local-lisp)
;;     (add-to-list 'load-path local-lisp)))

;; Optional SDKMAN Java environment (only applied if installed; otherwise Mise/PATH is used)
(let ((sdkman-java-home (expand-file-name "~/.sdkman/candidates/java/current")))
  (when (file-directory-p sdkman-java-home)
    (let ((sdkman-java-bin (expand-file-name "bin" sdkman-java-home)))
      (add-to-list 'exec-path sdkman-java-bin)
      (setenv "PATH" (concat sdkman-java-bin ":" (getenv "PATH")))
      (setenv "JAVA_HOME" sdkman-java-home))))

;;; ============================================================================
;;; 2. PACKAGE MANAGEMENT
;;; ============================================================================

(require 'package)
(setq package-archives
      '(("gnu"    . "https://elpa.gnu.org/packages/")
        ("nongnu" . "https://elpa.nongnu.org/nongnu/")
        ("melpa"  . "https://melpa.org/packages/")))

(setq package-install-upgrade-built-in t)
(package-initialize)

(unless package-archive-contents
  (package-refresh-contents))

(eval-when-compile
  (require 'use-package))
(require 'use-package)

;; Inherit shell PATH (including Mise shims) in Wayland / daemon frames
(use-package exec-path-from-shell
  :ensure t
  :when (or (memq window-system '(mac ns x pgtk)) (daemonp))
  :custom
  (exec-path-from-shell-arguments '("-l"))
  :config
  (exec-path-from-shell-initialize))

;;; ============================================================================
;;; 3. GENERAL EDITOR BEHAVIOR & BUILT-INS
;;; ============================================================================

;; History & state persistence
(recentf-mode 1)
(setq history-length 25)
(savehist-mode 1)
(save-place-mode 1)

;; Window & key repeat utilities (enables winner-undo for ediff)
(winner-mode 1)
(repeat-mode 1)

;; Auto-revert buffers when files change on disk
(global-auto-revert-mode 1)
(setq global-auto-revert-non-file-buffers t)

;; Visual & editing defaults
(global-font-lock-mode 1)
(setq display-line-numbers-type 'visual)
(global-display-line-numbers-mode 1)
(setq sentence-end-double-space nil)

(require 'paren)
(setq show-paren-style 'parenthesis)
(show-paren-mode 1)

(dolist (hook '(dired-mode-hook package-menu-mode-hook buffer-menu-mode-hook))
  (add-hook hook #'hl-line-mode))

;; Fix font-lock in emacsclient frames
(add-hook 'server-after-make-frame-hook
          (lambda ()
            (dolist (buf (buffer-list))
              (with-current-buffer buf
                (font-lock-flush)))))

(require 'generic-x)

;;; ============================================================================
;;; 4. THEME, FONTS & DASHBOARD (OMARCHY SYNC)
;;; ============================================================================

;; Load Omarchy's live theme and font synchronization layer once (after theme
;; paths are registered) and refresh font-lock in open buffers on theme reload.
(let ((omarchy-init (expand-file-name "omarchy.el" user-emacs-directory)))
  (when (file-exists-p omarchy-init)
    (load omarchy-init)
    (advice-add 'omarchy-apply-theme :after
                (lambda (&rest _)
                  (dolist (buf (buffer-list))
                    (with-current-buffer buf
                      (when (bound-and-true-p font-lock-mode)
                        (font-lock-flush)
                        (font-lock-ensure))))))))

;; Structural/weight inheritance only so Omarchy controls all colors and font families
(custom-set-faces
 '(org-block ((t (:inherit fixed-pitch))))
 '(org-code ((t (:inherit fixed-pitch))))
 '(org-document-title ((t (:inherit variable-pitch :height 1.0 :weight ultra-bold))))
 '(org-level-1 ((t (:inherit variable-pitch :height 1.0 :weight extra-bold))))
 '(org-level-2 ((t (:inherit variable-pitch :height 1.0 :weight bold))))
 '(org-level-3 ((t (:inherit variable-pitch :height 1.0 :weight semi-bold))))
 '(org-level-4 ((t (:inherit variable-pitch :height 1.0 :weight normal))))
 '(org-link ((t (:inherit variable-pitch :underline t))))
 '(org-table ((t (:inherit fixed-pitch))))
 '(org-tag ((t (:inherit fixed-pitch :weight bold)))))

(use-package dashboard
  :ensure t
  :config
  (dashboard-setup-startup-hook)
  (setq dashboard-startup-banner 'logo
        dashboard-banner-logo-title "Welcome back to your workspace Daniel!"
        dashboard-footer-messages '("The only limit is your imagination." "Happy hacking!")
        dashboard-items '((recents   . 10)
                          (projects  . 10)
                          (bookmarks . 10)
                          (agenda    . 10))
        dashboard-set-heading-icons t
        dashboard-set-file-icons t
        dashboard-set-navigator t))

;;; ============================================================================
;;; 5. WORKSPACES: PERSPECTIVE, PROJECTILE & IBUFFER
;;; ============================================================================

(use-package perspective
  :ensure t
  :bind (("C-x C-b" . persp-ibuffer)
         ("C-x k"   . persp-kill-buffer*))
  :custom
  (persp-mode-prefix-key (kbd "C-c M-p"))
  (persp-state-default-file (expand-file-name "persp-state" user-emacs-directory))
  (persp-sort 'access)
  :init
  (persp-mode)
  :config
  ;; Prevent persp-state-load from wiping out Projectile's known projects list
  (add-hook 'persp-state-before-load-functions
            (lambda (&rest _)
              (when (bound-and-true-p projectile-mode)
                (projectile-save-known-projects))))
  (add-hook 'persp-state-after-load-functions
            (lambda (&rest _)
              (when (bound-and-true-p projectile-mode)
                (projectile-load-known-projects))))
  ;; Keep the previous state as persp-state.bak before each save
  (advice-add 'persp-state-save :before
              (lambda (&optional file &rest _)
                (let ((f (or file persp-state-default-file)))
                  (when (file-exists-p f)
                    (copy-file f (concat f ".bak") t)))))
  ;; One "primary" frame owns the saved perspective state under `emacs --daemon'
  (defun my/persp-real-frame-p (frame)
    "Non-nil if FRAME is a live perspective frame, not the daemon's hidden one."
    (and (frame-live-p frame)
         (frame-parameter frame 'persp--hash)
         (not (equal (terminal-name (frame-terminal frame)) "initial_terminal"))))
  (defun my/persp-primary-frame ()
    "Return the live frame that owns the saved perspective state, if any."
    (seq-find (lambda (f) (and (my/persp-real-frame-p f)
                               (frame-parameter f 'my/persp-primary)))
              (frame-list)))
  (defun my/persp-save-frame (&optional frame)
    "Save FRAME's perspectives if it is the primary frame (default: selected)."
    (let ((frame (or frame (selected-frame))))
      (when (and (my/persp-real-frame-p frame)
                 (frame-parameter frame 'my/persp-primary))
        (with-selected-frame frame
          (cl-letf (((symbol-function 'frame-list)
                     (lambda (&rest _) (list frame))))
            (persp-state-save))))))
  (defun my/persp-save-on-exit ()
    (when-let* ((frame (my/persp-primary-frame)))
      (my/persp-save-frame frame)))
  (defun my/persp-restore (&optional frame)
    "Make FRAME the primary frame and load saved perspectives, if no primary exists."
    (let ((frame (or frame (selected-frame))))
      (when (and (my/persp-real-frame-p frame)
                 (not (my/persp-primary-frame)))
        (set-frame-parameter frame 'my/persp-primary t)
        (when (file-exists-p persp-state-default-file)
          (condition-case err
              (with-selected-frame frame
                (persp-state-load persp-state-default-file))
            (error (message "Perspective restore failed: %S" err)))))))
  ;; Depth -90: run before `server-handle-delete-frame', which kills the frame
  (add-hook 'delete-frame-functions #'my/persp-save-frame -90)
  (add-hook 'kill-emacs-hook #'my/persp-save-on-exit)
  (if (daemonp)
      (add-hook 'server-after-make-frame-hook #'my/persp-restore)
    (add-hook 'emacs-startup-hook #'my/persp-restore)))

(use-package projectile
  :ensure t
  :bind-keymap ("C-c p" . projectile-command-map)
  :custom
  (projectile-project-search-path '(("~/Projects" . 2)))
  :config
  (projectile-mode 1)
  (when (null projectile-known-projects)
    (projectile-discover-projects-in-search-path)))

(use-package persp-projectile
  :ensure t
  :after (perspective projectile)
  :bind (:map projectile-mode-map
              ("C-c p p" . projectile-persp-switch-project)))

(use-package ibuffer
  :ensure nil
  :config
  (setq ibuffer-saved-filter-groups
        '(("default"
           ("Java"    (or (derived-mode . java-mode)
                          (derived-mode . java-ts-mode)))
           ("Shell"   (or (derived-mode . sh-mode)
                          (derived-mode . bash-ts-mode)
                          (derived-mode . shell-mode)
                          (derived-mode . eshell-mode)
                          (derived-mode . term-mode)
                          (derived-mode . vterm-mode)))
           ("Project" (or (filename . "/Projects/")
                          (filename . "/src/")
                          (filename . "/projects/")
                          (filename . "/proj/")))
           ("Org"     (mode . org-mode))
           ("Web"     (or (derived-mode . web-mode)
                          (derived-mode . html-mode)
                          (derived-mode . css-mode)
                          (derived-mode . js-mode)
                          (derived-mode . js-ts-mode)
                          (derived-mode . typescript-ts-mode)
                          (derived-mode . tsx-ts-mode)))
           ("Code"    (derived-mode . prog-mode))
           ("Docs"    (or (derived-mode . text-mode)
                          (derived-mode . markdown-mode)))
           ("Magit"   (name . "^\\*magit"))
           ("Dired"   (mode . dired-mode))
           ("Emacs"   (name . "^\\*.*\\*$")))))
  (setq ibuffer-show-empty-filter-groups nil)
  (add-hook 'ibuffer-mode-hook
            (lambda ()
              (ibuffer-switch-to-saved-filter-groups "default"))))

;;; ============================================================================
;;; 6. COMPLETION & NAVIGATION (VERTICO, CONSULT, EMBARK)
;;; ============================================================================

(use-package vertico
  :ensure t
  :init
  (vertico-mode 1))

(use-package marginalia
  :ensure t
  :init
  (marginalia-mode 1))

(use-package orderless
  :ensure t
  :custom
  (completion-styles '(orderless basic))
  (completion-category-defaults nil)
  (completion-category-overrides '((file (styles basic partial-completion)))))

(use-package consult
  :ensure t
  :after perspective
  :bind (("C-s"   . consult-line)
         ("C-x b" . consult-buffer)
         ("M-y"   . consult-yank-pop))
  :config
  ;; Scope C-x b to the active perspective (press "B SPC" to view all buffers)
  ;; Handle both Consult >= 2.0 (`consult-source-buffer') and older (`consult--source-buffer')
  (let ((buf-source (if (boundp 'consult-source-buffer)
                        'consult-source-buffer
                      'consult--source-buffer)))
    (eval `(consult-customize ,buf-source :hidden t :default nil)))
  (add-to-list 'consult-buffer-sources persp-consult-source))

(use-package embark
  :ensure t
  :bind (("C-." . embark-act)
         ("M-." . embark-dwim)))

(use-package embark-consult
  :ensure t
  :after (embark consult)
  :hook
  (embark-collect-mode . consult-preview-at-point-mode))

(use-package which-key
  :ensure t
  :config
  (which-key-mode 1))

;;; ============================================================================
;;; 7. FILE MANAGEMENT (DIRED)
;;; ============================================================================

(setq dired-listing-switches "-alh")
(put 'dired-find-alternate-file 'disabled nil)

(use-package all-the-icons-dired
  :ensure t
  :hook (dired-mode . all-the-icons-dired-mode))

(use-package dired-narrow
  :ensure t
  :bind (:map dired-mode-map
              ("/"       . dired-narrow)
              ("C-c f n" . dired-narrow-regexp)
              ("C-c f f" . dired-narrow-fuzzy)))

(use-package dired-filter
  :ensure t
  :hook (dired-mode . dired-filter-mode)
  :config
  (with-eval-after-load 'dired-filter
    (define-key dired-mode-map (kbd "C-c f m") dired-filter-map)))

;;; ============================================================================
;;; 8. EDITING, SEARCH & TOOLS
;;; ============================================================================

(use-package magit
  :ensure t
  :bind ("C-x g" . magit-status))

(use-package drag-stuff
  :ensure t
  :init
  (drag-stuff-global-mode 1)
  (drag-stuff-define-keys))

(use-package multiple-cursors
  :ensure t
  :bind (("C-S-c C-S-c" . mc/edit-lines)
         ("C->"         . mc/mark-next-like-this)
         ("C-<"         . mc/mark-previous-like-this)
         ("C-c C-<"     . mc/mark-all-like-this)))

(use-package expand-region
  :ensure t
  :bind ("C-=" . er/expand-region))

(use-package yasnippet
  :ensure t
  :defer 2
  :config
  (yas-global-mode 1))

(use-package ag
  :ensure t
  :defer t)

(use-package rg
  :ensure t
  :defer t
  :config
  (rg-enable-default-bindings))

(use-package docker
  :ensure t
  :bind ("C-c d" . docker))

(use-package ediff
  :ensure nil
  :custom
  (ediff-window-setup-function 'ediff-setup-windows-plain)
  (ediff-split-window-function 'split-window-horizontally)
  (ediff-merge-split-window-function 'split-window-horizontally)
  (ediff-diff-options "-w")
  (ediff-ignore-similar-regions t)
  (ediff-auto-refine 'on)
  (ediff-no-completion-with-help-echo t)
  :config
  (add-hook 'ediff-after-quit-hook-internal #'winner-undo)
  (setq ediff-backup-extension ".ediff-bak"))

(use-package blamer
  :ensure t
  :bind (("s-i"   . blamer-show-commit-info)
         ("C-c i" . blamer-show-posframe-commit-info))
  :hook ((java-mode java-ts-mode) . blamer-mode)
  :custom
  (blamer-idle-time 0.3)
  (blamer-min-offset 40)
  (blamer-type 'both)
  :custom-face
  (blamer-face ((t :inherit font-lock-comment-face :background nil :height 0.9 :italic t))))

;;; ============================================================================
;;; 9. ORG-MODE & ENCRYPTION
;;; ============================================================================

(global-set-key (kbd "C-c l") #'org-store-link)
;; Bind C-c a to open the Org Agenda dispatcher
(global-set-key (kbd "C-c a") #'org-agenda)
(global-set-key (kbd "C-c c") #'org-capture)

;; Tell Org Agenda which files to scan
(setq org-agenda-files (list "~/org/inbox.org"
			     "~/org/work.org"
                             "~/org/home.org"))

;; Create the agenda files (and parent directories) if they don't exist
(dolist (file org-agenda-files)
  (unless (file-exists-p file)
    (make-empty-file file t)))


;; Optional: add a CLOSED timestamp when you finish a task
(setq org-log-done t)

;; (let ((todo-file (expand-file-name "~/todos/1.org")))
;;   (when (file-exists-p todo-file)
;;     (setq org-agenda-files (list todo-file))))

(setq org-babel-python-command "python3")

(with-eval-after-load 'org
  (org-babel-do-load-languages
   'org-babel-load-languages
   '((java . t)
     (python . t)
     (shell . t)))

  (require 'epa-file)
  (epa-file-enable)
  (require 'org-crypt)
  (org-crypt-use-before-save-magic)
  (setq org-crypt-key nil)

  (defun my/org-buffer-has-crypt-entries-p ()
    "Return non-nil if current org buffer has entries tagged with `org-crypt-tag-matcher'."
    (org-map-entries (lambda () t) org-crypt-tag-matcher 'file))

  (add-hook 'org-mode-hook
            (lambda ()
              (when (my/org-buffer-has-crypt-entries-p)
                (auto-save-mode -1))))

  (advice-add 'org-decrypt-entry :after
              (lambda (&rest _)
                (auto-save-mode -1))))

(use-package org-modern
  :ensure t
  :hook (org-mode . org-modern-mode))

;;; ============================================================================
;;; 10. LANGUAGES & TREE-SITTER
;;; ============================================================================

(setq treesit-language-source-alist
      '((bash       "https://github.com/tree-sitter/tree-sitter-bash" "v0.23.3")
        (c          "https://github.com/tree-sitter/tree-sitter-c")
        (cpp        "https://github.com/tree-sitter/tree-sitter-cpp")
        (css        "https://github.com/tree-sitter/tree-sitter-css")
        (go         "https://github.com/tree-sitter/tree-sitter-go")
        (html       "https://github.com/tree-sitter/tree-sitter-html")
        (java       "https://github.com/tree-sitter/tree-sitter-java")
        (javascript "https://github.com/tree-sitter/tree-sitter-javascript" "master" "src")
        (json       "https://github.com/tree-sitter/tree-sitter-json")
        (python     "https://github.com/tree-sitter/tree-sitter-python")
        (rust       "https://github.com/tree-sitter/tree-sitter-rust")
        (toml       "https://github.com/tree-sitter/tree-sitter-toml")
        (tsx        "https://github.com/tree-sitter/tree-sitter-typescript" "master" "tsx/src")
        (typescript "https://github.com/tree-sitter/tree-sitter-typescript" "master" "typescript/src")
        (yaml       "https://github.com/ikatyang/tree-sitter-yaml")))

(add-to-list 'major-mode-remap-alist '(java-mode . java-ts-mode))

(use-package web-mode
  :ensure t
  :mode ("\\.phtml\\'"
         "\\.tpl\\.php\\'"
         "\\.[agj]sp\\'"
         "\\.as[cp]x\\'"
         "\\.erb\\'"
         "\\.mustache\\'"
         "\\.djhtml\\'"
         "\\.html?\\'"))

(use-package json-ts-mode
  :ensure nil
  :mode "\\.json\\'"
  :hook ((json-ts-mode . hs-minor-mode)
         (json-ts-mode . (lambda ()
                           (setq-local tab-width 2)
                           (setq-local json-ts-mode-indent-offset 2))))
  :custom
  (treesit-font-lock-level 4))

;; Java: tree-sitter + Google Java Style continuation indentation
(defvar my/java-continuation-offset 4
  "Continuation indent for Java (Google Java Style: +4).")

(defconst my/java-continuation-parents
  '("local_variable_declaration" "expression_statement" "field_declaration"
    "return_statement" "variable_declarator" "assignment_expression"
    "method_invocation" "ternary_expression" "argument_list"
    "annotation_argument_list" "formal_parameters" "type_arguments"
    "binary_expression")
  "Parent nodes whose wrapped children are continuation lines.")

(defun my/java-google-indent-rules (rules)
  "Return RULES with continuation lines indented by `my/java-continuation-offset'."
  (mapcar
   (lambda (lang-rules)
     (cons (car lang-rules)
           (mapcar (lambda (rule)
                     (pcase rule
                       (`((parent-is ,p) ,_anchor ,_offset)
                        (if (member p my/java-continuation-parents)
                            `((parent-is ,p) parent-bol my/java-continuation-offset)
                          rule))
                       (_ rule)))
                   (cdr lang-rules))))
   rules))

(use-package java-ts-mode
  :ensure nil
  :custom
  (java-ts-mode-indent-offset 2)
  :hook (java-ts-mode . (lambda ()
                          (setq-local indent-tabs-mode nil)
                          (setq-local fill-column 100)
                          (hs-minor-mode 1)))
  :config
  (setq java-ts-mode--indent-rules
        (my/java-google-indent-rules java-ts-mode--indent-rules)))

;;; ============================================================================
;;; 11. CUSTOM HELPER FUNCTIONS & WORLD CLOCK
;;; ============================================================================

(defun my/convert-log-to-pretty-json (start end)
  "Convert an unquoted key=value log string region to valid JSON and pretty-print it."
  (interactive "r")
  (let ((input-str (buffer-substring-no-properties start end))
        (kv-pairs '())
        json-output)
    (save-excursion
      (setq input-str (replace-regexp-in-string "[\n\r\t]+" " " input-str))
      (setq input-str (replace-regexp-in-string "^ *{\\|} *$" "" input-str))
      (setq input-str (string-trim input-str))

      (let ((pos 0)
            (len (length input-str))
            next-key next-val-start)
        (while (and (< pos len)
                    (string-match "\\([a-zA-Z0-9_]+\\)=" input-str pos))
          (setq next-key (match-string 1 input-str))
          (setq next-val-start (match-end 0))
          (let ((next-key-pos (string-match ", *[a-zA-Z0-9_]+=" input-str next-val-start)))
            (if next-key-pos
                (progn
                  (push (cons next-key (string-trim (substring input-str next-val-start next-key-pos))) kv-pairs)
                  (setq pos next-key-pos))
              (push (cons next-key (string-trim (substring input-str next-val-start))) kv-pairs)
              (setq pos len)))))

      (setq kv-pairs (reverse kv-pairs))
      (setq json-output
            (concat "{\n"
                    (mapconcat
                     (lambda (pair)
                       (let ((clean-val (replace-regexp-in-string "\"" "\\\\\"" (cdr pair))))
                         (format "  \"%s\": \"%s\"" (car pair) clean-val)))
                     kv-pairs ",\n")
                    "\n}"))

      (delete-region start end)
      (goto-char start)
      (insert json-output)
      (json-pretty-print start (point)))))

;; World clock with offset relative to Europe/Dublin
(setq world-clock-list
      '(("America/Los_Angeles" "Seattle")
        ("America/New_York"    "New York")
        ("Europe/London"       "London")
        ("Europe/Dublin"       "Dublin")
        ("Asia/Tokyo"          "Tokyo")
        ("Australia/Sydney"    "Sydney")
        ("Pacific/Auckland"    "Wellington")
        ("Etc/UTC"             "UTC")))

(defun my/world-clock-append-dublin-offset (&rest _)
  "Append the current hour offset relative to Europe/Dublin in `*World Clock*'."
  (when-let* ((buf (get-buffer world-clock-buffer-name)))
    (with-current-buffer buf
      (let* ((inhibit-read-only t)
             (now (current-time))
             (dublin-offset (car (current-time-zone now "Europe/Dublin"))))
        (save-excursion
          (goto-char (point-min))
          (dolist (entry world-clock-list)
            (let* ((zone (car entry))
                   (zone-offset (car (current-time-zone now zone)))
                   (diff-hours (/ (- zone-offset dublin-offset) 3600.0))
                   (label (cond
                           ((= diff-hours 0) "(Dublin time)")
                           ((= (floor diff-hours) diff-hours)
                            (format "(%+d hrs)" (truncate diff-hours)))
                           (t
                            (format "(%+.1f hrs)" diff-hours)))))
              (when (not (eobp))
                (end-of-line)
                (insert "  " label)
                (forward-line 1)))))))))

(advice-add 'world-clock-display :after #'my/world-clock-append-dublin-offset)

;; Delete temporary VC revision file when killing its buffer
(defun my/delete-vc-revision-file-on-kill ()
  "Delete the backing file when killing a VC revision buffer (e.g., from C-x v ~)."
  (when (and buffer-file-name
             (string-match-p "\\.~[^/]+~\\'" buffer-file-name)
             (file-exists-p buffer-file-name))
    (delete-file buffer-file-name)))

(add-hook 'kill-buffer-hook #'my/delete-vc-revision-file-on-kill)

;;; init.el ends here
