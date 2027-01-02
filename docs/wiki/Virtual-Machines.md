# Virtual Machines

A whole computer inside the server, with Linux or Windows. The server's processor
must support it, and that must be on in the BIOS (*Intel VT-x* or *AMD-V/SVM*):
**VMs › VM Settings** says whether it is.

## Home Assistant, ready made

**VMs › Templates › Home Assistant** makes a machine with Home Assistant OS: its newest image is
downloaded (about 600 MB), checked against what its maker says it must be, and started. The machine's page then shows
the address it is at. This is the full Home Assistant, with add-ons and its own backups; the one under
**Docker › Templates** is the program alone.

- Give it 4 GB of memory if you can; 2 GB is the least.
- A Zigbee or Z-Wave stick: shut the machine down, and choose the stick under **Edit… › USB devices**.

*If its page does not come back after several power cuts:* Home Assistant OS counts starts that were
cut short, and after some it waits in a rescue mode. Open the machine's screen (**VMs**, then the
machine), press **Ctrl+D**, and it goes on as before. A [UPS](UPS-and-Power.md) spares you that.

## Make one yourself

1. Put the installer's `.iso` file into a share.
2. Turn virtual machines on in **VMs › VM Settings**, and choose the disk they lie on, or a [pool](Pools.md).
3. **VMs › Virtual Machines › Add VM…**: a name, processors, memory, the size of
   its disk, and the `.iso` in its CD drive. The disk takes only the room that is
   used.
4. Start it, and open its **Screen** on its page.

A system that comes as a ready-made disk, or a machine from
elsewhere (`.vmdk`, `.vdi`, `.vhdx`): put the file into a share, and choose it under **Copy its disk
from an image**. Unpack it first if it ends in `.xz` or `.zip`.

![A machine for Windows is named and added, started, and its screen shown](images/virtual-machine.webp)

**Windows** does not see the disk while it is being installed? Choose *Windows* as
what it runs when you make the machine. Windows 11 also asks for Secure Boot and a TPM:
a new machine for Windows has both, and one you made before gets them under **Edit… ›
Firmware**. Keep the machine's disk and its TPM together: they are in one folder.

**Guest tools** make shutting down cleanly work, and show the machine's address:
its page helps you to install them.

**VMs › Virtual Machines** shows how much of the server's processor and memory each takes now. The memory a
machine once used it keeps until it is shut down.

## Give it hardware

- **USB devices**, such as a Zigbee stick for Home Assistant: choose them in its
  settings. It has them while it runs.
- **PCI cards**, such as a graphics card: the board needs an IOMMU (*Intel VT-d* or
  *AMD IOMMU*), on in the BIOS.

## Its network

On the *local network* a machine gets its own address from your router, like any
computer. It and the server itself cannot reach each other that way: add a second
network card on the *private network* for that.
