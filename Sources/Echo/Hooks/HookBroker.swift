import Foundation
import Combine
import HookProtocol

final class HookBroker: ObservableObject {
    static let shared = HookBroker()

    private var listenFD: Int32 = -1
    private var readSource: DispatchSourceRead?
    private let queue = DispatchQueue(label: "com.echo.hookbroker", qos: .userInitiated)

    func start() {
        queue.async { [weak self] in self?._start() }
    }

    func stop() {
        queue.async { [weak self] in self?._stop() }
    }

    private func _start() {
        _stop()
        try? FileManager.default.createDirectory(
            atPath: HookProtocol.socketDir,
            withIntermediateDirectories: true,
            attributes: [.posixPermissions: 0o700]
        )

        let fd = socket(AF_UNIX, SOCK_STREAM, 0)
        guard fd >= 0 else { return }

        var addr = sockaddr_un()
        addr.sun_family = sa_family_t(AF_UNIX)
        let pathBytes = Array(HookProtocol.socketPath.utf8)
        guard pathBytes.count < MemoryLayout.size(ofValue: addr.sun_path) else { close(fd); return }
        withUnsafeMutableBytes(of: &addr.sun_path) { dst in
            pathBytes.withUnsafeBufferPointer { src in
                _ = memcpy(dst.baseAddress, src.baseAddress, pathBytes.count)
            }
        }

        unlink(HookProtocol.socketPath)

        let bindResult = withUnsafePointer(to: &addr) { p in
            p.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                bind(fd, $0, socklen_t(MemoryLayout<sockaddr_un>.size))
            }
        }
        guard bindResult == 0 else { close(fd); return }
        chmod(HookProtocol.socketPath, 0o600)
        guard listen(fd, 32) == 0 else { close(fd); return }
        listenFD = fd

        let source = DispatchSource.makeReadSource(fileDescriptor: fd, queue: queue)
        source.setEventHandler { [weak self] in self?.acceptOne() }
        source.resume()
        readSource = source
    }

    private func _stop() {
        readSource?.cancel()
        readSource = nil
        if listenFD >= 0 {
            close(listenFD)
            listenFD = -1
        }
        unlink(HookProtocol.socketPath)
    }

    private func acceptOne() {
        let clientFD = accept(listenFD, nil, nil)
        guard clientFD >= 0 else { return }
        defer { close(clientFD) }

        var tv = timeval(tv_sec: 30, tv_usec: 0)
        setsockopt(clientFD, SOL_SOCKET, SO_RCVTIMEO, &tv, socklen_t(MemoryLayout<timeval>.size))

        guard let data = readExactly(fd: clientFD) else { return }
        if let n = try? HookFrame.decode(HookNotification.self, from: data) {
            DispatchQueue.main.async {
                SessionStore.shared.ingest(n)
            }
        }
    }

    private func readExactly(fd: Int32) -> Data? {
        var header = [UInt8](repeating: 0, count: 4)
        guard read(fd, &header, 4) == 4 else { return nil }
        let len = header.withUnsafeBytes { Int(UInt32(bigEndian: $0.load(as: UInt32.self))) }
        guard len > 0 && len <= HookFrame.maxBodyBytes else { return nil }
        var body = Data(count: len)
        let got = body.withUnsafeMutableBytes { read(fd, $0.baseAddress!, len) }
        guard got == len else { return nil }
        var full = Data(bytes: header, count: 4)
        full.append(body)
        return full
    }
}
