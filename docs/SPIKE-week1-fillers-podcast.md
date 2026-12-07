# Week-1 filler test results

Clips: 10 · hand-counted fillers: 36

| Clip | By ear | With prompt | Without prompt | Fillers found (with prompt) |
|---|---:|---:|---:|---|
| clip01.wav | 4 | 6 | 0 | uh, uh, uh, uh, uh, uh |
| clip02.wav | 2 | 1 | 0 | um |
| clip03.wav | 2 | 3 | 0 | uh, uh, uh |
| clip04.wav | 5 | 5 | 3 | um, um, um, um, um |
| clip05.wav | 3 | 3 | 0 | uh, uh, uh |
| clip06.wav | 6 | 5 | 0 | um, um, um, um, uh |
| clip07.wav | 3 | 4 | 0 | uh, uh, um, uh |
| clip08.wav | 2 | 0 | 0 | - |
| clip09.wav | 2 | 3 | 0 | uh, uh, uh |
| clip10.wav | 7 | 5 | 0 | um, uh, uh, uh, um |

**Kept with prompt: 83%** · without prompt: 8% · target ≥ 80% → **PASS ✅**

Over-counted clips (app found more than you heard; check for false positives): clip01.wav, clip03.wav, clip07.wav, clip09.wav

**Time-matched (±0.4 s) with prompt: 22/36 = 61%** · without prompt: 2/36 = 6%

Detected fillers with no label nearby (with prompt): 13. These are either real fillers the annotators didn't label, or false positives; listen to a few.

## Source and credit

Audio: podcast clips under CC-BY 3.0, via the PodcastFillers dataset (Zhu, Caceres & Salamon, *Filler Word Detection and Classification: A Dataset and Benchmark*, INTERSPEECH 2022) and the Hugging Face set `ylacombe/podcast_fillers_processed`. Filler labels: PodcastFillers metadata, non-commercial research licence. The audio and transcripts are not included in this repo.
