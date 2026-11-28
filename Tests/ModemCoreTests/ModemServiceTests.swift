import Foundation
@testable import ModemCore
import Testing

@MainActor
@Test func pollingResumesOnlyAfterTheLastLoanEnds() throws {
    let (channel, _) = makeChannel(["AT": ["\r\nOK\r\n"]])
    let service = ModemService(settings: AppSettings(), channel: channel)
    let first = UUID()
    let second = UUID()
    service.lendInterface(to: first)
    service.lendInterface(to: second)

    service.finishLoan(for: first)
    service.finishLoan(for: first)
    #expect(throws: ATError.busy) { try channel.execute("AT") }

    service.finishLoan(for: second)
    #expect(try channel.execute("AT").isOK)
}

@MainActor
@Test func legacyHandoffNotificationsWithoutRequestIDsStillSuspendAndResume() throws {
    let (channel, _) = makeChannel(["AT": ["\r\nOK\r\n"]])
    let service = ModemService(settings: AppSettings(), channel: channel)

    let releaseID = try #require(ModemService.handoffRequestID(from: nil))
    service.handleHandoffRelease(releaseID)
    #expect(throws: ATError.busy) { try channel.execute("AT") }

    let doneID = try #require(ModemService.handoffRequestID(from: nil))
    service.handleHandoffDone(doneID)
    #expect(try channel.execute("AT").isOK)
}

@MainActor
@Test func fullTimeoutRoundsExpireTheRadioGroup() throws {
    let service = ModemService(settings: AppSettings(), channel: makeChannel().0)
    let now = Date()
    var snapshot = ModemStatus()
    snapshot.signal = SignalInfo(rsrp: -95)
    service.finishPoll(.success((snapshot, [])), groups: [.radio], startedAt: now)
    let lastUpdate = try #require(service.lastUpdate)

    service.finishPoll(.success((service.status, [.radio])), groups: [.radio], startedAt: now + 1)
    #expect(service.status.signal?.rsrp == -95)
    service.finishPoll(.success((service.status, [.radio])), groups: [.radio], startedAt: now + 2)
    #expect(service.status.signal == nil)
    #expect(service.connection == .connected)
    #expect(service.lastUpdate == lastUpdate)

    snapshot = service.status
    snapshot.temperature = 50
    service.finishPoll(.success((snapshot, [.radio])), groups: [.radio, .temperature], startedAt: now + 3)
    #expect(service.status.signal == nil)
    #expect(service.status.temperature == 50)
}
