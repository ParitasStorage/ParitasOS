# The wiki, staged

These pages are the wiki of ParitasOS, for all three repositories. They are
kept here, so that they are changed and reviewed with what they describe.
Start reading at [Home.md](Home.md).

**Not published yet:** the wiki goes live when the repository becomes public,
with 1.0.0. Then, once:

1. In the repository's *Settings › General*, turn on **Wikis**, and keep them
   to collaborators only, as changes are made here.
2. On the *Wiki* tab, make the first page (its text does not matter): GitHub
   makes the wiki's own repository then.
3. Publish, now and after each change here:

   ```sh
   python tools/wiki/wiki.py                    # checks the links
   git clone https://github.com/ParitasStorage/ParitasOS.wiki.git out/wiki
   python tools/wiki/wiki.py export out/wiki
   cd out/wiki && git add -A && git commit -m "From docs/wiki" && git push
   ```

A page that is about something new in the web page or the command line is
changed in the same pull request. Its words (*Storage › Assign Disks*) are
those on the page.
