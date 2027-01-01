#!/usr/bin/env bash
#
# Set up local/weekly.sh to run every week on this machine, with no one there to type.
#
# Usage: local/install.sh key | timer | status | uninstall
#
#   key        Make the job's GPG key: no passphrase, in a GnuPG home of its own (never your
#              keyring), and print what to do in Folio. Once.
#   timer      Clone this repository for the job (it runs what is on origin/main, not your
#              working checkout), write the systemd user units, and start the weekly timer.
#   status     Show the timer, the last run, and whether the key and the export are in place.
#   uninstall  Stop and remove the units. The key, the export and the clone are kept.
#
# How the token reaches the job: you keep a GitHub token in your Folio store, and export
# just that secret to the job's public key (job.folio). The unit runs
#   folio exec --from job.folio --secrets GH_TOKEN=<secret> -- local/weekly.sh
# with GNUPGHOME set to the job's GnuPG home, so gpg opens the export with the job's key and
# nothing is asked; your store and its passphrase are never involved. Whoever can read
# ~/.local/share/cb-prebuilt (700) can publish releases with that token: make it a
# fine-grained token for this repository only, with Contents: read and write.
#
# Settings (environment): CB_PREBUILT_HOME (~/.local/share/cb-prebuilt), CB_PREBUILT_SECRET
# (prebuilt-job/gh-token, the secret's name in your store), CB_PREBUILT_WHEN (the timer's
# OnCalendar, "Mon *-*-* 06:00:00").
#
set -euo pipefail

HOME_DIR="${CB_PREBUILT_HOME:-$HOME/.local/share/cb-prebuilt}"
SECRET="${CB_PREBUILT_SECRET:-prebuilt-job/gh-token}"
WHEN="${CB_PREBUILT_WHEN:-Mon *-*-* 06:00:00}"
GNUPG="$HOME_DIR/gnupg"
EXPORT="$HOME_DIR/job.folio"
CLONE="$HOME_DIR/repo"
UPSTREAM_GIT="https://github.com/NawaMan/CodingBoothPrebuilt"
UNITS="${XDG_CONFIG_HOME:-$HOME/.config}/systemd/user"
UNIT=cb-prebuilt-weekly
KEY_UID="cb-prebuilt-job@$(hostname -s)"

mkdir -p "$HOME_DIR" && chmod 700 "$HOME_DIR"

cmd_key() {
    if [[ -f "$HOME_DIR/job.asc" ]]; then
        echo "The job's key exists already: $(GNUPGHOME="$GNUPG" gpg --list-keys --with-colons 2>/dev/null | awk -F: '/^fpr/ {print $10; exit}')"
    else
        mkdir -p "$GNUPG" && chmod 700 "$GNUPG"
        GNUPGHOME="$GNUPG" gpg --batch --passphrase '' --quick-generate-key "$KEY_UID" default default never
        GNUPGHOME="$GNUPG" gpg --armor --export "$KEY_UID" > "$HOME_DIR/job.asc"
        echo "Made the job's key ($KEY_UID), no passphrase, in $GNUPG."
    fi
    cat <<EOF

Next, in your own terminal (these are the only steps where you type):

  1. Make a fine-grained token at https://github.com/settings/personal-access-tokens/new
     Repository access: only NawaMan/CodingBoothPrebuilt.  Permissions: Contents: Read and write.
  2. Keep it in your store (it asks for it twice):
       folio insert secret $SECRET
  3. Export only that secret, locked to the job's key (your store's passphrase is asked once;
     to "a passphrase on the export's own key too?", answer no: no one will be there to type it):
       folio export --secrets --to $HOME_DIR/job.asc -o $EXPORT $SECRET
  4. Then: local/install.sh timer
EOF
}

cmd_timer() {
    [[ -f "$HOME_DIR/job.asc" ]] || { echo "error: no key yet; run local/install.sh key first" >&2; exit 1; }
    [[ -f "$EXPORT" ]] || echo "warning: no $EXPORT yet; the timer will fail until you export the token (local/install.sh key says how)." >&2
    local folio
    folio=$(command -v folio) || { echo "error: folio is not on PATH" >&2; exit 1; }
    for tool in docker gh git curl jq flock; do
        command -v "$tool" > /dev/null || { echo "error: $tool is not on PATH" >&2; exit 1; }
    done

    if [[ -d "$CLONE/.git" ]]; then
        git -C "$CLONE" fetch -q origin main && git -C "$CLONE" reset -q --hard origin/main
    else
        git clone -q "$UPSTREAM_GIT" "$CLONE"
    fi

    mkdir -p "$UNITS"
    cat > "$UNITS/$UNIT.service" <<EOF
# Written by CodingBoothPrebuilt's local/install.sh.
[Unit]
Description=CodingBoothPrebuilt: build and publish the BUILD_ON=local tools (local/weekly.sh)
Wants=network-online.target
After=network-online.target

[Service]
Type=oneshot
# Tools as they were found when the unit was installed (folio, gpg, gh, docker, jq, ...).
Environment=PATH=$PATH
Environment=GNUPGHOME=$GNUPG
WorkingDirectory=$HOME_DIR
# The job runs what is on origin/main, never a working checkout.
ExecStartPre=git -C $CLONE fetch -q origin main
ExecStartPre=git -C $CLONE reset -q --hard origin/main
ExecStart=$folio exec --from $EXPORT --secrets GH_TOKEN=$SECRET -- $CLONE/local/weekly.sh
TimeoutStartSec=14h
Nice=10
EOF
    cat > "$UNITS/$UNIT.timer" <<EOF
# Written by CodingBoothPrebuilt's local/install.sh.
[Unit]
Description=CodingBoothPrebuilt: local/weekly.sh, weekly

[Timer]
OnCalendar=$WHEN
# A week missed while the machine was off runs at the next start.
Persistent=true
RandomizedDelaySec=15min

[Install]
WantedBy=timers.target
EOF
    systemctl --user daemon-reload
    systemctl --user enable --now "$UNIT.timer"
    echo "Installed: $UNITS/$UNIT.{service,timer}"
    systemctl --user list-timers "$UNIT.timer" --no-pager
    if [[ "$(loginctl show-user "$USER" -p Linger --value 2>/dev/null)" != yes ]]; then
        cat <<EOF

Without lingering, a user timer runs only while you are logged in. To run it logged out too:
  loginctl enable-linger $USER
EOF
    fi
    echo
    echo "Run it now:   systemctl --user start $UNIT.service   (log: journalctl --user -u $UNIT -f)"
}

cmd_status() {
    echo "Key:     $([[ -f "$HOME_DIR/job.asc" ]] && echo "$HOME_DIR/job.asc" || echo missing)"
    echo "Export:  $([[ -f "$EXPORT" ]] && echo "$EXPORT" || echo missing)"
    echo "Clone:   $([[ -d "$CLONE/.git" ]] && git -C "$CLONE" log -1 --format='%h %s' || echo missing)"
    echo "Linger:  $(loginctl show-user "$USER" -p Linger --value 2>/dev/null || echo unknown)"
    systemctl --user list-timers "$UNIT.timer" --no-pager 2>/dev/null || true
    systemctl --user status "$UNIT.service" --no-pager -n 5 2>/dev/null || true
}

cmd_uninstall() {
    systemctl --user disable --now "$UNIT.timer" 2>/dev/null || true
    rm -f "$UNITS/$UNIT.service" "$UNITS/$UNIT.timer"
    systemctl --user daemon-reload
    echo "Removed the units. Kept: $HOME_DIR (the key, the export, the clone)."
}

case "${1:-}" in
    key) cmd_key ;;
    timer) cmd_timer ;;
    status) cmd_status ;;
    uninstall) cmd_uninstall ;;
    *) sed -n '3,12p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; exit 2 ;;
esac
