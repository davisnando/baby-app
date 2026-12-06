import UIKit
import CloudKit
import CoreData

/// Shares a baby (and all its events) with another parent through iCloud.
///
/// Inviting goes through the share sheet, which asks for each person's Apple Account. A link
/// sent another way (Copy Link) lets the person ask to join (iOS 26 and later); the owner then
/// approves or denies the request here before anyone sees the baby's log.
@MainActor
final class SharingCoordinator: NSObject, UICloudSharingControllerDelegate {
    static let shared = SharingCoordinator()

    /// Posted when the number of pending requests to join changes.
    static let requestsChanged = Notification.Name("NurseNapShareRequestsChanged")

    /// Pending requests to join, per baby you own.
    private(set) var pendingRequests: [NSManagedObjectID: Int] = [:]
    var totalPendingRequests: Int { pendingRequests.values.reduce(0, +) }

    private var currentBabyName = ""

    private nonisolated static var container: CKContainer { CKContainer(identifier: AppConfig.cloudKitContainerID) }

    // MARK: - Opening sharing for a baby

    func presentSharing(for baby: Baby, from presenter: UIViewController, sourceView: UIView?) {
        let persistence = PersistenceController.shared
        guard persistence.cloudKitContainer != nil else { return }
        currentBabyName = baby.displayName
        let babyID = baby.objectID
        let title = L("share.title %@", baby.displayName)
        let isOwner = !persistence.isParticipantObject(baby)

        let spinner = UIActivityIndicatorView(style: .large)
        spinner.startAnimating()
        spinner.center = presenter.view.center
        presenter.view.addSubview(spinner)

        Task {
            // The server copy: requests to join are not in the local copy of the share.
            var share = await Self.serverShare(for: persistence.existingShare(for: baby))
            // Let people with the link ask to join. CloudKit refuses this on a share that is open
            // to anyone with the link (it stops the app), and making that share private would remove
            // everyone who joined through the link, so an open share is left as the owner set it.
            // They can change it under Manage people, where iOS warns about who loses access.
            if isOwner, let current = share, #available(iOS 26, *),
               current.publicPermission == .none, !current.allowsAccessRequests {
                print("Sharing: turning on requests to join, my role \(current.currentUserParticipant?.role.rawValue ?? -1)")
                // CloudKit raises an Objective-C exception when it refuses; catch it instead of crashing.
                if let exception = NNCatchException({ current.allowsAccessRequests = true }) {
                    print("Sharing: CloudKit refused requests to join: \(exception.name.rawValue) \(exception.reason ?? "")")
                } else {
                    share = (try? await Self.save(current)) ?? current
                }
            }
            spinner.removeFromSuperview()
            print("Sharing: existing share \(share != nil), open link \(share.map { $0.publicPermission != .none } ?? false), other participants \(share?.participants.filter { $0.role != .owner }.count ?? 0)")

            if isOwner, let current = share, #available(iOS 26, *), !current.requesters.isEmpty {
                reviewRequests(share: current, babyID: babyID, from: presenter) { reviewed in
                    self.presentOptions(share: reviewed, babyID: babyID, title: title, from: presenter, sourceView: sourceView)
                }
            } else {
                presentOptions(share: share, babyID: babyID, title: title, from: presenter, sourceView: sourceView)
            }
        }
    }

    private func presentOptions(share: CKShare?, babyID: NSManagedObjectID, title: String,
                                from presenter: UIViewController, sourceView: UIView?) {
        // Someone is already in: ask whether to invite another person or manage who's in.
        // Only the iCloud sharing screen lists people and stops sharing; inviting goes
        // through the share sheet, which asks who to invite.
        guard let share, share.participants.contains(where: { $0.role != .owner }) else {
            presentShareSheet(share: share, babyID: babyID, title: title, from: presenter, sourceView: sourceView)
            return
        }
        let sheet = UIAlertController(title: title, message: nil, preferredStyle: .actionSheet)
        sheet.addAction(UIAlertAction(title: L("share.invite"), style: .default) { _ in
            self.presentShareSheet(share: share, babyID: babyID, title: title, from: presenter, sourceView: sourceView)
        })
        sheet.addAction(UIAlertAction(title: L("share.manage"), style: .default) { _ in
            self.presentManage(share: share, from: presenter, sourceView: sourceView)
        })
        sheet.addAction(UIAlertAction(title: L("common.cancel"), style: .cancel))
        if let popover = sheet.popoverPresentationController {
            popover.sourceView = sourceView ?? presenter.view
        }
        presenter.present(sheet, animated: true)
    }

    /// The share sheet asks who to invite when sending through an app. A copied link lets
    /// anyone ask to join, and the owner approves them in the app.
    private func presentShareSheet(share: CKShare?, babyID: NSManagedObjectID, title: String,
                                   from presenter: UIViewController, sourceView: UIView?) {
        let options = CKAllowedSharingOptions(allowedParticipantPermissionOptions: .readWrite,
                                              allowedParticipantAccessOptions: .specifiedRecipientsOnly)
        if #available(iOS 26, *) {
            options.allowsAccessRequests = true
        }
        let provider = NSItemProvider()
        if let share {
            print("Sharing: share sheet with the existing share")
            provider.registerCKShare(share, container: Self.container, allowedSharingOptions: options)
        } else {
            print("Sharing: share sheet with a new share")
            provider.registerCKShare(container: Self.container, allowedSharingOptions: options) {
                try await Self.makeShare(babyID: babyID, title: title)
            }
        }

        let activity = UIActivityViewController(activityItemsConfiguration: UIActivityItemsConfiguration(itemProviders: [provider]))
        if let popover = activity.popoverPresentationController {
            popover.sourceView = sourceView ?? presenter.view
        }
        presenter.present(activity, animated: true)
    }

    private func presentManage(share: CKShare, from presenter: UIViewController, sourceView: UIView?) {
        let controller = UICloudSharingController(share: share, container: Self.container)
        controller.delegate = self
        // .allowPublic only so an open share from an earlier version shows its setting and can be
        // switched to invited people here; new shares are never opened to anyone with the link.
        controller.availablePermissions = [.allowReadWrite, .allowPrivate, .allowPublic]
        controller.modalPresentationStyle = .formSheet
        if let popover = controller.popoverPresentationController {
            popover.sourceView = sourceView ?? presenter.view
        }
        presenter.present(controller, animated: true)
    }

    // MARK: - Requests to join

    /// Checks every baby you own for requests to join. Called when the app becomes active
    /// and when Settings opens.
    func refreshRequests() {
        guard #available(iOS 26, *) else { return }
        let persistence = PersistenceController.shared
        guard persistence.cloudKitContainer != nil else { return }
        let owned = Tracker.shared.babies().filter { !persistence.isParticipantObject($0) }
        let local = owned.compactMap { baby in persistence.existingShare(for: baby).map { (baby.objectID, $0) } }
        guard !local.isEmpty || !pendingRequests.isEmpty else { return }
        Task {
            var counts: [NSManagedObjectID: Int] = [:]
            for (babyID, share) in local {
                if let server = await Self.serverShare(for: share), !server.requesters.isEmpty {
                    counts[babyID] = server.requesters.count
                }
            }
            if counts != pendingRequests {
                pendingRequests = counts
                NotificationCenter.default.post(name: Self.requestsChanged, object: nil)
            }
        }
    }

    /// Asks about each request in turn: approve, deny, or decide later.
    @available(iOS 26, *)
    private func reviewRequests(share: CKShare, babyID: NSManagedObjectID, from presenter: UIViewController,
                                completion: @escaping (CKShare) -> Void) {
        guard let requester = share.requesters.first else {
            setPending(0, for: babyID)
            completion(share)
            return
        }
        setPending(share.requesters.count, for: babyID)

        let identity = requester.userIdentity
        let name = identity.nameComponents.map { PersonNameComponentsFormatter.localizedString(from: $0, style: .default) }
        let address = requester.participantLookupInfo.emailAddress ?? requester.participantLookupInfo.phoneNumber
        let who = [name, address].compactMap { $0 }.filter { !$0.isEmpty }
        let whoText = who.isEmpty ? L("share.request.someone") : who.joined(separator: ", ")

        let alert = UIAlertController(title: L("share.request.title"),
                                      message: L("share.request.message %@ %@", whoText, currentBabyName),
                                      preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: L("share.request.approve"), style: .default) { _ in
            self.respond(to: requester, approve: true, share: share, babyID: babyID, from: presenter, completion: completion)
        })
        alert.addAction(UIAlertAction(title: L("share.request.deny"), style: .destructive) { _ in
            self.respond(to: requester, approve: false, share: share, babyID: babyID, from: presenter, completion: completion)
        })
        alert.addAction(UIAlertAction(title: L("share.request.later"), style: .cancel) { _ in
            completion(share)
        })
        presenter.present(alert, animated: true)
    }

    @available(iOS 26, *)
    private func respond(to requester: CKShare.AccessRequester, approve: Bool, share: CKShare, babyID: NSManagedObjectID,
                         from presenter: UIViewController, completion: @escaping (CKShare) -> Void) {
        Task {
            do {
                if approve {
                    let lookup = requester.participantLookupInfo
                    let results = try await Self.container.shareParticipants(for: [lookup])
                    guard let participant = try results[lookup]?.get() else { throw CKError(.unknownItem) }
                    participant.permission = .readWrite
                    share.addParticipant(participant)
                } else {
                    share.denyRequesters([requester])
                }
                let saved = try await Self.save(share)
                print("Sharing: request \(approve ? "approved" : "denied"), \(saved.requesters.count) left")
                NotificationCenter.default.post(name: PersistenceController.dataChanged, object: nil)
                reviewRequests(share: saved, babyID: babyID, from: presenter, completion: completion)
            } catch {
                print("Sharing: answering the request failed: \(error)")
                let alert = UIAlertController(title: L("share.request.failed"), message: error.localizedDescription, preferredStyle: .alert)
                alert.addAction(UIAlertAction(title: L("common.ok"), style: .default))
                presenter.present(alert, animated: true)
            }
        }
    }

    private func setPending(_ count: Int, for babyID: NSManagedObjectID) {
        let old = pendingRequests[babyID] ?? 0
        guard old != count else { return }
        pendingRequests[babyID] = count == 0 ? nil : count
        NotificationCenter.default.post(name: Self.requestsChanged, object: nil)
    }

    // MARK: - CloudKit

    /// Creates the share when the user picks how to send it.
    private nonisolated static func makeShare(babyID: NSManagedObjectID, title: String) async throws -> CKShare {
        do {
            let share = try await MainActor.run {
                let persistence = PersistenceController.shared
                guard let ck = persistence.cloudKitContainer else { throw CKError(.notAuthenticated) }
                return (ck, persistence.viewContext.object(with: babyID))
            }
            let (_, created, _) = try await share.0.share([share.1], to: nil)
            created[CKShare.SystemFieldKey.title] = title as CKRecordValue
            if #available(iOS 26, *),
               let exception = NNCatchException({ created.allowsAccessRequests = true }) {
                print("Sharing: CloudKit refused requests to join: \(exception.name.rawValue) \(exception.reason ?? "")")
            }
            let saved = try await save(created)
            print("Sharing: share created \(saved.url?.absoluteString ?? "no url")")
            return saved
        } catch {
            print("Sharing: creating the share failed: \(error)")
            throw error
        }
    }

    /// Fresh copy of a share from iCloud, or the local copy when offline.
    private nonisolated static func serverShare(for local: CKShare?) async -> CKShare? {
        guard let local else { return nil }
        do {
            return try await container.privateCloudDatabase.record(for: local.recordID) as? CKShare ?? local
        } catch {
            print("Sharing: fetching the share failed: \(error)")
            return local
        }
    }

    /// Saves a changed share to iCloud and to the local store.
    private nonisolated static func save(_ share: CKShare) async throws -> CKShare {
        let (results, _) = try await container.privateCloudDatabase.modifyRecords(saving: [share], deleting: [], savePolicy: .changedKeys)
        guard let saved = try results[share.recordID]?.get() as? CKShare else { throw CKError(.unknownItem) }
        let (ck, store) = await MainActor.run {
            (PersistenceController.shared.cloudKitContainer, PersistenceController.shared.privateStore)
        }
        if let ck, let store {
            _ = try await ck.persistUpdatedShare(saved, in: store)
        }
        return saved
    }

    // MARK: - UICloudSharingControllerDelegate

    nonisolated func itemTitle(for csc: UICloudSharingController) -> String? {
        MainActor.assumeIsolated { L("share.title %@", currentBabyName) }
    }

    nonisolated func cloudSharingController(_ csc: UICloudSharingController, failedToSaveShareWithError error: Error) {
        print("Sharing: sharing screen failed: \(error)")
    }

    nonisolated func cloudSharingControllerDidSaveShare(_ csc: UICloudSharingController) {
        guard let share = csc.share else { return }
        MainActor.assumeIsolated {
            guard let store = PersistenceController.shared.privateStore else { return }
            PersistenceController.shared.cloudKitContainer?.persistUpdatedShare(share, in: store)
        }
    }

    nonisolated func cloudSharingControllerDidStopSharing(_ csc: UICloudSharingController) {
        MainActor.assumeIsolated {
            NotificationCenter.default.post(name: PersistenceController.dataChanged, object: nil)
        }
    }
}
