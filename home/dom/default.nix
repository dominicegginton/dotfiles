{ lib
, osConfig
, pkgs
, config
, tailnet
, ...
}:

let
  isDarwin = pkgs.stdenv.hostPlatform.isDarwin;
  isWsl = osConfig ? wsl && osConfig.wsl.enable;
in

{
  config = {
    # Home directory file symlinks and user environment settings
    home = {
      file = {
        ".face".source = builtins.fetchurl {
          url = "https://github.com/dominicegginton.png?size=512";
          sha256 = "928935a76075e02de6c078c36267c31c07f23992091eeaf02ad6e683ce8fc2a8";
        };
        ".config".source = ./sources/.config;
        ".config".recursive = true;
        ".arup.gitconfig".source = ./sources/.arup.gitconfig;
        ".editorconfig".source = ./sources/.editorconfig;
        ".gitconfig".source = ./sources/.gitconfig;
        ".gitignore".source = ./sources/.gitignore;
        ".ideavimrc".source = ./sources/.ideavimrc;
        ".local/share/code-server/User/settings.json" =
          lib.mkIf (osConfig ? services.code-server && osConfig.services.code-server.enable) {
            text = builtins.toJSON config.programs.vscode.profiles.default.userSettings;
          };
        # Custom tool configuration for TWM
        ".config/twm/twm.yaml".text = ''
          search_paths:
            - "~/.dotfiles"
            - "~/dev"
            - "~/playgrounds"
        '';
        ".config/rex/init.lua".text = ''
          -- tmux-inspired navigation and TWM-style project launcher
          rex.bind("ctrl+a>h", "focus left")
          rex.bind("ctrl+a>j", "focus down")
          rex.bind("ctrl+a>k", "focus up")
          rex.bind("ctrl+a>l", "focus right")

          rex.bind("ctrl+a>H", "resize left")
          rex.bind("ctrl+a>J", "resize down")
          rex.bind("ctrl+a>K", "resize up")
          rex.bind("ctrl+a>L", "resize right")

          rex.bind("ctrl+a>v", "split right")
          rex.bind("ctrl+a>s", "split below")

          rex.bind("ctrl+a>z", "zoom")
          rex.bind("ctrl+a>x", "block close")

          rex.bind("ctrl+a>n", "window next")
          rex.bind("ctrl+a>p", "window previous")
          rex.bind("ctrl+a>c", "window new")

          rex.action({
            name = "open_project",
            title = "Open Project",
            run = function(ctx, args)
              local home = "${config.home.homeDirectory}"
              local items = {
                { id = home .. "/.dotfiles", title = "dotfiles", subtitle = "~/.dotfiles", icon = "folder" },
              }
              local seen = { [home .. "/.dotfiles"] = true }

              for _, root in ipairs({ home .. "/dev", home .. "/playgrounds" }) do
                local result = rex.exec({ "find", root, "-mindepth", "2", "-maxdepth", "5", "-name", ".git", "-print" })
                if result and result.ok then
                  for gitdir in result.stdout:gmatch("[^\n]+") do
                    local dir = gitdir:gsub("/%.git$", "")
                    if not seen[dir] then
                      seen[dir] = true
                      local title = dir:match("([^/]+)$") or dir
                      local subtitle = dir:gsub("^" .. home, "~")
                      table.insert(items, {
                        id = dir,
                        title = title,
                        subtitle = subtitle,
                        icon = "branch",
                      })
                    end
                  end
                end
              end

              local dir = rex.ui.pick({
                title = "Open project",
                placeholder = "Filter projects",
                items = items,
              })

              if dir ~= nil then
                rex.session.new_window({
                  layout = rex.layout.block({
                    flavor = "com.superlogical.terminal.shell",
                    options = { cwd = dir },
                  }),
                })
              end
            end,
          })

          rex.bind("ctrl+a>f", "open_project")
          rex.bind("ctrl+a>e", "open_project")
        '';
        ".local/bin/tmux-git-status" = {
          executable = true;
          text = ''
            #!${pkgs.bash}/bin/bash
            dir=''${1:?"usage: tmux-git-status <directory>"}
            cd "$dir" 2>/dev/null || exit 0
            git rev-parse --is-inside-work-tree &>/dev/null || exit 0

            branch=$(git branch --show-current 2>/dev/null)
            if [[ -z "$branch" ]]; then
              branch=$(git rev-parse --abbrev-ref HEAD 2>/dev/null) || exit 0
              if [[ "$branch" == HEAD ]]; then
                branch=$(git rev-parse --short HEAD 2>/dev/null)
              fi
            fi

            marks=""
            git diff --no-ext-diff --quiet 2>/dev/null || marks+='*'
            git diff --no-ext-diff --cached --quiet 2>/dev/null || marks+='+'
            if [[ -n $(git ls-files --others --exclude-standard 2>/dev/null) ]]; then
              marks+='?'
            fi

            ab=""
            upstream_ref="@{upstream}"
            if upstream=$(git rev-parse --abbrev-ref "$upstream_ref" 2>/dev/null); then
              read -r ahead behind < <(
                git rev-list --left-right --count "HEAD...$upstream_ref" 2>/dev/null || echo "0 0"
              )
              (( ahead > 0 )) && ab+="↑$ahead"
              (( behind > 0 )) && ab+="↓$behind"
            fi

            printf ' %s%s%s ' "$branch" "$marks" "$ab"
          '';
        };
      };

      sessionVariables = {
        EDITOR = "nvim";
        VISUAL = "nvim";
      } // lib.optionalAttrs (!isDarwin) {
        SYSTEMD_EDITOR = "nvim";
        SSH_AUTH_SOCK = lib.mkDefault "/home/dom/.bitwarden-ssh-socket/ssh_auth_sock";
      };

      # Load JIRA API token from a local secrets file on WSL (within user home)
      # Create the file manually with: `echo "token" > ~/.secrets/jira-api-token`
      sessionVariablesExtra = lib.mkIf isWsl ''
        if [ -f "$HOME/.secrets/jira-api-token" ]; then
          export JIRA_API_TOKEN=$(cat "$HOME/.secrets/jira-api-token")
        fi
      '';

      packages =
        with pkgs;
        [
          bat
          eza
          gh-markdown-preview
          github-copilot-cli
          gh-stack
        ]
        ++ lib.optionals (!isDarwin) [
          gpg-import-bucket
          twm
          twx
        ]
        ++ (
          if isWsl then
            [ jira-cli-go ]
          else if isDarwin then
            [ ]
          else
            [
              youtube-tv
              # aseprite
              # krita
              rnote
              delfin
            ]
        );
    };

    # Program configurations
    programs = {
      # Tmux terminal multiplexer configuration
      tmux = {
        enable = true;
        shortcut = "a";
        keyMode = "vi";
        baseIndex = 1;
        newSession = true;
        escapeTime = 0;
        aggressiveResize = true;
        # Detailed tmux appearance and keybindings
        extraConfig = ''
          set -g status on
          set -g default-terminal "tmux-256color"
          set -ga terminal-overrides ",xterm-256color:Tc"
          set -g repeat-time 2000
          set -g mouse on
          set -g history-limit 50000
          set -g display-time 4000
          set -g status-interval 5
          set -g set-clipboard on
          set -g focus-events on
          set -g window-size latest
          set -g base-index 1
          set-window-option -g base-index 1
          set -g pane-base-index 1
          set-window-option -g pane-base-index 1
          setw -g monitor-activity on
          set -g visual-bell on
          set -g visual-activity on
          set -g status on
          set -g status-justify left
          set -g status-left-length 100
          set -g status-right-length 160
          set -g status-style fg=black,bg=blue
          set -g status-left " #S "
          set -g status-right "#(${config.home.homeDirectory}/.local/bin/tmux-git-status #{pane_current_path}) %d-%m %H:%M #h "
          set -g message-style fg=black,bg=red
          set -g message-command-style fg=black,bg=red
          set -g pane-border-style fg=black,bg=default
          set -g pane-active-border-style fg=blue,bg=default
          set -g window-status-style fg=default,bg=default
          set -g window-status-current-style fg=black,bg=brightwhite
          set -g window-status-activity-style fg=black,bg=yellow
          set -g window-status-separator ""
          set -g window-status-format " #I #W "
          set -g window-status-current-format " #I #W "
          set -g clock-mode-colour blue
          set -g mode-style fg=brightwhite,bg=red,bold

          # Vim-like pane navigation
          bind h select-pane -L
          bind j select-pane -D
          bind k select-pane -U
          bind l select-pane -R

          # Window navigation
          bind -r C-h select-window -t :-
          bind -r C-l select-window -t :+

          # Pane resizing
          bind -r H resize-pane -L 5
          bind -r J resize-pane -D 5
          bind -r K resize-pane -U 5
          bind -r L resize-pane -R 5

          # Window splitting
          bind % split-window -h -c "#{pane_current_path}"
          bind '"' split-window -v -c "#{pane_current_path}"

          # Copy mode keybindings
          bind-key -T copy-mode-vi v send-keys -X begin-selection
          bind-key -T copy-mode-vi V send-keys -X select-line
          bind-key -T copy-mode-vi C-v send-keys -X rectangle-toggle
          bind-key -T copy-mode-vi y send-keys -X copy-selection-and-cancel
          bind-key -T copy-mode-vi 'C-h' select-pane -L
          bind-key -T copy-mode-vi 'C-j' select-pane -D
          bind-key -T copy-mode-vi 'C-k' select-pane -U
          bind-key -T copy-mode-vi 'C-l' select-pane -R
          bind-key -T copy-mode-vi 'C-\' select-pane -l
        '' + lib.optionalString (!isDarwin) ''
          bind-key -r f run-shell "tmux neww twm"
          bind-key -r F run-shell "tmux neww twm -g"
          bind-key -r e run-shell "tmux neww twm -n shell -p $HOME"
        '';
      };

      git.enable = true;

      gh = {
        enable = true;
        extensions = with pkgs; [
          gh-markdown-preview
          github-copilot-cli
          gh-stack
        ];
        settings = {
          editor = "nvim";
          git_protocol = "https";
          prompt = "enabled";
        };
      };

      vscode = lib.mkIf
        (
          pkgs.stdenv.hostPlatform.isDarwin
          || (osConfig ? programs.vscode && osConfig.programs.vscode.enable)
          || (osConfig ? services.code-server && osConfig.services.code-server.enable)
        )
        {
          enable = true;
          profiles.default = {
            extensions = with pkgs.vscode-extensions; [
              vscodevim.vim
              github.vscode-pull-request-github
              github.vscode-github-actions
              docker.docker
              bbenoist.nix
              jnoortheen.nix-ide
              arrterian.nix-env-selector
              sumneko.lua
              ms-python.python
              tekumara.typos-vscode
            ];
            userSettings = {
              editor = {
                minimap.enabled = false;
                renderLineHighlight = "all";
              };
              extensions = {
                ignoreRecommendations = true;
                autoCheckUpdates = false;
                autoUpdate = false;
              };
              updates.mode = "none";
              window = {
                titleBarStyle = "custom";
                commandCenter = true;
                autoDetectColorScheme = true;
              };
              workbench = {
                activityBar.location = "top";
                sideBar.location = "right";
                startupEditor = "none";
                iconTheme = null;
                tree.indent = 12;
              };
              github.copilot.enable = {
                "*" = true;
                plaintext = false;
                markdown = true;
                scminput = false;
              };
              ollama.endpoint = "https://ollama.${tailnet}";
            };
          };
        };

      zsh.shellAliases = {
        cat = "bat";
        ls = "eza";
      };
      zsh.enable = isDarwin;
      hstr.enableZshIntegration = isDarwin;

      ssh = {
        enable = true;
        enableDefaultConfig = false;
      };

      gpg.enable = true;

      neovim = {
        enable = true;
        viAlias = true;
        vimAlias = true;
        withPython3 = false;
        withRuby = false;
        extraPackages = with pkgs; [
          ripgrep
          fd
          fzf
          tree-sitter
          nixd
          gcc
          rustc
          cargo
          rust-analyzer
          nodejs
          typescript
          opentofu
          lua-language-server
          docker-language-server
          vim-language-server
          bash-language-server
          yaml-language-server
          typescript-language-server
          angular-language-server
          vscode-langservers-extracted
          prettierd
          eslint_d
          nixpkgs-fmt
          stylua
          typos-lsp
          pyright
          vscode-js-debug
        ];
      };
    };

    services.gpg-agent =
      lib.mkIf (pkgs.stdenv.hostPlatform.isLinux && !(osConfig.programs.gnupg.agent.enable or false))
        {
          enable = true;
          enableSshSupport = true;
        };
  };
}
