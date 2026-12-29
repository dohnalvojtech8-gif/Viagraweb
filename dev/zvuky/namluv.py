"""Namluví hlášky z hlasky.json. python3 namluv.py <pracovní složka> [hrdinové...]
Předlohu hlasu řekne Piper (jirka CC0, kasandra CC BY 4.0), posune se výškou a ZONOS3-Mini (Apache 2.0) pak mluví
stejným hlasem s výrazem. Každá hláška se zkusí víckrát a vybere se ta, kterou Whisper nejlíp rozumí.
Prostředí a modely: /mnt/project-files/hra/zvuk/nastroje."""
import sys, os, json, subprocess
sys.path[:0] = ["/tmp/hlas", os.path.dirname(os.path.abspath(__file__))]
os.environ.update(HF_HOME="/tmp/hlas/hf", HF_HUB_OFFLINE="1")
import numpy as np, torch, librosa, soundfile as sf, re, unicodedata, difflib
from transformers import WhisperProcessor, WhisperForConditionalGeneration
import mluv
from zdroje import vyska

VEN = sys.argv[1]
KDE = os.path.dirname(os.path.abspath(__file__))
VSE = {k: v for k, v in json.load(open(f"{KDE}/hlasky.json")).items() if k != "_"}
P, G = mluv.P, mluv.G
R_ = P.codec_feature_extractor.sampling_rate
wp, wm = WhisperProcessor.from_pretrained("/tmp/hlas/wh"), WhisperForConditionalGeneration.from_pretrained("/tmp/hlas/wh")
nz = lambda s: re.sub(r"[^a-z ]", "", unicodedata.normalize("NFKD", s.lower()).encode("ascii", "ignore").decode()).strip()


def skore(f, t):
    x, _ = librosa.load(f, sr=16000)
    with torch.no_grad():
        o = wm.generate(wp(x, sampling_rate=16000, return_tensors="pt").input_features, language="cs", task="transcribe", max_new_tokens=40)
    s = wp.batch_decode(o, skip_special_tokens=True)[0]
    y, _ = librosa.effects.trim(x, top_db=35)
    navic = max(0.0, len(y) / 16000 - 0.9 - 0.11 * len(t)) * 0.4        # dlouhé natahování a šum na konci
    return difflib.SequenceMatcher(None, nz(t), nz(s)).ratio() - navic, s


def predloha(h):
    d = VSE[h]
    f = f"{VEN}/{h}/predloha.wav"
    text = " ".join([d["vyber"], d["start"], d["utok"], d["pohyb2"], d["zabiti"], d["r"]])
    subprocess.run(["/tmp/hlas/v/bin/piper", "-m", f"/tmp/hlas/piper/{d['zaklad']}.onnx", "-f", f], input=text.encode(), check=True, capture_output=True)
    x, _ = librosa.load(f, sr=R_)
    if d["ton"]:
        x = librosa.effects.time_stretch(vyska(x, d["ton"]), rate=2 ** (-d["ton"] / 12 * 0.8))      # výška i velikost těla, tempo zpátky
    return P._process_audio([x.astype(np.float32)], sampling_rate=R_)[0].cpu()


def rekni(text, hlas, f, seed):
    k = {"language": "cs", "speaker_audio_codes": [hlas], "condition_values": {"fmax": 20000.0, "loudness": -18.0}}
    m = [{"role": "user", "content": [{"type": "audio"}, {"type": "text", "text": text}]}]
    i = P.apply_chat_template(m, tokenize=True, return_dict=True, processor_kwargs=k)
    torch.manual_seed(seed)
    with torch.no_grad():
        o = G.generate(**i, return_dict_in_generate=True)
    P.save_audio(P.decode(o.audio_sequences, o.sequences), f)


for h in sys.argv[2:] or VSE:
    os.makedirs(f"{VEN}/{h}/pokusy", exist_ok=True)
    zapis = f"{VEN}/{h}/vyber.json"
    hotove = json.load(open(zapis)) if os.path.exists(zapis) else {}
    hlas = predloha(h)
    for klic, text in VSE[h].items():
        if klic in ("zaklad", "ton", "uprava") or hotove.get(klic, {}).get("text") == text:
            continue
        nej = (-1, "", "")
        for seed in range(1, 5):
            f = f"{VEN}/{h}/pokusy/{klic}-{seed}.wav"
            try:
                rekni(text, hlas, f, seed)
                s, slysel = skore(f, text)
            except Exception as e:
                print("CHYBA", h, klic, seed, repr(e)[:150], flush=True)
                continue
            if s > nej[0]:
                nej = (s, f, slysel)
            if s > 0.93:
                break
        hotove[klic] = {"text": text, "skore": round(nej[0], 2), "soubor": nej[1], "slysel": nej[2]}
        json.dump(hotove, open(zapis, "w"), ensure_ascii=False, indent=1)
        print(h, klic, seed, round(nej[0], 2), text, "|", nej[2], flush=True)
print("HOTOVO")
