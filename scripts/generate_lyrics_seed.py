#!/usr/bin/env python3
"""
Nivel 2 — Generador híbrido de letras sincronizadas [mm:ss.xx] para The Final Music.
  Fase 1 (--phase api):
    1) Hidrata artista real vía YouTube oEmbed (sin cookies ni bloqueo de descarga).
    2) Consulta LRCLIB exigiendo coincidencia de artista + título y guarda las
       letras sincronizadas verificadas en assets/lyrics_seed.json.
    3) Reporta exactamente cuántas canciones siguen sin letra.
  Fase 2 (--phase whisper):
    Transcribe con RTX 4050 CUDA (faster-whisper, vad_filter=False) SOLO las
    canciones que aún no están en assets/lyrics_seed.json, usando descarga
    controlada para evitar bloqueos de YouTube.
"""
import argparse
import concurrent.futures
import json
import os
import queue
import re
import shutil
import subprocess
import sys
import tempfile
import threading
import time
import urllib.parse
import urllib.request
from pathlib import Path

import numpy as np

APP_DIR = Path(__file__).resolve().parent.parent
YO_SEED = APP_DIR / "assets" / "yo_seed.json"
OUT_SEED = APP_DIR / "assets" / "lyrics_seed.json"
USER_AGENT = "TheFinalMusic/1.0 (https://github.com/carlosmg)"


def _ensure_cuda_ld_path() -> None:
    if os.environ.get("_TFM_CUDA_REEXEC") == "1":
        return
    venv_lib = Path(sys.prefix) / "lib"
    nvidia_dirs = [
        str(p)
        for p in venv_lib.glob("python*/site-packages/nvidia/*/lib")
        if p.is_dir()
    ]
    if not nvidia_dirs:
        return
    cur = os.environ.get("LD_LIBRARY_PATH", "")
    missing = [d for d in nvidia_dirs if d not in cur.split(":")]
    if missing:
        env = os.environ.copy()
        env["LD_LIBRARY_PATH"] = ":".join(missing + ([cur] if cur else []))
        env["_TFM_CUDA_REEXEC"] = "1"
        os.execve(sys.executable, [sys.executable, *sys.argv], env)


def fmt_lrc_time(seconds: float) -> str:
    ms = max(0, int(round(seconds * 1000)))
    total_s = ms // 1000
    m = total_s // 60
    s = total_s % 60
    cs = (ms % 1000) // 10
    return f"[{m:02d}:{s:02d}.{cs:02d}]"


def save_seed(seed: dict[str, str]) -> None:
    tmp = OUT_SEED.with_suffix(".tmp")
    tmp.write_text(json.dumps(seed, ensure_ascii=False), encoding="utf-8")
    tmp.replace(OUT_SEED)


def norm_cmp(s: str) -> str:
    s = s.lower()
    for a, b in (("á", "a"), ("é", "e"), ("í", "i"), ("ó", "o"), ("ú", "u"), ("ñ", "n")):
        s = s.replace(a, b)
    s = re.sub(r"[^\w\s\u3040-\u30FF\u4E00-\u9FFF\uAC00-\uD7AF]", " ", s)
    return re.sub(r"\s+", " ", s).strip()


def clean_title(s: str) -> str:
    s = re.sub(
        r"\([^)]*(official|video|videoclip|audio|lyrics?|letra|hd|4k|hq|visualizer|mv|m/v|remaster|live|en\s*vivo|en\s*directo|acoustic|ac[uú]stico|version|versi[oó]n|cover|feat\.?|ft\.?)[^)]*\)",
        "",
        s,
        flags=re.I,
    )
    s = re.sub(
        r"\[[^\]]*(official|video|videoclip|audio|lyrics?|letra|hd|4k|hq|mv|m/v|live|en\s*vivo|cover)[^\]]*\]",
        "",
        s,
        flags=re.I,
    )
    s = re.sub(r"\|.*$", "", s)
    s = re.sub(r"\b(feat\.?|ft\.?)\s+.*$", "", s, flags=re.I)
    return re.sub(r"\s+", " ", s).strip(" \"'-\u2013\u2014")


def clean_artist(s: str) -> str:
    s = re.sub(r"\s*-\s*Topic$", "", s, flags=re.I)
    s = re.sub(r"VEVO$", "", s, flags=re.I)
    s = re.sub(r"\s*(Official|Oficial|Channel|Music)$", "", s, flags=re.I)
    return s.strip()


def fetch_oembed_artist(video_id: str) -> str:
    url = f"https://www.youtube.com/oembed?url=https://www.youtube.com/watch?v={video_id}&format=json"
    try:
        with urllib.request.urlopen(
            urllib.request.Request(url, headers={"User-Agent": USER_AGENT}),
            timeout=6,
        ) as r:
            data = json.loads(r.read().decode("utf-8"))
            return clean_artist(data.get("author_name") or "")
    except Exception:
        return ""


def artist_matches(cand_artist: str, hints: list[str]) -> bool:
    nc = norm_cmp(cand_artist)
    if not nc:
        return False
    for h in hints:
        nh = norm_cmp(h)
        if len(nh) < 2:
            continue
        if nh in nc or nc in nh:
            return True
    return False


def fetch_lrclib_verified(title: str, artist_hint: str, video_id: str) -> str | None:
    artist = clean_artist(artist_hint)
    if not artist:
        artist = fetch_oembed_artist(video_id)

    # Extract "Artist - Song" if present in title
    split_artist = ""
    split_title = ""
    if " - " in title:
        parts = title.split(" - ", 1)
        if len(parts[0].strip()) >= 2 and len(parts[1].strip()) >= 2:
            split_artist = clean_artist(parts[0])
            split_title = clean_title(parts[1])

    ctitle = clean_title(title)
    hints = [h for h in (artist, split_artist) if h and len(h) >= 2]
    if not hints:
        return None

    queries = []
    if artist and ctitle:
        queries.append(f"{artist} {ctitle}")
    if split_artist and split_title:
        queries.append(f"{split_artist} {split_title}")
    if ctitle:
        queries.append(ctitle)

    target_title = norm_cmp(split_title or ctitle)
    seen_q = set()
    for q in queries:
        if q in seen_q:
            continue
        seen_q.add(q)
        try:
            url = "https://lrclib.net/api/search?q=" + urllib.parse.quote(q)
            with urllib.request.urlopen(
                urllib.request.Request(url, headers={"User-Agent": USER_AGENT}),
                timeout=7,
            ) as r:
                if r.status != 200:
                    continue
                results = json.loads(r.read().decode("utf-8"))
            if not results:
                continue

            best = None
            best_score = -999
            for item in results:
                synced = (item.get("syncedLyrics") or "").strip()
                if not synced:
                    continue
                ca = item.get("artistName") or ""
                ct = norm_cmp(item.get("trackName") or "")
                if not artist_matches(ca, hints):
                    continue
                tmatch = bool(target_title and (target_title in ct or ct in target_title))
                if not tmatch:
                    continue
                score = 100
                if ct == target_title:
                    score += 30
                if score > best_score:
                    best_score = score
                    best = synced
            if best:
                return best
        except Exception:
            continue
    return None


def download_audio(video_id: str, work_dir: Path, delay_sec: float) -> Path | None:
    if delay_sec > 0:
        time.sleep(delay_sec)
    out_tpl = str(work_dir / f"{video_id}.%(ext)s")
    cmd = [
        "yt-dlp",
        "--ignore-config",
        "--cookies-from-browser", "firefox",
        "-f", "ba/b",
        "--no-playlist",
        "--quiet",
        "--no-warnings",
        "--socket-timeout", "15",
        "-o", out_tpl,
        f"https://www.youtube.com/watch?v={video_id}",
    ]
    try:
        res = subprocess.run(cmd, timeout=55, capture_output=True)
        if res.returncode != 0:
            return None
        matches = [
            p for p in work_dir.glob(f"{video_id}.*")
            if p.suffix.lower() not in (".part", ".ytdl", ".webp", ".png", ".jpg")
        ]
        return matches[0] if matches else None
    except Exception:
        return None


def decode_audio_ffmpeg(audio_path: Path) -> np.ndarray | None:
    cmd = [
        "ffmpeg",
        "-nostdin",
        "-threads", "2",
        "-i", str(audio_path),
        "-f", "s16le",
        "-ac", "1",
        "-acodec", "pcm_s16le",
        "-ar", "16000",
        "-",
    ]
    res = subprocess.run(cmd, capture_output=True, timeout=30)
    if res.returncode != 0 or not res.stdout:
        return None
    return np.frombuffer(res.stdout, np.int16).astype(np.float32) / 32768.0


def run_api_phase(tracks: list[dict], seed: dict[str, str], workers: int) -> None:
    pending = [t for t in tracks if t.get("videoId") and t["videoId"] not in seed]
    print(f"==> Fase 1 (oEmbed + LRCLIB): {len(pending)} pendientes (ya en seed: {len(seed)})", flush=True)
    if not pending:
        return

    found = 0
    done = 0
    t0 = time.time()

    def check_one(t: dict) -> tuple[str, str | None]:
        vid = t["videoId"]
        return vid, fetch_lrclib_verified(t.get("title", ""), t.get("artist", ""), vid)

    with concurrent.futures.ThreadPoolExecutor(max_workers=workers) as ex:
        for vid, lrc in ex.map(check_one, pending):
            done += 1
            if lrc:
                seed[vid] = lrc
                found += 1
            if done % 50 == 0 or done == len(pending):
                save_seed(seed)
                elapsed = time.time() - t0
                rate = done / max(elapsed, 0.1)
                print(
                    f"  [Fase 1] {done}/{len(pending)} | +{found} en LRCLIB | "
                    f"Sin letra aún: {done - found} | {rate:.1f} pistas/s | Total seed: {len(seed)}",
                    flush=True,
                )

    still_missing = sum(1 for t in tracks if t.get("videoId") and t["videoId"] not in seed)
    print(f"==> Fase 1 completa: {len(seed)}/{len(tracks)} cubiertas. Faltan SOLO {still_missing} para RTX 4050.", flush=True)


def run_whisper_phase(
    tracks: list[dict],
    seed: dict[str, str],
    model_name: str,
    limit: int,
    dl_workers: int,
    gpu_workers: int,
    dl_delay: float,
    priority_query: str = "",
) -> None:
    pending = [t for t in tracks if t.get("videoId") and t["videoId"] not in seed]
    if priority_query:
        q_low = priority_query.lower()
        prio = [t for t in pending if q_low in (t.get("title") or "").lower()]
        rest = [t for t in pending if q_low not in (t.get("title") or "").lower()]
        pending = prio + rest
        if prio:
            print(f"==> Priorizadas {len(prio)} pista(s) con '{priority_query}' al inicio del lote.", flush=True)
    if limit > 0:
        pending = pending[:limit]
    print(f"==> Fase 2 (RTX 4050 Whisper '{model_name}'): {len(pending)} canciones sin letra por transcribir", flush=True)
    if not pending:
        print("Nada pendiente por transcribir.", flush=True)
        return

    from faster_whisper import WhisperModel

    compute = "int8_float16" if "large" in model_name else "float16"
    print(
        f"Cargando {gpu_workers}x faster-whisper '{model_name}' en CUDA {compute} (anti-alucinación)...",
        flush=True,
    )
    models = [
        WhisperModel(model_name, device="cuda", compute_type=compute)
        for _ in range(gpu_workers)
    ]

    work_dir = Path(tempfile.mkdtemp(prefix="tfm_whisper_"))
    audio_q: queue.Queue[tuple[str, Path | None] | None] = queue.Queue(maxsize=8)
    stop_event = threading.Event()
    seed_lock = threading.Lock()
    stats = {"done": 0, "ok": 0, "fail": 0}
    junk_re = re.compile(
        r"(subt[ií]tulos|amara\.org|suscr[ií]bete|gracias por ver|thanks for watching|copyright)",
        re.I,
    )

    def producer() -> None:
        try:
            with concurrent.futures.ThreadPoolExecutor(max_workers=dl_workers) as ex:
                future_map: dict[concurrent.futures.Future, str] = {}
                it = iter(pending)
                for _ in range(dl_workers * 2):
                    if stop_event.is_set():
                        break
                    t = next(it, None)
                    if t is None:
                        break
                    vid = t["videoId"]
                    future_map[ex.submit(download_audio, vid, work_dir, dl_delay)] = vid

                while future_map and not stop_event.is_set():
                    done, _ = concurrent.futures.wait(
                        future_map.keys(),
                        return_when=concurrent.futures.FIRST_COMPLETED,
                    )
                    for fut in done:
                        vid = future_map.pop(fut)
                        try:
                            path = fut.result()
                        except Exception:
                            path = None
                        audio_q.put((vid, path))

                        nxt = next(it, None)
                        if nxt is not None and not stop_event.is_set():
                            nvid = nxt["videoId"]
                            future_map[ex.submit(download_audio, nvid, work_dir, dl_delay)] = nvid
        finally:
            for _ in range(gpu_workers):
                audio_q.put(None)

    t0 = time.time()

    def gpu_worker(model: WhisperModel) -> None:
        while not stop_event.is_set():
            item = audio_q.get()
            if item is None:
                break
            vid, audio_path = item
            lrc_result: str | None = None
            if audio_path is not None and audio_path.exists():
                try:
                    audio_np = decode_audio_ffmpeg(audio_path)
                    if audio_np is not None and len(audio_np) >= 16000:
                        segments, _ = model.transcribe(
                            audio_np,
                            beam_size=3,
                            vad_filter=False,
                            condition_on_previous_text=False,
                            no_speech_threshold=0.52,
                            log_prob_threshold=-0.95,
                            compression_ratio_threshold=2.2,
                        )
                        lines = []
                        last_txt = ""
                        for seg in segments:
                            if getattr(seg, "no_speech_prob", 0.0) > 0.55:
                                continue
                            if getattr(seg, "avg_logprob", 0.0) < -0.95:
                                continue
                            if getattr(seg, "compression_ratio", 0.0) > 2.2:
                                continue
                            txt = re.sub(r"\s+", " ", seg.text).strip()
                            if len(txt) < 2 or junk_re.search(txt):
                                continue
                            if txt.lower() == last_txt.lower():
                                continue
                            last_txt = txt
                            lines.append(f"{fmt_lrc_time(seg.start)} {txt}")
                        if len(lines) >= 3:
                            lrc_result = "\n".join(lines)
                except Exception as e:
                    print(f"  [GPU err {vid}] {e}", flush=True)
                finally:
                    try:
                        audio_path.unlink(missing_ok=True)
                    except Exception:
                        pass

            with seed_lock:
                stats["done"] += 1
                if lrc_result is not None:
                    seed[vid] = lrc_result
                    stats["ok"] += 1
                else:
                    stats["fail"] += 1

                d_cnt = stats["done"]
                o_cnt = stats["ok"]
                f_cnt = stats["fail"]
                if o_cnt > 0 and (d_cnt % 5 == 0 or d_cnt == len(pending)):
                    save_seed(seed)
                if d_cnt % 10 == 0 or d_cnt == len(pending) or d_cnt == 1:
                    elapsed = time.time() - t0
                    rate = d_cnt / max(elapsed, 0.1)
                    eta_min = (len(pending) - d_cnt) / max(rate, 0.01) / 60.0
                    print(
                        f"  [Whisper {d_cnt}/{len(pending)}] OK: {o_cnt} | Skip/Err: {f_cnt} | "
                        f"{rate:.2f} pistas/s | ETA: {eta_min:.1f} min | Total seed: {len(seed)}",
                        flush=True,
                    )

    prod_thread = threading.Thread(target=producer, daemon=True)
    prod_thread.start()
    gpu_threads = [
        threading.Thread(target=gpu_worker, args=(m,), daemon=True)
        for m in models
    ]
    for th in gpu_threads:
        th.start()

    try:
        for th in gpu_threads:
            th.join()
    except KeyboardInterrupt:
        stop_event.set()
        print("\nInterrumpido; guardando progreso...", flush=True)
    finally:
        stop_event.set()
        save_seed(seed)
        shutil.rmtree(work_dir, ignore_errors=True)

    print(
        f"Fase 2 terminada: +{stats['ok']} transcritas (total en lyrics_seed.json: {len(seed)}).",
        flush=True,
    )


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--phase", choices=["api", "whisper", "all"], default="all")
    parser.add_argument("--model", default="large-v3-turbo", help="faster-whisper model (small/medium/large-v3-turbo)")
    parser.add_argument("--limit", type=int, default=0, help="Max pending tracks for whisper (0 = all)")
    parser.add_argument("--api-workers", type=int, default=16, help="Parallel threads for oEmbed+LRCLIB")
    parser.add_argument("--dl-workers", type=int, default=2, help="Parallel yt-dlp prefetch threads")
    parser.add_argument("--gpu-workers", type=int, default=1, help="Parallel CUDA model instances")
    parser.add_argument("--dl-delay", type=float, default=2.5, help="Delay per yt-dlp download to avoid 429")
    parser.add_argument("--priority", default="", help="Substring to prioritize at the start of whisper batch")
    args = parser.parse_args()

    if args.phase in ("whisper", "all"):
        _ensure_cuda_ld_path()

    tracks = json.loads(YO_SEED.read_text(encoding="utf-8"))
    seed: dict[str, str] = json.loads(OUT_SEED.read_text(encoding="utf-8")) if OUT_SEED.exists() else {}

    if args.phase in ("api", "all"):
        run_api_phase(tracks, seed, args.api_workers)

    if args.phase in ("whisper", "all"):
        run_whisper_phase(
            tracks,
            seed,
            model_name=args.model,
            limit=args.limit,
            dl_workers=args.dl_workers,
            gpu_workers=args.gpu_workers,
            dl_delay=args.dl_delay,
            priority_query=args.priority,
        )


if __name__ == "__main__":
    main()
