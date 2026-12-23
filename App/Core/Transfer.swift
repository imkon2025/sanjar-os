import MultipeerConnectivity
import UIKit

/// Finds the owner's other iPhone over Wi-Fi or Bluetooth and passes one encrypted file. No internet, no server.
final class Transfer: NSObject, ObservableObject {
    private static let service = "tartib-xfer"

    /// Old phones that can be picked, on the new phone.
    @Published private(set) var peers: [MCPeerID] = []
    /// The new phone asking for data, on the old phone.
    @Published private(set) var request: MCPeerID?
    @Published private(set) var connected: MCPeerID?
    @Published private(set) var received: Data?
    @Published private(set) var sent = false
    @Published var failure: String?

    private let me = MCPeerID(displayName: UIDevice.current.name)
    private lazy var session: MCSession = {
        let session = MCSession(peer: me, securityIdentity: nil, encryptionPreference: .required)
        session.delegate = self
        return session
    }()
    private var advertiser: MCNearbyServiceAdvertiser?
    private var browser: MCNearbyServiceBrowser?
    private var invitation: ((Bool, MCSession?) -> Void)?

    /// The old phone makes itself visible while this screen is open.
    func waitForNewPhone() {
        let advertiser = MCNearbyServiceAdvertiser(peer: me, discoveryInfo: nil, serviceType: Self.service)
        advertiser.delegate = self
        advertiser.startAdvertisingPeer()
        self.advertiser = advertiser
    }

    func searchForOldPhone() {
        let browser = MCNearbyServiceBrowser(peer: me, serviceType: Self.service)
        browser.delegate = self
        browser.startBrowsingForPeers()
        self.browser = browser
    }

    func ask(_ peer: MCPeerID) {
        browser?.invitePeer(peer, to: session, withContext: nil, timeout: 120)
    }

    func answer(_ accept: Bool) {
        invitation?(accept, accept ? session : nil)
        invitation = nil
        request = nil
    }

    func send(_ data: Data) {
        guard let peer = connected else { return }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        do { try data.write(to: url, options: [.atomic, .completeFileProtection]) }
        catch {
            failure = "\(error.localizedDescription)"
            return
        }
        session.sendResource(at: url, withName: "data", toPeer: peer) { [weak self] error in
            try? FileManager.default.removeItem(at: url)
            DispatchQueue.main.async {
                if let error { self?.failure = error.localizedDescription }
                else { self?.sent = true }
            }
        }
    }

    func stop() {
        advertiser?.stopAdvertisingPeer()
        browser?.stopBrowsingForPeers()
        answer(false)
        session.disconnect()
    }
}

extension Transfer: MCNearbyServiceAdvertiserDelegate, MCNearbyServiceBrowserDelegate, MCSessionDelegate {
    func advertiser(_ advertiser: MCNearbyServiceAdvertiser, didReceiveInvitationFromPeer peerID: MCPeerID,
                    withContext context: Data?, invitationHandler: @escaping (Bool, MCSession?) -> Void) {
        DispatchQueue.main.async {
            // One request at a time.
            guard self.request == nil, self.connected == nil else { return invitationHandler(false, nil) }
            self.invitation = invitationHandler
            self.request = peerID
        }
    }

    func advertiser(_ advertiser: MCNearbyServiceAdvertiser, didNotStartAdvertisingPeer error: Error) {
        DispatchQueue.main.async { self.failure = error.localizedDescription }
    }

    func browser(_ browser: MCNearbyServiceBrowser, foundPeer peerID: MCPeerID, withDiscoveryInfo info: [String: String]?) {
        DispatchQueue.main.async { if !self.peers.contains(peerID) { self.peers.append(peerID) } }
    }

    func browser(_ browser: MCNearbyServiceBrowser, lostPeer peerID: MCPeerID) {
        DispatchQueue.main.async { self.peers.removeAll { $0 == peerID } }
    }

    func browser(_ browser: MCNearbyServiceBrowser, didNotStartBrowsingForPeers error: Error) {
        DispatchQueue.main.async { self.failure = error.localizedDescription }
    }

    func session(_ session: MCSession, peer peerID: MCPeerID, didChange state: MCSessionState) {
        DispatchQueue.main.async {
            if state == .connected { self.connected = peerID }
            else if state == .notConnected, self.connected == peerID { self.connected = nil }
        }
    }

    func session(_ session: MCSession, didFinishReceivingResourceWithName resourceName: String, fromPeer peerID: MCPeerID,
                 at localURL: URL?, withError error: Error?) {
        // The file disappears when this method returns.
        let data = localURL.flatMap { try? Data(contentsOf: $0) }
        DispatchQueue.main.async {
            if let data, error == nil { self.received = data }
            else { self.failure = error?.localizedDescription ?? "" }
        }
    }

    func session(_ session: MCSession, didReceive data: Data, fromPeer peerID: MCPeerID) {}
    func session(_ session: MCSession, didReceive stream: InputStream, withName streamName: String, fromPeer peerID: MCPeerID) {}
    func session(_ session: MCSession, didStartReceivingResourceWithName resourceName: String, fromPeer peerID: MCPeerID, with progress: Progress) {}
}
