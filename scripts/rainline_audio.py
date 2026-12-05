"""Offline Rainline audio candidates. No installs, live inference or automatic publication."""
import argparse
import array
import hashlib
import json
import math
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import wave

ROOT = Path(__file__).resolve().parents[1]
RATE = 48000
# ID: (generation seconds, maximum mastered seconds, channels, loop, description)
CUES = {
    "bed": (24,24,2,True,"Quiet upscale nighttime casino room tone, soft indistinct crowd murmur, gentle ventilation, distant occasional ceramic chips, no intelligible speech, no music, no beeps, natural spacious recording"),
    "air": (16,16,1,True,"Quiet lounge interior ventilation with subtle distant glassware, soft warm room tone, no voices, music or electrical tones"),
    "motor": (12,12,1,True,"Soft low mechanical ventilation of a modern arcade cabinet, smooth fan air and subtle motor texture, no alarm, melody or electronic beep"),
    "card": (2,0.55,1,False,"One playing card sliding onto soft poker felt, natural close recorded paper friction, brief isolated event near start, no speech or music"),
    "dice": (2,1.2,1,False,"Small hard casino dice rolling and settling on a padded craps table, realistic irregular clatter, one isolated event near start, no speech or music"),
    "machine": (3,1.3,1,False,"One satisfying tactile arcade mechanical switch click and brief physical reel movement, quiet mechanical sound, no electronic beep, music or voice"),
    "step_left": (2,0.45,1,False,"One weighted boot heel-to-toe contact on polished stone tile, restrained metallic armor movement, isolated natural Foley near start"),
    "step_right": (2,0.45,1,False,"One weighted boot step on polished stone tile, slightly different sole contact and soft mechanical joint movement, isolated natural Foley near start"),
    "chips": (2,0.8,1,False,"Small stack of authentic ceramic poker chips set onto felt, three irregular hard ceramic clacks, close realistic Foley near start, no coins or music"),
    "check": (2,0.35,1,False,"Two soft fingertip knocks on padded poker table felt, restrained dry natural Foley near start, no voice or music"),
    "fold": (2,0.5,1,False,"Two playing cards pushed across felt, brief soft paper swish, isolated natural Foley near start, no speech or music"),
    "music": (120,120,2,True,"Sophisticated nocturnal cyberpunk lounge, dark jazz and slow trip-hop instrumental, brushed drums, warm Rhodes chords, round bass, sparse muted trumpet, spacious noir atmosphere, subtle progression, no vocals, no harsh synth leads, no abrupt climax"),
}

def digest(path):
    h = hashlib.sha256()
    with path.open("rb") as f:
        for chunk in iter(lambda:f.read(1024*1024),b""):
            h.update(chunk)
    return h.hexdigest()

def git_head(path):
    return subprocess.check_output(["git","-C",str(path),"rev-parse","HEAD"],text=True).strip()

def write_json(path, value):
    with tempfile.NamedTemporaryFile(dir=path.parent, mode="w", encoding="utf-8", delete=False) as f:
        json.dump(value,f,indent=2)
        temp = Path(f.name)
    os.replace(temp,path)

def master(raw, output, ident):
    _, duration, channels, loop, _ = CUES[ident]
    with tempfile.TemporaryDirectory() as tmp:
        pcm = Path(tmp)/"decoded.wav"
        subprocess.run(["ffmpeg","-nostdin","-v","error","-y","-i",str(raw),
                        "-ac",str(channels),"-ar",str(RATE),"-c:a","pcm_s16le",str(pcm)],check=True)
        with wave.open(str(pcm),"rb") as f:
            data = array.array("h",f.readframes(f.getnframes()))
    if sys.byteorder != "little":
        data.byteswap()
    if not data or max(abs(v) for v in data)<100:
        raise ValueError("Silent candidate")
    frames = len(data)//channels
    if not loop:
        # Trim leading silence to the first meaningful onset, keeping 12 ms pre-roll.
        threshold = max(80,max(abs(v) for v in data)//30)
        first = next((i for i in range(frames) if max(abs(v) for v in data[i*channels:(i+1)*channels]) >= threshold),0)
        start = max(0,first-int(.012*RATE))
        data = data[start*channels:(start+round(duration*RATE))*channels]
        frames = len(data)//channels
        fade = min(int(.012*RATE),frames//4)
        for n in range(fade):
            for c in range(channels):
                data[n*channels+c] = round(data[n*channels+c]*n/fade)
                end = (frames-1-n)*channels+c
                data[end] = round(data[end]*n/fade)
    else:
        data = data[:round(duration*RATE)*channels]
        frames = len(data)//channels
        if frames < RATE*duration*.75:
            raise ValueError("Loop source too short")
        overlap = min(RATE if ident=="music" else RATE//3,frames//8)
        cross = array.array("h")
        for n in range(overlap):
            t = n/overlap
            for c in range(channels):
                cross.append(round(data[(frames-overlap+n)*channels+c]*(1-t)+data[n*channels+c]*t))
        data = data[overlap*channels:-overlap*channels]+cross
    if len(data)<RATE*channels*.1:
        raise ValueError("Candidate too short")
    peak = max(abs(v) for v in data)
    rms = math.sqrt(sum(v*v for v in data)/len(data))
    if rms<20:
        raise ValueError("Nearly silent candidate")
    target = -23 if loop else -20
    gain = min(32767*10**(target/20)/rms,32767*10**(-3/20)/peak)
    result = array.array("h",(round(v*gain) for v in data))
    if sys.byteorder!="little":
        result.byteswap()
    with wave.open(str(output),"wb") as f:
        f.setparams((channels,2,RATE,0,"NONE","not compressed"))
        f.writeframes(result.tobytes())
    return inspect_wav(output,ident)

def inspect_wav(path,ident):
    _,duration,channels,loop,_ = CUES[ident]
    with wave.open(str(path),"rb") as f:
        if (f.getnchannels(),f.getsampwidth(),f.getframerate())!=(channels,2,RATE):
            raise ValueError("Expected mastered PCM16 48 kHz channel layout")
        seconds = f.getnframes()/RATE
        data = array.array("h",f.readframes(f.getnframes()))
    if sys.byteorder!="little":
        data.byteswap()
    if not data or not (.1<=seconds<=duration+.01) or (loop and seconds<duration*.7):
        raise ValueError("Duration invalid")
    peak=max(abs(v) for v in data)
    rms=math.sqrt(sum(v*v for v in data)/len(data))
    if not 100<=peak<=23200 or rms<20:
        raise ValueError("Silence or excessive peak")
    return {"seconds":round(seconds,4),"peak":peak,"rms":round(rms,3),"channels":channels}

def gpu_idle(max_used):
    row=subprocess.check_output(["nvidia-smi","--query-gpu=memory.used,temperature.gpu","--format=csv,noheader,nounits"],text=True).strip().splitlines()
    if len(row)!=1:
        raise RuntimeError("Expected one monitored GPU")
    try:
        used,temp=map(float,row[0].split(","))
    except ValueError as exc:
        raise RuntimeError("GPU telemetry is not numeric; refusing to generate") from exc
    if not (math.isfinite(used) and math.isfinite(temp) and 0<=used and 0<temp):
        raise RuntimeError("GPU telemetry is invalid; refusing to generate")
    print(f"GPU: {used:.1f} MiB used, {temp:.2f} C",flush=True)
    if used>max_used or temp>=80:
        raise RuntimeError(f"GPU not idle/safe: {used} MiB, {temp} C; stop game, models and other render jobs first")

def generate(args):
    # Lock the existing Anubis audio lane. Other Factory jobs must be stopped.
    import fcntl
    if not args.idle_confirmed:
        raise ValueError("Confirm game, Ollama and Factory jobs are stopped with --idle-confirmed")
    os.environ.update(HF_HUB_OFFLINE="1",TRANSFORMERS_OFFLINE="1",HF_HUB_DISABLE_PROGRESS_BARS="1")
    args.candidates.mkdir(parents=True,exist_ok=True)
    import shutil
    if shutil.disk_usage(args.candidates).free < 1024**3:
        raise RuntimeError("Need at least 1 GiB free for candidate generation")
    selected=[i for i in CUES if (i=="music")== (args.action=="music")]
    if args.id:
        if len(set(args.id))!=len(args.id) or not set(args.id)<=set(selected):
            raise ValueError("Cue IDs must match selected generation engine")
        selected=args.id
    with (Path.home()/".anubis-audio.lock").open("a") as lock:
        fcntl.flock(lock,fcntl.LOCK_EX|fcntl.LOCK_NB)
        gpu_idle(1800)
        if args.action=="sfx":
            from huggingface_hub import hf_hub_download
            from stable_audio_3 import StableAudioModel
            from stable_audio_3.model_configs import ModelConfig
            import torchaudio
            repo="stabilityai/stable-audio-3-small-sfx"
            if not args.model_revision or len(args.model_revision)!=40 or any(c not in "0123456789abcdef" for c in args.model_revision):
                raise ValueError("Supply the already cached exact Stable Audio revision from your existing pin")
            old=ModelConfig.resolve
            def resolve(config):
                if config.repo_id!=repo:
                    return old(config)
                return tuple(hf_hub_download(repo_id=repo,filename=n,revision=args.model_revision,local_files_only=True)
                             for n in (config.config_path,config.ckpt_path))
            ModelConfig.resolve=resolve
            upstream=git_head(args.upstream)
            if subprocess.check_output(["git","-C",str(args.upstream),"status","--porcelain","--untracked-files=no"],text=True).strip():
                raise ValueError("Stable Audio checkout has tracked local changes; inspect before generation")
            model=StableAudioModel.from_pretrained("small-sfx",device="cuda",model_half=True)
            provenance={"model":repo,"revision":args.model_revision,"upstream":upstream,"auxiliary_encoder":"cached upstream-managed"}
            def render(ident,raw,seed):
                seconds,_,_,_,prompt=CUES[ident]
                audio=model.generate(prompt=prompt,duration=seconds,steps=8,cfg_scale=1.0,seed=seed,
                                     sample_size=model.model_config["sample_size"])
                torchaudio.save(str(raw),audio[0].cpu(),model.model.sample_rate)
        else:
            if args.nightgrid is None:
                raise ValueError("Supply existing NightGrid checkout with --nightgrid")
            sys.path.insert(0,str(args.nightgrid/"tools/audio"))
            import nightgrid_music_batch as music
            profile=music.PROFILES["legacy"]
            pin=music.checkpoint_record(profile,"legacy")
            dit,lm,Params,Config,generate_music=music.load_models(profile,"legacy")
            after=music.checkpoint_record(profile,"legacy")
            music.validate_initial_sync(pin,after,profile)
            provenance={"model":"ACE-Step 1.5","factory_commit":git_head(args.nightgrid),"checkpoints":after}
            def render(ident,raw,seed):
                seconds,_,_,_,prompt=CUES[ident]
                p=Params(task_type="text2music",caption=prompt,lyrics="[Instrumental]",instrumental=True,
                         thinking=True,bpm=78,keyscale="D minor",timesignature="4",duration=seconds,seed=seed,
                         inference_steps=profile["steps"],guidance_scale=profile["guidance"],shift=3.0)
                c=Config(batch_size=1,use_random_seed=False,seeds=[seed],audio_format="wav")
                result=generate_music(dit,lm,p,c,save_dir=str(raw.parent))
                if not result.success or len(result.audios)!=1:
                    raise RuntimeError("ACE-Step generation failed")
                import shutil
                shutil.copyfile(result.audios[0]["path"],raw)
        for ident in selected:
            wav=args.candidates/(ident+".wav")
            meta=args.candidates/(ident+".json")
            seed=47000+list(CUES).index(ident)+args.take*100
            if wav.exists() or meta.exists():
                if not wav.is_file() or not meta.is_file():
                    raise ValueError("Incomplete existing candidate: "+ident)
                record=json.loads(meta.read_text(encoding="utf-8"))
                if record.get("sha256")!=digest(wav) or record.get("seed")!=seed or record.get("prompt")!=CUES[ident][4] or record.get("provenance")!=provenance:
                    raise ValueError("Existing candidate differs; use a new candidate directory")
                print("Verified existing",ident,flush=True)
                continue
            print("Generating",ident,flush=True)
            with tempfile.TemporaryDirectory(dir=args.candidates) as tmp:
                raw=Path(tmp)/"raw.wav"
                prepared=Path(tmp)/"master.wav"
                render(ident,raw,seed)
                metrics=master(raw,prepared,ident)
                gpu_idle(12288)
                record={"id":ident,"seed":seed,"prompt":CUES[ident][4],"provenance":provenance,
                        "sha256":digest(prepared),"raw_sha256":digest(raw),"metrics":metrics,"reviewed":False}
                os.replace(raw,args.candidates/(ident+".raw.wav"))
                os.replace(prepared,wav)
                write_json(meta,record)
                print(ident,metrics,flush=True)

def approve(args):
    if not args.listened or not args.rights_checked:
        raise ValueError("Approval requires listening review and model/output rights confirmation")
    selected=args.id or list(CUES)
    if len(set(selected))!=len(selected) or not set(selected)<=set(CUES):
        raise ValueError("Invalid cue selection")
    # Publish to a NEW directory so a live bank is never partially replaced.
    if args.bank.exists():
        raise FileExistsError("Choose a new bank directory")
    records={}
    for ident in selected:
        wav=args.candidates/(ident+".wav")
        record=json.loads((args.candidates/(ident+".json")).read_text(encoding="utf-8"))
        if (record.get("id")!=ident or record.get("sha256")!=digest(wav) or
            record.get("metrics")!=inspect_wav(wav,ident) or not record.get("provenance")):
            raise ValueError("Candidate verification failed: "+ident)
        records[ident]=record
    import shutil
    args.bank.parent.mkdir(parents=True,exist_ok=True)
    with tempfile.TemporaryDirectory(dir=args.bank.parent) as tmp:
        stage=Path(tmp)/"bank"
        stage.mkdir()
        for ident,record in records.items():
            target=stage/(ident+".wav")
            shutil.copyfile(args.candidates/target.name,target)
            if digest(target)!=record["sha256"]:
                raise ValueError("Copy verification failed")
        write_json(stage/"bank.json",{"schema":1,"reviewed":True,"rights_checked":True,"assets":records})
        stage.rename(args.bank)
    print("Approved bank:",args.bank)

def main(argv=None):
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("action",choices=("plan","sfx","music","approve"))
    p.add_argument("--candidates",type=Path,default=ROOT/"artifacts/audio-candidates/take-1")
    p.add_argument("--bank",type=Path,default=ROOT/"godot-broadcast/audio-local")
    p.add_argument("--id",action="append",choices=list(CUES))
    p.add_argument("--take",type=int,default=1)
    p.add_argument("--upstream",type=Path,default=Path.home()/"stable-audio-3-anubis")
    p.add_argument("--model-revision")
    p.add_argument("--nightgrid",type=Path)
    p.add_argument("--idle-confirmed",action="store_true")
    p.add_argument("--listened",action="store_true")
    p.add_argument("--rights-checked",action="store_true")
    args=p.parse_args(argv)
    if args.action=="plan":
        for ident in CUES:
            print(ident,CUES[ident][0],CUES[ident][4])
    elif args.action=="approve":
        approve(args)
    else:
        generate(args)
    return 0

if __name__=="__main__":
    raise SystemExit(main())
