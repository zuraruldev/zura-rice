use percent_encoding::{AsciiSet, NON_ALPHANUMERIC, percent_encode};
use std::{
    env,
    fs::{self, File},
    io::{self, Read},
    os::unix::fs::{DirBuilderExt, OpenOptionsExt},
    path::{Path, PathBuf},
    process::Command,
    sync::atomic::{AtomicBool, Ordering},
    time::{Duration, SystemTime},
};
use tempfile::NamedTempFile;

// Match encodeURIComponent per path segment in ThumbnailImage.qml. MD5 is the cache key, not a signature.
const URI: &AsciiSet = &NON_ALPHANUMERIC
    .remove(b'/')
    .remove(b'-')
    .remove(b'_')
    .remove(b'.')
    .remove(b'!')
    .remove(b'~')
    .remove(b'*')
    .remove(b'\'')
    .remove(b'(')
    .remove(b')');
const PNG: &[u8; 8] = b"\x89PNG\r\n\x1a\n";
fn decoder(path: &Path, edge: &str) -> io::Result<Command> {
    let ext = path.extension().unwrap_or_default().to_ascii_lowercase();
    let coder = match ext.to_str() {
        Some("png") => "png:-[0]",
        Some("jpg" | "jpeg") => "jpeg:-[0]",
        Some("bmp") => "bmp:-[0]",
        Some("avif") => "avif:-[0]",
        Some("tif" | "tiff") => "tiff:-[0]",
        Some("webp") => "webp:-[0]",
        Some("svg") => {
            let mut svg = Command::new("rsvg-convert");
            svg.args(["-a", "-w", edge, "-h", edge]);
            return Ok(svg);
        }
        _ => return Err(io::Error::other("unsupported extension")),
    };
    let mut raster = Command::new("magick");
    raster.args([
        "-limit",
        "thread",
        "2",
        "-limit",
        "time",
        "30",
        "-limit",
        "memory",
        "256MiB",
        "-limit",
        "map",
        "384MiB",
        "-limit",
        "disk",
        "512MiB",
        "-limit",
        "width",
        "16KP",
        "-limit",
        "height",
        "16KP",
        coder,
        "-resize",
        &format!("{edge}x{edge}"),
        "png:-",
    ]);
    Ok(raster)
}

pub struct Cache {
    folder: PathBuf,
    edge: String,
}

fn key(path: &Path) -> String {
    let uri = format!(
        "file://{}",
        percent_encode(path.as_os_str().as_encoded_bytes(), URI)
    );
    format!("{:x}.png", md5::compute(uri))
}

fn open_file(path: &Path) -> io::Result<File> {
    let file = File::options()
        .read(true)
        .custom_flags(libc::O_NONBLOCK | libc::O_NOFOLLOW)
        .open(path)?;
    if !file.metadata()?.is_file() {
        return Err(io::Error::other("not a regular file"));
    }
    Ok(file)
}

fn fresh(path: &Path, source_time: SystemTime) -> bool {
    let Ok(mut file) = open_file(path) else {
        return false;
    };
    let mut magic = [0; 8];
    file.metadata()
        .and_then(|m| m.modified())
        .is_ok_and(|stamp| stamp >= source_time)
        && file.read_exact(&mut magic).is_ok()
        && &magic == PNG
}

impl Cache {
    pub fn new(size: &str) -> io::Result<Self> {
        let edge = match size {
            "normal" => 128,
            "large" => 256,
            "x-large" => 512,
            "xx-large" => 1024,
            _ => {
                return Err(io::Error::new(
                    io::ErrorKind::InvalidInput,
                    "invalid thumbnail size",
                ));
            }
        };
        let home = env::var_os("XDG_CACHE_HOME")
            .map(PathBuf::from)
            .filter(|p| p.is_absolute())
            .or_else(|| {
                env::var_os("HOME")
                    .map(PathBuf::from)
                    .filter(|p| p.is_absolute())
                    .map(|h| h.join(".cache"))
            })
            .ok_or_else(|| io::Error::other("missing absolute cache directory"))?;
        let folder = home.join("thumbnails").join(size);
        fs::DirBuilder::new()
            .recursive(true)
            .mode(0o700)
            .create(&folder)?;
        Ok(Self {
            folder,
            edge: edge.to_string(),
        })
    }

    pub fn generate(&self, path: &Path, stop: &AtomicBool) -> io::Result<()> {
        let target = self.folder.join(key(path));
        let input = open_file(path)?;
        let modified = input.metadata()?.modified()?;
        if fresh(&target, modified) {
            return Ok(());
        }
        let temp = NamedTempFile::new_in(&self.folder)?;
        // Never pass a user filename through ImageMagick's filename expression parser.
        let mut child = decoder(path, &self.edge)?
            .stdin(input)
            .stdout(temp.reopen()?)
            .spawn()?;
        let status = loop {
            if stop.load(Ordering::Relaxed) {
                child.kill()?;
                child.wait()?;
                return Err(io::Error::other("conversion cancelled"));
            }
            if let Some(status) = child.try_wait()? {
                break status;
            }
            std::thread::park_timeout(Duration::from_millis(10));
        };
        if !status.success() || temp.as_file().metadata()?.len() == 0 {
            return Err(io::Error::other(format!("decoder failed ({status})")));
        }
        if fs::symlink_metadata(path)?.modified()? != modified {
            return Err(io::Error::other("source changed during conversion"));
        }
        temp.persist(target)?;
        Ok(())
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn qt_uri_encoding() {
        let expected = md5::compute("file:///dir/%C3%A9%20%23%25%26%2B!~*'()_-..jpg");
        assert_eq!(
            key(Path::new("/dir/é #%&+!~*'()_-..jpg")),
            format!("{expected:x}.png")
        );
    }
}
