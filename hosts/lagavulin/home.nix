{ lib, ... }:
{

  programs.niri.settings = {
    binds."Mod+Space".action = lib.mkForce {
      spawn = [ "wofi" "--show" "drun" "-o" "eDP-1" ];
    };

    outputs.eDP-1 = {
      scale = 1.5;
    };

    spawn-at-startup = [
      {
        command = [
          "swaybg"
          "-o" "eDP-1"
          "-i" "${../../assets/wallpaper_r.jpg}"
          "-m" "fill"
        ];
      }
    ];
  };

  programs.waybar.settings."main" = {
    modules-right = lib.mkForce [
      "cpu"
      "temperature"
      "memory"
      "battery"
      "pulseaudio"
      "clock"
    ];

    battery = {
      interval = 30;
      states = {
        warning = 20;
        critical = 10;
      };
      format = " <span color=\"#89b482\">:bat</span> <span color=\"#a9b665\">\"{capacity}%\"</span>";
      format-charging = " <span color=\"#89b482\">:bat</span> <span color=\"#d8a657\">\"{capacity}%\"</span>";
      format-warning = " <span color=\"#89b482\">:bat</span> <span color=\"#e78a43\">\"{capacity}%\"</span>";
      format-critical = " <span color=\"#ea6962\">:bat</span> <span color=\"#ea6962\">\"{capacity}%\"</span>";
    };

    "niri/workspaces".persistent-workspaces = {
      "eDP-1" = [ 1 2 3 4 5 6 7 8 9 ];
    };
  };
}
