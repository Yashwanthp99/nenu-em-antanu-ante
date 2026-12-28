<img src="docs/icon.png" width="128" alt="App icon: a speech bubble with a sound wave and a text cursor">

# nenu em antanu ante..

Free, on-device dictation for Mac. Hold `fn`, talk, let go, and the text is typed at your cursor in any app. The name is Telugu for "what I'm saying is..".

- **Private:** speech is recognized on your Mac with [Whisper](https://github.com/ggml-org/whisper.cpp). Audio stays in memory and is never saved or sent anywhere.
- **Mixed languages:** built for English with Hindi and Telugu words mixed in, spelled in English letters ("thoda time lagega", "chala bagundi").
- **No account, subscription or word limit.**

## Use
| Action | Keys |
|---|---|
| Talk | Hold `fn`, release to finish |
| Hands-free | `fn`+`space`, then `fn` to finish or `Esc` to cancel. Stops by itself after 10 minutes |
| Settings | Speech bubble icon in the menu bar |

"Um"s and repeated words are removed by simple rules. The clipboard is restored after each paste, and line breaks are removed so dictation can't run a terminal command by itself.

**Dictionary** (menu > Edit Dictionary): add names and Hindi or Telugu words, spelled the way you want them typed. This is the best way to fix a word it keeps getting wrong. Keep it under about 100 words, and add new words near the top: the end of the list affects results the most, and adding there made another word worse in testing.

## Install
Needs an Apple Silicon Mac with macOS 26, Apple's command line tools (`xcode-select --install`) and [Homebrew](https://brew.sh). Full Xcode isn't needed. Clone it to `~/LocalFlow`, because the app loads its models from there.

```bash
brew install whisper.cpp
git clone https://github.com/Yashwanthp99/nenu-em-antanu-ante.git ~/LocalFlow
cd ~/LocalFlow && mkdir -p models && cd models
curl -fLO https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-large-v3-q5_0.bin
# Optional smaller model, shown as "Faster" in the menu:
curl -fLO https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-large-v3-turbo-q5_0.bin
cd .. && ./build.sh && open "/Applications/nenu em antanu ante...app"
```

1. If macOS asks about the "LocalFlow Local Signing" key, click **Always Allow**. The build script creates this certificate on your Mac so permissions survive rebuilds.
2. Allow **Microphone** and **Accessibility**.
3. In System Settings > Keyboard, set "Press 🌐 key to" to **Do Nothing**.

## Speed and accuracy
Measured on an M3 with 8 GB of RAM, using ten short sentences from one speaker:

| Model | Time per sentence | Notes |
|---|---|---|
| Accurate (large-v3, default) | about 1.8 s | Nearly every word right |
| Faster (large-v3-turbo) | about 1.2 s | Weaker on Telugu |

Most of the Hindi and Telugu words in those sentences are in the default dictionary, so expect lower accuracy on words that aren't. The first dictation after five idle minutes is slower while the model reloads.

**LLM cleanup** is optional and off by default. It uses `qwen3.5:2b` through [Ollama](https://ollama.com). On 8 GB it added 1-5 seconds and didn't improve the test sentences.

## How it works
`fn` event tap → 16 kHz audio in memory → Whisper with the dictionary as a hint → rule-based cleanup → optional LLM → paste at the cursor.

| Path | What it is |
|---|---|
| `Sources/LocalFlow` | Menu bar app, `fn` key, microphone, overlay |
| `Sources/LocalFlowCore` | Speech engine, text cleanup, pasting, settings, icons |
| `Sources/SelfTest` | Tests, and a runner for recordings |
| `bench` | Scripts used to compare speech and cleanup models |

LocalFlow was the working name and is still used for the code and internal ID.

```bash
swift build -c release && .build/release/SelfTest          # tests
.build/release/SelfTest --clips <folder of 16 kHz WAVs> --no-llm
```

Run `./build.sh` again if the app stops opening after a `brew upgrade`.

## License
[MIT](LICENSE)
