//! `paritas-usb`: writes the Paritas OS to a USB stick (see
//! docs/adr/0005-os-image.md), from the build's zip (`paritas-<version>.zip`)
//! or its folder.
//!
//! - `paritas-usb list` shows the USB disks a stick could be written to.
//! - `paritas-usb write RELEASE DEVICE` makes a new stick: one FAT32
//!   partition labelled PARITAS on a GPT disk, with the release's files.
//!   `--config DIR` puts saved settings (a backed-up `config` folder) on it.
//! - `paritas-usb update RELEASE DEVICE` replaces the system on a Paritas
//!   stick, keeping its settings.
//!
//! Linux only for now; runs as root.

// Off Linux only the tests use the shared code.
#![cfg_attr(not(target_os = "linux"), allow(dead_code))]

use clap::{Parser, Subcommand};
use std::path::{Component, Path, PathBuf};
use std::process::ExitCode;

/// The stick's file system label, which the system finds it by.
const LABEL: &str = "PARITAS";
/// The folder of the user's settings, kept by updates.
const CONFIG: &str = "config";
/// Folders an update replaces.
const SYSTEM: [&str; 2] = ["EFI", "paritas"];
/// The largest disk taken for a stick without `--any-size`: anything
/// larger is more likely a data disk.
const MAX_STICK: u64 = 256 << 30;
/// The smallest stick taken: one sold as 16 GB (which holds a little
/// under 15 GiB), with room for a system, an update, the settings, and
/// Docker's data if it is kept on the stick.
const MIN_STICK: u64 = 14 << 30;

#[derive(Parser)]
#[command(
    name = "paritas-usb",
    version,
    about = "Writes the Paritas OS to a USB stick"
)]
struct Cli {
    #[command(subcommand)]
    command: Command,
}

#[derive(Subcommand)]
enum Command {
    /// List the USB disks a stick could be written to.
    List,
    /// Make a new Paritas stick. Destroys everything on DEVICE.
    Write {
        /// The release: paritas-<version>.zip, or its unzipped folder.
        release: PathBuf,
        /// The USB disk, e.g. /dev/sdb (see `paritas-usb list`).
        device: PathBuf,
        /// Saved settings to put on the stick: a copy of a stick's config folder.
        #[arg(long)]
        config: Option<PathBuf>,
        /// Do not ask before erasing DEVICE.
        #[arg(long)]
        yes: bool,
        /// Allow a disk larger than 256 GiB, or one not on USB.
        #[arg(long)]
        any_disk: bool,
    },
    /// Replace the system on a Paritas stick, keeping its settings.
    Update {
        /// The release: paritas-<version>.zip, or its unzipped folder.
        release: PathBuf,
        /// The stick, e.g. /dev/sdb.
        device: PathBuf,
    },
}

fn main() -> ExitCode {
    let cli = Cli::parse();
    let result = match cli.command {
        Command::List => sys::list(),
        Command::Write {
            release,
            device,
            config,
            yes,
            any_disk,
        } => sys::write(&release, &device, config.as_deref(), yes, any_disk),
        Command::Update { release, device } => sys::update(&release, &device),
    };
    match result {
        Ok(()) => ExitCode::SUCCESS,
        Err(e) => {
            eprintln!("paritas-usb: {e}");
            ExitCode::FAILURE
        }
    }
}

/// A whole disk, as `lsblk` reports it.
#[derive(Debug, Clone, PartialEq)]
struct Disk {
    path: String,
    size: u64,
    transport: String,
    removable: bool,
    model: String,
    /// Mounted file systems on it or its partitions.
    mounts: Vec<String>,
    /// Whether one of its partitions is labelled PARITAS.
    paritas: bool,
}

impl Disk {
    /// Why a stick should not be written to this disk, if it should not.
    fn refuse(&self, any_disk: bool) -> Option<String> {
        if !self.mounts.is_empty() {
            return Some(format!(
                "{} is in use (mounted at {})",
                self.path,
                self.mounts.join(", ")
            ));
        }
        if self.size < MIN_STICK {
            return Some(format!(
                "{} is too small ({}; a stick of 16 GB or more is needed)",
                self.path,
                size(self.size)
            ));
        }
        if any_disk {
            return None;
        }
        if self.transport != "usb" {
            return Some(format!(
                "{} is not a USB disk (--any-disk to use it anyway)",
                self.path
            ));
        }
        if self.size > MAX_STICK {
            return Some(format!(
                "{} is {}, large for a stick (--any-disk to use it anyway)",
                self.path,
                size(self.size)
            ));
        }
        None
    }
}

/// The disks in `lsblk -J -b -o PATH,SIZE,TRAN,RM,MODEL,TYPE,LABEL,MOUNTPOINTS` output.
fn parse_lsblk(json: &str) -> Result<Vec<Disk>, String> {
    let v: serde_json::Value = serde_json::from_str(json).map_err(|e| format!("lsblk: {e}"))?;
    let str_of = |d: &serde_json::Value, k: &str| d[k].as_str().unwrap_or("").trim().to_string();
    // Mount points and labels of a device and everything below it.
    fn walk(d: &serde_json::Value, mounts: &mut Vec<String>, labels: &mut Vec<String>) {
        if let Some(m) = d["mountpoints"].as_array() {
            mounts.extend(m.iter().filter_map(|m| m.as_str()).map(String::from));
        }
        if let Some(l) = d["label"].as_str() {
            labels.push(l.to_string());
        }
        for c in d["children"].as_array().into_iter().flatten() {
            walk(c, mounts, labels);
        }
    }
    let mut disks = Vec::new();
    for d in v["blockdevices"]
        .as_array()
        .ok_or("lsblk: no blockdevices")?
    {
        // Loop devices too, which --any-disk allows (for tests and for
        // writing an image file).
        if !matches!(d["type"].as_str(), Some("disk" | "loop")) {
            continue;
        }
        let (mut mounts, mut labels) = (Vec::new(), Vec::new());
        walk(d, &mut mounts, &mut labels);
        disks.push(Disk {
            path: str_of(d, "path"),
            size: d["size"].as_u64().unwrap_or(0),
            transport: str_of(d, "tran"),
            removable: d["rm"].as_bool().unwrap_or(false),
            model: str_of(d, "model"),
            mounts,
            paritas: labels.iter().any(|l| l == LABEL),
        });
    }
    Ok(disks)
}

fn size(bytes: u64) -> String {
    const UNITS: [&str; 5] = ["B", "KiB", "MiB", "GiB", "TiB"];
    let mut v = bytes as f64;
    let mut unit = 0;
    while v >= 1024.0 && unit < UNITS.len() - 1 {
        v /= 1024.0;
        unit += 1;
    }
    if unit == 0 {
        format!("{bytes} B")
    } else {
        format!("{v:.1} {}", UNITS[unit])
    }
}

/// Where a release file goes on the stick: its path in the zip without the
/// top `paritas-<version>/` folder. None for folders and anything unsafe
/// (absolute paths, `..`).
fn stick_path(name: &str) -> Option<PathBuf> {
    let path = Path::new(name);
    let mut parts = path.components();
    match parts.next() {
        Some(Component::Normal(top)) if top.to_string_lossy().starts_with("paritas-") => {}
        _ => return None,
    }
    let rest: PathBuf = parts
        .map(|c| match c {
            Component::Normal(p) => Some(p),
            _ => None,
        })
        .collect::<Option<_>>()?;
    (!rest.as_os_str().is_empty() && !name.ends_with('/')).then_some(rest)
}

/// Whether a release file belongs to what `update` replaces (not settings).
fn is_system(path: &Path) -> bool {
    matches!(path.components().next(), Some(Component::Normal(top))
        if SYSTEM.iter().any(|s| top.eq_ignore_ascii_case(s)))
}

#[cfg(target_os = "linux")]
mod sys {
    use super::*;
    use std::fs;
    use std::io::{self, BufRead, Write};
    use std::process::{Command, Stdio};

    fn run(program: &str, args: &[&str]) -> Result<String, String> {
        let out = Command::new(program)
            .args(args)
            .stdin(Stdio::null())
            .output()
            .map_err(|e| format!("{program}: {e}"))?;
        if !out.status.success() {
            return Err(format!(
                "{program} {}: {}",
                args.join(" "),
                String::from_utf8_lossy(&out.stderr).trim()
            ));
        }
        Ok(String::from_utf8_lossy(&out.stdout).into_owned())
    }

    fn disks() -> Result<Vec<Disk>, String> {
        parse_lsblk(&run(
            "lsblk",
            &[
                "-J",
                "-b",
                "-o",
                "PATH,SIZE,TRAN,RM,MODEL,TYPE,LABEL,MOUNTPOINTS",
            ],
        )?)
    }

    fn disk(device: &Path) -> Result<Disk, String> {
        let device = fs::canonicalize(device).map_err(|e| format!("{}: {e}", device.display()))?;
        disks()?
            .into_iter()
            .find(|d| Path::new(&d.path) == device)
            .ok_or_else(|| {
                format!(
                    "{} is not a whole disk (give /dev/sdX, not a partition)",
                    device.display()
                )
            })
    }

    fn root() -> Result<(), String> {
        if run("id", &["-u"])?.trim() != "0" {
            return Err("run as root".into());
        }
        Ok(())
    }

    pub fn list() -> Result<(), String> {
        let disks: Vec<_> = disks()?
            .into_iter()
            .filter(|d| d.transport == "usb")
            .collect();
        if disks.is_empty() {
            println!("no USB disks found");
            return Ok(());
        }
        println!("{:<12} {:>10}  {:<24} NOTE", "DEVICE", "SIZE", "MODEL");
        for d in disks {
            let note = if d.paritas {
                "Paritas stick".to_string()
            } else {
                d.refuse(false)
                    .map(|r| r.replacen(&format!("{} ", d.path), "", 1))
                    .unwrap_or_default()
            };
            println!(
                "{:<12} {:>10}  {:<24} {note}",
                d.path,
                size(d.size),
                d.model
            );
        }
        Ok(())
    }

    /// The release's files: (path on the stick, contents reader).
    enum Release {
        Zip(zip::ZipArchive<fs::File>),
        Dir(PathBuf),
    }

    impl Release {
        fn open(path: &Path) -> Result<Release, String> {
            let err = |e: &dyn std::fmt::Display| format!("{}: {e}", path.display());
            if path.is_dir() {
                if !path.join("paritas/filesystem.squashfs").is_file() {
                    return Err(err(
                        &"not a Paritas release (no paritas/filesystem.squashfs)",
                    ));
                }
                return Ok(Release::Dir(path.to_path_buf()));
            }
            let zip = zip::ZipArchive::new(fs::File::open(path).map_err(|e| err(&e))?)
                .map_err(|e| err(&e))?;
            let has_system = zip
                .file_names()
                .filter_map(|name| stick_path(&name.ok()?))
                .any(|p| p == Path::new("paritas/filesystem.squashfs"));
            if !has_system {
                return Err(err(
                    &"not a Paritas release (no paritas/filesystem.squashfs)",
                ));
            }
            Ok(Release::Zip(zip))
        }

        /// Copies the release's files under `to`, those `keep` accepts.
        fn copy(&mut self, to: &Path, keep: impl Fn(&Path) -> bool) -> Result<(), String> {
            match self {
                Release::Dir(dir) => copy_dir(dir, dir, to, &keep),
                Release::Zip(zip) => {
                    for i in 0..zip.len() {
                        let mut file = zip.by_index(i).map_err(|e| e.to_string())?;
                        let name = file.name().map_err(|e| e.to_string())?.into_owned();
                        let Some(rel) = stick_path(&name) else {
                            continue;
                        };
                        if !keep(&rel) {
                            continue;
                        }
                        put(&to.join(&rel), &mut file)?;
                    }
                    Ok(())
                }
            }
        }
    }

    fn copy_dir(
        base: &Path,
        dir: &Path,
        to: &Path,
        keep: &dyn Fn(&Path) -> bool,
    ) -> Result<(), String> {
        let entries = fs::read_dir(dir).map_err(|e| format!("{}: {e}", dir.display()))?;
        for entry in entries {
            let path = entry.map_err(|e| e.to_string())?.path();
            if path.is_dir() {
                copy_dir(base, &path, to, keep)?;
                continue;
            }
            let rel = path.strip_prefix(base).expect("under base");
            if keep(rel) {
                let mut f =
                    fs::File::open(&path).map_err(|e| format!("{}: {e}", path.display()))?;
                put(&to.join(rel), &mut f)?;
            }
        }
        Ok(())
    }

    /// Writes a file through a temporary name, so a file is either the old
    /// or the new one.
    fn put(path: &Path, from: &mut dyn io::Read) -> Result<(), String> {
        let err = |e: io::Error| format!("{}: {e}", path.display());
        if let Some(dir) = path.parent() {
            fs::create_dir_all(dir).map_err(err)?;
        }
        let tmp = path.with_extension("paritas-new");
        let mut f = fs::File::create(&tmp).map_err(err)?;
        io::copy(from, &mut f).map_err(err)?;
        f.sync_all().map_err(err)?;
        fs::rename(&tmp, path).map_err(err)
    }

    /// Copies a settings folder into the stick's config folder.
    fn copy_config(from: &Path, to: &Path) -> Result<(), String> {
        if !from.is_dir() {
            return Err(format!("{}: not a folder", from.display()));
        }
        copy_dir(from, from, &to.join(CONFIG), &|_| true)
    }

    /// The stick mounted at a temporary folder while it lives.
    struct Mounted(PathBuf);

    impl Mounted {
        fn new(partition: &str) -> Result<Mounted, String> {
            let dir = std::env::temp_dir().join(format!("paritas-usb-{}", std::process::id()));
            fs::create_dir_all(&dir).map_err(|e| format!("{}: {e}", dir.display()))?;
            if let Err(e) = run("mount", &["-t", "vfat", partition, &dir.to_string_lossy()]) {
                let _ = fs::remove_dir(&dir);
                return Err(e);
            }
            Ok(Mounted(dir))
        }

        fn finish(self) -> Result<(), String> {
            let r = run("umount", &[&self.0.to_string_lossy()]).map(|_| ());
            let _ = fs::remove_dir(&self.0);
            std::mem::forget(self);
            r
        }
    }

    impl Drop for Mounted {
        fn drop(&mut self) {
            let _ = run("umount", &[&self.0.to_string_lossy()]);
            let _ = fs::remove_dir(&self.0);
        }
    }

    /// The partition labelled PARITAS on a disk.
    fn paritas_partition(disk: &str) -> Result<String, String> {
        let out = run("lsblk", &["-n", "-l", "-o", "PATH,LABEL", disk])?;
        out.lines()
            .filter_map(|l| l.split_once(' '))
            .find(|(_, label)| label.trim() == LABEL)
            .map(|(path, _)| path.to_string())
            .ok_or_else(|| format!("{disk} is not a Paritas stick (no partition labelled {LABEL})"))
    }

    pub fn write(
        release: &Path,
        device: &Path,
        config: Option<&Path>,
        yes: bool,
        any_disk: bool,
    ) -> Result<(), String> {
        root()?;
        let mut files = Release::open(release)?;
        let disk = disk(device)?;
        if let Some(why) = disk.refuse(any_disk) {
            return Err(why);
        }
        // Before anything is erased: a disk wiped and not written is lost.
        let missing = missing_programs(&WRITE_NEEDS);
        if !missing.is_empty() {
            return Err(format!(
                "{} not found: install {} first (util-linux, fdisk, dosfstools); nothing \
                 was changed",
                missing.join(", "),
                if missing.len() == 1 { "it" } else { "them" }
            ));
        }
        if !yes {
            print!(
                "Erase {} ({}, {}) and write Paritas to it? Type yes: ",
                disk.path,
                disk.model,
                size(disk.size)
            );
            io::stdout().flush().ok();
            let mut answer = String::new();
            io::stdin()
                .lock()
                .read_line(&mut answer)
                .map_err(|e| e.to_string())?;
            if answer.trim() != "yes" {
                return Err("not erased".into());
            }
        }
        println!("partitioning {}", disk.path);
        let _ = run("wipefs", &["-a", &disk.path]);
        // One EFI system partition over the whole disk, from 1 MiB.
        let mut sfdisk = Command::new("sfdisk")
            .args(["-q", "-w", "always", &disk.path])
            .stdin(Stdio::piped())
            .stdout(Stdio::null())
            .stderr(Stdio::piped())
            .spawn()
            .map_err(|e| format!("sfdisk: {e}"))?;
        sfdisk
            .stdin
            .take()
            .expect("piped")
            .write_all(
                format!("label: gpt\nstart=2048, type=C12A7328-F81F-11D2-BA4B-00A0C93EC93B, name=\"{LABEL}\"\n")
                    .as_bytes(),
            )
            .map_err(|e| format!("sfdisk: {e}"))?;
        let out = sfdisk
            .wait_with_output()
            .map_err(|e| format!("sfdisk: {e}"))?;
        if !out.status.success() {
            return Err(format!(
                "sfdisk: {}",
                String::from_utf8_lossy(&out.stderr).trim()
            ));
        }
        let _ = run("udevadm", &["settle"]);
        let partition = run("lsblk", &["-n", "-l", "-o", "PATH,TYPE", &disk.path])?
            .lines()
            .filter_map(|l| l.split_once(' '))
            .find(|(_, t)| t.trim() == "part")
            .map(|(p, _)| p.to_string())
            .ok_or("the new partition did not appear")?;
        println!("formatting {partition}");
        run("mkfs.vfat", &["-F", "32", "-n", LABEL, &partition])?;
        let stick = Mounted::new(&partition)?;
        println!("copying the system");
        files.copy(&stick.0, |_| true)?;
        if let Some(config) = config {
            println!("copying settings from {}", config.display());
            copy_config(config, &stick.0)?;
        }
        println!("finishing (writing everything out)");
        stick.finish()?;
        println!("done: {} is a Paritas stick", disk.path);
        Ok(())
    }

    pub fn update(release: &Path, device: &Path) -> Result<(), String> {
        root()?;
        let mut files = Release::open(release)?;
        let disk = disk(device)?;
        if !disk.mounts.is_empty() {
            return Err(format!(
                "{} is mounted (at {}); a running Paritas system updates its own stick another way",
                disk.path,
                disk.mounts.join(", ")
            ));
        }
        let stick = Mounted::new(&paritas_partition(&disk.path)?)?;
        let old = fs::read_to_string(stick.0.join("paritas/version")).unwrap_or_default();
        println!(
            "replacing the system (was {})",
            old.trim().if_empty("unknown")
        );
        files.copy(&stick.0, is_system)?;
        println!("finishing (writing everything out)");
        stick.finish()?;
        println!("done: settings kept");
        Ok(())
    }

    trait IfEmpty {
        fn if_empty<'a>(&'a self, other: &'a str) -> &'a str;
    }
    impl IfEmpty for str {
        fn if_empty<'a>(&'a self, other: &'a str) -> &'a str {
            if self.is_empty() { other } else { self }
        }
    }
}

#[cfg(not(target_os = "linux"))]
mod sys {
    use std::path::Path;
    const ONLY: &str = "only Linux is supported yet: on other systems, write paritas-<version>.img with Rufus, Etcher or dd";
    pub fn list() -> Result<(), String> {
        Err(ONLY.into())
    }
    pub fn write(_: &Path, _: &Path, _: Option<&Path>, _: bool, _: bool) -> Result<(), String> {
        Err(ONLY.into())
    }
    pub fn update(_: &Path, _: &Path) -> Result<(), String> {
        Err(ONLY.into())
    }
}

/// The programs `write` runs, checked before it erases anything.
#[cfg_attr(not(target_os = "linux"), allow(dead_code))]
const WRITE_NEEDS: [&str; 6] = [
    "wipefs",
    "sfdisk",
    "mkfs.vfat",
    "udevadm",
    "mount",
    "umount",
];

/// Those of `programs` not found on the `PATH`.
#[cfg_attr(not(target_os = "linux"), allow(dead_code))]
fn missing_programs<'a>(programs: &[&'a str]) -> Vec<&'a str> {
    let path = std::env::var_os("PATH").unwrap_or_default();
    programs
        .iter()
        .filter(|p| !std::env::split_paths(&path).any(|d| d.join(p).is_file()))
        .copied()
        .collect()
}

#[cfg(test)]
mod tests {
    use super::*;

    const LSBLK: &str = r#"{"blockdevices":[
      {"path":"/dev/sda","size":42949672960,"tran":"sata","rm":false,"model":"Virtual Disk","type":"disk","label":null,"mountpoints":[null],
       "children":[{"path":"/dev/sda2","size":1,"tran":null,"rm":false,"model":null,"type":"part","label":null,"mountpoints":["/"]}]},
      {"path":"/dev/sdb","size":16008609792,"tran":"usb","rm":true,"model":"Cruzer Blade    ","type":"disk","label":null,"mountpoints":[null],
       "children":[{"path":"/dev/sdb1","size":1,"tran":null,"rm":true,"model":null,"type":"part","label":"PARITAS","mountpoints":[null]}]},
      {"path":"/dev/sdc","size":4000787030016,"tran":"usb","rm":false,"model":"Elements","type":"disk","label":null,"mountpoints":[null]},
      {"path":"/dev/sdd","size":32017047552,"tran":"usb","rm":true,"model":"Stick","type":"disk","label":null,"mountpoints":[null],
       "children":[{"path":"/dev/sdd1","size":1,"tran":null,"rm":true,"model":null,"type":"part","label":"DATA","mountpoints":["/media/stick"]}]},
      {"path":"/dev/sr0","size":1073741312,"tran":"sata","rm":true,"model":"DVD","type":"rom","label":null,"mountpoints":[null]},
      {"path":"/dev/loop0","size":17179869184,"tran":null,"rm":false,"model":null,"type":"loop","label":null,"mountpoints":[null]}
    ]}"#;

    #[test]
    fn disks() {
        let d = parse_lsblk(LSBLK).unwrap();
        assert_eq!(d.len(), 5, "the DVD drive is not a disk");
        assert!(d[4].refuse(false).unwrap().contains("not a USB disk"));
        assert_eq!(d[4].refuse(true), None);
        assert_eq!(d[0].mounts, ["/"]);
        assert!(d[0].refuse(false).unwrap().contains("in use"));
        assert!(
            d[0].refuse(true).unwrap().contains("in use"),
            "never the system disk"
        );
        assert_eq!(d[1].model, "Cruzer Blade");
        assert!(d[1].paritas && d[1].removable && d[1].mounts.is_empty());
        assert_eq!(d[1].refuse(false), None);
        assert!(d[2].refuse(false).unwrap().contains("large for a stick"));
        assert_eq!(d[2].refuse(true), None);
        assert!(d[3].refuse(true).unwrap().contains("/media/stick"));
        assert!(!d[3].paritas);
        let small = Disk {
            size: 8 << 30,
            ..parse_lsblk(LSBLK).unwrap().remove(1)
        };
        assert!(small.refuse(true).unwrap().contains("16 GB"));
    }

    #[test]
    fn programs_are_looked_for() {
        assert_eq!(
            missing_programs(&["no-such-program-paritas"]),
            ["no-such-program-paritas"]
        );
    }

    #[test]
    fn zip_paths() {
        assert_eq!(
            stick_path("paritas-0.1.0/paritas/vmlinuz"),
            Some("paritas/vmlinuz".into())
        );
        assert_eq!(
            stick_path("paritas-0.1.0/EFI/BOOT/BOOTX64.EFI"),
            Some("EFI/BOOT/BOOTX64.EFI".into())
        );
        assert_eq!(stick_path("paritas-0.1.0/"), None);
        assert_eq!(stick_path("paritas-0.1.0/EFI/"), None);
        assert_eq!(stick_path("paritas-0.1.0/../etc/passwd"), None);
        assert_eq!(stick_path("/paritas-0.1.0/x"), None);
        assert_eq!(stick_path("other/x"), None);
        assert!(is_system(Path::new("EFI/BOOT/grubx64.efi")));
        assert!(is_system(Path::new("paritas/filesystem.squashfs")));
        assert!(!is_system(Path::new("config/README.txt")));
    }

    #[test]
    fn sizes() {
        assert_eq!(size(512), "512 B");
        assert_eq!(size(16008609792), "14.9 GiB");
    }
}
