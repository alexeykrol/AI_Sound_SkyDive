#!/usr/bin/env python3
"""Extract only local CustomVoice inference from a pinned mlx-audio-swift tree."""
from pathlib import Path
import re
import subprocess

native = Path(__file__).resolve().parent
lab = native.parent / ".build/lab"
repo = lab / "mlx-audio-swift"
revision = "ea001a1087a813abd1d73d7267fb9f807bddb319"
qwen = "MLXAudioTTS/Models/Qwen3TTS/Qwen3TTS"
out = lab / "App"
out.mkdir(exist_ok=True)


def source(name):
    # Read exact blobs, even if the checkout has local edits. Inclusive line
    # ranges below are tied to this revision and must be reviewed on upgrade.
    blob = f"{revision}:Sources/{name}.swift"
    return subprocess.check_output(["git", "-C", repo, "show", blob]).decode()


def select(text, *ranges):
    lines = text.splitlines(keepends=True)
    return "".join("".join(lines[a-1:b]) for a, b in ranges)


def emit(name, body):
    body = re.sub(r"^.*import MLXAudio.*\n", "", body, flags=re.M)
    body = re.sub(r"\b(?:any )?KVCache\b", "BaseKVCache", body)
    path = out / (name + ".swift")
    if not path.exists() or path.read_text() != body:
        path.write_text(body)


emit("Adapter", (native / "Adapter.swift").read_text())
for suffix in ["Config", "Talker", "CodePredictor"]:
    emit("Qwen3TTS" + suffix, source(qwen + suffix))
emit("ModelConfiguration", source("MLXAudioCore/LM/Configuration/ModelConfiguration"))
emit("EuclideanCodebook", source("MLXAudioCodecs/Mimi/Quantization").split("// MARK: - VectorQuantization")[0])

# Keep plain and rotating caches with their own mask logic. Drop unrelated
# quantized cache conversions and replace the protocol with its base class.
cache = source("MLXAudioCore/LM/Cache/KVCache")
emit("KVCache", select(cache, (1, 7)) + "open class BaseKVCache {\n" +
     select(cache, (10, 12), (17, 100), (152, 173), (184, 184), (189, 200),
            (207, 282), (328, 344), (349, 764), (778, 778)))

# Decoder only. Skip all encoder parameters before collecting codebooks.
# Materialize as host Floats in flush(), where non-finite values are
# rejected before clipping. No MaterializedArray crosses an actor boundary.
codec = source(qwen + "SpeechTokenizer").replace("-> MaterializedArray", "-> MLXArray")
codec = codec.replace("let clipped = clip(wav, min: -1, max: 1)", "")
codec = codec.replace("return clipped.materialized()", "return wav")
emit("Qwen3TTSSpeechTokenizer",
     select(codec, (1, 791), (890, 1044), (1047, 1054), (1061, 1062),
            (1106, 1108), (1129, 1153), (1227, 1232)) +
     '            guard k.hasPrefix("decoder.") else { continue }\n' +
     select(codec, (1238, 1252), (1392, 1423), (1443, 1468)))

# Retain upstream weight mapping, quantization, prompt embeddings, sampling,
# and the autoregressive loop. Both full and partial blocks use streamingStep.
# Match mlx-audio 0.6.12. Its single-request sampler penalizes only
# the last 64 steps and keeps EOS subject to the same top-k filter.
model = source(qwen).replace("Set(tokens)", "Set(tokens.suffix(64))")
emit("Qwen3TTS", """
import Foundation
import MLX
import MLXNN

extension NativeQwen {
    static func loadTalker(_ talker: Qwen3TTSTalkerForConditionalGeneration,
                           config: Qwen3TTSModelConfig, modelDir: URL) throws {
        let allWeights = try weights(modelDir)
""" + select(model, (1161, 1183)).replace("model.talker", "talker") + """
    }

    func stream(text: String, language: String, speaker: String, temperature: Float,
                topK: Int, topP: Float, repetitionPenalty: Float, minP: Float,
                maxTokens: Int, streamingInterval: Double, onChunk: ([Float]) -> Void) throws {
        let talkerConfig = config.talkerConfig!
        let (inputEmbedsInit, trailingTextHidden, ttsPadEmbed) =
            prepareGenerationInputs(text: text, language: language, speaker: speaker)
        let effectiveMaxTokens = maxTokens
""" + select(model, (390, 408)) + """
        speechTokenizer.decoder.resetStreamingState()
        defer { speechTokenizer.decoder.resetStreamingState() }
        func flush() throws {
            try Task.checkCancellation()
            let codes = stacked(Array(generatedCodes[decodedTokens...]), axis: 1).transposed(0, 2, 1)
            eval(codes)
            let decoded = speechTokenizer.decoder.streamingStep(codes).squeezed(axis: 1)
            let samples = decoded[0].asType(.float32).asArray(Float.self)
            try Task.checkCancellation()
            guard samples.allSatisfy({ $0.isFinite }) else { throw Failure.invalidAudio }
            if !samples.isEmpty { onChunk(samples.map { min(1, max(-1, $0)) }) }
            decodedTokens = generatedCodes.count
        }
""" + select(model, (421, 492), (494, 499)).replace("eosTokenId: eosTokenId,", "eosTokenId: nil,") + """
            if generatedCodes.count - decodedTokens >= streamingChunkSize { try flush() }
""" + select(model, (514, 520)) + """
        guard !generatedCodes.isEmpty else { throw Failure.emptyAudio }
        if generatedCodes.count > decodedTokens { try flush() }
    }

    func prepareGenerationInputs(text: String, language: String, speaker: String)
        -> (MLXArray, MLXArray, MLXArray) {
        let talkerConfig = config.talkerConfig!
""" + select(model, (900, 921)) + """
        let spk = talkerConfig.spkId![speaker.lowercased()]!
        let speakerEmbed = talker.getInputEmbeddings()(MLXArray([Int32(spk.intValue)]).reshaped(1, 1))
""" + select(model, (946, 965)) + """
        codecEmbed = concatenated(
            [codecEmbed, speakerEmbed.reshaped([1, 1, -1]).asType(codecEmbed.dtype), codecEmbedSuffix], axis: 1)
""" + select(model, (982, 990)) + """
        var inputEmbeds = concatenated([roleEmbed, combinedEmbed], axis: 1)
""" + select(model, (998, 1127)) + "}\n")
