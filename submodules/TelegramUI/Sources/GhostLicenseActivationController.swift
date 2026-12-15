import Foundation
import UIKit
import Display
import AsyncDisplayKit
import SwiftSignalKit
import TelegramCore

public final class GhostLicenseActivationController: ViewController {
    private let openSalesBot: () -> Void
    private var currentReason: GhostLicenseLockReason

    private let cardView = UIView()
    private let titleLabel = UILabel()
    private let subtitleLabel = UILabel()
    private let keyField = UITextField()
    private let errorLabel = UILabel()
    private let activateButton = UIButton(type: .system)
    private let pasteButton = UIButton(type: .system)
    private let botButton = UIButton(type: .system)
    private let deviceCodeLabel = UILabel()
    private let spinner = UIActivityIndicatorView(style: .medium)

    public init(reason: GhostLicenseLockReason, openSalesBot: @escaping () -> Void) {
        self.currentReason = reason
        self.openSalesBot = openSalesBot
        super.init(navigationBarPresentationData: nil)
        self.supportedOrientations = ViewControllerSupportedOrientations(regularSize: .all, compactSize: .portrait)
        self.statusBar.updateStatusBarStyle(.White, animated: false)
        self.isOpaqueWhenInOverlay = true
        self.blocksBackgroundWhenInOverlay = true
    }

    required public init(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override public func loadDisplayNode() {
        self.displayNode = ASDisplayNode()
        self.displayNode.backgroundColor = UIColor(rgb: 0x0F1117)
        self.displayNode.view.isUserInteractionEnabled = true
        self.setupSubviews()
        self.applyReasonText(self.currentReason)
        self.displayNodeDidLoad()
    }

    public func updateReason(_ reason: GhostLicenseLockReason) {
        self.currentReason = reason
        if self.isNodeLoaded {
            self.applyReasonText(reason)
        }
    }

    private func setupSubviews() {
        let root = self.displayNode.view

        self.cardView.backgroundColor = UIColor(rgb: 0x1A1D26)
        self.cardView.layer.cornerRadius = 20.0
        root.addSubview(self.cardView)

        self.titleLabel.font = Font.bold(22.0)
        self.titleLabel.textColor = .white
        self.titleLabel.textAlignment = .center
        self.titleLabel.text = "GhostGram License"
        self.cardView.addSubview(self.titleLabel)

        self.subtitleLabel.font = Font.regular(14.0)
        self.subtitleLabel.textColor = UIColor(rgb: 0x9AA0B4)
        self.subtitleLabel.textAlignment = .center
        self.subtitleLabel.numberOfLines = 0
        self.cardView.addSubview(self.subtitleLabel)

        self.keyField.backgroundColor = UIColor(rgb: 0x11131A)
        self.keyField.textColor = .white
        self.keyField.font = Font.monospace(16.0)
        self.keyField.autocapitalizationType = .allCharacters
        self.keyField.autocorrectionType = .no
        self.keyField.textAlignment = .center
        self.keyField.layer.cornerRadius = 12.0
        self.keyField.attributedPlaceholder = NSAttributedString(
            string: "GG-XXXX-XXXX-XXXX-XXXX",
            attributes: [.foregroundColor: UIColor(rgb: 0x555B6E)]
        )
        self.cardView.addSubview(self.keyField)

        self.pasteButton.setTitle("Вставить из буфера", for: .normal)
        self.pasteButton.setTitleColor(UIColor(rgb: 0x5E9EFF), for: .normal)
        self.pasteButton.titleLabel?.font = Font.medium(14.0)
        self.pasteButton.addTarget(self, action: #selector(self.pasteTapped), for: .touchUpInside)
        self.cardView.addSubview(self.pasteButton)

        self.errorLabel.font = Font.regular(13.0)
        self.errorLabel.textColor = UIColor(rgb: 0xFF5C5C)
        self.errorLabel.textAlignment = .center
        self.errorLabel.numberOfLines = 0
        self.cardView.addSubview(self.errorLabel)

        self.activateButton.backgroundColor = UIColor(rgb: 0x3B82F6)
        self.activateButton.setTitle("Активировать ключ", for: .normal)
        self.activateButton.setTitleColor(.white, for: .normal)
        self.activateButton.titleLabel?.font = Font.semibold(16.0)
        self.activateButton.layer.cornerRadius = 12.0
        self.activateButton.addTarget(self, action: #selector(self.activateTapped), for: .touchUpInside)
        self.cardView.addSubview(self.activateButton)

        self.spinner.color = .white
        self.spinner.hidesWhenStopped = true
        self.activateButton.addSubview(self.spinner)

        self.botButton.setTitle("Купить / Продлить подписку в боте", for: .normal)
        self.botButton.setTitleColor(UIColor(rgb: 0x9AA0B4), for: .normal)
        self.botButton.titleLabel?.font = Font.regular(14.0)
        self.botButton.addTarget(self, action: #selector(self.botTapped), for: .touchUpInside)
        self.cardView.addSubview(self.botButton)

        self.deviceCodeLabel.font = Font.monospace(12.0)
        self.deviceCodeLabel.textColor = UIColor(rgb: 0x555B6E)
        self.deviceCodeLabel.textAlignment = .center
        self.deviceCodeLabel.text = "Device ID: \(GhostLicenseManager.shared.shortDeviceCode)"
        root.addSubview(self.deviceCodeLabel)
    }

    private func applyReasonText(_ reason: GhostLicenseLockReason) {
        switch reason {
        case .notActivated:
            self.subtitleLabel.text = "Введите лицензионный ключ для активации GhostGram на этом устройстве."
        case let .expired(mask):
            let keyInfo = mask.map { " (\($0))" } ?? ""
            self.subtitleLabel.text = "Срок действия подписки\(keyInfo) истёк. Продлите ключ в боте и нажмите «Активировать»."
        case .revoked:
            self.subtitleLabel.text = "Ключ отозван или отвязан от этого устройства."
        case .offlineGraceExceeded:
            self.subtitleLabel.text = "Превышен 48-часовой лимит работы без сети. Подключитесь к интернету для проверки подписки."
        case .clockTampered:
            self.subtitleLabel.text = "Обнаружен перевод системных часов назад. Включите автоматическое время и подключитесь к сети."
        case let .outdatedBuild(minBuild):
            self.subtitleLabel.text = "Эта сборка устарела (требуется build \(minBuild)+). Скачайте актуальный .ipa в боте."
        case .integrityCompromised:
            self.subtitleLabel.text = "Обнаружено вмешательство в среду выполнения приложения."
        }
    }

    override public func containerLayoutUpdated(_ layout: ContainerViewLayout, transition: ContainedViewLayoutTransition) {
        super.containerLayoutUpdated(layout, transition: transition)
        let width = min(layout.size.width - 32.0, 380.0)
        let cardHeight: CGFloat = 370.0
        let cardX = floor((layout.size.width - width) / 2.0)
        let cardY = floor((layout.size.height - cardHeight) / 2.0) - 20.0
        self.cardView.frame = CGRect(x: cardX, y: max(layout.safeInsets.top + 16.0, cardY), width: width, height: cardHeight)

        let pad: CGFloat = 20.0
        let innerW = width - pad * 2.0
        self.titleLabel.frame = CGRect(x: pad, y: 24.0, width: innerW, height: 28.0)
        self.subtitleLabel.frame = CGRect(x: pad, y: 58.0, width: innerW, height: 54.0)
        self.keyField.frame = CGRect(x: pad, y: 122.0, width: innerW, height: 48.0)
        self.pasteButton.frame = CGRect(x: pad, y: 174.0, width: innerW, height: 28.0)
        self.errorLabel.frame = CGRect(x: pad, y: 204.0, width: innerW, height: 36.0)
        self.activateButton.frame = CGRect(x: pad, y: 248.0, width: innerW, height: 50.0)
        self.spinner.center = CGPoint(x: innerW - 28.0, y: 25.0)
        self.botButton.frame = CGRect(x: pad, y: 310.0, width: innerW, height: 36.0)
        self.deviceCodeLabel.frame = CGRect(x: 16.0, y: layout.size.height - layout.safeInsets.bottom - 34.0, width: layout.size.width - 32.0, height: 20.0)
    }

    @objc private func pasteTapped() {
        if let str = UIPasteboard.general.string {
            self.keyField.text = str.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        }
    }

    @objc private func botTapped() {
        self.openSalesBot()
    }

    @objc private func activateTapped() {
        self.view.endEditing(true)
        self.errorLabel.text = nil
        let key = self.keyField.text ?? ""
        self.activateButton.isEnabled = false
        self.spinner.startAnimating()

        GhostLicenseManager.shared.activate(licenseKey: key) { [weak self] result in
            guard let self else { return }
            self.activateButton.isEnabled = true
            self.spinner.stopAnimating()
            if case let .failure(err) = result {
                switch err {
                case .invalidKeyFormat:
                    self.errorLabel.text = "Неверный формат ключа."
                case .invalidOrRevoked:
                    self.errorLabel.text = "Ключ не найден или заблокирован."
                case .expired:
                    self.errorLabel.text = "Срок действия этого ключа истёк."
                case .deviceLimitReached:
                    self.errorLabel.text = "Ключ уже привязан к другому iPhone. Сбросить устройство можно в боте (раз в 7 дней)."
                case .networkUnavailable:
                    self.errorLabel.text = "Ошибка соединения с сервером лицензий."
                case .signatureInvalid, .cryptoFailure:
                    self.errorLabel.text = "Ошибка криптографической проверки ответа."
                case .clockRollbackDetected:
                    self.errorLabel.text = "Исправьте системную дату и время iPhone."
                case let .outdatedBuild(minBuild):
                    self.errorLabel.text = "Обновите приложение (нужен build \(minBuild)+)."
                case .integrityCompromised:
                    self.errorLabel.text = "Среда выполнения модифицирована."
                }
            }
        }
    }
}
