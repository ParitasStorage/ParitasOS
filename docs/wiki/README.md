# The wiki

These pages are the wiki of ParitasOS, for all three repositories. They are
kept here, so that they are changed and reviewed with what they describe.
Start reading at [Home.md](Home.md).

They are published at <https://github.com/ParitasStorage/ParitasOS/wiki>. Publish after each
change here, and only from what is on `main`: what is changed there by hand is overwritten.

```sh
python tools/wiki/wiki.py                    # checks the links
git clone https://github.com/ParitasStorage/ParitasOS.wiki.git out/wiki
python tools/wiki/wiki.py export out/wiki
cd out/wiki && git add -A && git commit -m "From docs/wiki" && git push
```

The moving pictures in `images/` are filmed from the web page's demo, by
[`tools/pictures`](../../tools/pictures/README.md): when a page they show changes, they are filmed
again.

A page that is about something new in the web page or the command line is
changed in the same pull request. Its words (*Storage › Array › Assignment*) are
those on the page.
