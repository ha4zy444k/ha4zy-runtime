use std::path::{Path, PathBuf};

mod embedded {
    include!(concat!(env!("OUT_DIR"), "/engine_files.rs"));
}

pub fn bundled() -> bool {
    embedded::FILES.iter().any(|(name, _)| *name == "victory.exe")
}

fn line(text: &str, index: usize) -> Option<String> {
    text.lines().nth(index).map(|l| l.trim().to_string()).filter(|l| !l.is_empty())
}

fn embedded_text() -> Option<String> {
    embedded::FILES.iter().find(|(name, _)| *name == "engine.txt").map(|(_, bytes)| String::from_utf8_lossy(bytes).into_owned())
}

pub fn version() -> Option<String> {
    line(&embedded_text()?, 1)
}

pub fn translator() -> Option<String> {
    let text = embedded_text()?;
    line(&text, 2).or_else(|| line(&text, 1))
}

pub fn dir(install: &Path) -> PathBuf {
    // A marked development candidate keeps its engine beside the launcher.
    // Its marker must match the embedded engine hash, so an unrelated file
    // cannot redirect normal Leila installs or an older candidate.
    if let Some(local) = std::env::current_exe().ok().and_then(|exe| development_dir(&exe, version().as_deref())) {
        return local;
    }
    install.join("engine")
}

fn development_dir(exe: &Path, expected: Option<&str>) -> Option<PathBuf> {
    let expected = expected?;
    let parent = exe.parent()?;
    let marker = std::fs::read_to_string(parent.join("zaykko-development-build.txt")).ok()?;
    (marker.trim() == expected).then(|| parent.join("engine"))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn marked_candidate_isolated_from_installed_engine() {
        let parent = std::env::temp_dir().join(format!("zaykko-engine-test-{}", std::process::id()));
        std::fs::create_dir_all(&parent).unwrap();
        let exe = parent.join("leila.exe");
        let marker = parent.join("zaykko-development-build.txt");
        std::fs::write(&marker, "abc\n").unwrap();
        assert_eq!(development_dir(&exe, Some("abc")), Some(parent.join("engine")));
        assert_eq!(development_dir(&exe, Some("other")), None);
        assert_eq!(development_dir(&exe, None), None);
        std::fs::remove_file(marker).unwrap();
        assert_eq!(development_dir(&exe, Some("abc")), None);
        std::fs::remove_dir(parent).unwrap();
    }
}

pub fn exe(install: &Path) -> PathBuf {
    dir(install).join("victory.exe")
}

pub fn fsr_dir(install: &Path) -> PathBuf {
    dir(install).join("amd")
}

pub fn installed_version(install: &Path) -> Option<String> {
    std::fs::read_to_string(dir(install).join("engine.txt")).ok().and_then(|t| line(&t, 1))
}

pub fn ready(install: &Path) -> bool {
    exe(install).is_file() && installed_version(install).is_some() && installed_version(install) == version()
}

pub fn unpack(install: &Path) -> Result<bool, String> {
    if !bundled() {
        return Err("This build of Leila has no engine inside it.".into());
    }
    let root = dir(install);
    // The game window's icon (the engine takes `leila.ico` from beside itself), written whenever it
    // differs, so a new icon reaches installs that have an older one.
    const GAME_ICON: &[u8] = include_bytes!("../icons/game.ico");
    let icon = root.join("leila.ico");
    if std::fs::read(&icon).ok().as_deref() != Some(GAME_ICON) {
        std::fs::create_dir_all(&root).map_err(|e| e.to_string())?;
        std::fs::write(&icon, GAME_ICON).map_err(|e| e.to_string())?;
    }
    if ready(install) {
        return Ok(false);
    }
    for (name, bytes) in embedded::FILES {
        if *name == "engine.txt" {
            continue;
        }
        let to = root.join(name);
        if let Some(parent) = to.parent() {
            std::fs::create_dir_all(parent).map_err(|e| e.to_string())?;
        }
        std::fs::write(&to, bytes).map_err(|e| format!("could not write {}: {e}", to.display()))?;
    }
    if let Some((_, bytes)) = embedded::FILES.iter().find(|(n, _)| *n == "engine.txt") {
        std::fs::write(root.join("engine.txt"), bytes).map_err(|e| e.to_string())?;
    }
    Ok(true)
}
