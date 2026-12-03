{
  flake.homeModules.tmux = {
    programs.tmux = {
      enable = true;

      baseIndex = 1;
      mouse = true;
      prefix = "C-a";
      terminal = "screen-256color";

      extraConfig = ''
        # Fix wsl character spawning
        set -sg escape-time 50

        setw -g pane-base-index 1
        set-option -g focus-events on
        set-window-option -g mode-keys vi
        bind-key -T copy-mode-vi v send-keys -X begin-selection
        bind-key -T copy-mode-vi y send-keys -X copy-selection-and-cancel

        bind-key -n C-f run-shell "tmux neww ~/.config/dotfiles/scripts/tmux-sessionizer.sh"

        set -g allow-passthrough on
        set -g visual-activity off
        set -g set-clipboard on

        set -g status-style 'bg=#16161e fg=#a9b1d6'
        set -g window-status-current-format " #[bold]#I:#W#[default]* "
        set -g window-status-format " #I:#W- "

        set -ga terminal-overrides ",screen-256color*:Tc"
      '';
    };
  };
}
