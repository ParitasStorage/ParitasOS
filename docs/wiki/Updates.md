# Updates

**Settings › Update** shows new versions, and what is new in each under **Release Notes**. **Install this version** downloads it to the
USB drive, checks that the Paritas project signed it, and asks for a restart.

- Your files, shares and settings stay.
- **If the new version does not start, the server goes back** to the one before by
  itself, and tells you. You can also go back by hand: **Start the previous version
  instead**.
- Containers and virtual machines are stopped for the restart.

Update when the array is well: every disk there, no rebuild, no check. Read the notes of
the version first.

**No internet on the server?** Download the release's `.zip` on another computer, and use
**Install from a file**.

*Development versions* are test releases. Until 1.0.0 every release is one. From 0.9.10 on you are told of the
next one by itself while one runs; on 0.9.9, tick **Show development versions** for it. After 1.0.0, leave them off
on a server you rely on.
