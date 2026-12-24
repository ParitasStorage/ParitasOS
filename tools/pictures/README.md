# The moving pictures

`docs/wiki/images/*.webp`, in the README and the wiki, are filmed from the web page's demo in a
real browser, so that all they show is made up and they can be made again when the page changes:

```sh
(cd runtime && cargo build -p paritas-cli)
node tools/pictures/make.mjs              # all of them, about ten minutes
node tools/pictures/make.mjs new-share    # one
```

It needs Node 22 or later, Chrome, Chromium or Edge, and Python with Pillow. What is filmed is in
`scenes.mjs`: a scene goes to its page (`before`), then clicks, types and chooses (`film`). Look at
each film before it is committed, and give it words for those who cannot see it (its alt text).
