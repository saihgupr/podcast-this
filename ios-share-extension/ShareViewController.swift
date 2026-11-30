import UIKit
import Social
import MobileCoreServices
import UniformTypeIdentifiers

@objc(ShareViewController)
@objcMembers
class ShareViewController: UIViewController {

    private let accentColor = UIColor(red: 0.94, green: 0.27, blue: 0.34, alpha: 1.0)
    private var hasStarted = false

    private lazy var cardView: UIView = {
        let view = UIView()
        view.translatesAutoresizingMaskIntoConstraints = false
        view.backgroundColor = .secondarySystemBackground
        view.layer.cornerRadius = 20
        view.layer.cornerCurve = .continuous
        view.layer.shadowColor = UIColor.black.cgColor
        view.layer.shadowOpacity = 0.18
        view.layer.shadowRadius = 24
        view.layer.shadowOffset = CGSize(width: 0, height: 10)
        return view
    }()

    private lazy var iconImageView: UIImageView = {
        let imageView = UIImageView()
        imageView.translatesAutoresizingMaskIntoConstraints = false
        imageView.contentMode = .scaleAspectFit
        imageView.tintColor = accentColor

        let config = UIImage.SymbolConfiguration(pointSize: 44, weight: .semibold)
        imageView.image = UIImage(systemName: "arrow.down.circle.fill", withConfiguration: config)
        return imageView
    }()

    private lazy var titleLabel: UILabel = {
        let label = UILabel()
        label.translatesAutoresizingMaskIntoConstraints = false
        label.text = "PodcastThis"
        label.font = UIFont.systemFont(ofSize: 18, weight: .bold)
        label.textColor = .label
        label.textAlignment = .center
        return label
    }()

    private lazy var statusLabel: UILabel = {
        let label = UILabel()
        label.translatesAutoresizingMaskIntoConstraints = false
        label.text = "Extracting link…"
        label.font = UIFont.systemFont(ofSize: 14, weight: .medium)
        label.textColor = .secondaryLabel
        label.textAlignment = .center
        label.numberOfLines = 3
        return label
    }()

    private lazy var spinner: UIActivityIndicatorView = {
        let spinner = UIActivityIndicatorView(style: .medium)
        spinner.translatesAutoresizingMaskIntoConstraints = false
        spinner.hidesWhenStopped = true
        spinner.color = accentColor
        return spinner
    }()

    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        // The sheet can appear more than once (rotation, re-presentation). Only
        // process the shared item a single time so one share never downloads twice.
        guard !hasStarted else { return }
        hasStarted = true
        processSharedItems()
    }

    private func setupUI() {
        // No dimming backdrop: the share sheet already dims the host app, so this
        // screen is just the single popup card.
        view.backgroundColor = .clear

        let contentStack = UIStackView(arrangedSubviews: [iconImageView, titleLabel, statusLabel, spinner])
        contentStack.translatesAutoresizingMaskIntoConstraints = false
        contentStack.axis = .vertical
        contentStack.alignment = .center
        contentStack.spacing = 10

        view.addSubview(cardView)
        cardView.addSubview(contentStack)

        NSLayoutConstraint.activate([
            cardView.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            cardView.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            cardView.widthAnchor.constraint(equalToConstant: 260),
            cardView.widthAnchor.constraint(lessThanOrEqualTo: view.widthAnchor, constant: -48),

            contentStack.topAnchor.constraint(equalTo: cardView.topAnchor, constant: 24),
            contentStack.leadingAnchor.constraint(equalTo: cardView.leadingAnchor, constant: 20),
            contentStack.trailingAnchor.constraint(equalTo: cardView.trailingAnchor, constant: -20),
            contentStack.bottomAnchor.constraint(equalTo: cardView.bottomAnchor, constant: -24),

            iconImageView.heightAnchor.constraint(equalToConstant: 48),
            iconImageView.widthAnchor.constraint(equalToConstant: 48)
        ])

        spinner.startAnimating()

        cardView.transform = CGAffineTransform(scaleX: 0.85, y: 0.85)
        cardView.alpha = 0
        UIView.animate(withDuration: 0.25, delay: 0, usingSpringWithDamping: 0.8, initialSpringVelocity: 0, options: .curveEaseOut) {
            self.cardView.transform = .identity
            self.cardView.alpha = 1.0
        }
    }

    private func processSharedItems() {
        guard let extensionItems = extensionContext?.inputItems as? [NSExtensionItem], !extensionItems.isEmpty else {
            finishWithError("No content received")
            return
        }

        var foundProvider: NSItemProvider?
        var requestedType: String?

        let typeCandidates = [
            "public.url",
            "public.plain-text",
            "public.utf8-plain-text",
            "public.text",
            "com.apple.property-list"
        ]

        outerLoop: for item in extensionItems {
            guard let attachments = item.attachments else { continue }
            for type in typeCandidates {
                for provider in attachments {
                    if provider.hasItemConformingToTypeIdentifier(type) {
                        foundProvider = provider
                        requestedType = type
                        break outerLoop
                    }
                }
            }
        }

        guard let provider = foundProvider, let type = requestedType else {
            finishWithError("No link found")
            return
        }

        provider.loadItem(forTypeIdentifier: type, options: nil) { [weak self] (item, error) in
            guard let self = self else { return }

            if let error = error {
                DispatchQueue.main.async {
                    self.finishWithError(error.localizedDescription)
                }
                return
            }

            var detectedString: String?
            if let url = item as? URL {
                detectedString = url.absoluteString
            } else if let nsUrl = item as? NSURL {
                detectedString = nsUrl.absoluteString
            } else if let text = item as? String {
                detectedString = text
            } else if let nsString = item as? NSString {
                detectedString = nsString as String
            } else if let dict = item as? NSDictionary {
                if let urlStr = dict["URL"] as? String ?? dict["url"] as? String ?? dict["href"] as? String {
                    detectedString = urlStr
                } else if let jsResults = dict[NSExtensionJavaScriptPreprocessingResultsKey] as? NSDictionary,
                          let urlStr = jsResults["URL"] as? String ?? jsResults["url"] as? String ?? jsResults["href"] as? String {
                    detectedString = urlStr
                }
            }

            DispatchQueue.main.async {
                guard let raw = detectedString, let validURL = self.extractValidUrl(from: raw) else {
                    self.finishWithError("No valid URL found")
                    return
                }
                self.addInBackground(url: validURL)
            }
        }
    }

    private func extractValidUrl(from text: String) -> String? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if let url = URL(string: trimmed), let scheme = url.scheme?.lowercased(), (scheme == "http" || scheme == "https") {
            return trimmed
        }

        // Regex / DataDetector search for URLs in shared text block
        let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue)
        let matches = detector?.matches(in: text, options: [], range: NSRange(location: 0, length: text.utf16.count))

        if let firstMatch = matches?.first, let range = Range(firstMatch.range, in: text) {
            return String(text[range])
        }

        if trimmed.hasPrefix("www.") || trimmed.hasPrefix("youtu.be/") || trimmed.hasPrefix("youtube.com/") {
            return "https://" + trimmed
        }

        return nil
    }

    // MARK: - Paths & logging

    /// The app group container is the only place both the app and this sandboxed
    /// extension are allowed to write, so the queue has to live there.
    private lazy var sharedQueueDirectory: URL? = {
        guard let group = FileManager.default
            .containerURL(forSecurityApplicationGroupIdentifier: "group.com.saihgupr.podcastthis") else {
            return nil
        }
        let directory = group.appendingPathComponent("PodcastThis")
        return isDirectoryWritable(directory) ? directory : nil
    }()

    private lazy var baseDirectoryURL: URL = {
        if let sharedQueueDirectory = sharedQueueDirectory {
            return sharedQueueDirectory
        }

        let containerDirectory = FileManager.default
            .urls(for: .applicationSupportDirectory, in: .userDomainMask)
            .first?
            .appendingPathComponent("PodcastThis")
            ?? URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("PodcastThis")

        #if targetEnvironment(simulator)
        return containerDirectory
        #else
        let appDirectory = URL(fileURLWithPath: "/var/mobile/Library/Application Support/PodcastThis")
        for candidate in [appDirectory, containerDirectory] where isDirectoryWritable(candidate) {
            return candidate
        }
        return containerDirectory
        #endif
    }()

    /// True when the queue file is somewhere the app can actually read it.
    private var isQueueReadableByApp: Bool {
        sharedQueueDirectory != nil
    }

    private func isDirectoryWritable(_ directory: URL) -> Bool {
        let fileManager = FileManager.default
        do {
            try fileManager.createDirectory(at: directory, withIntermediateDirectories: true, attributes: nil)
            let probe = directory.appendingPathComponent(".write_probe")
            try Data("probe".utf8).write(to: probe, options: .atomic)
            try? fileManager.removeItem(at: probe)
            return true
        } catch {
            return false
        }
    }

    private var pendingSharesURL: URL {
        baseDirectoryURL.appendingPathComponent("pending_shares.json")
    }

    private func log(_ message: String) {
        let line = "[share] \(Date().description): \(message)\n"
        guard let data = line.data(using: .utf8) else { return }
        let logURL = baseDirectoryURL.appendingPathComponent("share_extension.log")
        if let handle = try? FileHandle(forWritingTo: logURL) {
            defer { try? handle.close() }
            _ = try? handle.seekToEnd()
            try? handle.write(contentsOf: data)
        } else {
            try? data.write(to: logURL)
        }
    }

    // MARK: - Pending share queue

    private func loadPendingShares() -> [[String: Any]] {
        guard let data = try? Data(contentsOf: pendingSharesURL),
              let root = try? JSONSerialization.jsonObject(with: data) else {
            return []
        }
        if let container = root as? [String: Any], let shares = container["shares"] as? [[String: Any]] {
            return shares
        }
        if let single = root as? [String: Any], single["url"] is String {
            return [single]
        }
        return []
    }

    private func writePendingShares(_ shares: [[String: Any]]) -> Bool {
        do {
            try FileManager.default.createDirectory(at: baseDirectoryURL, withIntermediateDirectories: true, attributes: nil)
            let data = try JSONSerialization.data(withJSONObject: ["shares": shares], options: [.prettyPrinted])
            let tempURL = baseDirectoryURL.appendingPathComponent("pending_shares.json.tmp")
            try data.write(to: tempURL, options: .atomic)
            if FileManager.default.fileExists(atPath: pendingSharesURL.path) {
                try? FileManager.default.removeItem(at: pendingSharesURL)
            }
            try FileManager.default.moveItem(at: tempURL, to: pendingSharesURL)
            _ = pendingSharesURL.path.withCString { chmod($0, 0o666) }
            return FileManager.default.fileExists(atPath: pendingSharesURL.path)
        } catch {
            log("queue write failed: \(error.localizedDescription)")
            return false
        }
    }

    @discardableResult
    private func enqueuePendingShare(url: String) -> Bool {
        var shares = loadPendingShares()
        shares.removeAll { ($0["url"] as? String) == url }
        shares.append([
            "url": url,
            "timestamp": Date().timeIntervalSince1970
        ])
        return writePendingShares(shares)
    }

    // MARK: - Hand off to the app

    /// The queue file lives in the shared container, but nothing tells the app a new
    /// link arrived, so it gets a Darwin notification that needs no file access.
    private func notifyAppOfPendingShare() {
        CFNotificationCenterPostNotification(
            CFNotificationCenterGetDarwinNotifyCenter(),
            CFNotificationName("com.saihgupr.podcastthis.pendingShare" as CFString),
            nil,
            nil,
            true
        )
    }

    private func addInBackground(url: String) {
        statusLabel.text = "Adding…"
        spinner.startAnimating()

        // Only a queue in the shared app group container is readable by the app;
        // an extension-only path would be a link the app never sees.
        let queued = isQueueReadableByApp && enqueuePendingShare(url: url)
        log("queued=\(queued) \(url) in \(baseDirectoryURL.path)")

        if queued {
            notifyAppOfPendingShare()
        }

        openContainingApp(sharedUrl: url, queued: queued)
    }

    /// Share extensions are not supposed to launch their app, so this is only a
    /// shortcut for instant feedback — the queued link is downloaded either way.
    private func openContainingApp(sharedUrl: String, queued: Bool) {
        guard let appURL = URL(string: "podcastthis://add?url=\(urlEncoded(sharedUrl))") else {
            finishAdded(openedApp: false, queued: queued)
            return
        }

        var finished = false
        func finish(opened: Bool) {
            guard !finished else { return }
            finished = true
            log("open app returned \(opened)")
            finishAdded(openedApp: opened, queued: queued)
        }

        extensionContext?.open(appURL) { opened in
            DispatchQueue.main.async { finish(opened: opened) }
        }

        // Share extensions do not always call the completion handler.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
            finish(opened: false)
        }
    }

    private func urlEncoded(_ value: String) -> String {
        var allowed = CharacterSet.alphanumerics
        allowed.insert(charactersIn: "-._~")
        return value.addingPercentEncoding(withAllowedCharacters: allowed) ?? value
    }

    // MARK: - Result states

    private func finishAdded(openedApp: Bool, queued: Bool) {
        guard openedApp || queued else {
            finishWithError("Couldn't add this link")
            return
        }

        spinner.stopAnimating()
        let config = UIImage.SymbolConfiguration(pointSize: 44, weight: .semibold)

        statusLabel.text = openedApp ? "Added — opening PodcastThis…" : "Added — downloading in PodcastThis"
        iconImageView.image = UIImage(systemName: "checkmark.circle.fill", withConfiguration: config)
        iconImageView.tintColor = .systemGreen

        DispatchQueue.main.asyncAfter(deadline: .now() + (openedApp ? 0.8 : 1.4)) { [weak self] in
            self?.extensionContext?.completeRequest(returningItems: [], completionHandler: nil)
        }
    }

    private func finishWithError(_ message: String) {
        spinner.stopAnimating()
        statusLabel.text = message
        iconImageView.image = UIImage(systemName: "exclamationmark.circle.fill", withConfiguration: UIImage.SymbolConfiguration(pointSize: 44, weight: .semibold))
        iconImageView.tintColor = .systemRed

        // Close our own card quietly. Handing the error back to the host app with
        // cancelRequest(withError:) makes iOS stack its own system alert on top of
        // the share sheet, which is the extra popup we do not want.
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { [weak self] in
            self?.extensionContext?.completeRequest(returningItems: [], completionHandler: nil)
        }
    }
}
