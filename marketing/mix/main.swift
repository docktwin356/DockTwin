// Adds sound to the silent marketing videos: voice-over, music and sound effects.
//
//   ./bin/mix --plan          measures the voice-overs and writes audio/timing.json, which bin/video uses
//                             to stretch each scene until its line fits (run this before rendering)
//   ./bin/mix                 mixes every video in out/silent into out/
//   ./bin/mix video5          only the ones whose name contains "video5"
//
// Audio files live in audio/ (made with ElevenLabs, see audio/README.md):
//   vo-<en|de>-<n>.mp3   one voice-over per video; its phrases are separated by long pauses.
//                        The mixer cuts it at the longest pauses and starts each phrase on its scene beat.
//   music.mp3            one background track for every video, ducked under the voice
//   sfx-<name>.mp3       whoosh, pop, tap, typing, chime, shimmer
import Foundation
import AVFoundation
import CoreMedia

let SR = 48000.0
let audioDir = URL(fileURLWithPath: "audio")
let silentDir = URL(fileURLWithPath: "out/silent")
let outDir = URL(fileURLWithPath: "out")
let planOnly = CommandLine.arguments.contains("--plan")
let only = CommandLine.arguments.dropFirst().first { !$0.hasPrefix("--") } ?? ""

// MARK: - Audio buffers

struct Stereo {
    var l: [Float], r: [Float]
    init(frames: Int) { l = [Float](repeating: 0, count: frames); r = l }
    var count: Int { l.count }
}

func dB(_ v: Float) -> Float { pow(10, v / 20) }

/// Loads any audio file as 48 kHz stereo float, peak-normalised to -1 dBFS, leading/trailing silence trimmed.
func load(_ name: String, trim: Bool = true) -> Stereo {
    let file = try! AVAudioFile(forReading: audioDir.appendingPathComponent(name))
    let inFmt = file.processingFormat
    let outFmt = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: SR, channels: 2, interleaved: false)!
    let inBuf = AVAudioPCMBuffer(pcmFormat: inFmt, frameCapacity: AVAudioFrameCount(file.length))!
    try! file.read(into: inBuf)
    let conv = AVAudioConverter(from: inFmt, to: outFmt)!
    if inFmt.channelCount == 1 { conv.channelMap = [0, 0] }
    var res = Stereo(frames: 0)
    var fed = false
    while true {
        let outBuf = AVAudioPCMBuffer(pcmFormat: outFmt, frameCapacity: 65536)!
        var err: NSError?
        let st = conv.convert(to: outBuf, error: &err) { _, status in
            if fed { status.pointee = .endOfStream; return nil }
            fed = true; status.pointee = .haveData; return inBuf
        }
        let n = Int(outBuf.frameLength)
        if n > 0 {
            res.l += UnsafeBufferPointer(start: outBuf.floatChannelData![0], count: n)
            res.r += UnsafeBufferPointer(start: outBuf.floatChannelData![1], count: n)
        }
        if st == .endOfStream || st == .error || (n == 0 && fed) { break }
    }
    let peak = max(res.l.map(abs).max() ?? 0, res.r.map(abs).max() ?? 0)
    if peak > 0 { let g = dB(-1) / peak; for i in 0..<res.count { res.l[i] *= g; res.r[i] *= g } }
    if trim {
        let thr: Float = 0.006
        let first = (0..<res.count).first { abs(res.l[$0]) > thr || abs(res.r[$0]) > thr } ?? 0
        let last = (0..<res.count).last { abs(res.l[$0]) > thr || abs(res.r[$0]) > thr } ?? res.count - 1
        let a = max(0, first - Int(SR * 0.005)), b = min(res.count, last + Int(SR * 0.05))
        res.l = Array(res.l[a..<b]); res.r = Array(res.r[a..<b])
    }
    return res
}

/// Adds `src` (optionally only `from..<to`) into `dst` at `at` seconds, with gain and short fades.
func add(_ src: Stereo, into dst: inout Stereo, at: Double, gain: Float, from: Int = 0, to: Int? = nil,
         maxDur: Double? = nil, fade: Double = 0.01) {
    var end = to ?? src.count
    if let m = maxDur { end = min(end, from + Int(m * SR)) }
    let start = Int(at * SR), len = end - from, f = max(1, Int(fade * SR))
    for i in 0..<len {
        let d = start + i
        if d < 0 || d >= dst.count { continue }
        var g = gain
        if i < f { g *= Float(i) / Float(f) }
        if len - i < f { g *= Float(len - i) / Float(f) }
        dst.l[d] += src.l[from + i] * g
        dst.r[d] += src.r[from + i] * g
    }
}

/// Cuts a voice-over into `n` phrases at its `n - 1` longest pauses. Returns sample ranges.
func phrases(_ s: Stereo, _ n: Int, label: String) -> [Range<Int>] {
    let win = Int(SR * 0.01), frames = s.count / win
    var level = [Float](repeating: -120, count: frames)
    for w in 0..<frames {
        var sum: Float = 0
        for i in w * win..<(w + 1) * win { let m = (s.l[i] + s.r[i]) * 0.5; sum += m * m }
        level[w] = 10 * log10(sum / Float(win) + 1e-12)
    }
    let thr = max((level.max() ?? 0) - 40, -55)
    let voiced = level.map { $0 > thr }
    guard let firstV = voiced.firstIndex(of: true), let lastV = voiced.lastIndex(of: true) else { return [] }
    var gaps: [(Int, Int)] = []                                  // silent runs inside the speech, in windows
    var w = firstV
    while w <= lastV {
        if !voiced[w] { let a = w; while w <= lastV && !voiced[w] { w += 1 }; gaps.append((a, w)) } else { w += 1 }
    }
    let cuts = gaps.sorted { ($0.1 - $0.0) > ($1.1 - $1.0) }.prefix(n - 1).sorted { $0.0 < $1.0 }
    let lens = gaps.map { $0.1 - $0.0 }.sorted(by: >).prefix(n + 1).map { String(format: "%.2f", Double($0) / 100) }
    print("  \(label): longest pauses \(lens.joined(separator: " ")) s → \(cuts.count + 1) phrases")
    var ranges: [Range<Int>] = [], a = firstV
    for c in cuts { ranges.append(a..<c.0); a = c.1 }
    ranges.append(a..<(lastV + 1))
    return ranges.map { max(0, ($0.lowerBound - 4) * win)..<min(s.count, ($0.upperBound + 12) * win) }
}

// MARK: - Video timelines (seconds, matching video/main.swift)

struct Hit { let sfx: String; let t: Double; let db: Float; var maxDur: Double? = nil }
struct Spec { let id: Int; let name: String; let dur: Double; let beats: [Double]; let hits: [Hit] }

let W: Float = -17, POP: Float = -11, TAP: Float = -7, CHIME: Float = -12, SHIM: Float = -13

let specs: [Spec] = [
    Spec(id: 1, name: "video1-meet-docktwin", dur: 10, beats: [0.25, 2.75, 5.3, 7.95], hits: [
        Hit(sfx: "whoosh", t: 0.12, db: W), Hit(sfx: "whoosh", t: 2.62, db: W), Hit(sfx: "shimmer", t: 2.8, db: SHIM),
        Hit(sfx: "whoosh", t: 5.18, db: W), Hit(sfx: "pop", t: 6.4, db: POP),
        Hit(sfx: "whoosh", t: 7.82, db: W), Hit(sfx: "chime", t: 8.0, db: CHIME)]),
    Spec(id: 2, name: "video2-pov", dur: 9, beats: [0.2, 1.5, 3.45, 6.45], hits: [
        Hit(sfx: "whoosh", t: 0.05, db: W), Hit(sfx: "whoosh", t: 3.32, db: W), Hit(sfx: "shimmer", t: 3.45, db: SHIM),
        Hit(sfx: "pop", t: 5.4, db: POP), Hit(sfx: "whoosh", t: 6.32, db: W), Hit(sfx: "chime", t: 6.5, db: CHIME)]),
    Spec(id: 3, name: "video3-features", dur: 12.5, beats: [0.15, 2.5, 4.9, 7.3, 9.7], hits: [
        Hit(sfx: "whoosh", t: 0.0, db: W), Hit(sfx: "pop", t: 0.75, db: POP),
        Hit(sfx: "whoosh", t: 2.32, db: W), Hit(sfx: "tap", t: 3.58, db: TAP),
        Hit(sfx: "whoosh", t: 4.72, db: W), Hit(sfx: "whoosh", t: 7.12, db: W), Hit(sfx: "tap", t: 7.7, db: TAP),
        Hit(sfx: "whoosh", t: 9.5, db: W), Hit(sfx: "chime", t: 9.7, db: CHIME)]),
    Spec(id: 4, name: "video4-why-docktwin", dur: 12, beats: [0.15, 2.5, 4.9, 7.3, 9.7], hits: [
        Hit(sfx: "whoosh", t: 0.0, db: W), Hit(sfx: "whoosh", t: 2.32, db: W), Hit(sfx: "whoosh", t: 4.72, db: W),
        Hit(sfx: "shimmer", t: 5.1, db: SHIM), Hit(sfx: "whoosh", t: 7.12, db: W),
        Hit(sfx: "whoosh", t: 9.5, db: W), Hit(sfx: "chime", t: 9.7, db: CHIME)]),
    Spec(id: 5, name: "video5-install", dur: 11, beats: [0.15, 2.0, 5.65, 8.7], hits: [
        Hit(sfx: "whoosh", t: 0.05, db: W), Hit(sfx: "typing", t: 0.6, db: -15, maxDur: 2.8),
        Hit(sfx: "pop", t: 3.62, db: POP), Hit(sfx: "whoosh", t: 5.35, db: W), Hit(sfx: "shimmer", t: 5.6, db: SHIM),
        Hit(sfx: "whoosh", t: 8.5, db: W), Hit(sfx: "chime", t: 8.7, db: CHIME)]),
    Spec(id: 6, name: "video6-before-after", dur: 10, beats: [0.15, 3.5, 7.5], hits: [
        Hit(sfx: "whoosh", t: 0.05, db: W), Hit(sfx: "whoosh", t: 3.22, db: -13), Hit(sfx: "shimmer", t: 3.6, db: SHIM),
        Hit(sfx: "whoosh", t: 7.3, db: W), Hit(sfx: "chime", t: 7.5, db: CHIME)]),
    Spec(id: 7, name: "video7-touch", dur: 11, beats: [0.35, 3.55, 6.75, 8.7], hits: [
        Hit(sfx: "whoosh", t: 0.22, db: W), Hit(sfx: "tap", t: 1.2, db: TAP),
        Hit(sfx: "whoosh", t: 3.42, db: W), Hit(sfx: "tap", t: 3.6, db: TAP), Hit(sfx: "pop", t: 4.2, db: POP - 2),
        Hit(sfx: "whoosh", t: 6.62, db: W), Hit(sfx: "whoosh", t: 8.5, db: W), Hit(sfx: "chime", t: 8.7, db: CHIME)]),
]

// MARK: - Mixing

var sfxCache: [String: Stereo] = [:]
func sfx(_ n: String) -> Stereo {
    if let s = sfxCache[n] { return s }
    let s = load("sfx-\(n).mp3"); sfxCache[n] = s; return s
}
/// The track gets much louder after its 4-bar intro: even it out to a steady level (slow, zero-phase gain riding).
func levelled(_ m: Stereo, target: Float = -18) -> Stereo {
    let win = Int(SR * 0.05), n = m.count / win + 1
    var env = [Float](repeating: 0, count: n)
    for w in 0..<n {
        var sum: Float = 0, c = 0
        for i in w * win..<min(m.count, (w + 1) * win) { let x = (m.l[i] + m.r[i]) * 0.5; sum += x * x; c += 1 }
        env[w] = c > 0 ? sum / Float(c) : 0
    }
    for _ in 0..<2 {                                                   // ~0.7 s smoothing, forwards and backwards
        for w in 1..<n { env[w] += (env[w - 1] - env[w]) * 0.93 }
        for w in stride(from: n - 2, through: 0, by: -1) { env[w] += (env[w + 1] - env[w]) * 0.93 }
    }
    var out = m
    for i in 0..<m.count {
        let rms = sqrt(env[min(n - 1, i / win)]) + 1e-6
        let g = min(dB(6), max(dB(-12), dB(target) / rms))
        out.l[i] *= g; out.r[i] *= g
    }
    return out
}
let music = levelled(load("music.mp3"))

struct Plan { let voice: Stereo; let parts: [Range<Int>]; let scene: [Double]; let video: [Double] }

/// Splits the voice-over and works out the stretched timeline: every scene segment keeps its length
/// or grows until its phrase fits, with a short breath before the next one. Nothing gets faster.
func plan(_ spec: Spec, lang: String) -> Plan {
    let voice = load("vo-\(lang)-\(spec.id).mp3")
    var parts = phrases(voice, spec.beats.count, label: "\(spec.name)-\(lang)")
    if parts.count != spec.beats.count { print("  ⚠︎ expected \(spec.beats.count) phrases"); parts = Array(parts.prefix(spec.beats.count)) }
    let need = parts.map { Double($0.count) / SR + 0.22 }
    var nb = [spec.beats[0]]
    for i in 1..<spec.beats.count { nb.append(nb[i - 1] + max(spec.beats[i] - spec.beats[i - 1], need[i - 1])) }
    let tail = max(spec.dur - spec.beats.last!, (need.last ?? 0) + 0.3)
    return Plan(voice: voice, parts: parts, scene: [0] + spec.beats + [spec.dur], video: [0] + nb + [nb.last! + tail])
}

/// Scene time (as written in the specs) → video time.
func videoTime(_ ts: Double, _ p: Plan) -> Double {
    for k in 1..<p.scene.count where ts <= p.scene[k] || k == p.scene.count - 1 {
        let span = p.scene[k] - p.scene[k - 1]
        let f = span > 0 ? min(1, max(0, (ts - p.scene[k - 1]) / span)) : 0
        return p.video[k - 1] + (p.video[k] - p.video[k - 1]) * f
    }
    return ts
}

func mix(_ spec: Spec, lang: String, _ pl: Plan) -> Stereo {
    let frames = Int(pl.video.last! * SR)
    var vo = Stereo(frames: frames), bed = Stereo(frames: frames), fx = Stereo(frames: frames)

    // voice: phrase i starts on (stretched) beat i
    let voice = pl.voice, parts = pl.parts
    var starts: [Double] = [], prevEnd = -1.0
    for (i, p) in parts.enumerated() {
        let s = max(pl.video[i + 1], prevEnd + 0.1)
        starts.append(s); prevEnd = s + Double(p.count) / SR
    }
    for (i, p) in parts.enumerated() {
        add(voice, into: &vo, at: starts[i], gain: 1, from: p.lowerBound, to: p.upperBound, fade: 0.008)
    }
    print("  phrases at " + zip(starts, parts).map { String(format: "%.2f–%.2f", $0, $0 + Double($1.count) / SR) }.joined(separator: ", "))

    // music bed, ducked while the voice talks
    let win = Int(SR * 0.01)
    var duck = [Float](repeating: 0, count: frames / win + 1)       // 1 = voice active
    for (i, p) in parts.enumerated() {
        let a = Int((starts[i] - 0.12) * 100), b = Int((starts[i] + Double(p.count) / SR + 0.18) * 100)
        for w in max(0, a)..<min(duck.count, b) { duck[w] = 1 }
    }
    var env: Float = 0
    for w in 0..<duck.count {                                        // 80 ms attack, 350 ms release
        let target = duck[w]
        env += (target - env) * (target > env ? 0.12 : 0.028)
        duck[w] = env
    }
    let base = dB(-7), ducked = dB(-17)
    let fadeIn = Int(SR * 0.12), fadeOut = Int(SR * 1.1)
    for i in 0..<frames {
        let m = i % music.count
        let d = duck[min(duck.count - 1, i / win)]
        var g = base + (ducked - base) * d
        if i < fadeIn { g *= Float(i) / Float(fadeIn) }
        if frames - i < fadeOut { g *= Float(frames - i) / Float(fadeOut) }
        bed.l[i] = music.l[m] * g; bed.r[i] = music.r[m] * g
    }

    for h in spec.hits { add(sfx(h.sfx), into: &fx, at: videoTime(h.t, pl), gain: dB(h.db), maxDur: h.maxDur, fade: 0.004) }

    // master: sum, soft-limit, peak to -1 dBFS
    var out = Stereo(frames: frames)
    var peak: Float = 0
    for i in 0..<frames {
        out.l[i] = vo.l[i] + bed.l[i] + fx.l[i]
        out.r[i] = vo.r[i] + bed.r[i] + fx.r[i]
        peak = max(peak, abs(out.l[i]), abs(out.r[i]))
    }
    let knee: Float = 0.75
    func soft(_ x: Float) -> Float {
        let a = abs(x); if a <= knee { return x }
        return (x < 0 ? -1 : 1) * (knee + (1 - knee) * tanh((a - knee) / (1 - knee)))
    }
    let pre = peak > 0 ? dB(-0.5) / peak * 1.15 : 1                 // drive slightly into the knee
    var p2: Float = 0
    for i in 0..<frames { out.l[i] = soft(out.l[i] * pre); out.r[i] = soft(out.r[i] * pre); p2 = max(p2, abs(out.l[i]), abs(out.r[i])) }
    let post = p2 > 0 ? dB(-1) / p2 : 1
    for i in 0..<frames { out.l[i] *= post; out.r[i] *= post }
    return out
}

// MARK: - Writing: copy the H.264 video untouched, add the mix as AAC

func mux(video: URL, audio: Stereo, to out: URL) async throws {
    let asset = AVURLAsset(url: video)
    guard let vtrack = try await asset.loadTracks(withMediaType: .video).first else { throw NSError(domain: "mix", code: 1) }
    let (fmts, transform) = try await vtrack.load(.formatDescriptions, .preferredTransform)
    let reader = try AVAssetReader(asset: asset)
    let rout = AVAssetReaderTrackOutput(track: vtrack, outputSettings: nil)
    reader.add(rout)
    try? FileManager.default.removeItem(at: out)
    let writer = try AVAssetWriter(outputURL: out, fileType: .mp4)
    let vin = AVAssetWriterInput(mediaType: .video, outputSettings: nil, sourceFormatHint: fmts.first)
    vin.transform = transform
    writer.add(vin)
    let ain = AVAssetWriterInput(mediaType: .audio, outputSettings: [
        AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: SR, AVNumberOfChannelsKey: 2, AVEncoderBitRateKey: 192_000])
    writer.add(ain)
    reader.startReading(); writer.startWriting(); writer.startSession(atSourceTime: .zero)

    var asbd = AudioStreamBasicDescription(mSampleRate: SR, mFormatID: kAudioFormatLinearPCM,
        mFormatFlags: kAudioFormatFlagIsFloat | kAudioFormatFlagIsPacked, mBytesPerPacket: 8, mFramesPerPacket: 1,
        mBytesPerFrame: 8, mChannelsPerFrame: 2, mBitsPerChannel: 32, mReserved: 0)
    var afmt: CMAudioFormatDescription?
    CMAudioFormatDescriptionCreate(allocator: nil, asbd: &asbd, layoutSize: 0, layout: nil, magicCookieSize: 0,
                                   magicCookie: nil, extensions: nil, formatDescriptionOut: &afmt)
    let group = DispatchGroup()
    group.enter()
    vin.requestMediaDataWhenReady(on: DispatchQueue(label: "v")) {
        while vin.isReadyForMoreMediaData {
            if let sb = rout.copyNextSampleBuffer() { vin.append(sb) } else { vin.markAsFinished(); group.leave(); return }
        }
    }
    group.enter()
    var pos = 0
    ain.requestMediaDataWhenReady(on: DispatchQueue(label: "a")) {
        while ain.isReadyForMoreMediaData {
            if pos >= audio.count { ain.markAsFinished(); group.leave(); return }
            let n = min(4096, audio.count - pos), bytes = n * 8
            var inter = [Float](repeating: 0, count: n * 2)
            for i in 0..<n { inter[2 * i] = audio.l[pos + i]; inter[2 * i + 1] = audio.r[pos + i] }
            var block: CMBlockBuffer?
            CMBlockBufferCreateWithMemoryBlock(allocator: nil, memoryBlock: nil, blockLength: bytes, blockAllocator: nil,
                                               customBlockSource: nil, offsetToData: 0, dataLength: bytes, flags: 0, blockBufferOut: &block)
            CMBlockBufferAssureBlockMemory(block!)
            _ = inter.withUnsafeBytes { CMBlockBufferReplaceDataBytes(with: $0.baseAddress!, blockBuffer: block!,
                                                                     offsetIntoDestination: 0, dataLength: bytes) }
            var sb: CMSampleBuffer?
            CMAudioSampleBufferCreateReadyWithPacketDescriptions(allocator: nil, dataBuffer: block!, formatDescription: afmt!,
                sampleCount: n, presentationTimeStamp: CMTime(value: CMTimeValue(pos), timescale: CMTimeScale(SR)),
                packetDescriptions: nil, sampleBufferOut: &sb)
            ain.append(sb!)
            pos += n
        }
    }
    await withCheckedContinuation { (c: CheckedContinuation<Void, Never>) in group.notify(queue: .global()) { c.resume() } }
    await writer.finishWriting()
    if writer.status != .completed { throw writer.error ?? NSError(domain: "mix", code: 2) }
}

if planOnly {
    var json: [String: [String: [Double]]] = [:]
    for spec in specs { for lang in ["en", "de"] {
        let p = plan(spec, lang: lang)
        json["\(spec.name)-\(lang)"] = ["scene": p.scene, "video": p.video]
        print(String(format: "  %@-%@: %.1f s → %.1f s", spec.name, lang, spec.dur, p.video.last!))
    } }
    let d = try! JSONSerialization.data(withJSONObject: json, options: [.prettyPrinted, .sortedKeys])
    try! d.write(to: audioDir.appendingPathComponent("timing.json"))
    print("timing written")
    exit(0)
}

for spec in specs where only.isEmpty || spec.name.contains(only) {
    for lang in ["en", "de"] {
        let name = "\(spec.name)-\(lang).mp4"
        let audio = mix(spec, lang: lang, plan(spec, lang: lang))
        do {
            try await mux(video: silentDir.appendingPathComponent(name), audio: audio, to: outDir.appendingPathComponent(name))
            print("\(name): ok")
        } catch { print("\(name): FAILED \(error)") }
    }
}
print("mix done")
