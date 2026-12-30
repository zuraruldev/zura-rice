use std::{
    fs,
    path::Path,
    process::{Command, Output},
};
use tempfile::tempdir;

fn invoke(home: &Path, args: &[&str]) -> Output {
    Command::new(env!("CARGO_BIN_EXE_zura-thumbnails"))
        .current_dir(home)
        .env("HOME", home)
        .env_remove("XDG_CACHE_HOME")
        .args(args)
        .output()
        .unwrap()
}

#[test]
fn rejects_bad_flags_and_missing_paths() {
    let tmp = tempdir().unwrap();
    for args in [
        &[][..],
        &["-d"],
        &["--bad"],
        &["-d", ".", "-s", "none"],
        &["--file", "missing.png"],
        &["--directory", "missing"],
        &["-f", "a", "-d", "b"],
        &["--size"],
    ] {
        let out = invoke(tmp.path(), args);
        assert!(!out.status.success(), "{args:?}");
        assert!(!out.stderr.is_empty());
    }
}

#[test]
fn respects_sizes_and_skips_irrelevant_files() {
    let tmp = tempdir().unwrap();
    let root = tmp.path();
    fs::write(root.join("a b.ppm"), b"P3\n1 1\n255\n128 0 0\n").unwrap();
    fs::write(root.join(".hidden.png"), b"skip").unwrap();
    fs::create_dir(root.join("album.png")).unwrap();
    let empty = invoke(root, &["-d", ".", "--machine_progress"]);
    assert!(empty.status.success() && empty.stdout.is_empty());
    fs::write(
        root.join("a b.png"),
        include_bytes!("../../../assets/images/default_wallpaper.png"),
    )
    .unwrap();
    for (size, edge) in [
        ("normal", 128u32),
        ("large", 256),
        ("x-large", 512),
        ("xx-large", 1024),
    ] {
        let out = invoke(
            root,
            &["--file", "a b.png", "--size", size, "--machine_progress"],
        );
        assert!(out.status.success(), "{:?}", out);
        assert!(
            String::from_utf8(out.stdout)
                .unwrap()
                .starts_with("PROGRESS 1/1 FILE ")
        );
        let dir = root.join(".cache/thumbnails").join(size);
        let file = fs::read_dir(dir).unwrap().next().unwrap().unwrap().path();
        let data = fs::read(file).unwrap();
        assert_eq!(&data[16..20], &edge.to_be_bytes());
        assert_eq!(&data[20..24], &(edge * 9 / 16).to_be_bytes());
    }
}

#[test]
fn same_cache_for_parent_components_and_corrupt_files_recover() {
    let temp = tempdir().unwrap();
    let root = temp.path();
    fs::create_dir(root.join("sub")).unwrap();
    fs::write(
        root.join("preview.png"),
        include_bytes!("../../../assets/images/default_wallpaper.png"),
    )
    .unwrap();
    for name in ["preview.png", "sub/../preview.png"] {
        assert!(invoke(root, &["-f", name]).status.success());
    }
    let dir = root.join(".cache/thumbnails/normal");
    assert_eq!(fs::read_dir(&dir).unwrap().count(), 1);
    let cached = fs::read_dir(dir).unwrap().next().unwrap().unwrap().path();
    fs::write(&cached, "not an image").unwrap();
    assert!(invoke(root, &["-f", "preview.png"]).status.success());
    assert!(fs::read(cached).unwrap().starts_with(b"\x89PNG"));
    fs::write(root.join("preview.png"), "invalid image").unwrap();
    let result = invoke(root, &["-d", ".", "-s", "large", "--machine_progress"]);
    assert!(!result.status.success());
    assert_eq!(result.stdout, b"PROGRESS 1/1\n");
}
