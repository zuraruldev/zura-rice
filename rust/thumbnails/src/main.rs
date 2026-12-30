#![forbid(unsafe_code)]

mod thumbnail;

use signal_hook::{
    consts::{SIGINT, SIGTERM},
    flag,
};
use std::{
    env, fs,
    io::{self, Write},
    path::{Path, PathBuf},
    process::ExitCode,
    sync::{
        Arc,
        atomic::{AtomicBool, AtomicUsize, Ordering},
        mpsc,
    },
    thread,
};
use thumbnail::Cache;

const WORKERS: usize = 2;
const USAGE: &str = "usage: zura-thumbnails [--size normal|large|x-large|xx-large] [--machine_progress] (--directory DIR | --file FILE)";

enum Input {
    Folder(PathBuf),
    File(PathBuf),
}
struct Options {
    input: Input,
    size: String,
    progress: bool,
}

fn options() -> io::Result<Options> {
    let mut args = env::args_os().skip(1);
    let mut size = String::from("normal");
    let mut input = None;
    let mut progress = false;
    let usage = || io::Error::new(io::ErrorKind::InvalidInput, USAGE);
    while let Some(arg) = args.next() {
        match arg.to_str() {
            Some("-s" | "--size") => {
                size = args
                    .next()
                    .and_then(|s| s.into_string().ok())
                    .ok_or_else(usage)?
            }
            Some("--machine_progress") => progress = true,
            Some("-d" | "--directory") if input.is_none() => {
                input = Some(Input::Folder(args.next().ok_or_else(usage)?.into()))
            }
            Some("-f" | "--file") if input.is_none() => {
                input = Some(Input::File(args.next().ok_or_else(usage)?.into()))
            }
            _ => return Err(usage()),
        }
    }
    Ok(Options {
        input: input.ok_or_else(usage)?,
        size,
        progress,
    })
}

fn supported(path: &Path) -> bool {
    let ext = path.extension().unwrap_or_default().to_ascii_lowercase();
    matches!(
        ext.to_str(),
        Some("jpg" | "jpeg" | "png" | "webp" | "avif" | "bmp" | "tif" | "tiff" | "svg")
    )
}

fn absolute(path: PathBuf) -> io::Result<PathBuf> {
    let abs = std::path::absolute(path)?;
    Ok(normalize(&abs))
}

fn normalize(path: &Path) -> PathBuf {
    use std::path::Component;
    let mut parts: Vec<Component<'_>> = Vec::new();
    for comp in path.components() {
        match comp {
            Component::CurDir => {}
            Component::ParentDir => {
                if matches!(parts.last(), Some(Component::Normal(_))) {
                    parts.pop();
                }
            }
            other => parts.push(other),
        }
    }
    parts.into_iter().collect()
}

fn sources(input: Input) -> io::Result<Vec<PathBuf>> {
    match input {
        Input::File(path) => {
            let file = absolute(path)?;
            if !fs::symlink_metadata(&file)?.is_file() || !supported(&file) {
                return Err(io::Error::other("expected a supported image file"));
            }
            Ok(vec![file])
        }
        Input::Folder(dir) => {
            let mut images = Vec::new();
            for item in fs::read_dir(absolute(dir)?)? {
                let item = item?;
                if item.file_name().as_encoded_bytes().starts_with(b".") {
                    continue;
                }
                let path = item.path();
                if supported(&path) && item.file_type()?.is_file() {
                    images.push(path);
                }
            }
            images.sort_unstable();
            Ok(images)
        }
    }
}

fn run() -> io::Result<()> {
    let opts = options()?;
    let files = sources(opts.input)?;
    let cache = Cache::new(&opts.size)?;
    let cancelled = Arc::new(AtomicBool::new(false));
    for signal in [SIGINT, SIGTERM] {
        flag::register(signal, Arc::clone(&cancelled))?;
    }
    let next = AtomicUsize::new(0);
    let (sender, receiver) = mpsc::sync_channel(WORKERS);
    thread::scope(|scope| {
        for _ in 0..WORKERS.min(files.len()) {
            let send = sender.clone();
            let (files, next, cache, stop) = (&files, &next, &cache, &cancelled);
            scope.spawn(move || {
                while !stop.load(Ordering::Relaxed) {
                    let Some(path) = files.get(next.fetch_add(1, Ordering::Relaxed)) else {
                        break;
                    };
                    if send.send((path, cache.generate(path, stop))).is_err() {
                        break;
                    }
                }
            });
        }
        drop(sender);
        report(receiver, files.len(), opts.progress, &cancelled)?;
        if cancelled.load(Ordering::Relaxed) {
            return Err(io::Error::other("cancelled"));
        }
        Ok(())
    })
}

fn report(
    results: mpsc::Receiver<(&PathBuf, io::Result<()>)>,
    total: usize,
    progress: bool,
    stop: &AtomicBool,
) -> io::Result<()> {
    let mut out = io::stdout().lock();
    let mut failed = 0;
    for (i, (path, result)) in results.into_iter().enumerate() {
        if stop.load(Ordering::Relaxed) {
            return Err(io::Error::other("cancelled"));
        }
        let done = i + 1;
        if let Err(error) = result {
            failed += 1;
            eprintln!("{path:?}: {error}");
            if progress {
                writeln!(out, "PROGRESS {done}/{total}")?;
            }
        } else if progress {
            let name = path.to_string_lossy();
            if name.contains(['\n', '\r']) {
                writeln!(out, "PROGRESS {done}/{total}")?;
            } else {
                writeln!(out, "PROGRESS {done}/{total} FILE {name}")?;
            }
        }
    }
    if failed > 0 {
        return Err(io::Error::other(format!("{failed} thumbnails failed")));
    }
    Ok(())
}

fn main() -> ExitCode {
    match run() {
        Ok(()) => ExitCode::SUCCESS,
        Err(err) => {
            eprintln!("zura-thumbnails: {err}");
            ExitCode::FAILURE
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn lexical_normalize_collapses_dot_and_parent() {
        assert_eq!(
            normalize(Path::new("/a/b/../c/./img.png")),
            PathBuf::from("/a/c/img.png")
        );
        assert_eq!(
            normalize(Path::new("/../../img.png")),
            PathBuf::from("/img.png")
        );
    }
}
