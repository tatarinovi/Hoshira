# Loaded after the CachyOS defaults. The greeting runs only once per terminal.
if status is-interactive
    if type -q starship
        starship init fish | source
    end
    if type -q fastfetch; and functions -q fish_greeting; and not functions -q __sorae_original_greeting
        functions -c fish_greeting __sorae_original_greeting
        function fish_greeting
            if test "$COLUMNS" -lt 104; and test -f "$__fish_config_dir/../fastfetch/config.jsonc"; and string match -q '*S  O  R  A  E*' < "$__fish_config_dir/../fastfetch/config.jsonc"
                fastfetch --logo none
            else
                __sorae_original_greeting
            end
        end
    end
end
