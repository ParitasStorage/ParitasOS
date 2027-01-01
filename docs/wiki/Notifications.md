# Notifications

The bell shows what happened. **Settings › Notification Delivery** sends it to you:

- **Email**, through your mail provider's server. Many providers want an *app
  password* made for this, not your own.
- **Push services**: ntfy, Gotify, Pushover, Telegram, Discord, Slack, or a webhook.
- **Syslog**: a server in your network that collects the logs of all your devices, over UDP or TCP.

Choose **Send a test**. If you never set this up, you learn of a failed disk when the
second one fails.

| Level | Examples | What to do |
| --- | --- | --- |
| Alert | A disk failed; the array is unprotected; the power is out | Act today. |
| Warning | A disk's health got worse; a disk fills up | Look at it this week. |
| Info | A rebuild or check finished; an update is there | Nothing. |

**Quiet hours**, on the same page, keep everything but alerts back until they end, so that a
finished parity check does not wake you. A **daily summary** sends the information of a day
together, at a time you choose. Alerts are always sent at once.
