# Makes the phrases for the test caller: phrases.json -> out/*.mp3
# pip install piper-tts; the voice en-us-lessac-medium goes to model/ (release files of rhasspy/piper); ffmpeg is needed.
import os; os.makedirs("out", exist_ok=True)
import json,subprocess,wave,glob,sys
from piper import PiperVoice
m=glob.glob('model/*.onnx')[0]; v=PiperVoice.load(m)
P=json.load(open('phrases.json'))
for k,t in P.items():
    w=wave.open('tmp.wav','wb'); v.synthesize_wav(t,w); w.close()
    subprocess.run(['ffmpeg','-y','-loglevel','error','-i','tmp.wav','-ar','24000','-ac','1','-b:a','48k',f'out/{k}.mp3'],check=True)
    d=subprocess.run(['ffprobe','-v','error','-show_entries','format=duration','-of','csv=p=0',f'out/{k}.mp3'],capture_output=True,text=True).stdout.strip()
    print(k,d,t)
