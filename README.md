# Live Interpreter

Real-time voice-to-voice translation with continuous listening during playback.

## Features

- Continuous speech recognition  
- Incremental transcription
- Real-time translation  
- Ordered text-to-speech playback  
- Duplex operation

## Architecture

- Coordinator  
  Manages the overall flow and connects all components.

- Recognition  
  Continuously converts microphone input into partial transcripts.

- Chunking  
  Emits stable text segments based on pauses or transcript stability.

- Translation  
  Translates emitted chunks.

- Playback  
  Queues and plays translated speech in strict sequence order.

- Audio Session  
  Configures the system for duplex operation and basic echo suppression.

## Pipeline

Speech -> Transcription -> Chunking -> Translation -> Playback
