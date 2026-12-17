#!/bin/bash
# Auto-update: checks GitHub for new commits and, if there are any, pulls them
# and publishes the site. Meant to run from cron every few minutes (see
# UPDATE-WORKFLOW-GIT.md, "Automatic updates"). Safe to run by hand too.
#
#   - scorm-builder.html and assets/ are copied into the public folder nginx serves
#   - the API is restarted only when something under server/ changed
#   - npm install runs only when server/package.json or package-lock.json changed
#   - server/data/ and server/.env are never touched (they are not in git)

REPO_DIR="${REPO_DIR:-/var/www/scorm-quizzer}"
PUBLIC_DIR="${PUBLIC_DIR:-$REPO_DIR/public}"
BRANCH="${BRANCH:-master}"
PM2_APP="${PM2_APP:-scorm-api}"
LOG_FILE="${LOG_FILE:-$HOME/scorm-auto-update.log}"

# cron starts with a bare PATH; add the usual places node/pm2 live (incl. nvm)
export PATH="$PATH:/usr/local/bin:/usr/bin:/bin"
for d in "$HOME"/.nvm/versions/node/*/bin; do [ -d "$d" ] && PATH="$PATH:$d"; done

log() { echo "$(date '+%Y-%m-%d %H:%M:%S')  $*" >> "$LOG_FILE"; }

# Only one run at a time (a slow npm install must not overlap the next tick)
exec 9>"/tmp/scorm-auto-update.lock"
flock -n 9 || exit 0

cd "$REPO_DIR" || { log "ERROR: $REPO_DIR not found"; exit 1; }
git rev-parse --is-inside-work-tree >/dev/null 2>&1 || { log "ERROR: $REPO_DIR is not a git clone"; exit 1; }

git fetch --quiet origin "$BRANCH" 2>>"$LOG_FILE" || { log "ERROR: git fetch failed"; exit 1; }

OLD=$(git rev-parse HEAD)
NEW=$(git rev-parse "origin/$BRANCH")
[ "$OLD" = "$NEW" ] && exit 0   # nothing new: stay quiet

log "Update found: ${OLD:0:7} -> ${NEW:0:7}"

if ! git merge --ff-only --quiet "origin/$BRANCH" >>"$LOG_FILE" 2>&1; then
  log "ERROR: could not fast-forward (files edited on the server?). Run 'git status' in $REPO_DIR. Nothing published."
  exit 1
fi

CHANGED=$(git diff --name-only "$OLD" "$NEW")

# Publish the static site. When there is no separate public folder, the Node
# server serves scorm-builder.html and assets/ straight from the git folder, so
# the pull above already made them live.
if [ -d "$PUBLIC_DIR" ]; then
  mkdir -p "$PUBLIC_DIR/assets"
  cp scorm-builder.html "$PUBLIC_DIR/" >>"$LOG_FILE" 2>&1 || log "ERROR: copying scorm-builder.html failed"
  cp -R assets/. "$PUBLIC_DIR/assets/" >>"$LOG_FILE" 2>&1 || log "ERROR: copying assets failed"
  chmod 644 "$PUBLIC_DIR/scorm-builder.html" 2>/dev/null
  find "$PUBLIC_DIR/assets" -type d -exec chmod 755 {} + 2>/dev/null
  find "$PUBLIC_DIR/assets" -type f -exec chmod 644 {} + 2>/dev/null
  log "Published site files to $PUBLIC_DIR"
else
  log "Site files updated in place (served from $REPO_DIR)"
fi

# API: reinstall dependencies / restart only when needed
if echo "$CHANGED" | grep -qE '^server/package(-lock)?\.json$'; then
  log "package.json changed: running npm install"
  (cd server && npm install --omit=dev >>"$LOG_FILE" 2>&1) || log "ERROR: npm install failed"
fi
if echo "$CHANGED" | grep -q '^server/'; then
  if pm2 restart "$PM2_APP" >>"$LOG_FILE" 2>&1; then
    log "Restarted $PM2_APP"
  else
    log "ERROR: pm2 restart $PM2_APP failed"
  fi
fi

log "Done (${NEW:0:7})"
