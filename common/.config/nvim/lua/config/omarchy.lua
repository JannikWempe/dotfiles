-- True on Omarchy. The theme files below only apply there; on macOS and other
-- distros LazyVim's default colorscheme stays.
return vim.uv.fs_stat("/usr/share/omarchy") ~= nil
