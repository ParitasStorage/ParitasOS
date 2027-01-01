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

## The drawing in the README

`docs/images/architecture-light.svg` and `-dark.svg` show how the parts fit together. They are drawn by
`architecture.mjs`, which has all their words, and says how what is not released yet is marked:

```sh
node tools/pictures/architecture.mjs
```
