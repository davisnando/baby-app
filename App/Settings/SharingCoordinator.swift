import UIKit
import CloudKit
import CoreData

/// Shares a baby (and all its events) with another parent through iCloud.
@MainActor
final class SharingCoordinator: NSObject, UICloudSharingControllerDelegate {
    static let shared = SharingCoordinator()

    private var currentBabyName = ""

    func presentSharing(for baby: Baby, from presenter: UIViewController, sourceView: UIView?) {
        let persistence = PersistenceController.shared
        guard let ck = persistence.cloudKitContainer else { return }
        currentBabyName = baby.displayName

        if let share = persistence.existingShare(for: baby) {
            present(share: share, container: CKContainer(identifier: AppConfig.cloudKitContainerID), from: presenter, sourceView: sourceView)
            return
        }

        let spinner = UIActivityIndicatorView(style: .large)
        spinner.startAnimating()
        spinner.center = presenter.view.center
        presenter.view.addSubview(spinner)

        ck.share([baby], to: nil) { _, share, container, error in
            DispatchQueue.main.async {
                spinner.removeFromSuperview()
                guard let share, let container else {
                    let alert = UIAlertController(title: L("share.failed"),
                                                  message: error?.localizedDescription ?? L("share.iCloudRequired"),
                                                  preferredStyle: .alert)
                    alert.addAction(UIAlertAction(title: L("common.ok"), style: .default))
                    presenter.present(alert, animated: true)
                    return
                }
                share[CKShare.SystemFieldKey.title] = L("share.title %@", baby.displayName) as CKRecordValue
                self.present(share: share, container: container, from: presenter, sourceView: sourceView)
            }
        }
    }

    private func present(share: CKShare, container: CKContainer, from presenter: UIViewController, sourceView: UIView?) {
        let controller = UICloudSharingController(share: share, container: container)
        controller.delegate = self
        controller.availablePermissions = [.allowReadWrite, .allowPrivate]
        controller.modalPresentationStyle = .formSheet
        if let popover = controller.popoverPresentationController {
            popover.sourceView = sourceView ?? presenter.view
        }
        presenter.present(controller, animated: true)
    }

    // MARK: - UICloudSharingControllerDelegate

    nonisolated func itemTitle(for csc: UICloudSharingController) -> String? {
        MainActor.assumeIsolated { L("share.title %@", currentBabyName) }
    }

    nonisolated func cloudSharingController(_ csc: UICloudSharingController, failedToSaveShareWithError error: Error) {
        print("Share failed: \(error)")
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
