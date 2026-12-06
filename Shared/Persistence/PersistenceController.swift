import CoreData
import CloudKit

/// Core Data stack with two stores:
/// - private.sqlite: babies you created, mirrored to your private iCloud database.
/// - shared.sqlite: babies another parent shared with you, mirrored to the shared database.
///
/// The app runs CloudKit mirroring. The widget extension opens the same files from the
/// app group without CloudKit; the app picks up its writes through persistent history
/// and exports them next time it runs.
final class PersistenceController {
    static let shared = PersistenceController()

    static let dataChanged = Notification.Name("NurseNapDataChanged")

    let container: NSPersistentContainer
    private(set) var privateStore: NSPersistentStore?
    private(set) var sharedStore: NSPersistentStore?

    var viewContext: NSManagedObjectContext { container.viewContext }

    var cloudKitContainer: NSPersistentCloudKitContainer? {
        container as? NSPersistentCloudKitContainer
    }

    private init() {
        let useCloudKit = !AppConfig.isExtension && !AppConfig.isScreenshotDemo
        let model = CoreDataModel.shared
        container = useCloudKit
            ? NSPersistentCloudKitContainer(name: "NurseNap", managedObjectModel: model)
            : NSPersistentContainer(name: "NurseNap", managedObjectModel: model)

        let baseURL = AppConfig.sharedContainerURL.appendingPathComponent(AppConfig.isScreenshotDemo ? "DemoStores" : "Stores", isDirectory: true)
        try? FileManager.default.createDirectory(at: baseURL, withIntermediateDirectories: true)

        let privateDesc = NSPersistentStoreDescription(url: baseURL.appendingPathComponent("private.sqlite"))
        let sharedDesc = NSPersistentStoreDescription(url: baseURL.appendingPathComponent("shared.sqlite"))

        for desc in [privateDesc, sharedDesc] {
            desc.setOption(true as NSNumber, forKey: NSPersistentHistoryTrackingKey)
            desc.setOption(true as NSNumber, forKey: NSPersistentStoreRemoteChangeNotificationPostOptionKey)
            desc.shouldMigrateStoreAutomatically = true
            desc.shouldInferMappingModelAutomatically = true
        }

        if useCloudKit {
            let privateOptions = NSPersistentCloudKitContainerOptions(containerIdentifier: AppConfig.cloudKitContainerID)
            privateOptions.databaseScope = .private
            privateDesc.cloudKitContainerOptions = privateOptions

            let sharedOptions = NSPersistentCloudKitContainerOptions(containerIdentifier: AppConfig.cloudKitContainerID)
            sharedOptions.databaseScope = .shared
            sharedDesc.cloudKitContainerOptions = sharedOptions
        }

        container.persistentStoreDescriptions = [privateDesc, sharedDesc]
        container.loadPersistentStores { desc, error in
            if let error {
                // A store that cannot load leaves the app unusable; surface it loudly in development.
                assertionFailure("Failed to load store \(desc.url?.lastPathComponent ?? "?"): \(error)")
            }
        }

        #if DEBUG
        // `-initCloudKitSchema` (debug build, signed in to iCloud): writes every record type and
        // field to the Development environment, ready for Deploy Schema Changes in the CloudKit
        // Console. TestFlight and App Store builds use Production, which has no schema until then.
        if useCloudKit, ProcessInfo.processInfo.arguments.contains("-initCloudKitSchema"),
           let ck = container as? NSPersistentCloudKitContainer {
            do {
                try ck.initializeCloudKitSchema(options: [])
                print("CloudKit schema initialized in Development")
            } catch {
                print("CloudKit schema init failed: \(error)")
            }
        }
        #endif

        let coordinator = container.persistentStoreCoordinator
        privateStore = coordinator.persistentStore(for: privateDesc.url!)
        sharedStore = coordinator.persistentStore(for: sharedDesc.url!)

        viewContext.automaticallyMergesChangesFromParent = true
        viewContext.mergePolicy = NSMergeByPropertyObjectTrumpMergePolicy
        viewContext.transactionAuthor = AppConfig.isExtension ? "widget" : "app"
        viewContext.name = "viewContext"

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(storeRemoteChanged),
            name: .NSPersistentStoreRemoteChange,
            object: coordinator
        )
    }

    @objc private func storeRemoteChanged(_ note: Notification) {
        DispatchQueue.main.async {
            // Changes from CloudKit or the widget extension: refetch and tell the UI.
            self.viewContext.refreshAllObjects()
            NotificationCenter.default.post(name: Self.dataChanged, object: nil)
        }
    }

    /// Saves the view context and notifies observers. Returns false when nothing could be saved.
    @discardableResult
    func save() -> Bool {
        guard viewContext.hasChanges else { return true }
        do {
            try viewContext.save()
            NotificationCenter.default.post(name: Self.dataChanged, object: nil)
            return true
        } catch {
            viewContext.rollback()
            assertionFailure("Save failed: \(error)")
            return false
        }
    }

    // MARK: - Sharing

    func isShared(_ object: NSManagedObject) -> Bool {
        if object.objectID.persistentStore == sharedStore { return true }
        guard let share = existingShare(for: object) else { return false }
        return !share.participants.filter { $0.role != .owner }.isEmpty
    }

    /// True when the object lives in someone else's share (you are a participant).
    func isParticipantObject(_ object: NSManagedObject) -> Bool {
        object.objectID.persistentStore == sharedStore
    }

    func existingShare(for object: NSManagedObject) -> CKShare? {
        guard let ck = cloudKitContainer else { return nil }
        let shares = try? ck.fetchShares(matching: [object.objectID])
        return shares?[object.objectID]
    }

    /// Puts a new object in the same store as the object it belongs to.
    /// Needed because Core Data relationships cannot cross stores.
    func assign(_ object: NSManagedObject, toStoreOf owner: NSManagedObject) {
        if let store = owner.objectID.persistentStore {
            viewContext.assign(object, to: store)
        } else if let privateStore {
            viewContext.assign(object, to: privateStore)
        }
    }

    func acceptShare(_ metadata: CKShare.Metadata, completion: @escaping (Error?) -> Void) {
        guard let ck = cloudKitContainer, let sharedStore else {
            completion(nil)
            return
        }
        ck.acceptShareInvitations(from: [metadata], into: sharedStore) { _, error in
            DispatchQueue.main.async { completion(error) }
        }
    }
}
