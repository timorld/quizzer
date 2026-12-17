# Update Workflow

How to make changes to the SCORM Quiz Builder and deploy them to the server.

---

## Your Setup at a Glance

| | Location |
|---|---|
| **Local files** | `C:\Users\tpraag\OneDrive - NVIDIA Corporation\Documents\PROJECTS\CLAUDE CODE SANDBOX\03 SCORM Builder` |
| **GitHub repo** | https://github.com/timorld/quizzer |
| **Live server** | `/var/www/scorm-quizzer` on the Linux server |
| **Process manager** | pm2, process name: `scorm-api` |

---

## Every Time You Make Changes

### Step 1 — Edit files locally
Make your changes to `scorm-builder.html`, `server/server.js`, or any other file on your Windows machine.

### Step 2 — Commit and push to GitHub
Open a terminal in the project folder and run:

```bash
git add .
git commit -m "Brief description of what you changed"
git push
```

> **Tip:** Keep commit messages short and descriptive, e.g.  
> `"Add review button to passed banner"`  
> `"Fix hotspot image display in review"`

### Step 3 — Wait a few minutes
The server checks GitHub every 2 minutes and updates itself (see **Automatic updates** below). It pulls the new files (the site is served straight from the git folder) and restarts the API if anything in `server/` changed. You don't need to SSH in.

To see what it did:

```bash
tail -20 ~/scorm-auto-update.log
```

---

## Automatic updates

`server/auto-update.sh` runs from cron on the server. On each run it:

1. Fetches GitHub and stops right away if nothing changed.
2. Pulls the new commits (fast-forward only; if someone edited files directly on the server, it stops and logs an error instead of overwriting them).
3. The pull itself updates the site: `scorm-builder.html` and `assets/` are served straight from `/var/www/scorm-quizzer`. (If a separate `public/` folder exists there, it copies the files into it as well.)
4. Runs `npm install` if `server/package.json` changed, and `pm2 restart scorm-api` if anything in `server/` changed.

It never touches `server/data/` or `server/.env`.

### One-time setup (on the server)

```bash
cd /var/www/scorm-quizzer
git pull                                   # gets auto-update.sh
chmod +x server/auto-update.sh
./server/auto-update.sh && tail ~/scorm-auto-update.log   # test run
crontab -e
```

Add this line, then save:

```
*/2 * * * * /var/www/scorm-quizzer/server/auto-update.sh
```

Set this up as the same user that runs `git pull` and `pm2` today (not root), so it uses the same GitHub access and the same pm2 process list.

To turn it off, run `crontab -e` and delete or comment out the line.

### Manual update (if you ever need it)

```bash
/var/www/scorm-quizzer/server/auto-update.sh
```

---

## Quick Reference

| You changed | What the auto-update does |
|---|---|
| `scorm-builder.html` | Live after the pull |
| `assets/` | Live after the pull |
| `server/server.js` | Restarts `scorm-api` |
| `server/package.json` | Runs `npm install`, then restarts `scorm-api` |

---

## Checking the Server is Healthy

```bash
pm2 list                        # should show scorm-api as "online"
pm2 logs scorm-api --lines 20   # view recent logs
```

---

## If Something Goes Wrong

Roll back to the previous version:

```bash
cd /var/www/scorm-quizzer
git log --oneline    # find the commit you want to go back to
git pull             # make sure you're up to date first
```

Or if a bad update broke the server, restore from the backup:

```bash
pm2 stop scorm-api
sudo mv /var/www/scorm-quizzer /var/www/scorm-quizzer-broken
sudo cp -r /var/www/scorm-quizzer-backup /var/www/scorm-quizzer
pm2 restart scorm-api
```

---

## Adding the Guide to GitHub

After creating this file, commit it:

```bash
git add UPDATE-WORKFLOW.md
git commit -m "Add update workflow guide"
git push
```
