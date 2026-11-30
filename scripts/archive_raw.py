"""Back up and restore AmritBani's raw sources in a private GitHub repo (task #648). Standard library only.

    python3 -I scripts/archive_raw.py push     # copy the sources into the backup repo and push what changed
    python3 -I scripts/archive_raw.py pull     # restore the sources into data/raw from the backup repo
    python3 -I scripts/archive_raw.py pull --no-audio   # only the text: enough to build the app's data

The backup repo is nikhilsi/amritbani-backup (private). Audio goes through Git LFS. Text (the BaniDB
snapshot, the transcripts, the logs) is plain git, so git compresses it and keeps every past snapshot.

What it holds: the files that can't be fetched again or took hours to make. That's the BaniDB snapshot
(BaniDB keeps correcting text), the book recordings as downloaded, the Khalis and Dukh Bhanjani Sahib
originals, and the transcripts the timings came from. It leaves out what can be rebuilt or downloaded:
the 128 kbps and 24 kbps copies the app plays (on R2, and made from the originals by
prepare_book_audio.py) and the whisper model.

Each run works in a temporary clone that is deleted afterwards, so the Mac keeps one copy of the audio.
"""
import os
import shutil
import subprocess
import sys
import tempfile
from datetime import date

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RAW = os.path.join(ROOT, "data", "raw")
REPO = "nikhilsi/amritbani-backup"
PATHS = [
    "banidb",
    "fetch.log",
    "audio/books",
    "audio/khalis",
    "audio/untimed",
    "audio/transcripts",
    "audio/transcripts_whisper",
    "audio/transcripts-books",
    "audio/transcripts-books-whisper",
    "audio/fetch_khalis.log",
    "audio/transcribe.log",
    "audio/whisper.log",
]
# The paths with audio in them (Git LFS). Without them, a pull downloads only the text: the BaniDB snapshot
# and the transcripts, enough to build and check the app's data, and far less of GitHub's LFS bandwidth.
AUDIO_PATHS = {"audio/books", "audio/khalis", "audio/untimed"}
README = """# AmritBani raw sources (private)

The raw sources behind AmritBani's data, as downloaded or made on Nikhil's Mac. The app repo
(nikhilsi/amritbani on GitHub, ~/src/gh/amritbani) rebuilds everything else from these.

- raw/banidb: the BaniDB snapshot the app's text is built from. Git history keeps each past snapshot.
- raw/audio/books: Master Darshan Singh Ji's and Prof Satnam Singh Sethi's recordings as downloaded.
- raw/audio/khalis and raw/audio/untimed: the daily banis' and Dukh Bhanjani Sahib's originals.
- raw/audio/transcripts*: what the recognizers heard. The line timings were made from these.

Audio is stored with Git LFS. To restore, run `python3 -I scripts/archive_raw.py pull` in the app repo.
To update, run `python3 -I scripts/archive_raw.py push`.
"""
ATTRIBUTES = "*.mp3 filter=lfs diff=lfs merge=lfs -text\n*.m4a filter=lfs diff=lfs merge=lfs -text\n"


def run(*args, cwd=None, env=None):
    print("$", " ".join(args), flush=True)
    subprocess.run(args, cwd=cwd, env=env, check=True)


def clone(into, with_audio):
    """A clone of the backup repo. Without audio, LFS files stay as small pointers (a push only needs those)."""
    env = dict(os.environ, GIT_LFS_SKIP_SMUDGE="0" if with_audio else "1")
    run("gh", "repo", "clone", REPO, into, "--", "--quiet", env=env)


def copy(src, dst):
    """Copy a file or folder, replacing what's there. On APFS, cp -c clones without using more space."""
    if os.path.isdir(dst):
        shutil.rmtree(dst)
    elif os.path.exists(dst):
        os.remove(dst)
    os.makedirs(os.path.dirname(dst), exist_ok=True)
    run("cp", "-cR", src, dst)


def push():
    missing = [p for p in PATHS if not os.path.exists(os.path.join(RAW, p))]
    if missing:
        sys.exit("not in data/raw: %s" % ", ".join(missing))
    with tempfile.TemporaryDirectory(prefix="amritbani-backup-") as tmp:
        work = os.path.join(tmp, "repo")
        clone(work, with_audio=False)
        run("git", "lfs", "install", "--local", cwd=work)
        open(os.path.join(work, ".gitattributes"), "w").write(ATTRIBUTES)
        open(os.path.join(work, "README.md"), "w").write(README)
        for p in PATHS:
            copy(os.path.join(RAW, p), os.path.join(work, "raw", p))
        run("git", "add", "-A", cwd=work)
        if subprocess.run(["git", "diff", "--cached", "--quiet"], cwd=work).returncode == 0:
            print("nothing changed since the last push")
            return
        run("git", "commit", "--quiet", "-m", "Raw sources as of %s" % date.today().isoformat(), cwd=work)
        run("git", "push", "--quiet", "origin", "HEAD", cwd=work)
    print("pushed to %s" % REPO)


def pull(with_audio):
    with tempfile.TemporaryDirectory(prefix="amritbani-backup-") as tmp:
        work = os.path.join(tmp, "repo")
        clone(work, with_audio=with_audio)
        for p in PATHS:
            if not with_audio and p in AUDIO_PATHS:
                continue        # never copy LFS pointer files over real recordings
            src = os.path.join(work, "raw", p)
            if os.path.exists(src):
                copy(src, os.path.join(RAW, p))
    print("restored into %s" % RAW)


if __name__ == "__main__":
    args = sys.argv[1:]
    if args == ["push"]:
        push()
    elif args in (["pull"], ["pull", "--no-audio"]):
        pull(with_audio=args == ["pull"])
    else:
        sys.exit(__doc__)
