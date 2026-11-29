#!/usr/bin/env python3
"""
Copy the whole books' recordings to AmritBani's Cloudflare R2 bucket (spec 4.2, 4.3, step 7), then
check that each answers at its public address, https://audio.amritbani.app/books/<book>/<track>.m4a.

Uploads the converted files (prepare_book_audio.py) in align_book_audio.py's numbering. The sha1 of
each file is stored on the object as metadata; a file already in the bucket at the same size and sha1
is skipped, so a run can stop and start again.

Uses the aws tool with the "amritbani-r2" profile, as upload_audio.py does.

Usage:
    python3 scripts/upload_book_audio.py sggs-sethi [sggs-dgs dasam-dgs]
    python3 scripts/upload_book_audio.py --check sggs-sethi
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import align_book_audio as ab  # noqa: E402
import prepare_book_audio as prep  # noqa: E402
import upload_audio as up  # noqa: E402


def main():
    only_check = "--check" in sys.argv
    books = [a for a in sys.argv[1:] if not a.startswith("--")] or ["sggs-sethi", "sggs-dgs", "dasam-dgs"]
    bad = total = 0
    for book in books:
        for n, (track, f) in enumerate(ab.recording_files(book), 1):
            key, path = ab.r2_key(book, track), prep.m4a_path(f)
            size, digest = os.path.getsize(path), up.sha1(path)
            if only_check:
                action = "checked"
            elif up.remote_object(key) == (size, digest):
                action = "already there"
            else:
                up.aws("s3", "cp", path, "s3://%s/%s" % (up.BUCKET, key), "--content-type", "audio/mp4",
                       "--cache-control", "public, max-age=31536000, immutable", "--metadata", "sha1=" + digest)
                action = "uploaded"
            status, length, ctype = up.public_size(key)
            ok = status == 200 and length == size
            bad += not ok
            total += 1
            if not ok or n % 50 == 0 or book != "sggs-sethi":
                print("%-13s %-26s %6.1f MB  public %s %s%s" % (action, key, size / 1e6, status, ctype,
                      "" if ok else "  SIZE MISMATCH" if status == 200 else "  NOT SERVED"), flush=True)
    print("%d recordings, %d problems" % (total, bad))
    sys.exit(1 if bad else 0)


if __name__ == "__main__":
    main()
