import UIKit
import Social
import MobileCoreServices
import UniformTypeIdentifiers

@objc(ShareViewController)
@objcMembers
class ShareViewController: UIViewController {

    private let accentColor = UIColor(red: 0.94, green: 0.27, blue: 0.34, alpha: 1.0)
    
    private lazy var containerView: UIView = {
        let view = UIView()
        view.translatesAutoresizingMaskIntoConstraints = false
        view.backgroundColor = .clear
        return view
    }()
    
    private lazy var blurView: UIVisualEffectView = {
        let blur = UIBlurEffect(style: .systemMaterial)
        let view = UIVisualEffectView(effect: blur)
        view.translatesAutoresizingMaskIntoConstraints = false
        view.layer.cornerRadius = 20
        view.layer.cornerCurve = .continuous
        view.clipsToBounds = true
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
        label.numberOfLines = 2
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
        processSharedItems()
    }

    private func setupUI() {
        view.backgroundColor = UIColor.black.withAlphaComponent(0.35)
        view.addSubview(containerView)
        containerView.addSubview(blurView)
        
        let contentStack = UIStackView(arrangedSubviews: [iconImageView, titleLabel, statusLabel, spinner])
        contentStack.translatesAutoresizingMaskIntoConstraints = false
        contentStack.axis = .vertical
        contentStack.alignment = .center
        contentStack.spacing = 10
        
        blurView.contentView.addSubview(contentStack)
        
        NSLayoutConstraint.activate([
            containerView.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            containerView.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            containerView.widthAnchor.constraint(equalToConstant: 240),
            
            blurView.topAnchor.constraint(equalTo: containerView.topAnchor),
            blurView.leadingAnchor.constraint(equalTo: containerView.leadingAnchor),
            blurView.trailingAnchor.constraint(equalTo: containerView.trailingAnchor),
            blurView.bottomAnchor.constraint(equalTo: containerView.bottomAnchor),
            
            contentStack.topAnchor.constraint(equalTo: blurView.contentView.topAnchor, constant: 24),
            contentStack.leadingAnchor.constraint(equalTo: blurView.contentView.leadingAnchor, constant: 20),
            contentStack.trailingAnchor.constraint(equalTo: blurView.contentView.trailingAnchor, constant: -20),
            contentStack.bottomAnchor.constraint(equalTo: blurView.contentView.bottomAnchor, constant: -24),
            
            iconImageView.heightAnchor.constraint(equalToConstant: 48),
            iconImageView.widthAnchor.constraint(equalToConstant: 48)
        ])
        
        spinner.startAnimating()
        
        containerView.transform = CGAffineTransform(scaleX: 0.85, y: 0.85)
        containerView.alpha = 0
        UIView.animate(withDuration: 0.25, delay: 0, usingSpringWithDamping: 0.8, initialSpringVelocity: 0, options: .curveEaseOut) {
            self.containerView.transform = .identity
            self.containerView.alpha = 1.0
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

    // MARK: - Background add

    private var baseDirectoryURL: URL {
        #if targetEnvironment(simulator)
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        return appSupport.appendingPathComponent("PodcastThis")
        #else
        if FileManager.default.fileExists(atPath: "/var/mobile/Library/Application Support") {
            return URL(fileURLWithPath: "/var/mobile/Library/Application Support/PodcastThis")
        }
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        return appSupport.appendingPathComponent("PodcastThis")
        #endif
    }

    private func findExecutablePath(_ name: String) -> String? {
        if name == "python3" {
            // Prioritize standard jailbreak system python /var/jb/usr/bin/python3
            for fullPath in ["/var/jb/usr/bin/python3", "/var/jb/usr/local/bin/python3", "/usr/local/bin/python3", "/usr/bin/python3", "/var/jb/usr/bin/python3.11", "/var/jb/usr/bin/python3.10", "/var/jb/usr/local/bin/python3.12"] {
                if FileManager.default.fileExists(atPath: fullPath) {
                    return fullPath
                }
            }
        }
        for path in ["/var/jb/usr/local/bin/", "/var/jb/usr/bin/", "/usr/local/bin/", "/usr/bin/"] {
            let fullPath = path + name
            if FileManager.default.fileExists(atPath: fullPath) {
                return fullPath
            }
        }
        return nil
    }

    private func savePendingShare(url: String) {
        let baseDirURL = baseDirectoryURL
        try? FileManager.default.createDirectory(at: baseDirURL, withIntermediateDirectories: true, attributes: nil)

        let fileURL = baseDirURL.appendingPathComponent("pending_shares.json")
        let payload: [String: Any] = [
            "url": url,
            "timestamp": Date().timeIntervalSince1970,
            "action": "download"
        ]

        if let data = try? JSONSerialization.data(withJSONObject: payload, options: [.prettyPrinted]) {
            try? data.write(to: fileURL)
            let cPath = fileURL.path.cString(using: .utf8)
            if let cPath = cPath {
                chmod(cPath, 0o666)
            }
        }
    }

    /// Adds the shared link without opening the app: the downloader is spawned as a
    /// detached process so it keeps running after the share sheet is dismissed.
    private func addInBackground(url: String) {
        statusLabel.text = "Adding in the background…"
        spinner.startAnimating()

        let launched = launchDownloaderInBackground(url: url)

        spinner.stopAnimating()
        let config = UIImage.SymbolConfiguration(pointSize: 44, weight: .semibold)

        if launched {
            statusLabel.text = "Added — downloading in background"
            iconImageView.image = UIImage(systemName: "checkmark.circle.fill", withConfiguration: config)
            iconImageView.tintColor = .systemGreen
        } else {
            // Downloader unavailable (e.g. not installed yet). Queue the link so the
            // next app launch picks it up instead of forcing the app open now.
            savePendingShare(url: url)
            statusLabel.text = "Added — downloads on next launch"
            iconImageView.image = UIImage(systemName: "clock.arrow.circlepath", withConfiguration: config)
            iconImageView.tintColor = accentColor
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { [weak self] in
            self?.extensionContext?.completeRequest(returningItems: [], completionHandler: nil)
        }
    }

    private func launchDownloaderInBackground(url: String) -> Bool {
        guard let scriptPath = findExecutablePath("podcastthis-add") else {
            return false
        }

        var spawnExecutable = scriptPath
        var spawnArgs = [scriptPath, url]
        if let pythonPath = findExecutablePath("python3") {
            spawnExecutable = pythonPath
            spawnArgs = [pythonPath, scriptPath, url]
        }

        var envDict = ProcessInfo.processInfo.environment
        envDict["PATH"] = "/var/jb/usr/local/bin:/var/jb/usr/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"
        envDict["HOME"] = FileManager.default.fileExists(atPath: "/var/jb/var/mobile") ? "/var/jb/var/mobile" : "/var/mobile"
        envDict["TMPDIR"] = "/tmp"
        envDict["PYTHONUNBUFFERED"] = "1"
        for cert in ["/var/jb/etc/ssl/cert.pem", "/var/jb/etc/ssl/certs/cacert.pem", "/etc/ssl/cert.pem"] {
            if FileManager.default.fileExists(atPath: cert) {
                envDict["SSL_CERT_FILE"] = cert
                break
            }
        }

        var fileActions: posix_spawn_file_actions_t? = nil
        posix_spawn_file_actions_init(&fileActions)
        defer { posix_spawn_file_actions_destroy(&fileActions) }

        // Detach stdio from the extension so the downloader never writes back into it.
        let logPath = baseDirectoryURL.appendingPathComponent("share_extension.log").path
        let logFD = open(logPath, O_WRONLY | O_CREAT | O_APPEND, 0o666)
        if logFD >= 0 {
            posix_spawn_file_actions_adddup2(&fileActions, logFD, STDOUT_FILENO)
            posix_spawn_file_actions_adddup2(&fileActions, logFD, STDERR_FILENO)
            posix_spawn_file_actions_addclose(&fileActions, logFD)
        } else {
            posix_spawn_file_actions_addopen(&fileActions, STDOUT_FILENO, "/dev/null", O_WRONLY, 0)
            posix_spawn_file_actions_addopen(&fileActions, STDERR_FILENO, "/dev/null", O_WRONLY, 0)
        }

        var attributes: posix_spawnattr_t? = nil
        posix_spawnattr_init(&attributes)
        defer { posix_spawnattr_destroy(&attributes) }

        // POSIX_SPAWN_SETSID: run in a new session so the download survives this
        // extension process being torn down with the share sheet.
        posix_spawnattr_setflags(&attributes, Int16(POSIX_SPAWN_SETSID))

        let cArgs = spawnArgs.map { strdup($0) } + [nil]
        let envStrings = envDict.map { "\($0.key)=\($0.value)" }
        let cEnv = envStrings.map { strdup($0) } + [nil]
        defer {
            for pointer in cArgs { free(pointer) }
            for pointer in cEnv { free(pointer) }
        }

        var pid: pid_t = 0
        let spawnStatus = posix_spawn(&pid, spawnExecutable, &fileActions, &attributes, cArgs, cEnv)
        return spawnStatus == 0
    }

    private func finishWithError(_ message: String) {
        spinner.stopAnimating()
        statusLabel.text = message
        iconImageView.image = UIImage(systemName: "exclamationmark.circle.fill", withConfiguration: UIImage.SymbolConfiguration(pointSize: 44, weight: .semibold))
        iconImageView.tintColor = .systemRed
        
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { [weak self] in
            self?.extensionContext?.cancelRequest(withError: NSError(domain: "PodcastThisShare", code: -1, userInfo: [NSLocalizedDescriptionKey: message]))
        }
    }
}
