"""Validate the packaged Vosk dictionary through the actual Windows DLL.

Optional --samples accepts mono, PCM16 WAV files named for their spell IDs.
The score measures these samples only, not microphone or headset accuracy.
"""
import argparse
import ctypes as C
import json
import os
from pathlib import Path
import wave


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--samples", type=Path)
    args = parser.parse_args()
    folder = Path(__file__).resolve().parents[2] / "mod/plugins/voice/vosk"
    with os.add_dll_directory(str(folder)):
        api = C.CDLL(str(folder / "libvosk.dll"))

    def bind(name, result, *parameters):
        function = getattr(api, "vosk_" + name)
        function.argtypes = parameters
        function.restype = result
        return function

    bind("set_log_level", None, C.c_int)(-1)
    model = bind("model_new", C.c_void_p, C.c_char_p)(os.fsencode(folder / "model"))
    assert (folder / "model/am/final.mdl").is_file(), "Original plugin model layout missing"
    assert model, "Original acoustic model could not load"
    free_model = bind("model_free", None, C.c_void_p)
    find_word = bind("model_find_word", C.c_int, C.c_void_p, C.c_char_p)
    grammar = {}
    try:
        for line in (folder / "keywords.txt").read_text(encoding="utf-8").splitlines():
            if not line.strip() or line.startswith("#"):
                continue
            phrase, command = (part.strip() for part in line.rsplit("@", 1))
            assert phrase not in grammar, f"Duplicate phrase: {phrase}"
            for word in phrase.split():
                assert find_word(model, word.encode("utf-8")) >= 0, f"Unknown word: {word}"
            grammar[phrase] = command
        new_recognizer = bind("recognizer_new_grm", C.c_void_p, C.c_void_p, C.c_float, C.c_char_p)
        grammar_json = json.dumps([*grammar, "[unk]"], ensure_ascii=False).encode("utf-8")
        recognizer = new_recognizer(model, 16000, grammar_json)
        assert recognizer, "Could not construct recognition grammar"
        free = bind("recognizer_free", None, C.c_void_p)
        free(recognizer)
        print(f"Original Vosk model and {len(grammar)} phrases for {len(set(grammar.values()))} commands passed")
        if args.samples:
            accepted = bind("recognizer_accept_waveform", C.c_int, C.c_void_p, C.c_char_p, C.c_int)
            final = bind("recognizer_final_result", C.c_char_p, C.c_void_p)
            matched, total = 0, 0
            for sample in sorted(args.samples.glob("*.wav")):
                with wave.open(str(sample), "rb") as source:
                    assert source.getnchannels() == 1 and source.getsampwidth() == 2, sample
                    recognizer = new_recognizer(model, source.getframerate(), grammar_json)
                    try:
                        pcm = source.readframes(source.getnframes())
                        accepted(recognizer, pcm, len(pcm))
                        phrase = json.loads(final(recognizer))["text"]
                        command = grammar.get(phrase)
                        expected = "BasicShot" if sample.stem == "BasicCast" else sample.stem
                        matched += command == expected
                        total += 1
                        print(f"{expected}: {command or 'unrecognized'} ({phrase})")
                    finally:
                        free(recognizer)
            print(f"Exact command matches: {matched}/{total}")
    finally:
        free_model(model)


if __name__ == "__main__":
    main()
