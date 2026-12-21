# Third-Party Notices

Sora builds on top of the following open-source libraries and AI models. Please review their respective licenses and attribution requirements when redistributing or modifying this project.

## Swift Packages

- **speech-swift** (`https://github.com/soniqo/speech-swift`)
  - License: Apache License 2.0
- **FluidAudio** (`https://github.com/FluidInference/FluidAudio`)
  - License: Apache License 2.0
- **mlx-swift / mlx-swift-lm** (`https://github.com/ml-explore/mlx-swift`)
  - License: MIT License
- **WhisperKit** (`https://github.com/argmaxinc/WhisperKit`, transitive via dependencies)
  - License: MIT License

## On-Device AI Models (Downloaded on Demand at Runtime)

Model weights are not bundled in this repository; they are downloaded locally by the user on first use.

- **Cohere Transcribe 2 (MLX 8-bit / Nano)** (`aufklarer/Cohere-Transcribe-2-2B-MLX-8bit`, `aufklarer/Cohere-Transcribe-2-Nano-MLX-8bit`)
  - Upstream model: Cohere Labs — Apache License 2.0
- **FluidAudio Speaker Diarization CoreML Models (Pyannote-based)**
  - Distributed by Fluid Inference — typically licensed under **CC-BY-4.0** (Creative Commons Attribution 4.0 International). Attribution is given to **Fluid Inference** and the upstream **pyannote** authors. Refer to FluidAudio's `NOTICE.md` and Hugging Face model cards for exact checkpoint terms.
