# Configuration

## Overview

The production configuration of the sixseven Server Tools lives outside the
Git repository, under:

`/etc/sixseven/`

This separates the program code from sensitive, server-specific
configuration.

The directory contains, in particular:

- Backup and Restic configuration
- Mail configuration
- Password files
- Further local server configuration

Production passwords and credentials must not be copied into the Git
repository under `/opt/sixseven/`.

## Backup configuration

The backup and Restic configuration is in:

`/etc/sixseven/backup.conf`

This file is used by the backup, maintenance, and Restic-related health
functions.

### Restic repository

The variable:

`RESTIC_REPOSITORY`

contains the address of the encrypted Restic repository.

The repository is located externally at a backup host and is accessed over
SFTP.

### Restic password

The variable:

`RESTIC_PASSWORD_FILE`

contains the path to the file holding the Restic repository password.

By default this is:

`/etc/sixseven/restic.password`

The password file contains only the password that belongs to the existing
Restic repository.

The password is not stored directly in `backup.conf`.

The repository password must not simply be replaced with a new value in the
password file. A change has to be done in a controlled way through Restic key
management.

### Retention

The current retention policy is configured through the following variables:

- `RESTIC_KEEP_DAILY="7"`
- `RESTIC_KEEP_WEEKLY="4"`
- `RESTIC_KEEP_MONTHLY="3"`

This keeps, by default:

- 7 daily snapshots
- 4 weekly snapshots
- 3 monthly snapshots

### Repository check

The variable:

`RESTIC_CHECK_READ_DATA_SUBSET="1G"`

defines how much data is additionally read and verified during the regular
integrity check.

By default the data subset is 1 GiB.

### Restic log rotation

The variable:

`RESTIC_LOG_KEEP="10"`

defines how many Restic detail logs are kept per category.

By default the last 10 logs are kept.

## Mail configuration

The configuration for health and emergency messages is in:

`/etc/sixseven/mail.conf`

It defines the sender and recipient for the different notification
channels.

The following variables are used in particular:

### HEALTH_MAIL_FROM

Sender address for regular health reports.

### HEALTH_MAIL_TO

Recipient address for regular health reports.

### EMERGENCY_MAIL_FROM

Sender address of the external emergency channel.

For production emergency delivery, an address under a dedicated backup
subdomain (for example `backup.example.com`) is used.

This keeps the external delivery path separate from the main mail domain
(for example `example.com`).

### EMERGENCY_MAIL_TO

Recipient address for critical messages and recovery notifications.

The concrete production addresses and credentials are not stored in the Git
documentation.

## msmtp

Mail delivery is handled by `msmtp`.

The system-wide configuration is under:

`/etc/msmtprc`

Separate accounts exist for the regular and the external emergency mail
channel.

The regular channel is used for normal health reports and the weekly status
report.

The emergency channel uses an external SMTP server at an external web host
and is therefore independent of the local Mailcow installation.

The associated emergency account uses, as sender, an address under the
dedicated backup subdomain (for example `backup.example.com`).

The SMTP password of the emergency account is read from a separate password
file and is not stored directly in the `msmtp` configuration.

Production SMTP credentials must not be copied into Git.

## File permissions

Password files should be readable only by `root`.

The intended owner and permissions are:

`root:root`

with:

`0600`

Example for protecting a password file:

`chown root:root /etc/sixseven/<password-file>`

`chmod 600 /etc/sixseven/<password-file>`

Configuration files that contain sensitive values should also be accessible
only to the users that actually need them.

## Loading configuration manually

The shell-based configuration files are loaded by the scripts with `source`.

For a manual Restic test, for example, run:

`source /etc/sixseven/backup.conf`

Then:

`restic snapshots`

The password itself must not be printed on the command line.

To make sure Restic actually uses the password file and not a `RESTIC_PASSWORD`
variable that may still be present in the shell, run first:

`unset RESTIC_PASSWORD`

Then:

`source /etc/sixseven/backup.conf`

and:

`restic snapshots`

If the existing snapshots are shown, the repository can be opened
successfully with the configured password file.

## Runtime status

Runtime data are not under `/etc/sixseven/`, but under:

`/opt/sixseven/state/`

These files are created automatically by the scripts and must not be treated
as static configuration.

They include, among others:

- `backup.status`
- `maintenance.status`
- `health.status`
- `health-report.txt`
- `health-notification.status`
- `latest-snapshot.json`
- `restic.lock`

Status files are not versioned in the Git repository.

## Logs

Runtime logs are under:

`/opt/sixseven/logs/`

These files are also not versioned in the Git repository.

Restic additionally produces detail logs for individual operations such as
`forget` and `check`.

## Cron configuration

The production schedule is outside the Git repository, under:

`/etc/cron.d/sixseven`

The jobs run as `root`.

The current schedule is:

| Task | Schedule |
| --- | --- |
| Backup | daily at 02:00 |
| Restic maintenance | Sunday at 03:00 |
| Health monitoring | hourly |
| Weekly health report | Monday at 08:00 |

Changes to the cron schedule should be verified after saving by checking the
running cron service and the generated logs.

## Separation of code and configuration

The basic split is:

| Area | Path | Git |
| --- | --- | --- |
| Program code | `/opt/sixseven/` | yes |
| Documentation | `/opt/sixseven/docs/` | yes |
| Configuration | `/etc/sixseven/` | no |
| Passwords | `/etc/sixseven/` | no |
| Runtime status | `/opt/sixseven/state/` | no |
| Logs | `/opt/sixseven/logs/` | no |

This separation prevents production secrets or dynamic server data from
ending up in version control by accident.

## Security principles

The following principles apply to the configuration:

- No passwords in Git
- No production secrets in the documentation
- Password files with restrictive file permissions
- Keep program code and production configuration separate
- Do not pass passwords as command-line arguments
- Do not change existing Restic credentials uncontrolled
- Verify configuration changes with a manual function test
- Do not version status and log files
