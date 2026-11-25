import Foundation

/// Lets the CLI borrow the AT interface from the running menu bar app, which otherwise
/// holds it for as long as it runs. The CLI posts `release`; the app suspends its channel
/// until each request posts its own `done` or expires after `maxLoan`.
public enum ATHandoff {
    static let release = Notification.Name("com.ltemodemstats.at.release")
    static let done = Notification.Name("com.ltemodemstats.at.done")
    /// The app takes the interface back after this even without `done`.
    public static let maxLoan: TimeInterval = 60

    /// Opens `channel`. If another process holds the interface, asks the menu bar app to
    /// releases it and retries for up to `wait`. Pass the returned request ID to `finish` after closing.
    /// - Returns: the request ID, or nil if the interface was already available.
    @discardableResult
    public static func open(_ channel: ATChannel, wait: TimeInterval = 4) throws -> UUID? {
        do {
            try channel.open()
            return nil
        } catch ATError.busy {}

        let requestID = UUID()
        post(release, requestID: requestID)
        let deadline = Date().addingTimeInterval(wait)
        while true {
            Thread.sleep(forTimeInterval: 0.2)
            do {
                try channel.open()
                return requestID
            } catch ATError.busy where Date() < deadline {
                continue
            } catch {
                // Give the interface back right away instead of after `maxLoan`.
                finish(requestID)
                throw error
            }
        }
    }

    /// Tells the menu bar app it can take the interface back.
    public static func finish(_ requestID: UUID) {
        post(done, requestID: requestID)
    }

    private static func post(_ name: Notification.Name, requestID: UUID) {
        DistributedNotificationCenter.default()
            .postNotificationName(name, object: requestID.uuidString, userInfo: nil, deliverImmediately: true)
    }
}
