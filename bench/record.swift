import AVFoundation
setbuf(stdout, nil)
let dir = URL(fileURLWithPath: CommandLine.arguments[1])
let rows = try String(contentsOf: dir.appendingPathComponent("sentences.tsv"), encoding: .utf8)
    .split(separator: "\n").map { $0.split(separator: "\t").map(String.init) }
guard await AVCaptureDevice.requestAccess(for: .audio) else {
    print("Microphone blocked. Allow Terminal in System Settings > Privacy & Security > Microphone, then run this again."); exit(1)
}
let settings: [String: Any] = [AVFormatIDKey: kAudioFormatLinearPCM, AVSampleRateKey: 16000.0,
    AVNumberOfChannelsKey: 1, AVLinearPCMBitDepthKey: 16, AVLinearPCMIsFloatKey: false]
print("Read each line the way you would normally say it.\n")
for r in rows {
    while true {
        print("[\(r[0])/\(rows.count)]  \(r[2])\n  Press Return to START", terminator: " "); guard readLine() != nil else { exit(1) }
        let rec = try AVAudioRecorder(url: dir.appendingPathComponent("clips/\(r[0]).wav"), settings: settings)
        rec.isMeteringEnabled = true
        guard rec.record() else { print("Could not start recording."); exit(1) }
        print("  Recording... press Return to STOP", terminator: " "); _ = readLine()
        rec.updateMeters(); let peak = rec.peakPower(forChannel: 0), secs = rec.currentTime; rec.stop()
        if secs < 1 { print("  Too short, let's redo it.\n"); continue }
        if peak < -100 { print("  Warning: the microphone seems silent.") }
        print("  Return = keep, r = redo:", terminator: " ")
        if readLine()?.lowercased() != "r" { print(""); break }
    }
}
print("All done. Go back to Claude and say: recorded")
