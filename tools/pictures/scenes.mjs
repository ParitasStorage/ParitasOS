// What is filmed: the README's look around, and for the wiki what its pages
// explain. Each scene is a demo of its own, so none depends on another.
import { sleep } from '../../runtime/tools/web-tests/browser.mjs';

const menu = (route) => `#menu a[data-route="${route}"]`;

// The demo begins with a disk missing: with that replaced, and rebuilt.
async function whole(d) {
  await d.js('post("/api/replace", { member: "disk3", disk: "/dev/sdg" }).then(() => 1)');
  await d.until('lastStatus.status.members.every((m) => m.state === "active")', 'the demo is whole', 150000);
}

export const scenes = {
  // A look around: a healthy server, its disks, shares, apps and machines.
  tour: {
    menu: true,
    async before(d) {
      await whole(d);
      await d.go('dashboard');
      await sleep(600);
    },
    async film(f) {
      await f.shot(1400);
      await f.click('[data-view="chassis"]', null, 1500);
      await f.click(menu('storage'), null, 1500);
      await f.click(menu('shares'), 'document.querySelectorAll("#shares tr").length > 1', 1400);
      await f.click('[data-group="docker"] .group-button', null, 300);
      await f.click(menu('docker/templates'), 'document.querySelectorAll(".docker-template").length > 5', 1400);
      await f.click('[data-group="vms"] .group-button', null, 300);
      await f.click(menu('vms'), '!document.getElementById("vm-add").hidden', 1400);
      await f.click(menu('dashboard'), null, 500);
    },
  },

  'new-share': {
    async before(d) {
      await d.go('shares');
      await d.until('!document.getElementById("share-new").hidden');
    },
    async film(f) {
      await f.shot(900);
      await f.click('#share-new', 'document.getElementById("share-dialog").open');
      await f.type('share-name', 'photos');
      await f.choose('#share-smb', 'Private');
      await f.choose('#share-access select', 'Read and write');
      await f.click('#share-submit', '!document.getElementById("share-dialog").open && /photos/.test(document.getElementById("shares").innerText)');
    },
  },

  'recycle-bin': {
    async before(d) {
      await d.go('shares');
      await d.until('/recycle bin/.test(document.getElementById("shares").innerText)');
    },
    async film(f) {
      await f.shot(900);
      await f.click(['#shares a', 'recycle bin'], '!document.getElementById("fb-empty-bin").hidden', 900);
      await f.click('#fb-list input[type=checkbox]', '!document.querySelector("[data-fb-act=putback]").hidden');
      await f.click('[data-fb-act="putback"]', '/put back/.test(document.body.innerText)');
    },
  },

  snapshots: {
    async before(d) {
      await d.go('shares');
      await d.until('document.querySelector("[data-share-snapshots=media]")');
      // Its file is in the folder shown first, as a deleted one is found.
      await d.js('window.addEventListener("hashchange", () => { if (/^#\\/files\\/snapshots%2Fmedia\\/[^/]*$/.test(location.hash)) setTimeout(() => { location.hash += "/photos/2024"; }, 900); })');
    },
    async film(f) {
      await f.shot(900);
      await f.click('[data-share-snapshots=media]', 'document.querySelectorAll("#snapshots-rows tr").length > 5', 1400);
      await f.click(['#snapshots-rows a', 'Open'], '/before-the-storm/.test(document.getElementById("fb-list").innerText)', 1000);
      await f.click('#fb-list [data-index="0"] input[type=checkbox]', '!document.querySelector("[data-fb-act=putback]").hidden');
      await f.click('[data-fb-act="putback"]', '/photos/.test(document.getElementById("fb-queue").innerText)', 1500);
    },
  },

  'add-disk': {
    async before(d) {
      await whole(d);
      await d.go('storage/assign');
      await d.until('[...document.querySelectorAll("#assign-slots select")].some((s) => !s.disabled)');
    },
    async film(f) {
      await f.shot(1100);
      await f.choose('#assign-slots select[data-assign-new=data]', 'Demo HDD 10TB');
      await f.click('#assign-apply', '/Folding/.test(document.getElementById("assign-slots").innerText)', 1000);
      await f.lapse(8, 900, 260);
    },
  },

  // Storage › Actions: a guide, from which disk to its rebuilding.
  guide: {
    async before(d) {
      await d.go('storage/actions');
      await d.until('document.querySelectorAll("#actions-body .card").length === 6');
    },
    async film(f) {
      await f.shot(1300);
      await f.click(['a.card', 'Replace a Failing Disk'], 'document.querySelector("#actions-body input[type=radio]")', 1300);
      await f.click('#actions-body input[value="disk 3"]', 'document.querySelector("#guide-disk option[value=\\"/dev/sdg\\"]")', 1000);
      await f.choose('#guide-disk', '/dev/sdg', 900);
      await f.click(['button', 'Rebuild onto It'], 'document.querySelector(".guide progress")', 900);
      await f.lapse(14, 900, 200);
    },
  },

  'replace-disk': {
    async before(d) {
      await d.go('storage');
      await d.until('document.querySelector("[data-member]")');
    },
    async film(f) {
      await f.shot(1100);
      await f.click(['button', 'Replace…'], 'document.getElementById("replace-dialog").open && document.querySelector("#replace-disks input:not([disabled])")', 900);
      await f.click('#replace-disks input:not([disabled])', null, 500);
      await f.click('#replace-confirm', null, 400);
      await f.click('#replace-submit', '!document.getElementById("replace-dialog").open', 900);
      await f.lapse(14, 900, 200);
    },
  },

  'larger-disk': {
    async before(d) {
      await whole(d);
      await d.go('storage/assign');
      await d.until('document.querySelector("[data-assign-change]")');
    },
    async film(f) {
      await f.shot(1100);
      await f.click('[data-assign-change]', 'document.getElementById("assign-change-disk")', 600);
      await f.choose('#assign-change-disk', '10TB');
      await f.click('#assign-apply', 'lastStatus.status.changing', 900);
      await f.lapse(14, 1500, 200);
    },
  },

  'docker-app': {
    async before(d) {
      await d.go('docker/templates');
      await d.until('document.querySelectorAll(".docker-template").length > 5');
    },
    async film(f) {
      await f.shot(900);
      await f.type('docker-templates-filter', 'home');
      await f.click('.docker-template', 'document.getElementById("docker-template-dialog").open', 1300);
      await f.click('#docker-template-submit', '!document.getElementById("docker-template-dialog").open', 1200);
    },
  },

  'virtual-machine': {
    async before(d) {
      await d.go('vms');
      await d.until('!document.getElementById("vm-add").hidden');
    },
    async film(f) {
      await f.shot(900);
      await f.click('#vm-add', 'document.getElementById("vm-edit-dialog").open', 700);
      await f.type('vm-edit-name', 'desktop');
      await f.choose('#vm-edit-os', 'Windows');
      await f.click('#vm-edit-submit', 'location.hash.endsWith("/desktop") && document.querySelector("#vm-actions button")', 900);
      await f.click(['#vm-actions button', 'Start'], '/running/i.test(document.getElementById("vm-badge").innerText)', 900);
      await f.to('#vm-canvas');
      await f.lapse(10, 250, 160);
    },
  },
};
