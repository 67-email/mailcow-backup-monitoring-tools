# Backup and restore

## Overview

The backup system combines the built-in Mailcow backup function with an
external, encrypted Restic repository.

The backup is driven by the following script:

`/opt/sixseven/bin/backup.sh`

The automatic run happens daily at 02:00 through:

`/etc/cron.d/sixseven`

The system has two goals:

1. Creating a consistent Mailcow backup
2. Externally archiving the Mailcow data and important server configuration

## Backup process

A regular backup run performs the following steps:

1. Check the required programs and configuration
2. Load `/etc/sixseven/backup.conf`
3. Acquire the shared Restic lock
4. Create a full Mailcow backup
5. Rotate the Mailcow backup logs
6. Archive the intended data with Restic
7. Store information about the latest snapshot
8. Remove the local Mailcow backup data
9. Store the successful backup status

On error, the backup status is set to `error`.

## Mailcow backup

The actual Mailcow backup uses the script provided by Mailcow:

`/opt/mailcow-dockerized/helper-scripts/backup_and_restore.sh`

The sixseven backup wrapper calls it with:

`backup all`

The local backup working area is under:

`/var/backups/mailcow`

The number of threads used is set through:

`MAILCOW_BACKUP_THREADS`

in `/etc/sixseven/backup.conf`.

By default 2 threads are used.

## External Restic backup

After a successful Mailcow backup, the data is transferred with Restic into
the external repository.

The repository is located at an external backup host and is accessed over
SFTP.

Restic encrypts the backup data on the client side.

The repository password is provided through:

`RESTIC_PASSWORD_FILE`

The password file is located outside the Git repository, under:

`/etc/sixseven/restic.password`

## Backed-up data

The current Restic backup run archives:

- `/var/backups/mailcow`
- `/etc`
- `/root`
- `/opt/sixseven`

Optionally, additional directories can be added through the configuration
variable `EXTRA_BACKUP_PATHS`. For example an administrator home directory.

The external backup therefore contains both the full backup produced by
Mailcow and the important system, administration, and sixseven files.

The Restic snapshots are tagged with:

`sixseven-daily`

## Local backup data

The Mailcow backup data under:

`/var/backups/mailcow`

serves only as temporary working data for the current backup run.

After the Restic snapshot is created successfully, the local Mailcow backup
data inside it is deleted.

The external Restic repository is therefore the permanent backup archive.

## Snapshot information

After a successful Restic backup, the latest snapshot for the current host
and the tag `sixseven-daily` is determined.

The information is stored as JSON under:

`/opt/sixseven/state/latest-snapshot.json`

This file is runtime status and is not versioned in Git.

## Backup status

The status of the last actually executed backup run is under:

`/opt/sixseven/state/backup.status`

Example for a successful status:

    result=success
    started=<timestamp>
    finished=<timestamp>
    duration_seconds=<seconds>
    message=Backup completed successfully

The health check uses this information, among other things, to monitor the age
of the last successful backup.

## Logs

The general backup log is under:

`/opt/sixseven/logs/backup.log`

The detailed output of the Mailcow backup script is stored separately under:

`/opt/sixseven/logs/mailcow/`

The number of retained Mailcow detail logs is controlled by:

`MAILCOW_LOG_KEEP`

By default the last 10 logs are kept.

## Restic locking

Backup and Restic maintenance must not access the repository at the same
time.

Both therefore use:

`/opt/sixseven/state/restic.lock`

If `backup.sh` cannot obtain the lock, the backup run is skipped.

A WARNING message is logged and the script exits with exit code 0.

The status of the last actually executed backup is not overwritten in this
case.

## Retention and maintenance

Long-term snapshot management is not part of the daily backup run, but is
handled separately by:

`/opt/sixseven/bin/maintenance.sh`

The current retention policy is:

- 7 daily snapshots
- 4 weekly snapshots
- 3 monthly snapshots

The maintenance runs on Sundays at 03:00.

It runs, among other things, `restic forget`, `prune`, and a repository
integrity check.

Further information is in the operations and architecture documentation.

# Restore

## Principle

A restore is an administrative operation and is not currently automated by a
dedicated sixseven restore script.

For a recovery, the following are used:

- Restic
- the external Restic repository
- the Mailcow script `backup_and_restore.sh`

A restore should be done in a controlled way, depending on the specific
failure.

Before changing a still-running production system, it should be checked which
data actually needs to be restored.

## Verify repository access

First, the Restic configuration must be loaded.

To rule out an old password variable that may still be set in the shell:

`unset RESTIC_PASSWORD`

Then:

`source /etc/sixseven/backup.conf`

After that, the repository access can be checked:

`restic snapshots`

If the existing snapshots are shown, the repository and password file are
reachable.

## Select a snapshot

The available snapshots can be shown with:

`restic snapshots`

Especially relevant for the selection are:

- Snapshot ID
- Timestamp
- Host
- Tag

The regular sixseven backups carry the tag:

`sixseven-daily`

Before a restore, it must be deliberately decided which snapshot should be
restored.

## Restore to a separate directory first

A Restic snapshot should not be written back directly over the running system
without review.

For a controlled recovery, a separate restore directory should be used first.

Example:

`mkdir -p /var/backups/restic-restore`

A selected snapshot can then be restored into that directory with Restic:

`restic restore <SNAPSHOT-ID> --target /var/backups/restic-restore`

`<SNAPSHOT-ID>` must be replaced with the actual snapshot ID that is wanted.

The restored data can then be inspected before it is used for a production
restore.

## Restored structure

Because Restic archives absolute source paths, the corresponding directory
structure is located under the restore target.

Restored there may include, among others:

- Mailcow backup data from `/var/backups/mailcow`
- System configuration from `/etc`
- root files from `/root`
- sixseven files from `/opt/sixseven`
- any additional directories set through `EXTRA_BACKUP_PATHS`

Which data are then played back in production depends on the failure.

## Mailcow restore

For a full Mailcow restore, the Mailcow backup data restored with Restic must
first be made available.

The actual recovery is done with the official Mailcow script:

`/opt/mailcow-dockerized/helper-scripts/backup_and_restore.sh`

The exact restore selection and usage of the Mailcow script should be checked
against the installed Mailcow version at the time of the restore.

It should not be assumed that the behavior of future Mailcow versions remains
unchanged.

## Restoring individual server files

Not every failure requires a full Mailcow restore.

Because `/etc`, `/root`, `/opt/sixseven`, and any directories set through
`EXTRA_BACKUP_PATHS` are also backed up, individual files can be restored
from a snapshot if needed.

In this case, restore to a separate directory first and then copy the wanted
file over in a controlled way.

This reduces the risk of overwriting current files with older versions by
accident.

## Restoring sixseven

The sixseven tools themselves are also in Git.

Program code and documentation can therefore, in principle, be restored from
version control as well.

However, the following are not included in the Git repository, in particular:

- `/etc/sixseven/`
- Production secrets
- Password files
- Runtime status
- Logs

For a full server recovery, the Restic backup therefore remains relevant for
the sixseven configuration as well.

## After a restore

After a recovery, at least the following points should be checked:

- Mailcow containers are running
- No containers are unhealthy
- Outgoing mail works
- Incoming mail works
- Mail queue is unremarkable
- TLS certificate is valid
- DNS and mail authentication work
- `/etc/sixseven/` is present and protected
- Restic repository is reachable
- Cron jobs are set up
- Health check works
- Regular notification channel works
- Emergency channel works
- A new backup run can be created successfully

The full health check can be run with:

`/opt/sixseven/bin/health.sh`

## Restore testing

Creating backups and accessing existing Restic snapshots should be verified.

Before final production operation, at least one controlled test restore of
individual data should be performed.

Long term, a full recovery test on a separate system is recommended.
