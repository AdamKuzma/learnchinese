#!/usr/bin/env python3
"""Step 2 of recording the village game's voices: cuts the recorded passages in ./raw into one clip per line.

    python3 -m venv .venv && .venv/bin/pip install numpy faster-whisper pypinyin
    .venv/bin/python Tools/VillageVoice/cut_clips.py            # every recorded batch
    .venv/bin/python Tools/VillageVoice/cut_clips.py wang_2     # just these

A passage is `raw/<batch id>.mp3`, generated with ElevenLabs from the batch's prompt in batches.json.
The passage is transcribed with word timings, the transcript is lined up with the script, and each line is
cut out at the pause between it and its neighbours. The clips land in LearnChinese/Game/Voice together with
vg_voice_manifest.json, which is how the game finds the clip for a line.

report.json says how well every clip matches its line; anything under 0.9 is worth a listen.
Needs macOS (afconvert does the audio conversion).
"""

import difflib
import hashlib
import json
import subprocess
import sys
import tempfile
import wave
from pathlib import Path

import numpy as np
from pypinyin import lazy_pinyin

ROOT = Path(__file__).resolve().parent
RAW = ROOT / "raw"
BATCHES = ROOT / "batches.json"
REPORT = ROOT / "report.json"
OUT = ROOT.parent.parent / "LearnChinese" / "Game" / "Voice"
MANIFEST = OUT / "vg_voice_manifest.json"

RATE = 44100
FRAME = 0.01
QUIET_DB = -40.0          # relative to the passage's loudest frame
MIN_PAUSE = 0.10
LEAD, TAIL = 0.04, 0.14   # silence kept around a clip
TARGET_RMS = 0.085        # about -21 dBFS while speaking, the same for every voice
PEAK = 0.97


def clip_name(speaker, text):
    digest = hashlib.sha1(f"{speaker}|{text}".encode("utf-8")).hexdigest()[:10]
    return f"vg_voice_{speaker}_{digest}"


def is_cjk(character):
    return "\u4e00" <= character <= "\u9fff"


def tokens(text):
    """The sounds in a piece of text: toneless pinyin for characters, letters and digits as they are."""
    result = []
    for character in text:
        if is_cjk(character):
            result.append(lazy_pinyin(character)[0])
        elif character.isalnum():
            result.append(character.lower())
    return result


def load(mp3, folder):
    wav = Path(folder) / (mp3.stem + ".wav")
    subprocess.run(["afconvert", "-f", "WAVE", "-d", f"LEI16@{RATE}", "-c", "1", str(mp3), str(wav)], check=True)
    with wave.open(str(wav)) as handle:
        samples = np.frombuffer(handle.readframes(handle.getnframes()), dtype=np.int16)
    return samples.astype(np.float32) / 32768, wav


def loudness(samples):
    size = int(RATE * FRAME)
    count = len(samples) // size
    rms = np.sqrt((samples[:count * size].reshape(count, size) ** 2).mean(axis=1) + 1e-12)
    return rms, 20 * np.log10(rms / max(rms.max(), 1e-9))


def pauses(decibels):
    """Stretches of silence as (start, end) in seconds."""
    quiet = decibels < QUIET_DB
    runs, index = [], 0
    while index < len(quiet):
        if quiet[index]:
            end = index
            while end < len(quiet) and quiet[end]:
                end += 1
            if (end - index) * FRAME >= MIN_PAUSE:
                runs.append((index * FRAME, end * FRAME))
            index = end
        else:
            index += 1
    return runs


def transcribe(model, wav):
    """Every recognised sound with the time it was said."""
    heard = []
    segments, _ = model.transcribe(str(wav), language="zh", word_timestamps=True, initial_prompt="以下是普通话的句子。",
                                   condition_on_previous_text=False)
    for segment in segments:
        for word in segment.words or []:
            characters = [c for c in word.word if is_cjk(c) or c.isalnum()]
            if not characters:
                continue
            step = (word.end - word.start) / len(characters)
            for offset, character in enumerate(characters):
                heard.append((character, word.start + offset * step, word.start + (offset + 1) * step))
    return heard


def cut(batch, model, folder, newest):
    samples, wav = load(RAW / f"{batch['id']}.mp3", folder)
    duration = len(samples) / RATE
    rms, decibels = loudness(samples)
    quiet = pauses(decibels)
    heard = transcribe(model, wav)
    heard_tokens = [tokens(character)[0] for character, _, _ in heard]

    expected, owner = [], []
    for number, line in enumerate(batch["lines"]):
        for token in tokens(line):
            expected.append(token)
            owner.append(number)

    # Which recognised sound, if any, each expected sound lines up with.
    match = [None] * len(expected)
    matcher = difflib.SequenceMatcher(None, expected, heard_tokens, autojunk=False)
    for block in matcher.get_matching_blocks():
        for offset in range(block.size):
            match[block.a + offset] = block.b + offset

    count = len(batch["lines"])
    first = [None] * count
    last = [None] * count
    hits = [0] * count
    sizes = [0] * count
    for index, number in enumerate(owner):
        sizes[number] += 1
        if match[index] is None:
            continue
        hits[number] += 1
        _, start, end = heard[match[index]]
        first[number] = end if first[number] is None else first[number]
        last[number] = start

    # Cut between neighbours, in the longest pause between the last sound of one and the first of the next.
    # The recogniser lets a word's timing swallow the silence next to it, so the search runs from the start
    # of the last sound to the end of the first.
    cuts, unsure = [0.0], set()
    for number in range(count - 1):
        low, high = last[number], first[number + 1]
        if low is None or high is None:
            unsure.update((number, number + 1))
            known = [value for value in (low, high) if value is not None]
            low = high = known[0] if known else cuts[-1] + 1.0
        near = [(start, end) for start, end in quiet if end > low + 0.1 and start < high + 0.1 and end > cuts[-1] + 0.2]
        if near:
            start, end = max(near, key=lambda run: run[1] - run[0])
            cuts.append((start + end) / 2)
        else:
            unsure.update((number, number + 1))
            cuts.append(max((low + high) / 2, cuts[-1] + 0.05))
    cuts.append(duration)

    speaking = rms[decibels > QUIET_DB]
    gain = TARGET_RMS / max(float(np.sqrt((speaking ** 2).mean())), 1e-6) if len(speaking) else 1.0

    results = []
    for number, line in enumerate(batch["lines"]):
        if newest[(batch["speaker"], line)] != batch["id"]:
            continue  # recorded again in a later batch
        start, end = int(cuts[number] / FRAME), int(cuts[number + 1] / FRAME)
        loud = np.nonzero(decibels[start:end] > QUIET_DB)[0]
        if len(loud) == 0:
            results.append({"speaker": batch["speaker"], "text": line, "batch": batch["id"], "score": 0.0, "note": "silent"})
            continue
        begin = max(cuts[number], (start + loud[0]) * FRAME - LEAD)
        finish = min(cuts[number + 1], (start + loud[-1] + 1) * FRAME + TAIL)
        piece = samples[int(begin * RATE):int(finish * RATE)] * gain
        peak = float(np.abs(piece).max())
        if peak > PEAK:
            piece = piece * (PEAK / peak)
        fade = int(0.008 * RATE)
        piece[:fade] *= np.linspace(0, 1, fade)
        piece[-fade:] *= np.linspace(1, 0, fade)

        name = clip_name(batch["speaker"], line)
        temporary = Path(folder) / f"{name}.wav"
        with wave.open(str(temporary), "wb") as handle:
            handle.setnchannels(1)
            handle.setsampwidth(2)
            handle.setframerate(RATE)
            handle.writeframes((np.clip(piece, -1, 1) * 32767).astype(np.int16).tobytes())
        subprocess.run(["afconvert", "-f", "m4af", "-d", "aac", "-b", "64000", str(temporary), str(OUT / f"{name}.m4a")], check=True)

        # Listen to the finished clip on its own: this is what catches a cut in the wrong place.
        segments, _ = model.transcribe(str(temporary), language="zh", initial_prompt="以下是普通话的句子。",
                                       condition_on_previous_text=False)
        said = "".join(segment.text for segment in segments).strip()
        score = difflib.SequenceMatcher(None, tokens(line), tokens(said), autojunk=False).ratio()
        entry = {
            "speaker": batch["speaker"], "text": line, "batch": batch["id"], "clip": name,
            "seconds": round(finish - begin, 2), "heard": said, "score": round(score, 2),
            "aligned": round(hits[number] / max(1, sizes[number]), 2),
        }
        if number in unsure:
            entry["note"] = "cut by guesswork"
        results.append(entry)
    return results


def main():
    from faster_whisper import WhisperModel

    batches = json.loads(BATCHES.read_text())
    chosen = set(sys.argv[1:])
    recorded = [b for b in batches if (RAW / f"{b['id']}.mp3").exists()]
    todo = [b for b in recorded if not chosen or b["id"] in chosen]
    # A line recorded more than once belongs to the last batch that has it.
    newest = {(b["speaker"], line): b["id"] for b in recorded for line in b["lines"]}
    OUT.mkdir(parents=True, exist_ok=True)

    report = json.loads(REPORT.read_text()) if REPORT.exists() else []
    model = WhisperModel("small", device="cpu", compute_type="int8")
    with tempfile.TemporaryDirectory() as folder:
        for batch in todo:
            results = cut(batch, model, folder, newest)
            redone = {(r["speaker"], r["text"]) for r in results}
            report = [r for r in report if (r["speaker"], r["text"]) not in redone] + results
            doubtful = [r for r in results if r["score"] < 0.9 or "note" in r]
            print(f"{batch['id']}: {len(results)} clips, {len(doubtful)} to check")
            for r in doubtful:
                print(f"   {r['score']:.2f} {r.get('note', '')} | {r['text']} | heard: {r.get('heard', '')}")

    REPORT.write_text(json.dumps(report, ensure_ascii=False, indent=2) + "\n")
    manifest = {f"{r['speaker']}|{r['text']}": r["clip"] for r in report if "clip" in r}
    MANIFEST.write_text(json.dumps(dict(sorted(manifest.items())), ensure_ascii=False, indent=2) + "\n")
    print(f"{len(manifest)} clips in the manifest")


if __name__ == "__main__":
    main()
