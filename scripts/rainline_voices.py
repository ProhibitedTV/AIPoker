"""Generate original, consistent Rainline cast voices offline; approve only after listening."""
import argparse
import array
import hashlib
import json
import math
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile
import wave

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
from scripts.rainline_audio import digest, gpu_idle, write_json

RATE = 48000
PLAN = ROOT / "godot-broadcast/cast_voice_plan.json"


def plan():
    data = json.loads(PLAN.read_text(encoding="utf-8"))
    assert data["schema"] == 1
    text = (ROOT/"godot-broadcast/table_talk.gd").read_text(encoding="utf-8")
    raw = re.search(r"const LINES := (\[.*?\])\nconst DWELL_MS",text,re.S)[1]
    rows = json.loads(re.sub(r",\s*]","]",raw))
    assert [c["id"] for c in data["cast"]] == ["atlas","vega","nova","echo"]
    assert [c["seat"] for c in data["cast"]] == list(range(4))
    expected = [{"id":f'{cast["id"]}_{i}',"seat":seat,"text":line}
                for seat,cast in enumerate(data["cast"]) for i,line in enumerate(rows[seat])]
    if data["lines"] != expected:
        raise ValueError("Voice plan differs from caption source; reconcile before generating")
    return data


def pcm(path, maximum):
    with wave.open(str(path),"rb") as f:
        if (f.getnchannels(),f.getsampwidth(),f.getframerate()) != (1,2,RATE):
            raise ValueError("Expected mono 48 kHz PCM16")
        frames = f.getnframes()
        if not RATE//4 <= frames <= maximum*RATE:
            raise ValueError(f"Duration {frames/RATE:.2f}s outside caption/reference limit; regenerate, do not truncate")
        samples = array.array("h",f.readframes(frames))
    if sys.byteorder != "little":
        samples.byteswap()
    if len(samples)!=frames or not samples:
        raise ValueError("Incomplete PCM")
    peak=max(abs(v) for v in samples)
    rms=math.sqrt(sum(v*v for v in samples)/len(samples))
    if peak<100 or rms<20:
        raise ValueError("Silent voice")
    return samples, {"frames":frames,"peak":peak,"rms":round(rms,3)}


def master(raw, target, maximum):
    with tempfile.TemporaryDirectory() as temp:
        mono=Path(temp)/"mono.wav"
        subprocess.run(["ffmpeg","-nostdin","-v","error","-y","-i",str(raw),
                        "-ac","1","-ar",str(RATE),"-c:a","pcm_s16le",str(mono)],check=True)
        samples,stats=pcm(mono,maximum)
    gain=min(32767*10**(-22/20)/stats["rms"],32767*10**(-3/20)/stats["peak"],4)
    values=array.array("h",(round(v*gain) for v in samples))
    if sys.byteorder!="little":
        values.byteswap()
    with wave.open(str(target),"wb") as f:
        f.setparams((1,2,RATE,0,"NONE","not compressed"))
        f.writeframes(values.tobytes())
    return pcm(target,maximum)[1]


def verify(folder, spec, maximum, model, reference_sha=None):
    ident=spec["id"]
    record=json.loads((folder/(ident+".json")).read_text(encoding="utf-8"))
    wav=folder/(ident+".wav")
    if (record["spec"]!=spec or record["model"]!=model or
        record["reference_sha256"]!=reference_sha or record["sha256"]!=digest(wav) or
        record["metrics"]!=pcm(wav,maximum)[1] or record["metrics"]["peak"]>23200):
        raise ValueError("Changed or invalid candidate: "+ident)
    return record


def generate(args,data):
    import fcntl
    if not args.idle_confirmed:
        raise ValueError("Stop the game, Ollama and other GPU jobs; then pass --idle-confirmed")
    if args.action=="render" and not args.references_listened:
        raise ValueError("Listen to each original cast reference before rendering")
    os.environ.update(HF_HUB_OFFLINE="1",TRANSFORMERS_OFFLINE="1")
    import torch
    import soundfile as sf
    from huggingface_hub import snapshot_download
    from qwen_tts import Qwen3TTSModel
    args.candidates.mkdir(parents=True,exist_ok=True)
    refs=args.candidates/"references"
    clips=args.candidates/"clips"
    refs.mkdir(exist_ok=True)
    clips.mkdir(exist_ok=True)
    with (Path.home()/".anubis-audio.lock").open("a") as lock:
        fcntl.flock(lock,fcntl.LOCK_EX|fcntl.LOCK_NB)
        gpu_idle(1800)
        design=args.action=="design"
        pin=data["design" if design else "base"]
        ref_records={}
        if not design:
            for cast in data["cast"]:
                ref_records[cast["seat"]]=verify(refs,cast,15,data["design"])
        model=Qwen3TTSModel.from_pretrained(
            snapshot_download(pin["repo"],revision=pin["revision"],local_files_only=True),
            local_files_only=True,device_map="cuda",dtype=torch.bfloat16,attn_implementation="sdpa")
        rows=data["cast"] if design else data["lines"]
        folder=refs if design else clips
        failures=[]
        for index,spec in enumerate(rows):
            ident=spec["id"]
            refsha=None if design else ref_records[spec["seat"]]["sha256"]
            maximum=15 if design else 3
            if (folder/(ident+".json")).exists():
                verify(folder,spec,maximum,pin,refsha)
                print("Verified existing",ident,flush=True)
                continue
            seed=args.seed+index
            torch.manual_seed(seed)
            torch.cuda.manual_seed_all(seed)
            print("Generating",ident,flush=True)
            if design:
                wavs,rate=model.generate_voice_design(text=spec["reference"],language="English",instruct=spec["direction"])
            else:
                cast=data["cast"][spec["seat"]]
                wavs,rate=model.generate_voice_clone(text=spec["text"],language="English",
                    ref_audio=str(refs/(cast["id"]+".wav")),ref_text=cast["reference"],x_vector_only_mode=False)
            with tempfile.TemporaryDirectory(dir=folder) as tmp:
                raw=Path(tmp)/"raw.wav"
                prepared=Path(tmp)/"master.wav"
                sf.write(raw,wavs[0],rate,subtype="FLOAT")
                try:
                    metrics=master(raw,prepared,maximum)
                except ValueError as exc:
                    shutil.copyfile(raw,folder/(ident+".rejected.wav"))
                    failures.append(ident)
                    print("Rejected",ident,str(exc),flush=True)
                    continue
                gpu_idle(12288)
                record={"spec":spec,"model":pin,"seed":seed,"reference_sha256":refsha,
                        "sha256":digest(prepared),"metrics":metrics,"raw_sha256":digest(raw)}
                os.replace(raw,folder/(ident+".raw.wav"))
                os.replace(prepared,folder/(ident+".wav"))
                write_json(folder/(ident+".json"),record)
        if failures:
            raise ValueError("Rejected candidates (new directory/seed for another take): "+", ".join(failures))


def approve(args,data):
    if not (args.listened and args.rights_checked and args.references_listened):
        raise ValueError("Explicit reference and final clip listening plus rights confirmation required")
    if args.bank.exists():
        raise FileExistsError("Choose a new voice bank directory")
    refs=args.candidates/"references"
    clips=args.candidates/"clips"
    records={cast["seat"]:verify(refs,cast,15,data["design"]) for cast in data["cast"]}
    assets={}
    for spec in data["lines"]:
        record=verify(clips,spec,3,data["base"],records[spec["seat"]]["sha256"])
        assets[spec["id"]]={**spec,"sha256":record["sha256"],"generation":record}
    args.bank.parent.mkdir(parents=True,exist_ok=True)
    with tempfile.TemporaryDirectory(dir=args.bank.parent) as temp:
        stage=Path(temp)/"voice-bank"
        stage.mkdir()
        for ident,record in assets.items():
            target=stage/(ident+".wav")
            shutil.copyfile(clips/target.name,target)
            if digest(target)!=record["sha256"]:
                raise ValueError("Copy failed integrity check")
        write_json(stage/"voices.json",{"schema":1,"reviewed":True,"rights_checked":True,
            "references":[records[i] for i in range(4)],"assets":assets})
        stage.rename(args.bank)
    print("Approved voice bank:",args.bank)


def main(argv=None):
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("action",choices=("plan","design","render","approve"))
    parser.add_argument("--candidates",type=Path,default=ROOT/"artifacts/voice-candidates/take-1")
    parser.add_argument("--bank",type=Path,default=ROOT/"godot-broadcast/voice-local")
    parser.add_argument("--seed",type=int,default=48100)
    parser.add_argument("--idle-confirmed",action="store_true")
    parser.add_argument("--references-listened",action="store_true")
    parser.add_argument("--listened",action="store_true")
    parser.add_argument("--rights-checked",action="store_true")
    args=parser.parse_args(argv)
    data=plan()
    if args.action=="plan":
        for cast in data["cast"]:
            print(cast["id"],cast["direction"])
        for line in data["lines"]:
            print(line["id"],line["text"])
    elif args.action=="approve":
        approve(args,data)
    else:
        generate(args,data)
    return 0


if __name__=="__main__":
    raise SystemExit(main())
