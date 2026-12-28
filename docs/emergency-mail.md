# Emergency mail channel

## Purpose

The emergency mail channel is used for notifications about critical errors of
the mail server.

The channel is deliberately independent of the local Mailcow installation.

A notification can therefore, in principle, still be sent when Mailcow itself
or a service required for local mail delivery is down.

Typical use cases are:

- Failed Mailcow containers
- A newly detected critical error
- A change of an existing critical error state
- Recovery after a critical failure

Normal WARNING messages and the weekly health report are sent through the
regular mail path.

## Architecture

The emergency channel uses an external SMTP account at an external web host.

For emergency delivery, a dedicated subdomain is deliberately used:

`backup.example.com`

The production emergency sender uses an address under this subdomain.

The separation prevents the main domain `example.com` from having to be
treated as a local mail domain for the external delivery path.

The regular mail traffic for `example.com` therefore stays completely with the
own Mailcow installation.

Delivery is done directly from the server through `msmtp`.

The basic chain is:

sixseven health monitoring
→ `send-health-report.sh`
→ `msmtp`
→ external SMTP server
→ external recipient

Mailcow is not part of this transport path.

## Configuration

The general mail parameters are under:

`/etc/sixseven/mail.conf`

For the emergency channel, in particular, the following are used:

- `EMERGENCY_MAIL_FROM`
- `EMERGENCY_MAIL_TO`

The concrete production addresses are not documented in the Git repository.

The system-wide `msmtp` configuration is under:

`/etc/msmtprc`

A dedicated account for the emergency delivery exists there.

The connection to the external SMTP server uses:

- SMTP over port 465
- TLS
- SMTP authentication

The SMTP password is not stored directly in `/etc/msmtprc`.

It is in a separate password file under:

`/etc/sixseven/`

The password file must not be committed to Git and should be readable only by
`root`.

## Independence from Mailcow

The main purpose of the emergency channel is to not require Mailcow as a
transport path.

If, for example, a critical Mailcow container fails, the health logic can
still send a message through the external SMTP server.

The emergency channel still requires:

- A running operating system
- sixseven health monitoring
- Cron or a manual invocation
- `msmtp`
- Working DNS resolution
- Network access
- Reachability of the external SMTP server
- The external SMTP service

During a full server, network, or power failure, the server itself can no
longer send an emergency mail.

## Use by the health system

The notification logic is under:

`/opt/sixseven/bin/send-health-report.sh`

A critical health state is classified as ERROR.

On the first occurrence of an ERROR, an emergency message is sent
immediately.

The specific error state is additionally stored as a fingerprint.

This allows the notification logic to distinguish between an unchanged and a
changed critical state.

## Unchanged ERROR

If the specific ERROR state remains unchanged, the same emergency mail is not
sent again on the following hourly health runs.

This prevents an hourly repetition of identical alarm messages.

## Changed ERROR

If the critical state changes, a new emergency mail is sent immediately.

Example:

First a Mailcow container fails.

The system sends an emergency message.

Later another container fails, the overall status remains ERROR, but the
error fingerprint changes.

This triggers a further emergency message.

## Recovery

If a previously detected critical state is resolved, the notification logic
detects the transition from ERROR back to WARNING or SUCCESS.

A recovery message is then sent through the emergency channel.

Both the occurrence and the resolution of a critical problem are thereby
signaled.

## Notification state

The current state of the notification logic is stored under:

`/opt/sixseven/state/health-notification.status`

It stores, among others:

- Last health status
- Date of the last WARNING
- Last warning fingerprint
- Last error fingerprint
- Time of the last update

The file is managed automatically and should not be changed manually in
normal operation.

For targeted tests, it must be considered that a manual run of
`send-health-report.sh` can change this state.

## SPF

The emergency delivery uses the dedicated subdomain:

`backup.example.com`

For this subdomain, a separate SPF record authorizes the external delivery
path.

The main domain `example.com` therefore does not need additional
SPF authorization for the emergency delivery.

## DKIM

The emergency delivery does not require a DKIM signature.

If the aligned SPF mechanism authenticates the message, DMARC can be
satisfied without DKIM.

You may still add a DKIM signature for the emergency subdomain if you want an
additional layer of authentication.

## DMARC

DMARC for the emergency delivery is satisfied through SPF.

The envelope sender and the visible From header both use the emergency
subdomain. The SPF authentication is therefore aligned for DMARC.

The DMARC check is done based on the policy of your organization domain.
A correctly aligned SPF record should not require weakening that policy.

## External delivery

Before relying on the emergency channel, verify the full external delivery.

The following should be confirmed:

- DNS resolution of the external SMTP server
- TLS connection
- SMTP authentication
- Message handover to the external provider
- SPF check at the external recipient
- DMARC check at the external recipient
- Actual delivery at the intended external recipient

A successful SMTP exit code alone is not considered sufficient proof of
delivery.

For a full test, the message must actually arrive at the external recipient.

## Note on DNS caches

When changing SPF or other DNS entries, a receiving system may temporarily
still use a cached, older DNS state.

In such a case, an SPF failure can be observed even though the corrected SPF
record is already publicly resolvable. Restarting the receiving mail filter
can force it to re-evaluate the current DNS state.

Before making further DNS changes, therefore check:

- Which DNS record is actually delivered publicly
- Which resolver the receiving system uses
- Whether an older cached state still exists there

DNS entries should not be changed again based on a possibly stale cache
alone.

## Manual function test

The emergency channel can be tested directly with the configured `msmtp`
account, independently of Mailcow.

A clearly recognizable test message should be sent to the external recipient
configured under `EMERGENCY_MAIL_TO`.

After sending, two things must be checked:

1. `msmtp` completes the delivery successfully.
2. The message actually arrived at the external recipient.

If needed, the authentication results of the received message can additionally
be checked.

## Manual troubleshooting

For an SMTP test, `msmtp` can be used in debug mode.

Care must be taken not to put credentials into logs, screenshots, or the Git
documentation.

A successful SMTP dialogue up to the acceptance of the message first proves
only the handover to the SMTP provider.

For assessing the actual delivery, the headers of the received message can
additionally be examined.

Especially relevant are:

- `Received`
- `Return-Path`
- `Authentication-Results`
- `DKIM-Signature`
- SPF result
- DKIM result
- DMARC result

On a rejection by an external Mailcow recipient, the Rspamd log of the
receiving system can additionally be examined.

Especially relevant are the actually evaluated sender IP as well as the SPF,
DKIM, and DMARC symbols.

## Security principles

The following principles apply to the emergency channel:

- Do not store the SMTP password in Git
- Do not store the SMTP password in the documentation
- Keep the password file readable only by `root`
- Do not publish credentials in screenshots or debug output
- Do not extend DNS entries on suspicion
- Do not weaken DMARC to work around a wrongly authenticated delivery path
- Actually check external delivery after changes
- Test the emergency channel regularly

## Readiness of the channel

A working emergency channel should satisfy the following:

- External SMTP connection is established
- TLS is used
- SMTP authentication succeeds
- The message is handed over to the external provider
- The delivery path is independent of Mailcow
- Health integration, ERROR detection, the error fingerprint, and recovery
      detection all work
- SPF is aligned
- The DKIM status is documented
- DMARC is satisfied
- Delivery reaches the intended external recipient

Until these points are verified, the channel should not be treated as ready
for production use.

## Operating principle

The emergency channel is an additional failure notification and not a complete
external monitoring system.

Because the monitoring runs on the same server, it can no longer produce a
message when the entire server or its internet connection is fully down.

For the current operating scope, this residual risk is deliberately
accepted.

If a higher availability of the monitoring is required later, an additional
external monitoring outside the mail server would be the next step.
