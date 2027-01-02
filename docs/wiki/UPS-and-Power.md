# UPS and Power

A UPS is a battery between the wall and the server. It bridges short power cuts, and
gives the server time to shut down cleanly in long ones.

## Set it up

1. Plug the server into the UPS, and connect the UPS's **data cable** to a USB port of
   the server. Without it, the server does not know that the power is out.
2. Open **Settings › UPS** and choose **Turn On**. The page shows the model, the
   battery and how long it lasts.

If the UPS is connected to another computer that shares it (many NAS systems can),
choose *To another computer*, and give its address.

## When it shuts down

At whichever comes first: the battery is down to 40%, or lasts only 5 minutes more.
You can change both, and add a time without power. If you run virtual machines or many
containers, leave it more time: they are stopped first.

You are told when the power goes and comes back, and when the battery is worn out.
**Batteries last three to five years.**

## Turn the server off

Do not switch it off at its button or the plug while it works. Choose **Quick Actions** at the top of any page, then **Shut Down…** or **Reboot…**.

Containers and virtual machines are stopped, then the array, which can take some minutes. The page stops answering
before the server is off: wait until its light is out. **Reboot…** turns it off and on again. Both are on **Settings › System**, too.

## Turning on again

Set the BIOS to start when the power comes back (often *Restore on AC Power Loss*). If
the power is back before the UPS is empty, the server stays off: press its button.

A server with [encrypted disks](Encryption.md) then waits for its passphrase: no share, container or virtual machine runs before that.

## Without a UPS

Paritas is built to survive a power cut. After one, it recomputes parity only where
something was being written, by itself. A file being written at that moment can still be
cut short, so [turn the server off](#turn-the-server-off) properly, not at the
switch.
