declare -A conf_path
conf_path[win]="$HOME/AppData/Roaming/kanata-tray"
conf_path[lin]="$HOME/.config/kanata-tray"

heading kanata
get extras/kanata-cmd

archive_config "${conf_path[$OS]}"
create_symlink "${conf_path[$OS]}" "$HOME/dotfiles/scripts/kanata/kanata-tray"

rm -rf "$WINDOWS_STARTUP_DIR/kanata-tray.exe"
eget rszyma/kanata-tray --asset kanata-tray.exe --to "$WINDOWS_STARTUP_DIR"

# local KANATA_TRAY_VER="0.6.0"
# wget https://github.com/rszyma/kanata-tray/releases/download/v${KANATA_TRAY_VER}/kanata-tray.exe
# mv kanata-tray.exe "$WINDOWS_STARTUP_DIR"

# sleep 0.5
# explorer "${WINDOWS_STARTUP_DIR}\\kanata-tray.exe"
