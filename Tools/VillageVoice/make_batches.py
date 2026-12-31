#!/usr/bin/env python3
"""Step 1 of recording the village game's voices: groups the script into batches to send to ElevenLabs.

The script itself comes from the game, so it never has to be typed out:

    TEST_RUNNER_VILLAGE_VOICE_DUMP=$PWD/Tools/VillageVoice/script.json xcodebuild test ... \
        -only-testing:LearnChineseTests/VillageVoiceTests

Each character's lines are packed into a few passages (one voice, one generation each), because one
generation per line would mean hundreds of calls. `cut_clips.py` cuts the passages back into lines.

    python3 Tools/VillageVoice/make_batches.py          # writes batches.json, keeps recorded batches as they are

Batches that already have a recording in ./raw are never reshuffled; lines that are new since then go
into fresh batches, so only those need generating.

    python3 Tools/VillageVoice/make_batches.py "chen|青瓦路1号，记住了！搬家辛苦了，以后常来！"

records a line again that came out wrong: it goes into a fresh batch, and the newest recording of a line wins.
"""

import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent
SCRIPT = ROOT / "script.json"
VOICES = ROOT / "voices.json"
BATCHES = ROOT / "batches.json"
RAW = ROOT / "raw"

# Characters per passage. Short enough that the voice does not drift, long enough to keep the call count low.
PASSAGE = 300
WORDS_PER_PASSAGE = 23
ENDINGS = "。！？…!?"


def spoken(text):
    """What is sent for a line: single words get a full stop so they are said as statements."""
    return text if text[-1] in ENDINGS else text + "。"


def main():
    script = json.loads(SCRIPT.read_text())
    voices = json.loads(VOICES.read_text())
    batches = json.loads(BATCHES.read_text()) if BATCHES.exists() else []

    wanted = {(line["speaker"], line["text"]) for line in script}
    kept = []
    for batch in batches:
        if (RAW / f"{batch['id']}.mp3").exists():
            kept.append(batch)
    again = {tuple(argument.split("|", 1)) for argument in sys.argv[1:]}
    if again - wanted:
        sys.exit(f"Not in the script: {sorted(again - wanted)}")
    covered = ({(batch["speaker"], text) for batch in kept for text in batch["lines"]} & wanted) - again

    numbers = {}
    for batch in kept:
        speaker, number = batch["id"].rsplit("_", 1)
        numbers[speaker] = max(numbers.get(speaker, -1), int(number))

    fresh = []
    for speaker, voice in voices.items():
        pending = [line["text"] for line in script if line["speaker"] == speaker and (speaker, line["text"]) not in covered]
        # Lone vocabulary words are recorded together, away from the sentences, so each is said on its own.
        words = [text for text in pending if speaker == "narrator" and text[-1] not in ENDINGS and len(text) <= 4]
        sentences = [text for text in pending if text not in words]

        # Even passages: no one-line stragglers at the end.
        total = sum(len(text) for text in sentences)
        limit = total / max(1, -(-total // PASSAGE))
        groups, current, size = [], [], 0
        for text in sentences:
            if current and size + len(text) / 2 > limit:
                groups.append(current)
                current, size = [], 0
            current.append(text)
            size += len(text)
        if current:
            groups.append(current)
        groups += [words[i:i + WORDS_PER_PASSAGE] for i in range(0, len(words), WORDS_PER_PASSAGE)]

        for lines in groups:
            numbers[speaker] = numbers.get(speaker, -1) + 1
            tag = voice.get("tag", "")
            prompt = (tag + " " if tag else "") + "\n\n".join(spoken(text) for text in lines)
            fresh.append({
                "id": f"{speaker}_{numbers[speaker]}",
                "speaker": speaker,
                "voice_id": voice["voice_id"],
                "model_id": voice.get("model_id", "eleven_v4"),
                "prompt": prompt,
                "lines": lines,
            })

    BATCHES.write_text(json.dumps(kept + fresh, ensure_ascii=False, indent=2) + "\n")
    characters = sum(len(batch["prompt"]) for batch in fresh)
    print(f"{len(kept)} recorded batches kept, {len(fresh)} to record ({characters} characters)")
    for batch in fresh:
        print(f"  {batch['id']}: {len(batch['lines'])} lines, {len(batch['prompt'])} characters")


if __name__ == "__main__":
    main()
