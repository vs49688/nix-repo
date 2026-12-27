{ lib, pkgs }:
let
  # Voice presets let audio.cpp enumerate the checkpoint's embedded Kokoro
  # speakers through /v1/audio/voices?model=kokoro.
  kokoroVoices = [
    "af_alloy"
    "af_aoede"
    "af_bella"
    "af_heart"
    "af_jessica"
    "af_kore"
    "af_nicole"
    "af_nova"
    "af_river"
    "af_sarah"
    "af_sky"
    "am_adam"
    "am_echo"
    "am_eric"
    "am_fenrir"
    "am_liam"
    "am_michael"
    "am_onyx"
    "am_puck"
    "am_santa"
    "bf_alice"
    "bf_emma"
    "bf_isabella"
    "bf_lily"
    "bm_daniel"
    "bm_fable"
    "bm_george"
    "bm_lewis"
    "ef_dora"
    "em_alex"
    "em_santa"
    "ff_siwis"
    "hf_alpha"
    "hf_beta"
    "hm_omega"
    "hm_psi"
    "if_sara"
    "im_nicola"
    "jf_alpha"
    "jf_gongitsune"
    "jf_nezumi"
    "jf_tebukuro"
    "jm_kumo"
    "pf_dora"
    "pm_alex"
    "pm_santa"
    "zf_xiaobei"
    "zf_xiaoni"
    "zf_xiaoxiao"
    "zf_xiaoyi"
    "zm_yunjian"
    "zm_yunxi"
    "zm_yunxia"
    "zm_yunyang"
  ];
in
[
  {
    id = "whisper-1";
    family = "crisperwhisper";
    path = toString (
      pkgs.fetchurl {
        url = "https://huggingface.co/amx-community/whisper-large-v3-turbo-GGUF/resolve/f9fa6fb36f38952b8d7fcce6e2272ae7429c78ea/whisper-large-v3-turbo-q8_0.gguf";
        hash = "sha256-Q0ARFA6RmGoZZMpDu6uFaNtA99U//nko2sqU+2UcgrM=";
      }
    );
    task = "asr";
    mode = "offline";
  }
  {
    id = "kokoro";
    family = "kokoro_tts";
    path = toString (
      pkgs.fetchurl {
        url = "https://huggingface.co/audio-cpp/audio.cpp-gguf/resolve/406756ee8e3b16e902ce40112986c1010775f888/Kokoro-82M-GGUF/kokoro-82m-q8_0.gguf";
        hash = "sha256-XYAP0gQCkwLBAxPa6v2zHIdcfCmuMZdNDRVsx/US0dA=";
      }
    );
    task = "tts";
    mode = "streaming";
    default_voice_preset = "af_heart";
    voice_presets = lib.genAttrs kokoroVoices (voice: {
      voice_id = voice;
    });
  }
]
