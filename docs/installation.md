# Installation

## Purpose

This document describes the setup of the sixseven Server Tools on the mail
server.

It is not a complete installation guide for Mailcow.

Mailcow is assumed to be already installed and fundamentally functional.

The sixseven tools extend Mailcow with:

- External backups with Restic
- Restic maintenance
- Health monitoring
- Automatic status reports
- Error and recovery notifications
- Update monitoring

## Obtaining the code

The program code and documentation are provided as a public Git repository.

Clone it to the target location on the server:

```bash
git clone https://github.com/67-email/mailcow-backup-monitoring-tools.git /opt/sixseven
```

## Directory structure

The sixseven tools are under:

`/opt/sixseven/`

The basic structure is:

| Path | Purpose |
| --- | --- |
| `/opt/sixseven/bin/` | executable scripts |
| `/opt/sixseven/lib/` | shared functions |
| `/opt/sixseven/lib/health/` | health modules |
| `/opt/sixseven/docs/` | documentation |
| `/opt/sixseven/logs/` | runtime logs |
| `/opt/sixseven/state/` | runtime status |
| `/etc/sixseven/` | production configuration and secrets |

Program code and documentation are managed with Git.

Production configuration and secrets are not stored in Git.

## Requirements

The sixseven tools run as `root`.

The following are needed, in particular:

- A functional Linux system
- Mailcow
- Docker
- Docker Compose
- Bash
- Git
- Restic
- OpenSSH/SFTP
- `flock`
- `msmtp`
- Cron
- OpenSSL
- Standard Unix tools

Further programs are checked by the respective scripts as needed.

## Mailcow

The Mailcow installation is currently expected under:

`/opt/mailcow-dockerized/`

The official backup and restore script is under:

`/opt/mailcow-dockerized/helper-scripts/backup_and_restore.sh`

The path to the Mailcow installation is additionally configured through:

`MAILCOW_DIR`

in `/etc/sixseven/backup.conf`.

Before setting up the sixseven tools, Mailcow itself should be fully
functional.

In particular, the following should be checked:

- Mailcow containers are running
- No containers are unhealthy
- Incoming mail flow works
- Outgoing mail flow works
- DNS is configured
- TLS works

## Provide the sixseven code

The sixseven code is provided under:

`/opt/sixseven/`

When restoring from Git, check afterwards that the executable scripts have
the intended permissions.

The scripts under `bin/` are intended for administrative execution only.

## Runtime directories

The following directories must exist or be creatable by the scripts:

`/opt/sixseven/logs/`

`/opt/sixseven/state/`

The scripts create the required subdirectories on their own as needed.

Logs and status files are runtime data and do not belong in Git.

## Configuration directory

The production configuration is under:

`/etc/sixseven/`

This directory must be set up separately during a new installation or
restoration.

It contains, among others:

- `backup.conf`
- `mail.conf`
- Restic password file
- Emergency SMTP password file

The concrete secrets must not be taken from the Git documentation.

In a disaster recovery, these files can be restored from the encrypted Restic
backup.

## Use the configuration templates

For new installations, versioned example configurations are available under:

`/opt/sixseven/templates/`

In particular:

- `backup.conf.example`
- `health.conf.example`
- `mail.conf.example`
- `msmtprc.example`
- `restic.password.example`
- `health-mail.password.example`
- `emergency-mail.password.example`

The `.example` files contain no production secrets and may be versioned in
the Git repository.

For a new installation, the configuration templates can first be copied:

`cp /opt/sixseven/templates/backup.conf.example /etc/sixseven/backup.conf`

`cp /opt/sixseven/templates/health.conf.example /etc/sixseven/health.conf`

`cp /opt/sixseven/templates/mail.conf.example /etc/sixseven/mail.conf`

`cp /opt/sixseven/templates/msmtprc.example /etc/msmtprc`

Then all `CHANGEME` values must be adapted to the new system.

The password files should not simply be used in production with the included
placeholder.

Instead, the actual secrets must be created securely under `/etc/sixseven/`
and made readable only by `root`.

## Backup configuration

The file:

`/etc/sixseven/backup.conf`

contains the configuration for backup, Restic, and maintenance.

The following are needed, in particular:

- `RESTIC_REPOSITORY`
- `RESTIC_PASSWORD_FILE`
- `MAILCOW_DIR`
- `MAILCOW_BACKUP_LOCATION`
- `MAILCOW_BACKUP_THREADS`
- `RESTIC_KEEP_DAILY`
- `RESTIC_KEEP_WEEKLY`
- `RESTIC_KEEP_MONTHLY`
- `RESTIC_CHECK_READ_DATA_SUBSET`
- `MAILCOW_LOG_KEEP`
- `RESTIC_LOG_KEEP`

The currently used values and their meaning are described in:

`docs/configuration.md`

## Restic password

The Restic password is provided through a separate file.

Currently used:

`/etc/sixseven/restic.password`

The file should:

- Belong to `root`
- Be readable only by `root`
- Not be stored in Git

Intended permissions:

`0600`

The password must belong to the existing Restic repository.

During a restoration, a new password must not simply be written into the
file, because that would lose access to the existing repository.

## Test the Restic repository

Before the first backup, the repository access must be checked.

First:

`unset RESTIC_PASSWORD`

Then:

`source /etc/sixseven/backup.conf`

Then:

`restic snapshots`

For an existing repository, the existing snapshots should be shown.

For a newly set up repository, the Restic initialization must be done
deliberately and only for the actually intended target.

An existing repository must not be accidentally re-initialized or replaced.

## SFTP access

The Restic repository is reached over SFTP.

The server must therefore be able to connect to the intended backup target
without interactive input.

The SSH configuration and authentication used for this must be tested before
the first automatic backup.

A cron job must not wait for an interactive password or host key prompt.

## Mailcow backup directory

The local Mailcow backup data is created temporarily under:

`/var/backups/mailcow`

The backup script creates the directory as needed.

After a successful transfer into the Restic repository, the local Mailcow
backup data is removed again.

The directory is therefore not a permanent backup archive.

## Mail configuration

The sixseven mail configuration is under:

`/etc/sixseven/mail.conf`

It contains the sender and recipient addresses for:

- Regular health and weekly notifications
- Emergency notifications

The following are used:

- `HEALTH_MAIL_FROM`
- `HEALTH_MAIL_TO`
- `EMERGENCY_MAIL_FROM`
- `EMERGENCY_MAIL_TO`

The SMTP host, port, username, TLS mode, and password source are not defined
in `mail.conf`, but through the respective `msmtp` accounts in:

`/etc/msmtprc`

Further information is in:

`docs/configuration.md`

and:

`docs/emergency-mail.md`

## Set up msmtp

Mail delivery is handled by `msmtp`.

The system-wide configuration is under:

`/etc/msmtprc`

Two logically separate delivery paths are used:

1. Regular notification channel
2. External emergency channel

The emergency channel uses an external SMTP account and must not depend on
the local Mailcow installation.

For emergency delivery, a dedicated subdomain should be used that is
separated from the regular mail operation.

In the production setup, a dedicated backup subdomain (for example
`backup.example.com`) is used. The emergency sender is under this subdomain,
while the regular mail traffic of the main domain (for example `example.com`)
continues to run through the own Mailcow installation.

For the emergency subdomain, a matching SPF record for the external SMTP
delivery path must be set up. The main domain does not therefore need to be
additionally authorized for this external delivery path.

The two accounts used are named:

- `sixseven` – regular notification channel
- `emergency` – external emergency channel

The regular account uses, in the intended setup, SMTP submission over port
587 with STARTTLS.

The emergency account uses SMTP over port 465 with TLS without STARTTLS.

The default account is intended to be:

`account default : sixseven`

SMTP passwords are provided through separate password files under
`/etc/sixseven/`.

The production `/etc/msmtprc` should belong to `root:root` and be readable
only by `root`:

`chown root:root /etc/msmtprc`

`chmod 600 /etc/msmtprc`

## Test mail delivery

After setting up `msmtp`, both delivery paths must be tested separately.

For the emergency channel, not only the successful SMTP acceptance must be
checked.

Additionally, in a received external message, the following must be
controlled:

- Delivery
- Spam classification
- SPF
- DKIM
- DMARC

The emergency channel must be verified with an actually externally received
message.

## Check the scripts

After installation or restoration, all Bash scripts should first be checked
for syntax errors.

For example:

`bash -n /opt/sixseven/bin/backup.sh`

`bash -n /opt/sixseven/bin/maintenance.sh`

`bash -n /opt/sixseven/bin/health.sh`

`bash -n /opt/sixseven/bin/send-health-report.sh`

Only then should the scripts be run functionally.

## Test the backup

A manual backup run is done with:

`/opt/sixseven/bin/backup.sh`

Then:

`echo $?`

Then check:

`cat /opt/sixseven/state/backup.status`

and:

`restic snapshots`

A successful script run alone is not enough.

It must be confirmed that a new snapshot actually exists in the external
repository.

## Test maintenance

The maintenance can be started manually:

`/opt/sixseven/bin/maintenance.sh`

Then:

`echo $?`

Check the status:

`cat /opt/sixseven/state/maintenance.status`

The maintenance should successfully:

- Apply the retention
- Run `forget`
- Run `prune`
- Check the repository
- Check the configured data subset

## Test locking

Backup and maintenance use the same Restic lock:

`/opt/sixseven/state/restic.lock`

Before production use, it should be confirmed that a second Restic process
with a held lock is skipped cleanly.

The status of a previously successful real run must not be overwritten in this
case.

## Test the health check

The health check is started manually with:

`/opt/sixseven/bin/health.sh`

Then:

`echo $?`

The report is under:

`/opt/sixseven/state/health-report.txt`

All areas should be checked for plausibility.

WARNING is a valid health state and does not automatically mean the script
technically failed.

## Test the notification logic

The full logic can be tested with:

`/opt/sixseven/bin/send-health-report.sh`

Before production use, at least the following cases should be confirmed:

- WARNING
- First ERROR
- Unchanged ERROR
- Changed ERROR
- Recovery
- Weekly report

## Test the weekly report

The weekly mode can be run manually:

`/opt/sixseven/bin/send-health-report.sh --weekly`

The report must be sent regardless of the current health status.

## Set up cron

The automatic execution is handled by:

`/etc/cron.d/sixseven`

The current schedule is:

| Task | Schedule |
| --- | --- |
| Backup | daily at 02:00 |
| Restic maintenance | Sunday at 03:00 |
| Health monitoring | hourly |
| Weekly health report | Monday at 08:00 |

The jobs run as `root`.

## Test cron

After setting up the cron file, first check whether the cron service is
running.

Then an actual automatic run should be controlled.

Cron executions can be checked, for example, with:

`journalctl -u cron --since "today" --no-pager`

Additionally, the respective sixseven logs and status files must be checked.

The first regular automatic health run after completing the configuration
should be controlled.

The first regular automatic backup run after completing the current
configuration should be controlled.

## Test a restore

A working backup run alone is not enough to verify the backup system.

Before the final completion of the setup, a controlled restore test from the
external Restic repository should therefore be performed.

First, an unimportant file should be restored into a separate test directory
and compared with the original.

The restore must not be written directly over production files.

The procedure is described in:

`docs/backup-restore.md`

## Check Git

After setup:

`cd /opt/sixseven`

`git status`

The repository must not contain production secrets or runtime data.

In particular, the following must not be versioned:

- `/etc/sixseven/`
- Password files
- Logs
- Status files
- Local Mailcow backup data

## Final check

After a new installation or a full restoration, at least the following
points should be checked successfully:

- Mailcow is running fully
- sixseven scripts are syntactically correct
- Restic repository is reachable
- Existing snapshots are readable
- Backup works
- A new Restic snapshot is created
- Maintenance works
- Locking works
- Health check works
- Regular mail delivery works
- Emergency SMTP connection works
- Cron runs
- Weekly report works
- Restore test works
- Git contains no secrets

The detailed final check is in:

`docs/go-live-checklist.md`
