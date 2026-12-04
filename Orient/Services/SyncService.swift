import CryptoKit
import Foundation
import MultipeerConnectivity
import Observation
#if canImport(UIKit)
import UIKit
#endif

/// Synchronisation directe entre les appareils de la personne (Bluetooth / Wi-Fi local, sans serveur).
///
/// - Appairage : un appareil affiche un code à 6 chiffres, l'autre le saisit. Le premier transmet alors
///   une clé secrète partagée ; seuls les appareils qui la connaissent se reconnaissent ensuite.
/// - Échange : à chaque connexion, et à chaque modification, chaque appareil envoie toutes ses données ;
///   l'autre les fusionne (`SyncMerge`) et les deux aboutissent au même résultat.
@Observable
final class SyncService {
    static let shared = SyncService()

    enum Phase: Equatable {
        case off
        case searching
        case connected(names: [String])
        case hostingPairing(code: String)
        case joiningPairing
    }

    struct NearbyDevice: Identifiable, Equatable {
        let id: String
        let name: String
        fileprivate let peer: MCPeerID
    }

    private(set) var phase: Phase = .off
    private(set) var nearbyPairingDevices: [NearbyDevice] = []
    private(set) var lastSync: Date? = UserDefaults.standard.object(forKey: Keys.lastSync) as? Date
    private(set) var lastMessage: String?
    var isPaired: Bool { pairKey != nil }
    var pairedNames: [String] { UserDefaults.standard.stringArray(forKey: Keys.pairedNames) ?? [] }

    /// Vrai pendant l'application de données reçues : évite de les renvoyer aussitôt.
    private(set) var isApplyingRemote = false

    private enum Keys {
        static let pairKey = "syncPairKey"
        static let pairedNames = "syncPairedNames"
        static let lastSync = "syncLastSync"
        static let peerID = "syncPeerID"
    }

    private static let serviceType = "orient-sync"
    private let transport: PeerTransport
    private var pairingCode: String?
    private var pendingSend: Task<Void, Never>?

    private var pairKey: String? {
        get { UserDefaults.standard.string(forKey: Keys.pairKey) }
        set { UserDefaults.standard.set(newValue, forKey: Keys.pairKey) }
    }

    /// Identifiant public du groupe d'appareils (dérivé de la clé, la clé elle-même ne circule pas).
    private var pairID: String? {
        pairKey.map { key in
            SHA256.hash(data: Data(key.utf8)).prefix(8).map { String(format: "%02x", $0) }.joined()
        }
    }

    private init() {
        transport = PeerTransport(peerID: Self.loadPeerID(), serviceType: Self.serviceType)
        transport.events = { [weak self] event in
            guard let service = self else { return }
            Task { @MainActor in service.handle(event) }
        }
    }

    // MARK: - Cycle de vie

    /// Lance la recherche des appareils appairés (app au premier plan).
    func start() {
        guard isPaired else { phase = .off; return }
        if case .hostingPairing = phase { return }
        if phase == .joiningPairing { return }
        transport.start(discoveryInfo: discoveryInfo(pairing: false))
        updateConnectedPhase()
    }

    /// Arrête tout (iPhone : passage en arrière-plan).
    func stop() {
        transport.stop()
        nearbyPairingDevices = []
        if case .hostingPairing = phase {} else if phase != .joiningPairing { phase = isPaired ? .searching : .off }
    }

    // MARK: - Appairage

    /// Cet appareil affiche un code ; l'autre appareil le saisira.
    func beginHostingPairing() {
        let code = String(format: "%06d", Int.random(in: 0...999_999))
        pairingCode = code
        phase = .hostingPairing(code: code)
        transport.start(discoveryInfo: discoveryInfo(pairing: true))
    }

    /// Cet appareil cherche les appareils qui affichent un code.
    func beginJoiningPairing() {
        nearbyPairingDevices = []
        phase = .joiningPairing
        transport.start(discoveryInfo: discoveryInfo(pairing: false))
    }

    func join(_ device: NearbyDevice, code: String) {
        let digits = code.filter(\.isNumber)
        lastMessage = "Connexion à \(device.name)…"
        transport.invite(device.peer, context: Data("pair:\(digits)".utf8))
    }

    func cancelPairing() {
        pairingCode = nil
        nearbyPairingDevices = []
        phase = .off
        transport.stop()
        start()
    }

    /// Oublie tous les appareils appairés (ils devront être appairés de nouveau).
    func unpair() {
        transport.stop()
        pairKey = nil
        UserDefaults.standard.removeObject(forKey: Keys.pairedNames)
        phase = .off
        lastMessage = "Appareils oubliés."
    }

    // MARK: - Échanges

    /// À appeler après toute modification locale : les appareils connectés reçoivent les données (regroupées).
    func localDidChange() {
        guard !isApplyingRemote, transport.hasConnectedPeers else { return }
        pendingSend?.cancel()
        pendingSend = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(600))
            guard !Task.isCancelled else { return }
            self?.sendSnapshot()
        }
    }

    func syncNow() {
        sendSnapshot()
    }

    private func sendSnapshot(to peers: [MCPeerID]? = nil) {
        let snapshot = SyncStore.snapshot(from: AppModel.shared.context)
        send(.snapshot(snapshot, from: Self.deviceName), to: peers)
    }

    private func send(_ message: SyncMessage, to peers: [MCPeerID]? = nil) {
        guard let data = try? JSONEncoder().encode(message) else { return }
        transport.send(data, to: peers)
    }

    private func receive(_ message: SyncMessage, from peer: MCPeerID) {
        switch message {
        case .pairKey(let key, let name):
            pairKey = key
            remember(name)
            pairingCode = nil
            nearbyPairingDevices = []
            lastMessage = "Appairé avec \(name) ✓"
            transport.start(discoveryInfo: discoveryInfo(pairing: false))
            updateConnectedPhase()
            sendSnapshot(to: [peer])

        case .snapshot(let remote, let name):
            remember(name)
            let model = AppModel.shared
            let local = SyncStore.snapshot(from: model.context)
            let merged = SyncMerge.merge(local, remote)
            isApplyingRemote = true
            if SyncStore.apply(merged, to: model.context) {
                model.commit()
            }
            isApplyingRemote = false
            lastSync = .now
            UserDefaults.standard.set(lastSync, forKey: Keys.lastSync)
            lastMessage = "Synchronisé avec \(name)"
            // L'autre appareil n'a pas tout : on lui renvoie le résultat.
            if merged != remote { sendSnapshot(to: [peer]) }
        }
    }

    // MARK: - Événements du réseau

    private func handle(_ event: PeerTransport.Event) {
        switch event {
        case .found(let peer, let info):
            if phase == .joiningPairing, info["pair"] == "1" {
                let device = NearbyDevice(id: peer.displayName + (info["tok"] ?? ""), name: info["name"] ?? peer.displayName, peer: peer)
                if !nearbyPairingDevices.contains(where: { $0.id == device.id }) { nearbyPairingDevices.append(device) }
            } else if let pairID, info["pid"] == pairID,
                      transport.instanceToken < (info["tok"] ?? "") {
                // Un seul des deux appareils invite l'autre (celui qui a le plus petit jeton).
                transport.invite(peer, context: Data("sync:\(pairID)".utf8))
            }

        case .lost(let peer):
            nearbyPairingDevices.removeAll { $0.peer == peer }

        case .invitation(let peer, let context, let respond):
            let text = String(data: context ?? Data(), encoding: .utf8) ?? ""
            if let pairID, text == "sync:\(pairID)" {
                respond(true)
            } else if let code = pairingCode, text == "pair:\(code)" {
                transport.pendingPairingPeer = peer
                respond(true)
            } else {
                if text.hasPrefix("pair:") { lastMessage = "Code incorrect reçu de \(peer.displayName)." }
                respond(false)
            }

        case .connected(let peer):
            if transport.pendingPairingPeer == peer {
                // Appareil hôte : on partage la clé du groupe (existante ou nouvelle).
                transport.pendingPairingPeer = nil
                let key = pairKey ?? Self.newKey()
                pairKey = key
                pairingCode = nil
                send(.pairKey(key, from: Self.deviceName), to: [peer])
                lastMessage = "Appairé ✓"
                transport.start(discoveryInfo: discoveryInfo(pairing: false))
            }
            updateConnectedPhase()
            if isPaired { sendSnapshot(to: [peer]) }

        case .disconnected:
            updateConnectedPhase()

        case .data(let data, let peer):
            guard let message = try? JSONDecoder().decode(SyncMessage.self, from: data) else { return }
            if case .snapshot = message, !isPaired { return }
            receive(message, from: peer)

        case .failed(let reason):
            lastMessage = reason
        }
    }

    private func updateConnectedPhase() {
        if case .hostingPairing = phase, pairingCode != nil { return }
        if phase == .joiningPairing, !isPaired { return }
        let names = transport.connectedNames
        phase = !isPaired ? .off : (names.isEmpty ? .searching : .connected(names: names))
    }

    private func remember(_ name: String) {
        var names = pairedNames
        if !names.contains(name) {
            names.append(name)
            UserDefaults.standard.set(names, forKey: Keys.pairedNames)
        }
    }

    private func discoveryInfo(pairing: Bool) -> [String: String] {
        var info = ["tok": transport.instanceToken, "name": Self.deviceName]
        if pairing { info["pair"] = "1" }
        if let pairID { info["pid"] = pairID }
        return info
    }

    // MARK: - Identité de l'appareil

    static var deviceName: String {
        #if os(macOS)
        Host.current().localizedName ?? "Mac"
        #else
        UIDevice.current.name
        #endif
    }

    private static func newKey() -> String {
        var bytes = [UInt8](repeating: 0, count: 32)
        _ = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
        return Data(bytes).base64EncodedString()
    }

    /// Identifiant réseau stable (évite les doublons d'appareils chez l'autre).
    private static func loadPeerID() -> MCPeerID {
        if let data = UserDefaults.standard.data(forKey: Keys.peerID),
           let peer = try? NSKeyedUnarchiver.unarchivedObject(ofClass: MCPeerID.self, from: data) {
            return peer
        }
        let peer = MCPeerID(displayName: String(deviceName.prefix(60)))
        if let data = try? NSKeyedArchiver.archivedData(withRootObject: peer, requiringSecureCoding: true) {
            UserDefaults.standard.set(data, forKey: Keys.peerID)
        }
        return peer
    }
}

/// Messages échangés.
private enum SyncMessage: Codable {
    case pairKey(String, from: String)
    case snapshot(SyncSnapshot, from: String)
}

// MARK: - Transport Multipeer Connectivity

/// Enveloppe de MultipeerConnectivity : les délégués sont appelés sur des files d'arrière-plan,
/// les événements sont renvoyés tels quels au service (sur le fil principal).
nonisolated final class PeerTransport: NSObject, MCSessionDelegate, MCNearbyServiceAdvertiserDelegate,
    MCNearbyServiceBrowserDelegate, @unchecked Sendable {

    enum Event {
        case found(MCPeerID, [String: String])
        case lost(MCPeerID)
        case invitation(MCPeerID, Data?, (Bool) -> Void)
        case connected(MCPeerID)
        case disconnected(MCPeerID)
        case data(Data, MCPeerID)
        case failed(String)
    }

    var events: (@Sendable (Event) -> Void)?
    /// Pair en cours d'appairage (côté appareil qui affiche le code).
    var pendingPairingPeer: MCPeerID?
    /// Jeton aléatoire par lancement : départage qui invite qui.
    let instanceToken = UUID().uuidString

    private let peerID: MCPeerID
    private let serviceType: String
    private let session: MCSession
    private var advertiser: MCNearbyServiceAdvertiser?
    private var browser: MCNearbyServiceBrowser?

    init(peerID: MCPeerID, serviceType: String) {
        self.peerID = peerID
        self.serviceType = serviceType
        session = MCSession(peer: peerID, securityIdentity: nil, encryptionPreference: .required)
        super.init()
        session.delegate = self
    }

    var hasConnectedPeers: Bool { !session.connectedPeers.isEmpty }
    var connectedNames: [String] { session.connectedPeers.map(\.displayName) }

    func start(discoveryInfo: [String: String]) {
        advertiser?.stopAdvertisingPeer()
        let advertiser = MCNearbyServiceAdvertiser(peer: peerID, discoveryInfo: discoveryInfo, serviceType: serviceType)
        advertiser.delegate = self
        advertiser.startAdvertisingPeer()
        self.advertiser = advertiser

        if browser == nil {
            let browser = MCNearbyServiceBrowser(peer: peerID, serviceType: serviceType)
            browser.delegate = self
            self.browser = browser
        }
        browser?.stopBrowsingForPeers()
        browser?.startBrowsingForPeers()
    }

    func stop() {
        advertiser?.stopAdvertisingPeer()
        advertiser = nil
        browser?.stopBrowsingForPeers()
        session.disconnect()
    }

    func invite(_ peer: MCPeerID, context: Data) {
        browser?.invitePeer(peer, to: session, withContext: context, timeout: 20)
    }

    func send(_ data: Data, to peers: [MCPeerID]?) {
        let targets = peers ?? session.connectedPeers
        guard !targets.isEmpty else { return }
        do {
            try session.send(data, toPeers: targets, with: .reliable)
        } catch {
            events?(.failed("Envoi impossible : \(error.localizedDescription)"))
        }
    }

    // MCNearbyServiceBrowserDelegate
    func browser(_ browser: MCNearbyServiceBrowser, foundPeer peerID: MCPeerID, withDiscoveryInfo info: [String: String]?) {
        events?(.found(peerID, info ?? [:]))
    }

    func browser(_ browser: MCNearbyServiceBrowser, lostPeer peerID: MCPeerID) {
        events?(.lost(peerID))
    }

    func browser(_ browser: MCNearbyServiceBrowser, didNotStartBrowsingForPeers error: Error) {
        events?(.failed("Recherche impossible : \(error.localizedDescription)"))
    }

    // MCNearbyServiceAdvertiserDelegate
    func advertiser(_ advertiser: MCNearbyServiceAdvertiser, didReceiveInvitationFromPeer peerID: MCPeerID,
                    withContext context: Data?, invitationHandler: @escaping (Bool, MCSession?) -> Void) {
        let session = self.session
        events?(.invitation(peerID, context, { accept in invitationHandler(accept, accept ? session : nil) }))
    }

    func advertiser(_ advertiser: MCNearbyServiceAdvertiser, didNotStartAdvertisingPeer error: Error) {
        events?(.failed("Visibilité impossible : \(error.localizedDescription)"))
    }

    // MCSessionDelegate
    func session(_ session: MCSession, peer peerID: MCPeerID, didChange state: MCSessionState) {
        switch state {
        case .connected: events?(.connected(peerID))
        case .notConnected: events?(.disconnected(peerID))
        default: break
        }
    }

    func session(_ session: MCSession, didReceive data: Data, fromPeer peerID: MCPeerID) {
        events?(.data(data, peerID))
    }

    func session(_ session: MCSession, didReceive stream: InputStream, withName streamName: String, fromPeer peerID: MCPeerID) {}
    func session(_ session: MCSession, didStartReceivingResourceWithName resourceName: String, fromPeer peerID: MCPeerID, with progress: Progress) {}
    func session(_ session: MCSession, didFinishReceivingResourceWithName resourceName: String, fromPeer peerID: MCPeerID, at localURL: URL?, withError error: Error?) {}
}
