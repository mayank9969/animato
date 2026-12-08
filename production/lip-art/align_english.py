"""Generate approximate English phoneme timing from the supplied voice clips.
Requires pocketsphinx and miniaudio. Run from the project root.
The recognizer aligns the exact supplied script; it does not rewrite dialogue.
"""
import json
import re
from pathlib import Path
import miniaudio
from pocketsphinx import Decoder

cues = json.loads(Path('src/timing.json').read_text())['en']
all_alignments = []
for i, cue in enumerate(cues, 1):
    decoder = Decoder(samprate=16000, loglevel='ERROR')
    # "unc" is intentional locked dialogue, not a transcription error.
    if decoder.lookup_word('unc') is None:
        decoder.add_word('unc', 'AH NG K', update=False)
    text = cue['text'].lower().replace('—', ' ').replace('’', "'")
    text = ' '.join(re.sub(r"[^a-z' ]+", ' ', text).split())
    missing = [word for word in text.split() if decoder.lookup_word(word) is None]
    if missing:
        raise ValueError(f'Line {i} contains missing dictionary entries: {missing}')
    pcm = miniaudio.decode_file(f'public/audio/en-{i:02}.mp3',
        output_format=miniaudio.SampleFormat.SIGNED16, nchannels=1,
        sample_rate=16000).samples.tobytes()
    decoder.set_align_text(text)
    decoder.start_utt(); decoder.process_raw(pcm, full_utt=True); decoder.end_utt()
    decoder.set_alignment()
    decoder.start_utt(); decoder.process_raw(pcm, full_utt=True); decoder.end_utt()
    phones = []
    for word in decoder.get_alignment():
        for phone in word:
            phones.append({'phone': phone.name, 'start': phone.start / 100,
                           'end': (phone.start + phone.duration) / 100})
    all_alignments.append(phones)
    print(f'Line {i:02}: {len(phones)} aligned phones')
Path('src/english-phones.json').write_text(json.dumps(all_alignments, separators=(',', ':'))+'\n')
