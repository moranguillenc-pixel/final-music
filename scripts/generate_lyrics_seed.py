#!/usr/bin/env python3
"""
Nivel 2 — Generador local de letras sincronizadas [mm:ss.xx] para The Final Music.
Lee assets/yo_seed.json y rellena assets/lyrics_seed.json de forma reanudable:
  Fase A (rápida, sin descargar audio): LRCLIB exacto (<= 5s) + YouTube timedtext.
  Fase B (GPU RTX 4050 CUDA): descarga audio temporal con yt-dlp y transcribe con
  faster-whisper (float16) obteniendo timestamps exactos al milisegundo del audio real.

Uso:
  python3 scripts/generate_lyrics_seed.py --phase all --limit 100
  python3 scripts/generate_lyrics_seed.py --phase api      # Solo Fase A rápida
  python3 scripts/generate_lyrics_seed.py --phase whisper  # Solo Fase B GPU
"""
import argparse
import concurrent.futures
import json
import os
import re
import subprocess
import tempfile
import time
import urllib.parse
import urllib.request
from pathlib import Path

APP_DIR = Path(__file__).resolve().parent.parent
YO_SEED = APP_DIR / "assets" / "yo_seed.json"
OUT_SEED = APP_DIR / "assets" / "lyrics_seed.json"
USER_AGENT = "TheFinalMusic/1.0 (https://github.com/carlosmg)"


def fmt_lrc_time(seconds: float) -> str:
    ms = max(0, int(round(seconds * 1000)))
    total_s = ms // 1000
    m = total_s // 60
    s = total_s % 60
    cs = (ms % 1000) // 10
    return f"[{m:02d}:{s:02d}.{cs:02d}]"


def clean_text(s: str) -> str:
    s = re.sub(r"\([^)]*(official|video|audio|lyrics?|letra|hd|4k|en\s*vivo|live|remaster)[^)]*\)", "", s, flags=re.I)
    s = re.sub(r"\[[^\]]*(official|video|audio|lyrics?|letra|hd|4k|en\s*vivo|live)[^\]]*\]", "", s, flags=re.I)
    return re.sub(r"\s+", " ", s).strip()


def fetch_lrclib_exact(title: str, artist: str, duration: int) -> str | None:
    if not title or not artist or duration <= 0:
        return None
    artist_clean = re.sub(r"\s*-\s*Topic$", "", artist, flags=re.I).strip()
    title_clean = clean_text(title)
    params = urllib.parse.urlencode({
        "artist_name": artist_clean,
        "track_name": title_clean,
        "duration": str(duration),
    })
    req = urllib.request.Request(
        f"https://lrclib.net/api/get?{params}",
        headers={"User-Agent": USER_AGENT},
    )
    try:
        with urllib.request.urlopen(req, timeout=7) as resp:
            if resp.status != 200:
                return None
            data = json.loads(resp.read().decode("utf-8"))
            cand_dur = int(round(data.get("duration") or 0))
            if cand_dur > 0 and abs(cand_dur - duration) > 5:
                return None
            synced = (data.get("syncedLyrics") or "").strip()
            return synced if synced else None
    except Exception:
        return None


def fetch_yt_captions(video_id: str) -> str | None:
    payload = json.dumps({
        "videoId": video_id,
        "context": {
            "client": {
                "clientName": "WEB",
                "clientVersion": "2.20250101.00.00",
                "hl": "es",
            }
        },
    }).encode("utf-8")
    req = urllib.request.Request(
        "https://www.youtube.com/youtubei/v1/player?prettyPrint=false",
        data=payload,
        headers={
            "Content-Type": "application/json",
            "User-Agent": USER_AGENT,
            "Origin": "https://www.youtube.com",
        },
    )
    try:
        with urllib.request.urlopen(req, timeout=7) as resp:
            data = json.loads(resp.read().decode("utf-8"))
        tracks = (
            data.get("captions", {})
            .get("playerCaptionsTracklistRenderer", {})
            .get("captionTracks", [])
        )
        if not tracks:
            return None
        chosen = sorted(
            tracks,
            key=lambda t: (0 if t.get("kind") != "asr" else 1),
        )[0]
        base_url = chosen.get("baseUrl")
        if not base_url:
            return None
        sep = "&" if "?" in base_url else "?"
        with urllib.request.urlopen(
            urllib.request.Request(f"{base_url}{sep}fmt=json3", headers={"User-Agent": USER_AGENT}),
            timeout=7,
        ) as cresp:
            cdata = json.loads(cresp.read().decode("utf-8"))
        noise = re.compile(r"^[\[\(\♪♫\s]*(music|música|musica|applause|aplausos|instrumental)[\]\)\♪♫\s]*$", re.I)
        lines = []
        for ev in cdata.get("events", []):
            start_ms = ev.get("tStartMs")
            segs = ev.get("segs")
            if start_ms is None or not segs:
                continue
            txt = re.sub(r"\s+", " ", "".join(s.get("utf8", "") for s in segs)).strip()
            if len(txt) < 2 or noise.match(txt):
                continue
            lines.append(f"{fmt_lrc_time(start_ms / 1000.0)} {txt}")
        return "\n".join(lines) if len(lines) >= 4 else None
    except Exception:
        return None


def save_seed(seed: dict[str, str]) -> None:
    tmp = OUT_SEED.with_suffix(".tmp")
    tmp.write_text(json.dumps(seed, ensure_ascii=False), encoding="utf-8")
    tmp.replace(OUT_SEED)


def transcribe_with_whisper(model, video_id: str) -> str | None:
    with tempfile.TemporaryDirectory(prefix="tfm_lrc_") as tmpdir:
        out_tpl = os.path.join(tmpdir, "%(id)s.%(ext)s")
        cmd = [
            "yt-dlp",
            "-f", "bestaudio[abr<=128]/bestaudio",
            "-x", "--audio-format", "mp3",
            "--no-playlist",
            "--quiet",
            "-o", out_tpl,
            f"https://www.youtube.com/watch?v={video_id}",
        ]
        res = subprocess.run(cmd, timeout=60, capture_output=True)
        if res.returncode != 0:
            return None
        files = list(Path(tmpdir).glob(f"{video_id}.*"))
        if not files:
            return None
        audio_path = str(files[0])
        segments, _ = model.transcribe(
            audio_path,
            beam_size=2,
            vad_filter=True,
            vad_parameters={"min_silence_duration_ms": 400},
        )
        lines = []
        for seg in segments:
            txt = re.sub(r"\s+", " ", seg.text).strip()
            if len(txt) < 2:
                continue
            lines.append(f"{fmt_lrc_time(seg.start)} {txt}")
        return "\n".join(lines) if len(lines) >= 3 else None


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--phase", choices=["api", "whisper", "all"], default="all")
    parser.add_argument("--model", default="small", help="faster-whisper model (small/medium)")
    parser.add_argument("--limit", type=int, default=0, help="Max tracks to process (0 = all)")
    parser.add_argument("--workers", type=int, default=12, help="Parallel threads for API phase")
    args = parser.parse_args()

    tracks = json.loads(YO_SEED.read_text(encoding="utf-8"))
    seed: dict[str, str] = json.loads(OUT_SEED.read_text(encoding="utf-8")) if OUT_SEED.exists() else {}

    pending = [t for t in tracks if t.get("videoId") and t["videoId"] not in seed]
    if args.limit > 0:
        pending = pending[: args.limit]
    print(f"Total: {len(tracks)} | Ya en seed: {len(seed)} | Pendientes: {len(pending)}")

    if args.phase in ("api", "all") and pending:
        print(f"==> Fase A: LRCLIB (<=5s) + YouTube timedtext ({args.workers} hilos)...")
        found_a = 0

        def check_one(t: dict) -> tuple[str, str | None]:
            vid = t["videoId"]
            lrc = fetch_lrclib_exact(t.get("title", ""), t.get("artist", ""), int(t.get("durationSeconds") or 0))
            if not lrc:
                lrc = fetch_yt_captions(vid)
            return vid, lrc

        with concurrent.futures.ThreadPoolExecutor(max_workers=args.workers) as ex:
            for idx, (vid, lrc) in enumerate(ex.map(check_one, pending), 1):
                if lrc:
                    seed[vid] = lrc
                    found_a += 1
                if idx % 50 == 0 or idx == len(pending):
                    save_seed(seed)
                    print(f"  [Fase A] {idx}/{len(pending)} revisadas | +{found_a} nuevas | total seed: {len(seed)}")

    if args.phase in ("whisper", "all"):
        still_missing = [t for t in pending if t["videoId"] not in seed]
        if not still_missing:
            print("==> Fase B: nada pendiente.")
            return
        from faster_whisper import WhisperModel

        print(f"==> Fase B: Cargando faster-whisper '{args.model}' en CUDA (RTX 4050)...")
        model = WhisperModel(args.model, device="cuda", compute_type="float16")
        found_b = 0
        t0 = time.time()
        for idx, t in enumerate(still_missing, 1):
            vid = t["videoId"]
            try:
                lrc = transcribe_with_whisper(model, vid)
                if lrc:
                    seed[vid] = lrc
                    found_b += 1
                    save_seed(seed)
            except KeyboardInterrupt:
                print("\nInterrumpido por usuario; progreso guardado.")
                save_seed(seed)
                return
            except Exception as e:
                print(f"  [Error {vid}] {e}")
            if idx % 5 == 0 or idx == len(still_missing):
                elapsed = time.time() - t0
                print(f"  [Fase B GPU] {idx}/{len(still_missing)} | +{found_b} transcritas | {elapsed:.1f}s")


if __name__ == "__main__":
    main()
