# Keep the CachyOS greeting. Fastfetch handles logo selection and placement.
if status is-interactive; and type -q starship
    starship init fish | source
end
