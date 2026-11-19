# Scheduled ingestion on the platform machine

Two macOS `launchd` jobs run the hand-written roads without anyone at the
keyboard. They run on one machine only, the platform machine (Dhia's Mac),
which also runs the company stack and Airbyte: every member's local stack
generates its own orders after the export, so bronze must be fed by one shop.

| Job | Runs | File |
|---|---|---|
| Orders extractor | Every day at 06:00; at the next wake if the Mac was asleep | `fr.albertschool.g05.extract-orders.plist` |
| Clickstream consumer | Always; started at login, restarted 60 s after it stops | `fr.albertschool.g05.consume-clickstream.plist` |

Both run from a separate checkout, `~/Projects/g05-platform`, so that switching
branches in the working copy never removes the scripts under a running job.
That checkout holds its own `.env` (not committed).

On the platform machine the company database listens on port **5433**, not
5432: another Docker project on the same Mac (Langfuse) holds 5432. The port is
set by `DB_PORT=5433` in `~/albert-marketplace/.env`, `PGPORT=5433` in the
platform checkout's `.env`, and the port of Airbyte's source.

The scripts' Google login (Application Default Credentials) must bill the
class project: `gcloud auth application-default set-quota-project
data-engineering-i1`. A new `gcloud auth application-default login` can pick
another project, and then every write to the bucket fails with a 403.

## Install

```bash
git worktree add --detach ~/Projects/g05-platform origin/main
cp .env.example ~/Projects/g05-platform/.env    # then fill in the values
mkdir -p ~/Library/Logs/g05
for f in ingestion/schedule/*.plist; do
  sed "s#__HOME__#$HOME#g" "$f" > ~/Library/LaunchAgents/$(basename "$f")
  launchctl bootstrap gui/$(id -u) ~/Library/LaunchAgents/$(basename "$f")
done
```

## Check, run now, remove

```bash
launchctl list | grep g05                                    # PID, last exit code, label
tail ~/Library/Logs/g05/extract-orders.log
tail ~/Library/Logs/g05/consume-clickstream.log
launchctl kickstart gui/$(id -u)/fr.albertschool.g05.extract-orders   # run the extractor now
launchctl bootout gui/$(id -u)/fr.albertschool.g05.consume-clickstream  # stop and remove a job
```

## Tested on 2026-11-06

- The extractor, started by `launchctl kickstart`, read from the cursor and
  landed 3 new orders.
- The consumer, killed with `kill -9`, was running again about 30 s later and
  carried on from Kafka's cursor.
