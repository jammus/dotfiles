{ lib, ... }:
{
  programs.niri.settings = {
    binds."Mod+Space".action = lib.mkForce {
      spawn = [ "wofi" "--show" "drun" "-o" "DP-3" ];
    };

    outputs.DP-1 = {
      variable-refresh-rate = true;
    };

    outputs.DP-2 = {
      transform = {
        rotation = 270;
      };
    };

    spawn-at-startup = [
      {
        command = [
          "swaybg"
          "-o" "DP-1" "-i" "${../../assets/wallpaper_r.jpg}"
          "-o" "DP-2" "-i" "${../../assets/wallpaper_l.jpg}"
          "-m" "fill"
        ];
      }
    ];
  };

  programs.waybar.settings."main" = {
    "niri/workspaces".persistent-workspaces = {
      "DP-1" = [ 1 2 3 4 5 6 7 8 9 ];
      "DP-2" = [ 11 12 13 14 15 16 17 18 19 ];
    };
    "hyprland/workspaces".persistent-workspaces = {
      "DP-1" = [ 1 2 3 4 5 6 7 8 9 ];
      "DP-2" = [ 11 12 13 14 15 16 17 18 19 ];
    };
  };
}
