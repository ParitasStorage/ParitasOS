# The static demo

`demo/index.html` is the web page with a made-up server, as one file: it opens in any browser,
from a folder or any web server, without Paritas running anywhere.

Once the repository is public, the *Demo* workflow puts it on GitHub Pages, at
<https://paritasstorage.github.io/ParitasOS/>, whenever it changes on `main`.

It is made from the runtime's page and its demo (`paritas web --demo`), never changed by hand:

```sh
(cd runtime && cargo build -p paritas-cli)
node tools/demo/make.mjs     # about three minutes
node --test tools/demo/test.mjs
```

It needs Node 22 or later, and Chrome, Chromium or Edge. `make.mjs` opens every page of the demo in
a browser, and records what the server answers. In the file, `static.js` gives these answers.
Times are kept as how long ago they were. What would change something is refused, in words; logging
out and in works (the password is `demo`). A policy in the file forbids it to load or send anything.

Make it again when the web page changes: the test says when it is out of date. The full demo, in
which everything can be tried, is `paritas web --demo`.
